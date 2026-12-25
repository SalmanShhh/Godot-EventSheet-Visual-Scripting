@tool
class_name EventSheetLiftWorkbench
extends RefCounted
# Lift Workbench (Tools menu) - the bench a recogniser is written on.
#
# Writing a lift family is a loop: paste a line somebody really wrote, find out whether anything
# claims it, look at the rows it opens as, and check that saving writes the same bytes back. Until
# now that loop was a throwaway fixture, a test run and a diff by hand, once per spelling. This is
# the same loop in one window, on a buffer, with the answer arriving as you type.
#
# THREE ANSWERS PER BUFFER, all of them from EventSheetLiftReading so this window can never tell a
# developer something the corpus gate and the head bar's chip would not:
#
#   WHAT CLAIMS IT   per line: the family and entry id that recognised it, the plainer name of the
#                    row it otherwise arrived as, or "stays code" - and those three read differently
#                    on purpose, because a named entry and a general reading are not the same claim.
#   WHAT IT OPENS AS the real rows, drawn by the real viewport. Not a mock-up of the canvas: the
#                    canvas, read-only, on the sheet the buffer imported to.
#   WHAT IT SAVES AS the re-emission, byte for byte. Green when the buffer comes back unchanged, and
#                    red with the exact two lines when it does not - because a trailing space is the
#                    whole bug and "they differ" is not a bug report.
#
# DRAFTS LAST AS LONG AS THE PANEL DOES. A draft is asked before every shipped spelling, so one
# over-wide draft claims lines all over the window - which is why the drafts are listed where they
# are made, with a plain button that clears them. They are held in this object and nowhere else:
# no file is written for them, so closing the panel is itself the way out of a draft that claims too
# much, and a line can never read as somebody's draft from three sessions ago.
#
# THE BUFFER IS THE WHOLE SCOPE. The refresh is debounced rather than per keystroke, and it imports
# and compiles exactly what is in the box - never the project. That is what keeps a developer tool
# free to be open all day.
#
# NOTHING UNDER res:// IS TOUCHED, and that is the promise worth stating exactly. Every reading does
# compile: the compiler writes what it emits, and a reading that let it default would save each
# measured buffer back over the file it came from. So a reading always compiles to one throwaway path
# under user:// (EventSheetLiftReading.THROWAWAY_PATH), which is rewritten on every debounced refresh
# and belongs to nobody. The project's own files are opened for reading and never for writing.
#
# DRAFT AN EXAMPLE takes an unclaimed line to the by-example form (EventForgeLiftExample): mark the
# value spans, get the derived entry back, and add it to the drafts this window is holding. Drafts
# are asked first on every refresh, so a draft claims lines in this window immediately and is marked
# "draft" while it does - it is never mistaken for a shipped spelling, and nothing under res:// is
# touched. Moving a draft into a real family is a copy and paste of the entry the form shows, which
# is the point: the form does the mechanical half, a person still decides the spelling is worth
# shipping.

## How long the buffer has to go quiet before the reading runs. Long enough that typing a line never
## starts a compile, short enough that stopping to look already has the answer waiting.
const REFRESH_DELAY: float = 0.35

## The buffer a freshly opened workbench starts on: one line each of the three answers, so the window
## explains itself before anything is typed into it.
const STARTER_BUFFER: String = """extends Node

var lives: int = 3


func _ready() -> void:
	rpc("player_joined", name)
	lives = 3
	var timer: Timer = Timer.new()
	timer.timeout.connect(func() -> void:
		lives -= 1
	)
	add_child(timer)
"""

const PLAIN := preload("res://addons/eventsheet/editor/plain_form.gd")
const LINE_COLUMN := 0
const CLAIM_COLUMN := 1
const LINES_TAB := 0
## The width the rows are drawn at, at 1x: enough for a condition and its actions to stand on one line
## each. The tab scrolls sideways across what it has no room for.
const ROWS_WIDTH := 900.0
## How far the divider moves to the left while the rows are on show, at 1x.
const ROWS_SHIFT := 150.0

