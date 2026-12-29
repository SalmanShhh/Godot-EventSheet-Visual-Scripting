@tool
extends RefCounted

# The writers of a NEW sheet as its own .gd (the new-sheet entry point, the import wizard, the new
# data table, Save As) keep a comment where it sat: one at the top stays at the top, one between two
# events stays between their functions, one inside an event stays inside it, and the file reopens and
# writes back byte for byte. Written at the end of the file, the way a generated companion writes
# them, they came back from a reopen as notes at the bottom of the sheet.

const SUPPORT := preload("res://tests/support.gd")
const P := "new_sheet_comments_in_place_test"


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.events.append(_comment("Opening note about the whole file."))
	var ready: EventRow = _event("OnReady", "print(\"ready\")")
	var inner: CommentRow = _comment("A note inside the event.")
	ready.actions.append(inner)
	ready.actions.append(_action("print(\"second\")"))
	sheet.events.append(ready)
	sheet.events.append(_comment("Between the two."))
	sheet.events.append(_event("OnProcess", "print(\"tick\")"))
	var path: String = SUPPORT.own_path("new_sheet_comments.gd")
	EventSheetCompiler.compile(sheet, path, true, true, true)
	var written: String = FileAccess.get_file_as_string(path)
	var lines: PackedStringArray = written.split("\n")
	var at_top: int = lines.find("# Opening note about the whole file.")
	var ready_at: int = lines.find("func _ready() -> void:")
	var between: int = lines.find("# Between the two.")
	var process_at: int = lines.find("func _process(_delta: float) -> void:")
	var inside: int = lines.find("\t# A note inside the event.")
	var back: String = SUPPORT.reemit(written, SUPPORT.own_path("new_sheet_comments_again.gd"))
	var reopened: EventSheetResource = SUPPORT.reopen(written, true, path)
	var triggers: PackedStringArray = PackedStringArray()
	for row: Variant in reopened.events:
		if row is EventRow:
			triggers.append((row as EventRow).trigger_id)
	var notes_only: bool = _notes_with_nothing_to_stand_over()
	notes_only = _the_notes_a_first_save_draws() and notes_only
	notes_only = _manual_and_at_notes_a_first_save_draws() and notes_only
	notes_only = _quotes_in_a_note_open_no_text() and notes_only
	notes_only = _a_note_among_the_head_lines() and notes_only
	notes_only = _the_description_is_the_note() and notes_only
	notes_only = _a_description_edit_keeps_the_lines_it_does_not_show() and notes_only
	notes_only = _a_description_without_an_extends_line() and notes_only
	notes_only = _the_first_lines_have_one_writer() and notes_only
	notes_only = _a_note_between_the_events_and_the_functions() and notes_only
	return SUPPORT.pins(P, [
		["the opening note is above the first function", at_top >= 0 and at_top < ready_at, true],
		["the note between two events is above the second function", between > ready_at and between < process_at, true],
		["the note inside an event stays inside it", inside > ready_at and inside < between, true],
		["no note was left to the end of the file", lines.find("# Between the two.") < process_at, true],
		["the file opens and writes back byte for byte", back, written],
		["both functions still open as events, not as code", ",".join(triggers), "OnReady,OnProcess"],
	]) and notes_only


# A sheet of notes with no event and no function written has nothing to set them over. They are still
# written, and the file reads back the same notes in the same order. With a variable beside them, and
# with functions that write nothing (one switched off, one not yet named).
static func _notes_with_nothing_to_stand_over() -> bool:
	var rows: Array = []
	for case_name: String in ["alone", "beside a variable", "beside unwritten functions"]:
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node"
		sheet.events.append(_comment("First note."))
		sheet.events.append(_comment("Second note,\non two lines."))
		if case_name == "beside a variable":
			sheet.variables = {"score": {"type": "int", "default": 0}}
		if case_name == "beside unwritten functions":
			for function_name: String in ["switched_off", ""]:
				var unwritten: EventFunction = EventFunction.new()
				unwritten.function_name = function_name
				unwritten.enabled = function_name.is_empty()
				sheet.functions.append(unwritten)
		var path: String = SUPPORT.own_path("notes_only.gd")
		EventSheetCompiler.compile(sheet, path, true, true, true)
		var written: String = FileAccess.get_file_as_string(path)
		var read_back: Array = []
		for row: Variant in SUPPORT.reopen(written, true, path).events:
			if row is CommentRow:
				read_back.append((row as CommentRow).text)
		rows.append(["%s: the notes read back in order" % case_name, read_back, ["First note.", "Second note,\non two lines."]])
		rows.append(["%s: the file opens and writes back byte for byte" % case_name, SUPPORT.reemit(written, SUPPORT.own_path("notes_only_again.gd")), written])
	return SUPPORT.pins(P, rows)


