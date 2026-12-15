# Godot EventSheets - the names of the ideas a sheet is made of, and where to read about them
#
# A user who has used For each for a year still cannot ask a forum about loops, because nothing ever
# told them that is what it was. This file is the ONE table that does: for each kind of row (and each
# verb, by what it compiles to) the name the idea has in programming, the words to search for, and
# the page of Godot's own documentation that teaches it. The help strip under the sheet, the hover
# card, the F1 page and the Parameters window all read it, so a name is written once.
#
# THE WORDS ARE CODE WORDS. "if statement", "for loop" and a page title are what a search box and
# docs.godotengine.org say, in English, the way a GDScript keyword is; only the sentences that frame
# them ("In GDScript: ...") are translated.
#
# KEPT COMPLETE BY A TEST, NOT BY CARE. `ROW_KINDS`, `ROW_TYPES` and `BLOCK_KINDS` are the three
# places a row can come from; idea_names_test lists the resource folder, the row-type enum and the
# block registry and fails on a kind none of them names.
#
# Static and pure: no node, no editor, so a test pins every string.
@tool
class_name EventSheetIdeaNames
extends RefCounted

## Godot's stable documentation. Every link goes through it, so the version never drifts to a page
## that no longer exists.
const DOCS_ROOT := "https://docs.godotengine.org/en/stable/"
const BASICS := "tutorials/scripting/gdscript/gdscript_basics.html"
const PROCESSING := "tutorials/scripting/idle_and_physics_processing.html"
const SIGNALS := "getting_started/step_by_step/signals.html"
const EXPORTS := "tutorials/scripting/gdscript/gdscript_exports.html"
const WARNINGS := "tutorials/scripting/gdscript/warning_system.html"

## id -> {name, search, page, path}. `name` is what the idea is called, `search` what to type into a
## search box, `page` the title of the docs page and `path` where it lives under DOCS_ROOT.
const ENTRIES: Dictionary = {
	"if_statement": {"name": "if statement", "search": "GDScript if else",
		"page": "GDScript reference: if / else / elif", "path": BASICS + "#if-else-elif"},
	"logical_operators": {"name": "and / or (logical operators)", "search": "GDScript and or not",
		"page": "GDScript reference: Operators", "path": BASICS + "#operators"},
	"else_branch": {"name": "else branch", "search": "GDScript else",
		"page": "GDScript reference: if / else / elif", "path": BASICS + "#if-else-elif"},
	"nested_if": {"name": "nested if (a block inside a block)", "search": "GDScript indentation blocks",
		"page": "GDScript reference: Indentation", "path": BASICS + "#basic-syntax"},
	"virtual_function": {"name": "virtual function (a callback Godot calls)", "search": "Godot _ready _process",
		"page": "Idle and physics processing", "path": PROCESSING},
	"signal_handler": {"name": "signal connection (a function Godot calls when something happens)",
		"search": "Godot signals connect", "page": "Using signals", "path": SIGNALS},
	"signal_declaration": {"name": "signal (a message your script can send)", "search": "GDScript signal",
		"page": "GDScript reference: Signals", "path": BASICS + "#signals"},
	"variable": {"name": "variable, with a type", "search": "GDScript typed variables",
		"page": "GDScript reference: Variables", "path": BASICS + "#variables"},
	"collection": {"name": "array or dictionary (a collection of values)", "search": "GDScript array dictionary",
		"page": "GDScript reference: Built-in types", "path": BASICS + "#container-built-in-types"},
	"assignment": {"name": "assignment, +=", "search": "GDScript assignment operators",
		"page": "GDScript reference: Operators", "path": BASICS + "#operators"},
	"for_loop": {"name": "for loop", "search": "GDScript for loop",
		"page": "GDScript reference: for", "path": BASICS + "#for"},
	"while_loop": {"name": "while loop", "search": "GDScript while loop",
		"page": "GDScript reference: while", "path": BASICS + "#while"},
	"function": {"name": "function, function call, return", "search": "GDScript functions",
		"page": "GDScript reference: Functions", "path": BASICS + "#functions"},
	"await": {"name": "await", "search": "GDScript await",
		"page": "GDScript reference: Awaiting signals or coroutines", "path": BASICS + "#awaiting-signals-or-coroutines"},
	"match_statement": {"name": "match statement", "search": "GDScript match",
		"page": "GDScript reference: match", "path": BASICS + "#match"},
	"enum": {"name": "enum", "search": "GDScript enum",
		"page": "GDScript reference: Enums", "path": BASICS + "#enums"},
	"class_declaration": {"name": "class_name (a name for your own class)", "search": "GDScript class_name",
		"page": "GDScript reference: Classes", "path": BASICS + "#classes"},
	"export_variable": {"name": "@export (a variable the Inspector shows)", "search": "GDScript export",
		"page": "GDScript exported properties", "path": EXPORTS},
	"comment": {"name": "comment", "search": "GDScript comments",
		"page": "GDScript reference: Comments", "path": BASICS + "#comments"},
	"region": {"name": "code region (#region)", "search": "GDScript code regions",
		"page": "GDScript reference: Code regions", "path": BASICS + "#code-regions"},
	"inner_class": {"name": "inner class", "search": "GDScript inner class",
		"page": "GDScript reference: Inner classes", "path": BASICS + "#inner-classes"},
	"preload": {"name": "preload (a resource loaded when the script loads)", "search": "GDScript preload",
		"page": "GDScript reference", "path": BASICS},
	"inspector_heading": {"name": "Inspector heading (@export_group)", "search": "GDScript export group",
		"page": "GDScript exported properties: grouping", "path": EXPORTS + "#grouping-exports"},
	"warning_mark": {"name": "warning mark (@warning_ignore)", "search": "GDScript warning ignore",
		"page": "GDScript warning system", "path": WARNINGS},
	"raw_gdscript": {"name": "plain GDScript, kept as written", "search": "GDScript basics",
		"page": "GDScript reference", "path": BASICS},
}

