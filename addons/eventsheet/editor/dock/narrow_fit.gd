# Godot EventSheets - the event sheet's toolbar and generated code in a narrow dock (editor-only).
#
# The toolbar wraps, so it only cuts a button off when something holds the workspace wider than the dock it is in. The
# status line did, by its words on one line, and so did the panel of generated code; the first wraps now, and the second
# is narrowed here. Everything is measured against the dock itself, which asks for no width, never against a row that may
# already have been held too wide.
#
# When the resting toolbar does not fit on one line, the Quick add field gives way, to half its width at most, where that
# saves a line. The rest wraps. With room for everything nothing here changes a pixel.
#
# Wrapping costs height. Where every button would leave the sheet less than a few rows, the toolbar rests instead, and
# shows them all again when there is room. Where even the resting toolbar leaves too little, the status line gives its
# place to the sheet and the sentence of a game error takes one line.
#
# Reached by path, never named, so the first open of the editor does not compile it.
@tool
extends RefCounted

## The smallest share of its full width the Quick add field is drawn at.
const FIELD_FLOOR: float = 0.5

## The least height every button of the toolbar has to leave the sheet, at 1x. It also holds what a selected row can add:
## its warning, its buttons and a second status line. Those are not counted, or a click on a row would fold the toolbar.
const SHEET_LEAST: float = 140.0

## The height below which the sheet, under a toolbar at rest, takes the place of the status line, at 1x.
const STATUS_LEAST: float = 100.0

## The most lines the sentence after a game error takes, and the width it keeps beside the buttons, at 1x.
const ERROR_LINES: int = 3
const ERROR_WIDTH: float = 160.0

## What the layout of words shows beside the resting controls, by its name on the menu bar.
const WORDS_ADD: Array[StringName] = [&"_sheet_separator", &"_add_separator", &"_add_event_button", &"_add_condition_button",
	&"_add_action_button", &"_find_spacer", &"_sentences_button"]

## What the panel of generated code leaves of a narrow dock for the sheet and the side rail.
const CODE_LEAVES: float = 166.0

## Where a control of a group remembers the width it asks for when there is room.
const FULL_WIDTH: StringName = &"narrow_fit_full_width"


## Fits the toolbar whenever the dock or what the toolbar holds changes size.
static func follow(dock: Control) -> void:
	var again: Callable = fit_toolbar.bind(dock)
	dock.resized.connect(again)
	var toolbar: Container = dock.get("_toolbar")
	toolbar.pre_sort_children.connect(again)
	for child: Node in toolbar.get_children():
		if child is HFlowContainer:
			follow_group(dock, child as HFlowContainer)
	var error_bar: HFlowContainer = dock.get("_runtime_error_strip")
	wrap_error_bar(error_bar, dock.get("_runtime_error_label"))
	# It takes height from the sheet without a change of the dock's own size.
	error_bar.visibility_changed.connect(again)


## The bar after a game error: its sentence takes up to three lines and ends in an ellipsis after that (the hover has all
## of it, and so has the Output panel), and its buttons go to the next line where there is no room beside it.
static func wrap_error_bar(bar: HFlowContainer, sentence: Label) -> void:
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.max_lines_visible = ERROR_LINES
	sentence.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sentence.custom_minimum_size.x = EventSheetPalette.scaled_f(ERROR_WIDTH)
	for child: Node in bar.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The same for a wrapping group on the toolbar: the Juice buttons, and the find bar once it is built.
static func follow_group(dock: Control, group: HFlowContainer) -> void:
	for child: Node in group.get_children():
		if child is Control and (child as Control).custom_minimum_size.x > 0.0:
			child.set_meta(FULL_WIDTH, (child as Control).custom_minimum_size.x)
	group.pre_sort_children.connect(fit_toolbar.bind(dock))
	group.sort_children.connect(fill_line.bind(group))


## A flow container keeps its line as low as its own controls. On one line they are as high as the toolbar's line
## instead, like every control beside them.
static func fill_line(group: HFlowContainer) -> void:
	if group.get_line_count() > 1:
		return
	for child: Node in group.get_children():
		var control: Control = child as Control
		if control != null and control.visible:
			group.fit_child_in_rect(control, Rect2(control.position.x, 0.0, control.size.x, group.size.y))


## The same for the panel of generated code, which is built the first time it is shown. `button` is its widest one.
static func follow_code_panel(dock: Control, button: Button) -> void:
	var again: Callable = fit_code_panel.bind(dock, button)
	dock.resized.connect(again)
	again.call()


