# EventSheet - GDScript block lint + completion support
# Compile-checks block snippets against the sheet's context: the probe script extends the
# sheet's host class and stubs the sheet's variables/functions, so references to them (and
# host members) resolve. Godot does not expose the ScriptEditor analyzer to plugins; this
# parse+analyze pass is the supported approximation.
@tool
class_name EventSheetGDScriptLint
extends RefCounted

## Override for tests / non-editor hosts: a Callable returning the scene root used for
## $Node completion. Defaults to the editor's edited scene when inside the editor.
static var scene_root_provider: Callable = Callable()


## Compile-checks `code`. in_flow=true validates statements (wrapped in a function body, as
## emitted inside an event); false validates class-level code (helper funcs, vars, signals).
## Returns {"ok": bool, "error": String}. `quiet` keeps Godot's own errors out of Output, for text somebody
## is still typing, where every half-written name is one.
static func lint(code: String, in_flow: bool, sheet: EventSheetResource, quiet: bool = false) -> Dictionary:
	if code.strip_edges().is_empty():
		return {"ok": true, "error": ""}
	var source: String = build_probe_source(code, in_flow, sheet)
	var loads: bool = quietly_loads(source) if quiet else _loads(source)
	if loads:
		return {"ok": true, "error": ""}
	return {"ok": false, "error": "Does not compile (parse/analyze failed - see Output for details)."}


static func _loads(source: String) -> bool:
	var probe: GDScript = GDScript.new()
	probe.source_code = source
	return probe.reload(true) == OK


## Whether `source` loads as a script, asked without a word into Output, the engine's printing put back
## exactly as it was found.
static func quietly_loads(source: String) -> bool:
	var was_printing: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	var loads: bool = _loads(source)
	Engine.print_error_messages = was_printing
	return loads


## Validates a ƒx field as a plain GDScript expression against the sheet context (sheet
## variables, host members, the behavior `host` accessor). Empty text is valid. `scope` holds the
## names a line inside a body can use besides the members - its locals, its function's parameters,
## the values its trigger hands it (`delta`) - declared in front of the check, so a line read out of a
## hand-written function compiles here exactly as it does in the file.
static func lint_expression(expression: String, sheet: EventSheetResource, scope: PackedStringArray = []) -> Dictionary:
	if expression.strip_edges().is_empty():
		return {"ok": true, "error": ""}
	var declared: PackedStringArray = PackedStringArray()
	for scope_name: String in scope:
		if scope_name.is_valid_identifier():
			declared.append("var %s = null" % scope_name)
	declared.append("var __expression_check__ = (%s)" % expression.strip_edges())
	return lint("\n".join(declared), true, sheet, true)


## Every name a line inside one of this sheet's bodies can use besides the members, sorted: the locals
## an event declares (a `var` line, its local list), a loop's item and counter, the values a trigger
## hands its handler, and each function's parameters and locals. With `within` - the event a field
## belongs to - only the body that event sits in is read: its function, or the top-level event it is
## under and the groups around it, so a local of another function never hides a typo here. Without
## it, or for an event the sheet does not hold, the whole sheet is read.
static func scope_names_of(sheet: EventSheetResource, within: EventRow = null) -> PackedStringArray:
	var names: Dictionary = {}
	if sheet != null:
		var body: Array = [] if within == null else _body_holding(sheet, within)
		if body.is_empty():
			_collect_scope_names(sheet.events, names, {})
			_collect_scope_names(sheet.functions, names, {})
		else:
			for group_local: String in body[1]:
				_add_scope_name(group_local, names)
			_collect_scope_names(body[0], names, {})
	var sorted: PackedStringArray = PackedStringArray(names.keys())
	sorted.sort()
	return sorted


## [the bodies `event_row` shares its names with, the names of the locals the groups around them
## declare], or [] when the sheet does not hold the event. A function's body is the function; a
## top-level event's is every top-level event under the same trigger, because they are one handler -
## an opened `_process` is a run of events that all fire On every tick.
static func _body_holding(sheet: EventSheetResource, event_row: EventRow) -> Array:
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction and _holds(((function_entry as EventFunction).events), event_row):
			return [[function_entry], PackedStringArray()]
	var tops: Array = []
	_top_events(sheet.events, PackedStringArray(), tops)
	var trigger: String = ""
	var found: bool = false
	for top: Array in tops:
		if _holds([top[0]], event_row):
			trigger = (top[0] as EventRow).trigger_id
			found = true
	if not found:
		return []
	var bodies: Array = []
	var group_locals: PackedStringArray = PackedStringArray()
	for top: Array in tops:
		if (top[0] as EventRow).trigger_id == trigger:
			bodies.append(top[0])
			group_locals.append_array(top[1])
	return [bodies, group_locals]


