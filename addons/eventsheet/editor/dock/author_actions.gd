@tool
class_name EventSheetAuthorActions
extends RefCounted
# Surface-level authoring shortcuts driven from the toolbar / menu / context-menu - the quick-add
# bar's fuzzy match+apply, Run Scene, and Save/Insert row Snippets. This helper owns:
#   • the quick-add bar's brain: _quick_match (best-ACE fuzzy match of a "type to insert" query,
#     honoring the picker's synonym phrasing, filling parameters positionally) and _quick_add (apply
#     the match - triggers/conditions become a new event, actions append via the standard flow),
#   • Run Scene: save-then-play the scene(s) attaching this sheet's script (the doctor's reverse
#     lookup; single scene plays, multiple offer a pick menu),
#   • row Snippets: Save Selection as Snippet… (serialize the top-level selection into the project
#     library) and Insert Snippet… (paste a library snippet back - fresh uids, missing variables
#     created), each with its own small dialog Window.
#
# Extracted from event_sheet_dock.gd to keep that file maintainable.
#
# WHAT STAYS ON THE DOCK (reached here through `_dock`):
#   • the quick-add WIDGET `_quick_add_edit` - it stays declared on the dock and is built + assigned
#     by menu_bar.gd; its text_submitted closure calls `_dock._quick_add(text)` (the dock delegate),
#   • `_paste_snippet_text` - it lives in the dock's copy/paste cluster (paste flow + snippet_share_test
#     call it); `_insert_snippet_path` reaches it via `_dock._paste_snippet_text`,
#   • the seam the moved bodies lean on: `_ensure_sheet_for_editing`, `_apply_ace_definition`,
#     `_ace_registry`, `_active_view`, `_top_level_selected_resources`, `_on_save_requested`,
#     `_current_sheet` / `_current_sheet_path`, `_set_status`, `_perform_undoable_sheet_edit`,
#     `add_child`, `is_inside_tree`, `get_global_mouse_position`.
# Globals (EventSheetProjectDoctor, EventSheetSnippetLibrary, EventSheetSnippet, ACEPickerDialog,
# ACEDefinition, EditorInterface, Engine) are unchanged.
#
# The dock keeps thin one-line delegates (original names + signatures + returns) for every method
# reached from outside this helper - the tests (intellisense_test, tedium_test, godot_workflow_test),
# the sibling dock/ helpers (menu_bar → `_quick_add` / `_run_from_sheet`; command_palette →
# `_run_from_sheet`), and the in-file context-menu dispatchers (`_open_insert_snippet` /
# `_open_save_snippet_dialog`) - so those callers resolve unchanged.
#
# CLOSURE NOTES (all self-contained - every lambda captures helper-local state and calls sibling
# helper methods that ALSO moved here):
#   • `_run_from_sheet`'s `_run_scene_menu.index_pressed` lambda captures the moved `_run_scene_menu`
#     and calls the moved `_play_scene_path`,
#   • `_open_save_snippet_dialog`'s three lambdas capture the moved `_snippet_name_window` and call
#     the moved `_confirm_save_snippet`,
#   • `_open_insert_snippet`'s two lambdas capture the moved `_snippet_list_window` / `_snippet_list`
#     and call the moved `_insert_snippet_path`.
#   Inside them only dock STATE / STAY-methods (`_current_sheet`, `add_child`, …) reach through `_dock.`.

const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")

var _dock: Control = null
## Every row the quick add box offers as [row, name, id], lowered, and the search cache it was made beside.
var _names: Array = []
var _names_of: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock

# ── Quick-add bar ("type to insert") ──────────────────────────────────────


## Forgets what the last search read (the ghost row calls it as it opens).
func _quick_reset() -> void:
	if _dock._ace_picker != null:
		_dock._ace_picker.quick_reset()


## Best ACE for a quick-add query. Leading words match a definition (display name / id,
## with the picker's synonym phrasing honored); trailing words fill its parameters
## positionally as raw values. Returns {definition, params} or {}.
func _quick_match(query: String) -> Dictionary:
	_quick_reset()
	var ranked: Array = _quick_match_ranked(query, 1)
	if ranked.is_empty():
		return {}
	return {"definition": (ranked[0] as Dictionary).get("definition"), "params": (ranked[0] as Dictionary).get("params")}