static func fit_code_panel(dock: Control, button: Button) -> void:
	var words: float = _words_width(button)
	_show_words(button, words)
	var room: float = _on_one_line(button.get_parent() as Container)
	if dock.size.x > 0.0:
		room = clampf(floorf(dock.size.x) - CODE_LEAVES, 0.0, room)
	_set_width(dock.get("_side_panel"), room)
	_show_words(button, minf(words, room))


## The same outside Godot's own layout: what was sized for the widths of a moment ago is laid out again as well.
static func fit_now(dock: Control) -> void:
	fit_toolbar(dock)
	(dock.get("_toolbar") as Container).queue_sort()


static func fit_toolbar(dock: Control) -> void:
	var toolbar: Control = dock.get("_toolbar")
	var field: Control = dock.get("_quick_add_edit")
	var menu_bar: RefCounted = dock.get("_menu_bar")
	var resting: Array = menu_bar.get("_resting_controls")
	var room: float = dock.size.x
	if room <= 0.0:
		return
	var folded: bool = dock.size.y > 0.0 and height_left(dock) < EventSheetPalette.scaled_f(SHEET_LEAST)
	if folded != menu_bar.get("_folded"):
		menu_bar.set("_folded", folded)
		menu_bar.call("_apply_toolbar_expansion")
		# That gives the field its full width for a moment. With the same buttons as before nothing else asks for a new
		# layout, and the field would stay that wide, over the chevron.
		(toolbar as Container).queue_sort()
	var low: bool = folded and height_left(dock, true) < EventSheetPalette.scaled_f(STATUS_LEAST)
	(dock.get("_status_label") as Control).get_parent().set("visible", not low)
	var sentence: Label = dock.get("_runtime_error_label")
	var lines: int = 1 if low else ERROR_LINES
	if sentence.max_lines_visible != lines:
		sentence.max_lines_visible = lines
		# A label does not tell the layout that it shows more or fewer lines: it would keep the height of the old ones.
		sentence.update_minimum_size()
	var full: float = menu_bar.call("find_field_width")
	var gap: float = toolbar.get_theme_constant("h_separation")
	var widths: PackedFloat32Array = PackedFloat32Array()
	var field_at: int = -1
	var at_rest: float = -gap
	for child: Node in toolbar.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control == field:
			field_at = widths.size()
			widths.append(full)
			at_rest += full + gap
		elif control is HFlowContainer:
			# A wrapping group asks only for its widest control, so it is told to take the room of all of them.
			for part: Node in control.get_children():
				if part.has_meta(FULL_WIDTH):
					_set_width(part as Control, minf(part.get_meta(FULL_WIDTH), room))
			widths.append(minf(_on_one_line(control as Container), room))
			_set_width(control, widths[-1])
		else:
			widths.append(control.get_combined_minimum_size().x)
			if resting.has(control):
				at_rest += widths[-1] + gap
	if field_at >= 0:
		_set_width(field, full if at_rest <= room else field_width(widths, field_at, gap, room))


## Whether the toolbar shows `control`, folded for want of height or not. The word-led strip rests without the play button
## and the chevron; the full strip still shows both, and View > Full toolbar is the door to it.
static func shows(menu_bar: RefCounted, control: Control, folded: bool) -> bool:
	var words: bool = menu_bar.get("_text_labels")
	if (menu_bar.get("_resting_controls") as Array).has(control):
		if not words or not control in [menu_bar.get("_play_slot"), menu_bar.get("_expander")]:
			return true
	if control == menu_bar.get("_revealed"):
		return true
	return not folded and (menu_bar.get("_full_toolbar") or (words and WORDS_ADD.any(func(member: StringName) -> bool: return menu_bar.get(member) == control)))


