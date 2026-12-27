@tool
class_name EventSheetSemanticAnalyzer
extends RefCounted

## Every annotation token the provider dialect understands, plus the sheet-attribute
## markers the compiler writes into pack .gd files (a pack is a compiled sheet AND a
## provider, so those markers are legitimate in scanned sources). Anything else that
## looks like an @ace_ annotation is a typo and gets a warning instead of vanishing.
const KNOWN_ANNOTATIONS := {
	"@ace_hidden": true,
	"@ace_deprecated": true,
	"@ace_succeeded_by": true,
	"@ace_category": true,
	"@ace_provider_id": true,
	"@ace_name": true,
	"@ace_description": true,
	"@ace_icon": true,
	"@ace_action": true,
	"@ace_condition": true,
	"@ace_expression": true,
	"@ace_trigger": true,
	"@ace_looping": true,
	"@ace_display_template": true,
	"@ace_codegen_template": true,
	"@ace_param_options": true,
	"@ace_param_autocomplete": true,
	"@ace_param_hint": true,
	"@ace_param": true,
	"@ace_tags": true,
	"@ace_expose_all": true,
	"@ace_featured": true,
	"@ace_family": true,
	"@ace_family_member": true,
	"@ace_family_var": true,
	"@ace_group": true,
	"@ace_region": true,
	"@ace_includes": true,
	"@ace_uses": true,
	"@ace_requires": true,
	"@ace_version": true,
	"@ace_author": true,
	"@ace_help": true,
	# A spelling this verb is written as by hand, as a marked example. Read by the importer
	# (EventForgePackSpellings) rather than by the generator - it changes how an opened file READS,
	# never what a row emits - so it is known here to keep it out of the typo warning.
	"@ace_lift_example": true
}


