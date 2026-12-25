@tool
class_name SearchPhrasesTest
extends RefCounted

# Godot EventSheets - what a person types in the add window, and the row Enter would add.
#
# A small scene: a player with the sheet (two variables, speed and score) and a hitbox under it, a coin, a
# score label, a shop button, an animation player and a timer. Each
# line is a phrase typed into the real window and the row a person typing it wants highlighted, with what it
# opens already filled in. "" means no row should be, so Enter adds nothing: nothing in the project says it.
# MISSES lists the phrases that do not get their row yet, with what they get today. They are not to be won by
# writing the phrase into the word table: a change that answers one by a general rule moves it off the list.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "search_phrases_test"
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const SearchWords := preload("res://addons/eventsheet/editor/search_words.gd")
const SOURCE := "extends CharacterBody2D\n\n@export var speed: float = 200.0\nvar score: int = 0\n"

## Add event: [typed, the highlighted row].
const EVENTS: Array = [
	["when the game starts", "Core::OnReady"],
	["every frame", "Core::OnProcess"],
	["player touches coin", "Core::OnBodyEntered @ ../Coin"],
	["collides with enemy", "Core::OnOverlapWithGroup @ Hitbox group=\"enemy\""],
	["touching", "Core::OnBodyEntered @ Hitbox"],
	["key pressed", "Core::KeyEventPressed"],
	["space pressed", "Core::KeyEventPressed key=KEY_SPACE"],
	["press space", "Core::KeyEventPressed key=KEY_SPACE"],
	["mouse clicked", "Core::MouseButtonEventPressed"],
	["health is zero", "Core::CompareVar op=== value=0"],
	["is on floor", "Core::IsOnFloor"],
	["timer", "Core::OnTimeout @ ../Cooldown"],
	["every second", "Core::EveryXSeconds"],
	["button clicked", "Core::OnButtonPressed @ ../Shop"],
	["enemy dies", "library Health · On Death"],
	["random chance", "Core::Chance"],
	["distance to player", "Core::IsNodeWithinDistance"],
	["if score greater than 10", "Core::CompareVar op=> value=10 var_name=score"],
	["overlap", "Core::OnBodyEntered @ Hitbox"],
	["on screen", "Core::RenderingIsOnScreen"],
	["off screen", ""],
	["animation finished", "Core::OnAnimationFinished @ ../Animator"],
]

## Add action: [typed, the highlighted row].
const ACTIONS: Array = [
	["move player", "Core::MoveAndSlide"],
	["move left", "Core::SetVelocityX"],
	["jump", "library Platformer Movement · Jump"],
	["shoot bullet", "Core::SpawnFacingAndMoving"],
	["create object", "Core::SpawnNewCopy"],
	["spawn enemy", "Core::SpawnNewCopy"],
	["add to score", "Core::AddVar var_name=score"],
	["add 1 to score", "Core::AddVar var_name=score"],
	["destroy", "Core::QueueFree"],
	["delete", "Core::QueueFree"],
	["restart level", "Core::ReloadScene"],
	["change scene", "Core::ChangeScene"],
	["next level", "Core::ChangeScene"],
	["play sound", "Core::PlaySound"],
	["play music", "library Music · Play"],
	["wait 1 second", "Core::Wait"],
	["show text", "Core::SetLabelText @ ../Score"],
	["set text", "Core::SetLabelText @ ../Score"],
	["change color", "Core::SetModulate"],
	["flash red", "Core::FlashColour colour=Color.RED"],
	["shake camera", "Core::CameraShakeOnce"],
	["follow player", "library Follow · Start Following"],
	["face mouse", "Core::FaceTargetAtSpeed target=get_global_mouse_position()"],
	["rotate", "Core::RotateClockwise"],
	["pause game", "Core::PauseGame"],
	["quit game", "Core::QuitGame"],
	["save game", "library Save System · Save Game"],
	["load game", "library Save System · Load Game"],
	["take damage", "library Health · Take Damage"],
	["lose life", ""],
	["hide", "Core::HideNode"],
	["make invisible", "Core::HideNode"],
	["gravity", "Core::ApplyGravitySimple"],
	["apply force", "Core::ApplyCentralForce2D"],
	["play animation", "Core::PlayAnimation @ ../Animator"],
	["set speed", "Core::SetVar var_name=speed"],
	["gameover", ""],
	["camera zoom", "Core::SetCameraZoom"],
	["fade out", "library Fade · Fade Out"],
	["knockback", "Core::AddVelocity"],
]

## The phrases still answered wrongly, and by what. At least 52 of the 62 have to stay right.
const MISSES: Dictionary = {
	"move player": "Core::StepAlongVelocity",
	"shoot bullet": "library Weapon Kit · Fire",
	"next level": "",
	"knockback": "",
}

## Other sentences the same rules answer: [mode, typed, the highlighted row]. A whole phrase said in another word
## of one family, one word of a row's name said another way, and a whole word before the start of a longer one.
const BY_THE_SAME_RULES: Array = [
	["new_event", "bump", "Core::OnBodyEntered @ Hitbox"],
	["new_event", "contact", "Core::OnBodyEntered @ Hitbox"],
	["append_action", "display text", "Core::SetLabelText @ ../Score"],
	["append_action", "write text", "Core::SetLabelText @ ../Score"],
	["append_action", "change text", "Core::SetLabelText @ ../Score"],
	["append_action", "display score", "Core::SetVar var_name=score"],
	["append_action", "show score", "Core::ShowNode @ ../Score"],
	["append_action", "show message", ""],
]

