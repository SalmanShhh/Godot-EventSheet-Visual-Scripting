# EventForge - Shareable snippets (system-clipboard text, cross-project paste)
#
# Rows serialize to portable versioned text (no script paths/UIDs) and paste back into a
# different sheet/editor: structure and params survive, pasted events get fresh UIDs, and
# sheet variables the snippet references are auto-created (never overwritten). Tests drive
# serialize/deserialize and the dock's _paste_snippet_text directly so no OS clipboard is
# needed (headless-safe).
@tool
class_name SnippetShareTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


class NoopUndoManager:
	extends RefCounted
	func create_action(_a = null) -> void: pass
	func add_do_method(_a = null, _b = null, _c = null, _d = null, _e = null) -> void: pass
	func add_undo_method(_a = null, _b = null, _c = null, _d = null, _e = null) -> void: pass
	func commit_action() -> void: pass
	func has_undo() -> bool: return false
	func has_redo() -> bool: return false
	func undo() -> void: pass
	func redo() -> void: pass
	func clear_history() -> void: pass


static func run() -> bool:
	var all_passed: bool = true

	# Source sheet: a group holding an event (trigger + condition + addon-style action with
	# a baked codegen template + in-flow GDScript), plus a standalone comment.
	var source_sheet: EventSheetResource = EventSheetResource.new()
	source_sheet.variables = {"health": {"type": "int", "default": 100, "exported": true}}
	var group: EventGroup = EventGroup.new()
	group.group_name = "Combat"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnProcess"
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = "Always"
	event.conditions.append(condition)
	var action: ACEAction = ACEAction.new()
	action.provider_id = "DemoHealthAddon"
	action.ace_id = "method:heal"
	action.params = {"amount": 5}
	action.codegen_template = "health += {amount}"
	event.actions.append(action)
	var inline_block: RawCodeRow = RawCodeRow.new()
	inline_block.code = "print(health)"
	event.actions.append(inline_block)
	group.events.append(event)
	source_sheet.events.append(group)
	var comment: CommentRow = CommentRow.new()
	comment.text = "shared wisdom"
	source_sheet.events.append(comment)
	var original_uid: String = event.event_uid

	# Serialize → portable text with markers; addon provider listed as a dependency.
	var snippet_text: String = EventSheetSnippet.serialize_rows([group, comment], source_sheet)
	all_passed = _check("snippet text carries the v1 marker", EventSheetSnippet.is_snippet_text(snippet_text), true) and all_passed
	all_passed = _check("plain text is not mistaken for a snippet", EventSheetSnippet.is_snippet_text("hello"), false) and all_passed
	var parsed: Dictionary = EventSheetSnippet.deserialize(snippet_text)
	all_passed = _check("snippet lists its addon providers", (parsed.get("providers", []) as Array).has("DemoHealthAddon"), true) and all_passed
	all_passed = _check("snippet carries the referenced variable", (parsed.get("required_variables", {}) as Dictionary).has("health"), true) and all_passed

	# Paste into a DIFFERENT, empty sheet via the dock path.
	var editor: EventSheetEditor = EventSheetEditor.new()
	var target_sheet: EventSheetResource = EventSheetResource.new()
	editor.setup(target_sheet)
	editor.set_undo_redo_manager(NoopUndoManager.new())
	all_passed = _check("garbage text falls through to the internal clipboard", editor._paste_snippet_text("not a snippet"), false) and all_passed
	all_passed = _check("snippet text pastes", editor._paste_snippet_text(snippet_text), true) and all_passed
	all_passed = _check("both rows arrived", target_sheet.events.size(), 2) and all_passed
	var pasted_group: EventGroup = target_sheet.events[0] as EventGroup
	all_passed = _check("group structure survives", pasted_group != null and pasted_group.group_name == "Combat", true) and all_passed
	var pasted_event: EventRow = (pasted_group.events[0] if pasted_group != null and not pasted_group.events.is_empty() else null) as EventRow
	all_passed = _check("event structure survives", pasted_event != null and pasted_event.trigger_id == "OnProcess" and pasted_event.conditions.size() == 1, true) and all_passed
	if pasted_event != null:
		all_passed = _check("pasted event gets a fresh UID",
			not pasted_event.event_uid.is_empty() and pasted_event.event_uid != original_uid, true) and all_passed
		var pasted_action: ACEAction = pasted_event.actions[0] as ACEAction
		all_passed = _check("params survive the round-trip", pasted_action != null and int(pasted_action.params.get("amount", 0)) == 5, true) and all_passed
		all_passed = _check("baked codegen template survives (compiles without the addon)",
			EventSheetActionCodegen.generate_action(pasted_action) if pasted_action != null else "", "health += 5") and all_passed
		all_passed = _check("in-flow GDScript survives",
			pasted_event.actions.size() == 2 and pasted_event.actions[1] is RawCodeRow and (pasted_event.actions[1] as RawCodeRow).code == "print(health)", true) and all_passed
	all_passed = _check("missing referenced variable was auto-created",
		target_sheet.variables.has("health") and int((target_sheet.variables["health"] as Dictionary).get("default", 0)) == 100, true) and all_passed

	# Existing variables are never overwritten by a paste.
	var second_editor: EventSheetEditor = EventSheetEditor.new()
	var guarded_sheet: EventSheetResource = EventSheetResource.new()
	guarded_sheet.variables = {"health": {"type": "int", "default": 1, "exported": false}}
	second_editor.setup(guarded_sheet)
	second_editor.set_undo_redo_manager(NoopUndoManager.new())
	second_editor._paste_snippet_text(snippet_text)
	all_passed = _check("existing variable is not overwritten",
		int((guarded_sheet.variables["health"] as Dictionary).get("default", 0)), 1) and all_passed
	second_editor.free()

	# Copy collector: selecting a group (which cascades to its children) serializes only the
	# top-most row - children travel inside the parent. (Refresh first: the Noop undo manager
	# used in tests skips the snapshot-restore that refreshes the viewport in the editor.)
	editor._refresh_after_edit()
	var viewport: EventSheetViewport = editor.get_viewport_control()
	var group_index: int = -1
	var flat: Array[Dictionary] = viewport.get_flat_rows()
	for i in range(flat.size()):
		var row_data: EventRowData = flat[i].get("row")
		if row_data != null and row_data.source_resource == pasted_group:
			group_index = i
	viewport._select_from_click(group_index, -1, false)
	var top_level: Array = editor._top_level_selected_resources()
	all_passed = _check("cascade selection serializes only the top-most row",
		top_level.size() == 1 and top_level[0] == pasted_group, true) and all_passed
	editor.free()
	all_passed = _signal_events_keep_their_signal() and all_passed
	all_passed = _copies_have_names_of_their_own() and all_passed
	all_passed = _every_field_travels() and all_passed
	all_passed = _events_of_real_scripts_travel() and all_passed
	all_passed = _loops_and_matches_are_cut_and_pasted() and all_passed
	all_passed = _older_texts_still_paste() and all_passed
	all_passed = _what_cannot_travel_is_refused() and all_passed
	all_passed = _no_text_runs_a_script() and all_passed
	return all_passed