func parse_source_metadata(script: Script) -> Dictionary:
	var metadata := {
		"class_name": "",
		"class_description": "",
		"tags": [],
		"stateful": false,
		"expose_all": false,
		"expose_all_mode": "",
		"default_category": "",
		"default_icon": "",
		"native_icon": "",
		"unknown_annotations": [],
		"signals": {},
		"methods": {},
		"properties": {}
	}
	if script == null or script.resource_path.is_empty() or not FileAccess.file_exists(script.resource_path):
		return metadata
	var source: String = EventSheetAnnotationLine.canonical_text(FileAccess.get_file_as_string(script.resource_path))
	# A `static func` is a row in a script the reader wrote. The plugin's own packs carry statics that were
	# never published, so there it is a row only when it writes its own @ace_codegen_template.
	var reads_statics: bool = not ShippedScripts.is_shipped(script.resource_path)
	var pending_directives: Array[String] = []
	var pending_export: bool = false
	# The compiler emits the class description as a `##` block right AFTER `extends` (Godot's
	# doc position); capture that contiguous block too, so generated packs get a provider
	# description without hand-annotating. The first blank/non-doc line ends the block - a
	# member's own doc (always separated by a blank line) is never swallowed.
	var awaiting_class_doc: bool = false
	var class_doc_lines: PackedStringArray = PackedStringArray()
	for raw_line in source.split("\n"):
		var stripped: String = raw_line.strip_edges()
		# Instance state: a variable declared at the top level (a static one is global, not an instance's).
		if raw_line.begins_with("var ") or raw_line.begins_with("@export") or raw_line.begins_with("@onready"):
			metadata["stateful"] = true
		if awaiting_class_doc:
			if stripped.begins_with("## ") and not stripped.begins_with("## @"):
				class_doc_lines.append(stripped.trim_prefix("##").strip_edges())
				continue
			awaiting_class_doc = false
		if stripped.is_empty():
			continue
		if stripped.begins_with("class_name ") or stripped.begins_with("extends "):
			# Leading `##` doc lines become the provider's description (zero-config addon
			# metadata: everything derives from the script itself, no manifest).
			if str(metadata["class_description"]).is_empty():
				var doc_lines: Array[String] = []
				for pending in pending_directives:
					match _annotation_token(pending):
						"@ace_tags":
							# `@ace_tags(movement, retro, jam)` -> provider tags (searchable
							# in the picker, filterable over MCP, shown in tooltips).
							for raw_tag in _extract_annotation_value(pending).split(","):
								if not raw_tag.strip_edges().is_empty():
									(metadata["tags"] as Array).append(raw_tag.strip_edges())
						"@ace_expose_all":
							# One class-level opt-in: every own public method/signal becomes an ACE with
							# zero per-member annotations (type from return type, name from the identifier,
							# codegen synthesized). `@ace_expose_all(node)` synthesizes the node-targeted
							# $Provider.method() form (vs the owned-instance default) for behaviors.
							metadata["expose_all"] = true
							if _extract_annotation_value(pending).strip_edges() == "node":
								metadata["expose_all_mode"] = "node"
						"@ace_category":
							# Class-level category is the pack-wide default: every member without
							# its own @ace_category inherits it (member annotations win).
							metadata["default_category"] = _extract_annotation_value(pending)
						"@ace_provider_id":
							metadata["provider_id"] = _extract_annotation_value(pending).strip_edges()
						"@ace_icon":
							# Class-level icon likewise defaults every member's picker icon.
							metadata["default_icon"] = _extract_annotation_value(pending)
						"":
							doc_lines.append(pending)
						var other_token:
							_note_unknown_annotation(other_token, metadata)
				metadata["class_description"] = " ".join(doc_lines).strip_edges()
			pending_directives.clear()
			pending_export = false
			if stripped.begins_with("class_name "):
				metadata["class_name"] = stripped.trim_prefix("class_name ").strip_edges()
			elif stripped.begins_with("extends "):
				awaiting_class_doc = true
			continue
		if stripped.begins_with("##"):
			pending_directives.append(stripped.trim_prefix("##").strip_edges())
			continue
		if stripped.begins_with("@ace_"):
			pending_directives.append(stripped)
			continue
		if stripped.begins_with("@icon("):
			# The native @icon class annotation doubles as the member-icon default (below an
			# explicit class-level ## @ace_icon and a registrar pack_icon): every behaviour pack
			# already ships one, so its reflected signals/properties/methods show the pack's own
			# icon in the picker and on viewport object labels with zero extra annotations.
			var native_icon: String = stripped.trim_prefix("@icon(").trim_suffix(")").strip_edges().trim_prefix("\"").trim_suffix("\"")
			if native_icon.begins_with("res://"):
				metadata["native_icon"] = native_icon
			continue
		if stripped.begins_with("@export"):
			pending_export = true
			var inline_property_name: String = _parse_var_name(stripped)
			if not inline_property_name.is_empty():
				metadata["properties"][inline_property_name] = _build_overrides(pending_directives, true, metadata)
				pending_directives.clear()
				pending_export = false
			continue
		if stripped.begins_with("signal "):
			var signal_name: String = _parse_signal_name(stripped)
			metadata["signals"][signal_name] = _build_overrides(pending_directives, false, metadata)
			pending_directives.clear()
			pending_export = false
			continue
		if stripped.begins_with("func ") or (stripped.begins_with("static func ") and (reads_statics or "\n".join(pending_directives).contains("@ace_codegen_template("))):
			var method_name: String = _parse_func_name(stripped.trim_prefix("static "))
			metadata["methods"][method_name] = _build_overrides(pending_directives, false, metadata)
			pending_directives.clear()
			pending_export = false
			continue
		if pending_export and stripped.begins_with("var "):
			var property_name: String = _parse_var_name(stripped)
			metadata["properties"][property_name] = _build_overrides(pending_directives, true, metadata)
			pending_directives.clear()
			pending_export = false
			continue
		if not stripped.begins_with("@"):
			pending_directives.clear()
			pending_export = false
	if str(metadata["class_description"]).is_empty() and not class_doc_lines.is_empty():
		metadata["class_description"] = " ".join(class_doc_lines).strip_edges()
	_merge_registrar_metadata(script, metadata)
	if str(metadata["default_icon"]).is_empty():
		metadata["default_icon"] = str(metadata.get("native_icon", ""))
	_apply_class_defaults(metadata)
	_warn_unknown_annotations(script.resource_path, metadata)
	return metadata


## Providers may also register through the typed hook
## `static func _eventforge_register(reg: EventForgeRegistrar) -> void` - real code,
## so the script editor autocompletes the vocabulary and typos are compile errors.
## The hook's output merges ONTO the comment dialect field by field (explicit
## registrar calls win), BEFORE class defaults fill the gaps, so both dialects flow
## through one pipeline and stay definition-equivalent.
func _merge_registrar_metadata(script: Script, metadata: Dictionary) -> void:
	var has_hook: bool = false
	for method_info in script.get_script_method_list():
		if str(method_info.get("name", "")) == "_eventforge_register":
			has_hook = true
			break
	if not has_hook:
		return
	var registrar := EventForgeRegistrar.new()
	script.call("_eventforge_register", registrar)
	if not registrar.pack_category_value.is_empty() and str(metadata.get("default_category", "")).is_empty():
		metadata["default_category"] = registrar.pack_category_value
	if not registrar.pack_icon_value.is_empty() and str(metadata.get("default_icon", "")).is_empty():
		metadata["default_icon"] = registrar.pack_icon_value
	for tag in registrar.pack_tags:
		if not (metadata["tags"] as Array).has(tag):
			(metadata["tags"] as Array).append(tag)
	for member_name in registrar.members:
		var entry: Dictionary = registrar.members[member_name]
		var section: String = str(entry.get("section", "methods"))
		var section_dict: Dictionary = metadata.get(section, {})
		var base: Dictionary = section_dict.get(member_name, _build_overrides([], section == "properties", metadata))
		var registrar_overrides: Dictionary = entry.get("overrides", {})
		for key in registrar_overrides:
			if key in ["param_hints", "param_options", "param_autocomplete", "param_descriptions"]:
				# Param channels merge per param so a registrar call can refine one
				# parameter without erasing comment annotations on the others.
				var merged: Dictionary = base.get(key, {})
				for param_name in (registrar_overrides[key] as Dictionary):
					merged[param_name] = (registrar_overrides[key] as Dictionary)[param_name]
				base[key] = merged
			else:
				base[key] = registrar_overrides[key]
		section_dict[member_name] = base
		metadata[section] = section_dict


