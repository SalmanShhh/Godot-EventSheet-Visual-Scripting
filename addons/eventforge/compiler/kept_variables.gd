# Godot EventSheets - where the variables one event keeps are declared in its function, and under which
# name when the function already has that one.
#
# An event's own variable is a `var` line where its body starts. Two things move it. A condition (or a
# For each) of the event can say it, and then the line stands above that `if`. And an event with no
# condition writes into the function itself, where a second event keeping the same name would declare it
# twice, which Godot does not load: that event's variable takes the next free name, near_2, in every
# line of the event. The settling reads the finished lines, so a name declared by a code row, a
# parameter or a loop counts like any other. Loaded by path, by the first event that keeps a variable.
@tool
extends RefCounted

const CODE_NAMES_PATH := "res://addons/eventforge/code_names.gd"


## A pattern in which the letters of every language count as letters, as they do in a name.
static func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)" + pattern)


## Declares, above the event, its variables that its own condition or For each says, and those an Else If
## further down its chain says when it `heads_chain`. `kept_above` remembers them, {variable: line}. True when it wrote one.
static func declare_above(events: Array, event: EventRow, heads_chain: bool, host_default: String,
		keeps_off: bool, kept_above: Dictionary, indent: String, lines: PackedStringArray, source_map: Array) -> bool:
	var wrote: bool = false
	var asked: Array[EventRow] = [event]
	if heads_chain:
		asked.append_array(chained_after(events, events.find(event), keeps_off))
	for keeper: EventRow in asked:
		for early: LocalVariable in said_above(keeper, host_default):
			if kept_above.has(early):
				continue
			var written: bool = _declare(early, keeper, indent, lines, source_map)
			kept_above[early] = lines.size() - 1 if written else -1
			wrote = wrote or written
	return wrote


## Declares the rest where the event's body starts, and answers every one of the event's, as
## {"name", "line"} for settle().
static func declare_here(event: EventRow, kept_above: Dictionary, indent: String, lines: PackedStringArray,
		source_map: Array) -> Array:
	var kept: Array = []
	var seen: Dictionary = {}
	for local: LocalVariable in event.local_variables:
		if local == null or seen.has(local.name):
			continue
		seen[local.name] = true
		if not kept_above.has(local):
			if _declare(local, event, indent, lines, source_map):
				kept.append({"name": local.name, "line": lines.size() - 1})
		elif int(kept_above[local]) >= 0:
			kept.append({"name": local.name, "line": kept_above[local]})
	return kept


## Writes one declaration. False when there is none to write: a Static one is a class member, and a name
## a code row of the event declares itself is left to that line.
static func _declare(local: LocalVariable, event: EventRow, indent: String, lines: PackedStringArray,
		source_map: Array) -> bool:
	if local.static_local or local.name.strip_edges().is_empty():
		return false
	var declares: RegEx = _re("(?m)^(?:var|const)[ \\t]+%s\\b" % local.name.strip_edges())
	for action: Variant in event.actions:
		if action is RawCodeRow and declares.search((action as RawCodeRow).code) != null:
			return false
	var literal: String = str(local.default_value) if local.expression_default else EventSheetCompiler._to_code_literal(local.default_value)
	var type_name: String = local.type_name.strip_edges()
	if not local.description.strip_edges().is_empty():
		lines.append("%s## %s" % [indent, local.description.strip_edges().replace("\n", " ")])
	lines.append("%s%s %s: %s = %s" % [indent, "const" if local.is_constant else "var", local.name,
		type_name if not type_name.is_empty() else "Variant", literal])
	source_map.append({"uid": str(local.get_instance_id()), "start": lines.size(), "end": lines.size(), "kind": "variable"})
	return true


## The variables of `event` that something above its body says, in the order they are declared.
static func said_above(event: EventRow, host_default: String) -> Array[LocalVariable]:
	var early: Array[LocalVariable] = []
	if event.local_variables.is_empty():
		return early
	var said: String = _above_body(event, host_default)
	for index: int in range(event.local_variables.size() - 1, -1, -1):
		var local: LocalVariable = event.local_variables[index]
		if local == null or local.static_local or local.name.strip_edges().is_empty() or not _says(said, local.name):
			continue
		early.push_front(local)
		# One written as code can start from another variable of the event, which then stands first.
		if local.expression_default:
			said += "\n" + str(local.default_value)
	return early


## The code an event writes above its body, as far as a variable could be said in it.
static func _above_body(event: EventRow, host_default: String) -> String:
	var said: PackedStringArray = PackedStringArray()
	var conditions: Array = event.conditions.duplicate()
	for pick: PickFilter in event.pick_filters:
		if pick != null and pick.enabled:
			said.append_array([pick.collection_value, pick.source_expression, pick.predicate_expression, pick.order_by_expression])
			conditions.append_array(pick.filter_conditions)
	for condition: ACECondition in conditions:
		if condition == null:
			continue
		said.append(EventSheetConditionCodegen.generate_condition(condition, host_default))
		for value: Variant in condition.params.values():
			said.append(str(value))
	return "\n".join(said)


