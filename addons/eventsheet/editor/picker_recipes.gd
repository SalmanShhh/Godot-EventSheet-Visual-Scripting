# EventSheet - EventSheetPickerRecipes: the picker never renders an EMPTY list.
#
# A search that finds nothing used to end in one grey line of advice. Now it ends in two shelves
# that are still worth clicking:
#
#   Nearest matches   the vocabulary ranked by the quick-add ranker's RELAXED reading (see
#                     EventSheetQuickAdd.loose_score) - the entries the query almost said.
#   Recipes           whole worked examples, as real insertable rows. These are the guides' own
#                     self-drawing figures (the fenced examples the Manual already draws as rows,
#                     gated on byte-exact round-trip - see EventSheetDocFigures), so the picker and
#                     the docs share ONE source and can never drift apart.
#
# A recipe inserts through the same public, guarded, one-undo-step snippet path the Manual's
# figures use, so there is one way rows reach a sheet rather than two.
#
# The corpus walk happens ONCE per session (every guide page parsed, every fence gated off the
# baked verdicts) and is cached; searching afterwards is a ranked walk of a small in-memory list.
# Static and pure over the shipped bundle, so the whole surface is pinned headlessly.
@tool
class_name EventSheetPickerRecipes
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

## How many nearest entries and recipes the empty-result shelves offer at most. Small on purpose:
## the shelf is a door, not a second catalog.
const NEAREST_LIMIT := 8
const RECIPES_LIMIT := 6

## The session cache: [{title, page_id, page_title, body}]. Built on first ask, dropped by
## clear_cache() (tests that touch the bundle or the vocabulary must drop it on the way out).
static var _recipes: Array[Dictionary] = []
static var _loaded: bool = false
## The worker parsing the guides and what it found. -1 when none is out.
static var _task: int = -1
static var _task_made: Array[Dictionary] = []
## The parser the worker calls. Held here, not bound to the task (see _read_on_worker).
static var _task_markdown: Script = null
## Set while stop_warm waits, so the worker gives up at its next page.
static var _stop: bool = false


## Every recipe the shipped guides carry: one per self-drawing figure, titled by its caption when
## the author wrote one and by the nearest heading above it otherwise.
static func all_recipes() -> Array[Dictionary]:
	finish_warm()
	if not _loaded:
		_recipes = _figures_of(_code_blocks_of(_pages(), ReadingDoors.doc_markdown()))
		_loaded = true
	return _recipes


## Parsing every guide takes seconds, so the parse is done on a worker thread. This starts it once;
## `ready` says when a search will no longer stop for it.
static func warm() -> void:
	if _loaded or _task >= 0:
		return
	var pages: Array[Dictionary] = _pages()
	# Loaded here, on the main thread: the worker only calls it.
	_task_markdown = ReadingDoors.doc_markdown()
	# A static method with plain data bound, never a lambda: see _read_on_worker.
	_task = WorkerThreadPool.add_task(_read_on_worker.bind(pages), false, "event sheet picker recipes")


## The worker's side of `warm`. A lambda, or a bound script or object, is kept by a task nobody takes back
## until after the script language has shut down, and releasing it there takes the closing editor down.
static func _read_on_worker(pages: Array[Dictionary]) -> void:
	_task_made = _code_blocks_of(pages, _task_markdown)


## True when `search` answers at once.
static func ready() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish_warm()
	return _loaded


## Waits for the worker and draws its blocks. Nothing to do when none is out.
static func finish_warm() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_recipes = _figures_of(_task_made)
	_task_made = []
	_loaded = true


## For a teardown: asks the worker to stop between two pages, waits for it and draws nothing. A task still
## running when the editor closes takes the process down, and nobody is left to search what it read.
static func stop_warm() -> void:
	if _task < 0:
		return
	_stop = true
	WorkerThreadPool.wait_for_task_completion(_task)
	_stop = false
	_task = -1
	_task_made = []


## Every page's id, title and file, asked on the main thread because the doc library caches what it reads.
static func _pages() -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	for page_id: String in ReadingDoors.doc_library().page_ids():
		pages.append({"id": page_id, "title": ReadingDoors.doc_library().page_title(page_id),
			"path": ReadingDoors.doc_library().page_path(page_id)})
	return pages


