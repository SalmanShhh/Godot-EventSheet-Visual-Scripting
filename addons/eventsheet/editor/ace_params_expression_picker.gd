@tool
class_name ACEParamsExpressionPicker
extends RefCounted
# The Expressions panel beside the parameters form - a visual expression builder. Lists
# EXPRESSION-type ACEs (grouped), the host object's reflected properties/methods, and the sheet's own
# variables (with member chaining while searching); double-clicking one inserts its code fragment at
# the caret of the box that last had focus. It owns its own widgets and reaches the host
# ACEParamsDialog (the ACE registry, the host-class reflection, the value-bearing _fields, the live
# expression validation) through the `_host` back-reference, the same pattern as the other helpers.
#
# The host (ACEParamsDialog) keeps a one-line delegate for every method/var/static reached from
# outside (tests, the host's own field-builder) so callers and the by-class-name static calls
# (ACEParamsDialog.member_expression_fragment, …) keep working unchanged.

# The host ACEParamsDialog instance. ACEParamsDialog extends RefCounted (not Control), so the back-ref
# is typed as the host class.
var _host: ACEParamsDialog = null

var _panel: Control = null
var _expression_tree: Tree = null
var _expression_search: LineEdit = null
## Whether a behaviour entry inserts get_node_or_null("Name") rather than $Name.
var _robust: bool = false
## The parameter whose box double-click inserts into, and the box itself - the one that last had
## focus. The box is held apart from the key because a position's X and Y are two boxes of one key.
var _expression_target_key: String = ""
var _target_box: Control = null
## The type the tree was last drawn for: entries that cannot go into the focused box are greyed, so
## the tree is redrawn when focus moves to a box that wants something else.
var _drawn_for_type: String = ""
# Per-dialog-session cache of the Self section's derivation: typing in the search box only
# re-FILTERS, so re-deriving the census + all 76 packs' behaviour groups per keystroke (~25ms on
# a project-sized sheet) would be pure waste. Cleared on every open; the behaviour half also
# keys on the robust toggle.
var _self_section_cache: Dictionary = {}
# And the GLOBALS the sheet reaches for, for the same reason: answering that one scans every
# row of the sheet and then the autoloads' scripts, while typing in the search box only re-FILTERS.
# Only the globals are held: the sheet's own variables and its locals are a cheap walk, and holding
# those would hide a variable added while the dictionary is open. Keyed "globals" so a sheet that
# touches none still counts as derived. Cleared on every open, beside the caches above.
var _global_variables_cache: Dictionary = {}
var _behaviour_groups_cache: Dictionary = {}  # {robust(bool): Array}
# The grounded tier's input, derived once per open: the selected Scene-dock node that carries
# THIS sheet's script, read through its behaviour children ([{name, provider}]). Empty = no
# grounding, the fallback tier lists packs by class name. Tests and harnesses (no editor
# selection to read) inject through grounded_children_override.
var _grounded_children_cache: Array = []
var grounded_children_override: Array = []
# LIVE grounding: while the game runs a Live Values session, the dictionary asks the RUNNING
# instance for its behaviour children (dock wires live_query to the debugger's
# send_query_children and routes children_report_received back here). The reply upgrades the
# Behaviours subgroup asynchronously - real runtime names, including behaviours attached at
# runtime, which no edit-time tier can see. Empty owner = no live report this open.
var live_query: Callable = Callable()
var _live_owner: String = ""
var _live_instances: int = 0


func init(host: ACEParamsDialog) -> void:
	_host = host


## Re-derives the panel for a fresh opening of the parameters window - the sheet (and the Scene-dock
## selection) may have changed since it last showed.
func refresh_for_open() -> void:
	# Asked for a moment after the window opens, which may have been let go of since.
	if _host == null:
		return
	_ensure_expression_window()
	_self_section_cache = {}
	_behaviour_groups_cache = {}
	_global_variables_cache = {}
	_live_owner = ""
	_live_instances = 0
	_grounded_children_cache = grounded_children_override if not grounded_children_override.is_empty() else _grounded_children_from_selection()
	if _grounded_children_cache.is_empty():
		var scene_root: Node = _host._validation_scene_root()
		if scene_root != null and _context_sheet() != null:
			_grounded_children_cache = EventSheetSelfExpressions.grounded_children(
				EventSheetNodeReference.script_node(scene_root, _context_sheet()))
	# Live tier: ask the RUNNING game (if a Live Values session streams) for the real children.
	# Async - the reply upgrades the tree when it lands; until then the edit-time tiers stand.
	if live_query.is_valid():
		live_query.call(_sheet_script_path())
	# Spawn-heavy sheets reach a behaviour the guarded way: theirs may attach at runtime, where a
	# $-path to an auto-named child misses silently. Read on every open, so it tracks the sheet as
	# it grows; the settings window can fix it one way or the other.
	var lookups: String = EventSheetEditorSettings.behaviour_lookups()
	_robust = lookups == "guarded" or (lookups.is_empty() and EventSheetSelfExpressions.is_spawn_heavy(_context_sheet()))
	_expression_search.text = ""
	_refresh_expression_tree()


