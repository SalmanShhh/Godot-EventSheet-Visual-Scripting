# Godot EventSheets - the open scene's own nodes in the add window.
#
# The first page's scene section (the sheet's node, then the nodes as the Scene dock lists them), the page
# of one picked node's rows, and the nodes a search finds. The window owns the trees; this fills them.
# Nodes are kept by their path in the scene, never as Node references: the scene can change while the
# window is open, so a picked node is looked up again.
@tool
extends RefCounted

const SceneObjects := preload("res://addons/eventsheet/editor/dock/scene_objects.gd")
const Rows := preload("res://addons/eventsheet/editor/dock/scene_object_rows.gd")
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")

## The first page's entries: a node by its path in the scene, or a scene to read the nodes of.
const NODE_PREFIX := "node:"
const SCENE_PREFIX := "scene:"
## The most nodes a scene has before its deeper branches get their items only when opened.
const LARGE_SCENE := 200
## How many nodes a search lists above the rows.
const SEARCH_LIMIT := 12

## The node whose rows are listed (its entry of the outline), {} on every other page.
var scope: Dictionary = {}
## The row of a search that names a node exactly, or null: what Enter opens.
var named_item: TreeItem = null
## A test's stand-in for the scene open in the editor.
var scene_root_override: Node = null

## The window that owns this page, held weakly: the window holds the page.
var _window_ref: WeakRef = null
var _picker: ACEPickerDialog:
	get:
		return _window_ref.get_ref() as ACEPickerDialog
var _outline: Dictionary = {}
var _rows: Array[ACEDefinition] = []
var _class_icons: Dictionary = {}


func _init(picker: ACEPickerDialog) -> void:
	_window_ref = weakref(picker)


## Forgets the scene and the picked node: the next open reads them again.
func reset() -> void:
	scope = {}
	named_item = null
	_outline = {}
	_rows = []


func outline() -> Dictionary:
	if _outline.is_empty():
		var root: Node = scene_root_override
		var preferred: Node = null
		if root == null and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
			var editor: Object = Engine.get_singleton("EditorInterface")
			root = editor.call("get_edited_scene_root") as Node
			var selected: Array = (editor.call("get_selection") as Object).call("get_selected_nodes")
			preferred = selected[0] as Node if not selected.is_empty() else null
		_outline = SceneObjects.outline(_picker._open_sheet(), root, preferred)
	return _outline


## The entry of the node at `path`, {} when the scene no longer holds it.
func entry_at(path: String) -> Dictionary:
	for entry: Dictionary in outline().get("entries", []):
		if str(entry["path"]) == path:
			return SceneObjects.reached(entry, str(_outline.get("host_path", ".")))
	return {}


func _host_entry() -> Dictionary:
	for entry: Dictionary in outline().get("entries", []):
		if bool(entry["is_host"]):
			return entry
	return {}


## The sheet's own node, first of all objects.
func add_sheet_card(tree: Tree, root: TreeItem) -> void:
	var host: Dictionary = _host_entry()
	if host.is_empty():
		return
	var item: TreeItem = tree.create_item(root)
	var word: String = EventSheetViewportReadingRows.script_object_name(_picker._open_sheet())
	item.set_text(0, word if not word.is_empty() else str(host["name"]))
	var said: String = "%s · %s" % [EventSheetL10n.translate("this sheet's node"), str(host["class"])]
	tree.columns = 2
	item.set_text(1, said)
	item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
	item.set_tooltip_text(0, "%s · %s" % [str(host["name"]), str(host["class"])])
	item.set_metadata(0, NODE_PREFIX + str(host["path"]))
	_set_icon(item, host)


