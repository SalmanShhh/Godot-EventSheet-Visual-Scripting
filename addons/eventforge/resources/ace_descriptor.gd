# EventForge - ACEDescriptor resource
# Defines a registerable trigger, condition, action, or expression.
@tool
class_name ACEDescriptor
extends Resource

enum ACEType {
	TRIGGER,
	CONDITION,
	ACTION,
	EXPRESSION
}

@export var ace_type: ACEType = ACEType.ACTION
@export var provider_id: String = "Core"
@export var ace_id: String = ""
@export var display_name: String = ""
@export var list_name: String = ""
@export var listName: String = "" # event-sheet-style alias.
@export var description: String = ""
@export_multiline var display_text: String = ""
@export_multiline var displayText: String = "" # event-sheet-style alias.
@export var category: String = ""
## Godot class/namespace this ACE belongs to (e.g. "CharacterBody2D", "Area2D", "Node").
## When set, the ACE picker groups the entry under this node type instead of its category.
@export var node_type: String = ""
## Stateful conditions ("Every X seconds"/latches): a class member the compiler
## declares per applied instance ({uid} is baked fresh at apply), plus lines emitted
## before the if (prelude) and just inside it (on_true). Params substitute like the
## main template. Prefer the fluent `.stateful(member, prelude, on_true)`.
var member_template: String = ""
var codegen_prelude: String = ""
var codegen_on_true: String = ""
## Emitted after the event's whole body (actions + sub-events) - the "run finished" hook
## stateful gates like Once At A Time reset on.
var codegen_on_exit: String = ""
## Edge-gate conditions (Trigger Once style): the compiler HOISTS this term to the END of the emitted
## `and` chain regardless of which condition cell it occupies, so short-circuiting guarantees it is
## reached exactly when the row's other conditions are true - the property a "was I reached last
## tick?" state test depends on. Set via the fluent `.evaluated_last()`.
var evaluate_last: bool = false
## Rich-text declaration (see rich_text_when): the sheet renders this ACE's string params
## as BBCode effects when the param named rich_when_param holds exactly rich_when_value.
## Blank = never value-triggered rich (a bbcode_text param hint still counts as rich).
var rich_when_param: String = ""
var rich_when_value: String = ""
## Looping condition (the event-sheet "is looping" idea, the builtin twin of `## @ace_looping`):
## the template returns a COLLECTION instead of a bool, and applying the condition lands a pick
## filter on the event, so its actions run once per item under this iterator name. Set via the
## fluent `.looping("line")`.
var is_looping: bool = false
var looping_iterator: String = "item"
## "front" or "back" for a DRAIN loop (set via `.draining("front")`): the loop takes each item off that
## end of the list as it uses it, rather than walking a copy. "" for every other looping condition.
var looping_drain: String = ""
@export var nodeType: String = "" # event-sheet-style alias for node_type.
@export var params: Array[ACEParam] = []
@export var signal_name: String = ""
@export var return_type: int = TYPE_NIL
@export var codegen_template: String = ""
## Deprecation (a stability covenant): a deprecated ACE KEEPS COMPILING so existing sheets never
## break, but it is hidden from the picker (can't be added anew) and flagged on hover with its suggested
## replacement. Set inline via `.deprecated("Use X instead", "Provider::NewId")`. replacement_ace_id is the
## "<provider>::<ace_id>" of what to use instead (optional).
@export var is_deprecated: bool = false
@export var deprecation_message: String = ""
@export var replacement_ace_id: String = ""
## Featured everyday verb: the picker renders it bold and floats it to the top of its
## category (the event-sheet "highlight"). Set inline via `.featured()`.
@export var is_featured: bool = false
## Words a reader types for this row that its name and help do not hold ("slow", "lag", "profiler").
## They ride in the definition's `tags` metadata, the same place a pack's `@ace_tags` words go, so the
## picker's search reads builtin and pack rows alike. Set inline via `.tagged("slow lag profiler")`.
@export var search_tags: PackedStringArray = PackedStringArray()