## Every top-level event, groups looked through, as [event, the locals its groups declare].
static func _top_events(entries: Array, group_locals: PackedStringArray, into: Array) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			var inner_locals: PackedStringArray = group_locals.duplicate()
			for local_entry: Variant in group.local_variables:
				if local_entry is LocalVariable:
					inner_locals.append((local_entry as LocalVariable).name)
			_top_events(EventSheetGroupFacts.children(group), inner_locals, into)
		elif entry is EventRow:
			into.append([entry, group_locals])


## True when `event_row` is one of `rows` or nested anywhere under them.
static func _holds(rows: Array, event_row: EventRow) -> bool:
	for entry: Variant in rows:
		if entry == event_row:
			return true
		if entry is EventGroup and _holds(EventSheetGroupFacts.children(entry as EventGroup), event_row):
			return true
		if entry is EventRow and _holds((entry as EventRow).sub_events, event_row):
			return true
	return false


## One level of scope_names_of's walk; `walked` keeps a resource met twice from being walked twice.
static func _collect_scope_names(entries: Variant, names: Dictionary, walked: Dictionary) -> void:
	if not (entries is Array):
		return
	for entry: Variant in entries:
		if not (entry is Resource) or walked.has(entry):
			continue
		walked[entry] = true
		if entry is EventRow:
			var event_row: EventRow = entry as EventRow
			for action: Resource in event_row.actions:
				if action is ACEAction and str((action as ACEAction).ace_id).begins_with("SetLocal"):
					var ace: ACEAction = action as ACEAction
					var action_params: Dictionary = ace.params if not ace.params.is_empty() else ace.parameters
					_add_scope_name(str(action_params.get("name", "")), names)
			for local: LocalVariable in event_row.local_variables:
				if local != null:
					_add_scope_name(local.name, names)
			for filter: PickFilter in event_row.pick_filters:
				if filter != null:
					_add_scope_name(filter.iterator_name, names)
					_add_scope_name(filter.index_name, names)
			for parameter: String in event_row.trigger_args.split(","):
				_add_scope_name(parameter, names)
			if not event_row.trigger_id.is_empty():
				for parameter: String in str(EventSheetTriggerResolver.resolve_trigger(event_row).get("args", "")).split(","):
					_add_scope_name(parameter, names)
			_collect_scope_names(event_row.sub_events, names, walked)
			continue
		if entry is EventFunction:
			var function: EventFunction = entry as EventFunction
			for param: ACEParam in function.params:
				if param != null:
					_add_scope_name(param.id, names)
			for parameter: String in function.parameters:
				_add_scope_name(parameter, names)
			for local_name: Variant in function.local_variables.keys():
				_add_scope_name(str(local_name), names)
		for key: String in ["events", "rows"]:
			_collect_scope_names((entry as Resource).get(key), names, walked)


## Adds the name a parameter or local spelling declares: `body: Node2D = null` declares `body`.
static func _add_scope_name(spelling: String, names: Dictionary) -> void:
	var scope_name: String = spelling.get_slice("=", 0).get_slice(":", 0).strip_edges()
	if scope_name.is_valid_identifier():
		names[scope_name] = true


## A purely STRUCTURAL GDScript syntax error in `code` - unbalanced ()/[]/{}, a mismatched bracket, or an
## unterminated string - or "" when structurally sound. These are ALWAYS errors regardless of whether the
## identifiers are declared, so the editor can hard-block committing them with ZERO false positives (unlike
## the symbol-aware lint, which flags runtime-only refs like a $spawned node or a dynamic var). Brackets
## and quotes inside strings and `#` comments are skipped so they don't miscount; `\` escapes and triple
## quoted strings are handled. Context-free + pure → unit-testable; the always-on companion to lint().
static func structural_syntax_error(code: String) -> String:
	var openers: PackedStringArray = PackedStringArray()   # stack of open-bracket chars
	var open_lines: PackedInt32Array = PackedInt32Array()  # the line each opener sits on (for the message)
	var closer_to_opener: Dictionary = {")": "(", "]": "[", "}": "{"}
	var i: int = 0
	var n: int = code.length()
	var line: int = 1
	while i < n:
		var ch: String = code[i]
		if ch == "\n":
			line += 1
			i += 1
		elif ch == "#":
			while i < n and code[i] != "\n":
				i += 1  # skip the comment to end of line
		elif ch == "\"" or ch == "'":
			var start_line: int = line
			var quote: String = ch
			if code.substr(i, 3) == quote.repeat(3):
				# Triple-quoted (multi-line) string.
				i += 3
				var triple_closed: bool = false
				while i < n:
					if code.substr(i, 3) == quote.repeat(3):
						i += 3
						triple_closed = true
						break
					if code[i] == "\\":
						i += 2
						continue
					if code[i] == "\n":
						line += 1
					i += 1
				if not triple_closed:
					return "Unterminated multi-line string starting on line %d." % start_line
			else:
				i += 1
				var closed: bool = false
				while i < n:
					if code[i] == "\\":
						i += 2
						continue
					if code[i] == quote:
						i += 1
						closed = true
						break
					if code[i] == "\n":
						break  # a single-line string can't span lines
					i += 1
				if not closed:
					return "Unterminated string (missing closing %s) on line %d." % [quote, start_line]
		elif ch == "(" or ch == "[" or ch == "{":
			openers.append(ch)
			open_lines.append(line)
			i += 1
		elif ch == ")" or ch == "]" or ch == "}":
			if openers.is_empty():
				return "Unmatched closing \"%s\" on line %d." % [ch, line]
			if openers[openers.size() - 1] != str(closer_to_opener[ch]):
				return "Mismatched bracket \"%s\" on line %d." % [ch, line]
			openers.remove_at(openers.size() - 1)
			open_lines.remove_at(open_lines.size() - 1)
			i += 1
		else:
			i += 1
	if not openers.is_empty():
		return "Unclosed \"%s\" from line %d - add its closing bracket." % [openers[openers.size() - 1], open_lines[open_lines.size() - 1]]
	return ""


