# The lifter's reverse index built a few descriptors at a time is the index built in one go.
#
# The Doctor warms the registries a lift reads while the editor draws, and the reverse index is the long piece of
# that (a regular expression for every reversible template). It builds it in steps with a frame between; whatever
# the steps are, the index they leave must be entry for entry the one `_build_reverse_entries` builds, because a
# lift reads it and the reading of a row is data.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "reverse_entries_stepped_test"


static func run() -> bool:
	var ok: bool = true
	var saved_entries: Array = EventSheetACELifter._cached_reverse_entries
	var saved_count: int = EventSheetACELifter._cached_reverse_count

	EventSheetACELifter._cached_reverse_entries = []
	EventSheetACELifter._cached_reverse_count = -1
	var whole: String = _signature(EventSheetACELifter._build_reverse_entries())

	EventSheetACELifter._cached_reverse_entries = []
	EventSheetACELifter._cached_reverse_count = -1
	var steps: int = 0
	while not EventSheetACELifter.build_reverse_entries_step(200) and steps < 1000000:
		steps += 1
	var stepped: String = _signature(EventSheetACELifter._cached_reverse_entries)

	ok = SUPPORT.check(TEST_NAME, "the stepped build took more than one turn", steps > 1, true) and ok
	ok = SUPPORT.check(TEST_NAME, "the stepped index is the whole index, entry for entry", stepped == whole, true) and ok
	ok = SUPPORT.check(TEST_NAME, "the whole index is not empty", whole.length() > 1000, true) and ok
	# Asked again once built, it answers done at once and builds nothing.
	ok = SUPPORT.check(TEST_NAME, "a built index answers done", EventSheetACELifter.build_reverse_entries_step(200), true) and ok

	EventSheetACELifter._cached_reverse_entries = saved_entries
	EventSheetACELifter._cached_reverse_count = saved_count
	return ok


## An index as text: every field of every entry, the compiled expressions as the patterns they were compiled from.
static func _signature(entries: Array) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		var copy: Dictionary = entry.duplicate()
		for key: String in ["regex", "retry_regex"]:
			if copy.get(key) is RegEx:
				copy[key] = (copy[key] as RegEx).get_pattern()
		lines.append(var_to_str(copy))
	return "\n".join(lines)
