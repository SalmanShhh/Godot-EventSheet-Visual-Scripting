# Godot EventSheets - what the behaviour library's windows say, pinned by value.
#
# The Behaviour library window (a row's line naming what comes along, the one line said after an add),
# the sentence an add leaves, the Remove from project… warning, Tidy behaviours' summary and
# button, the Doctor's door on the unused-packs note, and the window itself
# built over the real library: the packs the project lacks listed, "In this project" listing the
# held ones instead, and the one button's words for each. Updates: there only when a pack in the project
# differs from the library, each row naming the files an update replaces, one button for the chosen pack and
# one for all, what is said afterwards, and the Doctor's one note with its door.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const DIALOG := preload("res://addons/eventsheet/editor/behaviour_library_window.gd")
const FLOW := preload("res://addons/eventsheet/editor/dock/behaviour_library_flow.gd")
const P := "behaviour_library_windows_test"


static func run() -> bool:
	var library_pack: Dictionary = {"dir": "drawing_canvas", "state": "library"}
	var own_pack: Dictionary = {"dir": "health", "state": "project"}
	var ok: bool = SUPPORT.pins(P, [
		["a row names what else the pack brings, in names", DIALOG.needs_line("drawing_canvas", EventSheetPackLibrary.LIBRARY_ROOT, "user://behaviour_library_windows_test_none"),
			"Also adds Canvas Surface and Drawing Prefab Resource."],
		["a pack needing nothing says so on its row", DIALOG.needs_line("wrap", EventSheetPackLibrary.LIBRARY_ROOT, "user://behaviour_library_windows_test_none"),
			"Nothing else comes with it."],
		["a needed folder the project holds is not listed again", DIALOG.needs_line("drawing_prefab_stamp"), "Nothing else comes with it."],
		["after an add the window says where it goes next", DIALOG.added_next_step(),
			"Now add it with Add Child Node (Ctrl+A) under the node it should act on."],
		["a library pack is told from a project one", [DIALOG.is_library_pack(library_pack), DIALOG.is_library_pack(own_pack)], [true, false]],
		["the card names the folders @ace_requires drags along", DIALOG.library_needs_text("drawing_canvas", EventSheetPackLibrary.LIBRARY_ROOT, "user://behaviour_library_windows_test_none"),
			"canvas_surface/\ndrawing_prefab_resource/"],
		["a pack needing nothing says so", DIALOG.library_needs_text("wrap", EventSheetPackLibrary.LIBRARY_ROOT, "user://behaviour_library_windows_test_none"),
			"Nothing else."],
		["the card marks a needed folder the project already holds", DIALOG.library_needs_text("drawing_prefab_stamp"),
			"drawing_prefab_resource/  (already in the project)"],
		["an add with what it needed", FLOW.added_sentence("Drawing Canvas", PackedStringArray(["Canvas Surface", "Drawing Prefab Resource"]), 3),
			"Added Drawing Canvas to the project, with Canvas Surface and Drawing Prefab Resource it needs. Godot imported 3 folders."],
		["an add on its own", FLOW.added_sentence("Wrap", PackedStringArray(), 1), "Added Wrap to the project. Godot imported 1 folder."],
		["three needed packs read as a list", FLOW._and_list(PackedStringArray(["A", "B", "C"])), "A, B and C"],
		["nobody using a pack warns of nothing", FLOW.remove_warning([]), {"heading": "", "lines": PackedStringArray(), "after": ""}],
		["two sheets using a pack", FLOW.remove_warning([{"path": "res://player.gd", "rows": 3}, {"path": "res://tiles.gd", "rows": 1}]),
			{"heading": "Used by 2 sheets", "lines": PackedStringArray(["player.gd · 3 rows", "tiles.gd · 1 row"]),
				# What is true of a .gd sheet too: no row is marked missing and no check lists them.
				"after": "Those rows stay as written, and they need it back to run."}],
		["a scene among the users makes them files", str(FLOW.remove_warning([{"path": "res://player.gd", "rows": 2}, {"path": "res://level.tscn", "rows": 1}])["heading"]),
			"Used by 2 files"],
		["an update waits for any unsaved file", FLOW.unsaved_sentence(PackedStringArray(["res://level.tscn", "res://player.gd"])),
			"Nothing was updated: res://level.tscn has changes that are not saved. Save it or close it first."],
		["one that was never saved has no path to name", FLOW.unsaved_sentence(PackedStringArray([""])),
			"Nothing was updated: Untitled has changes that are not saved. Save it or close it first."],
		["nothing unsaved holds nothing up", FLOW.unsaved_sentence(PackedStringArray()), ""],
		["Tidy behaviours says what it holds and what is unused", FLOW.tidy_summary(140, 133),
			"This project holds 140 behaviours. No sheet uses 133 of them. Ticked ones go to the trash and stay in the library."],
		["Tidy behaviours' button counts the ticked", FLOW.tidy_button_text(133), "Remove 133 unused"],
		["the unused-packs note opens Tidy behaviours", EventSheetQuickFixes.fixes_for({"check": "unused-pack", "subject": ""}),
			[{"id": "tidy_behaviours", "label": "Tidy behaviours…", "check": "unused-pack"}]],
	])

	# A copied folder's pictures are imported before anything loads them; scripts need no import.
	var folder: String = SUPPORT.own_path("behaviour_library_windows_test_import")
	DirAccess.make_dir_recursive_absolute(folder.path_join("art"))
	for file_name: String in ["a.gd", "a.gd.uid", "art/icon.svg", "done.png", "done.png.import"]:
		FileAccess.open(folder.path_join(file_name), FileAccess.WRITE).close()
	ok = SUPPORT.check(P, "only a copied file still waiting for its import is imported by hand",
		FLOW.unimported_files(folder), PackedStringArray([folder.path_join("art/icon.svg")])) and ok
	for file_name: String in ["a.gd", "a.gd.uid", "art/icon.svg", "done.png", "done.png.import"]:
		DirAccess.remove_absolute(folder.path_join(file_name))
	DirAccess.remove_absolute(folder.path_join("art"))
	DirAccess.remove_absolute(folder)

	# The window over the real library, handed the library as a project that holds none of them would
	# see it: every pack is a row, the button adds, and "In this project" lists nothing to add.
	var dialog: ConfirmationDialog = DIALOG.new()
	var empty: Array[Dictionary] = []
	dialog._packs = EventSheetPackLibrary.combined(empty,
		EventSheetPackLibrary.packs(EventSheetPackLibrary.LIBRARY_ROOT, "user://behaviour_library_windows_test_none"))
	dialog._rebuild_list()
	var waiting: int = EventSheetPackLibrary.folders().size()
	var listed: int = dialog.rows().size()
	var first_pack: String = str(dialog.rows()[0].get_meta("pack_dir")) if listed > 0 else ""
	var add_words: Array = [dialog.get_ok_button().text, dialog.get_ok_button().disabled]
	var needs_on_row: bool = false
	var wrapped_lines: Array = []
	for label: Node in dialog.rows()[0].find_children("*", "Label", true, false):
		needs_on_row = needs_on_row or (label as Label).text.begins_with("Also adds") or (label as Label).text == "Nothing else comes with it."
		wrapped_lines.append([(label as Label).clip_text, (label as Label).autowrap_mode != TextServer.AUTOWRAP_OFF])
	dialog._search.text = "zzz-no-such-pack"
	dialog._filter()
	var hidden_by_search: int = dialog.rows().filter(func(row: Button) -> bool: return not row.visible).size()
	var empty_words: String = dialog._no_match.text
	dialog._search.text = ""
	dialog._scope_held.button_pressed = true
	dialog._selected_dir = ""
	dialog._rebuild_list()
	# The held scope lists the packs marked "project" - none, here.
	var held_rows: int = dialog.rows().size()
	var remove_words: String = dialog.get_ok_button().text
	ok = SUPPORT.pins(P, [
		["the library holds every shipped pack", waiting, preload("res://addons/eventforge/shipped_pack_folders.gd").FOLDERS.size()],
		["every library pack the project lacks has a row", listed, waiting],
		["the first row is selected, so the button has something to act on", [first_pack.is_empty(), add_words], [false, ["Add to project", false]]],
		["a row says what else comes with its pack", needs_on_row, true],
		["every line of a row wraps and none is clipped at the edge", wrapped_lines.all(func(line: Array) -> bool: return line == [false, true]), true],
		["a search that matches nothing hides every row and says so", [hidden_by_search, empty_words], [waiting, "No behaviour here matches that."]],
		["In this project lists none of them (none is held)", held_rows, 0],
		["its button says Remove from project…", remove_words, "Remove from project…"],
	]) and ok
	dialog.free()
	ok = _test_updates() and ok
	ok = _test_waiting_for_godot() and ok
	ok = _test_adding_under_a_node() and ok
	return ok


