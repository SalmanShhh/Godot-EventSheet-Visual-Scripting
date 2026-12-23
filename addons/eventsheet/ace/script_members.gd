# Godot EventSheets - what the thing a row points at can actually do.
#
# Call Method and Connect Signal shipped years of Godot ago and their names are still typed strings:
# a row says `"grant_xp"` and nothing checks it, so a rename somewhere else rots it silently and a
# designer has to go and read the script to find out what to type in the first place.
#
# This is the reading that fixes both. Given the sheet and the expression a row is AIMED at, it works
# out which script that is - a node of the sheet's own scene, an Autoload, a class the project
# declares - and lists what it offers: every method and every signal it declares, with the arguments
# as written and the `##` comment above the declaration as its description. The programmers' own doc
# comments become the designer's tooltips, for free, in the file where they already live.
#
# DECLARED FIRST, THEN INHERITED. A script's own members are the ones somebody wrote for this game,
# so they lead; what the engine class underneath adds follows, named with the class it came from.
# Nothing here instantiates anything - a non-@tool script cannot be instantiated in the editor
# process at all, which is exactly where this runs - so it reads the FILE and asks ClassDB for the
# rest, the same two sources the vocabulary scanner already leans on.
@tool
class_name EventSheetScriptMembers
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

## file identity -> what that file declares. `path|mtime|size`, worked out once per file per session
## and dropped when the editor's filesystem ping fires, like every other by-file reader here.
static var _declared: Dictionary = {}

## Members never worth offering: the privacy convention every project shares, and Godot's own
## lifecycle callbacks, which a row does not call.
const _PRIVATE_PREFIX: String = "_"


## What one script declares: {"methods": Array[Dictionary], "signals": Array[Dictionary],
## "properties": Array[Dictionary], "base": String}. Each member is {"name", "args", "doc"} - the
## arguments exactly as the file writes them, and the `##` block above the declaration joined into
## one line. A property's `args` is its DECLARED TYPE (`int`, `Color`, ""), which is the same slot
## and the same question: what does this member take.
static func of_script(script_path: String) -> Dictionary:
	if script_path.strip_edges().is_empty() or not FileAccess.file_exists(script_path):
		return {"methods": [] as Array[Dictionary], "signals": [] as Array[Dictionary],
			"properties": [] as Array[Dictionary], "base": ""}
	var stamp: String = EventForgeFileStamp.of(script_path)
	if _declared.has(stamp):
		return _declared[stamp]
	var read: Dictionary = _read(script_path)
	_declared[stamp] = read
	return read


## Every method the thing at `expression` offers - what it declares first, then what its engine class
## adds. [] when the expression names nothing this can resolve, which is the honest answer: a row
## aimed at something worked out at run time keeps its typed string, and a list guessed at would be
## worse than no list.
static func methods_for(sheet: EventSheetResource, expression: String) -> Array[Dictionary]:
	var aimed: Dictionary = target_of(sheet, expression)
	if aimed.is_empty():
		return [] as Array[Dictionary]
	var members: Array[Dictionary] = []
	for method: Dictionary in (of_script(str(aimed.get("script_path", "")))["methods"] as Array[Dictionary]):
		members.append(method)
	_append_inherited(members, str(aimed.get("class", "")), "method")
	return members


## Every signal it offers, declared then inherited - the list Add event shows for a node or an
## Autoload, each with its parameters and its `##` line.
static func signals_for(sheet: EventSheetResource, expression: String) -> Array[Dictionary]:
	var aimed: Dictionary = target_of(sheet, expression)
	if aimed.is_empty():
		return [] as Array[Dictionary]
	var members: Array[Dictionary] = []
	for declared: Dictionary in (of_script(str(aimed.get("script_path", "")))["signals"] as Array[Dictionary]):
		members.append(declared)
	_append_inherited(members, str(aimed.get("class", "")), "signal")
	return members