# The sheet drawn after the first save shows the notes it showed before it, in the same order and as on
# or off as they were: a note holding an empty line, one switched off below others, above them, alone,
# and over a function or an event. The file it was read from writes back byte for byte.
static func _the_notes_a_first_save_draws() -> bool:
	var rows: Array = []
	var cases: Dictionary = {
		"a note with an empty line": [["First note.", true], ["Second note.\n\nIts second paragraph.", true]],
		"a note off below another": [["First note.", true], ["Off note.", false]],
		"a note off above another": [["Off note.", false], ["Last note.", true]],
		"only a note off": [["Off note,\n\nin two paragraphs.", false]],
		"only a note as long as a paragraph": [["A note as long as a paragraph, which says what the whole of this sheet is for.", true]],
		"a note as long as a paragraph below one that is off": [["Off note.", false], ["A note as long as a paragraph, which says what the whole of this sheet is for.", true]],
	}
	for case_name: String in cases:
		for below: String in ["nothing", "a variable", "a function", "an event"]:
			var sheet: EventSheetResource = EventSheetResource.new()
			sheet.host_class = "Node"
			for wanted: Array in cases[case_name]:
				var note: CommentRow = _comment(wanted[0])
				note.enabled = wanted[1]
				sheet.events.append(note)
			if below == "a variable":
				sheet.variables = {"score": {"type": "int", "default": 0}}
			elif below == "a function":
				var function: EventFunction = EventFunction.new()
				function.function_name = "jump"
				function.events.append(_event("", "print(\"up\")"))
				sheet.functions.append(function)
			elif below == "an event":
				sheet.events.append(_event("OnReady", "print(\"ready\")"))
			var path: String = SUPPORT.own_path("notes_drawn.gd")
			EventSheetCompiler.compile(sheet, path, true, true, true)
			var written: String = FileAccess.get_file_as_string(path)
			var label: String = "%s, over %s" % [case_name, below]
			# Two notes that are on, right above a function or an event, are written with no line between
			# them and come back as one note of the same lines.
			var wanted_notes: Array = cases[case_name]
			if ["a function", "an event"].has(below) and case_name == "a note with an empty line":
				wanted_notes = [["First note.\nSecond note.\n\nIts second paragraph.", true]]
			rows.append(["%s: drawn as before the save" % label, _drawn_notes(SUPPORT.reopen(written, true, path)), wanted_notes])
			rows.append(["%s: writes back byte for byte" % label, SUPPORT.reemit(written, SUPPORT.own_path("notes_drawn_again.gd")), written])
	# A bare `#` between two notes stays a line of the file, and the notes on both sides of it are drawn.
	var by_hand: String = "extends Node\n\n# Above.\n#\n# Below.\n# \n#Tight.\n# \n"
	rows.append(["the notes around a bare marker are drawn", _drawn_notes(SUPPORT.reopen(by_hand, true, SUPPORT.own_path("by_hand.gd"))), [["Above.", true], ["Below.", true], ["Tight.", true]]])
	rows.append(["and that file writes back byte for byte", SUPPORT.reemit(by_hand, SUPPORT.own_path("by_hand_again.gd")), by_hand])
	return SUPPORT.pins(P, rows)


# A note that shows in the manual (written `##`) and one that opens with "@" are drawn after the first save as
# before it, beside anything the sheet holds. A `##` line that describes a declaration stays its description,
# and a marker the plugin writes stays the file's own line.
static func _manual_and_at_notes_a_first_save_draws() -> bool:
	var rows: Array = []
	var cases: Dictionary = {
		"in the manual, above another": [["About this sheet.", true], ["Plain.", false]],
		"in the manual, below another": [["Plain.", false], ["About this sheet.\n\nMore of it.", true]],
		"only one in the manual": [["About this sheet.", true]],
		"opening with an at sign": [["@Sam please check the jump", false]],
		"an at sign on its second line": [["Ask about the jump\n@Sam knows", false]],
		"as long as a paragraph, in the manual": [["A note as long as a paragraph, which says what the whole of this sheet is for.", true]],
	}
	for case_name: String in cases:
		for below: String in ["nothing", "a variable", "a signal", "a class name", "a function", "an event"]:
			var sheet: EventSheetResource = EventSheetResource.new()
			sheet.host_class = "Node"
			var wanted_notes: Array = []
			for wanted: Array in cases[case_name]:
				var note: CommentRow = _comment(wanted[0])
				note.set_documentation(wanted[1])
				sheet.events.append(note)
				wanted_notes.append([wanted[0], true])
			match below:
				"a variable":
					sheet.variables = {"score": {"type": "int", "default": 0}}
				"a signal":
					var signal_row: SignalRow = SignalRow.new()
					signal_row.signal_name = "hit"
					sheet.events.append(signal_row)
				"a class name":
					sheet.custom_class_name = "NotesInTheManual"
				"a function":
					var function: EventFunction = EventFunction.new()
					function.function_name = "jump"
					function.events.append(_event("", "print(\"up\")"))
					sheet.functions.append(function)
				"an event":
					sheet.events.append(_event("OnReady", "print(\"ready\")"))
			var path: String = SUPPORT.own_path("notes_manual.gd")
			EventSheetCompiler.compile(sheet, path, true, true, true)
			var written: String = FileAccess.get_file_as_string(path)
			var reopened: EventSheetResource = SUPPORT.reopen(written, true, path)
			var label: String = "%s, beside %s" % [case_name, below]
			rows.append(["%s: drawn as before the save" % label, _drawn_notes(reopened), wanted_notes])
			rows.append(["%s: shown in the manual as before" % label, reopened.events.filter(func(row: Variant) -> bool:
				return row is CommentRow and (row as CommentRow).is_documentation()).size(), cases[case_name].filter(func(wanted: Array) -> bool: return wanted[1]).size()])
			rows.append(["%s: writes back byte for byte" % label, SUPPORT.reemit(written, SUPPORT.own_path("notes_manual_again.gd")), written])
	var by_hand: String = "extends Node\n\n## The class.\n\n## The score.\nvar score: int = 0\n\n# @ace_category(\"Notes\")\n\n## Kept\n##\n## as one.\n\n## The signal.\nsignal hit\n"
	var read: EventSheetResource = SUPPORT.reopen(by_hand, true, SUPPORT.own_path("by_hand.gd"))
	rows.append(["only the paragraph that describes nothing is a note", _drawn_notes(read), [["The class.", true]]])
	read.external_source_path = SUPPORT.own_path("by_hand.gd")
	rows.append(["and the head still says it as the class's description", str(EventSheetHeadBands.facts(read, EventSheetHeadBands.prelude_text(read))["description"]), "The class."])
	rows.append(["and the hand-written file writes back byte for byte", SUPPORT.reemit(by_hand, SUPPORT.own_path("by_hand_again.gd")), by_hand])
	return SUPPORT.pins(P, rows)


