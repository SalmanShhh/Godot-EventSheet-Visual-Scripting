# Godot EventSheets - the help strip says what the selected row is called in programming
#
# The strip under the sheet already says what is wrong with a row, that its verb has a newer spelling,
# a variable's own words and the pattern an event was read as. When none of those has anything to say
# it names the idea the row is in GDScript - an if statement, a for loop, a callback Godot calls - with
# the words to search for and a door to Godot's own page on it:
#
#   Event 4  ·  In GDScript: if statement with 2 conditions joined by and  ·  Search: GDScript if else
#
# It also says, once, what a line of GDScript the reader TYPED became when its row landed. Both are
# muted teaching lines: nothing is drawn inside a row. Kept out of the dock (a helper the dock builds
# by path the first time a row is selected) so the first open of the editor never compiles it.
#
# The names themselves come from the one table (idea_names.gd); this only says them.
@tool
extends RefCounted

const IdeaNames := preload("res://addons/eventsheet/editor/interaction/idea_names.gd")

var _dock: Control = null
## The line a typed line of GDScript became: {uid, name, idea, search, line}. Taken by the next strip
## update for the event it landed on, so it is said once and never again.
var _receipt: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock


## The idea line for the selected row, with its Godot docs door. False for a row that is none of them.
func show_idea(row_data: EventRowData) -> bool:
	var named: Dictionary = idea_for_row(row_data)
	if named.is_empty():
		return false
	var id: String = str(named["id"])
	var phrase: String = str(named.get("phrase", ""))
	var search: String = str(named.get("search", ""))
	var line: String = IdeaNames.one_line(id, phrase, search)
	if row_data.event_number > 0 and row_data.source_resource is EventRow:
		line = "%s  ·  %s" % [EventSheetL10n.translate("Event %d") % row_data.event_number, line]
	_say(row_data, line, "\n".join(IdeaNames.lines(id, phrase)))
	_door(id)
	return true


## {id, phrase} for a row's idea, or {} for a row that is none (a blank event).
func idea_for_row(row_data: EventRowData) -> Dictionary:
	if row_data == null:
		return {}
	if row_data.source_resource is EventRow:
		return IdeaNames.for_event(row_data.source_resource as EventRow, row_data.inside_event)
	var idea: String = IdeaNames.idea_for_row_data(row_data)
	if idea.is_empty():
		return {}
	return {"id": idea, "phrase": str(IdeaNames.entry(idea).get("name", ""))}


## The apply that wrote a row from a typed line asks for it to be said once.
func note_receipt(event_uid: String, definition: ACEDefinition, line: String) -> void:
	var idea: String = IdeaNames.idea_for_definition(definition)
	_receipt = {"uid": event_uid, "name": EventSheetL10n.translate(definition.display_name), "idea": idea,
		"search": IdeaNames.search_for_verb(definition, idea), "line": line}


## How an edit's receipt names the idea it added, where the table's own name is a list ("function, function
## call, return"). An id with no words of its own is said by its table name.
func _added_words(idea: String) -> String:
	match idea:
		"function":
			return EventSheetL10n.translate("a function call")
		"assignment":
			return EventSheetL10n.translate("an assignment")
		"if_statement":
			return EventSheetL10n.translate("an if statement")
		"for_loop":
			return EventSheetL10n.translate("a for loop")
		"while_loop":
			return EventSheetL10n.translate("a while loop")
		"match_statement":
			return EventSheetL10n.translate("a match statement")
		"await":
			return EventSheetL10n.translate("an await")
		"variable":
			return EventSheetL10n.translate("a variable")
	return str(IdeaNames.entry(idea).get("name", ""))


## True while a receipt waits to be said.
func has_receipt() -> bool:
	return not _receipt.is_empty()


## An edit made in the GDScript panel asks for its receipt: what changed, the idea of the first line it
## added, and a door back (Undo). Said once, on the event the edit landed on.
func note_edit_receipt(event_uid: String, number: int, summary: String, idea: String) -> void:
	_receipt = {"uid": event_uid, "kind": "edit", "number": number, "summary": summary, "idea": idea}


## "Added to event 4: Set velocity y. The row writes the line you typed." + the idea, on the event it
## landed on. False when there is nothing to say or this is another row (the receipt is then dropped:
## said once or not at all).
func show_receipt(row_data: EventRowData) -> bool:
	if _receipt.is_empty() or row_data == null:
		return false
	var receipt: Dictionary = _receipt
	_receipt = {}
	if not (row_data.source_resource is EventRow) or (row_data.source_resource as EventRow).event_uid != str(receipt["uid"]):
		return false
	var idea: String = str(receipt.get("idea", ""))
	if str(receipt.get("kind", "")) == "edit":
		return _show_edit_receipt(row_data, receipt)
	var said: String = EventSheetL10n.translate("Added to event %d: %s. The row writes the line you typed.") \
			% [row_data.event_number, str(receipt["name"])]
	if not idea.is_empty():
		said = "%s  ·  %s" % [said, IdeaNames.one_line(idea, "", str(receipt.get("search", "")))]
	_say(row_data, said, str(receipt.get("line", "")))
	if not idea.is_empty():
		_door(idea)
	return true


## "Applied to event 4: 1 line changed, 1 added. You added a function call." with two doors: Undo, and
## Godot's page on the idea the first added line is.
func _show_edit_receipt(row_data: EventRowData, receipt: Dictionary) -> bool:
	var number: int = int(receipt.get("number", 0))
	var said: String = EventSheetL10n.translate("Applied to event %d: %s.") % [number, str(receipt["summary"])] if number > 0 \
			else EventSheetL10n.translate("Applied: %s.") % str(receipt["summary"])
	var idea: String = str(receipt.get("idea", ""))
	if not idea.is_empty():
		said += " " + EventSheetL10n.translate("You added %s.") % _added_words(idea)
	# The doors go on first so the sentence is fitted against the room they leave.
	_dock._row_help_finding = {"family": _dock.EDIT_RECEIPT_FAMILY, "url": IdeaNames.url(idea) if not idea.is_empty() else ""}
	_dock._row_help_button.text = EventSheetL10n.translate("Undo")
	_dock._row_help_button.visible = true
	if _dock._row_help_button_second != null:
		_dock._row_help_button_second.text = EventSheetL10n.translate("Godot docs: %s") % str(IdeaNames.entry(idea).get("page", "")) if not idea.is_empty() else ""
		_dock._row_help_button_second.visible = not idea.is_empty()
	_say(row_data, said, said)
	return true


## A muted teaching sentence on the strip, whole: in the bar when it fits, wrapped on a line of its own
## above the bar when it does not (the way a finding's sentence is). The row is remembered so a resize
## asks again whether it still fits.
func _say(row_data: EventRowData, line: String, hover: String) -> void:
	_dock._row_help_label.text = line
	_dock._row_help_label.tooltip_text = hover
	_dock._row_help_label.modulate = Color.WHITE
	_dock._row_help_row = row_data
	_dock._say_finding_sentence(EventSheetActiveTheme.reading().muted_text_color)


func _door(idea: String) -> void:
	_dock._row_help_finding = {"family": _dock.IDEA_DOCS_FAMILY, "url": IdeaNames.url(idea)}
	_dock._row_help_button.text = EventSheetL10n.translate("Godot docs")
	_dock._row_help_button.visible = true
