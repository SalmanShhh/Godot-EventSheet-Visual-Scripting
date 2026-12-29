# Where the sheet scrolls to when something leads to a row (Find, a bookmark, Go to, an undo): a row
# already on screen stays where it is, and any other lands in the middle, as Godot's script editor does
# with a line it is sent to. Arrow keys and typing keep the viewport's edge rule.
# Also where a tab switched to gets its scroll place back, where a zoom by the wheel keeps the row under
# the pointer, and where an edit, which builds every row again, leaves the row at the top of the view there, or
# the first one below it that stayed when that row went or was moved.
# Loaded by path when first needed.
extends RefCounted

## The view's meta naming the sheet its rows were built from.
const ROWS_OF: StringName = &"rows_built_from"
## The view's meta keeping a place while its file, read again, still shows as code: {kept, scroll}.
const WAITS: StringName = &"place_waits"

## What a rebuild names anew in a row's uid: instance ids, and the ids an event gets when its file is read again.
## Made when first asked for: the editor does not run the initial values of a script that is no tool.
static var _passing_ids: RegEx = null

## The saved variables of each row class, listed once.
static var _saved_names: Dictionary = {}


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


## Builds the rows of the sheet in front of `dock`, at the place the tab was left at: the one its reading `kept`,
## or, for a tab that did not just come forward, the one the view is at.
static func seat(dock: Control, kept: Dictionary, came_forward: bool) -> void:
	var view: Control = dock.get("_viewport")
	view.call("set_sheet", dock.get("_current_sheet"))
	var left: Dictionary = {} if came_forward else left_at(view)
	dock.call("_apply_minimap_pref")
	settle_width(view)
	view.call("_update_canvas_min_size")
	place(view, left if kept.is_empty() else followed(view, kept["left_at"], kept["flat_rows"]))


## Lays the scroll range out for the sheet a tab switch just seated, then puts back the place `kept` there
## by left_at (empty for a first reading, which only gets the layout). The container sizes its bars from the
## content size it last measured, and the sort the canvas queues can run before that measuring, leaving the
## previous sheet's range. So both are asked for here, in order, before anything is drawn.
static func place(view: Control, kept: Dictionary) -> void:
	view.set_meta(ROWS_OF, view.get("_sheet"))
	var scroll: ScrollContainer = view.call("_get_scroll_container")
	if scroll == null:
		return
	_stop_following(scroll.get_instance_id())
	if not kept.is_empty():
		_measure_in_view(view, kept)
	scroll.get_minimum_size()
	scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)
	if kept.is_empty():
		return
	var at: Vector2 = kept["at"]
	scroll.scroll_horizontal = int(round(float(kept["across"]) * float(view.get("_zoom_factor")) - at.x))
	var wanted: int = maxi(0, _pixel_of(view, kept) - int(round(at.y)))
	if view.has_meta(WAITS):
		(view.get_meta(WAITS) as Dictionary)["scroll"] = wanted
	scroll.scroll_vertical = wanted
	if scroll.scroll_vertical >= wanted:
		return
	# The view can be taller now than it will be drawn: the lines under the sheet for the selected row show
	# only after this. The place is asked for again as the range grows, until the frame is drawn.
	scroll.get_v_scroll_bar().changed.connect(_follow.bind(scroll, wanted, {"at": scroll.scroll_vertical}))
	RenderingServer.frame_pre_draw.connect(_stop_following.bind(scroll.get_instance_id()), CONNECT_ONE_SHOT)


## Builds the rows the view will show at a place left_at kept. A row not yet drawn has only an estimated
## height, and the draw that measures it would move everything under it, the kept row too, or leave the sheet
## too short to scroll there. More rows can come into view as others turn out lower, so it looks again.
static func _measure_in_view(view: Control, kept: Dictionary) -> void:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var height: float = float(view.call("_get_viewport_height")) / zoom
	var row: int = mini(kept["row"], (view.get("_flat_rows") as Array).size() - 1)
	if row < 0:
		return
	var changed: bool = false
	for turn: int in 4:
		var top: float = (float(_pixel_of(view, kept)) - (kept["at"] as Vector2).y) / zoom
		var rows: Vector2i = view.call("visible_rows_at", maxf(minf(top, float(metrics.call("total_height")) - height), 0.0), height)
		if not bool((metrics.call("settle_built_rows", rows.x, maxi(rows.y, row)) as Dictionary)["changed"]):
			break
		changed = true
	if changed:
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


