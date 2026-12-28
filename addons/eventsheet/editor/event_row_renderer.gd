@tool
class_name EventSheetRowRenderer
extends RefCounted

const ROW_HEIGHT := EventSheetPalette.ROW_HEIGHT
## Where a gutter number drawn on an event's first line ends, measured in from the gutter's right
## edge - clear of the fold arrow that sits just past it.
const GUTTER_NUMBER_END_INSET := 2.0
const INDENT_WIDTH := EventSheetPalette.INDENT_WIDTH
const FONT_SIZE := EventSheetPalette.FONT_SIZE
const BG_0 = EventSheetPalette.BG_0
const BG_1 = EventSheetPalette.BG_1
const TEXT_PRIMARY = EventSheetPalette.TEXT_PRIMARY
const TEXT_SECONDARY = EventSheetPalette.TEXT_SECONDARY
const TEXT_MUTED = EventSheetPalette.TEXT_MUTED
const COLOR_OBJECT = EventSheetPalette.COLOR_OBJECT
const COLOR_ACTION = EventSheetPalette.COLOR_ACTION
const COLOR_TRIGGER = EventSheetPalette.COLOR_TRIGGER
const COLOR_VALUE = EventSheetPalette.COLOR_VALUE
const ROW_VERTICAL_CENTER_RATIO := 0.5
const FONT_BASELINE_OFFSET_RATIO := 0.35
## How wide the stroke a bold run is drawn with is, in pixels: the glyphs' own outline in their own
## colour, so the weight is added evenly round each glyph rather than smeared to one side.
const BOLD_OUTLINE_SIZE := 1
## The meta a bold face carries, so _draw_text knows to stroke it.
const BOLD_FACE_META := &"eventsheet_bold_face"
## The bold face of each font a row has drawn with, {Font: FontVariation}.
static var _bold_fonts: Dictionary = {}
# The "or" divider between two OR'd conditions: the rule sits this far above the line it divides
# from the one before (the same 3px pad the layout gives a line's spans, so the rule lands in the
# middle of the gap), inset from the lane's edges, with this much air between the word and its rule.
const OR_DIVIDER_GAP := 3.0
const OR_DIVIDER_INSET := 4.0
const OR_DIVIDER_WORD_GAP := 6.0
# Object icon drawn before the object label in ACE cells (event-sheet grammar). Event-sheet
# framing: the icon sits centred on a subtle rounded plate (the "{my}" icon chip), so icons
# read as a tidy column instead of loose glyphs. The advance must stay in sync with
# _measure_span_width in the viewport or hit-testing drifts.
const OBJECT_ICON_SIZE := 14.0
const OBJECT_ICON_PLATE_SIZE := 18.0
const OBJECT_ICON_ADVANCE := 23.0
## The advance after a line's icon in the look that nests by lines: the bare icon and a 4 px gap, so the
## object's name stands 18 px past the lane's padding.
const BARE_ICON_ADVANCE := 18.0
## The look that nests by lines gives the event number a column of its own, then one slot of the
## indent step per level; a level's line stands NESTING_LINE_INSET into its slot.
const NATIVE_NUMBER_COLUMN := 34.0
const NESTING_LINE_INSET := 8.0
const NUMBER_COLUMN_INSET := 8.0
## The fold arrow of the look that nests by lines: a filled triangle this wide, centred in its slot.
const FOLD_TRIANGLE_SIDE := 9.0
## The cross an inverted condition leads its words with (the square it is painted in, the X filling
## its middle half), and the room it takes before them.
const INVERTED_MARK_SIDE := 18.0
const INVERTED_MARK_ADVANCE := 13.0
## The tile an object icon sits on: a neutral grey a step off the lane, lighter under pale ink (a
## dark sheet) and darker under dark ink (a light one), so the tile reads in both.
const OBJECT_ICON_TILE_DARK := EventSheetPalette.COLOR_OBJECT_ICON_TILE_DARK
const OBJECT_ICON_TILE_LIGHT := EventSheetPalette.COLOR_OBJECT_ICON_TILE_LIGHT
# A colour value's square, drawn into a gap of spaces ahead of the value inside its span's text. The box
# size and the gap are constants here, and the width the span must RESERVE for them is derived from the
# same numbers, so a square can lead any value in a row without painting over whatever follows it.
const SWATCH_MIN_BOX := 8.0
const COLOUR_SQUARE_RATIO := 0.9
const COLOUR_GAP_AFTER := 4.0
const COLOUR_CHECK_LIGHT := Color(1.0, 1.0, 1.0, 1.0)
const COLOUR_CHECK_DARK := Color(0.7, 0.7, 0.7, 1.0)
const COLOUR_HDR_MARK := Color(1.0, 1.0, 1.0, 0.95)
const COLOUR_HDR_MARK_EDGE := Color(0.0, 0.0, 0.0, 0.7)
# The rule down the left edge of a variable row, in logical pixels.
const VARIABLE_ROW_RULE_WIDTH := 1.0

## The washes that now carry a state a stripe used to share with them: how strongly a flagged row, a
## row firing right now and a language block are tinted over their lanes.
const ERROR_WASH_ALPHA := 0.12
const FIRING_WASH_ALPHA := 0.22
const LANGUAGE_BLOCK_WASH_ALPHA := 0.08
## The cannot-run wash (a finding that says the line cannot run).
const CANNOT_RUN_WASH_ALPHA := 0.10
## How much of a variable card's row the card fills: 28 px of the 32 the row takes, the rest the gap.
const VARIABLE_CARD_FILL := 28.0 / 32.0
## How much of the variable rule's colour a block-closing hairline keeps - a whisper of the same
## lilac, so the break reads without competing with the rows it separates.
const BLOCK_HAIRLINE_ALPHA := 0.45
## The room an elided `elide` span leaves between its ellipsis and the span after it.
const ELIDE_GAP := 8.0
## How far, in luminance, the object hairline must stand off its lane to be drawn in its own colour.
const HAIRLINE_MIN_CONTRAST := 0.06
## The drawn marks of a row (trigger icon, System and input glyphs, object hairline, divider grip,
## variable word ranges): paint only, kept in one file the tooltip and the suite ask too.
const NativeRowMarks := preload("res://addons/eventsheet/editor/interaction/native_row_marks.gd")

# How a region fence paints in its own colour: the faintest wash behind the opening head, a
# firm rule at the left edge of both fences, and the dash rhythm the badge and the body rule share.
# Alphas, not colours: the hue is always the region's own, so no theme token is involved.
const REGION_ROW_WASH_ALPHA := 0.06
const REGION_RULE_ALPHA := 0.75
const REGION_DASH_LENGTH := 3.0

## How far below the text baseline a tune-me mark sits, as a fraction of the font size, and how much
## of the muted ink it keeps. Both are small: the mark has to be findable without competing with the
## words it sits under, which are the thing the reader came to read.
const TUNE_MARK_DROP_RATIO := 0.22
const TUNE_MARK_ALPHA := 0.9
## The dots under a word that opens a hover card: shorter than a tune mark's dashes, so the two
## marks never read as one.
const HOVER_CARD_DOT_LENGTH := 1.5

## The door under a proven noun in a comment: a solid hairline at the same drop as the tune mark,
## in the comment's own ink. It is a rule rather than a colour change on purpose - a note is prose,
## and re-tinting words inside a sentence would make the sentence harder to read than the doors are
## worth.
const DOOR_RULE_ALPHA := 0.85
const DOOR_RULE_WIDTH := 1.0

# One shared plate StyleBox (this draws once per icon per frame on a virtualized canvas -
# never allocate it inside the draw loop).
static var _icon_plate_styles: Dictionary = {}
## The state wash helper, loaded by path the first time a row wears a state (it is no part of the first open).
static var _wash_helper: Object = null
# The variable cards' boxes, one per fill / edge / radius (a handful per session).
static var _variable_card_boxes: Dictionary = {}

# Stamped by the viewport ONCE per _draw frame (it is constant across the frame): the
# per-row alternative - a dynamic control.get() in the draw loop - is exactly the lookup
# the rule above forbids.
var show_event_numbers: bool = true
## The ink of the event's number while the row has a finding (amber, red when severe); clear = the margin's own.
var _gutter_attention_ink: Color = Color(0.0, 0.0, 0.0, 0.0)
## The washes the row being drawn wears (an error, a line that cannot run, a row firing), kept so the cell plates drawn
## AFTER them can take the same tint: a plate is opaque, and a wash laid under it never shows through.
var _plate_washes: Array[Color] = []
## Stamped the same way: the Event Trace hit-count lens (View > Row Hit Counts, ships OFF).
## While false NOTHING below is drawn and the gutter paints exactly as it always has.
var show_hit_counts: bool = false
## And the other half of the same lens: the profiled run's milliseconds (View > Costs In The Sheet,
## also OFF). Costs and counts share ONE chip - the gutter is 20px wide and holds one number - so
## when both are on the cost is the one shown and the count is one hover away.
var show_costs: bool = false
## Stamped the same way: View > Trigger Icons (ships ON). Draw-only, in the slot every event row
## already reserves beside its margin, so with it false the row paints exactly as before.
var show_trigger_icons: bool = true
## And View > Value Glyphs / View > Variable Badges (both ship ON): a variable row's type colour,
## value glyphs and italic note, and the badge tiles at its right. With both false a variable row
## paints exactly as before.
var show_value_glyphs: bool = true
var show_variable_badges: bool = true
## And View > Add Links On Hover (ships ON): "Add condition" and "Add action" drawn as link words
## under the lanes of the hovered event, the selected one and an empty lane. False paints the add
## affordances exactly as before - the pills, in the same places. Draw-only either way: the two
## spans are the same spans in the same places, so no row, no reading and no hit target moves.
var show_hover_add_links: bool = true
const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")
const NativeHeadMarks := preload("res://addons/eventsheet/editor/interaction/native_head_marks.gd")

# ── The hit-count chip (LEFT MARGIN ONLY - never a cell, never program text) ──
# Height/inset of the small count chip that stacks under the event number in the 20px gutter.
const HIT_CHIP_HEIGHT := 11.0
const HIT_CHIP_INSET := 1.5
# The chip's and the margin number's colours come from the theme (theme/run_marks.gd).
const RUN_MARKS_PATH := "res://addons/eventsheet/theme/run_marks.gd"

## The reading tokens a style-less draw falls back to (a headless measure, a preview with no style).
## Built once and kept, because draw_row runs per row per frame and a fresh Resource each time would
## allocate through the whole sheet.
static var _fallback_reading: EventSheetReadingStyle = null


static func _fallback_reading_style() -> EventSheetReadingStyle:
	if _fallback_reading == null:
		_fallback_reading = EventSheetReadingStyle.new()
	return _fallback_reading


## The same idea for the row shell tokens, so a style-less draw never has to spell a colour out.
static var _fallback_event: EventSheetEventStyle = null


static func _fallback_event_style() -> EventSheetEventStyle:
	if _fallback_event == null:
		_fallback_event = EventSheetEventStyle.new()
	return _fallback_event


## The fixed object-name column width for a span's lane (0 = flow, the classic behavior).
## One resolver shared by the draw, the width measure, and the text-origin hit-test so the
## three can never disagree about where display text starts.
## `text` shortened with a trailing ellipsis until it fits `max_width`. Godot's draw_string takes a
## width but CLIPS at it - a name in a user-draggable column would be sliced through a glyph, which is
## eliding avoids. Returns the text untouched when it already fits (the common case),
## so the measuring loop only ever runs on a name that is actually too long for its column.
## `text` as an `elide` span draws it in `max_width`: whole when it fits, and otherwise elided short
## of the edge by ELIDE_GAP, so the ellipsis never touches the span the layout put after it.
static func elide_with_gap(text: String, max_width: float, font: Font, font_size: int) -> String:
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
		return text
	return _elide(text, maxf(max_width - ELIDE_GAP, 1.0), font, font_size)


static func _elide(text: String, max_width: float, font: Font, font_size: int) -> String:
	if max_width <= 0.0 or font == null:
		return text
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
		return text
	var trimmed: String = text
	while trimmed.length() > 1:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		if font.get_string_size(trimmed + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
			return trimmed + "…"
	return "…"


## The hairline that marks an object column's right edge inside a cell - the event-sheet permanent
## sub-lane split. It sits ON the boundary the resize grab tests against, so what you see is exactly
## what you can drag. Skipped for a cell too short to show it.
##
## It is drawn in the theme's object hairline colour, short of the cell's top and bottom so it reads
## as the divider between the name and the sentence. It deliberately does NOT reuse
## lane_divider_color: that token is tuned to separate the lanes over the SHEET BACKGROUND, and
## against a filled cell it can land within a few values of the fill. For the same reason a hairline
## colour that would vanish against the lane it sits on (several themes state it close to their
## divider) falls back to the column's own label colour, faint, which reads on either lane.
static func _draw_object_column_separator(control: CanvasItem, span: EventSheetSemanticSpan, boundary_x: float, event_style: EventSheetEventStyle) -> void:
	if event_style == null or span == null or span.rect.size.y <= 4.0:
		return
	var span_lane: String = str((span.metadata as Dictionary).get("lane", "")) if span.metadata is Dictionary else ""
	var lane_fill: Color = event_style.action_lane_color if span_lane == "action" else event_style.condition_lane_color
	var hairline: Color = event_style.object_hairline_color
	if absf(hairline.get_luminance() - lane_fill.get_luminance()) * hairline.a < HAIRLINE_MIN_CONTRAST:
		var label_ink: Color = event_style.object_label_color
		hairline = Color(label_ink.r, label_ink.g, label_ink.b, 0.30)
	control.draw_rect(NativeRowMarks.object_hairline_rect(span.rect, boundary_x), hairline, true)


## The object column actually in force for a lane. THE one resolver - draw, measure, hit-test and the
## drag boundary all come through here, so they can never disagree about where the column ends.
##
## `lane_width` bounds it. A column is a themed/dragged number in logical pixels with no idea how much
## lane it is being asked to occupy: the shipped 130px default against the 160px minimum conditions
## lane pushed the display text 48px PAST the lane divider on a narrow sheet (measured at a 420px
## canvas), so the text vanished on any docked panel or split view. The column may take at most half
## of its lane - the row's OWN lane, so a nested event's narrower lane gives way first - and the text
## it is labelling keeps the other half. Pass 0 (the
## default) only where the lane is genuinely unknown - the bound is then skipped, as before.
## The most of its lane a fixed name column may take: half, so the words beside it keep the rest.
const OBJECT_COLUMN_LANE_SHARE := 0.5
## The gap a column keeps after its widest object name.
const OBJECT_LABEL_PAD := 8.0


## How far a line's words move past its object icon: the plate's advance, or the bare icon's in the
## look that nests by lines. The renderer, the layout and the hit-test all read it here, so the room
## measured is the room drawn.
static func object_icon_advance(event_style: EventSheetEventStyle) -> float:
	return BARE_ICON_ADVANCE if event_style != null and event_style.sub_event_strips else OBJECT_ICON_ADVANCE


static func object_column_width_for(event_style: EventSheetEventStyle, lane: String, lane_width: float = 0.0, label_floor: float = 0.0) -> float:
	if event_style == null:
		return 0.0
	var column: float = 0.0
	match lane:
		"condition":
			column = float(event_style.condition_object_column_width)
		"action":
			column = float(event_style.action_object_column_width)
	if column <= 0.0:
		return 0.0  # flow mode: text follows each label
	column = maxf(column, label_floor + OBJECT_LABEL_PAD) if label_floor > 0.0 else column
	return minf(column, lane_width * OBJECT_COLUMN_LANE_SHARE) if lane_width > 0.0 else column


## The side of a colour value's square, at the size the text beside it draws at - so the square grows
## with the row and with the editor's scale, and stands at the height of the words.
static func swatch_box_for(draw_font_size: int) -> float:
	return maxf(float(draw_font_size) * COLOUR_SQUARE_RATIO, SWATCH_MIN_BOX)


## The room a colour square takes inside the text it leads: the gap string is spaces, so the text the
## square stands in front of is measured and drawn like any other and the square is drawn into the hole.
## One function for the measure, the draw and the hit-test, so they can never disagree.
static func colour_gap_text(font: Font, draw_font_size: int) -> String:
	var wanted: float = swatch_box_for(draw_font_size) + COLOUR_GAP_AFTER
	var space: float = maxf(font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x, 1.0)
	return " ".repeat(maxi(int(ceil(wanted / space)), 1))


## The marks of a span that stand as a square: sorted by where they lead.
static func colour_square_marks(metadata: Dictionary) -> Array:
	var found: Array = []
	for mark: Variant in metadata.get("colour_marks", []):
		if mark is Dictionary and bool((mark as Dictionary).get("square", true)):
			found.append(mark)
	found.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return int(left["at"]) < int(right["at"]))
	return found


