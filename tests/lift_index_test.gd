# Godot EventSheets - a line is asked only about the entries it can match, and answers as a full walk would.
#
# Opening a script asks, of every line, which row it is. The entries are filed by the text each one requires,
# so most are never asked. This test keeps the full walk and holds the filed answer against it, over the line
# every shipped row writes, every lift table's own line and every pack spelling.
@tool
class_name LiftIndexTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "lift_index_test"
const IMPORTER_DIR := "res://addons/eventforge/importer/"
const KINDS: PackedStringArray = ["action", "condition"]


static func run() -> bool:
	var entries: Array = EventSheetACELifter._build_reverse_entries()
	var lines: PackedStringArray = _lines()
	var passed: bool = SUPPORT.check(TEST_NAME, "there are lines to ask about", lines.size() > 1000, true)
	passed = _reverse_index(entries, lines) and passed
	passed = _spellings(lines) and passed
	passed = _runs(lines) and passed
	return passed


## Every line a shipped row, a lift table or a pack spelling writes, once each.
static func _lines() -> PackedStringArray:
	var seen: Dictionary = {}
	for descriptor: ACEDescriptor in ACERegistry.get_all_descriptors():
		var values: Dictionary = {}
		for param: Variant in descriptor.params:
			values[str(param.id)] = str(param.default_value)
		_take(seen, EventSheetActionCodegen._apply_template(descriptor.codegen_template, values))
	for family: GDScript in _families():
		for entry: Variant in family.lift_entries():
			_take_entry(seen, entry)
	for entry: Variant in EventForgePackSpellings.entries():
		_take_entry(seen, entry)
	return PackedStringArray(seen.keys())


static func _take(seen: Dictionary, text: String) -> void:
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		if not stripped.is_empty():
			seen[stripped] = true


static func _take_entry(seen: Dictionary, entry: Dictionary) -> void:
	if entry.has(EventForgeLiftTable.STATEMENTS_KEY):
		for statement: Variant in entry[EventForgeLiftTable.STATEMENTS_KEY]:
			_take(seen, EventSheetActionCodegen._apply_template(str((statement as Dictionary).get("shape", "")),
				entry.get("slots", {})))
	_take(seen, EventForgeLiftTable.fixture_line(entry))


static func _families() -> Array[GDScript]:
	var families: Array[GDScript] = []
	for file: String in DirAccess.get_files_at(IMPORTER_DIR):
		if not file.ends_with(".gd"):
			continue
		var script: GDScript = load(IMPORTER_DIR + file)
		if script.get_script_method_list().any(func(method: Dictionary) -> bool: return method["name"] == "lift_entries"):
			families.append(script)
	return families


## The same entry list with every entry in the group that is always asked: the walk as it was before filing.
static func _walk_everything(entries: Array) -> Array:
	var held: Array = EventSheetACELifter._index_by_kind(entries)
	for kind: String in held[2]:
		var of_kind: Array = (held[2] as Dictionary)[kind]
		of_kind[1] = {"always": range((of_kind[0] as Array).size()), "grams": {}}
	return held