## A signal event copied, or cut, and pasted runs on the same signal of the same node, written the way its file
## wrote it. Put where no signal would run it, or beside a handler of the same name, it is refused with no undo step.
static func _signal_events_keep_their_signal() -> bool:
	const WIRED := "extends Control\n\nsignal hit(amount: int)\n\nvar button := Button.new()\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t%s\n\n\n%s\n\tscore += 1\n\n\nfunc _process(delta: float) -> void:\n\tif score > 4:\n\t\tscore = 2\n"
	const LAMBDA := "extends Control\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t$Play.pressed.connect(func() -> void: score += 1)\n\n\nfunc _process(delta: float) -> void:\n\tif score > 4:\n\t\tscore = 2\n"
	var rows: Array = []
	var sources: Dictionary = {
		"a node's signal": WIRED % ["$Play.pressed.connect(_on_play_pressed)", "func _on_play_pressed() -> void:"],
		"a handler with a name and a value of its own": WIRED % ["$Area.body_entered.connect(_hit_by)", "func _hit_by(who: Node2D) -> void:"],
		"a connect that runs once": WIRED % ["$Play.pressed.connect(_on_play_pressed, CONNECT_ONE_SHOT)", "func _on_play_pressed() -> void:"],
		"a variable's signal": WIRED % ["button.pressed.connect(_on_button_pressed)", "func _on_button_pressed() -> void:"],
		"the script's own signal": WIRED % ["hit.connect(_on_hit)", "func _on_hit(amount: int) -> void:"],
		"a connect holding its rows": LAMBDA,
	}
	for label: String in sources:
		var source: String = sources[label]
		var editor: EventSheetEditor = _editor_on(source)
		_select_event(editor, true)
		editor._clipboard_glue._on_copy_requested()
		editor._on_paste_requested()
		var pasted: String = _text(editor)
		rows.append(["%s: the copy runs beside the first, in one handler" % label,
			[pasted.count(".connect("), pasted.count("\nfunc "), pasted.count("score += 1")], [1, source.count("\nfunc "), 2]])
		editor.free()
		editor = _editor_on(source)
		_select_event(editor, true)
		editor._cut_selected_rows()
		_select_event(editor, false)
		editor._on_paste_requested()
		editor._sheet_io._on_save_requested()
		var saved: String = FileAccess.get_file_as_string(editor._current_sheet.external_source_path)
		rows.append(["%s: cut, pasted and saved it writes the functions it wrote" % label,
			saved.substr(saved.find("func _ready")), source.substr(source.find("func _ready"))])
		var cut: Dictionary = editor._clipboard_glue._clipboard.duplicate()
		editor.free()
		if label.begins_with("a node"):
			# Another sheet connects it to the node of that name; one whose handler has the name already refuses it.
			editor = _editor_on("extends Control\n\n\nfunc _process(delta: float) -> void:\n\tprint(delta)\n")
			editor._clipboard_glue._clipboard = cut
			editor._on_paste_requested()
			rows.append(["pasted into another sheet it is connected there", _text(editor).contains("\t$Play.pressed.connect(_on_play_pressed)\n"), true])
			editor.free()
			var taken: String = source.replace("$Play", "$Stop")
			editor = _editor_on(taken)
			editor._clipboard_glue._clipboard = cut
			editor._on_paste_requested()
			rows.append(["beside a handler of that name for another node: refused", [_text(editor), editor._status_label.tooltip_text.begins_with("_on_play_pressed is already")], [taken, true]])
			editor.free()
	# A connect line names a variable, or a signal the script declares: a sheet without it would not load.
	for label: String in ["a variable's signal", "the script's own signal"]:
		var name: String = "button" if label.begins_with("a variable") else "hit"
		var from: EventSheetEditor = _editor_on(sources[label])
		_select_event(from, true)
		from._clipboard_glue._on_copy_requested()
		var bare: String = "extends Control\n\nvar score: int = 0\n\n\nfunc _process(delta: float) -> void:\n\tprint(delta)\n"
		var into: EventSheetEditor = _editor_on(bare)
		into._clipboard_glue._clipboard = from._clipboard_glue._clipboard
		into._on_paste_requested()
		rows.append(["%s: a sheet without it refuses the paste" % label, [_text(into), into._status_label.tooltip_text],
			[bare, "Nothing pasted: the event listens to %s, which this sheet does not have. Add it first, then paste again." % name]])
		from.free()
		into.free()
	var words: String = "An event that runs on a signal cannot go under another event or into a function: the signal would no longer run it."
	var two: String = sources["a node's signal"].replace("\tscore += 1\n", "\tif score > 1:\n\t\tscore += 1\n\tif score > 2:\n\t\tscore += 2\n")
	var dock: EventSheetEditor = _editor_on(two)
	var view: EventSheetViewport = dock._active_view()
	_select_event(dock, true)
	dock._on_row_drop_requested(view.get_selected_row_data(), view._row_at(_event_row(dock, false)), "inside")
	rows.append(["dragged under another event: refused", [dock._status_label.tooltip_text, _text(dock)], [words, two]])
	_select_event(dock, false)
	dock._row_edit_ops._indent_selected_event()
	rows.append(["an event of every frame goes under a signal event as before", _text(dock).contains("\t\tif score > 4:"), true])
	dock._on_undo_requested()
	rows.append(["one undo takes that back, the refused move left no step", _text(dock), two])
	_select_event(dock, true, 1)
	dock._row_edit_ops._indent_selected_event()
	rows.append(["an event of the same signal goes under the first", _text(dock).contains("\t\tif score > 2:\n\t\t\tscore += 2"), true])
	dock.free()
	return SUPPORT.pins("snippet_share_test", rows)