## Points the panel at the box that just took focus: double-click inserts there from now on, and the
## tree is redrawn when this box wants a different type than the one it was drawn for.
func aim(key: String, box: Control) -> void:
	_expression_target_key = key
	_target_box = box
	if _expression_tree != null and _wanted_type() != _drawn_for_type:
		_refresh_expression_tree()


## The sheet behind the open dialog (null headless / before setup) - the Self section's census input.
func _context_sheet() -> EventSheetResource:
	if not _host._lint_context_provider.is_valid():
		return null
	return _host._lint_context_provider.call() as EventSheetResource


## The path a running/placed instance of this sheet carries as its script - the identity every
## grounding tier matches on ("" when the sheet was never saved).
func _sheet_script_path() -> String:
	var sheet: EventSheetResource = _context_sheet()
	if sheet == null:
		return ""
	var sheet_script_path: String = sheet.external_source_path.strip_edges()
	return sheet_script_path if not sheet_script_path.is_empty() else sheet.resource_path.strip_edges()


## The RUNNING game answered a query_children request. Adopt it only when it is OUR sheet's
## report and the panel is still showing - a stale reply after the dialog moved on is noise.
## The live tier outranks the edit-time tiers: it is the only one that sees behaviours attached
## at runtime, under their real runtime names.
func _on_live_children_report(report: Dictionary) -> void:
	if _panel == null or not _panel.is_visible_in_tree():
		return
	if str(report.get("script_path", "")) != _sheet_script_path() or _sheet_script_path().is_empty():
		return
	var children: Array = report.get("children", [])
	if children.is_empty():
		return
	_live_owner = str(report.get("owner_name", ""))
	_live_instances = int(report.get("instance_count", 0))
	_grounded_children_cache = children
	_behaviour_groups_cache = {}
	_refresh_expression_tree()


## The grounded tier's probe: the Scene-dock selection, kept ONLY when a selected node carries
## THIS sheet's script - grounding against someone else's node would list someone else's organs.
## Export-safe editor access (same pattern as the palette's scale bridge); returns [] everywhere
## an editor selection does not exist (headless tests, render harnesses, exported games).
func _grounded_children_from_selection() -> Array:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return []
	var sheet_script_path: String = _sheet_script_path()
	if sheet_script_path.is_empty():
		return []
	var editor_interface: Object = Engine.get_singleton("EditorInterface")
	if editor_interface == null or not editor_interface.has_method("get_selection"):
		return []
	var selection: Object = editor_interface.call("get_selection")
	if selection == null or not selection.has_method("get_selected_nodes"):
		return []
	for node: Variant in selection.call("get_selected_nodes"):
		if not (node is Node):
			continue
		var script: Script = (node as Node).get_script() as Script
		if script != null and script.resource_path == sheet_script_path:
			return EventSheetSelfExpressions.grounded_children(node as Node)
	return []


## The panel itself, built once and parented beside the form by the host: its name, one search box and
## the tree, which takes the rest of the height. Returned so the host can place it; built bare for
## tests that drive it headlessly.
func _ensure_expression_window() -> Control:
	if _panel != null:
		return _panel
	var content: VBoxContainer = VBoxContainer.new()
	var title: Label = EventSheetPopupUI.section_header(EventSheetL10n.translate("Expressions:"))
	content.add_child(title)
	_expression_search = LineEdit.new()
	_expression_search.placeholder_text = EventSheetL10n.translate("Filter Expressions")
	_expression_search.clear_button_enabled = true
	var editor_theme: Theme = EventSheetPopupUI.editor_theme()
	if editor_theme != null and editor_theme.has_icon("Search", "EditorIcons"):
		_expression_search.right_icon = editor_theme.get_icon("Search", "EditorIcons")
	_expression_search.text_changed.connect(func(_text: String) -> void: _refresh_expression_tree())
	# Enter commits the first result (parity with the main ACE picker's type-and-Enter).
	_expression_search.text_submitted.connect(func(_text: String) -> void: _activate_first_expression_match())
	content.add_child(_expression_search)

	_expression_tree = Tree.new()
	_expression_tree.theme_type_variation = &"TreeSecondary"
	_expression_tree.hide_root = true
	_expression_tree.columns = 2
	_expression_tree.set_column_expand(1, false)
	_expression_tree.set_column_custom_minimum_width(1, int(EventSheetPalette.scaled_f(70.0)))
	# Its rows are the user's own names, which the editor's translations must never touch; the few
	# words of ours in it are translated as they are written.
	_expression_tree.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_expression_tree.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Double-click an entry to insert it into the focused box."))
	_expression_tree.item_activated.connect(_on_expression_activated)
	# Bare Control holder bounds the window height (a Tree reports its full content height as its
	# minimum, which the window would otherwise grow to fit).
	var expr_holder: Control = Control.new()
	expr_holder.custom_minimum_size = Vector2(0.0, EventSheetPalette.scaled_f(160.0))
	expr_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expr_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_expression_tree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expr_holder.add_child(_expression_tree)
	content.add_child(expr_holder)

	_panel = content
	_panel.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(250.0), 0.0)
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return _panel


