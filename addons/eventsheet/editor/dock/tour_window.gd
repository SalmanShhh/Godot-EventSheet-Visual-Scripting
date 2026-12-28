@tool
class_name EventSheetTourWindow
extends RefCounted

# The optional first-time tour (Tools ▸ Start the Tour…, or the Welcome window's tour button).
#
# A small NON-MODAL window that floats beside the sheet, walking the core loop in 7 steps: read a
# row, add an event, give it a condition, make it act, see the honest GDScript, put it in a scene and
# play it, and where to go next. The editor stays fully interactive underneath - each step asks the user to DO the thing in
# the real UI, and a light poll watches the live sheet so the step flips to "Done!" the moment the
# action lands. Next is NEVER gated on the check (a stuck check must not trap anyone); Skip closes
# the tour instantly. Nothing auto-opens: the tour is invited, not imposed.

var _dock: Control = null
var _window: Window = null
var _title_label: Label = null
var _body_label: Label = null
var _task_label: Label = null
var _done_label: Label = null
var _progress_label: Label = null
var _back_button: Button = null
var _next_button: Button = null
var _poll_timer: Timer = null
var _step_index: int = 0
## The line to type, in the code font, for a step that has one (the practice tours).
var _code_label: Label = null
var _code_panel: Control = null
## What the step teaches: its name in GDScript, the words to search for, and Godot's page for it.
var _idea_label: Label = null
var _idea_link: LinkButton = null
## The practice tour that is open, if one is: {id, folder, written, paths, script_path}. Empty for the
## 2-minute tour and for tours an extension starts.
var _practice: Dictionary = {}
## The folder box of a practice tour's first step, and the buttons of its last.
var _folder_edit: LineEdit = null
var _action_row: HBoxContainer = null
var _open_button: Button = null
var _delete_button: Button = null
var _delete_window: ConfirmationDialog = null
var _script_opened: bool = false
const TOURS_PATH := "res://addons/eventsheet/editor/dock/gdscript_tours.gd"
const READING_DOORS_PATH := "res://addons/eventsheet/editor/interaction/reading_doors.gd"
const DEFAULT_TITLE := "The 2-minute tour"
const KIND_FOLDER := "folder"
const KIND_SCRIPT := "script"


## The tour script: title + body (why it matters) + task (what to do in the REAL UI, named exactly as
## the UI names it) + an optional `check` Callable(sheet) -> bool the poll evaluates to flip the step
## to Done. Static and data-driven so tests pin the content and every check without building a window.
static func steps() -> Array[Dictionary]:
	return [
		{
			"title": "Read a sheet like a sentence",
			"body": EventSheetL10n.translate("Every rule is one row. WHEN the left side is true (the conditions), DO the right side (the actions). Nothing is hidden: the plain GDScript your game ships is always one click away."),
			"task": EventSheetL10n.translate("Look at the sheet: conditions live in the left lane, actions in the right."),
			"check": Callable(),
		},
		{
			"title": "Add your first event",
			"body": EventSheetL10n.translate("An event starts with a trigger - the moment it runs. On Ready fires once when the object is ready; On Process runs every frame."),
			"task": EventSheetL10n.translate("Click \"Add event\" in the sheet's top-left corner (or the trailing \"+ Add event…\" row) and pick a trigger - try On Process."),
			"check": func(sheet: EventSheetResource) -> bool: return _sheet_has_event(sheet),
		},
		{
			"title": "Give it a condition",
			"body": EventSheetL10n.translate("Conditions decide WHEN the row runs this tick. Stack several and ALL must hold; conditions like Every X Seconds even keep their own timer."),
			"task": EventSheetL10n.translate("Select your event and double-click the left lane (or press C). Try Every X Seconds."),
			"check": func(sheet: EventSheetResource) -> bool: return _sheet_has_condition(sheet),
		},
		{
			"title": "Make it DO something",
			"body": EventSheetL10n.translate("Actions are what happens - they run top to bottom whenever the conditions pass."),
			"task": EventSheetL10n.translate("Double-click the right lane (or press A), type print \"Hello!\" with the quotes, and press Enter."),
			"check": func(sheet: EventSheetResource) -> bool: return _sheet_has_action(sheet),
		},
		{
			"title": "See the honest GDScript",
			"body": EventSheetL10n.translate("Your sheet IS a plain Godot script - no runtime, no magic. Clicking a code line jumps to the row that made it, so the sheet and the script always explain each other."),
			"task": EventSheetL10n.translate("Press the Both button above the sheet and find the line your action just added."),
			"check": Callable(),
		},
		{
			"title": EventSheetL10n.translate("Put it in a scene and play"),
			"body": EventSheetL10n.translate("A scene is made of nodes, and a sheet runs when a node wears its script. Run Scene saves the sheet, attaches it to a node if none has it, and plays the scene."),
			"task": EventSheetL10n.translate("Press Ctrl+S and name the sheet, then press Run Scene and choose to attach it, or to make a scene. Close the game window when you have seen your message in Godot's Output panel."),
			"check": func(sheet: EventSheetResource) -> bool: return _sheet_is_on_a_node(sheet),
		},
		{
			"title": "You know the loop",
			"body": EventSheetL10n.translate("Events + conditions + actions, compiled to code you can read. From here: the Start window has full starters, and Add > Variable gives your sheet memory. Take this tour again any time: Tools > Start the Tour. Have fun!"),
			"task": EventSheetL10n.translate("Hit Finish and go make something."),
			"check": Callable(),
		},
	]


