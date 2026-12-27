# Godot EventSheets - which version of the game wrote a save, and what a newer save does.
#
# The Save System records the game version and the time on every write, with no row for it. These
# checks hold what that must not change (the keys a project lists, the backup ring), what it
# answers for any slot, and the question Load Game asks before it applies a newer save.
@tool
class_name SaveNewerVersionTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/save_system/save_system_addon.gd"
const VERSION_SETTING := "application/config/version"
const FORMATS: PackedStringArray = ["config", "json", "binary", "csv", "ini", "xml"]


## Hears every error Godot reports while it is added, those of a script included.
class Ear extends Logger:
	var heard: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_notify: bool, _type: int, _traces: Array) -> void:
		heard.append(rationale if not rationale.is_empty() else code)


static func run() -> bool:
	var ok: bool = true
	var project_version: Variant = ProjectSettings.get_setting(VERSION_SETTING, "")
	ok = _comparing_versions() and ok
	ok = _what_a_write_records() and ok
	ok = _keys_stay_as_they_were() and ok
	ok = _backups_do_not_churn() and ok
	ok = _older_files() and ok
	for fmt: String in FORMATS:
		ok = _damaged_records(fmt) and ok
	for fmt: String in FORMATS:
		ok = _stopping_a_load(fmt, "") and ok
	ok = _stopping_a_load("config", "a pass") and ok
	ok = _stopping_a_load("binary", "a pass") and ok
	ok = _going_on() and ok
	ok = _a_file_removed_from_outside() and ok
	for fmt: String in FORMATS:
		ok = _a_slot_taken_over_stays_this_games_own(fmt) and ok
	ok = _taken_over_between_save_versions() and ok
	ok = _the_picker_says_so() and ok
	ok = _nothing_connected() and ok
	ok = _both_triggers() and ok
	ok = _a_value_saved_before_the_load() and ok
	ok = _answers_that_are_not_a_stop() and ok
	ProjectSettings.set_setting(VERSION_SETTING, project_version)
	return ok


static func _comparing_versions() -> bool:
	var ok: bool = true
	var system: Node = _system("compare")
	for row: Array in [
		["1.10.0", "1.9.0", true], ["1.9.0", "1.10.0", false], ["2", "1.9.9", true],
		["1.2", "1.2.0", false], ["1.2.0", "1.2", false], ["1.2.0.1", "1.2", true], ["1.02", "1.2", false],
		["1.0.0", "1.0.0-beta", true], ["1.0.0-beta", "1.0.0", false], ["1.0.1-beta", "1.0.0", true],
		["1.0.0-beta.10", "1.0.0-beta.2", true], ["1.0.0-beta10", "1.0.0-beta2", true],
		["1.0.0-rc.1", "1.0.0-beta.4", true], ["1.0.0-beta", "1.0.0-beta", false],
		["v1.3", "1.2", true], ["1.2.0+build9", "1.2.0", false], [" 1.3 ", "1.2", true],
		["99999999999999999999999.0", "1.0", true], ["1.0", "99999999999999999999999.0", false],
		["", "1.0", false], ["1.0", "", false], ["", "", false],
		["zebra", "1.0", false], ["2.0", "zebra", false], ["2..0", "1.0", false], ["2.", "1.0", false],
		["2.0 final", "1.0", false], ["2,5", "1.0", false], ["-2", "1", false], ["2.0b", "1.0", false],
	]:
		ok = _check("%s newer than %s" % [row[0], row[1]], system.call("_version_is_newer", row[0], row[1]), row[2]) and ok
	_cleanup(system)
	return ok