## Before `view` builds its rows again: the place left_at names and the rows it is a place in. Empty when there
## is none to keep: a figure, a view at its top or outside the tree, where nothing is laid out, and rows built
## from another sheet than the one it holds now.
static func leave(view: Control) -> Dictionary:
	if not view.is_inside_tree() or view.get("figure_mode") or int(view.call("get_scroll_offset")) <= 0 or (view.get("_flat_rows") as Array).is_empty() \
			or not view.has_meta(ROWS_OF) or not _one_file(view.get_meta(ROWS_OF), view.get("_sheet")):
		return {}
	var waiting: Dictionary = view.get_meta(WAITS, {})
	view.remove_meta(WAITS)
	if not waiting.is_empty():
		# The code can be too short to scroll that far, and the view is then at its foot.
		var bar: VScrollBar = (view.call("_get_scroll_container") as ScrollContainer).get_v_scroll_bar()
		if absi(mini(int(waiting["scroll"]), int(bar.max_value - bar.page)) - int(view.call("get_scroll_offset"))) <= 2:
			return waiting["kept"]
	var kept: Dictionary = left_at(view)
	kept["rows"] = (view.get("_flat_rows") as Array).duplicate()
	# How far below the view's top each row in view starts.
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var zoom: float = view.get("_zoom_factor")
	var top: float = float(view.call("get_scroll_offset")) / zoom
	var starts: PackedFloat32Array = []
	for row: int in range(kept["row"], (view.call("visible_rows_at", top, float(view.call("_get_viewport_height")) / zoom) as Vector2i).y + 1):
		starts.append(float(metrics.call("row_top", row)) - top)
	kept["starts"] = starts
	return kept


## After it: puts back what leave() answered. With `nearest` false a row that is gone leaves the scroll position
## as it is.
static func come_back(view: Control, kept: Dictionary, nearest: bool = true) -> void:
	view.set_meta(ROWS_OF, view.get("_sheet"))
	if kept.is_empty() or (view.get("_flat_rows") as Array).is_empty():
		return
	var place_now: Dictionary = followed(view, kept, kept["rows"])
	if place_now.has("as_code"):
		view.set_meta(WAITS, {"kept": kept, "scroll": 0})
	elif nearest and (place_now.has("gone") or place_now["row"] != kept["row"]):
		place_now.merge(_stayed(kept, view.get("_flat_rows")), true)
	if nearest or not place_now.has("gone"):
		place(view, place_now)


## The views' rows belong to the tab that was left: the next sheet they are given is another one.
static func forget(views: Array) -> void:
	for view: Control in views:
		if view != null:
			view.remove_meta(ROWS_OF)
			view.remove_meta(WAITS)


## An edit hands the view a copy of its sheet, which is told by its file. One not saved yet has none.
static func _one_file(was: Object, now: Object) -> bool:
	if was == null or now == null:
		return false
	var files: PackedStringArray = []
	for sheet: Object in [was, now]:
		files.append(str(sheet.get("external_source_path")) if not str(sheet.get("external_source_path")).is_empty() \
			else (sheet as Resource).resource_path)
	return was == now or files[0].is_empty() or files[1].is_empty() or files[0] == files[1]


## `kept`, a place in the rows `old`, as a place in the rows the view has now: in the same row, or at the top
## of the nearest one above it when it is `gone`.
static func followed(view: Control, kept: Dictionary, old: Array) -> Dictionary:
	var row: int = kept["row"]
	if row >= old.size():
		return kept
	var found: Vector2i = _row_now(old, row, view.get("_flat_rows"))
	var now: Dictionary = kept.duplicate()
	now["row"] = found.x
	if found.y != 1:
		# A pixel into the row, as rounding could show the last of the row before it.
		now.merge({"into": 1.0, "height": (view.get("_row_metrics_helper") as RefCounted).call("row_height", found.x), "gone": true}, true)
		if found.y == 2:
			now["as_code"] = true
	return now


