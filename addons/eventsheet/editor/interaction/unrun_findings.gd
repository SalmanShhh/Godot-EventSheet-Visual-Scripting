# Godot EventSheets - three mistakes read from the file itself: code that runs at the wrong time or never, and a
# sound nobody hears.
#
#   a touch handler nothing calls   `_on_body_entered` in a script whose class has no `body_entered` signal, that
#                                   no scene wires and no line connects. It compiles, it loads, and it never runs.
#   a body moved every frame        a CharacterBody moved from `_process`: Move And Slide runs out of step with
#                                   physics, and a change of position goes straight through walls.
#   a sound cut off                 Play Sound puts its player on this node, so a Queue Free in the same event
#                                   takes the sound with it at the end of the frame.
#
# EVIDENCE, NOT SUSPICION. A handler is left alone when anything could call it: its name anywhere else in the
# file, a connection in a scene, a node wearing the script that has the signal, or another script that names it.
# A position that is set once (a teleport, a wrap, a grid step) is not movement and is left alone.
#
# PURE + STATIC, and loaded by path so the first open of the editor does not compile it.
@tool
extends RefCounted

## A finding's kind that only this file makes.
const KIND_SOUND_FREED := "sound-freed-with-its-node"

## The rows that put a throwaway player on the node they run on.
const SOUND_ROWS: PackedStringArray = ["PlaySound", "PlaySoundAt", "PlaySoundWithCaption"]

## The signals a touch is answered by.
const TOUCH_SIGNALS: PackedStringArray = [
	"body_entered", "body_exited", "area_entered", "area_exited",
	"body_shape_entered", "body_shape_exited", "area_shape_entered", "area_shape_exited",
]

## What a script calls a finding can be read from the text, before the script is opened as a sheet.
static var _handler_regex: RegEx = null
static var _step_regex: RegEx = null
static var _slide_regex: RegEx = null
static var _quoted_regex: RegEx = null

## How many project files the question "does anything outside call it" has read, for the tests: asked again with
## nothing changed on disk, it reads none.
static var files_read: int = 0


