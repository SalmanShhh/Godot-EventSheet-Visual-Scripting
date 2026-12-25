# Godot EventSheets - the window rules, measured on the built windows.
#
# A window of this plugin looks like one Godot ships: no accent-coloured heading, no box round
# fields, nothing that scrolls but a list or a tree, no taller than 720, and few words. The windows
# that keep those rules are built here and measured; the ones not yet redone are listed, and that
# list may only shrink: take a name out when its window is redone, and add it to the measured ones.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const REPLACE_DIALOG := preload("res://addons/eventsheet/editor/dock/replace_object_dialog.gd")
const NAME := "plain_windows_test"

const TALLEST := 720.0
## The title bar and the row of buttons, which a window's body does not include.
const CHROME := 90.0

## The most words each window may show before anything is typed.
const WORD_LIMITS: Dictionary = {"Welcome": 45, "Replace Object References": 8, "Parameters": 30, "Start": 6,
	"Rename receipt": 6, "Sheet Type": 30,
	"Compare": 20, "Edit Enum": 25, "Match": 30, "Create Function": 30, "Add Variable": 60,
	"Theme Editor": 25, "Recolour All": 12,
	"Saving your game": 40, "Inspector Designer": 25, "Words": 8, "Docs Housekeeping": 6,
	"Write this file?": 6,
	"Optimise Sheet": 6, "Edit States": 20,
	"Scripts in Event Sheets": 30, "Translations": 24,
	"Project View": 10, "Lift Workbench": 10, "Draft an Example": 15}

## Every window that did not keep the rules when they were written, and is not redone yet.
const NOT_YET_REDONE: Array[String] = [
	"Tidy behaviours",
]
## How long that list was at its longest.
const MOST_NOT_REDONE := 1
## Redone before a code box had to let Tab pass and a tick had to have its own column.
const KEYS_NOT_YET_REDONE: Array[String] = ["Docs Housekeeping", "Write this file?"]


static func run() -> bool:
	var ok: bool = SUPPORT.pins(NAME, [
		["the list of windows still to redo only shrinks", NOT_YET_REDONE.size() <= MOST_NOT_REDONE, true],
		["and names no measured window", WORD_LIMITS.keys().filter(
			func(title: String) -> bool: return NOT_YET_REDONE.has(title)), []],
	])
	ok = _the_measure_can_fail() and ok

	var host: Control = Control.new()
	var welcome: EventSheetWelcomeWindow = EventSheetWelcomeWindow.new()
	welcome.init(host)
	welcome._build()
	welcome._pick(EventSheetWelcomeWindow.CAME_FROM_NEW)
	ok = _measure("Welcome", welcome._welcome_window) and ok

	var replace: Dictionary = REPLACE_DIALOG.build(PackedStringArray(["$Enemy"]), PackedStringArray(["$Boss"]))
	var replace_window: ConfirmationDialog = replace["dialog"]
	host.add_child(replace_window)
	ok = _measure("Replace Object References", replace_window) and ok
	ok = SUPPORT.pins(NAME, _replace_waits(replace)) and ok

	var params: ACEParamsDialog = ACEParamsDialog.new()
	params.init_dialog(host)
	var definition: ACEDefinition = _definition()
	params._definition = definition
	params._context = {"mode": "append_condition"}
	params._build_form(definition, {})
	params._fill_header()
	params._refresh_live_reading()
	params._expression_picker._ensure_expression_window()
	params._fit_form()
	ok = _measure("Parameters", params._dialog) and ok
	params.release()

	var variables: EventSheetVariableDialog = EventSheetVariableDialog.new()
	variables.init_dialog(host)
	variables.open("global")
	ok = _measure("Add Variable", variables._dialog) and ok
	variables._advanced.button_pressed = true
	ok = _measure("Add Variable", variables._dialog) and ok

	var functions: EventSheetFunctionDialog = EventSheetFunctionDialog.new()
	functions.init_dialog(host)
	functions.open()
	ok = _measure("Create Function", functions._dialog) and ok

	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var start: EventSheetStartPage = EventSheetStartPage.new()
	start.init(dock)
	start._build()
	start._fill()
	ok = _measure("Start", start._window) and ok
	dock.free()
	ok = _rename_and_sheet_type() and ok
	ok = _compare_match_and_enum() and ok
	ok = _theme_editor() and ok
	ok = _saving_your_game() and ok
	ok = _inspector_designer() and ok
	ok = _words_and_chores() and ok
	ok = _optimise_and_states() and ok
	ok = _scripts_in_sheets() and ok
	ok = _translations() and ok
	ok = _project_view() and ok
	ok = _lift_workbench() and ok
	host.free()
	return ok


