@tool
class_name EventSheetGDScriptTours
extends RefCounted

# Learn GDScript by building: eight short tours, one idea each, all on one small practice game.
#
# They ride the tour window that already floats beside the sheet (EventSheets.start_tour), so Next is
# never locked behind a check and Skip always closes. Each step asks the reader to TYPE something - a
# line in the add box, a line in the GDScript panel, the lines in the practice window - and its check
# COMPILES the practice sheet and looks for the line the step writes, so it recognises the row
# however it was made (the picker, Quick add, the Ghost Row, the panel). A test pins every check
# against real rows with no window.
#
# A tour has five steps. The first names a folder for the practice game (a script and a scene, in
# res://practice_game/ unless the reader says otherwise) and writes it only when the reader presses
# Start, never over a file that is already there; the last opens that script, read only, in Godot's
# script editor, and offers to delete the game again. The steps between teach one idea each by
# asking the reader to type, in a sheet of their own that is that script, so their own sheets are
# never typed into. Every step names the idea it teaches, the words to search for and Godot's page.

## The game every tour works on: a small body that falls, a jump speed and a score.
const PRACTICE_SOURCE := "extends CharacterBody2D\n\nvar score: int = 0\nvar jump_speed: float = 300.0\nvar gravity: float = 900.0\n\n\nfunc _physics_process(delta: float) -> void:\n\tif not is_on_floor():\n\t\tvelocity.y += gravity * delta\n\tmove_and_slide()\n"


## Where the practice game goes unless the reader names another folder.
const DEFAULT_FOLDER := "res://practice_game"

## The two kinds of step that are not about an idea: the first (where the game goes) and the last (read it).
const KIND_FOLDER := "folder"
const KIND_SCRIPT := "script"


## The eight tours: {id, title, idea, blurb}, in the order the list shows them.
static func tours() -> Array[Dictionary]:
	return [
		{"id": "variables", "title": EventSheetL10n.translate("Variables"), "idea": "variable",
			"blurb": EventSheetL10n.translate("Make speed and score; read and change them. var, types, =, +=.")},
		{"id": "if_else", "title": EventSheetL10n.translate("If and else"), "idea": "if_statement",
			"blurb": EventSheetL10n.translate("Jump only on the floor. if, else, and, not.")},
		{"id": "loops", "title": EventSheetL10n.translate("Loops"), "idea": "for_loop",
			"blurb": EventSheetL10n.translate("Count, flash every enemy, keep going while. for, range, while.")},
		{"id": "functions", "title": EventSheetL10n.translate("Functions"), "idea": "function",
			"blurb": EventSheetL10n.translate("Put the hurt code in take_damage(amount). func, parameters, calls.")},
		{"id": "signals", "title": EventSheetL10n.translate("Signals"), "idea": "signal_declaration",
			"blurb": EventSheetL10n.translate("A coin says it was picked; something listens. signal, emit, connect.")},
		{"id": "waiting", "title": EventSheetL10n.translate("Waiting"), "idea": "await",
			"blurb": EventSheetL10n.translate("Flash for 0.2 s, then back. await, timers.")},
		{"id": "choosing", "title": EventSheetL10n.translate("Choosing by value"), "idea": "match_statement",
			"blurb": EventSheetL10n.translate("An enemy that idles, chases or flees. enum, match.")},
		{"id": "own_class", "title": EventSheetL10n.translate("Your own class"), "idea": "class_declaration",
			"blurb": EventSheetL10n.translate("A typed Coin with its own value. class_name, @export, typed variables.")},
	]


static func tour(id: String) -> Dictionary:
	for entry: Dictionary in tours():
		if str(entry["id"]) == id:
			return entry
	return {}


## The unsaved sheet a tour works on: the practice game, read the way a hand-written script is.
static func practice_sheet() -> EventSheetResource:
	return EventSheetGDScriptImporter.new().import_external_source(PRACTICE_SOURCE, true, "")