## Says what each entry inserts, in its tooltip: a global reads `Score` in its group and inserts
## `Game.Score`, and this is where a reader finds that out before it lands in the box.
func _say_inserts(item: TreeItem) -> void:
	if item == null:
		return
	var metadata: Variant = item.get_metadata(0)
	if metadata is String and str(metadata) != item.get_text(0):
		var note: String = inserts_note(str(metadata))
		var said: String = item.get_tooltip_text(0)
		if not note.is_empty():
			item.set_tooltip_text(0, note if said.is_empty() else "%s\n%s" % [said, note])
	for child: TreeItem in item.get_children():
		_say_inserts(child)


func _refresh_expression_tree() -> void:
	if _expression_tree == null or _host._registry == null:
		return
	_draw_expression_tree()
	_say_inserts(_expression_tree.get_root())


## The object's own things first - what it has is what a row most often asks for - then the nodes of
## the scene, then what else the project offers, with behaviours the object does not carry last.
func _draw_expression_tree() -> void:
	_expression_tree.clear()
	_drawn_for_type = _wanted_type()
	var root: TreeItem = _expression_tree.create_item()
	var query: String = _expression_search.text.strip_edges()
	# A self-scoped query ("self", "Self.X") filters the object's own entries and hides the rest,
	# mirroring how typing Self. elsewhere scopes the panel to the object's own list.
	var self_query: Dictionary = EventSheetSelfExpressions.normalize_query(query)
	_add_picked_section(root, str(self_query.get("remainder", "")).to_lower())
	_add_self_section(root, str(self_query.get("remainder", "")))
	if bool(self_query.get("self_scoped", false)):
		return
	_add_scene_nodes(root, query.to_lower())
	# Beyond `self`: the project's globals and the locals in scope, and - while searching - the typed
	# members of any class-backed variable (enemy.health) so reflection isn't limited to the host.
	_add_sheet_variable_expressions(root, query)
	var group_nodes: Dictionary = {}
	for definition: ACEDefinition in EventSheetACERegistry.rank_for_query(_host._registry.search(query), query):
		if definition.ace_type != ACEDefinition.ACEType.EXPRESSION:
			continue
		var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
		var group_key: String = node_type if not node_type.is_empty() else (definition.category if not definition.category.is_empty() else "General")
		if not group_nodes.has(group_key):
			group_nodes[group_key] = _group(root, EventSheetL10n.translate(group_key), query.is_empty())
		var item: TreeItem = _expression_tree.create_item(group_nodes[group_key])
		item.set_text(0, EventSheetL10n.translate(definition.display_name))
		item.set_expand_right(0, true)
		if not definition.description.is_empty():
			item.set_tooltip_text(0, EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(definition.description)))
		item.set_metadata(0, definition)
	# Every property and method of the object is one search away; idle, they wait folded.
	if query.is_empty():
		var host_class: String = _host._host_class_for_context()
		_add_member_expression_group(root, "This Object - Properties", ACEParamsDialog.reflected_members(host_class, "property"), false, query)
		_add_member_expression_group(root, "This Object - Methods", ACEParamsDialog.reflected_members(host_class, "method"), true, query)
	_add_other_behaviours(root, str(self_query.get("remainder", "")))


## A heading row: nothing to pick, spanning both columns.
func _group(parent: TreeItem, words: String, folded: bool = false) -> TreeItem:
	var item: TreeItem = _expression_tree.create_item(parent)
	item.set_text(0, words)
	item.set_expand_right(0, true)
	item.set_selectable(0, false)
	item.set_collapsed(folded)
	return item


