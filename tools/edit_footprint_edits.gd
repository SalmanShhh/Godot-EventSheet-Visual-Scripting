@tool
extends RefCounted

## The edits tools/edit_footprint.gd makes, and how it counts what each one changed besides itself.

const KINDS: PackedStringArray = ["add to _ready", "add to _process", "add to _physics", "add to function",
	"add export", "add instance variable", "delete an event", "delete a last event"]
const MARK := "tidy_edit"
const HANDLERS := {"add to _ready": ["OnReady", "func _ready("], "add to _process": ["OnProcess", "func _process("],
	"add to _physics": ["OnPhysicsProcess", "func _physics_process("]}


static func opened(source: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true)
	sheet.external_source_path = "user://edit_footprint.gd"
	return sheet


static func saved(sheet: EventSheetResource, source: String) -> String:
	var written: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	return written if not source.is_empty() else ""


## Makes the edit of that kind on the sheet, as the editor does. False where the file has no place for it.
static func edit(sheet: EventSheetResource, kind: String) -> bool:
	if HANDLERS.has(kind):
		var handler: Array = HANDLERS[kind]
		if not saved(sheet, "x").contains("\n" + str(handler[1])):
			return false
		var added: EventRow = _event()
		added.trigger_provider_id = "Core"
		added.trigger_id = str(handler[0])
		_append(sheet, added)
		return true
	if kind == "add to function":
		for entry: Variant in sheet.functions:
			if entry is EventFunction and (entry as EventFunction).enabled:
				(entry as EventFunction).events.append(_event())
				return true
		return false
	if kind == "add export":
		var declared: LocalVariable = LocalVariable.new()
		declared.name = MARK + "_value"
		declared.type_name = "int"
		declared.default_value = 3
		declared.exported = true
		_place(sheet, declared)
		return true
	if kind == "add instance variable":
		sheet.variables[MARK + "_value"] = {"type": "int", "default": 3, "exported": true, "options": [], "attributes": {}}
		return true
	return _delete(sheet, kind == "delete a last event")


static func _event() -> EventRow:
	var added: EventRow = EventRow.new()
	var line: RawCodeRow = RawCodeRow.new()
	line.code = "print(\"%s\")" % MARK
	added.actions.append(line)
	return added


static func _place(sheet: EventSheetResource, declared: LocalVariable) -> void:
	if ResourceLoader.exists("res://addons/eventforge/row_place.gd"):
		load("res://addons/eventforge/row_place.gd").add(sheet, declared)
	else:
		sheet.events.append(declared)


static func _append(sheet: EventSheetResource, row: Resource) -> void:
	if ResourceLoader.exists("res://addons/eventforge/row_place.gd"):
		load("res://addons/eventforge/row_place.gd").append(sheet, row)
	else:
		sheet.events.append(row)


static func _delete(sheet: EventSheetResource, last_one: bool) -> bool:
	var events: Array = []
	for entry: Variant in sheet.events:
		if entry is EventRow:
			events.append(entry)
	var counts: Dictionary = {}
	for event: EventRow in events:
		var key: String = EventSheetTriggerResolver.get_trigger_key(event)
		counts[key] = int(counts.get(key, 0)) + 1
	# The last event of its kind in the file is the harder one, so look from the bottom.
	events.reverse()
	for event: EventRow in events:
		if (int(counts[EventSheetTriggerResolver.get_trigger_key(event)]) == 1) != last_one:
			continue
		_remove(sheet, event)
		return true
	for entry: Variant in sheet.functions:
		var owner: EventFunction = entry as EventFunction
		if owner == null or owner.events.is_empty() or (owner.events.size() == 1) != last_one:
			continue
		owner.events.remove_at(0)
		return true
	return false


static func _remove(sheet: EventSheetResource, event: EventRow) -> void:
	var doomed: Array[Resource] = [event]
	if ResourceLoader.exists("res://addons/eventforge/row_place.gd"):
		doomed = load("res://addons/eventforge/row_place.gd").with_own_comments(sheet.events, doomed)
	for resource: Resource in doomed:
		sheet.events.erase(resource)


