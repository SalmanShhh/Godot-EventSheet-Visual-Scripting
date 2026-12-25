# Godot EventSheets - which names a script already uses, and what is wrong with a new one. Asked by the
# Add Variable and Create Function windows, so both refuse the same names with the same line.
# Loaded by path, so nothing compiles until one of those windows is open.
@tool
extends RefCounted


## A name and what it is ("variable", "function", "signal", "constant", "enum" or "class"), read from
## the rows and from the script they compile to - which is where a name inside a code block is.
static func of(sheet: EventSheetResource) -> Dictionary:
	var taken: Dictionary = {}
	if sheet == null:
		return taken
	var declared: RegEx = RegEx.create_from_string("(?m)^(?:@\\w+(?:\\([^\\n]*?\\))?[ \\t]+)*(?:static[ \\t]+)?(var|const|func|signal|enum|class)[ \\t]+(\\w+)")
	var words: Dictionary = {"var": "variable", "const": "constant", "func": "function"}
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	for found: RegExMatch in declared.search_all(output):
		taken[found.get_string(2)] = str(words.get(found.get_string(1), found.get_string(1)))
	for key: Variant in sheet.variables:
		taken[str(key)] = "variable"
	_walk(sheet.events, taken)
	for function: Variant in sheet.functions:
		if function is EventFunction:
			taken[(function as EventFunction).function_name] = "function"
			_walk((function as EventFunction).events, taken)
	return taken


static func _walk(entries: Array, taken: Dictionary) -> void:
	for entry: Variant in entries:
		if entry is LocalVariable:
			taken[(entry as LocalVariable).name.strip_edges()] = "variable"
		elif entry is EventGroup:
			for local: Variant in (entry as EventGroup).local_variables:
				if local is LocalVariable:
					taken[(local as LocalVariable).name.strip_edges()] = "variable"
			_walk(EventSheetGroupFacts.children(entry as EventGroup), taken)
		elif entry is EventRow:
			for local: LocalVariable in (entry as EventRow).local_variables:
				if local != null:
					taken[local.name.strip_edges()] = "variable"
			_walk((entry as EventRow).sub_events, taken)


## The one line that says why `name` cannot be used, "" when it can. `taken` is what of() answered,
## `host` the class the script is (its members are taken too).
static func problem(name: String, taken: Dictionary, host: String) -> String:
	if name.is_empty():
		return ""
	if EventSheetIdentifierRules.RESERVED.has(name):
		return EventSheetL10n.translate("\"%s\" is a GDScript word - pick another name.") % name
	if not EventSheetIdentifierRules.is_valid(name):
		return EventSheetL10n.translate("Use letters, digits and underscores, not starting with a digit.")
	if taken.has(name):
		var said: Dictionary = {
			"variable": "\"%s\" is already a variable here - pick another name.",
			"function": "\"%s\" is already a function here - pick another name.",
			"signal": "\"%s\" is already a signal here - pick another name.",
		}
		return EventSheetL10n.translate(str(said.get(taken[name], "\"%s\" is already used here - pick another name."))) % name
	if ClassDB.class_exists(name) or (not host.is_empty() and (ClassDB.class_has_method(host, name) \
			or ClassDB.class_has_signal(host, name) or ClassDB.class_has_integer_constant(host, name) \
			or ClassDB.class_get_property_list(host).any(func(property: Dictionary) -> bool: return str(property["name"]) == name))):
		return EventSheetL10n.translate("\"%s\" is built into Godot - pick another name.") % name
	return ""