## What a span's text measures at, beyond its own words, because of the squares leading its colours.
static func colour_gap_width(metadata: Dictionary, font: Font, draw_font_size: int) -> float:
	var marks: Array = colour_square_marks(metadata)
	if marks.is_empty():
		return 0.0
	return float(marks.size()) * font.get_string_size(colour_gap_text(font, draw_font_size), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x


## `text` with a gap put in front of each square mark.
static func text_with_colour_gaps(text: String, marks: Array, gap: String) -> String:
	var out: String = ""
	var cursor: int = 0
	for mark: Dictionary in marks:
		var at: int = clampi(int(mark["at"]), cursor, text.length())
		out += text.substr(cursor, at - cursor) + gap
		cursor = at
	return out + text.substr(cursor)


## `[start, length, ...]` ranges moved to where the gaps put the text they cover: a range that starts at or
## after a mark moves right by one gap, a range a mark falls inside grows by one.
static func ranges_with_colour_gaps(ranges: Array, marks: Array, gap_length: int) -> Array:
	if marks.is_empty():
		return ranges
	var moved: Array = []
	for entry: Variant in ranges:
		if not (entry is Array) or (entry as Array).size() < 2:
			moved.append(entry)
			continue
		var start: int = int((entry as Array)[0])
		var length: int = int((entry as Array)[1])
		var shift: int = 0
		var grow: int = 0
		for mark: Dictionary in marks:
			var at: int = int(mark["at"])
			if at <= start:
				shift += gap_length
			elif at < start + length:
				grow += gap_length
		var copy: Array = (entry as Array).duplicate()
		copy[0] = start + shift
		copy[1] = length + grow
		moved.append(copy)
	return moved


## Styled segments with the same gaps put in the segment each mark falls in.
static func segments_with_colour_gaps(segments: Array, marks: Array, gap: String) -> Array:
	var moved: Array = []
	var offset: int = 0
	var mark_index: int = 0
	for position: int in range(segments.size()):
		var copy: Dictionary = (segments[position] as Dictionary).duplicate()
		var piece: String = str(copy.get("text", ""))
		var last: bool = position == segments.size() - 1
		var local: Array = []
		while mark_index < marks.size() and (int((marks[mark_index] as Dictionary)["at"]) < offset + piece.length() or last):
			local.append({"at": maxi(int((marks[mark_index] as Dictionary)["at"]) - offset, 0)})
			mark_index += 1
		copy["text"] = text_with_colour_gaps(piece, local, gap)
		offset += piece.length()
		moved.append(copy)
	return moved


## Paints the squares a span's colour marks stand for, into the gaps `text_with_colour_gaps` left, and
## stamps each square's rect (and the rect of the value beside it) back on the span for the click, the
## hover and the right-click to hit-test. `drawn_text` is the text WITH the gaps.
func _draw_colour_squares(control: CanvasItem, span: EventSheetSemanticSpan, marks: Array, drawn_text: String,
		gap_length: int, text_x: float, font: Font, draw_font_size: int, reading: EventSheetReadingStyle) -> void:
	var rects: Array = []
	var value_rects: Array = []
	var side: float = swatch_box_for(draw_font_size)
	for index: int in range(marks.size()):
		var mark: Dictionary = marks[index]
		var gap_at: int = clampi(int(mark["at"]) + index * gap_length, 0, drawn_text.length())
		var square_x: float = text_x + font.get_string_size(drawn_text.substr(0, gap_at), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
		var square := Rect2(square_x, span.rect.position.y + (span.rect.size.y - side) * 0.5, side, side)
		if square.end.x > span.rect.end.x:
			rects.append(Rect2())
			value_rects.append(Rect2())
			continue
		_draw_colour_square(control, square, mark, reading)
		rects.append(square)
		var value_end: int = clampi(gap_at + gap_length + int(mark.get("len", 0)), gap_at, drawn_text.length())
		var value_width: float = font.get_string_size(drawn_text.substr(gap_at, value_end - gap_at), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
		value_rects.append(Rect2(square_x, span.rect.position.y, minf(value_width, maxf(span.rect.end.x - square_x, 0.0)), span.rect.size.y))
	span.metadata["colour_square_rects"] = rects
	span.metadata["colour_value_rects"] = value_rects
	span.metadata["colour_square_marks"] = marks


## One colour square: the checkerboard first when the colour is see-through, the colour over it, a hairline
## frame, and the small corner mark of a colour brighter than the screen can show.
func _draw_colour_square(control: CanvasItem, square: Rect2, mark: Dictionary, reading: EventSheetReadingStyle) -> void:
	var fill: Color = mark.get("color", COLOUR_CHECK_LIGHT)
	if fill.a < 0.999:
		var cell: float = maxf(floorf(square.size.x / 3.0), 2.0)
		control.draw_rect(square, COLOUR_CHECK_LIGHT, true)
		var rows: int = int(ceil(square.size.y / cell))
		var columns: int = int(ceil(square.size.x / cell))
		for row_index: int in range(rows):
			for column_index: int in range(columns):
				if (row_index + column_index) % 2 == 1:
					var piece := Rect2(square.position + Vector2(column_index, row_index) * cell, Vector2(cell, cell))
					control.draw_rect(piece.intersection(square), COLOUR_CHECK_DARK, true)
	control.draw_rect(square, fill, true)
	control.draw_rect(square, reading.color_swatch_border_color, false, 1.0)
	if bool(mark.get("hdr", false)):
		var corner: float = maxf(square.size.x * 0.42, 3.0)
		var tip: Vector2 = square.position + Vector2(square.size.x, 0.0)
		control.draw_colored_polygon(PackedVector2Array([tip - Vector2(corner, 0.0), tip, tip + Vector2(0.0, corner)]), COLOUR_HDR_MARK)
		control.draw_polyline(PackedVector2Array([tip - Vector2(corner, 0.0), tip + Vector2(0.0, corner)]), COLOUR_HDR_MARK_EDGE, 1.0)


static func _object_icon_plate_style(ink: Color) -> StyleBoxFlat:
	var dark_sheet: bool = ink.get_luminance() > 0.5
	if not _icon_plate_styles.has(dark_sheet):
		var style := StyleBoxFlat.new()
		style.bg_color = OBJECT_ICON_TILE_DARK if dark_sheet else OBJECT_ICON_TILE_LIGHT
		style.set_corner_radius_all(3)
		_icon_plate_styles[dark_sheet] = style
	return _icon_plate_styles[dark_sheet]


const BADGE_FONT_SIZE_DELTA := 1
const BADGE_MIN_HORIZONTAL_PADDING := 1.0
const SELECTION_OUTLINE_LIGHTEN := 0.28
const SELECTION_OUTLINE_ALPHA := 0.92
## How thick the frame around a selected EVENT is. Two pixels rather than the single-cell rows'
## one, because it has to read as the shape holding both lanes rather than as another cell edge.
const SELECTION_OUTLINE_WIDTH := 2
const SPAN_SELECT_OUTLINE_LIGHTEN := 0.3
const SPAN_SELECT_OUTLINE_ALPHA := 0.95
## How much of its own ink a selected cell (a chip) takes over its plate: a lighter hold when several are selected.
const CHIP_SELECT_FILL_ALPHA := 0.28
const CHIP_SELECT_FILL_ALPHA_MULTI := 0.20
## On a row that wears a state wash (an error, a line that cannot run, a firing event) the cell is already tinted, so the
## selection takes the lighter hold too: the object name, which keeps its colour in every look, reads on the pair.
const CHIP_SELECT_FILL_ALPHA_STATED := 0.20
const SPAN_HOVER_OUTLINE_LIGHTEN := 0.28


## Event-sheet-style insert marker: arrowheads at both ends of a thin drop line so the insert point
## reads instantly (mirrors the tree-insert-mark).
func _draw_insert_marker_arrows(control: CanvasItem, line_rect: Rect2, color: Color) -> void:
	var mid_y: float = line_rect.get_center().y
	var arrow: float = 5.0
	control.draw_colored_polygon(PackedVector2Array([
		Vector2(line_rect.position.x, mid_y - arrow),
		Vector2(line_rect.position.x + arrow, mid_y),
		Vector2(line_rect.position.x, mid_y + arrow)
	]), color)
	control.draw_colored_polygon(PackedVector2Array([
		Vector2(line_rect.end.x, mid_y - arrow),
		Vector2(line_rect.end.x - arrow, mid_y),
		Vector2(line_rect.end.x, mid_y + arrow)
	]), color)


## The bold face of `font`: the same font, marked so _draw_text strokes each glyph's outline in its
## own colour as it fills it. The advances are the regular face's to the pixel, so a bold run never
## moves the words the layout put after it (an emboldened variation measures wider and did). Bold
## used to be the regular text drawn twice, 0.7 px apart - which at row size reads as a smear, not as
## weight. One face per font for the session.
static func bold_font(font: Font) -> Font:
	if font == null:
		return font
	var cached: Variant = _bold_fonts.get(font)
	if cached is Font:
		return cached
	var bold := FontVariation.new()
	bold.base_font = font
	bold.set_meta(BOLD_FACE_META, true)
	_bold_fonts[font] = bold
	return bold


## Draws ACE text with its parameter values highlighted (event-sheet-style): plain segments use the
## base colour, value segments (numbers / quoted strings / booleans, precomputed at span
## build) use the value colour. Segments advance by measured logical width and stop at the
## clip width.
## Bold overlay for the substituted parameter runs: each [start, length] re-draws its text over the
## base pass in the bold face (bold_font), at the same x - the stroke adds weight evenly and the
## advances are the regular face's, so the layout metrics stay untouched.
## A run is split at value-range boundaries so every piece re-draws in the colour the base
## pass gave it: tinted values stay tinted, plain expressions stay the base colour.
func _draw_param_emphasis(
	control: CanvasItem,
	baseline: Vector2,
	text: String,
	param_ranges: Array,
	value_ranges: Array,
	max_width: float,
	font: Font,
	font_size: int,
	base_color: Color,
	value_color: Color,
	string_color: Color,
	bool_color: Color,
	muted_color: Color = TEXT_MUTED,
	variable_color: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var limit: float = baseline.x + max_width
	for run: Array in emphasis_runs(text, param_ranges, value_ranges, font, font_size):
		var x: float = baseline.x + float(run[0])
		var kind: Variant = run[2]
		var run_color: Color = base_color
		if kind == "string":
			run_color = string_color
		elif kind == "bool":
			run_color = bool_color
		elif kind == "muted":
			run_color = muted_color
		elif kind == NativeRowMarks.WORD_VARIABLE:
			run_color = variable_color if variable_color.a > 0.01 else base_color
		elif kind != null:
			run_color = value_color
		if x < limit:
			_draw_text(control, Vector2(x, baseline.y), str(run[1]), limit - x, bold_font(font), font_size, run_color)


## The pieces the bold overlay draws, as [x from the text's left edge, text, the value range's kind
## or null for plain]. A run is split at the value ranges' edges, and its x is where the BASE pass
## (`_draw_text_with_values`) put the same character. That pass draws piece by piece, each shaped
## on its own, and pieces measured one by one do not add up to the prefix measured whole - a pixel
## or more per piece - so an overlay placed by the whole prefix landed beside the word it re-draws and
## a variable in the sentence ("at acceleration") read as two smeared copies. Static and pure, so
## the positions are pinned without a canvas.
static func emphasis_runs(text: String, param_ranges: Array, value_ranges: Array, font: Font,
		font_size: int) -> Array:
	var runs: Array = []
	for entry: Variant in param_ranges:
		if not (entry is Array) or (entry as Array).size() < 2:
			continue
		var start: int = int((entry as Array)[0])
		var length: int = int((entry as Array)[1])
		if start < 0 or length <= 0 or start >= text.length():
			continue
		length = mini(length, text.length() - start)
		var cursor: int = start
		var end: int = start + length
		while cursor < end:
			var run_end: int = end
			var run_kind: Variant = null
			for value_range: Variant in value_ranges:
				if not (value_range is Array) or (value_range as Array).size() < 2:
					continue
				var value_start: int = int((value_range as Array)[0])
				var value_end: int = value_start + int((value_range as Array)[1])
				if cursor >= value_start and cursor < value_end:
					run_end = mini(end, value_end)
					run_kind = str((value_range as Array)[2]) if (value_range as Array).size() >= 3 else ""
					break
				elif value_start > cursor:
					run_end = mini(run_end, value_start)
			var run_text: String = text.substr(cursor, run_end - cursor)
			if not run_text.is_empty():
				runs.append([base_pass_x(text, cursor, value_ranges, font, font_size), run_text, run_kind])
			cursor = maxi(run_end, cursor + 1)
	return runs


## Where `_draw_text_with_values` draws the character at `offset`, from the text's left edge: the
## widths of the pieces it drew before it, each measured as it was drawn, plus the part of its own
## piece in front of it. Walks the ranges exactly as that pass does, skipping one that starts inside
## a piece already drawn.
static func base_pass_x(text: String, offset: int, value_ranges: Array, font: Font, font_size: int) -> float:
	var x: float = 0.0
	var cursor: int = 0
	for range_entry: Variant in value_ranges:
		if not (range_entry is Array) or (range_entry as Array).size() < 2:
			continue
		var start: int = int((range_entry as Array)[0])
		var length: int = int((range_entry as Array)[1])
		if start < cursor or start >= text.length():
			continue
		if offset <= start:
			return x + _measured(text.substr(cursor, offset - cursor), font, font_size)
		x += _measured(text.substr(cursor, start - cursor), font, font_size)
		if offset <= start + length:
			return x + _measured(text.substr(start, offset - start), font, font_size)
		x += _measured(text.substr(start, length), font, font_size)
		cursor = start + length
	return x + _measured(text.substr(cursor, offset - cursor), font, font_size)


static func _measured(piece: String, font: Font, font_size: int) -> float:
	return 0.0 if piece.is_empty() else font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func _draw_text_with_values(
	control: CanvasItem,
	baseline: Vector2,
	text: String,
	value_ranges: Array,
	max_width: float,
	font: Font,
	font_size: int,
	base_color: Color,
	value_color: Color = COLOR_VALUE,
	string_color: Color = COLOR_VALUE,
	bool_color: Color = COLOR_VALUE,
	muted_color: Color = TEXT_MUTED,
	variable_color: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var cursor: int = 0
	var x: float = baseline.x
	var limit: float = baseline.x + max_width
	for range_entry in value_ranges:
		if not (range_entry is Array) or (range_entry as Array).size() < 2:
			continue
		var start: int = int(range_entry[0])
		var length: int = int(range_entry[1])
		if start < cursor or start >= text.length():
			continue
		var plain: String = text.substr(cursor, start - cursor)
		if not plain.is_empty() and x < limit:
			_draw_text(control, Vector2(x, baseline.y), plain, limit - x, font, font_size, base_color)
			x += font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		# Typed value tint: the trailing kind picks the hue; numbers keep value_color.
		var value_col: Color = value_color
		if (range_entry as Array).size() >= 3:
			match str(range_entry[2]):
				"string":
					value_col = string_color
				"bool":
					value_col = bool_color
				# A reading's LEAD - the `effect.` in front of a shader dial's name, the same device an
				# autoload's name is read with. It says what the name belongs to, which a reader needs
				# once and then stops reading, so it is drawn quietly and the name is not.
				"muted":
					value_col = muted_color
				# A variable's name inside the sentence (NativeRowMarks.WORD_VARIABLE), where the theme
				# gives names a colour.
				"variable":
					value_col = variable_color if variable_color.a > 0.01 else base_color
		var value_text: String = text.substr(start, length)
		if not value_text.is_empty() and x < limit:
			_draw_text(control, Vector2(x, baseline.y), value_text, limit - x, font, font_size, value_col)
			x += font.get_string_size(value_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		cursor = start + length
		if x >= limit:
			return
	var tail: String = text.substr(cursor)
	if not tail.is_empty() and x < limit:
		_draw_text(control, Vector2(x, baseline.y), tail, limit - x, font, font_size, base_color)


# ── The collapsed row's one-line summary ──────────────────────────────────────────────────────
# A sheet is browsed by collapsing, so a collapsed block that shows nothing about what it holds
# has hidden the very thing you collapsed it to find. Each collapsed row therefore trails a
# muted phrase naming its first rows. It is DRAW-ONLY: it reserves no width, is never measured
# and is never hit-tested, so it cannot move a single glyph of the row it follows.

## The gap between the row's own text and its summary, and the margin kept clear at the right
## edge. 1x-authored metrics - scaled for the running editor like all other chrome.
const SUMMARY_GAP := 10.0
const SUMMARY_RIGHT_INSET := 8.0
const SUMMARY_ALPHA := 0.75


func _draw_collapsed_summary(control: CanvasItem, row_rect: Rect2, row_data: EventRowData, font: Font, font_size: int) -> void:
	if not row_data.folded or row_data.children.is_empty() or font == null:
		return
	if not control.has_method("collapsed_row_summary"):
		return
	var summary: String = str(control.collapsed_row_summary(row_data))
	if summary.is_empty() or row_data.spans.is_empty():
		return
	# A head bar (the file's line, its Input, its variables, its behaviors) already says on its one
	# line what its members are; the echo of those members trailing it doubled every word.
	var lead_meta: Variant = row_data.spans[0].metadata
	if lead_meta is Dictionary and str((lead_meta as Dictionary).get("kind", "")) in ["head_bar", "pack_head_group"]:
		return
	# The summary follows the row's FIRST line: a header that stacks (a verb row with input
	# chips) keeps its summary beside the line that names it, not floating past the last one.
	# The line is found by the spans' own line_index, not by matching their y: a BADGE is inset
	# vertically inside its column, so a row that LEADS with one (a trigger, a function's
	# `ƒ Functions ▸ On <name>`) matched nothing but the badge and drew the summary straight over
	# the object name that followed it.
	var first_line_top: float = row_data.spans[0].rect.position.y
	var first_line_height: float = row_data.spans[0].rect.size.y
	var text_end: float = row_data.spans[0].rect.end.x
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null:
			continue
		var line_index: int = int((span.metadata as Dictionary).get("line_index", 0)) if span.metadata is Dictionary else 0
		if line_index != 0:
			continue
		first_line_top = minf(first_line_top, span.rect.position.y)
		first_line_height = maxf(first_line_height, span.rect.size.y)
		text_end = maxf(text_end, span.rect.end.x)
	var start_x: float = text_end + EventSheetPalette.scaled_f(SUMMARY_GAP)
	var max_width: float = row_rect.end.x - EventSheetPalette.scaled_f(SUMMARY_RIGHT_INSET) - start_x
	if max_width <= EventSheetPalette.scaled_f(SUMMARY_GAP):
		return
	var baseline := Vector2(
		start_x,
		first_line_top + (first_line_height * ROW_VERTICAL_CENTER_RATIO) + (font_size * FONT_BASELINE_OFFSET_RATIO)
	)
	_draw_text(
		control,
		baseline,
		_elide(summary, max_width, font, font_size),
		max_width,
		font,
		font_size,
		Color(TEXT_MUTED.r, TEXT_MUTED.g, TEXT_MUTED.b, SUMMARY_ALPHA)
	)


## Draws text crisply under the viewport's zoom: the canvas transform scales geometry, but
## glyphs scaled that way blur (zoom in) or alias (zoom out). This rasterizes the text at its
## final physical pixel size in identity space instead, then restores the zoom transform.
func _draw_text(
	control: CanvasItem,
	baseline: Vector2,
	text: String,
	max_width: float,
	font: Font,
	font_size: int,
	color: Color
) -> void:
	var zoom: float = control.get_zoom_factor() if control.has_method("get_zoom_factor") else 1.0
	# A bold face (bold_font) is its regular font stroked in its own colour under the fill.
	var bold: bool = font != null and font.has_meta(BOLD_FACE_META)
	if bold:
		font = (font as FontVariation).base_font
	if is_equal_approx(zoom, 1.0):
		if bold:
			control.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, max_width, font_size,
				BOLD_OUTLINE_SIZE, color)
		control.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, max_width, font_size, color)
		return
	var physical_size: int = maxi(int(round(font_size * zoom)), 6)
	# Small slack so hinting differences at the rounded physical size don't clip the last glyph.
	var physical_width: float = max_width * zoom + 4.0 if max_width > 0.0 else max_width
	control.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if bold:
		control.draw_string_outline(font, baseline * zoom, text, HORIZONTAL_ALIGNMENT_LEFT, physical_width,
			physical_size, maxi(roundi(BOLD_OUTLINE_SIZE * zoom), 1), color)
	control.draw_string(font, baseline * zoom, text, HORIZONTAL_ALIGNMENT_LEFT, physical_width, physical_size, color)
	control.draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))


## The lines a wrapped plain cell or note is drawn in: the offsets each visual line starts at, from the
## one wrapping the height metrics counted with (wrap_line_starts). Kept on the span's metadata under
## the text, width and size it was made for, so a frame that changes none of them reads it back and
## nothing is shaped per frame.
func _wrapped_line_starts(metadata: Dictionary, text: String, max_width: float, font: Font, font_size: int) -> PackedInt32Array:
	var key: int = hash([text, max_width, font_size, font.get_instance_id() if font != null else 0])
	if int(metadata.get("wrap_starts_key", 0)) == key and metadata.has("wrap_starts"):
		return metadata["wrap_starts"]
	var starts: PackedInt32Array = EventSheetViewportRowMetrics.wrap_line_starts(text, max_width, font, font_size)
	metadata["wrap_starts_key"] = key
	metadata["wrap_starts"] = starts
	return starts


## Word-wrapped multi-line text (comments and long cells). `baseline` is the baseline of the FIRST
## line; every later line is drawn `line_height` below the one before, the full height the row
## reserved for a line, so a wrapped line can never land on the one beneath it. Each line goes
## through _draw_text, so zoom and the bold face are handled the one way every other text is.
func _draw_wrapped_text(
	control: CanvasItem,
	baseline: Vector2,
	text: String,
	starts: PackedInt32Array,
	line_height: float,
	max_width: float,
	font: Font,
	font_size: int,
	color: Color
) -> void:
	if text.is_empty():
		return
	for line: int in range(starts.size()):
		var from: int = starts[line]
		var to: int = starts[line + 1] if line + 1 < starts.size() else text.length()
		var line_text: String = text.substr(from, to - from).strip_edges(false, true)
		if line_text.is_empty():
			continue
		_draw_text(control, Vector2(baseline.x, baseline.y + float(line) * line_height), line_text, max_width, font, font_size, color)


func draw_row(control: CanvasItem, layout: Dictionary, row_data: EventRowData, font: Font, font_size: int, editor_style: EventSheetEditorStyle = null) -> void:
	var row_rect: Rect2 = layout.get("row_rect", Rect2())
	var gutter_rect: Rect2 = layout.get("gutter_rect", Rect2())
	var fold_rect: Rect2 = layout.get("fold_rect", Rect2())
	var drag_rect: Rect2 = layout.get("drag_rect", Rect2())
	var ace_drag_rect: Rect2 = layout.get("ace_drag_rect", Rect2())
	var ace_drag_error: bool = bool(layout.get("ace_drag_error", false))
	var drag_feedback_rect: Rect2 = layout.get("drag_feedback_rect", Rect2())
	var drag_feedback_text: String = str(layout.get("drag_feedback_text", ""))
	var drag_feedback_error: bool = bool(layout.get("drag_feedback_error", false))
	var condition_lane_rect: Rect2 = layout.get("condition_lane_rect", Rect2())
	var action_lane_rect: Rect2 = layout.get("action_lane_rect", Rect2())
	var lane_divider_rect: Rect2 = layout.get("lane_divider_rect", Rect2())
	var alternating: bool = bool(layout.get("alternating", false))
	var debug_text: String = str(layout.get("debug_text", ""))
	var editing_span_index: int = int(layout.get("editing_span_index", -1))
	var editing_buffer: String = str(layout.get("editing_buffer", ""))
	var editing_caret: int = int(layout.get("editing_caret", -1))
	var editing_select_anchor: int = int(layout.get("editing_select_anchor", -1))
	var selected_span_indices: Array = layout.get("selected_span_indices", [])
	var hovered_span_index: int = int(layout.get("hovered_span_index", -1))
	# The other uses of the hovered variable, in ITS scope, lit up alongside the one under the
	# cursor. The set arrives per row, because the uses are spread across rows.
	var match_span_indices: Array = Array(layout.get("match_span_indices", PackedInt32Array()))
	var total_selected_spans: int = int(layout.get("total_selected_spans", 0))
	var line_number: int = int(layout.get("line_number", 0))
	# Read LIVE off row_data (like bookmark_enabled below) - the layout dict is cached, so a
	# breakpoint toggled after the cache was built kept drawing its stale state until an
	# unrelated relayout happened to rebuild it.
	var breakpoint_enabled: bool = row_data.breakpoint_enabled
	var disabled: bool = bool(layout.get("disabled", false))
	var has_span_selection: bool = not selected_span_indices.is_empty()
	var event_style: EventSheetEventStyle = (
		editor_style.get_event_style()
		if editor_style != null
		else null
	)
	# The theme's indent step. Handed to every painter that measures from a nesting level, so a
	# themed indent moves the guides, the rail and the text together or not at all.
	var row_indent_width: int = event_style.sub_event_indent if event_style != null else INDENT_WIDTH
	var selection_fill: Color = (
		event_style.selection_fill_color
		if event_style != null
		else EventSheetPalette.COLOR_SELECTION
	)
	var hover_fill: Color = (
		event_style.hover_fill_color
		if event_style != null
		else EventSheetPalette.COLOR_HOVER
	)
	# The marks that say what a row IS - the guides, the stripes, the drag bubble, the swatch
	# outline, the disabled scrim. Resolved once per row and handed down, the same way the event
	# style is, so no painter below has to know where a theme lives.
	var reading_style: EventSheetReadingStyle = (
		editor_style.get_reading_style()
		if editor_style != null
		else _fallback_reading_style()
	)

	# ── Gutter paint policy (structural, not paint-order): EVENT rows (and synthetic
	# sub-rows) OWN a visible gutter cell, so their fills use row_fill_rect, which starts
	# PAST the gutter - no later fill can cover the number, ever. GROUP/COMMENT/SECTION
	# rows are full-bleed bars: they draw over the gutter for the seamless event-sheet look,
	# their x=0 accent stripes visible (they show no number, so nothing is lost).
	# Event-number mode (default on, the event-sheet margin): event rows show their STABLE
	# sheet-order number INSTEAD of the flat row index - never both, or the two digit
	# strings smear whenever a comment/group/variable row makes them diverge. Off
	# restores the flat index on every row (visible where fills don't cover the gutter).
	var is_event_row: bool = row_data.row_type == EventRowData.RowType.EVENT
	# A theme that draws the trigger icon in the number gutter makes the margin and the icon's slot one
	# column, the number and the icon on the event's first line; the row's fills start after it.
	var gutter_in_band: bool = is_event_row and event_style != null and event_style.trigger_icon_in_gutter
	var first_line_height: float = float(layout.get("line_height", 0.0)) if gutter_in_band else 0.0
	var strips_look: bool = event_style != null and event_style.sub_event_strips
	var gutter_band: Rect2 = NativeRowMarks.gutter_band_rect(gutter_rect, row_rect, row_data.indent,
		row_indent_width) if gutter_in_band and not strips_look else gutter_rect
	var row_fill_rect: Rect2 = Rect2(gutter_band.end.x, row_rect.position.y, maxf(row_rect.end.x - gutter_band.end.x, 0.0), row_rect.size.y) if is_event_row else row_rect
	if is_event_row and strips_look:
		# A nested event's block begins past the number column and its ancestors' lines; the margin
		# between is the sheet's own, so the lines stand on it.
		var block_left: float = row_rect.position.x + nested_block_left_for(row_data.indent, row_indent_width)
		row_fill_rect = Rect2(block_left, row_rect.position.y, maxf(row_rect.end.x - block_left, 0.0), row_rect.size.y)
	var local_on_sheet: bool = event_style != null and event_style.sub_event_strips and is_local_variable_row(row_data)
	var gutter_number: int = (int(layout.get("event_number", 0)) if int(layout.get("event_number", 0)) > 0 else int(layout.get("branch_number", 0))) if show_event_numbers else line_number
	# The hit-count lens: resolved ONCE per row here, so _draw_gutter stays a painter. Empty
	# string = draw the gutter exactly as before (lens off, no traced run, or not an event row).
	var hit_uid: String = hit_chip_uid(show_hit_counts or show_costs, is_event_row, str(layout.get("event_uid", "")))
	# A local on the sheet leaves the number column bare: it is one line of its event, not an event.
	_gutter_attention_ink = Color(0.0, 0.0, 0.0, 0.0)
	if is_event_row and not row_data.attention_note.is_empty() and row_data.error_message.is_empty():
		_gutter_attention_ink = reading_style.error_stripe_color if row_data.attention_severe else EventSheetActiveTheme.chrome().object_bar_warning_color
	elif is_event_row and not row_data.error_message.is_empty():
		_gutter_attention_ink = reading_style.error_stripe_color
	if is_event_row and (row_data.firing or row_data.firing_intensity > 0.0) and row_data.error_message.is_empty() and row_data.attention_note.is_empty():
		_gutter_attention_ink = Color(reading_style.firing_stripe_color, 1.0)
	if not local_on_sheet:
		_draw_gutter(control, gutter_rect, gutter_number, breakpoint_enabled, row_data.bookmark_enabled, font, font_size, event_style, hit_uid, reading_style,
			is_event_row and row_data.selected, gutter_band, first_line_height)
	if row_data.row_type == EventRowData.RowType.GROUP:
		var group_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
		if row_data.source_resource is EventGroup:
			group_tint = (row_data.source_resource as EventGroup).custom_color
		elif row_data.custom_color.a > 0.01:
			# A `#region` bar is a group bar without an EventGroup behind it (the file stores two
			# fence lines), so its accent arrives on the row itself.
			group_tint = row_data.custom_color
		_draw_group_row_chrome(control, row_rect, fold_rect, alternating, event_style, group_tint,
			nested_block_left_for(row_data.indent, row_indent_width) if strips_look else 0.0)
		# The look that numbers groups in the margin: the bar's chrome has just covered the gutter, so
		# the number is set down again over it, in the margin's own ink.
		# (Where nesting is drawn as lines the bar starts past the number column, so the margin's own number
		# is the only one.)
		if show_event_numbers and not strips_look and int(layout.get("branch_number", 0)) > 0 and font != null and gutter_rect.size != Vector2.ZERO:
			var group_text: String = str(int(layout.get("branch_number", 0)))
			var group_box: Vector2 = gutter_number_box(gutter_rect,
				font.get_string_size(group_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size - 1).x, false)
			_draw_text(control, Vector2(group_box.x, gutter_rect.position.y + (gutter_rect.size.y * ROW_VERTICAL_CENTER_RATIO) + ((font_size - 1) * FONT_BASELINE_OFFSET_RATIO)),
				group_text, group_box.y, font, font_size - 1,
				event_style.gutter_text_color if event_style != null else EventSheetPalette.COLOR_GUTTER_TEXT)
	elif row_data.row_type == EventRowData.RowType.REGION:
		# A region is a FOLD MARK, not a chapter bar: the faintest wash of its own colour and the
		# neutral guide rule on the head, and nothing but that rule on the closing tick, so the fences
		# read as the two lines of the file they are.
		_draw_region_row_chrome(control, row_rect, row_data.custom_color,
			EventSheetRegionFacts.is_closing_fence(row_data.source_resource), event_style, reading_style.tree_guide_color)
	elif row_data.row_type == EventRowData.RowType.COMMENT and event_style != null:
		# Per-comment colors (event-sheet parity): the row's custom tint wins over the theme token.
		var comment_bg: Color = row_data.custom_color if row_data.custom_color.a > 0.01 else event_style.comment_row_background_color
		# A note stands at the step of the event it introduces: where nesting is drawn as lines, its
		# band begins where that event's block does, so the lines of the levels round it run past it.
		var comment_rect: Rect2 = row_rect
		if event_style.sub_event_strips and row_data.indent > 0:
			var block_left: float = row_rect.position.x + nested_block_left_for(row_data.indent, row_indent_width)
			comment_rect = Rect2(block_left, row_rect.position.y, maxf(row_rect.end.x - block_left, 0.0), row_rect.size.y)
		control.draw_rect(comment_rect, comment_bg, true)
		# The note card's edge. Clear (every theme saved before the token) draws none.
		if event_style.comment_border_color.a > 0.01:
			control.draw_rect(comment_rect.grow(-0.5), event_style.comment_border_color, false, 1.0)
	elif is_event_row and event_style != null:
		control.draw_rect(
			row_fill_rect,
			event_style.row_background_alt_color if alternating else event_style.row_background_color,
			true
		)
	elif local_on_sheet:
		# A local variable of an event stands on the sheet itself: no band, no wash, no gap.
		pass
	elif row_data.outline_radius > 0.0 and row_data.outline_color.a > 0.01:
		# A rounded bar (the Include bar): the canvas shows at its corners, and its fill and its
		# edge are one rounded box rather than a full-bleed band with a stripe.
		control.draw_rect(row_rect, section_fill(event_style, alternating), true)
		NativeHeadMarks.draw_rounded_bar(control, row_rect, row_data.custom_color,
			row_data.outline_color, row_data.outline_radius, row_data.outline_width)
	elif row_data.variable_card and event_style != null and event_style.variable_card_fill_color.a > 0.01:
		# A card in a theme that states its own card colour stands on what is under the row - the
		# canvas, or its group's box - so the gap between two cards reads as that, not as a band.
		pass
	else:
		var section_bg: Color = section_fill(event_style, alternating)
		# A row may carry a faint role tint (a published-verb Define row washed by its ACE kind): blend it
		# over the base so the block reads as its kind - an event block. custom_color.a == 0 rows are untouched.
		if row_data.custom_color.a > 0.01:
			section_bg = section_bg.lerp(Color(row_data.custom_color.r, row_data.custom_color.g, row_data.custom_color.b, section_bg.a), row_data.custom_color.a)
		control.draw_rect(row_rect, section_bg, true)
	if row_data.outline_color.a > 0.01 and row_data.outline_dashed:
		_draw_dashed_outline(control, row_rect.grow(-1.5), row_data.outline_color)
	elif row_data.outline_color.a > 0.01 and row_data.outline_radius <= 0.0:
		control.draw_rect(row_rect.grow(-1.0), row_data.outline_color, false, 2.0)
	if row_data.variable_card and event_style != null:
		_draw_variable_card(control, row_rect, event_style)
	elif row_data.variable_row and not local_on_sheet:
		_draw_variable_row_wash(control, row_rect, reading_style)
	if row_data.rule_below:
		# The hairline that closes a block (the globals this sheet only uses, above the ones it
		# declares). Drawn in the variable rule's own colour, quietly, so no theme has to dress a
		# second token for a line one pixel tall.
		var hairline: Color = reading_style.variable_row_rule_color
		control.draw_rect(
			Rect2(Vector2(row_rect.position.x, row_rect.end.y - 1.0), Vector2(row_rect.size.x, 1.0)),
			Color(hairline.r, hairline.g, hairline.b, hairline.a * BLOCK_HAIRLINE_ALPHA),
			true
		)
	if not is_event_row and (breakpoint_enabled or row_data.bookmark_enabled):
		# The full-bleed bar just covered the gutter - re-stamp only the MARKERS so a
		# bookmarked comment / breakpointed group keeps its pennant and dot visible.
		_draw_gutter_markers(control, gutter_rect, breakpoint_enabled, row_data.bookmark_enabled, reading_style)
	# The event block's silhouette: the LEFT edge (condition lane) carries the full corner
	# radius - the bottom-left always rounds - and the RIGHT edge (action lane) half of it,
	# so blocks read as opening toward their actions. Radius 0 = the classic square look.
	var block_radius: int = event_style.event_corner_radius if event_style != null else 8
	var block_radius_right: int = int(round(block_radius * 0.5))
	if condition_lane_rect.size != Vector2.ZERO:
		var lane_color: Color = event_style.condition_lane_color if event_style != null else EventSheetPalette.COLOR_LANE_CONDITIONS
		if event_style != null and event_style.sub_event_strips:
			_draw_condition_cell(control, condition_lane_rect, layout.get("condition_line_bands", []),
				float(layout.get("line_height", 0.0)), event_style, block_radius, layout.get("condition_param_bands", []))
		else:
			_draw_rounded_rect(control, condition_lane_rect, lane_color, block_radius, 0, block_radius, 0)
	if action_lane_rect.size != Vector2.ZERO:
		var action_color: Color = event_style.action_lane_color if event_style != null else EventSheetPalette.COLOR_LANE_ACTIONS
		_draw_rounded_rect(control, action_lane_rect, action_color, 0, block_radius_right, 0, block_radius_right)
	if lane_divider_rect.size != Vector2.ZERO:
		control.draw_rect(
			lane_divider_rect,
			event_style.lane_divider_color if event_style != null else EventSheetPalette.COLOR_LANE_DIVIDER,
			true
		)
		# The divider is draggable; the hovered event shows it with a three-dot grip. A divider too
		# narrow to hold the dots draws none.
		if row_data.hovered and is_event_row:
			NativeRowMarks.draw_grip(control, lane_divider_rect, reading_style.muted_text_color)
	if row_data.row_type == EventRowData.RowType.EVENT and event_style != null \
			and event_style.event_card_border_width <= 0 and not event_style.sub_event_strips:
		# The per-ROW hairlines, drawn only when the theme asks for NO card. With a card border in
		# force the event is framed once, round every row it is drawn on, by draw_event_card below -
		# and a row hairline under that frame would rule a line through the middle of an OR stack.
		# Border lines inset past the rounded corners so they never cut across the curve -
		# measured from the INSET fill (the block starts after the gutter cell), so the
		# hairlines never overhang into the gutter the fill deliberately avoids.
		var block_border: Color = event_style.row_border_color
		var border_left: float = row_fill_rect.position.x + float(block_radius)
		var border_width: float = maxf(row_fill_rect.size.x - float(block_radius + block_radius_right), 0.0)
		control.draw_rect(Rect2(border_left, row_fill_rect.position.y, border_width, 1.0), block_border, true)
		control.draw_rect(Rect2(border_left, row_fill_rect.end.y - 1.0, border_width, 1.0), block_border, true)
	if event_style != null and event_style.sub_event_strips:
		# Nesting as one line per level in the margin: see _draw_indent_strips.
		_draw_indent_strips(control, row_rect, row_data, event_style, row_indent_width,
			float(layout.get("gap_above", 0.0)), reading_style.tree_guide_color)
	else:
		_draw_indent_guides(control, row_rect, row_data.indent, reading_style.indent_guide_color, row_indent_width)
	# The RAIL: the tree connector from a parent event down to this sub-event, on top of the indent
	# stops above. Draw-only - it reserves no width and is never measured, so it cannot move a
	# glyph - and one of the density tokens, because a tight sheet that wants the pixels back is
	# entitled to read its nesting off the indent alone. The geometry lives in its own helper.
	if event_style == null or (event_style.sub_event_rail_line and not event_style.sub_event_strips):
		EventSheetViewportGuideLines.draw_guides(control, row_rect, row_data.indent, reading_style.tree_guide_color, row_indent_width)
	if row_data.language_block:
		# A LANGUAGE block (a data-class holder, a methods-class, a host binding, a lifted switch case...)
		# reads as an event row but is not a regular ACE event: a quiet indigo wash marks the whole block
		# without dimming it. The error and firing washes below draw over it, so they still win.
		var language_accent: Color = (
			event_style.language_block_accent_color
			if event_style != null
			else EventSheetPalette.COLOR_LANGUAGE_BLOCK
		)
		control.draw_rect(row_fill_rect, Color(language_accent.r, language_accent.g, language_accent.b, LANGUAGE_BLOCK_WASH_ALPHA), true)
	if row_data.frame_color.a > 0.01:
		# One block drawn across its rows (an inner class and its fields): the block's own fill over
		# the lanes, so the class reads as one panel, and its edges at the head row's indent.
		NativeHeadMarks.draw_block_frame(control, row_data,
			NativeHeadMarks.block_frame_rect(row_rect, gutter_rect, row_data.frame_indent, row_indent_width))
	if is_event_row and row_data.custom_color.a > 0.01:
		# A published verb's Define row is washed by its ACE KIND: a faint tint over the whole block. Drawn
		# AFTER the lane fills (the same place the language-block cue draws) so the kind reads across both
		# lanes instead of hiding under them. The error and firing washes draw after this, so they still
		# win. Regular event rows carry no custom_color and are untouched.
		# The wash STRENGTH is the alpha the builder already baked in from the theme's
		# verb_row_tint_strength - read it back rather than keeping a second literal here that could
		# drift out of step with the one the caption band is derived from.
		control.draw_rect(row_fill_rect, row_data.custom_color, true)
	# Whether the cells of this sheet sit on a pale ground, where a state wash has to be deeper to be seen at all.
	var stated: bool = not row_data.error_message.is_empty() or row_data.firing or row_data.firing_intensity > 0.0 \
		or (row_data.attention_severe and not row_data.attention_note.is_empty())
	var pale_ground: bool = stated and _wash().is_pale_ground(event_style)
	_plate_washes.clear()
	if not row_data.error_message.is_empty():
		# Error → row deep-link: a red wash over the offending row and its number in red in the margin
		# (the message shows in the row tooltip). The red is the theme's error colour.
		var error_ink: Color = reading_style.error_stripe_color
		control.draw_rect(row_fill_rect, _wash().wash_color(error_ink, ERROR_WASH_ALPHA, pale_ground), true)
		_plate_washes.append(_wash().wash_color(error_ink, ERROR_WASH_ALPHA, pale_ground))
	elif row_data.attention_severe and not row_data.attention_note.is_empty():
		# The quiet RED state: a finding that says the line cannot run. The same wash an error mark
		# wears and the number in red in the margin, and still nothing drawn inside the row - the
		# sentence is the help strip's and the Doctor's. Drawn over the selection fill below like the
		# amber one, so selecting the row does not wash it away.
		var severe_red: Color = reading_style.error_stripe_color
		control.draw_rect(row_fill_rect, _wash().wash_color(severe_red, CANNOT_RUN_WASH_ALPHA, pale_ground), true)
		_plate_washes.append(_wash().wash_color(severe_red, CANNOT_RUN_WASH_ALPHA, pale_ground))
	if row_data.firing or row_data.firing_intensity > 0.0:
		# Live event trace: a cyan wash on events firing right now (debug run) and the number in the
		# margin in the same cyan, PULSING - the intensity decays after each fire so a one-shot reads
		# as a fading flash while a sustained fire holds full glow (a bare firing flag paints at full).
		var pulse: float = maxf(row_data.firing_intensity, 1.0 if row_data.firing and row_data.firing_intensity <= 0.0 else 0.0)
		var firing_stripe: Color = reading_style.firing_stripe_color
		control.draw_rect(row_fill_rect, _wash().wash_color(firing_stripe, FIRING_WASH_ALPHA * pulse, pale_ground), true)
		_plate_washes.append(_wash().wash_color(firing_stripe, FIRING_WASH_ALPHA * pulse, pale_ground))
	# A theme that marks a selected event by its gutter and frame alone (selection_as_outline) washes
	# nothing over the lanes: the filled gutter below and the frame drawn over the card say it.
	var outline_only: bool = row_data.row_type == EventRowData.RowType.EVENT and event_style != null \
		and event_style.selection_as_outline
	# A row inside a selection RUN (a parent and its subtree, neighbouring variables) takes the run's
	# ONE fill, edge to edge, whatever kind of row it is - local lines included - and draws no frame
	# of its own: the canvas frames the whole run once, after every row of it is painted.
	var in_run: bool = row_data.selected and row_data.in_selection_run and not has_span_selection
	if row_data.selected and not has_span_selection and (in_run or not outline_only):
		# Slightly tempered for single-cell rows (comments especially) - selection
		# stays unmistakable via the outline, without the full-strength flood fill.
		var row_selection: Color = selection_fill
		if row_data.row_type != EventRowData.RowType.EVENT and not in_run:
			row_selection.a *= 0.75
		if in_run and event_style != null:
			# One fill, edge to edge: the selection colour laid over the row's own background as one
			# solid wash, so the lanes' two tints and the local lines' paler band all read as the
			# same selected block.
			row_selection = event_style.row_background_color.blend(selection_fill)
		var selection_rect: Rect2 = row_fill_rect
		if in_run and not is_event_row and gutter_rect.size.x > 0.0:
			# Measured from where an event's fill starts, so the run's fill is one straight edge.
			selection_rect = Rect2(gutter_rect.end.x, row_rect.position.y,
				maxf(row_rect.end.x - gutter_rect.end.x, 0.0), row_rect.size.y)
		control.draw_rect(selection_rect, row_selection, true)
		if row_data.row_type != EventRowData.RowType.EVENT and not in_run:
			_draw_row_outline(control, row_rect, selection_fill, SELECTION_OUTLINE_LIGHTEN, SELECTION_OUTLINE_ALPHA)
	if row_data.attention_severe and not row_data.attention_note.is_empty() and row_data.error_message.is_empty():
		# Red state: the wash above and the red number in the margin say it; no frame is drawn.
		pass
	elif not row_data.attention_note.is_empty() and row_data.error_message.is_empty():
		# The quiet amber state: a faint warning-colour tint over the row and the event's number in the
		# same colour, with no frame around the row and NOTHING drawn inside it - no note, no icon, no
		# sentence. The words live in the Doctor's inbox and in the help strip under the selection.
		# A row that only misbehaves must be findable at a glance without turning the sheet into a
		# list of complaints. An error still wins: a line that cannot run is not merely something to
		# look at. Drawn over the selection fill rather than under it, so selecting the row - the
		# very gesture that makes the strip speak - does not wash the amber away. Quiet means quiet: no outline.
		var attention: Color = EventSheetActiveTheme.chrome().object_bar_warning_color
		control.draw_rect(row_fill_rect, Color(attention.r, attention.g, attention.b, 0.10), true)
	# Hover feedback: individual conditions/actions highlight per-cell (drawn in _draw_spans).
	# Whole-row hover is only for single-cell rows (group/comment/variable); on a multi-cell
	# event it lights up the entire block and reads as "selected", which is confusing.
	if row_data.hovered and row_data.row_type != EventRowData.RowType.EVENT:
		# Softened (user call: full-strength fill + outline on comment rows strained
		# the eyes): a faint tint, no outline - selection keeps the strong look.
		var soft_hover: Color = hover_fill
		soft_hover.a *= 0.4
		control.draw_rect(row_rect, soft_hover, true)
	# A selected event's filled margin reaches across the trigger icon's slot, so the number and the
	# icon read as one selected gutter. Paint only, over the row's own fill, the indent guides and the
	# rails (so a nested event's selected margin is one fill, not split by its group's rail) and under
	# the fold arrow.
	var gutter_selected: bool = (is_event_row or (in_run and row_data.in_selection_branch)) \
		and row_data.selected and event_style != null \
		and event_style.selected_gutter_fill_color.a > 0.01
	# How the event is started is said on its trigger LINE (the arrow in front of its object icon),
	# never beside its number, so the margin holds the number alone.
	if gutter_selected and not strips_look:
		var slot_fill: Rect2 = NativeRowMarks.selected_slot_rect(gutter_rect, row_rect, row_data.indent,
			row_indent_width, false, event_style.selection_as_outline)
		if slot_fill.size.x > 0.0:
			control.draw_rect(slot_fill, event_style.selected_gutter_fill_color, true)
	_draw_fold_arrow(control, fold_rect, row_data.folded,
		not row_data.children.is_empty() and not (strips_look and row_data.row_type == EventRowData.RowType.GROUP),
		event_style.gutter_icon_color if strips_look and is_event_row else Color(0.0, 0.0, 0.0, 0.0))
	_draw_spans(control, row_data, font, font_size, editing_span_index, editing_buffer, editing_caret, editing_select_anchor, selected_span_indices, hovered_span_index, total_selected_spans, event_style, selection_fill, hover_fill, match_span_indices, reading_style)
	# What the open inline editor has to say before it is committed ("renames 6 uses in 2
	# sheets · Enter to apply · Esc"). Drawn AFTER the spans and measured from the field's own rect,
	# so it claims no layout: an editor's note is a hint, not a cell.
	_draw_editing_note(control, row_data, editing_span_index, str(layout.get("editing_note", "")),
		font, font_size, reading_style)
	# Drawn OVER the condition cells: the rule lands in the gap between two condition lines,
	# and a cell's own plate is painted after the row's background, so a divider under it would be
	# covered by the very cells it separates.
	_draw_or_dividers(control, row_data, condition_lane_rect, font, font_size, reading_style)
	_draw_collapsed_summary(control, row_rect, row_data, font, font_size)
	if drag_rect.size != Vector2.ZERO:
		if bool(layout.get("drag_rect_outline", false)):
			# Group-fold drop: outline the whole target row (a filled row-sized rect would bury the
			# text) with a soft tint, so the gesture reads "fold INTO this", not "insert here".
			var group_fill: Color = reading_style.drag_line_color
			group_fill.a *= 0.2
			control.draw_rect(drag_rect, group_fill, true)
			control.draw_rect(drag_rect, reading_style.drag_line_color, false, 2.0)
		else:
			control.draw_rect(drag_rect, reading_style.drag_line_color, true)
			if drag_rect.size.y <= 4.0:
				_draw_insert_marker_arrows(control, drag_rect, reading_style.drag_line_color)
	if ace_drag_rect.size != Vector2.ZERO:
		var ace_drag_color: Color = reading_style.drag_refusal_color if ace_drag_error else reading_style.drag_line_color
		control.draw_rect(ace_drag_rect, ace_drag_color, ace_drag_rect.size.y <= 4.0, 2.0)
		if ace_drag_rect.size.y <= 4.0:
			_draw_insert_marker_arrows(control, ace_drag_rect, ace_drag_color)
	if drag_feedback_rect.size != Vector2.ZERO and not drag_feedback_text.is_empty():
		_draw_drag_feedback(control, drag_feedback_rect, drag_feedback_text, font, font_size, drag_feedback_error, reading_style)
	if disabled:
		control.draw_rect(row_rect, reading_style.disabled_row_color, true)
	if not debug_text.is_empty():
		_draw_debug_overlay(control, row_rect, font, font_size, debug_text, reading_style, event_style.row_background_color if event_style != null else Color(0.0, 0.0, 0.0, 0.0))


## Where an "or" divider sits on a row: the y of the rule, and the x range it may use. Measured
## from the TOP of the first span on the line being divided, so the rule lands in the gap between two
## conditions instead of on either of them. {} when that line has no condition span on this row (a
## sliced row, a fold) - nothing is ever ruled across an empty lane. Static and pure: the geometry is
## a fact about the laid-out row, so a test pins the same numbers the draw uses.
static func or_divider_geometry(row_data: EventRowData, line_index: int, lane_rect: Rect2) -> Dictionary:
	if row_data == null or lane_rect.size.x <= 0.0:
		return {}
	var top: float = -1.0
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata
		if str(metadata.get("lane", "")) != "condition":
			continue
		if int(metadata.get("line_index", -1)) != line_index:
			continue
		if top < 0.0 or span.rect.position.y < top:
			top = span.rect.position.y
	if top < 0.0:
		return {}
	return {
		"y": top - OR_DIVIDER_GAP,
		"from_x": lane_rect.position.x + OR_DIVIDER_INSET,
		"to_x": lane_rect.position.x + lane_rect.size.x - OR_DIVIDER_INSET
	}


## The word "or" and a hairline, drawn between each pair of OR'd conditions. It replaces the badge
## the second condition used to wear: a badge says something about the row it is on, and "or" is
## about the pair. The theme's OR pair dresses it, so a preset that restyled the badge restyles this
## without knowing it changed.
func _draw_or_dividers(control: CanvasItem, row_data: EventRowData, lane_rect: Rect2, font: Font,
		font_size: int, reading_style: EventSheetReadingStyle = null) -> void:
	if row_data == null or row_data.or_condition_lines.is_empty() or font == null:
		return
	var reading: EventSheetReadingStyle = reading_style if reading_style != null else _fallback_reading_style()
	var word: String = EventSheetL10n.translate("or")
	var draw_size: int = maxi(font_size - 2, 8)
	var word_width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_size).x
	var ink: Color = reading.or_badge_foreground_color
	# The rule is the OR pair mixed: its own plate colour carries the theme's intent, and enough of
	# the word's ink to stay a visible hairline on a preset that made the plate nearly the row.
	var rule: Color = reading.or_badge_background_color.lerp(ink, 0.55)
	rule.a = maxf(rule.a, 0.5)
	for line_index: int in row_data.or_condition_lines:
		var geometry: Dictionary = or_divider_geometry(row_data, line_index, lane_rect)
		if geometry.is_empty():
			continue
		var y: float = float(geometry["y"])
		var from_x: float = float(geometry["from_x"])
		var to_x: float = float(geometry["to_x"])
		var baseline: float = y + (font.get_ascent(draw_size) - font.get_descent(draw_size)) * 0.5
		control.draw_string(font, Vector2(from_x, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_size, ink)
		var rule_start: float = from_x + word_width + OR_DIVIDER_WORD_GAP
		if rule_start < to_x:
			control.draw_line(Vector2(rule_start, y), Vector2(to_x, y), rule, 1.0)


## `band_rect`, when it is wider than the gutter, is the one margin column a theme with the trigger
## icon in the gutter paints (the gutter and the icon's slot), and `first_line_height` above zero
## puts the number on the event's first line rather than in the middle of the event.
func _draw_gutter(control: CanvasItem, gutter_rect: Rect2, line_number: int, breakpoint_enabled: bool, bookmark_enabled: bool, font: Font, font_size: int, event_style: EventSheetEventStyle = null, hit_uid: String = "", reading_style: EventSheetReadingStyle = null, selected: bool = false,
		band_rect: Rect2 = Rect2(), first_line_height: float = 0.0) -> void:
	if gutter_rect.size == Vector2.ZERO:
		return
	var fill_rect: Rect2 = band_rect if band_rect.size.x > gutter_rect.size.x else gutter_rect
	var reading: EventSheetReadingStyle = reading_style if reading_style != null else _fallback_reading_style()
	# A look that nests by lines leaves the margin bare: the number stands straight on the canvas, with
	# no band behind it and no rail after it, filled only while its event is selected.
	var margin_bare: bool = event_style != null and event_style.sub_event_strips
	var gutter_bg: Color = event_style.gutter_background_color if event_style != null else EventSheetPalette.COLOR_GUTTER_BG
	# A selected event's margin filled, so the selection reads from the number. Clear leaves it.
	var gutter_text: Color = event_style.gutter_text_color if event_style != null else EventSheetPalette.COLOR_GUTTER_TEXT
	var filled: bool = selected and event_style != null and event_style.selected_gutter_fill_color.a > 0.01
	if _gutter_attention_ink.a > 0.01:
		gutter_text = _gutter_attention_ink
	if filled:
		gutter_bg = event_style.selected_gutter_fill_color
		# The number turns to the ink that reads on the fill (white on the design's blue).
		gutter_text = NativeRowMarks.ink_on(gutter_bg)
	if filled or not margin_bare:
		control.draw_rect(fill_rect, gutter_bg, true)
	# The rail between the margin and the lanes. One gutter column drawn as part of the card has
	# none: the conditions lane's own tint is where the margin ends. Nor has a selected nested event
	# under selection_as_outline, whose filled margin runs on unbroken to its trigger icon.
	if fill_rect == gutter_rect and not margin_bare and not (filled and event_style.selection_as_outline):
		control.draw_rect(Rect2(gutter_rect.end.x - 1.0, gutter_rect.position.y, 1.0, gutter_rect.size.y), reading.event_number_rail_color, true)
	# The count chip stacks UNDER the number rather than beside it: this gutter is 20px wide, and a
	# margin that grows when a debugger lens is switched on would reflow the whole sheet - the one
	# thing the lens must never do. Only a run that has actually streamed draws anything.
	gutter_text = load(RUN_MARKS_PATH).margin_ink(gutter_text, event_style.sheet_background_color if margin_bare and not filled else gutter_bg) if event_style != null else gutter_text
	var stacked: bool = not hit_uid.is_empty() and EventSheetRunProfile.has_numbers()
	var run_marks: Dictionary = load(RUN_MARKS_PATH).marks_for(hit_uid, gutter_text, reading, EventSheetActiveTheme.chrome().object_bar_warning_color, gutter_bg) if stacked else {}
	if line_number > 0:
		var text: String = str(line_number)
		var center_ratio: float = ROW_VERTICAL_CENTER_RATIO if not stacked else 0.0
		var number_height: float = minf(first_line_height, gutter_rect.size.y) if first_line_height > 0.0 else gutter_rect.size.y
		var baseline_y: float = gutter_rect.position.y + (number_height * center_ratio) + ((font_size - 1) * FONT_BASELINE_OFFSET_RATIO)
		if stacked:
			baseline_y = gutter_rect.get_center().y - 1.0
		# The number itself carries the verdict, so a scroll past a hundred rows finds the expensive
		# ones without reading a single chip: amber over a millisecond a fire, red over a quarter of
		# a frame or never fired at all.
		var number_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size - 1).x if font != null else 0.0
		var number_box: Vector2 = gutter_number_box(gutter_rect, number_width, first_line_height > 0.0 and font != null)
		if margin_bare:
			# The number starts 8 px in from the canvas edge in its 34 px column, as the board sets it.
			number_box = Vector2(gutter_rect.position.x + NUMBER_COLUMN_INSET, maxf(gutter_rect.size.x - NUMBER_COLUMN_INSET, number_width))
		_draw_text(control, Vector2(number_box.x, baseline_y), text, number_box.y, font, font_size - 1,
			_gutter_number_color(run_marks) if stacked else gutter_text)
	if stacked:
		_draw_hit_count_chip(control, gutter_rect, hit_uid, font, font_size, run_marks)
	_draw_gutter_markers(control, gutter_rect, breakpoint_enabled, bookmark_enabled, reading)


## THE gate: which row gets a hit-count chip, and therefore whether ANY of this feature is
## painted. Returns the uid to report on, or "" for "draw the gutter exactly as it always was".
## Static and total, so "with the lens off nothing is emitted" is provable by the suite instead
## of by staring at two screenshots.
static func hit_chip_uid(lens_on: bool, is_event_row: bool, event_uid: String) -> String:
	if not lens_on or not is_event_row or event_uid.is_empty():
		return ""
	# No run at all - this session's or the last one's - means no numbers. An unknown count is never
	# drawn as a zero.
	return event_uid if EventSheetRunProfile.has_numbers() else ""


## The chip's text for a uid: "x3" while the exact number fits, "1k"/"14k" once it does not.
## The x reads as a multiplier at a glance and is dropped where the width is needed for digits.
static func hit_chip_text(event_uid: String) -> String:
	return EventSheetRunProfile.chip_text(event_uid, false)


## What the gutter NUMBER says about a row before anybody reads its chip. The resting colour for a
## row that behaved, the amber and red of the cost bands for one that did not, and red for a row
## that never fired - the three states a reader scans for.
## Where an event's number sits in the margin, as (x, room it may use). It keeps its 4px inset
## while it fits; beside the trigger icon (`right_aligned`), or whenever it is wider than that
## inset leaves room for, it ends against the margin's edge the way a line number does, so "9" and
## "10" end in the same place and a two-digit number is never cut to its first digit.
static func gutter_number_box(gutter_rect: Rect2, number_width: float, right_aligned: bool) -> Vector2:
	var inset_room: float = gutter_rect.size.x - 8.0
	if not right_aligned and number_width <= inset_room:
		return Vector2(gutter_rect.position.x + 4.0, inset_room)
	var room: float = gutter_rect.size.x - GUTTER_NUMBER_END_INSET
	var start: float = maxf(room - number_width, 1.0)
	return Vector2(gutter_rect.position.x + start, gutter_rect.size.x - start)


func _gutter_number_color(marks: Dictionary) -> Color:
	return marks["text"]


## The Event Trace's tally for one row, as a chip in the bottom half of the gutter cell: a muted
## count, warm when the row is among the run's busiest, and x0 when the row
## has not fired once since Run. The exact number is one hover away (the gutter tooltip) - at this
## width the chip is a glance, not a readout.
func _draw_hit_count_chip(control: CanvasItem, gutter_rect: Rect2, hit_uid: String, font: Font, font_size: int, marks: Dictionary) -> void:
	var fill: Color = marks["fill"]
	var border: Color = marks["border"]
	var text_color: Color = marks["text"]
	# A row that has not fired once is told by its red number and its x0 chip, not by a bar.
	var chip_rect := Rect2(
		gutter_rect.position.x + HIT_CHIP_INSET,
		gutter_rect.get_center().y + 1.0,
		maxf(gutter_rect.size.x - HIT_CHIP_INSET * 2.0 - 1.0, 4.0),
		HIT_CHIP_HEIGHT
	)
	_draw_rounded_rect(control, chip_rect, fill, 2, 2, 2, 2)
	control.draw_rect(chip_rect.grow(-0.5), border, false, 1.0)
	var chip_font_size: int = maxi(font_size - 4, 7)
	var chip_text: String = EventSheetRunProfile.chip_text(hit_uid, show_costs)
	var text_width: float = font.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, chip_font_size).x if font != null else 0.0
	var text_x: float = chip_rect.position.x + maxf((chip_rect.size.x - text_width) * 0.5, 0.5)
	# No width limit: draw_string CLIPS at the width it is given, measured from the draw position,
	# so passing the chip's own width would slice the last glyph off a CENTRED string.
	_draw_text(control, Vector2(text_x, chip_rect.position.y + HIT_CHIP_HEIGHT - 2.5), chip_text, -1.0, font, chip_font_size, text_color)