# Three quotes in a note open no text, whatever holds the note, so the notes and events under it stay the rows
# they were. A `#` inside a text written over lines is no note.
static func _quotes_in_a_note_open_no_text() -> bool:
	var marks: String = "Wrap the name in \"\"\" marks"
	var rows: Array = []
	for in_event: bool in [false, true]:
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node"
		sheet.events.append(_comment("First."))
		if in_event:
			var ready: EventRow = _event("OnReady", "print(\"ready\")")
			ready.actions.append(_comment(marks))
			ready.actions.append(_action("print(\"second\")"))
			sheet.events.append(ready)
			sheet.events.append(_comment("Between."))
			sheet.events.append(_event("OnProcess", "print(\"tick\")"))
		else:
			sheet.events.append(_comment(marks))
		sheet.events.append(_comment("Last."))
		var path: String = SUPPORT.own_path("notes_quotes.gd")
		EventSheetCompiler.compile(sheet, path, true, true, true)
		var written: String = FileAccess.get_file_as_string(path)
		var reopened: EventSheetResource = SUPPORT.reopen(written, true, path)
		var label: String = "three quotes in a note %s" % ("inside an event" if in_event else "of the sheet")
		rows.append(["%s: every note is drawn" % label, _drawn_notes(reopened), [["First.", true], ["Between.", true], ["Last.", true]] if in_event else [["First.", true], [marks, true], ["Last.", true]]])
		rows.append(["%s: the events stay events" % label, reopened.events.filter(func(row: Variant) -> bool: return row is EventRow).size(), 2 if in_event else 0])
		rows.append(["%s: writes back byte for byte" % label, SUPPORT.reemit(written, SUPPORT.own_path("notes_quotes_again.gd")), written])
	var text: String = "extends Node\n\nvar plain: String = \"one\n# not a note\ntwo\"\nconst LONG := \"\"\"\n# not a note either\n\"\"\" # \"\"\"\n\n# A note.\n"
	rows.append(["a line with a # inside a text is no note", _drawn_notes(SUPPORT.reopen(text, true, SUPPORT.own_path("by_hand.gd"))), [["A note.", true]]])
	rows.append(["and that file writes back byte for byte", SUPPORT.reemit(text, SUPPORT.own_path("by_hand_again.gd")), text])
	return SUPPORT.pins(P, rows)