## The sentinel a verb's own row kinds carry: what idea they are depends on what they compile to, so
## the answer is read from the template (idea_for_template), never listed per verb.
const BY_TEMPLATE := "by_template"

## Every resource class a sheet's rows are made of (by `class_name`) -> the idea it is. A resource
## script in addons/eventforge/resources/ that is neither here nor in NOT_ROWS fails idea_names_test.
const ROW_KINDS: Dictionary = {
	"ACEAction": BY_TEMPLATE,
	"ACECondition": BY_TEMPLATE,
	"CollectionDeclRow": "collection",
	"CommentRow": "comment",
	"CustomBlockRow": "raw_gdscript",
	"EnumRow": "enum",
	"EventAnchorRow": "virtual_function",
	"EventFunction": "function",
	"EventGroup": "comment",
	"EventGroupResource": "comment",
	"EventRow": "if_statement",
	"FunctionAnchorRow": "function",
	"InnerClassRow": "inner_class",
	"LocalVariable": "variable",
	"MatchCase": "match_statement",
	"MatchRow": "match_statement",
	"MomentBlockRow": "function",
	"MomentStepRow": "await",
	"PickFilter": "for_loop",
	"RawCodeRow": "raw_gdscript",
	"SignalRow": "signal_declaration",
	"TimelineRow": "await",
	"TimelineStep": "await",
}

## The scripts of the resources folder that are NOT a row of a sheet: what a verb is described by, the
## sheet itself, and a Juice list file.
const NOT_ROWS: PackedStringArray = ["ace_descriptor", "ace_param", "event_sheet", "moment_file"]

## EventRowData.RowType member name -> idea.
const ROW_TYPES: Dictionary = {
	"EVENT": "if_statement",
	"GROUP": "comment",
	"COMMENT": "comment",
	"SECTION": "comment",
	"REGION": "region",
}

## The built-in block kinds' kind_id -> idea. A pack's own kind is `raw_gdscript` until it says more.
const BLOCK_KINDS: Dictionary = {
	"preload": "preload",
	"region": "region",
	"enum": "enum",
	"signal": "signal_declaration",
	"moment": "function",
	"inspector_heading": "inspector_heading",
	"godot_warning": "warning_mark",
}

## How many conditions an event needs before its line names the joining word.
const JOINED_FROM := 2

## The three kinds of verb the idea is read for, spelled once.
const KIND_TRIGGER := "trigger"
const KIND_CONDITION := "condition"
const KIND_ACTION := "action"


## One entry with its three facts and the full docs address, or {} for an id the table lacks.
static func entry(id: String) -> Dictionary:
	if not ENTRIES.has(id):
		return {}
	var found: Dictionary = (ENTRIES[id] as Dictionary).duplicate()
	found["id"] = id
	found["url"] = DOCS_ROOT + str(found["path"])
	return found


static func url(id: String) -> String:
	return str(entry(id).get("url", ""))