## The breakpoint dot + bookmark pennant, separated so full-bleed rows (group/comment/
## section - whose bars cover the whole gutter) can re-stamp JUST the markers on top:
## a bookmarked comment or a breakpointed group must still show its indicator.
func _draw_gutter_markers(control: CanvasItem, gutter_rect: Rect2, breakpoint_enabled: bool, bookmark_enabled: bool, reading_style: EventSheetReadingStyle = null) -> void:
	var reading: EventSheetReadingStyle = reading_style if reading_style != null else _fallback_reading_style()
	if breakpoint_enabled:
		var center: Vector2 = Vector2(gutter_rect.position.x + 7.0, gutter_rect.get_center().y)
		control.draw_circle(center, 3.5, reading.breakpoint_color)
	if bookmark_enabled:
		# Bookmark flag: a small right-pointing pennant at the gutter's right edge.
		var flag_x: float = gutter_rect.end.x - 10.0
		var flag_y: float = gutter_rect.get_center().y
		control.draw_colored_polygon(PackedVector2Array([
			Vector2(flag_x, flag_y - 4.0),
			Vector2(flag_x + 7.0, flag_y),
			Vector2(flag_x, flag_y + 4.0)
		]), reading.bookmark_color)


## The tone a condition cell keeps below its last condition line and beside nothing: the lane's own
## colour drawn back toward the sheet, so the cell reads as one panel that goes on to the event's foot
## while the lines above it stand out as lighter strips.
static func condition_cell_rest(event_style: EventSheetEventStyle) -> Color:
	# The look that nests by lines keeps the board's ratio of the way back to the canvas: 0.4 on a dark
	# canvas (#3a3a3a to #323232 over #262626), 0.48 on a light one (#ffffff to #f0f0f0 over #e0e0e0).
	var back: float = 0.5
	if event_style.sub_event_strips:
		back = 0.4 if event_style.sheet_background_color.get_luminance() < 0.5 else 0.48
	return event_style.condition_lane_color.lerp(event_style.sheet_background_color, back)


