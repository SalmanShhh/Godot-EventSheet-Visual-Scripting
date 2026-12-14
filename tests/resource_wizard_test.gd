# EventForge - the Custom Resource wizard + EventSheets.resource_grid (the approved
# editor-tools spec, slice 2). resource_grid is the ONE owner of the Inspector-grid
# column-hint syntax: plain phrases become typed/dropdown columns, options become
# tooltip/group/required attributes, and formed dictionaries pass through untouched.
# The wizard's pure builder turns three beginner answers into a Resource-host sheet
# whose grid uses exactly that payload - and the result compiles and ROUND-TRIPS
# (the drawer machinery's byte gate), so the wizard can never emit a sheet that
# corrupts on reopen.
@tool
class_name ResourceWizardTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true

	# ---- resource_grid: phrase parsing ----
	var descriptor: Dictionary = EventSheets.resource_grid(
		["name", "kind: coin|gem|key", "weight: float", "count: int", "hidden: bool"],
		{"tooltip": "One drop per row.", "group": "Loot", "required": true})
	ok = _check(ok, str(descriptor.get("type")) == "Array" and bool(descriptor.get("exported")), "grid is an exported Array")
	var attributes: Dictionary = descriptor.get("attributes", {})
	ok = _check(ok, str(attributes.get("drawer")) == "table", "grid ships the table drawer")
	var columns: Array = attributes.get("table_columns", [])
	ok = _check(ok, columns.size() == 5, "five columns parsed (got %d)" % columns.size())
	ok = _check(ok, columns[0] == {"name": "name", "type": "String"}, "plain word -> String column (got %s)" % str(columns[0]))
	ok = _check(ok, columns[1] == {"name": "kind", "type": "enum(coin|gem|key)"}, "choices -> enum dropdown (got %s)" % str(columns[1]))
	ok = _check(ok, columns[2] == {"name": "weight", "type": "float"}, "typed column passes (got %s)" % str(columns[2]))
	ok = _check(ok, columns[3] == {"name": "count", "type": "int"}, "int column passes")
	ok = _check(ok, columns[4] == {"name": "hidden", "type": "bool"}, "bool column passes")
	ok = _check(ok, str(attributes.get("tooltip")) == "One drop per row." and str(attributes.get("group")) == "Loot" and bool(attributes.get("required")), "tooltip/group/required options land")

	# Spaced choices are forgiven; a formed dictionary passes through untouched.
	var forgiving: Dictionary = EventSheets.resource_grid(["op: == | != | <", {"name": "custom", "type": "enum(a|b)"}])
	var forgiving_columns: Array = (forgiving.get("attributes", {}) as Dictionary).get("table_columns", [])
	ok = _check(ok, forgiving_columns[0] == {"name": "op", "type": "enum(==|!=|<)"}, "spaces around | are stripped (got %s)" % str(forgiving_columns[0]))
	ok = _check(ok, forgiving_columns[1] == {"name": "custom", "type": "enum(a|b)"}, "a formed column dictionary passes through")
	# A pre-formed token written as a STRING phrase used to be intercepted by the plain-choices
	# branch - every multi-option token contains a "|" - and came back double-wrapped as
	# enum(enum(a|b)), so the "passes through untouched" promise only ever held for a single-option
	# token. It now goes through the codec, which validates and canonicalises it.
	var formed_phrase: Dictionary = EventSheets.resource_grid(["mode: enum(fast|slow)"])
	ok = _check(ok, (formed_phrase.get("attributes", {}) as Dictionary).get("table_columns", [])[0]
		== {"name": "mode", "type": "enum(fast|slow)"}, "a formed token phrase is not double-wrapped (got %s)"
		% str((formed_phrase.get("attributes", {}) as Dictionary).get("table_columns", [])))
	# And a labeled choice keeps its label rather than being flattened.
	var labeled: Dictionary = EventSheets.resource_grid(["op: gte=>= (at least)|lt=< (less than)"])
	ok = _check(ok, (labeled.get("attributes", {}) as Dictionary).get("table_columns", [])[0]
		== {"name": "op", "type": "enum(gte=>= (at least)|lt=< (less than))"}, "a labeled choice keeps its label (got %s)"
		% str((labeled.get("attributes", {}) as Dictionary).get("table_columns", [])))
	var bare: Dictionary = EventSheets.resource_grid(["notes"])
	ok = _check(ok, not (bare.get("attributes", {}) as Dictionary).has("required"), "no options -> no stray attributes")

	# ---- the dropdown has to survive EMISSION, not just the descriptor ----
	# Every assertion above stops at the descriptor, which is why nothing caught this: resource_grid
	# builds the PRE-FORMED token shape {"type": "enum(a|b)"}, and the compiler's table branch only
	# ever re-encoded the structured {"type": "enum", "options": [...]} shape - so an API-built
	# dropdown was coerced to "String" and shipped as a plain text column, silently, in green suites.
	var grid_variable: LocalVariable = LocalVariable.new()
	grid_variable.name = "drops"
	grid_variable.type_name = "Array"
	grid_variable.default_value = []
	grid_variable.exported = true
	grid_variable.attributes = (descriptor.get("attributes", {}) as Dictionary)
	var emitted_line: String = EventSheetCompiler._emit_tree_variable_line(grid_variable)
	ok = _check(ok, emitted_line.contains("kind=enum(coin|gem|key)"),
		"an API-built dropdown reaches the emitted marker (got %s)" % emitted_line)
	ok = _check(ok, not emitted_line.contains("kind=String"), "and is not coerced to a plain column")

	# ---- the wizard's pure builder ----
	var sheet: EventSheetResource = EventSheetNewResourceWizard.build_wizard_sheet(
		"", "Loot Drop", ["name", "kind: coin|gem|key", "weight: float"], true)
	ok = _check(ok, sheet.host_class == "Resource", "wizard sheet is Resource-hosted")
	ok = _check(ok, sheet.custom_class_name == "LootDropTable", "class name derives from the entry (got %s)" % sheet.custom_class_name)
	ok = _check(ok, sheet.variables.has("loot_drops"), "grid name pluralizes the entry (got %s)" % str(sheet.variables.keys()))
	var grid: Dictionary = sheet.variables.get("loot_drops", {})
	ok = _check(ok, str((grid.get("attributes", {}) as Dictionary).get("drawer")) == "table", "the wizard grid went through resource_grid")
	ok = _check(ok, bool((grid.get("attributes", {}) as Dictionary).get("required")), "the required answer lands on the grid")
	ok = _check(ok, not sheet.class_description.is_empty(), "the sheet describes itself")

	# An explicit resource name wins; messy input still yields a valid identifier.
	ok = _check(ok, EventSheetNewResourceWizard.class_name_for("wave plan", "x") == "WavePlan", "explicit name pascalizes")
	ok = _check(ok, EventSheetNewResourceWizard.class_name_for("", "Boss!") == "BossTable", "punctuation is stripped")
	ok = _check(ok, EventSheetNewResourceWizard.grid_name_for("Dialogue Lines") == "dialogue_lines", "an already-plural entry is not double-pluralized")

	# ---- attach_validator: the validate function + attribute wiring, in one call ----
	var validator_name: String = EventSheets.attach_validator(sheet, "loot_drops")
	ok = _check(ok, validator_name == "validate_loot_drops", "the validator function is named for the grid (got %s)" % validator_name)
	var validator_found: EventFunction = null
	for candidate: Resource in sheet.functions:
		if candidate is EventFunction and (candidate as EventFunction).function_name == validator_name:
			validator_found = candidate as EventFunction
	ok = _check(ok, validator_found != null and validator_found.return_type == TYPE_STRING, "a String-returning validator function was created")
	var grid_attributes: Dictionary = (sheet.variables.get("loot_drops", {}) as Dictionary).get("attributes", {})
	ok = _check(ok, str(grid_attributes.get("validate", "")) == validator_name, "the grid's validate attribute points at it")
	var function_count: int = sheet.functions.size()
	EventSheets.attach_validator(sheet, "loot_drops")
	ok = _check(ok, sheet.functions.size() == function_count, "re-attaching reuses the function (no duplicate)")
	ok = _check(ok, EventSheets.attach_validator(sheet, "no_such_variable") == "", "an unknown variable attaches nothing")

	# ---- the covenant: the wizard's output compiles and round-trips byte-exactly ----
	EventSheetNewResourceWizard._check_rows(sheet, validator_name)
	var compiled: Dictionary = EventSheetCompiler.compile(sheet, SUPPORT.own_path("wizard_roundtrip.gd"))
	ok = _check(ok, bool(compiled.get("success", false)), "the wizard sheet compiles")
	var source: String = str(compiled.get("output", ""))
	ok = _check(ok, source.contains("class_name LootDropTable") and source.contains("extends Resource"), "output is a named Resource script")
	ok = _check(ok, source.contains("# @inspector_validate validate_loot_drops"), "output carries the validate decor")
	ok = _check(ok, source.contains("func validate_loot_drops() -> String:"), "output ships the validator function")
	ok = SUPPORT.check("resource_wizard_test", "the warn tick's check names the first row with an empty text cell",
		source.contains("\t\t\tif row[column] is String and str(row[column]).is_empty():\n\t\t\t\treturn \"Row %d has no %s.\" % [loot_drops.find(row), column]"),
		true) and ok
	ok = _check(ok, EventSheets.round_trips(source), "the wizard sheet round-trips byte-exactly")
	if FileAccess.file_exists(SUPPORT.own_path("wizard_roundtrip.gd")):
		DirAccess.remove_absolute(SUPPORT.own_path("wizard_roundtrip.gd"))

	ok = _window_says_its_own_problems() and ok
	ok = _table_edits() and ok
	ok = _csv_and_files() and ok
	ok = _column_notes() and ok
	return ok


