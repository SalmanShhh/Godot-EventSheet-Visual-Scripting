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
# Reached by path, never named, so the first open of the editor does not compile it.
@tool
extends RefCounted

## The smallest share of its full width the Quick add field is drawn at.
const FIELD_FLOOR: float = 0.5

## The most lines the sentence after a game error takes, and the width it keeps beside the buttons, at 1x.
const ERROR_LINES: int = 3
const ERROR_WIDTH: float = 160.0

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
	wrap_error_bar(dock.get("_runtime_error_strip"), dock.get("_runtime_error_label"))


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


static func fit_toolbar(dock: Control) -> void:
	var toolbar: Control = dock.get("_toolbar")
	var field: Control = dock.get("_quick_add_edit")
	var menu_bar: RefCounted = dock.get("_menu_bar")
	var resting: Array = menu_bar.get("_resting_controls")
	var room: float = dock.size.x
	if room <= 0.0:
		return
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
