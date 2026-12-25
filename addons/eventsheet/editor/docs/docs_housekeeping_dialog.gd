# Godot EventSheets - Tools > Docs Housekeeping: the documentation chores, with checkboxes.
#
# One window, one button, one report. The chores themselves live in doc_chores.gd and are the same
# ones the command line and the CI job run - this window is a door, and it deliberately knows
# nothing about how a manual page is written or what a drift check compares.
#
# WHAT IT REMEMBERS, and where. The ticked boxes are remembered per CHECKOUT, in this project's own
# generated state, so they survive closing the window and never show up as a change in version
# control. They are not shared with a team and are not meant to be: the thing a team shares is the
# CI file this window writes, which runs the chores on every push and is reviewed like any other
# file. A checkbox that produced a diff would be a checkbox nobody ticked.
#
# ONE REPORT, AT THE END. Not a line per chore as it goes: the interesting question is what the whole
# run found, and a panel that scrolls while you read it is a panel nobody reads. The report is the
# chores' own text, unchanged, so it can be pasted next to the terminal's output and compared.
#
# A row is a tick, the chore's name and a few muted words; the full sentence is the row's tooltip.
# After a run the words are the result, and Show Report opens the whole text.
#
# The CI file is not a chore: Tools > Write a CI Workflow asks for it on its own, and shows the exact
# file before writing it.
@tool
class_name EventSheetDocsHousekeepingDialog
extends AcceptDialog

## Where the ticked boxes are remembered. Inside .godot/ because that folder is already the project's
## own generated state and is already out of version control everywhere - a preference that produced
## a diff would be a preference nobody sets. That also means these ticks belong to this checkout and
## not to a team - what a team shares is the CI file this window writes, which is reviewed like any
## other file and runs the same chores on every push.
const SETTINGS_PATH := "res://.godot/eventsheets_housekeeping.cfg"
const SETTINGS_SECTION := "chores"

## What a project that has never opened this window runs: the manual, and the coverage-and-drift
## check that only reports. Nothing that exports a site, drafts prose or harvests the engine is on
## by default.
##
## THE MANUAL CHORE DOES WRITE FILES - a page per open sheet, under the project's docs folder - and
## that is why its checkbox spells that out in words before anybody presses Run. A first Run should
## surprise nobody, and what prevents the surprise is the sentence beside the tick, not a default
## that quietly does nothing: a window of chores whose default runs no chore teaches its reader that
## the button does not work.
const DEFAULT_CHORES: PackedStringArray = ["manual", "check"]

const CHECK_COLUMN := 0
const ABOUT_COLUMN := 1
## The order the rows stand in: the two that are ticked by default first. The run order is the chores' own.
const ROW_ORDER: PackedStringArray = ["manual", "check", "harvest", "engine_text", "drafts", "site", "keys"]

var _list: Tree = null
## Chore id -> its row.
var _rows: Dictionary = {}
var _run_button: Button = null
var _report_button: Button = null
var _report_window: AcceptDialog = null
var _report_text: String = ""
var _sheets_provider: Callable = Callable()


func _init() -> void:
	title = EventSheetL10n.translate("Docs Housekeeping")
	ok_button_text = EventSheetL10n.translate("Close")
	# A button added on the left goes before the ones already there: Show Report, Run, Close.
	_run_button = add_button(EventSheetL10n.translate("Run"), false)
	_run_button.pressed.connect(_on_run_pressed)
	_report_button = add_button(EventSheetL10n.translate("Show Report"), false)
	_report_button.pressed.connect(_show_report)
	_report_button.visible = false
	add_child(EventSheetPopupUI.margined(_build_body()))
	_load_ticked()


## `sheets_provider` answers {path: EventSheetResource} for whatever the editor has open, so the
## chores document the sheets the person can actually see as well as the ones on disk. Optional: a
## run with no provider documents the project's own sheets and says so.
func configure(sheets_provider: Callable) -> void:
	_sheets_provider = sheets_provider


