# Godot EventSheets - MCP server: what list_aces answers.
#
# The whole vocabulary is millions of characters, more than an assistant can read, so without
# something to look for the answer is the categories and their counts; with it, the best matches
# first, short, and no more than asked for.
@tool
extends RefCounted

const DEFAULT_LIMIT := 25
const TYPE_NAMES: Dictionary = {
	ACEDefinition.ACEType.TRIGGER: "trigger",
	ACEDefinition.ACEType.CONDITION: "condition",
	ACEDefinition.ACEType.ACTION: "action",
	ACEDefinition.ACEType.EXPRESSION: "expression"
}


## `definitions` is what the project allows. `aces` holds `count` entries of the `matched` rows,
## `left_out` the rest.
static func answer(definitions: Array, arguments: Dictionary) -> Dictionary:
	var query: String = str(arguments.get("query", "")).to_lower()
	var category: String = str(arguments.get("category", "")).to_lower()
	var type_name: String = str(arguments.get("type", "")).to_lower()
	if not type_name.is_empty() and not TYPE_NAMES.values().has(type_name):
		return {"error": "type is one of %s." % ", ".join(PackedStringArray(TYPE_NAMES.values()))}
	var matches: Array = []
	var counts: Dictionary = {}
	var category_known: bool = category.is_empty()
	for index: int in range(definitions.size()):
		var definition: ACEDefinition = definitions[index]
		# Adding to a choice is for the sheets that already do it.
		if definition.metadata.has("sum_of_choice"):
			continue
		if definition.category.to_lower() == category:
			category_known = true
		elif not category.is_empty():
			continue
		if not type_name.is_empty() and str(TYPE_NAMES.get(definition.ace_type, "action")) != type_name:
			continue
		if not query.is_empty():
			var haystack: String = definition.get_search_text().to_lower() + " " + ("%s %s" % [definition.id, definition.provider_id]).to_lower()
			if not haystack.contains(query):
				continue
		counts[definition.category] = int(counts.get(definition.category, 0)) + 1
		matches.append([_rank(definition, query), 0 if query.is_empty() else definition.display_name.length(), index])
	if not category_known:
		return {"error": "No category named %s. Call list_aces without arguments for the categories." % str(arguments.get("category", ""))}
	if query.is_empty() and category.is_empty():
		var names: Array = counts.keys()
		names.sort()
		var categories: Array = []
		for name: Variant in names:
			categories.append({"category": name, "count": counts[name]})
		return {"aces": [], "count": 0, "matched": matches.size(), "left_out": matches.size(), "categories": categories,
			"note": "Pass query or category to list rows."}
	matches.sort()
	var given: Variant = arguments.get("limit")
	var limit: int = maxi(int(given), 1) if given is float or given is int else DEFAULT_LIMIT
	var full: bool = bool(arguments.get("full", false))
	var aces: Array = []
	for found: Array in matches.slice(0, limit):
		aces.append(_entry(definitions[found[2]], full))
	return {"aces": aces, "count": aces.size(), "matched": matches.size(), "left_out": matches.size() - aces.size()}


## Lower is better: the name itself, then its start, a word of it, any part of it, the category, and
## last the description.
static func _rank(definition: ACEDefinition, query: String) -> int:
	if query.is_empty():
		return 0
	var shown: String = definition.display_name.to_lower()
	var id: String = definition.id.to_lower()
	if shown == query or id == query:
		return 0
	if shown.begins_with(query) or id.begins_with(query):
		return 1
	if shown.contains(" " + query):
		return 2
	if shown.contains(query) or id.contains(query):
		return 3
	return 4 if definition.category.to_lower().contains(query) else 5


static func _entry(definition: ACEDefinition, full: bool) -> Dictionary:
	var metadata: Dictionary = definition.metadata if definition.metadata is Dictionary else {}
	var params: Array = []
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary:
			var shown: Dictionary = {"id": str((parameter as Dictionary).get("id", ""))}
			if full:
				shown["hint"] = str((parameter as Dictionary).get("hint", ""))
			params.append(shown)
	var entry: Dictionary = {
		"provider": definition.provider_id,
		"id": definition.id,
		"type": str(TYPE_NAMES.get(definition.ace_type, "action")),
		"display_name": definition.display_name,
		"category": definition.category,
		"params": params
	}
	if full:
		entry["codegen_template"] = str(metadata.get("codegen_template", ""))
		entry["tags"] = metadata.get("tags", [])
	return entry
