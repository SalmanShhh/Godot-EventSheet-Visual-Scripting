# Godot EventSheets - model-level refactors (True Rename)
#
# Word-boundary symbol rename across every surface a name can appear in:
# the variables key itself, LocalVariable rows, ACE param values and comments,
# raw-code rows (row- and ACE-level), pick filters, trigger args, other variables'
# attribute strings (show_if etc.), function names and bodies - and comments/prose,
# deliberately (a rename should keep prose honest; the opposite trade from the
# doctor's usage detection, which excludes comments).
#
# What it never touches: the shipped templates, a `{value}` placeholder, a node path
# (`$health`), and a member of something else (`body.health`) - code_names.gd reads
# each word where it stands and says which it is.
@tool
class_name EventSheetRefactor
extends RefCounted


## "" when the rename is allowed, else the user-facing problem.
static func validate_new_name(sheet: EventSheetResource, old_name: String, new_name: String) -> String:
	if not new_name.is_valid_identifier():
		return "\"%s\" is not a valid identifier." % new_name
	if new_name == old_name:
		return "That's already the name."
	if sheet.variables.has(new_name):
		return "A variable named \"%s\" already exists." % new_name
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction and (function_entry as EventFunction).function_name == new_name:
			return "A function named \"%s\" already exists." % new_name
	return ""


## What reads a name in code: which words are the class, the member or the parameter being renamed.
## Loaded by path, the first time something is renamed.
const CODE_NAMES_PATH: String = "res://addons/eventforge/code_names.gd"

static var _code_names: GDScript = null


static func code_names() -> GDScript:
	if _code_names == null:
		_code_names = load(CODE_NAMES_PATH)
	return _code_names


## A parameter renamed in the one function that declares it: the uses in its body and in the defaults of the
## parameters after it, never a member of
## something else spelled the same (`other.amount`), a key (`{amount = 1}`) or text inside quotes.
## `sheet` is the one the function stands in. Returns how many.
static func rename_in_function(event_function: EventFunction, old_name: String, new_name: String, sheet: EventSheetResource = null) -> int:
	rename_in_defaults(event_function.params, old_name, new_name)
	return rename_local(event_function.events, old_name, new_name, sheet) + rename_local(event_function.rows, old_name, new_name, sheet)


## The same in the defaults alone. The parameter may already wear its new name.
static func rename_in_defaults(params: Array[ACEParam], old_name: String, new_name: String) -> void:
	var names: GDScript = code_names()
	names.of(names.LOCAL, old_name, new_name).later_defaults(params)


## The same for a name that belongs to some rows alone: a variable of one event, a parameter that is
## replaced by the value a call passed. `sheet` says what a row that names no object acts on: in a behaviour,
## and in an event with a node of its own, `position = 5` is not the local of that name.
static func rename_local(rows: Array, old_name: String, new_name: String, sheet: EventSheetResource = null) -> int:
	var names: GDScript = code_names()
	var renamer: RefCounted = names.of(names.LOCAL, old_name, new_name)
	if sheet != null:
		renamer.stand_in(sheet)
	renamer.rows(rows)
	return renamer.count


## Renames a variable or function across the sheet. Returns the replacement count
## (0 = the symbol appears nowhere, including as a declaration). A use on another object
## (`body.health`) and a node path (`$health`) are left alone: rename_member() says how many.
##
## `skip_string_literals` leaves text INSIDE quotes alone, except a text that certainly names this
## object's own member (`call_deferred("take_damage")`).
static func rename_symbol(sheet: EventSheetResource, old_name: String, new_name: String, skip_string_literals: bool = false) -> int:
	return int(rename_member(sheet, old_name, new_name, not skip_string_literals)["count"])


