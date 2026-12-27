# Godot EventSheets - the event sheet's toolbar is never cut in a narrow dock.
#
# The status line asked for about 390 px and held the whole workspace that wide, so in a narrower dock the right end of
# the toolbar was outside. Pinned here: the workspace asks for no more than the dock it is in, the Quick add field gives
# way before a line is added and never below half its width, and with room for everything nothing is changed. The bar after
# a game error wraps too, and a toolbar with every button rests where its lines would leave the sheet no height.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const FIT_PATH := "res://addons/eventsheet/editor/dock/narrow_fit.gd"
## Started in a process of its own: it has the running tree this one does not.
const PROBE := "res://tests/narrow_fit_probe.gd"
const TEST_NAME := "narrow_fit_test"
## The narrowest main screen the default docks of Godot 4.8 leave in a 900 px window, and one narrower still.
const NARROW: PackedFloat32Array = [296.0, 240.0]


static func run() -> bool:
	var ok: bool = _the_rule()
	ok = _the_workspace() and ok
	ok = _the_height() and ok
	ok = _laid_out_by_godot() and ok
	return ok


static func _the_rule() -> bool:
	var fit: GDScript = load(FIT_PATH)
	# Two buttons, the field, two more: 100 + 100 + 240 + 20 + 80, with 4 between them.
	var widths: PackedFloat32Array = PackedFloat32Array([100.0, 100.0, 240.0, 20.0, 80.0])
	return SUPPORT.pins(TEST_NAME, [
		["with room for all, the field keeps its width", fit.call("field_width", widths, 2, 4.0, 556.0), 240.0],
		["a little short, it gives way and the line holds", fit.call("field_width", widths, 2, 4.0, 500.0), 184.0],
		["at half its width it stops, and the line wraps at full width", fit.call("field_width", widths, 2, 4.0, 420.0), 240.0],
		["narrower than what follows it, it gives way on its own line", fit.call("field_width", widths, 2, 4.0, 300.0), 192.0],
		["it is never wider than the dock", fit.call("field_width", widths, 2, 4.0, 200.0), 200.0],
		["lines are counted as the flow breaks them", [fit.call("lines_of", widths, 4.0, 556.0), fit.call("lines_of", widths, 4.0, 555.0)], [1, 2]],
	])