func _build_body() -> Control:
	_list = EventSheetPopupUI.table(PackedStringArray(), 200.0)
	_list.columns = 2
	_list.select_mode = Tree.SELECT_SINGLE
	_list.custom_minimum_size.x = EventSheetPalette.scaled_f(600.0)
	for column: int in [CHECK_COLUMN, ABOUT_COLUMN]:
		_list.set_column_clip_content(column, true)
	var root: TreeItem = _list.create_item()
	for id: String in ROW_ORDER:
		var entry: Dictionary = EventSheetDocChores.chore(id)
		var item: TreeItem = _list.create_item(root)
		item.set_cell_mode(CHECK_COLUMN, TreeItem.CELL_MODE_CHECK)
		item.set_editable(CHECK_COLUMN, true)
		item.set_text(CHECK_COLUMN, str(entry.get("name", id)))
		item.set_text(ABOUT_COLUMN, str(entry.get("about", "")))
		item.set_custom_color(ABOUT_COLUMN, EventSheetPopupUI.muted_text_color())
		item.set_selectable(ABOUT_COLUMN, false)
		var full: String = EventSheetPopupUI.wrapped_tooltip(str(entry.get("note", "")))
		item.set_tooltip_text(CHECK_COLUMN, full)
		item.set_tooltip_text(ABOUT_COLUMN, full)
		item.set_description(CHECK_COLUMN, "%s. %s" % [entry.get("name", id), entry.get("note", "")])
		_rows[id] = item
	_list.item_edited.connect(_on_ticked)
	# Enter flips the tick, as a click does.
	_list.item_activated.connect(func() -> void:
		var item: TreeItem = _list.get_selected()
		if item != null:
			item.set_checked(CHECK_COLUMN, not item.is_checked(CHECK_COLUMN))
			_on_ticked())
	return _list


## Ticks or unticks a chore, as a click on its row does.
func set_ticked(id: String, on: bool) -> void:
	(_rows[id] as TreeItem).set_checked(CHECK_COLUMN, on)
	_on_ticked()


## The chores whose box is ticked, in the chores module's own order.
func ticked() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for id: String in EventSheetDocChores.CHORE_ORDER:
		var item: TreeItem = _rows.get(id) as TreeItem
		if item != null and item.is_checked(CHECK_COLUMN):
			ids.append(id)
	return ids


func _on_ticked() -> void:
	_allow_run()
	_save_ticked()


func _allow_run() -> void:
	_run_button.disabled = ticked().is_empty()
	_run_button.tooltip_text = EventSheetL10n.translate("Nothing is ticked.") if _run_button.disabled else ""


func _on_run_pressed() -> void:
	var ids: PackedStringArray = ticked()
	if ids.is_empty():
		return
	show_results(EventSheetDocChores.run(ids, {"sheets": _open_sheets()}))


## Puts each chore's result on its row and offers the whole report.
func show_results(report: Dictionary) -> void:
	for entry: Dictionary in report.get("ran", []):
		var item: TreeItem = _rows.get(str(entry.get("id", ""))) as TreeItem
		if item == null:
			continue
		var wants_look: bool = bool(entry.get("look", false)) or not bool(entry.get("ok", false))
		item.set_text(ABOUT_COLUMN, str(entry.get("said", "")))
		item.set_custom_color(ABOUT_COLUMN, EventSheetPopupUI.readable_on_panel(EventSheetPopupUI.tone_color(
			EventSheetPopupUI.TONE_WARNING if wants_look else EventSheetPopupUI.TONE_OK)))
	_report_text = EventSheetDocChores.report_text(report)
	_report_button.visible = true


func _show_report() -> void:
	if _report_window == null:
		_report_window = AcceptDialog.new()
		_report_window.title = EventSheetL10n.translate("Report")
		_report_window.ok_button_text = EventSheetL10n.translate("Close")
		var view: TextEdit = TextEdit.new()
		view.name = "ReportView"
		view.editable = false
		view.accessibility_name = EventSheetL10n.translate("Report")
		view.custom_minimum_size = EventSheetPalette.scaled_f(1.0) * Vector2(640.0, 360.0)
		_report_window.add_child(EventSheetPopupUI.margined(view))
		add_child(_report_window)
	(_report_window.find_child("ReportView", true, false) as TextEdit).text = _report_text
	EventSheetPopupUI.popup_fitted(_report_window)