var _dock: Control = null
var _window: AcceptDialog = null
var _buffer: CodeEdit = null
var _claims: Tree = null
var _diff: RichTextLabel = null
var _tabs: TabContainer = null
var _split: HSplitContainer = null
## Where the divider stands for each tab, so one moved by hand is found there again.
var _divider: PackedInt32Array = PackedInt32Array([0, 0])
var _tab: int = LINES_TAB
var _preview: EventSheetViewport = null
var _draft_button: Button = null
var _timer: Timer = null
var _draft_window: AcceptDialog = null
var _draft_example: CodeEdit = null
var _draft_id: LineEdit = null
var _draft_ace: LineEdit = null
var _draft_result: RichTextLabel = null
var _drafts_list: RichTextLabel = null
var _drafts: Array = []
## Set while one side of the window is moving the other, so the move is not sent back.
var _following: bool = false
## The line the caret was last seen on.
var _seen_caret: int = -1
## The text the list was last read from.
var _read_text: String = ""


func init(dock: Control) -> void:
	_dock = dock


func open() -> void:
	if _window == null:
		build_window()
	refresh()
	EventSheetPopupUI.popup_fitted(_window)


# ── the reading ─────────────────────────────────────────────────────────────────


## The whole answer for whatever is in the buffer right now. Public because the suite drives it
## headless through `reading_for`, which is the same call without the widgets.
## `typed` says the text was typed or pasted, so the line the caret is on stays the picked one.
func refresh(typed: bool = false) -> void:
	if _buffer == null:
		return
	_timer.stop()
	_read_text = _buffer.text
	# A caret the new text moved is not somebody picking a line.
	_seen_caret = _buffer.get_caret_line()
	var reading: Dictionary = reading_for(_buffer.text)
	_fill_claims(reading, typed)
	_fill_diff(reading)
	_fill_preview(reading)


## The reading of one buffer, with this window's drafts asked first. The one place the panel's
## answers come from - so a test can pin exactly what a developer would be shown.
func reading_for(source: String) -> Dictionary:
	return EventSheetLiftReading.read(source, "", draft_entries())


## What this panel is holding right now, one line per draft - the ids and the examples, in the order
## they were added. A draft is asked FIRST on every refresh, so drafts nobody can see are claims
## with no visible cause. Said here, beside the button that clears them.
func drafts_summary() -> PackedStringArray:
	var said: PackedStringArray = PackedStringArray()
	for draft: Variant in _drafts:
		var row: Dictionary = draft
		said.append("%s - %s" % [str(row.get("id", "")), str(row.get("example", ""))])
	return said


## Drops every draft this panel is holding and re-reads the buffer, so each line they were claiming
## goes back to whatever claimed it before. Closing the panel does the same thing, because the drafts
## live in this object and nowhere else.
func clear_drafts() -> void:
	_drafts = []
	EventSheetLiftReading.clear_cache()
	_fill_drafts_list()
	refresh()


func _fill_drafts_list() -> void:
	if _drafts_list == null:
		return
	_drafts_list.clear()
	var said: PackedStringArray = drafts_summary()
	if said.is_empty():
		_drafts_list.push_color(EventSheetPopupUI.muted_text_color())
		_drafts_list.add_text(EventSheetL10n.translate("Nothing drafted yet."))
		_drafts_list.pop()
		return
	for line: String in said:
		_drafts_list.add_text(line)
		_drafts_list.newline()


## The drafts as lift-table entries. A draft that cannot be derived comes back carrying its
## refusal (the example engine never guesses), and an entry carrying a refusal matches nothing - so a
## broken draft is inert here exactly as it would be in a shipped family.
func draft_entries() -> Array:
	var entries: Array = []
	for draft: Variant in _drafts:
		var row: Dictionary = draft
		entries.append(EventForgeLiftExample.entry(str(row.get("id", "")), str(row.get("ace_id", "")),
			str(row.get("example", ""))))
	return entries


# ── the three panes ─────────────────────────────────────────────────────────────


