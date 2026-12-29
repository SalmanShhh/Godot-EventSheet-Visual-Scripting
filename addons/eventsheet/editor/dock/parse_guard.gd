# Godot EventSheets - a row added from typed words never leaves a script that stops parsing.
#
# The quick add boxes write a row without asking for its fields, so a name the sheet does not have, or a
# row for a node of another class, would go straight into the script. The sheet is compiled before and
# after the edit; when the edit is what stopped it parsing, the caller takes the edit back whole and says
# what was missing. A sheet that already did not parse takes rows as before. Loaded by path at the moment
# of adding, so typing pays nothing for it.
@tool
extends RefCounted

const COMPILER_PATH := "res://addons/eventforge/compiler/sheet_compiler.gd"
const PROBE_PATH := "res://addons/eventsheet/editor/interaction/migration_plan.gd"
const HELPERS_PATH := "res://addons/eventforge/runtime_helpers.gd"


## Why the edit from `before` to `after` is taken back, "" when it is kept.
static func refusal(before: EventSheetResource, after: EventSheetResource, definition: ACEDefinition,
		params: Dictionary) -> String:
	if before == null or _parses(after) or not _parses(before):
		return ""
	var another: String = for_another_node(definition, params, str(after.host_class))
	if not another.is_empty():
		return another
	var unknown: String = _unknown_name(after, params)
	if not unknown.is_empty():
		return EventSheetL10n.translate("Nothing added: this sheet has nothing called %s. Put it in quotes if it is text, or add the variable first.") % unknown
	return EventSheetL10n.translate("Nothing added: written like that, %s would stop the script from parsing. Use Add action to fill in its fields.") \
		% (definition.display_name if definition != null else str(params.get("line", "")))


## Why any edit from `before` to `after` is taken back, "" when it is kept: a function name now written twice (a
## trigger row for a callback a function row already writes, say), a connect event taken out of the function it
## runs in, or a signal's event put where nothing connects it. What was already so before the edit does not stop one
## that leaves it alone. Reads the rows only.
static func new_fault(before: EventSheetResource, after: EventSheetResource) -> String:
	var compiler: GDScript = load(COMPILER_PATH)
	var clashes: PackedStringArray = compiler.handler_name_clashes(after)
	var earlier: PackedStringArray = compiler.handler_name_clashes(before) if not clashes.is_empty() else clashes
	for clash: String in clashes:
		if not earlier.has(clash):
			return EventSheetL10n.translate(
				"%s is already a function of this sheet, so an event for it would write it twice. Put the rows inside that function, or rename one.") % clash
	var loose: int = _loose_connects(after.events)
	if loose > 0 and loose > _loose_connects(before.events):
		return EventSheetL10n.translate("A connect event runs as a line of a function, so it has to stay inside a function or another event.")
	if after.external_source_path.ends_with(".gd") and _off_code_else(after) > _off_code_else(before):
		return EventSheetL10n.translate("This event is the else of the event above, written as code, so it cannot be disabled by itself.")
	var stray: int = _stray_signals(after)
	if stray > 0 and stray > _stray_signals(before):
		return EventSheetL10n.translate("An event that runs on a signal cannot go under another event or into a function: the signal would no longer run it.")
	var doubled: PackedStringArray = _doubled_heads(after.events)
	var doubled_before: PackedStringArray = _doubled_heads(before.events) if not doubled.is_empty() else doubled
	for name: String in doubled:
		if not doubled_before.has(name):
			return EventSheetL10n.translate(
				"%s is already a function of this sheet, so an event for it would write it twice. Put the rows inside that function, or rename one.") % name
	return ""


## The events of `sheet` that are off and that a script cannot hold while they are: an else written as code.
static func _off_code_else(sheet: EventSheetResource) -> int:
	var found: int = 0
	var off_rows: GDScript = load("res://addons/eventforge/compiler/off_rows.gd")
	var pending: Array = sheet.events + sheet.functions
	while not pending.is_empty():
		var row: Variant = pending.pop_back()
		if row is EventGroup:
			pending.append_array((row as EventGroup).child_rows())
		elif row is EventFunction:
			pending.append_array((row as EventFunction).events)
		elif row is EventRow:
			pending.append_array((row as EventRow).sub_events)
			found += int(not (row as EventRow).enabled and off_rows.is_code_else(row))
	return found


## The events a signal runs that stand where nothing connects them: under an event another trigger runs, or in a
## function. Under an event of the same signal the rows run on that signal, and a connect event writes its own line.
static func _stray_signals(sheet: EventSheetResource) -> int:
	var found: int = _signals_under(sheet.events, null, false)
	for function: Variant in sheet.functions:
		if function is EventFunction:
			found += _signals_under((function as EventFunction).events, null, true)
	return found


## Those among `rows`, which `runner` runs: null at the top of the sheet, and in a function (`inside`).
static func _signals_under(rows: Array, runner: EventRow, inside: bool) -> int:
	var found: int = 0
	for row: Variant in rows:
		if row is EventGroup:
			found += _signals_under((row as EventGroup).child_rows(), runner, inside)
		elif row is EventRow:
			var event: EventRow = row
			var own: bool = not inside or event.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META)
			if not own and not event.trigger_id.is_empty() \
					and not str(EventSheetTriggerResolver.resolve_trigger(event).get("signal_name", "")).is_empty() \
					and (runner == null or EventSheetTriggerResolver.get_trigger_key(runner) != EventSheetTriggerResolver.get_trigger_key(event)):
				found += 1
			found += _signals_under(event.sub_events, event if own else runner, true)
	return found


