# Godot EventSheets - a script that is on no node, and a node that has no sheet, answered with a choice.
#
# Run Scene on a sheet no scene carries, and the Scene dock's entries on a node they cannot act on,
# open one small window that names what is missing and offers the step as a button. Attaching happens
# only from such a button, is one step of Godot's own undo, and never replaces a node's script.
#
# Loaded by path from the doors that use it, so no editor start and no first sheet open compiles it.
@tool
extends RefCounted

const WORKFLOW_PATH := "res://addons/eventforge/editor/workflow_entry_points.gd"
const SAID_HERE_PATH := "res://addons/eventsheet/editor/said_here.gd"
const UNDO_STEPS_PATH := "res://addons/eventforge/editor/undo_steps.gd"
const UNSAVED_SHEETS_PATH := "res://addons/eventsheet/editor/dock/unsaved_sheets.gd"
const CONNECT_DIALOG_PATH := "res://addons/eventsheet/editor/connect_signal_dialog.gd"
const WINDOW_NAME := "EventSheetAttachWindow"
## How many nodes a list shows before it scrolls inside itself.
const LIST_ROWS_HIGH := 220.0


## The nodes of the open scene that can take a script whose native base is `base_type`: they have no
## script, belong to this scene (not to an instanced one) and are of that class. Those of exactly that
## class come first; the rest keep the order the Scene dock shows them in.
static func attachable(root: Node, base_type: String) -> Array[Node]:
	var exact: Array[Node] = []
	var others: Array[Node] = []
	for node: Node in _own_nodes(root):
		if node.get_script() != null or not node.is_class(base_type):
			continue
		if node.get_class() == base_type:
			exact.append(node)
		else:
			others.append(node)
	exact.append_array(others)
	return exact


## The nodes of exactly the class asked for; with none of those, every node that can take the script.
static func fitting(nodes: Array[Node], base_type: String) -> Array[Node]:
	var exact: Array[Node] = nodes.filter(func(node: Node) -> bool: return node.get_class() == base_type)
	return nodes if exact.is_empty() else exact


## True when a node of this scene already carries the script (an attachment not yet saved counts).
static func carries(root: Node, script_path: String) -> bool:
	for node: Node in _own_nodes(root):
		var script: Script = node.get_script() as Script
		if script != null and script.resource_path == script_path:
			return true
	return false


## The nearest node above `node` with a GDScript file of its own: whose sheet can hear `node`'s signals.
static func host_above(node: Node) -> Node:
	var above: Node = node.get_parent()
	var root: Node = node if node.owner == null else node.owner
	while above != null and (above == root or above.owner == root):
		var script: Script = above.get_script() as Script
		if script != null and script.resource_path.get_extension().to_lower() == "gd":
			return above
		above = above.get_parent()
	return null