## Rename over a variable and Sheet Type over a behaviour, opened the way the dock opens them.
static func _rename_and_sheet_type() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	sheet.custom_class_name = "ZzPlainWindowPatrol"
	sheet.behavior_mode = true
	# Spelled in two halves, so no file of the project (this one included) is a caller of it.
	var unused: String = "zq_" + "nowhere"
	sheet.variables = {unused: {"type": "int", "default": 0}}
	dock.setup(sheet)
	dock.open_rename_receipt(unused)
	var ok: bool = _measure("Rename receipt", dock._rename_receipt._dialog)
	dock._sheet_type.open()
	ok = _measure("Sheet Type", dock._sheet_type._sheet_type_dialog) and ok
	dock.free()
	return ok


## The Compare, Match and enum windows say nothing about themselves: each field's help is its tooltip.
static func _compare_match_and_enum() -> bool:
	var host: Control = Control.new()
	var compare: RefCounted = load("res://addons/eventsheet/editor/dock/compare_condition_dialog.gd").new()
	compare.init(host)
	compare._ensure_dialog()
	var struct_rows: RefCounted = load("res://addons/eventsheet/editor/dock/struct_row_dialogs.gd").new()
	struct_rows.init(host)
	struct_rows._ensure_enum_dialog()
	struct_rows._ensure_match_dialog()
	var ok: bool = _measure("Compare", compare._dialog)
	ok = _measure("Edit Enum", struct_rows._enum_dialog) and ok
	ok = _measure("Match", struct_rows._match_dialog) and ok
	ok = SUPPORT.pins(NAME, [
		["and draw no explaining paragraph", [compare._help_strip.body_label.visible,
			struct_rows._enum_strip.body_label.visible, struct_rows._match_strip.body_label.visible],
			[false, false, false]],
		["the help is on the field", struct_rows._enum_name_edit.tooltip_text.is_empty(), false],
	]) and ok
	host.free()
	return ok


## The Theme Editor and the Recolour All window over it.
static func _theme_editor() -> bool:
	var dock: Control = Control.new()
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	window._prepare(dock, null)
	var ok: bool = _measure("Theme Editor", window._dialog)
	ok = _measure("Recolour All", window._recolour_window) and ok
	window._dialog.free()
	dock.free()
	return ok


## Saving Your Game, each of its three tabs.
static func _saving_your_game() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.variables = {"coins": {"type": "int", "default": 0}}
	dock.setup(sheet)
	var studio: EventSheetSaveStudio = EventSheetSaveStudio.new()
	studio.init(dock)
	studio._build_window()
	studio._load_settings()
	studio._refresh_what()
	studio._refresh_slots()
	var ok: bool = true
	for tab: int in 3:
		studio._tabs.current_tab = tab
		for index: int in 3:
			(studio._tabs.get_tab_control(index) as Control).visible = index == tab
		ok = _measure("Saving your game", studio._window) and ok
	studio._window.free()
	dock.free()
	return ok