## The ranked quick-add candidates for a query - the same scoring _quick_match uses, kept as a LIST so
## the Ghost Row can offer the top matches while the quick-add bar takes the best. The rows are the add
## window's own search, so both boxes answer alike. Each entry is {definition, params, score}: a row named
## in full = 100 (101 for the add window's own choice when the words are no part of its name), its name and
## then values = 90, a row the search says is meant = 70, a name starting with
## the words = 60, a name holding them = 40; a candidate whose kind matches `prefer_type` (the add key that
## summoned the ghost row: A prefers actions, C conditions, E triggers) earns +5 - a nudge WITHIN a quality
## band, never across one. Higher scores first; at equal score the verb the user has applied more often
## wins (learn-as-you-type), then, between rows named in full, the one with the shorter name or id, then
## fewer parameters and then the provider and id, and otherwise the search's own order. Trailing words fill each candidate's own
## parameters positionally (quote-aware). Empty when nothing matches.
func _quick_match_ranked(query: String, limit: int = 5, prefer_type: int = -1) -> Array:
	var text: String = query.strip_edges().to_lower()
	if text.is_empty() or _dock._ace_registry == null:
		return []
	return _ranked(query, text, limit, prefer_type)["rows"]


## {rows, library}: the ranked candidates, and the behaviour library's row when it answers better.
func _ranked(query: String, text: String, limit: int, prefer_type: int) -> Dictionary:
	# Only what was typed names a row; other words for it are the search's business.
	var queries: Array[String] = [text]
	# The importer's names answer here too, by verb id - the quick-add bar compares ids as well as
	# names, so "go to layout" lands on ChangeScene exactly as it does in the picker. The phrase is
	# REPLACED by the id inside what was typed rather than added bare: "set value greeting 5" must
	# still carry "greeting 5" into the parameters, and a bare id would win as an exact match with
	# nothing to fill them.
	# "destroy 2 coins" is not that verb's row: the number is how many are taken away.
	var foreign: Dictionary = ACEPickerDialog.foreign_query_matches(text) \
		if RowSearch.counted_verb(text, "delete").is_empty() else {}
	for ace_id: String in foreign:
		var phrase: String = str(foreign[ace_id]).to_lower()
		if text.contains(phrase):
			var swapped: String = text.replace(phrase, ace_id.to_lower())
			if not queries.has(swapped):
				queries.append(swapped)
	var named: Dictionary = {}
	var by_name: Array[ACEDefinition] = []
	if _names.is_empty() or not is_same(_names_of, _dock._ace_picker._quick_cache):
		_names = []
		for definition: ACEDefinition in _dock._ace_registry.get_all_definitions():
			if _offered(definition):
				_names.append([definition, definition.display_name.to_lower(), definition.id.to_lower()])
		_names_of = _dock._ace_picker._quick_cache
	for entry: Array in _names:
		var form: Dictionary = _name_form(entry[1], entry[2], queries)
		if not form.is_empty():
			named[RowSearch.row_key(entry[0])] = form
			by_name.append(entry[0])
	# One or two letters say nothing the add window could be asked: they are matched against names alone.
	var found: Dictionary = _asked_of_the_window(query, prefer_type) if text.length() > 2 else {}
	var lead: ACEDefinition = found.get("lead")
	var reading: Dictionary = found.get("reading", {})
	var has_values: bool = not (reading.get("values", PackedStringArray()) as PackedStringArray).is_empty()
	# With no row highlighted in the window, only a row typed by its own name is added from here.
	var said: Dictionary = found.get("said", {}) if lead != null else {}
	var candidates: Array[ACEDefinition] = []
	var listed: Dictionary = {}
	for definition: ACEDefinition in found.get("rows", [] as Array[ACEDefinition]):
		candidates.append(definition)
		listed[RowSearch.row_key(definition)] = true
	for definition: ACEDefinition in by_name:
		if not listed.has(RowSearch.row_key(definition)):
			candidates.append(definition)
	var rows: Array = []
	var order: int = 0
	var lead_at: int = -1
	var variables: PackedStringArray = _variable_names()
	for definition: ACEDefinition in candidates:
		# Most of thousands of rows are neither said nor named: they are passed over before anything is asked.
		if definition != lead and not said.has(definition.get_instance_id()) and not named.has(RowSearch.row_key(definition)):
			continue
		if not _offered(definition):
			continue
		# A row found by its name alone would leave out the "not", or remove this node for a thing it is not.
		if definition != lead and not said.has(definition.get_instance_id()) and (bool(reading.get("negated", false)) \
				or (has_values or reading.has("asks_which")) and RowSearch.only_deletes(definition) \
				or RowSearch.frees_another(definition, reading)):
			continue
		var form: Dictionary = named.get(RowSearch.row_key(definition), {})
		var score: int = int(form.get("score", 0))
		var followed_by_values: bool = score == 90 and _are_values(str(form.get("rest", "")), definition, variables) \
			and (lead == null or definition == lead or not _needs_its_node(definition, str(form.get("rest", ""))))
		# A row's name followed by more words is a command only when those words are values, or when the
		# search has no better idea of what the sentence means.
		if score == 90 and lead != null and definition != lead and not followed_by_values:
			score = 70
		if said.has(definition.get_instance_id()) or definition == lead:
			score = maxi(score, 70)
		if score == 0:
			continue
		# A row that asks for nothing has no place for what follows its name: "close door" does not quit the game.
		if lead == null and score == 90 and definition.parameters.is_empty() \
				and not RowSearch.says_words(definition, str(form.get("rest", ""))):
			continue
		if definition == lead:
			lead_at = rows.size()
		var params: Dictionary = {}
		var values: PackedStringArray = tokenize_quick_params(str(form.get("rest", "")))
		# Plain words are a sentence, not values: written into a field they would not parse. With no other
		# reading of them they are still the row's values, as typed.
		if not values.is_empty() and lead != null and not _any_value(values, variables):
			values = PackedStringArray()
		var fields: Array = _fields_for(definition, values, variables)
		for index in range(mini(values.size(), fields.size())):
			params[str((fields[index] as Dictionary).get("id", ""))] = values[index]
		var answered: Dictionary = ACEPickerDialog.answered_by_row(definition)
		params.merge(answered, true)
		if values.is_empty():
			var comparing: Dictionary = reading.get("comparison", {})
			params.merge(RowSearch.values_for(query,
				definition.parameters if comparing.is_empty() else _number_fields(definition), params), true)
		order += 1
		rows.append({"definition": definition, "params": params, "score": score, "order": order,
			"usage": EventSheetAceUsageStats.count_for(definition.provider_id, definition.id),
			"lead": definition == lead, "followed": followed_by_values, "form": int(form.get("score", 0))})
	# The row the add window highlights comes first, unless a row's name is followed by values, or what was
	# typed matches another row's name as closely and the reader has been choosing that one more often.
	if lead_at >= 0:
		var top: Dictionary = rows[lead_at]
		var beaten: bool = rows.any(func(row: Dictionary) -> bool:
			return bool(row["followed"]) \
				or int(top["form"]) > 0 and int(row["form"]) == int(top["form"]) and int(row["usage"]) > int(top["usage"]))
		if not beaten:
			top["score"] = maxi(int(top["score"]), 101)
	# The add key's nudge, inside a band and on top of whatever the row's place is.
	if prefer_type >= 0:
		for row: Dictionary in rows:
			if (row["definition"] as ACEDefinition).ace_type == prefer_type:
				row["score"] = int(row["score"]) + 5
	# sort_custom is not stable, so the search's own order is the last word and no two rows are level.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		if int(a["usage"]) != int(b["usage"]):
			return int(a["usage"]) > int(b["usage"])
		# Rows named in full and followed by values keep their own order, by name and fields.
		if bool(a["lead"]) != bool(b["lead"]) and not bool(a["followed"]) and not bool(b["followed"]):
			return bool(a["lead"])
		# A row named in full: of several of one name (several packs publish a `Heal`), the one the sentence
		# can fill on its own, so the one with fewest parameters.
		var first: ACEDefinition = a["definition"]
		var second: ACEDefinition = b["definition"]
		if int(a["score"]) >= 90:
			var shorter_a: int = mini(first.display_name.length(), first.id.length())
			var shorter_b: int = mini(second.display_name.length(), second.id.length())
			if shorter_a != shorter_b:
				return shorter_a < shorter_b
			if first.parameters.size() != second.parameters.size():
				return first.parameters.size() < second.parameters.size()
			return RowSearch.row_key(first) < RowSearch.row_key(second)
		return int(a["order"]) < int(b["order"]))
	return {"rows": rows.slice(0, limit), "library": found.get("library", {})}