## Which script a row's target expression names: {"script_path", "class", "label"}. {} when nothing
## in the project answers to it.
##
## The spellings a row actually holds: `self` and the empty target (the sheet's own script), `$Node`,
## `%Unique`, `get_node("Path")` and `$"/root/Autoload"` (a node of the scene this sheet is attached
## to), and a bare name that is an Autoload or a class the project declares.
static func target_of(sheet: EventSheetResource, expression: String) -> Dictionary:
	if sheet == null:
		return {}
	var text: String = _plain_reference(expression)
	if text.is_empty() or text == "self":
		return {"script_path": str(sheet.external_source_path), "class": str(sheet.host_class),
			"label": str(sheet.host_class)}
	# A written `$Path` or `%Name` is read from the sheet's own node first, as the game reads it.
	var written: Dictionary = _reached_by(sheet, expression)
	if not written.is_empty():
		return _aimed_at(written)
	for entry: Variant in EventSheetProjectScanner.list_project_classes():
		var named: Dictionary = entry as Dictionary
		if str(named.get("autoload", "")) == text or str(named.get("name", "")) == text:
			return {"script_path": str(named.get("path", "")), "class": "", "label": text}
	# The root path or the name, for text no node is written as from here.
	for node: Dictionary in _scene_nodes(sheet):
		if str(node.get("path", "")) == text or str(node.get("name", "")) == text \
				or (text.begins_with("../") and str(node.get("name", "")) == text.get_file()):
			return _aimed_at(node)
	return {}


static func _aimed_at(node: Dictionary) -> Dictionary:
	return {"script_path": str(node.get("script_path", "")),
		"class": str(node.get("type", "")), "label": str(node.get("name", ""))}


## The node of the sheet's scene that `expression` reaches from the sheet's own node, or {}.
static func _reached_by(sheet: EventSheetResource, expression: String) -> Dictionary:
	var path: String = EventSheetNodeReference.path_of(expression)
	if path.is_empty() or path == ".":
		return {}
	for node: Dictionary in _reached_nodes(sheet):
		var reached: String = str(node.get("reached", ""))
		if reached.is_empty():
			continue
		if path.begins_with("%"):
			if reached.begins_with("%") and str(node.get("name", "")) == path.substr(1):
				return node
		elif str(node.get("relative", "")) == path:
			return node
	return {}


## Every object of this project a row could listen to, each {"source", "label", "script_path"}: the
## nodes of the sheet's own scene that wear a script, then the project's Autoloads. `source` is what
## a trigger row stores - a node path, or `autoload:<Name>` for a singleton - which is the spelling
## the compiler already knows how to write a `_ready` connection for.
##
## Scripted objects only, and their DECLARED signals are what the picker offers off them: the engine
## signals of a Button are already browsable under Button, and one copy of each per node would be a
## picker nobody could read.
static func signal_sources(sheet: EventSheetResource) -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	if sheet == null:
		return sources
	for node: Dictionary in _reached_nodes(sheet):
		var script_path: String = str(node.get("script_path", ""))
		if script_path.is_empty() or str(node.get("path", "")) == ".":
			continue
		var reached: String = str(node.get("reached", ""))
		# The sheet's own node is heard as itself; a unique one by its mark; any other by the path from here.
		var source: String = str(node.get("path", ""))
		if not reached.is_empty():
			source = str(node.get("relative", ""))
			if reached == "self":
				source = ""
			elif reached.begins_with("%"):
				# Bare: the source is written inside `get_node("...")`.
				source = "%" + str(node.get("name", ""))
		sources.append({"source": source, "label": str(node.get("name", "")), "script_path": script_path})
	for entry: Variant in EventSheetProjectScanner.list_project_classes():
		var named: Dictionary = entry as Dictionary
		var autoload: String = str(named.get("autoload", ""))
		if autoload.is_empty():
			continue
		sources.append({"source": "autoload:%s" % autoload, "label": autoload,
			"script_path": str(named.get("path", ""))})
	return sources


