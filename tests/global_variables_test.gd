# Godot EventSheets - a global is declared once on an autoload and used everywhere.
#
# Pins the VALUES of the three answers: what an autoload DECLARES (read straight off its file, so a
# file nobody has opened still answers), what the folded "Global variables used here" folder SAYS,
# and what the writer WRITES - including the two things it must refuse, a name the autoload already
# has and an @export on a global (a global is not a per-instance designer knob).
@tool
class_name GlobalVariablesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PROBE_PATH := "user://eventforge_global_variables_probe.gd"


static func run() -> bool:
	var ok: bool = true

	# ── What an autoload declares, read off its file ──
	var written: FileAccess = FileAccess.open(PROBE_PATH, FileAccess.WRITE)
	written.store_string("extends Node\n\n"
		+ "var Score: int = 0\n"
		+ "var Lives := 3\n"
		+ "var PlayerName: String = \"\"\n"
		+ "const MAX_LEVEL := 10\n"
		+ "static var runs := 0\n"
		+ "\n"
		+ "func add_score(amount: int) -> void:\n"
		+ "\tvar bonus := 5\n"
		+ "\tScore += amount + bonus\n")
	written.close()
	var declared: Array[Dictionary] = EventSheetGlobalVariables.declared_globals(PROBE_PATH)
	ok = _check("every member is read, and nothing from inside a function is",
		_names(declared), "Score, Lives, PlayerName, MAX_LEVEL, runs") and ok
	ok = _check("a declared type is kept", _entry(declared, "Score").get("type", ""), "int") and ok
	ok = _check("…and so is its value", _entry(declared, "Score").get("value", ""), "0") and ok
	ok = _check("a walrus declaration has no type but keeps its value",
		"%s|%s" % [_entry(declared, "Lives").get("type", ""), _entry(declared, "Lives").get("value", "")],
		"|3") and ok
	ok = _check("a text global keeps its quotes",
		_entry(declared, "PlayerName").get("value", ""), "\"\"") and ok

	# ── The hover the Object bar shows ──
	ok = _check("a global hovers with its value",
		EventSheetGlobalVariables.hover_text("Game", "Score", declared), "Game.Score = 0") and ok
	ok = _check("one the file does not declare hovers with its name alone",
		EventSheetGlobalVariables.hover_text("Game", "Nope", declared), "Game.Nope") and ok

	# ── The folder's note ──
	ok = _check("one source reads as one source",
		EventSheetGlobalVariables.used_here_note([
			{"autoload": "Game", "name": "Score"}, {"autoload": "Game", "name": "Lives"}]),
		"Score · Lives  (from Game)") and ok
	ok = _check("two sources both get named",
		EventSheetGlobalVariables.used_here_note([
			{"autoload": "Game", "name": "Score"}, {"autoload": "Save", "name": "Slot"}]),
		"Score · Slot  (from Game, Save)") and ok
	ok = _check("a file that touches none grows no folder",
		EventSheetGlobalVariables.used_here_note([]), "") and ok

	# ── The writer ──
	var target: EventSheetResource = EventSheetResource.new()
	target.host_class = "Node"
	ok = _check("a global is written",
		EventSheetGlobalVariables.write_global(target, "Score", "int", 0), true) and ok
	var placed: LocalVariable = target.events[0] as LocalVariable
	ok = _check("…as an ordinary member variable, by name",
		placed.name, "Score") and ok
	ok = _check("…with the type it was given", placed.type_name, "int") and ok
	ok = _check("…and its value", placed.default_value, 0) and ok
	ok = _check("a global is never an Inspector property - it is not a per-object knob",
		placed.exported, false) and ok
	ok = _check("a second global lands after the first, so the head stays one block",
		EventSheetGlobalVariables.write_global(target, "Lives", "int", 3), true) and ok
	ok = _check("…in that order",
		"%s, %s" % [(target.events[0] as LocalVariable).name, (target.events[1] as LocalVariable).name],
		"Score, Lives") and ok
	ok = _check("a name the file already declares is refused, never shadowed",
		EventSheetGlobalVariables.write_global(target, "Score", "float", 1.0), false) and ok
	ok = _check("and so is a nameless one",
		EventSheetGlobalVariables.write_global(target, "", "int", 0), false) and ok
	ok = _check("a missing sheet is refused rather than crashed on",
		EventSheetGlobalVariables.write_global(null, "Score", "int", 0), false) and ok

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE_PATH))
	ok = _autoload_never_hides_itself() and ok
	ok = _window_fits_its_form() and ok
	return _enter_adds() and ok