## THE FORWARDING ADDRESS - where the newer spelling of this verb lives, and nothing else.
##
## A superseded verb carries exactly three facts, because those are exactly the three a rewritten
## row needs to be COMPLETE the moment it lands, and a fourth would turn a forwarding address into a
## scripting language for edits:
##   - `successor_ace_id`         the "<provider>::<ace_id>" that replaced this one;
##   - `successor_param_renames`  what this row's parameters are called over there ({old: new});
##   - `successor_param_defaults` a value for each parameter the old row never had ({new: value}).
## A parameter the successor does not have is simply not carried; a parameter whose name did not
## change needs no entry.
##
## SET AT CONSTRUCTION, NEVER AFTER. Descriptors are normalized once and shared for the whole
## session, so this is filled by `.succeeded_by(...)` on the builder call (or, for a pack, by the
## `## @ace_succeeded_by(...)` annotation as its definition is generated) and read as plain data
## everywhere else - the picker, the sheet's help strip, the Doctor and the migrate dialog all read
## this one source rather than each keeping a table of their own.
##
## IT IS NOT DEPRECATION, and the two are deliberately separate. A verb may be superseded and still
## be a perfectly ordinary thing to have written; a verb may be deprecated with nowhere to go.
## `.deprecated()` hides a verb from the picker; this says only where the newer spelling lives, and
## the old row keeps compiling byte-for-byte either way.
@export var successor_ace_id: String = ""
@export var successor_param_renames: Dictionary = {}
@export var successor_param_defaults: Dictionary = {}

## PROJECT-SCOPED: this row's choices come out of the open project, not out of this vocabulary. A
## shader dial is the case it exists for - only a `.gdshader` can say what its dials are called, and
## the whole point of the row is that the reader never types that name. Set inline via
## `.project_scoped()`. Two consequences, both of them the same rule:
##   - the picker offers the COPIES it builds from the open scene and never the bare descriptor,
##     which could only ask for the name back;
##   - the reverse index leaves its template alone, because deciding that a line means this row takes
##     a question only the project can answer - the family's own matcher asks it, and a line nobody
##     can say more about keeps whichever row it already had.
## The row compiles and lifts exactly like any other; this changes only who is allowed to offer it.
@export var is_project_scoped: bool = false

## Curated poll -> signal-twin map (the shared "reactivity" datum): the handful of polling CONDITIONS
## that have a clean reactive trigger, so the editor can nudge "react to a signal instead of checking
## this every frame". Keyed "<provider>::<ace_id>" -> {trigger_id, trigger_name}. Deliberately omits
## conditions with NO real signal twin - is_on_floor (Godot has no floor signal) and held input-action
## polls (no per-action signal) - because suggesting one there would be cargo-cult, not idiomatic.
const REACTS_TO: Dictionary = {
	"Core::IsTimerStopped": {"trigger_id": "OnTimeout", "trigger_name": "On Timeout"},
	"Core::OverlapsBody": {"trigger_id": "OnBodyEntered", "trigger_name": "On Body Entered"},
	"Core::OverlapsArea": {"trigger_id": "OnAreaEntered", "trigger_name": "On Area Entered"},
	"Core::HasOverlappingBodies": {"trigger_id": "OnBodyEntered", "trigger_name": "On Body Entered"},
	"Core::HasOverlappingAreas": {"trigger_id": "OnAreaEntered", "trigger_name": "On Area Entered"},
	"Core::IsAnimationPlaying": {"trigger_id": "OnAnimationFinished", "trigger_name": "On Animation Finished"},
	"Core::IsSpriteAnimationPlaying": {"trigger_id": "OnAnimationFinished", "trigger_name": "On Animation Finished"},
	"Core::IsButtonPressed": {"trigger_id": "OnButtonPressed", "trigger_name": "On Pressed"},
}


## The reactive trigger that replaces a polling condition, or {} if none. The single lookup the picker
## tip - and later the Project Doctor / inline hint - all read, so the nudge is defined once.
static func reactive_alternative(provider_id: String, ace_id: String) -> Dictionary:
	return REACTS_TO.get("%s::%s" % [provider_id, ace_id], {})


