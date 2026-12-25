# Godot EventSheets - "Optimise this sheet": what would change, before anything does.
#
# The optimiser is allowed to rewrite rows, so the whole of its trustworthiness is in this dialog:
# it shows the code a fix would write and it does not touch anything until the reader says so. Two
# shapes, one window:
#
#   ONE finding    the line now and after the fix, and what the row costs today.
#   THE BATCH      one list: every provably safe fix ticked, and the ones that change how the game
#                  runs, which open their row. One button applies the ticked ones as a SINGLE undo step.
#
# The line pairs are built by the compiler's own echo, never by a re-implementation, so the dialog
# cannot promise a line the compiler would not write.
@tool
class_name EventSheetOptimiseDialog
extends RefCounted

const PLAIN := preload("res://addons/eventsheet/editor/plain_form.gd")
## The width the window is laid out at, at 1x.
const WIDTH := 660.0
const TICK_COLUMN := 0
const WHAT_COLUMN := 1
const WHERE_COLUMN := 2

var _dock: Control = null
var _dialog: ConfirmationDialog = null
var _body: VBoxContainer = null
## The finding this window is currently about ({} while it is showing the batch), the list of the batch
## (null in the one-row form), its ticked rows in the order of the safe findings, and the code of the
## picked row.
var _finding: Dictionary = {}
var _tree: Tree = null
var _checks: Array[TreeItem] = []
var _safe: Array[Dictionary] = []
var _code: CodeEdit = null


func init(dock: Control) -> void:
	_dock = dock


## One finding, with its diff. Confirming applies exactly that fix, as its own undo step.
func confirm_one(finding: Dictionary) -> void:
	if finding.is_empty():
		return
	_finding = finding
	_safe = []
	_build()
	_dialog.title = EventSheetL10n.translate("Optimise Row")
	_fill_one(finding)
	EventSheetPopupUI.popup_fitted(_dialog)


## The whole sheet: the safe fixes ticked, and the ones that change how the game runs.
func open_batch() -> void:
	# A .gd opened as a preview holds only a skeleton of its rows; the findings are of the whole sheet.
	_dock._ace_apply._unlock_preview_for_edit()
	_finding = {}
	var found: Array[Dictionary] = _dock._optimiser.findings()
	_safe = EventSheetPerformanceFindings.safe(found)
	_build()
	_dialog.title = EventSheetL10n.translate("Optimise Sheet")
	_fill_batch(found)
	EventSheetPopupUI.popup_fitted(_dialog)
	if _tree != null and _tree.is_inside_tree():
		_tree.grab_focus.call_deferred()


func _build() -> void:
	if _dialog == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i.ZERO, _dock,
			EventSheetL10n.translate("Apply"), _on_confirmed, true)
		_dialog = parts["window"]
		_body = parts["box"]
		_body.custom_minimum_size.x = EventSheetPalette.scaled_f(WIDTH)
	for stale: Node in _body.get_children():
		_body.remove_child(stale)
		stale.queue_free()
	_tree = null
	_code = null
	_checks = []
	_dialog.get_ok_button().disabled = false


func _fill_one(finding: Dictionary) -> void:
	var lines: PackedStringArray = diff_lines(finding, _dock._current_sheet)
	var grid: GridContainer = PLAIN.grid(_body)
	var said: String = str(finding.get("message", "")) + "\n\n" + _explanation(finding)
	for pair: Array in [["Now", lines[0]], ["After", lines[1]]]:
		var box: CodeEdit = _code_box(str(pair[0]))
		box.text = str(pair[1])
		box.scroll_fit_content_height = true
		PLAIN.row(grid, str(pair[0]), box, said)
	var cost: String = cost_words(finding)
	if not cost.is_empty():
		_body.add_child(_muted(cost))