## The instances this row can be given as a value: what the events above it picked and what its trigger handed it,
## so "Push back" has the Unit to push without the name being typed. Nothing is shown where nothing is picked.
func _add_picked_section(root: TreeItem, lowered_query: String) -> void:
	var offered: Array[Dictionary] = EventSheetPickScope.values_offered(_context_sheet(), _host._context.get("selected_resource") as Resource)
	var header: TreeItem = null
	for entry: Dictionary in offered:
		var label: String = str(entry["name"]) if str(entry["type"]).is_empty() else "%s  (%s)" % [str(entry["name"]), str(entry["type"])]
		if not lowered_query.is_empty() and not label.to_lower().contains(lowered_query):
			continue
		if header == null:
			header = _group(root, EventSheetL10n.translate("Picked here"))
			header.set_tooltip_text(0, EventSheetL10n.translate("The instances this event picked or was handed, by the names the code uses."))
		var item: TreeItem = _expression_tree.create_item(header)
		item.set_text(0, label)
		item.set_expand_right(0, true)
		item.set_metadata(0, str(entry["name"]))


## The properties an object's own list shows before anything is typed, by the names code uses. The
## rest - the familiar aliases among them - come up as they are searched for.
const PLAIN_PROPERTIES: PackedStringArray = ["position", "rotation", "velocity"]


## The object's own group, under its own name: its variables, its properties with their types, its
## functions and the behaviours it carries. The model (and its host gating) lives in
## EventSheetSelfExpressions; this only draws it.
func _add_self_section(root: TreeItem, lowered_query: String) -> void:
	var sheet: EventSheetResource = _context_sheet()
	var host_class: String = _host._host_class_for_context()
	if _self_section_cache.is_empty():
		_self_section_cache = EventSheetSelfExpressions.section_for(sheet, host_class)
	var section: Dictionary = _self_section_cache
	var lowered: String = lowered_query.to_lower()
	var rows: Array = []
	for entry: Dictionary in section.get("variables", []):
		if EventSheetSelfExpressions.entry_matches(entry, lowered_query):
			rows.append(entry)
	rows.append_array(_property_rows(section.get("properties", []), host_class, lowered))
	for part: String in ["functions", "host"]:
		for entry: Dictionary in section.get(part, []):
			if EventSheetSelfExpressions.entry_matches(entry, lowered_query):
				rows.append(entry)
	if not lowered.is_empty():
		var shown: Dictionary = {}
		for row: Dictionary in rows:
			shown[str(row.get("fragment", ""))] = true
		for kind: String in ["property", "method"]:
			for member: Variant in ACEParamsDialog.reflected_members(host_class, kind):
				var fragment: String = member_expression_fragment(str(member), kind == "method")
				if str(member).to_lower().contains(lowered) and not shown.has(fragment):
					rows.append({"label": fragment, "fragment": fragment})
	var carried: Array = _behaviour_groups(lowered_query, true)
	if rows.is_empty() and carried.is_empty():
		return
	var self_item: TreeItem = _self_root(root)
	_add_self_leaves(self_item, rows)
	for pack: Dictionary in carried:
		var pack_item: TreeItem = _group(self_item, str(pack["title"]), lowered.is_empty())
		if not _live_owner.is_empty():
			pack_item.set_tooltip_text(0, EventSheetL10n.translate("Read from the running game."))
		_add_self_leaves(pack_item, pack["entries"])


## The object's properties as rows: plain names with their types, matched by those or by the
## familiar name ("Angle" finds rotation).
func _property_rows(aliases: Array, host_class: String, lowered_query: String) -> Array:
	var types: Dictionary = property_types(EventSheetSelfExpressions.resolve_engine_class(host_class))
	var rows: Array = []
	var seen: Dictionary = {}
	for plain: String in PLAIN_PROPERTIES:
		if not types.has(plain) or not (lowered_query.is_empty() or plain.contains(lowered_query)):
			continue
		seen[plain] = true
		rows.append({"label": "%s : %s" % [plain, str(types[plain])], "fragment": plain})
	if lowered_query.is_empty():
		return rows
	for entry: Dictionary in aliases:
		var fragment: String = str(entry.get("fragment", ""))
		if seen.has(fragment) or not str(entry.get("label", "")).to_lower().contains(lowered_query):
			continue
		var type_name: String = str(types.get(fragment.get_slice(".", 0), ""))
		if fragment.contains("."):
			type_name = "float"
		elif fragment.ends_with(")"):
			type_name = "int"
		seen[fragment] = true
		rows.append({"label": fragment if type_name.is_empty() else "%s : %s" % [fragment, type_name],
			"fragment": fragment, "tooltip": str(entry.get("tooltip", ""))})
	return rows


