# Godot EventSheets - the Doctor names a path whose capitals are not the file's.
#
# Windows opens such a file while the game runs in the editor, and an exported game does not find it. What is pinned
# is the words, the line, and above all the cases that must stay silent: a file that is not there at all, a path put
# together from pieces, a comment, a uid that finds the file anyway. The project is a made-up list of names, so
# nothing here depends on the system the test runs on.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "file_names_doctor_test"
const DOCTOR_PATH := "res://addons/eventforge/file_names_doctor.gd"
const FIX_PATH := "res://addons/eventsheet/editor/dock/file_name_fix.gd"
const FILES: PackedStringArray = [
	"res://Art/Hero.png", "res://Art/It.fr.png", "res://Levels/Start.tscn", "res://Scripts/Helper.gd", "res://Scripts/main.gd",
	"res://Shaders/Lib.gdshaderinc", "res://pack.old/data.json", "res://right.png", "res://Art/King's.png",
]


static func run() -> bool:
	if not ResourceLoader.exists(DOCTOR_PATH):
		return SUPPORT.check(P, "the check exists", false, true)
	var doctor: GDScript = load(DOCTOR_PATH)
	var names: Dictionary = doctor.names_of(FILES)
	var rows: Array = []
	var of: Callable = func(path: String, text: String) -> Array:
		var said: Array = []
		for wrong: Dictionary in doctor.wrong_names(path, text, names, func(uid: String) -> bool: return uid == "uid://known"):
			said.append([wrong["line"], wrong["written"], wrong["real"], wrong["in_game"]])
		return said
	var gd: Callable = func(text: String) -> Array: return of.call("res://Scripts/main.gd", text)
	var hero: Array = [1, "res://art/hero.png", "res://Art/Hero.png", true]

	# Scripts: what must be named.
	rows.append(["load", gd.call("var a = load(\"res://art/hero.png\")"), [hero]])
	rows.append(["preload, on its line", gd.call("extends Node\n\n\nconst A := preload(\"res://art/hero.png\")\n"), [[4, "res://art/hero.png", "res://Art/Hero.png", true]]])
	rows.append(["a whole text in single quotes", gd.call("var a := 'res://art/hero.png'"), [hero]])
	rows.append(["a name in quotes with &", gd.call("var a := &\"res://art/hero.png\""), [hero]])
	rows.append(["extends", gd.call("extends \"res://scripts/helper.gd\"\n"), [[1, "res://scripts/helper.gd", "res://Scripts/Helper.gd", true]]])
	rows.append(["an icon is read by the editor alone", gd.call("@icon(\"res://art/hero.png\")\nextends Node\n"), [[1, "res://art/hero.png", "res://Art/Hero.png", false]]])
	rows.append(["a scene change after a comment with an apostrophe", gd.call("# it's here\nget_tree().change_scene_to_file(\"res://levels/start.tscn\")"), [[2, "res://levels/start.tscn", "res://Levels/Start.tscn", true]]])
	rows.append(["two on one line", gd.call("var a := [\"res://art/hero.png\", \"res://levels/start.tscn\"]").size(), 2])
	rows.append(["a name with an apostrophe in it", gd.call("load(\"res://art/king's.png\")").size(), 1])
	rows.append(["after a text that ends in a backslash", gd.call("var a := \"\\\\\"\nload(\"res://art/hero.png\")").size(), 1])
	rows.append(["a preload beside the script", gd.call("const H := preload(\"helper.gd\")"), [[1, "helper.gd", "res://Scripts/Helper.gd", true]]])
	rows.append(["and one a folder up", gd.call("const H := preload(\"../art/hero.png\")"), [[1, "../art/hero.png", "res://Art/Hero.png", true]]])
	rows.append(["a file inside a folder with a dot in its name", gd.call("load(\"res://PACK.old/data.json\")").size(), 1])

	# Scripts: what must stay silent.
	rows.append(["the right name", gd.call("load(\"res://Art/Hero.png\")\npreload(\"Helper.gd\")"), []])
	rows.append(["a file that is not there at all", gd.call("load(\"res://art/villain.png\")"), []])
	rows.append(["a user:// path", gd.call("load(\"user://art/hero.png\")"), []])
	rows.append(["a comment", gd.call("# load(\"res://art/hero.png\")\nvar a := 1 # \"res://art/hero.png\""), []])
	rows.append(["a text in three quotes", gd.call("\"\"\"\nload(\"res://art/hero.png\")\n\"\"\""), []])
	rows.append(["a path inside a longer text", gd.call("print(\"put it at res://art/hero.png\")"), []])
	rows.append(["code inside a text", gd.call("var code := \"load(\\\"res://art/hero.png\\\")\""), []])
	rows.append(["a path joined to what follows", gd.call("load(\"res://art/hero.png\" + suffix)"), []])
	rows.append(["a path joined to what comes before", gd.call("load(base + \"res://art/hero.png\")"), []])
	rows.append(["a path with a hole in it", gd.call("load(\"res://art/%s.png\" % who)"), []])
	rows.append(["a folder on its own", gd.call("DirAccess.open(\"res://art\")"), []])

	# Scenes and resources.
	var tscn: Callable = func(text: String) -> Array: return of.call("res://Levels/Start.tscn", text)
	rows.append(["a link with no uid", tscn.call("[gd_scene format=3]\n\n[ext_resource type=\"Texture2D\" path=\"res://art/hero.png\" id=\"1\"]\n"), [[3, "res://art/hero.png", "res://Art/Hero.png", false]]])
	rows.append(["a link whose uid is not known", tscn.call("[ext_resource type=\"Texture2D\" uid=\"uid://lost\" path=\"res://art/hero.png\" id=\"1\"]").size(), 1])
	rows.append(["a link whose uid finds the file", tscn.call("[ext_resource type=\"Texture2D\" uid=\"uid://known\" path=\"res://art/hero.png\" id=\"1\"]"), []])
	rows.append(["a property that holds a path", tscn.call("[node name=\"A\" type=\"Node\"]\nnext = \"res://levels/start.tscn\"\n"), [[2, "res://levels/start.tscn", "res://Levels/Start.tscn", true]]])
	rows.append(["a built-in script, on the line of the file", tscn.call("[sub_resource type=\"GDScript\" id=\"1\"]\nscript/source = \"extends Node\n# load(\\\"res://art/hero.png\\\")\nvar a = load(\\\"res://art/hero.png\\\")\n\"\n"), [[4, "res://art/hero.png", "res://Art/Hero.png", true]]])
	rows.append(["a built-in shader", tscn.call("[sub_resource type=\"Shader\" id=\"1\"]\ncode = \"shader_type canvas_item;\n// \\\"res://shaders/lib.gdshaderinc\\\"\n#include \\\"res://shaders/lib.gdshaderinc\\\"\n\"\n"), [[4, "res://shaders/lib.gdshaderinc", "res://Shaders/Lib.gdshaderinc", true]]])
	rows.append(["the parameter of a sheet's row", of.call("res://sheet.tres", "[resource]\nparams = {\n\"scene_path\": \"\\\"res://levels/start.tscn\\\"\"\n}\n"), [[3, "res://levels/start.tscn", "res://Levels/Start.tscn", true]]])
	rows.append(["a scene kept in another is its file", tscn.call("a = \"res://levels/start.tscn::Script_1\""), [[1, "res://levels/start.tscn", "res://Levels/Start.tscn", true]]])

	# Shaders, project.godot, import settings.
	rows.append(["an include", of.call("res://Shaders/a.gdshader", "// \"res://shaders/lib.gdshaderinc\"\n#include \"res://shaders/lib.gdshaderinc\"\n"), [[2, "res://shaders/lib.gdshaderinc", "res://Shaders/Lib.gdshaderinc", true]]])
	rows.append(["an include beside the shader", of.call("res://Shaders/a.gdshader", "#include \"lib.gdshaderinc\"\n").size(), 1])
	var settings: String = "; \"res://art/hero.png\"\n[application]\n\nrun/main_scene=\"res://levels/start.tscn\"\n\n[autoload]\n\nHelp=\"*res://scripts/helper.gd\"\n\n[editor_plugins]\n\nenabled=PackedStringArray(\"res://scripts/main.GD\")\n"
	var in_settings: Array[Dictionary] = doctor.wrong_names("res://project.godot", settings, names)
	rows.append(["the settings that hold a wrong name", in_settings.map(func(wrong: Dictionary) -> String: return wrong["setting"]), ["application/run/main_scene", "autoload/Help", "editor_plugins/enabled"]])
	rows.append(["an autoload is read without its star", in_settings[1]["written"], "res://scripts/helper.gd"])
	rows.append(["a plugin is the editor's own business", in_settings[2]["in_game"], false])
	rows.append(["the language of a remap is not a part of the name", of.call("res://project.godot", "[i]\na={\"x\": PackedStringArray(\"res://art/it.fr.png:fr\")}\n"), [[2, "res://art/it.fr.png", "res://Art/It.fr.png", true]]])
	rows.append(["an import file: its parameters, not its bookkeeping", of.call("res://Art/Hero.png.import", "[deps]\n\nsource_file=\"res://art/hero.png\"\n\n[params]\n\nroughness/src_normal=\"res://art/it.fr.png\"\n"), [[7, "res://art/it.fr.png", "res://Art/It.fr.png", false]]])

	# The words.
	var one: Array[Dictionary] = doctor.findings_of("res://Scripts/main.gd", "var a = load(\"res://art/hero.png\")\nvar b = load(\"res://art/hero.png\")\n", names)
	rows.append(["one finding for a path, however often it is written", one.size(), 1])
	rows.append(["the words of a path the game reads", one[0]["message"], "Line 1 says \"res://art/hero.png\", but the file is \"res://Art/Hero.png\". 1 more like it in this file. The editor on Windows finds it anyway, but an exported game does not, on any system."])
	rows.append(["it is a warning of the Ship It section", [one[0]["severity"], one[0]["check"]], ["warning", "ship-file-names"]])
	rows.append(["the words of a path the editor reads", doctor.findings_of("res://a.gd", "@icon(\"res://art/hero.png\")", names)[0]["message"], "Line 1 says \"res://art/hero.png\", but the file is \"res://Art/Hero.png\". Windows finds it anyway. The editor on Linux does not, and an exported game can miss it too."])
	rows.append(["the door it offers", EventSheetQuickFixes.fixes_for(one[0]).map(func(door: Dictionary) -> String: return door["label"]), ["Use the real name"]])
	rows.append(["an import file offers none", EventSheetQuickFixes.fixes_for(doctor.findings_of("res://a.import", "[params]\na=\"res://art/hero.png\"", names)[0]), [] as Array[Dictionary]])

	# Two files, and two folders, that only Linux can hold side by side.
	var twins: Array[Dictionary] = doctor.twin_findings(doctor.names_of(PackedStringArray(["res://Art/a.png", "res://art/b.png", "res://c.png", "res://C.png"])))
	rows.append(["two names that differ only in capitals", twins.map(func(twin: Dictionary) -> String: return twin["message"]), [
		"res://Art and res://art differ only in capitals. Windows cannot hold both, so one is lost when the project is copied there.",
		"res://c.png and res://C.png differ only in capitals. Windows cannot hold both, so one is lost when the project is copied there."]])
	rows.append(["and none in an ordinary project", doctor.twin_findings(names).size(), 0])

	rows.append_array(_the_door(doctor))
	return SUPPORT.pins(P, rows)


