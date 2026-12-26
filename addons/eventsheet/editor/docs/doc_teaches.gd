# EventSheet - EventSheetDocTeaches: the other two depths of a verb's answer.
#
# A reader who points at a row and asks what it is wants one of three things, and which one depends
# on how much they already know:
#
#   the entry     what this verb IS - its description, its syntax, its values. Already assembled by
#                 EventSheetDocExplain, and the depth a reader who knows the vocabulary wants.
#   the section   the part of a written guide that TEACHES it, for a reader who does not yet know
#                 why they would reach for it.
#   the strip     what the Parameters dialog says about each of its fields, for a reader who is
#                 about to fill one in.
#
# The three are one panel rather than three places to look, and NONE of them is stored twice. The
# section is a join against the Manual's own baked search index - the same table a keystroke in the
# search box ranks - so a guide that renames a heading renames it here. The strip's sentences are
# read out of the very table the dialog reads, so the dialog's foot and this panel can never say
# different things about the same field.
#
# Everything here is STATIC and PURE over its inputs where it can be: the ranking takes results as
# an argument, so the choice of section is pinned by the suite with no bundle around it.
@tool
class_name EventSheetDocTeaches
extends RefCounted

## The ranking, and the small table of titles and headings it answers from.
const GUIDE_HEADINGS := preload("res://addons/eventsheet/editor/interaction/guide_headings.gd")

## How many ranked results the section join looks at. The answer is the best one; reading past the
## first handful only ever picks a worse page.
const SECTION_CANDIDATES := 8

## The weakest evidence a section is allowed to be chosen on: a match on a page's TITLE or on one of
## its HEADINGS. Everything weaker is a body match - the verb's words appear somewhere in the page's
## prose - and a body match is not a section. It has no heading to land on, so "Learn more" opened
## the top of a guide; and since almost every long guide mentions almost every common word, the
## candidates arrived tied at that strength and the winner was whichever page sorted first. That is
## how "Print Log" came to be taught by the ComboBox guide.
##
## A landing has to be nameable. If nothing in the corpus names this verb in a title or a heading,
## the honest answer is that the written corpus does not cover it, and the panel draws no row at all.
const WEAKEST_ACCEPTED_SCORE := GUIDE_HEADINGS.WEAKEST_ACCEPTED_SCORE


## The guide section that teaches a verb, as {doc_id, page_id, title, heading, anchor}, or {} when
## the written corpus does not cover it. Never invents a landing: an empty answer draws no row
## rather than a "Learn more" that opens a page with nothing about this verb on it.
static func teaching_section(definition: ACEDefinition) -> Dictionary:
	if definition == null:
		return {}
	return GUIDE_HEADINGS.section_for(definition.display_name)


## The best teaching section among ranked search results - the choice itself is the ranking file's.
static func best_section(results: Array[Dictionary]) -> Dictionary:
	return GUIDE_HEADINGS.best_section(results)


## Where a section sits, as the one line the panel and the dialog both print: the page, and the
## heading inside it. "" for no section.
static func section_line(section: Dictionary) -> String:
	return GUIDE_HEADINGS.section_line(section)


# ── What the dialog says about each field ─────────────────────────────────────────────────────


## The Parameters dialog's own sentences for a verb's fields, as [{heading, body}] in declaration
## order. The heading is the field's name and what kind of value it takes; the body is its blurb
## followed by what THIS kind of box takes - the half the parameters table does not carry, because
## a table column holds a description and not a paragraph about a colour picker.
##
## Only the parameters the dialog itself builds a row for are read: it skips anything that is not a
## declared Dictionary, and a page that described fields the dialog never draws would be describing
## a form nobody sees.
static func strip_items(definition: ACEDefinition) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if definition == null:
		return items
	for parameter: Variant in definition.parameters:
		if not (parameter is Dictionary):
			continue
		var param: Dictionary = parameter as Dictionary
		var body: String = EventSheetParamFieldFactory.strip_body(param).strip_edges()
		if body.is_empty():
			continue
		items.append({
			"heading": EventSheetParamFieldFactory.strip_heading(param).strip_edges(),
			"body": body,
		})
	return items