## Returns the display label used in ACE pickers.
func get_list_name() -> String:
	if not list_name.is_empty():
		return list_name
	if not listName.is_empty():
		return listName
	if not display_name.is_empty():
		return display_name
	return ace_id


## Returns the template used for human-friendly summaries.
func get_display_text() -> String:
	if not display_text.is_empty():
		return display_text
	if not displayText.is_empty():
		return displayText
	return get_list_name()


## THE PARAMETER CHAIN - a row's fields written in the row's own call, one chained sentence per
## field, instead of an array of builder calls threaded through the middle of the argument list.
## Each returns the descriptor, so fields, help and the rest of the chain read in one line:
## `F.act("SetNodeName", "Set Node Name", "{target}.name = {name}", "Nodes", "rename [i]{target}[/i]", "Renames a node at runtime.").param("target", "self", "Target", "Node to rename.", "expression")`
##
## `param_id` is the {slot} the template substitutes; `default_value` is the literal the row starts
## on; `label` is the field's name in the dialog (blank reads as the id); `words` is the sentence
## under the field; `hint` picks the field's control ("expression" for an expression box, "file_path",
## "color", "scene_node", ...).
##
## The parameter's TYPE comes from the default's own type - text is a String field, `true` a
## checkbox, `3` an integer spinner - which is right for every parameter whose default is a
## GDScript expression, because an expression's default IS its text. A parameter whose default is
## text standing for another type (`Vector2.ZERO`, `self` as a Node) names that type with
## `param_typed(...)`.
func param(param_id: String, default_value: Variant = "", label: String = "", words: String = "", hint: String = "") -> ACEDescriptor:
	return param_typed(ACEParam.type_name_for(default_value), param_id, default_value, label, words, hint)


## The same field with its TYPE named, for the defaults whose text cannot say what it stands for -
## `Vector2.ZERO` is a Vector2 written as an expression, `self` is a Node written as one.
func param_typed(type_name: String, param_id: String, default_value: Variant = "", label: String = "", words: String = "", hint: String = "") -> ACEDescriptor:
	params.append(ACEParam.of(param_id, type_name, default_value, label, words, hint))
	return self


## Marks the named parameter as a list of names the dialog shows as chips (see ACEParam.list_of).
func param_is_list_of(param_id: String, kind: String) -> ACEDescriptor:
	for parameter: ACEParam in params:
		if parameter != null and parameter.id == param_id:
			parameter.list_of = kind
	return self


## A field that is a FIXED DROPDOWN: `choices` are the only values it takes. An entry is either a
## plain value string (shown as itself) or a {"key": <inserted value>, "label": <shown text>} dict,
## so a choice can read "Warning" while inserting `push_warning`.
func param_choice(param_id: String, default_value: Variant, label: String, words: String, choices: Array, hint: String = "") -> ACEDescriptor:
	params.append(ACEParam.of(param_id, ACEParam.type_name_for(default_value), default_value, label, words, hint, choices))
	return self


## A field that SUGGESTS: an editable combo the reader may type anything into, with `suggestions`
## offered and filtered as they type. The open twin of param_choice's closed list.
func param_suggesting(param_id: String, default_value: Variant, label: String, words: String, suggestions: Array[String], hint: String = "") -> ACEDescriptor:
	params.append(ACEParam.of(param_id, ACEParam.type_name_for(default_value), default_value, label, words, hint, [], suggestions))
	return self


## A field a helper already built - the way a parameter carrying something the chain above does not
## spell (a reading lens, a shared payload parameter several triggers hand out) joins the row
## without the row leaving its own line.
func param_built(parameter: ACEParam) -> ACEDescriptor:
	params.append(parameter)
	return self