## The first row in view that is still there and that no named row has changed sides with, as the part of a place to
## put in for the row at the top. Empty when that is the top row itself or when there is none.
static func _stayed(kept: Dictionary, new: Array) -> Dictionary:
	var old: Array = kept["rows"]
	var starts: PackedFloat32Array = kept["starts"]
	var places: Dictionary = _places(new)
	var last_above: PackedInt32Array = []
	var last: int = -1
	for entry: Dictionary in old:
		last_above.append(last)
		last = maxi(last, places.get(_uid(entry), -1))
	var still: Dictionary = {}
	var first_below: int = new.size()
	for index: int in range(old.size() - 1, -1, -1):
		var now: int = places.get(_uid(old[index]), -1)
		if now >= 0:
			if now >= last_above[index] and now <= first_below:
				still[_uid(old[index])] = now
			first_below = mini(first_below, now)
	for offset_in_view: int in starts.size():
		var index: int = kept["row"] + offset_in_view
		if still.has(_uid(old[index])) or not places.has(_uid(old[index])):
			var found: Vector2i = _row_now(old, index, new, still)
			if found.y == 1 or found.y == 3:
				return {} if offset_in_view == 0 else {"row": found.x, "into": -starts[offset_in_view]}
	return {}


## The place of each named row, by its name.
static func _places(rows: Array) -> Dictionary:
	var places: Dictionary = {}
	for index: int in rows.size():
		if not _uid(rows[index]).is_empty() and not places.has(_uid(rows[index])):
			places[_uid(rows[index])] = index
	return places


## Where the row at `at` of the rows `old` stands in the rows `new`, as (index, 1), or (the nearest one above it
## that is left, 0), or (the code that holds it, 2), or (the function its code became, 3). An event, a group and a
## function keep their names over an edit and are looked up. A comment, or anything in a file read again, is
## found between the nearest two that did, by what it says; so is a row with no name, such as one that asks which
## of several values matches. `places` are the names to go by, all of them when it is empty.
static func _row_now(old: Array, at: int, new: Array, places: Dictionary = {}) -> Vector2i:
	if at < new.size() and not _uid(old[at]).is_empty() and _uid(old[at]) == _uid(new[at]):
		return Vector2i(at, 1)
	if places.is_empty():
		places = _places(new)
	if places.has(_uid(old[at])):
		return Vector2i(places[_uid(old[at])], 1)
	# The stretch between them, from the first row after the one to the one before the other, in both lists.
	var first: int = at
	while first > 0 and not places.has(_uid(old[first - 1])):
		first -= 1
	var first_now: int = places[_uid(old[first - 1])] + 1 if first > 0 else 0
	var end: int = at + 1
	while end < old.size() and int(places.get(_uid(old[end]), -1)) < first_now:
		end += 1
	var end_now: int = places[_uid(old[end])] if end < old.size() else new.size()
	# Less what is the same at both its ends.
	while first < end and first_now < end_now and _says(old[first]) == _says(new[first_now]):
		if first == at:
			return Vector2i(first_now, 1)
		first += 1
		first_now += 1
	while first < end and first_now < end_now and _says(old[end - 1]) == _says(new[end_now - 1]):
		end -= 1
		end_now -= 1
		if end == at:
			return Vector2i(end_now, 1)
	# Those that say what no other row there says: a gap between two functions cannot be told from the next gap.
	var said: Dictionary = {}
	for index: int in range(first_now, end_now):
		var says: String = _says(new[index])
		said[says] = -1 if said.has(says) else index
	var asked: Dictionary = {}
	for index: int in range(first, end):
		var says: String = _says(old[index])
		if asked.has(says) or said.get(says, -1) < 0:
			said.erase(says)
		asked[says] = true
	if said.has(_says(old[at])):
		return Vector2i(said[_says(old[at])], 1)
	# As many rows as before, and one of its kind in its place: it was changed where it stands.
	var same_place: int = first_now + at - first
	if end - first == end_now - first_now and _kind(old[at]) == _kind(new[same_place]):
		return Vector2i(same_place, 1)
	# A script read again shows its functions as code until its events are worked out: the one the row is in.
	for index: int in range(at, -1, -1):
		var function: String = _function_of(old[index])
		if function.is_empty():
			continue
		var was_code: bool = _source(old[index]) is RawCodeRow
		for index_now: int in new.size():
			if (_source(new[index_now]) is RawCodeRow) != was_code and _function_of(new[index_now]) == function:
				return Vector2i(index_now, (3 if index == at else 0) if was_code else 2)
		break
	for index: int in range(at - 1, first - 1, -1):
		if said.has(_says(old[index])):
			return Vector2i(said[_says(old[index])], 0)
	return Vector2i(maxi(first_now - 1, 0), 0)