## The band a function's parameter lines sit on: a shade above the cell's resting tone and well below
## a condition line's strip, the board's #333333 between #323232 and #3a3a3a (#f1f1f1 between #f0f0f0
## and #ffffff on a light canvas), so the parameters read as part of the cell rather than as conditions.
static func condition_parameter_tone(event_style: EventSheetEventStyle) -> Color:
	var back: float = 0.35 if event_style.sheet_background_color.get_luminance() < 0.5 else 0.45
	return event_style.condition_lane_color.lerp(event_style.sheet_background_color, back)


## The condition cell as ONE panel the full height of its event, however many actions the event has:
## the quieter tone from top to foot, then each condition line as its own lighter strip with a 1 px
## rule under it, so it is plain where one condition ends. An event with no condition draws no strip at all,
## only the quiet tone, empty. `bands` holds one Vector2(y, height) per line.
func _draw_condition_cell(control: CanvasItem, lane_rect: Rect2, bands: Array, line_height: float,
		event_style: EventSheetEventStyle, radius: int, param_bands: Array = []) -> void:
	_draw_rounded_rect(control, lane_rect, condition_cell_rest(event_style), radius, 0, radius, 0)
	# An event with no condition draws NO strip: the whole cell stays in the quiet tone, empty.
	var strips: Array = bands
	var rule: float = EventSheetPalette.scaled_f(1.0)
	for band_index: int in range(strips.size()):
		var band: Vector2 = strips[band_index]
		var parameter_line: bool = param_bands.has(band_index)
		var top: float = maxf(band.x, lane_rect.position.y)
		var bottom: float = minf(band.x + band.y, lane_rect.end.y)
		if bottom <= top:
			continue
		var strip := Rect2(lane_rect.position.x, top, lane_rect.size.x, bottom - top)
		var at_top: bool = top <= lane_rect.position.y + 0.5
		var at_foot: bool = bottom >= lane_rect.end.y - 0.5
		_draw_rounded_rect(control, strip, condition_parameter_tone(event_style) if parameter_line else event_style.condition_lane_color,
			radius if at_top else 0, 0, radius if at_foot else 0, 0)
		# A parameter line is a quieter band with no rule of its own: the rule ends a condition.
		if not at_foot and not parameter_line:
			control.draw_rect(Rect2(strip.position.x, bottom - rule, strip.size.x, rule), event_style.row_border_color, true)


## True for the declaration row of a local variable: a variable row (an event's own local, or a
## declaration promoted out of its actions) that is a child of an event.
static func is_local_variable_row(row_data: EventRowData) -> bool:
	if row_data == null or not row_data.inside_event or row_data.row_type != EventRowData.RowType.SECTION:
		return false
	return row_data.variable_row or row_data.row_uid.begins_with("local_declaration_")


## The tile a local's mark sits on, and the glyph's box on it (the design's 16 px tile, 11 px mark).
const TYPED_NAME_TILE := 16.0
const TYPED_NAME_GLYPH := 11.0
## The lead a parameter's mark stands in from its line's start, so it sits under the function's own
## icon; and the gaps between the mark, the type and the name.
const TYPED_PARAMETER_LEAD := 18.0
const TYPED_LOCAL_GAP := 7.0
const TYPED_PARAMETER_GAP := 6.0


## Where the parts of a typed name stand, in the look that nests by lines: a function's parameter or an
## event's local drawn as its mark, the type in the muted code face, then the name in bold - "float
## value". `kind` is "parameter" or "local". Returns {"mark_x", "type_x", "name_x", "width"} measured
## from the line's own start. One function, so the layout that reserves the room and the painter that
## fills it can never disagree.
static func typed_name_geometry(font: Font, font_size: int, kind: String, type_text: String,
		name_text: String) -> Dictionary:
	var type_width: float = 0.0
	var name_width: float = 0.0
	if font != null:
		type_width = NativeVariableMarks.mono_font(font).get_string_size(type_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		name_width = font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + float(BOLD_OUTLINE_SIZE)
	var local: bool = kind == "local"
	var mark_x: float = 0.0 if local else TYPED_PARAMETER_LEAD
	var mark_side: float = TYPED_NAME_TILE if local else TYPED_NAME_GLYPH
	var gap: float = TYPED_LOCAL_GAP if local else TYPED_PARAMETER_GAP
	var type_x: float = mark_x + mark_side + gap
	var name_x: float = type_x + type_width + gap
	return {"mark_x": mark_x, "type_x": type_x, "name_x": name_x, "width": name_x + name_width}


## True for a span the look that nests by lines draws as a typed name (see typed_name_geometry).
static func is_typed_name_span(metadata: Dictionary) -> bool:
	return not str(metadata.get("typed_name", "")).is_empty() and not str(metadata.get("object_label", "")).is_empty()


## Paints a typed name: its mark (a local's on a tile), the type in the muted code face and the name in
## bold, straight on whatever is behind the line - no cell, no object column.
func _draw_typed_name(control: CanvasItem, span: EventSheetSemanticSpan, metadata: Dictionary, font: Font, font_size: int,
		event_style: EventSheetEventStyle, reading: EventSheetReadingStyle) -> void:
	var kind: String = str(metadata.get("typed_name", ""))
	var type_text: String = span.text
	var name_text: String = str(metadata.get("object_label", ""))
	var geometry: Dictionary = typed_name_geometry(font, font_size, kind, type_text, name_text)
	var start_x: float = span.rect.position.x
	var center_y: float = span.rect.get_center().y
	var baseline_y: float = span.rect.position.y + (span.rect.size.y * ROW_VERTICAL_CENTER_RATIO) \
		+ (font_size * FONT_BASELINE_OFFSET_RATIO)
	var ink: Color = NativeRowMarks.glyph_ink(NativeRowMarks.OBJECT_GLYPH_LOCAL, reading.primary_text_color)
	var mark_x: float = start_x + float(geometry["mark_x"])
	var mark_side: float = TYPED_NAME_GLYPH
	if kind == "local":
		var tile := Rect2(mark_x, center_y - TYPED_NAME_TILE * 0.5, TYPED_NAME_TILE, TYPED_NAME_TILE)
		_draw_rounded_rect(control, tile, event_style.condition_lane_color, 3, 3, 3, 3)
		mark_x += (TYPED_NAME_TILE - TYPED_NAME_GLYPH) * 0.5
	span.metadata["object_icon_x"] = mark_x
	NativeRowMarks.draw_object_glyph(control, Rect2(mark_x, center_y - mark_side * 0.5, mark_side, mark_side),
		NativeRowMarks.OBJECT_GLYPH_LOCAL, ink)
	var room: float = maxf(span.rect.size.x, 1.0)
	_draw_text(control, Vector2(start_x + float(geometry["type_x"]), baseline_y), type_text, room,
		NativeVariableMarks.mono_font(font), font_size, reading.muted_text_color)
	_draw_text(control, Vector2(start_x + float(geometry["name_x"]), baseline_y), name_text, room,
		bold_font(font), font_size, event_style.group_title_color)


## The x a nested event's block begins at when nesting is drawn as lines in the margin: past the
## number column and the lines of its ancestors, at the slot its trigger mark sits in.
static func nested_block_left_for(depth: int, indent_width: int) -> float:
	return NATIVE_NUMBER_COLUMN + float((depth + 1) * indent_width)


## The x of the ONE line a nesting level draws: the centre of the fold arrow of the blocks at that
## level (just left of them), so the line runs straight down from under the arrow of its parent.
static func nesting_line_x(level: int, indent_width: int) -> float:
	return NATIVE_NUMBER_COLUMN + float(level * indent_width) + NESTING_LINE_INSET


## Nesting in the margin: ONE 1 px line per level, at the fold arrow's column of that level, running
## the whole height of the parent block (every row below the parent down to its foot - `gap_above`
## carries it across the air opened before a row, so a block's line is never broken between two
## events). Nothing else is drawn in the margin: no fill, no second line, no fold column.
func _draw_indent_strips(control: CanvasItem, row_rect: Rect2, row_data: EventRowData,
		event_style: EventSheetEventStyle, indent_width: int, gap_above: float, line_color: Color) -> void:
	var depth: int = row_data.indent
	if depth < 1 or indent_width < 1:
		return
	var line_width: float = EventSheetPalette.scaled_f(1.0)
	var top: float = row_rect.position.y - gap_above
	for level: int in range(depth):
		var line_x: float = row_rect.position.x + nesting_line_x(level, indent_width)
		control.draw_rect(Rect2(line_x, top, line_width, row_rect.end.y - top), line_color, true)


func _draw_indent_guides(control: CanvasItem, row_rect: Rect2, depth: int, guide_color: Color = EventSheetPalette.COLOR_GUIDE,
		indent_width: int = INDENT_WIDTH) -> void:
	for level: int in range(depth):
		var guide_x: float = row_rect.position.x + EventSheetPalette.GUTTER_WIDTH + float(level * indent_width) + 2.0
		control.draw_line(
			Vector2(guide_x, row_rect.position.y + 4.0),
			Vector2(guide_x, row_rect.end.y - 4.0),
			guide_color,
			1.0,
			true
		)


## `filled_ink` above zero alpha asks for the filled triangle of the look that nests by lines: a
## solid 9 px ▼ (▶ when folded) centred in the fold slot, wholly inside it.
func _draw_fold_arrow(control: CanvasItem, fold_rect: Rect2, folded: bool, visible: bool, filled_ink: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	if not visible or fold_rect.size == Vector2.ZERO:
		return
	var center: Vector2 = fold_rect.get_center()
	if filled_ink.a > 0.01:
		var half: float = FOLD_TRIANGLE_SIDE * 0.5
		var depth: float = FOLD_TRIANGLE_SIDE * 0.55
		if folded:
			control.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x - depth * 0.5, center.y - half),
				Vector2(center.x + depth * 0.5, center.y),
				Vector2(center.x - depth * 0.5, center.y + half)]), filled_ink)
		else:
			control.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x - half, center.y - depth * 0.5),
				Vector2(center.x + half, center.y - depth * 0.5),
				Vector2(center.x, center.y + depth * 0.5)]), filled_ink)
		return
	var color: Color = TEXT_MUTED
	if folded:
		control.draw_polyline(
			PackedVector2Array([
				Vector2(center.x - 3.0, center.y - 4.0),
				Vector2(center.x + 2.0, center.y),
				Vector2(center.x - 3.0, center.y + 4.0)
			]),
			color,
			1.5,
			true
		)
	else:
		control.draw_polyline(
			PackedVector2Array([
				Vector2(center.x - 4.0, center.y - 2.0),
				Vector2(center.x, center.y + 3.0),
				Vector2(center.x + 4.0, center.y - 2.0)
			]),
			color,
			1.5,
			true
		)


func _draw_row_outline(control: CanvasItem, row_rect: Rect2, base_color: Color, lighten: float, alpha: float) -> void:
	var outline: Color = base_color.lightened(lighten)
	outline.a = alpha
	control.draw_rect(row_rect.grow(-0.5), outline, false, 1.0)


## THE EVENT CARD. One 1 px border round a whole event - both lanes, every row of an OR stack, the
## band under the shorter lane - so the question "which event does this condition belong to" is
## answered by shape instead of by counting indents. The number stays OUTSIDE the border, in the
## gutter, where a margin mark belongs.
##
## Drawn from the canvas AFTER every row of the event, for the same reason the selection frame is:
## a border taller than one row would be cut by the lane fill of the row below it. It is paint and
## nothing else - it reserves no width, is never measured and is never hit-tested, so turning the
## card on or off cannot move a single glyph. Border thickness 0 (the Compact starter) draws
## nothing here and leaves the older per-row hairlines to say where a row ended.
func draw_event_card(control: CanvasItem, rect: Rect2, event_style: EventSheetEventStyle) -> void:
	if control == null or event_style == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var width: int = event_style.event_card_border_width
	if width <= 0:
		return
	var radius: int = event_style.event_corner_radius
	var border: Color = event_style.row_border_color
	var key: String = "card:%d:%d:%s" % [radius, width, border.to_html()]
	var box: StyleBoxFlat = _rounded_box_cache.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = border
		box.set_border_width_all(width)
		box.set_corner_radius_all(radius)
		_rounded_box_cache[key] = box
	box.draw(control.get_canvas_item(), rect)


## A CARRIED CELL'S LINE, drawn the way the sheet draws it: the lane's own fill behind it and the
## line's cells over that, at the places the row laid them out - so the drag ghost of a condition
## looks like a condition and an action like an action, rather than a label naming one. `rect` is the
## line's band in the row's coordinates; every span of `lane` inside that band is drawn (the carried
## cells, and what sits on their line with them, like an inverted mark).
func draw_cell_line(control: CanvasItem, row_data: EventRowData, lane: String, rect: Rect2,
		font: Font, font_size: int, editor_style: EventSheetEditorStyle = null) -> void:
	if control == null or row_data == null:
		return
	var event_style: EventSheetEventStyle = editor_style.get_event_style() if editor_style != null else null
	var reading_style: EventSheetReadingStyle = editor_style.get_reading_style() if editor_style != null \
		else _fallback_reading_style()
	_plate_washes.clear()
	var lane_color: Color = EventSheetPalette.COLOR_LANE_ACTIONS if lane == "action" else EventSheetPalette.COLOR_LANE_CONDITIONS
	if event_style != null:
		lane_color = event_style.action_lane_color if lane == "action" else event_style.condition_lane_color
		var base: Color = event_style.row_background_color
		base.a = 1.0
		control.draw_rect(rect, base, true)
	control.draw_rect(rect, lane_color, true)
	var line: EventRowData = EventRowData.new()
	line.row_type = EventRowData.RowType.EVENT
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var span_lane: String = str((span.metadata as Dictionary).get("lane", ""))
		if (span_lane == "action") != (lane == "action"):
			continue
		var middle: float = span.rect.get_center().y
		if middle <= rect.position.y or middle >= rect.end.y:
			continue
		var kind: String = str((span.metadata as Dictionary).get("kind", ""))
		if kind in ["add_action", "add_condition", "add_event"]:
			continue
		line.spans.append(span)
	var selection_fill: Color = event_style.selection_fill_color if event_style != null else EventSheetPalette.COLOR_SELECTION
	var hover_fill: Color = event_style.hover_fill_color if event_style != null else EventSheetPalette.COLOR_HOVER
	_draw_spans(control, line, font, font_size, -1, "", -1, -1, [], -1, 0, event_style, selection_fill,
		hover_fill, [], reading_style)


## ONE EVENT, ONE OUTLINE. The selection mark of a WHOLE event: a single frame around the union of
## every row that event is drawn on - the second line of a ternary pair, a wrapped cell, the OR'd
## conditions stacked in its lane - with the number gutter inside it and the cells left flat. An
## event that reads as one thing has to select as one thing; three outlined cells and an "or"
## between them read as three selected conditions, which is not what the next keypress acts on.
##
## Drawn from the canvas AFTER every row of the event, never from inside one: a row painted later
## would cover an edge of a frame taller than itself. A single cell click never reaches here - that
## selection keeps its own per-cell outline, which is the difference the reader is being shown.
## The corner radius is the event block's own, so containment is the one rounded outline the sheet
## draws; a square-cornered theme (radius 0) gets a square frame.
func draw_event_selection_outline(control: CanvasItem, rect: Rect2, event_style: EventSheetEventStyle) -> void:
	if control == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var fill: Color = event_style.selection_fill_color if event_style != null else EventSheetPalette.COLOR_SELECTION
	var outline: Color = fill.lightened(SELECTION_OUTLINE_LIGHTEN)
	outline.a = SELECTION_OUTLINE_ALPHA
	if event_style != null and event_style.selection_as_outline \
			and event_style.selected_gutter_fill_color.a > 0.01:
		outline = NativeRowMarks.selection_frame_color(event_style.selected_gutter_fill_color)
	var radius: int = event_style.event_corner_radius if event_style != null else 8
	var key: String = "selection:%d:%s" % [radius, outline.to_html()]
	var box: StyleBoxFlat = _rounded_box_cache.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = outline
		box.set_border_width_all(SELECTION_OUTLINE_WIDTH)
		box.set_corner_radius_all(radius)
		_rounded_box_cache[key] = box
	box.draw(control.get_canvas_item(), rect.grow(-1.0))