static func _what_a_write_records() -> bool:
	var ok: bool = true
	for fmt: String in FORMATS:
		var system: Node = _system("records_%s" % fmt, fmt)
		_play_version("1.4.2")
		var before: int = int(Time.get_unix_time_from_system())
		system.save_value("coins", 7)
		ok = _check("%s: Save Value alone records the version" % fmt, system.slot_game_version(0), "1.4.2") and ok
		ok = _check("%s: and the time" % fmt, system.slot_saved_time(0) >= before and system.slot_saved_time(0) <= before + 5, true) and ok
		ok = _check("%s: near the file's own time" % fmt, absi(system.slot_saved_time(0) - system.slot_modified_time(0)) <= 2, true) and ok
		_play_version("1.5.0")
		system.save_value("coins", 8)
		ok = _check("%s: the last writer is the one recorded" % fmt, system.slot_game_version(0), "1.5.0") and ok
		system.copy_slot(0, 1)
		ok = _check("%s: a copy keeps the record" % fmt, [system.slot_game_version(1), system.slot_saved_time(1)], ["1.5.0", system.slot_saved_time(0)]) and ok
		_play_version("")
		ok = _check("%s: a game with no version finds nothing newer" % fmt, system.slot_is_from_a_newer_version(0), false) and ok
		system.save_value("coins", 9)
		ok = _check("%s: and records the time only" % fmt, [system.slot_game_version(0), system.slot_saved_time(0) >= before], ["", true]) and ok
		system.slot = 1
		system.start_new_run(1)
		ok = _check("%s: Start New Run records its own write" % fmt, system.slot_game_version(1), "") and ok
		_cleanup(system)
	return ok


static func _keys_stay_as_they_were() -> bool:
	var ok: bool = true
	_play_version("2.0")
	for fmt: String in FORMATS:
		var system: Node = _system("keys_%s" % fmt, fmt)
		system.save_value("coins", 7)
		system.save_value("name", "Ada")
		ok = _check("%s: List Save Keys" % fmt, system.save_keys(), ["coins", "name"]) and ok
		ok = _check("%s: Save Key Count" % fmt, system.save_key_count(), 2) and ok
		ok = _check("%s: Read All" % fmt, system.read_all(), {"coins": 7, "name": "Ada"}) and ok
		ok = _check("%s: Has Save Key" % fmt, system.has_save_key("__saved_by"), false) and ok
		ok = _check("%s: Read Save File" % fmt, system.read_file(system.slot_path(0), fmt), {"coins": 7, "name": "Ada"}) and ok
		ok = _check("%s: Save Report counts the same keys" % fmt, str(system.save_report()).contains("in 2 keys"), true) and ok
		_cleanup(system)
	# A record handed to Use Upgraded Save is the sheet's own and is never written into.
	var upgraded: Node = _system("keys_upgraded")
	var record: Dictionary[String, int] = {"coins": 3}
	upgraded.use_upgraded_save(record)
	ok = _check("the sheet's own record is left as it was", record, {"coins": 3} as Dictionary[String, int]) and ok
	ok = _check("and a typed record is written", upgraded.read_all(), {"coins": 3}) and ok
	_cleanup(upgraded)
	return ok


## Saving the same value again only changes the time, which must not push a real backup out.
static func _backups_do_not_churn() -> bool:
	var ok: bool = true
	_play_version("2.0")
	for fmt: String in FORMATS:
		var system: Node = _system("churn_%s" % fmt, fmt)
		system.save_value("volume", 1)
		system.save_value("volume", 2)
		system.save_value("volume", 3)
		for again: int in 4:
			_age_record(system, fmt, 1000 + again)
			system.save_value("volume", 3)
		ok = _check("%s: the same value saved again keeps the older backups" % fmt, _backup_volumes(system, fmt), [3, 2]) and ok
		_cleanup(system)
	return ok


## Files with no record, as every save written before this one, answer plainly and load as before.
static func _older_files() -> bool:
	var ok: bool = true
	_play_version("1.0")
	var system: Node = _system("older")
	_write_text(system.slot_path(0), "[save]\n\ncoins=12\n__card={\n\"playtime\": 4.5\n}\n")
	ok = _check("no record: no version", system.slot_game_version(0), "") and ok
	ok = _check("no record: no time", system.slot_saved_time(0), 0) and ok
	ok = _check("no record: not newer", system.slot_is_from_a_newer_version(0), false) and ok
	ok = _check("no file: nothing, zero, false", [system.slot_game_version(5), system.slot_saved_time(5), system.slot_is_from_a_newer_version(5)], ["", 0, false]) and ok
	var log: Array = _listen(system, true)
	system.load_game()
	ok = _check("it loads without a question", log, ["loaded 0"]) and ok
	_write_text(system.slot_path(0), "[save]\n\ncoins=12\n__saved_by={\"game_version\": \"next one\"}\n")
	ok = _check("an odd version is shown and is not newer", [system.slot_game_version(0), system.slot_is_from_a_newer_version(0)], ["next one", false]) and ok
	_cleanup(system)
	return ok


