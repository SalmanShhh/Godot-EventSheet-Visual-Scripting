@tool
class_name EventSheetACERegistry
extends RefCounted

## Where the API keeps the session's simple verbs. Read here rather than through `EventSheets`, which
## names most of the plugin: this registry is refreshed while the workspace is being built.
const DOCK_REGISTRY := preload("res://addons/eventsheet/api/dock_registry.gd")

var _generator: EventSheetACEGenerator = EventSheetACEGenerator.new()
var _definitions: Array[ACEDefinition] = []
var _definitions_by_key: Dictionary = {}

# ── The startup/tab-switch cache ──────────────────────────────────────────────────────────────
# Reflecting 30+ provider scripts into ~1,400 definitions costs ~200 ms, and refresh runs on
# every tab activation. Definitions are IMMUTABLE after generation (the apply path bakes
# templates into ACEAction/ACECondition COPIES, never back into a definition), so they are safe
# to share across refreshes and registry instances. Builtins never change within a session;
# script-backed sources key on path + file mtime, so SAVING a provider script self-invalidates
# its entry (no explicit invalidation calls to forget).
static var _builtin_definition_cache: Array[ACEDefinition] = []
## Whether the builtin half above has been built, kept APART from its own emptiness: a build that
## answers nothing would otherwise be read as "not built yet" and re-pay the whole descriptor walk
## and the adapter allocations on every tab activation.
static var _builtin_definitions_derived: bool = false
static var _source_definition_cache: Dictionary = {}
## The lower-cased text each row is searched by, {definition instance id: text}, until the next refresh.
var _search_texts: Dictionary = {}


## Rebuilds the vocabulary: the session's simple verbs, the builtins, then each source in order,
## then `trailing_definitions` - definitions a caller already holds (the pack fleet, remembered or
## reflected by EventSheetPackVocabularyCache), stored last exactly as sources listed last would be.
func refresh_from_sources(sources: Array[Object], include_builtin: bool = true,
		trailing_definitions: Array[ACEDefinition] = []) -> void:
	_definitions.clear()
	_definitions_by_key.clear()
	_search_texts.clear()
	# Extension seam: dictionary-defined ACEs (EventSheets.register_simple_ace) join every
	# refresh - session-scoped verbs with no provider script file.
	for simple_definition: ACEDefinition in DOCK_REGISTRY.simple_aces():
		_store_definition(simple_definition)
	if include_builtin:
		if not _builtin_definitions_derived:
			_builtin_definitions_derived = true
			for descriptor in ACERegistry.get_all_descriptors():
				_builtin_definition_cache.append(EventSheetACEAdapter.from_eventforge_descriptor(descriptor))
		for builtin_definition in _builtin_definition_cache:
			_store_definition(builtin_definition)
	for source_object in sources:
		if source_object == null:
			continue
		var cache_key: String = _source_cache_key(source_object)
		if not cache_key.is_empty() and _source_definition_cache.has(cache_key):
			for cached_definition: ACEDefinition in _source_definition_cache[cache_key]:
				_store_definition(cached_definition)
			continue
		var generated: Array[ACEDefinition] = _generator.generate_from_object(source_object)
		if not cache_key.is_empty():
			# One live entry per script: drop this path's older keys (stale mtimes) so a long
			# editing session never accumulates dead reflections.
			var path_prefix: String = cache_key.substr(0, cache_key.find("|") + 1)
			for existing_key: Variant in _source_definition_cache.keys():
				if str(existing_key).begins_with(path_prefix):
					_source_definition_cache.erase(existing_key)
			_source_definition_cache[cache_key] = generated
		for definition in generated:
			_store_definition(definition)
	for trailing_definition: ACEDefinition in trailing_definitions:
		_store_definition(trailing_definition)


## Cache identity for a reflectable source: its script's path + saved mtime + byte length.
## mtime alone has SECONDS resolution, so two saves inside one second would silently serve
## stale definitions - the length catches those (a same-second save that also keeps the exact
## byte count is the accepted residual edge). "" (uncacheable) for sources without a saved
## script - those reflect fresh every time, as before.
static func _source_cache_key(source_object: Object) -> String:
	var script: Script = source_object as Script if source_object is Script else source_object.get_script() as Script
	if script == null or script.resource_path.is_empty():
		return ""
	var script_path: String = script.resource_path
	var file: FileAccess = FileAccess.open(script_path, FileAccess.READ)
	var byte_length: int = file.get_length() if file != null else -1
	return "%s|%d|%d" % [script_path, FileAccess.get_modified_time(script_path), byte_length]


func get_all_definitions() -> Array[ACEDefinition]:
	return _definitions.duplicate()


