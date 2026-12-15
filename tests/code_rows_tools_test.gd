# EventSheets - the editor-tool starters, the tool guides and the sixteen sample tools open with no row
# drawn as code.
#
# The fifteen starters are compiled and opened again, because that is how a tool a user starts here
# comes back; every `gdscript` block of the tool guides is a script somebody copies out of a guide and
# opens; and the sixteen sample tools under tests/fixtures/editor_tools cover what Godot's editor plugin
# page can add (docks, an Inspector editor, importers, 3D handles, an export hook, menus, a debugger
# tab, thumbnails, dialogs, overlays and command tools).
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
const P := "code_rows_tools_test"
const STARTERS := "res://addons/eventsheet/editor/dock/starter_templates.gd"
const GUIDES: PackedStringArray = [
	"res://docs/GUIDE-BUILDING-EDITOR-TOOLS.md",
	"res://docs/GUIDE-EDITOR-TOOLS.md",
	"res://docs/GUIDE-BUILDING-ON-EVENTSHEETS.md",
]


static func run() -> bool:
	var ok: bool = true
	var starters: GDScript = load(STARTERS)
	var found: PackedStringArray = PackedStringArray()
	var made: int = 0
	for shape: Dictionary in starters.EDITOR_TOOL_SHAPES:
		var path: String = SUPPORT.own_path("starter_%s.gd" % str(shape["label"]).to_snake_case().replace(" ", "_").replace("-", "_"))
		var text: String = SUPPORT.compile_output(starters.build_starter(int(shape["id"])), path)
		made += 1
		found.append_array(ROWS.problems_of_source(text, path))
	ok = SUPPORT.check(P, "the fifteen editor tool starters were compiled and opened", made, 15) and ok
	ok = SUPPORT.check(P, "no starter row is drawn as code", found, PackedStringArray()) and ok
	var blocks: int = 0
	found = PackedStringArray()
	for guide: String in GUIDES:
		var index: int = 0
		for block: String in ROWS.guide_blocks(guide):
			index += 1
			blocks += 1
			found.append_array(ROWS.problems_of_source(ROWS.as_script(block), "%s#%d" % [guide.get_file(), index]))
	ok = SUPPORT.check(P, "the guides hold gdscript blocks to open", blocks > 50, true) and ok
	ok = SUPPORT.check(P, "no guide block row is drawn as code", found, PackedStringArray()) and ok
	var tools: PackedStringArray = PackedStringArray()
	for name: String in DirAccess.get_files_at("res://tests/fixtures/editor_tools"):
		if name.ends_with(".gd"):
			tools.append("res://tests/fixtures/editor_tools/" + name)
	ok = SUPPORT.check(P, "the sixteen sample tools are there", tools.size(), 16) and ok
	ok = SUPPORT.check(P, "no sample tool row is drawn as code", ROWS.problems(tools), PackedStringArray()) and ok
	return ok
