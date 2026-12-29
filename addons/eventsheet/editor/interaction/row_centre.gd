# Where the sheet scrolls to when something leads to a row (Find, a bookmark, Go to, an undo): a row
# already on screen stays where it is, and any other lands in the middle, as Godot's script editor does
# with a line it is sent to. Arrow keys and typing keep the viewport's edge rule.
# Also where a tab switched to gets its scroll place back, and where a zoom by the wheel keeps the row under
# the pointer. Loaded by path when first needed.
extends RefCounted


## The scroll position that shows a row, given the one the view is at.
static func offset(top: int, height: int, scroll: int, view_height: int) -> int:
	if top >= scroll and top + height <= scroll + view_height:
		return scroll
	if height >= view_height:
		return top
	return maxi(0, top - int((view_height - height) / 2.0))


## Scrolls `view` (an EventSheetViewport) to the flat row at `index`. A row the reader is adding, naming or
## typing into (`typing`) keeps the edge rule instead: the view moves just far enough to show it.
static func bring(view: Control, index: int, typing: bool = false) -> void:
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null or index < 0:
		return
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var top: int = int(round(metrics.call("row_top", index) * zoom))
	var view_height: int = int(view.call("_get_viewport_height"))
	var wanted: int = 0
	if typing:
		var bottom: int = int(round((metrics.call("row_top", index) + metrics.call("row_height", index)) * zoom))
		wanted = top if top < scroll.scroll_vertical else maxi(scroll.scroll_vertical, bottom - view_height)
	else:
		wanted = offset(top, int(round(metrics.call("row_height", index) * zoom)), scroll.scroll_vertical, view_height)
	if wanted == scroll.scroll_vertical:
		return
	scroll.scroll_vertical = wanted
	# Rows just unfolded or brought back are not in the scroll range until a later layout pass.
	if scroll.is_inside_tree():
		_settle.bind(scroll, wanted).call_deferred()


## Runs after the canvas has told its new height: lays the scroll range out again, then scrolls.
static func _settle(scroll: ScrollContainer, wanted: int) -> void:
	scroll.queue_sort()
	scroll.set_deferred("scroll_vertical", wanted)


## Zooms `view` to `factor` with what is under `pointer` staying there. `pointer` is in canvas pixels, as the
## mouse event gives it; a negative one names no point, and the view keeps its scroll position.
static func zoom_to(view: Control, factor: float, pointer: Vector2) -> void:
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null or pointer.x < 0.0 or pointer.y < 0.0 or is_equal_approx(factor, view.get("_zoom_factor")):
		view.call("set_zoom_factor", factor)
		return
	# The pointer in the window, from where the canvas stands now: after a first notch in one frame the scroll
	# position has moved on and the canvas has not yet.
	var panel: StyleBox = scroll.get_theme_stylebox("panel")
	var kept: Dictionary = left_at(view, pointer + view.position - (panel.get_offset() if panel != null else Vector2.ZERO))
	view.call("set_zoom_factor", factor)
	place(view, kept)


## Where the reader is in the sheet, as the row at a point of the view (its top left corner unless `at` names
## another) and how far into the row that point is. A pixel would not do: a zoom changes how the rows wrap, so
## the same pixel is another row afterwards.
static func left_at(view: Control, at: Vector2 = Vector2.ZERO) -> Dictionary:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var y: float = (float(view.call("get_scroll_offset")) + at.y) / zoom
	var row: int = maxi(0, metrics.call("row_index_at_y", y))
	return {"row": row, "into": y - float(metrics.call("row_top", row)), "height": metrics.call("row_height", row),
		"across": (float(view.call("get_horizontal_scroll")) + at.x) / zoom, "at": at}


## Gives the view's scroll area its final width now, after the minimap beside it came or went, or the rows wrap
## anew after a place is put back. The code panel and the split view each put a container of their own around
## the scroll area, so every one from the minimap's row down to it is laid out, the outer first.
static func settle_width(view: Control) -> void:
	var around: Array[Container] = []
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	var next: Container = scroll.get_parent() as Container if scroll != null else null
	while next != null:
		around.push_front(next)
		next = null if next.name == &"EventSheetCanvasRow" else next.get_parent() as Container
	for container: Container in around:
		container.notification(Container.NOTIFICATION_SORT_CHILDREN)