func _fill_batch(found: Array[Dictionary]) -> void:
	if found.is_empty():
		var nothing: Label = _muted(EventSheetL10n.translate(
			"Nothing in this sheet is spending a frame it did not have to. Run the game with the profiler and look again after the game has grown."))
		PLAIN.explain(nothing, EventSheetL10n.translate(
			"The optimiser reads the sheet, not the run: a sheet with no per-frame work earns no findings, whether or not a game has ever been run."))
		_body.add_child(nothing)
		_dialog.get_ok_button().disabled = true
		return
	_tree = EventSheetPopupUI.table(PackedStringArray(), 220.0)
	_tree.columns = 3
	PLAIN.tick_column(_tree)
	_tree.set_column_expand(WHERE_COLUMN, false)
	_tree.set_column_custom_minimum_width(WHERE_COLUMN, roundi(EventSheetPalette.scaled_f(130.0)))
	_tree.set_column_clip_content(WHAT_COLUMN, true)
	_tree.select_mode = Tree.SELECT_ROW
	_tree.accessibility_name = EventSheetL10n.translate("Findings")
	_body.add_child(_tree)
	var numbers: Dictionary = EventSheetViewport.event_numbers_for(
		(_dock._current_sheet as EventSheetResource).events, (_dock._current_sheet as EventSheetResource).functions)
	var root: TreeItem = _tree.create_item()
	if not _safe.is_empty():
		var head: TreeItem = _head(root, "Safe to apply together", EventSheetL10n.translate(
			"Every ticked fix keeps the game behaving exactly as it does now - only the emitted code changes. They apply as ONE undo step."))
		for finding: Dictionary in _safe:
			var item: TreeItem = _finding_row(head, finding, numbers)
			PLAIN.tick(item, true, true, title_of(finding))
			_checks.append(item)
	var timing: Array[Dictionary] = []
	for finding: Dictionary in found:
		if not bool(finding.get("safe", false)):
			timing.append(finding)
	if not timing.is_empty():
		var head: TreeItem = _head(root, "One at a time", EventSheetL10n.translate(
			"These change how the game runs, so each is decided on its own row. Double-click opens the row."))
		var open_says: String = EventSheetL10n.translate("Open the Row")
		for finding: Dictionary in timing:
			var item: TreeItem = _finding_row(head, finding, numbers)
			item.add_button(WHERE_COLUMN, EventSheetEditorIcons.icon("ExternalLink"), 0, false, open_says)
			item.set_button_description(WHERE_COLUMN, 0, open_says)
	_tree.item_edited.connect(_show_apply)
	_tree.item_selected.connect(_show_picked)
	_tree.item_activated.connect(func() -> void: _on_activated(_tree.get_selected()))
	_tree.button_clicked.connect(func(item: TreeItem, _column: int, _id: int, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			_open_row(item.get_metadata(TICK_COLUMN)))
	_tree.gui_input.connect(_on_tree_input)
	_code = _code_box("Code")
	_code.custom_minimum_size.y = EventSheetPalette.scaled_f(62.0)
	PLAIN.row(PLAIN.grid(_body), "Code", _code)
	root.get_first_child().get_first_child().select(WHAT_COLUMN)
	_show_picked()
	_show_apply()


func _head(root: TreeItem, words: String, tip: String) -> TreeItem:
	var head: TreeItem = _tree.create_item(root)
	PLAIN.wide_line(head, EventSheetL10n.translate(words))
	for column: int in 3:
		head.set_tooltip_text(column, EventSheetPopupUI.wrapped_tooltip(tip))
	var bold: Font = EventSheetPopupUI.editor_font("bold")
	if bold != null:
		head.set_custom_font(TICK_COLUMN, bold)
	head.set_selectable(WHERE_COLUMN, false)
	return head


## One finding's row: what it would do, and the event it is on. The whole reasoning is its tooltip.
func _finding_row(head: TreeItem, finding: Dictionary, numbers: Dictionary) -> TreeItem:
	var item: TreeItem = _tree.create_item(head)
	item.set_text(WHAT_COLUMN, title_of(finding))
	item.set_metadata(TICK_COLUMN, finding)
	var why: String = str(finding.get("message", "")) + "\n\n" + _explanation(finding)
	if not bool(finding.get("safe", false)):
		why += "\n\n" + _why_not_batched(finding)
	for column: int in 3:
		item.set_tooltip_text(column, EventSheetPopupUI.wrapped_tooltip(why))
	var event_row: EventRow = finding.get("event") as EventRow
	var number: int = 0 if event_row == null else int(numbers.get(event_row.get_instance_id(), 0))
	var view: Variant = _dock._active_view()
	if view != null and number > 0:
		number = view.display_event_number(number)
	if number > 0:
		item.set_text(WHERE_COLUMN, EventSheetL10n.translate("Event %d") % number)
		item.set_custom_color(WHERE_COLUMN, EventSheetPopupUI.muted_text_color())
	return item


func _show_picked() -> void:
	var item: TreeItem = _tree.get_selected()
	var finding: Variant = null if item == null else item.get_metadata(TICK_COLUMN)
	_code.text = str(diff_lines(finding, _dock._current_sheet)[1]) if finding is Dictionary else ""


## Apply is off when nothing is ticked.
func _show_apply() -> void:
	_dialog.get_ok_button().disabled = _ticked().is_empty()


func _ticked() -> Array[Dictionary]:
	var wanted: Array[Dictionary] = []
	for index: int in range(_checks.size()):
		if _checks[index].is_checked(TICK_COLUMN) and index < _safe.size():
			wanted.append(_safe[index])
	return wanted


## Enter or a double-click: a group folds, a finding that is decided on its own opens its row.
func _on_activated(item: TreeItem) -> void:
	if item == null or _fold(item):
		return
	var finding: Variant = item.get_metadata(TICK_COLUMN)
	if finding is Dictionary and not bool((finding as Dictionary).get("safe", false)):
		_open_row(finding)


func _fold(item: TreeItem) -> bool:
	if item == null or item.get_parent() != _tree.get_root():
		return false
	item.collapsed = not item.collapsed
	return true


## Space or Enter folds a group and flips a tick, whichever column was clicked last.
func _on_tree_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_select") or event.is_action_pressed("ui_accept")):
		return
	var item: TreeItem = _tree.get_selected()
	if _fold(item):
		_tree.accept_event()
	elif item != null and _checks.has(item):
		item.set_checked(TICK_COLUMN, not item.is_checked(TICK_COLUMN))
		_show_apply()
		_tree.accept_event()


## Closes the window on the row of a finding. Its fix button hangs under the row only while the costs
## are shown in the sheet, so a finding with a fix turns them on.
func _open_row(finding: Dictionary) -> void:
	var event_row: EventRow = finding.get("event") as EventRow
	var view: Variant = _dock._active_view()
	_dialog.hide()
	if event_row == null or view == null:
		return
	if not str(finding.get("fix", "")).is_empty() and not view.show_costs:
		view.show_costs = true
		view.rebuild_rows()
	view.reveal_resource(event_row)


func _code_box(named: String) -> CodeEdit:
	var box: CodeEdit = CodeEdit.new()
	box.editable = false
	PLAIN.let_tab_pass(box)
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.accessibility_name = EventSheetL10n.translate(named)
	var mono: Font = EventSheetPopupUI.editor_font("source")
	if mono != null:
		box.add_theme_font_override("font", mono)
	return box


func _muted(words: String) -> Label:
	var label: Label = Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = EventSheetPalette.scaled_f(WIDTH)
	label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	return label


func _on_confirmed() -> void:
	if not _finding.is_empty():
		_dock._optimiser.apply(_finding)
		_dock._refresh_after_edit()
		return
	var changed: int = _dock._optimiser.apply_findings(_ticked())
	if changed > 0:
		_dock._refresh_after_edit()
	_dock._set_status(EventSheetL10n.translate("%d row(s) optimised, as one undo step.") % changed
		if changed > 0 else EventSheetL10n.translate("Nothing was changed."), changed <= 0)


# ── What the dialog says (static and pure, so the suite reads every word of it) ─────────────
## The line this row compiles to now, and the line it would compile to after the fix - the pair the
## reader is being asked to approve. Both come from the compiler's own echo of the row.
## `sheet` is what the fix would be written into: the name a hoist lands on depends on what is
## already declared there, and a receipt showing a different name from the one that lands is not a
## receipt. Null is allowed - a caller with no sheet in hand gets the plain readable name.
static func diff_lines(finding: Dictionary, sheet: EventSheetResource = null) -> PackedStringArray:
	var event_row: EventRow = finding.get("event") as EventRow
	var lane: Array = []
	if event_row != null:
		lane = event_row.actions if str(finding.get("lane", "")) == "actions" else event_row.conditions
	var index: int = int(finding.get("index", -1))
	var now: String = ""
	if index >= 0 and index < lane.size() and lane[index] is Resource:
		now = EventSheetLightingFindings.compiled_line(lane[index] as Resource)
	match str(finding.get("fix", "")):
		EventSheetPerformanceFindings.FIX_HOIST:
			var path: String = str(finding.get("subject", ""))
			var name: String = EventSheetPerformanceFindings.remembered_name_in(sheet, path)
			return PackedStringArray([now, now.replace("get_node(\"%s\")" % path, name).replace("$%s" % path, name)])
		EventSheetPerformanceFindings.FIX_EVERY_N:
			return PackedStringArray([
				EventSheetL10n.translate("every frame"),
				"__every_… >= maxf(%s, 0.001)" % EventSheetPerformanceFindings.RECHECK_SECONDS])
	return PackedStringArray([now, now])


## What the last profiled run says this row costs, or "" when nothing has measured it. A finding on a
## row nobody has ever paid for reads differently from a finding on the row eating the frame, and the
## dialog is where that difference belongs.
static func cost_words(finding: Dictionary) -> String:
	var ms: float = float(finding.get("measured_ms", -1.0))
	if ms < 0.0:
		return EventSheetL10n.translate("No profiled run has measured this row, so there is no number beside it yet.")
	return EventSheetL10n.translate("The last profiled run measured %.2f ms a fire here.") % ms


## A finding in a few words, for its row in the list; the whole sentence is the row's tooltip.
static func title_of(finding: Dictionary) -> String:
	var subject: String = str(finding.get("subject", ""))
	match str(finding.get("kind", "")):
		EventSheetPerformanceFindings.KIND_CONSTANT_LOOKUP:
			return EventSheetL10n.translate("Find %s once, not every frame") % subject
		EventSheetPerformanceFindings.KIND_FULL_SCAN:
			return EventSheetL10n.translate("Look through the group less often")
		EventSheetPerformanceFindings.KIND_DISTANCE_ROOT:
			return EventSheetL10n.translate("Compare squared distances")
		EventSheetPerformanceFindings.KIND_HEAVY_LOOP:
			return EventSheetL10n.translate("Spread %s loop turns with Time Slicer") % subject
		EventSheetPerformanceFindings.KIND_SPAWN_CHURN:
			return EventSheetL10n.translate("Reuse copies with Object Pool")
		EventSheetPerformanceFindings.KIND_SAME_TEXT:
			return EventSheetL10n.translate("Set the text only when it changes")
	return str(finding.get("message", ""))


## Why a timing fix is not in the batch, in the words of what it would change.
static func _why_not_batched(finding: Dictionary) -> String:
	match str(finding.get("fix", "")):
		EventSheetPerformanceFindings.FIX_EVERY_N:
			return EventSheetL10n.translate("changes how often the row runs")
		EventSheetPerformanceFindings.FIX_TIME_SLICER, EventSheetPerformanceFindings.FIX_OBJECT_POOL:
			return EventSheetL10n.translate("adds a behaviour to the scene")
	return EventSheetL10n.translate("a decision about the game, not a line to rewrite")


static func _explanation(finding: Dictionary) -> String:
	if bool(finding.get("safe", false)):
		return EventSheetL10n.translate("The game behaves exactly as it does now - only the emitted line changes, and Ctrl+Z puts it back. The row keeps reading the way it reads.")
	return EventSheetL10n.translate("This one changes WHEN the work happens, so it is applied on its own and its effect is measured on the next profiled run.")
