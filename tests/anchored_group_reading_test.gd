@tool
class_name AnchoredGroupReadingTest
extends RefCounted

# A group whose rows sit in a handler stranded in the middle of a file reopens as that group.
#
# The Carousel showcase keeps its two Every X Seconds rows in a runtime-toggleable Juice group, inside
# `_process`, which sits between class-level code and is written back in place by an anchor. The group's
# rows used to come back as flat events with the `# @group:` lines left as notes and the group's switch
# as a condition on each. They now come back inside the group, the switch is the group's, and the file
# is the same bytes. The clock lines of the two timers sit between the group's rows in the file; they
# are the rows' own (see every_clock_lift_test), which is what lets the group be one group.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "anchored_group_reading_test"
const CAROUSEL := "res://demo/showcase/carousel/showcase_carousel.gd"


static func run() -> bool:
	var source: String = FileAccess.get_file_as_string(CAROUSEL)
	var ok: bool = _the_carousel(source)
	ok = _two_groups_of_one_name(source) and ok
	ok = _a_tag_for_a_group_nobody_declared(source) and ok
	ok = _the_open_jobs_two_steps(source) and ok
	return ok


## The groups of a sheet's top level, each as [source uid, rows it holds].
static func _groups(sheet: EventSheetResource) -> Array:
	var found: Array = []
	for entry: Variant in sheet.events:
		if entry is EventGroup:
			found.append([str((entry as EventGroup).get_meta(EventSheetCompiler.SOURCE_GROUP_SLUG_META, "")), (entry as EventGroup).child_rows().size()])
	return found


static func _anchored(sheet: EventSheetResource) -> int:
	var count: int = 0
	for entry: Variant in sheet.events:
		if entry is EventAnchorRow:
			count += 1
	return count


static func _every_rows_in_groups(sheet: EventSheetResource) -> int:
	var count: int = 0
	for entry: Variant in sheet.events:
		if entry is EventGroup:
			for row: Variant in (entry as EventGroup).child_rows():
				if row is EventRow:
					for condition: ACECondition in (row as EventRow).conditions:
						if condition.ace_id == "EveryXSeconds":
							count += 1
	return count


static func _the_carousel(source: String) -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	return SUPPORT.pins(NAME, [
		["the carousel's handler is read in place", _anchored(sheet) > 0, true],
		["its Juice group reopens as one group holding both rows", _groups(sheet), [["juice", 2]]],
		["both rows of the group are the Every X Seconds rows", _every_rows_in_groups(sheet), 2],
		["saved untouched it is the file", SUPPORT.reemit(source, SUPPORT.own_path("anchored_group_carousel.gd")), source],
	])


## Two groups that are both called Juice keep the uids the file gave them, in the order the file has them.
static func _two_groups_of_one_name(source: String) -> bool:
	var header: String = "# @ace_group(uid=\"juice\", name=\"Juice\", color=\"#8C66D9\", toggleable=true)\n"
	var second: String = "# @ace_group(uid=\"juice_2\", name=\"Juice\", color=\"#8C66D9\", toggleable=true)\n"
	var marker: String = "\t# @group:juice\n\tif __group_juice_active and __every_spin_caro"
	if not source.contains(header) or not source.contains(marker):
		return SUPPORT.check(NAME, "the carousel still has the lines this test edits", false, true)
	var edited: String = source.replace(header, header + second).replace(marker, marker.replace("@group:juice", "@group:juice_2"))
	var sheet: EventSheetResource = SUPPORT.reopen(edited)
	return SUPPORT.pins(NAME, [
		["two groups of one name reopen as two groups, each with its own row", _groups(sheet), [["juice", 1], ["juice_2", 1]]],
		["saved untouched it is the file, uids and all", SUPPORT.reemit(edited, SUPPORT.own_path("anchored_group_twins.gd")), edited],
	])


## A tag naming a group the file never declared stays the note it is, and no group appears.
static func _a_tag_for_a_group_nobody_declared(source: String) -> bool:
	var marker: String = "\t# @group:juice\n\tif __group_juice_active and __every_spin_caro"
	var edited: String = source.replace(marker, marker.replace("@group:juice", "@group:ghost"))
	var sheet: EventSheetResource = SUPPORT.reopen(edited)
	return SUPPORT.pins(NAME, [
		["only the declared group is rebuilt", _groups(sheet), [["juice", 1]]],
		["saved untouched it is the file", SUPPORT.reemit(edited, SUPPORT.own_path("anchored_group_ghost.gd")), edited],
	])


## The editor reads a file the way its open job does: the raw sheet first, then the lift handed the file's own
## text. The carousel spells its annotations with one hash, and the group is rebuilt from that text as well.
static func _the_open_jobs_two_steps(source: String) -> bool:
	var path: String = SUPPORT.own_path("anchored_group_open_job.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(source)
	file.close()
	var raw: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path, false)
	EventSheetACELifter.attempt_lift(raw, source)
	return SUPPORT.pins(NAME, [
		["the open job's reading has the Juice group with both rows", _groups(raw), [["juice", 2]]],
	])
