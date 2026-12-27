@tool
class_name EventSheetACEGenerator
extends RefCounted

## Types considered primitive for editor exposure purposes.
const PRIMITIVE_TYPES := [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]

const COMMON_METHOD_IGNORE := {
	"_get_property_list": true,
	"_get": true,
	"_set": true,
	"_notification": true,
	"get_class": true,
	"get_method_list": true,
	"get_property_list": true,
	"get_script": true,
	"get_signal_list": true,
	"notification": true,
	"to_string": true
}

## The one word a row may carry in front of the call it makes: the caller waits for the verb to
## finish before its next row runs. Lifted off before the node path is parameterized and put back
## after, so "waits" and "which node" stay two separate facts about the same line.
const AWAIT_PREFIX: String = "await "
const ShippedScripts := preload("res://addons/eventsheet/ace/shipped_scripts.gd")

var _analyzer: EventSheetSemanticAnalyzer = EventSheetSemanticAnalyzer.new()
## Set per generate_from_object() call from the provider's @ace_expose_all(node) marker; when "node",
## un-annotated methods get a synthesized $Provider.method() template (node-targeted) instead of the
## owned-instance default - so a behavior needs no per-method @ace_codegen_template.
var _expose_all_mode: String = ""
## Whether the provider being reflected IS a Node: its properties live on the scene node, so
## property reads/writes must target it ($Provider.prop, retargetable) - writing to an owned
## instance would silently change a copy the game never sees.
var _provider_is_node: bool = false
## The registered autoload singleton name when the provider script IS an autoload, else "".
## An autoload is a live global: reflected members must call THE singleton by name - the
## owned-instance form would spawn a second bus, and the $-node form resolves against the
## wrong branch of the tree.
var _autoload_singleton: String = ""
## The $-path token synthesized node-form templates use. The provider DISPLAY id can carry
## spaces ("Bus Fixture" from a class_name-less filename) which is not a valid bare $-path
## and defeats {target} parameterization - so node templates use the class_name, else the
## PascalCase filename.
var _provider_node_name: String = ""
## Whether the script being reflected is one the reader wrote (not a shipped pack or a plugin file).
## Only such a script is read by the rules that aim a row at the real thing; the plugin's own packs
## keep reading exactly as they always did.
var _project_script: bool = false
## Set per generate_from_script() call: members the script marks `@ace_hidden` are still built, flagged
## so the picker does not offer them, because a row already placed from one has to keep resolving.
var _keep_hidden: bool = false
## The autoload name the caller already knows the script is registered under, for a script whose autoload
## is a scene (the reflection cannot tell from the script alone). "" lets the project settings answer.
var _singleton_override: String = ""
## For a project script that is neither a Node nor an autoload but holds state (every Resource, and a
## RefCounted that declares variables): the id of the parameter that names the one it acts on, so a
## row acts on a value the sheet holds and not on a hidden copy. "" for everything else.
var _value_param_id: String = ""
## The root-node script of each autoload scene read so far, keyed by "<path>@<modified time>" so
## an edited scene is read again.
static var _scene_root_scripts: Dictionary = {}


## Every verb one provider script publishes - the one door the picker, the Doctor, the successor map
## and the pack dialogs reflect a script through.
##
## THE EDITOR WILL NOT INSTANTIATE A SCRIPT THAT IS NOT `@tool`: `can_instantiate()` is false there
## for every such script, because the editor runs no game code. Most packs are not tool scripts, so a
## door that only reflected instances published about 30 of 179 pack scripts in the real editor -
## 142 verbs where a plain run saw 4,477 - while every test, which runs outside the editor, saw them
## all. Where an instance can be made it still is (a provider may build members at run time); where
## the editor refuses, the script itself is reflected, which declares the same members.
func reflect_script(script: Script) -> Array[ACEDefinition]:
	if script == null:
		return [] as Array[ACEDefinition]
	if not script.can_instantiate():
		return generate_from_script(script)
	var instance: Variant = script.new()
	if not (instance is Object):
		return generate_from_script(script)
	var definitions: Array[ACEDefinition] = generate_from_object(instance as Object)
	# A Node from `.new()` is not reference counted: without this every reflection leaves an orphan.
	if instance is Node:
		(instance as Node).free()
	return definitions


## A provider reflected from its SCRIPT, with no instance: the members the script declares, which
## are the only ones a provider publishes (an annotation names a member of this file). Whether it is a
## Node comes from the engine class it builds on.
func generate_from_script(script: Script, keep_hidden: bool = false, singleton_name: String = "") -> Array[ACEDefinition]:
	if script == null:
		return [] as Array[ACEDefinition]
	var base_class: String = str(script.get_instance_base_type())
	_keep_hidden = keep_hidden
	_singleton_override = singleton_name
	var generated: Array[ACEDefinition] = _generate(script, ClassDB.is_parent_class(base_class, "Node"), base_class,
		script.get_script_signal_list(), script.get_script_property_list(), script.get_script_method_list())
	_keep_hidden = false
	_singleton_override = ""
	return generated


func generate_from_object(target: Object) -> Array[ACEDefinition]:
	if target == null:
		return [] as Array[ACEDefinition]
	# A Script handed in as the source is the provider itself, not an object to reflect.
	if target is Script:
		return generate_from_script(target as Script)
	return _generate(target.get_script() as Script, target is Node, target.get_class(),
		target.get_signal_list(), target.get_property_list(), target.get_method_list())