func _draw_group_row_chrome(control: CanvasItem, row_rect: Rect2, fold_rect: Rect2, alternating: bool, event_style: EventSheetEventStyle = null, group_tint: Color = Color(0.0, 0.0, 0.0, 0.0), bar_left: float = 0.0) -> void:
	var bg: Color = EventSheetPalette.COLOR_GROUP_BG_ALT if alternating else EventSheetPalette.COLOR_GROUP_BG
	if event_style != null:
		bg = event_style.group_background_alt_color if alternating else event_style.group_background_color
	if bar_left > 0.0:
		# The look that nests by lines: one flat bar in the group colour from the group's own slot,
		# with no accent stripe, no hairlines and no fold plate - the triangle and the name carry it.
		if group_tint.a > 0.0:
			bg = bg.lerp(Color(group_tint.r, group_tint.g, group_tint.b, bg.a), 0.22)
		var bar := Rect2(bar_left, row_rect.position.y, maxf(row_rect.end.x - bar_left, 0.0), row_rect.size.y)
		var bar_radius: int = event_style.group_corner_radius if event_style != null else 0
		_draw_rounded_rect(control, bar, bg, bar_radius, bar_radius, bar_radius, bar_radius)
		return
	var accent: Color = event_style.group_accent_color if event_style != null else EventSheetPalette.COLOR_GROUP_ACCENT
	# Per-group color tag wins over the theme (event-sheet parity, mirrors per-comment colors).
	if group_tint.a > 0.0:
		accent = group_tint
		bg = bg.lerp(Color(group_tint.r, group_tint.g, group_tint.b, bg.a), 0.22)
	var fold_bg: Color = event_style.group_fold_background_color if event_style != null else EventSheetPalette.COLOR_GROUP_FOLD_BG
	# Group corner rounding is a theme token (0 = the classic square bar). When rounded, the full-width
	# top/bottom accent hairlines inset by the radius so they don't overhang the rounded corners.
	var group_radius: int = event_style.group_corner_radius if event_style != null else 0
	_draw_rounded_rect(control, row_rect, bg, group_radius, group_radius, group_radius, group_radius)
	control.draw_rect(Rect2(row_rect.position.x + group_radius, row_rect.position.y, row_rect.size.x - 2.0 * group_radius, 1.0), accent.darkened(0.28), true)
	control.draw_rect(Rect2(row_rect.position.x + group_radius, row_rect.end.y - 1.0, row_rect.size.x - 2.0 * group_radius, 1.0), accent.darkened(0.38), true)
	if fold_rect.size != Vector2.ZERO:
		control.draw_rect(fold_rect.grow(1.0), fold_bg, true)


## A region fence's chrome. The opener wears the faintest wash of the region's own colour and
## a hairline in the theme's neutral guide colour at its left edge; the closing tick wears the
## hairline alone, over nothing, so it reads as the end of the dashed rule running down the body
## rather than as another row.
func _draw_region_row_chrome(control: CanvasItem, row_rect: Rect2, accent: Color, closing: bool,
		event_style: EventSheetEventStyle = null, rule: Color = EventSheetPalette.COLOR_TREE_GUIDE) -> void:
	var ink: Color = accent
	if ink.a <= 0.01:
		ink = event_style.behavior_accent_color if event_style != null else EventSheetPalette.COLOR_GROUP_ACCENT
	if not closing:
		control.draw_rect(row_rect, Color(ink.r, ink.g, ink.b, REGION_ROW_WASH_ALPHA), true)
	control.draw_rect(
		Rect2(row_rect.position.x, row_rect.position.y, EventSheetGroupFacts.BRACKET_WIDTH, row_rect.size.y),
		rule,
		true
	)


## A dashed box around one badge, drawn as four dashed strokes. Godot's own dashed-line primitive
## does the spacing, so the dashes here and the dashed rule down a region's body are the same mark.
func _draw_dashed_outline(control: CanvasItem, rect: Rect2, ink: Color) -> void:
	var corners: Array[Vector2] = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y)
	]
	for index: int in range(corners.size()):
		control.draw_dashed_line(
			corners[index], corners[(index + 1) % corners.size()], ink, 1.0, REGION_DASH_LENGTH
		)