## A record somebody edited by hand, or that is damaged: what cannot be read answers as if it were not there, and the
## rest of the record still counts. Nothing about it stops a load or a save.
static func _damaged_records(fmt: String) -> bool:
	var ok: bool = true
	_play_version("1.0")
	var ear := Ear.new()
	OS.add_logger(ear)
	var rows: Array = [
		["no time and no version in it", {"time": null, "game_version": null}, "", 0],
		["empty texts", {"time": "", "game_version": ""}, "", 0],
		["words for the time", {"time": "yesterday", "game_version": "1.0"}, "1.0", 0],
		["the time in quotes", {"time": "1700000000", "game_version": "1.0"}, "1.0", 1700000000],
		["lists", {"time": [5], "game_version": ["9.0"]}, "", 0],
		["tables", {"time": {"a": 5}, "game_version": {"a": "9.0"}}, "", 0],
		["yes and no", {"time": true, "game_version": false}, "", 0],
		["a version without quotes", {"time": 1700000000.0, "game_version": 0.5}, "0.5", 1700000000],
		["a time far too large", {"time": 1.0e300, "game_version": "1.0"}, "1.0", 0],
		["a time no date can hold", {"time": 4000000000000000000, "game_version": "1.0"}, "1.0", 0],
		["a time below zero", {"time": -5, "game_version": "1.0"}, "1.0", 0],
		["odd values under the other two names", {"time": 1700000000, "game_version": "1.0", "newer_version": null, "save_version": null}, "1.0", 1700000000],
		["and lists under them", {"newer_version": ["9.0"], "save_version": [9]}, "", 0],
		["an empty record", {}, "", 0],
		["a text as the whole record", "saved yesterday", "", 0],
		["a number as the whole record", 5, "", 0],
		["a list as the whole record", ["9.0", 5], "", 0],
		["nothing as the whole record", null, "", 0],
	]
	# Contents that JSON has no way to write.
	if fmt != "json":
		rows.append_array([
			["a time that is no number", {"time": NAN, "game_version": &"1.0"}, "1.0", 0],
			["a time without end", {"time": INF, "save_version": -INF}, "", 0],
			["the largest whole number", {"time": 9223372036854775807, "save_version": 9223372036854775807}, "", 0],
			["a table that holds numbers only", {5: 6} as Dictionary[int, int], "", 0],
			["a vector and bytes", {"time": Vector2(5, 6), "game_version": PackedByteArray([9])}, "", 0],
		])
	for row: Array in rows:
		var label: String = "%s, %s" % [fmt, row[0]]
		var system: Node = _system("damaged_%s" % fmt, fmt)
		_write_record(system, fmt, row[1])
		ok = _check("%s: version, time, newer" % label, [system.slot_game_version(0), system.slot_saved_time(0), system.slot_is_from_a_newer_version(0)], [row[2], row[3], false]) and ok
		ok = _check("%s: it is no key of the game" % label, system.save_keys(), ["coins"]) and ok
		var log: Array = _listen(system, true)
		system.load_game()
		system.save_value("coins", 8)
		ok = _check("%s: it loads and saves" % label, [log, system.load_value("coins", -1), system.slot_game_version(0), system.slot_saved_time(0) > 0], [["loaded 0"], 8, "1.0", true]) and ok
		_cleanup(system)
	# The rest of a record still says that the slot is newer.
	for record: Dictionary in [{"time": null, "game_version": "9.0"}, {"game_version": "9.0", "newer_version": null}, {"game_version": null, "newer_version": "9.0"}, {"game_version": 9.5, "time": []}, {"save_version": "9"}]:
		var newer: Node = _system("damaged_%s" % fmt, fmt)
		_write_record(newer, fmt, record)
		ok = _check("%s, %s: still newer" % [fmt, record], newer.slot_is_from_a_newer_version(0), true) and ok
		_cleanup(newer)
	OS.remove_logger(ear)
	ok = _check("%s: no error is printed" % fmt, ear.heard, PackedStringArray()) and ok
	return ok


