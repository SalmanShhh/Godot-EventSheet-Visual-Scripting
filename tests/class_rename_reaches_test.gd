# Godot EventSheets - what renaming a class changes in the project's scripts and sheets: its types and
# the lines that name the class, never a node path, a text in quotes, a member of something else, or a
# name the script declares itself. A file keeps its byte order mark and its line endings, and the count
# the window shows is the number of places written.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "class_rename_reaches_test"

## [what the line is, the line, the line after Player became Hero]
const LINES: Array = [
	["a type", "var p: Player", "var p: Hero"],
	["a typed list", "var p: Array[Player] = []", "var p: Array[Hero] = []"],
	["a typed dictionary", "var p: Dictionary[String, Player]", "var p: Dictionary[String, Hero]"],
	["a new one", "var p := Player.new()", "var p := Hero.new()"],
	["a constant of it", "print(Player.SPEED)", "print(Hero.SPEED)"],
	["is", "print(self is Player)", "print(self is Hero)"],
	["as", "var p := get_child(0) as Player", "var p := get_child(0) as Hero"],
	["a return type", "func a() -> Player:\n\treturn null", "func a() -> Hero:\n\treturn null"],
	["a parameter", "func a(p: Player) -> void:\n\tpass", "func a(p: Hero) -> void:\n\tpass"],
	["a loop", "for p: Player in all:", "for p: Hero in all:"],
	["a class inside it", "var p: Player.Kind", "var p: Hero.Kind"],
	["a node path", "$Player/Sprite.play()", "$Player/Sprite.play()"],
	["a node path further in", "$World/Player/Sprite.play()", "$World/Player/Sprite.play()"],
	["a node path up", "$\"../Player\".play()", "$\"../Player\".play()"],
	["a unique node", "%Player.play()", "%Player.play()"],
	["a unique node in a path", "$World/%Player/Sprite.play()", "$World/%Player/Sprite.play()"],
	["a quoted unique node", "%\"Player\".play()", "%\"Player\".play()"],
	["a node typed as the class", "var p: Player = $Player as Player", "var p: Hero = $Player as Hero"],
	["the remainder of a division", "print(5 % Player.SIZE)", "print(5 % Hero.SIZE)"],
	["a value put in a text", "print(\"%s\" % Player.SIZE)", "print(\"%s\" % Hero.SIZE)"],
	["a text", "print(\"Player\")", "print(\"Player\")"],
	["a node by its path", "get_node(\"Player\").hide()", "get_node(\"Player\").hide()"],
	["a name", "add_to_group(&\"Player\")", "add_to_group(&\"Player\")"],
	["a file", "var p := preload(\"res://Player.gd\")", "var p := preload(\"res://Player.gd\")"],
	["a member after a dot", "print(world.Player.name)", "print(world.Player.name)"],
	["a key", "var d := {Player = 1}", "var d := {Player = 1}"],
	["a longer name", "print(PlayerState, MyPlayer)", "print(PlayerState, MyPlayer)"],
]


static func run() -> bool:
	var rows: Array = []
	for line: Array in LINES:
		var said: Dictionary = EventSheetRefactor.rename_class_in_script("extends Node\n%s\n" % line[1], "Player", "Hero")
		rows.append([line[0], said["text"], "extends Node\n%s\n" % line[2]])
		rows.append(["%s, counted" % line[0], said["count"], str(line[2]).count("Hero")])
	rows.append_array(_whole_files())
	rows.append_array(_own_names())
	rows.append_array(_files_written())
	rows.append_array(_rows_of_a_sheet())
	rows.append_array(_said_in_the_window())
	return SUPPORT.pins(NAME, rows)


static func _whole_files() -> Array:
	var long_text: String = "extends Node\nvar t := \"\"\"\nPlayer is here\n\t$Player and Player.new()\n\"\"\"\nvar p: Player\n"
	return [
		["words inside a text over several lines stay", _renamed(long_text), long_text.replace("p: Player", "p: Hero")],
		["extends", _renamed("extends Player\n"), "extends Hero\n"],
		["Windows line endings stay", _renamed("extends Node\r\nvar p: Player\r\n"), "extends Node\r\nvar p: Hero\r\n"],
		["a script that never says it is untouched", _renamed("extends Node\nvar p := $Player\n"), "extends Node\nvar p := $Player\n"],
	]


