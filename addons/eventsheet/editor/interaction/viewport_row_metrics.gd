@tool
class_name EventSheetViewportRowMetrics
extends RefCounted
# The ROW-METRICS layer: per-row vertical layout (top/height) for the event sheet's virtualized
# viewport. Extracted from event_sheet_viewport.gd to keep that file maintainable. This subsystem
# owns the metrics array and the width it was last computed at; it reads the row model
# (_flat_rows / _root_rows), the zoom, fonts, the event style, and the logical canvas width through
# a back-reference to the viewport. Row layout must stay byte-identical to the pre-extraction code,
# so the bodies below were moved VERBATIM - only member access was rewritten to go through
# `_viewport.` (the metric arithmetic itself is unchanged).
#
# Two methods are STATIC + pure (wrapped_line_count, _row_index_at_y) so they remain unit-testable
# without a live viewport. The viewport keeps thin delegates + static forwarders so existing
# internal callers and tests (which call e.g. EventSheetViewport.wrapped_line_count(...) by class
# name, or viewport._row_metrics_helper.row_top(i)) are unchanged.

var _viewport: Control = null

## Owns the per-row layout (top/height in logical px). Rebuilt whenever the row model or the
## canvas width changes.
var _row_metrics: Array[Dictionary] = []
## Logical canvas width the row metrics were last computed at. Comment rows wrap to this
## width, so when it changes on resize the metrics must be rebuilt (heights change).
var _metrics_canvas_width: float = -1.0
## The object column's two floors those metrics were computed with. A fold that hides the longest name of a
## lane narrows its column, which wraps other rows differently, so their heights are measured again.
var _metrics_floors: Vector2 = Vector2.ZERO
## Bumped whenever the layout is recomputed or a kept one is seated, so an answer derived from the
## tops and heights can tell they moved.
var _generation: int = 0


func init(viewport: Control) -> void:
	_viewport = viewport


## The layout as it stands, for a host that keeps one reading per open tab: the per-row tops and
## heights and the width they were computed at. Handed back through adopt() with the rows they
## belong to, so a switch back to an unchanged sheet re-measures nothing.
func capture() -> Dictionary:
	# A copy of the list, not the list: rebuild() empties it in place, so a kept layout that shared
	# it would be emptied by the next sheet the view reads.
	return {"rows": _row_metrics.duplicate(), "width": _metrics_canvas_width, "floors": _metrics_floors}


## Seats a layout capture() made back into this helper. An empty state leaves the helper as it is,
## and the caller's own rebuild is what fills it.
func adopt(state: Dictionary) -> void:
	if state.is_empty():
		return
	var kept: Variant = state.get("rows")
	if not (kept is Array):
		return
	_row_metrics = kept
	_metrics_canvas_width = float(state.get("width", -1.0))
	_metrics_floors = state.get("floors", Vector2.ZERO)
	_generation += 1


## Which layout this is: it moves every time the tops and heights are recomputed or replaced.
func generation() -> int:
	return _generation


## The measurement of every row on the flat list right now, by the row's instance id, for a rebuild
## that keeps most rows exactly as they are (a fold) to hand back to rebuild(). Taken BEFORE the flat
## list is rebuilt: it reads the list the metrics belong to.
func measured_rows() -> Dictionary:
	var measured: Dictionary = {}
	# Measurements that are not one per row of the list are measurements of some other list.
	if _row_metrics.size() != _viewport._flat_rows.size():
		return measured
	for index: int in range(_row_metrics.size()):
		var row_data: EventRowData = _viewport._row_at(index)
		if row_data != null:
			measured[row_data.get_instance_id()] = _row_metrics[index]
	return measured


## Lays every row out again: its top from the rows above it, its height from its words.
##
## `kept` ({row instance id: its measurement}, from measured_rows) names rows whose words, kind and
## size cannot have changed since they were measured - a fold keeps every row it did not re-dress - so
## their height (and the open / lazy marks it was measured with) is taken as it was instead of being
## worked out again from the text, which is nearly all of the time a fold spends on a large sheet. A
## row's TOP is always worked out again: it depends on the rows above it, and those are what changed.
## Answers as if nothing were kept when the canvas is not the width the kept measurements were made at.
func rebuild(kept: Dictionary = {}) -> void:
	_generation += 1
	var previous_width: float = _metrics_canvas_width
	_metrics_canvas_width = _viewport._get_logical_canvas_width()
	var previous_floors: Vector2 = _metrics_floors
	_metrics_floors = Vector2(_viewport.object_label_floor("condition"), _viewport.object_label_floor("action"))
	if not is_equal_approx(previous_width, _metrics_canvas_width) or not previous_floors.is_equal_approx(_metrics_floors):
		kept = {}
	_row_metrics.clear()
	# The sheet starts BELOW the corner links' band where that band is drawn, so "Add event" and
	# "+ Add…" have somewhere of their own to be. Without it the two links were painted straight
	# into the first row's lanes and claimed the click before the row hit-test, and the top of row 1
	# could not be clicked as a row. A click in the band itself resolves to no row, which is right:
	# the band belongs to the links.
	var top: float = _viewport.content_top_offset()
	var previous_indent: int = -1
	var previous_attached: bool = false
	for index in range(_viewport._flat_rows.size()):
		var row_data: EventRowData = _viewport._row_at(index)
		# Separate sibling/parent-level event blocks with a small gap, but keep a parent and
		# its sub-events (a deeper indent) tight together so the nesting reads clearly.
		# A row flagged attached_below OWNS the row beneath it (a published verb's description caption
		# and its verb row), so the gap opens ABOVE the caption and is suppressed between the two.
		if (
			index > 0
			and row_data != null
			and row_data.indent <= previous_indent
			and not previous_attached
			and (
				row_data.row_type == EventRowData.RowType.EVENT
				or row_data.row_type == EventRowData.RowType.GROUP
				or (row_data.row_type == EventRowData.RowType.REGION
					and not EventSheetRegionFacts.is_closing_fence(row_data.source_resource))
				or row_data.attached_below
			)
		):
			top += _viewport.event_block_gap() * EventSheetPalette.row_density()
		elif (
			index > 0
			and row_data != null
			and row_data.row_type == EventRowData.RowType.EVENT
			and not previous_attached
			and _viewport.get_event_style() != null
			and _viewport.get_event_style().sub_event_strips
		):
			# A look that nests by lines packs a sub-event 1 px below its parent, however wide the gap
			# between two sibling events is: the nesting lines say "inside", and the wider gap is what
			# says "a separate event" between siblings.
			top += minf(float(_viewport.event_block_gap()), 1.0) * EventSheetPalette.row_density()
		var height: float = 0.0
		var kept_metric: Variant = kept.get(row_data.get_instance_id()) if (row_data != null and not kept.is_empty()) else null
		if kept_metric is Dictionary:
			height = float((kept_metric as Dictionary)["height"])
			_row_metrics.append({"top": top, "height": height,
				"open": (kept_metric as Dictionary)["open"], "lazy": (kept_metric as Dictionary)["lazy"]})
		else:
			height = _resolve_row_height(row_data)
			# "open": whether the row was measured hovered or selected - the state a theme that shows the add
			# lines on hover measures an event in (remeasure_open_rows reads it back).
			# "lazy": whether the row was measured before its words were built, from the line count alone -
			# which knows nothing of a cell that wraps, or of the add lines a resting or inert row does not
			# show. settle_built_rows measures it again once its words exist.
			_row_metrics.append({"top": top, "height": height,
				"open": row_data != null and (row_data.hovered or row_data.selected),
				"lazy": _measured_lazily(row_data)})
		top += height
		if row_data != null:
			previous_indent = row_data.indent
			previous_attached = row_data.attached_below
		else:
			previous_attached = false