## Writes slot 0 as somebody with a text editor could: one key of the game, and `record` where the pack keeps its own.
static func _write_record(system: Node, fmt: String, record: Variant) -> void:
	var path: String = system.slot_path(0)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var text: String = var_to_str(record).replace("\n", "")
	match fmt:
		"json":
			_write_text(path, JSON.stringify({"save": {"coins": 7, "__saved_by": record}}))
		"binary":
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			file.store_var({"save": {"coins": 7, "__saved_by": record}})
			file.close()
		"csv":
			_write_text(path, "coins,7\n__saved_by,\"%s\"\n" % text.replace("\"", "\"\""))
		"xml":
			_write_text(path, "<save section=\"save\">\n\t<entry key=\"coins\">7</entry>\n\t<entry key=\"__saved_by\">%s</entry>\n</save>\n" % text.xml_escape())
		_:
			_write_text(path, "[save]\n\ncoins=7\n__saved_by=%s\n" % text)


static func _stopping_a_load(fmt: String, encryption_key: String) -> bool:
	var ok: bool = true
	var label: String = "%s%s" % [fmt, " encrypted" if not encryption_key.is_empty() else ""]
	var system: Node = _system("stop_%s" % fmt, fmt)
	system.encryption_key = encryption_key
	_play_version("1.10.0")
	system.save_value("coins", 7)
	system.save_game()
	var newer_file: PackedByteArray = FileAccess.get_file_as_bytes(system.slot_path(0))
	var backups: int = system.slot_backup_count(0)

	_play_version("1.9.0")
	ok = _check("%s: the slot is from a newer version" % label, system.slot_is_from_a_newer_version(0), true) and ok
	var log: Array = _listen(system, true)
	system.load_game()
	ok = _check("%s: the load asks, and stops" % label, log, ["newer 0 1.10.0 1"]) and ok
	ok = _check("%s: Is Loading ends" % label, system.is_loading(), false) and ok
	ok = _check("%s: Safe To Save Now says no" % label, system.can_save_now(), false) and ok
	log.clear()
	system.save_value("coins", 0)
	system.save_game()
	system.autosave_interval = 1.0
	system._process(2.0)
	system.set_slot_detail("chapter", "One")
	system.remove_save_key("coins")
	system.clear_slot_keys()
	system.use_upgraded_save({"coins": 0})
	var refusal: String = "failed 0 slot 0 holds a newer save and was left alone (it was saved by version 1.10.0, and this game is version 1.9.0)."
	ok = _check("%s: every write is refused, with the reason" % label, log, [refusal, refusal, refusal, refusal, refusal, refusal, refusal]) and ok
	ok = _check("%s: Last Save Problem says it too" % label, str(system.last_save_problem()).begins_with("slot 0 holds a newer save"), true) and ok
	ok = _check("%s: the newer file is untouched" % label, FileAccess.get_file_as_bytes(system.slot_path(0)) == newer_file, true) and ok
	ok = _check("%s: and so are its backups" % label, system.slot_backup_count(0), backups) and ok

	log.clear()
	system.slot = 1
	ok = _check("%s: another slot can be saved" % label, system.can_save_now(), true) and ok
	system.save_value("coins", 1)
	system.slot = 0
	system.save_value("coins", 0)
	ok = _check("%s: coming back to the newer slot changes nothing" % label, log, [refusal]) and ok

	_play_version("1.10.0")
	log.clear()
	system.load_game()
	ok = _check("%s: the newer game loads its save" % label, log, ["loaded 0"]) and ok
	ok = _check("%s: with its values" % label, system.load_value("coins", -1), 7) and ok
	system.save_value("coins", 8)
	ok = _check("%s: and saves again" % label, system.load_value("coins", -1), 8) and ok
	_cleanup(system)
	return ok