## The window names what it will make and says what stops Insert on itself: the placeholder is the
## name the row derives, a class name already in use is refused, and the problem lands on the window
## rather than on the status bar behind it.
static func _window_says_its_own_problems() -> bool:
	var passed: bool = true
	var host: Control = Control.new()
	var wizard: EventSheetNewResourceWizard = EventSheetNewResourceWizard.new()
	wizard.init(host)
	wizard.open()
	passed = SUPPORT.check("resource_wizard_test", "the Name placeholder is the name a LootDrop row derives",
		[wizard._name_edit.placeholder_text, wizard._caption_label.text, wizard._files_label.text],
		["LootDropTable", "Loot drops", "Creates loot_drop.gd, loot_drop_table.gd and loot_drop_table.tres in res://; any sheet can read its rows."]) and passed
	passed = SUPPORT.check("resource_wizard_test", "a class name already in use is refused",
		EventSheetNewResourceWizard.create_problem("Loot Drop", "Node", ["name"]),
		"Node is already a class name - pick another Name.") and passed
	passed = SUPPORT.check("resource_wizard_test", "a fresh name has no problem",
		EventSheetNewResourceWizard.create_problem("Loot Drop", "", ["name"]), "") and passed
	wizard._on_create()
	passed = SUPPORT.check("resource_wizard_test", "Insert with no row name says so on the window",
		[wizard._problem_label.visible, wizard._problem_label.text],
		[true, "Say what one row is first (e.g. LootDrop)."]) and passed
	host.free()
	return passed