## Every object of this project a row could CALL, each {"expression", "label", "script_path"}: the
## same objects `signal_sources` lists, with the spelling a Call Method row's target field holds
## rather than the one a trigger stores - `$Path/To/Node` for a node of the sheet's own scene, the
## bare singleton name for an Autoload, and `self` for the script's own node.
##
## Two spellings for the same list rather than one, because they really are two different things: a
## trigger stores WHERE to connect, and a call stores an expression that has to compile.
static func call_sources(sheet: EventSheetResource) -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	if sheet == null:
		return sources
	for node: Dictionary in _reached_nodes(sheet):
		var script_path: String = str(node.get("script_path", ""))
		if script_path.is_empty():
			continue
		var path: String = str(node.get("path", ""))
		var reached: String = str(node.get("reached", ""))
		sources.append({"expression": reached if not reached.is_empty() else ("self" if path == "." else EventSheetNodeReference.dollar(path)),
			"label": str(node.get("name", "")), "script_path": script_path})
	for entry: Variant in EventSheetProjectScanner.list_project_classes():
		var named: Dictionary = entry as Dictionary
		var autoload: String = str(named.get("autoload", ""))
		if autoload.is_empty():
			continue
		sources.append({"expression": autoload, "label": autoload,
			"script_path": str(named.get("path", ""))})
	return sources


## Every array a node BELOW this sheet's node declares, each {"expression", "label", "type"}: the arrays
## of the scripts the sheet's descendants wear, spelled the way a row's list field holds them -
## `$Enemy.draw_pile`, `%Deck.cards`. A parent, a sibling and an Autoload are not offered: the sheet
## calls down, and asks anything else through a function or a signal. `type` is the declaration as
## written ("Array[Card]", "Array"), which is what a typed local and the swap check read.
##
## Only what a script DECLARES is offered: a `var cards: Array[Card]` or a `var cards = []`. An array
## built some other way has no declaration to read, and a list guessed at would be worse than none.
## The sheet's own script is left out - those are the sheet's own variables, already in the dropdown.
static func other_arrays(sheet: EventSheetResource) -> Array[Dictionary]:
	var arrays: Array[Dictionary] = []
	if sheet == null:
		return arrays
	# Calling DOWN only: the lists of nodes below the sheet's own node (`$Child.items`, `%UniqueChild.items`).
	# A parent, a sibling or an Autoload is reached by asking that object (a function or a signal), so none
	# of them is offered here; a row that already names one keeps working and is noted by the Doctor.
	var script_path: String = EventSheetNodeReference.script_path_of(sheet)
	if script_path.is_empty():
		return arrays
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		var nodes: Array = EventSheetSceneConnections.nodes_of_scene(scene_path)
		var own_path: String = ""
		for node: Dictionary in nodes:
			if str(node.get("script_path", "")) == script_path:
				own_path = str(node.get("path", ""))
				break
		if own_path.is_empty():
			continue
		for node: Dictionary in nodes:
			var node_script: String = str(node.get("script_path", ""))
			var path: String = str(node.get("path", ""))
			if node_script.is_empty() or path == "." or path == own_path:
				continue
			var below: String = path if own_path == "." else (path.substr(own_path.length() + 1) if path.begins_with(own_path + "/") else "")
			if below.is_empty():
				continue
			# The scene-unique mark is written as a flag on the node's header in one spelling of a scene and as
			# a property line under it in the other; either one makes the node reachable as `%Name`.
			var is_unique: bool = bool(node.get("unique", false)) 				or str((node.get("properties", {}) as Dictionary).get("unique_name_in_owner", "")) == "true"
			var reference: String = EventSheetNodeReference.spell(below, str(node.get("name", "")), is_unique)
			_append_arrays(arrays, reference, str(node.get("name", "")), node_script)
	return arrays