## What the add window would be asked for this sentence. The add key that opened the box says which
## window; without one, a selected event takes an action first, as Add action would, and anything else is
## asked of Add event. With nothing highlighted there, Add event is asked.
func _asked_of_the_window(query: String, prefer_type: int) -> Dictionary:
	var selected: Resource = null
	var view: EventSheetViewport = _dock._active_view()
	if view != null:
		selected = view.get_selected_context().get("source_resource", null)
	var modes: PackedStringArray = ["new_event"]
	var tests: bool = prefer_type < 0 and _reads_as_a_test(query)
	if prefer_type == ACEDefinition.ACEType.ACTION or prefer_type < 0 and selected is EventRow and not tests:
		modes = ["append_action", "new_event"]
	elif prefer_type == ACEDefinition.ACEType.CONDITION and selected is EventRow:
		modes = ["append_condition", "new_event"]
	return _dock._ace_picker.quick_find(query, modes, selected)


static func _reads_as_a_test(query: String) -> bool:
	var words: PackedStringArray = query.to_lower().split(" ", false)
	if words.is_empty():
		return false
	if (RowSearch.Words.TEST_FIRST_WORDS["en"] as Array).has(words[0]):
		return true
	for word: String in words:
		if (RowSearch.Words.TEST_WORDS["en"] as Array).has(word) or word == "is":
			return true
	return RowSearch.says_it_happened(query)


