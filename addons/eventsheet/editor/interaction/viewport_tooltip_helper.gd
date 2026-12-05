@tool
class_name EventSheetViewportTooltipHelper
extends RefCounted
# The hover-tooltip content for condition/action/trigger rows: the plain-language ACE/function
# description, the GDScript codegen preview the row compiles to, and the BBCode-aware custom
# tooltip panel. Extracted from event_sheet_viewport.gd to keep that file maintainable.
#
# This is a stateless content builder - it owns no per-frame state and never draws into the
# canvas, so unlike the live-values helper it has no draw proxy. It keeps a back-reference to
# the viewport only to read sheet data and the ACE-definition lookup (_find_definition, _sheet).
# Godot's tooltip virtuals (_get_tooltip, _make_custom_tooltip) MUST stay on the Control and
# delegate here; this helper supplies the bodies.

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

## The sentinel _get_tooltip returns for an exported variable row: _make_custom_tooltip recognizes it
## and swaps in the live Inspector-preview card instead of a text tooltip. Never shown to the user.
const INSPECTOR_PREVIEW_SENTINEL: String = "eventsheet:inspector_preview"

## The contrast every word of a tooltip keeps against the panel it is drawn on.
const MARKUP_CONTRAST: float = 4.5

var _viewport: Control = null
# The variable payload staged by _get_tooltip for the sentinel's _make_custom_tooltip call that
# immediately follows it ({name, type_name, default_text, attributes, constant}).
var _pending_inspector_preview: Dictionary = {}


func init(viewport: Control) -> void:
	_viewport = viewport


## Stages the hovered variable for the Inspector-preview tooltip (see INSPECTOR_PREVIEW_SENTINEL).
func set_pending_inspector_preview(payload: Dictionary) -> void:
	_pending_inspector_preview = payload


## Render a hover tooltip's BBCode ([b]/[i]/[color]) when the text carries any - so an ACE/function
## description authored with markup reads styled, not as raw tags. Plain descriptions (the common case) and
## the GDScript-preview fallback have no markup, so this returns null and Godot uses its default tooltip.
## An exported variable row instead hovers as a small live mock of its Inspector - the same preview card
## the Variable dialog shows, built from the row's attributes (drawers, decor, grouping, range).
func build_custom_tooltip(for_text: String) -> Object:
	if for_text == INSPECTOR_PREVIEW_SENTINEL:
		# The marker is never a sentence a reader may see. With nothing staged to draw (or no card
		# script to draw it with) an empty control stands in, which Godot shows as nothing at all
		# rather than as the marker text.
		if _pending_inspector_preview.is_empty() or ReadingDoors.inspector_preview_card() == null:
			return Control.new()
		return build_inspector_preview_tooltip(_pending_inspector_preview)
	# The plugin's own tags are the only markup: a bold, italic or colour tag that is closed later. Text from
	# the user's sheet arrives with its brackets hidden, so it is never one; a hover that carries such text and
	# no markup of the plugin's is drawn as a plain card, so the brackets are written back and shown as written.
	if EventSheetBBCodeLite.has_paired_markup(for_text):
		return build_markup_tooltip(for_text)
	if for_text.contains(EventSheetBBCodeLite.literal_mark):
		return build_markup_tooltip(for_text, null, false)
	return null


## The card for a tooltip that carries markup (`styled`), or the same card drawn plain when its text is the user's alone. `theme` stands in for the editor's own (tests pass
## one; null asks the editor, and outside the editor the dark panel stands).
static func build_markup_tooltip(for_text: String, theme: Theme = null, styled: bool = true) -> PanelContainer:
	var panel := PanelContainer.new()
	var style: StyleBoxFlat = tooltip_style(8.0, theme)
	panel.add_theme_stylebox_override("panel", style)
	var ground: Color = Color(style.bg_color, 1.0)
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = styled
	rich.fit_content = true
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.custom_minimum_size = Vector2(300.0, 0.0)
	# The panel is the card; the label draws no fill or frame of its own (the editor's label box is a
	# second, differently toned panel that showed as a rim inside this one).
	rich.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	rich.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	rich.add_theme_color_override("default_color", tooltip_text_ink(ground, theme))
	if styled:
		rich.text = EventSheetBBCodeLite.to_rich(ink_markup(for_text, ground))
	else:
		rich.text = EventSheetBBCodeLite.unliteral(for_text)
	panel.add_child(rich)
	return panel