## The acts that go on with a slot whose load was stopped.
static func _going_on() -> bool:
	var ok: bool = true
	for act: String in ["delete", "new run", "load", "backup", "copy"]:
		var system: Node = _system("going_on")
		system.save_version = 1
		_play_version("1.0")
		system.save_value("coins", 1)
		system.copy_slot(0, 1)
		_play_version("3.0")
		system.save_version = 5
		system.use_upgraded_save({"coins": 2})
		_play_version("2.0")
		system.save_version = 2
		var answer: Array = [true]
		system.save_is_from_a_newer_version.connect(func(_slot: int, _version: String, _from: int) -> void:
			if answer[0]:
				system.stop_this_load())
		system.load_game()
		ok = _check("%s: the slot starts left alone" % act, system.can_save_now(), false) and ok
		match act:
			"delete":
				system.delete_slot()
			"new run":
				system.start_new_run(0)
			"load":
				answer[0] = false
				system.load_game()
			"backup":
				system.restore_slot_from_backup(0, 1)
			"copy":
				system.copy_slot(1, 0)
		ok = _check("%s: the slot can be saved again" % act, system.can_save_now(), true) and ok
		system.save_value("coins", 9)
		ok = _check("%s: and a save lands" % act, [system.load_value("coins", -1), system.slot_game_version(0)], [9, "2.0"]) and ok
		if act == "new run":
			ok = _check("a new run is this game's from here on", system.slot_is_from_a_newer_version(0), false) and ok
		_cleanup(system)
	return ok


static func _nothing_connected() -> bool:
	var ok: bool = true
	var system: Node = _system("unconnected")
	_play_version("3.0")
	system.save_value("coins", 7)
	_play_version("2.0")
	var log: Array = []
	system.after_load.connect(func(index: int) -> void: log.append("loaded %d" % index))
	system.save_failed.connect(func(_index: int, reason: String) -> void: log.append(reason))
	system.load_game()
	ok = _check("the load goes on as it always did", log, ["loaded 0"]) and ok
	ok = _check("saving stays safe", system.can_save_now(), true) and ok
	system.save_value("coins", 8)
	ok = _check("and the next save is this game's", [system.load_value("coins", -1), system.slot_game_version(0), system.slot_is_from_a_newer_version(0)], [8, "2.0", false]) and ok
	_cleanup(system)
	return ok


## A file taken away by something else than Delete Slot, such as a file row or the player's file manager.
static func _a_file_removed_from_outside() -> bool:
	var ok: bool = true
	var system: Node = _system("removed")
	_play_version("3.0")
	system.save_value("coins", 7)
	_play_version("2.0")
	var log: Array = _listen(system, true)
	system.load_game()
	DirAccess.remove_absolute(system.slot_path(0))
	log.clear()
	system.save_value("coins", 1)
	system.save_value("coins", 2)
	ok = _check("a slot whose newer file is gone is written again and again", log, []) and ok
	ok = _check("and holds the last value", [system.load_value("coins", -1), system.can_save_now()], [2, true]) and ok
	_cleanup(system)
	return ok