## The tune-me marks: a dashed rule under each literal of a row that arrived as a worked example.
##
## The MARK is the one the editor already draws - `draw_dashed_line` at REGION_DASH_LENGTH, the same
## rhythm a fold mark's badge and a region's body rule are stroked with - so a reader who has met one
## dashed mark in this editor has met them all. It sits below the text baseline rather than through
## it: a strike-through already means "disabled" here, and a dashed underline has to read as an
## invitation instead.
##
## Which runs are marked comes from the row's OWN value ranges - the typed-literal spans the sentence
## already tints - so there is no second idea anywhere of what counts as a value in a row. A "muted"
## run is a reading's lead (`effect.` in front of a dial's name), not a value anybody would retype, so
## it is skipped.
func _draw_tune_marks(
	control: CanvasItem,
	baseline: Vector2,
	text: String,
	value_ranges: Array,
	max_width: float,
	font: Font,
	font_size: int,
	ink: Color
) -> void:
	if value_ranges.is_empty() or text.is_empty():
		return
	var limit: float = baseline.x + max_width
	var underline_y: float = baseline.y + maxf(float(font_size) * TUNE_MARK_DROP_RATIO, 2.0)
	var mark_ink: Color = Color(ink, ink.a * TUNE_MARK_ALPHA)
	for range_entry: Variant in value_ranges:
		if not (range_entry is Array) or (range_entry as Array).size() < 2:
			continue
		var entry: Array = range_entry as Array
		if entry.size() >= 3 and str(entry[2]) == "muted":
			continue
		var start: int = int(entry[0])
		var length: int = int(entry[1])
		if start < 0 or length <= 0 or start >= text.length():
			continue
		var lead_width: float = font.get_string_size(text.substr(0, start),
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var run_width: float = font.get_string_size(text.substr(start, length),
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var from_x: float = baseline.x + lead_width
		if from_x >= limit or run_width <= 0.0:
			continue
		control.draw_dashed_line(Vector2(from_x, underline_y),
			Vector2(minf(from_x + run_width, limit), underline_y), mark_ink, 1.0, REGION_DASH_LENGTH)


## The words of a sentence that have a card behind them: a dotted rule under each, and the rectangle
## each one landed in stamped back onto the span (`word_card_rects`), so the pointer is hit-tested
## against where the word really drew rather than against a second measurement. `word_cards` is a list
## of {"start", "length", "card"} over the span's drawn text.
func _draw_word_cards(
	control: CanvasItem,
	span: EventSheetSemanticSpan,
	metadata: Dictionary,
	baseline: Vector2,
	text: String,
	max_width: float,
	font: Font,
	font_size: int,
	ink: Color
) -> void:
	var limit: float = baseline.x + max_width
	var underline_y: float = baseline.y + maxf(float(font_size) * TUNE_MARK_DROP_RATIO, 2.0)
	var mark_ink: Color = Color(ink, ink.a * TUNE_MARK_ALPHA)
	# The words' offsets depend only on the text, the font and its size, so they are measured once
	# and kept on the span; a frame only re-measures after one of those changed.
	var offsets: Array = word_card_offsets(metadata, text, font, font_size)
	var stamped: Array = []
	for measured: Variant in offsets:
		var from_x: float = baseline.x + float((measured as Dictionary)["lead"])
		var run_width: float = float((measured as Dictionary)["width"])
		if from_x >= limit or run_width <= 0.0:
			continue
		var to_x: float = minf(from_x + run_width, limit)
		control.draw_dashed_line(Vector2(from_x, underline_y), Vector2(to_x, underline_y), mark_ink, 1.0,
			HOVER_CARD_DOT_LENGTH)
		var rect: Rect2 = Rect2(from_x, span.rect.position.y, to_x - from_x, span.rect.size.y)
		stamped.append({"rect": rect, "card": (measured as Dictionary)["card"]})
	# The stamp is rewritten only when a word landed somewhere new, so a still frame allocates nothing.
	if stamped != (metadata.get("word_card_rects", []) as Array):
		span.metadata["word_card_rects"] = stamped


## Each card word's offset from the start of the drawn text and its width, as
## [{"lead", "width", "card"}], measured once per text, font and size and kept on the span's
## metadata under `word_card_measure`.
static func word_card_offsets(metadata: Dictionary, text: String, font: Font, font_size: int) -> Array:
	var key: String = "%s|%d|%d" % [text, font.get_instance_id() if font != null else 0, font_size]
	var kept: Variant = metadata.get("word_card_measure", null)
	if kept is Dictionary and str((kept as Dictionary).get("key", "")) == key:
		return (kept as Dictionary).get("offsets", []) as Array
	var offsets: Array = []
	for entry: Variant in (metadata.get("word_cards", []) as Array):
		if not (entry is Dictionary) or font == null:
			continue
		var start: int = int((entry as Dictionary).get("start", -1))
		var length: int = int((entry as Dictionary).get("length", 0))
		if start < 0 or length <= 0 or start + length > text.length():
			continue
		offsets.append({
			"lead": font.get_string_size(text.substr(0, start), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x,
			"width": font.get_string_size(text.substr(start, length), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x,
			"card": (entry as Dictionary).get("card", {}),
		})
	metadata["word_card_measure"] = {"key": key, "offsets": offsets}
	return offsets


## The doors of a comment span: a hairline under every noun the project could prove, and the
## rectangle each one landed in stamped back onto the span.
##
## The stamp is the point. The renderer is the only thing that knows where a word actually drew -
## which visual line the wrap put it on, how far in it started - so it records that and the input
## layer hit-tests against it, exactly as the colour swatch and the object label already do. Nothing
## re-measures, so what is underlined and what is clickable cannot drift apart.
func _draw_comment_doors(
	control: CanvasItem,
	span: EventSheetSemanticSpan,
	metadata: Dictionary,
	text_origin: Vector2,
	line_height: float,
	breaks: PackedInt32Array,
	max_width: float,
	font: Font,
	font_size: int,
	ink: Color
) -> void:
	var doors: Array = metadata.get("doors", [])
	if doors.is_empty():
		return
	var text: String = str(metadata.get("door_text", span.text))
	var boxes: Array[Dictionary] = EventSheetCommentDoors.door_boxes(text, doors, breaks, font, font_size)
	if boxes.is_empty():
		return
	var limit: float = text_origin.x + max_width
	var rule_y: float = maxf(float(font_size) * TUNE_MARK_DROP_RATIO, 2.0)
	var rule_ink: Color = Color(ink, ink.a * DOOR_RULE_ALPHA)
	var stamped: Array = []
	for box: Dictionary in boxes:
		var from_x: float = text_origin.x + float(box["x"])
		var width: float = minf(float(box["width"]), limit - from_x)
		if width <= 0.0 or from_x >= limit:
			continue
		var baseline_y: float = text_origin.y + float(int(box["line"])) * line_height
		control.draw_line(Vector2(from_x, baseline_y + rule_y),
			Vector2(from_x + width, baseline_y + rule_y), rule_ink, DOOR_RULE_WIDTH)
		# The clickable box is the whole line-height band the word sits in, not the glyphs: a
		# pointer aimed at a word should not have to land between its ascender and its baseline.
		stamped.append({
			"door": box["door"],
			"rect": Rect2(from_x, baseline_y - font.get_ascent(font_size),
				width, maxf(line_height, font.get_height(font_size))),
		})
	span.metadata["door_rects"] = stamped


func _draw_spans(
	control: CanvasItem,
	row_data: EventRowData,
	font: Font,
	font_size: int,
	editing_span_index: int,
	editing_buffer: String,
	editing_caret: int,
	editing_select_anchor: int,
	selected_span_indices: Array,
	hovered_span_index: int,
	total_selected_spans: int,
	event_style: EventSheetEventStyle = null,
	selection_fill: Color = EventSheetPalette.COLOR_SELECTION,
	hover_fill: Color = EventSheetPalette.COLOR_HOVER,
	match_span_indices: Array = [],
	reading_style: EventSheetReadingStyle = null
) -> void:
	var reading: EventSheetReadingStyle = reading_style if reading_style != null else _fallback_reading_style()
	# The typed value tints, by kind: a theme's word colour where it states one, and where it is
	# clear the colour the sheet always used for that kind (the value highlight for a number, the
	# string and true/false colours for text and keywords).
	var word_number_color: Color = EventSheetEventStyle.stated_or(
		event_style.word_number_color if event_style != null else Color(0.0, 0.0, 0.0, 0.0),
		event_style.value_highlight_color if event_style != null else COLOR_VALUE)
	var word_text_color: Color = EventSheetEventStyle.stated_or(
		event_style.word_text_color if event_style != null else Color(0.0, 0.0, 0.0, 0.0), reading.string_value_color)
	var word_keyword_color: Color = EventSheetEventStyle.stated_or(
		event_style.word_keyword_color if event_style != null else Color(0.0, 0.0, 0.0, 0.0), reading.boolean_value_color)
	# A variable's name inside a sentence has no colour of its own before a theme states one, so a
	# clear token paints nothing new: the ranges are only merged in when it is stated.
	var word_variable_color: Color = event_style.word_variable_color if event_style != null else Color(0.0, 0.0, 0.0, 0.0)
	var colour_variables: bool = word_variable_color.a > 0.01
	# Whether ANY word colour is stated, which is what lets a grammar-read value piece show its
	# numbers and quoted text in their own colours instead of the one value tint it was built with.
	var colour_words: bool = colour_variables or (event_style != null and (event_style.word_number_color.a > 0.01
		or event_style.word_text_color.a > 0.01 or event_style.word_keyword_color.a > 0.01))
	# Multi-line blocks (in-flow GDScript, action-lane comments) paint as ONE merged
	# cell: union rects per block, background/hover/selection drawn once. The per-line
	# spans remain the layout + hit-test truth - the merge is purely visual (user
	# call: a 3-line GDScript action is one resized cell, not three stacked cells).
	var groups: Dictionary = resolve_block_groups(row_data.spans)
	var block_unions: Dictionary = groups["unions"]
	var block_heads: Dictionary = groups["heads"]
	# Selection/background for a block draws once at the union, regardless of WHICH
	# member line is the selected/hovered one (a single click selects only the clicked
	# line's span, often not the head - guarding on the head dropped the highlight).
	var drawn_block_selection: Dictionary = {}
	# Declutter: the "+ Add action" / "+ Add condition" affordances are hidden at rest and revealed
	# when the row is hovered or selected, so a populated sheet reads calmly instead of repeating
	# add links under every event. Events that have NO actions (or no real conditions - the Every
	# Tick placeholder doesn't count) keep theirs visible so newcomers can still discover them.
	# The spans stay in the layout model regardless (hit-testing + tests rely on them).
	var row_has_action: bool = false
	var row_has_condition: bool = false
	for probe_span: EventSheetSemanticSpan in row_data.spans:
		if probe_span == null or not (probe_span.metadata is Dictionary):
			continue
		var probe_meta: Dictionary = probe_span.metadata as Dictionary
		var probe_kind: String = str(probe_meta.get("kind", ""))
		if probe_kind == "action":
			row_has_action = true
		elif probe_kind == "trigger" or (probe_kind == "condition" and not bool(probe_meta.get("placeholder", false))):
			# A trigger occupies the lane too: an "On Ready -> act" row is complete, so its add
			# link can wait for hover like any populated lane.
			row_has_condition = true
	var reveal_add_action: bool = add_door_revealed(row_data.hovered, row_data.selected, row_has_action) \
			or add_action_line_rests(event_style)
	var reveal_add_condition: bool = add_condition_door_revealed(row_data.hovered, row_data.selected, row_has_condition, event_style)
	# A look that nests by lines puts an inverted condition's cross at the head of its WORDS, after the
	# object, so the cross and the sentence read as one thing: the lines that carry one are found here.
	var strips_look: bool = event_style != null and event_style.sub_event_strips
	var inverted_lines: Dictionary = {}
	if strips_look:
		for probe_span: EventSheetSemanticSpan in row_data.spans:
			if probe_span != null and probe_span.metadata is Dictionary \
					and NativeRowMarks.kind_mark_for(probe_span.metadata, probe_span.text) == NativeRowMarks.KIND_MARK_INVERTED:
				inverted_lines[int((probe_span.metadata as Dictionary).get("line_index", -1))] = true
	for span_index: int in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null:
			continue
		var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
		var span_kind: String = str(metadata.get("kind", ""))
		# A word the head bar had no room for is left out, not drawn at the row's corner.
		if bool(metadata.get("no_room", false)):
			continue
		if span_kind in ["add_action", "add_menu"] and not reveal_add_action:
			continue
		if span_kind == "add_condition" and not reveal_add_condition:
			continue
		# A function head's "+ Add parameter" rests unseen where the add lines are offered on hover.
		if span_kind == "verb_param_add" and event_style != null and event_style.add_lines_on_hover \
				and not (row_data.hovered or row_data.selected):
			continue
		if strips_look and row_data.row_type == EventRowData.RowType.GROUP:
			# The group bar of the look that nests by lines: a fold triangle, then the bold name, and
			# nothing at the right - no count, and the on/off switch only while it is off or pointed at.
			if bool(metadata.get("group_counts", false)):
				continue
			if str(metadata.get("group_action", "")) == "enabled" and not row_data.hovered and not row_data.disabled:
				continue
			if bool(metadata.get("group_fold_mark", false)):
				_draw_fold_arrow(control, span.rect, row_data.folded, true, event_style.gutter_icon_color)
				continue
		# The add affordances get button chrome (a faint pill) instead of the generic span hover
		# box, so they read as clickable buttons rather than stray muted text.
		var is_add_affordance: bool = span_kind == "add_action" or span_kind == "add_condition" or span_kind == "add_event" \
			or span_kind == "add_block_menu"
		# A foot in the look that nests by lines is quiet text, not a pill.
		if add_menu_link_wanted(event_style) and span_kind in ["add_event", "add_block_menu"]:
			is_add_affordance = false
		var in_block: bool = block_heads.has(span_index)
		var is_block_head: bool = in_block and int(block_heads[span_index]) == span_index
		if bool(metadata.get("chip", false)):
			if in_block:
				if is_block_head:
					_draw_block_cell(control, block_unions[span_index], metadata)
			elif bool(metadata.get("code_cell", false)):
				_draw_block_cell(control, span.rect, metadata)
			elif strips_look and (is_local_variable_row(row_data) or is_typed_name_span(metadata)):
				# A local on the sheet has no cell round its words: type, name and value stand on the canvas.
				# A function's parameter stands on its own band of the condition cell the same way.
				pass
			elif not (row_data.in_selection_run and row_data.selected):
				# Inside a selection run the cells lay no plate of their own: the run's one fill is
				# the only colour behind the words, so the branch reads as one block.
				_draw_chip_span(control, span, metadata, event_style.cell_corner_radius if event_style != null else 4)
			# A comment in the action lane drawn as a note (comment_notes): its card set inside the
			# cell, once per block, with the grip and the bubble on its first line.
			if bool(metadata.get("comment_note", false)) and event_style != null and (not in_block or is_block_head):
				NativeRowMarks.draw_comment_note_card(control, block_unions[span_index] if in_block else span.rect,
					span.rect.get_center().y, event_style.comment_row_background_color,
					event_style.comment_border_color, event_style.comment_text_color)
		if selected_span_indices.has(span_index):
			if bool(metadata.get("chip", false)):
				var head_for_block: int = int(block_heads.get(span_index, -1))
				if not in_block:
					_draw_chip_selected_span(control, span, metadata, selection_fill, total_selected_spans > 1)
				elif not drawn_block_selection.has(head_for_block):
					# One draw per block - alpha would otherwise stack when several
					# members are selected (rubber-band).
					drawn_block_selection[head_for_block] = true
					var selected_rect_span: EventSheetSemanticSpan = EventSheetSemanticSpan.new()
					selected_rect_span.rect = block_unions[span_index]
					_draw_chip_selected_span(control, selected_rect_span, metadata, selection_fill, total_selected_spans > 1)
			else:
				var selected_bg: Color = selection_fill
				selected_bg.a = 0.72
				control.draw_rect(span.rect.grow(2.0), selected_bg, true)
				var selected_outline: Color = selection_fill.lightened(SPAN_SELECT_OUTLINE_LIGHTEN)
				selected_outline.a = SPAN_SELECT_OUTLINE_ALPHA
				control.draw_rect(span.rect.grow(2.0), selected_outline, false, 1.0)
		elif match_span_indices.has(span_index) and span_index != hovered_span_index and not is_add_affordance:
			# A use of the hovered variable somewhere else in its scope: a tint far softer than
			# the cursor's own hover, so the eye finds every one of them without the sheet lighting up.
			var match_rect: Rect2 = block_unions[span_index] if in_block else span.rect
			var match_fill: Color = hover_fill
			match_fill.a = reading.name_highlight_strength
			control.draw_rect(match_rect.grow(1.0), match_fill, true)
			var match_edge: Color = hover_fill.lightened(SPAN_HOVER_OUTLINE_LIGHTEN)
			match_edge.a = 0.65
			control.draw_rect(match_rect.grow(1.0), match_edge, false, 1.0)
		elif span_index == hovered_span_index and not is_add_affordance:
			if bool(metadata.get("chip", false)):
				var hover_rect: Rect2 = block_unions[span_index] if in_block else span.rect
				_draw_cell_hover(control, hover_rect, event_style.cell_hover_color if event_style != null else _fallback_event_style().cell_hover_color)
			else:
				# Softened span hover (user call: highlighting strained the eyes).
				var hover_bg: Color = hover_fill
				hover_bg.a = 0.28
				control.draw_rect(span.rect.grow(1.0), hover_bg, true)
				var hover_outline: Color = hover_fill.lightened(SPAN_HOVER_OUTLINE_LIGHTEN)
				hover_outline.a = 0.55
				control.draw_rect(span.rect.grow(1.0), hover_outline, false, 1.0)
		# A variable's badge tiles, at the row's right where the layout reserved them. Painted from the
		# name span that carries them, so the row needs no span of its own for each tile.
		if show_variable_badges and metadata.get("badge_tiles_x") is float:
			_draw_variable_badges(control, span, metadata, event_style)
		if bool(metadata.get("italic_note", false)) and span_index != editing_span_index:
			var note_size: int = EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))
			var note_baseline: float = span.rect.position.y + (span.rect.size.y * ROW_VERTICAL_CENTER_RATIO) \
				+ (note_size * FONT_BASELINE_OFFSET_RATIO)
			_draw_text(control, Vector2(span.rect.position.x, note_baseline), span.text,
				NativeVariableMarks.italic_room(font, span.text, note_size, maxf(span.rect.size.x - 2.0, 1.0)),
				NativeVariableMarks.italic_font(font), note_size,
				metadata.get("text_color", _get_span_color(span.type, event_style, reading)))
			continue
		if bool(metadata.get("comment_note_lead", false)):
			# A note's grip and speech bubble, in the room the lead span holds before its words.
			var note_ink: Color = load(RUN_MARKS_PATH).comment_ink(event_style.comment_text_color if event_style != null else EventSheetPalette.COLOR_COMMENT, row_data.custom_color)
			NativeRowMarks.draw_comment_note_lead(control, span.rect.position.x, span.rect.get_center().y, note_ink)
			continue
		if bool(metadata.get("badge", false)):
			# The Inspector mark joins the badge tiles while they are shown; it measured to nothing.
			if show_variable_badges and bool(metadata.get("inspector_badge", false)):
				continue
			_draw_badge_span(control, span, font, font_size, metadata, event_style)
			continue
		if show_value_glyphs and row_data.variable_row and span_index != editing_span_index \
				and _draw_variable_word(control, span, metadata, font, font_size, event_style, reading):
			continue
		var color: Color = metadata.get("text_color", _get_span_color(span.type, event_style, reading))
		if row_data.row_type == EventRowData.RowType.COMMENT:
			color = load(RUN_MARKS_PATH).comment_ink(color, row_data.custom_color, event_style.comment_row_background_color, event_style.row_background_color) if event_style != null else color
		# While the game runs, the state it is in lights up in the state row: its name sits on a plate.
		var live_token_text: String = ""
		if metadata.has("state_name") and EventSheetStateWatch.is_live() \
				and EventSheetStateWatch.live_members().has(str(metadata["state_name"])):
			color = event_style.value_highlight_color
			# The time it has held rides inside the same token, in the room the row reserved for it; the
			# plate is as wide as what it says, so the room held for a longer reading does not show.
			live_token_text = EventSheetStateWatch.token_text(str(metadata["state_name"]))
			var plate: Rect2 = span.rect.grow_individual(2.0, -3.0, 2.0, -3.0)
			if not live_token_text.is_empty():
				plate.size.x = minf(plate.size.x, font.get_string_size(live_token_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 6.0)
			control.draw_rect(plate, Color(event_style.value_highlight_color, 0.22), true)
		# The type word is the guide rail on a variable's value: while the field is being typed
		# into, a literal the declared type cannot hold turns amber with the reason on the row, never
		# a modal. The value is still whatever the file says until Enter.
		if span_index == editing_span_index and metadata.has("variable_type_name") \
				and not EventSheetVariableSentence.value_fits(str(metadata["variable_type_name"]), editing_buffer):
			color = reading.lift_note_badge_foreground_color
		var ace_enabled: bool = bool(metadata.get("ace_enabled", true))
		if not ace_enabled:
			color = color.lerp(TEXT_MUTED, 0.6)
		if show_hover_add_links and span_kind in ["add_condition", "add_action", "add_menu"]:
			_draw_add_link(control, span, span_kind, font, font_size, metadata, event_style,
				span_index == hovered_span_index)
			continue
		if is_add_affordance:
			_draw_add_affordance_pill(control, span.rect, color, span_index == hovered_span_index)
		if row_data.row_type == EventRowData.RowType.GROUP and bool(metadata.get("group_title", false)):
			color = event_style.group_title_color if event_style != null else EventSheetPalette.COLOR_GROUP_TITLE
		# A group that is off is dimmed rather than struck through: it is still a group you read and
		# switch on, and its counts already say "off".
		var dimmed_group: bool = row_data.disabled and row_data.row_type == EventRowData.RowType.GROUP
		if dimmed_group:
			color = Color(color, color.a * DISABLED_GROUP_ALPHA)
		var draw_text: String = editing_buffer if span_index == editing_span_index else span.text
		if not live_token_text.is_empty():
			draw_text = live_token_text
		var draw_font_size: int = EventSheetPalette.resolve_font_size(
			font_size,
			int(metadata.get("font_size_delta", 0))
		)
		if row_data.row_type == EventRowData.RowType.GROUP and bool(metadata.get("group_title", false)):
			draw_font_size = EventSheetPalette.resolve_font_size(draw_font_size, 0, 1)
		var baseline_y: float = span.rect.position.y + (span.rect.size.y * ROW_VERTICAL_CENTER_RATIO) + (draw_font_size * FONT_BASELINE_OFFSET_RATIO)
		var text_padding: float = float(metadata.get("padding_x", 0.0)) if bool(metadata.get("chip", false)) else 0.0
		var text_x: float = span.rect.position.x + text_padding
		var right_padding: float = text_padding if bool(metadata.get("chip", false)) else 2.0
		var text_width: float = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		# A parameter or a local of the look that nests by lines is its mark, its type and its bold name.
		if strips_look and is_typed_name_span(metadata) and span_index != editing_span_index:
			_draw_typed_name(control, span, metadata, font, draw_font_size, event_style, reading)
			continue
		# Event-sheet-style object icon + label drawn before the ACE text
		# (e.g. "[icon] System  Is on floor").
		var object_icon: Variant = metadata.get("object_icon")
		if object_icon is Texture2D:
			# Event-sheet icon chip: a subtle rounded plate behind the icon so every row's icon
			# reads as one tidy framed column (the "{my}" look).
			var plate_y: float = span.rect.position.y + (span.rect.size.y - OBJECT_ICON_PLATE_SIZE) * 0.5
			var plate_rect := Rect2(text_x, plate_y, OBJECT_ICON_PLATE_SIZE, OBJECT_ICON_PLATE_SIZE)
			# A look that nests by lines draws the icon bare, on the lane itself, with no tile behind it.
			if not strips_look:
				control.draw_style_box(_object_icon_plate_style(color), plate_rect)
			# Bare on the lane there is no tile to centre it on: the icon stands where the lane's padding ends.
			var icon_inset: float = 0.0 if strips_look else (OBJECT_ICON_PLATE_SIZE - OBJECT_ICON_SIZE) * 0.5
			var icon_rect := Rect2(text_x + icon_inset, plate_y + (OBJECT_ICON_PLATE_SIZE - OBJECT_ICON_SIZE) * 0.5, OBJECT_ICON_SIZE, OBJECT_ICON_SIZE)
			# System and the input devices wear a glyph of their own (a gear, a keyboard, a mouse...)
			# instead of their category's icon, in the object ink, so the catch-all object reads as one
			# thing on every row. Same box, same advance: only what is painted in it changes.
			var object_glyph: String = NativeRowMarks.line_glyph_for(metadata)
			# The icon's x, stamped for the one that measures it (the render harness asserts it).
			span.metadata["object_icon_x"] = icon_rect.position.x
			# An Else line in the look that nests by lines names its object with no icon: the room is
			# kept, so the name still stands at the lane's one x.
			var icon_hidden: bool = strips_look and span_kind == "else_keyword"
			if icon_hidden:
				pass
			elif strips_look and bool(metadata.get("behaviour_write", false)):
				# A write to the behaviour's own variable wears the one node icon, whichever verb wrote it.
				var node_icon: Texture2D = EventSheetACEIcons.editor_icon("Node")
				control.draw_texture_rect(node_icon if node_icon != null else object_icon as Texture2D, icon_rect, false)
			elif strips_look and span_kind == "define_function":
				# A function's head names no object: it leads with the arrow a line that fires wears, in
				# the words' own ink, and its words follow at the lane's one x.
				NativeRowMarks.draw_kind_mark(control, icon_rect, NativeRowMarks.KIND_MARK_TRIGGER, color)
			elif object_glyph.is_empty():
				control.draw_texture_rect(object_icon as Texture2D, icon_rect, false)
			else:
				NativeRowMarks.draw_object_glyph(control, icon_rect, object_glyph, NativeRowMarks.glyph_ink(object_glyph, color))
			text_x += object_icon_advance(event_style)
			text_width = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		elif strips_look and not str(metadata.get("object_label", "")).is_empty() and bool(metadata.get("chip", false)):
			# No icon on this line (a branch, a name with none): its object name still starts where the
			# lane's other names do, in the room an icon would have held.
			text_x += object_icon_advance(event_style)
			text_width = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		var object_label: String = EventSheetSystemWord.shown_object(str(metadata.get("object_label", "")))
		if not object_label.is_empty():
			var object_color: Color = event_style.object_label_color if event_style != null else COLOR_OBJECT
			# Event-sheet sub-lane: a fixed object column aligns every row's display text at the
			# same edge (label clipped to the column); width 0 keeps the classic flow where
			# text follows each label.
			# The lane width comes back through the control (the same way zoom does above): _draw_spans
			# does not receive the lane rects, and the column MUST be bounded by the same number the
			# measure / hit-test twins use or draw and hit-test drift apart.
			var drawn_lane: String = str(metadata.get("lane", ""))
			var lane_bound: float = control.lane_width_for(drawn_lane, int(metadata.get("row_indent", 0))) if control.has_method("lane_width_for") else 0.0
			var object_column_width: float = object_column_width_for(event_style, drawn_lane, lane_bound, control.object_label_floor(drawn_lane) if control.has_method("object_label_floor") else 0.0)
			# Sub-lane alignment: the layout stamps the per-span column width whose boundary
			# lands on the lane's SHARED separator x (a badge shifts a cell's start; the fixed
			# style width would drift its separator off the lines below). Prefer it when set.
			var aligned_column: Variant = metadata.get("object_column_px")
			if object_column_width > 0.0 and aligned_column is float and is_equal_approx(float(metadata.get("object_column_base", -1.0)), object_column_width):
				object_column_width = aligned_column
			if object_column_width > 0.0:
				# A name too long for the column ELIDES ("CharacterBody2D" -> "CharacterBo…") rather than
				# being sliced mid-glyph: draw_string's width argument clips, it does not ellipsize, and a
				# column the user can drag narrow needs to degrade legibly at any width.
				var label_limit: float = min(object_column_width - 6.0, text_width)
				_draw_text(control, Vector2(text_x, baseline_y), _elide(object_label, label_limit, font, draw_font_size), label_limit, font, draw_font_size, object_color)
				# The variable's OWN name, muted, after the class the object column now says.
				# The class is what the object is; the name is which one, and a reader who goes looking
				# for it in the code needs both. Drawn INSIDE the column and only when the column has
				# room left, so every row's text still starts on the same edge.
				var column_note: String = str(metadata.get("object_note", ""))
				if not column_note.is_empty():
					var used: float = font.get_string_size(object_label + " ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
					var note_room: float = label_limit - used
					if note_room > 12.0:
						var column_note_color: Color = object_color
						column_note_color.a *= 0.55
						_draw_text(control, Vector2(text_x + used, baseline_y),
							_elide(column_note, note_room, font, draw_font_size), note_room, font,
							draw_font_size, column_note_color)
				text_x += object_column_width
			else:
				_draw_text(control, Vector2(text_x, baseline_y), object_label, text_width, font, draw_font_size, object_color)
				text_x += font.get_string_size(object_label + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
				# The variable's OWN name, muted, beside the class the object column now says.
				# The class is what the object is; the name is which one, and a reader who goes
				# looking for it in the code needs both. Flow mode only: in column mode the column is
				# the class's, and a second word in it would push every row's text out of alignment.
				var object_note: String = str(metadata.get("object_note", ""))
				if not object_note.is_empty():
					var note_color: Color = object_color
					note_color.a *= 0.55
					_draw_text(control, Vector2(text_x, baseline_y), object_note, text_width, font, draw_font_size, note_color)
					text_x += font.get_string_size(object_note + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
			# The object column's RESTING separator - a hairline on the same boundary the resize grab
			# uses. An event sheet shows this split permanently, so the object column reads as a real column
			# rather than as text that happens to start further along; without it the boundary was
			# invisible until the cursor crossed it and the resize cursor appeared.
			# ONLY in column mode: in flow mode there is no column, so a line after each label would
			# just be a ragged staircase marking a boundary that does not exist.
			if object_column_width > 0.0 and not strips_look:
				_draw_object_column_separator(control, span, text_x, event_style)
			text_width = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		# The cross of an inverted condition leads its words, the width of the room it asks for.
		if strips_look and span_kind == "condition" and str(metadata.get("lane", "")) == "condition" \
				and inverted_lines.has(int(metadata.get("line_index", -1))):
			var cross_side: float = INVERTED_MARK_SIDE
			# The X is painted in the middle half of its square, so the square starts a quarter before the
			# words' x and the strokes start on it.
			var cross_rect := Rect2(text_x - cross_side * 0.25, span.rect.get_center().y - cross_side * 0.5, cross_side, cross_side)
			NativeRowMarks.draw_kind_mark(control, cross_rect, NativeRowMarks.KIND_MARK_INVERTED,
				event_style.invert_marker_color)
			text_x += INVERTED_MARK_ADVANCE
			text_width = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		# A bool's tick box and a resource's chip sit in front of the value's own text, in the room the
		# layout measured for them; the text then draws as it always did, colours and all.
		if show_value_glyphs and row_data.variable_row and span_index != editing_span_index:
			match str(metadata.get("value_glyph", "")):
				NativeVariableMarks.GLYPH_BOOL:
					text_x += NativeVariableMarks.draw_tick_box(control, text_x, span.rect.get_center().y,
						bool(metadata.get("value_on", false)), _family_ink(event_style, NativeVariableMarks.FAMILY_BOOL),
						NativeVariableMarks.frame_ink(section_fill(event_style, false)))
				NativeVariableMarks.GLYPH_RESOURCE:
					var chip_text_width: float = font.get_string_size(span.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
					text_x += NativeVariableMarks.draw_resource_chip(control, text_x, span.rect.get_center().y,
						chip_text_width, _family_ink(event_style, NativeVariableMarks.FAMILY_OBJECT),
						NativeVariableMarks.frame_ink(section_fill(event_style, false)))
			text_width = max(span.rect.size.x - (text_x - span.rect.position.x) - right_padding, 1.0)
		metadata["text_at"] = Vector2(text_x, draw_font_size)  # Where the words begin, for a click on a name.
		var value_ranges: Array = metadata.get("value_ranges", []) if span_index != editing_span_index else []
		# What the painter walks: the value ranges, plus - where the theme colours variables - the
		# variable names the row builder found in the sentence. Kept apart from value_ranges, which the
		# tune-me marks read and which must keep meaning "a literal the reader may retune".
		var painted_ranges: Array = value_ranges
		if colour_variables and span_index != editing_span_index:
			painted_ranges = NativeRowMarks.merged_word_ranges(value_ranges, metadata.get("variable_ranges", []))
		var param_ranges: Array = metadata.get("param_ranges", []) if span_index != editing_span_index else []
		var bbcode_segments: Array = metadata.get("bbcode_segments", []) if span_index != editing_span_index else []
		# A colour value leads with its square, drawn into a gap of spaces left in the words ahead of
		# it: the text, its value ranges and its styled pieces are all moved by the same gap, so
		# nothing about how the words paint changes and the square is part of the run.
		var colour_marks: Array = colour_square_marks(metadata) if span_index != editing_span_index and live_token_text.is_empty() else []
		var colour_gap: String = ""
		if not colour_marks.is_empty():
			colour_gap = colour_gap_text(font, draw_font_size)
			draw_text = text_with_colour_gaps(draw_text, colour_marks, colour_gap)
			value_ranges = ranges_with_colour_gaps(value_ranges, colour_marks, colour_gap.length())
			painted_ranges = ranges_with_colour_gaps(painted_ranges, colour_marks, colour_gap.length())
			param_ranges = ranges_with_colour_gaps(param_ranges, colour_marks, colour_gap.length())
			if not bbcode_segments.is_empty():
				bbcode_segments = segments_with_colour_gaps(bbcode_segments, colour_marks, colour_gap)
		var plain_weight: bool = strips_look and span_kind in ["condition", "action"]
		# The code echo rests at a fraction of its colour so the sentence leads, and comes up
		# to full the moment the pointer is on the row it belongs to.
		if row_data.hovered and bool(metadata.get("code_echo", false)) and not bbcode_segments.is_empty():
			bbcode_segments = opaque_segments(bbcode_segments)
		if not bbcode_segments.is_empty():
			# BBCode-lite cells: sequential styled segments (bold = the bold face, stroked). A segment the
			# author left colour-less still shows the typed value TINTS - its text is split at
			# the value-range boundaries (offsets into the stripped text) and each piece draws
			# in its range's hue, so `[b]{amount}[/b]` reads bold AND number-green.
			# When the layout stamped segment_wrap_breaks (the cell is taller than one line),
			# the segment run is sliced at those exact offsets and drawn as stacked visual
			# lines - the event-sheet rule: the cell grows, styled text never clips.
			var bbcode_value_color: Color = word_number_color
			var seg_breaks: PackedInt32Array = metadata.get("segment_wrap_breaks", PackedInt32Array()) if span_index != editing_span_index else PackedInt32Array()
			if seg_breaks.is_empty():
				seg_breaks = PackedInt32Array([0])
			var total_length: int = 0
			for length_segment: Dictionary in bbcode_segments:
				total_length += str(length_segment.get("text", "")).length()
			var seg_line_h: float = float(metadata.get("comment_line_height", draw_font_size + 6))
			var first_baseline_y: float = baseline_y
			if seg_breaks.size() > 1:
				# Multi-line: start from a first-line baseline (baseline_y centers on the whole
				# multi-line rect), same recompute the wrapped-comment path does.
				first_baseline_y = span.rect.position.y + (seg_line_h * ROW_VERTICAL_CENTER_RATIO) + (draw_font_size * FONT_BASELINE_OFFSET_RATIO)
			for break_index in range(seg_breaks.size()):
				var seg_line_start: int = seg_breaks[break_index]
				var seg_line_end: int = seg_breaks[break_index + 1] if break_index + 1 < seg_breaks.size() else total_length
				var line_baseline_y: float = first_baseline_y + float(break_index) * seg_line_h
				var segment_x: float = text_x
				var segment_offset: int = 0
				for segment: Dictionary in bbcode_segments:
					var full_segment_text: String = str(segment.get("text", ""))
					var segment_start: int = segment_offset
					segment_offset += full_segment_text.length()
					if full_segment_text.is_empty() or segment_offset <= seg_line_start or segment_start >= seg_line_end:
						continue
					var piece_from: int = maxi(segment_start, seg_line_start)
					var piece_offset_shift: int = piece_from
					var segment_text: String = full_segment_text.substr(piece_from - segment_start, mini(segment_offset, seg_line_end) - piece_from)
					if segment_text.is_empty():
						continue
					var has_author_color: bool = segment.get("color") is Color
					var segment_color: Color = segment.get("color") if has_author_color else color
					# A grammar-read piece says what kind of word it is. Where the theme states word
					# colours, a NAME or VALUE piece is walked through the ranges too, so the sheet's own
					# variables and the literals inside it take their colours while every other word
					# (a key, a property, an engine name) keeps the piece's own.
					var segment_tone: String = str(segment.get("tone", ""))
					var tinted_by_ranges: bool = not has_author_color or (colour_words and segment_tone in ["name", "value"])
					if bool(segment.get("italic", false)):
						segment_color = Color(segment_color, segment_color.a * 0.85)
					var remaining: float = text_width - (segment_x - text_x)
					if remaining <= 1.0:
						break
					# A line of the look that nests by lines reads in one weight: its object leads it, not
					# its names or values.
					var segment_bold: bool = bool(segment.get("bold", false)) and not plain_weight
					if plain_weight and segment_tone == "name":
						segment_color = color
					if not tinted_by_ranges or painted_ranges.is_empty():
						var segment_font: Font = bold_font(font) if segment_bold else font
						_draw_text(control, Vector2(segment_x, line_baseline_y), segment_text, remaining, segment_font, draw_font_size, segment_color)
					else:
						var shifted_ranges: Array = []
						for value_range: Variant in painted_ranges:
							if value_range is Array and (value_range as Array).size() >= 2:
								var local_start: int = int((value_range as Array)[0]) - piece_offset_shift
								if local_start + int((value_range as Array)[1]) > 0 and local_start < segment_text.length():
									var kept: Array = [maxi(local_start, 0),
										mini(local_start + int((value_range as Array)[1]), segment_text.length()) - maxi(local_start, 0)]
									if (value_range as Array).size() >= 3:
										kept.append((value_range as Array)[2])
									shifted_ranges.append(kept)
						_draw_text_with_values(control, Vector2(segment_x, line_baseline_y), segment_text, shifted_ranges,
							remaining, bold_font(font) if segment_bold else font, draw_font_size,
							segment_color, bbcode_value_color, word_text_color, word_keyword_color, TEXT_MUTED, word_variable_color)
					segment_x += font.get_string_size(segment_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
		elif bool(metadata.get("comment_wrap", false)) and span_index != editing_span_index:
			# Wrapped comment: draw from the top of the (multi-line-tall) cell so the whole
			# note reads vertically. baseline_y centers on the WHOLE rect, so recompute a
			# first-line baseline using the single-line height the layout reserved.
			var comment_line_h: float = float(metadata.get("comment_line_height", draw_font_size + 6))
			var comment_baseline_y: float = span.rect.position.y + (comment_line_h * ROW_VERTICAL_CENTER_RATIO) + (draw_font_size * FONT_BASELINE_OFFSET_RATIO)
			_draw_wrapped_text(control, Vector2(text_x, comment_baseline_y), draw_text,
				_wrapped_line_starts(metadata, draw_text, text_width, font, draw_font_size),
				comment_line_h, text_width, font, draw_font_size, color)
		elif painted_ranges.is_empty():
			# A span flagged `elide` gives up its tail with an ellipsis and a gap rather than being
			# sliced against whatever the layout put after it (a class head's includers against the
			# head's own code echo, on a dock too narrow for both).
			# So does a chip after a condition, which yields its room to the condition once it would take
			# more than its share of the lane (EventSheetViewportRowMetrics.condition_trailing_width). A chip
			# that fits is drawn whole: eliding text that fits changes nothing.
			var yielded_chip: bool = EventSheetViewportRowMetrics.TRAILING_CHIP_KINDS.has(span_kind)
			if (bool(metadata.get("elide", false)) or yielded_chip) and span_index != editing_span_index:
				draw_text = elide_with_gap(draw_text, text_width, font, draw_font_size)
			_draw_text(control, Vector2(text_x, baseline_y), draw_text, text_width, font, draw_font_size, color)
		else:
			_draw_text_with_values(control, Vector2(text_x, baseline_y), draw_text, painted_ranges, text_width, font, draw_font_size, color, word_number_color, word_text_color, word_keyword_color, reading.muted_text_color, word_variable_color)
		# A group's name in the look that nests by lines is bold: the same words once more in the bold face.
		if strips_look and bool(metadata.get("group_title", false)) and span_index != editing_span_index:
			_draw_text(control, Vector2(text_x, baseline_y), draw_text, text_width, bold_font(font), draw_font_size, color)
		# The event-sheet parameter emphasis: every substituted parameter value re-draws in the
		# bold face the BBCode cells' bold uses, in whatever colour that run already has, so
		# the typed value tints never wash out.
		# The look that nests by lines draws a line in one weight, so it has no such emphasis.
		if not param_ranges.is_empty() and bbcode_segments.is_empty() and not bool(metadata.get("comment_wrap", false)) \
				and not plain_weight:
			_draw_param_emphasis(control, Vector2(text_x, baseline_y), draw_text, param_ranges, painted_ranges,
				text_width, font, draw_font_size, color, word_number_color,
				word_text_color, word_keyword_color, reading.muted_text_color, word_variable_color)
		# The doors of a comment: a noun the project's own indexes could prove gets a hairline under
		# it and a rectangle stamped back for the click. Measured against the very break points this
		# span was just drawn with, so a door on a wrapped note underlines the line it is really on.
		# The cell being EDITED has no doors - it is a text field for as long as it is being typed in.
		if span_index != editing_span_index and not (metadata.get("doors", []) as Array).is_empty():
			var door_line_h: float = float(metadata.get("comment_line_height", draw_font_size + 6))
			var door_breaks := PackedInt32Array([0])
			var door_baseline_y: float = baseline_y
			var wrapped_baseline_y: float = span.rect.position.y + (door_line_h * ROW_VERTICAL_CENTER_RATIO) \
				+ (draw_font_size * FONT_BASELINE_OFFSET_RATIO)
			if not bbcode_segments.is_empty():
				var stamped_breaks: PackedInt32Array = metadata.get("segment_wrap_breaks", PackedInt32Array())
				if stamped_breaks.size() > 1:
					door_breaks = stamped_breaks
					door_baseline_y = wrapped_baseline_y
			elif bool(metadata.get("comment_wrap", false)):
				door_breaks = _wrapped_line_starts(metadata, draw_text, text_width, font, draw_font_size)
				door_baseline_y = wrapped_baseline_y
			_draw_comment_doors(control, span, metadata, Vector2(text_x, door_baseline_y),
				door_line_h, door_breaks, text_width, font, draw_font_size, color)
		# The tune-me marks: on a row that arrived as a worked example, every literal in it is the
		# EXAMPLE's value and the reader is meant to replace it. A dashed rule under each one says so
		# without changing one character of what the row reads as.
		if row_data.tunable and span_index != editing_span_index:
			_draw_tune_marks(control, Vector2(text_x, baseline_y), draw_text, value_ranges,
				text_width, font, draw_font_size, reading.muted_text_color)
		# A word with a card behind it (the head bar's name and counts) wears a dotted rule, the mark a
		# reader knows for "more on hover".
		if bool(metadata.get("hover_card_mark", false)) and span_index != editing_span_index:
			var mark_run: float = minf(font.get_string_size(draw_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				draw_font_size).x, text_width)
			var mark_y: float = baseline_y + maxf(float(draw_font_size) * TUNE_MARK_DROP_RATIO, 2.0)
			control.draw_dashed_line(Vector2(text_x, mark_y), Vector2(text_x + mark_run, mark_y),
				Color(reading.muted_text_color, reading.muted_text_color.a * TUNE_MARK_ALPHA), 1.0, HOVER_CARD_DOT_LENGTH)
		# Words inside the sentence that have a card behind them (a state's name in "is RUN"): each gets
		# the same dotted rule, and the rectangle it landed in is stamped back for the hover to hit-test.
		if not (metadata.get("word_cards", []) as Array).is_empty() and span_index != editing_span_index:
			_draw_word_cards(control, span, metadata, Vector2(text_x, baseline_y), draw_text,
				text_width, font, draw_font_size, reading.muted_text_color)
		if not colour_marks.is_empty():
			_draw_colour_squares(control, span, colour_marks, draw_text, colour_gap.length(), text_x, font, draw_font_size, reading)
		elif span.metadata is Dictionary:
			# (A cell a drag in hand has lifted out of the row is drawn as an empty span with no metadata.)
			span.metadata.erase("colour_square_rects")
		# Compression cue: an ACE that compiles to MORE than one line is doing abstraction
		# work - a quiet "→N" after the text makes that legible, so plain 1:1 rows read as
		# Extract-to-Function candidates and compressing rows read as earned leverage.
		var compiled_lines: int = int(metadata.get("compiled_lines", 0))
		if compiled_lines > 1 and span_index != editing_span_index:
			var cue_x: float = text_x + minf(font.get_string_size(draw_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x, text_width) + 8.0
			var cue_font_size: int = maxi(draw_font_size - 2, 8)
			var cue_color: Color = Color(TEXT_MUTED, TEXT_MUTED.a * 0.85)
			_draw_text(control, Vector2(cue_x, baseline_y), "→%d" % compiled_lines, 64.0, font, cue_font_size, cue_color)
		# Strike through the text when the ACE is disabled OR its whole row (event/group/
		# comment) is disabled, so "commented out" reads clearly like in code.
		if not ace_enabled or (row_data != null and row_data.disabled and not dimmed_group):
			var strike_y: float = span.rect.get_center().y
			control.draw_line(
				Vector2(span.rect.position.x, strike_y),
				Vector2(span.rect.end.x, strike_y),
				color,
				1.0,
				true
			)
		if span_index == editing_span_index:
			# Inline text selection: a translucent band over anchor..caret (drawn over the
			# text, low alpha = the classic highlight look).
			if editing_select_anchor >= 0 and editing_select_anchor != editing_caret:
				var select_from: int = clamp(mini(editing_select_anchor, editing_caret), 0, draw_text.length())
				var select_to: int = clamp(maxi(editing_select_anchor, editing_caret), 0, draw_text.length())
				var select_x: float = text_x + font.get_string_size(draw_text.substr(0, select_from), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
				var select_w: float = font.get_string_size(draw_text.substr(select_from, select_to - select_from), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
				select_w = minf(select_w, maxf(span.rect.end.x - right_padding - select_x, 0.0))
				if select_w > 0.0:
					control.draw_rect(Rect2(select_x, span.rect.position.y + 3.0, select_w, span.rect.size.y - 6.0), reading.text_selection_color, true)
			var prefix: String = draw_text.substr(0, clamp(editing_caret, 0, draw_text.length()))
			var prefix_width: float = font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
			var caret_x: float = min(text_x + prefix_width + 1.0, span.rect.end.x - right_padding)
			control.draw_line(
				Vector2(caret_x, span.rect.position.y + 5.0),
				Vector2(caret_x, span.rect.end.y - 5.0),
				reading.primary_text_color,
				1.0,
				true
			)


## Paints the variable-row words the native look draws whole, and says whether it did: the type
## word in its family's colour and the monospaced face it was measured in, a vector's X / Y fields in
## place of its text, and the `##` note in italics. Anything else falls through to the ordinary
## painter.
func _draw_variable_word(control: CanvasItem, span: EventSheetSemanticSpan, metadata: Dictionary, font: Font,
		font_size: int, event_style: EventSheetEventStyle, reading: EventSheetReadingStyle) -> bool:
	var draw_font_size: int = EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))
	var centre_y: float = span.rect.position.y + span.rect.size.y * ROW_VERTICAL_CENTER_RATIO
	var family: String = str(metadata.get("variable_type_family", ""))
	if bool(metadata.get("variable_type_span", false)) and not family.is_empty():
		# A type the code does not write (`var hp := 100`) leans and greys: it is the one Godot infers.
		var inferred: bool = bool(metadata.get("variable_type_inferred", false))
		var ink: Color = reading.muted_text_color if inferred else _family_ink(event_style, family)
		if ink.a <= 0.01:
			ink = metadata.get("text_color", reading.secondary_text_color)
		var type_size: int = NativeVariableMarks.type_font_size(draw_font_size)
		var type_font: Font = NativeVariableMarks.mono_font(font)
		var type_x: float = span.rect.position.x
		# A state machine's type word leads with the state glyph, on the same plate every object's icon
		# sits on.
		if metadata.get("object_icon") is Texture2D and not NativeRowMarks.line_glyph_for(metadata).is_empty():
			var plate_y: float = span.rect.position.y + (span.rect.size.y - OBJECT_ICON_PLATE_SIZE) * 0.5
			control.draw_style_box(_object_icon_plate_style(ink), Rect2(type_x, plate_y, OBJECT_ICON_PLATE_SIZE, OBJECT_ICON_PLATE_SIZE))
			var inset: float = (OBJECT_ICON_PLATE_SIZE - OBJECT_ICON_SIZE) * 0.5
			var glyph: String = NativeRowMarks.line_glyph_for(metadata)
			NativeRowMarks.draw_object_glyph(control, Rect2(type_x + inset, plate_y + inset, OBJECT_ICON_SIZE, OBJECT_ICON_SIZE),
				glyph, NativeRowMarks.glyph_ink(glyph, ink))
			type_x += OBJECT_ICON_ADVANCE
		var type_face: Font = NativeVariableMarks.italic_font(type_font) if inferred else type_font
		_draw_text(control, Vector2(type_x, centre_y + type_size * FONT_BASELINE_OFFSET_RATIO), span.text,
			maxf(span.rect.size.x - (type_x - span.rect.position.x), 1.0), type_face, type_size, ink)
		# A type has a card behind it, and says so with the same dotted rule as every other word that has one.
		if bool(metadata.get("hover_card_mark", false)):
			var run: float = minf(type_face.get_string_size(span.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, type_size).x,
				maxf(span.rect.size.x - (type_x - span.rect.position.x), 1.0))
			var rule_y: float = centre_y + type_size * FONT_BASELINE_OFFSET_RATIO + maxf(float(type_size) * TUNE_MARK_DROP_RATIO, 2.0)
			control.draw_dashed_line(Vector2(type_x, rule_y), Vector2(type_x + run, rule_y),
				Color(reading.muted_text_color, reading.muted_text_color.a * TUNE_MARK_ALPHA), 1.0, HOVER_CARD_DOT_LENGTH)
		return true
	if str(metadata.get("value_glyph", "")) == NativeVariableMarks.GLYPH_VECTOR:
		var value_ink: Color = metadata.get("text_color", _get_span_color(span.type, event_style, reading))
		var surface: Color = section_fill(event_style, false)
		NativeVariableMarks.draw_vector_fields(control, span.rect.position.x, span.rect.get_center().y,
			PackedStringArray(metadata.get("value_axes", PackedStringArray())), font, draw_font_size, value_ink,
			NativeVariableMarks.axis_colors(surface), NativeVariableMarks.frame_ink(surface))
		return true
	if bool(metadata.get("variable_doc_note", false)) and not bool(metadata.get("comment_wrap", false)):
		var note_ink: Color = metadata.get("text_color", reading.muted_text_color)
		_draw_text(control, Vector2(span.rect.position.x, centre_y + draw_font_size * FONT_BASELINE_OFFSET_RATIO), span.text,
			NativeVariableMarks.italic_room(font, span.text, draw_font_size, maxf(span.rect.size.x - 2.0, 1.0)),
			NativeVariableMarks.italic_font(font), draw_font_size, note_ink)
		return true
	return false


## A type family's colour on a variable row: the theme's token, kept readable on the fill every
## variable row is drawn on.
func _family_ink(event_style: EventSheetEventStyle, family: String) -> Color:
	return NativeVariableMarks.family_color(event_style if event_style != null else _fallback_event_style(),
		family, section_fill(event_style, false))


## The badge tiles a variable row earns, from where the layout put them, in the theme's badge pairs.
func _draw_variable_badges(control: CanvasItem, span: EventSheetSemanticSpan, metadata: Dictionary,
		event_style: EventSheetEventStyle) -> void:
	var badges: PackedStringArray = PackedStringArray(metadata.get("variable_badges", PackedStringArray()))
	var style: EventSheetEventStyle = event_style if event_style != null else _fallback_event_style()
	var tiles_x: float = float(metadata["badge_tiles_x"])
	var centre_y: float = span.rect.get_center().y
	var wears: Dictionary = {}
	if metadata.get("inspector_mark") is Dictionary and not str((metadata["inspector_mark"] as Dictionary).get("picture", "")).is_empty():
		wears = (metadata["inspector_mark"] as Dictionary).duplicate()
		wears["warning_ink"] = metadata.get("inspector_warning", NativeVariableMarks.badge_ink(style, NativeVariableMarks.BADGE_INSPECTOR, true))
	for index: int in range(badges.size()):
		NativeVariableMarks.draw_badge_tile(control, NativeVariableMarks.tile_rect(tiles_x, centre_y, index),
			badges[index], NativeVariableMarks.badge_ink(style, badges[index], true),
			NativeVariableMarks.badge_ink(style, badges[index], false), wears if badges[index] == NativeVariableMarks.BADGE_INSPECTOR else {})


## The muted line beside an open inline editor, starting one gap past the field it belongs to
## and clipped to the row. Nothing at all when no field is open or the field has nothing to say -
## which is every edit but a rename.
func _draw_editing_note(control: CanvasItem, row_data: EventRowData, editing_span_index: int,
		note: String, font: Font, font_size: int, reading: EventSheetReadingStyle) -> void:
	if note.strip_edges().is_empty() or editing_span_index < 0 or editing_span_index >= row_data.spans.size():
		return
	var field: EventSheetSemanticSpan = row_data.spans[editing_span_index]
	if field == null or field.rect.size.x <= 0.0:
		return
	# Past the whole left-flowing sentence and short of the right-anchored run: the note goes in the
	# gap the row already has, so it never lands on top of the value or of the code echo.
	var note_x: float = field.rect.end.x
	var note_right: float = control.size.x - EventSheetPalette.ROW_HORIZONTAL_PADDING
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or span.rect.size.x <= 0.0 or not (span.metadata is Dictionary):
			continue
		if bool((span.metadata as Dictionary).get("align_right", false)):
			note_right = minf(note_right, span.rect.position.x)
		else:
			note_x = maxf(note_x, span.rect.end.x)
	var note_size: int = EventSheetPalette.resolve_font_size(font_size, -1)
	note_x += EventSheetPalette.scaled_f(10.0)
	var available: float = note_right - EventSheetPalette.scaled_f(10.0) - note_x
	if available <= 0.0:
		return
	control.draw_string(font, Vector2(note_x, field.rect.position.y + field.rect.size.y * ROW_VERTICAL_CENTER_RATIO
		+ float(note_size) * FONT_BASELINE_OFFSET_RATIO), note,
		HORIZONTAL_ALIGNMENT_LEFT, available, note_size, reading.muted_text_color)


## Rounded-rect fills share cached StyleBoxFlats (bounded: a handful of colors x radii),
## so per-frame drawing allocates nothing. Radius 0 on every corner falls back to the
## plain rect fill.
static var _rounded_box_cache: Dictionary = {}


func _draw_rounded_rect(control: CanvasItem, rect: Rect2, color: Color, top_left: int, top_right: int, bottom_left: int, bottom_right: int) -> void:
	if top_left == 0 and top_right == 0 and bottom_left == 0 and bottom_right == 0:
		control.draw_rect(rect, color, true)
		return
	var key: String = "%d:%d:%d:%d:%s" % [top_left, top_right, bottom_left, bottom_right, color.to_html()]
	var box: StyleBoxFlat = _rounded_box_cache.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.bg_color = color
		box.corner_radius_top_left = top_left
		box.corner_radius_top_right = top_right
		box.corner_radius_bottom_left = bottom_left
		box.corner_radius_bottom_right = bottom_right
		_rounded_box_cache[key] = box
	box.draw(control.get_canvas_item(), rect)


func _draw_chip_span(control: CanvasItem, span: EventSheetSemanticSpan, metadata: Dictionary, cell_radius: int = 4) -> void:
	# Flat event-sheet/GDevelop-style cell with softly rounded corners (the radius is the
	# theme's cell_corner_radius token; 0 = the classic square cell).
	var bg: Color = metadata.get("chip_bg", _fallback_reading_style().default_chip_plate_color)
	if not _plate_washes.is_empty():
		bg = _wash().under_washes(bg, _plate_washes)
	_draw_rounded_rect(control, span.rect, bg, cell_radius, cell_radius, cell_radius, cell_radius)


static func _wash() -> Object:
	if _wash_helper == null:
		_wash_helper = load("res://addons/eventsheet/editor/state_wash.gd")
	return _wash_helper


## Whether an event shows its add door under one lane: while the pointer is on the event, while it is
## the selected event (a keyboard selection has no pointer, and its add spans still take clicks), and
## under a lane that holds nothing yet, which a newcomer would otherwise read as blank. Every other
## event keeps it hidden, so a sheet at rest repeats nothing. The same places for the hover links
## and for the pills; the toggle changes how the door is drawn, never where.
static func add_door_revealed(hovered: bool, selected: bool, lane_filled: bool) -> bool:
	return hovered or selected or not lane_filled


## The same question for the "+ Add condition" door. The look that nests by lines draws a condition-less
## event's condition cell EMPTY at rest - the cell says nothing and invites nothing - and the door
## appears only under the pointer or on a selected event.
static func add_condition_door_revealed(hovered: bool, selected: bool, lane_filled: bool,
		event_style: EventSheetEventStyle) -> bool:
	if add_menu_link_wanted(event_style):
		return hovered or selected
	return add_door_revealed(hovered, selected, lane_filled)


## True when the look keeps "+ Add action" under every event's actions at rest, not only on hover: the
## look that nests by lines closes every event with its add line (the lane's own foot). The add
## CONDITION line stays a hover door.
static func add_action_line_rests(event_style: EventSheetEventStyle) -> bool:
	return event_style != null and event_style.sub_event_strips


## True when the note written about an event's actions heads its action lane instead of closing it:
## the look that nests by lines, where a note reads above the lines it is about.
static func event_note_on_top(event_style: EventSheetEventStyle) -> bool:
	return event_style != null and event_style.sub_event_strips


## True when the look puts "+ Add..." at the right of an event's add line and of a block's foot: the
## look that nests by lines, which closes every event with its add line and every block with its foot.
static func add_menu_link_wanted(event_style: EventSheetEventStyle) -> bool:
	return event_style != null and event_style.sub_event_strips


## The words a hover link says for an add span's kind: "Add condition" or "Add action", without the
## plus the pill wears - a link is read as a link by its colour.
static func hover_link_label(span_kind: String) -> String:
	if span_kind == "add_menu":
		return EventSheetL10n.translate("+ Add…")
	return EventSheetL10n.translate("Add action" if span_kind == "add_action" else "Add condition")


## One hover link: the words in the theme's link colour on the add span's own line, underlined while
## the pointer is on it. Painted in the span's rect and nowhere else, so the click that opens the
## picker lands exactly where the words are. A theme that leaves the link colour clear gets the
## span's own ink.
func _draw_add_link(control: CanvasItem, span: EventSheetSemanticSpan, span_kind: String, font: Font, font_size: int,
		metadata: Dictionary, event_style: EventSheetEventStyle, hovered: bool) -> void:
	if font == null:
		return
	var fallback: Color = metadata.get("text_color", _get_span_color(span.type, event_style))
	var ink: Color = EventSheetEventStyle.stated_or(event_style.link_color, fallback) if event_style != null else fallback
	var draw_font_size: int = EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))
	var label: String = hover_link_label(span_kind)
	# The look that closes every event with its add line draws the doors as quiet text with their plus,
	# in the faded tone of the lane's own words (the span's colour, a theme token), brightening under
	# the pointer; every other look keeps the link colour.
	if add_menu_link_wanted(event_style):
		label = span.text
		ink = fallback
		if hovered:
			ink = Color(ink.r, ink.g, ink.b, minf(ink.a / 0.55, 1.0))
	var baseline_y: float = span.rect.position.y + (span.rect.size.y * ROW_VERTICAL_CENTER_RATIO) \
		+ (draw_font_size * FONT_BASELINE_OFFSET_RATIO)
	var room: float = maxf(span.rect.size.x - 2.0, 1.0)
	_draw_text(control, Vector2(span.rect.position.x, baseline_y), label, room, font, draw_font_size, ink)
	if hovered:
		var label_width: float = minf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x, room)
		control.draw_line(Vector2(span.rect.position.x, baseline_y + 2.0),
			Vector2(span.rect.position.x + label_width, baseline_y + 2.0), ink, 1.0)


## Button chrome behind the "+ Add event/condition/action" affordances: a faint rounded pill with
## an outline, brightening on hover - so the add gestures read as clickable buttons instead of
## stray muted text (newcomers don't click things that look like notes). Alpha is fixed here; the
## accent's own alpha is ignored (the affordance text is deliberately faded to 55%).
static func _draw_add_affordance_pill(control: CanvasItem, rect: Rect2, accent: Color, hovered: bool) -> void:
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.set_corner_radius_all(8)
	pill.set_border_width_all(1)
	pill.bg_color = Color(accent.r, accent.g, accent.b, 0.16 if hovered else 0.06)
	pill.border_color = Color(accent.r, accent.g, accent.b, 0.55 if hovered else 0.28)
	control.draw_style_box(pill, rect.grow_individual(7.0, 1.0, 7.0, 1.0))

# Calm, theme-neutral GDScript-cell tint: a faint desaturated wash, so a code cell reads as "this is
# code" without the saturated blue that fought the editor theme.
const CODE_CELL_BG := Color(0.62, 0.64, 0.68, 0.09)


## Groups consecutive multi-line block spans (block_lines>1, starting at block_line 0)
## into one visual cell. Returns {"unions": {span_index: Rect2}, "heads":
## {span_index: head_index}} covering every member of every block - so background,
## hover and selection can draw once at the union no matter which member line the
## user clicked (the per-line spans stay the hit-test truth).
static func resolve_block_groups(spans: Array) -> Dictionary:
	var unions: Dictionary = {}
	var heads: Dictionary = {}
	var scan_index: int = 0
	while scan_index < spans.size():
		var head_span: EventSheetSemanticSpan = spans[scan_index]
		var head_meta: Dictionary = head_span.metadata if head_span != null and head_span.metadata is Dictionary else {}
		var block_total: int = int(head_meta.get("block_lines", 0))
		if block_total > 1 and int(head_meta.get("block_line", -1)) == 0:
			var last_member: int = mini(scan_index + block_total, spans.size()) - 1
			var union_rect: Rect2 = head_span.rect
			for member: int in range(scan_index + 1, last_member + 1):
				if spans[member] != null:
					union_rect = union_rect.merge(spans[member].rect)
			for member: int in range(scan_index, last_member + 1):
				unions[member] = union_rect
				heads[member] = scan_index
			scan_index = last_member + 1
			continue
		scan_index += 1
	return {"unions": unions, "heads": heads}


## One merged cell for a multi-line block. In-flow GDScript additionally gets a cool
## tint, so "this cell is code" reads at a glance (user call: it must be
## visually obvious when an action is just GDScript).
func _draw_block_cell(control: CanvasItem, rect: Rect2, metadata: Dictionary) -> void:
	if bool(metadata.get("code_cell", false)):
		control.draw_rect(rect, CODE_CELL_BG, true)
		return
	var bg: Color = metadata.get("chip_bg", _fallback_reading_style().default_chip_plate_color)
	if not _plate_washes.is_empty():
		bg = _wash().under_washes(bg, _plate_washes)
	control.draw_rect(rect, bg, true)


## Flat, clearly-visible hover for a single condition/action cell: a neutral light tint over
## just that cell (distinct from the accent-coloured selection), so it reads as "this cell".
func _draw_cell_hover(control: CanvasItem, rect: Rect2, tint: Color) -> void:
	control.draw_rect(rect, tint, true)


func _draw_chip_selected_span(
	control: CanvasItem,
	span: EventSheetSemanticSpan,
	metadata: Dictionary,
	selection_fill: Color,
	multi_select: bool
) -> void:
	# Flat selected cell: a stronger accent-tinted fill over the whole cell.
	var accent: Color = metadata.get("text_color", TEXT_PRIMARY)
	var strength: float = CHIP_SELECT_FILL_ALPHA_MULTI if multi_select else CHIP_SELECT_FILL_ALPHA
	if not _plate_washes.is_empty():
		strength = minf(strength, CHIP_SELECT_FILL_ALPHA_STATED)
	var fill: Color = Color(accent.r, accent.g, accent.b, strength)
	control.draw_rect(span.rect, fill, true)


func _draw_drag_feedback(
	control: CanvasItem,
	rect: Rect2,
	text: String,
	font: Font,
	font_size: int,
	is_error: bool,
	reading_style: EventSheetReadingStyle = null
) -> void:
	var reading: EventSheetReadingStyle = reading_style if reading_style != null else _fallback_reading_style()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = (
		reading.drag_bubble_refused_background_color
		if is_error
		else reading.drag_bubble_background_color
	)
	style.border_color = (
		reading.drag_refusal_color
		if is_error
		else reading.drag_line_color
	)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(0)
	control.draw_style_box(style, rect)
	var baseline_y: float = rect.position.y + (rect.size.y * ROW_VERTICAL_CENTER_RATIO) + ((font_size - 2) * FONT_BASELINE_OFFSET_RATIO)
	_draw_text(
		control,
		Vector2(rect.position.x + 8.0, baseline_y),
		text,
		rect.size.x - 16.0,
		font,
		max(font_size - 1, 10),
		reading.drag_bubble_text_color
	)


## The same styled segments at full opacity - what a resting code echo looks like once the pointer
## reaches its row. Static and pure, so the hover state is testable without a canvas.
static func opaque_segments(segments: Array) -> Array:
	var lit: Array = []
	for entry: Variant in segments:
		var segment: Dictionary = (entry as Dictionary).duplicate()
		if segment.get("color") is Color:
			var tone: Color = segment["color"]
			segment["color"] = Color(tone.r, tone.g, tone.b, 1.0)
		lit.append(segment)
	return lit


## The flat lilac wash + 2px left rule every variable row wears. Flat is the shipped look: the wash
## draws as one rectangle unless the theme states a different right-edge colour, and only then does
## it become a two-triangle fade across the row.
func _draw_variable_row_wash(control: CanvasItem, row_rect: Rect2, reading: EventSheetReadingStyle) -> void:
	var wash: Color = reading.variable_row_wash_color
	var wash_end: Color = reading.variable_row_wash_end_color
	if wash_end == wash:
		control.draw_rect(row_rect, wash, true)
	else:
		control.draw_polygon(
			PackedVector2Array([
				row_rect.position,
				Vector2(row_rect.end.x, row_rect.position.y),
				row_rect.end,
				Vector2(row_rect.position.x, row_rect.end.y),
			]),
			PackedColorArray([wash, wash_end, wash_end, wash])
		)
	control.draw_rect(
		Rect2(row_rect.position, Vector2(VARIABLE_ROW_RULE_WIDTH, row_rect.size.y)),
		reading.tree_guide_color,
		true
	)


## A variable row as its own card (variable_row_cards): the theme's variable card fill and one-pixel
## edge (the event card's where the theme leaves them clear) with its corner radius, inset top and
## bottom by half the gap so two cards stand apart. One StyleBoxFlat per colour set, so a frame
## allocates nothing.
func _draw_variable_card(control: CanvasItem, row_rect: Rect2, event_style: EventSheetEventStyle) -> void:
	var gap: float = row_rect.size.y * (1.0 - VARIABLE_CARD_FILL) * 0.5
	var card: Rect2 = Rect2(row_rect.position + Vector2(0.0, gap), Vector2(row_rect.size.x, row_rect.size.y - gap * 2.0))
	var fill: Color = EventSheetEventStyle.stated_or(event_style.variable_card_fill_color, event_style.row_background_color)
	var edge: Color = EventSheetEventStyle.stated_or(event_style.variable_card_border_color, event_style.row_border_color)
	var key: String = "%s/%s/%d" % [fill.to_html(), edge.to_html(), event_style.event_corner_radius]
	var box: StyleBoxFlat = _variable_card_boxes.get(key)
	if box == null:
		box = StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = edge
		box.set_border_width_all(1)
		box.set_corner_radius_all(event_style.event_corner_radius)
		box.anti_aliasing = false
		_variable_card_boxes[key] = box
	control.draw_style_box(box, card)


func _draw_badge_span(control: CanvasItem, span: EventSheetSemanticSpan, font: Font, font_size: int, metadata: Dictionary,
		event_style: EventSheetEventStyle = null) -> void:
	var badge_rect: Rect2 = span.rect
	var badge_bg: Color = metadata.get("badge_bg", EventSheetPalette.COLOR_LANE_DIVIDER)
	var badge_fg: Color = metadata.get("badge_fg", TEXT_PRIMARY)
	var badge_style: String = str(metadata.get("badge_style", ""))
	var badge_font_size: int = EventSheetPalette.resolve_font_size(
		font_size,
		int(metadata.get("font_size_delta", 0)),
		-BADGE_FONT_SIZE_DELTA
	)
	if badge_style == "glyph":
		# A MARK, not a chip: the small cue that says ONE fact about the row (this variable is
		# editable in the Inspector). No plate and no word - the hover carries the sentence. Falls
		# through to the plain text draw below if the mark has no art.
		var mark_side: float = min(badge_rect.size.x, badge_rect.size.y) * 0.95
		if bool(metadata.get("badge_plate", false)):
			# A mark on a small tile (the shared-sheet mark on a class head): the tile is the
			# badge's background, the mark a little smaller than the tile so it sits inside it.
			var plate_side: float = min(badge_rect.size.x, badge_rect.size.y)
			_draw_rounded_rect(control, Rect2(badge_rect.get_center() - Vector2(plate_side, plate_side) * 0.5,
				Vector2(plate_side, plate_side)), badge_bg, 4, 4, 4, 4)
			mark_side = plate_side * 0.68
		# A row may hand the slot a real texture instead (a group head's folder, which is the
		# editor's own Folder icon): drawn untinted, the way the icon was designed.
		var supplied_mark: Variant = metadata.get("badge_icon")
		if supplied_mark is Texture2D:
			control.draw_texture_rect(
				supplied_mark as Texture2D,
				Rect2(badge_rect.get_center() - Vector2(mark_side, mark_side) * 0.5, Vector2(mark_side, mark_side)),
				false
			)
			return
		# A variable that wears a look draws that look's picture in the row's ink, in place of the gear.
		var picture: String = str(metadata.get("inspector_picture", ""))
		if not picture.is_empty():
			var own: Dictionary = metadata.get("inspector_mark", {}) if metadata.get("inspector_mark") is Dictionary else {}
			(load(NativeVariableMarks.MINIS_PATH) as GDScript).draw_mark(control,
				Rect2(badge_rect.get_center() - Vector2(mark_side, mark_side) * 0.5, Vector2(mark_side, mark_side)),
				picture, badge_fg, metadata.get("inspector_warning", badge_fg), own.get("colour"),
				badge_bg if bool(metadata.get("badge_plate", false)) else (event_style if event_style != null else _fallback_event_style()).row_background_color)
			return
		var mark: Texture2D = _badge_icon(span.text, int(round(mark_side)))
		if mark != null:
			control.draw_texture_rect(
				mark,
				Rect2(badge_rect.get_center() - Vector2(mark_side, mark_side) * 0.5, Vector2(mark_side, mark_side)),
				false,
				badge_fg
			)
			return
	elif badge_style == "outline":
		# The kind cue a variable row leads with: an outlined box around one glyph, so the badge
		# column reads as a column without the weight of a filled chip on every declaration. A
		# region's `#` asks for the same box DASHED - the script editor's fold mark, and the same
		# stroke its body wears - so the two cues read as one idea.
		if bool(metadata.get("badge_dashed", false)):
			_draw_dashed_outline(control, badge_rect, badge_fg)
		else:
			var outline := StyleBoxFlat.new()
			outline.bg_color = Color(badge_bg.r, badge_bg.g, badge_bg.b, badge_bg.a * 0.35)
			outline.border_color = badge_fg
			outline.set_border_width_all(1)
			outline.set_corner_radius_all(int(metadata.get("corner_radius", 4)))
			outline.set_content_margin_all(0)
			control.draw_style_box(outline, badge_rect)
	elif badge_style in ["trigger", "negated"] and not (metadata.get("badge_icon") is Texture2D):
		# The line's kind mark, and nothing else in its slot: a green arrow on a trigger, a red cross on
		# an inverted condition, an empty slot on every other line (a per-frame event among them). No
		# plate and no word - what the mark means is the canvas tooltip's.
		var mark: String = NativeRowMarks.kind_mark_for(metadata, span.text)
		if mark == NativeRowMarks.KIND_MARK_TRIGGER and not show_trigger_icons:
			return
		if mark.is_empty():
			return
		# A look that nests by lines draws the cross at the head of the words instead (see _draw_spans).
		if mark == NativeRowMarks.KIND_MARK_INVERTED and event_style != null and event_style.sub_event_strips:
			return
		var mark_color: Color = badge_fg
		if event_style != null:
			mark_color = event_style.trigger_mark_color if mark == NativeRowMarks.KIND_MARK_TRIGGER else event_style.invert_marker_color
		NativeRowMarks.draw_kind_mark(control, NativeRowMarks.kind_mark_rect(badge_rect), mark, mark_color)
		return
	elif badge_style in ["trigger", "negated"]:
		var radius: float = min(badge_rect.size.x, badge_rect.size.y) * 0.45
		control.draw_circle(badge_rect.get_center(), radius, badge_bg, true, -1.0, true)
		# Badge marks are SVG art rasterized at the EXACT pixel size this badge draws at (cached
		# per size), so every zoom and HiDPI scale gets a designed, pixel-crisp icon - no texture
		# files, no import-time resolution to outgrow. The primitive draws below remain as the
		# fallback if the rasterizer ever refuses a string.
		if badge_style == "trigger":
			var icon_side: float = radius * 1.9
			# A row can supply a real texture for the badge slot (the Class setup strip passes
			# the editor's own icon for the base class); the SVG marks below are the default.
			var supplied_icon: Variant = metadata.get("badge_icon")
			if supplied_icon is Texture2D:
				var supplied_rect := Rect2(badge_rect.get_center() - Vector2(icon_side, icon_side) * 0.5, Vector2(icon_side, icon_side))
				control.draw_texture_rect(supplied_icon, supplied_rect, false)
				return
			var icon: Texture2D = _badge_icon(span.text, int(round(icon_side)))
			if icon != null:
				var icon_rect := Rect2(badge_rect.get_center() - Vector2(icon_side, icon_side) * 0.5, Vector2(icon_side, icon_side))
				control.draw_texture_rect(icon, icon_rect, false, badge_fg)
				return
			if _draw_tempo_glyph(control, badge_rect.get_center(), radius, span.text, badge_fg):
				return
	else:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = badge_bg
		style.set_corner_radius_all(int(metadata.get("corner_radius", 4)))
		style.set_content_margin_all(0)
		control.draw_style_box(style, badge_rect)
	var text: String = span.text
	var text_size: Vector2 = font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		badge_font_size
	)
	var text_baseline_x: float = badge_rect.position.x + max((badge_rect.size.x - text_size.x) * 0.5, BADGE_MIN_HORIZONTAL_PADDING)
	var effective_text_height: float = max(font.get_height(badge_font_size), text_size.y)
	var baseline_y: float = badge_rect.position.y + ((badge_rect.size.y - effective_text_height) * 0.5) + font.get_ascent(badge_font_size)
	_draw_text(
		control,
		Vector2(text_baseline_x, baseline_y),
		text,
		-1.0,
		font,
		badge_font_size,
		badge_fg
	)


## The badge marks as SVG, keyed by the glyph char the tempo classifier picked (⟳ every tick,
## ▶ once, ⌨ input, ➜ signal, ◆ state). White art on a 24-unit canvas; the draw call tints it
## with the badge's foreground color, so one SVG serves every theme.
const BADGE_MARK_SVGS: Dictionary = {
	"⟳": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M18.9 12a6.9 6.9 0 1 1-2.02-4.88\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.7\" stroke-linecap=\"round\"/><path d=\"M17.8 2.6 L18.6 8.6 L12.6 7.8 Z\" fill=\"#fff\"/></svg>",
	"▶": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M8.2 5.2 L19 12 L8.2 18.8 Z\" fill=\"#fff\"/></svg>",
	"➜": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M4 12h10.4\" stroke=\"#fff\" stroke-width=\"2.8\" stroke-linecap=\"round\"/><path d=\"M12.6 6.4 L20.2 12 L12.6 17.6 Z\" fill=\"#fff\"/></svg>",
	"⌨": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><rect x=\"4\" y=\"7\" width=\"16\" height=\"10\" rx=\"2.6\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.2\"/><circle cx=\"12\" cy=\"12\" r=\"1.7\" fill=\"#fff\"/></svg>",
	"◆": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M12 4.2 L19.8 12 L12 19.8 L4.2 12 Z\" fill=\"#fff\"/></svg>",
	"ƒ": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M15.8 4.4c-2.1-.3-3.5.7-3.9 2.9l-.5 2.7H8.6v2.2h2.4l-1.1 6c-.2 1.2-.8 1.6-2.1 1.4v2c2.6.4 4.2-.7 4.6-3.2l1.1-6.2h2.9V10h-2.5l.4-2.3c.2-1 .7-1.3 1.9-1.1z\" fill=\"#fff\"/></svg>",
	"≡": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M5 7.5h14M5 12h14M5 16.5h10\" stroke=\"#fff\" stroke-width=\"2.4\" stroke-linecap=\"round\"/></svg>",
	"▣": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><rect x=\"4.5\" y=\"4.5\" width=\"15\" height=\"15\" rx=\"3\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.2\"/><rect x=\"9.4\" y=\"9.4\" width=\"5.2\" height=\"5.2\" rx=\"1\" fill=\"#fff\"/></svg>",
	# The sliders mark: a variable a designer can edit in the Inspector wears this instead of a word.
	"⚙": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M3.6 8.4h16.8M3.6 15.6h16.8\" stroke=\"#fff\" stroke-width=\"2.1\" stroke-linecap=\"round\"/><circle cx=\"8.8\" cy=\"8.4\" r=\"2.9\" fill=\"#fff\"/><circle cx=\"15.6\" cy=\"15.6\" r=\"2.9\" fill=\"#fff\"/></svg>",
	# The mark a line that is either on or not wears (`@tool`, a group): a ring filled in when it is
	# on, a broken empty ring when it is off. A mark rather than a switch drawn in the row - a click
	# still flips it, and its hover says so.
	"◍": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"12\" cy=\"12\" r=\"7.6\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2\"/><circle cx=\"12\" cy=\"12\" r=\"5\" fill=\"#fff\"/></svg>",
	"◌": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"12\" cy=\"12\" r=\"7.6\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2\" stroke-dasharray=\"3 2.6\"/></svg>",
	# A group events can switch while the game runs (Set group active): the same on / off ring with a
	# dot at its shoulder, so the mark still says how the group starts.
	"◉": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"11\" cy=\"13\" r=\"7\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2\"/><circle cx=\"11\" cy=\"13\" r=\"4.5\" fill=\"#fff\"/><circle cx=\"19.6\" cy=\"4.4\" r=\"2.6\" fill=\"#fff\"/></svg>",
	"⊙": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"11\" cy=\"13\" r=\"7\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2\" stroke-dasharray=\"3 2.6\"/><circle cx=\"19.6\" cy=\"4.4\" r=\"2.6\" fill=\"#fff\"/></svg>",
	# The plain switchable ring, kept for anything that still draws it.
	"◎": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"12\" cy=\"12\" r=\"7.6\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2\"/><circle cx=\"12\" cy=\"12\" r=\"2.6\" fill=\"#fff\"/></svg>",
	# The sync mark: a box with two short bars in it, saying this value is kept in step across
	# the network. The STROKE says how - solid for always, dotted for on change, dashed for at spawn,
	# the three modes the Replication panel offers - so the three tell apart at 15px without a word.
	"⚌": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><rect x=\"2.6\" y=\"2.6\" width=\"18.8\" height=\"18.8\" rx=\"4.4\" fill=\"none\" stroke=\"#fff\" stroke-width=\"1.9\"/><path d=\"M7 9.6h10M7 14.4h10\" stroke=\"#fff\" stroke-width=\"2.4\" stroke-linecap=\"round\"/></svg>",
	"⚍": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><rect x=\"2.6\" y=\"2.6\" width=\"18.8\" height=\"18.8\" rx=\"4.4\" fill=\"none\" stroke=\"#fff\" stroke-width=\"1.9\" stroke-dasharray=\"1.8 2.6\"/><path d=\"M7 9.6h10M7 14.4h10\" stroke=\"#fff\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-dasharray=\"0.6 3.1\"/></svg>",
	"⚏": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><rect x=\"2.6\" y=\"2.6\" width=\"18.8\" height=\"18.8\" rx=\"4.4\" fill=\"none\" stroke=\"#fff\" stroke-width=\"1.9\" stroke-dasharray=\"4 3\"/><path d=\"M7 9.6h10M7 14.4h10\" stroke=\"#fff\" stroke-width=\"2.4\" stroke-linecap=\"butt\" stroke-dasharray=\"3.4 2.6\"/></svg>",
	# The shared-sheet mark a class head wears when other sheets can include this one: three nodes
	# joined from one, the share idiom.
	"⇆": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><circle cx=\"6\" cy=\"12\" r=\"3\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.1\"/><circle cx=\"18\" cy=\"6\" r=\"3\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.1\"/><circle cx=\"18\" cy=\"18\" r=\"3\" fill=\"none\" stroke=\"#fff\" stroke-width=\"2.1\"/><path d=\"M8.7 10.5l6.6-3.3M8.7 13.5l6.6 3.3\" stroke=\"#fff\" stroke-width=\"2.1\"/></svg>",
	# The folder a group head leads with when the editor's own Folder texture is unavailable
	# (headless, or object icons turned off): a tab and a body, the file-manager idiom.
	"▤": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"M3.2 6.6a1.6 1.6 0 0 1 1.6-1.6h4.1l1.9 2.2h7.4a1.6 1.6 0 0 1 1.6 1.6v9.2a1.6 1.6 0 0 1-1.6 1.6H4.8a1.6 1.6 0 0 1-1.6-1.6z\" fill=\"#fff\"/></svg>",
}

## How strongly an off group's head is drawn, against a group that is on.
const DISABLED_GROUP_ALPHA := 0.6

## SVG textures rasterized per (glyph, pixel size) - a handful of tiny images per session.
static var _badge_icon_cache: Dictionary = {}


## The badge mark for `glyph` rasterized at exactly `side_px`, or null when the glyph has no SVG
## (or the rasterizer refuses it - the caller falls back to the primitive draws).
static func _badge_icon(glyph: String, side_px: int) -> Texture2D:
	if side_px < 2 or not BADGE_MARK_SVGS.has(glyph):
		return null
	var cache_key: String = "%s|%d" % [glyph, side_px]
	if _badge_icon_cache.has(cache_key):
		return _badge_icon_cache[cache_key]
	var image: Image = Image.new()
	if image.load_svg_from_string(str(BADGE_MARK_SVGS[glyph]), float(side_px) / 24.0) != OK:
		_badge_icon_cache[cache_key] = null
		return null
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_badge_icon_cache[cache_key] = texture
	return texture


## Vector art for the tempo badge glyphs, keyed by the glyph char the tempo classifier picked
## (⟳ every tick, ▶ once, ⌨ input, ➜ signal). Antialiased primitives scaled to the badge
## radius, so every size and font renders the same crisp mark. Returns false for unknown
## glyphs - the caller then draws the text as before.
func _draw_tempo_glyph(control: CanvasItem, center: Vector2, radius: float, glyph: String, color: Color) -> bool:
	match glyph:
		"⟳":
			# Refresh loop: a 300-degree arc with a tangential arrowhead closing the circle.
			var arc_radius: float = radius * 0.58
			var line_width: float = maxf(radius * 0.22, 1.2)
			var start_angle: float = -PI * 0.30
			var end_angle: float = start_angle + PI * 1.66
			control.draw_arc(center, arc_radius, start_angle, end_angle, 20, color, line_width, true)
			var tip_angle: float = end_angle
			var tip_base: Vector2 = center + Vector2(cos(tip_angle), sin(tip_angle)) * arc_radius
			var tangent: Vector2 = Vector2(-sin(tip_angle), cos(tip_angle))
			var outward: Vector2 = Vector2(cos(tip_angle), sin(tip_angle))
			var head_length: float = radius * 0.52
			var head_width: float = radius * 0.34
			control.draw_colored_polygon(PackedVector2Array([
				tip_base + tangent * head_length,
				tip_base + outward * head_width,
				tip_base - outward * head_width,
			]), color)
			return true
		"▶":
			# Play triangle, optically centred (nudged right so the mass sits in the middle).
			var half_height: float = radius * 0.52
			var left_x: float = center.x - radius * 0.34
			control.draw_colored_polygon(PackedVector2Array([
				Vector2(left_x, center.y - half_height),
				Vector2(center.x + radius * 0.56, center.y),
				Vector2(left_x, center.y + half_height),
			]), color)
			return true
		"➜":
			# Straight arrow: shaft + head, the "a signal fired" mark.
			var shaft_left: Vector2 = center + Vector2(-radius * 0.52, 0.0)
			var head_base_x: float = center.x + radius * 0.10
			var line_width: float = maxf(radius * 0.24, 1.2)
			control.draw_line(shaft_left, Vector2(head_base_x + 1.0, center.y), color, line_width, true)
			control.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x + radius * 0.62, center.y),
				Vector2(head_base_x, center.y - radius * 0.38),
				Vector2(head_base_x, center.y + radius * 0.38),
			]), color)
			return true
		"⌨":
			# Input key: a rounded keycap outline with a centred dot.
			var cap_width: float = radius * 1.15
			var cap_height: float = radius * 0.92
			var cap_rect := Rect2(center.x - cap_width * 0.5, center.y - cap_height * 0.5, cap_width, cap_height)
			control.draw_rect(cap_rect, color, false, maxf(radius * 0.18, 1.0), true)
			control.draw_circle(center, radius * 0.14, color)
			return true
		"◆":
			# State diamond: a rotated square, the "you are in this state" mark.
			var reach: float = radius * 0.62
			control.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0.0, -reach),
				center + Vector2(reach, 0.0),
				center + Vector2(0.0, reach),
				center + Vector2(-reach, 0.0),
			]), color)
			return true
	return false


