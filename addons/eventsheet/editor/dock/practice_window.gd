@tool
class_name EventSheetPracticeWindow
extends RefCounted

# Right-click an event > Write this event in GDScript...: a practice window on one of the reader's
# own events. The event stays on screen as the words the sheet uses; the GDScript it writes is hidden
# until it is asked for. The reader types the lines they think it is and presses Check, and the
# plugin reads those lines back with the importer that opens .gd files and says what is the same
# and what differs, in plain words, with the name of the idea and a link to Godot's page for it.
#
# Nothing on the sheet changes from Check. "Use my code" is the only button that edits it, and it
# is one undo step. The window is opened by the reader and closed by the reader.

const COMPLETIONS_PATH := "res://addons/eventsheet/editor/autocomplete/completion_sources.gd"
const READING_DOORS_PATH := "res://addons/eventsheet/editor/interaction/reading_doors.gd"
const CHECK_PATH := "res://addons/eventsheet/editor/interaction/practice_check.gd"

var _dock: Control = null
var _window: Window = null
## The event drawn as the sheet draws it: a read-only canvas holding a copy of it, never the sheet's own.
var _rows_view: EventSheetViewport = null
var _title_hint: Label = null
var _code: CodeEdit = null
var _result_box: VBoxContainer = null
var _foot_note: Label = null
var _use_button: Button = null
var _next_button: Button = null
var _close_button: Button = null
var _hint_buttons: Array[Button] = []
var _event_uid: String = ""
var _event_number: int = 0
var _last_verdict: String = ""


func init(dock: Control) -> void:
	_dock = dock


## The event the window practises is named by its uid, so an edit elsewhere (which replaces every
## resource with a copy) never leaves the window holding a stale one.
func open_for(event: EventRow, event_number: int) -> void:
	if event == null or _dock._current_sheet == null:
		return
	if not bool(load(CHECK_PATH).can_practise(_dock._current_sheet, event)):
		_dock._set_status(EventSheetL10n.translate("This event has no lines of its own to practise on."), true)
		return
	_event_uid = event.event_uid
	_event_number = event_number
	if _window == null:
		_build()
	_fill_for_event()
	if _window.visible:
		return
	if _dock.is_inside_tree():
		EventSheetWindowPlacement.show_at(_window, Vector2i(_dock.get_screen_position()) + Vector2i(maxi(16, int(_dock.size.x) - 1160), 72))
	else:
		_window.show()
	_code.grab_focus()


func _live_event() -> EventRow:
	return EventSheetPracticeCheck.find_event(_dock._current_sheet.events, _event_uid) if _dock._current_sheet != null and not _event_uid.is_empty() else null