static func _own_nodes(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		if node == root or node.owner == root:
			found.append(node)
		var children: Array[Node] = node.get_children()
		children.reverse()
		waiting.append_array(children)
	return found


# -- Run Scene ----------------------------------------------------------------------------------------


## No saved scene carries `script_path`: the next step, as a choice where there is one.
static func offer_run(dock: Control, script_path: String) -> void:
	var file: String = script_path.get_file()
	if not Engine.is_editor_hint() or not dock.is_inside_tree():
		dock.call("_set_status", "No scene attaches %s yet - attach it to a scene and run again." % file, true)
		return
	var base_type: String = _node_class_of(dock, script_path, "run")
	if base_type.is_empty():
		return
	if _is_autoload(script_path):
		dock.call("_set_status", EventSheetL10n.translate("%s is an autoload: it runs with every scene. Open a scene and press F6.") % file, true)
		return
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		_offer_scene(dock, script_path, base_type)
		return
	# Attached in the open scene and not yet saved: there is nothing to choose.
	if carries(root, script_path):
		_run_open_scene(dock, root)
		return
	var nodes: Array[Node] = attachable(root, base_type)
	var title: String = EventSheetL10n.translate("Run Scene")
	var missing: String = EventSheetL10n.translate("%s is not on a node yet.") % file
	var fits: Array[Node] = fitting(nodes, base_type)
	if fits.size() == 1:
		var doors: Array = [[EventSheetL10n.translate("Attach to %s and run") % fits[0].name, _attach_and_run.bind(dock, root, fits[0], script_path)]]
		if nodes.size() > 1:
			doors.append([EventSheetL10n.translate("Choose a node…"), _choose.bind(dock, root, nodes, script_path)])
		_ask(dock, title, missing, doors)
	elif fits.size() > 1:
		_choose(dock, root, nodes, script_path)
	else:
		var scene_name: String = root.scene_file_path.get_file() if not root.scene_file_path.is_empty() else str(root.name)
		var none: Array = []
		if ClassDB.can_instantiate(base_type):
			none.append([EventSheetL10n.agree_article(EventSheetL10n.translate("Add a %s and run") % base_type, base_type),
				_add_node_and_run.bind(dock, root, base_type, script_path)])
		none.append([EventSheetL10n.translate("Sheet Type…"), func() -> void: dock.call("_open_sheet_type_dialog")])
		_ask(dock, title, EventSheetL10n.agree_article(EventSheetL10n.translate("%s is not on a node, and no node in %s can take it: it needs a %s with no script.")
			% [file, scene_name, base_type], base_type), none)


## The native class of node the script goes on, or "" once it is said, at `place`, why it goes on none.
static func _node_class_of(dock: Control, script_path: String, place: String) -> String:
	var file: String = script_path.get_file()
	var script: Script = load(script_path) as Script
	# A script Godot read while it had an error is still held broken after the file is mended.
	if script != null and str(script.get_instance_base_type()).is_empty():
		script.source_code = FileAccess.get_file_as_string(script_path)
		script.reload(true)
	var base_type: String = str(script.get_instance_base_type()) if script != null else ""
	if base_type.is_empty():
		_say(dock, place, EventSheetL10n.translate("%s can't be attached yet: fix its errors first.") % file,
			[[EventSheetL10n.translate("Go to the first error"), _go_to_first_error.bind(dock)]])
		return ""
	if not ClassDB.is_parent_class(base_type, "Node"):
		_say(dock, place, EventSheetL10n.translate("%s extends %s, which is not a node, so no scene can carry it.") % [file, base_type])
		return ""
	return base_type


## The rows marked when the file was read or saved know the first error; with none marked, the sheet is
## checked now.
static func _go_to_first_error(dock: Control) -> void:
	if not dock.call("_active_view").reveal_and_select_first_diagnostic():
		dock.call("_run_diagnostics_action")


static func _say(dock: Control, place: String, text: String, doors: Array = []) -> void:
	if load(SAID_HERE_PATH).say(dock, place, text, doors) == null:
		dock.call("_set_status", text, true)


# -- Attach to Selected Node ---------------------------------------------------------------------------


## The open sheet's script goes on the node selected in the Scene dock. A node that can't take it keeps
## what it has, and the nodes that can are offered instead.
static func attach_to_selected(dock: Control) -> void:
	var sheet: EventSheetResource = dock.get("_current_sheet")
	if sheet == null:
		_say(dock, "menu", EventSheetL10n.translate("Open or create a sheet first."))
		return
	# A sheet only being viewed has nothing to save; one never saved opens Save As and stops here.
	if not sheet.read_only and not load(UNSAVED_SHEETS_PATH).save_current_first(dock):
		return
	if sheet.external_source_path.is_empty() and str(dock.get("_current_sheet_path")).is_empty():
		dock.get("_sheet_io")._on_save_requested()
		return
	var script_path: String = dock.get("_author_actions")._run_target_script_path()
	var base_type: String = _node_class_of(dock, script_path, "menu")
	if base_type.is_empty():
		return
	var selected: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	var node: Node = selected[0] if not selected.is_empty() else null
	var refused: String = why_not_attached(node, script_path, base_type)
	if refused.is_empty():
		_attach(dock, node, script_path)
		return
	var root: Node = EditorInterface.get_edited_scene_root()
	var nodes: Array[Node] = attachable(root, base_type) if root != null else ([] as Array[Node])
	var doors: Array = []
	if not nodes.is_empty():
		doors.append([EventSheetL10n.translate("Choose a node…"), _choose.bind(dock, root, nodes, script_path, false)])
	_say(dock, "menu", refused, doors)


## Why `node` can't take the script, "" when it can. A node that has a script is never given another.
static func why_not_attached(node: Node, script_path: String, base_type: String) -> String:
	if node == null:
		return EventSheetL10n.translate("Select a node in the Scene dock first.")
	var script: Script = node.get_script() as Script
	if script != null:
		if script.resource_path == script_path:
			return EventSheetL10n.translate("%s is already on %s.") % [script_path.get_file(), node.name]
		return EventSheetL10n.translate("%s already has a script, so nothing was attached.") % node.name
	if not node.is_class(base_type):
		var said: String = EventSheetL10n.translate("%s goes on a %s, and %s is a %s.") % [script_path.get_file(), base_type, node.name, node.get_class()]
		return EventSheetL10n.agree_article(EventSheetL10n.agree_article(said, base_type), node.get_class())
	return ""


## One step of Godot's own undo.
static func _attach(dock: Control, node: Node, script_path: String) -> void:
	load(UNDO_STEPS_PATH).set_property_step(node, "script", load(script_path),
		EventSheetL10n.translate("Attach %s to %s") % [script_path.get_file(), node.name])
	dock.call("_set_status", EventSheetL10n.translate("Attached %s to %s.") % [script_path.get_file(), node.name])


## Welcome's "my open scene": the nodes with no script, and a sheet made on the one chosen.
static func offer_new_sheet(dock: Control) -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var nodes: Array[Node] = attachable(root, "Node")
	if nodes.is_empty():
		return
	var list: ItemList = _node_list(root, nodes)
	var pick: Callable = func() -> void:
		var chosen: PackedInt32Array = list.get_selected_items()
		if chosen.is_empty() or not is_instance_valid(nodes[chosen[0]]) or root != EditorInterface.get_edited_scene_root():
			return
		var directory: String = root.scene_file_path.get_base_dir() if not root.scene_file_path.is_empty() else "res://"
		var made: Dictionary = load(WORKFLOW_PATH).create_sheet_for_node(nodes[chosen[0]], directory)
		if not bool(made.get("ok", false)):
			dock.call("_set_status", str(made.get("message", "")), true)
			return
		EditorInterface.mark_scene_as_unsaved()
		EditorInterface.get_resource_filesystem().update_file(str(made["sheet_path"]))
		dock.call("open_new_sheet", str(made["sheet_path"]))
	var window: ConfirmationDialog = _ask(dock, EventSheetL10n.translate("Attach Event Sheet"),
		EventSheetL10n.translate("Which node gets the sheet?"), [[EventSheetL10n.translate("Attach a sheet"), pick]], list)
	list.item_activated.connect(func(_index: int) -> void: window.get_ok_button().pressed.emit())
	list.grab_focus()


static func _node_list(root: Node, nodes: Array[Node]) -> ItemList:
	var list: ItemList = ItemList.new()
	list.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(360.0), EventSheetPalette.scaled_f(LIST_ROWS_HIGH))
	list.accessibility_name = EventSheetL10n.translate("Choose a node…")
	var theme: Theme = EditorInterface.get_editor_theme()
	for node: Node in nodes:
		var named: String = str(node.name) if node == root else str(root.get_path_to(node))
		var icon: Texture2D = theme.get_icon(node.get_class(), "EditorIcons") if theme.has_icon(node.get_class(), "EditorIcons") else null
		list.add_item("%s  (%s)" % [named, node.get_class()], icon)
	list.select(0)
	return list