## The same, answering {"count": what was renamed, "left": how many uses on another object, or names
## in quotes that may be this one, were left as they are, "supers": how many bare `super(...)` calls in the
## renamed function were given the parent's name for it}.
static func rename_member(sheet: EventSheetResource, old_name: String, new_name: String, in_texts: bool = false) -> Dictionary:
	if sheet == null or old_name.is_empty():
		return {"count": 0, "left": 0, "supers": 0}
	var names: GDScript = code_names()
	var renamer: RefCounted = names.of(names.MEMBER, old_name, new_name, sheet.custom_class_name.strip_edges())
	renamer.in_texts = in_texts
	renamer.sheet(sheet)
	return {"count": renamer.count, "left": renamer.left, "supers": renamer.supers}


## Renames a class where one sheet uses it: types, `Player.new()`, `is Player`. Returns how many.
static func rename_class(sheet: EventSheetResource, old_name: String, new_name: String) -> int:
	var names: GDScript = code_names()
	return names.of(names.CLASS, old_name, new_name).sheet(sheet)


## The same for the text of a script: {"text", "count"}.
static func rename_class_in_script(source: String, old_name: String, new_name: String) -> Dictionary:
	var names: GDScript = code_names()
	var renamer: RefCounted = names.of(names.CLASS, old_name, new_name)
	renamer.read_script(source)
	return {"text": renamer.text(source, true), "count": renamer.count}


## The node-reference token grammar shared by collect + replace: $Path, $"Quoted/Path",
## and %UniqueName. `self` is handled separately (whole-value only - it appears inside
## countless expressions where a blind swap would corrupt them).
const NODE_REF_PATTERN := "%\"[^\"\n]*\"|\\$\"[^\"\n]*\"|\\$[A-Za-z_][A-Za-z0-9_/]*|%[A-Za-z_][A-Za-z0-9_]*"
## What a search for references steps over: comments and strings, all but the name of a `get_node("%Name")`.
const NODE_REF_SEARCH_SKIP := "get_node(?:_or_null)?\\(\\s*[\"'](?<asked>%[A-Za-z_][A-Za-z0-9_]*)|#[^\n]*" \
	+ "|\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''|\"(?:[^\"\\\\\n]|\\\\.)*\"|'(?:[^'\\\\\n]|\\\\.)*'"

static var _ref_search_regex: RegEx = null


## Every node reference appearing in the given rows - params, With-Node scopes, pick
## filters, raw GDScript - plus "self" when a whole param value is exactly that. Sorted;
## this is the Replace Object dialog's "from" list.
static func collect_node_references(rows: Array) -> Array[String]:
	var found: Dictionary = {}
	_collect_refs_in_rows(rows, found)
	var out: Array[String] = []
	for reference: Variant in found:
		out.append(str(reference))
	out.sort()
	return out


## The node references one run of GDScript makes, as written and in order; `asked_too` reads `get_node`'s too.
static func node_reference_tokens(text: String, asked_too: bool = true) -> PackedStringArray:
	if _ref_search_regex == null:
		_ref_search_regex = RegEx.create_from_string("(?<ref>%s)|%s" % [NODE_REF_PATTERN, NODE_REF_SEARCH_SKIP])
	var tokens: PackedStringArray = PackedStringArray()
	for hit: RegExMatch in _ref_search_regex.search_all(text):
		var token: String = hit.get_string("ref") + (hit.get_string("asked") if asked_too else "")
		if not token.is_empty():
			tokens.append(token)
	return tokens


## The suggestion pool for retarget fields (the Replace Object References "To" box):
## every reference the SHEET already uses, plus the edited scene's own nodes - for a script below the
## scene root every node as that script reaches it, else the direct
## children as $Name (quoted when the name isn't a plain identifier) and every
## scene-unique node as %Name - plus `self`. Pure given its inputs, so tests pin it
## headless with a hand-built scene root.
static func reference_suggestions(rows: Array, scene_root: Node = null,
		sheet: EventSheetResource = null) -> Array[String]:
	var suggestions: Array[String] = collect_node_references(rows)
	var away: PackedStringArray = EventSheetNodeReference.references_from_script(scene_root, sheet)
	for reference: String in away:
		if not suggestions.has(reference):
			suggestions.append(reference)
	if scene_root != null and away.is_empty():
		for child: Node in scene_root.get_children():
			var token: String = EventSheetNodeReference.dollar(str(child.name))
			if not suggestions.has(token):
				suggestions.append(token)
		_collect_unique_name_tokens(scene_root, suggestions)
	if not suggestions.has("self"):
		suggestions.append("self")
	return suggestions