static func _says(code: String, name: String) -> bool:
	if not code.contains(name):
		return false
	var names: GDScript = load(CODE_NAMES_PATH)
	return not (names.of(names.LOCAL, name, name).uses(code)["mine"] as PackedInt32Array).is_empty()


## The events that chain onto the one at `index` (Else, Else If): nothing can be written between them,
## so what their conditions say is declared above the first. An event that is off and writes nothing does
## not end a chain, and neither does a comment.
static func chained_after(events: Array, index: int, keeps_off: bool) -> Array[EventRow]:
	var chain: Array[EventRow] = []
	for next: int in range(index + 1, events.size()):
		if events[next] is RawCodeRow or events[next] is LocalVariable:
			break
		var event: EventRow = events[next] as EventRow
		if event == null or (not event.enabled and (not keeps_off or event.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META))):
			continue
		if event.else_mode == EventRow.ElseMode.NONE:
			break
		chain.append(event)
	return chain


## True when an event of `rows`, or one inside it, keeps a variable.
static func any_kept(rows: Array) -> bool:
	return rows.any(func(row: Variant) -> bool:
		return row is EventRow and (not (row as EventRow).local_variables.is_empty() or any_kept((row as EventRow).sub_events)))


## Gives each kept variable a name of its own where the function already has it. `kept` is one
## {"name", "line", "event", "from", "to"} per declaration: its line, its event and that event's lines. `around` are
## names declared outside `lines`.
static func settle(lines: PackedStringArray, kept: Array, around: PackedStringArray = PackedStringArray()) -> void:
	# An event inside another first, so the outer one still finds its own name alone; then top to bottom.
	kept.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["to"] != b["to"]:
			return int(a["to"]) < int(b["to"])
		if a["from"] != b["from"]:
			return int(a["from"]) > int(b["from"])
		return int(a["line"]) < int(b["line"]))
	var kept_lines: Dictionary = {}
	for one: Dictionary in kept:
		kept_lines[int(one["line"])] = one
	for one: Dictionary in kept:
		var name: String = str(one["name"])
		var line: int = int(one["line"])
		var above: PackedStringArray = names_above(lines, line)
		if not above.has(name) and not around.has(name) and not _declared_below(lines, line, name, kept_lines) \
				and not _read_by_others(lines, one, kept):
			continue
		var start: int = _function_start(lines, line)
		var whole: String = "\n".join(lines.slice(start, _block_end(lines, start, 0)))
		var number: int = 2
		while around.has("%s_%d" % [name, number]) or _re("\\b%s_%d\\b" % [name, number]).search(whole) != null:
			number += 1
		_rename(lines, one, "%s_%d" % [name, number], kept_lines)
		one["name"] = "%s_%d" % [name, number]


## True when a variable declared above a chain for an event further down it would be read by the lines
## of another event, which mean something else by that name.
static func _read_by_others(lines: PackedStringArray, one: Dictionary, kept: Array) -> bool:
	var line: int = int(one["line"])
	if line >= int(one["from"]):
		return false
	var others: PackedStringArray = PackedStringArray()
	for index: int in range(line + 1, _block_end(lines, line, _depth(lines[line]))):
		var is_theirs: bool = kept.any(func(other: Dictionary) -> bool:
			return other["name"] == one["name"] and (index == int(other["line"]) or (index >= int(other["from"]) and index < int(other["to"]))))
		others.append("" if is_theirs or _is_kept_by(kept, index, one["event"]) else lines[index])
	return _says("\n".join(others), str(one["name"]))


static func _is_kept_by(kept: Array, line: int, event: int) -> bool:
	return kept.any(func(other: Dictionary) -> bool: return int(other["line"]) == line and other["event"] == event)


## The names a line of a function can already see: declared above it in its own block or in one around it.
static func names_above(lines: PackedStringArray, line: int) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var start: int = _function_start(lines, line)
	var depth: int = _depth(lines[line]) if line < lines.size() else 1
	var inside: Dictionary = _inside_texts(lines, start, line)
	for index: int in range(line - 1, start - 1, -1):
		var said: String = lines[index].strip_edges()
		if said.is_empty() or said.begins_with("#") or inside.has(index) or _depth(lines[index]) > depth:
			continue
		var header: bool = _depth(lines[index]) < depth
		depth = _depth(lines[index])
		names.append_array(declared(said, header))
	# A head written over several lines holds its parameters on lines of its own.
	names.append_array(declared(" ".join(lines.slice(start, mini(start + 1, line))) if not _open_head(lines, start) \
		else " ".join(lines.slice(start, line)), true))
	return names