## Sets the plain-language description and returns self, so a module authors help INLINE, right next to the
## descriptor: `F.make_descriptor(...).described("What it does, in friendly English.")`. This keeps every
## ACE's help in its own file - the same self-contained way custom addons use `## @ace_description(...)` -
## so behaviour packs are easy to author, integrate, and update without touching any central registry.
func described(text: String) -> ACEDescriptor:
	description = text
	return self


## Adds search words (space separated) a reader may type for this row and returns self, so it chains like
## `.featured()`. They are data beside the row: never part of the id, the template, the sentence, the
## category or the emitted code.
func tagged(words: String) -> ACEDescriptor:
	for word: String in words.split(" ", false):
		if not search_tags.has(word):
			search_tags.append(word)
	return self


## Marks this ACE as a FEATURED everyday verb and returns self, so it chains like
## .described(): `F.make_descriptor(...).featured()`. The picker renders featured verbs
## bold and floats them to the top of their category. Reserve it for a pack's hero
## verbs - featuring everything features nothing.
func featured() -> ACEDescriptor:
	is_featured = true
	return self


## Declares a STATEFUL condition in one chained call: `member` is the class-level state the compiler
## synthesizes per applied instance (may span several lines - Trigger Once ships a helper function
## beside its state var); `prelude` is a single statement emitted every tick before the if; `on_true`
## a single statement emitted just inside it. All three receive the same {uid} and {param}
## substitutions as the main template. Chains like .described():
## `F.make_descriptor(...).stateful("var __t_{uid}: float = 0.0", "__t_{uid} += delta")`.
func stateful(member: String, prelude: String = "", on_true: String = "", on_exit: String = "") -> ACEDescriptor:
	member_template = member
	codegen_prelude = prelude
	codegen_on_true = on_true
	codegen_on_exit = on_exit
	return self


## Declares WHEN this ACE's string params render as RICH TEXT in the sheet (BBCode
## effects instead of literal tags): when the param with this id holds exactly this
## value (the ConsoleLog "As: Rich text" stream choice). Declared HERE - on the
## descriptor - so the generic row builder checks a capability, never one provider's
## param-value idiom. Chains like .described():
## `F.make_descriptor(...).rich_text_when("level", "print_rich")`.
func rich_text_when(param_id: String, value: String) -> ACEDescriptor:
	rich_when_param = param_id
	rich_when_value = value
	return self


## Declares this CONDITION a looping one and names the iterator its items arrive under: the template
## returns the collection to walk, and applying the row lands a pick filter (the event's actions run
## once per item) rather than an if-term. The builtin registrar's twin of a pack's
## `## @ace_looping(iterator)` annotation - same two metadata keys, same pick machinery downstream.
## An iterator that is not a valid identifier falls back to "item", matching the annotation route.
## Chains like .described(): `F.make_descriptor(...).looping("line")`.
func looping(iterator_name: String = "item") -> ACEDescriptor:
	is_looping = true
	looping_iterator = iterator_name if iterator_name.is_valid_identifier() else "item"
	return self


## Makes this looping condition a DRAIN loop: `end` is "front" or "back", the end of the list each item is
## taken from. The row's `var_name` field is the list and its `name` field the local each item arrives
## in; applying it lands a drain pick filter (see PickFilter.CollectionKind.DRAIN_FRONT) instead of a
## walk over a collection expression.
func draining(end: String) -> ACEDescriptor:
	is_looping = true
	looping_drain = end if end in ["front", "back"] else "front"
	return self


## Marks this condition as an EDGE GATE the compiler evaluates LAST: the term is hoisted to the end
## of the emitted `and` chain no matter which condition cell it occupies (an OR row is parenthesized
## first), so short-circuiting guarantees it is reached exactly when the row's other conditions are
## true. Use it for Trigger Once style conditions whose state test means "was I reached last tick?".
## Chains like .described(): `F.make_descriptor(...).stateful(...).evaluated_last()`.
func evaluated_last() -> ACEDescriptor:
	evaluate_last = true
	return self


## Marks this row as one the open project names the choices for, and returns self so it chains after
## make_descriptor like .described(). See `is_project_scoped` for what it changes.
func project_scoped() -> ACEDescriptor:
	is_project_scoped = true
	return self


