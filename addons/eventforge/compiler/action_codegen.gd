# EventForge - Action code generation
# Emits GDScript statements for ACE actions.
@tool
class_name EventSheetActionCodegen
extends RefCounted

const LiteralFold := preload("res://addons/eventforge/compiler/literal_fold.gd")


## Generates one action statement from an ACE action. target_default is an enclosing "With node X:"
## scope (see EventSheetCompiler): when set, it fills the action's "On node" target if the author left it on
## the host, so a scoped action inlines to that node.
static func generate_action(action: ACEAction, target_default: String = "", host_default: String = "") -> String:
	if action == null or not action.enabled:
		return ""

	# Resolve the template: a baked one (custom/addon ACEs) wins over the descriptor registry, so
	# reflection ACEs with @ace_codegen_template compile even though they have no ACEDescriptor.
	var template: String = action.codegen_template
	if template.strip_edges().is_empty():
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(action.provider_id, action.ace_id)
		if descriptor == null:
			return ""
		template = descriptor.codegen_template

	var params: Dictionary = _params_with_scope_target(action, target_default, template)
	params = _params_with_host(params, host_default, template)
	params = _params_with_blank_defaults(action, params)
	# A value the file wrote over several lines goes back on those lines while it reads as it did.
	if not action.written_params.is_empty():
		params = params.duplicate()
		for written_id: Variant in action.written_params.keys():
			if params.get(written_id) is String:
				params[written_id] = EventForgeValueLines.written(str(params[written_id]), action.written_params[written_id])
	if action.folds_literals:
		template = LiteralFold.fold_template(template, params)
	if action.ace_id == "EmitSignal" and template.begins_with("{signal_name}.emit("):
		var by_name: String = _emit_by_name(str(params.get("signal_name", "")), str(params.get("args", "")))
		if not by_name.is_empty():
			return by_name
	if template.contains("{%s}" % STARTING_VALUE_SLOT) or template.contains("{%s}" % EVERY_STARTING_VALUE_SLOT):
		return _starting_value_line(template, params, starting_values)
	# A call written over several lines whose values could not be kept one by one goes back on those lines
	# while the row still writes the statement it was read as.
	return EventForgeValueLines.written(_apply_template(template, params),
		action.written_params.get(EventForgeValueLines.STATEMENT, {}))


## The statement for an Emit Signal row that saved its signal's name in quotes, as sheets made before the
## template changed did: the line those sheets wrote, since a quoted name has no `.emit`. "" for a row
## that names its signal as a bare identifier.
static func _emit_by_name(signal_name: String, arguments: String) -> String:
	var name: String = signal_name.strip_edges().trim_prefix("&")
	if name.length() < 3 or not name[0] in ["\"", "'"] or not name.ends_with(name[0]) \
			or not name.substr(1, name.length() - 2).is_valid_identifier():
		return ""
	if arguments.strip_edges().is_empty():
		return "emit_signal(&%s)" % name
	return "emit_signal(&%s, %s)" % [name, arguments]


## The two slots a row never fills itself, because the answer is already written in the file: the
## value a variable's declaration starts it on. Reset Variable writes `{var_name} = {starting_value}`
## and Reset Variables writes `{every_starting_value}`, and the compiler fills both from the sheet it
## is compiling (EventSheetCompiler.declared_starting_values), so the starting value is typed once - on
## the declaration - and a change to it changes what the reset writes.
const STARTING_VALUE_SLOT: String = "starting_value"
const EVERY_STARTING_VALUE_SLOT: String = "every_starting_value"

## What the sheet being compiled declares, as EventSheetCompiler.declared_starting_values answers it:
## {variable name: {"value": the code its declaration starts it on, "every": whether Reset
## Variables puts it back}}. Set at the start of every compile and cleared at the end; empty outside
## one, which is what a code echo with no sheet behind it sees.
static var starting_values: Dictionary = {}

## The variables a Reset row named that the sheet does not declare, gathered during a compile so the
## compiler can say so - a row that writes nothing has to explain itself somewhere.
static var unresolved_starting_values: PackedStringArray = PackedStringArray()