## Members without their own category/icon inherit the class-level defaults
## (precedence: member annotation > class default > the generator's per-kind fallback).
func _apply_class_defaults(metadata: Dictionary) -> void:
	var default_category: String = str(metadata.get("default_category", ""))
	var default_icon: String = str(metadata.get("default_icon", ""))
	if default_category.is_empty() and default_icon.is_empty():
		return
	for section in ["signals", "methods", "properties"]:
		var entries: Dictionary = metadata.get(section, {})
		for member_name in entries:
			var overrides: Dictionary = entries[member_name]
			if not default_category.is_empty() and str(overrides.get("category", "")).is_empty():
				overrides["category"] = default_category
			if not default_icon.is_empty() and str(overrides.get("icon", "")).is_empty():
				overrides["icon"] = default_icon


func _warn_unknown_annotations(script_path: String, metadata: Dictionary) -> void:
	var unknown: Array = metadata.get("unknown_annotations", [])
	if unknown.is_empty():
		return
	push_warning("EventSheets: %s ignores unknown ACE annotation(s): %s (typo?)" % [
		script_path, ", ".join(PackedStringArray(unknown))
	])


func _note_unknown_annotation(token: String, metadata: Dictionary) -> void:
	if token.is_empty() or KNOWN_ANNOTATIONS.has(token):
		return
	var unknown: Array = metadata.get("unknown_annotations", [])
	if not unknown.has(token):
		unknown.append(token)
	metadata["unknown_annotations"] = unknown


## The bare annotation token of a directive line: "@ace_name(\"X\")" -> "@ace_name";
## returns "" for prose lines (anything not starting with @ace_).
func _annotation_token(directive: String) -> String:
	if not directive.begins_with("@ace_"):
		return ""
	var token: String = "@ace_"
	for index in range(5, directive.length()):
		var character: String = directive.substr(index, 1)
		if character == "_" or (character >= "a" and character <= "z") or (character >= "0" and character <= "9"):
			token += character
		else:
			break
	return token


func get_provider_id(target: Object, source_metadata: Dictionary) -> String:
	return provider_id_for_script(target.get_script() as Script, target.get_class(), source_metadata)


## The provider id from the script alone, for a provider reflected without an instance: its
## class_name, else its file name, else the engine class it builds on.
func provider_id_for_script(script: Script, fallback_class: String, source_metadata: Dictionary) -> String:
	var kept_id: String = str(source_metadata.get("provider_id", ""))
	if not kept_id.is_empty():
		return kept_id
	var class_name_text: String = str(source_metadata.get("class_name", ""))
	if not class_name_text.is_empty():
		return class_name_text
	if script != null and not script.resource_path.is_empty():
		# PASCAL case, not capitalize(): the provider id is interpolated into a GDScript IDENTIFIER for
		# non-Node providers (`__eventsheet_provider_<id>.member`), so `score_keeper.gd` becoming
		# "Score Keeper" emitted `__eventsheet_provider_Score Keeper.high_score` - which the compiler's
		# declaration scan then read as `__eventsheet_provider_Score` and declared `Score.new()`. The Node
		# path already pascal-cases the same fallback, so this also makes the two agree.
		return script.resource_path.get_file().get_basename().to_pascal_case()
	return fallback_class


func build_property_display_name(name: String) -> String:
	return _humanize_identifier(name)


func build_method_display_name(name: String, ace_type: int) -> String:
	var normalized: String = name
	if ace_type == ACEDefinition.ACEType.CONDITION and normalized.begins_with("is_"):
		normalized = normalized.trim_prefix("is_")
	elif ace_type == ACEDefinition.ACEType.EXPRESSION and normalized.begins_with("get_"):
		normalized = normalized.trim_prefix("get_")
	return _humanize_identifier(normalized)