## A name the script declares itself is that one, not the class.
static func _own_names() -> Array:
	var rows: Array = []
	for declared: String in ["enum Kind { Player, Enemy }\nfunc a() -> void:\n\tprint(Kind.Player)\n",
			"var Player := 3\nfunc a() -> void:\n\tprint(Player)\n",
			"signal Player\nfunc a() -> void:\n\tPlayer.emit()\n",
			"func Player() -> void:\n\tpass\nfunc a() -> void:\n\tPlayer()\n"]:
		var source: String = "extends Node\n" + declared
		rows.append(["left alone: %s" % declared.get_slice("\n", 0), _renamed(source), source])
	return rows


static func _files_written() -> Array:
	var marked: String = SUPPORT.own_path("marked_door.gd")
	var plain: String = SUPPORT.own_path("plain_door.gd")
	var bytes: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	bytes.append_array("extends Node\r\nvar p: Player = $Player\r\n".to_utf8_buffer())
	_write(marked, bytes)
	_write(plain, "extends Player\nvar q := [Player.new(), Player.new()]\n".to_utf8_buffer())
	var paths: PackedStringArray = PackedStringArray([marked, plain])
	var asked: Array[Dictionary] = EventSheetHeadActions.rename_class_across("Player", "Hero", {}, PackedStringArray(), paths, false)
	var untouched: bool = FileAccess.get_file_as_bytes(marked) == bytes
	var done: Array[Dictionary] = EventSheetHeadActions.rename_class_across("Player", "Hero", {}, PackedStringArray(), paths, true)
	var expected: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	expected.append_array("extends Node\r\nvar p: Hero = $Player\r\n".to_utf8_buffer())
	var counts: Callable = func(entry: Dictionary) -> int: return entry["count"]
	return [
		["asking writes nothing", untouched, true],
		["the counts asked are the counts written", asked.map(counts), done.map(counts)],
		["one place in the first, three in the second", done.map(counts), [1, 3]],
		["the byte order mark and the line endings stay", FileAccess.get_file_as_bytes(marked), expected],
		["the second file is written", FileAccess.get_file_as_string(plain), "extends Hero\nvar q := [Hero.new(), Hero.new()]\n"],
	]


## The same in a sheet that is open: its rows are renamed, its node paths and texts are not.
static func _rows_of_a_sheet() -> Array:
	var source: String = "class_name Guard\nextends Node\n\nvar near: Player\n\n\nfunc _ready() -> void:\n\tnear = $Player\n\tprint(\"Player\", near is Player)\n"
	var path: String = SUPPORT.own_path("guard.gd")
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = path
	var renamed: int = EventSheetRefactor.rename_class(sheet, "Player", "Hero")
	return [
		["two places in the sheet", renamed, 2],
		["and its script says so", SUPPORT.compile_output(sheet, path), source.replace("near: Player", "near: Hero").replace("is Player", "is Hero")],
	]


## A tab Ctrl+Z will not bring back, and a file that cannot be written, are said beside the file.
static func _said_in_the_window() -> Array:
	var edits: GDScript = load("res://addons/eventsheet/editor/dock/class_rename_edits.gd")
	var entries: Array[Dictionary] = [{"path": "res://a.gd", "count": 1, "saved": true}, {"path": "res://b.gd", "count": 3, "saved": true},
		{"path": "res://c.gd", "count": 2, "saved": false}]
	return [
		["each file and what happens to it", edits.places(entries, {"res://b.gd": null}), [["a.gd", "1 place"],
			["b.gd", "3 places - Ctrl+Z will not undo it (unsaved tab)"], ["c.gd", "not changed: not UTF-8 text"]]],
		["Sheet Type names the tab too", edits.with_tabs_that_stay("renames 3 uses in 2 sheets", [entries[1]] as Array[Dictionary]),
			"renames 3 uses in 2 sheets. Ctrl+Z will not undo it in b.gd (unsaved tab)."],
	]


static func _renamed(source: String) -> String:
	return str(EventSheetRefactor.rename_class_in_script(source, "Player", "Hero")["text"])


static func _write(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
