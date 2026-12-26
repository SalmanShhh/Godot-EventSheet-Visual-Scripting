extends RefCounted
# A sentence typed with an event selected: what states or asks something is a condition or an event, what
# tells something to happen stays an action, and what could be either shows both. A trigger's own value is
# never asked for, and what is typed as a value keeps its letters.

const SUPPORT := preload("res://tests/support.gd")
const BOX := preload("res://tests/search_phrases_test.gd")
const UNDO := preload("res://tests/event_sheet_editor_test.gd")

const NAME := "quick_add_sentences_test"
const SOURCE := "extends CharacterBody2D\n\nvar MyScore: int = 0\n"

## [typed, the row quick add takes with an On Process event selected].
const SAID: Array = [
	["player touches coin", "Core::OnBodyEntered @ ../Coin"],
	["player stops touching coin", "Core::OnBodyExited @ ../Coin"],
	["player no longer touching coin", "Core::OnBodyExited @ ../Coin"],
	["player leaves coin", "Core::OnBodyExited @ ../Coin"],
	["coin entered", "Core::OnBodyEntered @ ../Coin"],
	["when player touches coin", "Core::OnBodyEntered @ ../Coin"],
	["animation playing", "Core::IsSpriteAnimationPlaying @ Sprite"],
	["animation is playing", "Core::IsSpriteAnimationPlaying @ Sprite"],
	["player is on the floor", "Core::IsOnFloor"],
	["player is falling", "Core::IsFalling"],
	["coin is visible", "Core::IsVisible @ ../Coin"],
]

## The same, for sentences that tell something to happen.
const TOLD: Array = [
	["destroy coin", "Core::QueueFreeNode @ ../Coin"],
	["hide coin", "Core::HideNode @ ../Coin"],
	["show shop", "Core::ShowNode @ ../Shop"],
	["add 1 to MyScore", "Core::AddVar var_name=MyScore"],
	["start timer", "Core::StartTimer @ ../Cooldown"],
	["stop animation", "Core::StopAnimation @ ../Animator"],
	["restart level", "Core::ReloadScene"],
]


const NOT_HERE := "Nothing added: nothing here is called %s."
const NOT_DONE := "Nothing added: that cannot be done to %s. Use Add action to pick a row for it."
const NO_GOAL := "Nothing added: the row found has no field for \"%s\". Use Add action to pick another."


static func run() -> bool:
	var script_path: String = SUPPORT.own_path("quick_add_sentences/player.gd")
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string(SOURCE)
	file.close()
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var root: Node = BOX._level(load(script_path) as Script)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	root.get_node("Player").add_child(sprite)
	sprite.owner = root
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, script_path)
	sheet.external_source_path = script_path
	var made: Dictionary = BOX._picker(sheet, root)
	var picker: ACEPickerDialog = made["picker"]
	var ok: bool = _rows_taken(picker, root, script_path)
	ok = _where_it_lands(picker, root, script_path) and ok
	ok = _both_are_shown(picker, root, script_path) and ok
	ok = _the_e_box_asks_nothing(picker, root, script_path) and ok
	ok = _letters_are_kept(picker, root, script_path) and ok
	ok = _questions_and_statements(picker, root, script_path) and ok
	ok = _one_word_with_nothing_selected(picker, root, script_path) and ok
	(made["host"] as Node).free()
	root.free()
	ok = _a_thing_called_leaves() and ok
	ok = _named_missing_and_stated(false) and ok
	ok = _named_missing_and_stated(true) and ok
	ok = _described_and_joined(false) and ok
	ok = _described_and_joined(true) and ok
	ok = _a_variable_is_not_hidden() and ok
	ok = _on_a_menu() and ok
	return _in_3d() and ok


static func _box(picker: ACEPickerDialog, root: Node, script_path: String, selected: bool) -> Dictionary:
	return BOX._box(picker._registry, root, script_path, selected)