## A slot this game goes on with is its own on the next day too, although the file keeps the higher
## Save Version that says which shape its data has. Each new pack node here is one more session.
static func _a_slot_taken_over_stays_this_games_own(fmt: String) -> bool:
	var ok: bool = true
	for story: String in ["started over", "load anyway, then Save Game", "load anyway, then Save Value"]:
		var label: String = "%s, %s" % [fmt, story]
		_play_version("1.10.0")
		var newer_game: Node = _system("taken_over_%s" % fmt, fmt)
		newer_game.save_version = 2
		newer_game.save_value("coins", 7)
		newer_game.save_game()

		_play_version("1.9.0")
		var first_day: Node = _next_session(newer_game, 1)
		var log: Array = _listen(first_day, false)
		if story != "started over":
			first_day.load_game()
			ok = _check("%s: the first load asks" % label, log, ["newer 0 1.10.0 2", "loaded 0"]) and ok
		if story == "load anyway, then Save Value":
			first_day.save_value("coins", 1)
		else:
			first_day.save_game()
			first_day.save_value("coins", 1)

		var second_day: Node = _next_session(first_day, 1)
		log = _listen(second_day, true)
		ok = _check("%s: the load menu can offer the slot" % label, second_day.slot_is_from_a_newer_version(0), false) and ok
		second_day.save_value("volume", 3)
		second_day.load_game()
		ok = _check("%s: the next day it loads without a question" % label, log, ["loaded 0"]) and ok
		ok = _check("%s: with the player's progress" % label, second_day.load_value("coins", -1), 1) and ok
		ok = _check("%s: and Safe To Save Now is true" % label, second_day.can_save_now(), true) and ok
		second_day.save_value("coins", 2)
		second_day.save_game()

		var third_day: Node = _next_session(second_day, 1)
		log = _listen(third_day, true)
		third_day.load_game()
		ok = _check("%s: and so on the day after" % label, [log, third_day.load_value("coins", -1)], [["loaded 0"], 2]) and ok
		ok = _check("%s: the file keeps the Save Version of its data" % label, third_day.slot_save_version(0), 2) and ok
		ok = _check("%s: no key is added" % label, third_day.has_save_key("__saved_by"), false) and ok

		# The newer game writes one value: the slot is newer again, as it was at the start.
		_play_version("1.10.0")
		var updated_game: Node = _next_session(third_day, 2)
		ok = _check("%s: the newer game finds nothing newer" % label, updated_game.slot_is_from_a_newer_version(0), false) and ok
		updated_game.save_value("coins", 3)
		_play_version("1.9.0")
		var back_again: Node = _next_session(updated_game, 1)
		log = _listen(back_again, true)
		back_again.load_game()
		ok = _check("%s: after a write by the newer game it asks again" % label, log, ["newer 0 1.10.0 2"]) and ok
		_cleanup(back_again)
	return ok


## The same with games that have no version in Project Settings: only the Save Version is compared.
static func _taken_over_between_save_versions() -> bool:
	var ok: bool = true
	_play_version("")
	var written: Node = _system("taken_between")
	written.save_version = 5
	written.save_value("coins", 7)
	# One value from the main menu does not take the slot over.
	var menu: Node = _next_session(written, 3)
	menu.save_value("volume", 1)
	ok = _check("a value saved from the menu leaves the slot newer", menu.slot_is_from_a_newer_version(0), true) and ok
	menu.save_game()
	ok = _check("a full save makes it this game's", menu.slot_is_from_a_newer_version(0), false) and ok
	# Save Version 3 has it now: newer to 2, and not to 4, which comes after 3.
	var lower: Node = _next_session(menu, 2)
	ok = _check("a game with a lower Save Version still asks", lower.slot_is_from_a_newer_version(0), true) and ok
	lower.save_value("volume", 2)
	ok = _check("also after one value from its menu", lower.slot_is_from_a_newer_version(0), true) and ok
	var higher: Node = _next_session(lower, 4)
	ok = _check("a later game does not ask", higher.slot_is_from_a_newer_version(0), false) and ok
	higher.save_value("volume", 3)
	ok = _check("its own write does not lock it out", higher.slot_is_from_a_newer_version(0), false) and ok
	var before_it: Node = _next_session(higher, 3)
	ok = _check("and is newer to the game before it", before_it.slot_is_from_a_newer_version(0), true) and ok
	var newest: Node = _next_session(before_it, 5)
	newest.save_value("coins", 8)
	var last: Node = _next_session(newest, 4)
	ok = _check("a write by the game with the file's Save Version is newer to the others", last.slot_is_from_a_newer_version(0), true) and ok
	_cleanup(last)
	return ok