## Godot refuses a script whose class_name equals the autoload it is registered as. A new global's sheet
## and the Entity System starter therefore carry no class name; the compiler is untouched, so a sheet
## that already holds both names still emits the same bytes (and still hits Godot's refusal).
static func _autoload_never_hides_itself() -> bool:
	var ok: bool = true
	var probe_name: String = "ZzHidesProbe"
	var path: String = "user://zz_hides_probe.gd"
	var fresh: EventSheetResource = EventSheetGlobalVariables.build_global_sheet(probe_name, path)
	var system: EventSheetResource = EventSheetStarterTemplates._build_system_starter()
	var old_shape: EventSheetResource = EventSheetGlobalVariables.build_global_sheet(probe_name, path)
	old_shape.custom_class_name = probe_name
	var fresh_out: String = str(EventSheetCompiler.compile(fresh, path, true).get("output", ""))
	var old_out: String = str(EventSheetCompiler.compile(old_shape, "user://zz_hides_old.gd").get("output", ""))
	var system_out: String = str(EventSheetCompiler.compile(system, "user://zz_system_probe.gd").get("output", ""))
	ok = _check("a new global's sheet emits no class_name line", fresh_out.contains("class_name"), false) and ok
	ok = _check("the Entity System starter emits no class_name line", system_out.contains("class_name"), false) and ok
	ok = _check("a sheet that already holds both names still emits its class_name line",
		old_out.contains("class_name %s" % probe_name), true) and ok
	ok = _check("a new global's file starts with extends Node, the host an autoload must have",
		fresh_out.begins_with("extends Node"), true) and ok
	ok = _check("a new global's file says where the autoload entry can be seen",
		fresh_out.contains("Project Settings > Globals > Autoload"), true) and ok
	# The file as the dock opens it: the first global lands after the head, never above `extends`.
	var reopened: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
	ok = _check("the new global's file opens as an autoload-shaped sheet", reopened != null, true) and ok
	if reopened != null:
		EventSheetGlobalVariables.write_global(reopened, "Score", "int", 0)
		var again: String = str(EventSheetCompiler.echo(reopened).get("output", ""))
		ok = _check("the first global is written after extends, not above it",
			again.find("extends Node") >= 0 and again.find("extends Node") < again.find("var Score"), true) and ok
	ProjectSettings.set_setting("autoload/%s" % probe_name, "*%s" % path)
	var fresh_script: GDScript = GDScript.new()
	fresh_script.source_code = fresh_out
	ok = _check("with the autoload registered, the new global's script parses", fresh_script.reload(true), OK) and ok
	var old_script: GDScript = GDScript.new()
	old_script.source_code = old_out
	ok = _check("with the autoload registered, the old shape is the one Godot refuses (probe)",
		old_script.reload(true) != OK, true) and ok
	ProjectSettings.set_setting("autoload/%s" % probe_name, null)
	for leftover: String in [path, "user://zz_hides_old.gd", "user://zz_system_probe.gd"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(leftover))
	return ok


## The row preview wraps at a width of its own. With none, the first layout of the window wraps it a
## letter a line, and the Add global variable window opened twice the height of its form.
static func _window_fits_its_form() -> bool:
	var host: Control = Control.new()
	var globals: RefCounted = load("res://addons/eventsheet/editor/dock/global_variable_window.gd").new()
	globals.init(host)
	globals._build_dialog()
	var width: float = (globals.get("_preview") as Label).custom_minimum_size.x
	host.free()
	return _check("the Add global variable preview wraps at a width of its own", width,
		EventSheetPalette.scaled_f(EventSheetPopupUI.HINT_WRAP_WIDTH))


## Enter in the Name or the Value field is the Add button, as it is in every other window with a field.
static func _enter_adds() -> bool:
	var host: Control = Control.new()
	var globals: RefCounted = load("res://addons/eventsheet/editor/dock/global_variable_window.gd").new()
	globals.init(host)
	globals._build_dialog()
	var wired: Array = []
	for field: LineEdit in [globals.get("_name_edit"), globals.get("_value_edit")]:
		wired.append(field.text_submitted.get_connections().any(
			func(connection: Dictionary) -> bool: return (connection["callable"] as Callable).get_object() == globals.get("_dialog")))
	host.free()
	return _check("Enter in the name and in the value field is the Add button", wired, [true, true])


static func _names(entries: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		parts.append(str(entry.get("name", "")))
	return ", ".join(parts)


static func _entry(entries: Array[Dictionary], wanted: String) -> Dictionary:
	for entry: Dictionary in entries:
		if str(entry.get("name", "")) == wanted:
			return entry
	return {}


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("global_variables_test", label, actual, expected)