## The Inspector Designer on a field wearing a choice of every kind, its tallest.
static func _inspector_designer() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	for pair: Array in [["has_shield", "bool"], ["shield_amount", "int"], ["armour", "int"]]:
		var declared: LocalVariable = LocalVariable.new()
		declared.name = pair[0]
		declared.type_name = pair[1]
		declared.default_value = 3 if pair[1] == "int" else false
		declared.exported = true
		if declared.name == "shield_amount":
			declared.attributes = {"range": {"min": "0", "max": "100", "step": "1"}, "side_by_side": true,
				"show_if": "has_shield", "validate": "check_shield", "info": "Blocks this much from every hit.",
				"action": "refill", "action_label": "Refill", "group": "Stats", "tooltip": "What the shield takes."}
		sheet.events.append(declared)
	var designer: EventSheetInspectorDesignerDialog = EventSheetInspectorDesignerDialog.new()
	designer.wire_editing(func(_entry: Dictionary) -> void: pass, func(_name: String) -> void: pass, Callable())
	designer.open_for_sheet(sheet, "shield_amount")
	designer.pick_field("armour")
	var ok: bool = _measure("Inspector Designer", designer)
	designer.pick_field("shield_amount")
	var tallest: float = designer.get_contents_minimum_size().y + 33.0
	ok = SUPPORT.pins(NAME, [["Inspector Designer: fits at 720 with a choice of every kind", tallest <= TALLEST, true]]) and ok
	designer.free()
	return ok


## Words, Docs Housekeeping and the window that shows the CI file before writing it.
static func _words_and_chores() -> bool:
	var words: EventSheetWordsSettingsDialog = EventSheetWordsSettingsDialog.new()
	var ok: bool = _measure("Words", words)
	words.free()
	var chores: EventSheetDocsHousekeepingDialog = EventSheetDocsHousekeepingDialog.new()
	chores.show_results({"ran": [{"id": "check", "ok": true, "look": true, "said": "Things that need a look: 2"}],
		"lines": PackedStringArray(["Check coverage and drift:", "  2"])})
	ok = _measure("Docs Housekeeping", chores) and ok
	ok = SUPPORT.pins(NAME, [["a result takes the row's words and offers the report",
		[(chores._rows["check"] as TreeItem).get_text(1), chores._report_button.visible],
		["Things that need a look: 2", true]]]) and ok
	chores.free()
	var workflow: ConfirmationDialog = EventSheetDocsHousekeepingDialog.workflow_window()
	ok = _measure("Write this file?", workflow) and ok
	workflow.free()
	return ok


## Optimise Sheet on a safe fix and one that is decided on its own, and Edit States on a sheet with none.
static func _optimise_and_states() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var looking: EventRow = EventRow.new()
	looking.trigger_id = "OnProcess"
	for params: Dictionary in [{"target": "get_node(\"UI/Bar\")"}, {"target": "$HUD/Score"}]:
		var action: ACEAction = ACEAction.new()
		action.provider_id = "Core"
		action.ace_id = "PlainWindowProbe"
		action.codegen_template = "{target}.value = 1" if params["target"] != "$HUD/Score" else "{target}.text = str(1)"
		action.params = params
		looking.actions.append(action)
	var writing: ACEAction = ACEAction.new()
	writing.provider_id = "Core"
	writing.ace_id = "PlainWindowProbe"
	writing.codegen_template = "$Label.text = str(1)"
	looking.actions.append(writing)
	sheet.events.append(looking)
	dock.setup(sheet)
	sheet.read_only = true
	var optimise: RefCounted = load("res://addons/eventsheet/editor/dock/optimise_dialog.gd").new()
	optimise.init(dock)
	optimise.open_batch()
	var unlocked: bool = not dock._current_sheet.read_only
	var ok: bool = _measure("Optimise Sheet", optimise._dialog)
	ok = SUPPORT.pins(NAME, [["Optimise Sheet reads the whole of a sheet still open as a preview", unlocked, true]]) and ok
	var alone: TreeItem = optimise._tree.get_root().get_child(1).get_child(0)
	var shown_before: bool = dock._active_view().show_costs
	optimise._tree.button_clicked.emit(alone, 2, 0, MOUSE_BUTTON_LEFT)
	ok = SUPPORT.pins(NAME, [["the icon of a row decided on its own opens it, with no costs for a row with no fix",
		[shown_before, dock._active_view().show_costs, dock._active_view().get_selected_row_index() >= 0],
		[false, false, true]]]) and ok
	var states: RefCounted = load("res://addons/eventsheet/editor/dock/states_dialog.gd").new()
	states.init(dock)
	states.open()
	ok = _measure("Edit States", states._dialog) and ok
	ok = SUPPORT.pins(NAME, [["Edit States never translates a state's name in Starts as",
		[states._starts.auto_translate_mode, states._starts.get_popup().auto_translate_mode],
		[Node.AUTO_TRANSLATE_MODE_DISABLED, Node.AUTO_TRANSLATE_MODE_DISABLED]]]) and ok
	var said: Array = [states._dialog.title, states._starts.item_count]
	states._open_cell(1, 0)
	states._finish_edit(true)
	said.append(states._changes.visible)
	states._open_cell(1, 0)
	states._name_edit.text = "PURSUE"
	states._finish_edit(true)
	said.append_array([states._tree.get_root().get_child(1).get_text(0), states._starts.get_item_text(1),
		states._code.text.contains("PURSUE")])
	states._open_cell(0, 1)
	states._note_edit.text = "Waiting."
	states._finish_edit(false)
	said.append((states._entries[0] as Dictionary)["note"])
	ok = SUPPORT.pins(NAME, [["Edit States: the title, the list, and a cell kept or put away", said,
		["Edit States: state", 3, false, "PURSUE", "PURSUE", true, ""]]]) and ok
	dock.free()
	return ok