func build_trigger_display_name(signal_name: String) -> String:
	return "On %s" % _humanize_identifier(signal_name)


func _build_overrides(directives: Array[String], exported: bool = false, metadata: Dictionary = {}) -> Dictionary:
	var overrides := {
		"exported": exported,
		"hidden": false,
		"featured": false,
		"deprecated": false,
		"deprecation_message": "",
		"category": "",
		"name": "",
		"description": "",
		"icon": "",
		"forced_ace_type": -1
	}
	var doc_lines: Array[String] = []
	for directive_text in directives:
		var directive: String = directive_text.strip_edges()
		match _annotation_token(directive):
			"":
				doc_lines.append(directive)
			"@ace_hidden":
				overrides["hidden"] = true
			"@ace_featured":
				# The everyday-verb highlight: the picker renders this member bold and
				# floats it to the top of its category. Reserve for a pack's hero verbs.
				overrides["featured"] = true
			"@ace_deprecated":
				# `## @ace_deprecated("Use knock_back() instead")` - the ACE keeps working (existing sheets
				# compile) but is hidden from the picker and flagged on hover, mirroring built-in .deprecated().
				# An optional SECOND argument names the successor - `@ace_deprecated("Renamed.",
				# "method:begin_wave")` - which is what a forwarding shim writes so the hover can say
				# where the verb went, matching ACEDescriptor.deprecated(message, replacement).
				overrides["deprecated"] = true
				var deprecation_parts: Array[String] = _split_outside_quotes(_extract_annotation_parens_raw(directive), ",")
				overrides["deprecation_message"] = _unquoted(deprecation_parts[0]) if deprecation_parts.size() > 0 else ""
				if deprecation_parts.size() > 1:
					overrides["replacement_ace_id"] = _unquoted(deprecation_parts[1])
			"@ace_succeeded_by":
				# `## @ace_succeeded_by(Core::GoToState, renames: next=state, defaults: seconds=1.0)` -
				# the forwarding address: where the newer spelling of this verb lives, what this row's
				# parameters are called over there, and a value for any parameter the old row never
				# had. Three facts and no more, and none of them changes what this verb does - it keeps
				# its id and its template, and every sheet already using it compiles exactly as before.
				# The pairs are |-separated so commas stay free to separate the sections, the way
				# `@ace_param`'s options list does.
				overrides["successor"] = _parse_successor_spec(_extract_annotation_parens_raw(directive))
			"@ace_category":
				overrides["category"] = _extract_annotation_value(directive)
			"@ace_name":
				overrides["name"] = _extract_annotation_value(directive)
			"@ace_description":
				overrides["description"] = _extract_annotation_value(directive)
			"@ace_icon":
				overrides["icon"] = _extract_annotation_value(directive)
			"@ace_action":
				overrides["forced_ace_type"] = ACEDefinition.ACEType.ACTION
			"@ace_condition":
				overrides["forced_ace_type"] = ACEDefinition.ACEType.CONDITION
			"@ace_expression":
				overrides["forced_ace_type"] = ACEDefinition.ACEType.EXPRESSION
			"@ace_trigger":
				overrides["forced_ace_type"] = ACEDefinition.ACEType.TRIGGER
			"@ace_looping":
				# `@ace_looping(buff)` - a LOOPING condition (the event-sheet idea): the method returns a
				# collection and applying it loops the event's actions once per item, via the
				# pick-filter machinery. The optional value names the iterator ("item" default).
				overrides["looping"] = true
				var iterator_value: String = _extract_annotation_value(directive).strip_edges()
				overrides["looping_iterator"] = iterator_value if iterator_value.is_valid_identifier() else "item"
				# Looping members sit with conditions in the picker regardless of return type.
				overrides["forced_ace_type"] = ACEDefinition.ACEType.CONDITION
			"@ace_display_template":
				overrides["display_template"] = _extract_annotation_value(directive)
			"@ace_codegen_template":
				overrides["codegen_template"] = _extract_annotation_value(directive)
			"@ace_param_options":
				# `@ace_param_options(movement horizontal, vertical, angle)` -> the param
				# renders as a dropdown (a Combo) in the params dialog. Entries are comma
				# separated, and split only OUTSIDE quotes so a quoted key may contain one.
				var options_value: String = _extract_annotation_value(directive)
				var options_split: PackedStringArray = options_value.split(" ", false, 1)
				if options_split.size() == 2:
					var param_options: Dictionary = overrides.get("param_options", {})
					var option_values: Array = []
					for raw_option: String in _split_outside_quotes(options_split[1], ","):
						var option_pair: Dictionary = _option_pair(raw_option)
						if not option_pair.is_empty():
							option_values.append(option_pair)
					param_options[options_split[0].strip_edges()] = option_values
					overrides["param_options"] = param_options
			"@ace_param_autocomplete":
				# `@ace_param_autocomplete(anim "idle", "run", "jump")` -> the param renders as
				# an EDITABLE suggest combo (autocomplete): the user may type any value AND
				# filter/pick from these. Toggled purely by the behavior's own code (present =
				# on). Values are inserted verbatim, so quote string suggestions in the source.
				# Extract the parens content RAW (unlike _extract_annotation_value, which would
				# strip the trailing quote off the last suggestion).
				var auto_open: int = directive.find("(")
				var auto_close: int = directive.rfind(")")
				var auto_value: String = ""
				if auto_open != -1 and auto_close > auto_open:
					auto_value = directive.substr(auto_open + 1, auto_close - auto_open - 1).strip_edges()
				var auto_split: PackedStringArray = auto_value.split(" ", false, 1)
				if auto_split.size() == 2:
					var param_autocomplete: Dictionary = overrides.get("param_autocomplete", {})
					var auto_values: Array = []
					for raw_suggestion in auto_split[1].split(","):
						if not raw_suggestion.strip_edges().is_empty():
							auto_values.append(raw_suggestion.strip_edges())
					param_autocomplete[auto_split[0].strip_edges()] = auto_values
					overrides["param_autocomplete"] = param_autocomplete
			"@ace_param_hint":
				# `@ace_param_hint(amount expression)` -> param "amount" gets hint "expression"
				# (drives the params dialog: expression fx field, variable_reference dropdown...).
				var hint_parts: PackedStringArray = _extract_annotation_value(directive).split(" ", false)
				if hint_parts.size() >= 2:
					var param_hints: Dictionary = overrides.get("param_hints", {})
					param_hints[hint_parts[0].strip_edges().trim_suffix(",")] = hint_parts[1].strip_edges()
					overrides["param_hints"] = param_hints
			"@ace_param":
				# `@ace_param(amount, hint: expression, options: a|b|c, desc: "Help, with commas.")` -
				# the one-line form of the param_* family: widget hint, fixed dropdown options
				# (|-separated so commas stay free for the key list), editable autocomplete
				# suggestions, and a per-param description, all in a single annotation.
				_parse_param_spec(_extract_annotation_parens_raw(directive), overrides)
			var other_token:
				_note_unknown_annotation(other_token, metadata)
	if str(overrides["description"]).is_empty() and not doc_lines.is_empty():
		# Plain `##` prose above a member IS its description: writing a normal GDScript
		# doc comment is enough; @ace_description is only needed when the picker text
		# should differ from the code documentation.
		overrides["description"] = " ".join(doc_lines).strip_edges()
	return overrides


