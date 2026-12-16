@tool
class_name EventSheetViewportLayoutBuilder
extends RefCounted
# The per-row LAYOUT pass of the event sheet's virtualized viewport, extracted from
# event_sheet_viewport.gd to keep that file maintainable. One concern lives here: turning a
# flat-row index into the geometry dictionary the renderer paints and the hit-tester reads -
# span rects per lane (badge column / condition track / action track / non-event flow, with
# comment word-wrap stacking), the row chrome rects (gutter, fold arrow, icon, lanes,
# divider), and the drag-preview rects (row insert line / group outline / ACE drop line /
# feedback bubble).
#
# The body was moved VERBATIM - only member access was rewritten through the `_viewport.`
# back-reference, so caching semantics are untouched: the layout cache and its key (row uid +
# index + width + drag signature + style signature) stay on the viewport, selection/hover are
# refreshed on every read because they are NOT part of the key, and span rects are written
# onto the shared EventSheetSemanticSpan objects exactly as before. The viewport keeps a one-line
# _get_or_build_row_layout delegate, so every call site (draw, hit-test, box selection,
# param scope) needed no edits.

## The narrowest canvas a code echo still fits on. Below it the echo is dropped entirely
## (an empty rect draws nothing and hit-tests to nothing), because a sentence squeezed against a
## half-drawn declaration reads worse than a sentence alone. The line is still one hover away.
const CODE_ECHO_MIN_ROW_WIDTH := 440.0

## The least room a word on the sheet's head bar may be given before the counts at its right edge. Narrower than a
## few letters it would only be a sliver of the word, so the word is left out instead.
const HEAD_WORD_MIN_ROOM := 56.0

## How many words open the head bar and are only ever shortened, never left out: the icon, the name, the kind of
## script and what it extends. Every word after them (notes, chips, buttons) is whole or not drawn.
const HEAD_LEADING_WORDS := 4

## The share of a flow row the SENTENCE keeps whatever the right-anchored run measures. A long `##`
## description echoes an equally long line, and without a floor that echo would claim the whole row
## and leave the words it stands for nowhere to draw - so the echo is the half that gets clipped.
const FLOW_RIGHT_ANCHOR_MIN_SHARE := 0.5
## Where a group bar's fold triangle and the foot that closes its block begin inside their slot, and
## the room the fold hit-test claims at the bar's head.
const GROUP_TEXT_INSET := 10.0
const GROUP_FOLD_SLOT := 18.0

const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")

var _viewport: Control = null


func init(viewport: Control) -> void:
	_viewport = viewport


## The height of the gap between row `index - 1` and this row (0 when none is opened).
func _gap_above(index: int, row_top: float) -> float:
	if index <= 0:
		return 0.0
	var above_end: float = _viewport._row_metrics_helper.row_top(index - 1) + _viewport._row_metrics_helper.row_height(index - 1)
	return maxf(row_top - above_end, 0.0)


## The bands the condition lines of an event occupy in its condition cell: one Vector2(y, height)
## per logical line that holds a condition, trigger, parameter or other cell of the lane (an add
## line is an invitation, not a line of the cell). Sorted top to bottom. Pure geometry from the
## same extents the spans are placed with, so a strip can never drift from the words it holds.
func _condition_line_bands(row_data: EventRowData, row_top: float, line_height: float,
		line_tops: Dictionary, line_counts: Dictionary) -> Array:
	var bands: Array = []
	if row_data.row_type != EventRowData.RowType.EVENT:
		return bands
	var lines: Dictionary = {}
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if str(metadata.get("kind", "")) in ["add_condition", "add_action", "add_event", "verb_param_add"]:
			continue
		if _viewport._row_builder._resolve_span_lane(span) == "action":
			continue
		lines[int(metadata.get("line_index", 0))] = true
	var ordered: Array = lines.keys()
	ordered.sort()
	for line: int in ordered:
		bands.append(Vector2(row_top + float(line_tops.get(line, line)) * line_height,
			float(maxi(int(line_counts.get(line, 1)), 1)) * line_height))
	return bands


## Which of the bands _condition_line_bands answers are a function's parameter lines, by their index in
## that list: the painter draws those in the parameter tone, with no rule under them.
func _condition_param_bands(row_data: EventRowData) -> Array:
	var indices: Array = []
	if row_data.row_type != EventRowData.RowType.EVENT:
		return indices
	var lines: Dictionary = {}
	var params: Dictionary = {}
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		var kind: String = str(metadata.get("kind", ""))
		if kind in ["add_condition", "add_action", "add_event", "verb_param_add"]:
			continue
		if _viewport._row_builder._resolve_span_lane(span) == "action":
			continue
		var line: int = int(metadata.get("line_index", 0))
		lines[line] = true
		if kind == "verb_param":
			params[line] = params.get(line, true)
		else:
			params[line] = false
	var ordered: Array = lines.keys()
	ordered.sort()
	for position: int in range(ordered.size()):
		if bool(params.get(ordered[position], false)):
			indices.append(position)
	return indices


## The drag part of a row's layout cache key. Only the row the drop would land on (the row-drag
## target) and the row an ACE drop would land in read the drag state when they lay out, so only
## those carry the full signature; every other row carries just whether a drag is live (the gap
## drawn between rows changes with that, and with nothing else).
func drag_signature_for_row(index: int) -> String:
	var viewport: Variant = _viewport
	var active: String = str(viewport._drag_motion.active)
	if index != viewport._drag_target_index and index != viewport._drag_ace_target_row_index:
		return active
	return "%s:%d:%s:%d:%s:%d:%s:%d:%s:%s:%s" % [
		active, viewport._drag_target_index, viewport._drag_target_mode,
		viewport._drag_ace_target_row_index, viewport._drag_ace_target_lane, viewport._drag_ace_target_ace_index, viewport._drag_ace_insert_mode,
		viewport._drag_row_index, str(viewport._drag_ace_drop_valid), viewport._drag_feedback_text, str(viewport._drag_feedback_is_error)
	]