## The scripts window over one script of the project's, its findings line included.
static func _scripts_in_sheets() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.setup(EventSheetResource.new())
	var scripts: RefCounted = load("res://addons/eventsheet/editor/dock/script_rows_window.gd").new()
	scripts.open(dock, "res://tests/fixtures/untyped_provider_fixture.gd")
	var ok: bool = _measure("Scripts in Event Sheets", scripts.window())
	scripts.window().free()
	dock.free()
	return ok


## The Translations window as it opens on a project with no catalog yet.
static func _translations() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock._translation_studio.catalog_target = SUPPORT.own_path("eventforge_plain_window_catalog.csv")
	dock._translation_studio._build_window()
	var ok: bool = _measure("Translations", dock._translation_studio._window)
	dock.free()
	return ok


## The Project View over one sheet with a note and a fault, and over none.
static func _project_view() -> bool:
	var host: Control = Control.new()
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var note: CommentRow = CommentRow.new()
	note.text = "TODO: tune the wait"
	var event: EventRow = EventRow.new()
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "SetProperty"
	action.params = {"target": "wait_time", "value": "1"}
	event.actions.append(action)
	sheet.events.append_array([note, event])
	var panel: RefCounted = load("res://addons/eventsheet/editor/self_doc/project_view_panel.gd").new(host)
	panel.open({"res://zz_guard.gd": sheet})
	var ok: bool = _measure("Project View", panel._window)
	var first: TreeItem = panel._tree.get_root().get_child(0)
	var said: Array = [first.get_text(0), first.get_text(4), first.get_text(5), first.get_child_count(),
		first.get_child(0).get_text(0)]
	ok = SUPPORT.pins(NAME, [["Project View: nothing checked or timed is said so, and a note is under its sheet",
		said, ["zz_guard.gd", "Not checked", "Not run", 1, "TODO: tune the wait"]]]) and ok
	panel._find_edit.text = "wait_time"
	panel._run_find()
	first = panel._tree.get_root().get_child(0)
	var found: Dictionary = first.get_child(1).get_metadata(0)
	var note_meta: Dictionary = first.get_child(0).get_metadata(0)
	ok = SUPPORT.pins(NAME, [["a hit and a note each know their row, asked of the sheet as it is now",
		[panel.row_of(sheet, found) == event, panel.row_of(sheet, note_meta) == note], [true, true]]]) and ok
	panel.open({"res://zz_guard.gd": sheet}, [{"path": "res://zz_guard.gd"}], {"res://zz_guard.gd": 0.5}, true)
	first = panel._tree.get_root().get_child(0)
	ok = SUPPORT.pins(NAME, [["once checked and timed, the numbers", [first.get_text(4), first.get_text(5)],
		["1", "0.50 ms"]]]) and ok
	ok = SUPPORT.pins(NAME, [["the words of an unchecked, untimed sheet fit their columns in every language",
		_cut_words(panel), []]]) and ok
	panel.open({})
	ok = SUPPORT.pins(NAME, [["with no sheet open the list says so",
		panel._tree.get_root().get_child(0).get_text(0), "No sheets are open."]]) and ok
	host.free()
	return ok