## The editor's own tooltip panel, a copy the caller may change; null outside the editor (no editor
## theme to ask), so a pale card in the light theme and a dark one in the dark theme comes from the
## theme and nothing here knows which one is on.
static func editor_tooltip_style(theme: Theme = null) -> StyleBoxFlat:
	if theme == null:
		theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_stylebox("panel", "TooltipPanel"):
		return theme.get_stylebox("panel", "TooltipPanel").duplicate() as StyleBoxFlat
	return null


## The panel every card of the sheet's hover draws on: the editor's tooltip panel with `margin` of
## air, or, outside the editor, a dark panel with a hairline.
static func tooltip_style(margin: float, theme: Theme = null) -> StyleBoxFlat:
	var style: StyleBoxFlat = editor_tooltip_style(theme)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = Color(0.11, 0.11, 0.13, 0.98)
		style.border_color = Color(1.0, 1.0, 1.0, 0.16)
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
	style.set_content_margin_all(margin)
	return style


## The ink a tooltip's plain words are drawn in: the editor's own tooltip text colour, moved only as far
## as keeps it readable on `ground`.
static func tooltip_text_ink(ground: Color, theme: Theme = null) -> Color:
	var ink: Color = Color(0.88, 0.89, 0.92)
	if theme == null:
		theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_color("font_color", "TooltipLabel"):
		ink = theme.get_color("font_color", "TooltipLabel")
	elif theme != null and theme.has_color("font_color", "Label"):
		ink = theme.get_color("font_color", "Label")
	return _readable_ink(ink, Color(ground, 1.0))


## `raw` with every `[color=...]` tag re-written to a colour that reads on `ground`: the author's own
## colour when it already does, otherwise that colour moved toward black or white just far enough.
## A pale green written for a dark panel therefore stays pale on it and goes deeper on a pale one.
## A colour Godot cannot read is left as written.
static func ink_markup(raw: String, ground: Color) -> String:
	var opaque: Color = Color(ground, 1.0)
	var pattern: RegEx = RegEx.new()
	pattern.compile("\\[color=([^\\]]+)\\]")
	var result: String = ""
	var cursor: int = 0
	for found: RegExMatch in pattern.search_all(raw):
		var written: Color = Color.from_string(found.get_string(1).strip_edges(), Color(-1.0, -1.0, -1.0, -1.0))
		result += raw.substr(cursor, found.get_start() - cursor)
		cursor = found.get_end()
		if written.a < 0.0:
			result += found.get_string()
			continue
		result += "[color=#%s]" % _readable_ink(written, opaque).to_html(false)
	return result + raw.substr(cursor)


## `ink` moved toward black or white, whichever the `ground` is further from, only as far as it keeps
## MARKUP_CONTRAST (WCAG ratio) against it; an ink that already does is returned as it is. Kept here
## rather than borrowed from the look code so a hover does not pull that code into the first open.
static func _readable_ink(ink: Color, ground: Color) -> Color:
	var target: Color = Color.BLACK if ground.get_luminance() > 0.4 else Color.WHITE
	var ground_light: float = ground.srgb_to_linear().get_luminance()
	var result: Color = Color(ink, 1.0)
	for step: int in 60:
		var light: float = result.srgb_to_linear().get_luminance()
		if (maxf(light, ground_light) + 0.05) / (minf(light, ground_light) + 0.05) >= MARKUP_CONTRAST:
			break
		result = result.lerp(target, 0.03)
	return Color(result, ink.a)


## The hover card for an exported variable: the live Inspector mock (decor, grouping, widget miniature,
## plain sentence) at tooltip size. Static + dock-free so extensions and the render harness can build the
## identical card through EventSheets.build_inspector_preview.
static func build_inspector_preview_tooltip(payload: Dictionary) -> Control:
	var panel := PanelContainer.new()
	# The editor's own tooltip panel, the way the sheet's head card takes it, so the card is pale in the
	# light theme and dark in the dark one; outside the editor the dark panel stands.
	var style: StyleBoxFlat = tooltip_style(6.0)
	panel.add_theme_stylebox_override("panel", style)
	var card: Variant = ReadingDoors.inspector_preview_card().new()
	card.lay_on(style.bg_color)
	card.custom_minimum_size = Vector2(320.0, 0.0)
	card.update_preview(
		str(payload.get("name", "")),
		str(payload.get("type_name", "Variant")),
		str(payload.get("default_text", "")),
		payload.get("attributes") if payload.get("attributes") is Dictionary else {},
		true,
		bool(payload.get("constant", false))
	)
	card.fit_text_to(300.0)
	panel.add_child(card)
	return panel