# A note between or above the lines a script opens with leaves them one head: a new base class is written over the
# line that is there, the behaviour's category line is found, and a copy saved as a .tres writes `extends` once.
static func _a_note_among_the_head_lines() -> bool:
	var rows: Array = []
	for note: String in ["## Moves the hero.", "# Moves the hero."]:
		for source: String in ["class_name FeBetween\n\n%s\n\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\n%s\nextends Node2D\n\nvar speed := 1\n",
				"%s\n\nextends Node2D\n\nvar speed := 1\n", "extends Node2D\n\n%s\n\nvar speed := 1\n"]:
			var text: String = source % note
			var dock: EventSheetEditor = _dock_on("head_notes.gd", text)
			dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_EXTENDS, "Sprite2D")
			dock._status_label.text = ""
			dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_EXTENDS, "Sprite2D")
			rows.append(["the base it has already is said too", dock._status_label.text, "This sheet now extends Sprite2D."])
			dock._sheet_io._on_save_requested()
			rows.append(["a new base class is one line of %s" % text.c_escape(), FileAccess.get_file_as_string(SUPPORT.own_path("head_notes.gd")), text.replace("Node2D", "Sprite2D")])
			dock._sheet_io._save_sheet_to_path(SUPPORT.own_path("head_notes.tres"))
			var headed: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
			rows.append(["and its .tres copy writes the head once and keeps the note: %s" % text.c_escape(), [headed.count("extends "), headed.count("class_name "), headed.count("Moves the hero.")], [1, text.count("class_name "), 1]])
			dock.free()
	var shelf: EventSheetEditor = _dock_on("head_notes.gd", "# Mine.\n\n## @ace_category(\"Old\")\nextends Node\n\nsignal hit\n")
	shelf._head_actions.write_head_line(EventSheetHeadBands.BAND_CATEGORY, "New")
	rows.append(["the category line under a note is written over", str(EventSheetCompiler.echo(shelf._current_sheet).get("output", "")), "# Mine.\n\n## @ace_category(\"New\")\nextends Node\n\nsignal hit\n"])
	shelf.free()
	return SUPPORT.pins(P, rows)


