# EventForge - an exported game does not carry the plugin.
#
# The export hook leaves the plugin's own files out of a game, and keeps each one that something of the
# game's needs. Small games are written to disk here, one per way a file can need another, and each is
# asked which plugin files it names. The setting, its hover and the order of the hook among Godot's own
# export plugins are pinned beside them.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME: String = "export_leave_out_test"
const LEAVE_OUT := preload("res://addons/eventforge/editor/export_leave_out.gd")
const SETTING: String = "eventsheets/export/leave_out_plugin_files"
const COMMENT_ROW: String = "res://addons/eventforge/resources/comment_row.gd"
const SHEET: String = "res://addons/eventforge/resources/event_sheet.gd"
const LINES: String = "res://addons/eventforge/line_endings.gd"
const THEME: String = "res://addons/eventsheet/themes/classic_sheet_theme.tres"
const SHEET_FILE: String = "[gd_resource type=\"Resource\" script_class=\"EventSheetResource\" format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"1\"]\n\n[resource]\nscript = ExtResource(\"1\")\n" % SHEET

## What the Import dock writes for "Keep File (exported as is)".
const KEPT_IMPORT: String = "[remap]\n\nimporter=\"keep\"\n"

static var _games: int = 0


static func run() -> bool:
	var ok: bool = true
	ok = _named_by_a_script() and ok
	ok = _named_by_a_resource() and ok
	ok = _saved_sheets() and ok
	ok = _binary_files() and ok
	ok = _editor_only() and ok
	ok = _what_a_kept_file_needs() and ok
	ok = _answers_and_summary() and ok
	ok = _setting_and_hook() and ok
	return ok


static func _named_by_a_script() -> bool:
	return SUPPORT.pins(NAME, [
		["a plain game needs nothing", _needs({"main.gd": "extends Node\n\n\nfunc _ready() -> void:\n\tprint(\"hello\")\n"}), []],
		["a class of the plugin in a comment or a sentence is not a use",
			_needs({"main.gd": "extends Node\n# CommentRow\nvar a: String = \"a CommentRow here\"\n"}), []],
		["a class used as a type", _needs({"main.gd": "extends Node\nvar row: CommentRow = null\n"}), [COMMENT_ROW]],
		["a script built on one", _needs({"main.gd": "class_name MyRow\nextends CommentRow\n"}), [COMMENT_ROW]],
		["a class whose whole name is a string", _needs({"main.gd": "extends Node\nvar a: String = \"CommentRow\"\n"}), [COMMENT_ROW]],
		["a preload", _needs({"main.gd": "extends Node\nconst LINES := preload(\"%s\")\n" % LINES}), [LINES]],
		["a file named by its uid", _needs({"main.gd": "extends Node\nvar a: Script = load(\"%s\")\n" % _uid_of(LINES)}), [LINES]],
		["a folder and a name put together later keep the folder",
			_needs({"main.gd": "extends Node\nvar a: String = \"res://addons/eventsheet/themes/density/%s.tres\"\n"}).size(),
			DirAccess.get_files_at("res://addons/eventsheet/themes/density").size()],
		["the folder of all plugins keeps every file",
			_needs({"main.gd": "extends Node\nvar a: String = \"res://addons/\"\n"}).size() > 1000, true],
		["so does the start of the plugin's name with the rest added later",
			_needs({"main.gd": "extends Node\nfunc open(kind: String) -> void:\n\tload(\"res://addons/event%s/line_endings.gd\" % kind)\n"}).size() > 1000, true],
		["another plugin's folder needs nothing",
			_needs({"main.gd": "extends Node\nvar a: String = \"res://addons/event_bus/\"\nvar b: String = \"res://addons/dialogue\"\n"}), []],
	])