## A Reset row's line against declarations the CALLER read, for the places that show a row's code
## with no compile running - the parameter dialog's IN CODE line reads the open sheet itself.
static func starting_value_line(action: ACEAction, declared: Dictionary) -> String:
	if action == null:
		return ""
	var template: String = action.codegen_template
	if template.strip_edges().is_empty():
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(action.provider_id, action.ace_id)
		template = "" if descriptor == null else descriptor.codegen_template
	return _starting_value_line(template, _get_params(action), declared)


## A Reset row's line against the declarations `declared` holds. "" when there is nothing to write -
## a variable the sheet does not declare, or a sheet with no variable to put back - and the compiler
## leaves an empty action out, the way it leaves out every row that writes nothing.
static func _starting_value_line(template: String, params: Dictionary, declared: Dictionary) -> String:
	if template.contains("{%s}" % EVERY_STARTING_VALUE_SLOT):
		var assignments: PackedStringArray = PackedStringArray()
		for variable_name: Variant in declared.keys():
			var entry: Dictionary = declared[variable_name] as Dictionary
			if bool(entry.get("every", false)):
				assignments.append("%s = %s" % [str(variable_name), str(entry.get("value", "null"))])
		var filled_every: Dictionary = params.duplicate()
		filled_every[EVERY_STARTING_VALUE_SLOT] = "\n".join(assignments)
		return "" if assignments.is_empty() else _apply_template(template, filled_every)
	var named: String = str(params.get("var_name", "")).strip_edges()
	if not declared.has(named):
		if not named.is_empty() and not unresolved_starting_values.has(named):
			unresolved_starting_values.append(named)
		return ""
	var filled: Dictionary = params.duplicate()
	filled[STARTING_VALUE_SLOT] = str((declared[named] as Dictionary).get("value", "null"))
	return _apply_template(template, filled)


## Fills in the parameters a saved row never answered, but ONLY the ones whose shipped answer is
## nothing at all. This is what lets an already-shipped row grow an OPTIONAL trailing parameter
## without rewriting anybody's sheet: a row saved before the parameter existed has no value for it,
## and without this its slot would be left in the emitted file as the literal text `{name}`. Blank
## defaults only, so a row that omitted a parameter with a real default keeps whatever it emitted
## before - this can add nothing but emptiness where broken text used to go.
static func _params_with_blank_defaults(action: ACEAction, params: Dictionary) -> Dictionary:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(action.provider_id, action.ace_id)
	if descriptor == null:
		return params
	var filled: Dictionary = params
	for parameter: ACEParam in descriptor.params:
		if params.has(parameter.id) or not (parameter.default_value is String):
			continue
		if not str(parameter.default_value).is_empty():
			continue
		if filled == params:
			filled = params.duplicate()
		filled[parameter.id] = ""
	return filled


## Returns the action's params, with a "With node X:" scope's target folded in when applicable: the
## scope is active (target_default set), the template actually has a `{target.}` / `{target}` slot, and
## the author left the target on the host (blank, or the "self" default of the group/meta ACEs). An
## explicit target the author chose is never overridden, and non-targetable actions pass through
## untouched. Non-mutating - a copy is returned so the action resource is never altered.
static func _params_with_scope_target(action: ACEAction, target_default: String, template: String) -> Dictionary:
	var params: Dictionary = _get_params(action)
	if target_default.strip_edges().is_empty():
		return params
	if not (template.contains("{target.}") or template.contains("{target}")):
		return params
	var current: String = str(params.get("target", "")).strip_edges()
	if not (current.is_empty() or current == "self"):
		return params
	var injected: Dictionary = params.duplicate()
	injected["target"] = target_default
	return injected


## Folds the behavior-mode host accessor into the params for templates using the {host.}/{host}
## idiom, so a node-scoped ACE authored in a behavior calls on the parent host (e.g.
## `{host.}move_and_slide()` -> `host.move_and_slide()`). An empty host_default (every non-behavior
## sheet) leaves the key absent, so {host.} drops to nothing and the call stays bare - byte-stable.
## An author-supplied "host" param (none of the built-ins define one) is never overridden. The lifter
## already round-trips this idiom (ace_lifter._optional_prefix_variants), exactly as for {target.}.
static func _params_with_host(params: Dictionary, host_default: String, template: String) -> Dictionary:
	if host_default.strip_edges().is_empty():
		return params
	if not (template.contains("{host.}") or template.contains("{host}")):
		return params
	if params.has("host"):
		return params
	var injected: Dictionary = params.duplicate()
	injected["host"] = host_default
	return injected

