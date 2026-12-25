@tool
class_name EventSheetStarterTemplates
extends RefCounted

# "New from template" starter sheets (the New-Sheet ▾ menu / shortcut / command palette / Welcome).
#
# Owns the template PopupMenu and builds a fresh EventSheetResource for each built-in starter
# (platformer, top-down, 3D controllers, autoload singletons, a signal-driven behavior component)
# plus any project template dropped in res://eventsheet_templates/. Extracted from event_sheet_dock.gd
# so the dock stays focused; the dock keeps a thin _open_template_menu() delegate (so the menu item,
# the shortcut, the palette entry, and the Welcome button all keep calling the dock unchanged) and
# this class reaches back through the dock reference to adopt the new sheet (setup) + reset its
# title strip / undo history / dirty state and write the status bar.

var _dock: Control = null


func init(dock: Control) -> void:
	_dock = dock

var _template_menu: PopupMenu = null


func open_menu() -> void:
	_build_template_menu_items()
	EventSheetWindowPlacement.popup_at(_template_menu, Vector2i(_dock.get_screen_transform() * _dock.get_local_mouse_position()))

## Rebuilt on every open so project templates (res://eventsheet_templates/, ids 100+)
## appear the moment a .tres lands in the folder - same zero-config convention as
## eventsheet_addons/.
var _project_template_paths: PackedStringArray = PackedStringArray()


func _build_template_menu_items() -> void:
	if _template_menu == null:
		_template_menu = PopupMenu.new()
		_template_menu.id_pressed.connect(_new_sheet_from_template)
		_dock.add_child(_template_menu)
	_template_menu.clear()
	# The creation-time ASK: what kind of Godot script is this sheet for? Sections mirror
	# EventSheetScriptIntent so a newcomer discovers custom resources and editor tools at the
	# same moment they discover behaviours - without a wizard slowing every creation down.
	var section: String = ""
	for starter: Dictionary in MENU_STARTERS:
		if not is_offered(starter):
			continue
		if str(starter["section"]) != section:
			section = str(starter["section"])
			_template_menu.add_separator(section)
		_template_menu.add_item(str(starter["label"]), int(starter["id"]))
	_template_menu.add_separator("Editor Tools - run inside the editor")
	# Fifteen shapes is too many to read as a flat run in a menu that also offers game starters,
	# so the whole family lives behind one entry, a window that asks what you want to make. The
	# fifteen shapes keep their ids and their exact words.
	_template_menu.add_item("Editor Tool…", TOOL_WINDOW_ID)
	_project_template_paths = EventSheetTemplates.list_templates()
	# (the project-templates section follows the entry above)
	if not _project_template_paths.is_empty():
		_template_menu.add_separator("Project templates")
		for index in _project_template_paths.size():
			_template_menu.add_item(_project_template_paths[index].get_file().get_basename().capitalize(), 100 + index)


## Whether a starter is offered in this project. A starter whose rows are a pack's words lists that
## pack's script under `needs`; a project the plugin was installed into without the packs folder has
## none of them, and the sheet it made there read every one of those rows as an empty template.
static func is_offered(starter: Dictionary) -> bool:
	for path: Variant in starter.get("needs", []):
		if not ResourceLoader.exists(str(path)):
			return false
	return true


## Every game starter the New-Sheet menu offers, in its order: the menu reads `label` under its
## `section` divider; the Start page shelves it under `shelf` with its `kind` beside the name; the
## Start page and the New Event Sheet window both say `pitch` for it, the Start page puts the short
## `line` beside its name and draws the
## editor icon of `host`, the class the starter's script extends. One table, so a starter is described
## once wherever it is offered.
const MENU_STARTERS: Array[Dictionary] = [
	{"id": 0, "host": "Node", "label": "Blank Sheet", "section": "Scripts on a node", "shelf": "2D", "kind": "Empty", "line": "Starts with nothing",
		"pitch": "An empty sheet. Start with a blank event and go."},
	{"id": 1, "host": "CharacterBody2D", "label": "Platformer Starter", "section": "Scripts on a node", "shelf": "2D", "kind": "Platformer", "line": "Run and jump",
		"pitch": "Run, jump and coyote time, already wired - a character that feels right on the first run."},
	{"id": 2, "host": "CharacterBody2D", "label": "Top-down Starter", "section": "Scripts on a node", "shelf": "2D", "kind": "Top-down", "line": "Walk in eight directions",
		"pitch": "Eight-way movement on the arrow keys - the shape every top-down game starts from."},
	{"id": 6, "host": "CharacterBody3D", "label": "First-Person Controller (3D)", "section": "Scripts on a node", "shelf": "3D", "kind": "First person", "line": "Walk and look around",
		"pitch": "Walk relative to where the camera faces, and jump - a CharacterBody3D ready for a level."},
	{"id": 7, "host": "CharacterBody3D", "label": "Third-Person Mover (3D)", "section": "Scripts on a node", "shelf": "3D", "kind": "Third person", "line": "Turns the way it goes",
		"pitch": "Move on the ground plane and turn to face the way you go."},
	{"id": 30, "host": "CharacterBody3D", "label": "Boomer Arsenal (3D)", "section": "Scripts on a node", "shelf": "3D", "kind": "Shooter", "line": "Weapons and secrets",
		"pitch": "Fire, switch weapons, spend ammo and count secrets."},
	{"id": 31, "host": "Control", "label": "Game Options", "section": "Scripts on a node", "shelf": "UI and menus", "kind": "Menu", "line": "Controls and accessibility",
		"pitch": "The accessibility screen: remapping, effect strength, no flashing, text size and aim help."},
	{"id": 32, "host": "Control", "label": "Level Stats Screen", "section": "Scripts on a node", "shelf": "UI and menus", "kind": "Menu", "line": "Kills, secrets and time",
		"pitch": "The end-of-level tally: kills, secrets and time.",
		"needs": ["res://eventsheet_addons/hud_kit/hud_kit_behavior.gd"]},
	{"id": 33, "host": "StaticBody3D", "label": "Keycard Door (3D)", "section": "Scripts on a node", "shelf": "3D", "kind": "Doors", "line": "Opens with the right key",
		"pitch": "A door that opens for the key it names."},
	{"id": 34, "host": "Control", "label": "Skill Tree Screen", "section": "Scripts on a node", "shelf": "UI and menus", "kind": "Menu", "line": "A button for every skill",
		"pitch": "The picture of a skill tree: a button per skill, the points left and what is granted.",
		"needs": ["res://eventsheet_addons/upgrades/upgrades_addon.gd", "res://eventsheet_addons/hud_kit/hud_kit_behavior.gd"]},
	{"id": 8, "host": "Area2D", "label": "Behavior Component (signal-driven)", "section": "Behaviours - attach under a node",
		"shelf": "Behaviours", "kind": "Behaviour", "line": "Signals in, actions out",
		"pitch": "One behavior you attach to any node: signals in, actions out, nothing else to set up."},
	{"id": 3, "host": "Node", "label": "Game State (Autoload)", "section": "Autoloads - project-wide singletons",
		"shelf": "Project-wide (autoloads)", "kind": "Autoload", "line": "Score and lives every sheet reads",
		"pitch": "The score and the lives every sheet can read, with a signal when the score changes."},
	{"id": 4, "host": "Node", "label": "Event Bus (Autoload)", "section": "Autoloads - project-wide singletons",
		"shelf": "Project-wide (autoloads)", "kind": "Autoload", "line": "Signals any sheet can hear",
		"pitch": "Project-wide signals: any sheet emits them and any sheet listens."},
	{"id": 5, "host": "Node", "label": "Save System (Autoload)", "section": "Autoloads - project-wide singletons",
		"shelf": "Project-wide (autoloads)", "kind": "Autoload", "line": "Save and load numbers",
		"pitch": "Save a number under a name and load it back, in one file in user://."},
	{"id": 11, "host": "Node", "label": "Entity System (Autoload)", "section": "Systems - run over a group of entities",
		"shelf": "Project-wide (autoloads)", "kind": "System", "line": "One sheet for a whole group",
		"pitch": "One sheet that runs over a whole group of entities each tick, instead of a script per entity."},
	{"id": 26, "host": "Node", "label": "Loot Chest (pity rolls)", "section": "Game shapes - a whole mechanic, ready to retune",
		"shelf": "Game shapes", "kind": "Pity rolls", "line": "A miss makes a win likelier",
		"pitch": "A chance that grows with every miss and a cap that guarantees the win."},
	{"id": 27, "host": "Node3D", "label": "Stealth Guard (seen, heard, hunted)", "section": "Game shapes - a whole mechanic, ready to retune",
		"shelf": "Game shapes", "kind": "AI", "line": "Sees, hears and hunts",
		"pitch": "Suspicion that fills while the target is seen, drains when it is not, and starts the hunt."},
	{"id": 28, "host": "Node3D", "label": "Boss Fight (phases and i-frames)", "section": "Game shapes - a whole mechanic, ready to retune",
		"shelf": "Game shapes", "kind": "Phases", "line": "Phases, and safety after a hit",
		"pitch": "Phases from health, each starting exactly once, and a moment of safety after every hit."},
	{"id": 29, "host": "Node", "label": "Mission Timer (a clock with a deadline)", "section": "Game shapes - a whole mechanic, ready to retune",
		"shelf": "Game shapes", "kind": "Clock", "line": "A countdown with a deadline",
		"pitch": "A countdown, the m:ss the player reads, and the fail event, as one shape."},
	{"id": 9, "host": "Resource", "label": "Custom Resource (data + logic)", "section": "Custom Resources - data assets (.tres)",
		"shelf": "Data", "kind": "Data", "line": "A data asset you fill in",
		"pitch": "A data asset your designers fill in like a table, saved as .tres files."},
]

## Every shape Godot's editor can be extended in, as {id, label, note} in the order the submenu
## fixed. The note is the second column of that list - what the shape IS, in the words a reader who
## has never opened Godot's class reference would use. One table, so the submenu, the FileSystem
## Create New dialog and the Manual cannot drift from each other.
const EDITOR_TOOL_SHAPES: Array[Dictionary] = [
	{"id": 10, "label": "One-click chore", "note": "run it yourself, from the sheet's bar"},
	{"id": 12, "label": "Editor plugin", "note": "the editor switches it on and off"},
	{"id": 13, "label": "Importer add-on", "note": "runs when files are imported"},
	{"id": 14, "label": "Export hook", "note": "runs when the project is exported"},
	{"id": 15, "label": "Dock panel", "note": "a panel beside the Scene dock"},
	{"id": 16, "label": "Bottom panel", "note": "beside Output and Debugger"},
	{"id": 17, "label": "Tools menu item", "note": "Project > Tools > your entry"},
	{"id": 18, "label": "Inspector add-on", "note": "buttons and editors in the Inspector"},
	{"id": 19, "label": "Context menu item", "note": "right-click in the Scene or FileSystem dock"},
	{"id": 20, "label": "Viewport overlay", "note": "draw over the 2D view"},
	{"id": 21, "label": "Thumbnail maker", "note": "previews for a file type"},
	{"id": 22, "label": "Debugger panel", "note": "a tab while the game runs"},
	{"id": 23, "label": "Command tool", "note": "headless, run with arguments"},
	{"id": 24, "label": "Test sheet", "note": "check rows and a verdict"},
	{"id": 25, "label": "Object type", "note": "a node of your own in Create Node"},
]

## The fifteen shapes in three questions a person actually has, as {title, ids}: a chore of my own that I
## run, something added to the editor, something that runs by itself. The ids are EDITOR_TOOL_SHAPES'.
const EDITOR_TOOL_GROUPS: Array[Dictionary] = [
	{"title": "A chore I run myself", "ids": [10, 23, 24]},
	{"title": "Something added to the editor", "ids": [15, 16, 17, 18, 19, 20, 21, 22, 25, 12]},
	{"title": "Something that runs by itself", "ids": [13, 14]},
]

## One plain sentence for each shape, in the words of someone who has not met the class behind it.
const EDITOR_TOOL_PLAIN: Dictionary = {
	10: "press Run now and it does its job once",
	12: "start from just on and off",
	13: "when files are imported",
	14: "when the project is exported",
	15: "beside the Scene dock",
	16: "beside Output and Debugger",
	17: "Project > Tools > your entry",
	18: "buttons in the Inspector",
	19: "right-click a node or a file",
	20: "draw over the 2D view",
	21: "pictures for a file type",
	22: "a tab while the game runs",
	23: "run from a terminal, without the editor",
	24: "check rows and a verdict",
	25: "a node of your own",
}

## Where the shape's file goes and when it runs, said once the shape is selected. The Godot class comes
## from the starter itself.
const EDITOR_TOOL_WHERE: Dictionary = {
	10: "Makes one sheet in res://tools/. Runs in the editor, never in the game.",
	12: "Makes a plugin folder in res://addons/. The editor switches it on and off.",
	13: "Makes one sheet in res://tools/. The editor calls it with the paths it imported.",
	14: "Makes one sheet in res://tools/. The editor calls it as an export begins.",
	15: "Makes a plugin folder in res://addons/. It hangs a panel beside the Scene dock.",
	16: "Makes a plugin folder in res://addons/. It hangs a tab beside Output and Debugger.",
	17: "Makes a plugin folder in res://addons/. It adds one entry under Project > Tools.",
	18: "Makes an add-on sheet; a plugin hands it to the Inspector.",
	19: "Makes an add-on sheet; a plugin hands it to the right-click menus.",
	20: "Makes a plugin folder in res://addons/. It draws over the 2D view.",
	21: "Makes an add-on sheet; a plugin hands it to the FileSystem dock.",
	22: "Makes an add-on sheet; a plugin hands it to the Debugger.",
	23: "Makes one sheet in res://tools/. Run by the Godot binary with --script.",
	24: "Makes one test sheet. Tools > Run Tests runs it.",
	25: "Makes a plugin folder in res://addons/. It teaches Create Node a node of your own.",
}