## A variable an event declares stands twice in the function its copy joins. The copy's takes a free name, in the
## copy alone and never in a text; where that cannot be done the copy is refused and the sheet is as it was.
static func _copies_have_names_of_their_own() -> bool:
	const HEAD := "extends Control\n\nvar score: int = 0\n\n\n"
	const PRESSED := HEAD + "func _ready() -> void:\n\t$Play.pressed.connect(_on_play_pressed)\n\n\nfunc _on_play_pressed() -> void:\n"
	const BODY := "\tvar k := 1\n\tscore += k\n\tprint(\"k\", k)\n"
	const COPY := "\tvar k2 := 1\n\tscore += k2\n\tprint(\"k\", k2)\n"
	const MADE := "\tvar coin = load(\"res://coin.tscn\").instantiate()\n\tadd_child(coin)\n\tcoin.name = \"coin\"\n"
	var rows: Array = []
	# What stands before the event's lines, those lines, and what the copy writes.
	var sources: Dictionary = {
		"a signal's handler": [PRESSED, BODY, COPY],
		"an object that is made": [PRESSED, MADE, MADE.replace("coin.name", "coin2.name").replace("var coin ", "var coin2 ").replace("(coin)", "(coin2)")],
		"_ready": [HEAD + "func _ready() -> void:\n", BODY, COPY],
		"_process": [HEAD + "func _process(delta: float) -> void:\n", BODY, COPY],
		"_physics_process": [HEAD + "func _physics_process(delta: float) -> void:\n", BODY, COPY],
		"_input": [HEAD + "func _input(event: InputEvent) -> void:\n", BODY, COPY],
		"a block of its own keeps its name": [PRESSED, "\tif score > 1:\n\t\tvar k := 1\n\t\tscore += k\n", "\tif score > 1:\n\t\tvar k := 1\n\t\tscore += k\n"],
	}
	for label: String in sources:
		var parts: Array = sources[label]
		var signal_event: bool = parts[0] == PRESSED
		var editor: EventSheetEditor = _editor_on(parts[0] + parts[1])
		_select_event(editor, signal_event)
		editor._clipboard_glue._on_copy_requested()
		editor._on_paste_requested()
		rows.append(["%s: pasted" % label, _text(editor), parts[0] + parts[1] + parts[2]])
		editor._on_undo_requested()
		rows.append(["%s: one undo takes the paste back" % label, _text(editor), parts[0] + parts[1]])
		_select_event(editor, signal_event)
		editor._add_rows.on_duplicate_requested()
		rows.append(["%s: duplicated" % label, _text(editor), parts[0] + parts[1] + parts[2]])
		if parts[1] == BODY:
			_select_event(editor, signal_event)
			editor._on_paste_requested()
			rows.append(["%s: a third event has a third name" % label, [_text(editor).count("\tvar k := 1\n"), _text(editor).count("\tvar k2 := 1\n"), _text(editor).count("\tvar k3 := 1\n")], [1, 1, 1]])
			_select_event(editor, signal_event)
			editor._row_edit_ops._bulk_duplicate_rows([editor._active_view().get_selected_context()["source_resource"]])
			_select_event(editor, signal_event)
			var row: EventRowData = editor._active_view().get_selected_row_data()
			var onto: EventRowData = editor._active_view().get_flat_rows().map(func(line: Dictionary) -> EventRowData: return line["row"]).filter(
				func(line: EventRowData) -> bool: return line.source_resource is EventRow and line.source_resource != row.source_resource)[0]
			editor._on_row_drop_requested(row, onto, "after", true)
			rows.append(["%s: so have one duplicated with the selection and one dragged with Ctrl" % label,
				[_text(editor).count("\tvar k4 := 1\n"), _text(editor).count("\tvar k5 := 1\n"), _text(editor).count("\tprint(\"k\", k5)\n")], [1, 1, 1]])
		editor.free()
	# Two events that share the variable are pasted together, and the second says the name the first was given.
	var pair: String = "\tvar k := 1\n\tif score > 1:\n\t\tscore += k\n"
	var both: EventSheetEditor = _editor_on(PRESSED + pair)
	var events: Array = both._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow)
	var text: String = EventSheetSnippet.serialize_rows(events, both._current_sheet)
	_select_event(both, true)
	both._paste_snippet_text(text)
	rows.append(["two events that share it, pasted between them: both say the new name", _text(both),
		PRESSED + pair.replace("\tif", pair.replace(" k", " k2") + "\tif")])
	both.free()
	# An action whose own lines declare names made from the one it is given.
	var spawning: EventSheetEditor = _editor_on(PRESSED + BODY)
	var spawn: ACEAction = ACEAction.new()
	spawn.provider_id = "Core"
	spawn.ace_id = "SetLocalVar"
	spawn.codegen_template = "var {name}_scene = {scene}\nvar {name} = {name}_scene.instantiate()\nadd_child({name})"
	spawn.params = {"name": "coin", "scene": "load(\"res://coin.tscn\")"}
	var maker: EventRow = spawning._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow)[0]
	maker.actions.assign([spawn])
	spawning._refresh_after_edit()
	_select_event(spawning, true)
	spawning._add_rows.on_duplicate_requested()
	rows.append(["an action that declares two names", _text(spawning).get_slice("_pressed() -> void:\n", 1),
		"\tvar coin_scene = load(\"res://coin.tscn\")\n\tvar coin = coin_scene.instantiate()\n\tadd_child(coin)\n"
		+ "\tvar coin2_scene = load(\"res://coin.tscn\")\n\tvar coin2 = coin2_scene.instantiate()\n\tadd_child(coin2)\n"])
	spawning.free()
	# Two copies that both declare it: each has a name of its own.
	var stop: String = "\tvar k := 1\n\t$Play.visible = k > 0\n"
	var several: EventSheetEditor = _editor_on(HEAD + "func _process(delta: float) -> void:\n" + stop)
	several._on_duplicate_events_confirmed("Stop, Back", "Play")
	rows.append(["duplicated for two objects at once", _text(several), HEAD + "func _process(delta: float) -> void:\n" + stop
		+ stop.replace("$Play", "$Stop").replace("k ", "k3 ") + stop.replace("$Play", "$Back").replace("k ", "k2 ")])
	several.free()
	# What cannot be renamed for certain: a block of code, and a value that reads the script's variable of that name.
	for body: String in ["\tvar k := 1\n\tfor i in 3:  # words\n\t\tk += i\n", "\tvar score := score * 2\n\tprint(score)\n"]:
		var refused: EventSheetEditor = _editor_on(PRESSED + body)
		var held: Array = refused._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow)
		_select_event(refused, true)
		refused._paste_snippet_text(EventSheetSnippet.serialize_rows(held, refused._current_sheet))
		var name: String = "k" if body.contains("k") else "score"
		rows.append(["%s: refused, and the sheet is as it was" % name, [_text(refused), refused._status_label.tooltip_text], [PRESSED + body,
			"Nothing added: %s is already a variable where the copy would run, and the copy uses it in a way that cannot be renamed for you. Rename one of them first, then try again." % name]])
		refused.free()
	# A paste into a file that cannot be edited leaves no check behind for the edit after it. One an edit sets while it runs counts.
	for lock: Array in [["conflict_marker_lines", PackedInt32Array([3]), PackedInt32Array()], ["foreign_text", true, false]]:
		var locked: EventSheetEditor = _editor_on(PRESSED + BODY)
		var copied: String = EventSheetSnippet.serialize_rows(locked._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow), locked._current_sheet)
		locked._current_sheet.set(lock[0], lock[1])
		var refusals: Array = []
		for asks: Callable in [func() -> void: locked._paste_snippet_text(copied), func() -> void:
			locked._next_edit_check = func(_before: EventSheetResource) -> String: return "a paste's reason"
			locked._perform_undoable_sheet_edit("Paste", func() -> bool: return true)]:
			asks.call()
			refusals.append(locked._next_edit_check.is_valid())
		locked._current_sheet.set(lock[0], lock[2])
		rows.append(["%s: the paste is refused and leaves no check" % lock[0], [_text(locked), refusals], [PRESSED + BODY, [false, false]]])
		var note: Callable = func() -> bool:
			locked._current_sheet.events.append(CommentRow.new())
			return true
		rows.append(["%s: the next edit lands" % lock[0], [locked._perform_undoable_sheet_edit("Edit", note), locked._last_edit_refused], [true, false]])
		rows.append(["%s: a check set by the edit itself refuses it" % lock[0], [locked._perform_undoable_sheet_edit("Edit", func() -> bool:
			locked._next_edit_check = func(_before: EventSheetResource) -> String: return "its own reason"
			return note.call()), locked._status_label.tooltip_text], [false, "its own reason"]])
		locked.free()
	# The same lines copied from a script as text: the reason stays on the status line.
	var typed: String = "func _process(delta: float) -> void:\n\tvar k := 1\n\tfor i in 3:  # words\n\t\tk += i\n"
	var from_text: EventSheetEditor = _editor_on(HEAD + typed)
	_select_event(from_text, false)
	from_text._clipboard_glue._clipboard = {"text": typed}
	from_text._on_paste_requested()
	rows.append(["refused as pasted GDScript too, for the same reason", [_text(from_text), from_text._status_label.tooltip_text.begins_with("Nothing added: k is")], [HEAD + typed, true]])
	from_text.free()
	# A signal event that brings the variable it listens to, beside a copy that needs a new name.
	var bringing: EventSheetEditor = _editor_on("extends Control\n\nvar button: Button = null\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\tbutton.pressed.connect(_on_button_pressed)\n\n\nfunc _on_button_pressed() -> void:\n\tscore += 5\n\n\nfunc _process(delta: float) -> void:\n" + BODY)
	var brought: String = EventSheetSnippet.serialize_rows(bringing._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow), bringing._current_sheet)
	bringing.free()
	bringing = _editor_on(HEAD + "func _process(delta: float) -> void:\n" + BODY)
	_select_event(bringing, false)
	bringing._paste_snippet_text(brought)
	rows.append(["pasted with the variable it listens to, beside a name that is taken", [_text(bringing).contains("var button: Button = null\n"), _text(bringing).contains(BODY + COPY), _text(bringing).contains("button.pressed.connect(")], [true, true, true]])
	bringing.free()
	return SUPPORT.pins("snippet_share_test", rows)


