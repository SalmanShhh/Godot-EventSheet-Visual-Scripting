# Godot EventSheets - a @tool pack script never calls a method on an instance of a pack script that is not @tool.
#
# In the editor a script without `@tool` is not run: an instance of it is a placeholder that holds its exported
# values and answers `has_method()` with yes, but a call on it fails and prints an error each time. So a @tool
# script (a stamp that draws in the 2D view, a behavior that previews) that asks an exported resource of another
# pack for a computed answer draws nothing in the editor, plugin on or off. Reading a property and calling a
# static function are fine and are not looked at. A pack script a @tool script calls into must be @tool itself.
@tool
class_name ToolPackCallsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PREFIX := "tool_pack_calls_test"
const ROOT := "res://eventsheet_addons"


static func run() -> bool:
	var scripts: Dictionary = {}
	_collect(ROOT, scripts)
	var plain_classes: Dictionary = {}
	var class_re: RegEx = RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	for path: String in scripts:
		var source: String = str(scripts[path])
		var hit: RegExMatch = class_re.search(source)
		if hit != null and not _is_tool(source):
			plain_classes[hit.get_string(1)] = path
	var plain_methods: Dictionary = {}
	var method_re: RegEx = RegEx.create_from_string("(?m)^func\\s+(\\w+)\\(")
	for class_path: String in plain_classes.values():
		for hit: RegExMatch in method_re.search_all(str(scripts[class_path])):
			plain_methods[hit.get_string(1)] = class_path.get_file()
	var offenders: Array = []
	for path: String in scripts:
		var source: String = str(scripts[path])
		if not _is_tool(source):
			continue
		for line_text: String in _names_of_plain_class(source, plain_classes):
			offenders.append("%s: %s" % [path.trim_prefix(ROOT + "/"), line_text])
		for line_text: String in _guarded_calls(source, plain_methods):
			offenders.append("%s: %s" % [path.trim_prefix(ROOT + "/"), line_text])
	offenders.sort()
	return SUPPORT.check(PREFIX, "no @tool pack script calls a method on a pack script that is not @tool", offenders, [])


## "name.method()" for every variable or parameter typed as a non-@tool pack class that the script calls a method on.
static func _names_of_plain_class(source: String, plain_classes: Dictionary) -> Array:
	var found: Array = []
	var declared: RegEx = RegEx.create_from_string("(?m)(?:var\\s+|[(,]\\s*)(\\w+)\\s*:\\s*(\\w+)")
	for hit: RegExMatch in declared.search_all(source):
		if not plain_classes.has(hit.get_string(2)):
			continue
		var call_re: RegEx = RegEx.create_from_string("\\b%s\\.(\\w+)\\(" % hit.get_string(1))
		for call: RegExMatch in call_re.search_all(source):
			var entry: String = "%s.%s() on a %s" % [hit.get_string(1), call.get_string(1), hit.get_string(2)]
			if not found.has(entry):
				found.append(entry)
	return found


static func _is_tool(source: String) -> bool:
	for line_text: String in source.split("\n"):
		var stripped: String = line_text.strip_edges()
		if stripped == "@tool":
			return true
		if stripped.begins_with("class_name") or stripped.begins_with("extends"):
			return false
	return false


static func _collect(folder: String, into: Dictionary) -> void:
	var directory: DirAccess = DirAccess.open(folder)
	if directory == null:
		return
	for file_name: String in directory.get_files():
		if file_name.ends_with(".gd"):
			into[folder.path_join(file_name)] = FileAccess.get_file_as_string(folder.path_join(file_name))
	for sub: String in directory.get_directories():
		if not sub.begins_with("."):
			_collect(folder.path_join(sub), into)


## "name.method()" for a duck-typed call: `name.has_method("method")` asked and `name.method(` called, where `method`
## is an instance method some non-@tool pack script defines. In the editor such an instance is a placeholder that
## answers has_method with yes and fails the call.
static func _guarded_calls(source: String, plain_methods: Dictionary) -> Array:
	var found: Array = []
	var asked: RegEx = RegEx.create_from_string("(\\w+)\\.has_method\\(\"(\\w+)\"\\)")
	for hit: RegExMatch in asked.search_all(source):
		var method: String = hit.get_string(2)
		if not plain_methods.has(method):
			continue
		if RegEx.create_from_string("\\b%s\\.%s\\(" % [hit.get_string(1), method]).search(source) != null:
			var entry: String = "%s.%s() (guarded by has_method, defined in %s)" % [hit.get_string(1), method, plain_methods[method]]
			if not found.has(entry):
				found.append(entry)
	return found