## The throwaway probe script used for linting: host-class extends + sheet symbol stubs + the code.
## `typed` writes the sheet's variables with the types they were declared with and its functions with
## their real signatures (see typed_variable_lines / typed_function_lines), so Godot's own analyzer
## judges the kinds of value; `extra_lines` goes in front of the code (stand-ins for `$Node`
## references). The default keeps the untyped stand-ins every existing caller was written against.
static func build_probe_source(code: String, in_flow: bool, sheet: EventSheetResource, typed: bool = false, extra_lines: PackedStringArray = PackedStringArray(), only_named: bool = false) -> String:
	var lines: PackedStringArray = PackedStringArray()
	# A project class (`extends Player`) is what the real script extends too, so its members and its `self` are
	# the real ones. A class that will not load fails every probe, which is what pauses the check.
	var host_class: String = sheet.host_class if sheet != null and (ClassDB.class_exists(sheet.host_class)
			or _global_class_names().has(sheet.host_class)) else "RefCounted"
	# Behavior sheets compile to Node components with a typed `host` accessor - the probe
	# script mirrors that so `host.member` references lint correctly.
	if sheet != null and sheet.behavior_mode:
		lines.append("extends Node")
		lines.append("var host: %s = null" % host_class)
	else:
		lines.append("extends %s" % host_class)
	for enum_row in _sheet_enums(sheet):
		lines.append(EventSheetCompiler._emit_enum_line(enum_row))
	if sheet != null:
		for entry in sheet.events:
			if entry is SignalRow and (entry as SignalRow).enabled:
				lines.append(EventSheetCompiler._emit_signal_line(entry))
	# A class written inside the sheet is a type the rows use (`var edge: Edge`, `Array[Edge]`), so the probe
	# carries it as the file holds it; without it every row naming one would fail to load.
	if sheet != null:
		for entry in sheet.events:
			if entry is InnerClassRow:
				lines.append_array(EventSheetCompiler.inner_class_lines(entry as InnerClassRow))
			elif entry is RawCodeRow and _is_class_block((entry as RawCodeRow).code):
				lines.append_array((entry as RawCodeRow).code.split("
"))
	if typed:
		lines += typed_variable_lines(sheet) + typed_function_lines(sheet, "\n".join(lines + extra_lines) + code if only_named else "")
	else:
		for variable_name in _sheet_variable_names(sheet):
			lines.append("var %s" % variable_name)
		for function_name in _sheet_function_names(sheet):
			lines.append("func %s(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null, _g = null, _h = null) -> Variant: return null" % function_name)
	lines.append_array(extra_lines)
	lines.append_array(_undeclared_member_lines(code, "\n".join(lines)))
	if in_flow:
		lines.append("func __eventsheet_lint() -> void:")
		for code_line: String in code.split("\n"):
			lines.append("\t" + code_line)
		lines.append("\tpass")
	else:
		for code_line: String in code.split("\n"):
			lines.append(code_line)
	return "\n".join(lines)


## The names a stateful verb's line reads that its row declares beside it in the compiled file (a clock, a
## flag, a helper function: `__held_ab12`, `__before_ab12`), declared here for the stand-in script. The
## verb's own member lines are not in the line being checked, so without them Godot would print a parse
## error for a row that is fine. A name the code declares itself (a local, a loop's item, a lambda's
## parameter) or `declared` already holds is left alone.
static func _undeclared_member_lines(code: String, declared: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	# `delta` is the frame's seconds a tick handler is given; a line read on its own (a held-for row) has no
	# function around it to give it.
	if RegEx.create_from_string("\\bdelta\\b").search(code) != null and RegEx.create_from_string("\\b(?:var|func|const)\\s+delta\\b|[(,]\\s*delta\\s*[:,)=]").search(code + "\n" + declared) == null:
		out.append("var delta: float = 0.0")
	if not code.contains("__"):
		return out
	var skip: Dictionary = {}
	for found: RegExMatch in RegEx.create_from_string("(?:\\bvar|\\bfor|\\bconst)\\s+(__\\w+)").search_all(code):
		skip[found.get_string(1)] = true
	for found: RegExMatch in RegEx.create_from_string("\\bfunc\\s*(\\w*)\\s*\\(([^)]*)\\)").search_all(code):
		for parameter: String in found.get_string(2).split(","):
			skip[parameter.strip_edges().get_slice(":", 0).get_slice("=", 0).strip_edges()] = true
		if found.get_string(1).begins_with("__"):
			skip[found.get_string(1)] = true
	for found: RegExMatch in RegEx.create_from_string("\\b(__[A-Za-z][A-Za-z0-9_]*)\\b(\\s*\\()?").search_all(code):
		var name: String = found.get_string(1)
		if skip.has(name) or name.ends_with("__") or name.begins_with("__row_") or name == "__eventsheet_lint":
			continue
		skip[name] = true
		if RegEx.create_from_string("(?:var|func|const)\\s+" + name + "\\b").search(declared) != null:
			continue
		if found.get_string(2).is_empty():
			out.append("var %s" % name)
		else:
			out.append("func %s(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null, _g = null, _h = null) -> Variant: return null" % name)
	return out


## Whether a verbatim block is a class written in the file: a `class Name:` line at the left edge with
## nothing but comments and its own indented body around it.
static func _is_class_block(code: String) -> bool:
	var has_class: bool = false
	for line: String in code.split("
"):
		if line.is_empty() or line.begins_with("	") or line.begins_with("#"):
			continue
		if line.begins_with("class "):
			has_class = true
			continue
		return false
	return has_class


## Members of the type the dotted token resolves to:
## - `host` (behavior sheets) → the declared host class
## - a sheet variable with a known class type → that class
## - `$NodeName` → the global script class of the same name (the behavior child-node
##   convention), including its script-declared methods/properties + base class members
## Unresolvable tokens return [] (no wrong suggestions).
static func dot_completion_candidates(token: String, sheet: EventSheetResource) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var seen: Dictionary = {}
	if token == "host" and sheet != null and sheet.behavior_mode:
		_add_class_members(candidates, seen, sheet.host_class)
		return candidates
	# Sheet enums: `State.` offers the members.
	if sheet != null:
		for enum_row in _sheet_enums(sheet):
			if enum_row.enum_name == token:
				for member: String in enum_row.members:
					_add_candidate(candidates, seen, CodeEdit.KIND_CONSTANT, member.get_slice("=", 0).strip_edges())
				return candidates
	if token.begins_with("$"):
		var class_path: String = _global_class_path(token.substr(1))
		if not class_path.is_empty():
			var script: Script = load(class_path) as Script
			if script != null:
				for method_info in script.get_script_method_list():
					var method_name: String = str(method_info.get("name", ""))
					if not method_name.is_empty() and not method_name.begins_with("_"):
						_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, method_name)
				for signal_info in script.get_script_signal_list():
					var script_signal: String = str(signal_info.get("name", ""))
					if not script_signal.is_empty():
						_add_candidate(candidates, seen, CodeEdit.KIND_SIGNAL, script_signal)
				for property_info in script.get_script_property_list():
					var property_name: String = str(property_info.get("name", ""))
					if not property_name.is_empty() and not property_name.begins_with("_") and not property_name.ends_with(".gd"):
						_add_candidate(candidates, seen, CodeEdit.KIND_MEMBER, property_name)
				_add_class_members(candidates, seen, script.get_instance_base_type())
		# Not a registered class: try the OPEN SCENE's actual nodes ($Child completes its
		# script members, signals and class members).
		if candidates.is_empty():
			var scene_root: Node = _resolve_scene_root()
			if scene_root != null:
				var child: Node = EventSheetNodeReference.node_of(scene_root, sheet, token)
				if child != null:
					var child_script: Script = child.get_script() as Script
					if child_script != null:
						for method_info in child_script.get_script_method_list():
							var script_method: String = str(method_info.get("name", ""))
							if not script_method.is_empty() and not script_method.begins_with("_"):
								_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, script_method)
						for signal_info in child_script.get_script_signal_list():
							_add_candidate(candidates, seen, CodeEdit.KIND_SIGNAL, str(signal_info.get("name", "")))
					_add_class_members(candidates, seen, child.get_class())
		return candidates
	# A sheet variable with a declared class type → that class's members.
	if sheet != null:
		var type_name: String = ""
		if sheet.variables.has(token):
			type_name = str((sheet.variables[token] as Dictionary).get("type", ""))
		for entry in sheet.events:
			if entry is LocalVariable and (entry as LocalVariable).name == token:
				type_name = (entry as LocalVariable).type_name
		# Typed collections (Array[T], Dictionary[K,V]) still complete their CONTAINER
		# members: strip the generic suffix so `my_list.` resolves.
		var container_type: String = type_name
		var generic_index: int = container_type.find("[")
		if generic_index != -1:
			container_type = container_type.substr(0, generic_index).strip_edges()
		if ClassDB.class_exists(container_type):
			_add_class_members(candidates, seen, container_type)
		else:
			# Array/Dictionary/Packed*Array are Variant built-ins, not ClassDB classes, so
			# ClassDB can't enumerate them - offer a curated method set (the same vocabulary
			# the collection Helper ACEs wrap, so completion and the picker agree).
			for member: String in _builtin_collection_members(container_type):
				_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, member)
	return candidates


## Curated method names for the Variant collection types (which ClassDB does not expose).
static func _builtin_collection_members(type_name: String) -> PackedStringArray:
	if type_name == "Dictionary":
		return PackedStringArray(["has", "get", "set", "erase", "clear", "keys", "values",
			"size", "is_empty", "merge", "duplicate", "has_all", "get_or_add"])
	if type_name == "Array" or (type_name.begins_with("Packed") and type_name.ends_with("Array")):
		return PackedStringArray(["append", "append_array", "push_back", "push_front",
			"pop_back", "pop_front", "insert", "remove_at", "erase", "clear", "size",
			"is_empty", "has", "find", "count", "front", "back", "slice", "duplicate",
			"reverse", "sort", "shuffle", "fill", "resize", "max", "min", "pick_random"])
	return PackedStringArray()


## Signature hint for the innermost unclosed call before the caret ("" = none): sheet
## functions show their declared params, host/dotted-class methods come from ClassDB.
##
## The call is read the way the caret reads it (see EventSheetExpressionWalk): `$Sprite.play(` is
## AnimatedSprite2D's play, `Input.get_axis(` is Input's, `velocity.move_toward(` is Vector2's.
static func signature_hint(text_before_caret: String, sheet: EventSheetResource) -> String:
	return str(EventSheetExpressionWalk.hint(text_before_caret, sheet).get("text", ""))


## Signature + plain-word hints for the GDScript global functions an expression author reaches
## for (the event-sheet "what goes in these parentheses" tooltip shown while typing inside
## a call). Sheet functions and host methods resolve above from live reflection; these cover
## the language's own math/utility globals, which reflection can't reach.
const GDSCRIPT_GLOBAL_HINTS: Dictionary = {
	"lerp": "lerp(from, to, weight 0-1) - blends from one value to the other",
	"lerpf": "lerpf(from: float, to: float, weight 0-1)",
	"lerp_angle": "lerp_angle(from: float, to: float, weight 0-1) - blends the SHORT way around a circle",
	"clamp": "clamp(value, min, max) - keeps the value between min and max",
	"clampf": "clampf(value: float, min: float, max: float)",
	"clampi": "clampi(value: int, min: int, max: int)",
	"abs": "abs(x) - the value without its minus sign",
	"sign": "sign(x) - -1, 0, or 1",
	"floor": "floor(x) - round DOWN",
	"ceil": "ceil(x) - round UP",
	"round": "round(x) - round to the nearest whole number",
	"snapped": "snapped(x, step) - round to the nearest step (grids!)",
	"min": "min(a, b, ...) - the smallest",
	"max": "max(a, b, ...) - the largest",
	"pow": "pow(base, exponent) - base to the power of exponent",
	"sqrt": "sqrt(x) - square root",
	"fmod": "fmod(x, y) - remainder of x / y, for floats",
	"posmod": "posmod(x, y) - remainder that never goes negative (wrapping!)",
	"wrapf": "wrapf(value, min, max) - wraps the value into the range",
	"wrapi": "wrapi(value: int, min, max) - wraps a whole number into the range",
	"remap": "remap(value, in_from, in_to, out_from, out_to) - rescales between ranges",
	"move_toward": "move_toward(from, to, delta) - steps toward the target, never overshoots",
	"deg_to_rad": "deg_to_rad(degrees) - degrees to radians",
	"rad_to_deg": "rad_to_deg(radians) - radians to degrees",
	"sin": "sin(angle in radians)",
	"cos": "cos(angle in radians)",
	"atan2": "atan2(y, x) - the angle to a point, in radians",
	"randf": "randf() - a random float 0-1",
	"randi": "randi() - a random whole number (huge; use % or randi_range)",
	"randf_range": "randf_range(from, to) - a random float in the range",
	"randi_range": "randi_range(from, to) - a random whole number in the range",
	"str": "str(anything) - turns a value into text",
	"int": "int(x) - to a whole number (drops decimals)",
	"float": "float(x) - to a decimal number",
	"is_instance_valid": "is_instance_valid(object) - true when it still exists (not freed)",
}


## The scene root for $-completion: the injected provider (tests), else the editor's
## edited scene, else null (headless/runtime).
static func _resolve_scene_root() -> Node:
	if scene_root_provider.is_valid():
		return scene_root_provider.call() as Node
	if Engine.is_editor_hint():
		return EditorInterface.get_edited_scene_root()
	return null


## Path of a registered global script class (class_name), "" when unknown.
static func _global_class_path(global_class: String) -> String:
	for entry in ProjectSettings.get_global_class_list():
		if str((entry as Dictionary).get("class", "")) == global_class:
			return str((entry as Dictionary).get("path", ""))
	return ""


static func _add_class_members(candidates: Array[Dictionary], seen: Dictionary, member_class: String) -> void:
	if not ClassDB.class_exists(member_class):
		return
	for property_info in ClassDB.class_get_property_list(member_class):
		var property_name: String = str(property_info.get("name", ""))
		if not property_name.is_empty() and not property_name.begins_with("_") and not property_name.contains("/"):
			_add_candidate(candidates, seen, CodeEdit.KIND_MEMBER, property_name)
	for method_info in ClassDB.class_get_method_list(member_class):
		var method_name: String = str(method_info.get("name", ""))
		if not method_name.is_empty() and not method_name.begins_with("_"):
			_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, method_name)
	for signal_info in ClassDB.class_get_signal_list(member_class):
		var signal_name: String = str(signal_info.get("name", ""))
		if not signal_name.is_empty():
			_add_candidate(candidates, seen, CodeEdit.KIND_SIGNAL, signal_name)