func _build() -> void:
	_window = Window.new()
	_window.title = EventSheetL10n.translate("Write this event in GDScript")
	_window.wrap_controls = true
	_window.min_size = Vector2i(EventSheetPalette.scaled(1160), EventSheetPalette.scaled(380))
	_window.always_on_top = false
	_window.transient = false
	_window.exclusive = false
	_window.close_requested.connect(close)
	var box: VBoxContainer = EventSheetPopupUI.form_box()
	box.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(1140.0), 0.0)
	# Two columns: the event as the sheet says it, and the place to write it.
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	var left: VBoxContainer = EventSheetPopupUI.form_box()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	# The event is drawn by the sheet's own canvas in figure mode (sized to its rows, nothing to edit).
	_rows_view = EventSheetViewport.new()
	_rows_view.set_figure_mode(true)
	_rows_view.set_ace_registry(_dock._ace_registry)
	var frame: ScrollContainer = ScrollContainer.new()
	frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	frame.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	frame.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(560.0), EventSheetPalette.scaled_f(60.0))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_rows_view)
	# The rows wrap into the room the card has, as the same rows do in a sheet that narrow.
	frame.resized.connect(func() -> void: _rows_view.set_figure_max_width(maxf(frame.size.x - 6.0, 200.0)))
	# ...and the card is as tall as the rows are, up to a ceiling past which they scroll.
	_rows_view.minimum_size_changed.connect(func() -> void:
		frame.custom_minimum_size.y = clampf(_rows_view.custom_minimum_size.y + 10.0, EventSheetPalette.scaled_f(60.0), EventSheetPalette.scaled_f(230.0)))
	left.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Your event"), frame))
	_title_hint = EventSheetPopupUI.hint_label(EventSheetL10n.translate("Hidden until you ask: the GDScript this event writes."), 300.0)
	left.add_child(_title_hint)
	columns.add_child(left)
	var right: VBoxContainer = EventSheetPopupUI.form_box()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	_code = CodeEdit.new()
	_code.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(340.0), EventSheetPalette.scaled_f(130.0))
	_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code.gutters_draw_line_numbers = true
	_code.indent_use_spaces = false
	_code.indent_automatic = true
	_code.code_completion_enabled = true
	_code.placeholder_text = EventSheetL10n.translate("Type the lines this event writes...")
	if Engine.is_editor_hint() and ClassDB.class_exists("GDScriptSyntaxHighlighter"):
		_code.syntax_highlighter = ClassDB.instantiate("GDScriptSyntaxHighlighter")
	EventSheetPopupUI.configure_code_editor(_code)
	if Engine.is_editor_hint():
		_dock._code_panel_glue.apply_editor_code_settings(_code)
	_code.minimap_draw = false
	_code.code_completion_requested.connect(_populate_completion)
	# The lines open at their start; only the caret may scroll them sideways, as in Godot's own code editor.
	_code.resized.connect(_keep_start_in_view)
	right.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Your GDScript"), _code))
	var hints: HBoxContainer = HBoxContainer.new()
	hints.add_theme_constant_override("separation", 6)
	for hint: Array in [
		[EventSheetL10n.translate("Hint: name it"), EventSheetL10n.translate("Says what kind of statement this event is, without giving the line.")],
		[EventSheetL10n.translate("Hint: first line"), EventSheetL10n.translate("Shows the first line of what the event writes.")],
		[EventSheetL10n.translate("Show the answer"), EventSheetL10n.translate("Shows everything the event writes.")]]:
		var hint_button: Button = Button.new()
		hint_button.text = str(hint[0])
		hint_button.tooltip_text = str(hint[1])
		hint_button.pressed.connect(_show_hint.bind(_hint_buttons.size()))
		hints.add_child(hint_button)
		_hint_buttons.append(hint_button)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hints.add_child(spacer)
	var check_button: Button = Button.new()
	check_button.text = EventSheetL10n.translate("Check")
	check_button.tooltip_text = EventSheetL10n.translate("Read your lines the way a .gd file is read and compare them with the event. Nothing on the sheet changes.")
	check_button.pressed.connect(check)
	hints.add_child(check_button)
	right.add_child(hints)
	columns.add_child(right)
	box.add_child(columns)
	_result_box = EventSheetPopupUI.form_box()
	box.add_child(EventSheetPopupUI.panel_section(_result_box))
	var foot: HBoxContainer = HBoxContainer.new()
	_foot_note = EventSheetPopupUI.hint_label("", 340.0)
	_foot_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_foot_note)
	_use_button = Button.new()
	_use_button.text = EventSheetL10n.translate("Use my code anyway")
	_use_button.tooltip_text = EventSheetL10n.translate("Turn your lines into the event's rows (or a GDScript block where no row fits). One undo step.")
	_use_button.pressed.connect(use_my_code)
	foot.add_child(_use_button)
	_close_button = Button.new()
	_close_button.text = EventSheetL10n.translate("Close")
	_close_button.pressed.connect(close)
	foot.add_child(_close_button)
	_next_button = Button.new()
	_next_button.text = EventSheetL10n.translate("Next event")
	_next_button.pressed.connect(next_event)
	foot.add_child(_next_button)
	box.add_child(foot)
	_window.add_child(EventSheetPopupUI.window_body(box))
	_dock.add_child(_window)


## Brings the lines back to their start unless the caret itself is out of view to the right.
func _keep_start_in_view() -> void:
	if _code == null:
		return
	_code.scroll_horizontal = 0
	_code.adjust_viewport_to_caret()