## The window while Godot is still reading the project's scripts: it opens and lists, and its buttons are off.
class ReadingWindow extends "res://addons/eventsheet/editor/behaviour_library_window.gd":
	var reading: bool = true


	func must_wait() -> bool:
		return reading


static func _test_waiting_for_godot() -> bool:
	var dialog: ReadingWindow = ReadingWindow.new()
	var asked: Array = []
	dialog.configure(func(pack: Dictionary) -> Dictionary:
		asked.append(pack["dir"])
		return {"ok": true, "message": ""}, Callable(), func(folders: PackedStringArray) -> Dictionary:
		asked.append(folders)
		return {"ok": true, "message": "", "items": PackedStringArray()})
	var packs: Array[Dictionary] = [{"dir": "wrap", "name": "Wrap", "state": "library", "pitch": "", "path": ""}]
	for folder: String in ["sine", "timer"]:
		packs.append({"dir": folder, "name": folder.capitalize(), "state": "project", "pitch": "", "path": ""})
	dialog._packs = packs
	var state: Callable = func() -> Array:
		dialog._rebuild_list()
		return [dialog.rows().size(), dialog.get_ok_button().disabled, dialog._wait_line.visible]
	var add_off: Array = state.call()
	dialog._on_confirmed()
	dialog._scope_held.button_pressed = true
	var remove_off: Array = state.call()
	var plan: Dictionary = {"items": PackedStringArray(), "replaced": PackedStringArray(["a.gd"]), "added": PackedStringArray(), "message": ""}
	dialog._scope_updates.button_pressed = true
	dialog.show_updates({"sine": plan, "timer": plan})
	var update_off: Array = state.call() + [dialog._update_all.visible, dialog._update_all.disabled]
	dialog._on_confirmed()
	var asked_while_off: int = asked.size()
	var words: Array = [dialog._wait_line.text, dialog._hint.text]
	dialog.reading = false
	dialog._wait_for_reading()
	var update_on: Array = [dialog.get_ok_button().disabled, dialog._update_all.disabled, dialog._wait_line.visible]
	dialog.free()
	# Milliseconds since the editor started: the plugin at 8000, Godot's first scan over at 9000.
	var done_at: Callable = load("res://addons/eventsheet/editor/project_reading.gd").done_at
	var before_and_after: Array[int] = [400, 100]
	return SUPPORT.pins(P, [
		["while Godot reads the project the list is there, Add to project is off and a line says why", add_off, [1, true, true]],
		["and so is Remove from project…", remove_off, [2, true, true]],
		["and Update and Update all", update_off, [2, true, true, true, true]],
		["a double-click does nothing either", asked_while_off, 0],
		["the line says that nothing has to be done, and the updates are only said to differ", words,
			["Godot is still reading the project. The button comes on by itself when it is done.",
			"These differ from the library's: another version, or changed by you. The old files go to the system trash, or are deleted permanently on a drive without one."]],
		["the buttons come on by themselves", update_on, [false, false, false]],
		["Godot has not come to the plugin's last script: it waits, ten minutes at most", done_at.call(8000, 9000, -1, false, false, before_and_after), 608000],
		["it has, after 40 s for 400 scripts: 100 more take 10 s, and 3 s to spare", done_at.call(8000, 9000, 48000, false, false, before_and_after), 61000],
		["the main thread read that script, which says nothing: two minutes", done_at.call(8000, 9000, 8500, true, false, before_and_after), 128000],
		["in a project's very first start the main thread reads them all before the scan ends", done_at.call(8000, 70000, 50000, true, true, before_and_after), 73000],
	])