## The plain-language description for an ACE - from its registered definition (custom/behaviour ACEs) or
## its built-in descriptor (filled from the generated descriptions map). "" when none is set.
func ace_description(provider_id: String, ace_id: String) -> String:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(provider_id, ace_id)
	# A deprecated ACE stays in the sheet and keeps compiling, but its hover is prefixed with the
	# "[Deprecated] … Use X instead." note so an existing usage clearly steers the user to the replacement.
	var prefix: String = ""
	if descriptor != null and descriptor.is_deprecated:
		prefix = descriptor.deprecation_note() + "\n"
	var definition: ACEDefinition = _viewport._find_definition(provider_id, ace_id)
	if definition != null and not str(definition.description).strip_edges().is_empty():
		return prefix + str(definition.description)
	if descriptor != null and not str(descriptor.description).strip_edges().is_empty():
		return prefix + str(descriptor.description)
	return prefix.strip_edges()


## The description of the Function a Call-Function action targets (the named verb you created), or "".
func function_call_description(action: ACEAction) -> String:
	var call_params: Dictionary = action.params if not action.params.is_empty() else action.parameters
	var function_name: String = str(call_params.get("function_name", "")).strip_edges()
	if function_name.is_empty() or _viewport._sheet == null:
		return ""
	for function_entry: Variant in _viewport._sheet.functions:
		if function_entry is EventFunction and (function_entry as EventFunction).function_name == function_name:
			return str((function_entry as EventFunction).description).strip_edges()
	return ""


## The `signal …` line a signal row compiles to, for that row's hover. The row itself reads by the
## friendly published name and drops the code cue on purpose, but the identifier is exactly what
## someone needs when they go to connect to it from a script - so it lives here rather than nowhere.
## Static: it reads only the resource, so tests can call it without a live viewport.
static func signal_declaration_tooltip(signal_row: SignalRow) -> String:
	var declaration: String = "signal %s" % signal_row.signal_name
	if not signal_row.params.is_empty():
		declaration += "(%s)" % ", ".join(signal_row.params)
	if not signal_row.trigger:
		return declaration
	var lines: PackedStringArray = PackedStringArray([declaration, "", "Published as a trigger."])
	if not signal_row.ace_category.strip_edges().is_empty():
		lines.append("Picker category: %s" % signal_row.ace_category.strip_edges())
	return "\n".join(lines)


## Everything a published verb declares, for its Define row's hover: the full name (a long one clips
## inside the condition lane, so the tooltip is where it is always readable), its description, each
## parameter with type / default / choices / its own blurb, and the markers that change how it is called.
## This is the overflow valve for the row - the row shows the shape, the tooltip shows the detail.
func verb_definition_tooltip(event_function: EventFunction) -> String:
	if event_function == null:
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var title: String = event_function.ace_display_name.strip_edges()
	if title.is_empty():
		title = event_function.function_name.capitalize()
	var category: String = event_function.ace_category.strip_edges()
	# The category is not on the row (a pack files every verb under the same one), so it reads here.
	lines.append("%s  ·  %s" % [title, category] if not category.is_empty() else title)
	var description: String = event_function.description.strip_edges()
	if description.is_empty():
		description = event_function.doc_comment.strip_edges()
	if not description.is_empty():
		lines.append("")
		lines.append(description)
	var typed_params: Array[ACEParam] = []
	for entry: Variant in event_function.params:
		if entry is ACEParam:
			typed_params.append(entry as ACEParam)
	if not typed_params.is_empty():
		lines.append("")
		for param: ACEParam in typed_params:
			var detail: String = "  %s : %s" % [param.get_param_name(), param.type_name]
			var default_text: String = param.gdscript_default.strip_edges()
			if not default_text.is_empty():
				detail += " = %s" % default_text
			lines.append(detail)
			var param_description: String = param.get_param_description().strip_edges()
			if not param_description.is_empty():
				lines.append("      %s" % param_description)
	var markers: PackedStringArray = PackedStringArray()
	if event_function.is_async:
		markers.append("waits (async)")
	if event_function.is_static:
		markers.append("static")
	if not event_function.expose_as_ace:
		markers.append("internal - not published as an ACE")
	if event_function.featured:
		markers.append("featured")
	for annotation: String in event_function.annotation_lines:
		markers.append(annotation.strip_edges())
	if not event_function.tool_button_label.strip_edges().is_empty():
		markers.append("Inspector button: %s" % event_function.tool_button_label.strip_edges())
	if not markers.is_empty():
		lines.append("")
		lines.append(" · ".join(markers))
	return "\n".join(lines)