static func _open_head(lines: PackedStringArray, start: int) -> bool:
	return start < lines.size() and lines[start].count("(") > lines[start].count(")")


## What one line declares. A block's own first line also declares its loop variable, its parameters and
## what a match pattern takes.
static func declared(said: String, header: bool) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var own: RegExMatch = _re("^(?:static\\s+)?(?:var|const)\\s+(\\w+)").search(said)
	if own != null:
		names.append(own.get_string(1))
	if header:
		for found: RegExMatch in _re("^for\\s+(\\w+)|\\bvar\\s+(\\w+)").search_all(said):
			names.append(found.get_string(1) + found.get_string(2))
		for head: RegExMatch in _re("\\bfunc\\b\\s*\\w*\\s*\\(([^)]*)\\)?").search_all(said):
			for parameter: RegExMatch in _re("(?:^|,)\\s*(\\w+)").search_all(head.get_string(1)):
				names.append(parameter.get_string(1))
	return names


## True when a line below, still in the block of `line`, declares the name itself.
static func _declared_below(lines: PackedStringArray, line: int, name: String, kept_lines: Dictionary) -> bool:
	return not _taken_blocks(lines, line, _block_end(lines, line, _depth(lines[line])), name, kept_lines).is_empty()


## Where between two lines the name is declared again: [first line, line after its block].
static func _taken_blocks(lines: PackedStringArray, from: int, to: int, name: String, kept_lines: Dictionary) -> Array[Vector2i]:
	var blocks: Array[Vector2i] = []
	var inside: Dictionary = _inside_texts(lines, from, to)
	for index: int in range(from + 1, to):
		if kept_lines.has(index) or inside.has(index) or not lines[index].contains(name):
			continue
		var said: String = lines[index].strip_edges()
		if not said.begins_with("#") and declared(said, said.begins_with("for ")).has(name):
			blocks.append(Vector2i(index, _block_end(lines, index, _depth(lines[index]) + (1 if said.begins_with("for ") else 0))))
	return blocks


## The line after the block a line stands in.
static func _block_end(lines: PackedStringArray, line: int, depth: int) -> int:
	var inside: Dictionary = _inside_texts(lines, line, lines.size())
	for index: int in range(line + 1, lines.size()):
		var said: String = lines[index].strip_edges()
		if said.is_empty() or said.begins_with("#") or inside.has(index) or said[0] in [")", "]", "}"]:
			continue
		if _depth(lines[index]) < depth or (depth == 0 and _depth(lines[index]) == 0):
			return index
	return lines.size()


static func _depth(line: String) -> int:
	return line.length() - line.lstrip("\t").length()


static func _function_start(lines: PackedStringArray, line: int) -> int:
	for index: int in range(mini(line, lines.size() - 1), -1, -1):
		if lines[index].begins_with("func ") or lines[index].begins_with("static func "):
			return index
	return 0


## The lines that begin inside a text written over several.
static func _inside_texts(lines: PackedStringArray, from: int, to: int) -> Dictionary:
	var inside: Dictionary = {}
	var code: String = "\n".join(lines.slice(from, to))
	if not code.contains("\"\"\"") and not code.contains("'''"):
		return inside
	for text: Vector2i in load(CODE_NAMES_PATH).read(code)["texts"]:
		var breaks: int = code.substr(text.x, text.y - text.x).count("\n")
		if breaks > 0:
			var first: int = from + code.substr(0, text.x).count("\n")
			for index: int in range(first + 1, first + breaks + 1):
				inside[index] = true
	return inside


## Rewrites one kept variable's name in its declaration, in what the event declares after it and in the
## event's lines, all but a block among them that declares the name again and what another event of the
## chain declares above it.
static func _rename(lines: PackedStringArray, one: Dictionary, new_name: String, kept_lines: Dictionary) -> void:
	var names: GDScript = load(CODE_NAMES_PATH)
	var name: String = str(one["name"])
	var renamer: RefCounted = names.of(names.LOCAL, name, new_name)
	renamer.in_notes = false
	var from: int = int(one["from"])
	var to: int = int(one["to"])
	var left_alone: Dictionary = {}
	for line: int in kept_lines:
		var other: Dictionary = kept_lines[line]
		if other["event"] == one["event"]:
			if line < int(one["line"]):
				left_alone[line] = true
			elif line < from:
				lines[line] = renamer.text(lines[line])
		elif int(other["from"]) < from or int(other["to"]) > to:
			left_alone[line] = true
	for block: Vector2i in _taken_blocks(lines, from - 1, to, name, kept_lines):
		for line: int in range(block.x, block.y):
			left_alone[line] = true
	var start: int = from
	for line: int in range(from, to + 1):
		if line < to and not left_alone.has(line):
			continue
		if line > start:
			var index: int = start
			for said: String in str(renamer.text("\n".join(lines.slice(start, line)))).split("\n"):
				lines[index] = said
				index += 1
		start = line + 1