static func _named_by_a_resource() -> bool:
	return SUPPORT.pins(NAME, [
		["a scene that shows a file of the plugin",
			_needs({"main.tscn": "[gd_scene format=3]\n\n[ext_resource type=\"Resource\" path=\"%s\" id=\"1\"]\n\n[node name=\"Main\" type=\"Node\"]\n" % THEME}), [THEME]],
		["a scene with a script built into it",
			_needs({"main.tscn": "[gd_scene format=3]\n\n[sub_resource type=\"GDScript\" id=\"1\"]\nscript/source = \"extends Node\nvar row: CommentRow = null\n\"\n\n[node name=\"Main\" type=\"Node\"]\nscript = SubResource(\"1\")\n"}), [COMMENT_ROW]],
		["a path in a data file", _needs({"data.json": "{\"look\": \"%s\"}\n" % THEME}), [THEME]],
		["a text file the preset does not include never ships", _needs({"notes.txt": THEME}), []],
		["the folder of all plugins in a property of a scene",
			_needs({"main.tscn": "[gd_scene format=3]\n\n[node name=\"Main\" type=\"Node\"]\nfolder = \"res://addons\"\n\n[node name=\"Other\" type=\"Node\" parent=\".\"]\n"}).size() > 1000, true],
		["in a script built into a scene", _needs({"main.tscn": _scene_with("extends Node\nvar a: Texture2D = load(\"res://addons/\" + \"eventsheet/\" + \"icons/eventsheet.svg\")\n")}).size() > 1000, true],
		["in a data file", _needs({"data.json": "{\"folder\": \"res://addons/\", \"size\": 2}\n"}).size() > 1000, true],
		["another plugin's folder in a data file", _needs({"data.json": "{\"folder\": \"res://addons/dialogue/\", \"size\": 2}\n"}), []],
		["a table kept as it is", _needs({"table.csv": "look,size\n%s,caf\u00e9\n" % THEME, "table.csv.import": KEPT_IMPORT}), [THEME]],
		["the folder of all plugins in such a table", _needs({"table.csv": "folder,size\nres://addons/,2\n", "table.csv.import": KEPT_IMPORT}).size() > 1000, true],
		["a table that is imported ships as what it was made into",
			_needs({"table.csv": "look,size\n%s,2\n" % THEME, "table.csv.import": KEPT_IMPORT.replace("keep", "csv_translation")}), []],
	])