## True once a node of the open scene wears the saved sheet's script.
static func _sheet_is_on_a_node(sheet: EventSheetResource) -> bool:
	if sheet == null or sheet.external_source_path.is_empty() or not Engine.is_editor_hint():
		return false
	var root: Node = EditorInterface.get_edited_scene_root()
	return root != null and load("res://addons/eventsheet/editor/attach_and_run.gd").carries(root, sheet.external_source_path)


static func _sheet_has_event(sheet: EventSheetResource) -> bool:
	return _any_event(sheet, func(_event: EventRow) -> bool: return true)


static func _sheet_has_condition(sheet: EventSheetResource) -> bool:
	return _any_event(sheet, func(event: EventRow) -> bool: return not event.conditions.is_empty())


static func _sheet_has_action(sheet: EventSheetResource) -> bool:
	return _any_event(sheet, func(event: EventRow) -> bool: return not event.actions.is_empty())


## True when any event on the sheet passes `test` - events inside groups and sub-events count, so a
## step ticks wherever the reader put the event, not only at the top level.
static func _any_event(sheet: EventSheetResource, test: Callable) -> bool:
	if sheet == null:
		return false
	return _any_event_in(sheet.events, test)


static func _any_event_in(rows: Array, test: Callable) -> bool:
	for entry: Variant in rows:
		if entry is EventGroup:
			var group: EventGroup = entry
			if _any_event_in(group.events if not group.events.is_empty() else group.rows, test):
				return true
		elif entry is EventRow:
			var event: EventRow = entry
			if bool(test.call(event)) or _any_event_in(event.sub_events, test):
				return true
	return false


## The progress as dots: filled up to and including the step on screen, hollow after it.
static func progress_dots(step_index: int, step_count: int) -> String:
	return "●".repeat(step_index + 1) + "○".repeat(maxi(0, step_count - step_index - 1))


func init(dock: Control) -> void:
	_dock = dock


## Custom steps (an extension tour via EventSheets.start_tour); empty = the built-in tour.
var _custom_steps: Array[Dictionary] = []


func _active_steps() -> Array[Dictionary]:
	return _custom_steps if not _custom_steps.is_empty() else steps()


func start(custom_steps: Array[Dictionary] = []) -> void:
	_practice = {}
	_begin(custom_steps, true)


func _begin(custom_steps: Array[Dictionary], hand_over_a_sheet: bool) -> void:
	_custom_steps = custom_steps
	# A first-timer may start the tour before any sheet exists - hand them a blank practice sheet so
	# every step's gesture actually works (the no-sheet guard would otherwise reject each one).
	if _dock._current_sheet == null and hand_over_a_sheet:
		_dock.setup(EventSheetStarterTemplates.build_starter(0))
		_dock._current_sheet_path = ""
		_dock._dirty = true
		_dock._refresh_title_strip()
		_dock._set_status("The tour opened a practice sheet - Save As… if you want to keep it.")
	if _window == null:
		_build()
	_step_index = 0
	_show_step()
	if _window.visible:
		# Already on screen (a tour started over another): the watcher must still be running.
		_poll_timer.start()
		return
	# Float at the dock's top-right so the sheet (where the doing happens) stays clear. Clamped left
	# to the dock edge for narrow (or not-yet-laid-out) docks.
	if _dock.is_inside_tree():
		EventSheetWindowPlacement.show_at(_window, Vector2i(_dock.get_screen_position()) + Vector2i(maxi(16, int(_dock.size.x) - 460), 72))
	else:
		_window.show()
	_poll_timer.start()