func _draw_debug_overlay(control: CanvasItem, row_rect: Rect2, font: Font, font_size: int, debug_text: String, reading: EventSheetReadingStyle, row_ground: Color) -> void:
	# The live value wears the firing stripe's colour, moved until it reads on the row.
	var live: Color = Color(reading.firing_stripe_color, 1.0)
	var live_ink: Color = load(RUN_MARKS_PATH).live_ink(reading, row_ground) if row_ground.a > 0.0 else live
	var badge_width: float = font.get_string_size(debug_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size - 1).x + 10.0
	var badge_rect := Rect2(row_rect.end.x - badge_width - 8.0, row_rect.position.y + 5.0, badge_width, row_rect.size.y - 10.0)
	control.draw_rect(badge_rect, Color(live, 0.14), true)
	var baseline_y: float = badge_rect.position.y + (badge_rect.size.y * ROW_VERTICAL_CENTER_RATIO) + ((font_size - 1) * FONT_BASELINE_OFFSET_RATIO)
	_draw_text(control, Vector2(badge_rect.position.x + 5.0, baseline_y), debug_text, -1.0, font, font_size - 1, live_ink)


## The surface a full-width row that is not an event (a variable, a head line, an Include bar's
## corners) is filled with: the theme's own row colours, so a light theme is light there too. The
## plugin's dark pair stands in only when no theme is there to ask.
static func section_fill(event_style: EventSheetEventStyle, alternating: bool) -> Color:
	if event_style == null:
		return BG_1 if alternating else BG_0
	return event_style.row_background_alt_color if alternating else event_style.row_background_color