## Every stored field of every class a sheet's rows are made of, each at a value that is not its default, comes back
## from the text. The classes are read from their folder and the fields from the classes, so one added later is here.
static func _every_field_travels() -> bool:
	var rows: Array = []
	var classes: Dictionary = _row_classes()
	for kind: String in ["EventRow", "EventGroup"]:
		var made: Resource = _filled(kind, classes, 0)
		var parsed: Array = EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows([made], null)).get("rows", [])
		var before: PackedStringArray = PackedStringArray()
		var after: PackedStringArray = PackedStringArray()
		_describe(made, kind, before)
		if parsed.size() == 1:
			_describe(parsed[0], kind, after)
		var held: Dictionary = {}
		for line: String in after:
			held[line] = true
		rows.append(["%s: fields that do not come back" % kind, Array(before).filter(func(line: String) -> bool: return not held.has(line)).slice(0, 12), []])
		rows.append(["%s: as many as there were" % kind, after.size(), before.size()])
		for part: String in classes:
			rows.append(["%s holds a %s" % [kind, part], part == "EventRow" or Array(before).any(func(line: String) -> bool: return line.contains("<%s>" % part)), true])
	return SUPPORT.pins("snippet_share_test", rows)


## Class name to script, for every resource class in the folder of a sheet's rows. The three left out are no part of a
## sheet: what an action is offered from, a shared file of rows, and a moment kept in a file of its own.
static func _row_classes() -> Dictionary:
	const FOLDER := "res://addons/eventforge/resources"
	var found: Dictionary = {}
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "gd":
			var script: GDScript = load(FOLDER.path_join(file))
			var kind: String = str(script.get_global_name())
			if script.get_instance_base_type() == &"Resource" and not kind in ["ACEDescriptor", "EventGroupResource", "MomentFile"]:
				found[kind] = script
	return found