static func _append_arrays(arrays: Array[Dictionary], reference: String, label: String, script_path: String) -> void:
	for property: Dictionary in (of_script(script_path)["properties"] as Array[Dictionary]):
		var type_text: String = str(property.get("args", ""))
		var is_array: bool = type_text == "Array" or type_text.begins_with("Array[") or bool(property.get("array", false))
		if is_array:
			arrays.append({"expression": "%s.%s" % [reference, str(property["name"])], "label": label,
				"type": type_text if not type_text.is_empty() else "Array"})


## What a picker entry PREFILLS a call's arguments with, from the declaration exactly as the file
## writes it: `func hit(amount: int = 1, hard: bool)` -> `1, false`. A parameter the author gave a
## default gets that default, because it is the value they said was the ordinary one; a parameter
## without one gets the empty value of its declared type, which is the only value that compiles
## standing alone. An untyped parameter with no default has no honest answer and gets `null`.
static func call_arguments(args: String) -> String:
	var values: PackedStringArray = PackedStringArray()
	for piece: String in EventSheetSentence.split_top_level(args, ","):
		var text: String = piece.strip_edges()
		if text.is_empty():
			continue
		var default_at: int = text.find("=")
		if default_at > 0:
			values.append(text.substr(default_at + 1).strip_edges())
			continue
		var type_at: int = text.find(":")
		values.append(_empty_value(text.substr(type_at + 1).strip_edges() if type_at > 0 else ""))
	return ", ".join(values)


## The value a declared type starts at, spelled as the file would spell it. Anything this does not
## know the shape of is `null`, which is the honest placeholder: it compiles, and it is visibly a
## blank somebody has to fill in rather than a number that looks decided.
static func _empty_value(type_text: String) -> String:
	match type_text.strip_edges():
		"int":
			return "0"
		"float":
			return "0.0"
		"bool":
			return "false"
		"String":
			return "\"\""
		"StringName":
			return "&\"\""
		"Vector2":
			return "Vector2.ZERO"
		"Vector3":
			return "Vector3.ZERO"
	if type_text.strip_edges().begins_with("Array"):
		return "[]"
	if type_text.strip_edges() == "Dictionary":
		return "{}"
	return "null"