func _open_sheets() -> Dictionary:
	if not _sheets_provider.is_valid():
		return {}
	var found: Variant = _sheets_provider.call()
	return found as Dictionary if found is Dictionary else {}


# ── The CI file ───────────────────────────────────────────────────────────────────────────────


## Tools > Write a CI Workflow: shows the file BEFORE writing it. A plugin that added a file to
## somebody's repository without showing it to them first would have taken a decision that is not its
## to take. `dock` keeps the window as a child and says in its status bar what became of it.
static func ask_workflow(dock: Node) -> ConfirmationDialog:
	var window: ConfirmationDialog = dock.get_node_or_null("EventSheetCiWorkflow") as ConfirmationDialog
	if window == null:
		window = workflow_window()
		window.confirmed.connect(func() -> void:
			var written: bool = EventSheetDocsCiWorkflow.write((window.find_child("WorkflowView", true, false) as TextEdit).text)
			dock.call("_set_status", EventSheetL10n.translate("Wrote %s. It is yours now." if written \
				else "Could not write %s.") % EventSheetDocsCiWorkflow.WORKFLOW_PATH, not written))
		dock.add_child(window)
	(window.find_child("WorkflowView", true, false) as TextEdit).text = EventSheetDocsCiWorkflow.workflow_text(
		EventSheetDocsCiWorkflow.version_tag())
	window.ok_button_text = EventSheetL10n.translate("Replace it" if EventSheetDocsCiWorkflow.exists() else "Write it")
	EventSheetPopupUI.popup_fitted(window)
	return window


## The confirm window on its own: where the file goes, and the whole of it.
static func workflow_window() -> ConfirmationDialog:
	var window: ConfirmationDialog = ConfirmationDialog.new()
	window.name = "EventSheetCiWorkflow"
	window.title = EventSheetL10n.translate("Write this file?")
	var body: VBoxContainer = EventSheetPopupUI.form_box()
	var where: Label = Label.new()
	where.text = EventSheetDocsCiWorkflow.WORKFLOW_PATH
	where.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	where.mouse_filter = Control.MOUSE_FILTER_STOP
	where.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("It runs on your repository's own runners, and the plugin never reads it again - edit it or delete it whenever you like."))
	body.add_child(where)
	var view: TextEdit = TextEdit.new()
	view.name = "WorkflowView"
	view.editable = false
	view.accessibility_name = EventSheetDocsCiWorkflow.WORKFLOW_PATH
	view.custom_minimum_size = EventSheetPalette.scaled_f(1.0) * Vector2(680.0, 400.0)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(view)
	window.add_child(EventSheetPopupUI.margined(body))
	return window


# ── Remembering the boxes ─────────────────────────────────────────────────────────────────────


## The ticked ids a project remembers, or the defaults when it has never been asked. Public and pure
## over a ConfigFile so the suite pins the fallback without a project on disk.
static func ticked_in(config: ConfigFile) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for id: String in EventSheetDocChores.CHORE_ORDER:
		if bool(config.get_value(SETTINGS_SECTION, id, DEFAULT_CHORES.has(id))):
			ids.append(id)
	return ids


func _load_ticked() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.load(SETTINGS_PATH)
	var wanted: PackedStringArray = ticked_in(config)
	for id: Variant in _rows:
		(_rows[id] as TreeItem).set_checked(CHECK_COLUMN, wanted.has(str(id)))
	_allow_run()


func _save_ticked() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.load(SETTINGS_PATH)
	for id: Variant in _rows:
		config.set_value(SETTINGS_SECTION, str(id), (_rows[id] as TreeItem).is_checked(CHECK_COLUMN))
	config.save(SETTINGS_PATH)