## The list of nodes that can take the script, those of its own class first.
static func _choose(dock: Control, root: Node, nodes: Array[Node], script_path: String, run: bool = true) -> void:
	var list: ItemList = _node_list(root, nodes)
	var pick: Callable = func() -> void:
		var chosen: PackedInt32Array = list.get_selected_items()
		if not chosen.is_empty():
			_attach_and_run(dock, root, nodes[chosen[0]], script_path, run)
	var title: String = EventSheetL10n.translate("Run Scene") if run else EventSheetL10n.translate("Attach to Selected Node")
	var question: String = EventSheetL10n.translate("%s is not on a node yet.") % script_path.get_file() if run \
		else EventSheetL10n.translate("Which node gets the sheet?")
	var answer: String = EventSheetL10n.translate("Attach and run") if run else EventSheetL10n.translate("Attach")
	var window: ConfirmationDialog = _ask(dock, title, question, [[answer, pick]], list)
	list.item_activated.connect(func(_index: int) -> void: window.get_ok_button().pressed.emit())
	list.grab_focus()


## No scene is open: open one, or make one holding the node this script needs.
static func _offer_scene(dock: Control, script_path: String, base_type: String) -> void:
	var doors: Array = []
	if ClassDB.can_instantiate(base_type):
		doors.append([EventSheetL10n.translate("Make a scene and run"), _make_scene_and_run.bind(dock, base_type, script_path)])
	doors.append([EventSheetL10n.translate("Open a scene…"), func() -> void:
		EditorInterface.popup_quick_open(func(scene_path: String) -> void:
			if scene_path.is_empty():
				return
			EditorInterface.open_scene_from_path(scene_path)
			_next_frame(func() -> void:
				var _here: RefCounted = load(SAID_HERE_PATH).here(dock, "run")
				offer_run(dock, script_path)), [&"PackedScene"])])
	_ask(dock, EventSheetL10n.translate("Run Scene"), EventSheetL10n.translate("%s is not on a node yet, and no scene is open.") % script_path.get_file(), doors)


