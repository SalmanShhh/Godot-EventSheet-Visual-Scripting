# EventSheet - which guide section teaches a verb, answered from a small table.
#
# The Manual's search ranks a query over every page: its title, its headings and its words. The
# question "which section TEACHES this verb" only ever accepts a title or a heading, so the words never
# decide it, and it does not need the Manual at all: the titles and headings of the shipped pages are
# baked into one small file beside the Manual's own index. The first sheet of a session (a suggestion of
# what to read) and the Parameters dialog (its "Learn more" line) ask here, and neither of them reads
# the Manual's scripts or its two megabytes of search index to be answered.
#
# ONE OPINION: the ranking itself lives here and the Manual's search calls it, so the search box, the
# "Learn more" line and the suggestion cannot disagree about which page teaches what.
#
# THE FILE, one line per page after the header, fields split by tabs:
#   page id, title, then a heading and its anchor, repeated in the order the page has them
# and one line per learning path, in the order the documentation index declares them:
#   "@track", the path's title, then its page ids
#
# Pages that did not ship (a pack's own guide, the project's own notes) are read on request only,
# through the Manual's page library, because they cannot be baked.
#
# DELIBERATELY NO `class_name`, and it names no plugin class: reach it with a const preload.
@tool
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

const TABLE_PATH := "res://addons/eventsheet/help/headings.esdoc"
const TABLE_HEADER := "[eventsheet-headings v1]"
const TRACK_MARK := "@track"

## The strengths of a match, best first: ordinals the Manual's search sorts by, never weights.
const SCORE_TITLE_PREFIX := 0
const SCORE_TITLE_SUBSTRING := 1
const SCORE_HEADING_PREFIX := 2
const SCORE_HEADING_SUBSTRING := 3
const SCORE_BODY := 4
const SCORE_TITLE_SUBSEQUENCE := 5
const SCORE_HEADING_SUBSEQUENCE := 6

## The weakest match a section may be chosen on: the verb's name inside a title or a heading.
const WEAKEST_ACCEPTED_SCORE := SCORE_HEADING_SUBSTRING

## How many headings of one page a search may offer before the page crowds out the rest.
const MAX_HEADINGS_PER_PAGE := 3

## The table's page lines as written and in lowercase, and its learning paths. Read once per session.
static var _lines: PackedStringArray = PackedStringArray()
static var _lowered: PackedStringArray = PackedStringArray()
static var _lowered_titles: PackedStringArray = PackedStringArray()
static var _tracks: Array[Dictionary] = []
static var _loaded: bool = false
## Page id -> title, for the pages the table carries.
static var _titles: Dictionary = {}
## The pages that did not ship, as search entries, and how many the library offered when they were read.
static var _external: Array[Dictionary] = []
static var _external_count: int = -1


## The section that teaches `verb_name`, as {doc_id, page_id, title, heading, anchor}, or {} when no
## title and no heading names it. `with_own_pages` also asks the guides that did not ship with the plugin.
static func section_for(verb_name: String, with_own_pages: bool = true) -> Dictionary:
	var wanted: String = verb_name.strip_edges().to_lower()
	if wanted.is_empty():
		return {}
	_load_table()
	var results: Array[Dictionary] = _best_shipped(wanted)
	if with_own_pages:
		for index: int in range(_own_pages().size()):
			results.append_array(results_for_page(_external[index], wanted, _lines.size() + index))
	sort_results(results)
	return best_section(results)