## One step. code is what to type (shown in a box, never filled in for the reader), found the
## words after the tick when the check passes, idea the idea's id for the name, the words to search
## for and the docs link; snippets are the lines the compiled sheet must hold.
static func _step(title: String, body: String, task: String, code: String, found: String, idea: String, snippets: Array) -> Dictionary:
	return {
		"title": title,
		"body": body,
		"task": task,
		"code": code,
		"found": found,
		"idea": idea,
		"snippets": snippets,
		"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, snippets),
	}


## The five steps of one tour: where the practice game goes, the three that teach the idea, and the
## one that reads the result as a script. Each carries the tour's own title so the window says which
## tour it is on.
static func steps(id: String) -> Array[Dictionary]:
	var chosen: Dictionary = tour(id)
	var built: Array[Dictionary] = []
	if chosen.is_empty():
		return built
	built.append({
		"kind": KIND_FOLDER,
		"title": EventSheetL10n.translate("Your practice game"),
		"body": EventSheetL10n.translate("Every tour builds on one small game: a script and a scene in a folder of your project. Nothing is written until you press Start, nothing that is already there is replaced, and at the end you can delete it again."),
		"task": EventSheetL10n.translate("Pick the folder for the practice game, then press Start."),
		"code": "", "found": "", "idea": "", "snippets": [], "check": Callable(),
	})
	for step: Dictionary in _steps_for(id):
		step["kind"] = ""
		built.append(step)
	built.append({
		"kind": KIND_SCRIPT,
		"title": EventSheetL10n.translate("Read it as a script"),
		"body": EventSheetL10n.translate("What you built is a plain script. Godot's script editor shows the same game as one file. It opens read only here, so you can look and nothing changes."),
		"task": EventSheetL10n.translate("Press Open the script and read what your events wrote."),
		"code": "", "found": EventSheetL10n.translate("your practice game, as a script."), "idea": str(chosen["idea"]), "snippets": [], "check": Callable(),
	})
	for step: Dictionary in built:
		step["tour"] = "%s: %s" % [EventSheetL10n.translate("Learn GDScript by building"), str(chosen["title"])]
	return built


## Whether a folder is somewhere the practice game may go: a folder of the project (or of user://),
## named, not outside it and not inside the plugin's own folders. "" when it is, else the reason.
static func folder_problem(folder: String) -> String:
	var clean: String = folder.strip_edges().rstrip("/")
	if not (clean.begins_with("res://") or clean.begins_with("user://")):
		return EventSheetL10n.translate("The folder has to start with res:// (a folder of this project).")
	var inside: String = clean.trim_prefix("res://").trim_prefix("user://")
	if inside.is_empty():
		return EventSheetL10n.translate("Name a folder, such as res://practice_game.")
	if ".." in inside or inside.begins_with("addons") or inside.begins_with(".godot"):
		return EventSheetL10n.translate("That folder is not somewhere the practice game can go.")
	return ""


## The scene that goes with the practice script: the body that falls, with the script on it.
static func scene_source(script_path: String) -> String:
	return "[gd_scene load_steps=2 format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"1_practice\"]\n\n[node name=\"Player\" type=\"CharacterBody2D\"]\nscript = ExtResource(\"1_practice\")\n" % script_path


## A path in `folder` for `name` that nothing is at yet: the name itself, else name_2, name_3...
static func _free_path(folder: String, name: String) -> String:
	var stem: String = name.get_basename()
	var extension: String = name.get_extension()
	var path: String = "%s/%s" % [folder, name]
	var number: int = 2
	while FileAccess.file_exists(path):
		path = "%s/%s_%d.%s" % [folder, stem, number, extension]
		number += 1
	return path