## The scene's nodes under "In <scene>", in the Scene dock's order and folded as it folds them. The sheet's
## own node is listed above, so it appears here only to hold the nodes under it. Returns false when there
## is no scene to list, so the caller can offer what it offered before.
func add_scene_section(tree: Tree, root: TreeItem) -> bool:
	tree.columns = 2
	var found: Dictionary = outline()
	var state: String = str(found.get("state", ""))
	if state == SceneObjects.STATE_NOT_A_NODE_SHEET:
		return false
	if state == SceneObjects.STATE_NOT_ON_A_NODE:
		_note(tree, root, EventSheetL10n.translate("This sheet is not on a node yet"))
		return false
	if state == SceneObjects.STATE_CHOOSE:
		var ask: TreeItem = _header(tree, root, EventSheetL10n.translate("Which scene?"))
		for scene_path: String in found.get("choices", PackedStringArray()):
			var choice: TreeItem = tree.create_item(ask)
			choice.set_text(0, scene_path.trim_prefix("res://"))
			choice.set_metadata(0, SCENE_PREFIX + scene_path)
			choice.set_tooltip_text(0, EventSheetL10n.translate("Lists the nodes of this scene."))
			choice.set_icon(0, _picker.editor_icon("PackedScene"))
			choice.set_icon_max_width(0, 16)
		return true
	var header: TreeItem = _header(tree, root, EventSheetL10n.translate("In %s") % str(found.get("title", "")))
	if bool(found.get("narrowed", false)):
		_note(tree, header, EventSheetL10n.translate(
			"Only its own nodes: reach the rest of the game with a signal or a group."))
	var entries: Array = found.get("entries", [])
	if not tree.item_collapsed.is_connected(_unfold):
		tree.item_collapsed.connect(_unfold)
	_add_items(tree, header, 0, 0)
	return true


## One item for each entry at `depth` from `start` on, up to the end of their parent's branch. In a large
## scene a branch below the top one stays folded and gets its items when it is opened.
func _add_items(tree: Tree, parent_item: TreeItem, start: int, depth: int) -> void:
	var entries: Array = _outline.get("entries", [])
	var large: bool = entries.size() > LARGE_SCENE
	for index: int in range(start, entries.size()):
		var entry: Dictionary = entries[index]
		var level: int = int(entry["depth"])
		if level < depth:
			return
		if level > depth:
			continue
		var has_children: bool = index + 1 < entries.size() and int((entries[index + 1] as Dictionary)["depth"]) > depth
		# The sheet's own node is listed above, so here it only holds the nodes under it.
		if bool(entry["is_host"]) and (depth == 0 or not has_children):
			if has_children:
				_add_items(tree, parent_item, index + 1, depth + 1)
			continue
		var item: TreeItem = tree.create_item(parent_item)
		item.set_text(0, str(entry["name"]))
		item.set_text(1, str(entry["class"]))
		item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
		item.set_tooltip_text(0, "%s · %s" % [str(entry["name"]), str(entry["class"])])
		item.set_metadata(0, NODE_PREFIX + str(entry["path"]))
		_set_icon(item, entry)
		if not has_children:
			continue
		if large and depth > 0:
			var later: TreeItem = tree.create_item(item)
			later.set_metadata(0, {"unfold_from": index + 1, "depth": depth + 1})
			item.collapsed = true
		else:
			_add_items(tree, item, index + 1, depth + 1)
			item.collapsed = bool(entry["folded"])


## A folded branch of a large scene is opened: its items are made now.
func _unfold(item: TreeItem) -> void:
	var first: TreeItem = item.get_first_child()
	if item.collapsed or first == null or not (first.get_metadata(0) is Dictionary):
		return
	var held: Dictionary = first.get_metadata(0)
	if not held.has("unfold_from"):
		return
	item.remove_child(first)
	first.free()
	_add_items(item.get_tree(), item, int(held["unfold_from"]), int(held["depth"]))


func _header(tree: Tree, parent: TreeItem, text: String) -> TreeItem:
	var header: TreeItem = tree.create_item(parent)
	header.set_text(0, text)
	header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(ACEPickerDialog.GROUP_COLOR_CUSTOM))
	header.set_selectable(0, false)
	header.set_selectable(1, false)
	return header


func _note(tree: Tree, parent: TreeItem, text: String) -> void:
	var note: TreeItem = tree.create_item(parent)
	note.set_text(0, text)
	note.set_tooltip_text(0, text)
	note.set_expand_right(0, true)
	# Wrapped over the whole width: a sentence cut short loses the advice at its end.
	note.set_autowrap_mode(0, TextServer.AUTOWRAP_WORD_SMART)
	note.set_custom_color(0, EventSheetPopupUI.readable_on_panel(ACEPickerDialog.GROUP_COLOR_NEUTRAL))
	note.set_selectable(0, false)
	note.set_selectable(1, false)


