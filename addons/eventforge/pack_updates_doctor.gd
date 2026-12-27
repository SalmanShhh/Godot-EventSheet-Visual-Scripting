# Godot EventSheets - the Doctor's note about behaviours that differ from the plugin's library.
#
# A behaviour is copied into the project once, so a newer version of the plugin leaves the project's copy as
# it was. One note names those copies, whether an older plugin wrote them or somebody changed them, and its
# door opens the Behaviour library on them. A note, never a warning: an older copy goes on working. The files
# are compared on a worker thread. Reached by path, with no class_name of its own.
@tool
extends "res://addons/eventforge/doctor_section.gd"

const CHECK_ID := "behaviour-updates"
const UPDATE_PATH := "res://addons/eventsheet/ace/pack_update.gd"
## The most names the note gives; the rest are counted.
const NAMED: int = 3


static func check(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if EventSheetPackLibrary.exists():
		var differing: Dictionary = await EventSheetProjectDoctor.in_background(func() -> Dictionary: return load(UPDATE_PATH).differing())
		findings.append_array(report(differing))


## The one note for what pack_update.gd's `differing` found, or none. The loose helper scripts count as one.
static func report(differing: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if differing.is_empty():
		return out
	var folders: Array = differing.keys()
	var first: String = folders[0]
	var opens: String = EventSheetPackCatalog.main_script_for(first) if first != EventSheetPackLibrary.HELPERS_FOLDER \
		else EventSheetPackLibrary.PROJECT_ROOT.path_join(differing[first]["changed"][0])
	var names: PackedStringArray = PackedStringArray()
	for folder: String in folders:
		# A name is read from the behaviour's script, so only the ones that are said are read.
		names.append(folder if names.size() >= NAMED
			else EventSheetL10n.translate("Helper scripts") if folder == EventSheetPackLibrary.HELPERS_FOLDER
			else str(EventSheetPackCatalog.describe(folder).get("name", folder)))
	var message: String = EventSheetL10n.counted("1 behaviour differs from the library's version:",
		"%d behaviours differ from the library's version:", names.size())
	out.append(_finding("info", CHECK_ID, opens,
		"%s %s." % [message, EventSheetProjectDoctor._named_with_rest(names, NAMED)], ""))
	return out