func _variable_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: Dictionary in EventSheetVariableOwners.catalog(_dock._current_sheet):
		out.append(str(entry.get("name", "")).to_lower())
	return out


## True when the words after a row's name read as what its fields take: numbers, quoted text, variables
## and expressions, no more of them than it has fields, and none of them a small word of a sentence.
static func _are_values(rest: String, definition: ACEDefinition, variables: PackedStringArray) -> bool:
	var tokens: PackedStringArray = tokenize_quick_params(rest)
	if tokens.is_empty() or tokens.size() > _fields_for(definition, tokens, variables).size():
		return false
	for token: String in tokens:
		if (RowSearch.Words.SMALL_WORDS["en"] as Array).has(token):
			return false
	return _any_value(tokens, variables)


## True when one of the words is plainly a value: a number, quoted text, a variable or an expression.
static func _any_value(tokens: PackedStringArray, variables: PackedStringArray) -> bool:
	for token: String in tokens:
		if EventSheetQuickAdd.is_value(token) or variables.has(token) or token in ["true", "false", "null"]:
			return true
		for mark: String in ["\"", ".", "(", "$", "_", "[", "+", "*", "/", "-"]:
			if token.contains(mark):
				return true
	return false


## The fields words after a row's name fill in turn. A number or a variable is never the node a row acts on.
static func _fields_for(definition: ACEDefinition, tokens: PackedStringArray, variables: PackedStringArray) -> Array:
	var plain: bool = not tokens.is_empty() and (tokens[0].is_valid_float() or variables.has(tokens[0]))
	return definition.parameters.filter(func(parameter: Variant) -> bool:
		return parameter is Dictionary and not (plain and str((parameter as Dictionary).get("id", "")) == "target"))


## True when a row is for a node of another class than this sheet's and the values do not start with a node:
## "spawn 10" is not the spawner node's Spawn on a sheet that is no spawner.
func _needs_its_node(definition: ACEDefinition, rest: String) -> bool:
	var first: PackedStringArray = tokenize_quick_params(rest).slice(0, 1)
	var node_type: String = str(definition.metadata.get("node_type", ""))
	var host: String = str(_dock._current_sheet.host_class) if _dock._current_sheet != null else ""
	return ClassDB.class_exists(node_type) and ClassDB.class_exists(host) and not ClassDB.is_parent_class(host, node_type) \
		and (first.is_empty() or first[0].is_valid_float() or not _any_value(first, PackedStringArray()))


## For a sentence that compares, the number goes to a field that holds one, not to the thing compared.
static func _number_fields(definition: ACEDefinition) -> Array:
	return definition.parameters.filter(func(parameter: Variant) -> bool:
		return parameter is Dictionary and str((parameter as Dictionary).get("default_value", "")).is_valid_float())


## The row's variable field that nothing answers: applied like that it would be written with a name the
## sheet does not have, and the script would not parse.
static func lacks_its_variable(definition: ACEDefinition, params: Dictionary) -> bool:
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == "var_name":
			return str(params.get("var_name", "")).is_empty()
	return false


