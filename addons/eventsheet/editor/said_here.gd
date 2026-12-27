# Godot EventSheets - a failure said where it happened.
#
# The bottom line is a corner nobody is looking at. A failure of something the reader just pressed
# (the quick add box, Run, Save, paste, a drop, attaching a script) opens beside what was pressed
# instead: whole, wrapped, and with its next step as a button when there is one. It stays until the
# reader does something else - a press somewhere else, a key, Esc. It never takes the focus, so the
# box that caused it can be typed in straight away; Tab reaches its buttons.
#
# An operation says where it was asked for by holding the object `here` returns for as long as it
# runs; whatever it reports as an error meanwhile is said there. Loaded by path, so the first open
# of the editor does not compile it.
@tool
extends PanelContainer

const THIS_PATH := "res://addons/eventsheet/editor/said_here.gd"
const READABLE_INK_PATH := "res://addons/eventsheet/theme/readable_ink.gd"
const AUTHOR_ACTIONS_PATH := "res://addons/eventsheet/editor/dock/author_actions.gd"
const ROW_SEARCH_PATH := "res://addons/eventsheet/editor/row_search.gd"
const NODE_NAME := "EventSheetSaidHere"
const PLACE_META := "eventsheet_said_here"
const WIDTH := 380.0
const NEAREST_ROWS := 2

const AT_QUICK_ADD := "quick_add"
const AT_RUN := "run"
const AT_SAVE := "save"
const AT_MENU := "menu"
const AT_ROW := "row"
const AT_POINTER := "pointer"

var _anchor: Rect2 = Rect2()
var _pressed: Control = null
var _pressed_focus_next: NodePath = NodePath()


## Held by an operation for as long as it runs; freed with the operation's last line.
class Held:
	extends RefCounted
	var dock: Node = null


	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and is_instance_valid(dock):
			dock.remove_meta(PLACE_META)


## Until the returned object is let go, an error the dock reports is said at `place`. `from` is the dock
## or anything inside it. The outermost operation wins: a save made by Run is Run's to report.
static func here(from: Node, place: String) -> RefCounted:
	var held: Held = Held.new()
	var dock: Node = from
	while dock != null and not dock.has_method("open_behaviour_library"):
		dock = dock.get_parent()
	if dock != null and not dock.has_meta(PLACE_META):
		dock.set_meta(PLACE_META, place)
		held.dock = dock
	return held


## The dock's error, said where the running operation was asked for. False when no operation says where,
## or the dock is not on screen: the bottom line says it then.
static func took(dock: Control, text: String) -> bool:
	return dock.has_meta(PLACE_META) and say(dock, str(dock.get_meta(PLACE_META)), text) != null


## The bottom line wraps a failure instead of cutting it off; ordinary news stays one line.
static func fit_line(label: Label, is_error: bool) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_error else TextServer.AUTOWRAP_OFF
	label.clip_text = not is_error
	label.max_lines_visible = 3 if is_error else -1


## The message itself. `doors` are its next steps, as [words, Callable]. Returns null, having shown
## nothing, when the dock is not on screen.
static func say(dock: Control, place: String, text: String, doors: Array = []) -> PanelContainer:
	if dock == null or not dock.is_inside_tree() or not dock.is_visible_in_tree():
		return null
	var old: Node = dock.get_node_or_null(NODE_NAME)
	if old != null:
		old.call("close")
	var panel: PanelContainer = load(THIS_PATH).new()
	panel.name = NODE_NAME
	panel.call("_build", dock, place, text, doors)
	# The line at the bottom keeps short news; an older one must not read as this failure's answer.
	var line: Label = dock.get("_status_label") as Label
	if line != null:
		line.text = ""
		line.tooltip_text = ""
	return panel


## Quick add found no row: said at the box, with the rows nearest to the words and the whole search.
static func quick_add_missed(dock: Control, query: String) -> bool:
	if dock == null or not dock.is_inside_tree() or not dock.is_visible_in_tree():
		return false
	var doors: Array = []
	for definition: ACEDefinition in _nearest(dock, query):
		var words: String = definition.display_name if definition.category.is_empty() \
			else "%s · %s" % [definition.category, definition.display_name]
		doors.append([words, _add_row.bind(dock, definition)])
	var say_this: String = EventSheetL10n.translate("Nothing is called “%s”.") % query
	if not doors.is_empty():
		say_this = "%s\n%s" % [say_this, EventSheetL10n.translate("The nearest rows:")]
	doors.append([EventSheetL10n.translate("Search every row"), _search_every_row.bind(dock, query)])
	return say(dock, AT_QUICK_ADD, say_this, doors) != null


