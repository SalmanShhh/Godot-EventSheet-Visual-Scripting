# Godot EventSheets - the names of the ideas a sheet is made of (the table behind the help strip, the
# hover card and the F1 page).
#
# What this pins: every kind of row has an entry (a resource script, a row type, a built-in block kind
# - listed from the code, so a kind added tomorrow fails here until it is named), every entry carries
# a name, search words and a docs page on the stable docs site, a verb's idea is read from what it
# compiles to, an event is named for what it holds, and the three surfaces say the same words.
@tool
class_name IdeaNamesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "idea_names_test"
const RESOURCES_DIR := "res://addons/eventforge/resources"


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _test_every_kind_is_named() and all_passed
	all_passed = _test_entries_are_complete() and all_passed
	all_passed = _test_verbs_read_from_templates() and all_passed
	all_passed = _test_events_are_named_for_what_they_hold() and all_passed
	all_passed = _test_the_three_surfaces() and all_passed
	all_passed = _test_the_strip() and all_passed
	return all_passed


## The class_name a resource script declares (its first `class_name` line), "" when it has none.
static func _declared_class(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	for line: String in file.get_as_text().split("\n"):
		if line.begins_with("class_name "):
			return line.substr("class_name ".length()).strip_edges()
	return ""


static func _test_every_kind_is_named() -> bool:
	var rows: Array = []
	var seen_classes: Dictionary = {}
	for file_name: String in DirAccess.get_files_at(RESOURCES_DIR):
		if not file_name.ends_with(".gd"):
			continue
		var stem: String = file_name.get_basename()
		var declared: String = _declared_class(RESOURCES_DIR.path_join(file_name))
		seen_classes[declared] = true
		var named: bool = EventSheetIdeaNames.ROW_KINDS.has(declared) or EventSheetIdeaNames.NOT_ROWS.has(stem)
		rows.append(["resource script %s is a row with an idea, or is listed as no row" % file_name, named, true])
	# The table names nothing the folder no longer has.
	for class_label: Variant in EventSheetIdeaNames.ROW_KINDS.keys():
		rows.append(["%s is still a resource script" % class_label, seen_classes.has(str(class_label)), true])
	for type_name: String in EventRowData.RowType.keys():
		rows.append(["row type %s has an idea" % type_name, EventSheetIdeaNames.ROW_TYPES.has(type_name), true])
	rows.append(["no row type is listed that does not exist",
		EventSheetIdeaNames.ROW_TYPES.size(), EventRowData.RowType.size()])
	for kind: EventSheetBlockKind in EventSheetBlockRegistry.all_kinds():
		if kind.kind_id.contains("."):
			continue
		rows.append(["built-in block kind %s has an idea" % kind.kind_id,
			EventSheetIdeaNames.BLOCK_KINDS.has(kind.kind_id), true])
	for kind_id: Variant in EventSheetIdeaNames.BLOCK_KINDS.keys():
		rows.append(["block kind %s is still registered" % kind_id,
			EventSheetBlockRegistry.get_kind(str(kind_id)) != null, true])
	# Every idea the three tables name is in the entries.
	var named_ideas: Array = []
	named_ideas.append_array(EventSheetIdeaNames.ROW_KINDS.values())
	named_ideas.append_array(EventSheetIdeaNames.ROW_TYPES.values())
	named_ideas.append_array(EventSheetIdeaNames.BLOCK_KINDS.values())
	for idea: Variant in named_ideas:
		if str(idea) == EventSheetIdeaNames.BY_TEMPLATE:
			continue
		rows.append(["idea %s has an entry" % idea, EventSheetIdeaNames.ENTRIES.has(str(idea)), true])
	return SUPPORT.pins(NAME, rows)


static func _test_entries_are_complete() -> bool:
	var rows: Array = []
	for id: String in EventSheetIdeaNames.ENTRIES:
		var found: Dictionary = EventSheetIdeaNames.entry(id)
		for field: String in ["name", "search", "page", "path"]:
			rows.append(["%s has a %s" % [id, field], str(found.get(field, "")).strip_edges().is_empty(), false])
		rows.append(["%s links to the stable docs" % id,
			str(found["url"]).begins_with("https://docs.godotengine.org/en/stable/"), true])
		var words: String = "%s %s %s %s" % [found["name"], found["search"], found["page"], found["url"]]
		rows.append(["%s uses no em-dash" % id, words.contains(char(8212)), false])
	rows.append(["a missing id answers nothing", EventSheetIdeaNames.entry("no_such_idea"), {}])
	return SUPPORT.pins(NAME, rows)


static func _test_verbs_read_from_templates() -> bool:
	var action: String = EventSheetIdeaNames.KIND_ACTION
	return SUPPORT.pins(NAME, [
		["a for loop", EventSheetIdeaNames.idea_for_template("for {item} in {list}:\n\t{body}", action), "for_loop"],
		["a while loop", EventSheetIdeaNames.idea_for_template("while {test}:", action), "while_loop"],
		["a match", EventSheetIdeaNames.idea_for_template("match {subject}:", action), "match_statement"],
		["a wait", EventSheetIdeaNames.idea_for_template("await get_tree().create_timer({s}).timeout", action), "await"],
		["a set", EventSheetIdeaNames.idea_for_template("velocity.y = {value}", action), "assignment"],
		["an add to", EventSheetIdeaNames.idea_for_template("{target.}position.x += {amount}", action), "assignment"],
		["a call", EventSheetIdeaNames.idea_for_template("{target.}queue_free()", action), "function"],
		["an assignment that calls", EventSheetIdeaNames.idea_for_template("x = randf()", action), "function"],
		["a condition", EventSheetIdeaNames.idea_for_template("is_on_floor()", EventSheetIdeaNames.KIND_CONDITION), "if_statement"],
		["a callback trigger", EventSheetIdeaNames.idea_for_template("", EventSheetIdeaNames.KIND_TRIGGER, "_process"), "virtual_function"],
		["the ready trigger", EventSheetIdeaNames.idea_for_template("", EventSheetIdeaNames.KIND_TRIGGER, "ready"), "virtual_function"],
		["a signal trigger", EventSheetIdeaNames.idea_for_template("", EventSheetIdeaNames.KIND_TRIGGER, "body_entered"), "signal_handler"],
	])


static func _test_events_are_named_for_what_they_hold() -> bool:
	var plain: EventRow = EventRow.new()
	var rows: Array = [["an event with nothing in it has no idea", EventSheetIdeaNames.for_event(plain), {}]]
	var one: EventRow = EventRow.new()
	one.conditions.append(ACECondition.new())
	rows.append(["one condition is an if statement", str(EventSheetIdeaNames.for_event(one).get("phrase", "")), "if statement"])
	var two: EventRow = EventRow.new()
	two.conditions.append(ACECondition.new())
	two.conditions.append(ACECondition.new())
	rows.append(["two conditions are joined by and", str(EventSheetIdeaNames.for_event(two).get("phrase", "")),
		"if statement with 2 conditions joined by and"])
	two.condition_mode = EventRow.ConditionMode.OR
	rows.append(["or when the event says or", str(EventSheetIdeaNames.for_event(two).get("phrase", "")),
		"if statement with 2 conditions joined by or"])
	rows.append(["inside another event it is a nested if", str(EventSheetIdeaNames.for_event(one, true).get("id", "")), "nested_if"])
	var otherwise: EventRow = EventRow.new()
	otherwise.else_mode = EventRow.ElseMode.ELSE
	rows.append(["an else event is the else branch", str(EventSheetIdeaNames.for_event(otherwise).get("id", "")), "else_branch"])
	var triggered: EventRow = EventRow.new()
	triggered.trigger_provider_id = "Core"
	triggered.trigger_id = "OnProcess"
	rows.append(["a trigger event is a callback", str(EventSheetIdeaNames.for_event(triggered).get("id", "")), "virtual_function"])
	var signalled: EventRow = EventRow.new()
	signalled.trigger_provider_id = "Core"
	signalled.trigger_id = "OnBodyEntered"
	rows.append(["a signal trigger is a connection", str(EventSheetIdeaNames.for_event(signalled).get("id", "")), "signal_handler"])
	rows.append(["a row of each resource kind has an idea",
		EventSheetIdeaNames.idea_for_resource(EnumRow.new()) + "," + EventSheetIdeaNames.idea_for_resource(SignalRow.new())
		+ "," + EventSheetIdeaNames.idea_for_resource(CommentRow.new()) + "," + EventSheetIdeaNames.idea_for_resource(LocalVariable.new()),
		"enum,signal_declaration,comment,variable"])
	var data: EventRowData = EventRowData.new()
	data.row_type = EventRowData.RowType.REGION
	rows.append(["a fence is a code region", EventSheetIdeaNames.idea_for_row_data(data), "region"])
	return SUPPORT.pins(NAME, rows)


static func _test_the_three_surfaces() -> bool:
	var found: Dictionary = EventSheetIdeaNames.entry("for_loop")
	var said: PackedStringArray = EventSheetIdeaNames.lines("for_loop")
	var rows: Array = [
		["the first line names the idea", said[0], "In GDScript: for loop"],
		["the second line says what to search for", said[1], "Search: GDScript for loop"],
		["the third line names the docs page", said[2], "Godot docs: GDScript reference: for"],
		["the strip and the hover say the first two joined", EventSheetIdeaNames.one_line("for_loop"),
			"In GDScript: for loop  ·  Search: GDScript for loop"],
		["the door goes to the stable docs", found["url"],
			"https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html#for"],
	]
	# A verb the sheet has: its F1 page carries the same three lines under the description.
	var registry: EventSheetACERegistry = EventSheetACERegistry.new()
	registry.refresh_from_sources([], true)
	var definition: ACEDefinition = null
	for candidate: ACEDefinition in registry.get_all_definitions():
		if candidate.provider_id == "Core" and candidate.id == "SetVar":
			definition = candidate
			break
	if definition == null:
		rows.append(["Set value is in the vocabulary", false, true])
		return SUPPORT.pins(NAME, rows)
	var blocks: Array[Dictionary] = EventSheetDocExplain.blocks_for_definition(definition)
	var idea_block: Dictionary = {}
	for block: Dictionary in blocks:
		if str(block.get("kind", "")) == "idea":
			idea_block = block
	rows.append(["the page has an idea block", idea_block.is_empty(), false])
	rows.append(["Set value is an assignment", str(idea_block.get("id", "")), "assignment"])
	rows.append(["the block holds three lines", (idea_block.get("lines", PackedStringArray()) as PackedStringArray).size(), 3])
	rows.append(["the idea sits right after the description in the plan",
		", ".join(EventSheetDocPanel.section_plan(blocks)).begins_with("title, description, idea"), true])
	# The hover: with the setting on the code and the idea follow the description; off, nothing is added.
	var tail: String = EventSheetIdeaNames.hover_tail("hp = 5", definition)
	rows.append(["the hover tail leads with the code", tail.begins_with("\n\nGDScript:\nhp = 5"), true])
	rows.append(["the hover tail ends with the idea line, muted", tail.ends_with("In GDScript: assignment, +=  ·  Search: GDScript assignment operators[/color]") and tail.contains("[color=#9a9a9a]"), true])
	ProjectSettings.set_setting("eventsheets/editor/code_on_hover", false)
	rows.append(["the setting turns the hover code off", EventSheetIdeaNames.hover_code_enabled(), false])
	ProjectSettings.set_setting("eventsheets/editor/code_on_hover", null)
	rows.append(["and it is on by default", EventSheetIdeaNames.hover_code_enabled(), true])
	return SUPPORT.pins(NAME, rows)


## The strip under the sheet, on a real sheet: an event with nothing wrong and no pattern says the idea,
## its search words and a Godot docs door; a finding still outranks it; a row with nothing behind it
## says nothing; the F1 door opens the stable docs.
static func _test_the_strip() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external("res://demo/showcase/platformer_shooter/platformer_shooter.gd")
	dock.setup(sheet)
	var plain: EventRowData = null
	for index: int in range(dock._viewport._flat_rows.size()):
		var row: EventRowData = dock._viewport._row_at(index)
		if row == null or not (row.source_resource is EventRow) or not row.attention_note.is_empty():
			continue
		var event: EventRow = row.source_resource as EventRow
		if event.conditions.size() >= 1 and event.trigger == null and event.trigger_id.is_empty() \
				and EventSheetViewportTooltipHelper.pattern_strip_line(sheet, event.event_uid).is_empty():
			plain = row
			break
	var rows: Array = [["the showcase has an event to read", plain != null, true]]
	if plain != null:
		dock._update_row_help_strip(plain)
		var event_row: EventRow = plain.source_resource as EventRow
		var named: Dictionary = EventSheetIdeaNames.for_event(event_row, plain.inside_event)
		rows.append(["the strip says the event's number and its idea", dock._row_help_label.text.begins_with("Event %d  ·  In GDScript: " % plain.event_number), true])
		rows.append(["and the words to search for", dock._row_help_label.text.contains("Search: "), true])
		rows.append(["with a Godot docs door", dock._row_help_button.visible and dock._row_help_button.text == "Godot docs", true])
		rows.append(["that goes to the stable page for the idea", str(dock._row_help_finding.get("url", "")), EventSheetIdeaNames.url(str(named.get("id", "")))])
	dock._update_row_help_strip(EventRowData.new())
	rows.append(["a row with nothing behind it says nothing", dock._row_help_label.visible, false])
	dock.free()
	return SUPPORT.pins(NAME, rows)