func get_provider_definitions(provider_id: String) -> Array[ACEDefinition]:
	var output: Array[ACEDefinition] = []
	for definition in _definitions:
		if definition.provider_id == provider_id:
			output.append(definition)
	return output


func search(query: String, category: String = "", ace_type: int = -1) -> Array[ACEDefinition]:
	var output: Array[ACEDefinition] = []
	var normalized_query: String = query.to_lower().strip_edges()
	for definition in _definitions:
		if not category.is_empty() and definition.category != category:
			continue
		if ace_type >= 0 and definition.ace_type != ace_type:
			continue
		if normalized_query.is_empty():
			output.append(definition)
			continue
		# A row's text is put together once: every key pressed asks every row, more than once.
		var key: int = definition.get_instance_id()
		var haystack: String = _search_texts.get(key, "")
		if haystack.is_empty():
			haystack = definition.get_search_text().to_lower()
			_search_texts[key] = haystack
		var matches: bool = true
		for token in normalized_query.split(" ", false):
			if haystack.find(token) == -1:
				matches = false
				break
		if matches:
			output.append(definition)
	return output


## `definitions` ordered by how squarely each answers a typed query, as a STABLE sort: within a rank the
## order is exactly what it was. The ranks, best first: the row whose own name IS what was typed; a row
## whose name starts a word with every typed word; a row whose name, search words (`tags`) or category
## start a word with every typed word; and everything else (a word buried inside another, or one that
## only the help text holds). That last rule is what keeps "lag" from putting every "flag" row ahead of
## the rows a reader with a laggy game wants, and what keeps a search-word hit from standing above a
## row that carries the typed word in its name.
static func rank_for_query(definitions: Array[ACEDefinition], query: String) -> Array[ACEDefinition]:
	var typed: String = query.to_lower().strip_edges()
	var tokens: PackedStringArray = typed.split(" ", false)
	if tokens.is_empty():
		return definitions
	var buckets: Array = [[], [], [], []]
	for definition: ACEDefinition in definitions:
		(buckets[_rank_of(definition, typed, tokens)] as Array).append(definition)
	var ranked: Array[ACEDefinition] = []
	for bucket: Array in buckets:
		for definition: ACEDefinition in bucket:
			ranked.append(definition)
	return ranked


static func _rank_of(definition: ACEDefinition, typed: String, tokens: PackedStringArray) -> int:
	var named: String = definition.display_name.to_lower()
	if named == typed:
		return 0
	if _starts_words(named, tokens):
		return 1
	var tag_text: String = ""
	var tags: Variant = definition.metadata.get("tags", [])
	if tags is Array:
		tag_text = " ".join(PackedStringArray(tags as Array)).to_lower()
	if _starts_words(named + " " + tag_text + " " + definition.category.to_lower(), tokens):
		return 2
	return 3


## Whether every token begins a word somewhere in `text` (a word starts at the front or after anything
## that is not a letter or a digit).
static func _starts_words(text: String, tokens: PackedStringArray) -> bool:
	for token: String in tokens:
		var found: bool = false
		var at: int = text.find(token)
		while at >= 0:
			if at == 0 or not _is_word_character(text.unicode_at(at - 1)):
				found = true
				break
			at = text.find(token, at + 1)
		if not found:
			return false
	return true


static func _is_word_character(code: int) -> bool:
	return (code >= 48 and code <= 57) or (code >= 97 and code <= 122) or code > 127


func find_definition(provider_id: String, definition_id: String) -> ACEDefinition:
	return _definitions_by_key.get(_make_key(provider_id, definition_id), null)


func get_reflected_provider_ids() -> PackedStringArray:
	var providers: PackedStringArray = PackedStringArray()
	for definition in _definitions:
		if str(definition.metadata.get("semantic_source", "")) != "reflection":
			continue
		if providers.has(definition.provider_id):
			continue
		providers.append(definition.provider_id)
	providers.sort()
	return providers


func _store_definition(definition: ACEDefinition) -> void:
	if definition == null:
		return
	var key: String = _make_key(definition.provider_id, definition.id)
	# The same provider+id can arrive through two registration channels in one build
	# (a scanned addon that is ALSO a registered autoload, or a sheet re-registering a
	# scanned script). Replace in BOTH structures: the keyed lookup already took the
	# newest, but a flat append double-listed the ACE in the picker and search.
	if _definitions_by_key.has(key):
		var existing_index: int = _definitions.find(_definitions_by_key[key])
		if existing_index >= 0:
			_definitions[existing_index] = definition
		else:
			_definitions.append(definition)
		_definitions_by_key[key] = definition
		return
	_definitions_by_key[key] = definition
	_definitions.append(definition)


func _make_key(provider_id: String, definition_id: String) -> String:
	return "%s::%s" % [provider_id, definition_id]