static func _collect_unique_name_tokens(node: Node, suggestions: Array[String]) -> void:
	for child: Node in node.get_children():
		if child.unique_name_in_owner:
			var token: String = EventSheetNodeReference.percent(str(child.name))
			if not suggestions.has(token):
				suggestions.append(token)
		_collect_unique_name_tokens(child, suggestions)


static func _collect_refs_in_rows(rows: Array, found: Dictionary) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			_collect_refs_in_text((row as RawCodeRow).code, found)
		elif row is EventGroup:
			var group: EventGroup = row
			_collect_refs_in_rows(group.events if not group.events.is_empty() else group.rows, found)
		elif row is EventRow:
			var event: EventRow = row
			if not event.with_node_target.strip_edges().is_empty():
				_collect_refs_in_text(event.with_node_target, found)
				if event.with_node_target.strip_edges() == "self":
					found["self"] = true
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					_collect_refs_in_text((ace as RawCodeRow).code, found)
				elif ace is Resource and ace.get("params") is Dictionary:
					var params: Dictionary = ace.get("params")
					for key: Variant in params:
						if params[key] is String:
							_collect_refs_in_text(str(params[key]), found)
							if str(params[key]).strip_edges() == "self":
								found["self"] = true
			for pick: Variant in event.pick_filters:
				if pick is PickFilter:
					_collect_refs_in_text((pick as PickFilter).collection_value, found)
					_collect_refs_in_text((pick as PickFilter).predicate_expression, found)
			_collect_refs_in_rows(event.sub_events, found)


static func _collect_refs_in_text(text: String, found: Dictionary) -> void:
	for token: String in node_reference_tokens(text):
		found[token] = true


## Token-safe replace of ONE node reference across the rows (the Replace Object gesture):
## $Enemy never touches $EnemySpawner (an identifier-boundary guard), quoted paths match
## literally, and "self" swaps only where a whole value IS self - never inside an
## expression. Returns the number of replacements.
static func replace_node_reference(rows: Array, from_ref: String, to_ref: String) -> int:
	if from_ref.strip_edges().is_empty() or from_ref == to_ref:
		return 0
	var counter: Dictionary = {"count": 0}
	if from_ref == "self":
		_replace_whole_value_refs(rows, "self", to_ref, counter)
		return int(counter["count"])
	var guarded: String = "%s(?![A-Za-z0-9_/])" % _regex_escape(from_ref)
	var regex: RegEx = RegEx.create_from_string(guarded)
	if regex == null:
		return 0
	_rename_in_rows(rows, regex, to_ref, counter)
	_replace_scope_refs(rows, regex, to_ref, counter)
	return int(counter["count"])


## With-Node scopes sit outside _rename_in_rows' fields - swept separately.
static func _replace_scope_refs(rows: Array, regex: RegEx, to_ref: String, counter: Dictionary) -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var group: EventGroup = row
			_replace_scope_refs(group.events if not group.events.is_empty() else group.rows, regex, to_ref, counter)
		elif row is EventRow:
			var event: EventRow = row
			event.with_node_target = _rename_text(event.with_node_target, regex, to_ref, counter)
			_replace_scope_refs(event.sub_events, regex, to_ref, counter)


## The conservative self-swap: only param values / scopes that ARE exactly "self".
static func _replace_whole_value_refs(rows: Array, from_value: String, to_ref: String, counter: Dictionary) -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var group: EventGroup = row
			_replace_whole_value_refs(group.events if not group.events.is_empty() else group.rows, from_value, to_ref, counter)
		elif row is EventRow:
			var event: EventRow = row
			if event.with_node_target.strip_edges() == from_value:
				event.with_node_target = to_ref
				counter["count"] = int(counter["count"]) + 1
			for ace: Variant in event.conditions + event.actions:
				if ace is Resource and ace.get("params") is Dictionary:
					var params: Dictionary = ace.get("params")
					for key: Variant in params:
						if params[key] is String and str(params[key]).strip_edges() == from_value:
							params[key] = to_ref
							counter["count"] = int(counter["count"]) + 1
			_replace_whole_value_refs(event.sub_events, from_value, to_ref, counter)