func _build() -> void:
	_window = Window.new()
	_window.title = "The 2-minute tour"
	_window.wrap_controls = true
	_window.unresizable = true
	_window.always_on_top = false
	_window.transient = false
	_window.exclusive = false
	_window.close_requested.connect(_finish)
	var box: VBoxContainer = EventSheetPopupUI.form_box()
	box.custom_minimum_size = Vector2(420.0, 0.0)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(17))
	box.add_child(_title_label)
	_body_label = EventSheetPopupUI.hint_label("", 420.0)
	box.add_child(_body_label)
	var task_box: VBoxContainer = EventSheetPopupUI.form_box()
	_task_label = Label.new()
	_task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task_label.custom_minimum_size = Vector2(400.0, 0.0)
	task_box.add_child(_task_label)
	# A step that asks for a line shows it here, in the code font, to be typed and never filled in.
	_code_label = Label.new()
	_code_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if Engine.is_editor_hint() and EventSheetPopupUI.editor_theme() != null and EventSheetPopupUI.editor_theme().has_font("source", "EditorFonts"):
		_code_label.add_theme_font_override("font", EventSheetPopupUI.editor_theme().get_font("source", "EditorFonts"))
	_code_panel = EventSheetPopupUI.panel_section(_code_label)
	_code_panel.visible = false
	task_box.add_child(_code_panel)
	_done_label = Label.new()
	_done_label.visible = false
	task_box.add_child(_done_label)
	# The first step of a practice tour names the folder the practice game goes in.
	_folder_edit = LineEdit.new()
	_folder_edit.visible = false
	_folder_edit.tooltip_text = EventSheetL10n.translate("The folder of this project the practice game is written to when you press Start.")
	_folder_edit.text_changed.connect(func(_text: String) -> void: _show_folder_problem())
	task_box.add_child(_folder_edit)
	# The last step opens the script it made, and can take the game away again.
	_action_row = HBoxContainer.new()
	_action_row.visible = false
	_open_button = Button.new()
	_open_button.text = EventSheetL10n.translate("Open the script")
	_open_button.tooltip_text = EventSheetL10n.translate("Shows the practice script in Godot's script editor, read only.")
	_open_button.pressed.connect(_open_script)
	_action_row.add_child(_open_button)
	_delete_button = Button.new()
	_delete_button.text = EventSheetL10n.translate("Delete the practice game")
	_delete_button.tooltip_text = EventSheetL10n.translate("Asks first, then takes away the files this tour wrote.")
	_delete_button.pressed.connect(_ask_delete)
	_action_row.add_child(_delete_button)
	task_box.add_child(_action_row)
	task_box.move_child(_done_label, task_box.get_child_count() - 1)
	box.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Try it"), task_box))
	_idea_label = EventSheetPopupUI.hint_label("", 420.0)
	_idea_label.visible = false
	box.add_child(_idea_label)
	_idea_link = LinkButton.new()
	_idea_link.visible = false
	box.add_child(_idea_link)
	# Back on the left of the foot; the progress, Skip tour and Next on the right.
	var buttons: HBoxContainer = HBoxContainer.new()
	_back_button = Button.new()
	_back_button.text = "Back"
	_back_button.pressed.connect(func() -> void:
		if _step_index > 0:
			_step_index -= 1
			_show_step())
	buttons.add_child(_back_button)
	_progress_label = Label.new()
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	buttons.add_child(_progress_label)
	var skip_button: Button = Button.new()
	skip_button.text = "Skip tour"
	skip_button.flat = true
	skip_button.pressed.connect(_finish)
	buttons.add_child(skip_button)
	_next_button = Button.new()
	_next_button.pressed.connect(func() -> void:
		if _step_index >= _active_steps().size() - 1:
			_finish()
		elif str(_active_steps()[_step_index].get("kind", "")) == KIND_FOLDER and not _started():
			# Start: the practice game is written now, and only now.
			if _start_practice_game():
				_step_index += 1
				_show_step()
		else:
			_step_index += 1
			_show_step())
	buttons.add_child(_next_button)
	box.add_child(buttons)
	_window.add_child(EventSheetPopupUI.window_body(box))
	# The live "did they do it?" watcher - cheap, and only while the tour is open.
	_poll_timer = Timer.new()
	_poll_timer.wait_time = 0.5
	_poll_timer.timeout.connect(_poll_current_step)
	_window.add_child(_poll_timer)
	_dock.add_child(_window)