## The door writes the real name on the lines the note names, and moves no other byte.
static func _the_door(doctor: GDScript) -> Array:
	var rows: Array = []
	var fix: GDScript = load(FIX_PATH)
	rows.append(["a name beside the file keeps its dots", doctor.respelled("../art/hero.png", "res://Art/Hero.png"), "../Art/Hero.png"])
	var before: String = "# \"res://art/hero.png\"\r\nvar a = load(\"res://art/hero.png\")\r\nvar b = \"res://art/hero.png\" + c\r\n"
	rows.append(["only the line that is wrong changes", doctor.corrected("res://a.gd", before, "res://art/hero.png", "res://Art/Hero.png"),
		"# \"res://art/hero.png\"\r\nvar a = load(\"res://Art/Hero.png\")\r\nvar b = \"res://art/hero.png\" + c\r\n"])
	rows.append_array(_only_the_found_places(doctor, fix))
	var path: String = SUPPORT.own_path("file_names_fix.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(before)
	file.close()
	var kept_root: String = EventSheetBackups.root_override
	EventSheetBackups.root_override = SUPPORT.own_path("file_names_backups")
	var finding: Dictionary = {"check": "ship-file-names", "path": path, "subject": "res://art/hero.png", "real": "res://Art/Hero.png", "line": 2, "setting": ""}
	var said: Dictionary = EventSheetQuickFixes.apply("use_real_name", finding, {"dock": null})
	rows.append(["the receipt", [said["ok"], said["message"]], [true, "file_names_fix.gd, line 2: res://art/hero.png is now res://Art/Hero.png. The old file is in Sheet Backups."]])
	rows.append(["the file on disk", FileAccess.get_file_as_string(path).split("\r\n")[1], "var a = load(\"res://Art/Hero.png\")"])
	var kept: PackedStringArray = EventSheetBackups.list_backups(path)
	rows.append(["the old file is kept", FileAccess.get_file_as_string(kept[0]) if not kept.is_empty() else "", before])
	rows.append(["pressed again there is nothing to change", EventSheetQuickFixes.apply("use_real_name", finding, {"dock": null})["ok"], false])
	EventSheetBackups.root_override = kept_root
	rows.append(["a setting that is a list", fix.renamed(PackedStringArray(["res://art/hero.png", "res://right.png"]), "res://art/hero.png", "res://Art/Hero.png"), PackedStringArray(["res://Art/Hero.png", "res://right.png"])])
	rows.append(["a setting that is a table", fix.renamed({"res://art/hero.png": ["res://art/hero.png:fr"]}, "res://art/hero.png", "res://Art/Hero.png"), {"res://Art/Hero.png": ["res://Art/Hero.png:fr"]}])
	return rows


## Each row holds a file as it was, the wrong path, its real file, and the file after the door: only the paths the
## note found are other bytes, whatever else on the line reads like them.
static func _only_the_found_places(doctor: GDScript, fix: GDScript) -> Array:
	var rows: Array = []
	var hero: Array = ["hero.gd", "res://Hero.gd"]
	for row: Array in [
		["a right name that ends in the wrong one", "a.gd", "var a := [preload(\"hero.gd\"), preload(\"superhero.gd\")]", hero,
			"var a := [preload(\"Hero.gd\"), preload(\"superhero.gd\")]"],
		["and in front of it", "a.gd", "var a := [preload(\"superhero.gd\"), preload(\"hero.gd\")]", hero,
			"var a := [preload(\"superhero.gd\"), preload(\"Hero.gd\")]"],
		["the wrong path twice on a line", "a.gd", "var a := [preload(\"hero.gd\"), preload(\"hero.gd\")]", hero,
			"var a := [preload(\"Hero.gd\"), preload(\"Hero.gd\")]"],
		["another wrong path on the line waits for its own note", "a.gd", "var a := [preload(\"hero.gd\"), preload(\"villain.gd\")]", hero,
			"var a := [preload(\"Hero.gd\"), preload(\"villain.gd\")]"],
		["a comment behind the code", "a.gd", "const A := preload(\"hero.gd\") # hero.gd, once \"hero.gd\"", hero,
			"const A := preload(\"Hero.gd\") # hero.gd, once \"hero.gd\""],
		["a name like it on the line", "a.gd", "var hero.gd := preload(\"hero.gd\"); print(\"hero.gd\")", hero,
			"var hero.gd := preload(\"Hero.gd\"); print(\"hero.gd\")"],
		["Windows line ends, on three lines", "a.gd", "extends \"hero.gd\"\r\n# hero.gd\r\nvar a := [preload(\"hero.gd\"), preload(\"superhero.gd\")]\r\n", hero,
			"extends \"Hero.gd\"\r\n# hero.gd\r\nvar a := [preload(\"Hero.gd\"), preload(\"superhero.gd\")]\r\n"],
		["letters beyond ASCII in front of it", "a.gd", "var a := [\"\u00e9\U01F600\", preload(\"hero.gd\"), \"hero.gd\"]", hero,
			"var a := [\"\u00e9\U01F600\", preload(\"Hero.gd\"), \"hero.gd\"]"],
		["a longer file name that starts like it", "a.gd", "var a := [load(\"res://hero.gd\"), load(\"res://hero.gdshader\")]", ["res://hero.gd", "res://Hero.gd"],
			"var a := [load(\"res://Hero.gd\"), load(\"res://hero.gdshader\")]"],
		["a scene inside another", "a.tscn", "a = [\"res://hero.tscn::1\", \"res://hero.tscn2\"]\n", ["res://hero.tscn", "res://Hero.tscn"],
			"a = [\"res://Hero.tscn::1\", \"res://hero.tscn2\"]\n"],
		["a built-in script behind other escapes", "a.tscn", "script/source = \"var t := \\\"\\\\\\\\ \\n\\\"\nvar a := [preload(\\\"res://hero.gd\\\"), preload(\\\"res://hero.gdshader\\\"), preload(\\\"res://hero.gd\\\")] # res://hero.gd\n\"\n", ["res://hero.gd", "res://Hero.gd"],
			"script/source = \"var t := \\\"\\\\\\\\ \\n\\\"\nvar a := [preload(\\\"res://Hero.gd\\\"), preload(\\\"res://hero.gdshader\\\"), preload(\\\"res://Hero.gd\\\")] # res://hero.gd\n\"\n"],
	]:
		rows.append(["the door: %s" % row[0], doctor.corrected("res://" + str(row[1]), row[2], row[3][0], row[3][1]), row[4]])
	var two: String = "var a := [preload(\"hero.gd\"), preload(\"../villain.gd\"), preload(\"superhero.gd\")]"
	two = doctor.corrected("res://Scripts/a.gd", two, "hero.gd", "res://Scripts/Hero.gd")
	rows.append(["two wrong paths on a line, one door after the other", doctor.corrected("res://Scripts/a.gd", two, "../villain.gd", "res://Villain.gd"),
		"var a := [preload(\"Hero.gd\"), preload(\"../Villain.gd\"), preload(\"superhero.gd\")]"])
	# The same in a project setting, where the door writes the value and not the text of the file.
	rows.append(["a setting: a longer name that starts like it stays", fix.renamed(PackedStringArray(["*res://hero.gd", "res://hero.gdshader", "res://hero.gd:fr"]), "res://hero.gd", "res://Hero.gd"),
		PackedStringArray(["*res://Hero.gd", "res://hero.gdshader", "res://Hero.gd:fr"])])
	rows.append(["a setting: words about the path stay, code with it does not", [fix.renamed("put it at res://hero.gd", "res://hero.gd", "res://Hero.gd"), fix.renamed("load(\"res://hero.gd\")", "res://hero.gd", "res://Hero.gd")],
		["put it at res://hero.gd", "load(\"res://Hero.gd\")"]])
	return rows