## The one result the ranking below would put first among the shipped pages, or none when no title and no
## heading of theirs holds the name. The same rules as `results_for_page` and `sort_results`, written for
## a question asked forty times while a sheet opens: a title beats every heading, so titles are asked
## first, and a page whose line does not hold the name is never taken apart.
static func _best_shipped(wanted: String) -> Array[Dictionary]:
	var inside: int = -1
	for order: int in range(_lowered_titles.size()):
		if _lowered_titles[order].begins_with(wanted):
			return [result_of(entry_of_line(_lines[order]), {}, SCORE_TITLE_PREFIX, order)]
		if inside < 0 and _lowered_titles[order].contains(wanted):
			inside = order
	if inside >= 0:
		return [result_of(entry_of_line(_lines[inside]), {}, SCORE_TITLE_SUBSTRING, inside)]
	var best: Array[Dictionary] = []
	for order: int in range(_lowered.size()):
		if not _lowered[order].contains(wanted):
			continue
		var fields: PackedStringArray = _lowered[order].split("\t")
		var offered: int = 0
		var page: Dictionary = {}
		for index: int in range(2, fields.size() - 1, 2):
			var kind: int = match_score(fields[index], wanted)
			if kind < 0:
				continue
			offered += 1
			if kind < 2 and (best.is_empty() or _heading_score(kind) < int(best[0]["score"]) or int(best[0]["order"]) == order):
				if page.is_empty():
					page = entry_of_line(_lines[order])
				best.append(result_of(page, (page["headings"] as Array)[(index - 2) / 2], _heading_score(kind), order))
				sort_results(best)
				best.resize(1)
			if offered >= MAX_HEADINGS_PER_PAGE:
				break
		if not best.is_empty() and int(best[0]["score"]) == SCORE_HEADING_PREFIX:
			break
	return best


## The learning paths the table carries, as [{title, ids}].
static func tracks() -> Array[Dictionary]:
	_load_table()
	return _tracks


## A page's title, "" for one that does not exist. `with_own_pages` also asks the guides that did not ship.
static func title_of(page_id: String, with_own_pages: bool = false) -> String:
	_load_table()
	if _titles.has(page_id) or not with_own_pages:
		return str(_titles.get(page_id, ""))
	return str((ReadingDoors.doc_library().external_pages().get(page_id, {}) as Dictionary).get("title", ""))


## Drops what was read, so a rebuilt table (or a guide dropped into the project) is read again.
static func reload() -> void:
	_loaded = false
	_lines = PackedStringArray()
	_lowered = PackedStringArray()
	_lowered_titles = PackedStringArray()
	_tracks = []
	_titles = {}
	_external = []
	_external_count = -1


static func _load_table() -> void:
	if _loaded:
		return
	_loaded = true
	var text: String = FileAccess.get_file_as_string(TABLE_PATH) if FileAccess.file_exists(TABLE_PATH) else ""
	var lines: PackedStringArray = text.split("\n", false)
	# No table (a checkout that never built the bundle) or one from another version: nothing is taught.
	if lines.is_empty() or lines[0].strip_edges() != TABLE_HEADER:
		return
	for index: int in range(1, lines.size()):
		if lines[index].begins_with(TRACK_MARK + "\t"):
			var fields: PackedStringArray = lines[index].split("\t")
			_tracks.append({"title": fields[1], "ids": fields.slice(2)})
			continue
		_lines.append(lines[index])
		_titles[lines[index].get_slice("\t", 0)] = lines[index].get_slice("\t", 1)
	for line: String in _lines:
		_lowered.append(line.to_lower())
		_lowered_titles.append(_lowered[-1].get_slice("\t", 1))


## The guides that did not ship, as search entries. Asked of the Manual's page library.
static func _own_pages() -> Array[Dictionary]:
	var library: Script = ReadingDoors.doc_library()
	var pages: Dictionary = library.external_pages()
	if _external_count == pages.size():
		return _external
	_external_count = pages.size()
	_external = []
	for id: Variant in pages:
		_external.append({"id": str(id), "title": str((pages[id] as Dictionary).get("title", "")),
			"title_lower": str((pages[id] as Dictionary).get("title", "")).to_lower(),
			"headings": headings_in(library.page_source(str(id)), ReadingDoors.doc_markdown()), "words": ""})
	return _external


# ── The table's own bytes ─────────────────────────────────────────────────────────────────────