func _fill_claims(reading: Dictionary, typed: bool) -> void:
	if _claims == null:
		return
	_claims.clear()
	var root: TreeItem = _claims.create_item()
	for line: Variant in reading.get("lines", []) as Array:
		var entry: Dictionary = line
		if str(entry.get("layer", "")) == EventSheetLiftReading.LAYER_QUIET:
			continue
		var item: TreeItem = _claims.create_item(root)
		item.set_text(LINE_COLUMN, str(entry.get("number", 0)))
		item.set_text(CLAIM_COLUMN, claim_words(entry))
		item.set_metadata(LINE_COLUMN, entry)
		# The layers are told apart by colour as well as wording: a named entry is the strong claim,
		# the general reading is plainer, and unclaimed code is the one a reader goes to look at.
		var layer: String = str(entry.get("layer", ""))
		var tint: Color = Color(0.66, 0.74, 0.86)
		var means: String = "Arrived as a row that no lift-table entry names."
		if layer == EventSheetLiftReading.LAYER_ENTRY:
			tint = Color(0.55, 0.85, 0.55)
			means = "Claimed by name: a lift family and the entry in it."
		elif layer == EventSheetLiftReading.LAYER_CODE:
			tint = Color(0.90, 0.72, 0.42)
			means = "Nothing claims this line: it opens as code."
		item.set_custom_color(CLAIM_COLUMN, EventSheetPopupUI.readable_on_panel(tint))
		var tip: String = "%s\n%s" % [str(entry.get("text", "")).strip_edges(), EventSheetL10n.translate(means)]
		item.set_tooltip_text(LINE_COLUMN, tip)
		item.set_tooltip_text(CLAIM_COLUMN, tip)
	# Somebody typing keeps the line they are on. Otherwise the door opens on the first line nothing
	# claims: the lines a lift author came here for, picked without being hunted for by hand.
	var typing: bool = typed and _buffer.has_focus()
	var candidate: TreeItem = root.get_first_child()
	while candidate != null:
		var found: Dictionary = candidate.get_metadata(LINE_COLUMN)
		if (int(found.get("number", 0)) == _buffer.get_caret_line() + 1) if typing \
				else str(found.get("layer", "")) == EventSheetLiftReading.LAYER_CODE:
			_following = true
			candidate.select(LINE_COLUMN)
			_following = false
			_claims.scroll_to_item(candidate)
			break
		candidate = candidate.get_next()
	# TWO DIFFERENT QUESTIONS, said apart so they cannot read as a contradiction. The first two numbers
	# are about NAMING - did any vocabulary claim this line. The percentage is about DRAWING - how much
	# of the file the canvas shows as rows, which is the number the head bar's chip shows. A file can
	# draw entirely as rows and still have lines no vocabulary names; both are true at once.
	var counts: Dictionary = EventSheetLiftReading.layer_counts(reading)
	_tabs.set_tab_tooltip(LINES_TAB, EventSheetPopupUI.wrapped_tooltip(
		EventSheetL10n.translate("%d claimed by an entry · %d nothing claims · %d%% renders as rows rather than blocks") \
		% [int(counts.get(EventSheetLiftReading.LAYER_ENTRY, 0)),
		int(counts.get(EventSheetLiftReading.LAYER_CODE, 0)), EventSheetLiftReading.percent(reading)]))
	_update_draft_button()


## What the Read As column says of one line of a reading.
static func claim_words(entry: Dictionary) -> String:
	var layer: String = str(entry.get("layer", ""))
	if layer == EventSheetLiftReading.LAYER_ENTRY:
		return "%s: %s" % [str(entry.get("family", "")), str(entry.get("entry_id", ""))]
	if layer == EventSheetLiftReading.LAYER_CODE:
		return EventSheetL10n.translate("Stays code")
	return str(entry.get("claim", ""))