## The fixed words and titles of the Project View that would be cut, over every language the plugin has.
static func _cut_words(panel: RefCounted) -> Array:
	var cut: Array = []
	var was: String = EventSheetL10n.get_locale()
	for locale: String in ["en", "de", "es", "fr", "it", "ja", "ko", "ru", "zh_CN"]:
		EventSheetL10n.set_locale(locale)
		for column: int in panel.COLUMN_TITLES.size():
			panel._tree.set_column_title(column, EventSheetL10n.translate(panel.COLUMN_TITLES[column]))
		panel._fit_columns()
		var font: Font = panel._tree.get_theme_font("font", "Tree")
		var size: int = panel._tree.get_theme_font_size("font_size", "Tree")
		for column: int in panel.FIXED_WORDS:
			var words: String = EventSheetL10n.translate(panel.FIXED_WORDS[column])
			if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > panel._tree.get_column_width(column):
				cut.append("%s: %s" % [locale, words])
	EventSheetL10n.set_locale(was)
	return cut


## The Lift Workbench over a line nothing claims, then an empty buffer, and its draft window.
static func _lift_workbench() -> bool:
	var bench: RefCounted = load("res://addons/eventsheet/editor/dock/lift_workbench.gd").new()
	var window: Window = bench.build_window()
	bench.refresh()
	var ok: bool = _measure("Lift Workbench", window)
	bench.set_buffer("extends Node\n\n\nclass Foo:\n\tvar x = 1\n")
	var picked: TreeItem = bench._claims.get_selected()
	ok = SUPPORT.pins(NAME, [["Lift Workbench: the line that stays code is picked and can be drafted",
		[picked.get_text(0), picked.get_text(1), bench._draft_button.disabled],
		["4", "Stays code", false]]]) and ok
	var first: TreeItem = bench._claims.get_root().get_child(0)
	first.select(0)
	ok = SUPPORT.pins(NAME, [["picking a line moves the caret to it, and the draft door shuts on a claimed one",
		[bench._buffer.get_caret_line(), bench._draft_button.disabled, bench._draft_button.tooltip_text],
		[0, true, "Select a line that stays code."]]]) and ok
	bench._buffer.set_caret_line(3)
	bench._on_caret_moved()
	ok = SUPPORT.pins(NAME, [["and moving the caret picks its line",
		bench._claims.get_selected().get_text(0), "4"]]) and ok
	bench._split.split_offset = 20
	# A tab container out of the tree says nothing when its tab changes.
	bench._on_tab_changed(1)
	var for_rows: int = bench._split.split_offset
	bench._on_tab_changed(0)
	ok = SUPPORT.pins(NAME, [["the rows get a sheet's width and more of the window, and the list its own divider back",
		[bench._preview.custom_minimum_size.x >= 900.0, for_rows < 0, bench._split.split_offset], [true, true, 20]]]) and ok
	bench._build_draft_window()
	bench._fill_drafts_list()
	ok = _measure("Draft an Example", bench._draft_window) and ok
	bench.set_buffer("")
	ok = SUPPORT.pins(NAME, [["an empty buffer lists nothing and drafts nothing",
		[bench._claims.get_root().get_child_count(), bench._draft_button.disabled], [0, true]]]) and ok
	window.free()
	return ok


