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


## Lays the scroll range out for the sheet a tab switch just seated, then puts back the place kept in
## `state` (empty for a first reading, which only gets the layout). The container sizes its bars from the
## content size it last measured, and the sort the canvas queues can run before that measuring, leaving the
## previous sheet's range. So both are asked for here, in order, before anything is drawn.
static func place(view: Control, state: Dictionary) -> void:
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null:
		return
	scroll.get_minimum_size()
	scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)
	if state.is_empty():
		return
	# A zoom changed on another tab moves the same row to another pixel.
	var scale: float = float(view.get("_zoom_factor")) / float(state.get("zoom", view.get("_zoom_factor")))
	scroll.scroll_vertical = int(round(int(state.get("scroll_vertical", 0)) * scale))
	scroll.scroll_horizontal = int(round(int(state.get("scroll_horizontal", 0)) * scale))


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
