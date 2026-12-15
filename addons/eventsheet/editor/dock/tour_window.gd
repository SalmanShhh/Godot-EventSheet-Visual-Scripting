@tool
class_name EventSheetTourWindow
extends RefCounted

# The optional first-time tour (Tools ▸ Start the Tour…, or the Welcome window's tour button).
#
# A small NON-MODAL window that floats beside the sheet, walking the core loop in 6 steps: read a
# row, add an event, give it a condition, make it act, see the honest GDScript, and where to go
# next. The editor stays fully interactive underneath - each step asks the user to DO the thing in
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
const TOURS_PATH := "res://addons/eventsheet/editor/dock/gdscript_tours.gd"
const READING_DOORS_PATH := "res://addons/eventsheet/editor/interaction/reading_doors.gd"
const DEFAULT_TITLE := "The 2-minute tour"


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
			"task": EventSheetL10n.translate("Click \"Add event\" in the sheet's top-left corner (or the trailing \"+ Add event…\" row) and pick a trigger - try On Ready."),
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
			"task": EventSheetL10n.translate("Double-click the right lane (or press A) and pick Print Message, then type something friendly."),
			"check": func(sheet: EventSheetResource) -> bool: return _sheet_has_action(sheet),
		},
		{
			"title": "See the honest GDScript",
			"body": EventSheetL10n.translate("Your sheet IS a plain Godot script - no runtime, no magic. Clicking a code line jumps to the row that made it, so the sheet and the script always explain each other."),
			"task": EventSheetL10n.translate("Open Menu ▸ View ▸ GDScript Panel and find the line your action just added."),
			"check": Callable(),
		},
		{
			"title": "Make your own data asset",
			"body": EventSheetL10n.translate("Sheets aren't only for gameplay: Sheet > New Data Table… is a small spreadsheet - name what one row is, give each column a kind, type the rows - and Insert writes a data asset whose Inspector is that same table, plus a .tres holding your rows - loot tables, dialogue lines, wave plans. Designers fill rows and save .tres variants; your sheets load them. And Sheet > New Editor Tool… makes one-click editor chores the same way."),
			"task": EventSheetL10n.translate("Peek at Sheet > New Data Table… (Esc closes it without creating anything)."),
			"check": Callable(),
		},
		{
			"title": "You know the loop",
			"body": EventSheetL10n.translate("Events + conditions + actions, compiled to code you can read. From here: Sheet > New From Template opens full starters, Tools > Welcome has the playable showcase, and Add > Variable gives your sheet memory. Take this tour again any time: Tools > Start the Tour. Have fun!"),
			"task": EventSheetL10n.translate("Hit Finish and go make something."),
			"check": Callable(),
		},
	]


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
	_custom_steps = custom_steps
	# A first-timer may start the tour before any sheet exists - hand them a blank practice sheet so
	# every step's gesture actually works (the no-sheet guard would otherwise reject each one).
	if _dock._current_sheet == null:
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
	_done_label = Label.new()
	_done_label.visible = false
	task_box.add_child(_done_label)
	# A step that asks for a line shows it here, in the code font, to be typed and never filled in.
	_code_label = Label.new()
	_code_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if Engine.is_editor_hint() and EventSheetPopupUI.editor_theme() != null and EventSheetPopupUI.editor_theme().has_font("source", "EditorFonts"):
		_code_label.add_theme_font_override("font", EventSheetPopupUI.editor_theme().get_font("source", "EditorFonts"))
	_code_panel = EventSheetPopupUI.panel_section(_code_label)
	_code_panel.visible = false
	task_box.add_child(_code_panel)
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
	_code_label.text = code
	_code_panel.visible = not code.is_empty()
	_show_idea(str(step.get("idea", "")))
	_progress_label.text = "%s   %d / %d" % [progress_dots(_step_index, tour_steps.size()), _step_index + 1, tour_steps.size()]
	_back_button.disabled = _step_index == 0
	_next_button.text = "Finish" if _step_index == tour_steps.size() - 1 else "Next"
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


## Opens a practice tour: its own unsaved practice sheet in a tab of its own, then the tour's steps.
func start_practice(tour_id: String) -> void:
	var tours: Script = load(TOURS_PATH)
	var tour_steps: Array[Dictionary] = tours.steps(tour_id)
	if tour_steps.is_empty():
		return
	_dock.setup(tours.practice_sheet())
	_dock._current_sheet_path = ""
	_dock._dirty = true
	_dock._refresh_title_strip()
	_dock._set_status("The tour opened a practice sheet - Save As… if you want to keep it.")
	start(tour_steps)


## Flips the step to a green "Done!" the moment the asked-for edit exists on the live sheet. Purely
## encouraging feedback - Next never waits for it.
func _poll_current_step() -> void:
	var step: Dictionary = _active_steps()[_step_index]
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
	_window.hide()
