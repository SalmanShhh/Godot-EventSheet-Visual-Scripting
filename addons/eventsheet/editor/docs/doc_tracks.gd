# EventSheet - EventSheetDocTracks: the guides, put in an order.
#
# A corpus of fifty guides answers every question and teaches nobody: a reader who has never built a
# game does not know which five of them to read, or in which order. A TRACK is that order and nothing
# else - a named list of pages that already exist, read top to bottom.
#
# WHERE A TRACK LIVES: in the documentation index, as a list. There is no track store, no registry
# and no registration call, because a track holds no fact of its own - it holds page ids that the
# index already carries, in an order a human wrote. The build step reads the index's own
# "Learning paths" section into the manifest exactly as it reads the index's grouped link list into
# the tree, and a studio declares its own tracks by writing the same section in its own docs folder's
# index. Same format, same parser, no second implementation.
#
# WHAT IS ACTUALLY STORED, and it is one bit per page: whether this reader has read it. That is not
# in the index (it is not a fact about the documentation), it is not in the project file (it is not a
# fact about the game, and it would land in everybody's version control on the first tick), and it is
# not in the bundle (that ships identically to everyone). It lives in a `user://` config, which is
# per-project and per-machine and reaches nobody else - the same place the picker keeps its recents.
#
# READ NEXT is DERIVED, never stored. A project whose sheets already speak a family's vocabulary, on
# a track whose pages that reader has not opened, is a reader with a question they have not asked
# yet; the suggestion is the answer to it. The join runs against the Manual's own baked search index
# - the same table a keystroke in the search box ranks - so nothing here holds a second opinion about
# which guide teaches which verb, and the offer is spent through the editor's shared offer budget so
# it is made once and never again nags.
#
# Everything below is STATIC and PURE over its inputs where it can be: the parse takes text, the
# ranking takes a census and a hit table, and the suite pins all of it with no bundle and no project
# around it.
@tool
class_name EventSheetDocTracks
extends RefCounted

## The ticks, the census and the suggestion: a file the first sheet of a session asks without the Manual.
const READ_NEXT := preload("res://addons/eventsheet/editor/dock/read_next.gd")

## The index heading a track section opens under, and the heading level one track's own title is
## written at. Frozen: every index already written with them is a promise, and a studio's index has
## to be readable by the same parser.
const SECTION_HEADING := READ_NEXT.SECTION_HEADING
const TRACK_HEADING_PREFIX := READ_NEXT.TRACK_HEADING_PREFIX

const READ_FILE := READ_NEXT.READ_FILE
const READ_SECTION := READ_NEXT.READ_SECTION

## The page id a studio's own index is read from, when the project ships one. Nothing else about the
## project's docs folder is special: this is simply the page that folder's index lands as.
const PROJECT_INDEX_PAGE := "Project/README"

## How many ranked search results one census entry was joined against, and the weakest evidence a hit
## may rest on: the Manual's own reference join's, so a verb leads to one guide everywhere.
const HIT_CANDIDATES := EventSheetDocTeaches.SECTION_CANDIDATES
const WEAKEST_HIT_SCORE := EventSheetDocTeaches.WEAKEST_ACCEPTED_SCORE

const MAX_CENSUS_VERBS := READ_NEXT.MAX_CENSUS_VERBS

## What the read-next offer is booked against in the shared offer budget. A fixed word rather than
## the page a particular suggestion names: the offer is "one unprompted reading suggestion this
## session", so it has one subject, and keying it on the answer would buy a new offer every time the
## answer changed.
const OFFER_SUBJECT := READ_NEXT.OFFER_SUBJECT


# ── The tracks themselves ─────────────────────────────────────────────────────────────────────


## Every track written in one index, in document order, as [{title, blurb, ids}]. Pure over the text, so
## a studio's index and the plugin's own go through one function.
static func parse(index_text: String) -> Array[Dictionary]:
	return READ_NEXT.parse(index_text)


## Every track this reader can follow: the ones the shipped bundle baked from the plugin's own index,
## then the ones this project's own docs index declares. A studio track with the same title as a
## shipped one REPLACES it - a studio that rewrote "Your first game" for its own engine meant the
## reader to read theirs, not both.
##
## Pages that did not ship are dropped, so a track written against a larger corpus still reads.
static func all() -> Array[Dictionary]:
	return READ_NEXT.joined(_kept(_baked()), _kept(parse(EventSheetDocLibrary.page_source(PROJECT_INDEX_PAGE))))