## Re-measures the EVENT rows whose hovered-or-selected state differs from the state they were
## measured in, and moves the rows below by what they gained or lost. A theme that shows the add lines
## on hover (add_lines_on_hover) gives an event its add lines only while it is hovered or selected, so
## moving the pointer from one event to the next grows one and shrinks the other; nothing else is
## measured again.
##
## `candidates` are the row indices that may have changed (the row the pointer left and the one it
## reached); null looks at every row, for a change of selection that is not known row by row. Rows
## below a change shift only while the gains and losses above them do not cancel out: moving between
## two neighbouring events they cancel straight away, so only those two rows and the ones between are
## touched and the walk stops there.
##
## Answers the first and last row index whose top or height changed, or Vector2i(-1, -1) when none did
## - the span a caller must lay out again; every row outside it keeps its place and its layout.
func remeasure_open_rows(candidates: Variant = null) -> Vector2i:
	var indices: Array = []
	if candidates == null:
		indices = range(_row_metrics.size())
	else:
		for candidate: Variant in candidates:
			if int(candidate) >= 0 and int(candidate) < _row_metrics.size() and not indices.has(int(candidate)):
				indices.append(int(candidate))
		indices.sort()
	# 1. Which rows changed height, and by how much.
	var changes: Array = []
	for index: int in indices:
		var row_data: EventRowData = _viewport._row_at(index)
		if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
			continue
		var metric: Dictionary = _row_metrics[index]
		var open: bool = row_data.hovered or row_data.selected
		if open == bool(metric.get("open", false)):
			continue
		metric["open"] = open
		metric["lazy"] = _measured_lazily(row_data)
		var height: float = _resolve_row_height(row_data)
		var old_height: float = float(metric.get("height", height))
		if not is_equal_approx(height, old_height):
			metric["height"] = height
			changes.append([index, height - old_height])
	if changes.is_empty():
		return Vector2i(-1, -1)
	# 2. Move the rows below each change by what the changes above them added, and stop once the gains
	# and losses cancel out - nothing after that point moved.
	var first: int = int(changes[0][0])
	var last: int = first
	var shift: float = 0.0
	var next_change: int = 0
	var index: int = first
	while index < _row_metrics.size():
		if shift != 0.0:
			_row_metrics[index]["top"] = float(_row_metrics[index].get("top", 0.0)) + shift
		last = index
		if next_change < changes.size() and int(changes[next_change][0]) == index:
			shift += float(changes[next_change][1])
			next_change += 1
			if is_zero_approx(shift):
				shift = 0.0
		index += 1
		if shift == 0.0 and next_change >= changes.size():
			break
	# Tops moved, so everything that remembers where a row stands (the brackets) must ask again.
	_generation += 1
	return Vector2i(first, last)


## Measures again every row from `from_index` to `to_index` that was measured before its words were
## built, building them first, and moves the rows below by what they gained or lost. A row past the
## first screenful is measured from its line count alone; its real height is known only once its words
## exist, because a cell that wraps grows the row and a resting or inert row hides its add lines. The
## canvas calls this for the rows it is about to draw, so a row is never drawn into a height that does
## not fit it. Returns {changed, shift_above}: whether any height moved, and by how much what stood above
## `anchor_y` grew in total (what a caller keeping its view still scrolls by).
func settle_built_rows(from_index: int, to_index: int, anchor_y: float = -1.0) -> Dictionary:
	var shift: float = 0.0
	var shift_above: float = 0.0
	var changed: bool = false
	var last: int = mini(to_index, _row_metrics.size() - 1)
	var start: int = maxi(from_index, 0)
	if start > last:
		return {"changed": false, "shift_above": 0.0}
	for index: int in range(start, _row_metrics.size()):
		var metric: Dictionary = _row_metrics[index]
		# Where the row stood before the rows above it moved it, which is when anchor_y was taken.
		var was_top: float = float(metric.get("top", 0.0))
		if shift != 0.0:
			metric["top"] = was_top + shift
		if index > last or not bool(metric.get("lazy", false)):
			continue
		var row_data: EventRowData = _viewport._row_at(index)
		_viewport._row_builder._ensure_event_spans(row_data)
		# Asked once: a row that has no words to build (an event with nothing behind it) keeps the
		# height its line count gave it.
		metric["lazy"] = false
		var height: float = _resolve_row_height(row_data)
		var old_height: float = float(metric.get("height", height))
		if is_equal_approx(height, old_height):
			continue
		# The row the anchor is inside counts by its share above it, so that share stays where it was.
		shift_above += (height - old_height) * clampf((anchor_y - was_top) / maxf(old_height, 1.0), 0.0, 1.0)
		shift += height - old_height
		metric["height"] = height
		changed = true
	if changed:
		_generation += 1
	return {"changed": changed, "shift_above": shift_above}


## Whether a row's height can only be a guess until its words are built.
static func _measured_lazily(row_data: EventRowData) -> bool:
	return row_data != null and row_data.row_type == EventRowData.RowType.EVENT and row_data.spans.is_empty()


func _resolve_row_height(row_data: EventRowData) -> float:
	# A bar of one exact height (the sheet's head bar), floored by the font so its words always fit.
	if row_data != null and row_data.fixed_height > 0.0:
		return maxf(EventSheetPalette.scaled_f(row_data.fixed_height),
			_viewport._get_font().get_height(_viewport._get_font_size()) + 8.0)
	# Header-like rows reserve height_scale times their natural height (state headers, the
	# Class setup bar - the event-sheet Includes-bar presence); layout re-centers content.
	return _resolve_row_height_natural(row_data) * clampf(row_data.height_scale if row_data != null else 1.0, 1.0, 3.0)