## Applies `{param}`, optional-comma `{, param}`, and optional-prefix `{param.}` substitutions in a
## SINGLE left-to-right pass. The optional-prefix idiom (dot INSIDE the braces) emits `<value>.` only
## when the value is non-empty, else nothing - so `{target.}play()` is `play()` for an empty target
## (the host) and `$Enemy.play()` for a set one. The dot lives inside the braces precisely so it
## cannot collide with the ordinary `{target}.foo` pattern (dot outside), which keeps emitting `.foo`.
## Param VALUES are opaque - a value that itself contains `{...}` is emitted verbatim and never
## re-scanned (an earlier iterative replace() pass corrupted such values, e.g. "{a}-{b}" with
## a="{b}", b="X" produced "X-X" instead of "{b}-X"). Unknown plain `{key}` placeholders are kept
## literal; an unresolved optional `{, key}` or `{key.}` is dropped (matching the old trailing strip).
static var _template_re: RegEx

## The OPTIONAL SEGMENT idiom, in its two spellings:
##
##     {?key}…{/key}          keep this when `key` has a non-blank value
##     {?key=word}…{/key}     keep this when `key` reads exactly `word`
##
## and drop the whole segment - marks and all - when it does not. The second spelling is what a
## STATED CHOICE compiles through: a dropdown's two answers are both words a reader picked, so
## neither of them is "blank", and the row has to say which one it is either way.
##
## THE THREE SLOT IDIOMS ABOVE FILL A HOLE; THIS ONE CHOOSES A SHAPE. A read with a fallback is a
## different line from a read without one (`get_file_as_string(p)` against the file_exists ternary
## around it), and a write that makes its folder first is a different line from one that does not -
## so the choice cannot be spelled as a value dropped into a hole. It is spelled as a segment,
## because the alternative was two verbs for one sentence, and a reader who clears a field expects
## the sentence to go back to what it was rather than to need a different word.
##
## A SEGMENT IS NEVER NESTED and never re-scanned. The inner text is emitted through the ordinary
## slot pass exactly as if it had been written inline, so a param value that happens to contain
## `{?…}` is a value, not a segment - the same opacity the slot pass already promises.
static var _segment_re: RegEx


## Collapses every optional segment of a template against the values a row holds. Public because the
## expression picker fills a template too, and a shape that changed in one place and not the other
## would be two answers to one question.
static func collapse_optional_segments(template: String, params: Dictionary) -> String:
	if not template.contains("{?"):
		return template
	if _segment_re == null:
		_segment_re = RegEx.new()
		_segment_re.compile("\\{\\?([A-Za-z_][A-Za-z0-9_]*)(=[^}]*)?\\}([\\s\\S]*?)\\{/\\1\\}")
	var result: String = ""
	var cursor: int = 0
	for hit: RegExMatch in _segment_re.search_all(template):
		result += template.substr(cursor, hit.get_start() - cursor)
		var key_name: String = hit.get_string(1)
		var wanted: String = hit.get_string(2)
		var held: String = str(params.get(key_name, "")).strip_edges()
		var keep: bool = not held.is_empty()
		if wanted.begins_with("="):
			keep = held == wanted.substr(1)
		if keep:
			result += hit.get_string(3)
		cursor = hit.get_end()
	result += template.substr(cursor)
	return result


