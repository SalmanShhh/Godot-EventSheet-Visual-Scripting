@tool
class_name EventSheetRenameRefactor
extends RefCounted
# Rename refactoring across the whole sheet model. Two surfaces, bundled because both are "renaming":
#  - rename_variable_references, the uses of a variable whose declaration the variables tree just renamed.
#  - the "Rename Everywhere" writer (rename_everywhere) which renames a symbol via the EventSheetRefactor
#    core in the open sheet AND every project sheet that includes it (rename_in_includers). The window
#    in front of it is the rename receipt (dock/rename_receipt.gd), for a variable and a function alike;
#    the inline name fields call the writer directly.
# Extracted from event_sheet_dock.gd; the sheet + path state, the mutation funnel, status, and title-strip
# refresh it needs stay on the dock, reached through _dock.

const SCENE_VALUES_PATH: String = "res://addons/eventsheet/editor/dock/scene_values.gd"
const CLASH_PATH: String = "res://addons/eventsheet/editor/rename_clash.gd"

var _dock: Control = null
## The last rename's places - {moved, touched, callers, scenes} - which the receipt after it lists.
var _last_done: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock


## Renames a variable everywhere the sheet uses it, so a rename never silently breaks compiled code.
## Returns the number of replacements. Call inside the same undoable edit as the rename.
func rename_variable_references(old_name: String, new_name: String) -> int:
	if old_name.is_empty() or old_name == new_name or _dock._current_sheet == null:
		return 0
	return EventSheetRefactor.rename_symbol(_dock._current_sheet, old_name, new_name, true)


## The full rename: validate, undoably rewrite the open sheet, then rewrite + save every project sheet
## whose `includes` lists this one (Replace-in-Project contract: closed sheets save directly, the status
## names every touched file). Public because the receipt's button and the inline name fields are the
## same gesture, and two writers for one promise is how they come to disagree. `also` runs inside the
## same edit after the rename, so one Ctrl+Z takes back both.
func rename_everywhere(old_name: String, new_name: String, also: Callable = Callable(), other_files: Dictionary = {}) -> bool:
	if _dock._current_sheet == null:
		return false
	var problem: String = EventSheetRefactor.validate_new_name(_dock._current_sheet, old_name, new_name)
	if not problem.is_empty():
		_dock._set_status(problem, true)
		return false
	var clash: String = clash_line(old_name, new_name)
	if not clash.is_empty():
		_dock._set_status(clash, true)
		return false
	var moved: Array[int] = [0, 0]
	# The scenes that store a value for an exported variable go with it, in this same undo step.
	var scenes: Dictionary = load(SCENE_VALUES_PATH).stored_for(_dock, old_name, new_name)
	var renamed: bool = _dock._perform_undoable_sheet_edit(
		EventSheetL10n.translate("Rename %s") % old_name, func() -> bool:
			var renaming: Dictionary = EventSheetRefactor.rename_member(_dock._current_sheet, old_name, new_name)
			moved[0] = int(renaming["count"]) + int(renaming["supers"])
			moved[1] = int(renaming["left"])
			if moved[0] > 0 and also.is_valid():
				also.call()
			return moved[0] > 0, scenes.get("edits", {}).merged(other_files))
	if not renamed:
		_dock._set_status(EventSheetL10n.translate("\"%s\" appears nowhere in this sheet.") % old_name, true)
		return false
	var touched: PackedStringArray = PackedStringArray()
	if not _dock._current_sheet_path.is_empty():
		touched = rename_in_includers(old_name, new_name, EventSheetProjectFind.list_project_sheets())
	# A sheet kept as a resource writes a script of its own, which is not another script that uses the name.
	var own_script: String = str(_dock._current_sheet.external_source_path)
	if own_script.is_empty() and not _dock._current_sheet_path.is_empty():
		own_script = EventSheetProjectDoctor.output_path_for(_dock._current_sheet_path)
	var callers: PackedStringArray = hand_written_callers(old_name, own_script,
		str(_dock._current_sheet.custom_class_name))
	_last_done = {"moved": moved[0], "touched": touched, "callers": callers, "scenes": scenes}
	_dock._refresh_title_strip()
	for path: Variant in other_files:
		if callers.has(str(path).get_file()):
			callers.remove_at(callers.find(str(path).get_file()))
	_last_done["callers"] = callers
	_last_done["undone"] = other_files.keys()
	var scene_tail: String = load(SCENE_VALUES_PATH).status_tail(scenes)
	var scripts_left: String = "" if callers.is_empty() else EventSheetL10n.translate(
		"Check %s: hand-written code still uses %s there and was not changed.") % [named(callers), old_name] + " "
	# The files to look at lead: the status line is cut at its far end.
	_dock._set_status(scripts_left + done_text(moved[0], touched) + left_text(old_name, moved[1])
		+ ("" if scene_tail.is_empty() else " " + scene_tail))
	return true