func _resolve_row_height_natural(row_data: EventRowData) -> float:
	if row_data == null:
		return _viewport.row_height_floor()
	if row_data.row_type == EventRowData.RowType.COMMENT:
		# Comments wrap to the row width; the row is as tall as the wrapped text needs.
		return _measure_comment_height(row_data)
	if row_data.row_type == EventRowData.RowType.GROUP:
		# Group headers are the sheet's chapter bars: a themable height, double an event row by
		# default, never below the base row height (a squashed bar would clip its title).
		var event_style: EventSheetEventStyle = _viewport._get_event_style()
		var group_height: int = event_style.group_row_height if event_style != null else EventSheetPalette.GROUP_ROW_HEIGHT
		# A group with a DESCRIPTION is a two-line header (the builder sets line_count = 2), so it must
		# also clear the font's own two lines. The themed 56 is under 2 x the line height even at the
		# default font, and badly under it once the editor font grows - so the description was drawn
		# into the row below and painted over, the same bleed single-line rows had on a Retina Mac.
		var text_height: float = float(maxi(row_data.line_count, 1)) \
			* _viewport._get_event_line_height(_viewport._get_font_size())
		return max(max(float(group_height), text_height), _viewport.row_height_floor())
	if row_data.row_type == EventRowData.RowType.REGION:
		# A region OPENER is an ordinary single-line row: a fold mark, never a chapter bar. Its
		# closing fence is a TICK - as tall as the small echo it carries and no taller - so the mark
		# that says "the region ends here" costs a sliver of canvas instead of another row.
		if not EventSheetRegionFacts.is_closing_fence(row_data.source_resource):
			return maxf(_viewport.row_height_floor(), _viewport._get_event_line_height(_viewport._get_font_size()))
		var tick_font: int = EventSheetPalette.resolve_font_size(
			_viewport._get_font_size(), EventSheetViewportRowBuilder.REGION_CLOSER_FONT_DELTA
		)
		return maxf(
			_viewport.row_height_floor() * EventSheetViewportRowBuilder.REGION_CLOSER_HEIGHT_RATIO,
			_viewport._get_font().get_height(tick_font) + 2.0
		)
	if EventSheetViewportRowBuilder._is_spacing_row(row_data):
		# The blank lines the round trip keeps between two blocks are spacing, however many there are:
		# they cost one block gap, never a tall empty row per line.
		return _viewport.event_block_gap() * EventSheetPalette.row_density()
	if row_data.row_type != EventRowData.RowType.EVENT:
		# Multi-line non-event rows (GDScript blocks) expand by their precomputed line count.
		if row_data.line_count > 1:
			return float(row_data.line_count) * _viewport._get_event_line_height(_viewport._get_font_size())
		# A SINGLE-line non-event row (a variable, a signal, a section) must still reserve the FONT's
		# line height, floored by the base row height - not the bare constant. The layout gives these
		# rows a font-derived rect (viewport_layout_builder line_height - 6.0), so reserving a fixed 28
		# under-measures them the moment the editor font grows past ~17px, which is what a Retina Mac at
		# 200% editor scale does: every such row bled ~10px into the row below and the neighbouring
		# opaque band painted over it. At the default font this is still exactly 28, so 100%-scale
		# editors are unchanged.
		return maxf(_viewport.row_height_floor(), _viewport._get_event_line_height(_viewport._get_font_size()))
	var line_height: float = _viewport._get_event_line_height(_viewport._get_font_size())
	# When spans are still lazy (not yet built), use the precomputed line count so
	# metrics never trigger span building. Once built, the spans are authoritative.
	if row_data.spans.is_empty():
		return float(maxi(row_data.line_count, 1)) * line_height
	# Wrapped cells grow the row: the shared extents walk (also used by the layout pass)
	# counts each lane's visual lines, and the row covers the taller lane.
	var extents: Dictionary = event_line_extents(row_data, _viewport._get_logical_canvas_width(), _viewport._get_font(), _viewport._get_font_size())
	return float(maxi(int(extents.get("total", 1)), 1)) * line_height


## Per-lane visual-line layout for an EVENT row once cell text WRAPS to its lane - the
## event-sheet rule: the cell grows taller, the text never clips. Returns, per logical line,
## the visual line each lane's cells start at (cond_top / act_top), how many visual lines each
## fill cell needs (cond_count / act_count), and the row's visual-line total. ONE function
## shared by the height metrics and the layout pass, so the reserved height and the drawn
## positions can never disagree (the comment path mirrors by hand; events share instead).
## Plain cells wrap on TextServer word breaks; styled (bbcode-segment) cells wrap on the
## shared greedy break points (wrap_break_points), which the layout stamps for the renderer.
func event_line_extents(row_data: EventRowData, width: float, font: Font, font_size: int) -> Dictionary:
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var x: float = _viewport.event_lane_origin_x(row_data.indent)
	var lane_divider_x: float = _viewport.row_lane_divider_x(width, row_data.indent)
	var condition_lane_rect := Rect2(x, 0.0, maxf(lane_divider_x - x, 1.0), 1.0)
	var action_lane_rect := Rect2(lane_divider_x + float(event_style.lane_divider_width), 0.0, maxf(width - lane_divider_x - float(event_style.lane_divider_width), 1.0), 1.0)
	var condition_x: float = _viewport._get_condition_track_start(row_data, x, condition_lane_rect)
	var badge_column: float = maxf(float(event_style.condition_badge_column_width), 0.0)
	var badge_gap: float = EventSheetPalette.SPAN_GAP if badge_column > 0.0 else 0.0
	var condition_text_start_x: float = condition_x + badge_column + badge_gap
	var max_condition_right: float = condition_right_limit(row_data, width, lane_divider_x, float(event_style.condition_lane_padding))
	var action_x: float = lane_divider_x + float(event_style.lane_divider_width) + float(event_style.action_lane_padding)
	var reservations: Dictionary = _viewport._build_action_line_reservations(row_data, action_lane_rect, font, font_size)
	var cond_badge_x: Dictionary = {}
	var cond_text_x: Dictionary = {}
	var act_x: Dictionary = {}
	var cond_count: Dictionary = {}
	var act_count: Dictionary = {}
	var max_line: int = 0
	# The last logical line each lane really holds a cell on: a lane's height is where ITS last cell ends,
	# not where the other lane's last line would stand if this lane had one too.
	var last_cond_line: int = -1
	var last_act_line: int = -1
	# A theme that shows the add lines on hover gives them no room on an event at rest.
	var resting_add_kinds: PackedStringArray = resting_add_line_kinds(row_data, event_style)
	for span_index: int in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		# The row's depth rides on each span, so every reader of the name column bounds it by THIS
		# row's lane rather than the sheet's top-level one.
		metadata["row_indent"] = row_data.indent
		if resting_add_kinds.has(str(metadata.get("kind", ""))):
			continue
		var line: int = int(metadata.get("line_index", 0))
		max_line = maxi(max_line, line)
		var lane: String = _viewport._row_builder._resolve_span_lane(span)
		var measured: float = _viewport._row_builder._measure_span_width(span, span.text, font, font_size)
		if lane == "action":
			last_act_line = maxi(last_act_line, line)
			if bool(metadata.get("align_right", false)):
				continue
			var start_x: float = float(act_x.get(line, action_x))
			if str(metadata.get("kind", "")) == "action" and not bool(metadata.get("natural_width", false)):
				var reserved: float = float(reservations.get(line, action_lane_rect.end.x - float(event_style.action_lane_padding)))
				var available: float = maxf(reserved - maxf(_viewport._get_span_gap(span), EventSheetPalette.SPAN_GAP) - start_x, 1.0)
				act_count[line] = maxi(int(act_count.get(line, 1)), _fill_cell_line_count(span, metadata, available + 2.0, font, font_size, object_column_override(metadata, action_x, start_x)))
				act_x[line] = start_x + available + 2.0 + _viewport._get_span_gap(span)
			else:
				act_x[line] = start_x + measured + 2.0 + _viewport._get_span_gap(span)
		else:
			last_cond_line = maxi(last_cond_line, line)
			if bool(metadata.get("badge", false)):
				var natural_badge: bool = bool(metadata.get("badge_natural_width", false))
				var badge_width: float = measured if natural_badge or badge_column <= 0.0 else badge_column
				var badge_start: float = float(cond_badge_x.get(line, condition_x))
				cond_badge_x[line] = badge_start + maxf(minf(badge_width, max_condition_right - badge_start), _viewport.MIN_SPAN_WIDTH) + 2.0 + _viewport._get_span_gap(span)
				# A mark in the line's own slot ends where the slot does, so a marked line's words start
				# at the same x as an unmarked line's.
				if not natural_badge and badge_column > 0.0:
					cond_badge_x[line] = badge_start + badge_column + badge_gap
				var strip_advance: float = strip_mark_advance(span, event_style)
				if strip_advance >= 0.0:
					cond_badge_x[line] = badge_start + strip_advance
			else:
				var text_start: float = float(cond_text_x.get(line, float(cond_badge_x.get(line, condition_text_start_x))))
				if FILL_CONDITION_KINDS.has(str(metadata.get("kind", ""))):
					var available_c: float = maxf(
						max_condition_right - condition_trailing_width(row_data, line, font, font_size,
							max_condition_right - text_start,
							object_column_override(metadata, condition_text_start_x, text_start)) - text_start,
						_viewport.MIN_SPAN_WIDTH)
					var chip_line: int = 1 if condition_chips_stack(row_data, line, font, font_size,
						max_condition_right - text_start, object_column_override(metadata, condition_text_start_x, text_start)) else 0
					cond_count[line] = maxi(int(cond_count.get(line, 1)), _fill_cell_line_count(span, metadata, available_c + 2.0, font, font_size, object_column_override(metadata, condition_text_start_x, text_start)) + chip_line)
					cond_text_x[line] = text_start + available_c + 2.0 + _viewport._get_span_gap(span)
				else:
					var chip_width: float = maxf(minf(measured, max_condition_right - text_start), _viewport.MIN_SPAN_WIDTH)
					# A function head's words that are wider than the lane wrap inside it like any other cell.
					# Asked of the words and the column they stand in, not of the measured width, which moves with the
					# column the layout stamps on the span and would make the height and the drawing disagree.
					if bool(metadata.get("wraps_when_wide", false)):
						var head_lines: int = _fill_cell_line_count(span, metadata,
							maxf(max_condition_right - text_start, _viewport.MIN_SPAN_WIDTH) + 2.0, font, font_size,
							object_column_override(metadata, condition_text_start_x, text_start))
						if head_lines > 1:
							cond_count[line] = maxi(int(cond_count.get(line, 1)), head_lines)
					cond_text_x[line] = text_start + chip_width + 2.0 + _viewport._get_span_gap(span)
	var cond_top: Dictionary = {}
	var act_top: Dictionary = {}
	var cond_cursor: int = 0
	var act_cursor: int = 0
	for line_cursor: int in range(max_line + 1):
		cond_top[line_cursor] = cond_cursor
		act_top[line_cursor] = act_cursor
		cond_cursor += maxi(int(cond_count.get(line_cursor, 1)), 1)
		act_cursor += maxi(int(act_count.get(line_cursor, 1)), 1)
	# A lane that holds nothing on a logical line the other lane has more of takes no room for it: an
	# empty line under a wrapped condition used to be reserved only because an action stood on that line.
	var cond_end: int = 0
	if last_cond_line >= 0:
		cond_end = int(cond_top.get(last_cond_line, 0)) + maxi(int(cond_count.get(last_cond_line, 1)), 1)
	var act_end: int = 0
	if last_act_line >= 0:
		act_end = int(act_top.get(last_act_line, 0)) + maxi(int(act_count.get(last_act_line, 1)), 1)
	return {
		"cond_top": cond_top, "act_top": act_top, "cond_count": cond_count, "act_count": act_count,
		"total": maxi(maxi(cond_end, act_end), 1)
	}