## The GDScript snippet an ACE compiles to: its codegen template with parameter values
## substituted (definition metadata first, then the base descriptor registry).
func codegen_preview_for(provider_id: String, ace_id: String, params: Dictionary) -> String:
	var template: String = ""
	var definition: ACEDefinition = _viewport._find_definition(provider_id, ace_id)
	if definition != null:
		template = str(definition.metadata.get("codegen_template", ""))
	if template.strip_edges().is_empty():
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(provider_id, ace_id)
		if descriptor != null:
			template = descriptor.codegen_template
	return fill_codegen_template(template, params)


## The code and the idea line a hover adds under a description; "" when the setting is off.
func code_tail(ace_resource: Resource) -> String:
	if ace_resource == null or not ReadingDoors.idea_names().hover_code_enabled():
		return ""
	var provider_id: String = str(ace_resource.get("provider_id"))
	var ace_id: String = str(ace_resource.get("ace_id"))
	var params: Dictionary = ace_resource.get("params") if not (ace_resource.get("params") as Dictionary).is_empty() \
			else ace_resource.get("parameters")
	var definition: ACEDefinition = _viewport._find_definition(provider_id, ace_id)
	return ReadingDoors.idea_names().hover_tail(ReadingDoors.idea_names().hover_code(definition, params), definition)


static func fill_codegen_template(template: String, params: Dictionary) -> String:
	if template.strip_edges().is_empty():
		return ""
	var filled: String = template
	for key in params.keys():
		filled = filled.replace("{%s}" % str(key), str(params[key]))
	return filled


## What the ⟡ chip says when the pointer rests on it: the pattern's one-line why, and the
## promise that the Manual has a page about it. Two lines, because a chip is a name and a name on
## its own teaches nothing.
static func pattern_chip_tooltip(pattern: String) -> String:
	var why: String = EventSheetPatternVocabulary.why(pattern)
	if why.is_empty():
		return ""
	return "%s\n%s" % [why, EventSheetL10n.translate("Open in the Manual")]


## What the help strip says about the pattern an event was read as, for a theme that keeps the ⟡ chip
## out of the conditions lane (pattern_in_help_strip): {"pattern": id, "text": "⟡ Name - why"} for the
## FIRST marked claim on the event - the same one the chip would have named - or {} when it owns none.
## Read out of EventSheetPatternFacts like the chip, so the strip and the chip can never disagree.
static func pattern_strip_line(sheet: EventSheetResource, event_uid: String) -> Dictionary:
	if sheet == null or event_uid.is_empty():
		return {}
	EventSheetViewportReadingRows.ensure_claims(sheet)
	for claim: Variant in EventSheetPatternFacts.claims_for_row(sheet, event_uid):
		var pattern: String = str((claim as Dictionary).get("pattern", ""))
		if not EventSheetPatternVocabulary.is_marked(pattern):
			continue
		var words: String = EventSheetPatternVocabulary.words(pattern)
		if words.is_empty():
			words = str((claim as Dictionary).get("words", ""))
		if words.is_empty():
			continue
		var text: String = "%s %s" % [EventSheetViewportRowBuilder.PATTERN_CHIP_MARK, EventSheetL10n.translate(words)]
		var why: String = EventSheetPatternVocabulary.why(pattern)
		if not why.is_empty():
			text = "%s - %s" % [text, why]
		return {"pattern": pattern, "text": text}
	return {}