static func _filled(kind: String, classes: Dictionary, depth: int) -> Resource:
	var row: Resource = (classes[kind] as GDScript).new()
	row.set_meta("__source_kept_note", ["kept", 2])
	for property: Dictionary in row.get_property_list():
		var name: String = property["name"]
		if not int(property["usage"]) & PROPERTY_USAGE_STORAGE or name == "script" or name.begins_with("resource_") or name.begins_with("metadata/"):
			continue
		var usual: Variant = row.get(name)
		match int(property["type"]):
			TYPE_BOOL: row.set(name, not usual)
			TYPE_INT: row.set(name, int(usual) + 1)
			TYPE_FLOAT: row.set(name, float(usual) + 1.5)
			TYPE_STRING: row.set(name, "\"%s\"\n\\ here" % name)
			TYPE_NODE_PATH: row.set(name, NodePath("A/B:c"))
			TYPE_COLOR: row.set(name, Color(0.25, 0.5, 0.75, 1.0))
			TYPE_PACKED_STRING_ARRAY: row.set(name, PackedStringArray([name, "two"]))
			TYPE_DICTIONARY: row.set(name, {"key": [1, 2.5, Vector2(1, 2)], 3: {"in": &"side"}})
			TYPE_NIL: row.set(name, Vector3(1, 2, 3))
			TYPE_OBJECT:
				var of: String = "ACEAction" if str(property["class_name"]) == "Resource" else str(property["class_name"])
				if classes.has(of) and depth < 3:
					row.set(name, _filled(of, classes, depth + 1))
			TYPE_ARRAY:
				var list: Array = usual
				if list.get_typed_script() != null:
					list.append(_filled(str((list.get_typed_script() as Script).get_global_name()), classes, depth + 1))
				elif list.get_typed_builtin() == TYPE_STRING:
					list.append(name)
				elif list.get_typed_builtin() == TYPE_OBJECT or name == "events":
					# At the top one of each class there is, and further in just enough to see that the list travels.
					for of: String in (["EventFunction"] if name == "functions" else classes.keys() if depth == 0 else ["CommentRow", "EventRow"] if depth == 1 else ["CommentRow"]):
						if name == "functions" or not of in ["ACECondition", "ACEParam", "PickFilter", "MatchCase", "TimelineStep", "EventSheetResource", "EventFunction"]:
							list.append(_filled(of, classes, depth + 1))
				else:
					list.append(name)
			_:
				row.set(name, null)
	return row