## Why this row is not added as it stands, "" when it can be: a variable the sheet does not have, or a
## signal nothing here sends.
func why_not_added(definition: ACEDefinition, params: Dictionary, query: String) -> String:
	if lacks_its_variable(definition, params):
		return EventSheetL10n.translate("Nothing added: \"%s\" names no variable of this sheet. Add the variable first, then type it by its name.") % query.strip_edges()
	if definition != null and definition.metadata.has(RowSearch.NO_NODE_META):
		return EventSheetL10n.translate("Nothing added: the scene has no node called %s. Use Add action to pick one.") % definition.metadata[RowSearch.NO_NODE_META]
	var sheet: EventSheetResource = _dock._current_sheet
	if definition != null and sheet != null and RowSearch.never_heard(definition, str(sheet.host_class)):
		return EventSheetL10n.translate("Nothing added: nothing here would ever run %s. Add a node that sends it to the scene, or use Add event to pick one.") % definition.display_name
	# "disable" would parse on a node with nothing to disable, and do nothing.
	if definition != null and sheet != null and RowSearch.is_for_another_class(definition, str(sheet.host_class)):
		return load("res://addons/eventsheet/editor/dock/parse_guard.gd").for_another_node(definition, params, str(sheet.host_class))
	return ""


static func _offered(definition: ACEDefinition) -> bool:
	return definition.ace_type != ACEDefinition.ACEType.EXPRESSION and not bool(definition.metadata.get("hidden", false)) \
		and EventSheetPickerGates.hidden_reason(definition, {}).is_empty()


## {score, rest} when what was typed is (part of) the row's name or id, {} otherwise.
static func _name_form(display_name: String, id: String, queries: Array[String]) -> Dictionary:
	var best: Dictionary = {}
	for candidate_name: String in [display_name, id]:
		if candidate_name.is_empty():
			continue
		for candidate_query: String in queries:
			var score: int = 0
			var rest: String = ""
			if candidate_query == candidate_name:
				score = 100
			elif candidate_query.begins_with(candidate_name + " "):
				score = 90
				rest = candidate_query.substr(candidate_name.length() + 1)
			elif candidate_name.begins_with(candidate_query):
				score = 60
			elif candidate_name.contains(candidate_query):
				score = 40
			if score > int(best.get("score", 0)):
				best = {"score": score, "rest": rest}
	return best


## Splits a quick-add query's trailing parameter text into positional values, QUOTE-AWARE: a
## `"`-opened run stays ONE token with its quotes kept (param values are raw GDScript expressions, so
## a string param needs them), while unquoted runs split on spaces. The naive split(" ") mis-filled
## `play "jump land"` as two params ("jump / land"). Kept as the name the bar, the Ghost Row and the
## gate already call it by; the splitting itself lives with the rest of the quick-add reading, so
## the bar and the picker's own sentence filter cannot come to disagree about what one token is.
static func tokenize_quick_params(rest: String) -> PackedStringArray:
	return EventSheetQuickAdd.tokenize(rest)


## The ghost row's before-you-type suggestions: the most-used verbs of the kind the add key
## asked for ("event" = triggers, "condition" = conditions, anything else = actions), most
## used first. With no usage history yet the picker's featured verbs of that kind stand in,
## so the chips teach the everyday vocabulary from the first session. Deterministic: usage
## desc, then featured first, then provider|id. Returns ACEDefinitions.
func suggested_definitions(origin: String, limit: int = 4) -> Array:
	if _dock._ace_registry == null:
		return []
	var wanted: int = ACEDefinition.ACEType.ACTION
	if origin == "event":
		wanted = ACEDefinition.ACEType.TRIGGER
	elif origin == "condition":
		wanted = ACEDefinition.ACEType.CONDITION
	var scored: Array = []
	for definition: ACEDefinition in _dock._ace_registry.get_all_definitions():
		if definition.ace_type != wanted or bool(definition.metadata.get("hidden", false)):
			continue
		var usage: int = EventSheetAceUsageStats.count_for(definition.provider_id, definition.id)
		var featured: bool = bool(definition.metadata.get("featured", false)) \
			or ACEPickerDialog.FEATURED.has("%s/%s" % [definition.provider_id, definition.id])
		if usage == 0 and not featured:
			continue
		scored.append({"definition": definition, "usage": usage, "featured": featured})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["usage"]) != int(b["usage"]):
			return int(a["usage"]) > int(b["usage"])
		if bool(a["featured"]) != bool(b["featured"]):
			return bool(a["featured"])
		var a_definition: ACEDefinition = a["definition"]
		var b_definition: ACEDefinition = b["definition"]
		return "%s|%s" % [a_definition.provider_id, a_definition.id] < "%s|%s" % [b_definition.provider_id, b_definition.id])
	var out: Array = []
	# The open script's OWN functions lead the chips when the add key means an action: a file's own
	# verbs are the vocabulary its author reaches for first, and they exist in no usage table and no
	# featured list. Capped at half the row so the everyday verbs below are never pushed off entirely.
	if wanted == ACEDefinition.ACEType.ACTION:
		var own_functions: Array = ACEPickerDialog.function_call_definitions(_dock._current_sheet, _dock._ace_registry)
		for definition: ACEDefinition in own_functions.slice(0, maxi(1, limit / 2)):
			out.append(definition)
	for entry: Dictionary in scored.slice(0, maxi(0, limit - out.size())):
		out.append(entry["definition"])
	return out


