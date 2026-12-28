# Godot EventSheets - the Doctor's Packed Lists note.
#
# Godot's editor opens `@export var names: PackedStringArray = []` (any packed list type) as an empty list,
# and the next save of a scene or resource drops what was saved in it. A script that already has such a
# line keeps it when opened and saved untouched, so this section is where it is said, once per script:
# "Lists saved in this variable can be lost when the file is opened in the editor." The fix writes the same
# starting value as `PackedStringArray()` (or `PackedStringArray(["a"])`) in every script it names, as one
# undo step. It reads text and nothing else, never names a script the plugin ships, and a note is all it is
# until the fix is chosen. Registered by path, with no class_name of its own.
@tool
extends "res://addons/eventforge/doctor_section.gd"

const CHECK_ID := "packed-lists"
const THIS_SCRIPT := "res://addons/eventforge/packed_list_doctor.gd"
const PACKED_LISTS := "res://addons/eventforge/packed_lists.gd"
const MOMENT_CONVERSION := "res://addons/eventforge/moment_conversion.gd"


## Registers the section, replacing any earlier registration.
static func ensure_registered() -> void:
	EventSheetProjectDoctor.register_check(CHECK_ID, Callable(load(THIS_SCRIPT), "check"))


## The section, with the contract every registered check has: append findings, never write inside res://.
static func check(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var turn: int = 0
	var affected: PackedStringArray = PackedStringArray()
	var counts: Dictionary = {}
	for script_path: String in own_paths(EventSheetProjectDoctor._project_scripts()):
		turn += 1
		await EventSheetProjectDoctor.breathe_every(turn)
		var counted: int = int(load(PACKED_LISTS).count_in(EventSheetProjectDoctor.source_of(script_path)))
		if counted > 0:
			affected.append(script_path)
			counts[script_path] = counted
	findings.append_array(report(affected, counts))


## One finding per script, and the fix on the first of them that writes every script named. Pure over its
## inputs, so a test can hand it a corpus.
static func report(affected: PackedStringArray, counts: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for script_path: String in affected:
		var counted: int = int(counts.get(script_path, 1))
		var message: String = EventSheetL10n.counted(
			"1 exported list starts as a bare []. Lists saved in this variable can be lost when the file is opened in the editor.",
			"%d exported lists start as a bare []. Lists saved in these variables can be lost when the file is opened in the editor.",
			counted)
		var finding: Dictionary = _finding("warning", CHECK_ID, script_path, message, script_path.get_file())
		finding["fix"] = Callable(load(THIS_SCRIPT), "fix_all").bind(affected)
		finding["fix_label"] = EventSheetL10n.translate("Write them the safe way") if affected.size() == 1 \
			else EventSheetL10n.translate("Write all %d scripts the safe way") % affected.size()
		found.append(finding)
	return found


## The fix: every script named has its bare-list lines written with the constructor, as one undo step.
## Returns how many scripts were changed.
static func fix_all(_finding_arg: Dictionary, paths: PackedStringArray) -> int:
	var bulk: Bulk = Bulk.new()
	bulk.paths = paths
	load(MOMENT_CONVERSION)._step(bulk.apply, bulk.revert, bulk, EventSheetL10n.translate("Write packed lists the safe way"), null)
	return bulk.done


## Many scripts at once, made so one undo step can hold the lot.
class Bulk extends RefCounted:
	var paths: PackedStringArray = PackedStringArray()
	var originals: Dictionary = {}
	var done: int = 0

	func apply() -> void:
		done = 0
		var lists: GDScript = load("res://addons/eventforge/packed_lists.gd")
		for path: String in paths:
			if not originals.has(path):
				originals[path] = FileAccess.get_file_as_string(path)
			var fixed: Dictionary = lists.fixed_source(str(originals[path]))
			if int(fixed.get("count", 0)) == 0:
				continue
			_write(path, str(fixed.get("source", "")))
			done += 1
		_tell_editor()

	func revert() -> void:
		for path: String in originals:
			_write(path, str(originals[path]))
		_tell_editor()

	func _write(path: String, text: String) -> void:
		var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if handle != null:
			handle.store_string(text)
			handle.close()
			load("res://addons/eventforge/safe_file.gd").tell_godot(path)

	func _tell_editor() -> void:
		if not (Engine.is_editor_hint() and Engine.has_singleton("EditorInterface")):
			return
		var filesystem: Object = (Engine.get_singleton("EditorInterface") as Object).call("get_resource_filesystem")
		if filesystem == null:
			return
		for path: String in paths:
			filesystem.call("update_file", path)