## The words of the condition in the picker, for a slot this game went on with although its file has a higher Save Version.
static func _the_picker_says_so() -> bool:
	var before: String = FileAccess.get_file_as_string(PACK).get_slice("func slot_is_from_a_newer_version(", 0)
	var words: String = before.substr(before.rfind("# @ace_description"))
	return _check("the picker says when a slot stops being newer", words.contains(
		"Once this game has gone on with the slot and saved it, the answer is no, until a newer version saves it again."), true)


## A file can be newer by game version and older by Save Version: the newer question comes first.
static func _both_triggers() -> bool:
	var ok: bool = true
	for stops: bool in [true, false]:
		var system: Node = _system("both")
		_play_version("3.0")
		system.save_value("coins", 7)
		_play_version("2.0")
		system.save_version = 2
		var log: Array = _listen(system, stops)
		system.save_needs_upgrade.connect(func(save_data: Dictionary, from_version: int) -> void:
			log.append("upgrade %d %s" % [from_version, save_data])
			save_data["gold"] = save_data["coins"]
			system.use_upgraded_save(save_data))
		system.load_game()
		var expected: Array = ["newer 0 3.0 1"]
		if not stops:
			expected.append_array(["upgrade 1 {\"coins\": 7}".replace("{\"", "{ \"").replace("7}", "7 }"), "loaded 0"])
		ok = _check("newer first, then the upgrade (stopped: %s)" % stops, log, expected) and ok
		ok = _check("the upgrade ran only when the load went on (stopped: %s)" % stops, [system.has_save_key("gold"), system.slot_save_version(0)], [not stops, 1 if stops else 2]) and ok
		_cleanup(system)
	# Newer by Save Version alone, from a build that recorded no game version.
	var stamped: Node = _system("both_stamped")
	_play_version("2.0")
	stamped.save_version = 2
	_write_text(stamped.slot_path(0), "[save]\n\ncoins=12\n__version=5\n")
	var stamped_log: Array = _listen(stamped, true)
	stamped.load_game()
	ok = _check("a higher Save Version alone is newer", stamped_log, ["newer 0  5"]) and ok
	ok = _check("and the load menu knows", stamped.slot_is_from_a_newer_version(0), true) and ok
	stamped_log.clear()
	stamped.save_value("coins", 1)
	ok = _check("the refusal names the Save Versions", stamped_log, ["failed 0 slot 0 holds a newer save and was left alone (its Save Version is 5, and this game's is 2)."]) and ok
	_cleanup(stamped)
	return ok


## A volume saved in the main menu before Continue must not make a newer save look like an old one.
static func _a_value_saved_before_the_load() -> bool:
	var ok: bool = true
	var system: Node = _system("menu")
	_play_version("3.0")
	system.save_value("coins", 7)
	_play_version("2.0")
	system.save_value("volume", 5)
	system.save_value("volume", 6)
	ok = _check("the last writer is recorded", system.slot_game_version(0), "2.0") and ok
	ok = _check("the slot still counts as newer", system.slot_is_from_a_newer_version(0), true) and ok
	var log: Array = _listen(system, true)
	system.load_game()
	ok = _check("and Load Game still asks", log, ["newer 0 3.0 1"]) and ok
	_play_version("3.0")
	system.load_game()
	system.save_value("volume", 4)
	_play_version("2.0")
	ok = _check("the newer game's own save is newer as before", [system.slot_game_version(0), system.slot_is_from_a_newer_version(0)], ["3.0", true]) and ok
	_play_version("3.1")
	ok = _check("and not to a game that has caught up", system.slot_is_from_a_newer_version(0), false) and ok
	_cleanup(system)
	return ok