## The reflection both doors share: the provider's script, whether it is a Node, the engine class to
## fall back on for its id, and its signal, property and method lists.
func _generate(script: Script, is_node: bool, fallback_class: String, signal_list: Array,
		property_list: Array, method_list: Array) -> Array[ACEDefinition]:
	var output: Array[ACEDefinition] = []
	var source_metadata: Dictionary = _analyzer.parse_source_metadata(script)
	_expose_all_mode = str(source_metadata.get("expose_all_mode", ""))
	_provider_is_node = is_node
	_autoload_singleton = _singleton_override if not _singleton_override.is_empty() else _autoload_name_for(script)
	var provider_id: String = _analyzer.provider_id_for_script(script, fallback_class, source_metadata)
	_provider_node_name = str(source_metadata.get("class_name", ""))
	_project_script = script != null and not script.resource_path.is_empty() and not ShippedScripts.is_shipped(script.resource_path)
	_value_param_id = ""
	if _project_script and not is_node and _autoload_singleton.is_empty():
		if ClassDB.is_parent_class(str(script.get_instance_base_type()), "Resource"):
			_value_param_id = "resource"
		elif bool(source_metadata.get("stateful", false)):
			_value_param_id = "object"
	if _provider_node_name.is_empty() and script != null and not script.resource_path.is_empty():
		_provider_node_name = script.resource_path.get_file().get_basename().to_pascal_case()
	if _provider_node_name.is_empty():
		_provider_node_name = provider_id
	var signal_overrides: Dictionary = source_metadata.get("signals", {})
	var property_overrides: Dictionary = source_metadata.get("properties", {})
	var method_overrides: Dictionary = source_metadata.get("methods", {})

	for signal_info: Dictionary in signal_list:
		var signal_name: String = str(signal_info.get("name", ""))
		if signal_name.is_empty() or (script != null and not signal_overrides.has(signal_name)):
			continue
		var overrides: Dictionary = signal_overrides.get(signal_name, {})
		if bool(overrides.get("hidden", false)) and not _keep_hidden:
			continue
		var signal_definition: ACEDefinition = _build_signal_definition(provider_id, signal_name, signal_info, overrides)
		_apply_deprecation_metadata(signal_definition, overrides)
		_mark_hidden(signal_definition, overrides)
		output.append(signal_definition)

	for property_info: Dictionary in property_list:
		var property_name: String = str(property_info.get("name", ""))
		if property_name.is_empty() or (script != null and not property_overrides.has(property_name)):
			continue
		var property_overrides_entry: Dictionary = property_overrides.get(property_name, {})
		if bool(property_overrides_entry.get("hidden", false)) and not _keep_hidden:
			continue
		if not bool(property_overrides_entry.get("exported", false)):
			continue
		var property_definitions: Array[ACEDefinition] = _build_property_definitions(provider_id, property_name, property_info, property_overrides_entry)
		for property_definition: ACEDefinition in property_definitions:
			_apply_deprecation_metadata(property_definition, property_overrides_entry)
			_mark_hidden(property_definition, property_overrides_entry)
		output.append_array(property_definitions)

	for method_info: Dictionary in method_list:
		var method_name: String = str(method_info.get("name", ""))
		if method_name.is_empty() or method_name.begins_with("_") or COMMON_METHOD_IGNORE.has(method_name):
			continue
		if script != null and not method_overrides.has(method_name):
			continue
		# A static function is called by its class's name, so a script with no class_name has no way to say it.
		if _is_static(method_info) and str(source_metadata.get("class_name", "")).is_empty():
			continue
		var method_entry_overrides: Dictionary = method_overrides.get(method_name, {})
		if bool(method_entry_overrides.get("hidden", false)) and not _keep_hidden:
			continue
		var method_definition: ACEDefinition = _build_method_definition(provider_id, method_name, method_info, method_entry_overrides)
		_apply_deprecation_metadata(method_definition, method_entry_overrides)
		_mark_hidden(method_definition, method_entry_overrides)
		output.append(method_definition)
	_disambiguate_reflected_name_collisions(output)
	# A script the reader wrote says where it lives, so a row can start on the node of the open scene that wears it.
	if _project_script or (_provider_is_node and script != null and not script.resource_path.is_empty()):
		for definition: ACEDefinition in output:
			definition.metadata["script_path"] = script.resource_path
	# A script that kept an older provider id still reads under its CURRENT class name wherever a person
	# sees the pack: the id is the row's identity and never moves, the label is what people read.
	if source_metadata.has("provider_id") and not _provider_node_name.is_empty():
		for definition: ACEDefinition in output:
			definition.metadata["provider_label"] = _provider_node_name
	# Provider description derives from the script's top doc comment (zero-config addons).
	var class_description: String = str(source_metadata.get("class_description", ""))
	if not class_description.is_empty():
		for definition in output:
			definition.metadata["provider_description"] = class_description
	var provider_tags: Array = source_metadata.get("tags", [])
	if not provider_tags.is_empty():
		for definition in output:
			definition.metadata["tags"] = provider_tags.duplicate()
	return output


## A member the script hides is kept resolvable but not offered: the picker already leaves out a definition
## flagged as deprecated, and "hidden_member" says which of the two this one is.
static func _mark_hidden(definition: ACEDefinition, overrides: Dictionary) -> void:
	if bool(overrides.get("hidden", false)):
		definition.metadata["hidden_member"] = true
		definition.metadata["deprecated"] = true


## Reflected property names that collide with an AUTHORED verb are suffixed so the picker can tell them
## apart. A pack can legitimately ship both - ComboBox has a `Buffer Length` expression (how many tokens
## are buffered right now) AND a `buffer_length` @export (the capacity), and Drag And Drop's authored
## `Set Break Distance` verb (distance + action) shares its label with the property's raw one-value
## setter. Two identical rows in the picker is a silent-wrong-answer trap: pick the wrong one and you
## read the capacity instead of the live count, or write past the verb's validation.
##
## The AUTHORED verb keeps the plain name - it is the curated entry, with meaningful parameters - and the
## reflected twin becomes "<name> (property)". Only the LABEL moves: ace_ids and codegen templates are the
## frozen API, so every existing sheet keeps compiling to exactly the same code.
static func _disambiguate_reflected_name_collisions(definitions: Array[ACEDefinition]) -> void:
	const REFLECTED_KINDS: Array[String] = ["property", "property_action"]
	var authored_labels: Dictionary = {}
	for definition: ACEDefinition in definitions:
		if not REFLECTED_KINDS.has(str(definition.metadata.get("source_kind", ""))):
			authored_labels["%d|%s" % [definition.ace_type, definition.display_name]] = true
	for definition: ACEDefinition in definitions:
		if not REFLECTED_KINDS.has(str(definition.metadata.get("source_kind", ""))):
			continue
		var plain_label: String = definition.display_name
		if not authored_labels.has("%d|%s" % [definition.ace_type, plain_label]):
			continue
		definition.display_name = "%s (property)" % plain_label
		# The row's rendered text follows the label. An expression's template IS the label; an action's is
		# "<label> {param}", so only the leading label is swapped and the parameter tail is left alone.
		var template: String = str(definition.metadata.get("display_template", ""))
		if template.begins_with(plain_label):
			definition.metadata["display_template"] = definition.display_name + template.substr(plain_label.length())