## Completion candidates for the block editor: sheet variables, sheet functions, and the
## host class's properties/methods. [{kind: CodeEdit.CodeCompletionKind, label: String}]
static func completion_candidates(sheet: EventSheetResource) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var seen: Dictionary = {}
	for variable_name in _sheet_variable_names(sheet):
		_add_candidate(candidates, seen, CodeEdit.KIND_VARIABLE, variable_name)
	for function_name in _sheet_function_names(sheet):
		_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, function_name)
	for enum_row in _sheet_enums(sheet):
		_add_candidate(candidates, seen, CodeEdit.KIND_CLASS, enum_row.enum_name)
	# Direct children of the open scene complete as $Name references.
	var scene_root: Node = _resolve_scene_root()
	if scene_root != null:
		var host: Node = EventSheetNodeReference.script_node(scene_root, sheet)
		var near: Array[Node] = scene_root.get_children()
		if host != null and host != scene_root:
			near.append_array(host.get_children())
		for child: Node in near:
			if child == host and host != scene_root:
				continue
			var away: String = EventSheetNodeReference.reference_from_host(scene_root, host, child)
			_add_candidate(candidates, seen, CodeEdit.KIND_NODE_PATH, away if not away.is_empty() else EventSheetNodeReference.dollar(str(child.name)))
	if sheet != null:
		for entry in sheet.events:
			if entry is SignalRow and (entry as SignalRow).enabled:
				_add_candidate(candidates, seen, CodeEdit.KIND_SIGNAL, (entry as SignalRow).signal_name)
	if sheet != null and ClassDB.class_exists(sheet.host_class):
		for property_info in ClassDB.class_get_property_list(sheet.host_class):
			var property_name: String = str(property_info.get("name", ""))
			if not property_name.is_empty() and not property_name.begins_with("_") and not property_name.contains("/"):
				_add_candidate(candidates, seen, CodeEdit.KIND_MEMBER, property_name)
		for method_info in ClassDB.class_get_method_list(sheet.host_class):
			var method_name: String = str(method_info.get("name", ""))
			if not method_name.is_empty() and not method_name.begins_with("_"):
				_add_candidate(candidates, seen, CodeEdit.KIND_FUNCTION, method_name)
	return candidates