## A sheet saved as a resource, or a sheet theme, is a document of the editor: it needs the plugin only in a
## game that loads it.
static func _saved_sheets() -> bool:
	return SUPPORT.pins(NAME, [
		["a saved sheet that nothing names", _needs({"levels/door.tres": SHEET_FILE, "main.gd": "extends Node\n"}), []],
		["a scene names it", _needs({"levels/door.tres": SHEET_FILE,
			"main.tscn": "[gd_scene format=3]\n\n[ext_resource type=\"Resource\" path=\"{root}levels/door.tres\" id=\"1\"]\n"}), [SHEET]],
		["a script names its folder and adds the name later", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc open(level: String) -> void:\n\tload(\"{root}levels/\" + level + \".tres\")\n"}), [SHEET]],
		["a script names it with a gap", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc open(level: String) -> void:\n\tload(\"{root}levels/%s.tres\" % level)\n"}), [SHEET]],
		["a script names it beside itself", _needs({"levels/door.tres": SHEET_FILE,
			"levels/main.gd": "extends Node\nconst DOOR := preload(\"door.tres\")\n"}), [SHEET]],
		["a script joins its own folder and a name", _needs({"levels/door.tres": SHEET_FILE,
			"levels/main.gd": "extends Node\nfunc open() -> void:\n\tload(get_script().resource_path.get_base_dir() + \"/door.tres\")\n"}), [SHEET]],
		["its own folder, a slash and a name added later", _needs({"levels/door.tres": SHEET_FILE,
			"levels/main.gd": "extends Node\nfunc open(level: String) -> void:\n\tload(get_script().resource_path.get_base_dir() + \"/\" + level + \".tres\")\n"}), [SHEET]],
		["a script lists the folder of the scene it is in", _needs({"levels/door.tres": SHEET_FILE,
			"code/main.gd": "extends Node\nfunc open() -> void:\n\tfor file: String in DirAccess.get_files_at(scene_file_path.get_base_dir()):\n\t\tprint(file)\n"}), [SHEET]],
		["a script built into a scene does", _needs({"levels/door.tres": SHEET_FILE,
			"levels/main.tscn": _scene_with("extends Node\nfunc open() -> void:\n\tprint(DirAccess.get_files_at(scene_file_path.get_base_dir()))\n")}), [SHEET]],
		["a script swaps the ending of its scene's name", _needs({"levels/door.tres": SHEET_FILE,
			"code/main.gd": "extends Node\nfunc open() -> void:\n\tprint(scene_file_path.replace(\".tscn\", \".tres\"))\n"}), [SHEET]],
		["a folder of another path reaches no saved sheet", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc keep(slot: String) -> void:\n\tDirAccess.make_dir_recursive_absolute(slot.get_base_dir())\n"}), []],
		["a name with a slash in front", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc open(folder: String) -> void:\n\tload(folder + \"/levels/door.tres\")\n"}), [SHEET]],
		["a load in the background, without res://", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc open() -> void:\n\tResourceLoader.load_threaded_request(\"levels/door.tres\")\n"}), [SHEET]],
		["a list of names that another script loads", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nconst LEVELS: PackedStringArray = [\"levels/door.tres\"]\n"}), [SHEET]],
		["a data file, without res://", _needs({"levels/door.tres": SHEET_FILE, "data.json": "{\"first\": \"levels/door.tres\"}\n"}), [SHEET]],
		["another folder is named", _needs({"levels/door.tres": SHEET_FILE,
			"main.gd": "extends Node\nfunc open(level: String) -> void:\n\tload(\"{root}music/\" + level)\n"}), []],
		["a saved sheet named by one that the game loads",
			_needs({"a.tres": SHEET_FILE, "b.tres": SHEET_FILE + "metadata/next = \"{root}a.tres\"\n",
				"main.gd": "extends Node\nconst B := preload(\"b.tres\")\n"}), [SHEET]],
	])


static func _binary_files() -> bool:
	var rows: Array = []
	for packed: bool in [false, true]:
		var how: String = "packed" if packed else "plain"
		var root: String = _new_game()
		var script: GDScript = GDScript.new()
		script.source_code = "extends Node\nvar row: CommentRow = null\n"
		var holder: Node = Node.new()
		holder.set_meta("filler", "0123456789".repeat(2000))
		holder.set_meta("script_kept", script)
		var scene: PackedScene = PackedScene.new()
		scene.pack(holder)
		ResourceSaver.save(scene, root + "main.scn", ResourceSaver.FLAG_COMPRESS if packed else ResourceSaver.FLAG_NONE)
		rows.append(["a script built into a %s binary scene" % how, _named_in(root), [COMMENT_ROW]])
		root = _new_game()
		holder.remove_meta("script_kept")
		holder.set_meta("look", THEME)
		scene = PackedScene.new()
		scene.pack(holder)
		ResourceSaver.save(scene, root + "main.scn", ResourceSaver.FLAG_COMPRESS if packed else ResourceSaver.FLAG_NONE)
		rows.append(["a path in a property of a %s binary scene" % how, _named_in(root), [THEME]])
		root = _new_game()
		holder.remove_meta("look")
		scene = PackedScene.new()
		scene.pack(holder)
		ResourceSaver.save(scene, root + "main.scn", ResourceSaver.FLAG_COMPRESS if packed else ResourceSaver.FLAG_NONE)
		rows.append(["a %s binary scene with neither" % how, _named_in(root), []])
		holder.free()
	return SUPPORT.pins(NAME, rows)