## Applies the @ace_display_template / @ace_codegen_template overrides onto a definition's
## metadata (the picker/rows read display_template; codegen + tooltips read codegen_template).
static func _apply_template_overrides(definition: ACEDefinition, overrides: Dictionary) -> void:
	var display_template: String = str(overrides.get("display_template", ""))
	if not display_template.is_empty():
		definition.metadata["display_template"] = display_template
	var codegen_template: String = str(overrides.get("codegen_template", ""))
	if not codegen_template.is_empty():
		definition.metadata["codegen_template"] = codegen_template
	_parameterize_node_target(definition)


## Behavior-pack ACEs author their codegen as "$<Node>.method()" - the conventional behavior-node
## path. To let a sheet target the SAME behavior wherever it actually lives (e.g. $Player/WeaponKit,
## not only a direct child literally named WeaponKit), turn that leading "$<Node>." into a
## configurable {target} param defaulting to the authored path. The default substitutes back to the
## identical string, so existing sheets are byte-for-byte unchanged (drift stays 0); the user retargets
## via $-autocomplete. This is the "the ACE acts on the object instance you picked" model,
## expressed as a Godot node path. Only a bare $Identifier prefix is parameterized - $"Quoted",
## %Unique, and multi-segment $A/B paths are already explicit and stay verbatim.
##
## A verb the caller WAITS ON authors its template with `await` in front ("await $ScreenFx.fade_to()"),
## because whether a row waits is part of the line rather than of the node. The wait is lifted off,
## the node path behind it is parameterized as usual, and the wait is put back - so an awaited verb
## retargets exactly like every other one instead of being frozen to the path it was authored with.
static func _parameterize_node_target(definition: ACEDefinition) -> void:
	if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
		return
	var template: String = str(definition.metadata.get("codegen_template", ""))
	var waits: String = ""
	if template.begins_with(AWAIT_PREFIX):
		waits = AWAIT_PREFIX
		template = template.substr(AWAIT_PREFIX.length())
	if not template.begins_with("$"):
		return
	var dot: int = template.find(".")
	if dot < 2:
		return
	var node_ref: String = template.substr(0, dot)
	var bare: String = node_ref.substr(1)
	if bare.is_empty() or bare.contains("/") or bare.contains("\"") or bare.contains(" ") or bare.contains("%"):
		return
	var first_char: String = bare.substr(0, 1)
	if not (first_char == "_" or first_char.to_lower() != first_char.to_upper()):
		return
	# Avoid colliding with a method param literally named "target" (e.g. spring_host_scale(target)):
	# fall back to "on_node" so the injected node path and the method's own arg stay distinct.
	var node_param_id: String = "target"
	for existing_param in definition.parameters:
		if str((existing_param as Dictionary).get("id", "")) == node_param_id:
			node_param_id = "on_node"
			break
	definition.metadata["codegen_template"] = "%s{%s}.%s" % [waits, node_param_id, template.substr(dot + 1)]
	var target_param: Dictionary = {
		"id": node_param_id,
		"display_name": "On node",
		"description": "Which node carries this behavior (default %s). Pick or type a node path - e.g. $Player/WeaponKit." % node_ref,
		"type": TYPE_STRING,
		"default_value": node_ref,
		"property_hint": PROPERTY_HINT_NONE,
		"hint": "expression",
		"hint_string": "",
		"widget_hint": "",
		"options": [],
		"autocomplete": []
	}
	var reordered: Array = [target_param]
	reordered.append_array(definition.parameters)
	definition.parameters = reordered


## Carries an addon's `## @ace_deprecated("…")` into the definition's metadata, matching how a built-in's
## .deprecated() flows via the adapter - so the picker hides it and the hover flags it, while the ACE keeps
## compiling in sheets that already use it (the compatibility covenant). Also carries the
## `## @ace_featured` highlight (a built-in's .featured() twin): the picker renders
## featured verbs bold and floats them to the top of their category.
static func _apply_deprecation_metadata(definition: ACEDefinition, overrides: Dictionary) -> void:
	if definition == null:
		return
	if bool(overrides.get("featured", false)):
		definition.metadata["featured"] = true
	# The forwarding address (`## @ace_succeeded_by(...)`), carried as the same three-key map a
	# built-in descriptor's .succeeded_by() produces, so the picker, the sheet's help strip and the
	# Doctor read one shape whichever half of the vocabulary a verb came from. Set HERE, as the
	# definition is generated - definitions are cached and shared for the session, so nothing may
	# write a successor into one afterwards.
	var successor: Variant = overrides.get("successor", {})
	if successor is Dictionary and not str((successor as Dictionary).get("id", "")).strip_edges().is_empty():
		definition.metadata["successor"] = (successor as Dictionary).duplicate(true)
	if not bool(overrides.get("deprecated", false)):
		return
	definition.metadata["deprecated"] = true
	var message: String = str(overrides.get("deprecation_message", "")).strip_edges()
	# Parenthesised (not "[Deprecated]") so it survives a rich (BBCode) hover/tooltip - see deprecation_note().
	var note: String = "(Deprecated)"
	if not message.is_empty():
		note += " " + message
	# The successor id, when the annotation named one. The hover and the compiler's deprecation
	# warning both read this, so a shim can say where the verb went instead of only that it left.
	var replacement: String = str(overrides.get("replacement_ace_id", "")).strip_edges()
	if not replacement.is_empty():
		definition.metadata["replacement_ace_id"] = replacement
		note += " Use %s instead." % replacement
	definition.metadata["deprecation_note"] = note