## The table itself: columns are added, renamed (every row's key with them) and given a kind; a name
## GDScript cannot use is refused; the grid draws one column per table column plus the row number
## and the + Column header; a drag on a column's right edge resizes it.
static func _table_edits() -> bool:
	var host: Control = Control.new()
	var wizard: EventSheetNewResourceWizard = EventSheetNewResourceWizard.new()
	wizard.init(host)
	wizard.open()
	wizard.add_row()
	wizard.add_column()
	var renamed: String = wizard.rename_column(1, "kind")
	var refused: Array = [wizard.rename_column(1, "2kind"), wizard.rename_column(1, "name")]
	wizard.set_kind(1, "enum")
	wizard.set_choices(1, "coin, gem | key")
	wizard.add_column()
	wizard.rename_column(2, "amount")
	wizard.set_kind(2, "int")
	wizard.add_row()
	var titles: Array = []
	for column: int in wizard._table.columns:
		titles.append(wizard._table.get_column_title(column))
	var passed: bool = SUPPORT.pins("resource_wizard_test", [
		["a renamed column renames every row's key", [renamed, wizard.rows[0].keys()], ["", ["name", "kind", "amount"]]],
		["a name GDScript cannot use, or one already taken, is refused", refused,
			["A column name is a GDScript name: letters, digits and _, not starting with a digit.", "Another column already has this name."]],
		["a Choice column's cells are its words, a new row taking the first", [wizard.columns[1], wizard.rows[1]],
			[{"name": "kind", "type": "enum", "options": ["coin", "gem", "key"]}, {"name": "", "kind": "coin", "amount": 0}]],
		["the grid draws the row number, the columns and + Column", titles,
			["", "name · Text", "kind · Choice", "amount · Number (whole)", "+ Column"]],
		["the panel is about the selected column", [wizard._column_card_title.text, wizard._choices_row.visible, wizard._default_edit.placeholder_text],
			["Column: amount", false, "0"]],
	])
	var right_of_name: float = wizard._table.get_theme_stylebox("panel").get_margin(SIDE_LEFT) \
		+ wizard._table.get_column_width(0) + wizard._table.get_column_width(1)
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(right_of_name, 0.0)
	wizard._on_table_input(press)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = press.position + Vector2(EventSheetPalette.scaled_f(50.0), 0.0)
	wizard._on_table_input(motion)
	passed = SUPPORT.check("resource_wizard_test", "a drag on a column's right edge resizes that column",
		[wizard.edge_at(right_of_name + EventSheetPalette.scaled_f(50.0)), wizard._widths[0]],
		[0, EventSheetNewResourceWizard.START_COLUMN_WIDTH + 50.0]) and passed
	wizard.remove_column(1)
	var after_one: Array = [wizard.columns.size(), wizard.rows[0].keys(), wizard._widths.size()]
	wizard.remove_column(0)
	wizard.remove_column(0)
	passed = SUPPORT.check("resource_wizard_test", "Remove column takes it out of every row, and the last column stays",
		[after_one, wizard.columns.size()], [[2, ["name", "amount"], 2], 1]) and passed
	host.free()
	return passed