## Writes the practice game into `folder` and says where: {ok, script_path, scene_path, paths, said}.
## Only ever makes new files: a name that is taken is skipped for the next free one, so nothing the
## reader already has is touched.
static func write_game(folder: String) -> Dictionary:
	var problem: String = folder_problem(folder)
	if not problem.is_empty():
		return {"ok": false, "said": problem, "paths": PackedStringArray()}
	var clean: String = folder.strip_edges().rstrip("/")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(clean)) != OK:
		return {"ok": false, "said": EventSheetL10n.translate("That folder could not be made."), "paths": PackedStringArray()}
	var script_path: String = _free_path(clean, "player.gd")
	var scene_path: String = _free_path(clean, "practice_game.tscn")
	var written: PackedStringArray = PackedStringArray()
	for pair: Array in [[script_path, PRACTICE_SOURCE], [scene_path, scene_source(script_path)]]:
		var file: FileAccess = FileAccess.open(str(pair[0]), FileAccess.WRITE)
		if file == null:
			return {"ok": false, "said": EventSheetL10n.translate("The practice game could not be written there."), "paths": written}
		file.store_string(str(pair[1]))
		file.close()
		written.append(str(pair[0]))
	return {"ok": true, "script_path": script_path, "scene_path": scene_path, "paths": written, "said": ""}


## Takes the files a tour wrote away again, with the sidecars Godot made for them, and the folder if
## that leaves it empty. Only the paths it is handed; returns how many files went.
static func remove_game(paths: PackedStringArray) -> int:
	var gone: int = 0
	var folders: Dictionary = {}
	for path: String in paths:
		folders[path.get_base_dir()] = true
		for suffix: String in ["", ".uid", ".import"]:
			if FileAccess.file_exists(path + suffix) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix)) == OK and suffix.is_empty():
				gone += 1
	for folder: String in folders:
		var directory: DirAccess = DirAccess.open(folder)
		if directory != null and directory.get_files().is_empty() and directory.get_directories().is_empty():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	return gone