static func _the_workspace() -> bool:
	EventSheetActiveTheme.publish(null)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	editor.set_anchors_preset(Control.PRESET_TOP_LEFT)
	editor._problem_count_label.text = "No problems in this sheet"
	editor._event_count_label.text = "1234 events"
	var root: Control = editor.find_child("EventSheetWorkspaceRoot", true, false) as Control
	var menu_bar: EventSheetMenuBar = editor._menu_bar
	var full: float = editor._quick_add_edit.custom_minimum_size.x
	var rows: Array = []
	_fit(editor, 1600.0)
	rows.append(["with room for everything nothing changes", editor._quick_add_edit.custom_minimum_size.x, full])
	for width: float in NARROW:
		for layout: String in ["at rest", "with every button", "as words"]:
			menu_bar._full_toolbar = layout == "with every button"
			menu_bar._text_labels = layout == "as words"
			menu_bar._apply_toolbar_expansion()
			_fit(editor, width)
			rows.append(["%d px, %s: the workspace asks for no more than the dock" % [width, layout],
				_asks(root) <= width, true])
	menu_bar._text_labels = false
	menu_bar._apply_toolbar_expansion()
	# The generated code beside the sheet gives way as well, or its switch back to Events would be outside.
	editor._ui_builder.ensure_code_panel()
	editor._side_panel.visible = true
	editor.size = Vector2(NARROW[0], 600.0)
	if ResourceLoader.exists(FIT_PATH):
		var button: Button = editor._side_panel.get_child(0).get_child(1) as Button
		load(FIT_PATH).call("fit_code_panel", editor, button)
	rows.append(["the generated code holds no narrow dock open", _asks(root) <= NARROW[0], true])
	editor._side_panel.visible = false
	# A row with a warning puts its sentence and up to three buttons in the lines below the canvas.
	for door: Button in [editor._row_help_button, editor._row_help_button_second, editor._row_help_button_third]:
		door.text = "Pause Mode..."
		door.visible = true
	editor._help_sentence_panel.visible = true
	editor._pack_notice_button.text = "Attach a sheet"
	editor._pack_notice.visible = true
	rows.append(["nor do a warning, its buttons and a notice", _asks(root) <= NARROW[0], true])
	# What a crash of the game puts above the status line: the sentence and four buttons.
	editor.report_runtime_error("Invalid call. Nonexistent function 'hit' in base 'Nil'.", "res://player.gd", 12)
	rows.append(["nor does the bar after a game error", [editor._runtime_error_strip.visible, _asks(root) <= NARROW[1]], [true, true]])
	var sentence: Label = editor._runtime_error_label
	rows.append(["whose sentence wraps, to three lines at most", [sentence.clip_text, sentence.autowrap_mode, sentence.max_lines_visible], [false, TextServer.AUTOWRAP_WORD_SMART, 3]])
	rows.append(["and the hover has all of it", [sentence.tooltip_text.contains(sentence.text), sentence.tooltip_text.contains("Nonexistent function")], [true, true]])
	editor.clear_runtime_error()
	# A selected Juice Player row adds its buttons, which take one line when there is room and wrap when there is not.
	var player_row: ACEAction = ACEAction.new()
	player_row.provider_id = EventSheetMomentSegment.PLAYER_PROVIDER
	player_row.ace_id = "play"
	editor._moment_segment.follow(player_row)
	_fit(editor, 1600.0)
	var segment: Control = editor._toolbar.find_child("EventSheetMomentSegment", true, false) as Control
	var one_line: float = _asks(segment)
	_fit(editor, NARROW[0])
	rows.append(["the Juice buttons are one line with room", one_line > 300.0, true])
	rows.append(["and hold no narrow dock open", _asks(root) <= NARROW[0], true])
	_fit(editor, 1600.0)
	rows.append(["on one line they are as high as the toolbar's line", _heights(segment, 41.0), [41.0]])
	editor._moment_segment.follow(null)
	# The find bar sits on the toolbar too, and is open only from its shortcut to its own close button.
	editor._show_find_bar()
	for width: float in [NARROW[0], NARROW[1], 180.0]:
		_fit(editor, width)
		rows.append(["%d px, the find bar holds no narrow dock open" % width, _asks(editor._toolbar) <= width, true])
	_fit(editor, 1600.0)
	rows.append(["the find bar is one line with room", _asks(editor._find_bar) > 500.0, true])
	rows.append(["and its field is back at its own width", editor._find_edit.custom_minimum_size.x, 220.0])
	rows.append(["as high as the toolbar's line", _heights(editor._find_bar, 41.0), [41.0]])
	menu_bar._apply_toolbar_expansion()
	rows.append(["a change of the toolbar's layout leaves an open find bar", editor._find_bar.visible, true])
	editor._find_bar.visible = false
	menu_bar._full_toolbar = true
	menu_bar._apply_toolbar_expansion()
	rows.append(["and the full toolbar never brings back a closed one", editor._find_bar.visible, false])
	_fit(editor, NARROW[0])
	rows.append(["which holds no narrow dock open after a search", _asks(root) <= NARROW[0], true])
	menu_bar._full_toolbar = false
	menu_bar._apply_toolbar_expansion()
	_fit(editor, 1600.0)
	rows.append(["and wide again everything is back", editor._quick_add_edit.custom_minimum_size.x, full])
	editor.free()
	return SUPPORT.pins(TEST_NAME, rows)