## Lays the scroll range out for the sheet a tab switch just seated, then puts back the place `kept` there
## by left_at (empty for a first reading, which only gets the layout). The container sizes its bars from the
## content size it last measured, and the sort the canvas queues can run before that measuring, leaving the
## previous sheet's range. So both are asked for here, in order, before anything is drawn.
static func place(view: Control, kept: Dictionary) -> void:
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null:
		return
	_stop_following(scroll.get_instance_id())
	if not kept.is_empty():
		_measure_above(view, kept)
	scroll.get_minimum_size()
	scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)
	if kept.is_empty():
		return
	var at: Vector2 = kept["at"]
	scroll.scroll_horizontal = int(round(float(kept["across"]) * float(view.get("_zoom_factor")) - at.x))
	var wanted: int = maxi(0, _pixel_of(view, kept) - int(round(at.y)))
	scroll.scroll_vertical = wanted
	if scroll.scroll_vertical >= wanted:
		return
	# The view can be taller now than it will be drawn: the lines under the sheet for the selected row show
	# only after this. The place is asked for again as the range grows, until the frame is drawn.
	scroll.get_v_scroll_bar().changed.connect(_follow.bind(scroll, wanted, {"at": scroll.scroll_vertical}))
	RenderingServer.frame_pre_draw.connect(_stop_following.bind(scroll.get_instance_id()), CONNECT_ONE_SHOT)


## Builds the rows the view will show above a place left_at kept. A row not yet drawn has only an estimated
## height, and the draw that measures it would move everything under it, the kept row too.
static func _measure_above(view: Control, kept: Dictionary) -> void:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var row: int = mini(kept["row"], (view.get("_flat_rows") as Array).size() - 1)
	var top: float = float(_pixel_of(view, kept) - (kept["at"] as Vector2).y) / float(view.get("_zoom_factor"))
	var first: int = maxi(0, metrics.call("row_index_at_y", maxf(top, 0.0)))
	if bool((metrics.call("settle_built_rows", first, row) as Dictionary)["changed"]):
		(view.get("_layout_cache") as RefCounted).call("clear")
		view.call("_update_canvas_min_size")


## The pixel, on the canvas, of a place left_at kept, in the rows as they are laid out now.
static func _pixel_of(view: Control, kept: Dictionary) -> int:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var row: int = mini(kept["row"], (view.get("_flat_rows") as Array).size() - 1)
	var into: float = kept["into"]
	# Inside a row the share of it is kept, as the row may wrap to another height. The gaps between do not wrap,
	# so a point in the one under the row stays as far below the row's new foot.
	if into > float(kept["height"]):
		into += float(metrics.call("row_height", row)) - float(kept["height"])
	elif into > 0.0:
		into *= float(metrics.call("row_height", row)) / float(kept["height"])
	return int(round((float(metrics.call("row_top", row)) + into) * float(view.get("_zoom_factor"))))


## The scroll range changed before the first frame of a tab switched to. Leaves a view that has been
## scrolled to somewhere else since (a Go to that switched the tab) alone.
static func _follow(scroll: ScrollContainer, wanted: int, placed: Dictionary) -> void:
	if scroll.scroll_vertical == int(placed["at"]):
		scroll.scroll_vertical = wanted
		placed["at"] = scroll.scroll_vertical


static func _stop_following(scroll_id: int) -> void:
	var scroll: ScrollContainer = instance_from_id(scroll_id) as ScrollContainer
	if scroll != null and scroll.get_v_scroll_bar().changed.is_connected(_follow):
		scroll.get_v_scroll_bar().changed.disconnect(_follow)
	if RenderingServer.frame_pre_draw.is_connected(_stop_following):
		RenderingServer.frame_pre_draw.disconnect(_stop_following)


## Shows the row backing `resource` without selecting it, unfolding what hides it. Null when the sheet
## draws no row for it.
static func show(view: Control, resource: Resource) -> EventRowData:
	if resource == null:
		return null
	for attempt: int in 2:
		var rows: Array = view.get("_flat_rows")
		for index: int in rows.size():
			var row: EventRowData = view.call("_row_at", index)
			if row != null and row.source_resource == resource:
				bring(view, index)
				return row
		var unfolded: bool = false
		for root: EventRowData in view.get("_root_rows"):
			unfolded = bool(view.call("_unfold_path_to", root, resource)) or unfolded
		if not unfolded:
			return null
		view.call("_refresh_rows")
	return null
