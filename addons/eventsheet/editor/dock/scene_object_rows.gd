# Godot EventSheets - the rows of one node of the scene, already aimed at it.
#
# For a node picked in the add window: the vocabulary's own rows of the class it is and of every class it
# is a kind of, then the members of those classes no row covers, then what its own script declares. Every
# row is a COPY (definitions are shared for the session) holding the node: an action or condition in its
# "On node" value, a trigger as the signal's source. The sheet's own node is offered the same rows with no
# node written on them.
@tool
extends RefCounted

const CollisionEdges := preload("res://addons/eventforge/registration/collision_edges.gd")
const TriggerResolver := preload("res://addons/eventforge/compiler/trigger_resolver.gd")

## The heading a row is listed under: "happens", "asks" or "does" for the node's own class and the
## everyday rows, else the name of the class that gives it.
const HEADING_META := "eventsheet_scene_heading"
const HEADING_HAPPENS := "happens"
const HEADING_ASKS := "asks"
const HEADING_DOES := "does"

static var _placeholder: RegEx = null
static var _own_word: RegEx = null
static var _own_value: RegEx = null

## What a bare word reads off the script's own node: its place and movement, and how it looks.
const OWN_MEMBERS := "position|global_position|rotation|rotation_degrees|global_rotation|global_rotation_degrees|scale|global_scale|transform|global_transform|basis|global_basis|quaternion|material|modulate|velocity|linear_velocity|angular_velocity"

## The rows listed first under their heading, in this order.
const EVERYDAY: PackedStringArray = [
	"OnReady", "OnProcess", "OnPhysicsProcess", "OnBodyEntered", "OnBodyExited", "OnAreaEntered",
	"OnOverlapWithGroup", "OverlapsBody", "HasOverlappingBodies", "QueueFree", "QueueFreeNode", "ShowNode",
	"HideNode",
]
## Rows every node has that no class of the vocabulary files: the sheet's own lifecycle moments, and
## removing the node, spelled for the node itself or for another one.
const OWN_NODE_IDS: PackedStringArray = ["OnReady", "OnProcess", "OnPhysicsProcess", "QueueFree"]
const OTHER_NODE_IDS: PackedStringArray = ["QueueFreeNode"]