## What only runs in the editor is never run by an exported game.
static func _editor_only() -> bool:
	return SUPPORT.pins(NAME, [
		["an editor tool", _needs({"tool.gd": "@tool\nextends EditorScript\n\n\nfunc _run() -> void:\n\tprint(CommentRow.new())\n"}), []],
		["a load after the editor check of a tool script", _needs({"main.gd": "@tool\nextends Node\n\n\nfunc _ready() -> void:\n\tif not Engine.is_editor_hint():\n\t\treturn\n\tload(\"%s\")\n" % LINES}), []],
		["a load under the editor check", _needs({"main.gd": "@tool\nextends Node\n\n\nfunc _ready() -> void:\n\tif Engine.is_editor_hint():\n\t\tload(\"%s\")\n" % LINES}), []],
		["a load after that block runs in the game", _needs({"main.gd": "@tool\nextends Node\n\n\nfunc _ready() -> void:\n\tif Engine.is_editor_hint():\n\t\tprint(1)\n\tload(\"%s\")\n" % LINES}), [LINES]],
		["the return under the check runs in the game", _needs({"main.gd": _tool_script("if not Engine.is_editor_hint():\n\t\treturn load(\"%s\")\n\treturn load(\"%s\")" % [LINES, THEME])}), [LINES]],
		["so do all lines of a longer one", _needs({"main.gd": _tool_script("if not Engine.is_editor_hint():\n\t\treturn [\n\t\t\t1,\n\t\tload(\"%s\"),\n\t]\n\treturn load(\"%s\")" % [LINES, THEME])}), [LINES]],
		["and a function written in one", _needs({"main.gd": _tool_script("if not Engine.is_editor_hint():\n\t\treturn func() -> Script:\n\t\t\treturn load(\"%s\")\n\treturn load(\"%s\")" % [LINES, THEME])}), [LINES]],
		["a word that only starts like a return", _needs({"main.gd": _tool_script("if not Engine.is_editor_hint():\n\t\treturned()\n\treturn load(\"%s\")" % LINES)}), [LINES]],
		["the check inside a denied group", _needs({"main.gd": _tool_script("if not (visible and Engine.is_editor_hint() and is_inside_tree()):\n\t\treturn load(\"%s\")\n\treturn null" % LINES)}), [LINES]],
		["the check beside a choice", _needs({"main.gd": _tool_script("if visible || is_inside_tree() and Engine.is_editor_hint():\n\t\treturn load(\"%s\")\n\treturn null" % LINES)}), [LINES]],
		["the denied check inside a group", _needs({"main.gd": _tool_script("if is_same(visible or not Engine.is_editor_hint() or is_inside_tree(), false):\n\t\treturn null\n\treturn load(\"%s\")" % LINES)}), [LINES]],
		["the check beside calls is still the check", _needs({"main.gd": _tool_script("if is_inside_tree() and Engine.is_editor_hint():\n\t\treturn load(\"%s\")\n\treturn null" % LINES)}), []],
		["a branch that starts with a string ends the part before it", _needs({"main.gd": _tool_script("match name:\n\t\t\"a\":\n\t\t\tif Engine.is_editor_hint():\n\t\t\t\tprint(1)\n\t\t\"b\": return load(\"%s\")\n\treturn null" % LINES)}), [LINES]],
		["a preload under the check is compiled in every case", _needs({"main.gd": "@tool\nextends Node\n\n\nfunc _ready() -> void:\n\tif Engine.is_editor_hint():\n\t\tprint(preload(\"%s\"))\n" % LINES}), [LINES]],
	])


static func _what_a_kept_file_needs() -> bool:
	var root: String = _new_game()
	_write(root + "main.gd", "extends Node\nconst A := preload(\"%s\")\n" % THEME)
	var asked: RefCounted = LEAVE_OUT.new()
	var needed: Dictionary = asked.find_needed(root)
	return SUPPORT.pins(NAME, [
		["the script of a kept theme is kept too, for the same reason",
			needed.get("res://addons/eventsheet/theme/event_sheet_editor_style.gd", ""), root + "main.gd"],
	])


