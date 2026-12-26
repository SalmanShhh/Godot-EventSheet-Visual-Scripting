# EventSheet - the one reading suggestion a session makes, worked out without the Manual.
#
# When a sheet has opened, the status line may name one guide that teaches verbs the sheet already
# uses. Working that out through the Manual compiled its nineteen scripts and read its two megabytes of
# search index inside the frame the first sheet of a session appears in. Everything the answer needs is
# here or in the small table of titles and headings, so the Manual is read when somebody opens it.
#
# The Manual's own Learning paths page asks the same functions (EventSheetDocTracks hands them on), so
# the page and the status line cannot suggest two different guides for one sheet.
#
# DELIBERATELY NO `class_name`: it is loaded by path, after the first sheet's rows are built.
@tool
extends RefCounted

const GUIDE_HEADINGS := preload("res://addons/eventsheet/editor/interaction/guide_headings.gd")
const OFFER_BUDGET := preload("res://addons/eventsheet/editor/offer_budget.gd")

## Where this reader's read ticks live: per project and per machine, never committed.
const READ_FILE := "user://eventforge_docs_read.cfg"
const READ_SECTION := "read"

## How many distinct verbs the census reports.
const MAX_CENSUS_VERBS := 40

## What the offer is booked against: one unprompted reading suggestion this session, so one fixed word
## rather than the page a particular suggestion names.
const OFFER_KIND := "read_next"
const OFFER_SUBJECT := "one per session"

## The index heading a track section opens under, and the heading level one track's title is written at.
## Frozen: every index already written with them is a promise.
const SECTION_HEADING := "Learning paths"
const TRACK_HEADING_PREFIX := "### "

## The project's own guides, and the index a project declares its own learning paths in.
const USER_DOCS_SETTING := "eventsheets/project/docs_dir"
const USER_DOCS_DEFAULT := "res://eventsheet_docs"
const PROJECT_INDEX_FILE := "README.md"


## The suggestion for a sheet that has just opened, as the status line says it, or "" when there is
## nothing to say: the session's one offer is spent, or no guide on a learning path teaches what the
## sheet uses. Books the offer when it answers.
static func offer_for(sheet: EventSheetResource) -> String:
	if sheet == null or not may_offer_at_all():
		return ""
	var own: Array[Dictionary] = own_tracks()
	# A project without learning paths of its own is answered from the small table alone. One that has
	# them also needs its own pages read, by the page library and the Markdown parser and nothing more.
	var hits: Dictionary = page_hits(census([sheet] as Array[EventSheetResource]), not own.is_empty())
	var found: Dictionary = suggestion(joined(GUIDE_HEADINGS.tracks(), own), hits,
		GUIDE_HEADINGS.title_of.bind(not own.is_empty()))
	return suggestion_text(found) if may_offer(found) else ""


# ── The tracks ────────────────────────────────────────────────────────────────────────────────


## The learning paths this project's own documentation index declares, [] for a project without one. A
## page that does not exist is dropped, and a path left with none is dropped with it.
static func own_tracks() -> Array[Dictionary]:
	var folder: String = str(ProjectSettings.get_setting(USER_DOCS_SETTING, USER_DOCS_DEFAULT)).strip_edges()
	var index: String = folder.path_join(PROJECT_INDEX_FILE)
	if folder.is_empty() or not FileAccess.file_exists(index):
		return []
	var kept: Array[Dictionary] = []
	for track: Dictionary in parse(FileAccess.get_file_as_string(index)):
		var ids: PackedStringArray = PackedStringArray()
		for id: String in (track["ids"] as PackedStringArray):
			if not GUIDE_HEADINGS.title_of(id, true).is_empty():
				ids.append(id)
		if not ids.is_empty():
			track["ids"] = ids
			kept.append(track)
	return kept


## The shipped tracks with a studio's own beside them. A studio track with the same title as a shipped
## one REPLACES it: a studio that rewrote "Your first game" meant the reader to read theirs, not both.
static func joined(shipped: Array[Dictionary], own: Array[Dictionary]) -> Array[Dictionary]:
	var tracks: Array[Dictionary] = shipped.duplicate()
	for studio: Dictionary in own:
		var replaced: bool = false
		for index: int in range(tracks.size()):
			if str(tracks[index].get("title", "")) == str(studio.get("title", "")):
				tracks[index] = studio
				replaced = true
				break
		if not replaced:
			tracks.append(studio)
	return tracks