# The description a script keeps as a `##` paragraph of its own is edited where it stands: each field opens on the
# words the head's card shows, and the file holds one description after an edit and none after a clearing.
static func _the_description_is_the_note() -> bool:
	var rows: Array = []
	var cases: Array = [
		["extends Node2D\n\n## Moves the hero.\n\nvar speed := 1\n", "extends Node2D\n\n## Runs.\n\nvar speed := 1\n", "extends Node2D\n\nvar speed := 1\n"],
		["class_name FeBetween\n\n## Moves\n## the hero.\n\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\n\n## Runs.\n\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\n\nextends Node2D\n\nvar speed := 1\n"],
		["## Moves the hero.\nclass_name FeBetween\nextends Node2D\n\nvar speed := 1\n", "## Runs.\nclass_name FeBetween\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\nextends Node2D\n\nvar speed := 1\n"],
		["extends Node2D\n## Moves the hero.\n\nvar speed := 1\n", "extends Node2D\n## Runs.\n\nvar speed := 1\n", "extends Node2D\n\nvar speed := 1\n"],
		["# Moves\n\nextends Node2D\n\nvar speed := 1\n", "# Moves\n\nextends Node2D\n## Runs.\n\nvar speed := 1\n", ""],
		["## Moves.\n## Fast.\n\nclass_name FeBetween\nextends Node2D\n\nvar speed := 1\n", "## Runs.\n\nclass_name FeBetween\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\nextends Node2D\n\nvar speed := 1\n"],
		["class_name FeBetween\n## Moves.\n## Fast.\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\n## Runs.\nextends Node2D\n\nvar speed := 1\n", "class_name FeBetween\nextends Node2D\n\nvar speed := 1\n"],
		["extends Node2D\n\n## Moves.\n##\n## Fast.\n\nfunc _ready() -> void:\n\tprint(1)\n", "extends Node2D\n\n## Runs.\n\nfunc _ready() -> void:\n\tprint(1)\n", "extends Node2D\n\nfunc _ready() -> void:\n\tprint(1)\n"],
	]
	# A `##` line right above a member is that member's: no field opens on it and no edit or clearing touches it.
	for member: String in ["## Emitted when hit.\nsignal hit\n", "## Emitted when hit.\n## @ace_hidden\nsignal hit\n", "## The bullet.\nconst B := preload(\"res://icon.svg\")\n",
			"## Starts.\nfunc _ready() -> void:\n\tprint(1)\n", "## An inner.\nclass In:\n\tvar a := 1\n"]:
		cases.append(["extends Node\n\n# Signals\n\n" + member, "extends Node\n## Runs.\n\n# Signals\n\n" + member, "extends Node\n\n# Signals\n\n" + member])
	cases.append(["@abstract\nclass_name FeBetween\nextends Node2D\n\nvar speed := 1\n", "@abstract\nclass_name FeBetween\nextends Node2D\n## Runs.\n\nvar speed := 1\n", ""])
	cases.append(["## Emitted when hit.\nsignal hit\n", "## Runs.\n\n## Emitted when hit.\nsignal hit\n", "## Emitted when hit.\nsignal hit\n"])
	for case: Array in cases:
		var label: String = str(case[0]).c_escape()
		for wanted: String in ["Runs.", ""]:
			if str(case[1 if wanted == "Runs." else 2]).is_empty():
				continue
			var dock: EventSheetEditor = _dock_on("described.gd", case[0])
			var shown: String = EventSheetViewportRowBuilder.new().head_card_description(str(dock._head_actions.head_facts()["description"]))
			rows.append(["the field opens on the words the card shows: %s" % label, dock._head_actions.description_words(), shown])
			dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, shown)
			dock._sheet_io._on_save_requested()
			rows.append(["the same words write nothing: %s" % label, FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), case[0]])
			dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, wanted)
			dock._sheet_io._on_save_requested()
			rows.append(["\"%s\" is written where the description stands: %s" % [wanted, label], FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), case[1 if wanted == "Runs." else 2]])
			rows.append(["and the card shows it: %s" % label, dock._head_actions.description_words(), wanted])
			dock.free()
		# The Sheet Type form opens on every line of it and writes the same place.
		var typed: EventSheetEditor = _dock_on("described.gd", case[0])
		var type_form: EventSheetSheetTypeDialog = typed._sheet_type
		type_form.open()
		var said: String = type_form._sheet_type_description_edit.text
		rows.append(["the Sheet Type form opens on the card's words: %s" % label, " ".join(said.split("\n", false)), typed._head_actions.description_words()])
		for wanted: String in [said, "Runs."]:
			typed._sheet_type_glue.apply_sheet_type_settings(1, typed._current_sheet.custom_class_name, "", "", false, PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray(), "", wanted)
			typed._sheet_io._on_save_requested()
			rows.append(["and writes \"%s\" once: %s" % [wanted.c_escape(), label], FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), case[0 if wanted == said else 1]])
		typed.free()
	# A copy saved as a .tres writes its comments as `#` lines, so its description is its own field.
	var copied: EventSheetEditor = _dock_on("described.gd", "class_name FeBetween\nextends Node2D\n\n## Moves the hero.\n\nvar speed := 1\n")
	copied._sheet_io._save_sheet_to_path(SUPPORT.own_path("described.tres"))
	copied._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, "Runs.")
	copied._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, "Far.")
	rows.append(["a .tres copy takes a description", str(EventSheetCompiler.echo(copied._current_sheet).get("output", "")).contains("extends Node2D\n## Far.\n\nvar speed := 1"), true])
	copied.free()
	# The Behaviour settings and Sheet Type forms open on the same words and write the same row.
	var behaviour: String = "class_name FeSettings\nextends Node\n\n## Moves the hero.\n\n# Mine.\n\nvar host: Node2D = null\n"
	var form_dock: EventSheetEditor = _dock_on("described.gd", behaviour)
	var panel: EventSheetNewAddonPanel = form_dock._new_addon_panel
	panel.open_settings(SUPPORT.own_path("described.gd"))
	rows.append(["the settings form opens on the words", panel._desc_edit.text, "Moves the hero."])
	panel._desc_edit.text = "Runs."
	panel._on_create()
	rows.append(["and writes them where they stand", FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), behaviour.replace("Moves the hero.", "Runs.")])
	form_dock._sheet_type.open()
	rows.append(["the Sheet Type form opens on them", form_dock._sheet_type._sheet_type_description_edit.text, "Runs."])
	form_dock._sheet_type_glue.apply_sheet_type_settings(1, "FeSettings", "", "Node", false, PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray(), "", "Runs.\nFar.")
	form_dock._sheet_io._on_save_requested()
	rows.append(["and writes them there too", FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), behaviour.replace("Moves the hero.", "Runs.\n## Far.")])
	form_dock.free()
	var signalled: String = "class_name FeSettings\nextends Node\n\n# Mine.\n\n## Emitted when hit.\nsignal hit\n\nvar host: Node2D = null\n"
	var signal_dock: EventSheetEditor = _dock_on("described.gd", signalled)
	signal_dock._new_addon_panel.open_settings(SUPPORT.own_path("described.gd"))
	rows.append(["the settings form leaves a signal's comment to the signal", signal_dock._new_addon_panel._desc_edit.text, ""])
	signal_dock._new_addon_panel._desc_edit.text = "Takes hits."
	signal_dock._new_addon_panel._on_create()
	rows.append(["and writes the description beside it", FileAccess.get_file_as_string(SUPPORT.own_path("described.gd")), signalled.replace("extends Node\n", "extends Node\n## Takes hits.\n")])
	signal_dock.free()
	return SUPPORT.pins(P, rows)


