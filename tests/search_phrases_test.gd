@tool
class_name SearchPhrasesTest
extends RefCounted

# Godot EventSheets - what a person types in the add window, and the row Enter would add.
#
# A small scene: a player with the sheet (two variables, speed and score), a coin and a score label. Each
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
	["collides with enemy", "Core::OnOverlapWithGroup group=\"enemy\""],
	["touching", "Core::OnBodyEntered"],
	["key pressed", "Core::KeyEventPressed"],
	["space pressed", "Core::KeyEventPressed key=KEY_SPACE"],
	["press space", "Core::KeyEventPressed key=KEY_SPACE"],
	["mouse clicked", "Core::MouseButtonEventPressed"],
	["health is zero", "Core::CompareVar op=== value=0"],
	["is on floor", "Core::IsOnFloor"],
	["timer", "Core::OnTimeout"],
	["every second", "Core::EveryXSeconds"],
	["button clicked", "Core::OnButtonPressed"],
	["enemy dies", "library Health · On Death"],
	["random chance", "Core::Chance"],
	["distance to player", "Core::IsNodeWithinDistance"],
	["if score greater than 10", "Core::CompareVar op=> value=10 var_name=score"],
	["overlap", "Core::OnBodyEntered"],
	["on screen", "Core::RenderingIsOnScreen"],
	["off screen", ""],
	["animation finished", "Core::OnAnimationFinished"],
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
	["show text", "Core::SetLabelText"],
	["set text", "Core::SetLabelText"],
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
	["play animation", "Core::PlayAnimation"],
	["set speed", "Core::SetVar var_name=speed"],
	["gameover", ""],
	["camera zoom", "Core::SetCameraZoom"],
	["fade out", "library Fade · Fade Out"],
	["knockback", "Core::AddVelocity"],
]

## The phrases still answered wrongly, and by what. At least 52 of the 62 have to stay right.
const MISSES: Dictionary = {
	"move player": "Core::StepAlongVelocity",
	"shoot bullet": "library Bullet · Fired By",
	"next level": "library Named Scenes · Carry Into Next Scene",
	"knockback": "",
}

## Other sentences the same rules answer: [mode, typed, the highlighted row]. A whole phrase said in another word
## of one family, one word of a row's name said another way, and a whole word before the start of a longer one.
const BY_THE_SAME_RULES: Array = [
	["new_event", "bump", "Core::OnBodyEntered"],
	["new_event", "contact", "Core::OnBodyEntered"],
	["append_action", "display text", "Core::SetLabelText"],
	["append_action", "write text", "Core::SetLabelText"],
	["append_action", "change text", "Core::SetLabelText"],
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
	(made["host"] as Node).free()
	root.free()
	ok = _quick_add_answers_the_same() and ok
	ok = _an_event_condition_gets_on_input() and ok
	return ok


static func _level(player_script: Script) -> Node:
	var root := Node2D.new()
	root.name = "Level"
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(player_script)
	var coin := Area2D.new()
	coin.name = "Coin"
	var score := Label.new()
	score.name = "Score"
	for node: Node in [player, coin, score]:
		root.add_child(node)
		node.owner = root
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
	if not held is ACEDefinition:
		return str(held)
	var definition: ACEDefinition = held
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


## The quick add box runs the same search: ten phrases give the same row as the add window.
static func _quick_add_answers_the_same() -> bool:
	EventSheetAceUsageStats.reset_for_tests()
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet := EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	dock.setup(sheet)
	var pins: Array = []
	for row: Array in [["delete", "QueueFree"], ["destroy", "QueueFree"], ["make invisible", "HideNode"],
			["every frame", "OnProcess"], ["restart level", "ReloadScene"], ["change scene", "ChangeScene"],
			["pause game", "PauseGame"], ["quit game", "QuitGame"], ["play animation", "PlayAnimation"],
			["is on floor", "IsOnFloor"]]:
		var matched: Dictionary = dock._quick_match(row[0])
		pins.append(["quick add: %s" % row[0],
			str((matched["definition"] as ACEDefinition).id) if not matched.is_empty() else "", row[1]])
	pins.append(["quick add adds nothing for a word no row says", dock._quick_match("gameover"), {}])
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
