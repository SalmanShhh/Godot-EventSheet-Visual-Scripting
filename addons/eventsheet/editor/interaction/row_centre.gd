# Where the sheet scrolls to when something leads to a row (Find, a bookmark, Go to, an undo): a row
# already on screen stays where it is, and any other lands in the middle, as Godot's script editor does
# with a line it is sent to. Arrow keys and typing keep the viewport's edge rule.
# Loaded by path when a row is first led to.
extends RefCounted


## The scroll position that shows a row, given the one the view is at.
static func offset(top: int, height: int, scroll: int, view_height: int) -> int:
	if top >= scroll and top + height <= scroll + view_height:
		return scroll
	if height >= view_height:
		return top
	return maxi(0, top - int((view_height - height) / 2.0))


## Scrolls `view` (an EventSheetViewport) to the flat row at `index`. A row the reader is typing into
## (`typing`, and then `index` is the selected row) keeps the edge rule instead.
static func bring(view: Control, index: int, typing: bool = false) -> void:
	if typing:
		view.call("ensure_selection_visible")
		return
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null or index < 0:
		return
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var wanted: int = offset(int(round(metrics.call("row_top", index) * zoom)), int(round(metrics.call("row_height", index) * zoom)),
		scroll.scroll_vertical, int(view.call("_get_viewport_height")))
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