## One `@ace_succeeded_by(<id>, renames: a=b|c=d, defaults: e=1.0)` spec, as the three-key map every
## reader of a forwarding address takes: {"id", "renames", "defaults"}. {} when no successor is
## named, because an address with no destination is not an address.
##
## The successor id leads and may be written `Core::GoToState` or `id: Core::GoToState` - the second
## spelling reads better in a long line and means exactly the same thing. Values are taken verbatim
## apart from surrounding quotes, so a default that is a string literal keeps its quotes in the
## emitted code and one that is a number stays a number.
func _parse_successor_spec(spec: String) -> Dictionary:
	var segments: Array[String] = _split_outside_quotes(spec, ",")
	if segments.is_empty():
		return {}
	var successor_id: String = segments[0].strip_edges()
	if successor_id.begins_with("id:") or successor_id.begins_with("id="):
		successor_id = successor_id.substr(3).strip_edges()
	elif successor_id.begins_with("renames:") or successor_id.begins_with("defaults:"):
		# An annotation that opens with one of the lists names no successor at all, and a rename with
		# nowhere to send it is not a forwarding address.
		return {}
	successor_id = _unquoted(successor_id)
	if successor_id.is_empty():
		return {}
	var renames: Dictionary = {}
	var defaults: Dictionary = {}
	for segment_index in range(1, segments.size()):
		var segment: String = segments[segment_index]
		var colon_index: int = segment.find(":")
		if colon_index == -1:
			continue
		var key: String = segment.substr(0, colon_index).strip_edges()
		var pairs: Dictionary = _parse_successor_pairs(segment.substr(colon_index + 1))
		match key:
			"renames":
				renames.merge(pairs, true)
			"defaults":
				defaults.merge(pairs, true)
	return {"id": successor_id, "renames": renames, "defaults": defaults}