func _fill_for_event() -> void:
	var event: EventRow = _live_event()
	_window.title = EventSheetL10n.translate("Write event %d in GDScript") % _event_number if _event_number > 0 \
		else EventSheetL10n.translate("Write this event in GDScript")
	_draw_event(event)
	_code.text = ""
	_keep_start_in_view()
	_last_verdict = ""
	for button: Button in _hint_buttons:
		button.disabled = false
	_set_result(PackedStringArray([EventSheetL10n.translate("Type the lines you think this event writes, then press Check.")]), "")
	_refresh_buttons()


## Draws a copy of the event, on a sheet of its own that is read only, with the sheet's look and host.
func _draw_event(event: EventRow) -> void:
	if event == null or _rows_view == null:
		return
	var live: EventSheetResource = _dock._current_sheet
	var shown: EventSheetResource = EventSheetResource.new()
	shown.host_class = live.host_class
	shown.variables = live.variables.duplicate()
	shown.editor_style = live.editor_style
	shown.events = [event.duplicate(true)]
	# The copy sits alone on a sheet of its own, which would number it 1; it wears the number the
	# real sheet gives it, the one the window's title and the margin of the sheet say.
	_rows_view.event_number_base = _event_number
	_rows_view.set_sheet(shown)


## The event as the sheet says it, one condition or action to a line - the sheet's own words, so this
## window never spells a row a second way.
func event_words(event: EventRow) -> String:
	if event == null:
		return ""
	var view: Variant = _dock._active_view()
	if view == null:
		return ""
	var found: Dictionary = view.rows_for_resources([event])
	var rows: Array = found.get("rows", [])
	if rows.is_empty():
		return ""
	view.ensure_words_in(rows)
	# The first row is the event itself; its lanes are listed condition by condition and action by action.
	var lines: PackedStringArray = EventSheetTextListing.lines_for_rows([rows[0]], false, int(found.get("indent", 0)))
	return "\n".join(lines)


func _set_result(lines: PackedStringArray, link_id: String, tone: String = "") -> void:
	for child: Node in _result_box.get_children():
		_result_box.remove_child(child)
		child.queue_free()
	for index: int in range(lines.size()):
		var label: Label = Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(1100.0), 0.0)
		label.text = lines[index]
		if index == 0 and not tone.is_empty():
			label.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(tone))
		_result_box.add_child(label)
	if not link_id.is_empty():
		var door: Script = load(READING_DOORS_PATH).idea_names()
		var idea_lines: PackedStringArray = door.lines(link_id)
		if not idea_lines.is_empty():
			var words: Label = Label.new()
			words.text = "%s  ·  %s" % [idea_lines[0], idea_lines[1]]
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(1100.0), 0.0)
			words.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
			_result_box.add_child(words)
			var link: LinkButton = LinkButton.new()
			link.text = idea_lines[2]
			link.uri = str(door.url(link_id))
			link.tooltip_text = link.uri
			_result_box.add_child(link)
	if _window != null and _window.visible:
		_window.child_controls_changed()
		_window.reset_size()


func _show_hint(which: int) -> void:
	var event: EventRow = _live_event()
	if event == null:
		return
	var hints: PackedStringArray = load(CHECK_PATH).hints(_dock._current_sheet, event)
	if hints.size() <= which:
		return
	_hint_buttons[which].disabled = true
	if which == 0:
		var idea: Dictionary = load(CHECK_PATH).idea_of(load(CHECK_PATH).event_code(_dock._current_sheet, event).get("lines", PackedStringArray()))
		_set_result(PackedStringArray([hints[0]]), str(idea.get("id", "")))
		return
	_set_result(PackedStringArray([EventSheetL10n.translate("The first line is:") if which == 1
		else EventSheetL10n.translate("The event writes:")]), "")
	_add_code_box(hints[which])