## Godot's own names stay first: [typed, the highlighted row], in Add action unless it is an event.
const GODOT_NAMES: Array = [
	["queue_free", "append_action", "Core::QueueFree"],
	["queuefree", "append_action", "Core::QueueFree"],
	["enable raycast", "append_action", "Core::RayCast2DSetEnabled"],
	["move_and_slide", "append_action", "Core::MoveAndSlide"],
	["body_entered", "new_event", "Core::OnBodyEntered"],
	["_process", "new_event", "Core::OnProcess"],
	["Is On Floor", "new_event", "Core::IsOnFloor"],
	["Add to", "append_action", "Core::AddVar"],
	["Set Text", "append_action", "Core::SetLabelText"],
	["go to layout", "append_action", "Core::ChangeScene"],
]


## The mouse said by name is never a key: [typed, the highlighted row] in Add event.
const MOUSE: Array = [
	["left mouse button pressed", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_LEFT"],
	["right mouse button pressed", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_RIGHT"],
	["left mouse pressed", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_LEFT"],
	["press left mouse button", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_LEFT"],
	["left button pressed", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_LEFT"],
	["right click", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_RIGHT"],
]

## Sentences that ask or name things: [mode, typed, the highlighted row].
const ASKED: Array = [
	["new_event", "distance less than 100", "Core::IsNodeWithinDistance"],
	["new_event", "distance to player less than 100", "Core::IsNodeWithinDistance"],
	["new_event", "fps below 30", "Core::FpsBelowFor"],
	["new_event", "health below 20", "Core::CompareVar op=< value=20"],
	["new_event", "if speed is 0", "Core::CompareVar op=== value=0 var_name=speed"],
	["append_action", "set score to 10", "Core::SetVar var_name=score"],
	["append_action", "update score", "Core::SetVar var_name=score"],
	["append_action", "score is 10", ""],
	["append_action", "print score", "Core::Print value=score"],
	["append_action", "reset score", ""],
	["new_event", "bounce", "Core::BounceOffSolid"],
]

## A comparison with a name the sheet does not have: quick add says so and writes nothing.
const NO_SUCH_VARIABLE: PackedStringArray = ["health is zero", "health below 20", "x position greater than 100"]

## Rows that act on a node of a class this sheet is not, with none in the scene: written on the sheet's own node
## they would not parse, so quick add writes nothing for them and says why.
const NEEDS_A_NODE: PackedStringArray = ["shake camera", "apply force", "camera zoom"]


class Host:
	extends Node
	var sheet: EventSheetResource = null

	func get_current_sheet() -> EventSheetResource:
		return sheet


static func run() -> bool:
	var script_path: String = SUPPORT.own_path("search_phrases/player.gd")
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string(SOURCE)
	file.close()
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var root: Node = _level(load(script_path) as Script)
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, script_path)
	sheet.external_source_path = script_path
	var made: Dictionary = _picker(sheet, root)
	var picker: ACEPickerDialog = made["picker"]
	var ok: bool = SUPPORT.pins(NAME, [["phrases that get their row", EVENTS.size() + ACTIONS.size() - MISSES.size(), 58]])
	ok = _typed(picker, "new_event", EVENTS) and ok
	ok = _typed(picker, "append_action", ACTIONS) and ok
	var same: Array = []
	for row: Array in BY_THE_SAME_RULES:
		picker.open(row[0], false, null)
		same.append(["%s: %s" % [row[0], row[1]], _highlighted(picker, row[1]), row[2]])
	ok = SUPPORT.pins(NAME, same) and ok
	ok = _no_help_text_is_passed_over(picker) and ok
	var names: Array = []
	for row: Array in GODOT_NAMES:
		picker.open(row[1], false, null)
		names.append(["%s in %s" % [row[0], row[1]], _highlighted(picker, row[0]).get_slice(" ", 0), row[2]])
	ok = SUPPORT.pins(NAME, names) and ok
	ok = _nothing_highlighted_adds_nothing(picker) and ok
	var asked: Array = []
	for row: Array in MOUSE:
		picker.open("new_event", false, null)
		asked.append([row[0], _highlighted(picker, row[0]), row[1]])
	for row: Array in ASKED:
		picker.open(row[0], false, null)
		asked.append(["%s: %s" % [row[0], row[1]], _highlighted(picker, row[1]), row[2]])
	ok = SUPPORT.pins(NAME, asked) and ok
	ok = _quick_add_answers_the_same(picker, root, script_path) and ok
	ok = _quick_add_refuses_and_reads(picker, root, script_path) and ok
	ok = _a_thing_of_any_name_leaves_the_verb(picker) and ok
	ok = _quick_add_never_breaks_the_script(picker, root, script_path) and ok
	ok = _a_row_with_a_helper_script_is_checked_too(picker, root, script_path) and ok
	ok = _a_number_is_an_amount(picker, root, script_path) and ok
	ok = _not_is_never_dropped(picker, root, script_path) and ok
	ok = _what_is_not_there_is_asked_for(picker, root, script_path) and ok
	ok = _what_has_happened_is_no_action(picker, root, script_path) and ok
	ok = _a_percentage_is_written(picker, root, script_path) and ok
	ok = _this_node_and_free(picker, root, script_path) and ok
	ok = _what_is_made_may_be_called_anything(picker, root, script_path) and ok
	ok = _more_ways_of_saying_it(picker, root) and ok
	ok = _a_code_search_is_not_carried_over(picker, root, script_path) and ok
	ok = _no_event_is_read_where_there_is_none(picker, root, script_path) and ok
	ok = _a_test_sentence_is_a_condition(picker, root, script_path) and ok
	(made["host"] as Node).free()
	root.free()
	ok = _an_event_condition_gets_on_input() and ok
	return ok


## `host` is the class of the player, and `more` puts an enemy and a second label in the scene.
static func _level(player_script: Script, host: String = "CharacterBody2D", more: bool = false) -> Node:
	var root := Node2D.new()
	root.name = "Level"
	var player: Node = ClassDB.instantiate(host)
	player.name = "Player"
	player.set_script(player_script)
	var coin := Area2D.new()
	coin.name = "Coin"
	var score := Label.new()
	score.name = "Score"
	var shop := Button.new()
	shop.name = "Shop"
	var animator := AnimationPlayer.new()
	animator.name = "Animator"
	var cooldown := Timer.new()
	cooldown.name = "Cooldown"
	var hitbox := Area2D.new()
	hitbox.name = "Hitbox"
	var nodes: Array[Node] = [player, coin, score, shop, animator, cooldown]
	if more:
		nodes.append_array([CharacterBody2D.new(), Label.new()])
		nodes[-2].name = "Enemy"
		nodes[-1].name = "ScoreLabel"
	for node: Node in nodes:
		root.add_child(node)
		node.owner = root
	player.add_child(hitbox)
	hitbox.owner = root
	return root


static func _picker(sheet: EventSheetResource, root: Node) -> Dictionary:
	var host := Host.new()
	host.sheet = sheet
	var registry := EventSheetACERegistry.new()
	registry.refresh_from_sources([], true)
	var picker := ACEPickerDialog.new()
	picker.init_dialog(host, registry)
	picker.set_reflect_class_provider(func() -> String: return str(sheet.host_class))
	picker.set_variable_catalog_provider(func() -> Array[Dictionary]: return EventSheetVariableOwners.catalog(sheet))
	picker._scene_page.scene_root_override = root
	picker.library_project_root = SUPPORT.own_path("search_phrases/empty_project")
	return {"picker": picker, "host": host}


static func _typed(picker: ACEPickerDialog, mode: String, table: Array) -> bool:
	picker.open(mode, false, null)
	var pins: Array = []
	for row: Array in table:
		pins.append(["%s: %s" % [mode, row[0]], _highlighted(picker, row[0]), MISSES.get(row[0], row[1])])
	return SUPPORT.pins(NAME, pins)


## The highlighted row, as "<provider>::<id>" with the node and the values it opens with, or "library <row>".
static func _highlighted(picker: ACEPickerDialog, typed: String) -> String:
	picker._search.text = typed
	picker._refresh_tree()
	picker._select_first_match()
	var item: TreeItem = picker._tree.get_selected()
	if item == null:
		return ""
	var held: Variant = item.get_metadata(0)
	if held is Dictionary and (held as Dictionary).has("library_pack"):
		var hit: Dictionary = (held as Dictionary)["library_pack"]
		return "library %s · %s" % [hit["name"], hit["said"]]
	return _said(held) if held is ACEDefinition else str(held)


static func _said(definition: ACEDefinition) -> String:
	var said: String = "%s::%s" % [definition.provider_id, definition.id]
	for meta: String in [ACEPickerDialog.SCENE_TARGET_META, ACEPickerDialog.SIGNAL_SOURCE_META]:
		if not str(definition.metadata.get(meta, "")).is_empty():
			said += " @ " + str(definition.metadata[meta]).trim_prefix("$").replace("\"", "")
	var fill: Dictionary = definition.metadata.get(ACEPickerDialog.SCENE_PREFILL_META, {})
	var keys: Array = fill.keys()
	keys.sort()
	for key: Variant in keys:
		said += " %s=%s" % [key, fill[key]]
	return said


static func _nothing_highlighted_adds_nothing(picker: ACEPickerDialog) -> bool:
	picker.open("append_action", false, null)
	var added: Array = []
	var listener: Callable = func(definition: ACEDefinition, _context: Dictionary) -> void: added.append(definition.id)
	picker.ace_selected.connect(listener)
	_highlighted(picker, "hide")
	var was_on: bool = not picker._add_button.disabled
	_highlighted(picker, "gameover")
	picker._activate_first_match()
	picker._on_add_button_pressed()
	picker.ace_selected.disconnect(listener)
	return SUPPORT.pins(NAME, [
		["a row is offered for a word a row says", was_on, true],
		["the button is off when no row says it", picker._add_button.disabled, true],
		["Enter and Add then add nothing", added, []],
	])


## A help text is cut into words only when it holds one that could be cut to the word typed. Every word every
## help text is cut to has to pass that first look, or a row would silently stop being found.
static func _no_help_text_is_passed_over(picker: ACEPickerDialog) -> bool:
	var tags: RegEx = RegEx.create_from_string("\\[[^\\]]*\\]")
	var first_said_in: Dictionary = {}
	for definition: ACEDefinition in picker._registry.get_all_definitions():
		var text: String = definition.get_search_text().to_lower()
		for cut: String in SearchWords.stems_of(tags.sub(text, " ", true)):
			first_said_in.get_or_add(cut, text)
	var passed_over: PackedStringArray = PackedStringArray()
	for cut: String in first_said_in:
		if RowSearch._word_that_could_be(cut).search(first_said_in[cut]) == null:
			passed_over.append(cut)
	return SUPPORT.pins(NAME, [
		["the help texts were read", first_said_in.size() > 1000, true],
		["no word of one is passed over", passed_over, PackedStringArray()],
	])


## The quick add box answers as the add window does: every phrase of both tables, Add event's with nothing
## selected and Add action's with an event selected. What it adds is compiled and parsed.
static func _quick_add_answers_the_same(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	var unparsed: PackedStringArray = PackedStringArray()
	var events: Array = EVENTS.duplicate()
	events.append_array(MOUSE)
	for table: Array in [["new_event", events], ["append_action", ACTIONS]]:
		picker.open(table[0], false, null)
		for row: Array in table[1]:
			var window: String = _highlighted(picker, row[0])
			var box: Dictionary = _box(picker._registry, root, script_path, table[0] == "append_action")
			var dock: EventSheetDock = box["dock"]
			var said: String = ""
			var answer: Dictionary = dock._author_actions._ranked(row[0], row[0], 1, -1)
			if not (answer["library"] as Dictionary).is_empty():
				said = "library %s · %s" % [answer["library"]["name"], answer["library"]["said"]]
			elif not (answer["rows"] as Array).is_empty():
				said = _said(answer["rows"][0]["definition"])
			pins.append(["quick add: %s" % row[0], said, window])
			EventSheetAceUsageStats.reset_for_tests()
			dock._quick_add(row[0])
			if not _parses(dock):
				unparsed.append(row[0])
			dock.free()
	pins.append(["what quick add writes parses", unparsed, PackedStringArray()])
	return SUPPORT.pins(NAME, pins)


## Quick add writes nothing for a variable the sheet lacks, a signal nothing sends, or a word no row says,
## and verbs done to a thing that is not in the scene are read as the verb alone.
static func _quick_add_refuses_and_reads(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for typed: String in NO_SUCH_VARIABLE + PackedStringArray(["gameover"]):
		var box: Dictionary = _box(picker._registry, root, script_path, false)
		var dock: EventSheetDock = box["dock"]
		var before: int = dock.get_current_sheet().events.size()
		pins.append(["quick add refuses: %s" % typed,
			[dock._quick_add(typed), dock.get_current_sheet().events.size() - before, _parses(dock)], [false, 0, true]])
		dock.free()
	var bare := Node2D.new()
	var alone: Dictionary = _box(picker._registry, bare, script_path, false)
	for typed: String in ["touching", "animation finished", "button clicked"]:
		(alone["dock"] as EventSheetDock)._quick_add(typed)
	var written: String = str(EventSheetCompiler.echo((alone["dock"] as EventSheetDock).get_current_sheet()).get("output", ""))
	pins.append(["no handler is written that nothing would call",
		written.contains("func _on_body_entered") or written.contains("func _on_animation_finished")
			or written.contains("func _on_pressed"), false])
	(alone["dock"] as EventSheetDock).free()
	bare.free()
	var aimed: Dictionary = _box(picker._registry, root, script_path, false)
	var aimed_dock: EventSheetDock = aimed["dock"]
	for typed: String in ["touching", "animation finished", "button clicked", "timer", "collides with enemy"]:
		aimed_dock._quick_add(typed)
	var connected: String = str(EventSheetCompiler.echo(aimed_dock.get_current_sheet()).get("output", ""))
	pins.append(["each signal row is connected to a node of the scene",
		[connected.count(".connect("), _parses(aimed_dock)], [5, true]])
	aimed_dock.free()
	picker.open("append_action", false, null)
	for verb: String in SearchWords.OBJECT_TAKING["en"]:
		if (SearchWords.TOUCHING["en"] as Array).has(verb):
			continue
		var bare_verb: String = "Core::QueueFreeNode target=" if RowSearch._means(verb, "delete") else _highlighted(picker, verb)
		pins.append(["%s enemy reads as %s" % [verb, verb], _highlighted(picker, "%s enemy" % verb), bare_verb])
	return SUPPORT.pins(NAME, pins)


## A thing no row names leaves the verb alone, whatever it is called; a word a row says in its own name
## stays a word of that row.
static func _a_thing_of_any_name_leaves_the_verb(picker: ACEPickerDialog) -> bool:
	var pins: Array = []
	picker.open("append_action", false, null)
	for row: Array in [["hide", "quux"], ["spawn", "blarg"], ["shoot", "wibble"]]:
		var alone: String = _highlighted(picker, row[0])
		pins.append(["%s %s reads as %s" % [row[0], row[1], row[0]], _highlighted(picker, "%s %s" % row), alone])
	for row: Array in [["delete key", "Core::DictDeleteKey"], ["remove from group", "Core::RemoveFromGroup"],
			["delete file", "Core::DeleteFile"], ["remove child", "Core::RemoveChild"],
			["remove enemy from group", "Core::RemoveFromGroup"], ["remove ability", "library Abilities · Remove Ability"],
			["hide overlay", "library Debug Overlay · Hide Overlay"], ["destroy coin", "Core::QueueFreeNode @ ../Coin"],
			["hide coin", "Core::HideNode @ ../Coin"], ["spawn a coin", "Core::SpawnNewCopy"]]:
		pins.append([row[0], _highlighted(picker, row[0]), row[1]])
	picker.open("new_event", false, null)
	for thing: String in ["zombie", "gribble"]:
		pins.append(["collides with %s" % thing, _highlighted(picker, "collides with %s" % thing),
			"Core::OnOverlapWithGroup @ Hitbox group=\"%s\"" % thing])
	return SUPPORT.pins(NAME, pins)


## With On Process selected, a sentence whose row would stop the script parsing adds nothing and says what
## is missing. A script that already did not parse still takes rows.
static func _quick_add_never_breaks_the_script(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	var box: Dictionary = _box(picker._registry, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var before: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	for typed: String in NEEDS_A_NODE + PackedStringArray(["print hello", "print zorp", "velocity.x = sped"]):
		var added: bool = dock._quick_add(typed)
		pins.append(["nothing is added for %s" % typed,
			[added, str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", "")) == before,
				dock._status_label.text.contains("Nothing added: ")], [false, true, true]])
	pins.append(["a row that parses still lands",
		[dock._quick_add("print score"), _parses(dock)], [true, true]])
	dock.free()
	var broken: Dictionary = _box(picker._registry, root, script_path, true)
	var broken_dock: EventSheetDock = broken["dock"]
	var line := RawCodeRow.new()
	line.code = "not_a_name = 1"
	(broken["event"] as EventRow).actions.append(line)
	var held: int = broken_dock.get_current_sheet().events[-1].actions.size()
	broken_dock.setup(broken_dock.get_current_sheet())
	_select(broken_dock, broken_dock.get_current_sheet().events[-1])
	pins.append(["a script that did not parse takes a row",
		[broken_dock._quick_add("destroy"), broken_dock.get_current_sheet().events[-1].actions.size() - held], [true, 1]])
	broken_dock.free()
	return SUPPORT.pins(NAME, pins)


## The lines quick add writes for a sentence, "" when it adds nothing. With `selected`, under On Process.
static func _written(picker: ACEPickerDialog, root: Node, script_path: String, selected: bool, typed: String) -> String:
	var dock: EventSheetDock = _box(picker._registry, root, script_path, selected)["dock"]
	var before: PackedStringArray = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", "")).split("\n")
	var added: PackedStringArray = PackedStringArray()
	if dock._quick_add(typed):
		for line: String in str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", "")).split("\n"):
			if not before.has(line) and not line.strip_edges().is_empty():
				added.append(line.strip_edges())
	if not _parses(dock):
		added.append("does not parse")
	dock.free()
	return " / ".join(added)


## A row that brings a runtime script with it is held to the same rule: a name the sheet does not have is
## said and nothing is written, whether or not the engine has scanned that script yet.
static func _a_row_with_a_helper_script_is_checked_too(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for row: Array in [["wash bus music", "music"], ["retire enemy", "enemy"]]:
		var dock: EventSheetDock = _box(picker._registry, root, script_path, true)["dock"]
		pins.append(["%s adds nothing and names it" % row[0],
			[dock._quick_add(row[0]), dock.get_current_sheet().events[-1].actions.size(), _parses(dock),
				dock._status_label.text.contains(row[1])], [false, 0, true, true]])
		dock.free()
	pins.append(["retire lands", _written(picker, root, script_path, true, "retire"), "EventForgePooledNodes.retire(self)"])
	var called := "extends Node\nfunc _ready() -> void:\n\tEventForgeBusMix.wash(self, %s, 0.5, 0.12)\n"
	var guard: GDScript = load("res://addons/eventsheet/editor/dock/parse_guard.gd")
	pins.append(["a script the engine has scanned needs no stand-in",
		guard.with_stand_ins(called, [{"class": "EventForgeBusMix"}]), called])
	var parses: Array = []
	for value: String in ["\"Music\"", "music"]:
		parses.append(load(guard.PROBE_PATH).parses(guard.with_stand_ins(called % value, [])))
	pins.append(["what is handed to one it has not scanned is still read", parses, [true, false]])
	return SUPPORT.pins(NAME, pins)


## A number right after a verb for deleting is how many are taken away, never a node to free; and a number
## a deleting row has no field for is not dropped.
static func _a_number_is_an_amount(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for mode: String in ["append_action", "new_event"]:
		picker.open(mode, false, null)
		for row: Array in [["remove 5 score", "Core::SubtractVar var_name=score"], ["kill 5 score", "Core::SubtractVar var_name=score"],
				["remove 10 health", ""], ["delete 3 enemies", ""], ["destroy 2 coins", ""], ["remove the 5 coins", ""],
				["destroy 10", ""], ["destroy coin", "Core::QueueFreeNode @ ../Coin"]]:
			pins.append(["%s: %s" % [mode, row[0]], _highlighted(picker, row[0]), row[1]])
	for row: Array in [["remove 5 score", "score -= 5"], ["remove 10 health", ""], ["destroy 2 coins", ""],
			["destroy coin 5", ""], ["free 3 coins", ""], ["destroy 10", ""], ["destroy coin", "$\"../Coin\".queue_free()"]]:
		pins.append(["quick add: %s" % row[0], _written(picker, root, script_path, true, row[0]), row[1]])
	return SUPPORT.pins(NAME, pins)


## A sentence said with "not" is the opposite comparison or the condition inverted, and where a row cannot be
## inverted nothing is highlighted or added. A row whose own name says not is itself.
static func _not_is_never_dropped(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for row: Array in [["score is not 0", "score != 0"], ["score isn't 0", "score != 0"], ["score isnt 0", "score != 0"],
			["score not equal to 10", "score != 10"], ["speed is not greater than 5", "speed <= 5"],
			["score is not at least 5", "score < 5"], ["score is not less than or equal to 5", "score > 5"],
			["speed is not zero", "speed != 0"], ["is not on floor", "not is_on_floor()"],
			["not on wall", "not is_on_wall()"], ["isn't falling", "not (velocity.y > 0)"],
			["player is not moving", "not (velocity.x != 0)"], ["coin is not visible", "not ($\"../Coin\".visible)"],
			["space not pressed", "not Input.is_physical_key_pressed(KEY_SPACE)"],
			["not every second", ""], ["coin not destroyed", ""],
			["distance is not greater than 100", "global_position.distance_to(get_parent().global_position) <= maxf(100, 0.0)"],
			["if not score", ""], ["is not falling and moving", ""], ["score is not 0 or speed is 5", ""]]:
		for selected: bool in [false, true]:
			var written: String = _written(picker, root, script_path, selected, row[0])
			pins.append(["quick add: %s, an event selected: %s" % [row[0], selected], written.trim_prefix(
				"func _process(_delta: float) -> void: / "), "" if row[1].is_empty() else "if %s: / pass" % row[1]])
		pins.append(["the window says it the same way: %s" % row[0], _added_from_the_window(picker, root, script_path, row[0]),
			row[1]])
	pins.append(["quick add: distance not less than 100", _written(picker, root, script_path, true, "distance not less than 100"),
		"if not (global_position.distance_to(get_parent().global_position) <= maxf(100, 0.0)): / pass"])
	picker.open("new_event", false, null)
	pins.append(["a row that says not itself", [_highlighted(picker, "hit is not my owner"),
		picker._selected_definition.metadata.has(RowSearch.INVERTED_META)], ["Core::HitIsNotMyOwner", false]])
	_highlighted(picker, "is not on floor")
	pins.append(["the list says it", picker._tree.get_selected().get_text(0).contains("not Is On Floor"), true])
	picker._enter_scene_node("Coin")
	picker._search.text = "is not visible"
	picker._refresh_tree()
	var of_the_coin: ACEDefinition = picker._best_match_item().get_metadata(0)
	pins.append(["in the rows of one node", [_said(of_the_coin), of_the_coin.metadata.has(RowSearch.INVERTED_META)],
		["Core::IsVisible @ ../Coin", true]])
	picker.open("append_action", false, null)
	for typed: String in ["don't destroy", "do not hide", "not visible"]:
		pins.append(["Add action highlights nothing for %s" % typed, _highlighted(picker, typed), ""])
	return SUPPORT.pins(NAME, pins)


## The test the add window's highlighted row writes, with the fields as they open. "" with none highlighted.
static func _added_from_the_window(picker: ACEPickerDialog, root: Node, script_path: String, typed: String) -> String:
	picker.open("new_event", false, null)
	if _highlighted(picker, typed).is_empty():
		return ""
	var definition: ACEDefinition = picker._selected_definition
	var values: Dictionary = ACEPickerDialog.answered_by_row(definition)
	values.merge(RowSearch.values_for(typed, definition.parameters, values))
	var dock: EventSheetDock = _box(picker._registry, root, script_path, false)["dock"]
	dock._ace_apply._apply_ace_definition(definition, values, {"mode": "new_event"})
	var output: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	dock.free()
	return output.get_slice("\tif ", 1).get_slice(":\n", 0)


## A deleting verb on a thing the scene has no node for never removes this one: the window leads with the row
## that asks which node, and quick add says there is none and writes nothing.
static func _what_is_not_there_is_asked_for(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for row: Array in [["destroy zombie", "zombie"], ["kill boss", "boss"], ["remove health", "health"],
			["delete letters", "letters"], ["delete everything", "everything"], ["delete enemies", "enemies"],
			["queue free gribble", "gribble"], ["remove the last enemy", "last enemy"], ["delete label", "label"],
			["destroy children", "children"], ["destroy zombie in 2 seconds", "zombie"], ["destroy enemy on touch", "enemy"]]:
		for mode: String in ["append_action", "new_event"]:
			picker.open(mode, false, null)
			pins.append(["%s: %s" % [mode, row[0]], _highlighted(picker, row[0]).get_slice(" ", 0), "Core::QueueFreeNode"])
			pins.append(["%s: the node is left to be picked for %s" % [mode, row[0]],
				ACEPickerDialog.answered_by_row(picker._selected_definition), {"target": ""}])
		for selected: bool in [false, true]:
			var dock: EventSheetDock = _box(picker._registry, root, script_path, selected)["dock"]
			var before: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
			pins.append(["quick add says there is no %s" % row[1], [dock._quick_add(row[0]),
				str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", "")) == before,
				dock._status_label.text.contains("no node called %s." % row[1])], [false, true, true]])
			dock.free()
	for typed: String in ["destroy", "delete it", "remove this", "delete me", "delete self", "destroy object",
			"delete node", "destroy player", "remove the player"]:
		pins.append(["this node: %s" % typed, _written(picker, root, script_path, true, typed), "queue_free()"])
	return SUPPORT.pins(NAME, pins)


## In Add event a verb said as having happened is the trigger for it, in any word, and never an action.
static func _what_has_happened_is_no_action(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	picker.open("new_event", false, null)
	for typed: String in ["destroyed", "removed", "deleted", "player is destroyed", "when destroyed"]:
		pins.append(["Add event: %s" % typed, _highlighted(picker, typed), "Core::OnExitTree"])
		for selected: bool in [false, true]:
			pins.append(["quick add: %s, an event selected: %s" % [typed, selected],
				_written(picker, root, script_path, selected, typed).contains("queue_free"), false])
	for typed: String in ["coin destroyed", "coin removed", "spawned"]:
		_highlighted(picker, typed)
		pins.append(["Add event highlights no action for %s" % typed, picker._selected_definition != null
			and picker._selected_definition.ace_type == ACEDefinition.ACEType.ACTION, false])
	pins.append(["destroy still is the action", _highlighted(picker, "destroy"), "Core::QueueFree"])
	return SUPPORT.pins(NAME, pins)


## A typed percentage goes into the field that is one. A row with no such field is not highlighted for it.
static func _a_percentage_is_written(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for row: Array in [["random chance 50%", "50"], ["10% chance", "10"], ["12.5% chance", "12.5"]]:
		pins.append(["quick add: %s" % row[0], _written(picker, root, script_path, false, row[0])
			.contains("if randf() < %s / 100.0:" % row[1]), true])
	pins.append(["quick add: set master volume 50%",
		_written(picker, root, script_path, true, "set master volume 50%").contains("clampf(50 / 100.0"), true])
	for typed: String in ["50/50 chance", "set speed 50%", "speed above 50%"]:
		pins.append(["quick add writes no other number for %s" % typed, _written(picker, root, script_path, false, typed), ""])
	return SUPPORT.pins(NAME, pins)


## "this" and "node" are the sheet's own node, and a word that only describes a place in a row's name does
## not make it the row for that word.
static func _this_node_and_free(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for typed: String in ["delete this", "remove this", "destroy this", "delete node", "remove the node",
			"destroy the node", "delete this node", "free"]:
		pins.append(["quick add: %s" % typed, _written(picker, root, script_path, true, typed), "queue_free()"])
	picker.open("append_action", false, null)
	for row: Array in [["free", "Core::QueueFree"], ["hide this", "Core::HideNode"], ["free spot", "Core::SpawnInFreeSpot"],
			["instantiate in a free spot", "Core::SpawnInFreeSpot"], ["add node", "Core::AddNewNodeInto"]]:
		pins.append([row[0], _highlighted(picker, row[0]), row[1]])
	return SUPPORT.pins(NAME, pins)


## What is made need not be in the project, even when its name is a word of some row or a class of Godot's,
## and a number beside it is neither a scene nor a place.
static func _what_is_made_may_be_called_anything(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	var spawned: String = _written(picker, root, script_path, true, "spawn")
	for thing: String in ["timer", "label", "button", "sprite", "text", "particles", "floating text", "5 enemies",
			"3 coins", "10", "timer 5"]:
		pins.append(["spawn %s" % thing, _written(picker, root, script_path, true, "spawn %s" % thing), spawned])
	pins.append(["and that is a scene made", spawned.contains(".instantiate()"), true])
	return SUPPORT.pins(NAME, pins)


## A percentage among the words, a flip with no direction, and a signal whose node is not there yet.
static func _more_ways_of_saying_it(picker: ACEPickerDialog, root: Node) -> bool:
	var pins: Array = []
	picker.open("new_event", false, null)
	for typed: String in ["random chance 50%", "chance 25%", "75% chance"]:
		pins.append([typed, _highlighted(picker, typed), "Core::Chance"])
	picker.open("append_action", false, null)
	for typed: String in ["flip sprite", "flip the sprite"]:
		pins.append([typed, _highlighted(picker, typed), "Core::FlipSpriteInObject"])
	# A scene with no AnimationPlayer: the window's button adds one first, so the row may be highlighted.
	var animator: Node = root.get_node("Animator")
	root.remove_child(animator)
	var gate_context: Dictionary = {"scene_known": true, "has_scene": true,
		"scene_classes": PackedStringArray(["CharacterBody2D"])}
	var leads: Array = []
	for known: Dictionary in [gate_context, {}]:
		picker.open("new_event", false, null)
		_highlighted(picker, "animation finished")
		var context: Dictionary = picker._search_context("animation finished", "new_event", false)
		context["gate_context"] = known
		var lead: ACEDefinition = RowSearch.find("animation finished",
			picker._gather("animation finished", "new_event", false), context).get("lead")
		leads.append("" if lead == null else _said(lead))
	pins.append(["animation finished with no player, the button able to add one or not",
		leads, ["Core::OnAnimationFinished", ""]])
	root.add_child(animator)
	animator.owner = root
	return SUPPORT.pins(NAME, pins)


## A search for a line of code in the window leaves nothing behind for the box.
static func _a_code_search_is_not_carried_over(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var box: Dictionary = _box(picker._registry, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var phrases: PackedStringArray = ["move player", "fade out", "create enemy", "remove enemy", "slide", "text"]
	var fresh: Array = []
	for typed: String in phrases:
		fresh.append(_match_of(dock, typed))
	var pins: Array = []
	for code: String in ["queue_free", "move_and_slide", "add_child"]:
		dock._ace_picker.open("append_action", false, null)
		_highlighted(dock._ace_picker, code)
		var after: Array = []
		for typed: String in phrases:
			after.append(_match_of(dock, typed))
		pins.append(["quick add after a window search for %s" % code, after, fresh])
	dock.free()
	return SUPPORT.pins(NAME, pins)


static func _match_of(dock: EventSheetDock, typed: String) -> String:
	var matched: Dictionary = dock._quick_match(typed)
	return "" if matched.is_empty() else _said(matched["definition"])


## A dock on the reopened script, its scene `root`, asking the same vocabulary the window of this test does.
## With `selected`, an On Process event is there and selected.
static func _box(registry: EventSheetACERegistry, root: Node, script_path: String, selected: bool) -> Dictionary:
	EventSheetAceUsageStats.reset_for_tests()
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = SUPPORT.reopen(FileAccess.get_file_as_string(script_path), true, script_path)
	sheet.external_source_path = script_path
	var event: EventRow = null
	if selected:
		event = EventRow.new()
		event.trigger_provider_id = "Core"
		event.trigger_id = "OnProcess"
		sheet.events.append(event)
	dock.setup(sheet)
	dock._ace_registry = registry
	dock._ace_picker._registry = registry
	dock._ace_picker._scene_page.scene_root_override = root
	dock._ace_picker.library_project_root = SUPPORT.own_path("search_phrases/empty_project")
	if selected:
		_select(dock, event)
	return {"dock": dock, "event": event}


static func _select(dock: EventSheetDock, event: EventRow) -> void:
	var view: EventSheetViewport = dock._active_view()
	for index: int in view.get_flat_rows().size():
		var row_data: EventRowData = view.get_flat_rows()[index].get("row")
		if row_data != null and row_data.source_resource == event:
			view._selected_row_index = index


static func _parses(dock: EventSheetDock) -> bool:
	var script := GDScript.new()
	script.source_code = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	return script.reload() == OK


## With an event selected, a sentence that tests something is still a condition, not an action that
## happens to share a word.
static func _a_test_sentence_is_a_condition(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var box: Dictionary = _box(picker._registry, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var before: int = dock.get_current_sheet().events[-1].actions.size()
	var ok: bool = SUPPORT.pins(NAME, [
		["quick add under On Process: space pressed", _match_of(dock, "space pressed"), "Core::KeyEventPressed key=KEY_SPACE"],
		["quick add under On Process: destroy", _match_of(dock, "destroy"), "Core::QueueFree"],
	])
	dock._quick_add("space pressed")
	var event: EventRow = dock.get_current_sheet().events[-1]
	ok = SUPPORT.pins(NAME, [["it is a new event, and the selected one gets no action", [event.conditions.size(), event.actions.size(), _parses(dock)], [1, before, true]]]) and ok
	dock.free()
	return ok


## Where no input event reaches (under another trigger, or in a sub-event of one), a row that reads the
## event is neither highlighted nor added: the row that asks the device is offered.
static func _no_event_is_read_where_there_is_none(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for mode: String in ["append_condition", "new_sub_condition_event"]:
		var box: Dictionary = _box(picker._registry, root, script_path, true)
		var dock: EventSheetDock = box["dock"]
		var event: EventRow = dock.get_current_sheet().events[-1]
		var window: ACEPickerDialog = dock._ace_picker
		window.open(mode, false, event)
		for row: Array in [["space pressed", "Core::KeyIsDown key=KEY_SPACE"], ["key pressed", "Core::KeyIsDown"],
				["mouse clicked", "Core::MouseButtonDown"]]:
			pins.append(["%s under On Process: %s" % [mode, row[0]], _highlighted(window, row[0]), row[1]])
		var pressed: ACEDefinition = dock._ace_registry.find_definition("Core", "KeyEventPressed")
		dock._ace_apply._apply_ace_definition(pressed, {"key": "KEY_SPACE"}, {"mode": mode, "selected_resource": event})
		event = dock.get_current_sheet().events[-1]
		pins.append(["%s adds no event reader there" % mode,
			[event.conditions.size(), event.sub_events.size(), _parses(dock)], [0, 0, true]])
		dock.free()
	return SUPPORT.pins(NAME, pins)


## A condition that asks the input event brings On Input with it, and the script then parses.
static func _an_event_condition_gets_on_input() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node2D"
	dock.setup(sheet)
	var pressed: ACEDefinition = dock._ace_registry.find_definition("Core", "KeyEventPressed")
	dock._ace_apply._apply_ace_definition(pressed, {"key": "KEY_SPACE"}, {"mode": "new_condition_event"})
	var added: EventRow = dock.get_current_sheet().events[-1]
	var output: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	var script := GDScript.new()
	script.source_code = output
	var ok: bool = SUPPORT.pins(NAME, [
		["the event is given On Input", added.trigger.ace_id if added.trigger != null else added.trigger_id, "OnInput"],
		["it is written in _input", output.contains("func _input(event: InputEvent)"), true],
		["and the script parses", script.reload(), OK],
	])
	dock.free()
	return ok