static func _apply_template(template: String, params: Dictionary) -> String:
	template = collapse_optional_segments(template, params)
	if _template_re == null:
		_template_re = RegEx.new()
		_template_re.compile("\\{(,?)\\s*([A-Za-z_][A-Za-z0-9_]*)(\\.?)\\}")
	var result: String = ""
	var cursor: int = 0
	for hit: RegExMatch in _template_re.search_all(template):
		result += template.substr(cursor, hit.get_start() - cursor)
		var is_optional_comma: bool = hit.get_string(1) == ","
		var key_name: String = hit.get_string(2)
		var is_optional_prefix: bool = hit.get_string(3) == "."
		if params.has(key_name):
			var value: String = str(params[key_name])
			if is_optional_prefix:
				var trimmed: String = value.strip_edges()
				result += "" if trimmed.is_empty() else trimmed + "."
			elif is_optional_comma:
				result += "" if value.is_empty() else ", " + value
			else:
				if _drops_name_mark(result, value):
					result = result.substr(0, result.length() - 1)
				result += value
		elif not is_optional_comma and not is_optional_prefix:
			result += hit.get_string(0)  # leave an unknown plain {key} literal
		cursor = hit.get_end()
	result += template.substr(cursor)
	return result


## Whether a slot value is a variable or an expression rather than a typed name: not empty and not a
## quoted (or already marked) literal. The `&` in front of its slot has nothing to make a StringName of.
static func is_plain_value(value: String) -> bool:
	var shown: String = value.strip_edges()
	return not (shown.is_empty() or shown.begins_with("\"") or shown.begins_with("'") or shown.begins_with("&"))


## Whether the `&` a template writes in front of a slot (`Input.is_action_pressed(&{action})`) stays.
## The `&` makes a StringName out of a quoted name, so it belongs to a typed name: `&"jump"`. A
## variable or any other expression already holds its value (`fire_control`, `Settings.setting_value(...)`),
## and `&fire_control` is not GDScript - so the mark is left off and Godot reads the plain value the
## same way, since every call that takes a StringName takes a String as well. The templates do not
## change; a typed name still writes exactly the bytes it always wrote.
static func _drops_name_mark(written: String, value: String) -> bool:
	if not written.ends_with("&") or written.ends_with("&&"):
		return false
	if not is_plain_value(value):
		return false
	# Only a mark that opens an argument is a StringName mark: `(&{a}`, `, &{b}` and `[&{c}` - never
	# the bit-and of `x &{y}`, which no template writes.
	var before: String = written.substr(0, written.length() - 1).strip_edges(false, true)
	return before.is_empty() or before.ends_with("(") or before.ends_with(",") or before.ends_with("[") or before.ends_with("=") or before.ends_with(":")


## The values of a row whose template ends in a chain of optional commas (`{, width}{, antialiased}`),
## with every blank optional that stands BEFORE the last given one filled from `defaults` (field id to
## its declared default). A call has no way to leave an argument out of the middle, so a call written
## as `draw_rect(r, c, , 2.0)` is not GDScript; giving a later argument therefore writes the earlier
## ones with the values the call would have taken anyway. A chain with nothing given after a blank is
## left alone, so a short call still writes the short call. Returns `values` itself when nothing needs
## filling.
static func settle_optional_commas(template: String, values: Dictionary, defaults: Dictionary) -> Dictionary:
	if not template.contains("{,"):
		return values
	var chain: Array[String] = []
	for found: RegExMatch in RegEx.create_from_string("\\{,\\s*([A-Za-z_][A-Za-z0-9_]*)\\}").search_all(template):
		chain.append(found.get_string(1))
	var last_given: int = -1
	for index: int in chain.size():
		if not str(values.get(chain[index], "")).strip_edges().is_empty():
			last_given = index
	var settled: Dictionary = values
	var copied: bool = false
	for index: int in last_given:
		var field: String = chain[index]
		if str(values.get(field, "")).strip_edges().is_empty() and not str(defaults.get(field, "")).strip_edges().is_empty():
			if not copied:
				copied = true
				settled = values.duplicate()
			settled[field] = str(defaults[field])
	return settled


## Returns action params while preserving backwards compatibility with the first PR scaffold.
static func _get_params(action: ACEAction) -> Dictionary:
	if not action.params.is_empty():
		return action.params
	return action.parameters


## Sets `starting_values` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_starting_values(value: Dictionary) -> void:
	starting_values = value


## Sets `unresolved_starting_values` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_unresolved_starting_values(value: PackedStringArray) -> void:
	unresolved_starting_values = value