func _show_step() -> void:
	var tour_steps: Array[Dictionary] = _active_steps()
	var step: Dictionary = tour_steps[_step_index]
	_title_label.text = str(step["title"])
	_body_label.text = str(step["body"])
	_task_label.text = str(step["task"])
	_window.title = str(step.get("tour", DEFAULT_TITLE))
	_done_label.visible = false
	var code: String = str(step.get("code", ""))
	_code_label.text = code.replace("\t", "    ")
	_code_panel.visible = not code.is_empty()
	_show_idea(str(step.get("idea", "")))
	var kind: String = str(step.get("kind", ""))
	_folder_edit.visible = kind == KIND_FOLDER
	_action_row.visible = kind == KIND_SCRIPT and not _practice.is_empty()
	if kind == KIND_FOLDER:
		_folder_edit.text = str(_practice.get("folder", ""))
		_folder_edit.editable = not _started()
		_show_folder_problem()
	_progress_label.text = "%s   %d / %d" % [progress_dots(_step_index, tour_steps.size()), _step_index + 1, tour_steps.size()]
	_back_button.disabled = _step_index == 0
	_next_button.text = "Finish" if _step_index == tour_steps.size() - 1 else "Next"
	if kind == KIND_FOLDER and not _started():
		_next_button.text = EventSheetL10n.translate("Start")
	_poll_current_step()
	if _window.visible:
		_window.child_controls_changed()


## The idea a step teaches, in the three lines every page gives one: what it is called, what to
## search for, and a link to the page in Godot's documentation.
func _show_idea(idea_id: String) -> void:
	var door: Script = load(READING_DOORS_PATH).idea_names() if not idea_id.is_empty() else null
	var lines: PackedStringArray = door.lines(idea_id) if door != null else PackedStringArray()
	_idea_label.visible = not lines.is_empty()
	_idea_link.visible = not lines.is_empty()
	if lines.is_empty():
		return
	_idea_label.text = "%s  ·  %s" % [lines[0], lines[1]]
	_idea_link.text = lines[2]
	_idea_link.uri = str(door.url(idea_id))
	_idea_link.tooltip_text = _idea_link.uri


## Opens a practice tour at its first step, which names the folder for the practice game. Nothing is
## written and no sheet is opened until the reader presses Start there.
func start_practice(tour_id: String) -> void:
	var tours: Script = load(TOURS_PATH)
	var tour_steps: Array[Dictionary] = tours.steps(tour_id)
	if tour_steps.is_empty():
		return
	_practice = {"id": tour_id, "folder": str(tours.DEFAULT_FOLDER) + "/", "written": false, "paths": PackedStringArray(), "script_path": ""}
	_script_opened = false
	_begin(tour_steps, false)


func _started() -> bool:
	return bool(_practice.get("written", false))


func _show_folder_problem() -> void:
	if _folder_edit == null or not _folder_edit.visible or _started():
		return
	var problem: String = str(load(TOURS_PATH).folder_problem(_folder_edit.text))
	_done_label.visible = not problem.is_empty()
	_done_label.text = problem
	if not problem.is_empty():
		_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))


## Start: writes the practice game into the folder named (never over a file that is there), opens its
## script as a sheet of its own and says where it went. False, with the reason on the step, when it
## could not.
func _start_practice_game() -> bool:
	var made: Dictionary = load(TOURS_PATH).write_game(_folder_edit.text)
	if not bool(made.get("ok", false)):
		_done_label.text = str(made.get("said", ""))
		_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
		_done_label.visible = true
		return false
	_practice["folder"] = _folder_edit.text
	_practice["written"] = true
	_practice["paths"] = made["paths"]
	_practice["script_path"] = str(made["script_path"])
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var filesystem: Object = Engine.get_singleton("EditorInterface").call("get_resource_filesystem")
		if filesystem != null:
			load("res://addons/eventsheet/editor/project_reading.gd").scan_when_over()
	_dock.open_new_sheet(str(made["script_path"]))
	_dock._set_status(EventSheetL10n.translate("The practice game is in %s.") % _folder_edit.text.strip_edges().rstrip("/") + load("res://addons/eventsheet/editor/project_reading.gd").tail())
	return true


