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
	}
	for case_name: String in cases:
		for below: String in ["nothing", "a function", "an event"]:
			var sheet: EventSheetResource = EventSheetResource.new()
			sheet.host_class = "Node"
			for wanted: Array in cases[case_name]:
				var note: CommentRow = _comment(wanted[0])
				note.enabled = wanted[1]
				sheet.events.append(note)
			if below == "a function":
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
			if below != "nothing" and case_name == "a note with an empty line":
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
	rows.append(["and the head still says it as the class's description", str(EventSheetHeadBands.facts(read, "extends Node")["description"]), "The class."])
	rows.append(["and the hand-written file writes back byte for byte", SUPPORT.reemit(by_hand, SUPPORT.own_path("by_hand_again.gd")), by_hand])
	return SUPPORT.pins(P, rows)


# [text, on] of every comment row the canvas draws for `sheet`, top to bottom.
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