## The `a=b|c=d` half of a successor spec as a dictionary. A pair with no `=`, or with an empty left
## side, is skipped rather than guessed at.
func _parse_successor_pairs(text: String) -> Dictionary:
	var pairs: Dictionary = {}
	for raw_pair: String in _split_outside_quotes(text, "|"):
		var equals_index: int = raw_pair.find("=")
		if equals_index <= 0:
			continue
		var left: String = raw_pair.substr(0, equals_index).strip_edges()
		var right: String = raw_pair.substr(equals_index + 1).strip_edges()
		if left.is_empty():
			continue
		pairs[left] = right
	return pairs


## Fills the param_hints/param_options/param_autocomplete/param_descriptions channels
## from one `@ace_param(name, key: value, ...)` spec. Keys: hint, options (|-separated),
## autocomplete (|-separated, values verbatim so quoted strings survive), desc.
func _parse_param_spec(spec: String, overrides: Dictionary) -> void:
	var segments: Array[String] = _split_outside_quotes(spec, ",")
	if segments.is_empty():
		return
	var param_name: String = segments[0].strip_edges()
	if param_name.is_empty():
		return
	for segment_index in range(1, segments.size()):
		var segment: String = segments[segment_index]
		var colon_index: int = segment.find(":")
		if colon_index == -1:
			continue
		var key: String = segment.substr(0, colon_index).strip_edges()
		var value: String = segment.substr(colon_index + 1).strip_edges()
		match key:
			"hint":
				var param_hints: Dictionary = overrides.get("param_hints", {})
				param_hints[param_name] = value
				overrides["param_hints"] = param_hints
				# `hint: comparison` is the whole operator dropdown in one word (the event-sheet `cmp` type).
				# It only SEEDS the options, so an explicit `options:` on the same param still wins.
				if value.strip_edges().to_lower() == "comparison":
					var comparison_options: Dictionary = overrides.get("param_options", {})
					if not comparison_options.has(param_name):
						comparison_options[param_name] = COMPARISON_OPTIONS.duplicate(true)
						overrides["param_options"] = comparison_options
					# Seed `==` as the starting operator, so the row reads as a complete sentence on
					# drop rather than showing an empty cell the author must fill before it compiles.
					var comparison_defaults: Dictionary = overrides.get("param_defaults", {})
					if not comparison_defaults.has(param_name):
						comparison_defaults[param_name] = str(COMPARISON_OPTIONS[0]["key"])
						overrides["param_defaults"] = comparison_defaults
			"options":
				var param_options: Dictionary = overrides.get("param_options", {})
				param_options[param_name] = _split_option_values(value)
				overrides["param_options"] = param_options
			"default":
				# What the row shows the MOMENT it is dropped. Without this the picker fell back to
				# type-zero, so a param whose sensible value was 1.0 read as 0.0 and quietly did
				# nothing until the author noticed.
				#
				# The shorthand, and what every shipped line says: read as a WORD, one surrounding
				# quote pair off. It cannot say which kind of value it is, which is what the two
				# keys below are for - and it is left exactly as it always was, so every line
				# already in a project keeps meaning what it meant.
				var param_defaults: Dictionary = overrides.get("param_defaults", {})
				param_defaults[param_name] = value.trim_prefix("\"").trim_suffix("\"")
				overrides["param_defaults"] = param_defaults
			"default_word":
				# A WORD, for a slot the template quotes itself - `add_post_effect("{called}", ...)`.
				# One surrounding pair comes off, exactly as `default:` reads, so the word may be
				# written bare, or quoted to hold a comma, its own quotes, or NOTHING at all. The
				# empty word is the whole point: a row that opens on a cleared box is what a verb
				# whose description says "empty names it after its effect" is offering.
				#
				# BARE IS THE CANONICAL SPELLING, and the quotes are an escape, not decoration. Both
				# readings are the same value, but the emitter writes a simple word back bare - so a
				# hand-written `default_word: "x"` reads correctly here and then re-emits as
				# `default_word: x`, which is a different line, which fails the importer's byte gate,
				# which opens the whole verb as a block of raw code. Quote a word only when it is
				# empty, holds a comma, or wears quotes of its own; the importer names the line when
				# it costs somebody a verb.
				var word_defaults: Dictionary = overrides.get("param_defaults", {})
				word_defaults[param_name] = _unquoted_once(value)
				overrides["param_defaults"] = word_defaults
				_record_default_spelling(overrides, param_name, "word")
			"default_code":
				# GDScript, for a slot the template does NOT quote - `moment({moment_name})`. Nothing
				# is trimmed, so `"impact"` keeps the quotes the call needs and a row dropped at its
				# defaults writes a string rather than an undefined identifier.
				var code_defaults: Dictionary = overrides.get("param_defaults", {})
				code_defaults[param_name] = value
				overrides["param_defaults"] = code_defaults
				_record_default_spelling(overrides, param_name, "code")
			"autocomplete":
				var param_autocomplete: Dictionary = overrides.get("param_autocomplete", {})
				param_autocomplete[param_name] = _split_pipe_values(value)
				overrides["param_autocomplete"] = param_autocomplete
			"desc":
				var param_descriptions: Dictionary = overrides.get("param_descriptions", {})
				param_descriptions[param_name] = value.trim_prefix("\"").trim_suffix("\"")
				overrides["param_descriptions"] = param_descriptions


