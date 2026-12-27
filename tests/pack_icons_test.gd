# EventForge - every behaviour pack ships its OWN icon (eventsheet_addons/<pack>/icon.svg), wired
# end to end: save_pack auto-detects the pack-local icon, the emitted .gd carries it as `@icon(...)`
# (Create New Node dialog) and per-member `## @ace_icon(...)` (picker rows + viewport object labels),
# and the picker's builtin section headers map categories to editor-theme icons. Pins: the asset +
# its import sidecar exist for every pack, the emitted paths point at the pack's own icon (never the
# shared behavior.svg anymore), and the category->EditorIcons mapping covers every live builtin
# category (subs inherit their parent) so a new module can't silently ship an icon-less section.
@tool
class_name PackIconsTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const ADDONS_DIR := "res://eventsheet_addons"

## Every live builtin category and the EditorIcons name it resolves to, each one CONFIRMED to exist
## in a running editor's theme by tools/check_section_icons.gd. This suite is headless and cannot ask
## the theme, so the verified answer is pinned here instead: renaming an override, or a derivation
## starting to land somewhere else, changes a value below even when the set of names does not. A new
## category belongs here only after that tool has run green in an editor with it present. Four of
## the names below are overrides precisely because their derived class has NO editor icon: Input and
## Input Event (InputEvent), JSON and Material - so do not "simplify" them back into derivation.
const VERIFIED_SECTION_ICONS: Dictionary = {
	"3D: Move & Turn": "res://addons/eventsheet/icons/sections/3d.svg",
	"3D: Place": "res://addons/eventsheet/icons/sections/3d.svg",
	"3D: See": "res://addons/eventsheet/icons/sections/3d.svg",
	"AJAX": "HTTPRequest",
	"Accessibility": "res://addons/eventsheet/icons/sections/accessibility.svg",
	"Animation": "AnimationPlayer",
	"Audio": "AudioStreamPlayer",
	"Audio Server": "AudioBusLayout",
	"Behavior": "res://addons/eventsheet/icons/sections/behavior.svg",
	"Blend Modes": "res://addons/eventsheet/icons/sections/blend_modes.svg",
	"Boss": "res://addons/eventsheet/icons/sections/boss.svg",
	"Browser": "res://addons/eventsheet/icons/sections/browser.svg",
	"Building": "res://addons/eventsheet/icons/sections/building.svg",
	"Bullet": "CharacterBody2D",
	"Camera": "res://addons/eventsheet/icons/sections/camera.svg",
	"Canvas": "res://addons/eventsheet/icons/sections/canvas.svg",
	"Collisions": "CollisionShape2D",
	"Color": "Color",
	"Compare: Numbers": "res://addons/eventsheet/icons/sections/compare.svg",
	"Compare: Objects": "res://addons/eventsheet/icons/sections/compare.svg",
	"Compare: Text": "res://addons/eventsheet/icons/sections/compare.svg",
	"Compare: Types": "res://addons/eventsheet/icons/sections/compare.svg",
	"Compare: Vectors": "res://addons/eventsheet/icons/sections/compare.svg",
	"Crowd": "res://addons/eventsheet/icons/sections/crowd.svg",
	"Debug": "res://addons/eventsheet/icons/sections/debug.svg",
	"Queue Free": "res://addons/eventsheet/icons/sections/queue_free.svg",
	"Display": "res://addons/eventsheet/icons/sections/display.svg",
	"Drawing": "CanvasItem",
	"Drawing: Godot calls": "CanvasItem",
	"Editor Tools": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Command tool": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Files & folders": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Import & export": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Menus": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Panels & menus": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Plugin lifecycle": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Project & preferences": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Inspector": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Editor Tools: Undo history": "res://addons/eventsheet/icons/sections/editor_tools.svg",
	"Effects": "Shader",
	"Enemies 3D": "CharacterBody3D",
	"Environment": "Environment",
	"Facing": "Sprite3D",
	"Files": "res://addons/eventsheet/icons/sections/files.svg",
	"Files: Archives": "res://addons/eventsheet/icons/sections/files.svg",
	"Files: Directories": "Folder",
	"Files: Tables": "res://addons/eventsheet/icons/sections/files.svg",
	"Follow a Path": "PathFollow2D",
	"Functions": "res://addons/eventsheet/icons/sections/functions.svg",
	"Game Options": "res://addons/eventsheet/icons/sections/game_options.svg",
	"Game State": "res://addons/eventsheet/icons/sections/game_state.svg",
	"Game Window": "Window",
	"Gamepad": "InputEventJoypadButton",
	"General Actions": "res://addons/eventsheet/icons/sections/general_actions.svg",
	"General Conditions": "res://addons/eventsheet/icons/sections/general_conditions.svg",
	"General Expressions": "res://addons/eventsheet/icons/sections/general_expressions.svg",
	"Gradients & Curves": "Gradient",
	"Grid Pathfinding": "NavigationAgent2D",
	"GridMap": "GridMap",
	"Groups": "res://addons/eventsheet/icons/sections/groups.svg",
	"Helpers": "res://addons/eventsheet/icons/sections/helpers.svg",
	"Input": "res://addons/eventsheet/icons/sections/input.svg",
	"Input Gestures": "InputEventScreenDrag",
	"Input Event": "res://addons/eventsheet/icons/sections/input_event.svg",
	"InputMap": "InputEventAction",
	"Inspector Look": "res://addons/eventsheet/icons/sections/inspector_look.svg",
	"JSON": "res://addons/eventsheet/icons/sections/json.svg",
	"Joints": "PinJoint2D",
	"Juice": "res://addons/eventsheet/icons/sections/juice.svg",
	"Keyboard": "InputEventKey",
	"Keys & Doors": "res://addons/eventsheet/icons/sections/keys_doors.svg",
	"Layers": "CanvasLayer",
	"Scene Edges": "res://addons/eventsheet/icons/sections/scene_edges.svg",
	"Lighting": "PointLight2D",
	"Loops": "res://addons/eventsheet/icons/sections/loops.svg",
	"Material": "StandardMaterial3D",
	"Math & Random": "RandomNumberGenerator",
	"Mesh": "MeshInstance3D",
	"Metadata": "res://addons/eventsheet/icons/sections/metadata.svg",
	"Meters": "ProgressBar",
	"Missions": "res://addons/eventsheet/icons/sections/missions.svg",
	"Mouse": "InputEventMouseButton",
	"Move To": "res://addons/eventsheet/icons/sections/move_to.svg",
	"Movement": "Path2D",
	"Multiplayer": "res://addons/eventsheet/icons/sections/multiplayer.svg",
	"Native 3D": "Node3D",
	"Nodes": "Node",
	"Nodes: Activation": "Node",
	"Nodes: Hierarchy": "Node",
	"Nodes: Picking": "Node",
	"Notifications": "res://addons/eventsheet/icons/sections/notifications.svg",
	"Object State": "res://addons/eventsheet/icons/sections/object_state.svg",
	"Performance": "res://addons/eventsheet/icons/sections/performance.svg",
	"Overlap 2D": "Area2D",
	"Overlap 3D": "Area3D",
	"Ownership": "res://addons/eventsheet/icons/sections/ownership.svg",
	"Particles": "GPUParticles2D",
	"Physics": "RigidBody2D",
	"Physics Server": "PhysicsMaterial",
	"Pickups": "res://addons/eventsheet/icons/sections/pickups.svg",
	"Pin": "res://addons/eventsheet/icons/sections/pin.svg",
	"Platform": "res://addons/eventsheet/icons/sections/platform.svg",
	"Procedural": "FastNoiseLite",
	"Raycast 2D": "RayCast2D",
	"Raycast 3D": "RayCast3D",
	"Rendering": "res://addons/eventsheet/icons/sections/rendering.svg",
	"Run Context": "res://addons/eventsheet/icons/sections/run_context.svg",
	"Scene": "PackedScene",
	"Sequencer": "res://addons/eventsheet/icons/sections/sequencer.svg",
	"Signals / Scene / Input": "res://addons/eventsheet/icons/sections/signals_scene_input.svg",
	"Skeleton": "Bone2D",
	"Spawn": "res://addons/eventsheet/icons/sections/spawn.svg",
	"Stealth": "res://addons/eventsheet/icons/sections/stealth.svg",
	"Systems": "res://addons/eventsheet/icons/sections/systems.svg",
	"Testing": "res://addons/eventsheet/icons/sections/testing.svg",
	"Text": "String",
	"Text: RegEx": "String",
	"Tilemap": "TileMap",
	"Time": "res://addons/eventsheet/icons/sections/time.svg",
	"Timed Input": "res://addons/eventsheet/icons/sections/timed_input.svg",
	"Touch": "InputEventScreenTouch",
	"Translation": "Translation",
	"Translation: Voice": "AudioStreamPlayer",
	"Tween": "Tween",
	"UI": "Control",
	"Utility: Debug": "res://addons/eventsheet/icons/sections/utility.svg",
	"Utility: Nodes": "res://addons/eventsheet/icons/sections/utility.svg",
	"Utility: Settings": "res://addons/eventsheet/icons/sections/utility.svg",
	"Utility: Time": "res://addons/eventsheet/icons/sections/utility.svg",
	"Utility: Window": "res://addons/eventsheet/icons/sections/utility.svg",
	"Variables": "res://addons/eventsheet/icons/sections/variables.svg",
	"Variables: Array": "Array",
	"Variables: Array: Queue": "Array",
	"Variables: Array: Stack": "Array",
	"Variables: Dictionary": "Dictionary",
	"Variables: String": "String",
	"Variables: Vector": "Vector2",
	"Vibration": "InputEventJoypadMotion",
	"Video": "VideoStreamPlayer",
	"Views": "SubViewport",
	"Weapons 3D": "res://addons/eventsheet/icons/sections/weapons_3d.svg",
	"World-space UI": "res://addons/eventsheet/icons/sections/world_space_ui.svg",
}