## Quick add named a row of a behaviour the project has not added yet: the door adds it.
static func library_missed(dock: Control, pack: Dictionary, text: String) -> bool:
	return say(dock, AT_QUICK_ADD, text, [[EventSheetL10n.translate("Add behaviour…"),
		func() -> void: dock.call("open_behaviour_library", str(pack.get("dir", "")))]]) != null


static func _nearest(dock: Control, query: String) -> Array[ACEDefinition]:
	var registry: EventSheetACERegistry = dock.get("_ace_registry") as EventSheetACERegistry
	var found: Array[ACEDefinition] = []
	if registry == null:
		return found
	var offered: GDScript = load(AUTHOR_ACTIONS_PATH)
	var scored: Array = []
	var order: int = 0
	for definition: ACEDefinition in registry.get_all_definitions():
		var score: int = EventSheetQuickAdd.loose_score(query, definition.display_name, definition.category)
		order += 1
		if score > 0 and _shares_a_word(query, definition) and offered._offered(definition):
			scored.append([score, order, definition])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for entry: Array in scored.slice(0, NEAREST_ROWS):
		found.append(entry[2])
	return found


## True when a typed word starts a word of the row's name or of what it is listed under. Letters found
## inside another word ("dies" in "Bodies") offer a row nobody would call near.
static func _shares_a_word(query: String, definition: ACEDefinition) -> bool:
	var small: Array = load(ROW_SEARCH_PATH).Words.SMALL_WORDS["en"]
	var named: String = " %s %s" % [definition.display_name.to_lower(), definition.category.to_lower()]
	for word: String in query.to_lower().split(" ", false):
		if word.length() > 2 and not small.has(word) \
				and named.contains(" " + word):
			return true
	return false


## One of the nearest rows, pressed: added the way the box itself adds a row, refusals included.
static func _add_row(dock: Control, definition: ACEDefinition) -> void:
	if not bool(dock.call("_ensure_sheet_for_editing")):
		return
	var held: RefCounted = here(dock, AT_QUICK_ADD)
	var refused: String = dock.get("_author_actions").why_not_added(definition, {}, definition.display_name)
	if not refused.is_empty():
		dock.call("_set_status", refused, true)
		return
	var selected: Resource = dock.call("_active_view").get_selected_context().get("source_resource", null)
	var mode: String = "new_condition_event"
	if definition.ace_type == ACEDefinition.ACEType.ACTION:
		mode = "append_action" if selected is EventRow else ""
	dock.get("_ace_apply")._apply_ace_definition(definition, {},
		{"mode": mode, "selected_resource": selected, "must_parse": true})
	var box: LineEdit = dock.get("_quick_add_edit") as LineEdit
	if box != null and not bool(dock.get("_last_edit_refused")):
		box.clear()


static func _search_every_row(dock: Control, query: String) -> void:
	var selected: Resource = dock.call("_active_view").get_selected_context().get("source_resource", null)
	dock.get("_ace_picker").open("append_action" if selected is EventRow else "new_event", false, selected,
		{"search_seed": query})


func close() -> void:
	_leave()
	queue_free()


## Off the screen, and the focus back where it was.
func _leave() -> void:
	if is_instance_valid(_pressed):
		_pressed.focus_next = _pressed_focus_next
		if is_inside_tree() and get_viewport().gui_get_focus_owner() != null \
				and is_ancestor_of(get_viewport().gui_get_focus_owner()) and _pressed.is_visible_in_tree():
			_pressed.grab_focus()
	if get_parent() != null:
		get_parent().remove_child(self)