func get_or_build_row_layout(index: int, width: float, font: Font, font_size: int) -> Dictionary:
	var row_data: EventRowData = _viewport._row_at(index)
	if row_data == null:
		return {}
	# Build this row's spans on demand. This is the single choke point for both
	# drawing (_draw) and hit-testing (_hit_test), so any laid-out/interacted row
	# always has its spans before they are read downstream.
	_viewport._row_builder._ensure_event_spans(row_data)
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var line_height: float = _viewport._get_event_line_height(font_size)
	# Cache key components: row uid, visible row index, canvas width, the drag signature, and the
	# current layout style signature.
	# Drag state is part of the key so the drop preview (row reorder + ACE drop line) updates
	# as the drag target moves - but ONLY for the row(s) that read it. Every other row's layout is
	# the same wherever the drag is, so its key carries just whether a drag is live; keying all of
	# them by the target would relayout every visible row on each target change.
	var drag_signature: String = drag_signature_for_row(index)
	# The sheet's head bar lays its counts out to the width the reader can see, which a narrow dock keeps
	# smaller than the canvas, so that width is part of ITS key (and only its key).
	var is_head_bar: bool = row_data.row_uid.begins_with(_viewport._row_builder.SHEET_HEAD_BAR_UID_PREFIX)
	var visible_width: float = minf(_viewport.get_visible_content_width(), width) if is_head_bar else width
	var key: String = "%s:%d:%d:%s:%s" % [row_data.row_uid, index, int(width), drag_signature, _viewport._layout_style_signature]
	if is_head_bar and visible_width < width:
		key += ":v%d" % int(visible_width)
	if _viewport._layout_cache.has(key):
		var cached_layout: Dictionary = _viewport._layout_cache.get_layout(key)
		# Selection/hover are NOT part of the cache key (geometry is unchanged by them), so they
		# must be refreshed on every read - otherwise a click/hover reads stale state and the
		# whole event highlights instead of the clicked cell, and hover never appears.
		cached_layout["selected_span_indices"] = _viewport._selected_span_indices.get(row_data.row_uid, []).duplicate()
		cached_layout["hovered_span_index"] = _viewport._hovered_span_index if index == _viewport._hovered_row_index else -1
		# The other USES of the hovered variable light up too, and they live on OTHER rows, so
		# the hover state a row carries is no longer only its own.
		cached_layout["match_span_indices"] = _viewport._hover_match_spans.get(index, PackedInt32Array())
		# The inline edit state (buffer/caret/text selection) changes per keystroke without
		# touching geometry - same rule: refresh on read, never trust the snapshot.
		cached_layout["editing_span_index"] = _viewport._editing_span_index if index == _viewport._editing_row_index else -1
		cached_layout["editing_buffer"] = _viewport._editing_buffer if index == _viewport._editing_row_index else ""
		cached_layout["editing_caret"] = _viewport._editing_caret if index == _viewport._editing_row_index else -1
		cached_layout["editing_select_anchor"] = _viewport._editing_select_anchor if index == _viewport._editing_row_index else -1
		cached_layout["editing_note"] = _viewport._editing_note if index == _viewport._editing_row_index else ""
		return cached_layout
	var row_top: float = _viewport._row_metrics_helper.row_top(index)
	var row_height: float = _viewport._row_metrics_helper.row_height(index)
	var row_rect := Rect2(0.0, row_top, width, row_height)
	# A height-scaled header row centers its content in the taller rect (the extra space
	# splits above and below), so the bar presence never reads as misaligned text.
	var scale_pad: float = row_height * (1.0 - 1.0 / row_data.height_scale) * 0.5 if row_data.height_scale > 1.0 else 0.0
	# A bar of one exact height centres its line in it, which may mean starting a hair above the
	# row's top when the look's line is taller than the bar.
	if row_data.fixed_height > 0.0:
		scale_pad = (row_height - line_height) * 0.5
	var strips_look: bool = event_style.sub_event_strips
	var gutter_rect := Rect2(0.0, row_top, EventSheetPalette.GUTTER_WIDTH, row_height)
	# A look that nests by lines gives an event's number a column of its own, straight on the canvas.
	if strips_look and row_data.row_type == EventRowData.RowType.EVENT:
		gutter_rect.size.x = EventSheetRowRenderer.NATIVE_NUMBER_COLUMN
	var x: float = EventSheetPalette.ROW_HORIZONTAL_PADDING + EventSheetPalette.GUTTER_WIDTH + float(row_data.indent * _viewport.indent_width())
	# Group headers can be taller than a text line (group_row_height): centre the fold arrow and,
	# below, the title spans in the bar instead of pinning them to its top edge. Centre the WHOLE text
	# block, not one line - a group with a description is two lines, and centring as though it were one
	# pushed the second line half out of the bar, where the next row painted over it.
	var group_v_offset: float = (
		max((row_height - float(maxi(row_data.line_count, 1)) * line_height) * 0.5, 0.0)
		if row_data.row_type == EventRowData.RowType.GROUP
		else 0.0
	)
	var fold_rect: Rect2 = Rect2(x - 14.0, row_top + group_v_offset + 6.0, 12.0, 16.0) if not row_data.children.is_empty() else Rect2()
	# The fold arrow sits beside its block's FIRST line in every look, strips included: in the margin
	# left of the block, level with its first row. Where nesting is drawn as lines it fills the slot of
	# its own level (the one just left of the block), on the first line, so the level's line runs down
	# from under it.
	if not fold_rect.size.is_zero_approx() and row_data.row_type == EventRowData.RowType.EVENT \
			and event_style.sub_event_strips:
		var slot_step: float = float(_viewport.indent_width())
		fold_rect = Rect2(EventSheetRowRenderer.nested_block_left_for(row_data.indent, _viewport.indent_width()) - slot_step,
			row_top, slot_step, minf(line_height, row_height))
	# No row-type glyph: the old colored square here said nothing the row itself doesn't
	# (tempo badges, chips and labels carry the type). The 18px advance stays so every
	# row's geometry - and every cached span position - is untouched.
	x += 18.0
	if strips_look and row_data.row_type == EventRowData.RowType.EVENT:
		x = _viewport.event_lane_origin_x(row_data.indent)
	elif strips_look and (row_data.row_type == EventRowData.RowType.GROUP or _is_block_foot_row(row_data)):
		# A group bar and the foot that closes its block start inside their own slot, 10 px in, as
		# the board sets them; a group's fold triangle is its first span.
		x = EventSheetRowRenderer.nested_block_left_for(row_data.indent, _viewport.indent_width()) + GROUP_TEXT_INSET
		if row_data.row_type == EventRowData.RowType.GROUP and not row_data.children.is_empty():
			fold_rect = Rect2(x, row_top, GROUP_FOLD_SLOT, row_height)
	elif strips_look and EventSheetRowRenderer.is_local_variable_row(row_data):
		# A local stands on the sheet at its block's own left edge, its mark 10 px in as the board sets it.
		x = EventSheetRowRenderer.nested_block_left_for(row_data.indent, _viewport.indent_width()) + GROUP_TEXT_INSET
	var condition_lane_rect := Rect2()
	var action_lane_rect := Rect2()
	var lane_divider_rect := Rect2()
	var lane_divider_x: float = -1.0
	var row_right_limit: float = visible_width - EventSheetPalette.ROW_HORIZONTAL_PADDING
	if row_data.row_type == EventRowData.RowType.EVENT:
		lane_divider_x = _viewport.row_lane_divider_x(width, row_data.indent)
		condition_lane_rect = Rect2(x, row_top, max(lane_divider_x - x, 1.0), row_height)
		lane_divider_rect = Rect2(lane_divider_x, row_top, float(event_style.lane_divider_width), row_height)
		action_lane_rect = Rect2(lane_divider_x + float(event_style.lane_divider_width), row_top, max(width - lane_divider_x - float(event_style.lane_divider_width), 1.0), row_height)
	var condition_x: float = _viewport._get_condition_track_start(row_data, x, condition_lane_rect)
	var condition_badge_column_width: float = max(float(event_style.condition_badge_column_width), 0.0)
	var condition_badge_column_gap: float = EventSheetPalette.SPAN_GAP if condition_badge_column_width > 0.0 else 0.0
	var condition_text_start_x: float = condition_x + condition_badge_column_width + condition_badge_column_gap
	var condition_line_x: Dictionary = {}
	# Tracks the next available X in the badge area for each condition line.
	var condition_badge_next_x: Dictionary = {}
	var action_x: float = (
		lane_divider_x + float(event_style.lane_divider_width) + float(event_style.action_lane_padding)
		if lane_divider_x > 0.0
		else x
	)
	var action_line_x: Dictionary = {}
	var action_line_reservations: Dictionary = _viewport._build_action_line_reservations(row_data, action_lane_rect, font, font_size)
	# Wrapping (the event-sheet rule - cells grow, text never clips): the SAME extents walk
	# the height metrics used, so drawn positions always fit the reserved height.
	var event_extents: Dictionary = _viewport._row_metrics_helper.event_line_extents(row_data, width, font, font_size) if row_data.row_type == EventRowData.RowType.EVENT else {}
	var cond_line_tops: Dictionary = event_extents.get("cond_top", {})
	var act_line_tops: Dictionary = event_extents.get("act_top", {})
	var cond_line_counts: Dictionary = event_extents.get("cond_count", {})
	var act_line_counts: Dictionary = event_extents.get("act_count", {})
	# Full-width chip flow, decided by the extents walk (which also counted the row's height for it):
	# per span index, the x it starts at and how many visual lines down its logical line it sits.
	# Running X per line for non-event rows (group / variable / comment / GDScript block),
	# which lay out left-to-right; multi-line rows stack by span line_index.
	var non_event_origin_x: float = x
	# Comments read as an event-sheet full-width banner: text starts at the row's left edge (no
	# badge-column indent) and the cell fills the row (see the width branch below).
	var non_event_line_x: Dictionary = {}
	# Comment wrapping: each logical line wraps to the row width, so a span can be several
	# visual lines tall. Precompute, per span, the visual-line offset it starts at and how
	# many visual lines it spans, so spans stack without overlapping (height matches the
	# reserved row height from _measure_comment_height).
	var is_comment_row: bool = row_data.row_type == EventRowData.RowType.COMMENT
	# Right-anchored spans on a FLOW row - the code echo, and a group head's counts and switch - hug
	# the row's right padding as ONE run, laid out left to right from a shared anchor. Without the
	# anchor each of them independently took "the right edge minus my width" and they drew on top of
	# each other. With a single right-aligned span the anchor lands exactly where it always did.
	var flow_right_anchor: float = _flow_right_anchor(row_data, row_right_limit, width, font, font_size) \
		if lane_divider_x <= 0.0 else row_right_limit
	var flow_right_x: float = flow_right_anchor
	# A variable row's badge tiles stand between the sentence and the right-anchored run: the anchor
	# already gave them their room, so the run starts past them, and the name span is told where the
	# tiles begin for the painter and the hover to share.
	var badge_reserve: float = _badge_reserve(row_data) if lane_divider_x <= 0.0 else 0.0
	if badge_reserve > 0.0:
		flow_right_x = flow_right_anchor + badge_reserve + EventSheetPalette.SPAN_GAP
		(NativeVariableMarks.badge_span(row_data).metadata as Dictionary)["badge_tiles_x"] = flow_right_anchor
	# Where the chips that stand under their cell begin, per condition line (see STACKED_CHIP_KINDS).
	var stacked_chip_x: Dictionary = {}
	var comment_line_tops: Array[int] = []
	var comment_line_counts: Array[int] = []
	if is_comment_row:
		var visual_top: int = 0
		for comment_span: EventSheetSemanticSpan in row_data.spans:
			# Only the TEXT spans are lines of the note. The paragraph mark and the echo of the line
			# this row writes are chrome riding line 0 - counting them as lines stacked the note's
			# own words one row lower and left the mark alone on a band of its own.
			if not _is_comment_text_span(comment_span):
				comment_line_tops.append(0)
				comment_line_counts.append(1)
				continue
			var span_lines: int = _viewport._row_metrics_helper._comment_span_line_count(
					comment_span, _viewport._row_metrics_helper._comment_span_wrap_width(row_data, comment_span, flow_right_anchor), font, font_size)
			comment_line_tops.append(visual_top)
			comment_line_counts.append(span_lines)
			visual_top += span_lines
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null:
			continue
		var span_lane: String = _viewport._row_builder._resolve_span_lane(span)
		var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
		metadata["row_indent"] = row_data.indent
		metadata.erase("no_room")
		if bool(metadata.get("code_echo", false)) and width < CODE_ECHO_MIN_ROW_WIDTH:
			span.rect = Rect2()
			continue
		var span_x: float = x
		var span_y: float = row_top + scale_pad + 3.0
		if lane_divider_x <= 0.0:
			# Non-event rows (group / variable / comment / GDScript block) flow their spans
			# left-to-right per line; without this every span stayed at the same X and
			# overlapped. Multi-line rows stack via span line_index.
			var flow_line: int = int(metadata.get("line_index", 0))
			span_y = row_top + scale_pad + group_v_offset + float(flow_line) * line_height + 3.0
			span_x = float(non_event_line_x.get(flow_line, non_event_origin_x))
			# Comment spans stack by accumulated WRAPPED height, not raw line index, so a
			# multi-line wrapped span pushes the next one down past its full height.
			if is_comment_row and span_index < comment_line_tops.size():
				span_y = row_top + float(comment_line_tops[span_index]) * line_height + 3.0
		elif span_lane == "action":
			var action_line_index: int = int(metadata.get("line_index", 0))
			span_y = row_top + scale_pad + float(act_line_tops.get(action_line_index, action_line_index)) * line_height + 3.0
			if bool(metadata.get("align_right", false)) and action_lane_rect.size.x > 0.0:
				span_x = action_lane_rect.end.x - float(event_style.action_lane_padding)
			else:
				if not action_line_x.has(action_line_index):
					action_line_x[action_line_index] = action_x
				span_x = float(action_line_x[action_line_index])
		elif lane_divider_x > 0.0:
			var line_index: int = int(metadata.get("line_index", 0))
			if bool(metadata.get("badge", false)):
				if not condition_badge_next_x.has(line_index):
					condition_badge_next_x[line_index] = condition_x
				span_x = float(condition_badge_next_x[line_index])
			else:
				if not condition_line_x.has(line_index):
					# If badges were drawn first on this line, start the condition text
					# after the rightmost badge; otherwise use the default badge-column offset.
					condition_line_x[line_index] = float(
						condition_badge_next_x.get(line_index, condition_text_start_x)
					)
				span_x = float(condition_line_x[line_index])
			span_y = row_top + scale_pad + float(cond_line_tops.get(line_index, line_index)) * line_height + 3.0
		# The event-sheet sub-lane rule: every cell's object-column separator sits at ONE shared x per
		# lane. Stamp the per-span aligned column width so the renderer, the resize hit-test,
		# and the wrap math all land the boundary on the same line.
		if lane_divider_x > 0.0:
			var aligned_column: float = _viewport._row_metrics_helper.object_column_override(metadata, action_x if span_lane == "action" else condition_text_start_x, span_x)
			if aligned_column >= 0.0:
				metadata["object_column_px"] = aligned_column
				# The base the stamp was computed from: consumers honor the stamp only while
				# this still matches the live style, so a token change between layout builds
				# falls back to the base width instead of drawing/measuring a stale stamp.
				var stamp_lane: String = str(metadata.get("lane", ""))
				metadata["object_column_base"] = EventSheetRowRenderer.object_column_width_for(_viewport._get_event_style(), stamp_lane, _viewport.lane_width_for(stamp_lane, int(metadata.get("row_indent", 0))), _viewport.object_label_floor(stamp_lane))
			else:
				metadata.erase("object_column_px")
				metadata.erase("object_column_base")
		var display_text: String = _viewport._editing_buffer if index == _viewport._editing_row_index and span_index == _viewport._editing_span_index else span.text
		var span_width: float = _viewport._row_builder._measure_span_width(span, display_text, font, font_size)
		# A cell wider than the lane it stands in, which wraps instead of being cut (a function head).
		var wraps_wide: bool = false
		if lane_divider_x > 0.0 and span_lane != "action":
			var max_condition_right: float = EventSheetViewportRowMetrics.condition_right_limit(
				row_data, width, lane_divider_x, float(event_style.condition_lane_padding)
			)
			if bool(metadata.get("badge", false)):
				# Badges normally snap to the narrow badge COLUMN so every condition row's glyph lines up.
				# A badge carrying badge_natural_width is a WORD, not a glyph (a published verb's
				# "Condition" / "Expression" role badge), so it keeps its measured width instead of
				# clipping to a stub.
				var natural_badge: bool = bool(metadata.get("badge_natural_width", false))
				var badge_width: float = (
					span_width
					if natural_badge or condition_badge_column_width <= 0.0
					else condition_badge_column_width
				)
				span_width = max(min(badge_width, max_condition_right - span_x), _viewport.MIN_SPAN_WIDTH)
				# The look that nests by lines gives a mark its own cell and no reserved slot.
				if EventSheetViewportRowMetrics.strip_mark_advance(span, event_style) >= 0.0:
					span_width = EventSheetViewportRowMetrics.STRIP_MARK_CELL - 2.0
			elif EventSheetViewportRowMetrics.FILL_CONDITION_KINDS.has(str(metadata.get("kind", ""))):
				# Minus whatever the payload chips after this cell need: a trigger cell that took the
				# whole lane left them drawn as a sliver against the divider.
				var trailing: float = _viewport._row_metrics_helper.condition_trailing_width(
					row_data, int(metadata.get("line_index", 0)), font, font_size, max_condition_right - span_x,
					float(metadata.get("object_column_px", -1.0)))
				var lane_room: float = max_condition_right - trailing - span_x
				var cell_line: int = int(metadata.get("line_index", 0))
				if _viewport._row_metrics_helper.condition_chips_stack(row_data, cell_line, font, font_size,
						max_condition_right - span_x, float(metadata.get("object_column_px", -1.0))):
					stacked_chip_x[cell_line] = span_x + 4.0
				# A cell flagged natural_width keeps its measured size, so the chip after it reads
				# straight on from its words ("Every physics tick, match state") instead of from the
				# lane's far edge. Mirrors natural_width in the action lane.
				if bool(metadata.get("natural_width", false)):
					lane_room = min(span_width, lane_room)
				span_width = max(lane_room, _viewport.MIN_SPAN_WIDTH)
			else:
				# A chip after a condition that has no room left is not drawn: a sliver of it over the
				# divider says less than nothing, and the cell before it has its words whole.
				var chip_kind: String = str(metadata.get("kind", ""))
				if EventSheetViewportRowMetrics.STACKED_CHIP_KINDS.has(chip_kind) and stacked_chip_x.has(int(metadata.get("line_index", 0))):
					# The chip stands on the line under its cell, from the cell's own left edge.
					var chip_line_index: int = int(metadata.get("line_index", 0))
					span_x = float(stacked_chip_x[chip_line_index])
					span_y = row_top + scale_pad + float(int(cond_line_tops.get(chip_line_index, chip_line_index))
						+ int(cond_line_counts.get(chip_line_index, 1)) - 1) * line_height + 3.0
				elif EventSheetViewportRowMetrics.TRAILING_CHIP_KINDS.has(chip_kind) and max_condition_right - span_x < minf(span_width, EventSheetViewportRowMetrics.TRAILING_CHIP_MIN_ROOM):
					# A decoration with no room left is not drawn: a sliver of it over the divider says
					# less than nothing, and the cell before it has its words whole.
					span.rect = Rect2()
					metadata["no_room"] = true
					continue
				if bool(metadata.get("wraps_when_wide", false)):
					var head_room: float = maxf(max_condition_right - span_x, _viewport.MIN_SPAN_WIDTH)
					wraps_wide = _viewport._row_metrics_helper._fill_cell_line_count(span, metadata, head_room + 2.0, font, font_size,
						_viewport._row_metrics_helper.object_column_override(metadata, condition_text_start_x, span_x)) > 1
					if wraps_wide:
						span_width = head_room
				span_width = max(min(span_width, max_condition_right - span_x), _viewport.MIN_SPAN_WIDTH)
				if stacked_chip_x.has(int(metadata.get("line_index", 0))) and EventSheetViewportRowMetrics.STACKED_CHIP_KINDS.has(chip_kind):
					stacked_chip_x[int(metadata.get("line_index", 0))] = span_x + span_width + 2.0 + _viewport._get_span_gap(span)
		elif span_lane == "action" and action_lane_rect.size.x > 0.0:
			var reserved_start: float = float(
				action_line_reservations.get(
					int(metadata.get("line_index", 0)),
					action_lane_rect.end.x - float(event_style.action_lane_padding)
				)
			)
			if bool(metadata.get("align_right", false)):
				span_x = max(
					action_lane_rect.position.x + float(event_style.action_lane_padding),
					action_lane_rect.end.x - float(event_style.action_lane_padding) - span_width - 2.0
				)
			else:
				var max_action_width: float = reserved_start - max(_viewport._get_span_gap(span), EventSheetPalette.SPAN_GAP) - span_x
				# An action cell fills the lane - EXCEPT a span flagged natural_width, which keeps its
				# measured size so several spans can flow on one action line (a Declare row's header
				# chips). Mirrors badge_natural_width in the condition lane.
				if str(metadata.get("kind", "")) == "action" and not bool(metadata.get("natural_width", false)):
					span_width = max(max_action_width, 1.0)
				else:
					span_width = max(min(span_width, max_action_width), 1.0)
		elif is_comment_row and _is_comment_text_span(span):
			# A comment fills the row (event-sheet banner), not just its text width, so the whole
			# row reads as one solid note band. Its chrome - the paragraph mark and the echo -
			# keeps its measured size and falls through to the branches below, or the mark alone
			# would take the whole band and the words would have nowhere to draw.
			#
			# It fills to where the right-anchored run STARTS, not to the row's right padding: the
			# echo beside a comment is that comment's own words with a marker in front, so a note
			# long enough to reach the echo used to be drawn straight through it - two long texts
			# on one line, neither readable. The wrapping is measured against the same edge.
			span_width = max(flow_right_anchor - span_x - 2.0, 1.0)
		elif bool(metadata.get("align_right", false)):
			# A right-aligned span on a flow row (the variable row's code echo, a group head's counts
			# and switch) rides the row's right padding at its measured size instead of following the
			# sentence's cursor, taking its place in the right-anchored run.
			span_x = max(non_event_origin_x, flow_right_x)
			# Clamped against its own start rather than the row's: with one right-aligned span the
			# anchor already puts it flush with the edge and this changes nothing, but a run the
			# anchor had to floor at half the row would otherwise be measured off the right edge.
			# An echo that opens the run gives up its tail to the spans after it (a group head's
			# counts and switch), so a long declaration is cut short rather than pushing the switch
			# off the row's edge.
			var run_tail: float = 0.0
			if bool(metadata.get("code_echo", false)):
				run_tail = _right_run_after(row_data, span_index, font, font_size)
			# The head bar's counts are whole or not drawn: a number cut by the reader's edge says less
			# than none, and a bar too narrow for them gives the room to the words instead.
			if is_head_bar and row_right_limit - span_x - 2.0 < span_width:
				span.rect = Rect2()
				metadata["no_room"] = true
				continue
			span_width = max(min(span_width, row_right_limit - span_x - 2.0 - run_tail), 1.0)
			flow_right_x = span_x + span_width + 2.0 + _viewport._get_span_gap(span)
		elif bool(metadata.get("align_center", false)):
			# A band's one word (an Inspector category), centred across the row the way the Inspector
			# centres its own.
			span_width = max(min(span_width, flow_right_anchor - non_event_origin_x - 2.0), 1.0)
			span_x = max(non_event_origin_x, (non_event_origin_x + flow_right_anchor - span_width) * 0.5)
		else:
			# -2.0 accounts for the +2.0 the rect adds below, so non-event spans (variables,
			# blocks) never bleed past the row's right padding - nor under the right-anchored run
			# beside them, which lays out from that edge inward. A long description used to draw
			# straight through the echo of the very line it stands for.
			#
			# The sheet's head bar is the one row whose words after the name are ranked by their place: a note
			# or a button that does not fit whole before the counts is dropped (a shorter one after it may still fit)
			# rather than cut in the middle of a phrase or squeezed into a sliver that draws over the counts.
			# The icon, the name, the kind and what it extends are the bar itself and are only ever shortened.
			if row_data.row_uid.begins_with(_viewport._row_builder.SHEET_HEAD_BAR_UID_PREFIX) \
					and (flow_right_anchor - span_x - 2.0 < minf(span_width, HEAD_WORD_MIN_ROOM) \
					or (span_index >= HEAD_LEADING_WORDS and flow_right_anchor - span_x - 2.0 < span_width)):
				span.rect = Rect2()
				metadata["no_room"] = true
				continue
			span_width = max(min(span_width, flow_right_anchor - span_x - 2.0), 1.0)
		# A fill cell whose text wraps grows to its visual-line count (the reserved height
		# already covers it). Plain cells take the renderer's wrapped-text path (comment_wrap);
		# styled cells get the shared greedy break points stamped so the renderer slices the
		# segment run at the exact offsets the height was counted with. The cell being edited
		# keeps single-line caret math.
		var span_visual_lines: int = 1
		var span_is_editing: bool = index == _viewport._editing_row_index and span_index == _viewport._editing_span_index
		if row_data.row_type == EventRowData.RowType.EVENT and not span_is_editing:
			var wrap_line: int = int(metadata.get("line_index", 0))
			if span_lane == "action" and str(metadata.get("kind", "")) == "action" and not bool(metadata.get("natural_width", false)) and not bool(metadata.get("align_right", false)):
				span_visual_lines = maxi(int(act_line_counts.get(wrap_line, 1)), 1)
			elif span_lane != "action" and not bool(metadata.get("badge", false)) and (wraps_wide or EventSheetViewportRowMetrics.FILL_CONDITION_KINDS.has(str(metadata.get("kind", "")))):
				span_visual_lines = maxi(int(cond_line_counts.get(wrap_line, 1)), 1)
				# The line the chips stand on under the cell is the line's, not the cell's: the cell is
				# only as tall as its own words, so its label and its underline stay beside them.
				if stacked_chip_x.has(wrap_line):
					span_visual_lines = maxi(span_visual_lines - 1, 1)
		if span_visual_lines > 1:
			metadata["comment_line_height"] = line_height
			if (metadata.get("bbcode_segments", []) as Array).is_empty():
				metadata["comment_wrap"] = true
				metadata.erase("segment_wrap_breaks")
			else:
				var styled_wrap_width: float = _viewport._row_metrics_helper._fill_text_wrap_width(metadata, span_width + 2.0, font, font_size, float(metadata.get("object_column_px", -1.0)))
				metadata["segment_wrap_breaks"] = EventSheetViewportRowMetrics.wrap_break_points(EventSheetViewportRowMetrics.segments_plain_text(metadata, span.text), styled_wrap_width, font, font_size)
				metadata.erase("comment_wrap")
		elif not is_comment_row:
			metadata.erase("comment_wrap")
			metadata.erase("segment_wrap_breaks")
		# Event-sheet-style contiguous cells: chip cells (conditions/actions/comments) fill their full
		# line minus a 1px hairline, so stacked cells read as one solid block. Badges and
		# plain text keep the original vertical inset.
		if bool(metadata.get("chip", false)):
			span.rect = Rect2(span_x, span_y - 2.5, span_width + 2.0, float(span_visual_lines) * line_height - 1.0)
		elif is_comment_row and _is_comment_text_span(span) and span_index < comment_line_counts.size():
			# A wrapped comment span is as tall as its visual-line count; flag it so the
			# renderer draws it with word-wrapping instead of a single clipped line.
			var comment_height: float = float(comment_line_counts[span_index]) * line_height - 6.0
			span.rect = Rect2(span_x, span_y, span_width + 2.0, comment_height)
			if (metadata.get("bbcode_segments", []) as Array).is_empty():
				metadata["comment_wrap"] = true
				metadata["comment_line_height"] = line_height
		else:
			span.rect = Rect2(span_x, span_y, span_width + 2.0, float(span_visual_lines) * line_height - 6.0)
		# Store absolute X for the next span start on this line.
		var next_span_start_x: float = span.rect.end.x + _viewport._get_span_gap(span)
		if lane_divider_x <= 0.0:
			# A right-aligned span sits outside the sentence's run, so it never moves the cursor the
			# spans after it start from.
			if not bool(metadata.get("align_right", false)):
				non_event_line_x[int(metadata.get("line_index", 0))] = next_span_start_x
		elif span_lane == "action":
			var action_line_index_next: int = int(metadata.get("line_index", 0))
			if not bool(metadata.get("align_right", false)):
				action_line_x[action_line_index_next] = next_span_start_x
		else:
			var condition_line_index: int = int(metadata.get("line_index", 0))
			if bool(metadata.get("badge", false)):
				condition_badge_next_x[condition_line_index] = next_span_start_x
				# A mark in the line's own slot ends where the slot does, so a marked line's words start
				# at the same x as an unmarked line's (the twin of event_line_extents' badge step).
				if not bool(metadata.get("badge_natural_width", false)) and condition_badge_column_width > 0.0:
					condition_badge_next_x[condition_line_index] = span.rect.position.x + condition_badge_column_width + condition_badge_column_gap
				var strip_advance: float = EventSheetViewportRowMetrics.strip_mark_advance(span, event_style)
				if strip_advance >= 0.0:
					condition_badge_next_x[condition_line_index] = span.rect.position.x + strip_advance
			else:
				condition_line_x[condition_line_index] = next_span_start_x
	var drag_rect := Rect2()
	# While the drag is in motion the place it lands is a dashed GAP the rows slide apart round
	# (EventSheetViewportDragMotion), so the thin insert lines below are drawn only for the two drops a gap does
	# not stand for: a variable folded into another's group, and a comment joining an action list.
	var gap_drawn: bool = _viewport._drag_motion.active
	if _viewport._drag_row_index >= 0 and _viewport._drag_target_index == index \
			and (not gap_drawn or _viewport._drag_target_mode == "group" \
			or _viewport._drag_target_mode.begins_with(EventSheetViewport.ACTION_LIST_DROP_PREFIX)):
		match _viewport._drag_target_mode:
			"after":
				drag_rect = Rect2(0.0, row_rect.end.y - 1.0, width, 2.0)
			"group":
				# The whole target row outlines (not a thin insert line): dropping here FOLDS the
				# dragged variable into this one's Inspector-group folder.
				drag_rect = Rect2(2.0, row_rect.position.y + 1.0, width - 4.0, row_rect.size.y - 2.0)
			"inside":
				# Indent the drop line to the child level so it clearly reads as "nest this
				# as a sub-event of the target", not just "drop after".
				var child_indent_x: float = EventSheetPalette.GUTTER_WIDTH + float((row_data.indent + 1) * _viewport.indent_width()) + EventSheetPalette.ROW_HORIZONTAL_PADDING
				drag_rect = Rect2(child_indent_x, row_rect.end.y - 2.0, max(width - child_indent_x, 1.0), 3.0)
			var other_mode:
				if str(other_mode).begins_with(EventSheetViewport.ACTION_LIST_DROP_PREFIX):
					# A comment joining the action list: the line sits between the actions it lands between.
					drag_rect = _viewport._build_ace_drag_preview_rect(row_data, "action",
						int(_viewport._drag_comment_action_slot.get("ace_index", -1)),
						str(_viewport._drag_comment_action_slot.get("insert_mode", "append")),
						condition_lane_rect, action_lane_rect)
				else:
					drag_rect = Rect2(0.0, row_rect.position.y - 1.0, width, 2.0)
	var ace_drag_rect := Rect2()
	if not gap_drawn and not _viewport._drag_ace_entries.is_empty() and _viewport._drag_ace_target_row_index == index:
		ace_drag_rect = _viewport._build_ace_drag_preview_rect(
			row_data,
			_viewport._drag_ace_target_lane,
			_viewport._drag_ace_target_ace_index,
			_viewport._drag_ace_insert_mode,
			condition_lane_rect,
			action_lane_rect
		)
	var drag_feedback_rect := Rect2()
	# In motion, the ghost itself says why a place refuses it.
	if not gap_drawn and not _viewport._drag_feedback_text.is_empty() and _viewport._drag_ace_target_row_index == index:
		var feedback_lane_rect: Rect2 = (
			action_lane_rect if _viewport._drag_ace_target_lane == "action" else condition_lane_rect
		)
		drag_feedback_rect = _viewport._build_drag_feedback_rect(
			ace_drag_rect,
			feedback_lane_rect,
			_viewport._drag_feedback_text,
			font,
			font_size
		)
	# A nested event's condition cell begins where its block does (the slot its trigger mark sits in),
	# so the cell is one panel from its left edge instead of leaving a bare strip before its words.
	if lane_divider_x > 0.0 and row_data.indent > 0 and event_style.sub_event_strips:
		var block_left: float = EventSheetRowRenderer.nested_block_left_for(row_data.indent, _viewport.indent_width())
		condition_lane_rect = Rect2(block_left, condition_lane_rect.position.y,
			condition_lane_rect.end.x - block_left, condition_lane_rect.size.y)
	var layout := {
		"row_rect": row_rect,
		"row_height": row_height,
		# The air opened between this row and the one above it, so a margin line can cross it.
		"gap_above": _gap_above(index, row_top),
		# One band (y, height) per logical condition line, absolute to the canvas.
		"condition_line_bands": _condition_line_bands(row_data, row_top, line_height, cond_line_tops, cond_line_counts),
		# Which of those bands are a function's parameter lines (indices into the list above).
		"condition_param_bands": _condition_param_bands(row_data),
		# One line of an event, so a painter can place a mark on the first line rather than the middle.
		"line_height": line_height,
		"gutter_rect": gutter_rect,
		"fold_rect": fold_rect,
		"condition_lane_rect": condition_lane_rect,
		"action_lane_rect": action_lane_rect,
		"lane_divider_rect": lane_divider_rect,
		"lane_divider_x": lane_divider_x,
		"alternating": index % 2 == 1,
		"debug_text": row_data.debug_state,
		"drag_rect_outline": _viewport._drag_row_index >= 0 and _viewport._drag_target_index == index and _viewport._drag_target_mode == "group",
		"drag_rect": drag_rect,
		"ace_drag_rect": ace_drag_rect,
		"ace_drag_error": not _viewport._drag_ace_drop_valid and _viewport._drag_ace_target_row_index == index,
		"drag_feedback_rect": drag_feedback_rect,
		"drag_feedback_text": _viewport._drag_feedback_text if _viewport._drag_ace_target_row_index == index else "",
		"drag_feedback_error": _viewport._drag_feedback_is_error and _viewport._drag_ace_target_row_index == index,
		"line_number": row_data.line_number,
		"event_number": row_data.margin_number(),
		"branch_number": row_data.branch_number,
		# The row's event uid, so the GUTTER can look its trace hit count up without the draw loop
		# touching the sheet resources. Stable per row, which is why it is safe in a cached layout.
		# Only the row a ternary pair leads with reports a uid: the hit count is the EVENT's, and a chip
		# on each reading of one statement would triple-count it by eye.
		"event_uid": (row_data.source_resource as EventRow).event_uid if (row_data.source_resource is EventRow and (row_data.ternary_anchor_uid.is_empty() or row_data.ternary_lead)) else "",
		"breakpoint_enabled": row_data.breakpoint_enabled,
		"disabled": row_data.disabled,
		"editing_span_index": _viewport._editing_span_index if index == _viewport._editing_row_index else -1,
		"editing_buffer": _viewport._editing_buffer if index == _viewport._editing_row_index else "",
		"editing_caret": _viewport._editing_caret if index == _viewport._editing_row_index else -1,
		"editing_select_anchor": _viewport._editing_select_anchor if index == _viewport._editing_row_index else -1,
		"editing_note": _viewport._editing_note if index == _viewport._editing_row_index else "",
		"total_selected_spans": _viewport._get_selected_span_count(),
		"selected_span_indices": _viewport._selected_span_indices.get(row_data.row_uid, []).duplicate(),
		"hovered_span_index": _viewport._hovered_span_index if index == _viewport._hovered_row_index else -1,
		"match_span_indices": _viewport._hover_match_spans.get(index, PackedInt32Array()),
		"drag_mode": _viewport._drag_target_mode if _viewport._drag_target_index == index else ""
	}
	_viewport._layout_cache.store(key, layout, index)
	return layout