## Minimal regex escaping for reference tokens ($, quotes, and path characters).
static func _regex_escape(text: String) -> String:
	var escaped: String = ""
	for character: String in text:
		if character in ["\\", "^", "$", ".", "|", "?", "*", "+", "(", ")", "[", "]", "{", "}"]:
			escaped += "\\" + character
		else:
			escaped += character
	return escaped


static func _rename_in_rows(rows: Array, regex: RegEx, new_name: String, counter: Dictionary) -> void:
	for row: Variant in rows:
		if row is CommentRow:
			(row as CommentRow).text = _rename_text((row as CommentRow).text, regex, new_name, counter)
		elif row is RawCodeRow:
			(row as RawCodeRow).code = _rename_text((row as RawCodeRow).code, regex, new_name, counter)
		elif row is LocalVariable:
			var local: LocalVariable = row
			local.type_name = _rename_text(local.type_name, regex, new_name, counter)
			if regex.search(local.name) != null:
				local.name = _rename_text(local.name, regex, new_name, counter)
			if local.default_value is String:
				local.default_value = _rename_text(str(local.default_value), regex, new_name, counter)
		elif row is EventGroup:
			var group: EventGroup = row
			group.description = _rename_text(group.description, regex, new_name, counter)
			for local: Variant in group.local_variables:
				if local is LocalVariable:
					(local as LocalVariable).type_name = _rename_text((local as LocalVariable).type_name, regex, new_name, counter)
			_rename_in_rows(group.events if not group.events.is_empty() else group.rows, regex, new_name, counter)
		elif row is EventRow:
			var event: EventRow = row
			event.trigger_args = _rename_text(event.trigger_args, regex, new_name, counter)
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					(ace as RawCodeRow).code = _rename_text((ace as RawCodeRow).code, regex, new_name, counter)
				elif ace is CommentRow:
					(ace as CommentRow).text = _rename_text((ace as CommentRow).text, regex, new_name, counter)
				elif ace is Resource and ace.get("params") is Dictionary:
					_rename_in_dictionary(ace.get("params") as Dictionary, regex, new_name, counter)
					if ace.get("comment") is String:
						ace.set("comment", _rename_text(str(ace.get("comment")), regex, new_name, counter))
			for pick: Variant in event.pick_filters:
				if pick is PickFilter:
					(pick as PickFilter).collection_value = _rename_text((pick as PickFilter).collection_value, regex, new_name, counter)
					(pick as PickFilter).predicate_expression = _rename_text((pick as PickFilter).predicate_expression, regex, new_name, counter)
			for local: LocalVariable in event.local_variables:
				if local != null:
					local.type_name = _rename_text(local.type_name, regex, new_name, counter)
			_rename_in_rows(event.sub_events, regex, new_name, counter)


## Rewrites String values in place (recursing into nested Dictionaries - variable
## attributes live one level down).
static func _rename_in_dictionary(values: Dictionary, regex: RegEx, new_name: String, counter: Dictionary) -> void:
	for key: Variant in values:
		var value: Variant = values[key]
		if value is String:
			values[key] = _rename_text(value, regex, new_name, counter)
		elif value is Dictionary:
			_rename_in_dictionary(value, regex, new_name, counter)


## GDScript with every use of a variable of one event rewritten to `new_name`, leaving a text, a node
## path, a key and a member of something else alone.
static func rename_in_code(code: String, old_name: String, new_name: String) -> String:
	if not code.contains(old_name) or not old_name.is_valid_unicode_identifier() or old_name == new_name:
		return code
	var names: GDScript = code_names()
	return names.of(names.LOCAL, old_name, new_name).text(code)