# A `## @tutorial`, `## @deprecated` or `## @experimental` line of the description stays in
# the file when a field that does not show it is edited or cleared, and the one-line fields open on the card's words.
static func _a_description_edit_keeps_the_lines_it_does_not_show() -> bool:
	var rows: Array = []
	var link: String = "## @tutorial(Guide): https://example.com\n"
	# [the script with %s where the description goes, a first line, the lines that stay]
	for case: Array in [
		["class_name FeKept\nextends Node2D\n%s\nvar speed := 1.0\n", "## Moves the hero.\n", link],
		["class_name FeKept\nextends Node2D\n%s\nvar speed := 1.0\n", "## Moves the hero.\n", "## @deprecated: Use Other.\n## @experimental\n"],
		["class_name FeKept\nextends Node2D\n%s\nvar speed := 1.0\n", "", link],
		["class_name FeKept\nextends Node2D\n\n%s\nvar speed := 1.0\n", "## Moves the hero.\n", link],
		["class_name FeKept\n\n%s\nextends Node2D\n\nvar speed := 1.0\n", "## Moves the hero.\n", link],
		["%sclass_name FeKept\nextends Node2D\n\nvar speed := 1.0\n", "## Moves the hero.\n", link],
	]:
		var text: String = case[0] % (case[1] + case[2])
		for field: String in ["one line", "form"]:
			for wanted: String in ["Swims far.", ""]:
				var label: String = "%s, \"%s\": %s" % [field, wanted, text.c_escape()]
				var dock: EventSheetEditor = _dock_on("kept.gd", text)
				var card: String = EventSheetViewportRowBuilder.new().head_card_description(dock._head_actions.description_text())
				rows.append(["the field opens on the card's words: %s" % label, dock._head_actions.description_words(), card])
				if field == "one line":
					dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, wanted)
				else:
					# The form shows the whole of a paragraph of its own, so there the words are changed in what it shows.
					var shown: String = dock._head_actions.description_text()
					_apply_form(dock, shown.replace("Moves the hero.", wanted) if shown.contains("@") else wanted)
				dock._sheet_io._on_save_requested()
				rows.append(["the lines below the words stay: %s" % label, FileAccess.get_file_as_string(SUPPORT.own_path("kept.gd")), case[0] % (("" if wanted.is_empty() else "## %s\n" % wanted) + case[2])])
				dock.free()
	# Words that stand below such a line.
	var below: String = "class_name FeKept\nextends Node2D\n%s## Moves the hero.\n\nvar speed := 1.0\n" % link
	for field: String in ["one line", "form"]:
		var under: EventSheetEditor = _dock_on("kept.gd", below)
		if field == "one line":
			under._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, "Swims far.")
		else:
			_apply_form(under, "Swims far.")
		under._sheet_io._on_save_requested()
		rows.append(["words below the link are written: %s" % field, FileAccess.get_file_as_string(SUPPORT.own_path("kept.gd")), below.replace("Moves the hero.", "Swims far.")])
		under.free()
	# The behaviour settings write the words and keep the line.
	var behaviour: String = "class_name FeKept\nextends Node\n\n## Moves the hero.\n%s\nvar host: Node2D = null\n" % link
	var settings: EventSheetEditor = _dock_on("kept.gd", behaviour)
	settings._new_addon_panel.open_settings(SUPPORT.own_path("kept.gd"))
	rows.append(["the settings open on the card's words", settings._new_addon_panel._desc_edit.text, "Moves the hero."])
	settings._new_addon_panel._desc_edit.text = "Runs."
	settings._new_addon_panel._on_create()
	rows.append(["and keep the line below them", FileAccess.get_file_as_string(SUPPORT.own_path("kept.gd")), behaviour.replace("Moves the hero.", "Runs.")])
	settings.free()
	return SUPPORT.pins(P, rows)


# A script with no `extends` line of its own takes its first description above everything it declares: the `extends`
# line of an inner class, or one inside a text, is not the script's.
static func _a_description_without_an_extends_line() -> bool:
	var rows: Array = []
	var inner: String = "\nclass In:\n\textends RefCounted\n\tvar a := 1\n\nvar speed := 1\n"
	var texts: Dictionary = {
		"class_name FeAlone extends Node\n" + inner: "",
		"class_name FeAlone\n" + inner: "",
		inner.trim_prefix("\n"): "\n",
		"class_name FeAlone\n\nconst T := \"\"\"\nextends Node\n\"\"\"\n": "",
	}
	for text: String in texts:
		for field: String in ["one line", "form"]:
			if field == "form" and not text.begins_with("class_name"):
				continue
			var dock: EventSheetEditor = _dock_on("alone.gd", text)
			if field == "one line":
				dock._head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, "Runs.")
			else:
				_apply_form(dock, "Runs.")
			dock._sheet_io._on_save_requested()
			var written: String = FileAccess.get_file_as_string(SUPPORT.own_path("alone.gd"))
			rows.append(["the first description is written once: %s: %s" % [field, text.c_escape()], written, "## Runs.\n" + texts[text] + text])
			dock.free()
			if field == "form":
				continue
			dock = _dock_on("alone.gd", written)
			rows.append(["and is read again: %s: %s" % [field, text.c_escape()], dock._head_actions.description_words(), "Runs."])
			dock.free()
	return SUPPORT.pins(P, rows)