## The ink a span is drawn in when its row says nothing of its own: the theme's reading inks, its
## object colour and its number colour, so the words of a light theme are dark. The plugin's own inks
## stand in only when no theme is there to ask.
func _get_span_color(span_type: int, event_style: EventSheetEventStyle = null,
		reading: EventSheetReadingStyle = null) -> Color:
	if event_style != null and reading != null:
		match span_type:
			EventSheetSemanticSpan.SpanType.OBJECT:
				return event_style.object_label_color
			EventSheetSemanticSpan.SpanType.ACTION:
				return event_style.ace_action_accent_color
			EventSheetSemanticSpan.SpanType.VALUE:
				return EventSheetEventStyle.stated_or(event_style.word_number_color, event_style.value_highlight_color)
			EventSheetSemanticSpan.SpanType.OPERATOR:
				return reading.secondary_text_color
			EventSheetSemanticSpan.SpanType.KEYWORD:
				return reading.muted_text_color
			EventSheetSemanticSpan.SpanType.COMMENT:
				return event_style.comment_text_color
			_:
				return reading.primary_text_color
	match span_type:
		EventSheetSemanticSpan.SpanType.OBJECT:
			return COLOR_OBJECT
		EventSheetSemanticSpan.SpanType.CONDITION:
			return TEXT_PRIMARY
		EventSheetSemanticSpan.SpanType.ACTION:
			return COLOR_ACTION
		EventSheetSemanticSpan.SpanType.VALUE:
			return COLOR_VALUE
		EventSheetSemanticSpan.SpanType.OPERATOR:
			return TEXT_SECONDARY
		EventSheetSemanticSpan.SpanType.KEYWORD:
			return TEXT_MUTED
		EventSheetSemanticSpan.SpanType.EXPRESSION:
			return TEXT_PRIMARY
		EventSheetSemanticSpan.SpanType.COMMENT:
			return event_style.comment_text_color if event_style != null else EventSheetPalette.COLOR_COMMENT
		_:
			return TEXT_PRIMARY