## The add-line kinds ("add_condition", "add_action") that take no room on `row_data` right now: none
## unless the theme shows the add lines on hover (add_lines_on_hover), and then the add line of
## every lane that already holds something, on an event neither hovered nor selected. An empty lane
## keeps its add line, because there the add line is the lane's only invitation. Mirrors the
## renderer's own reveal rule (EventSheetRowRenderer.add_door_revealed), so a line is given room exactly
## when it is drawn. Static and pure, so the suite can pin it.
static func resting_add_line_kinds(row_data: EventRowData, event_style: EventSheetEventStyle) -> PackedStringArray:
	var kinds := PackedStringArray()
	if row_data == null or event_style == null or not event_style.add_lines_on_hover:
		return kinds
	if row_data.row_type != EventRowData.RowType.EVENT or row_data.hovered or row_data.selected:
		return kinds
	var has_condition: bool = false
	var has_action: bool = false
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		var kind: String = str(metadata.get("kind", ""))
		# A function head's "+ Add parameter" is offered like the add-condition door: only while the head
		# is pointed at or selected.
		if kind == "verb_param_add":
			kinds.append("verb_param_add")
		if kind == "action":
			has_action = true
		elif kind == "trigger" or (kind == "condition" and not bool(metadata.get("placeholder", false))):
			has_condition = true
	if not EventSheetRowRenderer.add_condition_door_revealed(false, false, has_condition, event_style):
		kinds.append("add_condition")
	if not EventSheetRowRenderer.add_door_revealed(false, false, has_action) \
			and not EventSheetRowRenderer.add_action_line_rests(event_style):
		kinds.append("add_action")
	return kinds


## The cell a trigger's arrow is drawn in, and the room it takes from the line's start before the line's
## object, in the look that nests by lines: the 12 px arrow, a 5 px gap. Every other line of that look
## has no mark slot at all - an inverted condition's cross leads its words instead - so its object
## stands at the lane's own padding.
const STRIP_MARK_CELL := 16.0
const STRIP_MARK_ADVANCE := 17.0


## How far a condition line's mark pushes the rest of the line right, in the look that nests by lines:
## STRIP_MARK_ADVANCE for a trigger's arrow, 0 for any other mark; -1.0 when this span is not such a
## mark (or the look is another), so the caller keeps the badge column rule it always had.
static func strip_mark_advance(span: EventSheetSemanticSpan, event_style: EventSheetEventStyle) -> float:
	if span == null or event_style == null or not event_style.sub_event_strips \
			or not (span.metadata is Dictionary):
		return -1.0
	var metadata: Dictionary = span.metadata as Dictionary
	if not bool(metadata.get("badge", false)) or bool(metadata.get("badge_natural_width", false)) \
			or metadata.get("badge_icon") is Texture2D:
		return -1.0
	if not str(metadata.get("badge_style", "")) in ["trigger", "negated"]:
		return -1.0
	return STRIP_MARK_ADVANCE if NativeRowMarks.kind_mark_for(metadata, span.text) == NativeRowMarks.KIND_MARK_TRIGGER else 0.0


## The chip kinds that sit AFTER a condition cell on its own line and must therefore be given room
## back out of it: a trigger's parameter chips, the ⟡ chip that names the pattern the event is, and the
## "match state" a switch says beside its trigger.
const TRAILING_CHIP_KINDS: PackedStringArray = ["trigger_payload", "pattern_chip", "match_head", "match_binding"]
## The condition-lane cells that fill what the chips after them leave, wrapping their words inside it.
const FILL_CONDITION_KINDS: PackedStringArray = ["condition", "trigger", "pick_filter", "match_pattern"]
## The least room a trailing chip is drawn in when it cannot have its own width: with less than this (or
## less than its own width, when that is smaller) it is left out rather than drawn as a sliver over the
## divider or the next cell.
const TRAILING_CHIP_MIN_ROOM := 36.0
## The chips whose words carry meaning (the values a trigger hands its handler, the names a match arm
## binds). They are never left out: when they cannot stand beside their cell they stand on a line of
## their own under it, and the row grows by that line.
const STACKED_CHIP_KINDS: PackedStringArray = ["trigger_payload", "match_binding"]
## Room a documentation comment's paragraph mark takes before its first line's words (an upper bound: the
## layout measures the mark itself, the count only has to never be narrower than what is drawn).
const COMMENT_MARK_ALLOWANCE := 26.0
## The most of the conditions lane the chips after a condition may take, under a theme that lets them
## yield (lane_chips_yield).
const LANE_CHIP_SHARE := 0.4
## The most of the conditions lane those chips may take under any other theme: they keep their full
## size until they would take more than this share, and give up their tail after that.
const LANE_CHIP_LIMIT := 0.45
## The small drawn marks of an event row (the comment note's lead width is read from there).
const NativeRowMarks := preload("res://addons/eventsheet/editor/interaction/native_row_marks.gd")