## The node's icon as the Scene dock draws it: its script's own `@icon`, else the icon of its class.
func _set_icon(item: TreeItem, entry: Dictionary) -> void:
	var icon: Texture2D = null
	var declared: String = str(entry.get("icon_path", ""))
	if not declared.is_empty() and ResourceLoader.exists(declared):
		icon = load(declared) as Texture2D
	# A node's engine class, asked once however many nodes wear it: a large scene is one walk.
	if icon == null:
		var kind: String = str(entry["engine_class"])
		if not _class_icons.has(kind):
			_class_icons[kind] = _picker.editor_icon(kind)
		icon = _class_icons[kind]
	if icon != null:
		item.set_icon(0, icon)
		item.set_icon_max_width(0, 16)


## Picks the node at `path`: its rows are what the list shows from here on. False when it is gone.
func enter(path: String) -> bool:
	_outline = {}
	var entry: Dictionary = entry_at(path)
	if entry.is_empty():
		return false
	scope = entry
	_rows = Rows.for_entry(entry, _picker._registry)
	return true


## The picked node's rows that the window's mode takes, narrowed by what is typed.
func fill_scope(tree: Tree, root: TreeItem, query: String, mode: String) -> void:
	var offered: Array[ACEDefinition] = []
	var event: EventRow = _picker._context.get("selected_resource") as EventRow
	var has_trigger: bool = event != null and (event.trigger != null or not event.trigger_id.is_empty())
	var makes_event: bool = mode in ["new_event", "new_condition_event", "new_sub_condition_event"]
	var found: Dictionary = _full_search_places(query, mode)
	var denied: Dictionary = RowSearch.without_not(query)
	if int(denied["count"]) > 0:
		query = denied["text"]
	var words: PackedStringArray = query.to_lower().split(" ", false)
	for definition: ACEDefinition in _rows:
		if makes_event and definition.ace_type == ACEDefinition.ACEType.ACTION:
			continue
		if mode == "append_condition" and has_trigger and definition.ace_type == ACEDefinition.ACEType.TRIGGER:
			continue
		if not _picker._is_allowed_for_mode(definition, mode, false):
			continue
		if not words.is_empty() and not found.has(definition.get_identifier()) \
				and not _holds_every_word(definition.display_name.to_lower(), words):
			continue
		if int(denied["count"]) > 0:
			definition = RowSearch.with_not(definition, {"unclear": int(denied["count"]) > 1, "comparison": {}})
		if definition != null:
			offered.append(definition)
	if not query.is_empty():
		offered = _ordered(offered, found, query)
	var groups: Dictionary = {}
	for definition: ACEDefinition in offered:
		var heading: String = str(definition.metadata.get(Rows.HEADING_META, ""))
		var group: TreeItem = groups.get(heading)
		if group == null:
			group = tree.create_item(root)
			group.set_text(0, heading_words(heading))
			group.set_custom_color(0, EventSheetPopupUI.readable_on_panel(ACEPickerDialog.GROUP_COLOR_NODE_TYPE))
			group.set_metadata(0, {"section": heading_words(heading)})
			# The node's own rows stand open; what the classes under it give is a fold away.
			group.collapsed = query.is_empty() and not groups.is_empty() \
				and not heading in [Rows.HEADING_HAPPENS, Rows.HEADING_ASKS, Rows.HEADING_DOES]
			if ClassDB.class_exists(heading):
				group.set_icon(0, _picker.editor_icon(heading))
				group.set_icon_max_width(0, 16)
			groups[heading] = group
		var item: TreeItem = tree.create_item(group)
		item.set_text(0, _picker._item_label(definition))
		var icon: Texture2D = ACEPickerDialog.resolve_definition_icon(definition)
		if icon != null:
			item.set_icon(0, icon)
			item.set_icon_max_width(0, 16)
		item.set_tooltip_text(0, _picker._item_tooltip(definition))
		item.set_metadata(0, definition)
		_picker._add_help_button(item, definition)
	if offered.is_empty():
		var none: TreeItem = tree.create_item(root)
		none.set_text(0, EventSheetL10n.translate("Nothing of %s matches that.") % str(scope.get("name", "")))
		none.set_selectable(0, false)