## The file's exact bytes for these search entries and learning paths, in the order they are given.
static func table_text(entries: Array, paths: Array) -> String:
	var lines: PackedStringArray = PackedStringArray([TABLE_HEADER])
	for path: Variant in paths:
		var track: PackedStringArray = PackedStringArray([TRACK_MARK, _field(str((path as Dictionary).get("title", "")))])
		for id: Variant in ((path as Dictionary).get("ids", []) as Array):
			track.append(_field(str(id)))
		lines.append("\t".join(track))
	for found: Variant in entries:
		var entry: Dictionary = found as Dictionary
		var fields: PackedStringArray = PackedStringArray([_field(str(entry.get("id", ""))), _field(str(entry.get("title", "")))])
		for heading: Variant in (entry.get("headings", []) as Array):
			fields.append(_field(str((heading as Dictionary).get("text", ""))))
			fields.append(_field(str((heading as Dictionary).get("slug", ""))))
		lines.append("\t".join(fields))
	return "\n".join(lines) + "\n"


static func _field(text: String) -> String:
	return text.replace("\t", " ").replace("\n", " ")


## One page line of the table as a search entry.
static func entry_of_line(line: String) -> Dictionary:
	var fields: PackedStringArray = line.split("\t")
	var headings: Array[Dictionary] = []
	for index: int in range(2, fields.size() - 1, 2):
		headings.append({"text": fields[index], "slug": fields[index + 1], "lower": fields[index].to_lower()})
	var title: String = fields[1] if fields.size() > 1 else ""
	return {"id": fields[0], "title": title, "title_lower": title.to_lower(), "headings": headings, "words": ""}


## The headings of a page's Markdown, in order: [{text, slug, lower}]. `markdown` is the Manual's parser
## script, handed in so that this file does not name it.
static func headings_in(source: String, markdown: Script) -> Array[Dictionary]:
	var headings: Array[Dictionary] = []
	var used: Dictionary = {}
	for line: String in source.replace("\r\n", "\n").split("\n"):
		var stripped: String = line.strip_edges()
		if not stripped.begins_with("##"):
			continue
		var level: int = 0
		while level < stripped.length() and stripped[level] == "#":
			level += 1
		if level >= stripped.length() or stripped[level] != " ":
			continue
		var text: String = markdown.plain_text(stripped.substr(level + 1).strip_edges())
		var slug: String = markdown.slug_in_page(stripped.substr(level + 1).strip_edges(), used)
		if text.is_empty():
			continue
		headings.append({"text": text, "slug": slug, "lower": text.to_lower()})
	return headings


# ── The ranking ───────────────────────────────────────────────────────────────────────────────


## Best strength first, then the order the pages came in, then the heading's own words.
static func sort_results(results: Array[Dictionary]) -> void:
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) < int(b["score"])
		if int(a["order"]) != int(b["order"]):
			return int(a["order"]) < int(b["order"])
		return str(a["heading"]) < str(b["heading"]))