## The line that stops a rename of a member of the open sheet, "" when the new name is free: in its own
## script and in every sheet that includes it, which takes the renamed rows whether it says the name
## itself or not. `reader` is one already made for the open sheet; `includers` the sheets_including() it.
func clash_line(old_name: String, new_name: String, reader: RefCounted = null, includers: Variant = null) -> String:
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet == null or old_name == new_name or not new_name.is_valid_unicode_identifier():
		return ""
	var clash: GDScript = load(CLASH_PATH)
	var file: String = "" if not sheet.external_source_path.is_empty() else _dock._current_sheet_path.get_file()
	var said: String = clash.member_line(sheet, old_name, new_name, file, reader)
	if not said.is_empty() or _dock._current_sheet_path.is_empty():
		return said
	return clash.includers_line(includers if includers is PackedStringArray
		else sheets_including(EventSheetProjectFind.list_project_sheets()), old_name, new_name)


## The inline name field's commit. A name no scene stores a value under is renamed on the spot; an exported
## variable that scenes do store a value for opens the rename window instead, so the scenes are listed
## before anything is written.
func rename_in_place(old_name: String, new_name: String) -> bool:
	if load(SCENE_VALUES_PATH).stored_for(_dock, old_name, "").get("counts", {}).is_empty():
		return rename_everywhere(old_name, new_name)
	_dock.open_rename_receipt(old_name, new_name)
	return false


## The status line after a rename. "One Ctrl+Z takes all of it back" is only true while nothing
## outside this sheet was written: an includer the rename saved to disk is outside this sheet's undo
## step, so the sentence then says what Ctrl+Z reaches and names what it does not.
static func done_text(moved: int, touched: PackedStringArray) -> String:
	if touched.is_empty():
		return EventSheetL10n.translate("%d row(s) renamed - one Ctrl+Z takes all of it back.") % moved
	return EventSheetL10n.translate("%d row(s) renamed - one Ctrl+Z takes back this sheet's rows. Also written and saved, which Ctrl+Z does not undo: %s.") % [
		moved, ", ".join(touched)]


## What the status line adds when uses of the name were left as they are, "" when none were.
static func left_text(old_name: String, left: int) -> String:
	return "" if left <= 0 else " " + EventSheetL10n.translate("Left as they are: %d use(s) of %s on other objects or in quotes.") % [left, old_name]


## The receipt after the rename: what happened, and the places it happened in. The last rename's
## places are kept by rename_everywhere, so what is listed is what was written.
func show_done(old_name: String, new_name: String) -> ConfirmationDialog:
	return show_receipt(old_name, new_name, int(_last_done.get("moved", 0)),
		_last_done.get("touched", PackedStringArray()), _last_done.get("callers", PackedStringArray()),
		_last_done.get("scenes", {}), _last_done.get("undone", []))