static func _attach_and_run(dock: Control, root: Node, node: Node, script_path: String, run: bool = true) -> void:
	var _here: RefCounted = load(SAID_HERE_PATH).here(dock, "run" if run else "menu")
	if not is_instance_valid(node) or not is_instance_valid(root) or root != EditorInterface.get_edited_scene_root():
		dock.call("_set_status", EventSheetL10n.translate("The scene changed, so nothing was attached. Press Run Scene again.") if run
			else EventSheetL10n.translate("The scene changed, so nothing was attached."), true)
		return
	if node.get_script() != null:
		dock.call("_set_status", EventSheetL10n.translate("%s already has a script, so nothing was attached.") % node.name, true)
		return
	_attach(dock, node, script_path)
	if run:
		_run_open_scene(dock, root)


static func _add_node_and_run(dock: Control, root: Node, base_type: String, script_path: String) -> void:
	var _here: RefCounted = load(SAID_HERE_PATH).here(dock, "run")
	if not is_instance_valid(root) or root != EditorInterface.get_edited_scene_root():
		dock.call("_set_status", EventSheetL10n.translate("The scene changed, so nothing was attached. Press Run Scene again."), true)
		return
	var node: Node = ClassDB.instantiate(base_type)
	node.name = script_path.get_file().get_basename().to_pascal_case()
	node.set_script(load(script_path))
	load(UNDO_STEPS_PATH).add_child_step(root, node, root, EventSheetL10n.translate("Attach %s to %s") % [script_path.get_file(), node.name])
	_run_open_scene(dock, root)


## A new scene beside the script (never over a file), its one node carrying the script.
static func _make_scene_and_run(dock: Control, base_type: String, script_path: String) -> void:
	var _here: RefCounted = load(SAID_HERE_PATH).here(dock, "run")
	var scene_path: String = script_path.get_basename() + ".tscn"
	var number: int = 2
	while FileAccess.file_exists(scene_path):
		scene_path = "%s_%d.tscn" % [script_path.get_basename(), number]
		number += 1
	var node: Node = ClassDB.instantiate(base_type)
	node.name = script_path.get_file().get_basename().to_pascal_case()
	var packed: PackedScene = PackedScene.new()
	var saved: Error = packed.pack(node)
	node.free()
	if saved == OK:
		saved = ResourceSaver.save(packed, scene_path)
	if saved != OK:
		dock.call("_set_status", EventSheetL10n.translate("Couldn't make %s.") % scene_path, true)
		return
	EditorInterface.get_resource_filesystem().update_file(scene_path)
	EditorInterface.open_scene_from_path(scene_path)
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != scene_path:
		dock.call("_set_status", EventSheetL10n.translate("Couldn't make %s.") % scene_path, true)
		return
	_attach_and_run(dock, root, root, script_path)


## Plays the open scene. Godot saves it first, as its own Play does, so the game that starts has the
## attachment in it; only with that setting off is it saved here. A scene with no file yet goes through
## Godot's own Run Current Scene, which asks where to save it.
static func _run_open_scene(dock: Control, root: Node) -> void:
	if root.scene_file_path.is_empty():
		EditorInterface.play_current_scene()
		return
	if not bool(EditorInterface.get_editor_settings().get_setting("run/auto_save/save_before_running")):
		EditorInterface.save_scene()
	dock.get("_author_actions")._play_scene_path(root.scene_file_path)


static func _is_autoload(script_path: String) -> bool:
	for property: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(property.get("name", ""))
		if key.begins_with("autoload/") \
				and ResourceUID.ensure_path(str(ProjectSettings.get_setting(key)).trim_prefix("*")) == script_path:
			return true
	return false


# -- The Scene dock -----------------------------------------------------------------------------------