static func _rows_taken(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	for row: Array in SAID + TOLD:
		var box: Dictionary = _box(picker, root, script_path, true)
		var matched: Dictionary = (box["dock"] as EventSheetDock)._quick_match(row[0])
		pins.append([row[0], "" if matched.is_empty() else BOX._said(matched["definition"]), row[1]])
		(box["dock"] as EventSheetDock).free()
	for row: Array in SAID:
		picker.open("new_event", false, null)
		pins.append(["Add event: %s" % row[0], BOX._highlighted(picker, row[0]), row[1]])
	return SUPPORT.pins(NAME, pins)


## [events of the sheet, conditions and actions of the selected event, whether the script parses].
static func _shape(dock: EventSheetDock, uid: String) -> Array:
	for event: Variant in dock.get_current_sheet().events:
		if event is EventRow and (event as EventRow).event_uid == uid:
			return [dock.get_current_sheet().events.size(), event.conditions.size(), event.actions.size(), BOX._parses(dock)]
	return []


static func _selected_is(dock: EventSheetDock) -> Array:
	var context: Dictionary = dock._active_view().get_selected_context()
	var event: EventRow = context.get("source_resource") as EventRow
	var cell: Dictionary = context.get("span_metadata", {})
	return ["" if event == null else event.trigger_id, str(cell.get("kind", "")), int(cell.get("ace_index", -1))]


static func _where_it_lands(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var pins: Array = []
	# A condition joins the selected event, in one undo step, and its cell is selected.
	var box: Dictionary = _box(picker, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var undo: Object = UNDO.FakeEditorUndoRedoManager.new()
	dock.set_undo_redo_manager(undo)
	var uid: String = (box["event"] as EventRow).event_uid
	var before: Array = _shape(dock, uid)
	dock._quick_add("player is on the floor")
	pins.append(["a condition joins", _shape(dock, uid), [before[0], before[1] + 1, before[2], true]])
	pins.append(["and is selected", _selected_is(dock), ["OnProcess", "condition", before[1]]])
	pins.append(["in one undo step", undo._undo_stack.size(), 1])
	dock._quick_add("destroy coin")
	pins.append(["then an action goes into the same event", _shape(dock, uid), [before[0], before[1] + 1, before[2] + 1, true]])
	pins.append(["and is selected too", _selected_is(dock), ["OnProcess", "action", before[2]]])
	# A trigger the event has no room for starts a new event after it.
	dock._quick_add("player touches coin")
	var events: Array = dock.get_current_sheet().events
	pins.append(["a trigger starts a new event", _shape(dock, uid), [before[0] + 1, before[1] + 1, before[2] + 1, true]])
	pins.append(["after the selected one, and it is selected",
		[(events[-1] as EventRow).trigger_id, _selected_is(dock)[0]], ["OnBodyEntered", "OnBodyEntered"]])
	dock.free()
	# A selected event with no trigger takes it.
	var blank: Dictionary = _box(picker, root, script_path, true)
	var blank_dock: EventSheetDock = blank["dock"]
	var event: EventRow = blank_dock.get_current_sheet().events[-1]
	event.trigger_id = ""
	event.trigger_provider_id = ""
	blank_dock.setup(blank_dock.get_current_sheet())
	BOX._select(blank_dock, blank_dock.get_current_sheet().events[-1])
	var count: int = blank_dock.get_current_sheet().events.size()
	blank_dock._quick_add("player touches coin")
	event = blank_dock.get_current_sheet().events[-1]
	pins.append(["a trigger sits in an event without one",
		[blank_dock.get_current_sheet().events.size(), event.trigger_id], [count, "OnBodyEntered"]])
	blank_dock.free()
	# A statement nothing can say is not written as an action.
	var none: Dictionary = _box(picker, root, script_path, true)
	var none_dock: EventSheetDock = none["dock"]
	pins.append(["a statement is never an action",
		[none_dock._quick_add("enemy leaves shop"), (none_dock.get_current_sheet().events[-1] as EventRow).actions.size()],
		[false, 0]])
	none_dock.free()
	return SUPPORT.pins(NAME, pins)


## "coin visible" could be Show or Is Visible: both lines, each saying which it is.
static func _both_are_shown(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var box: Dictionary = _box(picker, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var said: Array = dock._author_actions.readings("coin visible").map(
		func(reading: Dictionary) -> String: return dock._author_actions.reading_said(reading["definition"]))
	var lines: Array = dock._ask_field.entries("coin visible").filter(
		func(entry: Dictionary) -> bool: return str(entry.get("kind", "")) == "add")
	var uid: String = (box["event"] as EventRow).event_uid
	var before: Array = _shape(dock, uid)
	var ok: bool = SUPPORT.pins(NAME, [
		["two readings", said, ["Action: Show", "Condition: Is Visible"]],
		["a line for each in the list", [lines.size(), str(lines[0]["text"]).ends_with("Action: Show"),
			str(lines[-1]["text"]).ends_with("Condition: Is Visible")], [2, true, true]],
		["a clear sentence has one line", dock._author_actions.readings("destroy coin"), []],
		["and a statement too", dock._author_actions.readings("player touches coin"), []],
	])
	(lines[-1]["open"] as Callable).call()
	ok = SUPPORT.pins(NAME, [["the second line adds the condition", _shape(dock, uid), [before[0], before[1] + 1, before[2], true]]]) and ok
	dock._quick_add("coin visible")
	ok = SUPPORT.pins(NAME, [["Enter adds the first and says the other",
		[_shape(dock, uid)[2], dock._status_label.text.contains("Condition: Is Visible")], [before[2] + 1, true]]]) and ok
	dock.free()
	return ok


static func _the_e_box_asks_nothing(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var box: Dictionary = _box(picker, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var ghost: RefCounted = dock._ghost_row
	ghost.open("event")
	ghost._edit.text = "on body entered"
	ghost._refresh("on body entered")
	var listed: String = ghost._list.get_item_text(0)
	ghost._apply_selected()
	var event: EventRow = dock.get_current_sheet().events[-1]
	var ok: bool = SUPPORT.pins(NAME, [
		["the line asks for nothing", listed.contains("body…"), false],
		["no field is opened", ghost._last_follow_up, {}],
		["the event is added and the script parses", [event.trigger_id, BOX._parses(dock)], ["OnBodyEntered", true]],
		["the status says what arrived", dock._status_label.text.contains("the thing that arrived"), true],
	])
	dock.free()
	return ok


static func _value_of(dock: EventSheetDock, typed: String, id: String) -> String:
	var matched: Dictionary = dock._quick_match(typed)
	return "" if matched.is_empty() else str((matched["params"] as Dictionary).get(id, ""))


static func _letters_are_kept(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var box: Dictionary = _box(picker, root, script_path, true)
	var dock: EventSheetDock = box["dock"]
	var pins: Array = [
		["quoted text", _value_of(dock, "print \"Hello!\"", "value"), "\"Hello!\""],
		["a variable", _value_of(dock, "Print MyScore", "value"), "MyScore"],
		["a variable typed in lower case is spelt as it is", _value_of(dock, "print myscore", "value"), "MyScore"],
		["a node and its member", _value_of(dock, "print $Shop/PriceLabel.text", "value"), "$Shop/PriceLabel.text"],
		["a path", _value_of(dock, "change scene res://Levels/MainMenu.tscn", "path"), "res://Levels/MainMenu.tscn"],
		["a group's name", BOX._said(dock._quick_match("collides with BigEnemy")["definition"]),
			"Core::OnOverlapWithGroup @ Hitbox group=\"BigEnemy\""],
	]
	var candidates: Array = dock._quick_match_ranked("print \"Hello!\"", 1, ACEDefinition.ACEType.ACTION)
	pins.append(["the A box", str(candidates[0]["params"].get("value", "")), "\"Hello!\""])
	dock._quick_add("print \"Hello!\"")
	pins.append(["what is written", str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
		.contains("print(\"Hello!\")"), true])
	dock.free()
	return SUPPORT.pins(NAME, pins)


## The row quick add takes for a sentence, "" for none, asked of one dock.
static func _taken(dock: EventSheetDock, typed: String) -> String:
	var matched: Dictionary = dock._quick_match(typed)
	return "" if matched.is_empty() else BOX._said(matched["definition"])


## [the rows a box opened with an add key offers for a sentence that are actions].
static func _actions_offered(dock: EventSheetDock, typed: String, prefer_type: int) -> Array:
	return dock._quick_match_ranked(typed, 5, prefer_type).filter(func(row: Dictionary) -> bool:
		return (row["definition"] as ACEDefinition).ace_type == ACEDefinition.ACEType.ACTION).map(
		func(row: Dictionary) -> String: return BOX._said(row["definition"]))


## A question and a statement never change anything, in quick add or in the boxes for an event and a condition.
static func _questions_and_statements(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var music := AudioStreamPlayer.new()
	music.name = "Music"
	root.add_child(music)
	music.owner = root
	var dock: EventSheetDock = _box(picker, root, script_path, true)["dock"]
	var pins: Array = []
	for row: Array in [
		["does the coin hide", "Core::IsVisible @ ../Coin"],
		["did player touch coin", "Core::OnBodyEntered @ ../Coin"],
		["does player touch coin", "Core::OnBodyEntered @ ../Coin"],
		["coin hidden?", "CanvasItem::signal:hidden @ ../Coin"],
		["player got hit", "Core::OnBodyEntered @ Hitbox"],
		["destroy coin?", "Core::OnRetired @ ../Coin"],
		["do the coins hide", "Core::IsVisible @ ../Coin"],
		["overlaps coin", "Core::OnBodyEntered @ ../Coin"],
		["MyScore increases", ""],
		["music stops", ""],
		["timer starts", ""],
		["print \"what?\"", "Core::Print"],
		["grab focus shop", "Control::method:grab_focus @ ../Shop"],
	]:
		pins.append([row[0], _taken(dock, row[0]), row[1]])
		pins.append(["%s: one reading" % row[0], dock._author_actions.readings(row[0]), []])
	for typed: String in ["music stops", "timer starts", "MyScore changes", "MyScore increases", "does the coin hide"]:
		for prefer_type: int in [ACEDefinition.ACEType.TRIGGER, ACEDefinition.ACEType.CONDITION]:
			pins.append(["box %d: %s" % [prefer_type, typed], _actions_offered(dock, typed, prefer_type), []])
	pins.append(["the box for an action still offers one",
		_actions_offered(dock, "music stops", ACEDefinition.ACEType.ACTION).is_empty(), false])
	dock.free()
	return SUPPORT.pins(NAME, pins)


## "start" alone, with no event selected, is the moment the Add Event window highlights, and the order is named.
static func _one_word_with_nothing_selected(picker: ACEPickerDialog, root: Node, script_path: String) -> bool:
	var dock: EventSheetDock = _box(picker, root, script_path, false)["dock"]
	var pins: Array = []
	for typed: String in ["start", "start game", "begin", "begin game"]:
		pins.append([typed, _taken(dock, typed), "Core::OnReady"])
	pins.append(["both are named", dock._author_actions.readings("start").map(func(reading: Dictionary) -> String:
		return str(reading["side"])), ["says", "tells"]])
	for row: Array in [["show", "Core::ShowNode"], ["destroy", "Core::QueueFree"], ["quit game", "Core::QuitGame"]]:
		pins.append(["no moment is highlighted: %s" % row[0], _taken(dock, row[0]), row[1]])
	pins.append(["an order with a thing is an order", _taken(dock, "destroy coin"), "Core::QueueFreeNode @ ../Coin"])
	dock.free()
	return SUPPORT.pins(NAME, pins)


## Opens a script on a scene: {dock, made, root}.
static func _open(source: String, file_name: String, root: Node, player: Node) -> Dictionary:
	var script_path: String = SUPPORT.own_path("quick_add_sentences/" + file_name)
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string(source)
	file.close()
	player.set_script(load(script_path))
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, script_path)
	sheet.external_source_path = script_path
	var made: Dictionary = BOX._picker(sheet, root)
	return {"made": made, "root": root, "path": script_path,
		"dock": _box(made["picker"], root, script_path, true)["dock"]}


static func _close(opened: Dictionary) -> void:
	(opened["dock"] as EventSheetDock).free()
	((opened["made"] as Dictionary)["host"] as Node).free()
	(opened["root"] as Node).free()


## "leaves" is what the player does to the coin, and never a node or a variable of that name.
static func _a_thing_called_leaves() -> bool:
	var root: Node = BOX._level(null)
	var leaves := Sprite2D.new()
	leaves.name = "Leaves"
	root.add_child(leaves)
	leaves.owner = root
	var opened: Dictionary = _open("extends CharacterBody2D\n\nvar leaves: int = 0\n", "leaves.gd", root, root.get_node("Player"))
	var pins: Array = []
	for row: Array in [
		["hide leaves", "Core::HideNode @ ../Leaves"],
		["show the leaves", "Core::ShowNode @ ../Leaves"],
		["destroy leaves", "Core::QueueFreeNode @ ../Leaves"],
		["add 1 to leaves", "Core::AddVar var_name=leaves"],
		["set leaves to 5", "Core::SetVar var_name=leaves"],
		["player leaves coin", "Core::OnBodyExited @ ../Coin"],
		["coin leaves", "Core::OnBodyExited @ ../Coin"],
	]:
		pins.append([row[0], _taken(opened["dock"], row[0]), row[1]])
	for typed: String in ["hide leaves", "destroy leaves"]:
		pins.append(["the box for an event: %s" % typed, _actions_offered(opened["dock"], typed,
			ACEDefinition.ACEType.TRIGGER).slice(0, 1), ["Core::HideNode @ ../Leaves" if typed.begins_with("hide") else "Core::QueueFreeNode @ ../Leaves"]])
	_close(opened)
	return SUPPORT.pins(NAME, pins)


## On a 2D and a 3D sheet: a named node is the one acted on, a thing that is not there is named and nothing is
## written, and a statement changes nothing.
static func _named_missing_and_stated(three_d: bool) -> bool:
	var root: Node = Node3D.new() if three_d else Node2D.new()
	root.name = "Level"
	var player: Node = CharacterBody3D.new() if three_d else CharacterBody2D.new()
	player.name = "Player"
	var coin: Node = Area3D.new() if three_d else Area2D.new()
	coin.name = "Coin"
	var leaves: Node = Sprite3D.new() if three_d else Sprite2D.new()
	leaves.name = "Leaves"
	# The one node of the scene that a 2D row fits on the 3D sheet.
	var shop := Button.new()
	shop.name = "Shop"
	var cooldown := Timer.new()
	cooldown.name = "Cooldown"
	for node: Node in [player, coin, leaves, shop, cooldown]:
		root.add_child(node)
		node.owner = root
	var kind: String = "3D" if three_d else "2D"
	var opened: Dictionary = _open("extends CharacterBody%s\n" % kind, "faults_%s.gd" % kind, root, player)
	var picker: ACEPickerDialog = opened["made"]["picker"]
	var path: String = opened["path"]
	var hidden: String = ".visible = false" if three_d else ".hide()"
	var pins: Array = []
	for row: Array in [
		["hide coin", "$\"../Coin\"" + hidden],
		["hide leaves", "$\"../Leaves\"" + hidden],
		["hide shop", "$\"../Shop\".hide()"],
		["hide player", "visible = false" if three_d else "hide()"],
		["start timer", "$\"../Cooldown\".start(-1)"],
		["restart level", "get_tree().reload_current_scene()"],
		["hide the box", ""],
		["show the door", ""],
		["hide cooldown", ""],
	]:
		pins.append(["%s: %s" % [kind, row[0]], BOX._written(picker, root, path, true, row[0]), row[1]])
	for row: Array in [["hide the box", NOT_HERE % "box"], ["show the door", NOT_HERE % "door"], ["hide cooldown", NOT_DONE % "Cooldown"]]:
		var dock: EventSheetDock = _box(picker, root, path, true)["dock"]
		dock._quick_add(row[0])
		pins.append(["%s: %s says why" % [kind, row[0]], _said_under(dock), row[1]])
		pins.append(["%s: %s: the A box offers nothing" % [kind, row[0]],
			_actions_offered(dock, row[0], ACEDefinition.ACEType.ACTION), []])
		dock.free()
	for typed: String in ["coin disappears", "coin spins", "leaves vanishes"]:
		var written: String = BOX._written(picker, root, path, true, typed)
		pins.append(["%s: %s changes nothing" % [kind, typed], written.contains(" = ") or written.contains(".hide()"), false])
	pins.append(["%s: coin disappears asks" % kind, BOX._written(picker, root, path, true, "coin disappears")
		.begins_with("if not ($\"../Coin\""), true])
	_close(opened)
	return SUPPORT.pins(NAME, pins)


static func _said_under(dock: EventSheetDock) -> String:
	return dock._status_label.text.trim_prefix("⚠  ")


## [what quick add writes, what it says when it writes nothing], for each [typed, written, said].
static func _answers(opened: Dictionary, kind: String, rows: Array) -> Array:
	var picker: ACEPickerDialog = opened["made"]["picker"]
	var pins: Array = []
	for row: Array in rows:
		pins.append(["%s: %s" % [kind, row[0]], BOX._written(picker, opened["root"], opened["path"], true, row[0]), row[1]])
		if not str(row[2]).is_empty():
			var dock: EventSheetDock = _box(picker, opened["root"], opened["path"], true)["dock"]
			dock._quick_add(row[0])
			pins.append(["%s: %s says why" % [kind, row[0]], _said_under(dock), row[2]])
			dock.free()
	return pins


static func _with_nodes(root: Node, nodes: Dictionary) -> Node:
	root.name = "Level"
	for called: String in nodes:
		(nodes[called] as Node).name = called
		root.add_child(nodes[called])
		(nodes[called] as Node).owner = root
	return root


## A word before a node's name only describes it, a name is typed as one word too, and a name half typed or a
## thing that is not there is said and never becomes the sheet's own node or the only one that fits.
static func _described_and_joined(three_d: bool) -> bool:
	var player: Node = CharacterBody3D.new() if three_d else CharacterBody2D.new()
	var root: Node = _with_nodes(Node3D.new() if three_d else Node2D.new(), {"Player": player,
		"Coin": Area3D.new() if three_d else Area2D.new(), "Box": Sprite3D.new() if three_d else Sprite2D.new(),
		"RedDoor": Sprite3D.new() if three_d else Sprite2D.new(), "Shop": Button.new()})
	var kind: String = "3D" if three_d else "2D"
	var opened: Dictionary = _open("extends CharacterBody%s\n" % kind, "described_%s.gd" % kind, root, player)
	var hidden: String = ".visible = false" if three_d else ".hide()"
	var shown: String = ".visible = true" if three_d else ".show()"
	var pins: Array = _answers(opened, kind, [
		["hide that box", "$\"../Box\"" + hidden, ""],
		["show that box", "$\"../Box\"" + shown, ""],
		["hide big coin", "$\"../Coin\"" + hidden, ""],
		["hide big shop", "$\"../Shop\".hide()", ""],
		["hide the reddoor", "$\"../RedDoor\"" + hidden, ""],
		["hide red", "", NOT_HERE % "red"],
		["hide coo", "", NOT_HERE % "coo"],
		["hide the quit", "", NOT_HERE % "quit"],
		["hide all enemies", "", NOT_HERE % "enemies"],
		["rotate the wheel", "", NOT_HERE % "wheel"],
		["set the banana to 5", "", NOT_HERE % "banana"],
	])
	_close(opened)
	return SUPPORT.pins(NAME, pins)


## With a variable of a node's name the node is what is hidden, and a variable alone is never hidden, changed
## or compared instead. A node something is to go to is not the one that moves.
static func _a_variable_is_not_hidden() -> bool:
	var player := CharacterBody3D.new()
	var root: Node = _with_nodes(Node3D.new(), {"Player": player, "Coin": Area3D.new(), "Spawn": Marker3D.new(),
		"Shop": Button.new(), "Icon": Sprite2D.new()})
	var opened: Dictionary = _open("extends CharacterBody3D\n\nvar coin: int = 0\nvar health: int = 0\n", "both.gd", root, player)
	var pins: Array = _answers(opened, "both", [
		["hide coin", "$\"../Coin\".visible = false", ""],
		["show coin", "$\"../Coin\".visible = true", ""],
		["add 1 to coin", "coin += 1", ""],
		["hide health", "", NOT_DONE % "health"],
		["show health", "", NOT_DONE % "health"],
		["move player to spawn", "", NO_GOAL % "to Spawn"],
		["teleport player to spawn", "", NO_GOAL % "to Spawn"],
	])
	pins.append(["the A box leads with the node", _actions_offered(opened["dock"], "hide coin",
		ACEDefinition.ACEType.ACTION)[0].contains("../Coin"), true])
	_close(opened)
	return SUPPORT.pins(NAME, pins)


## On a menu, what is said of a node whose name starts with a verb changes nothing, and a variable is not the menu.
static func _on_a_menu() -> bool:
	var menu := Control.new()
	var root: Node = _with_nodes(Control.new(), {"Menu": menu, "StartButton": Button.new(), "StopSign": TextureRect.new(),
		"PlayButton": Button.new(), "Title": Label.new()})
	var opened: Dictionary = _open("extends Control\n\nvar score: int = 0\n", "menu.gd", root, menu)
	var pins: Array = _answers(opened, "menu", [
		["hide that title", "$\"../Title\".hide()", ""],
		["hide startbutton", "$\"../StartButton\".hide()", ""],
		["hide startb", "", NOT_HERE % "startb"],
		["hide score text", "", NOT_DONE % "score"],
		["show score", "", NOT_DONE % "score"],
		["start button hides", "if not ($\"../StartButton\".visible): / pass", ""],
		["stop sign disappears", "if not ($\"../StopSign\".visible): / pass", ""],
		["play button hides", "if not ($\"../PlayButton\".visible): / pass", ""],
		["hide start button", "$\"../StartButton\".hide()", ""],
	])
	_close(opened)
	return SUPPORT.pins(NAME, pins)


## A 3D area is touched by the player as a 2D one is: no group nobody named is waited for.
static func _in_3d() -> bool:
	var root := Node3D.new()
	root.name = "Level"
	var player := CharacterBody3D.new()
	player.name = "Player"
	var coin := Area3D.new()
	coin.name = "Coin"
	for node: Node in [player, coin]:
		root.add_child(node)
		node.owner = root
	var opened: Dictionary = _open("extends CharacterBody3D\n", "player_3d.gd", root, player)
	var dock: EventSheetDock = opened["dock"]
	var pins: Array = []
	for row: Array in [
		["player touches coin", "Core::OnBodyEntered @ ../Coin"],
		["did player touch coin", "Core::OnBodyEntered @ ../Coin"],
		["player overlaps coin", "Core::OnBodyEntered @ ../Coin"],
		["player collides with coin", "Core::OnBodyEntered @ ../Coin"],
		["player stops touching coin", "Core::OnBodyExited @ ../Coin"],
	]:
		pins.append(["3D: %s" % row[0], _taken(dock, row[0]), row[1]])
		pins.append(["3D box for an event: %s" % row[0],
			BOX._said(dock._quick_match_ranked(row[0], 1, ACEDefinition.ACEType.TRIGGER)[0]["definition"]), row[1]])
	dock._quick_add("player touches coin")
	var written: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	pins.append(["what is written asks for this node, and parses",
		[written.contains("$\"../Coin\".body_entered.connect(_on_coin_body_entered)"), written.contains("if body == self:"),
			written.contains("is_in_group"), BOX._parses(dock)], [true, true, false, true]])
	_close(opened)
	return SUPPORT.pins(NAME, pins)