## One where an addition landed in the wrong place: a second function of a name the file already had, or a
## new exported variable under `@onready` or inside an export group or category.
static func misplaced(before: String, after: String, kind: String) -> int:
	if HANDLERS.has(kind):
		return 0 if after.count("\n" + str(HANDLERS[kind][1])) == before.count("\n" + str(HANDLERS[kind][1])) else 1
	if not kind in ["add export", "add instance variable"]:
		return 0
	# Below `@onready` is wrong unless the file already declares exported variables down there.
	var grouped: bool = false
	var under_onready: bool = false
	for line: String in after.split("\n"):
		if line.contains(MARK):
			return 1 if grouped or under_onready else 0
		if line.begins_with("func "):
			grouped = true
		elif line.begins_with("@onready "):
			under_onready = true
		elif line.begins_with("@export var ") or line.begins_with("@export_range("):
			under_onready = false
		elif line.begins_with("@export_group(") or line.begins_with("@export_subgroup(") or line.begins_with("@export_category("):
			grouped = not line.begins_with("@export_group(\"\"")
	return 1


## The lines of the saved file that changed and are not the edit. An addition may add one run of lines
## (the one with the mark) and may take only a `pass` it filled. A deletion may take one run of lines
## and the connection of a handler it removed, and may add only a `pass`.
static func lines_outside(before: String, after: String, kind: String) -> int:
	# A parameter the handler stopped (or started) using gains or loses its underscore with the edit.
	var hunks: Array = diff(before.replace("(_delta:", "(delta:").split("\n"), after.replace("(_delta:", "(delta:").split("\n"))
	var adding: bool = kind.begins_with("add")
	var count: int = 0
	var biggest: int = 0
	for hunk: Array in hunks:
		var removed: PackedStringArray = hunk[0]
		var added: PackedStringArray = hunk[1]
		if adding:
			for line: String in removed:
				if line.strip_edges() != "pass":
					count += 1
			if not "\n".join(added).contains(MARK):
				count += added.size()
		else:
			for line: String in added:
				# The stub an emptied function keeps.
				var stub: bool = line.strip_edges() == "pass" or (added.size() == 1 and line.begins_with("\treturn "))
				if not stub:
					count += 1
			var taken: int = 0
			# A `_ready` that only connected the removed handler goes with it.
			var connects: bool = "\n".join(removed).contains(".connect(")
			for line: String in removed:
				if connects and (line.begins_with("func _ready(") or line.is_empty()):
					continue
				# A connection or a typed node variable goes with the last row that used it.
				if not line.contains(".connect(") and not line.begins_with("@onready var "):
					taken += 1
			count += taken
			biggest = maxi(biggest, taken)
	return count - biggest


## The changed runs between two files' lines, each as [removed, added].
static func diff(before: PackedStringArray, after: PackedStringArray) -> Array:
	var head: int = 0
	while head < before.size() and head < after.size() and before[head] == after[head]:
		head += 1
	var tail: int = 0
	while tail < before.size() - head and tail < after.size() - head \
			and before[before.size() - 1 - tail] == after[after.size() - 1 - tail]:
		tail += 1
	var old: PackedStringArray = before.slice(head, before.size() - tail)
	var new: PackedStringArray = after.slice(head, after.size() - tail)
	if old.is_empty() or new.is_empty():
		return [] if old.is_empty() and new.is_empty() else [[old, new]]
	var width: int = new.size() + 1
	var common: PackedInt32Array = PackedInt32Array()
	common.resize((old.size() + 1) * width)
	for i: int in range(old.size() - 1, -1, -1):
		for j: int in range(new.size() - 1, -1, -1):
			common[i * width + j] = common[(i + 1) * width + j + 1] + 1 if old[i] == new[j] \
				else maxi(common[(i + 1) * width + j], common[i * width + j + 1])
	var hunks: Array = []
	var removed: PackedStringArray = PackedStringArray()
	var added: PackedStringArray = PackedStringArray()
	var i: int = 0
	var j: int = 0
	while i < old.size() or j < new.size():
		if i < old.size() and j < new.size() and old[i] == new[j]:
			if not removed.is_empty() or not added.is_empty():
				hunks.append([removed, added])
				removed = PackedStringArray()
				added = PackedStringArray()
			i += 1
			j += 1
		elif j >= new.size() or (i < old.size() and common[(i + 1) * width + j] >= common[i * width + j + 1]):
			removed.append(old[i])
			i += 1
		else:
			added.append(new[j])
			j += 1
	if not removed.is_empty() or not added.is_empty():
		hunks.append([removed, added])
	return hunks