const SAID_HERE_PATH := "res://addons/eventsheet/editor/said_here.gd"


## Applies the best match: triggers/conditions become a new event; actions append via the
## standard apply flow (below the current selection). Returns true when something landed.
func _quick_add(query: String) -> bool:
	if not _dock._ensure_sheet_for_editing():
		return false
	var _here: RefCounted = load(SAID_HERE_PATH).here(_dock, "quick_add")
	# A line of GDScript typed instead of words lands as the row it reads as (and says so on the strip);
	# one no row writes stays a line of code in the selected event.
	if EventSheetCodeLine.looks_like_code(query):
		var read: Dictionary = EventSheetCodeLine.read(query, _dock._ace_registry, false)
		var target: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
		if str(read.get("kind", "")) == EventSheetCodeLine.KIND_ROW:
			var from_line: ACEDefinition = read["definition"] as ACEDefinition
			_dock._ace_apply._apply_ace_definition(from_line, read["params"] as Dictionary, {
				"mode": "append_action" if target is EventRow else "", "selected_resource": target,
				"from_code": str(read["line"]), "must_parse": true})
			return not _dock._last_edit_refused
		if str(read.get("kind", "")) == EventSheetCodeLine.KIND_NONE and target is EventRow:
			_dock._ace_apply._on_gdscript_line_kept(str(read["line"]),
				{"mode": "append_action", "selected_resource": target, "must_parse": true})
			return not _dock._last_edit_refused
	_quick_reset()
	var answer: Dictionary = _ranked(query, query.strip_edges().to_lower(), 1, -1) \
		if _dock._ace_registry != null and not query.strip_edges().is_empty() else {}
	var pack: Dictionary = answer.get("library", {})
	var rows: Array = answer.get("rows", [])
	# A row of the project named in full, or followed by its values, is never refused for the library's.
	if not pack.is_empty() and (rows.is_empty() or int((rows[0] as Dictionary)["score"]) < 90 \
			or bool((rows[0] as Dictionary)["lead"])):
		var missing: String = EventSheetL10n.translate("Quick add: %s is in the behaviour library, not in this project yet. Add behaviour… adds it.") % ("%s · %s" % [pack["name"], pack["said"]])
		if not load(SAID_HERE_PATH).library_missed(_dock, pack, missing):
			_dock._set_status(missing, true)
		return false
	var matched: Dictionary = rows[0] if not rows.is_empty() else {}
	if matched.is_empty():
		if not load(SAID_HERE_PATH).quick_add_missed(_dock, query.strip_edges()):
			_dock._set_status("Quick add: nothing matches \"%s\"." % query.strip_edges(), true)
		return false
	var definition: ACEDefinition = matched.get("definition")
	var refused: String = why_not_added(definition, matched.get("params", {}), query)
	if not refused.is_empty():
		_dock._set_status(refused, true)
		return false
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	# An action lands ON the selected event (append_action - same as the toolbar's Add Action);
	# "" was falling into the apply's default branch, which wraps the action in a NEW event -
	# the fallback that's only right when nothing is selected.
	var mode: String = "new_condition_event"
	if definition.ace_type == ACEDefinition.ACEType.ACTION:
		mode = "append_action" if selected_resource is EventRow else ""
	var context: Dictionary = {
		"mode": mode,
		"selected_resource": selected_resource,
		"must_parse": true
	}
	_dock._ace_apply._apply_ace_definition(definition, matched.get("params", {}), context)
	return not _dock._last_edit_refused

# ── Run Scene - sheet → playing game in one click ──────────────────────────
var _run_scene_menu: PopupMenu = null