static func run() -> bool:
	var ok: bool = true

	# ---- every pack directory ships icon.svg + its .import sidecar ----
	var dir: DirAccess = DirAccess.open(ADDONS_DIR)
	ok = _check(ok, dir != null, "eventsheet_addons opens")
	var pack_dirs: PackedStringArray = PackedStringArray()
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir() and not entry.begins_with("."):
			pack_dirs.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	ok = _check(ok, pack_dirs.size() >= 74, "at least 74 pack dirs found (got %d)" % pack_dirs.size())
	for pack: String in pack_dirs:
		var icon_path: String = "%s/%s/icon.svg" % [ADDONS_DIR, pack]
		ok = _check(ok, FileAccess.file_exists(icon_path), "%s has icon.svg" % pack)
		ok = _check(ok, FileAccess.file_exists(icon_path + ".import"), "%s icon.svg is imported" % pack)

	# ---- the emitted pack .gd points at its own icon, in both @icon and every @ace_icon ----
	for pack: String in pack_dirs:
		var pack_icon: String = "%s/%s/icon.svg" % [ADDONS_DIR, pack]
		var gd_paths: PackedStringArray = _pack_class_scripts(pack)
		ok = _check(ok, gd_paths.size() > 0, "%s has a pack .gd" % pack)
		for gd_path: String in gd_paths:
			var source: String = FileAccess.get_file_as_string(gd_path)
			ok = _check(ok, source.contains("@icon(\"%s\")" % pack_icon) or source.contains("@icon(\"%s\")" % pack_icon.replace("icon.svg", "icon_3d.svg")), "%s @icon points at its own icon.svg" % pack)
			ok = _check(ok, not source.contains("behavior.svg"), "%s no longer references the shared behavior.svg" % pack)
			var ace_icon_prefix: String = "## @ace_icon(\""
			var search_from: int = 0
			while true:
				var found: int = source.find(ace_icon_prefix, search_from)
				if found == -1:
					break
				var value_start: int = found + ace_icon_prefix.length()
				var value_end: int = source.find("\")", value_start)
				ok = _check(ok, [pack_icon, pack_icon.replace("icon.svg", "icon_3d.svg")].has(source.substr(value_start, value_end - value_start)), "%s @ace_icon points at its own icon.svg" % pack)
				search_from = value_end

	# ---- builtin category -> EditorIcons mapping: full coverage of the live vocabulary ----
	var categories: Dictionary = {}
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		categories[descriptor.category] = true
	for category: String in categories:
		if category in ACEPickerDialog.UNMAPPED_ICON_CATEGORIES:
			continue
		var icon_name: String = ACEPickerDialog.category_icon_name(category)
		ok = _check(ok, not icon_name.is_empty(), "builtin category \"%s\" maps to an editor icon" % category)

	# ---- and to the very name an editor confirmed it carries ----
	ok = SUPPORT.pin_table("pack_icons_test", VERIFIED_SECTION_ICONS,
		func(category: String) -> String: return ACEPickerDialog.category_icon_name(category)) and ok
	# The live list, both shapes included (the registry's builtins, which is what the picker and the
	# editor-side tool read), must hold nothing the table has not been verified for.
	var unverified: Array[String] = []
	for live_entry: Variant in ACERegistry.get_builtin_descriptors():
		var live_category: String = str(live_entry.get("category"))
		if live_category.is_empty() or live_category in ACEPickerDialog.UNMAPPED_ICON_CATEGORIES:
			continue
		if not VERIFIED_SECTION_ICONS.has(live_category) and not unverified.has(live_category):
			unverified.append(live_category)
	ok = SUPPORT.pin_value("pack_icons_test",
		"live categories not yet verified in an editor (run tools/check_section_icons.gd)", unverified, []) and ok

	# ---- the mapping's own semantics: explicit entry, derivation, inheritance, unknown -> "" ----
	# 1. An explicit entry wins, and is how an abstract category (no class of that name, no host
	#    node behind its verbs) gets an icon at all.
	var math_icon: String = ACEPickerDialog.category_icon_name("Math & Random")
	ok = _check(ok, math_icon == "RandomNumberGenerator", "Math & Random maps to RandomNumberGenerator (got %s)" % math_icon)
	var array_icon: String = ACEPickerDialog.category_icon_name("Variables: Array")
	ok = _check(ok, array_icon == "Array", "Variables: Array has its own entry (got %s)" % array_icon)
	var dirs_icon: String = ACEPickerDialog.category_icon_name("Files: Directories")
	ok = _check(ok, dirs_icon == "Folder", "Files: Directories has its own entry (got %s)" % dirs_icon)

	# 2. DERIVED FROM THE NAME, case- and space-insensitively, so a category named after a class
	#    needs no entry. These deliberately have none - if someone re-adds one, the derivation has
	#    silently stopped being exercised.
	var ray_icon: String = ACEPickerDialog.category_icon_name("Raycast 2D")
	ok = _check(ok, ray_icon == "RayCast2D", "\"Raycast 2D\" derives RayCast2D from its name (got %s)" % ray_icon)
	var tilemap_icon: String = ACEPickerDialog.category_icon_name("Tilemap")
	ok = _check(ok, tilemap_icon == "TileMap", "\"Tilemap\" derives TileMap despite the capitalisation (got %s)" % tilemap_icon)
	ok = _check(ok, not ACEPickerDialog.CATEGORY_EDITOR_ICONS.has("Raycast 2D"), "Raycast 2D is derived, not listed")

	# 2b. The vocabulary list holds BOTH shapes, so the host lookup has to read both. An ACEDescriptor
	# keeps its host in `node_type`; an ACEDefinition - what a provider script and simple_ace produce -
	# has no such property and keeps it in `metadata`. Reading `.node_type` unconditionally threw once
	# per definition, which headless runs never saw (definitions only join the list in a live editor)
	# and which filled the Output dock the moment anyone opened a sheet.
	var host_descriptor: ACEDescriptor = ACEDescriptor.new()
	host_descriptor.node_type = "Area2D"
	ok = _check(ok, ACEPickerDialog.host_class_of(host_descriptor) == "Area2D",
		"a descriptor's host reads off node_type (got %s)" % ACEPickerDialog.host_class_of(host_descriptor))
	var host_definition: ACEDefinition = ACEDefinition.new()
	host_definition.metadata = {"node_type": "Timer"}
	ok = _check(ok, ACEPickerDialog.host_class_of(host_definition) == "Timer",
		"a definition's host reads off metadata (got %s)" % ACEPickerDialog.host_class_of(host_definition))
	ok = _check(ok, ACEPickerDialog.host_class_of(ACEDefinition.new()) == "",
		"and a definition with no host is empty, not an error")
	ok = _check(ok, not ACEPickerDialog.CATEGORY_EDITOR_ICONS.has("Tilemap"), "Tilemap is derived, not listed")

	# 3. DERIVED FROM THE HOST its verbs run on, which is what rescues a category whose name is not
	#    a class. "UI" is not a class; every UI verb hosts on a Control, so the Control icon it is.
	var ui_icon: String = ACEPickerDialog.category_icon_name("UI")
	ok = _check(ok, ui_icon == "Control", "\"UI\" derives Control from its verbs' host (got %s)" % ui_icon)
	ok = _check(ok, not ACEPickerDialog.CATEGORY_EDITOR_ICONS.has("UI"), "UI is derived, not listed")
	# A caller that knows the host passes it in, so an addon's own category resolves with no entry
	# anywhere - the case that used to leave a pack section iconless.
	var hinted: String = ACEPickerDialog.category_icon_name("Turrets", "Node2D")
	ok = _check(ok, hinted == "Node2D", "an unlisted category resolves from the caller's host hint (got %s)" % hinted)

	# 4. "Parent: Sub" inherits whatever the parent resolves to, derivation included.
	var picking_icon: String = ACEPickerDialog.category_icon_name("Nodes: Picking")
	ok = _check(ok, picking_icon == "Node", "Nodes: Picking inherits the Nodes entry (got %s)" % picking_icon)
	var sub_derived: String = ACEPickerDialog.category_icon_name("Tilemap: Layers")
	ok = _check(ok, sub_derived == "TileMap", "a sub-category inherits a DERIVED parent icon too (got %s)" % sub_derived)

	# 5. Nothing to go on still means no icon - a text-only header, never a wrong guess.
	var unknown_icon: String = ACEPickerDialog.category_icon_name("Not A Real Category")
	ok = _check(ok, unknown_icon == "", "an unknown category resolves to empty (got %s)" % unknown_icon)

	return ok


## Every script directly inside the pack folder that DECLARES A CLASS, sorted so the answer does
## not depend on the order the filesystem hands entries back.
##
## A pack is not always one file. It may ship a helper beside its class - a scene's script, a
## second runtime the emitted lines call - and `@icon` is a property of a class, so a script with
## no `class_name` has no icon to declare and is not asked for one. Every script that DOES declare
## one is asked, rather than whichever the directory listed first: that used to be the whole test,
## and it quietly stopped reading the pack's own class the day a pack gained a second file.
static func _pack_class_scripts(pack: String) -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	var pack_dir: DirAccess = DirAccess.open("%s/%s" % [ADDONS_DIR, pack])
	if pack_dir == null:
		return paths
	for entry: String in pack_dir.get_files():
		if not entry.ends_with(".gd"):
			continue
		var path: String = "%s/%s/%s" % [ADDONS_DIR, pack, entry]
		for source_line: String in FileAccess.get_file_as_string(path).split("
"):
			if source_line.begins_with("class_name "):
				paths.append(path)
				break
	paths.sort()
	return paths


static func _check(ok: bool, condition: bool, label: String) -> bool:
	if not condition:
		print("  [FAIL] ", label)
	return ok and condition