## The handler names two signal events of different nodes or signals both keep from the files they were read from.
static func _doubled_heads(rows: Array, held: Dictionary = {}) -> PackedStringArray:
	var doubled: PackedStringArray = PackedStringArray()
	for row: Variant in rows:
		if row is EventGroup:
			doubled.append_array(_doubled_heads((row as EventGroup).child_rows(), held))
		elif row is EventRow and (row as EventRow).has_meta("__source_trigger_header"):
			var name: String = str((row as EventRow).get_meta("__source_trigger_header")).get_slice("(", 0).trim_prefix("func ")
			var key: String = EventSheetTriggerResolver.get_trigger_key(row as EventRow)
			if held.get(name, key) != key and not doubled.has(name):
				doubled.append(name)
			held[name] = key
	return doubled


## Why pasted `rows` are taken back, "" when they are kept: a signal event's connect line that names a variable or
## a signal of the sheet it was copied from and not of this one, so the script would no longer load.
static func unheard(before: EventSheetResource, after: EventSheetResource, rows: Array) -> String:
	var pending: Array = rows.duplicate()
	while not pending.is_empty():
		var row: Variant = pending.pop_back()
		if row is EventGroup:
			pending.append_array((row as EventGroup).child_rows())
		if not (row is EventRow):
			continue
		var lambda: Dictionary = (row as EventRow).get_meta("__source_lambda_connect", {})
		var line: String = str((row as EventRow).get_meta("__source_connect_line", lambda.get("open", "")))
		var name: String = line.strip_edges().trim_prefix("self.").get_slice(".", 0)
		if name.is_valid_identifier() and _parses(before) and not _parses(before, "print(%s)" % name) and not _parses(after):
			return EventSheetL10n.translate("Nothing pasted: the event listens to %s, which this sheet does not have. Add it first, then paste again.") % name
	return ""


## The connect events read inside a function that stand among `rows`, the top of a sheet, or in a group there.
static func _loose_connects(rows: Array) -> int:
	var found: int = 0
	for row: Variant in rows:
		if row is EventGroup:
			found += _loose_connects((row as EventGroup).child_rows())
		elif row is EventRow and (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
			found += 1
	return found


## Why a row written for another class of node is not added with no node named, "" when it may be.
static func for_another_node(definition: ACEDefinition, params: Dictionary, host: String) -> String:
	var node_type: String = str(definition.metadata.get("node_type", "")) if definition != null else ""
	if not str(params.get("target", "")).is_empty() or not ClassDB.class_exists(node_type) \
			or not ClassDB.class_exists(host) or ClassDB.is_parent_class(host, node_type):
		return ""
	return EventSheetL10n.agree_article(EventSheetL10n.agree_article(EventSheetL10n.translate("Nothing added: %s acts on a %s, and this sheet's node is a %s. Name the node in what you type, or use Add action to pick it.")
		% [definition.display_name, node_type, host], node_type), host)


## The first value that is a bare name the sheet and its node do not have, "" when there is none.
static func _unknown_name(sheet: EventSheetResource, params: Dictionary) -> String:
	var known: Dictionary = {"true": true, "false": true, "null": true, "self": true, "delta": true}
	for entry: Dictionary in EventSheetVariableOwners.catalog(sheet):
		known[str(entry.get("name", ""))] = true
	if ClassDB.class_exists(str(sheet.host_class)):
		for property: Dictionary in ClassDB.class_get_property_list(str(sheet.host_class)):
			known[str(property.get("name", ""))] = true
	for value: Variant in params.values():
		var written: String = str(value)
		if written.is_valid_identifier() and written == written.to_lower() and not known.has(written):
			return written
	return ""


static func _parses(sheet: EventSheetResource, and_line: String = "") -> bool:
	var source: String = str((load(COMPILER_PATH) as GDScript).echo(sheet).get("output", ""))
	if not and_line.is_empty():
		source += "\n\nfunc _and_line() -> void:\n\t%s\n" % and_line
	var path: String = str(sheet.external_source_path)
	# The probe has no file, so a script extended by a path beside this one is given that path in full.
	if path.contains("/"):
		var beside: RegEx = RegEx.create_from_string("(?m)^extends \"([^\"/:]+\\.gd)\"")
		source = beside.sub(source, "extends \"%s/$1\"" % path.get_base_dir(), true)
	return load(PROBE_PATH).parses(with_stand_ins(source, ProjectSettings.get_global_class_list()))


## `source` with an untyped name for each runtime script it calls that the engine has not scanned yet: a
## script brought into the project by this very row is no class until then, and what is handed to it still
## has to parse. `class_list` is the engine's list of the project's classes.
static func with_stand_ins(source: String, class_list: Array) -> String:
	var known: Dictionary = {}
	for entry: Dictionary in class_list:
		known[str(entry.get("class", ""))] = true
	var helpers: GDScript = load(HELPERS_PATH)
	for helper: String in helpers.class_files():
		if not known.has(helper) and helpers._names_class(source, helper):
			source += "\nstatic var %s\n" % helper
	return source
