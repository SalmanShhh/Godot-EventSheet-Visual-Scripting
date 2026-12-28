# Where the sheet scrolls to when something leads to a row (Find, a bookmark, Go to, an undo): a row
# already on screen stays where it is, and any other lands in the middle, as Godot's script editor does
# with a line it is sent to. Arrow keys and typing keep the viewport's edge rule.
# Also where a tab switched to gets its scroll place back. Loaded by path when first needed.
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


## Where the reader is in the sheet, as the row at the top of the view and how far into it the view starts.
## A pixel would not do: a zoom changes how the rows wrap, so the same pixel is another row afterwards.
static func left_at(view: Control) -> Dictionary:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var y: float = float(view.call("get_scroll_offset")) / zoom
	var row: int = maxi(0, metrics.call("row_index_at_y", y))
	return {"row": row, "into": y - float(metrics.call("row_top", row)), "height": metrics.call("row_height", row),
		"across": float(view.call("get_horizontal_scroll")) / zoom}


## Lays the scroll range out for the sheet a tab switch just seated, then puts back the place `kept` there
## by left_at (empty for a first reading, which only gets the layout). The container sizes its bars from the
## content size it last measured, and the sort the canvas queues can run before that measuring, leaving the
## previous sheet's range. So both are asked for here, in order, before anything is drawn.
static func place(view: Control, kept: Dictionary) -> void:
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null:
		return
	_stop_following(scroll.get_instance_id())
	scroll.get_minimum_size()
	scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)
	if kept.is_empty():
		return
	scroll.scroll_horizontal = int(round(float(kept["across"]) * float(view.get("_zoom_factor"))))
	var wanted: int = _pixel_of(view, kept)
	scroll.scroll_vertical = wanted
	if scroll.scroll_vertical >= wanted:
		return
	# The view can be taller now than it will be drawn: the lines under the sheet for the selected row show
	# only after this. The place is asked for again as the range grows, until the frame is drawn.
	scroll.get_v_scroll_bar().changed.connect(_follow.bind(scroll, wanted, {"at": scroll.scroll_vertical}))
	RenderingServer.frame_pre_draw.connect(_stop_following.bind(scroll.get_instance_id()), CONNECT_ONE_SHOT)


## The scroll position of a place left_at kept, in the rows as they are laid out now.
static func _pixel_of(view: Control, kept: Dictionary) -> int:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var row: int = mini(kept["row"], (view.get("_flat_rows") as Array).size() - 1)
	var into: float = kept["into"]
	# Inside a row the share of it is kept, as the row may wrap to another height. The gaps between do not wrap.
	if into > 0.0 and into <= float(kept["height"]):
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