## The idea a resource of a sheet is, by its class. "" for a resource that is no row, and for a verb
## (use idea_for_definition / idea_for_template, which read what it compiles to).
static func idea_for_resource(resource: Resource) -> String:
	if resource == null:
		return ""
	var script: Script = resource.get_script() as Script
	var class_label: String = script.get_global_name() if script != null else ""
	var found: String = str(ROW_KINDS.get(class_label, ""))
	if found == "":
		return ""
	if found == BY_TEMPLATE:
		return idea_for_verb_resource(resource)
	if resource is CustomBlockRow:
		return str(BLOCK_KINDS.get((resource as CustomBlockRow).kind_id, found))
	return found


## The idea a row on the canvas is, from its type and its resource.
static func idea_for_row_data(row_data: EventRowData) -> String:
	if row_data == null:
		return ""
	if row_data.source_resource != null:
		var by_resource: String = idea_for_resource(row_data.source_resource)
		if not by_resource.is_empty():
			if by_resource == "if_statement" and row_data.inside_event:
				return "nested_if"
			return by_resource
	# A row of the canvas with no resource behind it is a fence (`#region`) or nothing at all: an
	# event with no event in it is not an if statement.
	if row_data.source_resource == null and row_data.row_type == EventRowData.RowType.EVENT:
		return ""
	var type_name: String = str(EventRowData.RowType.keys()[row_data.row_type]) if row_data.row_type >= 0 \
			and row_data.row_type < EventRowData.RowType.size() else ""
	return str(ROW_TYPES.get(type_name, ""))


## The idea an ACE row (an ACEAction or ACECondition resource) is, asked of its verb's template.
static func idea_for_verb_resource(resource: Resource) -> String:
	var provider_id: String = str(resource.get("provider_id"))
	var ace_id: String = str(resource.get("ace_id"))
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(provider_id, ace_id)
	if descriptor == null:
		return "function" if resource is ACEAction else "if_statement"
	return idea_for_template(descriptor.codegen_template, _descriptor_kind(descriptor.ace_type), descriptor.signal_name)


## The idea a verb is, from the template it writes and its kind. A trigger is a callback Godot calls
## (`_process`, `ready`) or a signal it is connected to (`body_entered`); a condition is the test of
## an if; an action is what its first line is - a loop, an await, an assignment or a call.
static func idea_for_template(template: String, kind: String, signal_name: String = "") -> String:
	if kind == KIND_TRIGGER:
		if signal_name.begins_with("_") or signal_name == "ready":
			return "virtual_function"
		return "signal_handler" if not signal_name.is_empty() else "virtual_function"
	if kind == KIND_CONDITION:
		return "if_statement"
	var first: String = ""
	for line: String in template.split("\n"):
		if not line.strip_edges().is_empty():
			first = line.strip_edges()
			break
	# A target slot ({target.}) leads a member call; what follows it is the statement.
	first = RegEx.create_from_string("^\\{[a-z_]+\\.\\}").sub(first, "")
	if first.begins_with("for "):
		return "for_loop"
	if first.begins_with("while "):
		return "while_loop"
	if first.begins_with("match "):
		return "match_statement"
	if first.begins_with("await ") or first.contains(" await ") or first.contains("= await"):
		return "await"
	if first.begins_with("var ") or first.begins_with("const "):
		return "variable"
	if RegEx.create_from_string("^[A-Za-z_\\{][A-Za-z0-9_\\.\\[\\]\\{\\}\"' ]*?\\s*(\\+|-|\\*|/|%|\\|)?=[^=]").search(first) != null \
			and not first.contains("("):
		return "assignment"
	return "function"


## The idea of a registered verb (an ACEDefinition: the picker's and the F1 page's own object).
static func idea_for_definition(definition: ACEDefinition) -> String:
	if definition == null:
		return ""
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(definition.provider_id, definition.id)
	var signal_name: String = descriptor.signal_name if descriptor != null else ""
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if template.is_empty() and descriptor != null:
		template = descriptor.codegen_template
	return idea_for_template(template, _definition_kind(definition.ace_type), signal_name)


## What to type into a search box for this verb: the engine call it makes when it makes one
## (`Godot is_on_floor`), the idea's own words otherwise.
static func search_for_verb(definition: ACEDefinition, id: String) -> String:
	if definition != null and (id == "function" or id == "if_statement"):
		var calls: PackedStringArray = EventSheetCodeSearch.definition_calls(definition)
		if not calls.is_empty():
			return "Godot %s" % calls[0]
	return str(entry(id).get("search", ""))