static func _add_candidate(candidates: Array[Dictionary], seen: Dictionary, kind: int, label: String) -> void:
	if seen.has(label):
		return
	seen[label] = true
	candidates.append({"kind": kind, "label": label})


## Sheet-declared enums (top level and inside groups), enabled only.
static func _sheet_enums(sheet: EventSheetResource) -> Array[EnumRow]:
	var enums: Array[EnumRow] = []
	if sheet != null:
		_collect_sheet_enums(sheet.events, enums)
	return enums


static func _collect_sheet_enums(entries: Array, into: Array[EnumRow]) -> void:
	for entry in entries:
		if entry is EnumRow and (entry as EnumRow).enabled:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_sheet_enums(group.events if not group.events.is_empty() else group.rows, into)


static func _sheet_variable_names(sheet: EventSheetResource) -> Array[String]:
	var names: Array[String] = []
	if sheet == null:
		return names
	for key in sheet.variables.keys():
		names.append(str(key))
	for entry in sheet.events:
		if entry is LocalVariable and not (entry as LocalVariable).name.strip_edges().is_empty():
			# build_probe_source already declares `var host: <Type>` for behaviour sheets, and opening a
			# behaviour .gd recovers that accessor as a `host` variable row - skip it here so the probe
			# script doesn't get a duplicate `var host` (which fails to parse and spuriously errors the lint).
			if sheet.behavior_mode and (entry as LocalVariable).name == "host":
				continue
			names.append((entry as LocalVariable).name)
	names.sort()
	return names