## Width the payload chips trailing a trigger cell need on one condition line. A condition/trigger cell
## otherwise fills the lane to its right edge, which left a chip after it drawn as a sliver at the
## divider - so the cell gives exactly this much back and the chips sit beside it at their own size.
## Called by the height metrics AND the layout pass, for the same reason condition_right_limit is:
## the reserved width and the drawn width must never disagree.
##
## `room` is the width from where the cell starts to the lane's right limit, when the caller knows it. The
## chips never take so much of it that the cell is left narrower than its own longest word and the object
## column in front of it: a name broken a letter to a line is worse than a payload chip left out.
func condition_trailing_width(row_data: EventRowData, line_index: int, font: Font, font_size: int,
		room: float = -1.0, column_override: float = -1.0) -> float:
	if row_data == null:
		return 0.0
	if condition_chips_stack(row_data, line_index, font, font_size, room, column_override):
		return 0.0
	return _chips_beside_width(row_data, line_index, font, font_size, room, column_override)


## What the chips after the cell of one condition line take when they stand beside it, never so much that
## the cell is left narrower than its own longest word. condition_trailing_width answers 0 instead when they
## stand under the cell.
func _chips_beside_width(row_data: EventRowData, line_index: int, font: Font, font_size: int,
		room: float, column_override: float) -> float:
	var total: float = 0.0
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if not TRAILING_CHIP_KINDS.has(str(metadata.get("kind", ""))):
			continue
		if int(metadata.get("line_index", 0)) != line_index:
			continue
		total += _viewport._row_builder._measure_span_width(span, span.text, font, font_size) + 2.0 \
			+ maxf(_viewport._get_span_gap(span), EventSheetPalette.SPAN_GAP)
	# A theme that lets the chips yield gives them at most two fifths of the lane, so the condition's
	# own words keep their room and a long chip is the half that is cut short. Every other theme still
	# caps them a little under half: a long pattern name beside a short lane otherwise took all of it,
	# and the trigger's own words were drawn as a column of single letters.
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	if total > 0.0:
		var share: float = LANE_CHIP_SHARE if event_style != null and event_style.lane_chips_yield else LANE_CHIP_LIMIT
		total = minf(total, _viewport.lane_width_for("condition", row_data.indent) * share)
		if room >= 0.0:
			total = minf(total, maxf(room - _cell_floor_width(row_data, line_index, font, font_size, column_override), 0.0))
	return total


## True when the meaningful chips of one condition line cannot stand beside their cell without leaving it
## narrower than its longest word: they then stand on a line of their own under it. Asked by the height
## metrics and the layout pass alike, with the same room, so the line is reserved where it is drawn.
func condition_chips_stack(row_data: EventRowData, line_index: int, font: Font, font_size: int,
		room: float, column_override: float) -> bool:
	if row_data == null or room < 0.0:
		return false
	var natural: float = 0.0
	var others: float = 0.0
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		var kind: String = str(metadata.get("kind", ""))
		if not TRAILING_CHIP_KINDS.has(kind) or int(metadata.get("line_index", 0)) != line_index:
			continue
		var width: float = _viewport._row_builder._measure_span_width(span, span.text, font, font_size) + 2.0 \
			+ maxf(_viewport._get_span_gap(span), EventSheetPalette.SPAN_GAP)
		if STACKED_CHIP_KINDS.has(kind):
			natural += width
		else:
			others += width
	if natural <= 0.0:
		return false
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var share: float = LANE_CHIP_SHARE if event_style != null and event_style.lane_chips_yield else LANE_CHIP_LIMIT
	var beside: float = minf(natural + others, _viewport.lane_width_for("condition", row_data.indent) * share)
	beside = minf(beside, maxf(room - _cell_floor_width(row_data, line_index, font, font_size, column_override), 0.0))
	if natural + others > beside:
		return true
	# They fit beside the cell, but a sentence that has to wrap to leave them room reads broken: the chip
	# lands in the middle of it ("event [other]" and "is text" on the next line). Meaningful chips stand
	# after the whole sentence or not at all, so a sentence that wraps puts them on a line under it.
	var cell: EventSheetSemanticSpan = _fill_cell_of_line(row_data, line_index)
	if cell == null:
		return false
	var cell_metadata: Dictionary = cell.metadata as Dictionary
	var cell_width: float = maxf(room - _chips_beside_width(row_data, line_index, font, font_size, room, column_override), _viewport.MIN_SPAN_WIDTH)
	return _fill_cell_line_count(cell, cell_metadata, cell_width + 2.0, font, font_size, column_override) > 1


## The fill cell of one condition line (the first one), or null when the line has none.
func _fill_cell_of_line(row_data: EventRowData, line_index: int) -> EventSheetSemanticSpan:
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if FILL_CONDITION_KINDS.has(str(metadata.get("kind", ""))) and int(metadata.get("line_index", 0)) == line_index \
				and not bool(metadata.get("badge", false)):
			return span
	return null


## The narrowest the fill cell of one condition line may be left: its longest word plus everything the
## renderer puts in front of the words (the object column and the cell's padding).
func _cell_floor_width(row_data: EventRowData, line_index: int, font: Font, font_size: int, column_override: float) -> float:
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if not FILL_CONDITION_KINDS.has(str(metadata.get("kind", ""))) or int(metadata.get("line_index", 0)) != line_index:
			continue
		var widest: float = 0.0
		for word: String in span.text.split(" ", false):
			widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
		# What stands in front of the words is what a very wide cell takes off its own width.
		var wide: float = 10000.0
		return widest + (wide - _fill_text_wrap_width(metadata, wide, font, font_size, column_override))
	return 0.0


## How far right a CONDITION-lane cell may reach: the lane divider, minus its padding. ONE function,
## called by the height metrics AND the layout pass, so the reserved width and the drawn width can
## never disagree.
static func condition_right_limit(_row_data: EventRowData, _width: float, lane_divider_x: float,
		condition_lane_padding: float) -> float:
	return lane_divider_x - condition_lane_padding


## Visual lines one condition/action FILL cell needs at its cell rect width. Plain text wraps
## on TextServer breaks (wrapped_line_count); styled cells wrap on the shared greedy break
## points, so this count always equals the number of lines the renderer will actually draw.
func _fill_cell_line_count(span: EventSheetSemanticSpan, metadata: Dictionary, cell_rect_width: float, font: Font, font_size: int, column_override: float = -1.0) -> int:
	var wrap_width: float = _fill_text_wrap_width(metadata, cell_rect_width, font, font_size, column_override)
	if (metadata.get("bbcode_segments", []) as Array).is_empty():
		return wrapped_line_count(span.text, wrap_width, font, font_size)
	return wrap_break_points(segments_plain_text(metadata, span.text), wrap_width, font, font_size).size()