## The event's own lines in a read-only code box, so they keep the indentation GDScript reads them by.
func _add_code_box(code: String) -> void:
	var box: CodeEdit = CodeEdit.new()
	box.editable = false
	box.indent_use_spaces = false
	box.scroll_fit_content_height = true
	box.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(1100.0), 0.0)
	box.text = code
	if Engine.is_editor_hint() and ClassDB.class_exists("GDScriptSyntaxHighlighter"):
		box.syntax_highlighter = ClassDB.instantiate("GDScriptSyntaxHighlighter")
	EventSheetPopupUI.configure_code_editor(box)
	if Engine.is_editor_hint():
		_dock._code_panel_glue.apply_editor_code_settings(box)
	box.minimap_draw = false
	box.draw_tabs = true
	_result_box.add_child(box)
	if _window != null and _window.visible:
		_window.child_controls_changed()
		_window.reset_size()


## Check: reads the typed lines back and says how they compare. Changes nothing on the sheet.
func check() -> Dictionary:
	var event: EventRow = _live_event()
	if event == null:
		return {}
	var answer: Dictionary = load(CHECK_PATH).check(_dock._current_sheet, event, _code.text)
	_keep_start_in_view()
	_last_verdict = str(answer.get("verdict", ""))
	_say(answer)
	_refresh_buttons()
	return answer


func _say(answer: Dictionary) -> void:
	var lines: PackedStringArray = PackedStringArray()
	var idea: Dictionary = answer.get("idea", {})
	var link_id: String = ""
	var tone: String = ""
	var parts: int = int(answer.get("parts", 0))
	var near: Dictionary = answer.get("near_miss", {})
	match _last_verdict:
		"same":
			tone = EventSheetPopupUI.TONE_OK
			var line_words: String = EventSheetL10n.counted("1 line", "%d lines", int(answer.get("lines", 0)))
			var shape: String = EventSheetL10n.translate("the same %s and %s") % [EventSheetL10n.counted("1 condition", "%d conditions", int(answer.get("conditions", 0))), line_words] \
				if int(answer.get("conditions", 0)) > 0 else EventSheetL10n.translate("the same %s") % line_words
			lines.append((EventSheetL10n.translate("Same as event %d.") % _event_number if _event_number > 0 else EventSheetL10n.translate("Same as this event."))
				+ " " + EventSheetL10n.translate("Your code reads back as %s.") % shape)
			lines.append(EventSheetL10n.translate("The idea you wrote: %s.") % str(idea.get("phrase", "if statement")))
			link_id = str(idea.get("id", ""))
		"almost", "different":
			tone = EventSheetPopupUI.TONE_WARNING
			var matched: int = int(answer.get("matched", 0))
			lines.append(EventSheetL10n.translate("Almost. %d of %d parts match.") % [matched, parts] if _last_verdict == "almost"
				else EventSheetL10n.translate("Not yet. None of the %d parts match.") % parts)
			for note: String in answer.get("notes", PackedStringArray()):
				lines.append(note)
			# A near miss names the idea that was missed and links its own pages instead of the event's.
			link_id = "" if not near.is_empty() else str(idea.get("id", ""))
		"unreadable":
			tone = EventSheetPopupUI.TONE_ERROR
			lines.append(str(answer.get("said", "")))
			for note: String in answer.get("notes", PackedStringArray()):
				lines.append(note)
		_:
			lines.append(str(answer.get("said", "")))
	_set_result(lines, link_id, tone)
	if not near.is_empty() and _last_verdict in ["almost", "different"]:
		_add_near_miss_links(near)


## The idea that was missed, in the three lines of a docs page: what to search for and where Godot teaches it.
func _add_near_miss_links(near: Dictionary) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var search: Label = Label.new()
	search.text = EventSheetL10n.translate("Search:")
	search.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	row.add_child(search)
	var term: Label = Label.new()
	term.text = str(near.get("search", ""))
	row.add_child(term)
	for page: Dictionary in near.get("pages", []):
		var link: LinkButton = LinkButton.new()
		link.text = str(page["title"])
		link.uri = str(page["url"])
		link.tooltip_text = link.uri
		row.add_child(link)
	_result_box.add_child(row)
	if _window != null and _window.visible:
		_window.child_controls_changed()
		_window.reset_size()