## The tracks the bundle carries, read out of the manifest the build step wrote. An empty list is a
## valid state (a source checkout that has not run the build tool), and every caller degrades to
## "no tracks" rather than erroring.
static func _baked() -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	for entry: Variant in (EventSheetDocLibrary.manifest().get("tracks", []) as Array):
		if entry is Dictionary:
			var track: Dictionary = (entry as Dictionary).duplicate()
			var ids: PackedStringArray = PackedStringArray()
			for id: Variant in (track.get("ids", []) as Array):
				ids.append(str(id))
			track["ids"] = ids
			tracks.append(track)
	return tracks


## The same tracks with pages the bundle does not carry removed, and empty tracks dropped entirely.
static func _kept(tracks: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for track: Dictionary in tracks:
		var ids: PackedStringArray = PackedStringArray()
		for id: Variant in (track.get("ids", []) as Array):
			if EventSheetDocLibrary.has_page(str(id)):
				ids.append(str(id))
		if ids.is_empty():
			continue
		out.append({"title": str(track.get("title", "")), "blurb": str(track.get("blurb", "")), "ids": ids})
	return out


## The track carrying `title`, or {} when no track does.
static func track_titled(tracks: Array[Dictionary], title: String) -> Dictionary:
	for track: Dictionary in tracks:
		if str(track.get("title", "")) == title:
			return track
	return {}


# ── The one bit per page: has this reader read it ─────────────────────────────────────────────


## Whether this reader has ticked `page_id` off.
static func is_read(page_id: String) -> bool:
	return READ_NEXT.is_read(page_id)


## Ticks a page, or unticks it. Written straight through, so a tick is never lost to a crash.
static func set_read(page_id: String, read: bool) -> void:
	READ_NEXT.set_read(page_id, read)


## How many of a track's pages this reader has ticked.
static func read_count(track: Dictionary) -> int:
	var count: int = 0
	for id: Variant in (track.get("ids", []) as Array):
		if is_read(str(id)):
			count += 1
	return count


## The line a track wears: how far through it this reader is. Written as a count rather than a
## percentage because a track is short enough to count, and "3 of 6" says which page is next in a way
## "50%" never does.
static func progress_text(track: Dictionary) -> String:
	var ids: Array = track.get("ids", []) as Array
	return EventSheetL10n.translate("%d of %d read") % [read_count(track), ids.size()]


## The first page of a track this reader has not ticked, or "" for a track they have finished.
static func next_unread(track: Dictionary) -> String:
	for id: Variant in (track.get("ids", []) as Array):
		if not is_read(str(id)):
			return str(id)
	return ""


## Forgets every tick, and drops the loaded file: the reader's own "start over", and what a test calls.
static func clear_read() -> void:
	READ_NEXT.clear_read()


# ── Read next: the suggestion the project itself asks for ─────────────────────────────────────


## What the sheets in front of this reader actually say, as the distinct display names of the verbs
## their rows use, sorted.
static func census(sheets: Array[EventSheetResource]) -> PackedStringArray:
	return READ_NEXT.census(sheets)


## The page each census verb is taught by, counted: page id -> how many of the reader's verbs land on it.
static func page_hits(verbs: PackedStringArray) -> Dictionary:
	return READ_NEXT.page_hits(verbs)


## The one page worth suggesting, as {track, page_id, title, hits}, or {} when nothing honest is left to
## suggest - see the rule beside the function that answers.
static func suggestion(tracks: Array[Dictionary], hits: Dictionary) -> Dictionary:
	return READ_NEXT.suggestion(tracks, hits, EventSheetDocLibrary.page_title)


## The sentence a suggestion is offered in.
static func suggestion_text(suggestion_entry: Dictionary) -> String:
	return READ_NEXT.suggestion_text(suggestion_entry)


## Whether this suggestion may be shown right now, and books it when the answer is yes: one offer a
## session for the whole kind, out of the budget the editor's other offers share.
static func may_offer(suggestion_entry: Dictionary) -> bool:
	return READ_NEXT.may_offer(suggestion_entry)


## Whether the one read-next offer of this session is still unspent.
static func may_offer_at_all() -> bool:
	return READ_NEXT.may_offer_at_all()


## The live suggestion for a set of open sheets: census, join, rank. The one call a surface makes.
static func suggest_for(sheets: Array[EventSheetResource]) -> Dictionary:
	return suggestion(all(), page_hits(census(sheets)))


# ── The page ──────────────────────────────────────────────────────────────────────────────────


## What the tracks page is called wherever the reader can see it.
const PAGE_TITLE := "Learning paths"

## The two things the page's rows do, named rather than performed - a page cannot open a guide or
## write a tick itself, it reports the action and the host decides what the name means.
const ACTION_OPEN := "track_open"
const ACTION_TICK := "track_tick"


## The sheets the tracks page reasons about when it is drawn. Set by the host right before it asks
## for the blocks, because `blocks_for` takes a kind and a name and nothing else - and a page that
## silently reasoned about no sheets would print "nothing to suggest" in a project full of rows.
## Cleared by the same host, so it never outlives the draw it was set for.
static var _page_sheets: Array[EventSheetResource] = []


## Draws the page against these sheets. The array is not kept: it is read by the draw that follows
## and dropped, so nothing here holds a second copy of what the dock already has open.
static func blocks_for_sheets(sheets: Array[EventSheetResource]) -> Array[Dictionary]:
	_page_sheets = sheets
	var blocks: Array[Dictionary] = list_blocks()
	_page_sheets = []
	return blocks


## The "read next" lead: the one page this reader's own rows point at. Empty when their rows point at
## nothing they have not already read, which is the honest answer and draws nothing.
static func read_next_blocks(sheets: Array[EventSheetResource]) -> Array[Dictionary]:
	if sheets.is_empty():
		return []
	var found: Dictionary = suggest_for(sheets)
	if found.is_empty():
		return []
	return [
		{"kind": "paragraph", "bbcode": "[i]%s[/i]" % EventSheetDocMarkdown.escape_brackets(
			suggestion_text(found))},
		{"kind": "buttons", "items": [{"label": EventSheetL10n.translate("Read it now"),
			"tooltip": EventSheetL10n.translate("Opens the page your rows point at."),
			"action": ACTION_OPEN, "argument": str(found.get("page_id", ""))}]},
	]


## The tracks page, as the block list every derived page in the Manual is drawn from: one section per
## track, and under it one row per page - the page, and the tick beside it.
static func list_blocks() -> Array[Dictionary]:
	var blocks: Array[Dictionary] = [
		{"kind": "heading", "level": 1, "text": PAGE_TITLE, "bbcode": PAGE_TITLE,
			"slug": EventSheetDocMarkdown.slug(PAGE_TITLE)},
		{"kind": "paragraph", "bbcode": EventSheetDocMarkdown.escape_brackets(EventSheetL10n.translate(
			"Guides you already have, in the order that teaches them. Tick a page off as you read it - the ticks stay on this machine, in this project, and are never written into your game."))},
	]
	# The read-next line leads the page, and is NOT budget-gated here: the budget exists to stop the
	# editor from offering the same page unprompted twice, and a reader who opened the learning paths
	# came to be told what to read next. `sheets` is empty because a static page has no dock to ask;
	# the caller that HAS one (the page's host) fills it in through blocks_for_sheets below.
	blocks.append_array(read_next_blocks(_page_sheets))
	var tracks: Array[Dictionary] = all()
	if tracks.is_empty():
		blocks.append({"kind": "paragraph", "bbcode": EventSheetDocMarkdown.escape_brackets(
			EventSheetL10n.translate("No paths are declared. A path is a list in a documentation index - add a Learning paths section to your project's own index and it appears here."))})
		return blocks
	for track: Dictionary in tracks:
		var title: String = str(track.get("title", ""))
		blocks.append({"kind": "heading", "level": 2, "text": title, "bbcode": title,
			"slug": EventSheetDocMarkdown.slug(title)})
		blocks.append({"kind": "paragraph", "bbcode": "%s\n[i]%s[/i]" % [
			EventSheetDocMarkdown.escape_brackets(str(track.get("blurb", ""))), progress_text(track)]})
		var position: int = 0
		for id: Variant in (track.get("ids", []) as Array):
			var page_id: String = str(id)
			position += 1
			var read: bool = is_read(page_id)
			blocks.append({"kind": "buttons", "items": [
				{"label": "%d. %s" % [position, EventSheetDocLibrary.page_title(page_id)],
					"tooltip": EventSheetL10n.translate("Opens this page."),
					"action": ACTION_OPEN, "argument": page_id},
				{"label": tick_label(read),
					"tooltip": EventSheetL10n.translate("Ticks this page off, or takes the tick back. Kept on this machine only."),
					"action": ACTION_TICK, "argument": page_id},
			]})
	return blocks


## What the tick beside a page reads as, in each of its two states. Pure, so the suite pins the
## words without a page around them.
static func tick_label(read: bool) -> String:
	return EventSheetL10n.translate("Read") if read else EventSheetL10n.translate("Mark read")