## The receipt for any rename that moved rows: how many places in this sheet, the other files it
## wrote and saved, and the hand-written files it left for a person to check. A group rename shows the
## same window with the Set/Is Group Active rows that followed it.
func show_receipt(old_name: String, new_name: String, moved: int, touched: PackedStringArray,
		callers: PackedStringArray = PackedStringArray(), scenes: Dictionary = {}, scripts: Array = []) -> ConfirmationDialog:
	var places: Array = [[EventSheetL10n.translate("this sheet"),
		EventSheetL10n.translate("1 place") if moved == 1 else EventSheetL10n.translate("%d places") % moved]]
	for file: String in touched:
		places.append([file, EventSheetL10n.translate("saved")])
	for path: Variant in scripts:
		places.append([str(path).get_file(), EventSheetL10n.translate("saved, Ctrl+Z puts it back")])
	for file: String in callers:
		places.append([EventSheetL10n.translate("%s - not changed") % file, EventSheetL10n.translate("check it")])
	var scene_values: GDScript = load(SCENE_VALUES_PATH)
	for path: Variant in scenes.get("edits", {}):
		places.append([scene_values.shown(str(path)), EventSheetL10n.translate("%d kept") % int(scenes["counts"].get(path, 0))])
	for entry: Dictionary in scenes.get("unchanged", []):
		places.append([EventSheetL10n.translate("%s - not changed") % scene_values.shown(str(entry["path"])), EventSheetL10n.translate("open it")])
	var wrote_scenes: bool = not scenes.get("edits", {}).is_empty()
	var scene_backup: String = EventSheetL10n.translate(
		"A copy of each scene's old text is also kept in Godot's user data folder, in eventsheet_backups.")
	return load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Renamed %s to %s") % [old_name, new_name],
		"say": EventSheetL10n.translate("Changed %d place(s) in %d sheet(s).") % [moved, 1 + touched.size() + scripts.size()],
		"list": places,
		"note": (EventSheetL10n.translate("Ctrl+Z undoes all of it, the scenes included.") + " " + scene_backup) if wrote_scenes and touched.is_empty()
			else (EventSheetL10n.translate("Ctrl+Z undoes all of it in this sheet.") if touched.is_empty()
			else EventSheetL10n.translate("Ctrl+Z undoes all of it in this sheet. Other sheets were saved, each with a backup: open one and use Tools > Sheet Backups to get its old version back.")
				+ ("" if not wrote_scenes else " " + EventSheetL10n.translate("The scenes go back with Ctrl+Z too.") + " " + scene_backup)),
		"glyph": "✓",
		"main": EventSheetL10n.translate("OK"),
		"cancel": "",
	})


## The code a rename did NOT touch: the project's other scripts that use the old name, by file name,
## listed so the one decision the plugin must not make alone is made by somebody who can.
##
## It renames nothing here. The words say "check", because a file listed here may be using a name of its
## own that happens to share the spelling. The look-up is the Rename window's: a use in code, never a text
## in quotes or a node path, and a variable as well as a call. A script with a variable of that name is
## listed only when it also reads it off something (`other.coins`).
static func hand_written_callers(old_name: String, own_script: String, class_word: String = "") -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if old_name.strip_edges().is_empty():
		return names
	var reader: GDScript = load(EventSheetRenameReceipt.OTHER_FILES_PATH)
	var said: RegEx = RegEx.create_from_string("(*UCP)\\b%s\\b" % old_name)
	var read_off: RegEx = RegEx.create_from_string("(*UCP)\\.%s\\b" % old_name)
	var declared: RegEx = RegEx.create_from_string("(*UCP)(?m)^(?:@\\w+(?:\\([^)]*\\))?\\s+)*(?:static\\s+)?(?:var|const)\\s+%s\\b" % old_name)
	var markers: PackedStringArray = PackedStringArray([own_script, class_word])
	for path: String in EventSheetFindReferences.project_scripts():
		if path == own_script:
			continue
		var source: String = FileAccess.get_file_as_string(path)
		if said.search(source) == null or (declared.search(source) != null and read_off.search(source) == null):
			continue
		if EventSheetRenameReceipt.FUNCTION_LOCKS.is_shipped_pack_file(path) and not EventSheetRenameReceipt._refers_to(source, markers):
			continue
		if not (reader.uses(source, old_name, class_word) as Array).is_empty():
			names.append(path.get_file())
	return names