func _refresh_buttons() -> void:
	var matched: bool = _last_verdict == "same"
	_use_button.visible = not matched
	_use_button.disabled = _code.text.strip_edges().is_empty()
	_next_button.visible = matched
	_foot_note.text = EventSheetL10n.translate("Nothing on the sheet has changed.") if matched \
		else EventSheetL10n.translate("Nothing on the sheet has changed yet.")


## Use my code: the typed lines become the event, as ONE undo step. The lines read as rows where the
## importer has a row for them and stay as a GDScript block where it has none, so nothing typed is lost.
func use_my_code() -> bool:
	var event: EventRow = _live_event()
	if event == null or _code.text.strip_edges().is_empty():
		return false
	var made: Array = rows_for_text(_dock._current_sheet, event, _code.text)
	if made.is_empty():
		_dock._set_status(EventSheetL10n.translate("Not applied: those lines would change the file outside this event, so it is unchanged.")
			if EventSheetPracticeCheck.refused_outside
			else EventSheetL10n.translate("Those lines could not be read, so the event is unchanged."), true)
		return false
	var uid: String = _event_uid
	var changed: bool = _dock._perform_undoable_sheet_edit("Use My Code", func() -> bool:
		return replace_event(_dock._current_sheet.events, uid, made))
	if not changed:
		return false
	_dock._refresh_after_edit()
	_dock._mark_dirty(EventSheetL10n.translate("Replaced the event with the lines you wrote."))
	# The new first row is the practice event from here on.
	var first: EventRow = made[0] as EventRow
	_event_uid = first.event_uid if first != null else ""
	_fill_for_event()
	_code.text = ""
	return true


## The rows typed lines become for the event they replace (see EventSheetPracticeCheck.rows_for_text).
static func rows_for_text(sheet: EventSheetResource, event: EventRow, text: String) -> Array:
	return EventSheetPracticeCheck.rows_for_text(sheet, event, text)


## Puts `made` where the event with `uid` stands. True when it was found.
static func replace_event(rows: Array, uid: String, made: Array) -> bool:
	return EventSheetPracticeCheck.replace_event(rows, uid, made)


## The next event after this one that can be practised, in the order the sheet reads.
func next_event() -> void:
	var flat: Array[EventRow] = []
	_flatten(_dock._current_sheet.events, flat)
	var index: int = -1
	for position: int in range(flat.size()):
		if flat[position].event_uid == _event_uid:
			index = position
			break
	for position: int in range(index + 1, flat.size()):
		if bool(load(CHECK_PATH).can_practise(_dock._current_sheet, flat[position])):
			_event_uid = flat[position].event_uid
			_event_number = _number_of(flat[position])
			_fill_for_event()
			return
	_dock._set_status(EventSheetL10n.translate("That was the last event that can be practised."), false)
	close()


func _number_of(event: EventRow) -> int:
	var view: Variant = _dock._active_view()
	if view == null:
		return 0
	var found: Dictionary = view.rows_for_resources([event])
	var rows: Array = found.get("rows", [])
	return (rows[0] as EventRowData).event_number if not rows.is_empty() else 0


static func _flatten(rows: Array, into: Array[EventRow]) -> void:
	for entry: Variant in rows:
		if entry is EventRow:
			into.append(entry)
			_flatten((entry as EventRow).sub_events, into)
		elif entry is EventGroup:
			var group: EventGroup = entry
			_flatten(group.events if not group.events.is_empty() else group.rows, into)


func _populate_completion() -> void:
	var before: String = _dock._text_before_caret(_code)
	for entry: Dictionary in load(COMPLETIONS_PATH).for_field(_dock._current_sheet,
			load(COMPLETIONS_PATH).FIELD_EXPRESSION, before):
		var label: String = str(entry.get("text", ""))
		_code.add_code_completion_option(load(COMPLETIONS_PATH).code_edit_kind(str(entry.get("kind", ""))), label, label)
	_code.update_code_completion_options(true)


func close() -> void:
	if _window != null:
		_window.hide()


func is_open() -> bool:
	return _window != null and _window.visible
