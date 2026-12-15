# EventForge - a function opened from a script is rows, not a card of code.
#
# Five shapes of function used to stay as the block of code they were read from, each for a reason that had
# nothing to do with the code in it:
#
#   - an engine callback no trigger could read (a `_notification` that stops early before it tests which
#     notification arrived) was skipped as engine structure, though it is a function like any other;
#   - a `while true:` that waits on a timer is a beat only when nothing is handed to it, and one that takes a
#     parameter is a helper that loops;
#   - a return type with a dot in it (`-> BaseMaterial3D.BlendMode`) did not match the head pattern at all;
#   - annotation lines the sheet does not write back the way they were written (the older `#` spelling, or a
#     line of prose that opens with `@ace_`) kept the whole function as code, where they can simply ride on it;
#   - and a statement or a call whose object is wrapped in a cast, or is itself the answer of a call, read as
#     the line it was written as instead of in words.
#
# Every fixture must also come back byte for byte: a reading that moved a byte is not a reading.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "function_cards_test"

const GUARDED_NOTIFICATION := "extends Node\n\nvar _previewing: bool = false\n\n\nfunc stop_preview() -> void:\n\t_previewing = false\n\n\nfunc _notification(what: int) -> void:\n\tif not Engine.is_editor_hint() or not _previewing:\n\t\treturn\n\tif what == NOTIFICATION_EXIT_TREE:\n\t\tstop_preview()\n\telif what == NOTIFICATION_EDITOR_PRE_SAVE:\n\t\tprint(\"saving\")\n"

const LOOPING_HELPER := "extends Node\n\nvar _run: int = 0\n\n\nfunc _repeat(run: int) -> void:\n\twhile true:\n\t\tawait get_tree().create_timer(0.5).timeout\n\t\tif run != _run:\n\t\t\treturn\n\t\tprint(run)\n"

const DOTTED_RETURN := "extends Node\n\n\nstatic func blend(mode: String) -> BaseMaterial3D.BlendMode:\n\tif mode == \"add\":\n\t\treturn BaseMaterial3D.BLEND_MODE_ADD\n\treturn BaseMaterial3D.BLEND_MODE_MIX\n"

const KEPT_ANNOTATIONS := "extends RefCounted\n\n# @ace_action\n# @ace_name(\"Heal\")\n# @ace_icon(\"res://icon.svg\")\n## Restores health by an amount.\nfunc heal(amount: int) -> void:\n\tprint(amount)\n"

const CAST_AND_ANSWER := "extends Node\n\nvar rows: Dictionary = {}\n\n\nfunc show_all() -> void:\n\tvar row: Control = Control.new()\n\t(row as Button).visible = rows.has(\"a\")\n\tEditorInterface.get_editor_settings().set_project_metadata(\"eventsheets\", \"k\", 1)\n"


static func run() -> bool:
	var rows: Array = []
	for shape: Array in [
		["a guarded _notification opens as a function", GUARDED_NOTIFICATION, ["_notification", "stop_preview"]],
		["a loop that takes a parameter opens as a function", LOOPING_HELPER, ["_repeat"]],
		["a dotted return type opens as a function", DOTTED_RETURN, ["blend"]],
		["annotation lines the sheet cannot write back ride on the function", KEPT_ANNOTATIONS, ["heal"]],
	]:
		var summary: Dictionary = _summary(str(shape[1]))
		rows.append([str(shape[0]) + " (no function is left as code)", summary["raw"], []])
		rows.append([str(shape[0]) + " (it is a function of the sheet)", summary["functions"], shape[2]])
		rows.append([str(shape[0]) + " (it writes its own bytes back)", summary["round_trips"], true])
	var words: Dictionary = _words(CAST_AND_ANSWER)
	rows.append(["a property set through a cast reads as the Set it is", words.get("cast", ""), "Set visible to rows.has(\"a\")"])
	rows.append(["a call on the answer of a call reads in words", words.get("answer", ""), "set project metadata \"eventsheets\", \"k\", 1"])
	return SUPPORT.pins(P, rows)


static func _summary(source: String) -> Dictionary:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	var names: Array = []
	for entry: Variant in sheet.functions:
		if entry is EventFunction:
			names.append((entry as EventFunction).function_name)
	for entry: Variant in sheet.events:
		if entry is EventRow and not (entry as EventRow).trigger_id.is_empty():
			var trigger: String = (entry as EventRow).trigger_id
			if trigger.begins_with("OnNotification"):
				names.append("_notification")
	names.sort()
	var raw: Array = []
	for row: Variant in sheet.events:
		if row is RawCodeRow:
			var code: String = (row as RawCodeRow).code
			if code.begins_with("func ") or code.begins_with("static func "):
				raw.append(code.split("\n")[0])
	var path: String = SUPPORT.own_path("_function_cards.gd")
	sheet.external_source_path = path
	var emitted: String = SUPPORT.compile_output(sheet, path)
	return {"functions": names, "raw": raw, "round_trips": emitted == source}


static func _words(source: String) -> Dictionary:
	var cast: Dictionary = EventSheetSentence.statement("(row as Button).visible = rows.has(\"a\")")
	var answer: Dictionary = EventSheetSentence.call_on_answer_words({
		"target": "EditorInterface.get_editor_settings()", "method": "set_project_metadata",
		"args": "\"eventsheets\", \"k\", 1"})
	return {"cast": _joined(cast), "answer": _joined(answer), "source": source}


static func _joined(sentence: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for segment: Variant in sentence.get("segments", []):
		parts.append(str((segment as Dictionary).get("text", "")))
	return "".join(parts)