## Every track written in one index, in document order, as [{title, blurb, ids}].
##
## A track opens at a `### ` heading inside the "Learning paths" section and closes at the next one
## (or at the next `## `). Its blurb is the first line of prose under the heading; its pages are every
## `.md` link below that, in the order they are written, with duplicates dropped - a page named twice
## is a typo, not a page to read twice.
##
## PURE over the text, so a studio's index and the plugin's own go through exactly this function.
static func parse(index_text: String) -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	var matcher: RegEx = RegEx.create_from_string("\\]\\(([^)]+\\.md)\\)")
	var in_section: bool = false
	var current: Dictionary = {}
	for line: String in index_text.replace("\r\n", "\n").split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.begins_with("## "):
			if not current.is_empty():
				tracks.append(current)
				current = {}
			in_section = stripped.substr(3).strip_edges() == SECTION_HEADING
			continue
		if not in_section:
			continue
		if stripped.begins_with(TRACK_HEADING_PREFIX):
			if not current.is_empty():
				tracks.append(current)
			current = {"title": stripped.substr(TRACK_HEADING_PREFIX.length()).strip_edges(),
				"blurb": "", "ids": PackedStringArray()}
			continue
		if current.is_empty() or stripped.is_empty():
			continue
		var found: Array[RegExMatch] = matcher.search_all(stripped)
		if found.is_empty():
			if str(current["blurb"]).is_empty():
				current["blurb"] = stripped
			continue
		var ids: PackedStringArray = current["ids"]
		for entry: RegExMatch in found:
			var id: String = entry.get_string(1).trim_suffix(".md")
			if not ids.has(id):
				ids.append(id)
		current["ids"] = ids
	if not current.is_empty():
		tracks.append(current)
	return tracks


# ── The one bit per page: has this reader read it ─────────────────────────────────────────────


## Loaded once per session and written through on every tick. A missing file is an empty one, which
## is the correct reading for a reader who has never ticked anything.
static var _read: ConfigFile = null


static func _read_file() -> ConfigFile:
	if _read == null:
		_read = ConfigFile.new()
		_read.load(READ_FILE)
	return _read


## Whether this reader has ticked `page_id` off.
static func is_read(page_id: String) -> bool:
	return bool(_read_file().get_value(READ_SECTION, page_id.strip_edges(), false))


## Ticks a page (or unticks it - the tick is the reader's, and a reader who wants to read it again
## says so). Written straight through, because the alternative is losing the tick to a crash on the
## one session it was made in.
static func set_read(page_id: String, read: bool) -> void:
	var id: String = page_id.strip_edges()
	if id.is_empty():
		return
	var file: ConfigFile = _read_file()
	if read:
		file.set_value(READ_SECTION, id, true)
	else:
		file.erase_section_key(READ_SECTION, id)
	file.save(READ_FILE)


## Forgets every tick, and drops the loaded file. The reader's own "start over", and what a test
## calls on the way in AND on the way out - a static config that outlived its test would answer the
## next test's questions, and the suite runs serially in one process.
static func clear_read() -> void:
	_read = null
	DirAccess.remove_absolute(READ_FILE)


# ── What the sheets say, and which page answers ───────────────────────────────────────────────


## What the sheets in front of this reader actually SAY, as the distinct display names of the verbs
## their rows use, sorted. Pure over the sheets it is handed, and deliberately not stored anywhere:
## it is a reading of rows that already exist, and an index of it would be a second copy of the sheet.
static func census(sheets: Array[EventSheetResource]) -> PackedStringArray:
	var seen: Dictionary = {}
	for sheet: EventSheetResource in sheets:
		if sheet != null:
			_census_rows(sheet.events, seen)
	var names: PackedStringArray = PackedStringArray(seen.keys())
	names.sort()
	if names.size() > MAX_CENSUS_VERBS:
		names.resize(MAX_CENSUS_VERBS)
	return names


static func _census_rows(rows: Array, seen: Dictionary) -> void:
	for entry: Variant in rows:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_census_rows(group.events if not group.events.is_empty() else group.rows, seen)
			continue
		var event: EventRow = entry as EventRow
		if event == null:
			continue
		_note_verb(event.trigger_provider_id, event.trigger_id, seen)
		for condition: ACECondition in event.conditions:
			if condition != null:
				_note_verb(condition.provider_id, condition.ace_id, seen)
		for action: Variant in event.actions:
			if action is ACEAction:
				_note_verb((action as ACEAction).provider_id, (action as ACEAction).ace_id, seen)
		_census_rows(event.sub_events, seen)


