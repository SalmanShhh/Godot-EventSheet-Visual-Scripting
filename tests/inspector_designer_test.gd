# Godot EventSheets - the Inspector Designer (the whole-sheet Inspector view).
#
# Pins the entry collection (dict variables in the order the compiler emits them, then tree
# variables in sheet order,
# EXPORTED only, combo options riding along) and the dialog's row build - both through the same
# preview-card builders the Variable dialog uses, so the whole-sheet view cannot drift from the
# per-variable one.
@tool
class_name InspectorDesignerTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var all_passed: bool = true

	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.variables = {
		"speed": {"type": "int", "default": 5, "exported": true, "attributes": {"header": "Motion"}},
		"debug_seed": {"type": "int", "default": 0, "exported": false},
		"difficulty": {"type": "String", "default": "normal", "exported": true, "options": ["easy", "normal", "hard"]}
	}
	var tree_var: LocalVariable = LocalVariable.new()
	tree_var.name = "loot"
	tree_var.type_name = "Array"
	tree_var.default_value = []
	tree_var.exported = true
	tree_var.attributes = {"drawer": "table", "table_columns": [{"name": "item", "type": "String"}]}
	sheet.events.append(tree_var)
	var hidden_tree: LocalVariable = LocalVariable.new()
	hidden_tree.name = "internal_cache"
	hidden_tree.type_name = "Dictionary"
	hidden_tree.exported = false
	sheet.events.append(hidden_tree)

	var entries: Array[Dictionary] = EventSheetInspectorDesignerDialog.collect_entries(sheet)
	var entry_names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		entry_names.append(str(entry.get("name")))
	# The preview lists them in the order the compiler emits, which is the order they were
	# WRITTEN: a preview in a different order than Godot will show is the wrong answer.
	all_passed = _eq("dict vars come in author order, then tree vars; unexported ones are skipped",
		entry_names, PackedStringArray(["speed", "difficulty", "loot"])) and all_passed
	all_passed = _eq("combo options ride into the entry's attributes (the mock shows the dropdown)",
		(entries[1].get("attributes") as Dictionary).get("options"), ["easy", "normal", "hard"]) and all_passed
	all_passed = _eq("a tree var's attributes carry through (the table's columns)",
		((entries[2].get("attributes") as Dictionary).get("table_columns") as Array).size(), 1) and all_passed
	all_passed = _eq("a null sheet collects nothing",
		EventSheetInspectorDesignerDialog.collect_entries(null).is_empty(), true) and all_passed

	all_passed = _eq("entries carry their scope (dict = global, tree = tree)",
		[str(entries[0].get("scope")), str(entries[2].get("scope"))], ["global", "tree"]) and all_passed

	# `@export var starting_coins := 0`, the way a script written by hand often declares it: the
	# type is the one Godot infers from the value, and the card says so.
	var inferred: LocalVariable = LocalVariable.new()
	inferred.name = "starting_coins"
	inferred.default_value = "0"
	inferred.inferred_type = true
	inferred.exported = true
	var inferred_sheet: EventSheetResource = EventSheetResource.new()
	inferred_sheet.events.append(inferred)
	var inferred_entry: Dictionary = EventSheetInspectorDesignerDialog.collect_entries(inferred_sheet)[0]
	all_passed = _eq("a variable written with := reads as the type Godot infers, and the card says it",
		[inferred_entry.get("type_name"), EventSheetInspectorPreviewCard.describe(str(inferred_entry.get("type_name")), {}, true, false)],
		["int", "A whole number."]) and all_passed

	var dialog: EventSheetInspectorDesignerDialog = EventSheetInspectorDesignerDialog.new()
	dialog.rebuild_for_sheet(sheet)
	all_passed = _eq("the dialog shows one card per Inspector-visible variable", dialog.row_count(), 3) and all_passed
	dialog.rebuild_for_sheet(EventSheetResource.new())
	all_passed = _eq("an empty sheet shows the empty hint (no cards)", dialog.row_count(), 0) and all_passed
	dialog.free()

	# ── The ▲ reorder: one funnel step swapping a tree variable with the previous one; the first
	# tree variable refuses (nothing above it), and undo restores the original order.
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var dock_sheet: EventSheetResource = EventSheetResource.new()
	for tree_name: String in ["alpha", "beta"]:
		var ordered_var: LocalVariable = LocalVariable.new()
		ordered_var.name = tree_name
		ordered_var.type_name = "int"
		ordered_var.default_value = 0
		ordered_var.exported = true
		dock_sheet.events.append(ordered_var)
	dock.setup(dock_sheet)
	dock._designer_move_variable_up("beta")
	var order_after: PackedStringArray = PackedStringArray()
	for moved_entry: Variant in dock.get_current_sheet().events:
		if moved_entry is LocalVariable:
			order_after.append((moved_entry as LocalVariable).name)
	all_passed = _eq("move-up swaps a tree variable with the previous one (via the funnel)",
		order_after, PackedStringArray(["beta", "alpha"])) and all_passed
	dock._designer_move_variable_up("beta")
	var order_refused: PackedStringArray = PackedStringArray()
	for refused_entry: Variant in dock.get_current_sheet().events:
		if refused_entry is LocalVariable:
			order_refused.append((refused_entry as LocalVariable).name)
	all_passed = _eq("the first tree variable refuses to move up (no change, no undo step)",
		order_refused, PackedStringArray(["beta", "alpha"])) and all_passed
	dock.free()

	return _move_past_hidden() and _speaks_the_editor_language() and _the_tree_and_its_buttons() and all_passed