## Every word the "What do you want to make?" window reads out of the tables above. The tables are data, and
## the translation harvest reads only literal translate() calls, so each word is spelled out here once; a test
## pins that nothing the tables hold is missing from this list. Never called while the editor runs.
static func tool_window_words() -> PackedStringArray:
	return PackedStringArray([
		EventSheetL10n.translate("One-click chore"),
		EventSheetL10n.translate("run it yourself, from the sheet's bar"),
		EventSheetL10n.translate("Editor plugin"),
		EventSheetL10n.translate("the editor switches it on and off"),
		EventSheetL10n.translate("Importer add-on"),
		EventSheetL10n.translate("runs when files are imported"),
		EventSheetL10n.translate("Export hook"),
		EventSheetL10n.translate("runs when the project is exported"),
		EventSheetL10n.translate("Dock panel"),
		EventSheetL10n.translate("a panel beside the Scene dock"),
		EventSheetL10n.translate("Bottom panel"),
		EventSheetL10n.translate("beside Output and Debugger"),
		EventSheetL10n.translate("Tools menu item"),
		EventSheetL10n.translate("Project > Tools > your entry"),
		EventSheetL10n.translate("Inspector add-on"),
		EventSheetL10n.translate("buttons and editors in the Inspector"),
		EventSheetL10n.translate("Context menu item"),
		EventSheetL10n.translate("right-click in the Scene or FileSystem dock"),
		EventSheetL10n.translate("Viewport overlay"),
		EventSheetL10n.translate("draw over the 2D view"),
		EventSheetL10n.translate("Thumbnail maker"),
		EventSheetL10n.translate("previews for a file type"),
		EventSheetL10n.translate("Debugger panel"),
		EventSheetL10n.translate("a tab while the game runs"),
		EventSheetL10n.translate("Command tool"),
		EventSheetL10n.translate("headless, run with arguments"),
		EventSheetL10n.translate("Test sheet"),
		EventSheetL10n.translate("check rows and a verdict"),
		EventSheetL10n.translate("Object type"),
		EventSheetL10n.translate("a node of your own in Create Node"),
		EventSheetL10n.translate("A chore I run myself"),
		EventSheetL10n.translate("Something added to the editor"),
		EventSheetL10n.translate("Something that runs by itself"),
		EventSheetL10n.translate("press Run now and it does its job once"),
		EventSheetL10n.translate("start from just on and off"),
		EventSheetL10n.translate("when files are imported"),
		EventSheetL10n.translate("when the project is exported"),
		EventSheetL10n.translate("beside the Scene dock"),
		EventSheetL10n.translate("buttons in the Inspector"),
		EventSheetL10n.translate("right-click a node or a file"),
		EventSheetL10n.translate("pictures for a file type"),
		EventSheetL10n.translate("run from a terminal, without the editor"),
		EventSheetL10n.translate("a node of your own"),
		EventSheetL10n.translate("Makes one sheet in res://tools/. Runs in the editor, never in the game."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. The editor switches it on and off."),
		EventSheetL10n.translate("Makes one sheet in res://tools/. The editor calls it with the paths it imported."),
		EventSheetL10n.translate("Makes one sheet in res://tools/. The editor calls it as an export begins."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. It hangs a panel beside the Scene dock."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. It hangs a tab beside Output and Debugger."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. It adds one entry under Project > Tools."),
		EventSheetL10n.translate("Makes an add-on sheet; a plugin hands it to the Inspector."),
		EventSheetL10n.translate("Makes an add-on sheet; a plugin hands it to the right-click menus."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. It draws over the 2D view."),
		EventSheetL10n.translate("Makes an add-on sheet; a plugin hands it to the FileSystem dock."),
		EventSheetL10n.translate("Makes an add-on sheet; a plugin hands it to the Debugger."),
		EventSheetL10n.translate("Makes one sheet in res://tools/. Run by the Godot binary with --script."),
		EventSheetL10n.translate("Makes one test sheet. Tools > Run Tests runs it."),
		EventSheetL10n.translate("Makes a plugin folder in res://addons/. It teaches Create Node a node of your own.")
	])


## The id the New-Sheet menu's "Editor tool..." entry carries: it opens the window that asks what the
## person wants to make, and the choice made there is built like any other starter.
const TOOL_WINDOW_ID: int = 9000

var _tool_window: RefCounted = null


## Opens the "What do you want to make?" window. The choice made in it opens that starter in the dock.
func open_tool_window() -> void:
	if _tool_window == null:
		_tool_window = EventSheetNewToolDialog.new()
		_tool_window.init_dialog(_dock)
		_tool_window.chosen.connect(_new_sheet_from_template)
	_tool_window.open()


## The class the editor calls for a tool starter, read off the starter itself (nothing is written).
static func host_class_of(template_id: int) -> String:
	return _build_starter_as_made(template_id).host_class


## A signal-driven BEHAVIOR COMPONENT starter - the Godot composition idiom modelled by example, so a
## newcomer's first copy is NOT a monolithic god-sheet. It compiles to an attachable Node with a typed
## `host` accessor (its parent), reacts to the host's body_entered SIGNAL (no per-frame polling), and
## emits its own (On Collected) so other sheets stay decoupled. `value` is an exported designer knob.
static func _build_behavior_component_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.behavior_mode = true
	sheet.host_class = "Area2D"
	sheet.custom_class_name = "PickupBehavior"
	sheet.variables = {"value": {"type": "int", "default": 1, "exported": true}}
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Behavior Component[/b] - Godot's answer to a node-attached behavior. Instead of one big sheet on the root, this is a small reusable piece you ATTACH as a child of the node it controls (here, an Area2D pickup); it compiles to a Node, and [code]host[/code] is the node it is attached to.\nIt REACTS to a signal (the host's body_entered) instead of checking every frame, and EMITS its own (On Collected) so other sheets stay decoupled. [code]value[/code] is a designer knob in the Inspector."
	sheet.events.append(about)
	var declared_signal: RawCodeRow = RawCodeRow.new()
	declared_signal.code = "## @ace_trigger\n## @ace_name(\"On Collected\")\n## @ace_category(\"Pickup\")\nsignal collected(by: Node, amount: int)"
	sheet.events.append(declared_signal)
	var on_ready: EventRow = EventRow.new()
	on_ready.trigger_provider_id = "Core"
	on_ready.trigger_id = "OnReady"
	var connect_signal: RawCodeRow = RawCodeRow.new()
	connect_signal.code = "if host != null:\n\thost.body_entered.connect(func(body: Node) -> void:\n\t\tcollected.emit(body, value)\n\t\thost.queue_free()\n\t)"
	on_ready.actions.append(connect_signal)
	sheet.events.append(on_ready)
	return sheet


## A LOOT CHEST starter: randomness a player can trust. Every miss raises the odds, the cap
## guarantees the win and the win puts the counter back - the four halves that make a pity system,
## laid out so the whole shape reads as one idea and the three numbers are the only things to tune.
static func _build_loot_chest_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.custom_class_name = "LootChest"
	sheet.class_description = "A chest whose odds owe you one: every miss raises the chance of a rare item, and a cap guarantees it."
	sheet.variables = {
		"base_chance": {"type": "float", "default": 0.05, "exported": true,
			"attributes": {"tooltip": "The base odds of a rare item (0.05 is 5%). Every roll adds pity_step on top, the first one included."}},
		"pity_step": {"type": "float", "default": 0.02, "exported": true,
			"attributes": {"tooltip": "How much each roll without a rare item raises the odds."}},
		"pity_cap": {"type": "int", "default": 30, "exported": true,
			"attributes": {"tooltip": "The roll that is sure to be rare, counted from the last rare item (30 is the 30th roll)."}},
		"pity": {"type": "int", "default": 0, "exported": false,
			"description": "How many rolls it has been since the last rare item."}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Loot Chest[/b] - a pity system. [code]pity[/code] counts the rolls, the chance grows out of it, roll number [code]pity_cap[/code] always wins, and a win resets the counter. Tune the three exported numbers and leave the shape alone.\nMake a scene with a Node as its root, save this sheet, attach it to the Node and press Play. Nothing opens the chest by itself: call [code]open_chest[/code] from an event (a key press, say) and use what it answers.\nFor a seeded run that replays identically, use the Advanced Random pack's Roll With Pity row instead - same shape, one row, and its counter rides the shared seed."
	sheet.events.append(note)
	var open_chest: EventFunction = EventFunction.new()
	open_chest.function_name = "open_chest"
	open_chest.return_type = TYPE_STRING
	open_chest.description = "Opens the chest and answers what came out."
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(PackedStringArray([
		"pity += 1",
		"var chance := base_chance + pity_step * float(pity)",
		"if pity >= pity_cap or randf() < chance:",
		"\tpity = 0",
		"\treturn \"rare\"",
		"return \"common\""
	]))
	open_chest.events.append(body)
	sheet.functions.append(open_chest)
	return sheet


## A STEALTH GUARD starter: the whole detection loop as events. Sight fills a meter, losing
## sight drains it, the place the target was last seen is remembered, a threshold starts the hunt,
## and a noise anywhere nearby is heard. Every half is a row, so retuning is arithmetic, not surgery.
static func _build_stealth_guard_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node3D"
	sheet.custom_class_name = "StealthGuard"
	sheet.class_description = "A guard that sees, hears, remembers where you were, and hunts once it is sure."
	sheet.variables = {
		"target": {"type": "Node3D", "default": null, "exported": true,
			"attributes": {"tooltip": "Who this guard is looking for."}},
		"sight_range": {"type": "float", "default": 18.0, "exported": true,
			"attributes": {"tooltip": "How far the guard can see."}},
		"detect_rate": {"type": "float", "default": 40.0, "exported": true,
			"attributes": {"tooltip": "Suspicion gained each second while the target is in sight."}},
		"calm_rate": {"type": "float", "default": 15.0, "exported": true,
			"attributes": {"tooltip": "Suspicion lost each second while the target is out of sight."}},
		"suspicion": {"type": "float", "default": 0.0, "exported": false,
			"description": "From 0 to 100: how sure the guard is that someone is there."},
		"last_known": {"type": "Vector3", "default": Vector3.ZERO, "exported": false,
			"description": "Where the target was last seen or heard."},
		"state": {"type": "State", "default": "State.PATROLLING", "expression": true, "exported": false,
			"description": "What the guard is doing."}
	}
	var states: EnumRow = EnumRow.new()
	states.enum_name = "State"
	states.members = PackedStringArray(["PATROLLING", "HUNTING"])
	sheet.events.append(states)
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Stealth Guard[/b] - the detection loop. Suspicion FILLS while the target is seen and not hidden, DRAINS while it is not, and 100 starts the hunt; [code]last_known[/code] is where to walk to. The guard joins the listening group on created, so any Make Noise row nearby reaches its On Noise Heard event.\nSwap the distance test for the Line Of Sight 3D pack's cone of view, and the walk for the Nav Agent 3D pack - both drop straight in.\nMake a scene with a Node3D for the guard and another Node3D for the one it looks for. Save this sheet, attach it to the guard, drag the other node onto Target in the Inspector and press Play."
	sheet.events.append(note)
	var on_ready: EventRow = EventRow.new()
	on_ready.trigger_provider_id = "Core"
	on_ready.trigger_id = "OnReady"
	var join: RawCodeRow = RawCodeRow.new()
	join.code = "add_to_group(\"hears_noise\", true)"
	on_ready.actions.append(join)
	sheet.events.append(on_ready)
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnPhysicsProcess"
	var loop: RawCodeRow = RawCodeRow.new()
	loop.code = "\n".join(PackedStringArray([
		"var target_is_hidden: bool = target != null and target.get(\"is_hidden\") == true",
		"var can_see: bool = target != null and global_position.distance_to(target.global_position) < sight_range",
		"if can_see and not target_is_hidden:",
		"\tsuspicion = minf(suspicion + detect_rate * delta, 100.0)",
		"\tlast_known = target.global_position",
		"else:",
		"\tsuspicion = maxf(suspicion - calm_rate * delta, 0.0)",
		"if suspicion >= 100.0:",
		"\tstate = State.HUNTING"
	]))
	tick.actions.append(loop)
	sheet.events.append(tick)
	var heard: EventRow = EventRow.new()
	heard.trigger_provider_id = "Core"
	heard.trigger_id = "OnNoiseHeard"
	var react: RawCodeRow = RawCodeRow.new()
	react.code = "\n".join(PackedStringArray([
		"last_known = at",
		"suspicion = minf(suspicion + 30.0, 100.0)"
	]))
	heard.actions.append(react)
	sheet.events.append(heard)
	return sheet


## A BOSS FIGHT starter: two phases from health, an invulnerability window after every hit, and
## the signal that says it is over. The phase guard is what makes each phase start exactly once.
static func _build_boss_fight_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node3D"
	sheet.custom_class_name = "BossFight"
	sheet.class_description = "A boss whose fight moves through phases as its health falls, with an invulnerability window after every hit."
	sheet.variables = {
		"max_hp": {"type": "float", "default": 1000.0, "exported": true,
			"attributes": {"tooltip": "Full health - the number every phase threshold is a share of."}},
		"invulnerable_time": {"type": "float", "default": 0.5, "exported": true,
			"attributes": {"tooltip": "Seconds after a hit during which further hits do nothing."}},
		"hp": {"type": "float", "default": 0.0, "exported": false,
			"description": "Health left. Filled from max_hp when the fight starts."},
		"phase": {"type": "int", "default": 1, "exported": false,
			"description": "The phase the fight is in: 1, 2 or 3."},
		"invulnerable": {"type": "bool", "default": false, "exported": false,
			"description": "True while the window after a hit is open."}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Boss Fight[/b] - phases from health. Each threshold is guarded by the phase the fight is in, which is what makes a phase start exactly ONCE: put what changes in a phase under the line that starts it. After every hit the boss cannot be hurt for [code]invulnerable_time[/code] seconds.\nBind a HUD bar to [code]hp[/code] with the HUD Kit pack, and listen for On Defeated from anywhere.\nMake a scene with a Node3D as its root, save this sheet, attach it to the Node3D and press Play. Call [code]take_damage[/code] from whatever hits the boss."
	sheet.events.append(note)
	var defeated: RawCodeRow = RawCodeRow.new()
	defeated.code = "## @ace_trigger\n## @ace_name(\"On Defeated\")\n## @ace_category(\"Boss\")\nsignal defeated"
	sheet.events.append(defeated)
	var on_ready: EventRow = EventRow.new()
	on_ready.trigger_provider_id = "Core"
	on_ready.trigger_id = "OnReady"
	on_ready.actions.append(_starter_action("SetVar", {"var_name": "hp", "value": "max_hp"}))
	sheet.events.append(on_ready)
	var take_damage: EventFunction = EventFunction.new()
	take_damage.function_name = "take_damage"
	take_damage.description = "Applies a hit, unless the invulnerability window is open."
	var amount: ACEParam = ACEParam.new()
	amount.id = "amount"
	amount.type_name = "float"
	take_damage.params.append(amount)
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(PackedStringArray([
		"if invulnerable or hp <= 0.0:",
		"\treturn",
		"hp = maxf(hp - amount, 0.0)",
		"if phase < 2 and hp <= max_hp * 0.6:",
		"\tphase = 2",
		"if phase < 3 and hp <= max_hp * 0.25:",
		"\tphase = 3",
		"if hp <= 0.0:",
		"\tdefeated.emit()",
		"\treturn",
		"invulnerable = true",
		"await get_tree().create_timer(invulnerable_time).timeout",
		"invulnerable = false"
	]))
	take_damage.events.append(body)
	sheet.functions.append(take_damage)
	return sheet


## A MISSION TIMER starter: a clock, a deadline, a HUD label and the event that fires when the
## time runs out - the four faces of one shape, wired to each other.
static func _build_mission_timer_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.custom_class_name = "MissionTimer"
	sheet.class_description = "A mission clock: it counts down, it shows the time left as minutes and seconds, and it fails the mission at zero."
	sheet.variables = {
		"mission_time": {"type": "float", "default": 180.0, "exported": true,
			"attributes": {"tooltip": "Seconds the mission lasts. 180 is 3:00."}},
		"time_label": {"type": "Label", "default": null, "exported": true,
			"attributes": {"tooltip": "The HUD label that shows the time left."}},
		"mission_time_left": {"type": "float", "default": -1.0, "exported": false,
			"description": "Seconds left on the mission clock. Below 0 until the clock first starts."}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Mission Timer[/b] - a clock with a deadline. The countdown, the m:ss the player reads, and the fail event are one shape.\nTo carry the clock across scenes put [code]mission_time_left[/code] on an autoload, starting at -1 there too (a clock below 0 has not started yet); to survive a quit, set its Save choice to Auto. For a deadline that is not wall time (\"by nightfall\"), compare against your own clock variable instead.\nMake a scene with a Node as its root and a Label under it. Save this sheet, attach it to the root, drag the Label onto Time Label in the Inspector and press Play."
	sheet.events.append(note)
	var failed: RawCodeRow = RawCodeRow.new()
	failed.code = "## @ace_trigger\n## @ace_name(\"On Mission Time Up\")\n## @ace_category(\"Missions\")\nsignal mission_time_up"
	sheet.events.append(failed)
	var on_ready: EventRow = EventRow.new()
	on_ready.trigger_provider_id = "Core"
	on_ready.trigger_id = "OnReady"
	# Only a clock that has not started is filled: one loaded from a save, or carried over from the last
	# scene, goes on from where it was.
	on_ready.conditions.append(_compare("mission_time_left", "<", "0.0"))
	on_ready.actions.append(_starter_action("SetVar", {"var_name": "mission_time_left", "value": "mission_time"}))
	sheet.events.append(on_ready)
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnProcess"
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(PackedStringArray([
		"mission_time_left = maxf(0.0, mission_time_left - delta)",
		"if time_label != null:",
		"\ttime_label.text = \"%02d:%02d\" % [int(mission_time_left / 60.0), int(mission_time_left) % 60]",
		"if mission_time_left <= 0.0:",
		"\tmission_time_up.emit()",
		"\tset_process(false)"
	]))
	tick.actions.append(body)
	sheet.events.append(tick)
	return sheet


## A CUSTOM RESOURCE starter - Godot's data-asset idiom modelled by example, so a newcomer's
## first resource sheet steers toward its full potential: exported variables ARE the asset's
## designer-editable fields, logic lives in functions (resources have no _process), and a signal
## lets live data notify listeners. Each .tres created from the compiled class is its own asset.
## An ENTITY SYSTEM starter (composition / ECS-lite): a system runs its step over every entity in a
## GROUP each frame, instead of copying logic onto every node. Compiles to an autoload singleton with an
## OnProcess that loops get_nodes_in_group - the Godot-native "systems over groups" pattern. Tag entities
## with add_to_group, rename the group + autoload for your own, and add more systems as more autoloads.
static func _build_system_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.autoload_mode = true
	sheet.autoload_name = "EnemySystem"
	sheet.host_class = "Node"
	sheet.class_description = "A SYSTEM (composition / ECS-lite): it runs over every entity in a group each frame, instead of putting logic on each node. Tag entities into the \"enemy\" group with add_to_group, rename the group + autoload for your own, and register this sheet as an autoload."
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Entity System (Autoload)[/b] - composition / ECS-lite. Tag entities into a group and this runs once per frame for every one of them. Add more systems as more autoload sheets. Prefer signals over polling for big sets, and the Time Slicer pack to spread heavy sweeps."
	sheet.events.append(note)
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnProcess"
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(PackedStringArray([
		"# A system runs its step over every entity in the group. Tag nodes with add_to_group(\"enemy\").",
		"for entity: Node in get_tree().get_nodes_in_group(\"enemy\"):",
		"\tif entity is Node2D:",
		"\t\t# Example: drift every enemy slowly to the right - replace with your system's logic.",
		"\t\t(entity as Node2D).position += Vector2(20.0, 0.0) * delta"
	]))
	tick.actions.append(body)
	sheet.events.append(tick)
	return sheet


static func _build_custom_resource_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "LootTable"
	sheet.variables = {
		"entries": {"type": "Array", "default": [], "exported": true, "attributes": {"tooltip": "One item name per entry - duplicates raise the odds."}},
		"fallback": {"type": "String", "default": "coin", "exported": true},
		# Two real inspector options as living documentation: a bounded slider with an open top,
		# and a file picker - the exact annotations show in the variable dialog's "Ships as:" strip.
		"rolls": {"type": "int", "default": 1, "exported": true, "attributes": {"range": {"min": "1", "max": "10", "step": "1", "or_greater": true}, "tooltip": "How many items one roll yields."}},
		"pickup_sound": {"type": "String", "default": "", "exported": true, "attributes": {"file": {"mode": "file", "filters": ["*.ogg", "*.wav"]}, "tooltip": "Played when the loot is picked up."}},
	}
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Custom Resource[/b] - a data asset with logic. The exported variables become fields designers edit per-.tres file (right-click the FileSystem dock > New Resource > LootTable once this compiles). Resources have no _process or _ready: give them [b]functions[/b] instead of events, and call those from the sheets that load the asset."
	sheet.events.append(about)
	var roll: EventFunction = EventFunction.new()
	roll.function_name = "roll"
	roll.return_type = TYPE_STRING
	roll.expose_as_ace = true
	roll.ace_display_name = "Roll Loot"
	roll.ace_category = "Loot"
	var roll_body: RawCodeRow = RawCodeRow.new()
	roll_body.code = "if entries.is_empty():\n\treturn fallback\nreturn str(entries.pick_random())"
	roll.events.append(roll_body)
	sheet.functions.append(roll)
	return sheet


## An EDITOR TOOL starter - an EditorScript with @tool, run from the script editor (File > Run).
## Modelled small: one On Editor Run event doing a visible, safe chore, so the shape ("events
## that run IN the editor, not in the game") lands immediately.
static func _build_editor_tool_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorScript"
	sheet.tool_mode = true
	sheet.custom_class_name = ""
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Editor Tool[/b] - these events run inside the EDITOR when you run the compiled script (script editor > File > Run), never in the game. Great for batch renames, scene checks, and one-click project chores."
	sheet.events.append(about)
	var run_event: EventRow = EventRow.new()
	run_event.trigger_provider_id = "Core"
	run_event.trigger_id = "OnEditorRun"
	var chore: RawCodeRow = RawCodeRow.new()
	chore.code = "if EditorInterface.get_edited_scene_root() == null:\n\tprint(\"Open a scene first.\")\nelse:\n\tprint(\"%s has %d nodes.\" % [EditorInterface.get_edited_scene_root().name, EditorInterface.get_edited_scene_root().get_child_count()])"
	run_event.actions.append(chore)
	sheet.events.append(run_event)
	return sheet


## An EDITOR PLUGIN starter. Where the Editor Tool starter above is a chore you press Run on,
## a plugin is something the editor SWITCHES ON: it arrives with the pair of events that shape says
## (add the Tools menu item when the plugin is enabled, take it away again when it is disabled) plus
## the function the menu item calls, so the very first compile is a plugin that already works.
static func _build_editor_plugin_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorPlugin"
	sheet.tool_mode = true
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Editor Plugin[/b] - the editor switches this on and off, and while it is on it adds things to the editor itself: a Tools menu item, a dock, an object type, an Inspector button. Everything On plugin enabled adds, On plugin disabled must take away again.\nSheet Type… ▸ Editor Plugin has a tick for each of those, and the Include bar has Enable plugin."
	sheet.events.append(about)
	var enabled: EventRow = EventRow.new()
	enabled.trigger_provider_id = "Core"
	enabled.trigger_id = "OnPluginEnabled"
	var add_item: ACEAction = ACEAction.new()
	add_item.provider_id = "Core"
	add_item.ace_id = "AddToolsMenuItem"
	add_item.codegen_template = "add_tool_menu_item({title}, {handler})"
	add_item.params = {"title": "\"Snap Selection\"", "handler": "_run_tool"}
	enabled.actions.append(add_item)
	sheet.events.append(enabled)
	var disabled: EventRow = EventRow.new()
	disabled.trigger_provider_id = "Core"
	disabled.trigger_id = "OnPluginDisabled"
	var remove_item: ACEAction = ACEAction.new()
	remove_item.provider_id = "Core"
	remove_item.ace_id = "RemoveToolsMenuItem"
	remove_item.codegen_template = "remove_tool_menu_item({title})"
	remove_item.params = {"title": "\"Snap Selection\""}
	disabled.actions.append(remove_item)
	sheet.events.append(disabled)
	var run_tool: EventFunction = EventFunction.new()
	run_tool.function_name = "_run_tool"
	var run_body: EventRow = EventRow.new()
	var each_selected: PickFilter = PickFilter.new()
	each_selected.collection_kind = PickFilter.CollectionKind.EXPRESSION
	each_selected.collection_value = "EditorInterface.get_selection().get_selected_nodes()"
	each_selected.iterator_name = "node"
	var only_2d: ACECondition = ACECondition.new()
	only_2d.provider_id = "Core"
	only_2d.ace_id = "ExpressionIsTrue"
	only_2d.codegen_template = "{expr}"
	only_2d.params = {"expr": "node is Node2D"}
	each_selected.filter_conditions.append(only_2d)
	run_body.pick_filters.append(each_selected)
	var snap: ACEAction = ACEAction.new()
	snap.provider_id = "Core"
	snap.ace_id = "SetPropertyUndoable"
	# The dock bakes {uid} when a row is applied and the compiler never does, so a row built here
	# carries its template with the id already in it.
	var undoable: ACEDescriptor = ACERegistry.find_descriptor("Core", "SetPropertyUndoable")
	if undoable != null:
		snap.codegen_template = undoable.codegen_template.replace("{uid}", "snap")
	snap.params = {"target": "node", "property": "position", "value": "(node as Node2D).position.snapped(Vector2(16.0, 16.0))"}
	run_body.actions.append(snap)
	run_tool.events.append(run_body)
	sheet.functions.append(run_tool)
	return sheet


## An IMPORT TOOL starter. One On File Imported event: the paths Godot just brought in arrive
## as `paths`, and the body only reports what landed - a first tool should never silently rewrite a
## designer's files, so the shape is "look at what arrived" and the editing is left to the reader.
static func _build_import_tool_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorScript"
	sheet.tool_mode = true
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Import Tool[/b] - these events run just after Godot finishes importing files, with the paths that landed in [code]paths[/code]. Great for checking a texture's import settings, renaming what was dropped in, or keeping a manifest up to date.\nIt never runs in the game: the editor calls it, and an exported build simply never does."
	sheet.events.append(about)
	var imported: EventRow = EventRow.new()
	imported.trigger_provider_id = "Core"
	imported.trigger_id = "OnFileImported"
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "for path: String in paths:\n\tif path.get_extension() == \"png\":\n\t\tprint(\"Imported image: %s\" % path)"
	imported.actions.append(body)
	sheet.events.append(imported)
	return sheet


## An EXPORT HOOK starter. The shipped On Project Export trigger with the smallest honest bake
## step: write the version stamp, and only outside a debug build, so the two facts the exporter hands
## a hook (`is_debug`, `features`) are both modelled the first time a reader sees the event.
static func _build_export_hook_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorScript"
	sheet.tool_mode = true
	var about: CommentRow = CommentRow.new()
	about.text = "[b]Export Hook[/b] - these events run as a project export begins, before the files are written. The place to stamp a build number, bake a data file, or strip debug content.\nKeep it synchronous: an export does not wait, so anything after an [code]await[/code] may miss the build."
	sheet.events.append(about)
	var exporting: EventRow = EventRow.new()
	exporting.trigger_provider_id = "Core"
	exporting.trigger_id = "OnProjectExport"
	var not_debug: ACECondition = ACECondition.new()
	not_debug.provider_id = "Core"
	not_debug.ace_id = "ExportIsDebug"
	not_debug.codegen_template = "is_debug"
	not_debug.negated = true
	exporting.conditions.append(not_debug)
	var stamp: RawCodeRow = RawCodeRow.new()
	stamp.code = "var config: ConfigFile = ConfigFile.new()\nconfig.set_value(\"build\", \"version\", ProjectSettings.get_setting(\"application/config/version\", \"0.0.0\"))\nconfig.save(\"res://build_stamp.cfg\")"
	exporting.actions.append(stamp)
	sheet.events.append(exporting)
	return sheet


# ── The other eleven shapes Godot's editor has ───────────────────────────────────────────────────
#
# Shipped four (chore / plugin / importer / export hook). Godot has fifteen ways to extend the
# editor, and a reader who wants "a panel" or "a button in the Inspector" should find it in the New
# Sheet list in those words and get EVENTS, not a class to go and look up.
#
# Every one of these is deliberately SMALL: the events that shape needs, with the body left blank.
# What each starter is really teaching is the pairing - whatever a plugin adds when it is switched
# on, it takes away again when it is switched off - and where the reader's own work goes. They are
# gated in both directions (compile the starter, open the result, and the same events come back).


## The head every tool starter shares: a @tool sheet on the class the editor calls, and the one
## comment line that says what the shape IS before a single event is read.
static func _tool_starter(host_class: String, about_text: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = host_class
	sheet.tool_mode = true
	var about: CommentRow = CommentRow.new()
	about.text = about_text
	sheet.events.append(about)
	return sheet


## One plugin-lifecycle event (On plugin enabled / On plugin disabled) with its actions already in it.
static func _plugin_event(trigger_id: String, actions: Array) -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = trigger_id
	for action: Variant in actions:
		event.actions.append(action)
	return event


## One picked action row. The template is passed in rather than looked up because a shipped template
## is a frozen promise: a starter that carried a paraphrase of it would emit a different line than
## the same row dropped from the picker, and the round-trip gate would catch it much later.
static func _tool_action(ace_id: String, template: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.codegen_template = template
	action.params = params
	return action


## A class-level declaration (the member a pair of events both reach for).
static func _member_row(code: String) -> RawCodeRow:
	var row: RawCodeRow = RawCodeRow.new()
	row.code = code
	return row


## One typed parameter of a function the EDITOR calls: the name and type are Godot's, not ours, so
## the compiled function has the exact header the editor looks for.
##
## A callback a starter leaves empty names its parameters `_object`, `_paths` and so on: Godot reports a
## parameter the body never reads, and the leading underscore is its own way of saying "on purpose".
## Read one, and the underscore can go.
static func _fn_param(param_id: String, type_name: String) -> ACEParam:
	var parameter: ACEParam = ACEParam.new()
	parameter.id = param_id
	parameter.name = param_id
	parameter.type_name = type_name
	return parameter


## One callback function of an editor add-on: Godot's own name, arguments and answer type, with the
## reader's work left as a single line inside.
static func _callback_function(function_name: String, params: Array, return_type_name: String, body: String) -> EventFunction:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = function_name
	for parameter: Variant in params:
		event_function.params.append(parameter)
	event_function.return_type_name = return_type_name
	event_function.events.append(_member_row(body))
	return event_function


## A DOCK PANEL and a BOTTOM PANEL: the person's own sheet is the script on a panel scene. The first press
## of Enable plugin saves it as panel.gd in a folder of its own and writes the rest beside it - panel.tscn
## (a label and a button already in it) and an already written plugin.gd that hangs the scene as a dock or
## a bottom tab and takes it away again (see EventSheetToolFolder).
static func _build_dock_panel_starter() -> EventSheetResource:
	return _build_panel_sheet_starter("Dock panel", "as a dock beside the Scene dock")


static func _build_bottom_panel_starter() -> EventSheetResource:
	return _build_panel_sheet_starter("Bottom panel", "as a tab beside Output and Debugger")


static func _build_panel_sheet_starter(shape_name: String, where: String) -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("VBoxContainer", "[b]%s[/b] - your sheet for a panel of your own, working on the scene panel.tscn (a label and a button; the button calls On Count Pressed below). The plugin.gd beside it hangs the panel %s and takes it down again; Enable plugin works from either.\nChange how the panel looks in Godot's scene editor, add events here, then press Reload." % [shape_name, where])
	# The button is connected to this function in the scene itself, so the sheet is one function and its note
	# stays above it when the file is saved and opened again.
	sheet.functions.append(_callback_function("_on_count_pressed", [], "void", "$CountLabel.text = \"Open a scene first.\" if EditorInterface.get_edited_scene_root() == null else \"%s has %d nodes.\" % [EditorInterface.get_edited_scene_root().name, EditorInterface.get_edited_scene_root().get_child_count()]"))
	return sheet


## A TOOLS MENU ITEM: one entry under Project > Tools, and the function it calls. The smallest shape
## that is still a real plugin - which is why it is the one a first tool usually wants.
static func _build_tools_menu_item_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorPlugin", "[b]Tools menu item[/b] - one entry under Project > Tools that runs a function of yours. Put the work in On My Tool below; On plugin disabled takes the entry back out.")
	sheet.events.append(_plugin_event("OnPluginEnabled", [
		_tool_action("AddToolsMenuItem", "add_tool_menu_item({title}, {handler})", {"title": "\"My Tool\"", "handler": "_run_tool"}),
	]))
	sheet.events.append(_plugin_event("OnPluginDisabled", [
		_tool_action("RemoveToolsMenuItem", "remove_tool_menu_item({title})", {"title": "\"My Tool\""}),
	]))
	sheet.functions.append(_callback_function("_run_tool", [], "void", "# What the menu item does. The editor's selection is Editor.SelectedObjects."))
	return sheet


## A PROPERTIES BAR ADD-ON: the four questions the Inspector asks a drawer of its own. Written as
## the callbacks Godot calls, so the sheet compiles to a class a plugin can hand over with
## Add Inspector plugin on plugin enabled.
static func _build_properties_bar_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorInspectorPlugin", "[b]Inspector add-on[/b] - your own buttons and property editors in the Inspector. The editor asks whether you handle an object, then hands you each of its properties in turn.\nThe plugin.gd beside this sheet is already written and switches it on and off; Enable plugin works from either.")
	sheet.functions.append(_callback_function("_can_handle", [_fn_param("object", "Object")], "bool", "return object is Node"))
	sheet.functions.append(_callback_function("_parse_begin", [_fn_param("_object", "Object")], "void", "# Add your own controls above the object's properties with add_custom_control()."))
	return sheet


## A CONTEXT MENU ITEM: the right-click menu in the Scene dock or the FileSystem dock.
static func _build_context_menu_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorContextMenuPlugin", "[b]Context menu item[/b] - your own entry in the right-click menu of the Scene dock or the FileSystem dock. The editor calls this with whatever was right-clicked.\nThe plugin.gd beside this sheet is already written and switches it on and off; Enable plugin works from either.")
	sheet.functions.append(_callback_function("_popup_menu", [_fn_param("_paths", "PackedStringArray")], "void", "# add_context_menu_item(\"My Item\", _on_chosen) - one call per entry you want."))
	return sheet


## A LAYOUT VIEW HANDLE: drawing on top of the 2D view, and getting the input that lands there
## first. Both triggers ship with the editor-tool vocabulary, so this shape is entirely events already.
static func _build_view_handle_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorPlugin", "[b]Viewport overlay[/b] - draw guides, handles or labels over the editor's 2D view, and answer the input that lands there before the view does.\nAnswer true from the input event to keep the view from also acting on it.")
	var draw_event: EventRow = EventRow.new()
	draw_event.trigger_provider_id = "Core"
	draw_event.trigger_id = "OnDrawOver2DViewport"
	draw_event.actions.append(_member_row("# Draw on `overlay` - it is a Control, so the Drawing actions all work here."))
	sheet.events.append(draw_event)
	var input_event: EventRow = EventRow.new()
	input_event.trigger_provider_id = "Core"
	input_event.trigger_id = "On2DViewportInput"
	input_event.actions.append(_member_row("return false"))
	sheet.events.append(input_event)
	return sheet


## A THUMBNAIL MAKER: the two questions the editor asks before it draws a preview of a file.
static func _build_thumbnail_maker_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorResourcePreviewGenerator", "[b]Thumbnail maker[/b] - the little picture the editor draws for a file of your own type, in the FileSystem dock and the file dialogs.\nThe plugin.gd beside this sheet is already written and switches it on and off; Enable plugin works from either.")
	sheet.functions.append(_callback_function("_handles", [_fn_param("type", "String")], "bool", "return type == \"Resource\""))
	sheet.functions.append(_callback_function("_generate", [_fn_param("_resource", "Resource"), _fn_param("_size", "Vector2i"), _fn_param("_metadata", "Dictionary")], "Texture2D", "# Draw the preview and hand back a Texture2D, or null for no thumbnail.\nreturn null"))
	return sheet


## A DEBUGGER PANEL: a tab in the Debugger while the game runs, and the messages the running game
## sends it. The prefix is the contract between the two halves, so it is named once, in a constant.
static func _build_debugger_panel_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorDebuggerPlugin", "[b]Debugger panel[/b] - a tab of your own in the Debugger while the game is running, fed by messages the game sends.\nThe running game sends them with EngineDebugger.send_message; everything under one prefix arrives here. The plugin.gd beside this sheet is already written and switches it on and off.")
	sheet.events.append(_member_row("const MESSAGE_PREFIX: String = \"my_tool\""))
	sheet.functions.append(_callback_function("_has_capture", [_fn_param("capture", "String")], "bool", "return capture == MESSAGE_PREFIX"))
	sheet.functions.append(_callback_function("_capture", [_fn_param("_message", "String"), _fn_param("_data", "Array"), _fn_param("_session_id", "int")], "bool", "# One message from the running game. Answer true when you handled it.\nreturn true"))
	return sheet


## A COMMAND TOOL: the script the Godot binary runs headless from the command line. `_init` is where
## it starts, the user's arguments arrive after the `--`, and the exit code is how whatever called it
## tells success from failure.
static func _build_command_tool_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("SceneTree", "[b]Command tool[/b] - a script the Godot binary runs headless from the command line, with arguments and an exit code:\ngodot --headless --path . --script res://tools/my_tool.gd -- arg1\nEverything after the -- arrives as the arguments. Finish with code 1 when something went wrong, so a script calling this can tell.")
	# The skeleton is an EVENT, not a function: `_init` on a SceneTree script is the whole run,
	# which is what the Command tool's On run trigger says, and what a hand-written tools/*.gd already
	# reads back as. Authored as picked rows, so the file this starter compiles to is byte-for-byte
	# the file the reading recognises - the two-way gate every batch ships with.
	sheet.events.append(_plugin_event("OnCommandToolRun", [
		_member_row("var args: PackedStringArray = OS.get_cmdline_user_args()\nprint(\"Running with: %s\" % \" \".join(args))\n# What this tool does."),
		_tool_action("CommandToolFinish", "quit()", {}),
	]))
	return sheet


## A TEST SHEET: claims about the project that a runner checks and reports pass / fail on.
static func _build_test_sheet_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.test_mode = true
	sheet.host_class = "Node"
	sheet.class_description = "[b]Test sheet[/b] - claims about your game that a runner checks and reports pass / fail on. Each check is a row; a failing one names itself in the verdict.\nTools > Run Tests… runs every test sheet in the project."
	# The start signal is declared here, as the row the file will hold it as: a runner raises it with the
	# test's name, and the sheet and the file it saves as read the same from the first moment.
	var start_signal: SignalRow = SignalRow.new()
	start_signal.signal_name = "test_started"
	start_signal.params = PackedStringArray(["test_name: String"])
	start_signal.leading_lines = PackedStringArray(["## Emitted by a test runner as this test begins - On Test Start events handle it."])
	sheet.events.append(start_signal)
	var start: EventRow = EventRow.new()
	start.trigger_provider_id = "Core"
	start.trigger_id = "OnTestStart"
	var claim_note: CommentRow = CommentRow.new()
	claim_note.text = "One claim per row: Assert That, Assert Equal, Expect Signal."
	start.actions.append(claim_note)
	var nothing_yet: ACEAction = ACEAction.new()
	nothing_yet.provider_id = "Core"
	nothing_yet.ace_id = "DoNothing"
	nothing_yet.codegen_template = "pass"
	start.actions.append(nothing_yet)
	sheet.events.append(start)
	return sheet


## An OBJECT TYPE: a node of your own in the editor's Create Node dialog, with its own icon.
static func _build_object_type_starter() -> EventSheetResource:
	var sheet: EventSheetResource = _tool_starter("EditorPlugin", "[b]Object type[/b] - teaches the editor a node of your own, so it appears in Create Node beside the built-in ones with its own icon.\nPoint script at the sheet that node runs, and remove the type again on plugin disabled.")
	sheet.events.append(_plugin_event("OnPluginEnabled", [
		_tool_action("AddEditorObjectType", "add_custom_type({type_name}, {base}, {script}, {icon})", {"type_name": "\"Waypoint\"", "base": "\"Node2D\"", "script": "null", "icon": "null"}),
	]))
	sheet.events.append(_plugin_event("OnPluginDisabled", [
		_tool_action("RemoveEditorObjectType", "remove_custom_type({type_name})", {"type_name": "\"Waypoint\""}),
	]))
	return sheet


## A PLATFORMER starter: ui_left/ui_right run, ui_accept jumps. The classic first sheet.
static func _build_platformer_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	sheet.variables = {
		"speed": {"type": "float", "default": 220.0, "exported": true,
			"attributes": {"tooltip": "Running speed in pixels per second."}},
		"jump_velocity": {"type": "float", "default": -420.0, "exported": true,
			"attributes": {"tooltip": "Upward speed of a jump. Negative is up."}},
		"coyote_time": {"type": "float", "default": 0.1, "exported": true,
			"attributes": {"tooltip": "Seconds after walking off a ledge during which a jump still works."}},
		"coyote_left": {"type": "float", "default": 0.0, "exported": false,
			"description": "Seconds of coyote time still left."}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Platformer Starter[/b] - move with ui_left and ui_right (the arrow keys), jump with ui_accept (Space or Enter). A jump still works for [code]coyote_time[/code] seconds after walking off a ledge.\nMake a scene with a CharacterBody2D as its root, give it a CollisionShape2D and a Sprite2D, and put a floor under it (a StaticBody2D with a CollisionShape2D). Save this sheet, attach it to the CharacterBody2D and press Play."
	sheet.events.append(note)
	var grounded: EventRow = _physics_event()
	var on_floor: ACECondition = ACECondition.new()
	on_floor.provider_id = "Core"
	on_floor.ace_id = "IsOnFloor"
	on_floor.codegen_template = "is_on_floor()"
	grounded.conditions.append(on_floor)
	grounded.actions.append(_starter_action("SetVar", {"var_name": "coyote_left", "value": "coyote_time"}))
	sheet.events.append(grounded)
	var falling: EventRow = _physics_event()
	falling.else_mode = EventRow.ElseMode.ELSE
	falling.actions.append(_starter_action("AddVelocity", {"delta_v": "get_gravity() * delta"}))
	falling.actions.append(_starter_action("SubtractVar", {"var_name": "coyote_left", "amount": "delta"}))
	sheet.events.append(falling)
	var jump: EventRow = _physics_event()
	var may_jump: ACECondition = ACECondition.new()
	may_jump.provider_id = "Core"
	may_jump.ace_id = "ExpressionIsTrue"
	may_jump.params = {"expr": "(is_on_floor() or coyote_left > 0.0)"}
	jump.conditions.append(may_jump)
	var pressed: ACECondition = ACECondition.new()
	pressed.provider_id = "Core"
	pressed.ace_id = "IsActionJustPressed"
	pressed.codegen_template = "Input.is_action_just_pressed(&{action})"
	pressed.params = {"action": "\"ui_accept\""}
	jump.conditions.append(pressed)
	jump.actions.append(_starter_action("SetVelocityY", {"y": "jump_velocity"}))
	jump.actions.append(_starter_action("SetVar", {"var_name": "coyote_left", "value": "0.0"}))
	sheet.events.append(jump)
	var move: EventRow = _physics_event()
	move.actions.append(_starter_action("SetVelocityX", {"x": "Input.get_axis(&\"ui_left\", &\"ui_right\") * speed"}))
	move.actions.append(_starter_action("MoveAndSlide", {}))
	sheet.events.append(move)
	return sheet


## A TOP-DOWN starter: 8-way movement on the arrow keys.
static func _build_topdown_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	sheet.variables = {
		"speed": {"type": "float", "default": 200.0, "exported": true,
			"attributes": {"tooltip": "Walking speed in pixels per second."}}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Top-down Starter[/b] - 8-way movement with the arrow keys.\nMake a scene with a CharacterBody2D as its root and give it a CollisionShape2D and a Sprite2D. Save this sheet, attach it to the CharacterBody2D and press Play."
	sheet.events.append(note)
	var move: EventRow = _physics_event()
	move.actions.append(_starter_action("SetVelocity2D", {"vel": "Input.get_vector(&\"ui_left\", &\"ui_right\", &\"ui_up\", &\"ui_down\") * speed"}))
	move.actions.append(_starter_action("MoveAndSlide", {}))
	sheet.events.append(move)
	return sheet


static func _physics_event() -> EventRow:
	var event_row: EventRow = EventRow.new()
	event_row.trigger_provider_id = "Core"
	event_row.trigger_id = "OnPhysicsProcess"
	return event_row


static func _starter_action(ace_id: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.params = params
	return action


## A BOOMER ARSENAL starter: fire, switch, ammo and secrets wired in one go, on the movement the
## FPS Controller behaviour already does. Deliberately no aiming-down-sights: it is a boomer shooter.
static func _build_boomer_arsenal_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody3D"
	sheet.variables = {
		"weapons": {"type": "Array", "default": ["shotgun", "rifle", "launcher"], "exported": true,
			"attributes": {"tooltip": "The arsenal, in the order the wheel runs. Ammo is looked up by these names."}},
		"weapon_index": {"type": "int", "default": 0, "exported": false,
			"attributes": {"tooltip": "Which weapon is out, counting from 0."}},
		"ammo": {"type": "Array", "default": [
			{"weapon": "shotgun", "rounds": 30},
			{"weapon": "rifle", "rounds": 90},
			{"weapon": "launcher", "rounds": 8}
		], "exported": true,
			"attributes": {"tooltip": "The ammo table: one record per weapon, with a weapon column and a rounds column. Add a weapon by adding a record - the Row Where row finds it by name."}},
		"current_ammo": {"type": "Dictionary", "default": {}, "exported": false,
			"attributes": {"tooltip": "The ammo record for the weapon that is out, found by the Row Where row just before it is spent."}},
		"secrets_found": {"type": "Array", "default": [], "exported": false,
			"attributes": {"tooltip": "Every secret counted so far. Each one goes in once."}}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Boomer arsenal[/b] - fire, switch weapons, spend ammo and count secrets.\nAdd the FPS Controller behaviour for the movement, then Compile and attach the script."
	sheet.events.append(note)
	var fire: EventRow = EventRow.new()
	fire.trigger_provider_id = "Core"
	fire.trigger_id = "OnPhysicsProcess"
	var pressed: ACECondition = ACECondition.new()
	pressed.provider_id = "Core"
	pressed.ace_id = "IsActionJustPressed"
	pressed.codegen_template = "Input.is_action_just_pressed(&{action})"
	pressed.params = {"action": "\"ui_accept\""}
	fire.conditions.append(pressed)
	# Ammo is a TABLE - an Array of records with a weapon column and a rounds column - so the
	# shipped Row Where word finds the record for the weapon that is out. Row Where hands back the
	# record itself (not a copy), so spending a round writes straight back into the table.
	var find_ammo: ACEAction = ACEAction.new()
	find_ammo.provider_id = "Core"
	find_ammo.ace_id = "SetVar"
	find_ammo.codegen_template = _shipped_template("SetVar", "arsenal_ammo_lookup")
	find_ammo.params = {"var_name": "current_ammo", "value": _shipped_template("TableRowWhere", "arsenal_ammo_row").format({
		"table": "ammo",
		"column": "\"weapon\"",
		"value": _shipped_template("CurrentWeapon", "arsenal_current_weapon").format({"weapons": "weapons", "index": "weapon_index"})
	})}
	fire.actions.append(find_ammo)
	var has_ammo: RawCodeRow = RawCodeRow.new()
	has_ammo.code = "if int(current_ammo.get(\"rounds\", 0)) > 0:\n\tcurrent_ammo[\"rounds\"] = int(current_ammo[\"rounds\"]) - 1"
	fire.actions.append(has_ammo)
	var shot: ACEAction = ACEAction.new()
	shot.provider_id = "Core"
	shot.ace_id = "FireHitscan"
	shot.codegen_template = _shipped_template("FireHitscan", "arsenal_shot")
	shot.params = {"spread": "1.5", "damage": "25", "reach": "200.0", "mask": "1"}
	fire.actions.append(shot)
	sheet.events.append(fire)
	var switching: EventRow = EventRow.new()
	switching.trigger_provider_id = "Core"
	switching.trigger_id = "OnPhysicsProcess"
	var wheeled: ACECondition = ACECondition.new()
	wheeled.provider_id = "Core"
	wheeled.ace_id = "IsActionJustPressed"
	wheeled.codegen_template = "Input.is_action_just_pressed(&{action})"
	wheeled.params = {"action": "\"ui_right\""}
	switching.conditions.append(wheeled)
	var next_weapon: ACEAction = ACEAction.new()
	next_weapon.provider_id = "Core"
	next_weapon.ace_id = "SwitchToNextWeapon"
	next_weapon.codegen_template = _shipped_template("SwitchToNextWeapon")
	next_weapon.params = {"index": "weapon_index", "weapons": "weapons"}
	switching.actions.append(next_weapon)
	sheet.events.append(switching)
	var secret: EventRow = EventRow.new()
	secret.trigger_provider_id = "Core"
	secret.trigger_id = "OnPhysicsProcess"
	var count_it: ACEAction = ACEAction.new()
	count_it.provider_id = "Core"
	count_it.ace_id = "MarkSecretFound"
	count_it.codegen_template = _shipped_template("MarkSecretFound")
	count_it.params = {"name": "\"secret\"", "found": "secrets_found"}
	secret.actions.append(count_it)
	sheet.events.append(secret)
	return sheet


## The HUD Kit behaviour pack, whose rows this file's stats screen drives. Named once so the
## template lookups below cannot point at a moved or renamed pack without failing loudly.
const HUD_KIT_PACK := "res://eventsheet_addons/hud_kit/hud_kit_behavior.gd"

## The Upgrades autoload pack, whose skill-tree words the skill tree screen is written in.
const UPGRADES_PACK := "res://eventsheet_addons/upgrades/upgrades_addon.gd"

## The node names the stats screen drives, as {label node, what it shows}. The starter's own
## comment row and its Set Text rows both read this table, so the panel a reader is told to build
## and the rows that fill it can never name two different things.
const STATS_SCREEN_PANEL := "StatsScreen"
const STATS_SCREEN_LABELS: Array[Dictionary] = [
	{"node": "KillsValue", "shows": "how many enemies fell"},
	{"node": "SecretsValue", "shows": "secrets found out of the level's total"},
	{"node": "TimeValue", "shows": "your time against par"},
]


## An END-OF-LEVEL STATS SCREEN starter: kills, secrets and time counted while the level runs,
## then shown on a named panel the moment the level is over. Every number reaches the screen through
## the shipped HUD Kit rows - Switch Screen, Set Text, Set Bar and the one On Button Pressed trigger -
## so the whole panel is named nodes under a UI root with not one signal connected by hand. Attach the
## compiled script to that UI root and drop the HUD Kit behaviour under it.
static func _build_level_stats_screen_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Control"
	sheet.custom_class_name = "LevelStatsScreen"
	sheet.class_description = "Counts kills, secrets and time while a level runs, then fills a named end-of-level panel with them through the HUD Kit behaviour the moment the level is over."
	sheet.variables = {
		"kills": {"type": "int", "default": 0, "exported": false,
			"attributes": {"tooltip": "How many enemies fell this level. Add 1 to it from the row that kills one."}},
		"secrets_found": {"type": "Array", "default": [], "exported": false,
			"attributes": {"tooltip": "Every secret counted so far. The Mark Secret Found row on your secret areas fills it, and each one goes in once."}},
		"secrets_total": {"type": "int", "default": 3, "exported": true,
			"attributes": {"tooltip": "How many secrets this level hides - the right-hand number of the secrets line."}},
		"level_seconds": {"type": "float", "default": 0.0, "exported": false,
			"attributes": {"tooltip": "How long the level has been running, counted up while it is not over."}},
		"par_seconds": {"type": "float", "default": 180.0, "exported": true,
			"attributes": {"tooltip": "The time to beat, in seconds. It is shown beside your own time."}},
		"level_over": {"type": "bool", "default": false, "exported": false,
			"attributes": {"tooltip": "Turn this on when the player reaches the exit - the stats screen shows itself on the next tick."}},
		"stats_shown": {"type": "bool", "default": false, "exported": false,
			"attributes": {"tooltip": "True once the screen has been filled in, so the numbers are written once rather than every frame."}}
	}
	var shown_lines: PackedStringArray = PackedStringArray()
	for label: Dictionary in STATS_SCREEN_LABELS:
		shown_lines.append("[code]%s[/code] (%s)" % [str(label["node"]), str(label["shows"])])
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Level stats screen[/b] - the end-of-level tally: kills, secrets and time.\nBuild a panel named [code]%s[/code] under your UI root holding %s and a bar named [code]SecretsBar[/code], plus a [code]ContinueButton[/code]. Drop the HUD Kit behaviour under the same root, attach this script to it, and turn [code]level_over[/code] on when the exit is reached." % [STATS_SCREEN_PANEL, ", ".join(shown_lines)]
	sheet.events.append(note)

	# The clock: it runs while the level is not over, so the time on the screen is the time played.
	var clock: EventRow = EventRow.new()
	clock.trigger_provider_id = "Core"
	clock.trigger_id = "OnPhysicsProcess"
	clock.conditions.append(_compare("level_over", "==", "false"))
	var tick_clock: ACEAction = ACEAction.new()
	tick_clock.provider_id = "Core"
	tick_clock.ace_id = "AddVar"
	tick_clock.codegen_template = _shipped_template("AddVar")
	tick_clock.params = {"var_name": "level_seconds", "amount": "delta"}
	clock.actions.append(tick_clock)
	sheet.events.append(clock)

	# The reveal: once, on the first tick after the level ends.
	var reveal: EventRow = EventRow.new()
	reveal.trigger_provider_id = "Core"
	reveal.trigger_id = "OnPhysicsProcess"
	reveal.conditions.append(_compare("level_over", "==", "true"))
	reveal.conditions.append(_compare("stats_shown", "==", "false"))
	var mark_shown: ACEAction = ACEAction.new()
	mark_shown.provider_id = "Core"
	mark_shown.ace_id = "SetVar"
	mark_shown.codegen_template = _shipped_template("SetVar")
	mark_shown.params = {"var_name": "stats_shown", "value": "true"}
	reveal.actions.append(mark_shown)
	reveal.actions.append(_hud_action("switch_screen", {"panel_name": "\"%s\"" % STATS_SCREEN_PANEL}))
	var secrets_count: String = _shipped_template("SecretsFoundCount").format({"found": "secrets_found"})
	var time_played: String = _shipped_template("FormatTimeText").format({"seconds": "level_seconds"})
	var time_par: String = _shipped_template("FormatTimeText").format({"seconds": "par_seconds"})
	reveal.actions.append(_hud_action("set_text", {"control_name": "\"KillsValue\"", "text": "str(kills)"}))
	reveal.actions.append(_hud_action("set_text", {"control_name": "\"SecretsValue\"",
		"text": "\"%d of %d\" % [" + secrets_count + ", secrets_total]"}))
	reveal.actions.append(_hud_action("set_text", {"control_name": "\"TimeValue\"",
		"text": time_played + " + \" of \" + " + time_par}))
	reveal.actions.append(_hud_action("set_bar", {"bar_name": "\"SecretsBar\"",
		"value": "float(" + secrets_count + ")", "max_value": "float(secrets_total)"}))
	sheet.events.append(reveal)

	# The way out. HUD Kit wires every descendant Button into its one trigger, so the button is
	# named rather than connected, and the row that answers it resets the tally for the next level.
	var carry_on: EventRow = EventRow.new()
	carry_on.trigger_provider_id = "HudKitBehavior"
	carry_on.trigger_id = "signal:on_button_pressed"
	carry_on.trigger_source_path = "HudKitBehavior"
	carry_on.connect_short = true
	var which_button: ACECondition = ACECondition.new()
	which_button.provider_id = "HudKitBehavior"
	which_button.ace_id = "button_is"
	which_button.codegen_template = _pack_template(HUD_KIT_PACK, "button_is")
	which_button.params = {"button_name": "\"ContinueButton\""}
	carry_on.conditions.append(which_button)
	for reset: Array in [["level_over", "false"], ["stats_shown", "false"], ["kills", "0"],
		["level_seconds", "0.0"], ["secrets_found", "[]"]]:
		var clear_it: ACEAction = ACEAction.new()
		clear_it.provider_id = "Core"
		clear_it.ace_id = "SetVar"
		clear_it.codegen_template = _shipped_template("SetVar")
		clear_it.params = {"var_name": str(reset[0]), "value": str(reset[1])}
		carry_on.actions.append(clear_it)
	carry_on.actions.append(_hud_action("switch_screen", {"panel_name": "\"HudScreen\""}))
	sheet.events.append(carry_on)
	return sheet


## A KEYCARD DOOR starter: the whole of a coloured door, attached to the door itself. It keeps
## the three things the Try Door row calls for - the key it wants, the opening, and what it does when
## it is tried without one - so a level sheet never has to know how a door works, only that it is one.
## The HUD half is a row of icons named after the keys, lit through the shipped Keys Held count.
static func _build_keycard_door_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "StaticBody3D"
	sheet.custom_class_name = "KeycardDoor"
	sheet.class_description = "A door that wants a keycard. Try Door on your player's sheet opens it when the key fits and tells it here when it does not, so the refusal - the thud, the flash, the line on the HUD - is the door's own event rather than the level's."
	sheet.variables = {
		"needs_key": {"type": "String", "default": "red_key", "exported": true,
			"attributes": {"tooltip": "The key this door wants, by name. The Try Door row reads it off the door, so a blue door is this one field."}},
		"door_open": {"type": "bool", "default": false, "exported": false,
			"attributes": {"tooltip": "True once the door has opened. It is what makes the slide happen once however many times the door is walked into."}},
		"slide_height": {"type": "float", "default": 3.2, "exported": true,
			"attributes": {"tooltip": "How far the door rises out of the way, in metres. Make it taller than the door and the doorway is clear."}},
		"slide_seconds": {"type": "float", "default": 0.6, "exported": true,
			"attributes": {"tooltip": "How long the door takes to open."}},
		"locked_hint": {"type": "String", "default": "", "exported": false,
			"attributes": {"tooltip": "The line to show the player when the door refuses. Bind a HUD label to it, or read it from your own row."}}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Keycard door[/b] - attach this to the door body itself.\nName the key it wants in [code]needs_key[/code], an exported variable you set in the Inspector - a node whose script exports it is offered the door event when you drop it on the canvas. On the sheet that runs your player, drop [b]Try Door[/b] on the door's walked-into event with your [code]keys[/code] list: the key fits and the door opens, or it does not and the event below runs. Pick keys up with [b]Pick Up Key[/b], and show how many are carried with [b]Keys Held[/b]."
	sheet.events.append(note)

	# Opening. A published function rather than an event, because `open_door` is the NAME Try Door
	# calls - the door contract's own half - and a function is the only thing a name can reach.
	var open_door: EventFunction = EventFunction.new()
	open_door.function_name = "open_door"
	open_door.description = "Opens the door and leaves it open. Try Door calls this when the key fits; call it yourself for a door a switch opens."
	# A function is a BODY, not an event lane, so its contents are lines rather than rows - which is
	# why the shipped row's template is filled in here and handed over as one. Same substitution the
	# compiler runs, so this and a dropped Open Door row are the same bytes.
	var open_body: RawCodeRow = RawCodeRow.new()
	open_body.code = EventSheetActionCodegen._apply_template(_shipped_template("OpenDoor", "keycard_door"),
		{"door": "self", "opened": "door_open",
			"slide": "Vector3(0.0, slide_height, 0.0)", "seconds": "slide_seconds"})
	open_door.events.append(open_body)
	sheet.functions.append(open_door)

	# The refusal. Its own trigger, so the thud and the line the player reads are rows rather than
	# something buried in whatever tried the door.
	var refused: EventRow = EventRow.new()
	refused.trigger_provider_id = "Core"
	refused.trigger_id = "OnLockedDoorTried"
	var say_so: ACEAction = ACEAction.new()
	say_so.provider_id = "Core"
	say_so.ace_id = "SetVar"
	say_so.codegen_template = _shipped_template("SetVar")
	say_so.params = {"var_name": "locked_hint", "value": "\"Locked. You need the %s keycard.\" % str(key)"}
	refused.actions.append(say_so)
	sheet.events.append(refused)
	return sheet


## THE SKILL TREE SCREEN: a Control that lays a Skill Tree data asset out as nodes with lines
## between prerequisites, in the three states the tree words themselves answer.
##
## Everything on the screen is read from the SAME conditions the reading uses - locked is "a
## prerequisite is still missing", affordable is Can Unlock, unlocked is Is Unlocked - so the
## picture and the rules can never disagree. A click is one Unlock row, a hover shows the asset's
## own Grants cell, and the points-left label is one HUD Kit Set Text. Changing the asset re-lays
## the screen on the next frame, which is what makes filling the .tres in worth doing.
static func _build_skill_tree_screen_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Control"
	sheet.custom_class_name = "SkillTreeScreen"
	sheet.class_description = "Lays a Skill Tree data asset out as clickable nodes with prerequisite lines, colours each node locked, affordable or unlocked from the Upgrades tree words, and spends a point when one is clicked."
	sheet.variables = {
		"tree": {"type": "Resource", "default": null, "exported": true,
			"attributes": {"required": true,
				"tooltip": "The Skill Tree data asset (.tres) this screen draws. Drop a SkillTreeResource here; changing it re-lays the screen on the next frame."}},
		"nodes_parent": {"type": "String", "default": "TreeNodes", "exported": true,
			"attributes": {"tooltip": "The name of the Control the skill buttons are spawned under. Leave it missing and they are parented to this screen itself."}},
		"points_label": {"type": "String", "default": "PointsValue", "exported": true,
			"attributes": {"tooltip": "The name of the Label that shows how many skill points are left."}},
		"grants_label": {"type": "String", "default": "GrantsValue", "exported": true,
			"attributes": {"tooltip": "The name of the Label that shows what the hovered skill grants."}},
		"node_size": {"type": "Vector2", "default": Vector2(140.0, 44.0), "exported": true,
			"attributes": {"tooltip": "How big one skill button is."}},
		"spacing": {"type": "Vector2", "default": Vector2(190.0, 76.0), "exported": true,
			"attributes": {"tooltip": "The distance between neighbouring skills - x across a tier, y down one."}},
		"locked_tint": {"type": "Color", "default": Color(0.45, 0.45, 0.5), "exported": true,
			"attributes": {"tooltip": "A skill whose prerequisites are not met yet."}},
		"affordable_tint": {"type": "Color", "default": Color(1.0, 0.86, 0.4), "exported": true,
			"attributes": {"tooltip": "A skill that can be unlocked right now."}},
		"unlocked_tint": {"type": "Color", "default": Color(0.55, 0.9, 0.6), "exported": true,
			"attributes": {"tooltip": "A skill already taken."}},
		"line_color": {"type": "Color", "default": Color(0.5, 0.62, 0.78), "exported": true,
			"attributes": {"tooltip": "The colour of the lines drawn from a skill to the ones it requires."}},
		"built_for": {"type": "Resource", "default": null, "exported": false,
			"attributes": {"tooltip": "The asset the screen was last laid out for, so a swapped asset re-lays itself."}},
		"buttons": {"type": "Dictionary", "default": {}, "exported": false,
			"attributes": {"tooltip": "Skill id to the button that stands for it."}}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Skill tree screen[/b] - the picture of a Skill Tree data asset.\nBuild a panel holding a Control named [code]TreeNodes[/code] (the buttons are spawned under it), a [code]PointsValue[/code] label and a [code]GrantsValue[/code] label. Drop the HUD Kit behaviour under the same root as a child named [code]HudKitBehavior[/code], attach this script to the screen, and drop your [code].tres[/code] on [code]tree[/code]. Every state on screen is read from the tree's own words, so nothing here can disagree with what an unlock actually does."
	sheet.events.append(note)

	# On Ready: point the Upgrades autoload at the asset, then draw it.
	var ready_row: EventRow = EventRow.new()
	ready_row.trigger_provider_id = "Core"
	ready_row.trigger_id = "OnReady"
	ready_row.actions.append(_upgrades_action("load_skill_tree", {"tree": "tree"}))
	var lay_out_call: RawCodeRow = RawCodeRow.new()
	lay_out_call.code = "lay_out()"
	ready_row.actions.append(lay_out_call)
	sheet.events.append(ready_row)

	# Every frame: re-lay when the asset was swapped, keep the states honest, and print what is left.
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnProcess"
	var relay: RawCodeRow = RawCodeRow.new()
	relay.code = "\n".join(PackedStringArray([
		"if built_for != tree:",
		"\tUpgrades.load_skill_tree(tree)",
		"\tlay_out()"
	]))
	tick.actions.append(relay)
	var refresh: RawCodeRow = RawCodeRow.new()
	refresh.code = "refresh_states()"
	tick.actions.append(refresh)
	tick.actions.append(_hud_action("set_text", {"control_name": "points_label",
		"text": "str(%s)" % _pack_call(UPGRADES_PACK, "skill_points_left", {})}))
	sheet.events.append(tick)

	# A click IS the unlock. HUD Kit wires every spawned button into its one trigger, and the button
	# carries the skill's id as its name, so the row that answers needs no per-skill wiring at all.
	var clicked: EventRow = EventRow.new()
	clicked.trigger_provider_id = "HudKitBehavior"
	clicked.trigger_id = "signal:on_button_pressed"
	clicked.trigger_source_path = "HudKitBehavior"
	clicked.connect_short = true
	clicked.actions.append(_upgrades_action("unlock_skill",
		{"id": _pack_call(HUD_KIT_PACK, "last_button_name_value", {})}))
	var redraw_after_click: RawCodeRow = RawCodeRow.new()
	redraw_after_click.code = "refresh_states()"
	clicked.actions.append(redraw_after_click)
	sheet.events.append(clicked)

	sheet.functions.append(_starter_function("lay_out",
		"Spawns one button per skill in the asset, at the place the asset asks for or, when it leaves the place blank, at its own depth in the tree.", "\n".join(PackedStringArray([
			"built_for = tree",
			"var parent: Node = find_child(nodes_parent, true, false)",
			"if parent == null:",
			"\tparent = self",
			"for child: Node in parent.get_children():",
			"\tif child is Button:",
			"\t\tchild.queue_free()",
			"buttons.clear()",
			"if tree == null:",
			"\tqueue_redraw()",
			"\treturn",
			"var filled: Dictionary = {}",
			"for index: int in range(Upgrades.skill_count()):",
			"\tvar id: String = Upgrades.skill_id_at(index)",
			"\tif id.is_empty():",
			"\t\tcontinue",
			"\tvar column: int = Upgrades.skill_column_of(id)",
			"\tif column < 0:",
			"\t\tcolumn = Upgrades.skill_depth_of(id)",
			"\tvar line: int = Upgrades.skill_row_of(id)",
			"\tif line < 0:",
			"\t\tline = int(filled.get(column, 0))",
			"\tfilled[column] = line + 1",
			"\tvar button: Button = Button.new()",
			"\tbutton.name = id",
			"\tvar label: String = Upgrades.skill_name_of(id)",
			"\tbutton.text = label if not label.is_empty() else id",
			"\tbutton.custom_minimum_size = node_size",
			"\tbutton.size = node_size",
			"\tbutton.position = Vector2(float(column) * spacing.x, float(line) * spacing.y)",
			"\tbutton.mouse_entered.connect(show_grants.bind(id))",
			"\tparent.add_child(button)",
			"\tbuttons[id] = button",
			"# The buttons were spawned, so the HUD Kit is asked to wire the new ones in.",
			"$HudKitBehavior.connect_buttons()",
			"refresh_states()",
			"queue_redraw()"
		]))))
	sheet.functions.append(_starter_function("refresh_states",
		"Colours every node from the tree's own three questions - taken, takeable, or still waiting on a prerequisite - and greys out the ones a click could not do anything with.", "\n".join(PackedStringArray([
			"for id: String in buttons:",
			"\tvar button: Variant = buttons[id]",
			"\tif not (button is Button) or not is_instance_valid(button):",
			"\t\tcontinue",
			"\tvar takeable: bool = Upgrades.can_unlock_skill(id)",
			"\tif Upgrades.is_skill_unlocked(id):",
			"\t\t(button as Button).modulate = unlocked_tint",
			"\telif takeable:",
			"\t\t(button as Button).modulate = affordable_tint",
			"\telse:",
			"\t\t(button as Button).modulate = locked_tint",
			"\t(button as Button).disabled = not takeable"
		]))))
	sheet.functions.append(_starter_function("show_grants",
		"Puts what a hovered skill grants into the grants label, in the asset's own words.", "\n".join(PackedStringArray([
			"var grants: String = Upgrades.skill_grants_text(id)",
			"$HudKitBehavior.set_text(grants_label, grants if not grants.is_empty() else Upgrades.skill_name_of(id))"
		])), [["id", "String"]]))
	sheet.functions.append(_starter_function("_draw",
		"Draws a line from every skill to each one it requires, so the shape of the tree is visible rather than implied.", "\n".join(PackedStringArray([
			"for id: String in buttons:",
			"\tvar button: Variant = buttons[id]",
			"\tif not (button is Button) or not is_instance_valid(button):",
			"\t\tcontinue",
			"\tfor part: String in Upgrades.skill_requires_text(id).split(\",\", false):",
			"\t\tvar earlier: Variant = buttons.get(part.strip_edges())",
			"\t\tif not (earlier is Button) or not is_instance_valid(earlier):",
			"\t\t\tcontinue",
			"\t\tvar earlier_box: Rect2 = (earlier as Button).get_global_rect()",
			"\t\tvar box: Rect2 = (button as Button).get_global_rect()",
			"\t\t# Edge to edge rather than centre to centre, so a line never crosses a node's own name.",
			"\t\tvar from: Vector2 = Vector2(earlier_box.end.x, earlier_box.get_center().y) - global_position",
			"\t\tvar to: Vector2 = Vector2(box.position.x, box.get_center().y) - global_position",
			"\t\tdraw_line(from, to, line_color, 2.0)"
		]))))
	return sheet


## One plain (unpublished) function on a starter sheet: a name, a help line, a body and, optionally,
## the parameters it takes. The starters that grew a handful of these all built them the same way.
static func _starter_function(function_name: String, description: String, body: String,
		params: Array = []) -> EventFunction:
	var built: EventFunction = EventFunction.new()
	built.function_name = function_name
	built.description = description
	for pair: Array in params:
		var parameter: ACEParam = ACEParam.new()
		parameter.id = str(pair[0])
		parameter.type_name = str(pair[1])
		built.params.append(parameter)
	var body_row: RawCodeRow = RawCodeRow.new()
	body_row.code = body
	built.events.append(body_row)
	return built


## One Upgrades row, with its template read off the shipped pack instead of typed here.
static func _upgrades_action(method_name: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "UpgradesAddon"
	action.ace_id = method_name
	action.codegen_template = _pack_template(UPGRADES_PACK, method_name)
	action.params = params
	return action


## A pack EXPRESSION as the call text it compiles to - what a row that needs a value inside another
## row's parameter writes. Same source as `_pack_template`, so the words and the code cannot drift.
static func _pack_call(pack_path: String, method_name: String, params: Dictionary) -> String:
	var template: String = _pack_template(pack_path, method_name)
	return template.format(params) if not params.is_empty() else template


## One "compare variable" condition, built from the shipped word rather than a typed-out `a == b`.
static func _compare(variable_name: String, operator: String, value: String) -> ACECondition:
	var comparison: ACECondition = ACECondition.new()
	comparison.provider_id = "Core"
	comparison.ace_id = "CompareVar"
	comparison.codegen_template = _shipped_template("CompareVar")
	comparison.params = {"var_name": variable_name, "op": operator, "value": value}
	return comparison


## One HUD Kit row, with its template read off the shipped pack instead of typed here.
static func _hud_action(method_name: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "HudKitBehavior"
	action.ace_id = method_name
	action.codegen_template = _pack_template(HUD_KIT_PACK, method_name)
	action.params = params.duplicate()
	return action


## The template a shipped BEHAVIOUR PACK row writes, read from that pack's own
## `@ace_codegen_template` annotation on disk. Same no-drift rule as _shipped_template below, for the
## verbs a pack publishes rather than the built-in vocabulary: a starter that spelled `$Pack.verb(...)`
## by hand would keep writing the old call the day the pack gains a parameter.
static func _pack_template(pack_path: String, method_name: String) -> String:
	var pack_script: Script = load(pack_path) as Script
	if pack_script == null:
		return ""
	var analyzer: EventSheetSemanticAnalyzer = EventSheetSemanticAnalyzer.new()
	var source_metadata: Dictionary = analyzer.parse_source_metadata(pack_script)
	var methods: Dictionary = source_metadata.get("methods", {})
	return str((methods.get(method_name, {}) as Dictionary).get("codegen_template", ""))


## A GAME OPTIONS starter: the accessibility screen every project should be an afternoon from.
## The settings are remembered between runs, the remap flow is four rows of one action each, and the
## three dials are the ones the juice, text and aim rows ask before they fire.
static func _build_game_options_starter() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Control"
	sheet.variables = {
		"effect_strength_percent": {"type": "int", "default": 100, "exported": true,
			"attributes": {"remember": true, "tooltip": "How strong shakes, kicks and flashes are, 0 to 100. Bind a slider to it.",
				"header": "Accessibility", "header_color": "#7bc96f",
				"info": "Every setting here is remembered between runs, so a player sets it once."}},
		"no_flashing": {"type": "bool", "default": false, "exported": true,
			"attributes": {"remember": true, "tooltip": "On: every flash becomes a fade, for players with photosensitive epilepsy."}},
		"text_size_scale": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"remember": true, "tooltip": "1 is the size you designed. Every text size multiplies by it."}},
		"aim_assist_radius": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"remember": true, "tooltip": "How far from dead centre a target still counts. 0 is no help."}},
		"hold_is_toggle": {"type": "bool", "default": false, "exported": true,
			"attributes": {"remember": true, "tooltip": "On: a held control (aim, crouch, sprint) is pressed once on and once off instead."}},
		"listening_for": {"type": "String", "default": "", "exported": false,
			"attributes": {"tooltip": "Which control is being rebound right now, \"\" when none."}}
	}
	var note: CommentRow = CommentRow.new()
	note.text = "[b]Game Options[/b] - the accessibility screen: remapping, effect strength, no flashing, text size and aim help.\nBind each setting to a slider or a checkbox, then apply it with the row under Apply."
	sheet.events.append(note)
	var applying: EventRow = EventRow.new()
	applying.trigger_provider_id = "Core"
	applying.trigger_id = "OnReady"
	for row: Dictionary in [
		{"ace": "SetEffectStrength", "params": {"percent": "effect_strength_percent"}},
		{"ace": "SetNoFlashing", "params": {"on": "no_flashing"}},
		{"ace": "SetTextSizeScale", "params": {"scale": "text_size_scale"}},
		{"ace": "SetAimAssistRadius", "params": {"radius": "aim_assist_radius"}}
	]:
		var setting: ACEAction = ACEAction.new()
		setting.provider_id = "Core"
		setting.ace_id = str(row["ace"])
		setting.codegen_template = _shipped_template(str(row["ace"]), "options_%s" % str(row["ace"]).to_snake_case())
		setting.params = (row["params"] as Dictionary).duplicate()
		applying.actions.append(setting)
	var load_them: ACEAction = ACEAction.new()
	load_them.provider_id = "Core"
	load_them.ace_id = "InputLoadBindings"
	load_them.codegen_template = _shipped_template("InputLoadBindings", "options_load")
	load_them.params = {"path": "\"user://bindings.cfg\""}
	applying.actions.append(load_them)
	sheet.events.append(applying)
	var listening: EventRow = EventRow.new()
	listening.trigger_provider_id = "Core"
	listening.trigger_id = "OnUnhandledInput"
	var received: ACECondition = ACECondition.new()
	received.provider_id = "Core"
	received.ace_id = "AnyInputReceived"
	received.codegen_template = _shipped_template("AnyInputReceived")
	received.params = {"listening": "listening_for"}
	listening.conditions.append(received)
	var rebind: ACEAction = ACEAction.new()
	rebind.provider_id = "Core"
	rebind.ace_id = "RebindControlTo"
	rebind.codegen_template = _shipped_template("RebindControlTo")
	rebind.params = {"action": "listening_for", "event": "event"}
	listening.actions.append(rebind)
	var save_them: ACEAction = ACEAction.new()
	save_them.provider_id = "Core"
	save_them.ace_id = "InputSaveBindings"
	save_them.codegen_template = _shipped_template("InputSaveBindings", "options_save")
	save_them.params = {"path": "\"user://bindings.cfg\""}
	listening.actions.append(save_them)
	var stop: ACEAction = ACEAction.new()
	stop.provider_id = "Core"
	stop.ace_id = "StopListeningForControl"
	stop.codegen_template = _shipped_template("StopListeningForControl")
	stop.params = {"listening": "listening_for"}
	listening.actions.append(stop)
	sheet.events.append(listening)
	return sheet


## The template a shipped ACE writes, taken from the registry rather than re-typed here: a starter
## that spelled a template by hand would drift the moment the vocabulary gained an optional slot,
## and a starter is the first thing a newcomer compiles.
##
## `{uid}` is baked HERE, with a stable id per row. The dock bakes it when a reader drops a row and
## the compiler never does, so a starter that handed its rows over unbaked would ship `var __cam_{uid}`
## straight into the emitted GDScript - which does not parse.
static func _shipped_template(ace_id: String, row_uid: String = "") -> String:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
	return str(descriptor.codegen_template).replace("{uid}", row_uid) if descriptor != null else ""


## The sheet a tool starter opens as: the file it saves as, read back. A starter built by hand and the
## same starter read back from its file are two different sheets (a variable declaration stands
## apart, a loop becomes a pick, a chore's two branches become an event and its Else), so a new tool
## used to look one way and turn into another the moment it was saved. The starter is built here, written
## the way a sheet writes its own file, and read back the way the editor opens a file; a starter
## whose file does not read back to the same file stays as it was built.
static func _as_saved(sheet: EventSheetResource) -> EventSheetResource:
	var path: String = "user://eventforge_starter_%d.gd" % OS.get_process_id()
	var made: Dictionary = EventSheetCompiler.compile(sheet, path, true, true, true)
	var read: EventSheetResource = null
	var written: String = ""
	if bool(made.get("success", false)):
		written = FileAccess.get_file_as_string(path)
		read = EventSheetGDScriptImporter.new().import_external(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if read == null:
		return sheet
	# The file's own head ("@tool", "extends ...") is read as a row of its own; this sheet is
	# not bound to a file, so its class and tool switch say the same and the row would write it twice.
	read.external_source_path = ""
	while not read.events.is_empty() and read.events[0] is RawCodeRow and _is_head_only((read.events[0] as RawCodeRow).code):
		read.events.remove_at(0)
	if str(EventSheetCompiler.echo(read, true, true, true).get("output", "")).strip_edges() != written.strip_edges():
		return sheet
	return read


## True for a block of lines that only says what the file is: @tool, extends, class_name, blanks.
static func _is_head_only(code: String) -> bool:
	for line: String in code.split("\n"):
		var trimmed: String = line.strip_edges()
		if not trimmed.is_empty() and not trimmed.begins_with("@tool") and not trimmed.begins_with("extends ") and not trimmed.begins_with("class_name "):
			return false
	return true


## Returns a fresh starter sheet for a template id - the ONE source of truth shared by the
## New-Sheet menu (below) and the FileSystem "Create New > Event Sheet" dialog. Only the
## dock-free starters live here (Blank + 2D movement + the three data-asset intents); the
## New-Sheet menu keeps the autoload/3D cases inline since it also adopts them into the dock.
static func build_starter(template_id: int) -> EventSheetResource:
	var built: EventSheetResource = _build_starter_as_made(template_id)
	if AS_SAVED_STARTERS.has(template_id):
		return _as_saved(built)
	return built


## The tool starters that open as the file they save as. The command tool reads its own trigger only from its
## file, so it opens as it was built.
const AS_SAVED_STARTERS: Array[int] = [10, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 24, 25]


static func _build_starter_as_made(template_id: int) -> EventSheetResource:
	# Extension starters (EventSheets.register_starter) occupy ids 1000+ in registration order.
	if template_id >= 1000:
		var registered: Array[Dictionary] = EventSheets.registered_starters()
		var starter_index: int = template_id - 1000
		if starter_index < registered.size():
			var build: Callable = registered[starter_index].get("build", Callable())
			var built: Variant = build.call() if build.is_valid() else null
			if built is EventSheetResource:
				return built
		return EventSheetResource.new()
	match template_id:
		1: return _build_platformer_starter()
		2: return _build_topdown_starter()
		8: return _build_behavior_component_starter()
		9: return _build_custom_resource_starter()
		10: return _build_editor_tool_starter()
		11: return _build_system_starter()
		12: return _build_editor_plugin_starter()
		13: return _build_import_tool_starter()
		14: return _build_export_hook_starter()
		# The other eleven editor shapes, in the submenu's order.
		15: return _build_dock_panel_starter()
		16: return _build_bottom_panel_starter()
		17: return _build_tools_menu_item_starter()
		18: return _build_properties_bar_starter()
		19: return _build_context_menu_starter()
		20: return _build_view_handle_starter()
		21: return _build_thumbnail_maker_starter()
		22: return _build_debugger_panel_starter()
		23: return _build_command_tool_starter()
		24: return _build_test_sheet_starter()
		25: return _build_object_type_starter()
		# Batch 13 - the four game-shape starters, renumbered past the editor shapes at merge.
		26: return _build_loot_chest_starter()
		27: return _build_stealth_guard_starter()
		28: return _build_boss_fight_starter()
		29: return _build_mission_timer_starter()
		# Batch 13 kits 2, renumbered past the game shapes at merge.
		30: return _build_boomer_arsenal_starter()
		31: return _build_game_options_starter()
		# The end-of-level screen the arsenal starter's counters feed.
		32: return _build_level_stats_screen_starter()
		# The coloured door the level's keys open.
		33: return _build_keycard_door_starter()
		# The picture of a Skill Tree data asset.
		34: return _build_skill_tree_screen_starter()
		_: return EventSheetResource.new()  # 0 Blank (and any other id) -> a minimal editable sheet


## The starters the FileSystem "Create New > Event Sheet" dialog offers, as {id, label} in menu
## order. A curated, dock-free subset of the New-Sheet menu (autoloads + 3D controllers are
## project-wide/niche and stay in the in-workspace New menu).
static func create_new_starters() -> Array[Dictionary]:
	var starters: Array[Dictionary] = [
		{"id": 0, "label": "Blank Sheet"},
		{"id": 1, "label": "Platformer Starter"},
		{"id": 2, "label": "Top-down Starter"},
		{"id": 8, "label": "Behavior Component"},
		{"id": 11, "label": "Entity System (Autoload)"},
		{"id": 9, "label": "Custom Resource"},
		{"id": 26, "label": "Loot Chest"},
		{"id": 27, "label": "Stealth Guard"},
		{"id": 28, "label": "Boss Fight"},
		{"id": 29, "label": "Mission Timer"},
		{"id": 34, "label": "Skill Tree Screen"},
	]
	# Every editor shape, in the same order and the same words as the New-Sheet submenu - the
	# FileSystem dialog is a flat list, so the "what it is" note rides along in the label.
	for shape: Dictionary in EDITOR_TOOL_SHAPES:
		starters.append({"id": int(shape["id"]), "label": "%s - %s" % [str(shape["label"]), str(shape["note"])]})
	# Extension starters (EventSheets.register_starter) append after the built-ins, ids 1000+.
	var registered: Array[Dictionary] = EventSheets.registered_starters()
	for starter_index: int in range(registered.size()):
		starters.append({"id": 1000 + starter_index, "label": str(registered[starter_index].get("label", ""))})
	return starters


## Builds a fresh sheet from a starter template and adopts it (unsaved; Save As to keep).
func _new_sheet_from_template(template_id: int) -> void:
	if template_id == TOOL_WINDOW_ID:
		open_tool_window()
		return
	if template_id >= 100:
		var template_index: int = template_id - 100
		if template_index >= _project_template_paths.size():
			return
		var template_copy: EventSheetResource = EventSheetTemplates.load_copy(_project_template_paths[template_index])
		if template_copy == null:
			_dock._set_status("Couldn't load that template.", true)
			return
		_dock.setup(template_copy)
		_dock._current_sheet_path = ""
		_dock._dirty = true
		_dock._refresh_title_strip()
		_dock._set_status("New sheet from project template - Save As… to keep it.")
		return
	# Every starter the dock-free builder knows resolves THROUGH it, so the New-Sheet menu, the
	# FileSystem Create New dialog and the round-trip gate always adopt the SAME sheet. An id it
	# does not know comes back as a blank sheet, which is exactly what the five autoload and 3D
	# shapes below then fill in: they are the only starters this menu builds and the dialog does
	# not offer, so they stay written here. (Before this, the arms below shadowed the loop and two
	# editor shapes adopted the wrong sheet while seven game shapes adopted a blank one.)
	var sheet: EventSheetResource = build_starter(template_id)
	match template_id:
		6:
			sheet.host_class = "CharacterBody3D"
			var note6: CommentRow = CommentRow.new()
			note6.text = "[b]First-Person Controller (3D)[/b] - The arrow keys move (relative to a child Camera3D's facing), Space jumps. For WASD, add W, A, S, D to ui_up, ui_left, ui_down and ui_right in Project Settings > Input Map.\nAdd a Camera3D child named \"Camera3D\", then Compile and attach the script."
			sheet.events.append(note6)
			var tick6: EventRow = EventRow.new()
			tick6.trigger_provider_id = "Core"
			tick6.trigger_id = "OnPhysicsProcess"
			var move6: RawCodeRow = RawCodeRow.new()
			move6.code = "\n".join(PackedStringArray([
				"var input_2d := Input.get_vector(&\"ui_left\", &\"ui_right\", &\"ui_up\", &\"ui_down\")",
				"var basis_node: Node3D = get_node_or_null(\"Camera3D\")",
				"var dir_basis := basis_node.global_transform.basis if basis_node != null else global_transform.basis",
				"var move_vec := dir_basis * Vector3(input_2d.x, 0.0, input_2d.y)",
				"move_vec.y = 0.0  # project onto the ground plane so look-pitch never changes speed",
				"var direction := move_vec.normalized()",
				"velocity.x = direction.x * 6.0",
				"velocity.z = direction.z * 6.0",
				"if not is_on_floor():",
				"\tvelocity.y -= 18.0 * delta",
				"elif Input.is_action_just_pressed(&\"ui_accept\"):",
				"\tvelocity.y = 7.0",
				"move_and_slide()"
			]))
			tick6.actions.append(move6)
			sheet.events.append(tick6)
		7:
			sheet.host_class = "CharacterBody3D"
			var note7: CommentRow = CommentRow.new()
			note7.text = "[b]Third-Person Mover (3D)[/b] - The arrow keys move on the ground plane and the body turns to face its motion. Space jumps. For WASD, add W, A, S, D to ui_up, ui_left, ui_down and ui_right in Project Settings > Input Map."
			sheet.events.append(note7)
			var tick7: EventRow = EventRow.new()
			tick7.trigger_provider_id = "Core"
			tick7.trigger_id = "OnPhysicsProcess"
			var move7: RawCodeRow = RawCodeRow.new()
			move7.code = "\n".join(PackedStringArray([
				"var input_2d := Input.get_vector(&\"ui_left\", &\"ui_right\", &\"ui_up\", &\"ui_down\")",
				"var direction := Vector3(input_2d.x, 0.0, input_2d.y)",
				"velocity.x = direction.x * 6.0",
				"velocity.z = direction.z * 6.0",
				"if direction.length() > 0.1:",
				"\trotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 10.0)",
				"if not is_on_floor():",
				"\tvelocity.y -= 18.0 * delta",
				"elif Input.is_action_just_pressed(&\"ui_accept\"):",
				"\tvelocity.y = 7.0",
				"move_and_slide()"
			]))
			tick7.actions.append(move7)
			sheet.events.append(tick7)
		3:
			sheet.autoload_mode = true
			sheet.autoload_name = "GameState"
			sheet.host_class = "Node"
			sheet.variables = {
				"score": {"type": "int", "default": 0, "exported": true, "attributes": {"tooltip": "Current score."}},
				"lives": {"type": "int", "default": 3, "exported": true, "attributes": {"range": {"min": "0", "max": "99", "step": "1"}}}
			}
			var score_signal: RawCodeRow = RawCodeRow.new()
			score_signal.code = "## @ace_trigger\n## @ace_name(\"On Score Changed\")\n## @ace_category(\"Game State\")\nsignal score_changed(new_score: int)"
			sheet.events.append(score_signal)
			var add_score: EventFunction = EventFunction.new()
			add_score.function_name = "add_score"
			add_score.expose_as_ace = true
			add_score.ace_display_name = "Add Score"
			add_score.ace_category = "Game State"
			var amount_param: ACEParam = ACEParam.new()
			amount_param.id = "amount"
			amount_param.type_name = "int"
			add_score.params.append(amount_param)
			var add_body: RawCodeRow = RawCodeRow.new()
			add_body.code = "score += amount\nscore_changed.emit(score)"
			add_score.events.append(add_body)
			sheet.functions.append(add_score)
		4:
			sheet.autoload_mode = true
			sheet.autoload_name = "EventBus"
			sheet.host_class = "Node"
			var bus_note: CommentRow = CommentRow.new()
			bus_note.text = "[b]Event Bus[/b] - declare project-wide signals here; emit them from any sheet via EventBus.<signal>.emit(...)."
			sheet.events.append(bus_note)
			var bus_signals: RawCodeRow = RawCodeRow.new()
			bus_signals.code = "## @ace_trigger\n## @ace_name(\"On Game Paused\")\n## @ace_category(\"Event Bus\")\nsignal game_paused\n\n## @ace_trigger\n## @ace_name(\"On Level Completed\")\n## @ace_category(\"Event Bus\")\nsignal level_completed(level: int)"
			sheet.events.append(bus_signals)
		5:
			sheet.autoload_mode = true
			sheet.autoload_name = "SaveSystem"
			sheet.host_class = "Node"
			sheet.variables = {"save_path": {"type": "String", "default": "user://save.cfg", "exported": true, "attributes": {"tooltip": "Where the save file lives."}}}
			var save_fn: EventFunction = EventFunction.new()
			save_fn.function_name = "save_number"
			save_fn.expose_as_ace = true
			save_fn.ace_display_name = "Save Number"
			save_fn.ace_category = "Save System"
			for save_param_pair in [["key", "String"], ["value", "float"]]:
				var save_param: ACEParam = ACEParam.new()
				save_param.id = str(save_param_pair[0])
				save_param.type_name = str(save_param_pair[1])
				save_fn.params.append(save_param)
			var save_body: RawCodeRow = RawCodeRow.new()
			save_body.code = "var config: ConfigFile = ConfigFile.new()\nconfig.load(save_path)\nconfig.set_value(\"save\", key, value)\nconfig.save(save_path)"
			save_fn.events.append(save_body)
			sheet.functions.append(save_fn)
			var load_fn: EventFunction = EventFunction.new()
			load_fn.function_name = "load_number"
			load_fn.expose_as_ace = true
			load_fn.ace_display_name = "Load Number"
			load_fn.ace_category = "Save System"
			load_fn.return_type = TYPE_FLOAT
			var load_param: ACEParam = ACEParam.new()
			load_param.id = "key"
			load_param.type_name = "String"
			load_fn.params.append(load_param)
			var load_body: RawCodeRow = RawCodeRow.new()
			load_body.code = "var config: ConfigFile = ConfigFile.new()\nconfig.load(save_path)\nreturn float(config.get_value(\"save\", key, 0.0))"
			load_fn.events.append(load_body)
			sheet.functions.append(load_fn)
	load("res://addons/eventsheet/editor/dock/tool_folder.gd").mark(sheet, template_id)
	_dock.setup(sheet)
	_dock._current_sheet_path = ""
	_dock._dirty = true
	_dock._refresh_title_strip()
	_dock._set_status("New sheet from template - Save As… to keep it.")