## Every way one page answers a query, best first: its title, then up to MAX_HEADINGS_PER_PAGE of
## its headings, then its body words.
##
## The body hit is not simply "the fallback when nothing else matched", and getting that wrong is
## subtle: a SUBSEQUENCE match on a title or a heading scores WORSE than a body hit (scattered
## letters are the weakest evidence there is), and almost any short query subsequence-matches
## almost any title. So a page that is genuinely about the word - it says it, spelled out, in its
## prose - would be demoted below pages that merely contain its letters in order. When the only
## thing a page offered was that scattered-letter match, the body hit REPLACES it.
static func results_for_page(page: Dictionary, wanted: String, order: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var title_score: int = match_score(str(page.get("title_lower", "")), wanted)
	if title_score >= 0:
		found.append(result_of(page, {}, _title_score(title_score), order))
	var headings: Array = page.get("headings", []) as Array
	var heading_hits: int = 0
	for entry: Variant in headings:
		if heading_hits >= MAX_HEADINGS_PER_PAGE:
			break
		var heading: Dictionary = entry as Dictionary
		var score: int = match_score(str(heading.get("lower", "")), wanted)
		if score < 0:
			continue
		heading_hits += 1
		found.append(result_of(page, heading, _heading_score(score), order))
	if not matches_body(str(page.get("words", "")), wanted):
		return found
	if found.is_empty():
		found.append(result_of(page, {}, SCORE_BODY, order))
		return found
	if _best_score(found) > SCORE_BODY:
		return [result_of(page, {}, SCORE_BODY, order)] as Array[Dictionary]
	return found


## The best (numerically lowest) score among a page's results.
static func _best_score(found: Array[Dictionary]) -> int:
	var best: int = SCORE_HEADING_SUBSEQUENCE
	for result: Dictionary in found:
		best = mini(best, int(result.get("score", SCORE_HEADING_SUBSEQUENCE)))
	return best


## True when every word of the query starts a word somewhere on the page. Whole tokens rather than
## a raw substring: "set var" must not match a page merely because it contains "offset variance".
static func matches_body(words: String, wanted: String) -> bool:
	if wanted.is_empty():
		return true
	for token: String in wanted.split(" ", false):
		if words.find(" %s" % token) < 0:
			return false
	return true


## Prefix (0), substring (1), subsequence (2) or miss (-1) - the palette's own scoring, so the two
## surfaces agree about what "matching" means.
static func match_score(haystack: String, wanted: String) -> int:
	if wanted.is_empty():
		return 0
	if haystack.begins_with(wanted):
		return 0
	if haystack.contains(wanted):
		return 1
	return 2 if wanted.is_subsequence_of(haystack) else -1


static func _title_score(kind: int) -> int:
	match kind:
		0:
			return SCORE_TITLE_PREFIX
		1:
			return SCORE_TITLE_SUBSTRING
	return SCORE_TITLE_SUBSEQUENCE


static func _heading_score(kind: int) -> int:
	match kind:
		0:
			return SCORE_HEADING_PREFIX
		1:
			return SCORE_HEADING_SUBSTRING
	return SCORE_HEADING_SUBSEQUENCE


static func result_of(page: Dictionary, heading: Dictionary, score: int, order: int) -> Dictionary:
	var id: String = str(page.get("id", ""))
	return {
		"doc_id": "guide:%s" % id,
		"page_id": id,
		"title": str(page.get("title", id)),
		"heading": str(heading.get("text", "")),
		"anchor": str(heading.get("slug", "")),
		"score": score,
		"order": order,
	}


## The best teaching section among ranked search results. Pure, so the choice is pinned by the
## suite over a fixture list.
##
## A HEADING hit wins over a title-only hit at the same strength, because a heading is a section and
## a title is a whole page: "Learn more" that lands on the paragraph which teaches the verb is worth
## more than one that lands at the top of a guide and leaves the reader scrolling.
static func best_section(results: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = WEAKEST_ACCEPTED_SCORE + 1
	var best_has_heading: bool = false
	for result: Dictionary in results:
		var score: int = int(result.get("score", WEAKEST_ACCEPTED_SCORE + 1))
		if score > WEAKEST_ACCEPTED_SCORE:
			continue
		var has_heading: bool = not str(result.get("heading", "")).strip_edges().is_empty()
		if not best.is_empty():
			if score > best_score:
				continue
			if score == best_score and (best_has_heading or not has_heading):
				continue
		best = {
			"doc_id": str(result.get("doc_id", "")),
			"page_id": str(result.get("page_id", "")),
			"title": str(result.get("title", "")),
			"heading": str(result.get("heading", "")),
			"anchor": str(result.get("anchor", "")),
		}
		best_score = score
		best_has_heading = has_heading
	return best


## Where a section sits, as the one line the panel and the dialog both print: the page, and the
## heading inside it when the landing is a heading rather than the top of the page. "" for no
## section, so a caller draws nothing rather than an empty caption.
static func section_line(section: Dictionary) -> String:
	if section.is_empty():
		return ""
	var title: String = str(section.get("title", "")).strip_edges()
	var heading: String = str(section.get("heading", "")).strip_edges()
	if title.is_empty():
		return heading
	return title if heading.is_empty() else "%s  ·  %s" % [title, heading]