## {property name: type name} of an engine class.
static func property_types(engine_class: String) -> Dictionary:
	var types: Dictionary = {}
	if not ClassDB.class_exists(engine_class):
		return types
	for info: Dictionary in ClassDB.class_get_property_list(engine_class):
		var type: int = int(info.get("type", TYPE_NIL))
		var named: String = str(info.get("class_name", ""))
		types[str(info.get("name", ""))] = named if type == TYPE_OBJECT and not named.is_empty() else type_string(type)
	return types


## The behaviour groups that match: the ones the object carries (read off the selected or running
## node, or the sheet's own node in the open scene, else the packs this sheet already uses), or all
## the others. [{title, entries}]
func _behaviour_groups(lowered_query: String, carried: bool) -> Array:
	var sheet: EventSheetResource = _context_sheet()
	var lowered: String = lowered_query.to_lower()
	var grounded: bool = not _grounded_children_cache.is_empty()
	var key: String = "%s %s" % [_robust, carried and grounded]
	if not _behaviour_groups_cache.has(key):
		_behaviour_groups_cache[key] = EventSheetSelfExpressions.grounded_groups(_grounded_children_cache, _robust) \
			if carried and grounded else EventSheetSelfExpressions.behaviour_groups(sheet, _robust)
	var found: Array = []
	for pack: Dictionary in (_behaviour_groups_cache[key] as Array):
		var is_grounded: bool = bool(pack.get("grounded", false))
		if carried != (is_grounded or (not grounded and bool(pack.get("used")))):
			continue
		if grounded and not carried and _carries(str(pack.get("provider"))):
			continue
		var whole: bool = not lowered.is_empty() and str(pack.get("provider")).to_lower().contains(lowered)
		var entries: Array = []
		for entry: Dictionary in pack.get("entries", []):
			if whole or EventSheetSelfExpressions.entry_matches(entry, lowered_query):
				entries.append(entry)
		if entries.is_empty():
			continue
		found.append({"title": "$%s (%s)" % [str(pack.get("node_name")), str(pack.get("provider"))] if is_grounded
			else str(pack.get("provider")), "entries": entries})
	return found


## True when a behaviour of this pack is one of the object's own children.
func _carries(provider: String) -> bool:
	for child: Dictionary in _grounded_children_cache:
		if str(child.get("provider", "")) == provider:
			return true
	return false