## "Attach Event Sheet" on a node that already has a script: that script opens as events.
static func offer_open(host: Node, node: Node, open_sheet: Callable) -> void:
	var script: Script = node.get_script() as Script
	if not _is_gdscript_file(script):
		_toast(EventSheetL10n.translate("%s has a script that is not a GDScript file, so it can't be shown as events.") % node.name)
		return
	_ask(host, EventSheetL10n.translate("Attach Event Sheet"), EventSheetL10n.translate("%s already has a script.") % node.name,
		[[EventSheetL10n.translate("Open %s as events") % script.resource_path.get_file(), open_sheet.bind(script.resource_path)]])


## "Show events" on a node with no script: a sheet is attached to it, or nothing happens.
static func offer_attach(host: Node, node: Node, attach: Callable) -> void:
	_ask(host, EventSheetL10n.translate("Show events"), EventSheetL10n.translate("%s has no script yet.") % node.name,
		[[EventSheetL10n.translate("Attach a sheet"), attach.bind(node)]])


## "Connect Signal" on a node with no script: which sheet answers. `connect_to` is called with the sheet
## and the path from its node to this one; `new_sheet` makes a sheet on this node and then connects.
static func offer_signal_sheet(host: Node, node: Node, connect_to: Callable, new_sheet: Callable) -> void:
	if node.get_script() != null:
		_toast(EventSheetL10n.translate("%s has a script that is not a GDScript file, so it can't be shown as events.") % node.name)
		return
	var doors: Array = []
	var above: Node = host_above(node)
	if above != null:
		var sheet_path: String = (above.get_script() as Script).resource_path
		doors.append([EventSheetL10n.translate("%s, on %s") % [sheet_path.get_file(), above.name],
			connect_to.bind(sheet_path, str(above.get_path_to(node)))])
	doors.append([EventSheetL10n.translate("A new sheet on %s") % node.name, new_sheet.bind(node)])
	_ask(host, EventSheetL10n.translate("Connect Signal"), EventSheetL10n.translate("%s has no sheet yet.") % node.name, doors)


static func _is_gdscript_file(script: Script) -> bool:
	return script != null and script.resource_path.get_extension().to_lower() == "gd" \
		and not script.resource_path.contains("::")


static func _toast(text: String) -> void:
	EditorInterface.get_editor_toaster().push_toast(text, EditorToaster.SEVERITY_WARNING)


# -- The window ---------------------------------------------------------------------------------------


## One small window: a line, the choices as buttons (the first is the main one) and Cancel.
static func _ask(host: Node, title: String, text: String, doors: Array, body: Control = null) -> ConfirmationDialog:
	var old: Node = host.get_node_or_null(WINDOW_NAME)
	if old != null:
		# Perhaps the window whose button is being answered right now: it only gives up its name.
		(old as Window).hide()
		old.name = "%sAnswered" % WINDOW_NAME
		old.queue_free()
	var window: ConfirmationDialog = ConfirmationDialog.new()
	window.name = WINDOW_NAME
	window.title = title
	window.ok_button_text = str(doors[0][0])
	window.confirmed.connect(_take.bind(window, doors[0][1] as Callable))
	window.canceled.connect(window.queue_free)
	for index: int in range(1, doors.size()):
		var button: Button = window.add_button(str(doors[index][0]), false)
		button.pressed.connect(_take.bind(window, doors[index][1] as Callable))
	var column: VBoxContainer = EventSheetPopupUI.form_box()
	var line: Label = Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = EventSheetPalette.scaled_f(360.0)
	column.add_child(line)
	if body != null:
		column.add_child(body)
	window.add_child(column)
	host.add_child(window)
	EventSheetL10n.apply_to(window)
	if window.is_inside_tree():
		EventSheetPopupUI.popup_fitted(window)
		window.get_ok_button().grab_focus()
	return window


## A button's step runs straight from the press, where Godot's own Save and Play run theirs. Saving a scene
## can draw frames of its own, so the window is only let go once the step is over: freed in one of those
## frames, it would go while its button is still being answered.
static func _take(window: ConfirmationDialog, step: Callable) -> void:
	window.hide()
	step.call()
	if is_instance_valid(window):
		window.queue_free()


## For what must wait until another window has closed. Never for a step that saves: a frame drawn from
## inside this signal is a frame inside a frame.
static func _next_frame(step: Callable) -> void:
	(Engine.get_main_loop() as SceneTree).process_frame.connect(step, CONNECT_ONE_SHOT)