## The three rules over a sheet already read (`walk` and `rows` are the mistake checks' own).
static func findings(sheet: EventSheetResource, own_path: String, walk: Dictionary,
		rows: Array[Dictionary]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	_dead_touch_handlers(sheet, own_path, walk, found)
	_bodies_moved_every_frame(sheet, walk, rows, found)
	_sounds_cut_off(sheet, rows, found)
	return found


## Whether a script's own text holds the shape any of the rules reads, for the Doctor's choice of what to open.
static func worth_reading(source: String) -> bool:
	if source.contains("func _on_body_") or source.contains("func _on_area_"):
		return true
	if source.contains("var __sfx_") and source.contains("queue_free()"):
		return true
	return source.contains("func _process(") and source.contains("extends CharacterBody") \
		and (source.contains("move_and_") or source.contains("position") or source.contains("translate("))


# -- A touch handler nothing calls ------------------------------------------------------------------------


## A block of code holding such a handler wears the quiet amber state like any other row. Asked by the canvas.
static func stamp_block(builder: Object, row_data: EventRowData, block: RawCodeRow) -> void:
	var family: String = EventSheetViewportRowBuilder.FINDINGS_MISTAKES
	var about: Array[Dictionary] = []
	for finding: Dictionary in builder.call("_sheet_findings", family):
		if str(finding.get("anchor", "")) == EventSheetMistakeFindings.ANCHOR_BLOCK and is_same(finding.get("block"), block):
			about.append(finding)
	if row_data != null and not about.is_empty():
		builder.call("_stamp_attention", row_data, builder.call("_tagged", family, about))


static func _dead_touch_handlers(sheet: EventSheetResource, own_path: String, walk: Dictionary,
		found: Array[Dictionary]) -> void:
	var host: String = str(walk.get("host_class", ""))
	if bool(walk.get("behavior", false)) or not ClassDB.class_exists(host):
		return
	for handler: Dictionary in _handlers(sheet, walk):
		var signal_name: String = handler["signal"]
		if ClassDB.class_has_signal(host, signal_name) or (walk["signals"] as Dictionary).has(signal_name):
			continue
		var function_name: String = "_on_" + signal_name
		if _named_in_file(function_name, own_path, walk) or _wired_from_outside(own_path, signal_name, function_name):
			continue
		var area: String = "Area3D" if host.ends_with("3D") else "Area2D"
		var sentence: String = EventSheetL10n.agree_article(EventSheetL10n.translate("This never runs: a %s has no %s signal and nothing connects one to it, so add an %s child to the node and connect that signal of the child here.") % [
			host, signal_name, area], host)
		var finding: Dictionary = EventSheetMistakeFindings._finding(EventSheetMistakeFindings.KIND_DEAD_TOUCH_HANDLER,
			"warning", handler.get("event") as EventRow, function_name, sentence, "", "", {}, {})
		if handler.has("block"):
			finding["anchor"] = EventSheetMistakeFindings.ANCHOR_BLOCK
			finding["block"] = handler["block"]
		found.append(finding)


## Every touch handler the file has, however it is held: an event with a touch trigger on the node itself, a
## function of the sheet, or a function inside a block of code. {"signal", "event"} or {"signal", "block"}.
static func _handlers(sheet: EventSheetResource, walk: Dictionary) -> Array[Dictionary]:
	var handlers: Array[Dictionary] = []
	var seen: Dictionary = {}
	for event_info: Dictionary in walk["events"]:
		var event_row: EventRow = event_info["event"] as EventRow
		if event_row.trigger_id.is_empty() or event_row.has_meta("__scene_connected") \
				or event_row.has_meta("__source_connect_line"):
			continue
		var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(event_row)
		var signal_name: String = str(signature.get("signal_name", ""))
		if not TOUCH_SIGNALS.has(signal_name) or not str(signature.get("source_path", "")).is_empty() \
				or str(signature.get("function_name", "")) != "_on_" + signal_name or seen.has(signal_name):
			continue
		seen[signal_name] = true
		handlers.append({"signal": signal_name, "event": event_row})
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function == null or not event_function.function_name.begins_with("_on_"):
			continue
		var signal_name: String = event_function.function_name.substr(4)
		var body: Array = event_function.events if not event_function.events.is_empty() else event_function.rows
		if TOUCH_SIGNALS.has(signal_name) and not seen.has(signal_name) and not body.is_empty() and body[0] is EventRow:
			seen[signal_name] = true
			handlers.append({"signal": signal_name, "event": body[0]})
	_handlers_in_blocks(sheet.events, seen, handlers)
	return handlers


static func _handlers_in_blocks(items: Array, seen: Dictionary, handlers: Array[Dictionary]) -> void:
	for item: Variant in items:
		if item is EventGroup:
			_handlers_in_blocks(EventSheetGroupFacts.children(item as EventGroup), seen, handlers)
		elif item is RawCodeRow and (item as RawCodeRow).code.contains("func _on_"):
			if _handler_regex == null:
				_handler_regex = RegEx.create_from_string("(?m)^func _on_(?<signal>[a-z_]+)\\(")
			for hit: RegExMatch in _handler_regex.search_all((item as RawCodeRow).code):
				var signal_name: String = hit.get_string("signal")
				if TOUCH_SIGNALS.has(signal_name) and not seen.has(signal_name):
					seen[signal_name] = true
					handlers.append({"signal": signal_name, "block": item})


## True when the script says the name anywhere besides declaring it: a connect, a Callable, a call.
static func _named_in_file(function_name: String, own_path: String, walk: Dictionary) -> bool:
	var pieces: PackedStringArray = PackedStringArray([str(walk.get("text", ""))])
	pieces.append_array(PackedStringArray(walk["verbatim"] as Array))
	for event_info: Dictionary in walk["events"]:
		var event_row: EventRow = event_info["event"] as EventRow
		pieces.append(str(event_row.get_meta("__source_connect_line", "")))
	if not own_path.is_empty() and FileAccess.file_exists(own_path):
		pieces.append(FileAccess.get_file_as_string(own_path))
	# A name put together while the game runs (`"_on_" + sig`, `"_on_%s" % sig`) may be this one.
	var mention: RegEx = RegEx.create_from_string("(?<!func )(?<![\\w])%s(?![\\w])|[\"']_on_(?:[\"']\\s*\\+|%%s)" % function_name)
	return mention.search(EventSheetMistakeFindings.strip_comments("\n".join(pieces))) != null


## True when something outside the file can call it, or when that cannot be told yet.
static func _wired_from_outside(own_path: String, signal_name: String, function_name: String) -> bool:
	if not own_path.begins_with("res://"):
		return false
	var withheld: int = EventSheetSceneConnections.withheld_count
	var scenes: PackedStringArray = EventSheetSceneReplication.scenes_using(own_path)
	var wired: bool = EventSheetSceneConnections.for_script(own_path).has(function_name)
	if withheld != EventSheetSceneConnections.withheld_count:
		return true
	if wired:
		return true
	for scene_path: String in scenes:
		for entry: Variant in EventSheetSceneConnections.nodes_of_scene(scene_path):
			var node: Dictionary = entry
			if str(node.get("script_path", "")) != own_path:
				continue
			var node_class: String = str(node.get("type", ""))
			if node_class.is_empty() or (ClassDB.class_exists(node_class) and ClassDB.class_has_signal(node_class, signal_name)):
				return true
	# The two that read the project's files are answered once and kept until the filesystem changes: the canvas asks
	# again on every edit.
	var held: Dictionary = EventSheetMistakeFindings.held_outside
	var key: String = "%s|%s" % [own_path, function_name]
	if not held.has(key):
		held[key] = _wired_by_a_holding_scene(scenes, function_name) or _named_by_another_script(own_path, function_name)
	return held[key]


## A scene that instances one of the script's scenes can wire the handler from outside it.
static func _wired_by_a_holding_scene(scenes: PackedStringArray, function_name: String) -> bool:
	if scenes.is_empty():
		return false
	var held: Dictionary = {}
	for scene_path: String in scenes:
		held[scene_path] = true
	var method: String = "method=\"%s\"" % function_name
	var grew: bool = true
	while grew:
		grew = false
		for scene_path: String in EventSheetSceneConnections.scene_paths():
			if held.has(scene_path):
				continue
			var text: String = FileAccess.get_file_as_string(scene_path)
			files_read += 1
			for inner: Variant in held.keys():
				if text.contains("path=\"%s\"" % str(inner)):
					if text.contains(method):
						return true
					held[scene_path] = true
					grew = true
					break
	return false


## Another script that connects or calls it on something other than itself (`player._on_body_entered`,
## `get_parent()._on_body_entered`, `Callable(player, "_on_body_entered")`, `call_group("players", "_on_body_entered")`),
## or one built on this script, which may connect what it inherits.
static func _named_by_another_script(own_path: String, function_name: String) -> bool:
	var class_line: RegEx = RegEx.create_from_string("(?m)^class_name\\s+(?<name>\\w+)")
	var own_class: RegExMatch = class_line.search(FileAccess.get_file_as_string(own_path))
	var built_on: PackedStringArray = PackedStringArray(["extends \"%s\"" % own_path])
	if own_class != null:
		built_on.append("extends %s" % own_class.get_string("name"))
	# The other script speaking of its own handler, taken out before the name is looked for.
	var of_itself: RegEx = RegEx.create_from_string("(?<![\\w.)\\]\"'])(?:self\\.)?(?:call|callv|call_deferred|has_method)\\(\\s*&?[\"']%s[\"']|\\bCallable\\(\\s*self\\s*,\\s*&?[\"'](?:%s[\"']|_on_)|(?<!\\.)\\b(?:self|super)\\.%s\\b" % [function_name, function_name, function_name])
	var named: RegEx = RegEx.create_from_string("\\.%s(?!\\w)|\\b(?:Callable|call|callv|call_deferred|call_group|call_group_flags|connect|has_method|rpc|rpc_id)\\([\\s\\S]{0,200}?[\"'](?:%s[\"']|_on_(?:[\"']\\s*\\+|%%s))" % [function_name, function_name])
	for script_path: String in preload("res://addons/eventforge/project_files.gd").all_scripts():
		if script_path == own_path:
			continue
		var source: String = FileAccess.get_file_as_string(script_path)
		files_read += 1
		for words: String in built_on:
			if source.contains(words):
				return true
		if (source.contains(function_name) or source.contains("\"_on_\"") or source.contains("\"_on_%s")) \
				and named.search(of_itself.sub(EventSheetMistakeFindings.strip_comments(source), "", true)) != null:
			return true
	return false


# -- A written path that reaches no node -----------------------------------------------------------------


## The paths the plain `$A/B` reading leaves alone: a quoted one (`$"../Coin"`, `get_node("../Coin")`) and the
## node a trigger connects to in `_ready`. Judged against the whole scene, so a sibling is found where it is now.
## Said with no guess at a replacement. A path that climbs out of the scene, or into an instanced or inherited
## one, is not judged.
static func missing_written_paths(walk: Dictionary, rows: Array[Dictionary], scene: Dictionary,
		remembered: PackedStringArray, found: Array[Dictionary]) -> void:
	var asked: Array[Dictionary] = []
	# Joined only when a path is missing: a sheet of thousands of rows is not glued together on every ask.
	var lines: PackedStringArray = PackedStringArray()
	for context: Dictionary in rows:
		lines.append(str(context["line"]))
		for path: String in quoted_paths(str(context["line"])):
			asked.append({"path": path, "context": context, "event": context["event"]})
	for event_info: Dictionary in walk["events"]:
		var event_row: EventRow = event_info["event"] as EventRow
		if event_row.has_meta("__scene_connected"):
			continue
		# A connect line read from the file says how the node was reached: a variable or an engine object
		# (`tree.process_frame`) is no path. A trigger placed on the sheet connects to the path it names.
		var line: String = str(event_row.get_meta("__source_connect_line", ""))
		var sources: PackedStringArray = quoted_paths(line)
		for reference: String in EventSheetMistakeFindings.node_references_in(line):
			if reference.begins_with("$"):
				sources.append(reference.substr(1))
		var named: String = event_row.trigger_source_path.strip_edges()
		# Anything read from a file carries a note of how it was written; only a row placed here has none.
		if not named.is_empty() and not named.begins_with("@") and not named.contains(":") \
				and not Array(event_row.get_meta_list()).any(func(meta: StringName) -> bool: return str(meta).begins_with("__")):
			sources.append(named)
		for source: String in sources:
			lines.append(line)
			asked.append({"path": source, "context": {}, "event": event_row})
	for entry: Variant in walk["variable_rows"]:
		var variable: LocalVariable = (entry as Dictionary)["variable"] as LocalVariable
		if variable == null:
			continue
		var written: String = str((entry as Dictionary)["text"])
		lines.append(written)
		# Only an @onready looks the node up once it is in the scene; no other reading judges what it reaches.
		if variable.onready:
			for path: String in quoted_paths(written) + EventSheetMistakeFindings.node_references_in(_without_long_texts(written)):
				asked.append({"path": path, "variable": variable, "event": null, "context": {"lane": "variable"}})
	lines.append_array(PackedStringArray(walk["verbatim"] as Array))
	var seen: Dictionary = {}
	for entry: Dictionary in asked:
		var path: String = entry["path"]
		var event_row: EventRow = entry["event"] as EventRow
		var variable: LocalVariable = entry.get("variable") as LocalVariable
		if seen.has(path) or remembered.has(EventSheetMistakeFindings.memory_key(EventSheetMistakeFindings.KIND_MISSING_NODE, path)) \
				or not (scene["tables"] as Array).all(func(table: Dictionary) -> bool: return _reaches_nothing(table, path.trim_prefix("$"))) \
				or EventSheetMistakeFindings._asked_about_first("\n".join(lines), path.trim_prefix("$")) \
				or _named_at_run_time("\n".join(lines), path.trim_prefix("$")):
			continue
		seen[path] = true
		var sentence: String = EventSheetL10n.translate("There is no node %s in %s. Godot prints \"Node not found\" and hands back nothing, so the next line that uses it stops. Fine if it is spawned at run time.") % [
			path, str((scene["scenes"] as Array)[0]).get_file()]
		var finding: Dictionary = EventSheetMistakeFindings._finding(EventSheetMistakeFindings.KIND_MISSING_NODE, "warning", event_row,
			path, sentence, EventSheetMistakeFindings.FIX_RUN_TIME, EventSheetL10n.translate("It is spawned at run time"),
			entry["context"], {})
		if variable != null:
			finding.merge({"anchor": EventSheetMistakeFindings.ANCHOR_VARIABLE, "subject": variable.name.strip_edges(), "path": path}, true)
		found.append(finding)


## True when the script writes one of the path's names in quotes anywhere but in a path (`n.name = "New Coin"`): it
## makes, copies or renames the node itself.
static func _named_at_run_time(text: String, path: String) -> bool:
	for step: String in path.trim_prefix("%").split("/", false):
		if step == ".." or step == "." or not text.contains(step):
			continue
		var written: RegEx = RegEx.create_from_string("(?<![$%%^])(?<!get_node\\()(?<!get_node\\(\\s)([\"'])\\Q%s\\E\\1" % step)
		if written.search(text) != null:
			return true
	return false


## A line without the texts written over several lines between triple quotes: what they say is not code.
static func _without_long_texts(line: String) -> String:
	if not line.contains("\"\"\"") and not line.contains("'''"):
		return line
	return RegEx.create_from_string("\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''").sub(line, "\"\"", true)


## The literal paths a line quotes after `$` or inside `get_node(...)`, on the script's own node.
static func quoted_paths(line: String) -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	if not (line.contains("$\"") or line.contains("get_node(")):
		return paths
	if _quoted_regex == null:
		# Strings and comments are matched first, so a `$"` inside one is never read as a path.
		_quoted_regex = RegEx.create_from_string("(?<![\\w.\"'])(?:\\$\"(?<dollar>[^\"\\n]+)\"|(?:self\\.)?get_node\\(\\s*\"(?<called>[^\"\\n]+)\"\\s*\\))|\"(?:\\\\.|[^\"\\\\\\n])*\"|#[^\\n]*")
	for hit: RegExMatch in _quoted_regex.search_all(_without_long_texts(line)):
		var path: String = hit.get_string("dollar") + hit.get_string("called")
		if path.is_empty() or path.begins_with("/") or path.contains(":"):
			continue
		# A plain `get_node("A/B")` is the other reading's.
		if not hit.get_string("called").is_empty() and not path.contains(".") and not path.contains(" ") and not path.begins_with("%"):
			continue
		paths.append(path)
	return paths


## True when this scene certainly has no node at `path`, read from the script's own node.
static func _reaches_nothing(table: Dictionary, path: String) -> bool:
	# A script on an instanced scene has the nodes inside that scene as its own, and this file does not list them.
	if bool(table.get("inherited", false)) or (not path.begins_with("..") and (table["every_instance"] as Dictionary).has(str(table["host"]))):
		return false
	if path.begins_with("%"):
		return not path.contains("/") and not (table["unique"] as Dictionary).has(path.substr(1))
	var at: PackedStringArray = PackedStringArray() if str(table["host"]) == "." else str(table["host"]).split("/")
	for step: String in path.split("/", false):
		if step.begins_with("%"):
			return false
		if step == "..":
			if at.is_empty():
				return false
			at.remove_at(at.size() - 1)
		elif step != ".":
			if (table["every_instance"] as Dictionary).has("/".join(at)):
				return false
			at.append(step)
	return not at.is_empty() and not (table["every"] as Dictionary).has("/".join(at))


# -- A body moved on every frame --------------------------------------------------------------------------


static func _bodies_moved_every_frame(sheet: EventSheetResource, walk: Dictionary, rows: Array[Dictionary],
		found: Array[Dictionary]) -> void:
	var host: String = str(walk.get("host_class", ""))
	if not ClassDB.class_exists(host) or not (ClassDB.is_parent_class(host, "CharacterBody2D")
			or ClassDB.is_parent_class(host, "CharacterBody3D")):
		return
	var every_frame: Array = []
	load("res://addons/eventsheet/editor/interaction/classic_findings.gd")._every_frame_events(sheet.events, false, true, every_frame)
	if every_frame.is_empty():
		return
	var on: String = "host\\." if bool(walk.get("behavior", false)) else "(?:self\\.)?"
	_step_regex = RegEx.create_from_string(("(?<![\\w.$%%\"])%s(?:global_)?(?:position(?:\\.[xyz])?\\s*(?:[-+]=|=(?!=)\\s*%s(?:global_)?position\\b)|translate\\()" % [on, on])
		+ "[^\\n]*(?:\\bdelta\\b|velocity)")
	_slide_regex = RegEx.create_from_string("(?<![\\w.])%smove_and_(?:slide|collide)\\s*\\(" % on)
	var lines: Array[String] = []
	for context: Dictionary in rows:
		if every_frame.has(context["event"]):
			lines.append(EventSheetMistakeFindings.code_only(str(context.get("line", ""))))
		else:
			lines.append("")
	# A sheet that asks which tick it is on has sorted this out itself.
	var frame_text: String = "\n".join(lines)
	if frame_text.contains("is_in_physics_frame"):
		return
	# A position is not what moves the body when the file already moves it with Move And Slide on another tick, or
	# when it follows a player on another computer: that is how a remote body is smoothed.
	var elsewhere: String = "\n".join(walk["verbatim"] as Array)
	for index: int in range(rows.size()):
		if lines[index].is_empty():
			elsewhere += "\n" + str(rows[index].get("line", ""))
	elsewhere = EventSheetMistakeFindings.code_only(elsewhere)
	var steps_judged: bool = _slide_regex.search(elsewhere) == null and not frame_text.contains("multiplayer_authority")
	var previews: Array = []
	if frame_text.contains("is_editor_hint"):
		_editor_only_events(sheet.events, false, previews)
	var one_click: bool = _can_run_on_physics(sheet, frame_text, elsewhere)
	# A change of position is said first: it is the worse of the two and an event is told once.
	var told: Dictionary = {}
	for stepping: bool in [true, false]:
		for index: int in range(rows.size()):
			var event_row: EventRow = rows[index]["event"] as EventRow
			var pattern: RegEx = _step_regex if stepping else _slide_regex
			if lines[index].is_empty() or told.has(event_row) or pattern.search(lines[index]) == null:
				continue
			if stepping and (not steps_judged or previews.has(event_row) or _in_editor(lines[index]) == 1):
				continue
			told[event_row] = true
			# Run on the physics tick, a step of the position still goes through walls: no click is offered for it.
			one_click = one_click and not stepping
			var sentence: String = EventSheetL10n.agree_article(EventSheetL10n.translate("This moves a %s by changing its position on every frame, so it goes straight through walls: set its velocity and use Move And Slide, On Physics Process.") % host, host) \
				if stepping else EventSheetL10n.translate("This moves a body on every frame, out of step with physics, so it can stutter against walls: run the event On Physics Process.")
			found.append(EventSheetMistakeFindings._finding(EventSheetMistakeFindings.KIND_BODY_IN_PROCESS, "warning",
				event_row, "move-on-every-frame", sentence, EventSheetMistakeFindings.FIX_ON_PHYSICS if one_click else "",
				EventSheetL10n.translate("Run it On Physics Process") if one_click else "", rows[index], {}))


## Whether everything the sheet does on every frame can run on the physics tick instead, as it stands: nothing runs
## there yet (two bodies joined into one can clash, or stop at the other's return), and nothing in it waits, calls
## the parent's own, or is switched on and off as `_process`.
static func _can_run_on_physics(sheet: EventSheetResource, frame_text: String, elsewhere: String) -> bool:
	if RegEx.create_from_string("(?<!\\w)(?:await|super|get_process_delta_time)(?!\\w)").search(frame_text) != null \
			or (frame_text + elsewhere).contains("set_process(") or elsewhere.contains("func _physics_process(") \
			or elsewhere.contains("func _process("):
		return false
	for entry: Variant in sheet.functions:
		if entry is EventFunction and (entry as EventFunction).function_name in ["_physics_process", "_process"]:
			return false
	return events_of_tick(sheet.events, "OnPhysicsProcess").is_empty()


## The top-level events, groups walked through, that are written into one tick's function (`OnProcess`, which an
## event with no trigger is too, or `OnPhysicsProcess`).
static func events_of_tick(items: Array, tick: String) -> Array[EventRow]:
	var events: Array[EventRow] = []
	for item: Variant in items:
		if item is EventGroup:
			events.append_array(events_of_tick(EventSheetGroupFacts.children(item as EventGroup), tick))
		elif item is EventRow and EventSheetTriggerResolver.get_trigger_key(item as EventRow).get_slice("::", 1) == tick:
			events.append(item as EventRow)
	return events


## Moves everything the sheet does in `_process` to `_physics_process`, in order and together: a guard, a local and
## the movement that needs them stay in one function, and the file keeps its own name for delta.
static func move_to_physics(sheet: EventSheetResource) -> void:
	for event_row: EventRow in events_of_tick(sheet.events, "OnProcess"):
		event_row.trigger = null
		event_row.trigger_provider_id = "Core"
		event_row.trigger_id = "OnPhysicsProcess"
		var head: String = str(event_row.get_meta("__source_trigger_header", ""))
		if not head.is_empty():
			event_row.set_meta("__source_trigger_header", head.replace("func _process(", "func _physics_process("))


## The events that run only while the scene is open in the editor: under `if Engine.is_editor_hint()`, in the Else of
## its opposite, or after that opposite returned.
static func _editor_only_events(items: Array, inside: bool, into: Array) -> void:
	var rest: bool = inside
	var opposite_above: bool = false
	for item: Variant in items:
		if item is EventGroup:
			_editor_only_events(EventSheetGroupFacts.children(item as EventGroup), rest, into)
			continue
		var event_row: EventRow = item as EventRow
		if event_row == null:
			continue
		var asked: int = 0
		for condition: Variant in event_row.conditions:
			var says: int = _in_editor(EventSheetMistakeFindings.emitted_line(condition))
			asked = says if says != 0 else asked
		var here: bool = rest or asked == 1 or (opposite_above and event_row.else_mode != EventRow.ElseMode.NONE)
		if here:
			into.append(event_row)
		_editor_only_events(event_row.sub_events, here, into)
		opposite_above = asked == -1
		rest = rest or (asked == -1 and event_row.actions.any(func(action: Variant) -> bool:
			return EventSheetMistakeFindings.emitted_line(action).strip_edges() == "return"))


## 1 when a line asks whether this is the editor, -1 when it asks whether it is not, 0 when it does not ask.
static func _in_editor(line: String) -> int:
	if not line.contains("is_editor_hint"):
		return 0
	return -1 if RegEx.create_from_string("(?:\\bnot\\s+|!\\s*)\\(?\\s*Engine\\.is_editor_hint").search(line) != null else 1


# -- A sound cut off by Queue Free ------------------------------------------------------------------------


## Play Sound and a Queue Free of this node in one block of code, in either order, with no wait and no return between
## them. Judged by the block, not the row: a file read back from text holds one event as several, the sound's opening
## line in one and the Queue Free in an unconditional event beside or under it. A Queue Free under a condition of its
## own is left alone.
static func _sounds_cut_off(sheet: EventSheetResource, rows: Array[Dictionary], found: Array[Dictionary]) -> void:
	var sounds: Dictionary = {}
	for context: Dictionary in rows:
		if str(context["lane"]) == "action" and _starts_a_sound(context["row"] as Resource):
			sounds[context["row"]] = context
	if sounds.is_empty():
		return
	_sounds_under_triggers(sheet.events, sounds, {}, found)
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null:
			_sounds_in_block(event_function.events if not event_function.events.is_empty() else event_function.rows, sounds, {}, found)


## The top of the sheet: events under one trigger are one function, whatever stands between them.
static func _sounds_under_triggers(items: Array, sounds: Dictionary, blocks: Dictionary, found: Array[Dictionary]) -> void:
	for item: Variant in items:
		if item is EventGroup:
			_sounds_under_triggers(EventSheetGroupFacts.children(item as EventGroup), sounds, blocks, found)
		elif item is EventRow and (item as EventRow).enabled:
			var event_row: EventRow = item as EventRow
			var trigger: String = "%s|%s|%s" % [EventSheetTriggerResolver.effective_trigger_id(event_row), event_row.trigger_args, event_row.trigger_source_path]
			if not blocks.has(trigger):
				blocks[trigger] = {}
			_sounds_in_event(event_row, sounds, blocks[trigger], found)


## `block` is what the lines above did: "sound" (the Play Sound still sounding), "freed", and "stops" once a line
## waited or returned.
static func _sounds_in_block(items: Array, sounds: Dictionary, block: Dictionary, found: Array[Dictionary]) -> void:
	for item: Variant in items:
		if item is EventGroup:
			_sounds_in_block(EventSheetGroupFacts.children(item as EventGroup), sounds, block, found)
		elif item is EventRow and (item as EventRow).enabled:
			_sounds_in_event(item as EventRow, sounds, block, found)
		elif item is RawCodeRow:
			_sound_line(item as Resource, sounds, block, found)


static func _sounds_in_event(event_row: EventRow, sounds: Dictionary, block: Dictionary, found: Array[Dictionary]) -> void:
	var unconditional: bool = event_row.conditions.is_empty() and event_row.pick_filters.is_empty() \
		and event_row.else_mode == EventRow.ElseMode.NONE
	var here: Dictionary = block if unconditional else {}
	for action: Variant in event_row.actions:
		if action is Resource and (action as Resource).get("enabled") != false:
			_sound_line(action as Resource, sounds, here, found)
	_sounds_in_block(event_row.sub_events, sounds, here, found)
	# A branch that waits or returns may be what keeps the Queue Free away from the sound.
	if not unconditional and here.has("stops"):
		_stop_block(block)


static func _sound_line(row: Resource, sounds: Dictionary, block: Dictionary, found: Array[Dictionary]) -> void:
	if sounds.has(row):
		block["sound"] = sounds[row]
	else:
		var line: String = EventSheetMistakeFindings.emitted_line(row).strip_edges()
		if line == "queue_free()" or line == "self.queue_free()":
			block["freed"] = true
		elif (line.contains("await") or line.contains("return")) and RegEx.create_from_string("(?<!\\w)(?:await|return)(?!\\w)").search(EventSheetMistakeFindings.code_only(line)) != null:
			_stop_block(block)
	if block.has("sound") and block.has("freed"):
		_say_cut_off(block["sound"], found)
		block.erase("sound")


static func _stop_block(block: Dictionary) -> void:
	block.clear()
	block["stops"] = true


## A Play Sound row, or the line it opens with when the file was read back from text.
static func _starts_a_sound(row: Resource) -> bool:
	if not row is ACEAction:
		return false
	var action: ACEAction = row as ACEAction
	if SOUND_ROWS.has(action.ace_id):
		return true
	return action.ace_id == "SetLocalVar" and str(action.params.get("name", "")).begins_with("__sfx_") \
		and str(action.params.get("value", "")).begins_with("AudioStreamPlayer")


static func _say_cut_off(context: Dictionary, found: Array[Dictionary]) -> void:
	found.append(EventSheetMistakeFindings._finding(KIND_SOUND_FREED, "warning", context["event"] as EventRow,
		"sound", EventSheetL10n.translate("This sound is not heard, because Queue Free removes the node that is playing it: put a Wait as long as the sound before Queue Free."),
		"", "", context, {}))