## Which buttons show at a height: every one with room, the resting ones without, and the choice is kept either way.
static func _the_height() -> bool:
	EventSheetActiveTheme.publish(null)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	editor.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var menu_bar: EventSheetMenuBar = editor._menu_bar
	var add_event: Button = menu_bar._add_event_button
	var rows: Array = []
	menu_bar._full_toolbar = true
	menu_bar._apply_toolbar_expansion()
	for step: Array in [[4000.0, true], [250.0, false], [4000.0, true]]:
		_fit_at(editor, 336.0, step[0])
		rows.append(["336 by %d, every button: Add Event shows" % step[0], add_event.visible, step[1]])
		rows.append(["336 by %d: the choice stays" % step[0], menu_bar.full_toolbar(), true])
		rows.append(["336 by %d: the Menu, the chevron and Undo show" % step[0], [menu_bar._menu_button.visible, menu_bar._expander.visible, menu_bar._undo_button.visible], [true, true, true]])
	_fit_at(editor, 1600.0, 250.0)
	rows.append(["on a wide dock as low as that every button fits", add_event.visible, true])
	# Lower still, the sheet takes the place of the status line, and an error says its sentence in one line.
	var status: Control = editor._status_label.get_parent() as Control
	for step: Array in [[4000.0, true, 3], [160.0, false, 1], [4000.0, true, 3]]:
		_fit_at(editor, 336.0, step[0])
		rows.append(["336 by %d: the status line, and the lines of an error" % step[0], [status.visible, editor._runtime_error_label.max_lines_visible], [step[1], step[2]]])
	# The find bar takes lines of its own, so with it the toolbar rests at a height that is enough without it.
	_fit_at(editor, 336.0, 4000.0)
	var enough: float = 4000.0 - _left(editor) + EventSheetPalette.scaled_f(140.0) + 1.0
	_fit_at(editor, 336.0, enough)
	rows.append(["just enough height", add_event.visible, true])
	editor._show_find_bar()
	_fit_at(editor, 336.0, enough)
	rows.append(["is not enough for the find bar as well", [add_event.visible, editor._find_bar.visible], [false, true]])
	editor._find_bar.visible = false
	_fit_at(editor, 336.0, enough)
	rows.append(["and is again when that is closed", add_event.visible, true])
	# A press of the chevron with no room says so and keeps asking for every button, never the other way round.
	_fit_at(editor, 336.0, 250.0)
	menu_bar._toggle_full_toolbar_from_chevron()
	rows.append(["the chevron says why nothing came", [menu_bar.full_toolbar(), add_event.visible, editor._status_label.text],
		[true, false, "No room for every button here. They show when the sheet has more height."]])
	rows.append(["and so does its hover, which a narrow dock has room for", menu_bar._expander.tooltip_text.contains("No room for every button here."), true])
	# A tutorial points at a button that rests: that one shows.
	menu_bar.reveal_control(add_event)
	_fit_at(editor, 336.0, 250.0)
	rows.append(["a button pointed at shows, and no other", [add_event.visible, menu_bar._add_action_button.visible], [true, false]])
	# The layout of words has buttons beyond the resting ones too.
	menu_bar._revealed = null
	menu_bar._full_toolbar = false
	menu_bar._text_labels = true
	menu_bar._apply_toolbar_expansion()
	_fit_at(editor, 336.0, 250.0)
	rows.append(["as words it rests the same way", add_event.visible, false])
	_fit_at(editor, 336.0, 4000.0)
	rows.append(["and is back with room", add_event.visible, true])
	editor.free()
	return SUPPORT.pins(TEST_NAME, rows)


## What only a running tree shows: the lines and widths Godot's own layout leaves after the height went down and up.
static func _laid_out_by_godot() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE]), output, true)
	var lines: PackedStringArray = "\n".join(output).split("\n")
	var verdict: Array = Array(lines).filter(func(line: String) -> bool: return line.begins_with("narrow_fit_probe checks="))
	var wrong: Array = Array(lines).filter(func(line: String) -> bool: return line.begins_with("narrow_fit_probe_fail "))
	for line: String in lines if verdict.is_empty() else PackedStringArray(wrong):
		print("  ", line)
	return SUPPORT.pins(TEST_NAME, [
		["the dock laid out by Godot ran to its end", verdict.size(), 1],
		["and the error sentence, its buttons and the field fit at every height", wrong, []],
	])


static func _left(editor: EventSheetEditor) -> float:
	return load(FIT_PATH).call("height_left", editor)


static func _fit_at(editor: EventSheetEditor, width: float, height: float) -> void:
	editor.size = Vector2(width, height)
	load(FIT_PATH).call("fit_toolbar", editor)


static func _fit(editor: EventSheetEditor, width: float) -> void:
	# High enough for every line: what the height decides has pins of its own.
	editor.size = Vector2(width, 4000.0)
	# Absent before the fit existed: the pins then say what the workspace asked for.
	if ResourceLoader.exists(FIT_PATH):
		load(FIT_PATH).call("fit_toolbar", editor)


## The different heights the shown buttons and fields of a group have in a toolbar line of `height`. Outside the
## tree Godot lays nothing out: what follows its layout is run alone, and the offsets hold what was given.
static func _heights(group: Container, height: float) -> Array:
	group.size.y = height
	group.sort_children.emit()
	var heights: Array = []
	for child: Node in group.get_children():
		var control: Control = child as Control
		if control != null and control.visible and not control is Label:
			var given: float = control.offset_bottom - control.offset_top
			if not heights.has(given):
				heights.append(given)
	return heights


## The width a control asks for, worked out from its children now: outside the tree Godot keeps the first answer.
static func _asks(control: Control) -> float:
	var asked: float = 0.0
	if control is ScrollContainer:
		asked = 0.0
	elif control is Container:
		var side_by_side: bool = control is HBoxContainer or control is HSplitContainer
		for child: Node in control.get_children():
			if child is Control and (child as Control).visible:
				var own: float = _asks(child as Control)
				asked = asked + own + (control.get_theme_constant("separation") if asked > 0.0 else 0) if side_by_side else maxf(asked, own)
	else:
		asked = control.get_minimum_size().x
	return maxf(asked, control.custom_minimum_size.x)