## Marks this ACE deprecated and returns self, so it chains after make_descriptor like .described():
## `F.make_descriptor(...).deprecated("Use Move Toward instead", "Core::MoveToward")`. The ACE keeps
## working - existing sheets that already use it compile byte-for-byte unchanged - but it's hidden from the
## picker so it can't be added to new work, and its hover/tooltip flags it with the replacement. This is the
## compatibility covenant: never rename or delete a shipped ace_id, deprecate it instead.
func deprecated(message: String = "", replacement: String = "") -> ACEDescriptor:
	is_deprecated = true
	deprecation_message = message
	replacement_ace_id = replacement
	return self


## Names the verb that replaced this one, and returns self so it chains after make_descriptor like
## .described(): `F.make_descriptor(...).succeeded_by("Core::GoToState", {"next": "state"})`.
##
## `param_renames` is {old param id: new param id} - only the ones whose NAME changed.
## `new_param_defaults` is {new param id: value} for parameters the old row never had, so the
## rewritten row lands complete rather than half-filled. Neither is required.
##
## Nothing about this verb changes: it keeps its id, its template and its place in the picker, and
## every sheet already using it compiles exactly as before. The address is read, never followed, by
## anything but an edit a person approved.
func succeeded_by(new_ace_id: String, param_renames: Dictionary = {}, new_param_defaults: Dictionary = {}) -> ACEDescriptor:
	successor_ace_id = new_ace_id.strip_edges()
	successor_param_renames = param_renames.duplicate(true)
	successor_param_defaults = new_param_defaults.duplicate(true)
	return self


## This verb's forwarding address as the one dictionary every reader takes - {"id", "renames",
## "defaults"} - or {} when the verb has not been superseded. The same three keys the annotation
## route produces, so a built-in and a pack verb are answered identically.
func successor_map() -> Dictionary:
	if successor_ace_id.strip_edges().is_empty():
		return {}
	return {
		"id": successor_ace_id.strip_edges(),
		"renames": successor_param_renames.duplicate(true),
		"defaults": successor_param_defaults.duplicate(true),
	}


## A one-line "[Deprecated] …" note for hover/tooltips, or "" when not deprecated. Defined once here so the
## picker, the viewport hover, and any future Project-Doctor hint all phrase it identically.
func deprecation_note() -> String:
	if not is_deprecated:
		return ""
	# Parenthesised, not "[Deprecated]" - square brackets would be parsed as an (unknown) BBCode tag and
	# eaten when this note prefixes a description that renders in a rich (BBCode) hover tooltip.
	var note: String = "(Deprecated)"
	if not deprecation_message.strip_edges().is_empty():
		note += " " + deprecation_message.strip_edges()
	if not replacement_ace_id.strip_edges().is_empty():
		note += " Use %s instead." % replacement_ace_id.strip_edges()
	return note


## Returns params dictionary pre-populated from descriptor defaults.
func build_default_params() -> Dictionary:
	var output: Dictionary = {}
	for param: ACEParam in params:
		if param == null:
			continue
		var key: String = param.id
		if key.is_empty():
			key = param.name
		if key.is_empty():
			continue
		output[key] = param.get_initial_value()
	return output


## Formats display_text/list_name with values from params.
func format_display(params_dict: Dictionary) -> String:
	var template: String = get_display_text()
	if template.is_empty():
		return ace_id
	var output: String = template
	for i: int in range(params.size()):
		var param: ACEParam = params[i]
		if param == null:
			continue
		var key: String = param.id
		if key.is_empty():
			key = param.name
		if key.is_empty():
			continue
		var value: Variant = params_dict.get(key, param.get_initial_value())
		# display_value is the identity for every ordinary param; a labeled dropdown that opted in
		# (Part Of's named parts) shows "Y (up / down)" where the emitted code carries `"y"`.
		var shown: String = param.display_value(value)
		output = output.replace("{%d}" % i, shown)
		output = output.replace("{%s}" % key, shown)
	return output