static func _answers_that_are_not_a_stop() -> bool:
	var ok: bool = true
	var system: Node = _system("answers")
	_play_version("3.0")
	system.save_value("coins", 7)
	_play_version("2.0")
	system.stop_this_load()
	var log: Array = []
	system.after_load.connect(func(index: int) -> void: log.append("loaded %d with %s" % [index, system.load_value("coins", 0)]))
	system.save_failed.connect(func(index: int, _reason: String) -> void: log.append("refused %d" % index))
	# A row that writes while the question is open cannot reach the newer file.
	var write: Callable = func(_index: int, _version: String, _from: int) -> void: system.save_value("coins", 0)
	system.save_is_from_a_newer_version.connect(write)
	system.load_game()
	ok = _check("a stop from before the question does not count, and a write inside it is refused", log, ["refused 0", "loaded 0 with 7"]) and ok
	system.save_is_from_a_newer_version.disconnect(write)
	# Stop, then load another slot from the same row: the first load stays stopped.
	log.clear()
	system.copy_slot(0, 1)
	system.slot = 1
	_play_version("2.0")
	system.load_game()
	system.save_value("coins", 11)
	system.slot = 0
	_play_version("3.0")
	system.save_value("coins", 7)
	_play_version("2.0")
	log.clear()
	var elsewhere: Callable = func(_index: int, _version: String, _from: int) -> void:
		system.stop_this_load()
		system.slot = 1
		system.load_game()
	system.save_is_from_a_newer_version.connect(elsewhere)
	system.load_game()
	ok = _check("another slot can be loaded from the answer", log, ["loaded 1 with 11"]) and ok
	system.save_is_from_a_newer_version.disconnect(elsewhere)
	# Delete the slot without stopping: the load goes on with what is there now, which is nothing.
	system.slot = 0
	log.clear()
	system.save_is_from_a_newer_version.connect(func(_index: int, _version: String, _from: int) -> void: system.delete_slot())
	system.load_game()
	ok = _check("a slot deleted in the answer loads as an empty one", log, ["loaded 0 with 0"]) and ok
	_cleanup(system)
	return ok


static func _listen(system: Node, stops: bool) -> Array:
	var log: Array = []
	system.save_is_from_a_newer_version.connect(func(index: int, game_version: String, from_version: int) -> void:
		log.append("newer %d %s %d" % [index, game_version, from_version])
		if stops:
			system.stop_this_load())
	system.after_load.connect(func(index: int) -> void: log.append("loaded %d" % index))
	system.save_failed.connect(func(index: int, reason: String) -> void: log.append("failed %d %s" % [index, reason]))
	system.load_failed.connect(func(index: int, reason: String) -> void: log.append("load failed %d %s" % [index, reason]))
	return log


static func _play_version(version: String) -> void:
	ProjectSettings.set_setting(VERSION_SETTING, version)


## Gives the slot's record an earlier time, as if the write had happened on another day.
static func _age_record(system: Node, fmt: String, time: int) -> void:
	var path: String = system.slot_path(0)
	var data: Dictionary = system.call("_parse_path", path, fmt)
	var now: String = str((data["__saved_by"] as Dictionary)["time"])
	var aged: String = "1700%06d" % time
	if fmt == "binary":
		(data["__saved_by"] as Dictionary)["time"] = int(aged)
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_var({"save": data})
		file.close()
		return
	_write_text(path, FileAccess.get_file_as_string(path).replace(now, aged))


static func _backup_volumes(system: Node, fmt: String) -> Array:
	var volumes: Array = []
	for path: String in system.each_backup_of_slot(0):
		volumes.append(system.read_file(path, fmt).get("volume", null))
	return volumes


static func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _system(name: String, fmt: String = "config") -> Node:
	var system: Node = (load(PACK) as GDScript).new()
	system.save_directory = SUPPORT.own_folder("newer_saves")
	system.file_pattern = "newer_%s_{slot}.dat" % name
	system.format = fmt
	_remove_files(system)
	return system


## The game started again over the same save files, with the Save Version it has by then.
static func _next_session(system: Node, save_version: int) -> Node:
	var next: Node = (load(PACK) as GDScript).new()
	next.save_directory = system.save_directory
	next.file_pattern = system.file_pattern
	next.format = system.format
	next.save_version = save_version
	system.free()
	return next


static func _cleanup(system: Node) -> void:
	_remove_files(system)
	system.free()


static func _remove_files(system: Node) -> void:
	for index: int in 2:
		var path: String = system.slot_path(index)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		for backup: String in system.each_backup_of_slot(index):
			DirAccess.remove_absolute(backup)


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("save_newer_version_test", label, actual, expected)