## Each column has a Default and a Description of its own, and a Texture kind: a new row starts
## with the Default, the Inspector's header says the Description on hover, and the declaration keeps
## both through a save and a reopen, byte for byte - a comma or a colon in a description included.
static func _column_notes() -> bool:
	var host: Control = Control.new()
	var wizard: EventSheetNewResourceWizard = EventSheetNewResourceWizard.new()
	wizard.init(host)
	wizard.open()
	wizard.set_column_note(0, "about", "The text shown for this drop.")
	wizard.add_column()
	wizard.rename_column(1, "amount")
	wizard.set_kind(1, "int")
	wizard.set_column_note(1, "default", "1")
	wizard.set_column_note(1, "about", "How many to give, at least one: never none.")
	wizard.add_column()
	wizard.rename_column(2, "icon")
	wizard.set_kind(2, "texture")
	wizard.set_column_note(2, "about", "The picture shown in the inventory.")
	wizard.add_row()
	var sheet: EventSheetResource = EventSheetNewResourceWizard.build_wizard_sheet("", "LootDrop", wizard.columns, false)
	var source: String = SUPPORT.compile_output(sheet, SUPPORT.own_path("column_notes_probe.gd"))
	var declared: String = ""
	for line: String in source.split("\n"):
		if line.contains("eventsheet:table:"):
			declared = line
	var reopened_columns: Variant = null
	for entry: Variant in SUPPORT.reopen(source).events:
		if entry is LocalVariable and (entry as LocalVariable).name == "loot_drops":
			reopened_columns = (entry as LocalVariable).attributes.get("table_columns")
	var hint: Dictionary = EventSheetAttributeDrawers.parse_drawer_hint(EventSheetCompiler._drawer_export_prefix(
		sheet.variables["loot_drops"]["attributes"], "Array").get_slice("\"", 1))
	var drawer_columns: Array = EventSheetAttributeDrawers.parse_table_columns(str(hint["args"][0]), (hint["args"] as Array).slice(1))
	var table: EventSheetDrawerWidgets.DrawerTable = EventSheetDrawerWidgets.DrawerTable.new(drawer_columns)
	table._on_add_row()
	var cell: Control = table._make_cell({"icon": "res://icon.svg"}, drawer_columns[2])
	var texture_cell: Array = [cell.get_child(0).get_class(), cell.get_child(1).get_class(), (cell.get_child(1) as LineEdit).text]
	cell.free()
	var heads: Array = []
	for index: int in drawer_columns.size():
		# The first header is the row-number column, so a column's own header sits one place on.
		var head: Button = table._grid.get_child(index + 1) as Button
		heads.append([head.text, head.tooltip_text])
	var passed: bool = SUPPORT.pins("resource_wizard_test", [
		["a new row starts with each column's own Default", wizard.rows[0], {"name": "", "amount": 1, "icon": ""}],
		["the Default field shows the kind's blank when it has none", [wizard._default_edit.text, wizard._default_edit.placeholder_text], ["", "(empty)"]],
		["the declaration carries the Texture kind, each Default and each Description", declared,
			"@export_custom(PROPERTY_HINT_NONE, \"eventsheet:table:name=String,amount=int,icon=texture:default=|1|:about=The text shown for this drop.|How many to give~2C at least one~3A never none.|The picture shown in the inventory.\") var loot_drops: Array = []"],
		["it reopens with both notes on their columns", reopened_columns, [
			{"name": "name", "type": "String", "about": "The text shown for this drop."},
			{"name": "amount", "type": "int", "default": "1", "about": "How many to give, at least one: never none."},
			{"name": "icon", "type": "texture", "about": "The picture shown in the inventory."}]],
		["and saves back byte for byte", SUPPORT.reemit(source, SUPPORT.own_path("column_notes_probe.gd")), source],
		["the Inspector's Add Row starts with the Default", table.get_value(), [{"name": "", "amount": 1, "icon": ""}]],
		["its headers are the names as written, the Description on hover", heads, [
			["name", "The text shown for this drop."], ["amount", "How many to give, at least one: never none."],
			["icon", "The picture shown in the inventory."]]],
		["a texture cell is the picture beside its path", texture_cell, ["TextureRect", "LineEdit", "res://icon.svg"]],
		["a grid with no notes is declared exactly as before",
			EventSheetCompiler._drawer_export_prefix(EventSheets.resource_grid(["item", "count: int"])["attributes"], "Array"),
			"@export_custom(PROPERTY_HINT_NONE, \"eventsheet:table:item=String,count=int\") "],
		["a description written by hand that does not name every column stays as written",
			EventSheetAttributeDrawers.parse_table_columns("a=int,b=int", ["about=only one"]), [{"name": "a", "type": "int"}, {"name": "b", "type": "int"}]],
	])
	table.free()
	host.free()
	return passed