## The height the dock has left for the sheet when the toolbar shows everything its layout asks for, or, `folded`, when it
## rests. Always with the status line and a whole error sentence, so the answer does not move with what it decides.
static func height_left(dock: Control, folded: bool = false) -> float:
	var toolbar: Container = dock.get("_toolbar")
	var menu_bar: RefCounted = dock.get("_menu_bar")
	var shown: Array[Vector2] = []
	for child: Node in toolbar.get_children():
		var control: Control = child as Control
		if control == null or control.name == &"EventSheetMomentSegment":
			continue
		if control == dock.get("_find_bar"):
			if control.visible:
				var parts: Array[Vector2] = []
				for part: Node in control.get_children():
					if part is Control and (part as Control).visible:
						parts.append((part as Control).get_combined_minimum_size())
				shown.append(Vector2(minf(_on_one_line(control as Container), dock.size.x), flow_height(parts, control as Container, dock.size.x)))
		elif shows(menu_bar, control, folded):
			var least: Vector2 = control.get_combined_minimum_size()
			if control == dock.get("_quick_add_edit"):
				least.x = ceilf(menu_bar.call("find_field_width") * FIELD_FLOOR)
			shown.append(least)
	var left: float = dock.size.y - flow_height(shown, toolbar, dock.size.x)
	var column: Control = toolbar.get_parent() as Control
	for child: Node in column.get_children():
		var bar: Control = child as Control
		var status: bool = bar != null and bar.name == &"EventSheetStatusStrip"
		if bar == null or bar == toolbar or not (bar.visible or status) or bar == dock.get("_pack_notice") or bar == dock.get("_help_sentence_panel"):
			continue
		left -= column.get_theme_constant("separation")
		if status:
			left -= _line_height(dock.get("_status_label"))
		elif bar == dock.get("_runtime_error_strip"):
			var parts: Array[Vector2] = []
			for part: Control in bar.get_children():
				parts.append(part.get_combined_minimum_size())
				if part == dock.get("_runtime_error_label"):
					parts[-1].y = _line_height(part) * ERROR_LINES
			left -= flow_height(parts, bar as Container, dock.size.x)
		elif bar.size_flags_vertical & Control.SIZE_EXPAND == 0:
			left -= bar.get_combined_minimum_size().y
	return left


static func _line_height(label: Label) -> float:
	return label.get_theme_font("font").get_height(label.get_theme_font_size("font_size"))


## The height controls of these sizes take in `flow` when it is `room` wide.
static func flow_height(sizes: Array[Vector2], flow: Container, room: float) -> float:
	var total: float = 0.0
	var line: float = 0.0
	var at: float = 0.0
	for size: Vector2 in sizes:
		if at > 0.0 and at + size.x > room:
			total += line + flow.get_theme_constant("v_separation")
			line = 0.0
			at = 0.0
		line = maxf(line, size.y)
		at += size.x + flow.get_theme_constant("h_separation")
	return total + line


## The width of the field at `field_at` in a toolbar too narrow for one line: the widest one, between its own and half
## of that, that leaves the fewest lines. `widths` are what the shown controls would like, in order.
static func field_width(widths: PackedFloat32Array, field_at: int, gap: float, room: float) -> float:
	var full: float = minf(widths[field_at], room)
	var tried: PackedFloat32Array = widths.duplicate()
	var least: float = minf(ceilf(widths[field_at] * FIELD_FLOOR), full)
	tried[field_at] = least
	var fewest: int = lines_of(tried, gap, room)
	var widest: float = full
	while widest - least >= 1.0:
		tried[field_at] = widest
		if lines_of(tried, gap, room) <= fewest:
			return widest
		widest -= 1.0
	return least


## How many lines controls of these widths wrap to in `room`, the way Godot's flow container breaks them.
static func lines_of(widths: PackedFloat32Array, gap: float, room: float) -> int:
	var lines: int = 1
	var at: float = 0.0
	for width: float in widths:
		if at > 0.0 and at + width > room:
			lines += 1
			at = 0.0
		at += width + gap
	return lines


## The room the shown controls of `row` take side by side.
static func _on_one_line(row: Container) -> float:
	var total: float = 0.0
	var gap: float = row.get_theme_constant("h_separation")
	for child: Node in row.get_children():
		if child is Control and (child as Control).visible:
			total += (child as Control).get_combined_minimum_size().x + (gap if total > 0.0 else 0.0)
	return total


## What a button asks for with all its words shown, whether or not they are cut now.
static func _words_width(button: Button) -> float:
	return ceilf(button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		button.get_theme_font_size("font_size")).x) + button.get_theme_stylebox("normal").get_minimum_size().x


## Shows a button's words in `width`: all of them when that is enough, else cut with an ellipsis.
static func _show_words(button: Button, width: float) -> void:
	var cut: bool = width < _words_width(button)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if cut else TextServer.OVERRUN_NO_TRIMMING
	button.clip_text = cut
	_set_width(button, floorf(width) if cut else 0.0)


static func _set_width(control: Control, width: float) -> void:
	if control.custom_minimum_size.x != width:
		control.custom_minimum_size.x = width
