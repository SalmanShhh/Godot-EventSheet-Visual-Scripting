# Godot EventSheets - what Save of the scripts window writes into one script of yours.
#
# The window holds ticks, sentences and old names until Save. Here they become one new text, written
# once: a script is read again first, and nothing is written when it changed on disk, when Godot's
# script editor holds changes of its own, when the file cannot be written or when a member is gone.
# The write goes through a temporary file, so a script is never left half written.
#
# Loaded by path by the scripts window. No class_name.
@tool
extends RefCounted

const SAFE_FILE_PATH := "res://addons/eventforge/safe_file.gd"
const SENTENCE_BOX_PATH := "res://addons/eventsheet/editor/dock/sentence_box.gd"
const ANNOTATION_WRITER_PATH := "res://addons/eventsheet/ace/annotation_writer.gd"
const EVENTSHEETS_API_PATH := "res://addons/eventsheet/api/eventsheets.gd"
const FAILURE_WORDS_PATH := "res://addons/eventforge/failure_words.gd"


## Writes into `path`, whose text the window read as `seen`: `sentences` and `ticks` are annotation
## writer edits, `old_names` is {function: the name it used to have}. `unsaved` is {path: true} for the
## scripts with unsaved changes in Godot's script editor.
## Returns {ok, changed_on_disk, reason, said}: `said` names what was written, one string each.
static func write(path: String, seen: String, sentences: Array, ticks: Array, old_names: Dictionary,
		unsaved: Dictionary) -> Dictionary:
	var result: Dictionary = {"ok": false, "changed_on_disk": false, "reason": "", "said": PackedStringArray()}
	var safe_file: GDScript = load(SAFE_FILE_PATH)
	var blocked: String = load(SENTENCE_BOX_PATH).writable_reason(path, unsaved)
	if not blocked.is_empty():
		result["reason"] = blocked
		return result
	if not FileAccess.file_exists(path):
		result["reason"] = EventSheetL10n.translate("%s is no longer on disk, so nothing was written to it.") % path.get_file()
		return result
	if FileAccess.get_file_as_string(path) != seen:
		result["changed_on_disk"] = true
		result["reason"] = EventSheetL10n.translate("%s changed on disk since this window read it. It has been read again: check its rows, then press Save.") % path.get_file()
		return result
	if safe_file.is_foreign_text(path):
		result["reason"] = EventSheetL10n.translate("%s is not UTF-8 text, so it is left alone.") % path.get_file()
		return result
	var writer: GDScript = load(ANNOTATION_WRITER_PATH)
	var text: String = seen
	var said: PackedStringArray = PackedStringArray()
	# Sentences first and ticks after: a member that is left out keeps the sentence just written.
	for edits: Array in [sentences, ticks]:
		if edits.is_empty():
			continue
		var written: Dictionary = writer.apply(text, edits)
		if not bool(written.get("ok", false)) or not (written.get("skipped", []) as Array).is_empty():
			result["reason"] = EventSheetL10n.translate("Not found: %s.") % ", ".join(PackedStringArray(written.get("skipped", [])))
			return result
		text = str(written.get("source", text))
		for edit: Variant in edits:
			var lines: PackedStringArray = writer.annotation_lines(edit as Dictionary)
			for line: String in lines:
				said.append("%s above %s" % [line, str((edit as Dictionary).get("member", ""))])
			if lines.is_empty() and (edit as Dictionary).has("hidden"):
				said.append(EventSheetL10n.translate("the members are shown again"))
	for member: Variant in old_names:
		var shim: Dictionary = writer.forwarding_shim(text, str(old_names[member]), str(member))
		if not bool(shim.get("ok", false)):
			result["reason"] = "%s: %s" % [path.get_file(), str(shim.get("reason", ""))]
			return result
		text = str(shim.get("source", text))
		said.append("func %s()" % str(old_names[member]))
	if text == seen:
		result["ok"] = true
		return result
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	EventSheetBackups.backup_sheet(path)
	var outcome: int = safe_file.write(path, safe_file.text_bytes(text, safe_file.starts_with_bom(bytes)))
	if outcome == safe_file.DAMAGED:
		result["reason"] = EventSheetL10n.translate("%s could not be written and may be incomplete. The new text is in %s.") % [path.get_file(), path.get_file() + str(safe_file.TEMP_ENDING)]
		return result
	if outcome != safe_file.WRITTEN:
		result["reason"] = load(FAILURE_WORDS_PATH).save_failed(path, ERR_FILE_CANT_WRITE)
		return result
	load(EVENTSHEETS_API_PATH)._script_was_written(path)
	result["ok"] = true
	result["said"] = said
	return result