static func _sheet_function_names(sheet: EventSheetResource) -> Array[String]:
	var names: Array[String] = []
	if sheet == null:
		return names
	for function_resource in sheet.functions:
		if function_resource is EventFunction and not (function_resource as EventFunction).function_name.strip_edges().is_empty():
			names.append((function_resource as EventFunction).function_name)
	names.sort()
	return names


## The Variant types GDScript spells by name, plus the two collection kinds a typed array builds on.
const VALUE_TYPE_NAMES: PackedStringArray = [
	"bool", "int", "float", "String", "Vector2", "Vector2i", "Rect2", "Rect2i", "Vector3", "Vector3i",
	"Transform2D", "Vector4", "Vector4i", "Plane", "Quaternion", "AABB", "Basis", "Transform3D",
	"Projection", "Color", "StringName", "NodePath", "RID", "Callable", "Signal", "Dictionary", "Array",
	"PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array",
	"PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array",
]


## Whether the probe can spell `type_name` as a declaration without help: a Variant value type, an engine
## class, a project class (class_name), a sheet enum, or an array of one of those. A name the probe could not
## resolve (an inner class the probe does not declare, a type from a pack that is not loaded) would fail the
## whole probe script, so the variable is declared without a type instead - an untyped stand-in can only
## say less, never something false.
static func is_known_type(type_name: String, enum_names: PackedStringArray, global_classes: Dictionary) -> bool:
	var name_text: String = type_name.strip_edges()
	if name_text.is_empty() or name_text == "Variant" or name_text == "void":
		return false
	if name_text.begins_with("Array[") and name_text.ends_with("]"):
		var element: String = name_text.substr(6, name_text.length() - 7).strip_edges()
		return element != "Variant" and not element.begins_with("Array[") \
			and is_known_type(element, enum_names, global_classes)
	if VALUE_TYPE_NAMES.has(name_text) or ClassDB.class_exists(name_text) or enum_names.has(name_text) \
			or global_classes.has(name_text):
		return true
	var dot: int = name_text.find(".")
	return dot > 0 and ClassDB.class_has_enum(name_text.substr(0, dot), name_text.substr(dot + 1))