## Every stored value of a row as one line each, the ids a copy has of its own left out.
static func _describe(value: Variant, at: String, lines: PackedStringArray) -> void:
	if value is Array:
		for index: int in (value as Array).size():
			_describe(value[index], "%s[%d]" % [at, index], lines)
		lines.append("%s holds %d" % [at, (value as Array).size()])
	elif value is Resource and (value as Resource).get_script() != null:
		var here: String = "%s<%s>" % [at, ((value as Resource).get_script() as Script).get_global_name()]
		for property: Dictionary in (value as Resource).get_property_list():
			var name: String = property["name"]
			if int(property["usage"]) & PROPERTY_USAGE_STORAGE and not name in ["script", "event_uid", "group_uid"] and not name.begins_with("resource_"):
				_describe((value as Resource).get(name), "%s.%s" % [here, name], lines)
	else:
		lines.append("%s = %s" % [at, var_to_str(value)])


## Each event of a few shipped scripts, copied as text and pasted into the same sheet emptied of its events, writes
## what the event itself writes there. The events in functions go through the text all at once.
static func _events_of_real_scripts_travel() -> bool:
	var rows: Array = []
	for path: String in ["res://demo/showcase/quest_fsm/quest_fsm.gd", "res://demo/showcase/starfall/starfall.gd",
			"res://demo/showcase/swarm/swarm.gd", "res://eventsheet_addons/health/health_behavior.gd",
			"res://eventsheet_addons/loot_table/loot_table_addon.gd", "res://eventsheet_addons/spring/spring_behavior.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
		var emptied: EventSheetResource = SUPPORT.reopen(source, true, path)
		emptied.events.assign(emptied.events.filter(func(row: Resource) -> bool: return not (row is EventRow or row is EventGroup)))
		var differ: Array = []
		var count: int = 0
		for row: Resource in sheet.events:
			if not (row is EventRow or row is EventGroup):
				continue
			count += 1
			var texts: Array = []
			var pasted_row: Resource = (EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows([row], sheet)).get("rows", [null]) as Array)[0]
			for standing: Resource in [pasted_row, row]:
				var held: EventSheetResource = emptied.duplicate(true)
				EventForgeRowPlace.append(held, standing)
				texts.append(RegEx.create_from_string("(__[a-z_]+_)[0-9a-f]{8}\\b").sub(str(EventSheetCompiler.echo(held).get("output", "")), "$1ID", true))
			if texts[0] != texts[1]:
				differ.append(row.get("trigger_id"))
		rows.append(["%s: of its events, these are not what was copied" % path.get_file(), differ, []])
		var before: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
		for function: Resource in sheet.functions:
			var body: Array = (function as EventFunction).events
			var pasted: Array = EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows(body, null)).get("rows", [])
			count += body.size()
			body.assign(pasted if pasted.size() == body.size() else [])
		rows.append(["%s: its functions, their rows read back from text" % path.get_file(), _first_difference(before, str(EventSheetCompiler.echo(sheet).get("output", ""))), []])
		rows.append(["%s: has events" % path.get_file(), count > 0, true])
	return SUPPORT.pins("snippet_share_test", rows)


## The first line that two texts do not share, as [the one, the other].
static func _first_difference(one: String, other: String) -> Array:
	var lines: PackedStringArray = one.split("\n")
	var others: PackedStringArray = other.split("\n")
	for index: int in maxi(lines.size(), others.size()):
		var pair: Array = [lines[index] if index < lines.size() else null, others[index] if index < others.size() else null]
		if pair[0] != pair[1]:
			return pair
	return []


## An event with a loop, a match, a With node or a breakpoint: cut and pasted it is the event it was.
static func _loops_and_matches_are_cut_and_pasted() -> bool:
	const HEAD := "extends Node2D\n\nvar score: int = 0\nvar mode: int = 0\n\n\nfunc _process(delta: float) -> void:\n"
	var rows: Array = []
	var bodies: Dictionary = {
		"for": "\tfor i in range(3):\n\t\tscore += i\n",
		"while": "\twhile score < 10:\n\t\tscore += 1\n",
		"for each": "\tfor enemy in get_tree().get_nodes_in_group(\"enemies\"):\n\t\tif enemy.visible:\n\t\t\tenemy.queue_free()\n",
		"match": "\tif score > 1:\n\t\tmatch mode:\n\t\t\t0:\n\t\t\t\tscore = 1\n\t\t\t_:\n\t\t\t\tscore = 2\n",
		"notes": "\tif score > 1:\n\t\t# a note\n\t\tscore = 1\n\t\tvar kept := 2  # kept\n\t\tscore = kept\n",
	}
	for label: String in bodies:
		var source: String = HEAD + bodies[label]
		var editor: EventSheetEditor = _editor_on(source)
		_select_event(editor, false)
		editor._cut_selected_rows()
		rows.append(["%s: cut" % label, _text(editor).contains(bodies[label]), false])
		editor._on_paste_requested()
		rows.append(["%s: cut and pasted" % label, _text(editor), source])
		var held: Dictionary = editor._clipboard_glue._clipboard
		editor.free()
		editor = _editor_on("extends Node2D\n\nvar score: int = 0\nvar mode: int = 0\n")
		editor._clipboard_glue._clipboard = held
		editor._on_paste_requested()
		rows.append(["%s: pasted into another sheet" % label, _text(editor), source])
		editor.free()
	var with_node: EventRow = EventRow.new()
	with_node.trigger_id = "OnProcess"
	with_node.trigger_provider_id = "Core"
	with_node.with_node_target = "$Enemy"
	with_node.debug_break = true
	with_node.debug_break_condition = "score > 2"
	var spawns: ACEAction = ACEAction.new()
	spawns.codegen_template = "var __spawn_0a1b2c3d := 1"
	with_node.actions.append(spawns)
	var inside: EventGroup = EventGroup.new()
	inside.events.append(with_node)
	var back: Resource = EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows([inside], null))["rows"][0]
	var came: EventRow = (back as EventGroup).events[0]
	rows.append(["With node and a breakpoint", [came.with_node_target, came.debug_break, came.debug_break_condition], ["$Enemy", true, "score > 2"]])
	rows.append(["in a group too the copy has ids of its own", [came.event_uid == with_node.event_uid, (back as EventGroup).group_uid == inside.group_uid], [false, false]])
	rows.append(["and declares no name the event declares", (came.actions[0] as ACEAction).codegen_template.contains("0a1b2c3d"), false])
	return SUPPORT.pins("snippet_share_test", rows)