static func _answers_and_summary() -> bool:
	var asked: RefCounted = LEAVE_OUT.new()
	asked._ready_to_answer = true
	asked._needed[LINES] = "res://main.gd"
	var rows: Array = [
		["a file of the game is never left out", asked.leaves_out("res://eventsheet_addons/fade/fade_behavior.gd"), false],
		["nor another plugin's", asked.leaves_out("res://addons/eventsheet_library/readme.gd"), false],
		["with nothing asked there is nothing to say", asked.summary(), ""],
		["a file of the plugin is left out", asked.leaves_out(COMMENT_ROW), true],
		["one the game needs is kept", asked.leaves_out(LINES), false],
	]
	var said: String = asked.summary()
	rows.append(["the line says how many were left out", said.contains("left out 1 of the plugin's own files ("), true])
	rows.append(["and how many were kept, and why", said.contains("Kept 1 (") and said.ends_with("because of res://main.gd."), true])
	var preset_picks: RefCounted = LEAVE_OUT.new()
	preset_picks._picks_files = true
	rows.append(["a preset that picks its scenes decides by itself", preset_picks.leaves_out(COMMENT_ROW), false])
	ProjectSettings.set_setting(SETTING, false)
	rows.append(["switched off, every file ships", LEAVE_OUT.new().leaves_out(COMMENT_ROW), false])
	ProjectSettings.set_setting(SETTING, true)
	return SUPPORT.pins(NAME, rows)


static func _setting_and_hook() -> bool:
	EventSheetSettings.register_all()
	var doc: PackedStringArray = []
	var lines: PackedStringArray = FileAccess.get_file_as_string("res://addons/eventforge/settings.gd").split("\n")
	var member: int = lines.find("var leave_out_plugin_files: bool = true")
	for index: int in range(member - 1, 0, -1):
		if not lines[index].begins_with("## "):
			break
		doc.insert(0, lines[index].substr(3))
	var hover: Script = load("res://addons/eventforge/editor/settings_hover_plugin.gd")
	# An export plugin can only be built inside the editor, so its name is read from its script.
	var hook_name: RegExMatch = RegEx.create_from_string("func _get_name\\(\\) -> String:\\n\\treturn \"(\\w+)\"").search(
		FileAccess.get_file_as_string("res://addons/eventforge/editor/export_integrity_plugin.gd"))
	return SUPPORT.pins(NAME, [
		["the setting is on by default", ProjectSettings.get_setting(SETTING), true],
		["the hook reads the setting that is registered", LEAVE_OUT.SETTING, EventSheetSettings.LEAVE_OUT_SETTING],
		["its row has a hover", hover.key_for("leave_out_plugin_files"), SETTING],
		["which is the setting's sentence", doc, PackedStringArray([EventSheetSettings.LEAVE_OUT_DOC, "[code]%s[/code]" % SETTING])],
		# Godot asks its export plugins by name, and its own "GDScript" one takes every script it is asked about.
		["the hook is asked before Godot's script exporter", hook_name.get_string(1) < "GDScript", true],
	])


## A scene with `source` built into it, written the way Godot saves one.
static func _scene_with(source: String) -> String:
	return "[gd_scene format=3]\n\n[sub_resource type=\"GDScript\" id=\"1\"]\nscript/source = \"%s\"\n\n[node name=\"Main\" type=\"Node\"]\nscript = SubResource(\"1\")\n" % source.replace("\\", "\\\\").replace("\"", "\\\"")


static func _tool_script(body: String) -> String:
	return "@tool\nextends Node2D\n\n\nfunc made() -> Variant:\n\t%s\n" % body


static func _uid_of(path: String) -> String:
	return ResourceUID.id_to_text(ResourceLoader.get_resource_uid(path))


static func _new_game() -> String:
	_games += 1
	return SUPPORT.own_folder("export_game_%d" % _games).trim_suffix("/") + "/"


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Writes a game and returns the plugin files its own files name.
static func _needs(files: Dictionary) -> Array:
	var root: String = _new_game()
	for file: String in files:
		_write(root + file, str(files[file]).replace("{root}", root))
	return _named_in(root)


static func _named_in(root: String) -> Array:
	var needed: Dictionary = LEAVE_OUT.new().find_named(root)
	var out: Array = []
	for path: String in needed:
		if str(needed[path]).begins_with(root):
			out.append(path)
	out.sort()
	return out