## The head action an event number's card door sends, followed by the pattern's id: the door opens
## that pattern's page in the Manual, as F1 on the selected event and Explain this reading do.
const PATTERN_PAGE_ACTION := "pattern_page:"


## The hover card behind an event's NUMBER, for an event read as a pattern: what the event is, the
## pattern's name ("Reads as: Shots, blasts and an arsenal") and the door to the pattern's page. The
## pattern is never a chip inside the row, so this card and the help strip are where it is said.
## {} for an event that owns no pattern claim - its number keeps no card. `notes` are added muted
## under the words (the hit count of a traced run). The same claim the help strip reads, so the two
## can never disagree.
static func event_number_card(sheet: EventSheetResource, event_uid: String, number: int,
		notes: PackedStringArray = PackedStringArray()) -> Dictionary:
	if sheet == null or event_uid.is_empty() or number <= 0:
		return {}
	EventSheetViewportReadingRows.ensure_claims(sheet)
	for claim: Variant in EventSheetPatternFacts.claims_for_row(sheet, event_uid):
		var pattern: String = str((claim as Dictionary).get("pattern", ""))
		if not EventSheetPatternVocabulary.is_marked(pattern):
			continue
		var words: String = EventSheetPatternVocabulary.words(pattern)
		if words.is_empty():
			words = str((claim as Dictionary).get("words", ""))
		if words.is_empty():
			continue
		return {
			"id": "event_number:%s" % event_uid,
			"title": EventSheetL10n.translate("Event %d") % number,
			"lines": PackedStringArray([
				EventSheetL10n.translate("Every line of this event is ordinary Godot code the sheet reads as rows. Its shape matches a pattern the Manual explains."),
				"%s %s" % [EventSheetViewportRowBuilder.PATTERN_CHIP_MARK,
					EventSheetL10n.translate("Reads as: %s") % EventSheetL10n.translate(words)]]),
			"notes": notes,
			"doors": [[EventSheetL10n.translate("Open in the Manual (F1)"), PATTERN_PAGE_ACTION + pattern]],
			"width": 300.0,
			"anchor": "beside"
		}
	return {}


## The EVIDENCE line a pattern-read row owes its reader: which pattern it was read as, and the
## exact source lines that were the grounds for saying so. A pattern reading is a claim spanning
## several lines, so unlike every other reading in this program it cannot be checked by looking at
## the one row - this is how it pays that back. "" when the event owns no claim.
static func pattern_evidence_line(sheet: EventSheetResource, event_uid: String) -> String:
	if sheet == null or event_uid.is_empty():
		return ""
	EventSheetViewportReadingRows.ensure_claims(sheet)
	var lines: PackedStringArray = PackedStringArray()
	for claim: Variant in EventSheetPatternFacts.claims_for_row(sheet, event_uid):
		if not EventSheetPatternVocabulary.is_marked(str((claim as Dictionary).get("pattern", ""))):
			continue
		var words: String = EventSheetPatternVocabulary.words(str((claim as Dictionary).get("pattern", "")))
		if words.is_empty():
			words = str((claim as Dictionary).get("words", ""))
		if words.is_empty():
			continue
		# A claim made by an event whose rows all lifted carries the ids of those rows as its grounds.
		# They are what the registry reasons with, and they are not words: quoting `MoveAndSlide` at a
		# reader names nothing they can find in their own file. What is left is the lines, and a claim
		# with none of those says what it read without pretending to quote anything.
		var ace_ids: PackedStringArray = (claim as Dictionary).get("ace_ids", PackedStringArray())
		var evidence: PackedStringArray = PackedStringArray()
		for entry: Variant in (claim as Dictionary).get("evidence", PackedStringArray()):
			var line: String = str(entry).strip_edges()
			if not line.is_empty() and not ace_ids.has(line):
				evidence.append(line)
		if evidence.is_empty():
			lines.append(EventSheetL10n.translate("read as the %s pattern") % EventSheetL10n.translate(words))
			continue
		lines.append("%s: %s" % [
			EventSheetL10n.translate("read as the %s pattern because") % EventSheetL10n.translate(words),
			", ".join(evidence)])
	return "\n".join(lines)