## {class_name: true} for every project class, read once per probe build.
static func _global_class_names() -> Dictionary:
	var names: Dictionary = {}
	for entry: Variant in ProjectSettings.get_global_class_list():
		names[str((entry as Dictionary).get("class", ""))] = true
	return names


static func _sheet_enum_names(sheet: EventSheetResource) -> PackedStringArray:
	var enum_names: PackedStringArray = PackedStringArray()
	for enum_row: EnumRow in _sheet_enums(sheet):
		enum_names.append(enum_row.enum_name)
	return enum_names


## `var name: Type` for every variable the sheet declares, with the type each was declared with - the
## sheet's variable table and the variable rows - and a bare `var name` for one whose type is `Variant`,
## inferred (`:=`), untyped, or a name the probe cannot resolve. Sorted like _sheet_variable_names.
static func typed_variable_lines(sheet: EventSheetResource) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if sheet == null:
		return lines
	var enum_names: PackedStringArray = _sheet_enum_names(sheet)
	var classes: Dictionary = _global_class_names()
	var types: Dictionary = {}
	for key: Variant in sheet.variables.keys():
		var descriptor: Variant = sheet.variables[key]
		types[str(key)] = str((descriptor as Dictionary).get("type", "")) if descriptor is Dictionary else ""
	for entry: Variant in sheet.events:
		if entry is LocalVariable and not (entry as LocalVariable).name.strip_edges().is_empty():
			var variable: LocalVariable = entry as LocalVariable
			if sheet.behavior_mode and variable.name == "host":
				continue
			types[variable.name] = "" if variable.inferred_type or variable.untyped else variable.type_name
	var names: Array = types.keys()
	names.sort()
	for variable_name: Variant in names:
		var type_name: String = str(types[variable_name]).strip_edges()
		if is_known_type(type_name, enum_names, classes):
			lines.append("var %s: %s" % [variable_name, type_name])
		else:
			lines.append("var %s" % variable_name)
	return lines