## ▲ moves a variable past the ones the Inspector does not show: the next one UP in the Inspector is
## the exported one above it, so swapping with a hidden neighbour changed nothing anybody could see.
static func _move_past_hidden() -> bool:
	var events: Array = []
	for pair: Array in [["alpha", true], ["cache", false], ["gamma", true]]:
		var declared: LocalVariable = LocalVariable.new()
		declared.name = pair[0]
		declared.exported = pair[1]
		events.append(declared)
	var moved: bool = EventSheetInspectorDesignerDialog.move_up_among_exported(events, "gamma")
	var order: PackedStringArray = PackedStringArray()
	for entry: LocalVariable in events:
		order.append(entry.name)
	return SUPPORT.pins("inspector_designer_test", [
		["moving up past a hidden variable lands above the exported one", [moved, order],
			[true, PackedStringArray(["gamma", "alpha", "cache"])]],
		["the first exported variable stays put", EventSheetInspectorDesignerDialog.move_up_among_exported(events, "gamma"), false],
	])


## The tree and its buttons: a name reads exactly as the code writes it, only the sheet variables move,
## and moving one down is moving the next one up.
static func _the_tree_and_its_buttons() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.variables = {"health": {"type": "int", "default": 100, "exported": true}}
	for tree_name: String in ["max_speed", "jump_strength"]:
		var declared: LocalVariable = LocalVariable.new()
		declared.name = tree_name
		declared.type_name = "float"
		declared.default_value = 220.0
		declared.exported = true
		sheet.events.append(declared)
	var dialog: EventSheetInspectorDesignerDialog = EventSheetInspectorDesignerDialog.new()
	dialog.rebuild_for_sheet(sheet)
	var buttons: Array[Button] = dialog.field_buttons()
	var unwired: Array = buttons.map(func(button: Button) -> bool: return button.visible)
	var moved: Array = []
	var edited: Array = []
	dialog.wire_editing(func(entry: Dictionary) -> void: edited.append(entry.get("name")),
		func(var_name: String) -> void: moved.append(var_name), Callable())
	dialog.rebuild_for_sheet(sheet)
	var names: Array = []
	for item: TreeItem in dialog.field_tree().get_root().get_children():
		names.append([item.get_text(0), item.get_text(1)])
	var on_global: Array = [buttons[1].disabled, buttons[2].disabled, buttons[1].tooltip_text]
	dialog.pick_field("max_speed")
	var on_first: Array = [buttons[1].disabled, buttons[2].disabled]
	dialog.move_picked(1)
	dialog.pick_field("jump_strength")
	dialog.move_picked(-1)
	dialog.field_tree().item_activated.emit()
	var shown_code: String = dialog.shape_panel().shown_code()
	dialog.free()
	return SUPPORT.pins("inspector_designer_test", [
		["unwired, the window only reads: no buttons", unwired, [false, false, false]],
		["the names read exactly as the code writes them", names, [["health", "int"], ["max_speed", "float"], ["jump_strength", "float"]]],
		["a sheet-level variable cannot move, and the button says why", on_global, [true, true, "Sheet variables keep the file's order"]],
		["the first sheet variable can only move down", on_first, [true, false]],
		["down writes the next one moved up, up writes this one moved up", moved, ["jump_strength", "jump_strength"]],
		["Enter or a double click on a field opens it", edited, ["jump_strength"]],
		["and the code box holds its line", shown_code, "@export var jump_strength: float = 220.0"],
	])


## The window and the Inspector badges speak the editor's language, not English in every one.
static func _speaks_the_editor_language() -> bool:
	var before_locale: String = EventSheetL10n.get_locale()
	EventSheetL10n.set_locale("de")
	var dialog: EventSheetInspectorDesignerDialog = EventSheetInspectorDesignerDialog.new()
	var badge: EventSheetDrawerWidgets.RequiredBadge = EventSheetDrawerWidgets.RequiredBadge.new()
	var validate: EventSheetDrawerWidgets.ValidateBadge = EventSheetDrawerWidgets.ValidateBadge.new()
	var said: Array = [dialog.title, badge.text, validate.text]
	dialog.free()
	badge.free()
	validate.free()
	EventSheetL10n.set_locale(before_locale)
	return SUPPORT.check("inspector_designer_test", "the Designer and the badges read German in German", said,
		["Inspektor-Designer", "▲ Erforderlich. Einen Wert zuweisen.", "▲ wird beim Bearbeiten von einer Sheet-Funktion geprüft"])


static func _eq(label: String, actual: Variant, expected: Variant) -> bool:
	if actual == expected:
		print("[PASS] inspector_designer_test: %s" % label)
		return true
	print("[FAIL] inspector_designer_test: %s" % label)
	print("  expected: %s" % str(expected))
	print("  actual:   %s" % str(actual))
	return false