## The fenced blocks of those pages, each with the heading above it. Plain file reads and the parser,
## which keeps nothing, so a worker thread may run it.
static func _code_blocks_of(pages: Array[Dictionary], markdown: Script) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for page: Dictionary in pages:
		if _stop:
			break
		var heading: String = str(page["title"])
		var source: String = FileAccess.get_file_as_string(str(page["path"]))
		for block: Dictionary in markdown.parse(source, str(page["id"])):
			if str(block.get("kind", "")) == "heading":
				heading = str(block.get("text", heading))
			elif str(block.get("kind", "")) == "code":
				found.append({"page": page, "heading": heading, "block": block})
	return found


static func _figures_of(blocks: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for found: Dictionary in blocks:
		var verdict: Dictionary = ReadingDoors.doc_figures().recognize(found["block"] as Dictionary)
		if str(verdict.get("mode", "")) != ReadingDoors.doc_figures().MODE_FIGURE:
			continue
		var caption: String = str(verdict.get("caption", "")).strip_edges()
		out.append({
			"title": caption if not caption.is_empty() else str(found["heading"]),
			"page_id": str((found["page"] as Dictionary)["id"]),
			"page_title": str((found["page"] as Dictionary)["title"]),
			"body": str(verdict.get("body", "")),
		})
	return out


## The recipes nearest one query, best first - ranked by the same relaxed ranker the nearest
## entries use, over the recipe's title and its page's. With nothing typed, the first few recipes
## stand in, so the shelf exists even for an empty query in an empty section.
static func search(query: String, limit: int = RECIPES_LIMIT) -> Array[Dictionary]:
	var trimmed: String = query.strip_edges()
	var scored: Array[Dictionary] = []
	for recipe: Dictionary in all_recipes():
		var score: int = 1
		if not trimmed.is_empty():
			score = EventSheetQuickAdd.loose_score(trimmed, str(recipe.get("title", "")), "",
				str(recipe.get("page_title", "")))
			if score <= 0:
				continue
		var entry: Dictionary = recipe.duplicate()
		entry["score"] = score
		scored.append(entry)
	scored.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return int(left["score"]) > int(right["score"]))
	if scored.size() > limit:
		scored.resize(limit)
	return scored


## The vocabulary nearest one query, best first, for the "nothing matched" shelf: the relaxed
## ranker over every definition, so an entry the strict filter dropped for one bad word still
## stands where the reader can see it.
static func nearest_definitions(query: String, definitions: Array[ACEDefinition],
		limit: int = NEAREST_LIMIT) -> Array[ACEDefinition]:
	var trimmed: String = query.strip_edges()
	if trimmed.is_empty():
		return [] as Array[ACEDefinition]
	var scored: Array[Dictionary] = []
	for definition: ACEDefinition in definitions:
		if definition == null:
			continue
		var score: int = EventSheetQuickAdd.loose_score(trimmed, str(definition.display_name), "",
			str(definition.category))
		if score > 0:
			scored.append({"score": score, "definition": definition})
	scored.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return int(left["score"]) > int(right["score"]))
	var out: Array[ACEDefinition] = []
	for entry: Dictionary in scored:
		out.append(entry["definition"] as ACEDefinition)
		if out.size() >= limit:
			break
	return out


## Inserts one recipe into the open sheet as real rows, through the same one-undo-step snippet
## path the Manual's figures use. False when there is no sheet open or the body no longer lifts
## (a caller says so rather than reporting silent success).
static func insert(recipe: Dictionary, label: String = "Insert recipe") -> bool:
	var sheet: EventSheetResource = ReadingDoors.doc_figures().sheet_for_body(str(recipe.get("body", "")))
	if sheet == null:
		return false
	var text: String = EventSheetSnippet.serialize_rows(sheet.events, sheet)
	if text.is_empty():
		return false
	# as_example: a recipe is a guide's worked example, marked exactly as the figure it came from.
	return ReadingDoors.api().insert_snippet(text, label, true)


## Drops the session cache - for tests, and for a bundle rebuilt underneath a running editor.
static func clear_cache() -> void:
	finish_warm()
	_recipes = []
	_loaded = false
