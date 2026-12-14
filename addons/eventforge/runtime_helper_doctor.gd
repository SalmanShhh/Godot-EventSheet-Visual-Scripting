# Godot EventSheets - the Doctor's Runtime scripts section.
#
# A few built-in rows (a spawn at a free spot, a retire, a bus mix, world look, haptics, a sequencer)
# emit a call to a small script that lives at the top of eventsheet_addons/. A project that took the
# plugin from addons/ holds none of them until a row that needs one is applied, and a script copied
# from another project, or a folder tidied by hand, can leave a call with nothing behind it - a
# parse error the first time the game runs. This section reads every script in the project as text
# (no game run), names each one that calls a runtime script the project does not hold, and offers
# the door that copies it in from the library the plugin carries.
@tool
class_name EventSheetRuntimeHelperDoctor
extends EventSheetDoctorSection

## The id the section is registered under, and the id each finding is filed as. Frozen: the fix
## door addresses a finding by its check id.
const CHECK_ID := "runtime-helper"
const HELPERS := preload("res://addons/eventforge/runtime_helpers.gd")


static func ensure_registered() -> void:
	EventSheetProjectDoctor.register_check(CHECK_ID, Callable(EventSheetRuntimeHelperDoctor, "check"))


## The section: one warning per script (not under addons/) that names a runtime script the project
## lacks. Never writes inside res://.
static func check(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not DirAccess.dir_exists_absolute(HELPERS.LIBRARY_DIR):
		return
	var scripts: PackedStringArray = EventSheetProjectDoctor._list_files_with_extension("gd")
	scripts.sort()
	# The library's class table is read once for the whole project, not once per script.
	# Read on a worker thread: it lists a folder and reads every helper's text, and nothing else.
	var index: Dictionary = await EventSheetProjectDoctor.in_background(func() -> Dictionary: return HELPERS.class_files())
	var turn: int = 0
	var pack_sources: Dictionary = {}
	for script_path: String in scripts:
		turn += 1
		await EventSheetProjectDoctor.breathe_every(turn)
		if script_path.begins_with(HELPERS.PROJECT_DIR + "/") and script_path.count("/") > 3:
			pack_sources[script_path] = EventSheetProjectDoctor.source_of(script_path)
		if script_path.begins_with("res://addons/"):
			continue
		var lacking: PackedStringArray = HELPERS.lacking_for_text(EventSheetProjectDoctor.source_of(script_path),
			HELPERS.LIBRARY_DIR, HELPERS.PROJECT_DIR, index)
		if lacking.is_empty():
			continue
		# A name the project already gives to a script of its own cannot be brought in: say which, and
		# offer no door that would copy a second one.
		var taken: Array[Dictionary] = HELPERS.clashes(lacking, HELPERS.LIBRARY_DIR, HELPERS.PROJECT_DIR, [], index)
		if not taken.is_empty():
			var clash_finding: Dictionary = _finding("warning", CHECK_ID, script_path,
				"%s calls a helper this project cannot add. %s" % [script_path.get_file(), HELPERS.clash_message(taken)],
				script_path.get_file())
			clash_finding["files"] = PackedStringArray()
			clash_finding["kind"] = CHECK_ID
			findings.append(clash_finding)
			continue
		var found: Dictionary = _finding("warning", CHECK_ID, script_path,
			"%s calls %s, which this project does not hold - it will not run until the script is added." % [
				script_path.get_file(), ", ".join(lacking)], script_path.get_file())
		found["files"] = lacking
		found["kind"] = CHECK_ID
		findings.append(found)
	findings.append_array(autoload_name_findings(pack_sources, held_autoloads()))


## The door "Add it to the project": copies the scripts the finding names from the library.
static func add_to_project(finding: Dictionary) -> Dictionary:
	var wanted: PackedStringArray = PackedStringArray(finding.get("files", PackedStringArray()))
	if wanted.is_empty():
		return {"ok": false, "message": "Nothing to add - re-run the check."}
	var copied: PackedStringArray = HELPERS.copy_into_project(wanted)
	if copied.is_empty():
		return {"ok": false, "message": "The scripts could not be copied from the library."}
	if Engine.has_singleton("EditorInterface"):
		(Engine.get_singleton("EditorInterface") as Object).call("get_resource_filesystem").call("scan")
	return {"ok": true, "message": "Added %s to eventsheet_addons/." % ", ".join(copied)}


## Every global the project registers, as {name: path} with the leading `*` (the singleton flag) cut off.
static func held_autoloads() -> Dictionary:
	var out: Dictionary = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var setting: String = str(property.get("name", ""))
		if setting.begins_with("autoload/"):
			out[setting.trim_prefix("autoload/")] = str(ProjectSettings.get_setting(setting, "")).trim_prefix("*")
	return out


## A behaviour pack in the project says in its own description the global it is meant to be registered
## as ("Ships as the Quests autoload"). When the project already registers that name for something else,
## the pack's rows call into the wrong script. {pack script path: its text} and {global: path} in,
## findings out. Quiet when the global is the pack's own script, or a scene that holds it. The Game
## Settings pack has a finer check of its own (it knows which calls would fail), so `Settings` is left to it.
static func autoload_name_findings(pack_sources: Dictionary, autoloads: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pattern: RegEx = RegEx.create_from_string("as the ([A-Za-z_][A-Za-z0-9_]*) autoload")
	var paths: Array = pack_sources.keys()
	paths.sort()
	for script_path: String in paths:
		var found: RegExMatch = pattern.search(str(pack_sources[script_path]))
		if found == null:
			continue
		var global_name: String = found.get_string(1)
		if global_name == "Settings" or not autoloads.has(global_name):
			continue
		var held: String = str(autoloads[global_name])
		if held == script_path or (held.get_extension() == "tscn" and EventSheetProjectDoctor.source_of(held).contains(script_path)):
			continue
		var finding: Dictionary = _finding("info", CHECK_ID, script_path,
			EventSheetL10n.translate("%s is meant to be registered as the global %s, but this project already registers that name for %s. The rows call into whichever script holds the name. Rename one of the two globals in Project Settings > Globals.") % [
				script_path.get_file(), global_name, held], script_path.get_file())
		finding["files"] = PackedStringArray()
		finding["kind"] = CHECK_ID
		out.append(finding)
	return out