## Which key a parameter's starting value was WRITTEN with, kept beside the value itself.
##
## It is not decoration. A value read from `default_word:` or `default_code:` was said out loud by
## the author, so an EMPTY one is a starting value like any other - a row that opens on a cleared
## box. A value that arrived any other way is either a plain `default:` (which cannot be empty, since
## an empty one is written as nothing at all) or a fallback nobody wrote. Without this, "the author
## named the empty word" and "nobody named anything" are the same empty string, and the pack gate
## that compiles every row at its own starting values could not tell them apart - so the three rows
## fixed by naming the empty word were never actually compiled with it.
func _record_default_spelling(overrides: Dictionary, param_name: String, spelling: String) -> void:
	var spellings: Dictionary = overrides.get("param_default_spellings", {})
	spellings[param_name] = spelling
	overrides["param_default_spellings"] = spellings


## One surrounding pair of quotes off a value, and no more - the rule the importer's lifter reads
## the same keys by, so the vocabulary a pack PUBLISHES and the sheet an author OPENS can never
## disagree about a starting value. Shared with it rather than written out again here.
func _unquoted_once(value: String) -> String:
	return SpecText.unquoted_once(value)


func _split_pipe_values(value: String) -> Array:
	var output: Array = []
	for raw_entry in value.split("|"):
		if not raw_entry.strip_edges().is_empty():
			output.append(raw_entry.strip_edges())
	return output


## The canonical comparison operators, as {key, label} pairs. `hint: comparison` on a param resolves
## to this list, so a provider condition never hand-types the six operators - which also sidesteps the
## enum-option parser's dislike of a bare `=` and the word-token workarounds that produced. Points at
## the factory's list rather than restating it, so the builtin conditions and the provider shorthand
## can never offer different operators or different wording.
const COMPARISON_OPTIONS: Array = EventForgeACEFactory.COMPARISON_OPTIONS


## The one reading of an annotation spec line, shared with the importer's lifter and the compiler that
## writes those lines back. Named by path rather than by class: this file is reached on paths a boot
## takes, and naming the importer from the provider scanner would tie the two together for a helper
## that belongs to neither.
const SpecText := preload("res://addons/eventforge/registration/annotation_spec_text.gd")
const ShippedScripts := preload("res://addons/eventsheet/ace/shipped_scripts.gd")


## Splits an `options:` value into {key, label} pairs, so a dropdown can READ as English while
## INSERTING the real token. `a|b` stays plain (key == label); `set=Set it|inc=Increase it` labels
## each. Splits outside quotes only, so a quoted key may contain the `|` separator.
func _split_option_values(value: String) -> Array:
	var output: Array = []
	for raw_entry: String in _split_outside_quotes(value, "|"):
		var pair: Dictionary = _option_pair(raw_entry)
		if not pair.is_empty():
			output.append(pair)
	return output


## One dropdown entry -> {key, label}. `value=Label` labels it; a bare entry is its own label.
##
## A key that itself contains the `=` separator ships QUOTED - `"<="=<= (at most)` - because the
## split is on the first `=` and every comparison operator would otherwise cut itself in half
## (`>==>= (at least)` split to key `>`). That single limitation is what pushed data-driven packs
## into smuggling operators as word tokens plus a symbol-mapper on the other side.
func _option_pair(raw_entry: String) -> Dictionary:
	var entry: String = raw_entry.strip_edges()
	if entry.is_empty():
		return {}
	if entry.begins_with("\""):
		var close_at: int = entry.find("\"", 1)
		if close_at > 0:
			var quoted_key: String = entry.substr(1, close_at - 1)
			var remainder: String = entry.substr(close_at + 1).strip_edges()
			var quoted_label: String = ""
			if remainder.begins_with("="):
				quoted_label = remainder.substr(1).strip_edges()
			return {"key": quoted_key, "label": quoted_key if quoted_label.is_empty() else quoted_label}
	var split_at: int = entry.find("=")
	if split_at <= 0:
		return {"key": entry, "label": entry}
	var key: String = entry.substr(0, split_at).strip_edges()
	var label: String = entry.substr(split_at + 1).strip_edges()
	if key.is_empty() or label.is_empty():
		return {"key": entry, "label": entry}
	return {"key": key, "label": label}