## The function a row starts: a function's own row, an event with a trigger, or a function still shown as code.
static func _function_of(entry: Dictionary) -> String:
	var source: Resource = _source(entry)
	if source is EventFunction:
		return source.function_name
	if source is EventRow and not source.trigger_id.is_empty():
		return str(EventSheetTriggerResolver.resolve_trigger(source).get("function_name", ""))
	if source is RawCodeRow:
		var code: String = ("\n" + source.code).replace("\nstatic func ", "\nfunc ")
		return code.get_slice("\nfunc ", 1).get_slice("(", 0) if code.contains("\nfunc ") else ""
	return ""


static func _uid(entry: Dictionary) -> String:
	var row: EventRowData = entry.get("row")
	return row.row_uid if row != null else ""


static func _source(entry: Dictionary) -> Resource:
	var row: EventRowData = entry.get("row")
	return row.source_resource if row != null else null


static func _kind(entry: Dictionary) -> Variant:
	var source: Resource = _source(entry)
	return source.get_script() if source != null else null


## What a row is and says, in words that a copy of it or another reading of its file has too.
static func _says(entry: Dictionary) -> String:
	var row: EventRowData = entry.get("row")
	if row == null:
		return ""
	if _passing_ids == null:
		_passing_ids = RegEx.create_from_string("-?\\d{12,}|(?<![0-9a-z])[0-9a-f]{6}(?![0-9a-z])")
	return "%d %d %s %s" % [row.row_type, row.indent, _passing_ids.sub(row.row_uid, "", true), _words_of(row.source_resource)]


static func _words_of(value: Variant) -> String:
	if value is Array:
		var words: PackedStringArray = []
		for item: Variant in value:
			words.append(_words_of(item))
		return "[%s]" % ", ".join(words)
	if not (value is Resource):
		return str(value)
	var resource: Resource = value
	if resource.get_script() == null:
		return resource.resource_path
	var script: Script = resource.get_script()
	if not _saved_names.has(script):
		var names: PackedStringArray = []
		for property: Dictionary in script.get_script_property_list():
			# The rows under a row are rows of their own.
			if int(property["usage"]) & PROPERTY_USAGE_STORAGE != 0 \
					and not property["name"] in ["event_uid", "group_uid", "sub_events", "events", "rows"]:
				names.append(property["name"])
		_saved_names[script] = names
	var said: PackedStringArray = []
	for name: String in _saved_names[script]:
		said.append(_words_of(resource.get(name)))
	return " ".join(said)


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
## draws no row for it. The view stays as it is when a line of one of the rows `beside` it is in it.
static func show(view: Control, resource: Resource, beside: Array = []) -> EventRowData:
	if resource == null:
		return null
	for attempt: int in 2:
		var rows: Array = view.get("_flat_rows")
		for index: int in rows.size():
			var row: EventRowData = view.call("_row_at", index)
			if row != null and row.source_resource == resource:
				if not _shows_one_of(view, beside):
					bring(view, index)
				return row
		var unfolded: bool = false
		for root: EventRowData in view.get("_root_rows"):
			unfolded = bool(view.call("_unfold_path_to", root, resource)) or unfolded
		if not unfolded:
			return null
		view.call("_refresh_rows")
	return null


## After a drag or Alt+Up and Alt+Down: the view follows, by the edge rule, only when no moved row is left in it.
static func keep_selected(view: Control) -> void:
	if not _shows_one_of(view, selected(view)):
		view.call("ensure_selection_visible")


static func selected(view: Control) -> Array:
	return view.call("get_selected_rows").map(func(row: EventRowData) -> Resource: return row.source_resource)


static func _shows_one_of(view: Control, resources: Array) -> bool:
	var metrics: RefCounted = view.get("_row_metrics_helper")
	var from: float = float(view.call("get_scroll_offset")) / float(view.get("_zoom_factor"))
	var to: float = from + float(view.call("_get_viewport_height")) / float(view.get("_zoom_factor"))
	var rows: Array = view.get("_flat_rows")
	for index: int in rows.size() if not resources.is_empty() else 0:
		var top: float = metrics.call("row_top", index)
		var height: float = metrics.call("row_height", index)
		# A line of it is enough to know it by.
		if resources.has(_source(rows[index])) and minf(to, top + height) - maxf(from, top) >= minf(height, EventSheetPalette.ROW_HEIGHT):
			return true
	return false