## Replace is off until To holds a different reference, written as one.
static func _replace_waits(parts: Dictionary) -> Array:
	var to_edit: LineEdit = parts["to"]
	var replace_button: Button = (parts["dialog"] as ConfirmationDialog).get_ok_button()
	var said: Array = [replace_button.disabled]
	for typed: String in ["$Enemy", "$No Such", "$Boss", ""]:
		to_edit.text = typed
		to_edit.text_changed.emit(typed)
		said.append(replace_button.disabled)
	to_edit.text = "$No Such"
	to_edit.text_changed.emit(to_edit.text)
	var note: EventSheetPopupUI.StateNote = parts["problem"]
	return [
		["Replace is off when empty, the same, or not a reference, and on for another node", said,
			[true, true, true, false, true]],
		["what is wrong is one line under To", [note.visible, note.text], [true, "That is not a node reference."]],
		["a quoted path, a unique name, self and a variable are all references",
			["$\"No Such\"", "%Boss", "self", "host.target"].map(
				func(written: String) -> String: return REPLACE_DIALOG.problem_of("$Enemy", written)),
			["", "", "", ""]],
	]


## Pins one built window to the rules.
static func _measure(title: String, window: Window) -> bool:
	var found: Array[Control] = []
	_shown(window, found)
	var words: int = 0
	var tallest: float = 0.0
	for child: Node in window.get_children():
		if child is Control:
			tallest = maxf(tallest, (child as Control).get_combined_minimum_size().y + CHROME)
	for control: Control in found:
		words += _words_of(control)
	var keys: bool = not KEYS_NOT_YET_REDONE.has(title)
	return SUPPORT.pins(NAME, [
		["%s: no accent-coloured words" % title, _accented(found), []],
		["%s: no box round fields" % title, _boxed(found), []],
		["%s: nothing but a list or tree scrolls" % title, _scrolling(found), []],
		["%s: no code box holds the Tab key" % title, _tab_traps(found) if keys else [], []],
		["%s: a click on a row's words never ticks it" % title, _ticking_words(found) if keys else [], []],
		["%s: fits whole at 720" % title, tallest <= TALLEST, true],
		["%s: says little (%d words)" % [title, words], words <= int(WORD_LIMITS[title]), true],
	])


## Every control the window shows, its buttons included. A hidden one takes its children with it.
static func _shown(node: Node, into: Array[Control]) -> void:
	for child: Node in node.get_children(true):
		if child is Control:
			if not (child as Control).visible:
				continue
			into.append(child as Control)
		elif child is Window:
			continue
		_shown(child, into)


static func _words_of(control: Control) -> int:
	var said: String = ""
	if control is Label:
		said = (control as Label).text
	elif control is OptionButton:
		return 0
	elif control is Button:
		said = (control as Button).text
	elif control is LineEdit:
		said = (control as LineEdit).placeholder_text
	return said.replace("\n", " ").split(" ", false).size()


static func _accented(found: Array[Control]) -> Array:
	var said: Array = []
	for control: Control in found:
		if control is Label and control.has_theme_color_override("font_color") \
				and control.get_theme_color("font_color").is_equal_approx(EventSheetPopupUI.accent_color()):
			said.append((control as Label).text)
	return said


static func _boxed(found: Array[Control]) -> Array:
	var boxes: Array = []
	for control: Control in found:
		if not (control is PanelContainer):
			continue
		var style: StyleBox = control.get_theme_stylebox("panel")
		var flat: StyleBoxFlat = style as StyleBoxFlat
		if style is StyleBoxEmpty or (flat != null and flat.bg_color.a == 0.0 and flat.border_width_top == 0):
			continue
		for kind: String in ["LineEdit", "OptionButton", "CheckBox", "CodeEdit"]:
			if not control.find_children("*", kind, true, false).is_empty():
				boxes.append("%s in a box" % kind)
	return boxes