static func _steps_for(id: String) -> Array[Dictionary]:
	match id:
		"variables":
			return [
				_step(EventSheetL10n.translate("Make a variable"), EventSheetL10n.translate("A variable is a name for a value your game remembers. The type says what kind of value: a whole number, a decimal number, text."),
					EventSheetL10n.translate("Add > Variable: name it speed, make it a decimal number (float) that starts at 200."),
					"var speed: float = 200.0", EventSheetL10n.translate("a variable with a type, speed."), "variable", ["var speed: float = 200"]),
				_step(EventSheetL10n.translate("Change it"), EventSheetL10n.translate("+= adds to what the variable holds now. The line reads: take speed, add 50, keep the result."),
					EventSheetL10n.translate("Select an event (or add one with On physics process) and add the action line below. Type it in the add box, or in the GDScript panel."),
					"speed += 50", EventSheetL10n.translate("speed += 50, an assignment."), "assignment", ["speed += 50"]),
				_step(EventSheetL10n.translate("Use it in another"), EventSheetL10n.translate("A value can be worked out from other values. Here the score becomes twice the speed, kept as a whole number."),
					EventSheetL10n.translate("Add this action under the same event."),
					"score = int(speed) * 2", EventSheetL10n.translate("score set from speed."), "assignment", ["score = int(speed) * 2"]),
			]
		"if_else":
			return [
				_step(EventSheetL10n.translate("Two conditions"), EventSheetL10n.translate("An event whose conditions hold runs its actions; in GDScript that is an if statement. Conditions on one event are joined by and: all of them must be true."),
					EventSheetL10n.translate("Add an event with the first condition (press C on a selected event and type it), then add the second condition to the same event."),
					"is_on_floor()\nInput.is_action_just_pressed(\"jump\")", EventSheetL10n.translate("two conditions joined by and."), "if_statement",
					["if is_on_floor() and Input.is_action_just_pressed(\"jump\"):"]),
				_step(EventSheetL10n.translate("What it does"), EventSheetL10n.translate("The lines under the if run only when both conditions held."),
					EventSheetL10n.translate("Add this action to the event."),
					"velocity.y = -jump_speed", EventSheetL10n.translate("the jump line inside the if."), "assignment", ["velocity.y = -jump_speed"]),
				_step(EventSheetL10n.translate("Otherwise"), EventSheetL10n.translate("Else runs when the conditions did not hold. Right-click the event and pick Add 'Else', then give it an action."),
					EventSheetL10n.translate("Add an Else under the event with this action."),
					"velocity.y = 0.0", EventSheetL10n.translate("an else branch."), "else_branch", ["else:", "velocity.y = 0.0"]),
			]
		"loops":
			return [
				_step(EventSheetL10n.translate("Count with for"), EventSheetL10n.translate("A for loop runs its lines once for each value in a range: range(3) is 0, 1, 2."),
					EventSheetL10n.translate("Add this loop to an event (an action of Repeat, or lines in the GDScript panel)."),
					"for i in range(3):\n\tprint(i)", EventSheetL10n.translate("a for loop over a range."), "for_loop", ["for i in range(3):", "print(i)"]),
				_step(EventSheetL10n.translate("Every item"), EventSheetL10n.translate("The same loop can walk a group of nodes: do something to every enemy."),
					EventSheetL10n.translate("Add this loop to an event."),
					"for enemy in get_tree().get_nodes_in_group(\"enemies\"):\n\tenemy.modulate = Color.RED", EventSheetL10n.translate("a for loop over a group."), "for_loop",
					["for enemy in get_tree().get_nodes_in_group(\"enemies\"):", "enemy.modulate = Color.RED"]),
				_step(EventSheetL10n.translate("Keep going while"), EventSheetL10n.translate("A while loop repeats as long as its condition holds. Make sure something inside changes it, or it never ends."),
					EventSheetL10n.translate("Add this loop to an event."),
					"while speed > 0.0:\n\tspeed -= 50.0", EventSheetL10n.translate("a while loop."), "while_loop", ["while speed > 0.0:", "speed -= 50.0"]),
			]
		"functions":
			return [
				_step(EventSheetL10n.translate("A function"), EventSheetL10n.translate("A function is a named piece of code you can run from many places. Its parameters are the values you hand it."),
					EventSheetL10n.translate("Add > Function: name it take_damage with one whole-number parameter, amount."),
					"func take_damage(amount: int) -> void:", EventSheetL10n.translate("a function with a parameter."), "function", ["func take_damage(amount: int)"]),
				_step(EventSheetL10n.translate("What it does"), EventSheetL10n.translate("The lines inside run each time the function is called, with amount holding the value that was passed."),
					EventSheetL10n.translate("Put this action inside take_damage."),
					"score -= amount", EventSheetL10n.translate("the body of take_damage."), "assignment", ["score -= amount"]),
				_step(EventSheetL10n.translate("Call it"), EventSheetL10n.translate("Calling a function runs it with the values you give."),
					EventSheetL10n.translate("Add this action to an event."),
					"take_damage(5)", EventSheetL10n.translate("a call to take_damage."), "function", ["take_damage(5)"]),
			]
		"signals":
			return [
				_step(EventSheetL10n.translate("A signal"), EventSheetL10n.translate("A signal is a message an object can send. It says something happened and does not care who listens."),
					EventSheetL10n.translate("Add > Declare > Signal: name it picked_up."),
					"signal picked_up", EventSheetL10n.translate("a signal declaration."), "signal_declaration", ["signal picked_up"]),
				_step(EventSheetL10n.translate("Send it"), EventSheetL10n.translate("emit sends the message. Everything connected to it runs."),
					EventSheetL10n.translate("Add this action to an event."),
					"picked_up.emit()", EventSheetL10n.translate("the signal emitted."), "signal_declaration", ["picked_up.emit()"]),
				_step(EventSheetL10n.translate("Listen"), EventSheetL10n.translate("connect says which function runs when the signal is sent."),
					EventSheetL10n.translate("Add this action to an On ready event, and give the sheet a function called _on_picked_up."),
					"picked_up.connect(_on_picked_up)", EventSheetL10n.translate("a connection to a function."), "signal_handler", ["picked_up.connect("]),
			]
		"waiting":
			return [
				_step(EventSheetL10n.translate("Change something"), EventSheetL10n.translate("Start with a change you want to be brief: turn the body red."),
					EventSheetL10n.translate("Add this action to an event."),
					"modulate = Color.RED", EventSheetL10n.translate("modulate set to red."), "assignment", ["modulate = Color.RED"]),
				_step(EventSheetL10n.translate("Wait"), EventSheetL10n.translate("await pauses this event until the thing after it finishes. A timer that runs for 0.2 seconds finishes after 0.2 seconds; the game keeps running."),
					EventSheetL10n.translate("Add this action right after it."),
					"await get_tree().create_timer(0.2).timeout", EventSheetL10n.translate("an await on a timer."), "await", ["await get_tree().create_timer(0.2).timeout"]),
				_step(EventSheetL10n.translate("Change it back"), EventSheetL10n.translate("The lines after an await run when the wait is over."),
					EventSheetL10n.translate("Add this action after the wait."),
					"modulate = Color.WHITE", EventSheetL10n.translate("modulate set back after the wait."), "assignment", ["modulate = Color.WHITE"]),
			]
		"choosing":
			return [
				_step(EventSheetL10n.translate("A group of words"), EventSheetL10n.translate("An enum is a short list of names that stand for numbers, so code can say State.CHASE instead of 1."),
					EventSheetL10n.translate("Add > Declare > Enum: name it State with the values IDLE, CHASE and FLEE."),
					"enum State { IDLE, CHASE, FLEE }", EventSheetL10n.translate("an enum."), "enum", ["enum State"]),
				_step(EventSheetL10n.translate("Remember one"), EventSheetL10n.translate("A variable typed with the enum can only hold one of its names."),
					EventSheetL10n.translate("Add a variable named state of type State that starts as State.IDLE."),
					"var state: State = State.IDLE", EventSheetL10n.translate("a variable typed with the enum."), "variable", ["var state: State"]),
				_step(EventSheetL10n.translate("Pick by value"), EventSheetL10n.translate("match looks at one value and runs the branch that fits it."),
					EventSheetL10n.translate("Add a match on state to an event, with a branch for State.CHASE."),
					"match state:\n\tState.CHASE:\n\t\tvelocity.x = 120.0", EventSheetL10n.translate("a match on state."), "match_statement", ["match state:", "State.CHASE:"]),
			]
		"own_class":
			return [
				_step(EventSheetL10n.translate("Name the class"), EventSheetL10n.translate("class_name gives your script a name the rest of your project can use as a type."),
					EventSheetL10n.translate("Click the class name at the top of the sheet and set it to Coin."),
					"class_name Coin", EventSheetL10n.translate("a class name."), "class_declaration", ["class_name Coin"]),
				_step(EventSheetL10n.translate("A value you can set"), EventSheetL10n.translate("@export puts a variable in the Inspector, so each coin can have its own value."),
					EventSheetL10n.translate("Add a variable named value, a whole number that starts at 1, and tick Export."),
					"@export var value: int = 1", EventSheetL10n.translate("an exported, typed variable."), "export_variable", ["@export var value: int = 1"]),
				_step(EventSheetL10n.translate("A function that returns"), EventSheetL10n.translate("A function can hand a value back. -> int says what type it hands back."),
					EventSheetL10n.translate("Add a function collect that returns value."),
					"func collect() -> int:\n\treturn value", EventSheetL10n.translate("a function that returns a value."), "function", ["func collect() -> int:", "return value"]),
			]
	return []


## True when the sheet's compiled GDScript holds every one of the snippets - the lines a step's rows
## write, however the reader made them.
static func _writes(sheet: EventSheetResource, snippets: Array) -> bool:
	if sheet == null:
		return false
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	for snippet: Variant in snippets:
		if not output.contains(str(snippet)):
			return false
	return true