func _build_signal_definition(provider_id: String, signal_name: String, signal_info: Dictionary, overrides: Dictionary) -> ACEDefinition:
	var definition := ACEDefinition.new()
	definition.provider_id = provider_id
	definition.id = "signal:%s" % signal_name
	definition.display_name = _string_override(overrides, "name", _analyzer.build_trigger_display_name(signal_name))
	definition.category = _string_override(overrides, "category", "Signals")
	definition.ace_type = ACEDefinition.ACEType.TRIGGER
	definition.description = _string_override(overrides, "description", "Signal trigger generated from gameplay code.")
	definition.parameters = _build_parameter_definitions(signal_info.get("args", []), overrides)
	definition.return_type = TYPE_NIL
	definition.icon = _string_override(overrides, "icon", "signal")
	definition.metadata = {
		"semantic_source": "reflection",
		"source_kind": "signal",
		"source_name": signal_name,
		"display_template": definition.display_name,
		"trigger_state_model": "captured_context",
		"trigger_context_params": definition.parameters.duplicate(true)
	}
	# Signals are triggers, not directly editor-exposed as inspector parameters.
	definition.editor_exposed = false
	_apply_template_overrides(definition, overrides)
	return definition


func _build_property_definitions(provider_id: String, property_name: String, property_info: Dictionary, overrides: Dictionary) -> Array[ACEDefinition]:
	var output: Array[ACEDefinition] = []
	var property_type: int = int(property_info.get("type", TYPE_NIL))
	var display_name: String = _string_override(overrides, "name", _analyzer.build_property_display_name(property_name))
	var category: String = _string_override(overrides, "category", EventSheetCategoryInference.infer_category(property_name, ACEDefinition.ACEType.EXPRESSION, property_type))
	var description: String = _string_override(overrides, "description", "Gameplay property generated from an exported variable.")
	var icon_name: String = _string_override(overrides, "icon", "property")

	var expression_definition := ACEDefinition.new()
	expression_definition.provider_id = provider_id
	expression_definition.id = "property:%s" % property_name
	expression_definition.display_name = display_name
	expression_definition.category = category
	expression_definition.ace_type = ACEDefinition.ACEType.EXPRESSION
	expression_definition.description = description
	expression_definition.return_type = property_type
	expression_definition.icon = icon_name
	expression_definition.metadata = {
		"semantic_source": "reflection",
		"source_kind": "property",
		"source_name": property_name,
		"display_template": display_name
	}
	# Exported properties are editor-exposed: their value can be overridden in the inspector.
	expression_definition.editor_exposed = bool(overrides.get("editor_exposed", _property_is_exposable(property_type)))
	expression_definition.property_hint = _infer_property_hint(property_type, overrides)
	expression_definition.hint_string = _string_override(overrides, "hint_string", "")
	expression_definition.widget_hint = _string_override(overrides, "widget_hint", "")
	expression_definition.category_override = _string_override(overrides, "category_override", "")
	# Real code behind the picker entry (the covenant: nothing may compile to nothing).
	# Inserted into expressions as-is for owned instances; the node form is parameterized
	# to {target} by _parameterize_node_target and re-substitutes its default on insert.
	# An explicit @ace_codegen_template override still wins inside _apply_template_overrides.
	expression_definition.metadata["codegen_template"] = _property_access(provider_id, property_name)
	_apply_template_overrides(expression_definition, overrides)
	_add_value_param(expression_definition, false)
	output.append(expression_definition)

	# The write-side actions inherit the member/class icon override too (a pack's own icon),
	# with the generic property-action marker only as the last fallback.
	var action_icon: String = _string_override(overrides, "icon", "property_action")
	var set_definition := _build_property_action_definition(provider_id, property_name, display_name, category, "set", "Set %s" % display_name, TYPE_NIL, "value", action_icon)
	output.append(set_definition)
	if property_type in [TYPE_INT, TYPE_FLOAT]:
		# One of a list of choices is a number in the code and nothing to add to. A sheet that has such a row
		# keeps it working, and no new one is offered. Flags are not one choice, so they keep both rows.
		var is_choice: bool = int(property_info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_ENUM
		for sum: Array in [["add", "Add To %s"], ["subtract", "Subtract From %s"]]:
			var sum_definition := _build_property_action_definition(provider_id, property_name, display_name, category, sum[0], sum[1] % display_name, TYPE_NIL, "amount", action_icon)
			if is_choice:
				sum_definition.metadata["sum_of_choice"] = true
				sum_definition.metadata["deprecated"] = true
			output.append(sum_definition)
	return output


const PROPERTY_ACTION_SENTENCES: Dictionary = {"set": "Sets %s.", "add": "Adds to %s.", "subtract": "Subtracts from %s."}


func _build_property_action_definition(provider_id: String, property_name: String, display_name: String, category: String, prefix: String, action_name: String, return_type: int, parameter_name: String = "value", icon_name: String = "property_action") -> ACEDefinition:
	var definition := ACEDefinition.new()
	definition.provider_id = provider_id
	definition.id = "%s:%s" % [prefix, property_name]
	definition.display_name = action_name
	definition.category = category
	definition.ace_type = ACEDefinition.ACEType.ACTION
	definition.description = str(PROPERTY_ACTION_SENTENCES.get(prefix, "Changes %s.")) % display_name
	definition.parameters = [
		{
			"id": parameter_name,
			"display_name": _analyzer.build_property_display_name(parameter_name),
			"type": TYPE_NIL,
			"default_value": "0"
		}
	]
	definition.return_type = return_type
	definition.icon = icon_name
	definition.metadata = {
		"semantic_source": "reflection",
		"source_kind": "property_action",
		"source_name": property_name,
		"display_template": "%s {%s}" % [action_name, parameter_name]
	}
	# Property writes used to carry NO template and compiled to EMPTY output (a silent
	# no-op). Synthesize the real assignment: node providers write through the behavior
	# node (parameterized to a retargetable {target} param below), everything else
	# through the compiler-declared owned instance.
	var operator: String = "=" if prefix == "set" else ("+=" if prefix == "add" else "-=")
	definition.metadata["codegen_template"] = "%s %s {%s}" % [_property_access(provider_id, property_name), operator, parameter_name]
	_parameterize_node_target(definition)
	_add_value_param(definition, true)
	return definition


## The code path a reflected property compiles through: the autoload singleton by name
## when the provider is one, the behavior node for Node providers (and
## @ace_expose_all(node) providers), the compiler-declared owned instance
## (__eventsheet_provider_<Class>) for RefCounted/Resource utility classes.
func _property_access(provider_id: String, property_name: String) -> String:
	if not _autoload_singleton.is_empty():
		return "%s.%s" % [_autoload_singleton, property_name]
	if _provider_is_node or _expose_all_mode == "node":
		return "$%s.%s" % [_provider_node_name, property_name]
	if not _value_param_id.is_empty():
		return "{%s}.%s" % [_value_param_id, property_name]
	return "__eventsheet_provider_%s.%s" % [provider_id, property_name]


## The autoload entry whose script path matches this provider script, or "". Resolved per
## generate_from_object call so the same generator instance serves scans and tests alike.
static func _autoload_name_for(script: Script) -> String:
	if script == null or script.resource_path.is_empty():
		return ""
	return autoload_name_for_path(script.resource_path)


## The autoload name Godot loads `script_path` under, or "": an Autoload row naming the script
## itself, or a scene whose root node carries it. The scene beside the script (the one a global made
## as a scene writes) is taken without reading it; a scene elsewhere or under another name - common
## in existing projects - is read for its root node's script.
static func autoload_name_for_path(script_path: String) -> String:
	if script_path.is_empty():
		return ""
	for property_info: Dictionary in ProjectSettings.get_property_list():
		var setting_name: String = str(property_info.get("name", ""))
		if not setting_name.begins_with("autoload/"):
			continue
		var target: String = str(ProjectSettings.get_setting(setting_name, "")).trim_prefix("*")
		if target == script_path or target == script_path.get_basename() + ".tscn" \
				or (target.get_extension() == "tscn" and scene_root_script(target) == script_path):
			return setting_name.trim_prefix("autoload/")
	return ""


## The script on a .tscn scene's root node, read off the scene's text without loading it, or "".
## Remembered per scene until the file changes: a scan asks once for every provider script.
static func scene_root_script(scene_path: String) -> String:
	if not FileAccess.file_exists(scene_path):
		return ""
	var stamp: String = "%s@%d" % [scene_path, FileAccess.get_modified_time(scene_path)]
	if not _scene_root_scripts.has(stamp):
		_scene_root_scripts[stamp] = _read_scene_root_script(FileAccess.get_file_as_string(scene_path))
	return _scene_root_scripts[stamp]


static func _read_scene_root_script(text: String) -> String:
	var root_at: int = text.find("[node ")
	if root_at < 0:
		return ""
	var block_end: int = text.find("\n[", root_at + 1)
	var root_block: String = text.substr(root_at, -1 if block_end < 0 else block_end - root_at)
	var script_ref: RegExMatch = RegEx.create_from_string(
		"(?m)^script\\s*=\\s*ExtResource\\(\\s*\"?([^\")\\s]+)\"?\\s*\\)").search(root_block)
	if script_ref == null:
		return ""
	for line: String in text.substr(0, root_at).split("\n"):
		if line.begins_with("[ext_resource") and line.contains("id=\"%s\"" % script_ref.get_string(1)):
			var path: RegExMatch = RegEx.create_from_string("path=\"([^\"]+)\"").search(line)
			return "" if path == null else path.get_string(1)
	return ""


func _build_method_definition(provider_id: String, method_name: String, method_info: Dictionary, overrides: Dictionary) -> ACEDefinition:
	var parameter_definitions: Array = _build_parameter_definitions(method_info.get("args", []), overrides, method_info.get("default_args", []))
	var parameter_types: Array = []
	for parameter_definition in parameter_definitions:
		parameter_types.append(parameter_definition.get("type", TYPE_NIL))
	var return_info: Variant = method_info.get("return", {})
	var return_type: int = TYPE_NIL
	if return_info is Dictionary:
		return_type = int((return_info as Dictionary).get("type", TYPE_NIL))
	var ace_type: int = _resolve_method_ace_type(return_type, overrides)
	var display_name: String = _string_override(overrides, "name", _analyzer.build_method_display_name(method_name, ace_type))
	var category: String = _string_override(overrides, "category", EventSheetCategoryInference.infer_category(method_name, ace_type, return_type, parameter_types))
	var definition := ACEDefinition.new()
	definition.provider_id = provider_id
	definition.id = "method:%s" % method_name
	definition.display_name = display_name
	definition.category = category
	definition.ace_type = ace_type
	definition.description = _string_override(overrides, "description", "Gameplay capability generated from a script method.")
	definition.parameters = parameter_definitions
	definition.return_type = return_type
	definition.icon = _string_override(overrides, "icon", _icon_for_ace_type(ace_type))
	definition.metadata = {
		"semantic_source": "reflection",
		"source_kind": "method",
		"source_name": method_name,
		"display_template": _build_method_display_template(display_name, parameter_definitions)
	}
	# A looping condition (@ace_looping): applying it becomes a pick filter over the method's
	# returned collection, so the event's actions loop once per item. The iterator name rides
	# along for the filter the dock creates.
	if bool(overrides.get("looping", false)):
		definition.metadata["looping"] = true
		definition.metadata["looping_iterator"] = str(overrides.get("looping_iterator", "item"))
	# Methods with primitive params (non-signal, non-hidden) can be editor-exposed.
	definition.editor_exposed = bool(overrides.get("editor_exposed", _method_is_exposable(ace_type, return_type, parameter_definitions)))
	definition.property_hint = int(overrides.get("property_hint", PROPERTY_HINT_NONE))
	definition.hint_string = _string_override(overrides, "hint_string", "")
	definition.widget_hint = _string_override(overrides, "widget_hint", "")
	definition.category_override = _string_override(overrides, "category_override", "")
	# A registered autoload is a live global: synthesize the singleton call by name - the
	# owned-instance bake would spawn a SECOND bus, and the $-node form resolves the wrong
	# branch. Otherwise, @ace_expose_all(node) synthesizes the node-targeted call so no
	# per-method @ace_codegen_template is needed; _parameterize_node_target (inside
	# _apply_template_overrides) then turns the leading $Provider. into a configurable
	# {target} "On node" param. An explicit override still wins below.
	if str(definition.metadata.get("codegen_template", "")).is_empty():
		var __arg_ids: PackedStringArray = PackedStringArray()
		for __pd in parameter_definitions:
			__arg_ids.append("{%s}" % str((__pd as Dictionary).get("id", "")))
		if not _autoload_singleton.is_empty():
			definition.metadata["codegen_template"] = "%s.%s(%s)" % [_autoload_singleton, method_name, ", ".join(__arg_ids)]
		elif _is_static(method_info):
			# Called by its class's name: there is no instance for it to act on.
			definition.metadata["codegen_template"] = "%s.%s(%s)" % [_provider_node_name, method_name, ", ".join(__arg_ids)]
		elif _expose_all_mode == "node" or (_project_script and _provider_is_node):
			# A Node script's function acts on the node that wears it, named by class and retargetable.
			definition.metadata["codegen_template"] = "$%s.%s(%s)" % [_provider_node_name, method_name, ", ".join(__arg_ids)]
		elif not _value_param_id.is_empty():
			definition.metadata["codegen_template"] = "{%s}.%s(%s)" % [_value_param_id, method_name, ", ".join(__arg_ids)]
	_apply_template_overrides(definition, _aimed_at_node(overrides, method_name, parameter_definitions))
	_add_value_param(definition, str(overrides.get("display_template", "")).is_empty())
	return definition


## True when a reflected method is a `static func`.
static func _is_static(method_info: Dictionary) -> bool:
	return (int(method_info.get("flags", 0)) & METHOD_FLAG_STATIC) != 0


## A project script that is not a Node holds its state in an instance the sheet has to name: this puts
## that instance in front of the row as a parameter, the way "On node" does for a node. A row whose
## call does not go through the instance (an authored template, a static, an autoload) is left alone.
## `into_sentence` appends "on {param}" to the row's sentence so the value it acts on is on the row.
func _add_value_param(definition: ACEDefinition, into_sentence: bool) -> void:
	var token: String = "{%s}" % _value_param_id
	if _value_param_id.is_empty() or not str(definition.metadata.get("codegen_template", "")).contains(token):
		return
	var parameter: Dictionary = {
		"id": _value_param_id,
		"display_name": "On resource" if _value_param_id == "resource" else "On object",
		"description": "Which one this acts on: a variable that holds it, for example my_item.",
		"type": TYPE_STRING,
		"default_value": "null",
		"property_hint": PROPERTY_HINT_NONE,
		"hint": "expression",
		"hint_string": "",
		"widget_hint": "",
		"options": [],
		"autocomplete": []
	}
	var reordered: Array = [parameter]
	reordered.append_array(definition.parameters)
	definition.parameters = reordered
	if into_sentence and definition.ace_type != ACEDefinition.ACEType.EXPRESSION:
		definition.metadata["display_template"] = "%s on %s" % [str(definition.metadata.get("display_template", definition.display_name)), token]


## A named sheet that publishes a function writes the call as a bare `fn({args})` into its own
## script, which is a call on itself - correct inside that file and wrong in any OTHER sheet, where
## it would call a function that sheet does not have. When a Node script is read as a vocabulary and
## its call line is exactly that bare call of this method, the call is aimed at the node by its
## class, the way a behaviour pack's is, so the row gets an "On node" slot. A call the author
## qualified by hand, or wrote any other shape, is left alone. The script itself is never touched.
func _aimed_at_node(overrides: Dictionary, method_name: String, parameter_definitions: Array) -> Dictionary:
	if not _provider_is_node or not _autoload_singleton.is_empty() or _provider_node_name.is_empty():
		return overrides
	var written: String = str(overrides.get("codegen_template", "")).strip_edges()
	var arguments: PackedStringArray = PackedStringArray()
	for parameter_definition: Variant in parameter_definitions:
		arguments.append("{%s}" % str((parameter_definition as Dictionary).get("id", "")))
	if written != "%s(%s)" % [method_name, ", ".join(arguments)]:
		return overrides
	var aimed: Dictionary = overrides.duplicate()
	aimed["codegen_template"] = "$%s.%s" % [_provider_node_name, written]
	return aimed


func _resolve_method_ace_type(return_type: int, overrides: Dictionary) -> int:
	var forced_ace_type: int = int(overrides.get("forced_ace_type", -1))
	if forced_ace_type >= 0:
		return forced_ace_type
	if return_type == TYPE_BOOL:
		return ACEDefinition.ACEType.CONDITION
	if return_type == TYPE_NIL:
		return ACEDefinition.ACEType.ACTION
	return ACEDefinition.ACEType.EXPRESSION


## Builds the picker's parameter list. `default_args` is the method's OWN GDScript defaults, tail
## aligned (Godot lists only the trailing defaulted arguments), so `func drive(t: float = 1.0)` gives
## its row a sensible starting value with no annotation at all - an `@ace_param(t, default: …)`
## still wins over it, and a param with neither falls back to type-zero as before.
func _build_parameter_definitions(raw_args: Variant, overrides: Dictionary = {}, default_args: Variant = []) -> Array:
	var output: Array = []
	if not (raw_args is Array):
		return output
	var param_overrides: Dictionary = overrides.get("params", {})
	var param_hints: Dictionary = overrides.get("param_hints", {})
	var param_options: Dictionary = overrides.get("param_options", {})
	var param_autocomplete: Dictionary = overrides.get("param_autocomplete", {})
	var param_descriptions: Dictionary = overrides.get("param_descriptions", {})
	var param_defaults: Dictionary = overrides.get("param_defaults", {})
	# WHICH KEY the starting value was written with, carried through so a reader can tell a value the
	# author named from one nothing named. It matters for exactly one value - the empty one - which is
	# a real starting value under `default_word:` and an absence everywhere else.
	var param_default_spellings: Dictionary = overrides.get("param_default_spellings", {})
	# Godot reports default_args for the LAST N arguments, so the first defaulted argument sits at
	# index (arg_count - default_count). Anything before that genuinely has no default.
	var gdscript_defaults: Array = default_args if default_args is Array else []
	var first_defaulted: int = (raw_args as Array).size() - gdscript_defaults.size()
	var argument_index: int = -1
	for argument_info in raw_args:
		argument_index += 1
		if not (argument_info is Dictionary):
			continue
		var argument_dict: Dictionary = argument_info
		var argument_name: String = str(argument_dict.get("name", ""))
		if argument_name.is_empty():
			continue
		var parameter_override: Dictionary = param_overrides.get(argument_name, {})
		if param_hints.has(argument_name) and not parameter_override.has("hint"):
			parameter_override = parameter_override.duplicate()
			parameter_override["hint"] = str(param_hints[argument_name])
		if param_options.has(argument_name) and not parameter_override.has("options"):
			parameter_override = parameter_override.duplicate()
			parameter_override["options"] = param_options[argument_name]
		if param_autocomplete.has(argument_name) and not parameter_override.has("autocomplete"):
			parameter_override = parameter_override.duplicate()
			parameter_override["autocomplete"] = param_autocomplete[argument_name]
		var param_type: int = int(parameter_override.get("type", argument_dict.get("type", TYPE_NIL)))
		var hint_value: String = str(parameter_override.get("hint", ""))
		if hint_value.is_empty():
			hint_value = _convention_hint(argument_name)
		# Default resolution, most explicit first: an @ace_param(default:) the author wrote, then the
		# method's own GDScript default, then type-zero. The middle step is what makes a plain
		# `func fire(power: float = 25.0)` land in the picker already reading 25.0.
		var normalized_options: Array = _normalize_options_to_key_label(parameter_override.get("options", []))
		var default_text: Variant = parameter_override.get("default_value", null)
		if default_text == null and param_defaults.has(argument_name):
			default_text = str(param_defaults[argument_name])
		if default_text == null and argument_index >= first_defaulted and first_defaulted >= 0:
			var gdscript_default: Variant = gdscript_defaults[argument_index - first_defaulted]
			# A DROPDOWN's reflected default is read as the WORD it is, not as the source text that
			# spells it. `func is_at_bound(side: String = "any")` reaches here as the String `any`,
			# and `_to_code_literal` would hand back the six characters `"any"` - quote marks and
			# all - which equals none of the dropdown's bare keys. The params dialog selects an index
			# only on an exact key match, so that default left the OptionButton on item 0 and Is At
			# Bound opened reading "left" while its own method said "any". Only a String is read this
			# way, and only when the parameter has options: everywhere else the source text IS the
			# right answer, and an option key cannot be quoted in the first place (the annotation
			# round trip strips such a pair back off, which is why word dropdowns carry their quotes
			# in the TEMPLATE). Reading it here rather than un-quoting afterwards also leaves an
			# annotation free to carry a default that keeps its own quotes.
			if gdscript_default is String and not normalized_options.is_empty():
				default_text = str(gdscript_default)
			else:
				default_text = EventSheetCompiler._to_code_literal(gdscript_default)
		# A DROPDOWN WITH NO DEFAULT OPENS ON ITS FIRST WORD, and now HOLDS that word too. The params
		# dialog adds one item per option and calls `select` only on an exact key match, so an
		# OptionButton whose default matched nothing showed item 0 - while the row it wrote stored
		# the type-zero fallback, the empty string. Forty-two shipped pack parameters were in that
		# state, and a row dropped without opening the dialog emitted `set_pin_mode("")`: a word the
		# pack does not understand, shown as a word it does. Reading the first key here makes the
		# stored value agree with the shown one, which is one rule where there were two.
		# A first option that is deliberately BLANK (a `{"key": ""}` entry - "no filter", "keep the
		# current one") answers "" through this same line, because the blank IS its first word. And
		# a parameter that names its own default still wins: `default_word:` is the spelling that
		# can say the value is empty on a parameter whose dropdown does not offer a blank.
		if default_text == null and not normalized_options.is_empty():
			default_text = str((normalized_options[0] as Dictionary).get("key", ""))
		if default_text == null:
			default_text = _default_value_for_type(param_type)
		output.append({
			"id": argument_name,
			"display_name": str(parameter_override.get("display_name", _analyzer.build_property_display_name(argument_name))),
			"description": str(parameter_override.get("description", param_descriptions.get(argument_name, ""))),
			"type": param_type,
			"default_value": default_text,
			"default_spelling": str(parameter_override.get("default_spelling",
				param_default_spellings.get(argument_name, ""))),
			"property_hint": int(parameter_override.get("property_hint", PROPERTY_HINT_NONE)),
			"hint": hint_value,
			"hint_string": str(parameter_override.get("hint_string", "")),
			"widget_hint": str(parameter_override.get("widget_hint", "")),
			"options": normalized_options,
			# A choice stored as a member written out (ScreenFx.EffectQuality.LIGHTER) is shown by its label.
			"display_option_labels": normalized_options.any(func(option: Dictionary) -> bool: return str(option["key"]).contains(".") and str(option["key"]).replace(".", "").is_valid_ascii_identifier()),
			"autocomplete": _normalize_autocomplete(parameter_override.get("autocomplete", []))
		})
	return output



## Derives a widget hint from a parameter's NAME when no annotation set one, so common
## params get the right picker with zero ceremony. Any explicit hint (long or one-line
## form) wins; the conventions are deliberately narrow to avoid surprising matches.
func _convention_hint(argument_name: String) -> String:
	if argument_name == "color" or argument_name == "colour" or argument_name.ends_with("_color") or argument_name.ends_with("_colour"):
		return "color"
	if argument_name == "animation" or argument_name == "anim" or argument_name.ends_with("_anim") or argument_name.ends_with("_animation"):
		return "animation_reference"
	if argument_name == "signal_name" or argument_name.ends_with("_signal"):
		return "signal_reference"
	if argument_name == "scene_path" or argument_name.ends_with("_scene"):
		return "scene_path"
	if argument_name == "audio_path" or argument_name.ends_with("_audio"):
		return "audio_path"
	# Physics-layer masks get the checkable layer picker (named layers by name) - plain
	# "mask" is deliberately NOT matched: some ACEs use it for a single layer NUMBER.
	if argument_name == "collision_mask_3d" or argument_name.ends_with("_mask_3d"):
		return "physics_layer_3d"
	if argument_name == "collision_mask" or argument_name.ends_with("_mask"):
		return "physics_layer_2d"
	return ""


func _build_method_display_template(display_name: String, parameters: Array) -> String:
	if parameters.is_empty():
		return display_name
	var parts: Array[String] = [display_name]
	for parameter_definition in parameters:
		parts.append("{%s}" % str(parameter_definition.get("id", "value")))
	return " ".join(parts)


func _default_value_for_type(value_type: int) -> String:
	match value_type:
		TYPE_INT:
			return "0"
		TYPE_FLOAT:
			return "0.0"
		TYPE_BOOL:
			return "false"
		_:
			return ""


func _icon_for_ace_type(ace_type: int) -> String:
	match ace_type:
		ACEDefinition.ACEType.CONDITION:
			return "condition"
		ACEDefinition.ACEType.EXPRESSION:
			return "expression"
		ACEDefinition.ACEType.TRIGGER:
			return "trigger"
		_:
			return "action"


## Returns true when a method ACE is eligible for editor parameter exposure.
## Conditions and actions with all-primitive parameters are exposable.
## Expressions are only exposable when their return type is a primitive.
## Triggers are never editor-exposed.
func _method_is_exposable(ace_type: int, return_type: int, params: Array) -> bool:
	if ace_type == ACEDefinition.ACEType.TRIGGER:
		return false
	if ace_type == ACEDefinition.ACEType.EXPRESSION:
		if return_type not in PRIMITIVE_TYPES:
			return false
	for param in params:
		if not (param is Dictionary):
			return false
		var ptype: int = int((param as Dictionary).get("type", TYPE_NIL))
		if ptype not in PRIMITIVE_TYPES:
			return false
	return true


func _property_is_exposable(property_type: int) -> bool:
	return property_type in PRIMITIVE_TYPES


## Infer a PropertyHint for the given Variant type.
## Callers can pass a "property_hint" override in the overrides dict
## (e.g. PROPERTY_HINT_RANGE for a bounded integer).
func _infer_property_hint(value_type: int, overrides: Dictionary) -> int:
	var hint_override: int = int(overrides.get("property_hint", -1))
	if hint_override >= 0:
		return hint_override
	# Default hints by type; extend here as richer widgets are added.
	match value_type:
		TYPE_INT, TYPE_FLOAT:
			return PROPERTY_HINT_NONE
		TYPE_STRING:
			return PROPERTY_HINT_NONE
		_:
			return PROPERTY_HINT_NONE


func _string_override(overrides: Dictionary, key: String, default_value: String) -> String:
	var resolved: String = str(overrides.get(key, ""))
	return resolved if not resolved.is_empty() else default_value


func _normalize_options_to_key_label(raw_options: Variant) -> Array:
	var output: Array = []
	if not (raw_options is Array):
		return output
	for option_entry in raw_options:
		if option_entry is Dictionary:
			var option_dict: Dictionary = option_entry as Dictionary
			# WHICH FIELD NAMES THE KEY is decided by which field is PRESENT, never by which one
			# happens to be non-empty. A blank is an answer some verbs are built around ("leave the
			# family empty to move the whole list"), so an entry that spells `key` owns its key even
			# when that key is "" - reading past it to `value` or `label` would silently turn the
			# blank choice into the words next to it, and dropping it would take the choice away.
			# Only an entry that names none of the three is nothing at all.
			var option_key: String = ""
			if option_dict.has("key"):
				option_key = str(option_dict["key"])
			elif option_dict.has("value"):
				option_key = str(option_dict["value"])
			elif option_dict.has("label"):
				option_key = str(option_dict["label"])
			else:
				continue
			output.append({
				"key": option_key,
				"label": str(option_dict.get("label", option_key))
			})
			continue
		# A BARE blank is not the same statement as an entry that spells `key: ""`: in a plain list
		# it is a stray separator ("a||b"), which is why this half still drops it.
		var scalar: String = str(option_entry)
		if scalar.is_empty():
			continue
		output.append({"key": scalar, "label": scalar})
	return output


## Autocomplete suggestions are a flat list of insert-verbatim strings (an editable combo,
## not a key/label dropdown). Mirrors _normalize_options_to_key_label's tolerance.
func _normalize_autocomplete(raw_suggestions: Variant) -> Array:
	var output: Array = []
	if not (raw_suggestions is Array):
		return output
	for suggestion in raw_suggestions:
		var text: String = str(suggestion).strip_edges()
		if not text.is_empty():
			output.append(text)
	return output