# Shapes of a script's first lines that an edit of the head used to break: [what is done, the script, the file after
# the save]. "ok" presses Apply on the Sheet Type form with nothing changed, "tool" clicks the @tool switch.
static func _the_first_lines_have_one_writer() -> bool:
	var rows: Array = []
	var tail: String = "\nvar speed := 1\n"
	var name: String = EventSheetHeadBands.BAND_NAME
	var base: String = EventSheetHeadBands.BAND_EXTENDS
	var words: String = EventSheetHeadBands.BAND_DESCRIPTION
	var calls: String = "\n\nfunc _ready() -> void:\n\t$HudKit.set_text(\"Score\", \"1\")\n"
	var typed: String = "\n# Nodes this sheet calls, declared once with their type.\n@onready var hud_kit: HudKitBehavior = $HudKit\n" + calls.replace("$HudKit", "hud_kit")
	for case: Array in [
		# The lines that declare the nodes a script calls stay when @tool comes, and a script without them gets none.
		["tool", "extends Control\n" + typed, "@tool\nextends Control\n" + typed],
		["tool", "@tool\nextends Control\n" + typed, "extends Control\n" + typed],
		["tool", "extends Control\n" + calls, "@tool\nextends Control\n" + calls],
		[{base: "Label", EventSheetHeadBands.BAND_TOOL: "true"}, "extends Control\n" + calls, "@tool\nextends Label\n" + typed],
		# class_name and extends on one line.
		[{base: "Node2D"}, "class_name FeOne extends Node\n" + tail, "class_name FeOne extends Node2D\n" + tail],
		[{base: "Node2D"}, "class_name FeOne extends \"res://a b.gd\"  # Mine.\n" + tail, "class_name FeOne extends Node2D  # Mine.\n" + tail],
		[{name: "FeTwo"}, "class_name FeOne extends Node # Mine.\n" + tail, "class_name FeTwo extends Node # Mine.\n" + tail],
		# A region among the first lines.
		[{base: "Node2D"}, "#region Head\nclass_name FeOne\nextends Node\n#endregion\n" + tail, "#region Head\nclass_name FeOne\nextends Node2D\n#endregion\n" + tail],
		[{base: "Node2D"}, "# Mine.\n\n#region Head\nextends Node\n#endregion\n" + tail, "# Mine.\n\n#region Head\nextends Node2D\n#endregion\n" + tail],
		# @abstract and @static_unload.
		[{base: "Node2D"}, "@abstract\nclass_name FeOne\nextends Node\n" + tail, "@abstract\nclass_name FeOne\nextends Node2D\n" + tail],
		[{words: "Runs."}, "@static_unload\nclass_name FeOne\nextends Node\n" + tail, "@static_unload\nclass_name FeOne\nextends Node\n## Runs.\n" + tail],
		[{words: "Runs."}, "## Walks.\n@abstract\nclass_name FeOne\nextends Node\n" + tail, "## Runs.\n@abstract\nclass_name FeOne\nextends Node\n" + tail],
		# Other annotations above the class, with a space or a note in them.
		[{words: "Runs.", base: "Node2D"}, "@warning_ignore_start(\"unused_signal\", \"unused_parameter\")\nclass_name FeOne\nextends Node\n" + tail, "@warning_ignore_start(\"unused_signal\", \"unused_parameter\")\nclass_name FeOne\nextends Node2D\n## Runs.\n" + tail],
		[{words: "Runs."}, "@abstract # Mine.\nclass_name FeOne\nextends Node\n## Walks.\n" + tail, "@abstract # Mine.\nclass_name FeOne\nextends Node\n## Runs.\n" + tail],
		# `##` lines that run on to the first member are the comment of that member.
		[{words: "Runs."}, "extends Node\n## Of speed.\n## @deprecated\nvar speed := 1\n", "extends Node\n## Runs.\n\n## Of speed.\n## @deprecated\nvar speed := 1\n"],
		[{words: "Runs."}, "extends Node\n## @deprecated\nvar speed := 1\n", "extends Node\n## Runs.\n\n## @deprecated\nvar speed := 1\n"],
		# A `##` line without a space after it is words too.
		[{words: ""}, "class_name FeOne\nextends Node\n##Walks.\n" + tail, "class_name FeOne\nextends Node\n" + tail],
		[{words: "Runs."}, "extends Node\n##Walks.\n##Far.\n" + tail, "extends Node\n## Runs.\n## Far.\n" + tail],
		# The @tool switch on a line that holds a note too.
		["tool", "@tool # Yes.\nextends Node\n" + tail, "# Yes.\nextends Node\n" + tail],
		# The Sheet Type form on a script without a class name.
		["ok", "extends Node\n## Walks.\n" + tail, "extends Node\n## Walks.\n" + tail],
		# A description first and a base after it, in one session.
		[{words: "Runs.", base: "Node2D"}, "class_name FeOne\n" + tail, "## Runs.\nclass_name FeOne\nextends Node2D\n" + tail],
	]:
		var dock: EventSheetEditor = _dock_on("first_lines.gd", case[1])
		if case[0] is Dictionary:
			for band: String in case[0]:
				if band == name:
					dock._head_actions.apply_class_rename_to(case[0][band])
				else:
					dock._head_actions.apply_band_value(band, case[0][band])
		elif case[0] == "tool":
			dock._head_actions.toggle_tool_mode()
		else:
			dock._sheet_type.open()
			dock._sheet_type._on_sheet_type_confirmed()
		dock._sheet_io._on_save_requested()
		rows.append(["%s on %s" % [case[0], str(case[1]).c_escape()], FileAccess.get_file_as_string(SUPPORT.own_path("first_lines.gd")), case[2]])
		dock.free()
	return SUPPORT.pins(P, rows) and _what_cannot_be_written_is_left()