## True when every bracket outside a quoted string in `text` is closed by its own kind, in order.
## Asked BEFORE the split so a malformed line - prose with a stray `(`, a truncated annotation -
## reads exactly the way it read before groups were understood at all.
##
## The scan itself is the shared one, because the importer's lifter asks the same question of the
## same line and an answer only one of them gives is a vocabulary published from a reading the sheet
## never opens on.
func _brackets_balance(text: String) -> bool:
	return SpecText.brackets_balance(text)


## Splits on a separator only outside a quoted string AND outside a bracketed value, so
## `desc: "Slow, steady"` keeps its comma and `default: {"verb": "shake", "amount": 0.4}` stays ONE
## segment rather than being cut at the comma inside the literal.
##
## THE SPLIT IS THE LIFTER'S OWN, not a second reading of the same grammar. A pack's annotations are
## parsed by both, and a line the two disagreed about publishes one vocabulary and opens as another -
## with every gate green, because the byte gate asks whether the COMPILER reproduces the file and the
## compiler writes back what the LIFTER read. That is not a hypothetical: this file once toggled on
## `"` alone, so `default_code: 'a, b'` published as `'a` while the sheet opened on `'a, b'`, and
## a `default_code: "\""` holding an escaped quote swallowed the help text beside it.
func _split_outside_quotes(text: String, separator: String) -> Array[String]:
	var segments: Array[String] = []
	for part: String in SpecText.split_outside_quotes(text, separator):
		segments.append(part)
	return segments


## Strips one surrounding quote pair, for a value that arrived through the raw-parens extractor.
## The same trim as `_unquoted_once`, with the edges taken off first: a raw payload arrives with
## whatever spacing the annotation was written with, and a value read through a split has already
## been stripped by the caller. Two names for one rule, never two copies of it.
func _unquoted(text: String) -> String:
	return _unquoted_once(text.strip_edges())


## The raw parenthesized payload of an annotation, quotes preserved (unlike
## _extract_annotation_value, which trims a surrounding quote pair).
func _extract_annotation_parens_raw(text: String) -> String:
	var open_index: int = text.find("(")
	var close_index: int = text.rfind(")")
	if open_index != -1 and close_index > open_index:
		return text.substr(open_index + 1, close_index - open_index - 1).strip_edges()
	return ""


func _extract_annotation_value(text: String) -> String:
	var open_index: int = text.find("(")
	var close_index: int = text.rfind(")")
	if open_index != -1 and close_index > open_index:
		return text.substr(open_index + 1, close_index - open_index - 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
	var parts: PackedStringArray = text.split(" ", false, 1)
	if parts.size() > 1:
		return parts[1].strip_edges().trim_prefix("\"").trim_suffix("\"")
	return ""


func _parse_signal_name(line: String) -> String:
	var rest: String = line.trim_prefix("signal ").strip_edges()
	var delimiter_index: int = rest.find("(")
	if delimiter_index == -1:
		delimiter_index = rest.length()
	return rest.substr(0, delimiter_index).strip_edges()


func _parse_func_name(line: String) -> String:
	var rest: String = line.trim_prefix("func ").strip_edges()
	var delimiter_index: int = rest.find("(")
	if delimiter_index == -1:
		delimiter_index = rest.length()
	return rest.substr(0, delimiter_index).strip_edges()


func _parse_var_name(line: String) -> String:
	var var_index: int = line.find("var ")
	if var_index == -1:
		return ""
	var rest: String = line.substr(var_index + 4).strip_edges()
	for separator in [":", "=", " "]:
		var separator_index: int = rest.find(separator)
		if separator_index != -1:
			rest = rest.substr(0, separator_index)
			break
	return rest.strip_edges()


func _humanize_identifier(text: String) -> String:
	if text.is_empty():
		return ""
	var builder: String = ""
	for index in range(text.length()):
		var current: String = text.substr(index, 1)
		var previous: String = text.substr(index - 1, 1) if index > 0 else ""
		if current == "_":
			builder += " "
			continue
		if index > 0 and current == current.to_upper() and previous != previous.to_upper() and previous != "_":
			builder += " "
		builder += current
	var words: PackedStringArray = builder.split(" ", false)
	for word_index in range(words.size()):
		var word: String = words[word_index].strip_edges()
		if word.is_empty():
			continue
		words[word_index] = word.substr(0, 1).to_upper() + word.substr(1).to_lower()
	return " ".join(words)