## The words a styled cell is DRAWN as: its segments run together, markup tags gone. The break
## offsets the renderer slices the segment run at are offsets into THIS text, so the wrapping has to
## be counted on it too - counted on the typed text (`[b]Name[/b] - words`) every break landed a few
## letters late for each tag before it, and a long note split inside a word.
static func segments_plain_text(metadata: Dictionary, fallback: String) -> String:
	var segments: Array = metadata.get("bbcode_segments", [])
	if segments.is_empty():
		return fallback
	var plain: String = ""
	for segment: Variant in segments:
		plain += str((segment as Dictionary).get("text", ""))
	return plain


## The width the renderer actually wraps a fill cell's TEXT inside: the cell rect minus the
## chip padding and the leading object icon/label column the renderer advances past before
## drawing text. Must mirror the renderer's text_x/right_padding math or the counted lines
## and the drawn lines drift apart. `column_override` is the per-span aligned column width
## (see object_column_override); -1.0 falls back to the style's base column.
func _fill_text_wrap_width(metadata: Dictionary, cell_rect_width: float, font: Font, font_size: int, column_override: float = -1.0) -> float:
	var is_chip: bool = bool(metadata.get("chip", false))
	var pad: float = float(metadata.get("padding_x", 0.0)) if is_chip else 0.0
	var trail: float = pad if is_chip else 2.0
	var lead: float = pad
	if metadata.get("object_icon") is Texture2D:
		lead += EventSheetRowRenderer.object_icon_advance(_viewport._get_event_style())
	var object_label: String = EventSheetSystemWord.shown_object(str(metadata.get("object_label", "")))
	if not object_label.is_empty():
		var lane: String = str(metadata.get("lane", ""))
		var column: float = EventSheetRowRenderer.object_column_width_for(_viewport._get_event_style(), lane, _viewport.lane_width_for(lane, int(metadata.get("row_indent", 0))), _viewport.object_label_floor(lane))
		if column_override >= 0.0:
			lead += column_override
		elif column > 0.0:
			lead += column
		else:
			var draw_font_size: int = EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))
			lead += font.get_string_size(object_label + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
	return maxf(cell_rect_width - lead - trail, 1.0)


## The event-sheet sub-lane rule: within a lane, every cell's object-column SEPARATOR sits at the same
## absolute x, regardless of where that cell starts (a badge on the trigger line shifts its
## cell right; without this, its separator drifted a few px from the lines below - the
## "awkward and misaligned" middle). The shared boundary always reserves the object ICON slot
## (icon + label are ONE column, as an event sheet draws it), so an icon-bearing cell keeps its full
## label room and an iconless one simply gets a slightly wider label area at the same edge.
## Returns the column width THIS span must use so its boundary lands there, or -1.0 when the
## span has no label or the lane is in flow mode. Floored at 24px so a cell starting
## unusually far right never collapses its label to nothing.
func object_column_override(metadata: Dictionary, lane_origin_x: float, span_x: float) -> float:
	if str(metadata.get("object_label", "")).is_empty():
		return -1.0
	var lane: String = str(metadata.get("lane", ""))
	var column: float = EventSheetRowRenderer.object_column_width_for(_viewport._get_event_style(), lane, _viewport.lane_width_for(lane, int(metadata.get("row_indent", 0))), _viewport.object_label_floor(lane))
	if column <= 0.0:
		return -1.0
	var lead: float = float(metadata.get("padding_x", 0.0)) if bool(metadata.get("chip", false)) else 0.0
	if metadata.get("object_icon") is Texture2D:
		lead += EventSheetRowRenderer.object_icon_advance(_viewport._get_event_style())
	return maxf(lane_origin_x + EventSheetRowRenderer.object_icon_advance(_viewport._get_event_style()) + column - (span_x + lead), 24.0)


## Greedy word-wrap break points for STYLED (bbcode-segment) cells: character offsets where
## each visual line starts (first is always 0). The renderer slices the segment run at these
## exact offsets, so the counted lines and the drawn lines are the same by construction. A
## single word wider than the line hard-breaks mid-word rather than overflowing.
static func wrap_break_points(text: String, wrap_width: float, font: Font, font_size: int) -> PackedInt32Array:
	var starts := PackedInt32Array([0])
	if font == null or wrap_width <= 1.0 or text.strip_edges().is_empty():
		return starts
	var line_start: int = 0
	var last_break: int = -1
	var cursor: int = 0
	while cursor < text.length():
		var piece: String = text.substr(line_start, cursor - line_start + 1)
		if font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > wrap_width and cursor > line_start:
			line_start = last_break if last_break > line_start else cursor
			starts.append(line_start)
			cursor = line_start
			last_break = -1
			continue
		if text[cursor] == " ":
			last_break = cursor + 1
		cursor += 1
	return starts


## Total height of a comment row once each of its logical lines is wrapped to the row width.
## Mirrors the per-span wrapping done in the layout pass, so the reserved height always
## matches what is actually drawn (otherwise wrapped text would overlap the next row).
func _measure_comment_height(row_data: EventRowData) -> float:
	var line_height: float = _viewport._get_event_line_height(_viewport._get_font_size())
	if row_data.spans.is_empty():
		return float(maxi(row_data.line_count, 1)) * line_height
	var font: Font = _viewport._get_font()
	var font_size: int = _viewport._get_font_size()
	var canvas_width: float = _viewport._get_logical_canvas_width()
	# The same right edge the layout lays the note out to - the start of the right-anchored run,
	# which on a comment row is the echo of the line the row writes. Counted here too, or the
	# height reserved would be for wrapping the drawing never does.
	var wrap_right_edge: float = _viewport._layout_builder._flow_right_anchor(row_data,
		canvas_width - EventSheetPalette.ROW_HORIZONTAL_PADDING, canvas_width, font, font_size)
	var total_lines: int = 0
	for span in row_data.spans:
		# The note's own LINES decide its height. The paragraph mark a documentation row leads with
		# and the echo of the line it writes both ride line 0, so counting them would reserve a band
		# two rows tall for a one-line note.
		if not EventSheetViewportLayoutBuilder._is_comment_text_span(span):
			continue
		total_lines += _comment_span_line_count(span, _comment_span_wrap_width(row_data, span, wrap_right_edge), font, font_size)
	return float(maxi(total_lines, 1)) * line_height


## Where comment text begins on the row (logical/unzoomed px). Kept in sync with the comment
## branch of the layout pass so wrapping width, hit-testing, and drawing all agree.
func _comment_text_origin_x(indent: int) -> float:
	# Event-sheet banner: comment text starts at the row's left edge (no badge-column indent),
	# kept in sync with the comment branch of the layout pass (which now adds no indent either).
	# A note (comment_notes) leads with its grip and bubble, and its words start past them.
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var note_lead: float = NativeRowMarks.comment_note_lead_width() \
		if event_style != null and event_style.comment_notes else 0.0
	return (
		EventSheetPalette.ROW_HORIZONTAL_PADDING
		+ EventSheetPalette.GUTTER_WIDTH
		+ float(indent * _viewport.indent_width())
		+ 18.0
		+ note_lead
	)


## The pixel width comment text wraps inside: from the comment text origin to the row's right
## padding (the same right limit the layout clamps spans to). Floored at MIN_COMMENT_WRAP_WIDTH.
func _comment_wrap_width(indent: int, width: float, right_edge: float = -1.0) -> float:
	var right_limit: float = right_edge if right_edge >= 0.0 \
		else width - EventSheetPalette.ROW_HORIZONTAL_PADDING
	return max(right_limit - _comment_text_origin_x(indent) - 2.0, _viewport.MIN_COMMENT_WRAP_WIDTH)


## The width ONE text line of a comment wraps inside, which is what the painter wraps it at: a line
## after the first starts at the row's own left edge, while the first stands beside the note's grip
## and the paragraph mark. Counting every line at the first line's narrower width reserved a line
## the painter never drew (and, with the lines stacked at the wrong stride, the reverse). The first
## line is counted a little narrow on purpose - the mark's exact width is only known to the layout -
## so a line is never drawn onto more lines than were reserved.
func _comment_span_wrap_width(row_data: EventRowData, span: EventSheetSemanticSpan, right_edge: float) -> float:
	var metadata: Dictionary = span.metadata if span != null and span.metadata is Dictionary else {}
	var line_index: int = int(metadata.get("line_index", 0))
	var wrap_width: float = _comment_wrap_width(row_data.indent, _viewport._get_logical_canvas_width(), right_edge)
	if line_index > 0:
		var event_style: EventSheetEventStyle = _viewport._get_event_style()
		if event_style != null and event_style.comment_notes:
			wrap_width += NativeRowMarks.comment_note_lead_width()
	else:
		for lead: EventSheetSemanticSpan in row_data.spans:
			if EventSheetViewportLayoutBuilder._is_comment_text_span(lead):
				break
			var lead_metadata: Dictionary = lead.metadata if lead.metadata is Dictionary else {}
			if bool(lead_metadata.get("badge", false)) and not bool(lead_metadata.get("comment_note_lead", false)):
				wrap_width -= COMMENT_MARK_ALLOWANCE
	return maxf(wrap_width, _viewport.MIN_COMMENT_WRAP_WIDTH)


## How many visual lines one comment span occupies after wrapping. BBCode-styled lines are
## drawn as a single styled run (segment wrapping is not supported), so they stay one line.
func _comment_span_line_count(span: EventSheetSemanticSpan, wrap_width: float, font: Font, font_size: int) -> int:
	if span == null:
		return 1
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	if not (metadata.get("bbcode_segments", []) as Array).is_empty():
		return 1
	return wrapped_line_count(span.text, wrap_width, font, font_size)


## Word-wrapped visual line count for `text` inside `wrap_width` (logical px): the number of lines
## wrap_line_starts() finds, so the height a row reserves and the lines the painter stacks are one
## answer. Pure + static so it is unit-testable without a live viewport. >= 1 always.
static func wrapped_line_count(text: String, wrap_width: float, font: Font, font_size: int) -> int:
	return wrap_line_starts(text, wrap_width, font, font_size).size()


## The character offset each visual line of `text` starts at when it is wrapped inside `wrap_width`,
## on the TextServer's own word breaks (a word wider than the whole width is the one thing split
## inside). The first is always 0. This is the ONE wrapping of a plain cell or note: the count reads
## its size, and the painter draws each line at a full line height of its own from these offsets.
## (Measuring the wrapped block's pixel height and dividing by the font's height undercounted: the
## shaped lines are shorter than the font's nominal height, so a second line rounded away and the
## next row's text was drawn over it.)
static func wrap_line_starts(text: String, wrap_width: float, font: Font, font_size: int) -> PackedInt32Array:
	var starts := PackedInt32Array([0])
	if font == null or text.strip_edges().is_empty() or wrap_width <= 1.0:
		return starts
	# Text that fits on one line is the common case and needs no shaping beyond its width.
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= wrap_width:
		return starts
	var paragraph := TextParagraph.new()
	paragraph.width = wrap_width
	paragraph.break_flags = break_flags_for(text, wrap_width, font, font_size)
	paragraph.add_string(text, font, font_size)
	for line: int in range(1, paragraph.get_line_count()):
		starts.append(paragraph.get_line_range(line).x)
	return starts


## Cells break on WORDS, never inside one - "On Ready" wraps to "On / Ready", not "On Read / y".
## The grapheme flag is added only when a single word is itself wider than the whole cell, where
## breaking inside it is the one honest option left (a mid-word split beats text clipped past the
## lane). Measured and drawn with the SAME flags (the renderer calls this too), so the reserved
## height always matches what is painted.
static func break_flags_for(text: String, wrap_width: float, font: Font, font_size: int) -> int:
	if font == null or wrap_width <= 1.0:
		return TextServer.BREAK_WORD_BOUND
	for word: String in text.split(" ", false):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > wrap_width:
			return TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
	return TextServer.BREAK_WORD_BOUND


func row_top(index: int) -> float:
	if index < 0 or index >= _row_metrics.size():
		return float(index * _viewport.ROW_HEIGHT)
	return float(_row_metrics[index].get("top", float(index * _viewport.ROW_HEIGHT)))


func row_height(index: int) -> float:
	if index < 0 or index >= _row_metrics.size():
		return _viewport.row_height_floor()
	return float(_row_metrics[index].get("height", _viewport.row_height_floor()))


func row_index_at_y(y: float) -> int:
	return _row_index_at_y(_row_metrics, y)


## Resolves a vertical position to a row index. The small inter-block GAP between two events
## (dead space not covered by any row band, EVENT_BLOCK_GAP) belongs to the NEARER of them - its
## top half to the event above, its bottom half to the event below - so every pixel between two
## cards is part of one card and a press there can never clear the selection instead of moving it
## (the dead zone that let Delete fall through to the editor's scene tree). Above the first row and
## below the last there is no card, which is what leaves the canvas somewhere to start a box
## selection. Static + pure = testable.
static func _row_index_at_y(metrics: Array, y: float) -> int:
	if metrics.is_empty() or y < 0.0:
		return -1
	var previous_bottom: float = -1.0
	for index in range(metrics.size()):
		var top: float = float(metrics[index].get("top", 0.0))
		var height: float = float(metrics[index].get("height", EventSheetPalette.ROW_HEIGHT))
		if y < top:
			if previous_bottom < 0.0:
				return -1
			return index - 1 if y < (previous_bottom + top) * 0.5 else index
		if y < top + height:
			return index
		previous_bottom = top + height
	return -1


## Total height of all rows (top + height of the last metric), or 0 when there are no rows.
## Absorbs the inline `_row_metrics[last]` read `_update_canvas_min_size` used to do.
func total_height() -> float:
	if _row_metrics.is_empty():
		return 0.0
	var last_metric: Dictionary = _row_metrics[_row_metrics.size() - 1]
	return float(last_metric.get("top", 0.0)) + float(last_metric.get("height", _viewport.row_height_floor()))


func is_empty() -> bool:
	return _row_metrics.is_empty()


## The logical width the widest row needs to show every cell at its NATURAL (unstretched) size.
##
## The sheet's normal layout is width-DRIVEN: condition/action cells fill their lane, so no
## existing measurement answers "how wide does this content want to be". A figure has to know,
## because it sizes to its rows instead of filling a host - and the canvas floor it would
## otherwise inherit is 640 px, far wider than a picker panel or a side dock.
##
## Two lanes make this a solve rather than a sum. The divider sits at
## `gutter + max(minimum_conditions_lane_width, (W - gutter) * condition_lane_ratio)`, so a
## condition needing C px of lane and an action needing A px of lane each imply their own
## minimum W; the answer is the largest. Rows that are not two-lane events (comments, group
## bars, code blocks) contribute a flat right-edge requirement instead, and wrapping rows
## contribute nothing at all - they are content-height, not content-width.
func natural_content_width() -> float:
	var font: Font = _viewport._get_font()
	var font_size: int = _viewport._get_font_size()
	if font == null:
		return 0.0
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var probe_width: float = _viewport._get_logical_canvas_width()
	var condition_right: float = 0.0
	var action_width: float = 0.0
	var flat_right: float = 0.0
	for index in range(_viewport._flat_rows.size()):
		var row_data: EventRowData = _viewport._row_at(index)
		if row_data == null:
			continue
		# Comments, group bars and region fences fit whatever width they are given, so they never
		# ask for one (their echo drops out entirely below the code-echo width floor).
		if row_data.row_type in [
			EventRowData.RowType.COMMENT, EventRowData.RowType.GROUP, EventRowData.RowType.REGION
		]:
			continue
		var needs: Dictionary = _natural_lane_extents(row_data, probe_width, font, font_size)
		if row_data.row_type == EventRowData.RowType.EVENT:
			condition_right = maxf(condition_right, float(needs.get("condition_right", 0.0)))
			action_width = maxf(action_width, float(needs.get("action_width", 0.0)))
		else:
			flat_right = maxf(flat_right, maxf(float(needs.get("condition_right", 0.0)), float(needs.get("flat_right", 0.0))))
	var gutter: float = EventSheetPalette.GUTTER_WIDTH
	var ratio: float = clampf(event_style.condition_lane_ratio, 0.05, 0.95)
	var minimum_lane: float = float(event_style.minimum_conditions_lane_width)
	var required: float = flat_right
	# The condition lane: below its own minimum width any canvas serves, so only a condition
	# that overflows that minimum forces the canvas wider.
	var condition_lane_need: float = condition_right + float(event_style.condition_lane_padding) - gutter
	if condition_lane_need > minimum_lane:
		required = maxf(required, gutter + condition_lane_need / ratio)
	# The action lane: everything right of the divider, plus the divider itself.
	var action_lane_need: float = action_width + float(event_style.lane_divider_width) + float(event_style.action_lane_padding)
	if action_lane_need > 0.0:
		var proportional: float = gutter + action_lane_need / maxf(1.0 - ratio, 0.05)
		var clamped: float = gutter + minimum_lane + action_lane_need
		# Which arm of the divider's max() applies depends on the answer, so pick the arm whose
		# own precondition the answer satisfies.
		required = maxf(required, proportional if (proportional - gutter) * ratio >= minimum_lane else clamped)
	return maxf(required, 0.0)


## One row's natural extents: how far right its condition cells reach (absolute logical x), how
## wide its action cells are (lane-relative), and - for non-event rows, which are not lane-split -
## the plain right edge of its span run. Mirrors the cursor walk in event_line_extents(), but
## advances every cell by its MEASURED width instead of the lane share a fill cell would claim.
func _natural_lane_extents(row_data: EventRowData, width: float, font: Font, font_size: int) -> Dictionary:
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	var x: float = _viewport.event_lane_origin_x(row_data.indent)
	var lane_divider_x: float = _viewport.row_lane_divider_x(width, row_data.indent)
	var condition_lane_rect := Rect2(x, 0.0, maxf(lane_divider_x - x, 1.0), 1.0)
	var condition_x: float = _viewport._get_condition_track_start(row_data, x, condition_lane_rect)
	var badge_column: float = maxf(float(event_style.condition_badge_column_width), 0.0)
	var badge_gap: float = EventSheetPalette.SPAN_GAP if badge_column > 0.0 else 0.0
	var condition_text_start_x: float = condition_x + badge_column + badge_gap
	var condition_cursor: Dictionary = {}
	var action_cursor: Dictionary = {}
	var flat_cursor: Dictionary = {}
	var condition_right: float = 0.0
	var action_right: float = 0.0
	var flat_right: float = 0.0
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		# A right-aligned action chip rides the lane's right edge; it claims no run width.
		if bool(metadata.get("align_right", false)):
			continue
		var line: int = int(metadata.get("line_index", 0))
		var kind: String = str(metadata.get("kind", ""))
		var measured: float = _viewport._row_builder._measure_span_width(span, span.text, font, font_size)
		var gap: float = _viewport._get_span_gap(span)
		if row_data.row_type != EventRowData.RowType.EVENT:
			var flat_start: float = float(flat_cursor.get(line, x))
			flat_cursor[line] = flat_start + measured + 2.0 + gap
			flat_right = maxf(flat_right, flat_cursor[line])
			continue
		if _viewport._row_builder._resolve_span_lane(span) == "action":
			var action_start: float = float(action_cursor.get(line, 0.0))
			# A plain action cell FILLS its lane and wraps inside it, so its natural size is the
			# width at which it needs exactly one line - not the width of its text.
			var action_width_needed: float = measured
			if kind == "action" and not bool(metadata.get("natural_width", false)):
				action_width_needed = _fill_cell_natural_width(span, metadata, font, font_size, 0.0, action_start)
			action_cursor[line] = action_start + action_width_needed + 2.0 + gap
			action_right = maxf(action_right, action_cursor[line])
			continue
		if bool(metadata.get("badge", false)):
			var natural_badge: bool = bool(metadata.get("badge_natural_width", false))
			var badge_width: float = measured if natural_badge or badge_column <= 0.0 else badge_column
			var badge_start: float = float(condition_cursor.get(line, condition_x))
			condition_cursor[line] = badge_start + maxf(badge_width, _viewport.MIN_SPAN_WIDTH) + 2.0 + gap
			if not natural_badge and badge_column > 0.0:
				condition_cursor[line] = badge_start + badge_column + badge_gap
			var strip_advance: float = strip_mark_advance(span, event_style)
			if strip_advance >= 0.0:
				condition_cursor[line] = badge_start + strip_advance
		else:
			var text_start: float = float(condition_cursor.get(line, condition_text_start_x))
			var condition_width_needed: float = measured
			if kind in ["condition", "trigger"]:
				condition_width_needed = _fill_cell_natural_width(span, metadata, font, font_size, condition_text_start_x, text_start)
			condition_cursor[line] = text_start + maxf(condition_width_needed, _viewport.MIN_SPAN_WIDTH) + 2.0 + gap
		condition_right = maxf(condition_right, condition_cursor[line])
	return {"condition_right": condition_right, "action_width": action_right, "flat_right": flat_right}


## The cell-rect width one FILL cell needs to draw its text on a single line.
##
## A fill cell's own text is only part of it: the renderer advances past chip padding, an object
## icon and the aligned object-name column before the first character, and reserves a trailing
## margin. Those are exactly what _fill_text_wrap_width() subtracts, so this asks that function
## how much it subtracts (at an arbitrarily wide cell) rather than re-deriving the arithmetic -
## a second copy of it would drift from the renderer, and a fill cell that is one pixel short
## wraps to two lines, which is visible as a whole extra row of height.
func _fill_cell_natural_width(span: EventSheetSemanticSpan, metadata: Dictionary, font: Font, font_size: int, lane_origin_x: float, span_x: float) -> float:
	const PROBE_CELL_WIDTH := 100000.0
	var column: float = object_column_override(metadata, lane_origin_x, span_x)
	var chrome: float = PROBE_CELL_WIDTH - _fill_text_wrap_width(metadata, PROBE_CELL_WIDTH, font, font_size, column)
	var draw_font_size: int = EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))
	var text_width: float = font.get_string_size(span.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
	# One pixel of slack: the wrap test is a strict comparison, so an exact fit can still break.
	return text_width + chrome + 1.0


## The logical canvas width the metrics were last rebuilt at (the resize guard compares against this).
func metrics_width() -> float:
	return _metrics_canvas_width