## The `func` line of every sheet function as the compiler writes it - its parameters with their types,
## its return type - and the stub the compiler writes for an empty body, so the probe knows what the real
## script knows. A function naming a type the probe cannot resolve, or whose parameter default is more than
## a literal, keeps the loose eight-optional-arguments stand-in: that one function checks as before. With
## `named_in` only the functions that text names: Godot compiles each one, and one field names few of hundreds.
static func typed_function_lines(sheet: EventSheetResource, named_in: String = "") -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if sheet == null:
		return lines
	var enum_names: PackedStringArray = _sheet_enum_names(sheet)
	var classes: Dictionary = _global_class_names()
	var seen: Dictionary = {}
	var entries: Array[EventFunction] = []
	for function_resource: Variant in sheet.functions:
		if function_resource is EventFunction and not (function_resource as EventFunction).function_name.strip_edges().is_empty():
			entries.append(function_resource as EventFunction)
	entries.sort_custom(func(a: EventFunction, b: EventFunction) -> bool: return a.function_name < b.function_name)
	for event_function: EventFunction in entries:
		if seen.has(event_function.function_name) or not (named_in.is_empty() or named_in.contains(event_function.function_name)):
			continue
		seen[event_function.function_name] = true
		if _function_is_spellable(event_function, enum_names, classes):
			lines.append_array(EventSheetCompiler._function_header_line(event_function).split("\n"))
			lines.append(_stub_body(event_function, enum_names))
		else:
			lines.append("func %s(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null, _g = null, _h = null) -> Variant: return null" % event_function.function_name)
	return lines


## A body that is valid for the return type the function declares: nothing for void, the type's own empty
## value for a Variant value type, `[]` for a typed array, `0` for an enum, `null` for a class or Variant.
## (The compiler's stub for an empty function is `return null`, which a Dictionary or a String return
## does not accept; the probe must load whatever the sheet declares.)
static func _stub_body(event_function: EventFunction, enum_names: PackedStringArray) -> String:
	if event_function.no_return_annotation:
		return "\tpass"
	var type_name: String = EventSheetCompiler._function_return_type_name(event_function).strip_edges()
	if type_name == "void":
		return "\tpass"
	if type_name.begins_with("Array["):
		return "\treturn []"
	if enum_names.has(type_name) or type_name.contains("."):
		return "\treturn 0"
	if VALUE_TYPE_NAMES.has(type_name):
		return "\treturn %s()" % type_name
	return "\treturn null"


static func _function_is_spellable(event_function: EventFunction, enum_names: PackedStringArray, classes: Dictionary) -> bool:
	if event_function.is_async or not event_function.looping_iterator.is_empty():
		return false
	if not event_function.params.is_empty():
		for param: ACEParam in event_function.params:
			if param == null:
				continue
			var type_name: String = param.type_name.strip_edges()
			if not type_name.is_empty() and type_name != "Variant" and not is_known_type(type_name, enum_names, classes):
				return false
			var default_text: String = param.gdscript_default.strip_edges()
			if not default_text.is_empty() and not _is_literal_default(default_text):
				return false
	else:
		for parameter: String in event_function.parameters:
			if parameter.contains("=") or parameter.contains(":"):
				return false
	var named_return: String = event_function.return_type_name.strip_edges()
	if not named_return.is_empty() and named_return != "void" and named_return != "Variant" \
			and not is_known_type(named_return, enum_names, classes):
		return false
	return true


static func _is_literal_default(text: String) -> bool:
	if text.is_valid_int() or text.is_valid_float() or text in ["true", "false", "null", "[]", "{}"]:
		return true
	return text.length() >= 2 and text.begins_with("\"") and text.ends_with("\"") and not text.substr(1, text.length() - 2).contains("\"")