func _fill_diff(reading: Dictionary) -> void:
	if _diff == null:
		return
	_diff.clear()
	if bool(reading.get("identical", false)):
		_diff.push_color(EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
		_diff.add_text(EventSheetL10n.translate("Saves back the same."))
		_diff.pop()
		return
	var difference: Dictionary = reading.get("diff", {}) as Dictionary
	_diff.push_color(EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
	_diff.add_text(EventSheetL10n.translate("Line %d comes back different.") % int(difference.get("line", 0)))
	_diff.newline()
	_diff.add_text("%s: %s" % [EventSheetL10n.translate("Typed"), str(difference.get("expected", ""))])
	_diff.newline()
	_diff.add_text("%s: %s" % [EventSheetL10n.translate("Saved"), str(difference.get("got", ""))])
	_diff.pop()


func _fill_preview(reading: Dictionary) -> void:
	if _preview == null:
		return
	var sheet: EventSheetResource = reading.get("sheet", null) as EventSheetResource
	if sheet == null:
		return
	sheet.read_only = true
	if sheet.editor_style == null:
		var style: EventSheetEditorStyle = EventSheetEditorStyle.new()
		style.ensure_defaults()
		sheet.editor_style = style
	_preview.set_sheet(sheet)


# ── one line, both sides ────────────────────────────────────────────────────────


## Picking a line in the list takes the caret to it.
func _on_line_picked() -> void:
	_update_draft_button()
	if _following:
		return
	var item: TreeItem = _claims.get_selected()
	if item == null:
		return
	var line: int = int((item.get_metadata(LINE_COLUMN) as Dictionary).get("number", 1)) - 1
	if line >= _buffer.get_line_count() or line == _buffer.get_caret_line():
		return
	_following = true
	_seen_caret = line
	_buffer.set_caret_line(line)
	_buffer.center_viewport_to_caret()
	_following = false


## Moving the caret picks that line in the list. A blank line has none, so nothing stays picked.
func _on_caret_moved() -> void:
	# While the text is waiting to be read again the list's numbers are the old text's.
	if _following or _claims.get_root() == null or not _timer.is_stopped() or _buffer.get_caret_line() == _seen_caret:
		return
	_seen_caret = _buffer.get_caret_line()
	var candidate: TreeItem = _claims.get_root().get_first_child()
	while candidate != null:
		if int((candidate.get_metadata(LINE_COLUMN) as Dictionary).get("number", 0)) == _buffer.get_caret_line() + 1:
			break
		candidate = candidate.get_next()
	_following = true
	if candidate == null:
		_claims.deselect_all()
	else:
		candidate.select(LINE_COLUMN)
		_claims.scroll_to_item(candidate)
	_following = false
	_update_draft_button()


# ── the draft door ──────────────────────────────────────────────────────────────


## The door is only ever open on a line nothing claims. An entry drafted for a line that already
## lifts is a second spelling of a row that already exists, which is the one thing this window
## should not make easy.
func _update_draft_button() -> void:
	if _draft_button == null:
		return
	_draft_button.disabled = _selected_unclaimed_line().is_empty()
	_draft_button.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Select a line that stays code." if _draft_button.disabled \
		else "Take the selected unclaimed line to the by-example form and derive an entry from it."))


func _selected_unclaimed_line() -> String:
	if _claims == null:
		return ""
	var item: TreeItem = _claims.get_selected()
	if item == null:
		return ""
	var entry: Variant = item.get_metadata(LINE_COLUMN)
	if not (entry is Dictionary):
		return ""
	if str((entry as Dictionary).get("layer", "")) != EventSheetLiftReading.LAYER_CODE:
		return ""
	return str((entry as Dictionary).get("text", "")).strip_edges()


func _open_draft_form() -> void:
	var line: String = _selected_unclaimed_line()
	if line.is_empty():
		return
	if _draft_window == null:
		_build_draft_window()
	_draft_example.text = line
	_draft_id.text = _suggested_id(line)
	_draft_ace.text = ""
	_draft_result.clear()
	_draft_result.push_color(EventSheetPopupUI.muted_text_color())
	_draft_result.add_text(EventSheetL10n.translate("Mark each value span as [[name: text]], then check it."))
	_draft_result.pop()
	_fill_drafts_list()
	EventSheetPopupUI.popup_fitted(_draft_window)


## An id suggested from the line's own words - the identifiers in it, joined, lowercased. A
## suggestion only: it is an editable field, and the author renames it to whatever the family calls
## this spelling.
func _suggested_id(line: String) -> String:
	var words: PackedStringArray = PackedStringArray()
	var regex: RegEx = RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for hit: RegExMatch in regex.search_all(line):
		words.append(hit.get_string().to_snake_case())
		if words.size() >= 3:
			break
	return "_".join(words)


## What the example engine makes of the marked line, shown before anything is stored: the derived
## pattern and shape, or the refusal sentence naming what it could not answer mechanically.
func _check_draft() -> Dictionary:
	var derived: Dictionary = EventForgeLiftExample.entry(_draft_id.text.strip_edges(),
		_draft_ace.text.strip_edges(), _draft_example.text)
	_draft_result.clear()
	if derived.has(EventForgeLiftTable.REFUSAL_KEY):
		_draft_result.push_color(EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
		_draft_result.add_text(EventSheetL10n.translate("Refused: %s")
			% str(derived[EventForgeLiftTable.REFUSAL_KEY]))
		_draft_result.pop()
		return derived
	_draft_result.push_color(EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_OK))
	_draft_result.add_text(EventSheetL10n.translate("This example derives an entry."))
	_draft_result.pop()
	_draft_result.newline()
	_draft_result.add_text("\"pattern\": \"%s\"" % str(derived.get("pattern", "")))
	_draft_result.newline()
	_draft_result.add_text("\"shape\": \"%s\"" % str(derived.get("shape", "")))
	_draft_result.newline()
	_draft_result.add_text("\"slots\": %s" % str(derived.get("slots", {})))
	return derived


## Adds the draft to the ones this panel is holding and re-reads the buffer, so the line it was
## drafted from changes its claim in front of the author. A refused example is not stored.
func _append_draft() -> void:
	var derived: Dictionary = _check_draft()
	if derived.has(EventForgeLiftTable.REFUSAL_KEY):
		return
	_drafts.append({"id": _draft_id.text.strip_edges(), "ace_id": _draft_ace.text.strip_edges(),
		"example": _draft_example.text})
	EventSheetLiftReading.clear_cache()
	_fill_drafts_list()
	refresh()


# ── window construction ─────────────────────────────────────────────────────────


## Builds the window and returns it. Public because the preview harness parents it into its own host
## rather than into a dock, and because a window built by hand is the only way to photograph one.
func build_window() -> Window:
	_window = AcceptDialog.new()
	_window.title = EventSheetL10n.translate("Lift Workbench")
	_window.ok_button_text = EventSheetL10n.translate("Close")
	_window.exclusive = false
	_window.visible = false
	_draft_button = _window.add_button(EventSheetL10n.translate("Draft an Example…"), false)
	_draft_button.disabled = true
	_draft_button.pressed.connect(_open_draft_form)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = REFRESH_DELAY
	_timer.timeout.connect(refresh.bind(true))

	var split: HSplitContainer = HSplitContainer.new()
	_split = split
	_divider[1] = -roundi(EventSheetPalette.scaled_f(ROWS_SHIFT))
	split.custom_minimum_size = EventSheetPalette.scaled_f(1.0) * Vector2(960.0, 440.0)
	var left: VBoxContainer = EventSheetPopupUI.form_box()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_build_buffer())
	_diff = RichTextLabel.new()
	_diff.accessibility_name = EventSheetL10n.translate("What it saves back as")
	_diff.fit_content = true
	_diff.scroll_active = false
	_diff.selection_enabled = true
	_diff.focus_mode = Control.FOCUS_ALL
	_diff.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	left.add_child(_diff)
	split.add_child(left)
	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_child(_build_lines())
	_tabs.add_child(_build_rows())
	_tabs.set_tab_title(0, EventSheetL10n.translate("Lines"))
	_tabs.set_tab_title(1, EventSheetL10n.translate("As Rows"))
	_tabs.tab_changed.connect(_on_tab_changed)
	split.add_child(_tabs)
	_window.add_child(EventSheetPopupUI.margined(split))
	_window.add_child(_timer)
	_buffer.text = STARTER_BUFFER
	if _dock != null:
		_dock.add_child(_window)
	return _window


## The rows need more room than the list of lines, so each tab has its own place for the divider.
func _on_tab_changed(tab: int) -> void:
	_divider[_tab] = _split.split_offset
	_tab = tab
	_split.split_offset = _divider[tab]


## Replaces what is in the buffer and reads it at once, skipping the debounce. For a caller that
## already knows what it wants shown - the preview harness, or a test.
func set_buffer(source: String) -> void:
	if _buffer == null:
		build_window()
	_buffer.text = source
	refresh()


func _build_buffer() -> Control:
	_buffer = CodeEdit.new()
	_buffer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_buffer.gutters_draw_line_numbers = true
	_buffer.highlight_current_line = true
	_buffer.placeholder_text = EventSheetL10n.translate("Paste code here")
	_buffer.accessibility_name = _buffer.placeholder_text
	var mono: Font = EventSheetPopupUI.editor_font("source")
	if mono != null:
		_buffer.add_theme_font_override("font", mono)
	EventSheetPopupUI.configure_code_editor(_buffer)
	_buffer.text_changed.connect(func() -> void:
		if _buffer.text != _read_text:
			_timer.start())
	_buffer.caret_changed.connect(_on_caret_moved)
	return _buffer


func _build_lines() -> Control:
	_claims = EventSheetPopupUI.table(PackedStringArray(["Line", "Read as"]), 240.0, {LINE_COLUMN: 56})
	_claims.accessibility_name = EventSheetL10n.translate("What claims each line")
	_claims.select_mode = Tree.SELECT_ROW
	_claims.set_column_clip_content(CLAIM_COLUMN, true)
	_claims.set_column_title_alignment(CLAIM_COLUMN, HORIZONTAL_ALIGNMENT_LEFT)
	_claims.item_selected.connect(_on_line_picked)
	return _claims


func _build_rows() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	_preview = EventSheetViewport.new()
	_preview.set_ace_registry(_dock._ace_registry if _dock != null else EventSheetACERegistry.new())
	_preview.set_reading_mode(true)
	_preview.canvas_width_floor = ROWS_WIDTH
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.accessibility_name = EventSheetL10n.translate("The rows it opens as")
	scroll.add_child(_preview)
	return scroll


func _build_draft_window() -> void:
	_draft_window = AcceptDialog.new()
	_draft_window.title = EventSheetL10n.translate("Draft an Example")
	_draft_window.ok_button_text = EventSheetL10n.translate("Close")
	_draft_window.exclusive = false
	_draft_window.visible = false
	# A button added on the left goes before the ones already there: Clear Drafts, Check, Add Draft, Close.
	_draft_window.add_button(EventSheetL10n.translate("Add Draft"), false).pressed.connect(_append_draft)
	_draft_window.add_button(EventSheetL10n.translate("Check"), false).pressed.connect(func() -> void: _check_draft())
	var clear: Button = _draft_window.add_button(EventSheetL10n.translate("Clear Drafts"), false)
	clear.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Empties the drafts this window keeps, so every line they were claiming goes back to whatever claimed it before."))
	clear.pressed.connect(clear_drafts)
	var body: VBoxContainer = EventSheetPopupUI.form_box()
	body.custom_minimum_size.x = EventSheetPalette.scaled_f(640.0)
	var grid: GridContainer = PLAIN.grid(body)
	_draft_example = CodeEdit.new()
	_draft_example.custom_minimum_size = Vector2(0.0, EventSheetPalette.scaled_f(72.0))
	EventSheetPopupUI.configure_code_editor(_draft_example)
	PLAIN.row(grid, "Line", _draft_example, EventSheetL10n.translate("The line, with its value spans marked. A value span is [[name: text]], or [[name|fragment: text]] to say which fragment it is. Everything outside a span is matched literally."))
	_draft_id = LineEdit.new()
	_draft_ace = LineEdit.new()
	PLAIN.row(grid, "Entry id", _draft_id)
	PLAIN.row(grid, "Row it means", _draft_ace)
	_draft_result = _selectable_text(96.0)
	PLAIN.row(grid, "Derives", _draft_result, EventSheetL10n.translate("The entry this derives"))
	# The drafts stay in sight: they are asked first, so a claim they make has a visible cause.
	_drafts_list = _selectable_text(72.0)
	PLAIN.row(grid, "Drafts", _drafts_list, EventSheetL10n.translate("These are asked before every shipped spelling, in this window only. They are gone when it closes, and nothing on disk is written."))
	_draft_window.add_child(EventSheetPopupUI.margined(body))
	_window.add_child(_draft_window)


static func _selectable_text(height: float) -> RichTextLabel:
	var made: RichTextLabel = RichTextLabel.new()
	made.custom_minimum_size = Vector2(0.0, EventSheetPalette.scaled_f(height))
	made.selection_enabled = true
	made.focus_mode = Control.FOCUS_ALL
	return made