## True for the foot a block closes with ("Add event to ..."): a section row whose first span is the add
## event door.
static func _is_block_foot_row(row_data: EventRowData) -> bool:
	if row_data == null or row_data.spans.is_empty() or row_data.spans[0] == null:
		return false
	var first: EventSheetSemanticSpan = row_data.spans[0]
	return first.metadata is Dictionary and str((first.metadata as Dictionary).get("kind", "")) == "add_event"


## Whether a span on a comment row is one of the note's own LINES rather than the chrome beside them.
## A comment row carries a paragraph mark when it is documentation and an echo of the line it writes;
## both ride line 0 at their measured width, while the text spans stack and fill the band. Asked in
## one place, because three separate branches of the layout have to agree about it.
static func _is_comment_text_span(span: EventSheetSemanticSpan) -> bool:
	if span == null or not (span.metadata is Dictionary):
		return false
	return str((span.metadata as Dictionary).get("edit_kind", "")) == "comment_text"


## Where the right-anchored run of a flow row starts: the row's right padding minus the measured
## width of every right-aligned span on it (gaps included), so those spans lay out left to right and
## still finish flush with the edge. A row with one of them gets the edge itself, unchanged.
func _flow_right_anchor(row_data: EventRowData, row_right_limit: float, width: float,
		font: Font, font_size: int) -> float:
	var run: float = 0.0
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if not bool(metadata.get("align_right", false)):
			continue
		# A dropped echo (too narrow a row) claims no width: it is not drawn at all.
		if bool(metadata.get("code_echo", false)) and width < CODE_ECHO_MIN_ROW_WIDTH:
			continue
		if run > 0.0:
			run += _viewport._get_span_gap(span)
		run += _viewport._row_builder._measure_span_width(span, span.text, font, font_size) + 2.0
	var badge_reserve: float = _badge_reserve(row_data)
	if badge_reserve > 0.0:
		run += badge_reserve + (EventSheetPalette.SPAN_GAP if run > 0.0 else 0.0)
	return maxf(row_right_limit - run, width * FLOW_RIGHT_ANCHOR_MIN_SHARE)


## The width the right-aligned spans AFTER `span_index` take, gaps included - what an echo opening
## the right-anchored run leaves for them.
func _right_run_after(row_data: EventRowData, span_index: int, font: Font, font_size: int) -> float:
	var tail: float = 0.0
	for index: int in range(span_index + 1, row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[index]
		if span == null or not (span.metadata is Dictionary) or not bool((span.metadata as Dictionary).get("align_right", false)):
			continue
		tail += _viewport._get_span_gap(span) + _viewport._row_builder._measure_span_width(span, span.text, font, font_size) + 2.0
	return tail


## The room a variable row's badge tiles take at its right, or 0 when the row has none or the View
## menu has them off.
func _badge_reserve(row_data: EventRowData) -> float:
	if not _viewport.show_variable_badges:
		return 0.0
	return NativeVariableMarks.badge_reserve(NativeVariableMarks.row_badges(row_data).size())