static func _scrolling(found: Array[Control]) -> Array:
	var scrolls: Array = []
	for control: Control in found:
		var scroll: ScrollContainer = control as ScrollContainer
		if scroll == null:
			continue
		for child: Node in scroll.get_children():
			var held: Control = child as Control
			# The sheet the Theme Editor shows as its sample is a list of rows too.
			if held != null and not (held is Tree or held is ItemList or held is EventSheetViewport) \
					and held.get_combined_minimum_size().y > scroll.custom_minimum_size.y + 1.0:
				scrolls.append(scroll.name)
	return scrolls


## A read-only code box in the Tab order: it keeps the key, so nothing after it is reached by Tab.
static func _tab_traps(found: Array[Control]) -> Array:
	var traps: Array = []
	for control: Control in found:
		if control is TextEdit and not (control as TextEdit).editable and control.focus_mode == Control.FOCUS_ALL:
			traps.append(control.accessibility_name)
	return traps


## Words written in a cell that ticks: Godot flips such a cell on a press anywhere in it, so picking the
## row by its words changes it, and a double-click never opens it.
static func _ticking_words(found: Array[Control]) -> Array:
	var said: Array = []
	for control: Control in found:
		var tree: Tree = control as Tree
		var item: TreeItem = tree.get_root() if tree != null else null
		while item != null:
			for column: int in tree.columns:
				if item.get_cell_mode(column) == TreeItem.CELL_MODE_CHECK and item.is_editable(column) \
						and not item.get_text(column).is_empty():
					said.append(item.get_text(column))
			item = item.get_next_in_tree()
	return said


## A window built wrong on purpose: each measure has to see its fault.
static func _the_measure_can_fail() -> bool:
	var wrong: Window = Window.new()
	var scroll: ScrollContainer = ScrollContainer.new()
	var box: PanelContainer = PanelContainer.new()
	var flat: StyleBoxFlat = StyleBoxFlat.new()
	box.add_theme_stylebox_override("panel", flat)
	var column: VBoxContainer = VBoxContainer.new()
	var heading: Label = Label.new()
	heading.text = "A Heading"
	heading.add_theme_color_override("font_color", EventSheetPopupUI.accent_color())
	var field: LineEdit = LineEdit.new()
	field.custom_minimum_size = Vector2(0.0, 900.0)
	column.add_child(heading)
	column.add_child(field)
	var code: CodeEdit = CodeEdit.new()
	code.editable = false
	code.accessibility_name = "Code"
	wrong.add_child(code)
	var ticks: Tree = Tree.new()
	var ticked: TreeItem = ticks.create_item()
	ticked.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
	ticked.set_editable(0, true)
	ticked.set_text(0, "Dead")
	wrong.add_child(ticks)
	box.add_child(column)
	scroll.add_child(box)
	wrong.add_child(scroll)
	var found: Array[Control] = []
	_shown(wrong, found)
	var rows: Array = [
		["an accent heading is seen", _accented(found), ["A Heading"]],
		["a box round a field is seen", _boxed(found), ["LineEdit in a box"]],
		["a scrolling body is seen", _scrolling(found).size(), 1],
		["a code box in the Tab order is seen", _tab_traps(found), ["Code"]],
		["words in a cell that ticks are seen", _ticking_words(found), ["Dead"]],
	]
	wrong.free()
	return SUPPORT.pins(NAME, rows)


static func _definition() -> ACEDefinition:
	var definition: ACEDefinition = ACEDefinition.new()
	definition.provider_id = "Core"
	definition.id = "PlainWindowProbe"
	definition.display_name = "Overlaps At Offset"
	definition.description = "True if moving by the offset would hit something solid. The longer part stays on hover."
	definition.ace_type = ACEDefinition.ACEType.CONDITION
	definition.metadata = {"node_type": "CharacterBody2D", "codegen_template": "test_move(transform, {offset})"}
	definition.parameters = [
		{"id": "offset", "display_name": "Offset", "type_name": "Vector2", "hint": "expression", "default_value": "Vector2(0, 1)"},
		{"id": "target", "display_name": "On node", "type_name": "String", "hint": "expression", "default_value": ""},
	]
	return definition
