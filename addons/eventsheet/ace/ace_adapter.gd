@tool
class_name EventSheetACEAdapter
extends RefCounted


static func from_eventforge_descriptor(descriptor: ACEDescriptor) -> ACEDefinition:
	var definition := ACEDefinition.new()
	definition.provider_id = descriptor.provider_id
	definition.id = descriptor.ace_id
	definition.display_name = descriptor.get_list_name()
	definition.category = descriptor.category if not descriptor.category.is_empty() else EventSheetCategoryInference.infer_category(descriptor.get_list_name(), _map_ace_type(descriptor.ace_type), descriptor.return_type)
	definition.ace_type = _map_ace_type(descriptor.ace_type)
	definition.description = descriptor.description
	definition.return_type = descriptor.return_type
	definition.icon = "legacy"
	definition.parameters = _map_params(descriptor.params)
	definition.metadata = {
		"semantic_source": "eventforge",
		"source_kind": "legacy_descriptor",
		"source_name": descriptor.ace_id,
		"display_template": descriptor.get_display_text(),
		"codegen_template": descriptor.codegen_template,
		"member_template": descriptor.member_template,
		"codegen_prelude": descriptor.codegen_prelude,
		"codegen_on_true": descriptor.codegen_on_true,
		"codegen_on_exit": descriptor.codegen_on_exit,
		"evaluate_last": descriptor.evaluate_last,
		"node_type": descriptor.node_type,
		# Deprecation flows through metadata so the picker can hide it + the hover can flag it, without
		# adding typed fields to ACEDefinition. A blank note means "not deprecated".
		"deprecated": descriptor.is_deprecated,
		"deprecation_note": descriptor.deprecation_note(),
		"replacement_ace_id": descriptor.replacement_ace_id,
		# The forwarding address, when this verb has one. Deliberately a separate channel from
		# deprecation: a superseded verb may be perfectly ordinary to have written, and a deprecated
		# one may have nowhere to go. Read back through EventForgeSuccessors, which answers the same
		# question for a pack verb whose map arrived by annotation.
		"successor": descriptor.successor_map(),
		# Featured (the everyday-verb highlight) rides the same metadata channel.
		"featured": descriptor.is_featured,
		# And so does "the project names this row's choices": the picker offers the copies it built
		# from the open scene rather than the bare row, which could only ask for the name back.
		"project_scoped": descriptor.is_project_scoped,
		# Rich-text capability (rich_text_when): the row builder styles BBCode in cells
		# only for ACEs that DECLARE it - never by sniffing param values generically.
		"rich_when_param": descriptor.rich_when_param,
		"rich_when_value": descriptor.rich_when_value,
		# Looping conditions (.looping(iterator)): the condition returns a COLLECTION and applies as a
		# pick filter. These are the two keys ace_apply._is_looping_condition / the pick-filter build
		# already read for annotation-declared pack verbs - a builtin descriptor now reaches the same
		# channel instead of needing its own.
		"looping": descriptor.is_looping,
		"looping_iterator": descriptor.looping_iterator,
		# A drain loop ("front" / "back") takes each item off the list as it uses it.
		"looping_drain": descriptor.looping_drain
	}
	# The search words ride the same `tags` key a pack's provider tags do, set only when there are any
	# so a row with none keeps exactly the metadata it always had.
	if not descriptor.search_tags.is_empty():
		definition.metadata["tags"] = Array(descriptor.search_tags)
	return definition


static func _map_ace_type(ace_type: int) -> int:
	match ace_type:
		ACEDescriptor.ACEType.CONDITION:
			return ACEDefinition.ACEType.CONDITION
		ACEDescriptor.ACEType.EXPRESSION:
			return ACEDefinition.ACEType.EXPRESSION
		ACEDescriptor.ACEType.TRIGGER:
			return ACEDefinition.ACEType.TRIGGER
		_:
			return ACEDefinition.ACEType.ACTION


static func _map_params(params: Array[ACEParam]) -> Array:
	var output: Array = []
	for param in params:
		if param == null:
			continue
		var key: String = param.id if not param.id.is_empty() else param.name
		# Options are normalized to {key, label}: a plain string is key == label; a {"key"/"value", "label"}
		# dict keeps a friendly label distinct from the inserted value (e.g. "Warning" → `push_warning`).
		var normalized_options: Array = []
		for option in param.options:
			if option is Dictionary:
				var option_dict: Dictionary = option as Dictionary
				# PRESENT, not non-empty: an entry that spells `key` owns its key even when the key
				# is "" - a blank IS the answer for a parameter whose empty value means "all of
				# them" or "leave it where it is". Reading past a blank key to the label turned the
				# choice into the WORDS beside it, which then shipped into emitted GDScript as a
				# bare phrase. An entry naming none of the three fields is still nothing at all.
				var option_key: String = ""
				if option_dict.has("key"):
					option_key = str(option_dict["key"])
				elif option_dict.has("value"):
					option_key = str(option_dict["value"])
				elif option_dict.has("label"):
					option_key = str(option_dict["label"])
				else:
					continue
				# An option may declare the line that reads UNDER it in the dialog's list
				# ("double speed, keeps momentum"). Optional, and empty for every option that
				# does not carry one, so a list without notes renders exactly as it always did.
				normalized_options.append({
					"key": option_key,
					"label": str(option_dict.get("label", option_key)),
					"note": str(option_dict.get("note", "")),
				})
			else:
				var option_text: String = str(option)
				if option_text.is_empty():
					continue
				normalized_options.append({"key": option_text, "label": option_text})
		var autocomplete_values: Array = []
		for suggestion in param.autocomplete:
			var suggestion_text: String = str(suggestion)
			if not suggestion_text.is_empty():
				autocomplete_values.append(suggestion_text)
		output.append({
			"id": key,
			"display_name": param.display_name if not param.display_name.is_empty() else key,
			"description": param.get_param_description(),
			"type": param.type,
			"type_name": param.type_name,
			"default_value": param.get_initial_value(),
			"hint": param.hint,
			"options": normalized_options,
			"autocomplete": autocomplete_values,
			# Whether a blank is an answer. The dialog's strip says so at keystroke time
			# rather than the commit failing later with nothing to point at.
			"required": param.required,
			# Display-only: the row sentence shows this param's option LABEL rather than the raw key
			# it emits. Set only where the emitted value is always one of the options, so the label
			# is a faithful reading (Part Of's named parts, never a comparison operator).
			"display_option_labels": param.display_option_labels,
			# The reading lens the CANVAS puts this value through (a darkness colour reads as a
			# percentage). Display-only: the value the row stores and emits is untouched.
			"display_lens": param.display_lens,
			# The names of a list this value is, shown as chips in the dialog (display-only).
			"list_of": param.list_of
		})
	return output