func _build(dock: Control, place: String, text: String, doors: Array) -> void:
	var scale_by: float = EventSheetPalette.scaled_f(1.0)
	var width: float = minf(WIDTH * scale_by, dock.get_viewport_rect().size.x - 40.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(6 * scale_by))
	add_child(column)
	var label: Label = Label.new()
	label.name = "Words"
	label.text = "⚠  %s" % text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	label.set("accessibility_live", DisplayServer.LIVE_POLITE)
	column.add_child(label)
	var first: Button = null
	for door: Array in doors:
		var button: Button = Button.new()
		button.text = str(door[0])
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.clip_text = false
		button.pressed.connect(_pick.bind(door[1] as Callable))
		column.add_child(button)
		if first == null:
			first = button
	_pressed = _control_at(dock, place)
	_anchor = _rect_at(dock, place, _pressed)
	dock.add_child(self)
	top_level = true
	add_theme_stylebox_override("panel", get_theme_stylebox("panel", "TooltipPanel"))
	load(READABLE_INK_PATH).paint_label(label, EventSheetActiveTheme.chrome().status_error_color)
	if first != null and is_instance_valid(_pressed) and _pressed.focus_mode != Control.FOCUS_NONE:
		_pressed_focus_next = _pressed.focus_next
		_pressed.focus_next = _pressed.get_path_to(first)
		first.focus_previous = first.get_path_to(_pressed)
	resized.connect(_place)
	minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)
	dock.visibility_changed.connect(close, CONNECT_ONE_SHOT)
	reset_size.call_deferred()
	_place.call_deferred()


## The step can play or save a scene, which draws frames of its own: a message freed in one of those would
## go while its button is still being answered, and Godot crashes on that. So it is freed after the step.
func _pick(step: Callable) -> void:
	_leave()
	step.call()
	queue_free()


static func _control_at(dock: Control, place: String) -> Control:
	var bar: Object = dock.get("_menu_bar")
	var control: Control = null
	match place:
		AT_QUICK_ADD:
			control = dock.get("_quick_add_edit") as Control
		AT_RUN:
			control = bar.play_button().face() if bar != null and bar.play_button() != null else null
		AT_SAVE:
			control = bar.get("_save_button") as Control if bar != null else null
		AT_MENU:
			control = bar.get("_menu_button") as Control if bar != null else null
	return control if control != null and control.is_visible_in_tree() else null


## Where the message hangs from: the control pressed, the selected row, or the pointer.
static func _rect_at(dock: Control, place: String, control: Control) -> Rect2:
	if control != null:
		return control.get_global_rect()
	var view: Control = dock.call("_active_view") as Control
	if place == AT_ROW and view != null and view.is_visible_in_tree():
		var index: int = int(view.get("_selected_row_index"))
		if index < 0:
			# Nothing selected: the top of the sheet, which the keyboard paste was aimed at.
			return view.get_global_transform() * Rect2(40.0, 0.0, 1.0, 1.0)
		var zoom: float = float(view.get("_zoom_factor"))
		var metrics: Object = view.get("_row_metrics_helper")
		return view.get_global_transform() * Rect2(40.0, metrics.row_top(index) * zoom, 1.0, metrics.row_height(index) * zoom)
	return Rect2(dock.get_global_mouse_position(), Vector2(1.0, 12.0))


## Under what was pressed, or over it when there is no room under it, and never off the window.
func _place() -> void:
	if not is_inside_tree():
		return
	var room: Vector2 = get_viewport_rect().size
	var at: Vector2 = Vector2(_anchor.position.x, _anchor.end.y + 4.0)
	if at.y + size.y > room.y - 8.0:
		at.y = _anchor.position.y - size.y - 4.0
	global_position = Vector2(clampf(at.x, 8.0, maxf(room.x - size.x - 8.0, 8.0)),
		clampf(at.y, 8.0, maxf(room.y - size.y - 8.0, 8.0)))


## Anything else the reader does puts the message away.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not get_global_rect().has_point((event as InputEventMouseButton).position):
			close()
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
		return
	if key.keycode in [KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused) \
			and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return
	close()


## Paints the words `dock` shows after something went wrong: the bar after a game error with its dot, and
## the status line while it holds an error. Called when they are said and after a switch of the editor theme.
static func paint_error_words(dock: Control) -> void:
	var ink: Script = load(READABLE_INK_PATH)
	var sentence: Label = dock.get("_runtime_error_label")
	if sentence != null:
		for part: Node in sentence.get_parent().get_children():
			if part is Label:
				ink.paint_label(part, EventSheetActiveTheme.reading().runtime_error_color)
	var status: Label = dock.get("_status_label")
	if status != null and status.text.begins_with("\u26a0"):
		ink.paint_label(status, EventSheetActiveTheme.chrome().status_error_color)
