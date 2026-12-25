# Godot EventSheets - the check run before a push names what the suite would name.
#
# tools/before_push.gd is only worth running if a file it passes would pass the suite, so one stale file
# of each kind is planted here (in this test's own folder, or as data) and both are asked about it.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "before_push_test"
const PUSH := preload("res://tools/before_push.gd")
const PICK := preload("res://tools/pick_tests.gd")
const BUNDLE := preload("res://tools/build_help_bundle.gd")
const FINGERPRINTS := preload("res://tools/doc_shots/fingerprints.gd")


static func run() -> bool:
	var ok: bool = _picture()
	ok = _help_copy() and ok
	ok = _translations() and ok
	ok = _text_rules() and ok
	ok = _what_a_change_calls_for() and ok
	return ok


## A picture replaced without its entry: the suite compares the whole fingerprint, the quick check the
## byte fields of the same one.
static func _picture() -> bool:
	var path: String = SUPPORT.own_path("planted_picture.png")
	_write(path, "not the picture that was taken")
	var shot: Dictionary = {"name": "planted_picture", "target": path, "fingerprint": {"png": "0000"}}
	var suite: Dictionary = FINGERPRINTS.of_shot(shot, path)
	return SUPPORT.pins(P, [
		["the quick check names a picture whose bytes moved", PUSH.picture_problems([shot]),
			PackedStringArray(["planted_picture: png moved"])],
		["the suite's fingerprint of it differs in the same field", str(suite["png"]) != "0000", true],
		["and a picture that matches its entry is not named",
			PUSH.picture_problems([{"name": "planted_picture", "target": path, "fingerprint": {"png": suite["png"]}}]),
			PackedStringArray()],
	])


## A guide edited without rebuilding the help. doc_library_test asks drifted_pages, which starts from
## the same drifted_copies.
static func _help_copy() -> bool:
	var source: String = SUPPORT.own_path("ZZ-PLANTED.md")
	_write(source, "# A guide the help has no copy of\n")
	var pages: Dictionary = BUNDLE.collect_pages()
	pages["ZZ-PLANTED"] = source
	return SUPPORT.pins(P, [
		["the quick check names the guide with no fresh copy", PUSH.HELP_COPIES.drifted_copies(pages),
			PackedStringArray(["ZZ-PLANTED"])],
		["and the suite's builder names the same one", BUNDLE.drifted_copies(pages),
			PackedStringArray(["ZZ-PLANTED"])],
	])


## A long dash and an empty cell, spelled here without writing either into the tree.
static func _translations() -> bool:
	var dashed: String = SUPPORT.own_path("dashed.csv")
	_write(dashed, "keys,fr\nPlay,Jouer %s vite\n" % String.chr(0x2014))
	var blank: String = SUPPORT.own_path("blank.csv")
	_write(blank, "keys,fr\nPlay,Jouer\nStop,\n")
	return SUPPORT.pins(P, [
		["the long dash and the empty cell are both named",
			PUSH.translation_problems(PackedStringArray([dashed]), PackedStringArray([blank])),
			PackedStringArray(["%s: holds a long dash" % dashed, "%s: empty cell for \"Stop\"" % blank])],
	])


static func _text_rules() -> bool:
	var script: String = SUPPORT.own_path("planted_script.gd")
	_write(script, "@tool\nextends RefCounted\nclass_name PlantedScript\n")
	var note: String = SUPPORT.own_path("planted_note.md")
	_write(note, "Run it from C:%sUsers%sjdoe%sGodot\n" % ["/", "/", "/"])
	var found: PackedStringArray = PUSH.text_problems(PackedStringArray([script, note]))
	var style: PackedStringArray = PackedStringArray()
	load("res://tests/style_guide_test.gd")._scan_file(script, style, PackedStringArray())
	return SUPPORT.pins(P, [
		["the style break is the one the suite's rule finds", found.slice(0, 1), style],
		["which is the class_name order", style, PackedStringArray(["%s: class_name must come before extends" % script])],
		["the home path is named with its line", found.slice(1),
			PackedStringArray(["%s:1 - absolute home path naming 'jdoe'" % note])],
	])


static func _what_a_change_calls_for() -> bool:
	var words: PackedStringArray = PackedStringArray(["addons/eventsheet/translations/fr.csv"])
	var picked: PackedStringArray = PICK.pick(words)
	return SUPPORT.pins(P, [
		["a language file calls for the two translation tests",
			[picked.has("vocabulary_l10n_test"), picked.has("translation_catalogs_test")], [true, true]],
		["a file a picture is taken from calls for the picture test",
			PICK.pick(PackedStringArray(["docs/images/batch6-reading.png"])).has("doc_pictures_fresh_test"), true],
		["a language file is words and nothing else", PUSH.kinds_of(words).keys(), ["words"]],
		["a pack is packs and the vocabulary",
			PUSH.kinds_of(PackedStringArray(["eventsheet_addons/timer/timer_behavior.gd"])).keys(),
			["packs", "vocabulary"]],
		["a test file calls for no check of its own", PUSH.kinds_of(PackedStringArray(["tests/a_test.gd"])).keys(), []],
		["a shot is read again when its sheet changed",
			PUSH.shots_of_sheets([{"name": "one", "source": "res://a.gd"}, {"name": "two", "source": "res://b.gd"}],
				PackedStringArray(["a.gd"])).size(), 1],
		["a changed row word reads every picture that shows a sheet", _read_for("addons/eventforge/registration/core_aces.gd"),
			["one", "two"]],
		["and so does a changed pack", _read_for("eventsheet_addons/timer/timer_behavior.gd"), ["one", "two"]],
		["a guide reads none of them", _read_for("docs/GETTING-STARTED.md"), []],
	])


static func _read_for(path: String) -> Array:
	var changed: PackedStringArray = PackedStringArray([path])
	var shots: Array = [{"name": "one", "source": "res://a.gd"}, {"name": "two", "source": "res://b.gd"}, {"name": "window"}]
	return PUSH.shots_to_read(shots, changed, PUSH.kinds_of(changed)).map(func(shot: Dictionary) -> String: return shot["name"])


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