## What the window's full search finds for the same words, as {row identifier: its place in that list}: the
## node's rows answer to every word the same rows answer to there.
func _full_search_places(query: String, mode: String) -> Dictionary:
	var places: Dictionary = {}
	if query.is_empty():
		return places
	var typed: String = _picker._search.text.strip_edges()
	var rows: Array[ACEDefinition] = RowSearch.find(typed, _picker._gather(query, mode, false),
		_picker._search_context(query, mode, false))["rows"]
	# The node's rows are all offered: what the full list greys is not greyed here.
	_picker._gate_context = {}
	for index: int in rows.size():
		var id: String = rows[index].get_identifier()
		if not places.has(id):
			places[id] = index
	# The page's "Queue Free" is the row that frees another node: it answers to the words of the one it stands for.
	if places.has("Core::QueueFree") and not places.has("Core::QueueFreeNode"):
		places["Core::QueueFreeNode"] = places["Core::QueueFree"]
	return places


## The rows the full search found, in its order, then those only their own name answers.
static func _ordered(offered: Array[ACEDefinition], places: Dictionary, query: String) -> Array[ACEDefinition]:
	var placed: Array = []
	var named: Array[ACEDefinition] = []
	for index: int in offered.size():
		var id: String = offered[index].get_identifier()
		if places.has(id):
			placed.append([places[id], index])
		else:
			named.append(offered[index])
	placed.sort()
	var out: Array[ACEDefinition] = []
	for entry: Array in placed:
		out.append(offered[entry[1]])
	out.append_array(EventSheetACERegistry.rank_for_query(named, query))
	return out


static func _holds_every_word(text: String, words: PackedStringArray) -> bool:
	for word: String in words:
		if not text.contains(word):
			return false
	return true


static func heading_words(heading: String) -> String:
	match heading:
		Rows.HEADING_HAPPENS:
			return EventSheetL10n.translate("What can happen to it")
		Rows.HEADING_ASKS:
			return EventSheetL10n.translate("What you can ask it")
		Rows.HEADING_DOES:
			return EventSheetL10n.translate("What it can do")
	return heading


## The nodes a search names, at the top of the list. Opening one lists its rows; it never adds one.
func add_search_matches(tree: Tree, root: TreeItem, query: String) -> void:
	named_item = null
	var typed: String = query.strip_edges().to_lower()
	if typed.length() < 2 or str(outline().get("state", "")) != SceneObjects.STATE_OK:
		return
	var header: TreeItem = null
	var listed: int = 0
	for entry: Dictionary in outline().get("entries", []):
		var name_word: String = str(entry["name"]).to_lower()
		var exact: bool = name_word == typed
		if not exact and (listed >= SEARCH_LIMIT \
				or not (name_word.contains(typed) or str(entry["class"]).to_lower() == typed)):
			continue
		if header == null:
			header = tree.create_item(root)
			header.set_text(0, EventSheetL10n.translate("In %s") % str(outline().get("title", "")))
			header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(ACEPickerDialog.GROUP_COLOR_CUSTOM))
			header.set_selectable(0, false)
			if root.get_first_child() != header:
				header.move_before(root.get_first_child())
		var item: TreeItem = tree.create_item(header)
		item.set_text(0, "%s   %s" % [str(entry["name"]), str(entry["class"])])
		item.set_tooltip_text(0, str(SceneObjects.reached(entry, str(_outline.get("host_path", ".")))["reference"]))
		item.set_metadata(0, {"scene_node": str(entry["path"])})
		_set_icon(item, entry)
		listed += 1
		if exact and named_item == null:
			named_item = item


## What the help strip says for a first-page entry that is a node or a scene: [title, words], or [].
func describe(metadata: String) -> Array:
	if metadata.begins_with(SCENE_PREFIX):
		return [metadata.trim_prefix(SCENE_PREFIX).get_file(), EventSheetL10n.translate("Lists the nodes of this scene.")]
	if not metadata.begins_with(NODE_PREFIX):
		return []
	var entry: Dictionary = entry_at(metadata.trim_prefix(NODE_PREFIX))
	if entry.is_empty():
		return []
	return ["%s · %s" % [str(entry["name"]), str(entry["class"])],
		EventSheetL10n.translate("Press Enter to see what it can do. Rows you add are written on it, so there is no path to type.")]
