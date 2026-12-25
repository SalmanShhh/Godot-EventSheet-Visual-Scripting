# Godot EventSheets - the IN CODE line of a help strip, as a box you can type in
#
# A Parameters window shows the line of GDScript its row writes in the help strip under the rows. This
# is the same line as a box: typing in it emits `typed`, the window reads what was typed (the same
# reading that opens a .gd file as rows) and answers through `say`, a sentence with buttons under the
# line. Kept out of popup_ui.gd and built by path the first time a window asks for it, because every
# first open of the editor compiles popup_ui.gd and almost none of them type a line.
#
# The strip reaches it through `strip.code_line`; a window that never opts in has none.
@tool
extends RefCounted

## Emitted when the reader types in the line. Never emitted for text the window itself put there.
signal typed(text: String)

var edit: LineEdit = null
## Where a line of code written over several lines is shown whole: read-only, and scrolling inside
## itself past BLOCK_LINES.
var block: TextEdit = null
const BLOCK_LINES := 4
var note_box: VBoxContainer = null
var note_label: Label = null
var note_doors: HFlowContainer = null
## True while the window writes its boxes from a typed line: the line is then left exactly as typed
## instead of being rebuilt from the boxes it just filled.
var hold: bool = false

var _strip: PanelContainer = null
var _setting: bool = false


## Builds the box and the note row inside `strip` (an EventSheetPopupUI.HelpStrip), in place of the
## read-only line.
func attach(strip: PanelContainer) -> void:
	_strip = strip
	var wrap: float = strip.body_label.custom_minimum_size.x
	edit = LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size = Vector2(wrap * 0.75, 0.0)
	edit.tooltip_text = EventSheetL10n.translate("Type a line of GDScript here, or fill the boxes above. Each follows the other.")
	# In a quiet strip the line reads as the read-only row it mostly is, and still takes typing.
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if strip.quiet and theme != null and theme.has_stylebox("read_only", "LineEdit"):
		edit.add_theme_stylebox_override("normal", theme.get_stylebox("read_only", "LineEdit"))
	var mono: Font = EventSheetPopupUI.editor_font("doc_source")
	if mono != null:
		edit.add_theme_font_override("font", mono)
	edit.text_changed.connect(func(text: String) -> void:
		if not _setting:
			typed.emit(text))
	strip.in_code_row.add_child(edit)
	strip.in_code_value.visible = false
	block = TextEdit.new()
	block.editable = false
	block.focus_mode = Control.FOCUS_CLICK
	block.visible = false
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.custom_minimum_size = Vector2(wrap * 0.75, 0.0)
	block.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	if theme != null and theme.has_stylebox("read_only", "LineEdit"):
		block.add_theme_stylebox_override("normal", theme.get_stylebox("read_only", "LineEdit"))
		block.add_theme_stylebox_override("read_only", theme.get_stylebox("read_only", "LineEdit"))
		block.add_theme_color_override("background_color", Color(0.0, 0.0, 0.0, 0.0))
		block.add_theme_color_override("font_readonly_color", theme.get_color("font_uneditable_color", "LineEdit"))
	if mono != null:
		block.add_theme_font_override("font", mono)
	strip.in_code_row.add_child(block)
	note_box = VBoxContainer.new()
	note_box.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(4.0)))
	note_box.visible = false
	note_label = Label.new()
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.custom_minimum_size = Vector2(wrap, 0.0)
	note_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	note_box.add_child(note_label)
	note_doors = HFlowContainer.new()
	note_doors.add_theme_constant_override("h_separation", int(EventSheetPalette.scaled_f(6.0)))
	note_box.add_child(note_doors)
	strip.in_code_row.get_parent().add_child(note_box)
	strip.in_code_row.get_parent().move_child(note_box, strip.in_code_row.get_index() + 1)


## The strip's line changed (the boxes wrote it). One line is a box the reader can type in; a row that
## writes several lines (an `if` and what it holds) stays the read-only picture, because one line of
## text cannot hold a block. The box is left alone while the reader types in it or while the window
## fills its boxes from what they typed.
func sync(in_code: String) -> void:
	var one_line: bool = not in_code.contains("\n")
	_strip.in_code_value.visible = false
	block.visible = not one_line
	edit.visible = one_line
	if not one_line:
		block.text = in_code
		var lines: int = 0
		for line: int in block.get_line_count():
			lines += 1 + block.get_line_wrap_count(line)
		# Whole lines and the box's own margins, nothing more: any spare height shows a slice of the next.
		var frame: StyleBox = block.get_theme_stylebox("read_only")
		block.custom_minimum_size.y = float(mini(lines, BLOCK_LINES) * block.get_line_height()) \
			+ (frame.get_minimum_size().y if frame != null else 0.0)
	if one_line and not hold and not edit.has_focus():
		put(in_code)
	_strip.in_code_row.visible = not in_code.strip_edges().is_empty() or not edit.text.strip_edges().is_empty()


## Puts text in the box without it counting as typing.
func put(text: String) -> void:
	_setting = true
	edit.text = text
	_setting = false


## What the typed line is, in a sentence under it, with buttons for the answers it can have (switch to
## the other row, keep this one, keep the line as code) and a link to Godot's page on the idea. Each
## door is {text, pressed, flat}; an empty text hides the whole note.
func say(text: String, doors: Array = []) -> void:
	for old: Node in note_doors.get_children():
		note_doors.remove_child(old)
		old.queue_free()
	note_label.text = text
	note_label.tooltip_text = text
	for door: Variant in doors:
		var entry: Dictionary = door as Dictionary
		var button: Button = Button.new()
		button.text = str(entry.get("text", ""))
		button.flat = bool(entry.get("flat", false))
		var action: Variant = entry.get("pressed", null)
		if action is Callable and (action as Callable).is_valid():
			button.pressed.connect(action as Callable)
		note_doors.add_child(button)
	note_box.visible = not text.strip_edges().is_empty()