## The rows of the node `entry` describes (an entry of the scene outline).
static func for_entry(entry: Dictionary, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if registry == null or entry.is_empty():
		return out
	var is_host: bool = bool(entry.get("is_host", false))
	var class_word: String = str(entry.get("class", ""))
	var ancestry: PackedStringArray = ACEPickerDialog.class_ancestry(class_word)
	if not ancestry.has("Node"):
		ancestry = ACEPickerDialog.class_ancestry(str(entry.get("engine_class", "Node")))
	var by_class: Dictionary = {}
	for definition: ACEDefinition in registry.get_all_definitions():
		var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
		if not node_type.is_empty():
			(by_class.get_or_add(node_type, []) as Array).append(definition)
	# What is already listed, so a member reflected off the class never repeats a row of the vocabulary.
	var listed: Dictionary = {}
	for id: String in (OWN_NODE_IDS if is_host else OTHER_NODE_IDS):
		var common: ACEDefinition = registry.find_definition("Core", id)
		if common == null:
			continue
		var row: ACEDefinition = _aimed(common, entry)
		# Removing another node reads in the words removing this one does.
		var removal: ACEDefinition = registry.find_definition("Core", "QueueFree")
		if row != null and id == "QueueFreeNode" and removal != null:
			row.display_name = removal.display_name
		_add(out, listed, row, "")
	for class_word_here: String in ancestry:
		if class_word_here == "Object":
			break
		for definition: ACEDefinition in by_class.get(class_word_here, []):
			_add(out, listed, _aimed(definition, entry), class_word_here if class_word_here != ancestry[0] else "")
		if not ClassDB.class_exists(class_word_here):
			continue
		var reflected: Array[ACEDefinition] = EventSheetVocabularyCatalog.apply(
			EventSheetClassDBSource.definitions_for_class(class_word_here))
		# Properties first: where a class has both `text = x` and `set_text(x)`, the sheet writes the first.
		for property_first: bool in [true, false]:
			for definition: ACEDefinition in reflected:
				if definition.id.begins_with("property:") == property_first:
					_add(out, listed, _aimed(definition, entry),
						class_word_here if class_word_here != ancestry[0] else "")
	_add_script_members(out, listed, entry, registry)
	_order(out)
	return out


## `definition` as a row of this node, or null when it cannot be written for it.
static func _aimed(definition: ACEDefinition, entry: Dictionary) -> ACEDefinition:
	if definition.ace_type == ACEDefinition.ACEType.EXPRESSION or bool(definition.metadata.get("deprecated", false)):
		return null
	var is_host: bool = bool(entry.get("is_host", false))
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
		if is_host:
			return definition.copy()
		# Only a signal can be heard on another node; a callback or an edge of the sheet's own cannot.
		if CollisionEdges.is_edge(definition.id) or not _is_signal_of(definition, entry):
			return null
		var heard: ACEDefinition = definition.copy()
		heard.metadata[ACEPickerDialog.SIGNAL_SOURCE_META] = str(entry.get("source", ""))
		return heard
	var target_at: int = -1
	for index: int in definition.parameters.size():
		var parameter: Variant = definition.parameters[index]
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == "target":
			target_at = index
	var retargetable: bool = template.contains("{target.}") or template.begins_with("{target}.")
	if is_host:
		var own: ACEDefinition = definition.copy()
		# An explicit empty node, or the window would open on the last node the row was aimed at.
		if target_at >= 0 and template.contains("{target.}"):
			own.metadata[ACEPickerDialog.SCENE_PREFILL_META] = {"target": ""}
		return own
	if not retargetable or _reads_own_node(template):
		return null
	var aimed: ACEDefinition = definition.copy()
	aimed.parameters = aimed.parameters.duplicate(true)
	var reference: String = str(entry.get("reference", ""))
	if not _aim_values(aimed.parameters, reference, str(entry.get("engine_class", ""))):
		return null
	if target_at >= 0:
		(aimed.parameters[target_at] as Dictionary)["default_value"] = reference
	else:
		aimed.parameters.append({
			"id": "target",
			"display_name": EventSheetL10n.translate("On node"),
			"description": EventSheetL10n.translate(
				"The node this row acts on. It opens on the node you picked; clear it to act on this node instead."),
			"type": TYPE_STRING,
			"default_value": reference,
			"hint": "expression",
			"options": [],
			"autocomplete": [],
		})
	aimed.metadata[ACEPickerDialog.SCENE_TARGET_META] = reference
	return aimed


## True when a row's line also reads the script's own node (`self`, a bare `position`): aimed at another node
## it would mix the two, so it is not offered there.
static func _reads_own_node(template: String) -> bool:
	if _placeholder == null:
		_placeholder = RegEx.create_from_string("\\{[a-z_]+\\.?\\}")
		_own_word = RegEx.create_from_string("(?<![A-Za-z0-9_.#\"&])(self|%s)\\b" % OWN_MEMBERS)
	return _own_word.search(_placeholder.sub(template, "#", true)) != null


## The values a row opens on (each field's default and choices) may read the script's own node too: the
## velocity it faces by, the way it calls forward. Aimed at another node they read that node's, as its own
## script would. `self` stays: in a field that names a node it is the sheet's node ("face me"). False when
## the node's class has no such member, so the row is not offered there.
static func _aim_values(parameters: Array, reference: String, engine_class: String) -> bool:
	for parameter: Variant in parameters:
		if not (parameter is Dictionary) or str((parameter as Dictionary).get("id", "")) == "target":
			continue
		var held: Dictionary = parameter
		if held.get("default_value") is String:
			var aimed: Variant = _aimed_value(held["default_value"], reference, engine_class)
			if aimed == null:
				return false
			held["default_value"] = aimed
		var options: Variant = held.get("options", [])
		if not (options is Array):
			continue
		for index: int in (options as Array).size():
			var option: Variant = options[index]
			var written: Variant = (option as Dictionary).get("key") if option is Dictionary else option
			if not (written is String):
				continue
			var aimed: Variant = _aimed_value(written, reference, engine_class)
			if aimed == null:
				return false
			if option is Dictionary:
				(option as Dictionary)["key"] = aimed
			else:
				options[index] = aimed
	return true


## `value` with each own member (and `get_parent()`) read on the referenced node, text in quotes left alone.
## Null when the class has no such member.
static func _aimed_value(value: String, reference: String, engine_class: String) -> Variant:
	if _own_value == null:
		_own_value = RegEx.create_from_string(
			"(\"(?:\\\\.|[^\"\\\\])*\")|(?<![A-Za-z0-9_.#&$%%])(get_parent(?=\\()|(?:%s)\\b)" % OWN_MEMBERS)
	var written: String = ""
	var copied: int = 0
	for found: RegExMatch in _own_value.search_all(value):
		var member: String = found.get_string(2)
		if member.is_empty():
			continue
		if member != "get_parent" and not _class_has_property(engine_class, member):
			return null
		written += value.substr(copied, found.get_start() - copied) + reference + "." + member
		copied = found.get_end()
	return written + value.substr(copied)


static func _class_has_property(engine_class: String, member: String) -> bool:
	for property: Dictionary in ClassDB.class_get_property_list(engine_class):
		if str(property.get("name", "")) == member:
			return true
	return false


## Whether the trigger is a signal of this very node, asked of the compiler's own reading of its id: the
## connect line it writes is on the node (not on the tree, the window or a variable of the script), and the
## node's class or its own script declares the signal. A signal only a sheet declares for itself would stop
## the game's `_ready` here.
static func _is_signal_of(definition: ACEDefinition, entry: Dictionary) -> bool:
	var source: String = str(entry.get("source", ""))
	var probe: EventRow = EventRow.new()
	probe.trigger_provider_id = definition.provider_id
	probe.trigger_id = definition.id
	probe.trigger_source_path = source
	var resolved: Dictionary = TriggerResolver.resolve_trigger(probe)
	var signal_name: String = str(resolved.get("signal_name", ""))
	if signal_name.is_empty():
		return false
	var engine_class: String = str(entry.get("engine_class", ""))
	var connected_on: String = str(resolved.get("source_path", ""))
	# A state machine's signals are raised by the playback object its animation tree keeps.
	if connected_on == TriggerResolver.playback_source(source):
		return ClassDB.is_parent_class(engine_class, "AnimationTree")
	if connected_on != source:
		return false
	if ClassDB.class_has_signal(engine_class, signal_name):
		return true
	var script_path: String = str(entry.get("script_path", ""))
	var script: Script = load(script_path) as Script if ResourceLoader.exists(script_path) else null
	return script != null and script.has_script_signal(signal_name)


## The signals and methods the node's own script declares, as the On Signal and Call Method rows.
static func _add_script_members(out: Array[ACEDefinition], listed: Dictionary, entry: Dictionary,
		registry: EventSheetACERegistry) -> void:
	var script_path: String = str(entry.get("script_path", ""))
	if script_path.is_empty() or bool(entry.get("is_host", false)):
		return
	var source: Dictionary = {"source": str(entry.get("source", "")), "expression": str(entry.get("reference", "")),
		"label": str(entry.get("name", ""))}
	var members: Dictionary = EventSheetScriptMembers.of_script(script_path)
	var on_signal: ACEDefinition = registry.find_definition("Core", "OnSignal")
	var call_method: ACEDefinition = registry.find_definition("Core", "CallMethod")
	var heading: String = str(entry.get("class", ""))
	if on_signal != null:
		for declared: Dictionary in (members.get("signals", []) as Array):
			_add(out, listed, ACEPickerDialog._signal_entry(on_signal, source, declared, script_path), heading)
	if call_method != null:
		for declared: Dictionary in (members.get("methods", []) as Array):
			_add(out, listed, ACEPickerDialog._method_entry(call_method, source, declared, script_path), heading)


## Appends `row` under `class_heading` ("" = the node's own class, filed by what kind of row it is).
static func _add(out: Array[ACEDefinition], listed: Dictionary, row: ACEDefinition, class_heading: String) -> void:
	if row == null:
		return
	var key: String = "%d %s" % [row.ace_type, row.display_name.to_lower()]
	if listed.has(key):
		return
	listed[key] = true
	var heading: String = class_heading
	if heading.is_empty() or EVERYDAY.has(row.id):
		match row.ace_type:
			ACEDefinition.ACEType.TRIGGER:
				heading = HEADING_HAPPENS
			ACEDefinition.ACEType.CONDITION:
				heading = HEADING_ASKS
			_:
				heading = HEADING_DOES
	row.metadata[HEADING_META] = heading
	out.append(row)


## The three headings of the node's own rows first, then each class in the order met; the everyday rows
## lead their heading.
static func _order(rows: Array[ACEDefinition]) -> void:
	var headings: Array[String] = [HEADING_HAPPENS, HEADING_ASKS, HEADING_DOES]
	var grouped: Dictionary = {}
	for row: ACEDefinition in rows:
		var heading: String = str(row.metadata.get(HEADING_META, ""))
		if not headings.has(heading):
			headings.append(heading)
		(grouped.get_or_add(heading, []) as Array).append(row)
	rows.clear()
	for heading: String in headings:
		var here: Array = grouped.get(heading, [])
		var first: Array = []
		for id: String in EVERYDAY:
			for row: ACEDefinition in here:
				if row.id == id:
					first.append(row)
		rows.append_array(first)
		for row: ACEDefinition in here:
			if not first.has(row):
				rows.append(row)