## A text of the first form, as v0.21.0 and the versions after it wrote it, pastes what it held.
static func _older_texts_still_paste() -> bool:
	var rows: Array = []
	var first: String = FileAccess.get_file_as_string("res://tests/fixtures/snippet_first_form_rows.txt")
	var cells: String = FileAccess.get_file_as_string("res://tests/fixtures/snippet_first_form_cells.txt")
	var editor: EventSheetEditor = _editor_on("extends Control\n\nvar other: int = 0\n")
	editor._paste_snippet_text(first)
	rows.append(["rows of the first form", _text(editor), "extends Control\n\nvar other: int = 0\nvar score: int = 0\n\nfunc _ready() -> void:\n\t$Play.pressed.connect(_on_play_pressed)\n\nfunc _on_play_pressed() -> void:\n\tvar k := 1\n\tscore += k\n\tif score > 4:\n\t\tprint(\"k\", k)\n"])
	editor.free()
	editor = _editor_on("extends Control\n\nvar score: int = 0\n\n\nfunc _process(delta: float) -> void:\n\tscore += 1\n")
	_select_event(editor, false)
	load(editor._clipboard_glue.CELL_CLIPBOARD_PATH).paste(editor, cells, {})
	rows.append(["conditions and actions of the first form", _text(editor).get_slice("-> void:\n", 1), "\tif not (true):\n\t\tscore += 1\n\t\tscore = 7\n"])
	editor.free()
	return SUPPORT.pins("snippet_share_test", rows)


## What no text can hold is named and stops the copy and the cut, and a text that names a script, an object or a
## class of another version is not read.
static func _what_cannot_travel_is_refused() -> bool:
	const SOURCE := "extends Node2D\n\nsignal hit\n\nenum Mode { ONE, TWO }\n\nvar score: int = 0\n\n\nclass Part:\n\tvar size: int = 1\n\n\nfunc _process(delta: float) -> void:\n\tscore += 1\n\n\nfunc add(by: int) -> void:\n\tscore += by\n"
	var rows: Array = []
	var editor: EventSheetEditor = _editor_on(SOURCE)
	var view: EventSheetViewport = editor._active_view()
	for cutting: bool in [false, true]:
		_select_event(editor, false)
		for index: int in view.get_flat_rows().size():
			if (view.get_flat_rows()[index]["row"] as EventRowData).source_resource is EventFunction:
				view._select_from_click(index, -1, true)
				break
		editor._clipboard_glue._clipboard = {}
		if cutting:
			editor._cut_selected_rows()
		else:
			editor._on_copy_requested()
		rows.append(["an event and a function: refused (cut %s)" % cutting, [editor._clipboard_glue._clipboard, _text(editor), editor._status_label.tooltip_text],
			[{}, SOURCE, "Nothing copied: the function add cannot be copied. Take it out of the selection, then try again."]])
	for row: Resource in editor._current_sheet.events:
		var name: String = "hit" if row is SignalRow else "Mode" if row is EnumRow else "score" if row is LocalVariable else "Part" if row is InnerClassRow else ""
		if name.is_empty():
			continue
		var text: String = EventSheetSnippet.serialize_rows([row], editor._current_sheet)
		editor._paste_snippet_text(text)
		rows.append(["%s is declared already: refused" % name, [_text(editor), editor._status_label.tooltip_text],
			[SOURCE, "Nothing added: %s is already declared in this sheet. Rename one of them first, then try again." % name]])
		var bare: EventSheetEditor = _editor_on("extends Node2D\n")
		bare._paste_snippet_text(text)
		rows.append(["%s: a sheet without it has it once" % name, RegEx.create_from_string("(?m)^(signal|enum|var|class) %s\\b" % name).search_all(_text(bare)).size(), 1])
		bare.free()
	for row: Resource in editor._current_sheet.events:
		if row is SignalRow:
			(row as SignalRow).enabled = false
			editor._paste_snippet_text(EventSheetSnippet.serialize_rows([row.duplicate()], editor._current_sheet).replace("\"enabled\": false,\n", ""))
			break
	rows.append(["a signal the sheet has switched off is no second declaration", RegEx.create_from_string("(?m)^signal hit\\b").search_all(_text(editor)).size(), 1])
	editor.free()
	var odd: LocalVariable = LocalVariable.new()
	odd.name = "icon"
	odd.default_value = Curve.new()
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.events.append(odd)
	editor = EventSheetEditor.new()
	editor.setup(sheet)
	editor.set_undo_redo_manager(NoopUndoManager.new())
	editor._active_view()._select_row(0, -1)
	editor._cut_selected_rows()
	rows.append(["a value no text can hold: refused", [editor._current_sheet.events.size(), editor._status_label.tooltip_text],
		[1, "Nothing copied: the value of icon cannot be copied. Take it out of the selection, then try again."]])
	editor.free()
	for payload: String in ["{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\", \"text\": Resource(\"res://tests/support.gd\")}]}",
			"{\"version\": 2, ; \"\n\"rows\": [{\"@row\": \"CommentRow\", \"text\": Resource(\"res://tests/support.gd\")}]}",
			"{\"version\": 1, \"rows\": [Object(Node,\"name\":\"x\")]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"Node\"}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\", \"later\": 1}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\", \"text\": 1}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"EventRow\", \"conditions\": [{\"@row\": \"CommentRow\"}]}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"EventRow\", \"actions\": [{\"@row\": \"EventSheetResource\"}]}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"EventGroup\", \"events\": [{\"@row\": \"EventFunction\"}]}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"EventRow\", \"metadata/__source_leading_blanks\": \"x\"}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\"}], \"required_variables\": {\"a\": {\"exported\": []}}}",
			"{\"version\": {}, \"rows\": [{\"@row\": \"CommentRow\"}]}", "{\"version\": 2, \"rows\": 3}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\"}, 5]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\"}, {\"@row\": \"ACEAction\"}]}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\"}], \"required_variables\": []}",
			"{\"version\": 2, \"rows\": [{\"@row\": \"CommentRow\"}], \"required_variables\": {\"a = 1\\nfunc b\": {}}}",
			"{\"version\": 2, \"rows\": [], \"deep\": %s%s}" % ["[".repeat(200), "]".repeat(200)]]:
		rows.append(["not read: %s" % payload.replace("\n", " ").left(140), EventSheetSnippet.deserialize("%s\n%s\n%s" % [EventSheetSnippet.HEADER, payload, EventSheetSnippet.FOOTER]), {}])
	var deepest: EventRow = EventRow.new()
	for index: int in 60:
		var around: EventRow = EventRow.new()
		around.sub_events.append(deepest)
		deepest = around
	rows.append(["events nested deeper than a text can hold: refused", load(EventSheetSnippet.ROW_TEXT_PATH).refusal([deepest], null),
		"Nothing copied: the value of sub_events cannot be copied. Take it out of the selection, then try again."])
	var words: CommentRow = CommentRow.new()
	words.text = "Resource(\"res://x.gd\"); an Object \\"
	rows.append(["the same words in a comment are read", ((EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows([words], null)).get("rows", [null]) as Array)[0] as CommentRow).text, words.text])
	return SUPPORT.pins("snippet_share_test", rows)