## A few file names for one status line, the rest counted.
static func named(files: PackedStringArray) -> String:
	if files.size() <= 6:
		return ", ".join(files)
	return "%s, +%d" % [", ".join(files.slice(0, 6)), files.size() - 6]


## The candidate sheets whose `includes` lists the open sheet.
func sheets_including(candidate_paths: PackedStringArray) -> PackedStringArray:
	var listed: PackedStringArray = PackedStringArray()
	for sheet_path: String in candidate_paths:
		var other: EventSheetResource = load(sheet_path) as EventSheetResource if sheet_path != _dock._current_sheet_path else null
		if other != null and other.includes.has(_dock._current_sheet_path) and not listed.has(sheet_path):
			listed.append(sheet_path)
	return listed


## Every candidate sheet a rename WOULD rewrite and save: the ones whose `includes` lists the open
## sheet and that say the name. Sorted, and the answer is worked out BY DOING IT on a throwaway copy
## through the very function the button runs, so a receipt promising three files and a button writing
## four cannot happen.
##
## It is the third thing the receipt has to list. The two cards say what moves in this sheet and what
## is named and left alone; these are files that are neither - they are written, they are saved, and
## they are outside the one Ctrl+Z the status line promises.
func includers_of(old_name: String, new_name: String,
		candidate_paths: PackedStringArray) -> PackedStringArray:
	var listed: PackedStringArray = PackedStringArray()
	if old_name.strip_edges().is_empty() or new_name.strip_edges().is_empty():
		return listed
	for sheet_path: String in candidate_paths:
		if sheet_path == _dock._current_sheet_path or listed.has(sheet_path):
			continue
		var other: EventSheetResource = load(sheet_path) as EventSheetResource
		if other == null or not other.includes.has(_dock._current_sheet_path):
			continue
		var trial: EventSheetResource = other.duplicate(true)
		if trial != null and EventSheetRefactor.rename_symbol(trial, old_name, new_name, true) > 0:
			listed.append(sheet_path)
	listed.sort()
	return listed


## Rewrites + saves every candidate sheet whose `includes` lists the open sheet (closed sheets save
## directly - the Replace-in-Project contract).
func rename_in_includers(old_name: String, new_name: String, candidate_paths: PackedStringArray) -> PackedStringArray:
	var touched: PackedStringArray = PackedStringArray()
	for sheet_path: String in candidate_paths:
		if sheet_path == _dock._current_sheet_path:
			continue
		var held: bool = _dock._external_watcher.held_unsaved(sheet_path)
		# Read from the file, not from the loader's cache, which may be older than what is on disk now.
		var other: EventSheetResource = ResourceLoader.load(sheet_path, "",
			ResourceLoader.CACHE_MODE_REUSE if held else ResourceLoader.CACHE_MODE_REPLACE) as EventSheetResource
		if other == null or not other.includes.has(_dock._current_sheet_path):
			continue
		if held:
			var left: String = EventSheetL10n.translate("%s has changes that are not saved, so it was left as it is and still uses %s.") % [sheet_path.get_file(), old_name]
			push_warning(left)
			_dock._set_status_notice.call_deferred(left)
			continue
		if EventSheetRefactor.rename_symbol(other, old_name, new_name, true) > 0:
			# Claim the rename only when the save landed - an unchecked save reported the
			# includer as renamed while the file still used the old symbol (silent breakage
			# at the NEXT compile of that sheet). Closed sheets have no undo: ring first.
			EventSheetBackups.backup_sheet(sheet_path)
			if ResourceSaver.save(other, sheet_path) == OK:
				touched.append(sheet_path.get_file())
				_dock._external_watcher.wrote(sheet_path, other)
			else:
				push_warning("EventSheets: rename could not save %s - it still uses '%s'." % [sheet_path, old_name])
	return touched