static func _reverse_index(entries: Array, lines: PackedStringArray) -> bool:
	var filed: Array = EventSheetACELifter._index_by_kind(entries)
	var short_and_filed: PackedStringArray = PackedStringArray()
	for kind: String in filed[2]:
		var of_kind: Array = (filed[2] as Dictionary)[kind]
		var always: Array = (of_kind[1] as Dictionary)["always"]
		for position: int in (of_kind[0] as Array).size():
			if str((of_kind[0] as Array)[position]["required_literal"]).length() < 3 and not always.has(position):
				short_and_filed.append(str((of_kind[0] as Array)[position]["ace_id"]))
	var everything: Array = _walk_everything(entries)
	var kept: Array = EventSheetACELifter._kind_index
	var missed: PackedStringArray = PackedStringArray()
	var different: PackedStringArray = PackedStringArray()
	var claimed: int = 0
	var asked: int = 0
	var listed: int = 0
	for line: String in lines:
		for kind: String in KINDS:
			EventSheetACELifter._kind_index = filed
			var possible: Array = EventSheetACELifter._possible_entries(line, entries, kind)
			var answer: Dictionary = EventSheetACELifter._match_entry(line, entries, kind)
			asked += possible.size()
			EventSheetACELifter._kind_index = everything
			var every: Array = EventSheetACELifter._possible_entries(line, entries, kind)
			var full: Dictionary = EventSheetACELifter._match_entry(line, entries, kind)
			listed += every.size()
			# The entries whose required text the line holds, in the index's order, both ways.
			if possible.filter(_holds.bind(line)) != every.filter(_holds.bind(line)):
				missed.append("%s: %s" % [kind, line])
			if answer != full:
				different.append("%s: %s" % [kind, line])
			claimed += 0 if full.is_empty() else 1
	EventSheetACELifter._kind_index = kept
	print("[lift index] %d lines, %.1f entries asked a line of %.1f listed" % [lines.size(),
		float(asked) / float(lines.size() * KINDS.size()), float(listed) / float(lines.size() * KINDS.size())])
	var passed: bool = SUPPORT.check(TEST_NAME, "an entry whose required text is too short is always asked",
		short_and_filed, PackedStringArray())
	passed = SUPPORT.check(TEST_NAME, "many of the lines are claimed", claimed > 500, true) and passed
	passed = SUPPORT.check(TEST_NAME, "no entry a line can match is left unasked", missed, PackedStringArray()) and passed
	return SUPPORT.check(TEST_NAME, "every line reads as the full walk reads it", different, PackedStringArray()) and passed


static func _holds(entry: Dictionary, line: String) -> bool:
	var literal: String = str(entry["required_literal"])
	return literal.is_empty() or line.contains(literal)


static func _spellings(lines: PackedStringArray) -> bool:
	var held: Array = EventForgePackSpellings._claim_index()
	var short_and_filed: int = 0
	for which: int in 2:
		var always: Array = ((held[1] as Array)[which] as Dictionary)["always"]
		for position: int in ((held[0] as Array)[which] as Array).size():
			var mark: String = str((held[0][which][position] as Dictionary).get(EventForgeLiftTable.MARK_KEY, ""))
			if mark.length() < 3 and not always.has(position):
				short_and_filed += 1
	var different: PackedStringArray = PackedStringArray()
	var claimed: int = 0
	for line: String in lines:
		for which: int in 2:
			var full: Dictionary = EventForgeLiftTable.match_line(held[0][which], line)
			if EventForgeLiftTable.match_line(EventForgePackSpellings._possible(which == 1, line), line) != full:
				different.append(line)
			claimed += 0 if full.is_empty() else 1
	var passed: bool = SUPPORT.check(TEST_NAME, "a spelling with no mark, or a short one, is always asked",
		short_and_filed, 0)
	passed = SUPPORT.check(TEST_NAME, "some of the lines are pack spellings", claimed > 0, true) and passed
	return SUPPORT.check(TEST_NAME, "every line claims the spelling the full walk claims", different,
		PackedStringArray()) and passed


## A run of statements is ruled out by its mark before it is read: the answer is what reading it gives.
static func _runs(lines: PackedStringArray) -> bool:
	var different: PackedStringArray = PackedStringArray()
	var claimed: int = 0
	for family: GDScript in _families():
		var entries: Array = family.lift_entries()
		for entry: Variant in entries:
			if not (entry as Dictionary).has(EventForgeLiftTable.STATEMENTS_KEY):
				continue
			var run_lines: PackedStringArray = EventForgeLiftTable.fixture_line(entry).split("\n")
			var full: Dictionary = {}
			for other: Variant in entries:
				if (other as Dictionary).has(EventForgeLiftTable.STATEMENTS_KEY) \
						and not (other as Dictionary).has(EventForgeLiftTable.REFUSAL_KEY):
					full = EventForgeLiftTable._match_statements(other, run_lines, 0, 0)
					if not full.is_empty():
						break
			if EventForgeLiftTable.match_run(entries, run_lines, 0, 0) != full:
				different.append(str((entry as Dictionary).get("id", "")))
			claimed += 0 if full.is_empty() else 1
	var passed: bool = SUPPORT.check(TEST_NAME, "some runs are claimed", claimed > 0, true)
	return SUPPORT.check(TEST_NAME, "every run reads as the full walk reads it", different, PackedStringArray()) and passed