## The event of a sheet, named for what it holds: a callback or a signal handler when it has a
## trigger, an else branch, a block inside a block, otherwise an if statement - with the word that
## joins its conditions when there are two or more. {id, phrase} where phrase is the whole name as
## the strip says it; {} for an event that is none of these (no conditions, no trigger).
static func for_event(event: EventRow, nested: bool = false) -> Dictionary:
	if event == null:
		return {}
	var search: String = ""
	var id: String = "if_statement"
	var has_trigger: bool = event.trigger != null or not event.trigger_id.is_empty()
	if has_trigger:
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(
			event.trigger.provider_id if event.trigger != null else event.trigger_provider_id,
			event.trigger.ace_id if event.trigger != null else event.trigger_id)
		var callback: String = descriptor.signal_name if descriptor != null else ""
		id = idea_for_template("", KIND_TRIGGER, callback)
		if id == "virtual_function" and not callback.is_empty():
			search = "Godot " + (callback if callback.begins_with("_") else "_" + callback)
	elif event.else_mode != EventRow.ElseMode.NONE:
		id = "else_branch"
	elif nested:
		id = "nested_if"
	elif event.conditions.is_empty():
		return {}
	var phrase: String = str(ENTRIES[id]["name"])
	var joined: int = event.conditions.size()
	if joined >= JOINED_FROM:
		phrase = EventSheetL10n.translate("%s with %d conditions joined by %s") % [phrase, joined,
			"or" if event.condition_mode == EventRow.ConditionMode.OR else "and"]
	return {"id": id, "phrase": phrase, "search": search}


## The three lines a page gives an idea, translated frames around the code words: what it is called,
## what to search for, and the docs page (title only; the address is url(id)).
static func lines(id: String, phrase: String = "", search: String = "") -> PackedStringArray:
	var found: Dictionary = entry(id)
	if found.is_empty():
		return PackedStringArray()
	return PackedStringArray([
		EventSheetL10n.translate("In GDScript: %s") % (phrase if not phrase.is_empty() else str(found["name"])),
		EventSheetL10n.translate("Search: %s") % (search if not search.is_empty() else str(found["search"])),
		EventSheetL10n.translate("Godot docs: %s") % str(found["page"]),
	])


## The one line the help strip and a hover say: the name and the search words, joined.
static func one_line(id: String, phrase: String = "", search: String = "") -> String:
	var said: PackedStringArray = lines(id, phrase, search)
	if said.is_empty():
		return ""
	return "%s  ·  %s" % [said[0], said[1]]




## The descriptor's and the definition's kind enums list their members in different orders, so the
## two are read by NAME into one spelling rather than compared as numbers.
static func _descriptor_kind(ace_type: int) -> String:
	match ace_type:
		ACEDescriptor.ACEType.TRIGGER:
			return KIND_TRIGGER
		ACEDescriptor.ACEType.CONDITION:
			return KIND_CONDITION
	return KIND_ACTION


static func _definition_kind(ace_type: int) -> String:
	match ace_type:
		ACEDefinition.ACEType.TRIGGER:
			return KIND_TRIGGER
		ACEDefinition.ACEType.CONDITION:
			return KIND_CONDITION
	return KIND_ACTION


## What a hover adds under a verb's description: the GDScript it writes (BBCode-safe) and the one line
## naming the idea with what to search for. "" for no code and no idea.
static func hover_tail(code: String, definition: ACEDefinition) -> String:
	var tail: String = ""
	if not code.is_empty():
		tail += "\n\nGDScript:\n%s" % EventSheetBBCodeLite.literal(code)
	var idea: String = idea_for_definition(definition)
	if not idea.is_empty():
		# Muted, so the code above reads as the answer and this line as the lesson under it.
		tail += "\n[color=#9a9a9a]%s[/color]" % one_line(idea, "", search_for_verb(definition, idea))
	return tail


## Whether a hover shows the code under a description (a project setting, on by default). Off gives the
## shorter hover, exactly as it was.
static func hover_code_enabled() -> bool:
	return bool(ProjectSettings.get_setting("eventsheets/editor/code_on_hover", true))


## The line a verb writes with these values, asked of the emitter itself (the Parameters window's own
## line): a condition without its `if` and colon, "" for a verb that writes no line of its own.
static func hover_code(definition: ACEDefinition, params: Dictionary) -> String:
	if definition == null:
		return ""
	var line: String = str(load("res://addons/eventsheet/editor/ace_params_dialog.gd").row_code_line(
		definition, EventSheetCodeLine.complete_params(definition, params))).strip_edges()
	if line.begins_with("if ") and line.ends_with(":"):
		line = line.substr(3, line.length() - 4).strip_edges()
	return line