## The rows go out to a CSV and come back in, kinds read from the cells; Insert writes the Resource
## script and a .tres whose grid holds the rows typed, and refuses to write over either file.
static func _csv_and_files() -> bool:
	var host: Control = Control.new()
	var wizard: EventSheetNewResourceWizard = EventSheetNewResourceWizard.new()
	wizard.init(host)
	wizard.open()
	wizard._row_edit.text = "ProbeDrop"
	wizard._warn_check.button_pressed = true
	var csv_path: String = SUPPORT.own_path("data_table_probe.csv")
	var csv_text: String = "name,amount,weight\nCoin,5,0.6\nGem,1,0.25\n"
	var file: FileAccess = FileAccess.open(csv_path, FileAccess.WRITE)
	file.store_string(csv_text)
	file.close()
	var read: String = wizard.import_csv(csv_path)
	var passed: bool = SUPPORT.check("resource_wizard_test", "an imported CSV brings its columns, typed by their cells, and its rows",
		[read, wizard.columns, wizard.rows],
		["Read 2 row(s) from data_table_probe.csv.",
			[{"name": "name", "type": "String"}, {"name": "amount", "type": "int"}, {"name": "weight", "type": "float"}],
			[{"name": "Coin", "amount": 5, "weight": 0.6}, {"name": "Gem", "amount": 1, "weight": 0.25}]])
	passed = SUPPORT.check("resource_wizard_test", "and goes back out as the same CSV",
		[wizard.export_csv(csv_path), FileAccess.get_file_as_string(csv_path)],
		["Wrote 2 row(s) to data_table_probe.csv.", csv_text]) and passed
	DirAccess.remove_absolute(csv_path)
	var folder: String = SUPPORT.own_path("data_table_probe")
	DirAccess.make_dir_recursive_absolute(folder)
	var written: Dictionary = wizard.write_files(folder)
	var table_text: String = FileAccess.get_file_as_string(str(written.get("gd", "")))
	var entry_text: String = FileAccess.get_file_as_string(str(written.get("entry_gd", "")))
	var tres_text: String = FileAccess.get_file_as_string(str(written.get("tres", "")))
	passed = SUPPORT.pins("resource_wizard_test", [
		["Insert writes the entry script, the table script and a .tres holding the rows", [written.get("message"), table_text.get_slice("\n", 0)],
			["Made probe_drop.gd, probe_drop_table.gd and probe_drop_table.tres - load the .tres from any sheet to read its rows.", "@tool"]],
		["the entry script is one row, a typed field for each column", [entry_text.contains("class_name ProbeDrop\n"), entry_text.contains("@export var name: String = \"\""),
			entry_text.contains("@export var amount: int = 0"), entry_text.contains("@export_range(0.0, 100.0, 0.1, \"or_greater\") var weight: float = 0.0")], [true, true, true, true]],
		["the table script is Godot's own typed list with the look on a comment line above it", [table_text.contains("class_name ProbeDropTable"),
			table_text.contains("# @inspector_look table:weight=weight\n"), table_text.contains("@export var probe_drops: Array[ProbeDrop] = []")], [true, true, true]],
		["the .tres holds one entry for each row, the values that are not the defaults", [tres_text.contains("script_class=\"ProbeDropTable\""),
			tres_text.contains("name = \"Coin\"\namount = 5\nweight = 0.6"), tres_text.contains("probe_drops = Array[ExtResource(\"2_entry\")]([SubResource(\"Resource_row1\"), SubResource(\"Resource_row2\")])")],
			[true, true, true]],
		["the validator names the row with an empty text field", table_text.contains("for row: ProbeDrop in probe_drops:\n\t\tif row.name.is_empty():\n\t\t\treturn \"Row %d has no name.\" % [probe_drops.find(row)]"), true],
		["the entry script loads on its own, the table once the project knows the entry class", load(str(written.get("entry_gd", ""))) is GDScript, true],
	])
	passed = SUPPORT.check("resource_wizard_test", "and the files reopen as sheets, byte for byte",
		[EventSheets.round_trips(table_text), EventSheets.round_trips(entry_text)], [true, true]) and passed
	passed = SUPPORT.check("resource_wizard_test", "and will not write over any of the files",
		wizard.write_files(folder), {"ok": false, "message": "probe_drop_table.gd already exists - pick another Name."}) and passed
	wizard.columns.append({"name": "kind", "type": "enum", "options": ["a", "b"]})
	passed = SUPPORT.check("resource_wizard_test", "a table with a Choice column keeps the older form",
		[EventSheetNewResourceWizard.typed_form(wizard.columns), EventSheetNewResourceWizard.build_wizard_sheet("", "ProbeDrop", wizard.columns, false).variables["probe_drops"]["type"]],
		[false, "Array"]) and passed
	passed = SUPPORT.check("resource_wizard_test", "a table and its row cannot share one name",
		EventSheetNewResourceWizard.create_problem("Probe Drop", "ProbeDrop", [{"name": "item", "type": "String"}]),
		"The table and one row cannot share the name ProbeDrop - pick another Name.") and passed
	for leftover: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(leftover))
	DirAccess.remove_absolute(folder)
	host.free()
	return passed


static func _check(ok: bool, condition: bool, label: String) -> bool:
	if not condition:
		print("  [FAIL] ", label)
	return ok and condition