## Godot runs a script that a text names while it reads the text as a value. No text that is pasted or opened does so.
static func _no_text_runs_a_script() -> bool:
	const RAN := "eventforge_test_a_text_ran_a_script"
	var path: String = SUPPORT.own_path("named_by_a_text.gd")
	var script: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	script.store_string("@tool\nextends RefCounted\nstatic var ran: bool = _go()\n\n\nstatic func _go() -> bool:\n\tEngine.set_meta(\"%s\", true)\n\treturn true\n" % RAN)
	script.close()
	var value: String = "[{\"a\": Resource(\"%s\")}]" % path
	var source: String = "extends Node\n\nvar x: Array = %s\n" % value
	EventSheetCardSchemas.cards_from_text(EventSheetCardSchemas.CLIPBOARD_PREFIX + value)
	SUPPORT.reopen(source)
	load("res://addons/eventsheet/editor/dock/class_kinds.gd").type_of_value(value)
	load("res://addons/eventsheet/editor/inspector/feedback_step_field.gd").parse_step(value.trim_prefix("[").trim_suffix("]"))
	EventSheetVariableDialog.validate_default("Array", value)
	EventForgeLiftGrammar.value_of("[; \"\n" + value + "]")
	var rows: Array = [["no script named by a text has run", Engine.has_meta(RAN), false],
		["a file with such a value is saved as it was", SUPPORT.reemit(source, SUPPORT.own_path("names_a_script.gd")), source],
		["the same words inside quotes are a value", EventForgeLiftGrammar.value_of("[\"Resource(1); \\\" Object\"]"), ["Resource(1); \" Object"]]]
	str_to_var(value)
	rows.append(["read by Godot itself it does run", Engine.has_meta(RAN), true])
	Engine.remove_meta(RAN)
	return SUPPORT.pins("snippet_share_test", rows)


static func _editor_on(source: String) -> EventSheetEditor:
	var path: String = SUPPORT.own_path("signal_copies.gd")
	FileAccess.open(path, FileAccess.WRITE).store_string(source)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	editor._load_sheet_from_path(path)
	editor._preview_glue._on_preview_edit_requested()
	return editor


static func _text(editor: EventSheetEditor) -> String:
	return str(EventSheetCompiler.echo(editor._current_sheet).get("output", ""))


static func _select_event(editor: EventSheetEditor, on_a_signal: bool, nth: int = 0) -> void:
	editor._active_view()._select_row(_event_row(editor, on_a_signal, nth), -1)


## The row of the `nth` event that a signal runs, or that none does.
static func _event_row(editor: EventSheetEditor, on_a_signal: bool, nth: int = 0) -> int:
	var flat: Array[Dictionary] = editor._active_view().get_flat_rows()
	for index: int in flat.size():
		var event: EventRow = (flat[index]["row"] as EventRowData).source_resource as EventRow
		if event == null or str(EventSheetTriggerResolver.resolve_trigger(event).get("signal_name", "")).is_empty() == on_a_signal:
			continue
		if nth == 0:
			return index
		nth -= 1
	return -1


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("snippet_share_test", label, actual, expected)