## Records one verb under the words a reader would search for it by. The guides are written in
## DISPLAY names ("Host Game"), never in ids ("HostGame"), so the id is spaced through `capitalize()`
## - which is the same fallback display name the registration API itself gives a verb whose author
## declared none, rather than a spelling invented here. The row carries the id and not the
## definition, so no registry has to be built for a census, and it runs headlessly.
static func _note_verb(_provider_id: String, ace_id: String, seen: Dictionary) -> void:
	var id: String = ace_id.strip_edges()
	if id.is_empty():
		return
	seen[id.capitalize()] = true


## The page each census verb is taught by, counted: page id -> how many of the reader's verbs land on
## it. `with_own_pages` also asks the guides that did not ship with the plugin.
static func page_hits(verbs: PackedStringArray, with_own_pages: bool = true) -> Dictionary:
	var hits: Dictionary = {}
	for verb: String in verbs:
		var page_id: String = str(GUIDE_HEADINGS.section_for(verb, with_own_pages).get("page_id", ""))
		if not page_id.is_empty():
			hits[page_id] = int(hits.get(page_id, 0)) + 1
	return hits


## The one page worth suggesting, as {track, page_id, title, hits}, or {} when there is nothing
## honest to suggest. PURE over the tracks and the hit table, so the whole decision is pinned by the
## suite without a project or a bundle.
##
## THE RULE, and each half of it is a refusal to nag: a page only qualifies if the reader's own rows
## already point at it (hits above zero - a suggestion nothing in their game asked for is an
## advertisement), and only if they have NOT ticked it (a reader who read it does not need it
## offered). Ties break on the track order the index wrote, then on the page order inside it, so two
## identical projects get the same suggestion. `title_of` answers a page id with its title.
static func suggestion(tracks: Array[Dictionary], hits: Dictionary, title_of: Callable) -> Dictionary:
	var best: Dictionary = {}
	var best_hits: int = 0
	for track: Dictionary in tracks:
		for id: Variant in (track.get("ids", []) as Array):
			var page_id: String = str(id)
			var count: int = int(hits.get(page_id, 0))
			if count <= 0 or count <= best_hits or is_read(page_id):
				continue
			best_hits = count
			best = {"track": str(track.get("title", "")), "page_id": page_id,
				"title": str(title_of.call(page_id)), "hits": count}
	return best


## The sentence a suggestion is offered in. Says what the reader's own rows did to earn it, because a
## suggestion whose reason is invisible reads as an advertisement.
static func suggestion_text(suggestion_entry: Dictionary) -> String:
	if suggestion_entry.is_empty():
		return ""
	return EventSheetL10n.translate("Your rows already use %d verb(s) this page teaches: %s (%s)") % [
		int(suggestion_entry.get("hits", 0)), str(suggestion_entry.get("title", "")),
		str(suggestion_entry.get("track", "")),
	]


## Whether this suggestion may be shown right now, and books it when the answer is yes. Spent through
## the editor's SHARED offer budget, so a reader who ignored it is not asked again this session and
## the Manual cannot spend a budget the dialogs already spent.
##
## ONE BOOKING FOR THE WHOLE KIND, not one per suggested page. The budget's keys are "kind:name", and
## a suggestion is derived from the sheet being opened - so booking under the page it happens to
## name meant every sheet with a different answer bought a fresh offer, and a reader opening thirty
## files got thirty suggestions from a budget whose whole promise is one.
static func may_offer(suggestion_entry: Dictionary) -> bool:
	if suggestion_entry.is_empty():
		return false
	return may_offer_at_all() \
		and not str(suggestion_entry.get("title", "")).strip_edges().is_empty() \
		and OFFER_BUDGET.spend(OFFER_KIND, OFFER_SUBJECT)


## Whether the one read-next offer of this session is still unspent. Asked BEFORE the suggestion is
## worked out, because working one out means taking a census of the sheet and putting up to forty
## verbs through the search index - on the file-open path, for an offer that has already been made.
static func may_offer_at_all() -> bool:
	return not OFFER_BUDGET.was_offered(OFFER_KIND, OFFER_SUBJECT)