## What the window shows of packs that differ from the library, handed to it as pack_update.gd answers them.
static func _test_updates() -> bool:
	var plan_of: Callable = func(replaced: Array, added: Array = [], message: String = "") -> Dictionary:
		return {"items": PackedStringArray(), "replaced": PackedStringArray(replaced), "added": PackedStringArray(added), "message": message}
	var dialog: ConfirmationDialog = DIALOG.new()
	var held: Array[Dictionary] = []
	for folder: String in ["juice", "sine", "timer", "wrap"]:
		held.append({"dir": folder, "name": folder.capitalize(), "state": "project", "pitch": "", "path": ""})
	dialog._packs = held
	dialog._scope_held.button_pressed = true
	dialog._rebuild_list()
	var current: Array = [dialog._scope_updates.visible, dialog._update_all.visible, dialog.get_ok_button().text]
	dialog.show_updates({"sine": plan_of.call(["sine/sine_behavior.gd"]), "juice": plan_of.call(["moment_resource/moment_resource.gd", "juice/juice_card.gd"], ["canvas_surface", "bus_mix.gd"]),
		"wrap": plan_of.call([], [], "in the way"), "_runtime": plan_of.call(["world_look.gd"])})
	var offered: Array = [dialog._scope_updates.visible, dialog._scope_updates.text, dialog._update_all.visible, dialog.rows().size()]
	dialog._scope_updates.button_pressed = true
	dialog._rebuild_list()
	var listed: Array = dialog.rows().map(func(row: Button) -> String: return str(row.get_meta("pack_dir")))
	var row_words: Array = dialog.rows()[1].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	var buttons: Array = [dialog.get_ok_button().text, dialog.get_ok_button().disabled, dialog._update_all.text, dialog._update_all.visible]
	var asked: Array = []
	var answers: Array = [{"ok": false, "message": "Nothing was updated.", "items": PackedStringArray()},
		{"ok": true, "message": "Updated Juice.", "items": PackedStringArray(["moment_resource", "juice"])},
		{"ok": true, "message": "Updated Sine.", "items": PackedStringArray(["world_look.gd", "sine"])}]
	dialog.configure(Callable(), Callable(), func(folders: PackedStringArray) -> Dictionary:
		asked.append(folders)
		return answers[asked.size() - 1])
	dialog._select("juice")
	dialog._on_confirmed()
	# Out of the tree a refresh reads the project's own packs; the ones of this test are handed back after each.
	dialog._packs = held
	dialog._rebuild_list()
	var refused: Array = [dialog._clash_note.visible, dialog._clash_note.text, dialog._said_band.text, dialog._updates.has("juice")]
	dialog._select("juice")
	dialog._on_confirmed()
	dialog._packs = held
	dialog._rebuild_list()
	var updated: Array = [dialog._clash_note.visible, dialog._said_band.text, dialog._updates.keys(), dialog._selected_dir]
	dialog._update_all.pressed.emit()
	dialog.show_updates({})
	var done: Array = [dialog.rows().size(), dialog._no_match.text, dialog.get_ok_button().disabled, dialog._update_all.visible]
	dialog.free()
	var doctor: GDScript = load("res://addons/eventforge/pack_updates_doctor.gd")
	var note: Array[Dictionary] = doctor.report({"sine": {}, "_runtime": {}, "wrap": {}, "timer": {}, "juice": {}})
	return SUPPORT.pins(P, [
		["a project whose packs are all current shows nothing new", current, [false, false, "Remove from project…"]],
		["packs that differ are offered beside the two lists, which stay as they are", offered, [true, "Updates (4)", false, 4]],
		["Updates lists only them, the helper scripts as one", listed, ["_runtime", "juice", "sine", "wrap"]],
		["a row names every file that is replaced, and what comes along", row_words,
			["Juice", "Differs from the library: moment_resource/moment_resource.gd, juice_card.gd. Also adds Canvas Surface and bus_mix.gd."]],
		["a pack that only lacks files says so", DIALOG.update_line("wrap", plan_of.call([])), "The library has more files for it."],
		["one button for the chosen pack, one for all that can be updated", buttons, ["Update", false, "Update all 3", true]],
		["a refusal is said on the window and the pack stays listed", refused, [true, "Nothing was updated.", "", true]],
		["an update is said, leaves the list, and the row below is chosen", updated, [false, "✓ Updated Juice.", ["sine", "wrap", "_runtime"], "sine"]],
		["the buttons ask for the chosen one, and for all without the one that is refused", asked,
			[PackedStringArray(["juice"]), PackedStringArray(["juice"]), PackedStringArray(["sine", "_runtime"])]],
		["with none left the list says so and the button is off", done,
			[0, "Every behaviour in this project is the same as the library's.", true, false]],
		["the Doctor says nothing when nothing differs", doctor.report({}), []],
		["one note for the lot, naming the first few", [note.size(), str(note[0]["severity"]), str(note[0]["path"]), str(note[0]["message"])],
			[1, "info", "res://eventsheet_addons/sine/sine_behavior.gd", "5 behaviours differ from the library's version: Sine, Helper scripts, Wrap and 2 more."]],
		["a note about helper scripts alone opens the script", doctor.report({"_runtime": {"changed": PackedStringArray(["world_look.gd"])}})[0]["path"],
			"res://eventsheet_addons/world_look.gd"],
		["the note's door is the library's window", EventSheetQuickFixes.fixes_for(note[0]),
			[{"id": "open_updates", "label": "Behaviour library…", "check": "behaviour-updates"}]],
	])