## The last step's Open the script: saves the sheet the reader built (it IS the practice script), then
## shows that script in Godot's script editor with its text locked.
func _open_script() -> void:
	var path: String = str(_practice.get("script_path", ""))
	if path.is_empty():
		return
	if _dock._current_sheet != null and _dock._current_sheet.external_source_path == path and _dock._dirty:
		_dock._sheet_io._save_backed_sheet()
	var script: Resource = load(path)
	if not (script is Script) or not bool(_dock._preview_glue._edit_script_in_godot(script as Script)):
		return
	_script_opened = true
	_lock_script_editor()
	_poll_current_step()


## Makes the script editor's current text read only: it is there to be looked at.
func _lock_script_editor() -> void:
	if not Engine.has_singleton("EditorInterface"):
		return
	var script_editor: Object = Engine.get_singleton("EditorInterface").call("get_script_editor")
	var current: Object = script_editor.call("get_current_editor") if script_editor != null else null
	var base: Object = current.call("get_base_editor") if current != null else null
	if base is TextEdit:
		(base as TextEdit).editable = false


## Delete the practice game: asks first, says exactly what goes.
func _ask_delete() -> void:
	var paths: PackedStringArray = _practice.get("paths", PackedStringArray())
	if paths.is_empty():
		return
	if _delete_window == null:
		var made: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Delete the practice game"), Vector2i(EventSheetPalette.scaled(420), 0), _dock,
			EventSheetL10n.translate("Delete"), _delete_game, true)
		_delete_window = made["window"]
		_delete_window.set_meta("said", EventSheetPopupUI.hint_label("", 400.0))
		(made["box"] as VBoxContainer).add_child(_delete_window.get_meta("said"))
	(_delete_window.get_meta("said") as Label).text = EventSheetL10n.translate("This takes away the files the tour wrote:") + "\n" + "\n".join(paths) \
		+ "\n" + EventSheetL10n.translate("It cannot be undone. Nothing else in your project is touched.")
	EventSheetWindowPlacement.popup_centered(_delete_window)


func _delete_game() -> void:
	var paths: PackedStringArray = _practice.get("paths", PackedStringArray())
	var script_path: String = str(_practice.get("script_path", ""))
	for index: int in range(_dock._open_tabs.size() - 1, -1, -1):
		var tab_sheet: EventSheetResource = _dock._open_tabs[index].get("sheet")
		if tab_sheet != null and tab_sheet.external_source_path == script_path:
			_dock._close_tab(index)
	var gone: int = int(load(TOURS_PATH).remove_game(paths))
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var filesystem: Object = Engine.get_singleton("EditorInterface").call("get_resource_filesystem")
		if filesystem != null:
			load("res://addons/eventsheet/editor/project_reading.gd").scan_when_over()
	_practice["paths"] = PackedStringArray()
	_action_row.visible = false
	_practice["deleted"] = EventSheetL10n.counted("1 file was deleted.", "%d files were deleted.", gone)
	_done_label.text = str(_practice["deleted"])
	_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
	_done_label.visible = true
	_dock._set_status(_done_label.text)


## Flips the step to a green "Done!" the moment the asked-for edit exists on the live sheet. Purely
## encouraging feedback - Next never waits for it.
func _poll_current_step() -> void:
	var step: Dictionary = _active_steps()[_step_index]
	var kind: String = str(step.get("kind", ""))
	if kind == KIND_FOLDER:
		if _started():
			_done_label.text = EventSheetL10n.translate("✓ The practice game is in %s") % str(_practice.get("folder", "")).strip_edges().rstrip("/")
			_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
			_done_label.visible = true
		return
	if kind == KIND_SCRIPT:
		if _practice.has("deleted"):
			return
		if _script_opened:
			_done_label.text = EventSheetL10n.translate("✓ Opened, read only: %s") % str(step.get("found", ""))
			_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
			_done_label.visible = true
		return
	var check: Callable = step["check"]
	if not check.is_valid():
		return
	if bool(check.call(_dock._current_sheet)):
		var found: String = str(step.get("found", ""))
		_done_label.text = EventSheetL10n.translate("✓ Found in the compiled sheet: %s") % found if not found.is_empty() \
			else "✓ Done - nice! Hit Next."
		_done_label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
		_done_label.visible = true


func _finish() -> void:
	_poll_timer.stop()
	_practice = {}
	_window.hide()