## Sheet → playing game in one click: save (compile-on-save keeps the script fresh),
## find the scene(s) attaching this sheet's script (the doctor's reverse lookup),
## play the only one - or offer the pick menu.
func _run_from_sheet() -> void:
	if _dock._current_sheet == null:
		return
	var _here: RefCounted = load(SAID_HERE_PATH).here(_dock, "run")
	if _dock._current_sheet.behavior_mode:
		var needs_a_node: String = EventSheetL10n.translate("A behaviour runs on another node. The Test Bench makes a scene with one and plays it.")
		if load(SAID_HERE_PATH).say(_dock, "run", needs_a_node, [[EventSheetL10n.translate("Test Bench"), func() -> void:
				var _bench_here: RefCounted = load(SAID_HERE_PATH).here(_dock, "run")
				_dock._open_test_bench()]]) == null:
			_dock._set_status(needs_a_node, true)
		return
	if not _dock._current_sheet.read_only:  # A file only being viewed has nothing to save.
		_dock._sheet_io._on_save_requested()
	if _dock._current_sheet_path.is_empty():
		return  # Unsaved sheet: the Save As flow took over.
	var script_path: String = _run_target_script_path()
	var scenes: PackedStringArray = EventSheetProjectDoctor.scenes_attaching(script_path)
	if scenes.is_empty():
		load("res://addons/eventsheet/editor/attach_and_run.gd").offer_run(_dock, script_path)
		return
	if scenes.size() == 1:
		_play_scene_path(scenes[0])
		return
	if _run_scene_menu == null:
		_run_scene_menu = PopupMenu.new()
		_run_scene_menu.index_pressed.connect(func(index: int) -> void:
			_play_scene_path(str(_run_scene_menu.get_item_metadata(index))))
		_dock.add_child(_run_scene_menu)
	_run_scene_menu.clear()
	for scene_path: String in scenes:
		_run_scene_menu.add_item(scene_path.get_file())
		_run_scene_menu.set_item_metadata(_run_scene_menu.item_count - 1, scene_path)
	EventSheetWindowPlacement.popup_at(_run_scene_menu, Vector2i(_dock.get_screen_transform() * _dock.get_local_mouse_position()))


## The script scenes actually attach for this sheet: GDScript-backed sheets ARE their
## .gd (review catch: pairing-rule resolution would invent <name>_generated.gd for
## them); .tres sheets resolve through the pairing rule.
func _run_target_script_path() -> String:
	if _dock._current_sheet != null and not _dock._current_sheet.external_source_path.is_empty():
		return _dock._current_sheet.external_source_path
	return EventSheetProjectDoctor.output_path_for(_dock._current_sheet_path)


func _play_scene_path(scene_path: String) -> void:
	if Engine.is_editor_hint() and _dock.is_inside_tree():
		EditorInterface.play_custom_scene(scene_path)
	_dock._set_status("Running %s." % scene_path.get_file())

# ── Row snippets - save the selection, insert from the project library
# (EventSheetSnippetLibrary; the clipboard text format is the file format) ────────────
const INSERT_SNIPPET_DIALOG_PATH := "res://addons/eventsheet/editor/dock/insert_snippet_dialog.gd"
var _snippet_name_dialog: ConfirmationDialog = null
var _snippet_name_edit: LineEdit = null
var _snippet_name_note: EventSheetPopupUI.StateNote = null
var _snippet_name_strip: EventSheetPopupUI.HelpStrip = null


func _open_save_snippet_dialog() -> void:
	var count: int = _dock._top_level_selected_resources().size()
	if count == 0:
		_dock._set_status("Select rows to save as a snippet.", true)
		return
	if _snippet_name_dialog == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i.ZERO, _dock,
			EventSheetL10n.translate("Save to the project snippet library"), _confirm_save_snippet)
		_snippet_name_dialog = parts["window"]
		var form: VBoxContainer = parts["box"]
		_snippet_name_edit = LineEdit.new()
		_snippet_name_edit.placeholder_text = "fade_and_free"
		_snippet_name_edit.text_changed.connect(func(_typed: String) -> void: _refresh_snippet_name())
		_snippet_name_dialog.register_text_enter(_snippet_name_edit)
		var card: VBoxContainer = EventSheetPopupUI.form_box()
		card.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Name"), _snippet_name_edit))
		form.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Snippet"), card))
		_snippet_name_note = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(360.0))
		form.add_child(_snippet_name_note)
		_snippet_name_strip = EventSheetPopupUI.help_strip(EventSheetL10n.translate("Name"),
			EventSheetL10n.translate("Insert Snippet… lists it by this name."), "", "", EventSheetPalette.scaled_f(360.0))
		var strip: EventSheetPopupUI.HelpStrip = _snippet_name_strip
		strip.follow(_snippet_name_edit, EventSheetL10n.translate("Name"),
			EventSheetL10n.translate("Insert Snippet… lists it by this name."))
		form.add_child(strip)
	_snippet_name_dialog.title = EventSheetL10n.translate("Save {n} row(s) as a snippet").replace("{n}", str(count))
	_refresh_snippet_name()
	if _dock.is_inside_tree():
		EventSheetPopupUI.popup_fitted(_snippet_name_dialog, Vector2i(int(EventSheetPalette.scaled_f(420.0)), 0))
		_snippet_name_edit.grab_focus()