## What Godot's Create Node window hands back lands under the node: a behaviour's script path becomes
## the pack's node, a built-in type name becomes that node, and a node that is not in the scene is said
## in the status line with nothing added.
static func _test_adding_under_a_node() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock.setup(EventSheetResource.new())
	var host: Node2D = Node2D.new()
	host.name = "Player"
	dock.add_behaviour_node(host, "res://eventsheet_addons/sine/sine_behavior.gd")
	dock.add_behaviour_node(host, "Timer")
	dock.add_behaviour_node(host, "SineBehavior")
	var kids: Array = host.get_children().map(func(child: Node) -> Array:
		return [str(child.name), child.get_class(), child.get_script() != null, child.owner == host])
	dock.open_add_behavior_dialog("Ghost")
	var said: String = dock._status_label.text.trim_prefix("⚠  ")
	var pins: Array = [
		["a behaviour's script path becomes its node under the object", kids[0], ["Sine", "Node", true, true]],
		["a built-in type name becomes that node", kids[1], ["Timer", "Timer", false, true]],
		["a script class named by its class_name is found too", kids[2][1], "Node"],
		["a node that is not in the open scene is said, and nothing is added", said,
			"Ghost is not in the open scene, so there is nothing to add a behaviour to. Open its scene first."],
	]
	host.free()
	dock.free()
	return SUPPORT.pins(P, pins)