static func _rename_text(text: String, regex: RegEx, new_name: String, counter: Dictionary) -> String:
	# Manual back-to-front splice instead of regex.sub: sub() treats "$" in the
	# replacement as a backreference marker, which would eat node references like
	# "$EliteEnemy". Renames are always literal here.
	var found: Array[RegExMatch] = regex.search_all(text)
	var out: String = text
	for match_index: int in range(found.size() - 1, -1, -1):
		var found_match: RegExMatch = found[match_index]
		counter["count"] = int(counter["count"]) + 1
		out = out.substr(0, found_match.get_start()) + new_name + out.substr(found_match.get_end())
	return out


# ── a region and a group are the same idea said two ways ───────────────────────────────────────
#
# Both directions are ONE edit on the container the rows already live in, and nothing inside moves:
# the byte change is the two fence lines against the one group. A group carries things a region
# cannot - local variables, the runtime switch, off at start, who and when it runs - so the editor
# says what would go before it asks this to happen; the refactor itself only moves rows.


## Turns a matched `#region` / `#endregion` pair into an EventGroup holding the rows between them.
## The fences go; the region's name, description and colour become the group's. Returns the new
## group, or null when this row is not an opening fence that closes in the same container.
static func region_to_group(container: Array, opener: CustomBlockRow) -> EventGroup:
	var opener_index: int = container.find(opener)
	if opener_index == -1 or not EventSheetRegionFacts.is_opening_fence(opener):
		return null
	var paired: Dictionary = EventSheetRegionFacts.pairing(container)["pairs"]
	if not paired.has(opener_index):
		return null
	var closer_index: int = int(paired[opener_index])
	var group := EventGroup.new()
	group.group_name = EventSheetRegionFacts.label(opener)
	if group.group_name.is_empty():
		group.group_name = "Group"
	group.name = group.group_name
	group.description = EventSheetRegionFacts.description(opener)
	var accent: String = EventSheetRegionFacts.accent_hex(opener)
	if not accent.is_empty():
		group.custom_color = Color.html(accent)
	for index: int in range(opener_index + 1, closer_index):
		group.events.append(container[index] as Resource)
	for _removed: int in range(closer_index - opener_index + 1):
		container.remove_at(opener_index)
	container.insert(opener_index, group)
	return group


## Turns an EventGroup into a `#region` / `#endregion` pair around the rows it held. The group's
## header goes; its name, description and colour ride the opening fence, and what only a group can
## carry goes with the header. False when the group is not in this container.
static func group_to_region(container: Array, group: EventGroup) -> bool:
	var at: int = container.find(group) if group != null else -1
	if at == -1:
		return false
	var opener: CustomBlockRow = EventSheetRegionFacts.make_fence(group.display_name())
	if not group.description.strip_edges().is_empty():
		opener.fields["description"] = group.description.strip_edges()
	if group.custom_color.a > 0.01:
		opener.fields["color"] = "#%s" % group.custom_color.to_html(false)
	var closer: CustomBlockRow = EventSheetRegionFacts.make_fence("", true)
	var held: Array[Resource] = group.child_rows()
	container.remove_at(at)
	var insert_at: int = at
	container.insert(insert_at, opener)
	insert_at += 1
	for entry: Resource in held:
		container.insert(insert_at, entry)
		insert_at += 1
	container.insert(insert_at, closer)
	return true


## Drops both fences and leaves everything they held exactly where it was. Returns how many rows
## were kept, or -1 when this row is not an opening fence that closes in the same container.
static func remove_region_keep_rows(container: Array, opener: CustomBlockRow) -> int:
	var opener_index: int = container.find(opener)
	if opener_index == -1 or not EventSheetRegionFacts.is_opening_fence(opener):
		return -1
	var paired: Dictionary = EventSheetRegionFacts.pairing(container)["pairs"]
	if not paired.has(opener_index):
		return -1
	var closer_index: int = int(paired[opener_index])
	container.remove_at(closer_index)
	container.remove_at(opener_index)
	return closer_index - opener_index - 1