## Behaviours the object does not carry: one folded group at the very end.
func _add_other_behaviours(root: TreeItem, lowered_query: String) -> void:
	var others: Array = _behaviour_groups(lowered_query, false)
	if others.is_empty():
		return
	var group: TreeItem = _group(root, EventSheetL10n.translate("Other behaviours"), lowered_query.is_empty())
	group.set_tooltip_text(0, EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Behaviours this object does not have. What they insert reaches a child node by that name.")))
	for pack: Dictionary in others:
		_add_self_leaves(_group(group, str(pack["title"]), lowered_query.is_empty()), pack["entries"])


## The other nodes of the open scene, each under its own name and class icon. Picking one inserts
## the way this sheet reaches it; unfolding one offers its properties.
func _add_scene_nodes(root: TreeItem, lowered_query: String) -> void:
	var scene_root: Node = _host._validation_scene_root()
	if scene_root == null:
		return
	var sheet: EventSheetResource = _context_sheet()
	var own: Node = EventSheetNodeReference.script_node(scene_root, sheet) if sheet != null else null
	var nodes: Array[Node] = [scene_root]
	nodes.append_array(scene_root.find_children("*", "", true, false))
	var drawn: int = 0
	for node: Node in nodes:
		if node == own or (own != null and node.get_parent() == own and node.get_script() != null):
			continue
		if not lowered_query.is_empty() and not str(node.name).to_lower().contains(lowered_query):
			continue
		var reference: String = EventSheetNodeReference.reference_from_host(scene_root, own, node)
		if reference.is_empty():
			reference = EventSheetNodeReference.dollar(str(scene_root.get_path_to(node)))
		var item: TreeItem = _expression_tree.create_item(root)
		item.set_text(0, str(node.name))
		item.set_expand_right(0, true)
		item.set_metadata(0, reference)
		_mark(item, node.get_class())
		var types: Dictionary = property_types(node.get_class())
		for plain: String in ["position", "rotation", "velocity", "visible", "text"]:
			if types.has(plain):
				_add_self_leaves(item, [{"label": "%s : %s" % [plain, str(types[plain])], "fragment": "%s.%s" % [reference, plain]}])
		item.set_collapsed(true)
		drawn += 1
		if drawn >= SCENE_NODE_CAP:
			break


const SCENE_NODE_CAP := 100


func _self_root(root: TreeItem) -> TreeItem:
	var named: String = _host._row_owner if not _host._row_owner.strip_edges().is_empty() else _host._host_class_for_context()
	var self_item: TreeItem = _group(root, named)
	_mark(self_item, _host._host_class_for_context())
	self_item.set_tooltip_text(0, EventSheetL10n.translate("What this object has. Every entry inserts plain GDScript."))
	return self_item


func _add_self_leaves(parent: TreeItem, entries: Array) -> void:
	for entry: Dictionary in entries:
		var item: TreeItem = _expression_tree.create_item(parent)
		# "speed : float" reads as the name, with the type muted in the second column.
		var parts: PackedStringArray = str(entry.get("label", "")).split(" : ", true, 1)
		item.set_text(0, parts[0])
		if parts.size() > 1:
			item.set_text(1, parts[1])
			item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
		else:
			item.set_expand_right(0, true)
		item.set_tooltip_text(0, str(entry.get("tooltip", "")))
		item.set_metadata(0, str(entry.get("fragment", "")))
		_mark(item, "MemberMethod" if str(entry.get("fragment", "")).ends_with(")") else "MemberProperty")


## The editor's own small mark beside a name, as its own trees draw one.
func _mark(item: TreeItem, icon_name: String) -> void:
	var icon: Texture2D = ACEParamsDialog.editor_icon_named(icon_name)
	if icon != null:
		item.set_icon(0, icon)


func _add_member_expression_group(root: TreeItem, label: String, members: Array, is_method: bool, query: String) -> void:
	var lowered: String = query.to_lower()
	var group_item: TreeItem = null
	for member: Variant in members:
		var member_name: String = str(member)
		if not lowered.is_empty() and not member_name.to_lower().contains(lowered):
			continue
		if group_item == null:
			group_item = _group(root, EventSheetL10n.translate(label), query.is_empty())
		var fragment: String = member_expression_fragment(member_name, is_method)
		var item: TreeItem = _expression_tree.create_item(group_item)
		item.set_text(0, fragment)
		_mark(item, "MemberMethod" if is_method else "MemberProperty")
		item.set_expand_right(0, true)
		item.set_metadata(0, fragment)


## The insert fragment for a reflected member: `name()` for a method, `name` for a
## property. Static + pure, so it is unit-testable without a dialog.
static func member_expression_fragment(member: String, is_method: bool) -> String:
	return (member + "()") if is_method else member


## The insert fragment for a member reached THROUGH a variable: `enemy.health` / `enemy.move()`.
## Static + pure, so it is unit-testable without a dialog.
static func variable_member_fragment(var_name: String, member: String, is_method: bool) -> String:
	return var_name + "." + member_expression_fragment(member, is_method)


## The sheet's variables as one-click leaves, GROUPED BY OWNER - this object's own first, then
## each autoload's globals, then the locals in scope - each written in the sentence its row reads
## with ("hp   whole number = 100") and inserting what the code needs (a bare name, or `Game.Score`
## for a global, where the prefix cannot be dropped). A variable whose type cannot go where this
## parameter is asking is greyed rather than hidden: knowing `alive` exists and is the wrong kind is
## the answer, and hiding it only makes the reader look for it.
##
## While searching it also chains the members of any variable whose declared type is a reflectable
## class, so `enemy.health` is one pick. Query-gated: a class can carry 100+ members, so showing them
## all for every variable would bury the idle tree - they surface as you type.
func _add_sheet_variable_expressions(root: TreeItem, query: String) -> void:
	if not _host._lint_context_provider.is_valid():
		return
	var sheet: EventSheetResource = _host._lint_context_provider.call() as EventSheetResource
	if sheet == null:
		return
	var lowered: String = query.to_lower()
	var wanted: String = _wanted_type()
	if not _global_variables_cache.has("globals"):
		_global_variables_cache["globals"] = load("res://addons/eventsheet/editor/dock/global_variable_window.gd").offered_globals(sheet)
	# A variable already under the object's own name, above, is not listed a second time.
	var shown: Dictionary = {}
	for row: Dictionary in _self_section_cache.get("variables", []):
		shown[str(row.get("fragment", ""))] = true
	var catalog: Array[Dictionary] = []
	for own: Dictionary in EventSheetVariableOwners.own_entries(sheet):
		if not shown.has(str(own.get("insert_text", own.get("name", "")))):
			catalog.append(own)
	catalog.append_array(_global_variables_cache["globals"] as Array[Dictionary])
	catalog.append_array(EventSheetVariableOwners.local_entries(sheet))
	for group: Dictionary in EventSheetVariableOwners.group_entries(catalog):
		var group_item: TreeItem = null
		for entry: Dictionary in (group.get("entries", []) as Array):
			var name_str: String = str(entry.get("name", ""))
			if name_str.is_empty() or (not lowered.is_empty() and not name_str.to_lower().contains(lowered)):
				continue
			if group_item == null:
				group_item = _expression_tree.create_item(root)
				group_item.set_text(0, str(group.get("title", "")))
				group_item.set_selectable(0, false)
			var item: TreeItem = _expression_tree.create_item(group_item)
			item.set_text(0, EventSheetVariableOwners.leaf_text(entry))
			var fits: bool = EventSheetVariableOwners.fits(entry, wanted)
			_mark(item, "MemberProperty")
			item.set_expand_right(0, true)
			if not fits:
				item.set_custom_color(0, EventSheetPopupUI.muted_text_color())
			item.set_selectable(0, fits)
			item.set_tooltip_text(0, EventSheetVariableOwners.sentence(entry) if fits
				else "%s - this field wants %s." % [
					EventSheetVariableOwners.sentence(entry),
					EventSheetViewportRowBuilder.friendly_type_word(wanted)])
			item.set_metadata(0, str(entry.get("insert_text", name_str)))
	# Member chaining (host.velocity) - only while searching, and only for class-backed variables.
	if lowered.is_empty():
		return
	for entry: Dictionary in _gather_sheet_variables(sheet):
		var vtype: String = str(entry.get("type_name", ""))
		if vtype.is_empty() or not ClassDB.class_exists(vtype):
			continue
		_add_variable_member_group(root, str(entry.get("name", "")), vtype, lowered)


## The GDScript type the focused box is asking for, or "" when it asks for anything.
## Read off the parameter's own declared type, which is what the compiler will hand the template.
func _wanted_type() -> String:
	if _host._definition == null or _expression_target_key.is_empty():
		return ""
	for parameter: Variant in _host._definition.parameters:
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == _expression_target_key:
			return str((parameter as Dictionary).get("type_name", ""))
	return ""


## The verb and the field a picker answers, and what the field holds now: ["Move Toward Speed",
## "base_speed *"]. Shared by this panel and the node picker, which band the same question.
static func field_words(host: ACEParamsDialog, key: String) -> PackedStringArray:
	var verb: String = EventSheetL10n.translate(host._definition.display_name) if host._definition != null else ""
	var field: Variant = host._fields.get(key)
	return PackedStringArray([verb_and_field(verb, host._param_label(key)),
		str((field as Control).get("text")) if field is Control else ""])


## "Move Toward" and "Speed" are "Move Toward Speed"; a verb whose name already ends with the field's
## name says it once - "Set Velocity Y" and "Y" are "Set Velocity Y", never "Set Velocity Y Y".
static func verb_and_field(verb: String, field_label: String) -> String:
	var said: String = verb.strip_edges()
	var label: String = field_label.strip_edges()
	if label.is_empty() or said.to_lower() == label.to_lower() or said.to_lower().ends_with(" " + label.to_lower()):
		return said
	return ("%s %s" % [said, label]).strip_edges()


## The line under the tree: what picking the highlighted entry actually inserts, so the reader
## sees `Game.Score` before they insert it into a field that shows `Score`. "" when nothing is
## highlighted. Static + pure.
static func inserts_note(insert_text: String) -> String:
	if insert_text.strip_edges().is_empty():
		return ""
	return EventSheetL10n.translate("Inserts %s") % insert_text.strip_edges()


## Every reachable sheet variable as [{name, type_name}] - the census MOVED to
## EventSheetSelfExpressions.gather_sheet_variables so the Self section and this group can never
## drift apart; this stays as the delegate callers and tests already reach.
func _gather_sheet_variables(sheet: EventSheetResource) -> Array:
	return EventSheetSelfExpressions.gather_sheet_variables(sheet)


## A per-variable group of `varname.member` fragments (properties, then methods), filtered by the query.
func _add_variable_member_group(root: TreeItem, var_name: String, var_type: String, lowered_query: String) -> void:
	var group_item: TreeItem = null
	for kind: String in ["property", "method"]:
		var is_method: bool = kind == "method"
		for member: Variant in ACEParamsDialog.reflected_members(var_type, kind):
			var fragment: String = variable_member_fragment(var_name, str(member), is_method)
			if not fragment.to_lower().contains(lowered_query):
				continue
			if group_item == null:
				group_item = _expression_tree.create_item(root)
				group_item.set_text(0, "%s (%s)" % [var_name, var_type])
				group_item.set_selectable(0, false)
			var item: TreeItem = _expression_tree.create_item(group_item)
			item.set_text(0, fragment)
			item.set_metadata(0, fragment)


## Enter in the expression-picker search box commits the first matching expression.
func _activate_first_expression_match() -> void:
	var first: TreeItem = _host._first_metadata_row(_expression_tree.get_root()) if _expression_tree != null else null
	if first != null:
		first.select(0)
		_on_expression_activated()


func _on_expression_activated() -> void:
	var item: TreeItem = _expression_tree.get_selected()
	if item == null:
		return
	var metadata: Variant = item.get_metadata(0)
	var insert_text: String = ""
	if metadata is ACEDefinition:
		insert_text = _expression_template(metadata as ACEDefinition)
	elif metadata is String:
		insert_text = str(metadata)
	if insert_text.is_empty():
		return
	# Insert at the caret so results compose into a larger expression (e.g. health + sin(time)), and
	# hand focus back to the box so typing carries on where the insert left off.
	_insert_into_expression_target(insert_text)
	var target: Control = _target() as Control
	if target != null and target.is_inside_tree():
		target.grab_focus()


## The box an insert lands in: the one that last had focus, else the field registered for the target
## parameter.
func _target() -> Variant:
	return _target_box if is_instance_valid(_target_box) else _host._fields.get(_expression_target_key)


## Inserts a snippet at the caret of the focused box and re-validates it. A behaviour chain leaves its
## node token SELECTED ($SineBehavior / the quoted name in get_node_or_null) so retargeting is one
## keystroke or a node drag - the fields already accept node drops.
func _insert_into_expression_target(snippet: String) -> void:
	var target: Variant = _target()
	var span: Vector2i = EventSheetSelfExpressions.retarget_span(snippet) if not snippet.contains("\n") else Vector2i(-1, 0)
	if target is TextEdit:  # CodeEdit extends TextEdit
		var edit: TextEdit = target as TextEdit
		var caret_line: int = edit.get_caret_line()
		var caret_column: int = edit.get_caret_column()
		edit.insert_text_at_caret(snippet)
		if span.x >= 0:
			edit.select(caret_line, caret_column + span.x, caret_line, caret_column + span.x + span.y)
		_host._validate_expression_field(edit)
	elif target is LineEdit:
		var line_edit: LineEdit = target as LineEdit
		var caret: int = line_edit.caret_column
		line_edit.insert_text_at_caret(snippet)
		if span.x >= 0:
			line_edit.select(caret + span.x, caret + span.x + span.y)
		_host._validate_expression_field(line_edit)


## One definition's parameters as {id: default value} - what the optional segments of its template
## are collapsed against, since an inserted expression starts on its own defaults.
func _default_params(definition: ACEDefinition) -> Dictionary:
	var params: Dictionary = {}
	for parameter: Variant in definition.parameters:
		if not (parameter is Dictionary):
			continue
		var param_dict: Dictionary = parameter as Dictionary
		var param_key: String = str(param_dict.get("id", ""))
		if not param_key.is_empty():
			params[param_key] = str(param_dict.get("default_value", param_dict.get("default", "")))
	return params


## Returns the code template inserted for an expression definition (with default params).
func _expression_template(definition: ACEDefinition) -> String:
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if template.is_empty():
		# Instance-backed reflected methods: insert the owned-instance call the compiler
		# understands (the display fallback below would paste prose as code).
		template = definition.instance_backed_template()
	if template.is_empty():
		var display: String = definition.format_display({})
		return display if not display.is_empty() else definition.display_name
	# An expression whose SHAPE depends on a parameter (a read with a fallback is the file_exists
	# ternary; the same read without one is the plain call) carries optional segments, which are
	# collapsed against the defaults through the compiler's own reading of them - so what this
	# inserts and what the compiler would emit for the same values cannot drift apart.
	template = EventSheetActionCodegen.collapse_optional_segments(template, _default_params(definition))
	# Substitute default parameter values into the codegen template placeholders.
	for index in range(definition.parameters.size()):
		var parameter: Variant = definition.parameters[index]
		if not (parameter is Dictionary):
			continue
		var param_dict: Dictionary = parameter as Dictionary
		var param_key: String = str(param_dict.get("id", ""))
		if param_key.is_empty():
			continue
		var param_value: String = str(param_dict.get("default_value", param_dict.get("default", "")))
		template = template.replace("{%d}" % index, param_value)
		template = template.replace("{%s}" % param_key, param_value)
	return template