# An edit that cannot be shown to change its own line alone is not made: the text the sheet saves, its saved mark
# and its undo steps are what they were, and the status line says where to make the change. Clearing one paragraph
# here would make Godot take the next one for the description, and the base would be a second `extends`.
static func _what_cannot_be_written_is_left() -> bool:
	var rows: Array = []
	for case: Array in [
		[EventSheetHeadBands.BAND_DESCRIPTION, "", "extends Node\n## Walks.\n\n## Runs.\n\nvar speed := 1\n"],
		[EventSheetHeadBands.BAND_DESCRIPTION, "Runs.", "\"\"\"Old.\"\"\"\nextends Node\n## Walks.\n\nvar speed := 1\n"],
		[EventSheetHeadBands.BAND_EXTENDS, "Node2D", "class_name FeOne\n\nconst TEXT := \"\"\"\nextends Node\n\"\"\"\n"],
	]:
		var dock: EventSheetEditor = _dock_on("not_written.gd", case[2])
		var steps: EventSheetEditorTest.FakeEditorUndoRedoManager = EventSheetEditorTest.FakeEditorUndoRedoManager.new()
		dock.set_undo_redo_manager(steps)
		dock._dirty = false
		dock._head_actions.apply_band_value(case[0], case[1])
		rows.append(["%s '%s' on %s is not written" % [case[0], case[1], str(case[2]).c_escape()],
			[str(EventSheetCompiler.echo(dock._current_sheet).get("output", "")), dock._dirty, steps.has_undo(),
				dock._status_label.text.contains("edit the line in the script")],
			[case[2], false, false, true]])
		dock.free()
	return SUPPORT.pins(P, rows)


# Presses Apply on the Sheet Type form of a named class with `words` in its description.
static func _apply_form(dock: EventSheetEditor, words: String) -> void:
	dock._sheet_type_glue.apply_sheet_type_settings(1, dock._current_sheet.custom_class_name, "", "", false, PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray(), "", words)


static func _dock_on(file_name: String, text: String) -> EventSheetEditor:
	var path: String = SUPPORT.own_path(file_name)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var dock: EventSheetEditor = EventSheetEditor.new()
	dock._load_sheet_from_path(path)
	dock._preview_glue._on_preview_edit_requested()
	return dock


# [text, on] of every comment row the canvas draws for `sheet`, top to bottom.
# A note the file keeps between its last handler and its functions is drawn there, and one under the last
# function is drawn under it.
static func _a_note_between_the_events_and_the_functions() -> bool:
	var events: String = "extends Node\n\nvar score: int = 0\n\n\nfunc _process(_delta: float) -> void:\n\tscore += 1\n\n\n"
	var function: String = "func jump() -> void:\n\tscore = 7\n"
	var rows: Array = []
	for wanted: String in ["OnProcess, A note., jump", "OnProcess, jump, A note."]:
		var source: String = events + ("# A note.\n\n\n" + function if wanted.ends_with("jump") else function + "\n# A note.\n")
		var sheet: EventSheetResource = SUPPORT.reopen(source, true, SUPPORT.own_path("between.gd"))
		sheet.external_source_path = SUPPORT.own_path("between.gd")
		var view: EventSheetViewport = EventSheetViewport.new()
		view.set_ace_registry(EventSheetACERegistry.new())
		view.set_sheet(sheet)
		var order: PackedStringArray = PackedStringArray()
		for entry: Dictionary in view.get_flat_rows():
			var drawn: Resource = (entry["row"] as EventRowData).source_resource
			var said: String = (drawn as CommentRow).text if drawn is CommentRow else (drawn as EventRow).trigger_id if drawn is EventRow \
				else (drawn as EventFunction).function_name if drawn is EventFunction else ""
			if not said.is_empty() and not order.has(said):
				order.append(said)
		view.free()
		rows.append(["a note is drawn where the file has it: %s" % wanted, ", ".join(order), wanted])
	return SUPPORT.pins(P, rows)


static func _drawn_notes(sheet: EventSheetResource) -> Array:
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.set_sheet(sheet)
	var notes: Array = []
	for entry: Dictionary in view.get_flat_rows():
		var row: EventRowData = entry.get("row")
		if row != null and row.source_resource is CommentRow:
			var note: CommentRow = row.source_resource as CommentRow
			notes.append([note.text, note.enabled])
	view.free()
	return notes


static func _comment(words: String) -> CommentRow:
	var note: CommentRow = CommentRow.new()
	note.text = words
	return note


static func _action(code: String) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "Print"
	action.codegen_template = "print({value})"
	action.params = {"value": code.trim_prefix("print(").trim_suffix(")")}
	return action


static func _event(trigger: String, code: String) -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = trigger
	event.actions.append(_action(code))
	return event