## Says before Save what the name will do: nothing to save under yet, or a name the library already
## has - which is kept, and this one written beside it under the next free file name.
func _refresh_snippet_name() -> void:
	var snippet_name: String = _snippet_name_edit.text.strip_edges()
	_snippet_name_dialog.get_ok_button().disabled = snippet_name.is_empty()
	var taken: String = EventSheetSnippetLibrary.snippet_path_for(snippet_name)
	# The file it will be written to, where the strip shows code everywhere else.
	_snippet_name_strip.set_reading("", "" if snippet_name.is_empty() else EventSheetSnippetLibrary.free_path_for(snippet_name))
	if snippet_name.is_empty() or not FileAccess.file_exists(taken):
		_snippet_name_note.say("")
		return
	_snippet_name_note.say(EventSheetL10n.translate("{name} already exists - this writes {file}.").replace(
		"{name}", taken.get_file().get_basename()).replace(
		"{file}", EventSheetSnippetLibrary.free_path_for(snippet_name).get_file()), EventSheetPopupUI.TONE_WARNING)


func _confirm_save_snippet() -> void:
	var saved: String = _save_selection_snippet_named(_snippet_name_edit.text.strip_edges())
	if not saved.is_empty():
		_snippet_name_dialog.hide()


## The testable save core: serializes the top-level selection with the SAME serializer Copy uses and
## files it in the library - under the next free name when the name is taken, which the window has
## already said. Returns the path, or "" on a problem.
func _save_selection_snippet_named(snippet_name: String) -> String:
	var targets: Array = _dock._top_level_selected_resources()
	if targets.is_empty() or snippet_name.is_empty():
		_dock._set_status("Name the snippet and select at least one row.", true)
		return ""
	var path: String = EventSheetSnippetLibrary.save_snippet(snippet_name, EventSheetSnippet.serialize_rows(targets, _dock._current_sheet))
	if path.is_empty():
		_dock._set_status("Couldn't write the snippet.", true)
		return ""
	if Engine.is_editor_hint() and _dock.is_inside_tree():
		EditorInterface.get_resource_filesystem().scan()
	_dock._set_status("Snippet saved: %s - Insert Snippet… lists it now." % path)
	return path


## The name a snippet is listed and titled by: its file's name exactly as saved, never re-cased.
static func snippet_label(snippet_path: String) -> String:
	return snippet_path.get_file().get_basename()


func _open_insert_snippet() -> ConfirmationDialog:
	var snippets: PackedStringArray = EventSheetSnippetLibrary.list_snippets()
	if snippets.is_empty():
		_dock._set_status("No snippets yet - select rows and Save Selection as Snippet… first.", true)
		return null
	return load(INSERT_SNIPPET_DIALOG_PATH).open_for(_dock, snippets)


## Insert one snippet by path. A snippet with BLANKS ({{blank:Label}}) opens the Insert Snippet window
## on it, so its fields are filled first; any other one lands straight away through the normal paste
## (fresh uids, missing variables created - the whole paste contract for free).
func _insert_snippet_path(snippet_path: String) -> void:
	var snippet_text: String = EventSheetSnippetLibrary.read_snippet(snippet_path)
	if EventSheetSnippet.has_blanks(snippet_text):
		var dialog: ConfirmationDialog = load(INSERT_SNIPPET_DIALOG_PATH).open_for(_dock, EventSheetSnippetLibrary.list_snippets())
		dialog.call("select_snippet", snippet_path)
		return
	if not _dock._paste_snippet_text(snippet_text):
		_dock._set_status("That file isn't a sheet snippet: %s" % snippet_path.get_file(), true)