## The detail line a picker or a completion entry shows for one member: its arguments, then its own
## description. "" for a member with neither, because an empty explanation is worse than none.
##
## THE CREDIT RIDES WITH THE TEXT. A description for an INHERITED member is the engine's own prose,
## published under CC BY 4.0, and attribution is a term of that licence rather than a courtesy - so
## a line built from it ends with the credit, and a line built from the file's own `##` comments
## does not. This is the one place the three surfaces that show a member (the picker, the parameters
## dialog and the expression completions) build that line, so there is one rule and not three.
static func detail_of(member: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var args: String = str(member.get("args", "")).strip_edges()
	if not args.is_empty():
		parts.append(args)
	var doc: String = str(member.get("doc", "")).strip_edges()
	var from: String = str(member.get("from", "")).strip_edges()
	if not doc.is_empty():
		parts.append(doc)
		# `from` is set only where the description was harvested from the engine reference.
		if not from.is_empty():
			parts.append(ReadingDoors.engine_reference().CREDIT_LINE)
	if parts.is_empty() and not from.is_empty():
		parts.append(EventSheetL10n.translate("from %s") % from)
	return " · ".join(parts)


## Drops the parsed files, so the next question re-reads them. The editor calls this when the
## filesystem changes, for the same reason every reader beside this one does.
static func clear_cache() -> void:
	_declared.clear()


## The file's own declarations, read once. A `##` block directly above a declaration is its
## description; a blank line or a statement between them breaks the block, exactly as Godot's own doc
## tool reads it.
static func _read(script_path: String) -> Dictionary:
	var methods: Array[Dictionary] = []
	var signal_members: Array[Dictionary] = []
	var properties: Array[Dictionary] = []
	var base: String = ""
	var doc_lines: PackedStringArray = PackedStringArray()
	var method_head: RegEx = RegEx.create_from_string("^(?:static )?func ([A-Za-z_][A-Za-z0-9_]*)\\((.*)\\)(?:\\s*->\\s*([A-Za-z_][A-Za-z0-9_.]*(?:\\[[^\\]]*\\])?))?")
	var signal_head: RegEx = RegEx.create_from_string("^signal ([A-Za-z_][A-Za-z0-9_]*)(?:\\((.*)\\))?")
	# A property declaration in any of the spellings a real file uses: a plain `var`, an `@onready`
	# one, a `static var`, and the typed and untyped forms of each. The TYPE is captured where the
	# file states one, because the type is what a reader of the row wants after the name.
	var property_head: RegEx = RegEx.create_from_string(
		"^(?:@[A-Za-z_][A-Za-z0-9_]*(?:\\([^)]*\\))?\\s+)*(?:static\\s+)?var ([A-Za-z_][A-Za-z0-9_]*)\\s*(?::\\s*([A-Za-z_][A-Za-z0-9_.]*(?:\\[[^\\]]*\\])?))?")
	for line: String in EventSheetAnnotationLine.canonical_text(FileAccess.get_file_as_string(script_path)).split("\n"):
		if line.begins_with("##"):
			doc_lines.append(line.trim_prefix("##").strip_edges())
			continue
		# An annotation between the `##` block and the declaration it describes does NOT break the
		# block - `@export` on its own line above a documented variable is the ordinary way an
		# exported property is written, and Godot's own doc tool reads it the same way.
		if line.begins_with("@") and not line.contains("var "):
			continue
		if line.begins_with("extends "):
			base = line.trim_prefix("extends ").strip_edges()
		var found: RegExMatch = method_head.search(line)
		if found != null:
			if not found.get_string(1).begins_with(_PRIVATE_PREFIX):
				var declared_method: Dictionary = _member(found.get_string(1), found.get_string(2), doc_lines)
				declared_method["ret"] = found.get_string(3)
				methods.append(declared_method)
		else:
			found = signal_head.search(line)
			if found != null and not found.get_string(1).begins_with(_PRIVATE_PREFIX):
				signal_members.append(_member(found.get_string(1), found.get_string(2), doc_lines))
			else:
				found = property_head.search(line)
				if found != null and not found.get_string(1).begins_with(_PRIVATE_PREFIX):
					var declared_property: Dictionary = _member(found.get_string(1), found.get_string(2), doc_lines)
					# An untyped `var cards = []` still declares an array, in the one way a file can say so.
					if found.get_string(2).is_empty() and (line.contains("= []") or line.contains("= Array(")):
						declared_property["array"] = true
					properties.append(declared_property)
		doc_lines = PackedStringArray()
	return {"methods": methods, "signals": signal_members, "properties": properties, "base": base}


static func _member(name: String, args: String, doc_lines: PackedStringArray) -> Dictionary:
	return {"name": name, "args": args.strip_edges(), "doc": " ".join(doc_lines), "from": "", "sentence": _written_sentence(doc_lines)}


## The sentence the author wrote for a member with `## @ace_display_template("Take {amount} damage")`, or ""
## when none: the same words the picker offers it under, kept so the canvas can say them after the file is
## reopened. Read the way the annotation reader reads the line - one surrounding quote pair comes off.
static func _written_sentence(doc_lines: PackedStringArray) -> String:
	for line: String in doc_lines:
		var text: String = line.strip_edges()
		if not text.begins_with("@ace_display_template("):
			continue
		var close: int = text.rfind(")")
		if close > 0:
			return text.substr(22, close - 22).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return ""


## What the engine class underneath adds, appended after what the file declares and named with the
## class it came from. A member the script already declares is not listed twice: the file's own one
## carries the description, and it is the one that answers.
static func _append_inherited(members: Array[Dictionary], class_text: String, kind: String) -> void:
	if class_text.strip_edges().is_empty() or not ClassDB.class_exists(class_text):
		return
	var seen: Dictionary = {}
	for member: Dictionary in members:
		seen[str(member["name"])] = true
	var infos: Array = ClassDB.class_get_signal_list(class_text) if kind == "signal" \
		else ClassDB.class_get_method_list(class_text)
	for info: Dictionary in infos:
		var name: String = str(info.get("name", ""))
		if name.is_empty() or name.begins_with(_PRIVATE_PREFIX) or seen.has(name):
			continue
		seen[name] = true
		# The engine's OWN sentence for a built-in member, in the same slot a script's `##` lines
		# fill - one convention, described once. "" until this machine has harvested the reference,
		# which reads exactly as it did before: an inherited member with nothing said about it.
		members.append({"name": name, "args": _argument_text(info),
			"doc": ReadingDoors.engine_reference().member_description(class_text, name),
			"from": class_text})


## An engine member's arguments in the file's own spelling - `body: Node2D, index: int` - so a
## declared member and an inherited one read the same way in the same list.
static func _argument_text(info: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for argument: Dictionary in info.get("args", []):
		var argument_class: String = str(argument.get("class_name", ""))
		var argument_type: int = int(argument.get("type", TYPE_NIL))
		if not argument_class.is_empty():
			parts.append("%s: %s" % [str(argument.get("name", "")), argument_class])
		elif argument_type != TYPE_NIL:
			parts.append("%s: %s" % [str(argument.get("name", "")), type_string(argument_type)])
		else:
			parts.append(str(argument.get("name", "")))
	return ", ".join(parts)


## The nodes of the scene (or scenes) this sheet's script is attached to, each with the script it
## wears. Off the one scene reader every other scene fact comes off, so nothing here parses a `.tscn`.
static func _scene_nodes(sheet: EventSheetResource) -> Array:
	var nodes: Array = []
	var script_path: String = EventSheetNodeReference.script_path_of(sheet)
	if script_path.is_empty():
		return nodes
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		nodes.append_array(EventSheetSceneConnections.nodes_of_scene(scene_path))
	return nodes


## `_scene_nodes` with each node also written as the sheet's own node reaches it: "reached" (`self`,
## `%Name` or `$Path`) and "relative" (the path alone). Both are "" when the script is on the scene root,
## where the path from the root is already the right one.
static func _reached_nodes(sheet: EventSheetResource) -> Array:
	var nodes: Array = []
	var script_path: String = EventSheetNodeReference.script_path_of(sheet)
	if script_path.is_empty():
		return nodes
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		var of_scene: Array = EventSheetSceneConnections.nodes_of_scene(scene_path)
		var own: String = "."
		for node: Dictionary in of_scene:
			if str(node.get("script_path", "")) == script_path:
				own = str(node.get("path", ""))
				break
		for node: Dictionary in of_scene:
			var entry: Dictionary = node.duplicate()
			var path: String = str(node.get("path", ""))
			var relative: String = "" if own == "." else EventSheetNodeReference.path_between(own, path)
			var reached: String = ""
			if relative == ".":
				reached = "self"
			elif not relative.is_empty():
				var is_unique: bool = bool(node.get("unique", false)) \
					or str((node.get("properties", {}) as Dictionary).get("unique_name_in_owner", "")) == "true"
				reached = EventSheetNodeReference.spell(relative, str(node.get("name", "")), is_unique)
			entry["relative"] = relative
			entry["reached"] = reached
			nodes.append(entry)
	return nodes


## A target expression as the plain name it points at: `$Hurtbox`, `%Health`, `get_node("UI/Bar")`
## and `$"/root/Progress"` all mean the thing at the end of them.
static func _plain_reference(expression: String) -> String:
	var text: String = expression.strip_edges()
	if text.begins_with("get_node(") and text.ends_with(")"):
		text = text.substr(9, text.length() - 10).strip_edges()
	text = text.trim_prefix("$").trim_prefix("%")
	if text.length() >= 2 and text.begins_with("\"") and text.ends_with("\""):
		text = text.substr(1, text.length() - 2)
	return text.trim_prefix("/root/").strip_edges()
