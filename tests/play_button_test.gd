@tool
class_name PlayButtonTest
extends RefCounted

# EventSheets test - ONE PLAY BUTTON, SIX WAYS TO PLAY.
#
# The strip used to front six separate run buttons (Run Scene, Play as host + client, and the four
# Preview/Debug/Profiler ones), and the beginner Add toolbar duplicated four of them one strip
# below. Six doors to the same room, none of them the obvious one. There is one now: a face Button
# that performs the run this project chose, beside a narrow dropdown holding all six - Godot's own
# split button, which Godot does not have, built the way Godot builds one (two adjacent controls in
# a single frame).
#
# Nothing was removed. The six are one table now, and the expanded strip still shows every one of
# them as the plain button it always was. What changed is that the table is read in one place, so
# the dropdown, the face and the buttons cannot drift apart.
#
# Pinned by VALUE: the dropdown's entries in order (with the keys printed from the shortcut table
# rather than typed here), the chosen-run tri-state, the face's relabel to Stop, and the Add
# toolbar's own children - which no longer include a way to start a game.


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true
	ok = _test_the_dropdown() and ok
	ok = _test_the_chosen_face() and ok
	ok = _test_the_face_says_stop() and ok
	ok = _test_the_watch_keeps_the_face_honest() and ok
	ok = _test_the_add_toolbar_only_adds() and ok
	return ok


## THE DROPDOWN, entry by entry: the four runs the sheet owns, Godot's own two under their own
## heading, and Main button at the foot. The keys are read from the shortcut table here exactly as
## the popup reads them, so a rebind (or the "another event-sheet editor" preset, which moves F6)
## moves both sides of this check together and never one of them.
static func _test_the_dropdown() -> bool:
	var editor: EventSheetEditor = _editor()
	var menu: MenuButton = editor._toolbar.find_child("EventSheetPlayMenu", true, false) as MenuButton
	var ok: bool = _check("the play slot carries a dropdown", menu != null, true)
	if menu == null:
		editor.free()
		return false
	var popup: PopupMenu = menu.get_popup()
	var entries: PackedStringArray = PackedStringArray()
	for index: int in popup.item_count:
		entries.append(popup.get_item_text(index))
	ok = _check("the dropdown lists the four ways to play, then the choice", entries,
		PackedStringArray([
			_t("Run Scene"),
			_t("🐞 Debug scene"),
			_t("⏱ Run with profiler"),
			_t("Play as host + client"),
			"",
			_t("Main button"),
		])) and ok
	# Godot's own Run Current Scene and Run Project are not repeated here.
	ok = _check("the choice is fenced off by a separator", popup.is_item_separator(4), true) and ok
	# Main button is the same four again, ticked, so the two lists cannot drift apart.
	var choices: PopupMenu = popup.find_child("EventSheetPlayMainChoice", true, false) as PopupMenu
	var choice_labels: PackedStringArray = PackedStringArray()
	for index: int in choices.item_count:
		choice_labels.append(choices.get_item_text(index))
	ok = _check("Main button offers the same four", choice_labels,
		PackedStringArray([
			_t("Run Scene"),
			_t("🐞 Debug scene"),
			_t("⏱ Run with profiler"),
			_t("Play as host + client"),
		])) and ok
	ok = _check("with Run Scene ticked in a project that never chose",
		choices.is_item_checked(0), true) and ok
	editor.free()
	return ok


## THE CHOSEN FACE. Which run the button does is per-project metadata read through a NON-null
## sentinel: "" is nobody's choice, and so is any id the table does not carry (a project that chose
## a run a later version retired must not end up with a face that runs nothing).
static func _test_the_chosen_face() -> bool:
	var ok: bool = _check("nobody chose, so the face runs the scene this sheet is on",
		EventSheetRunControls.main_run_from(""), "run_scene")
	ok = _check("a stored choice is the face", EventSheetRunControls.main_run_from("debug_layout"),
		"debug_layout") and ok
	ok = _check("an id the table does not carry is nobody's choice",
		EventSheetRunControls.main_run_from("run_the_dishwasher"), "run_scene") and ok
	ok = _check("and neither is a value of the wrong type",
		EventSheetRunControls.main_run_from(null), "run_scene") and ok
	# The instance half: choosing writes the choice and reads it straight back, and an id that is
	# not one of the four is refused rather than stored.
	var controls: EventSheetRunControls = EventSheetRunControls.new()
	ok = _check("a fresh dock's face is Run Scene", controls.main_run_id(), "run_scene") and ok
	controls.set_main_run("host_client")
	ok = _check("choosing one sticks", controls.main_run_id(), "host_client") and ok
	controls.set_main_run("nonsense")
	ok = _check("and a choice the table does not carry is refused",
		controls.main_run_id(), "host_client") and ok
	# The face follows the choice: its words, its tick and the run it hands over are one answer.
	var editor: EventSheetEditor = _editor()
	var play: EventSheetPlayButton = editor._menu_bar.play_button()
	editor._run_controls.set_main_run("preview_project")
	ok = _check("a run the table no longer carries (the old Preview project) is refused",
		editor._run_controls.main_run_id(), "run_scene") and ok
	editor._run_controls.set_main_run("debug_layout")
	play.apply_choice()
	ok = _check("the face wears the chosen run's words", play.face().text,
		_t("🐞 Debug scene")) and ok
	var choices: PopupMenu = play.menu().get_popup().find_child(
		"EventSheetPlayMainChoice", true, false) as PopupMenu
	ok = _check("and the tick moved with it", choices.is_item_checked(1), true) and ok
	ok = _check("the run it left is unticked", choices.is_item_checked(0), false) and ok
	editor.free()
	return ok


## THE FACE SAYS STOP. It is an adopter of its chosen run like every other run button on the strip -
## one source of truth for what a run is called right now - so the relabel is pinned the way
## run_controls_adopt_test pins it: through label_for and through an adopted button, with no editor
## behind it (a headless run has no game to play and is never "running").
static func _test_the_face_says_stop() -> bool:
	var controls: EventSheetRunControls = EventSheetRunControls.new()
	var face: Button = Button.new()
	controls.adopt("run_scene", face)
	controls.refresh()
	var ok: bool = _check("at rest the face says what it will run", face.text, _t("Run Scene"))
	ok = _check("and while a game runs it says Stop",
		EventSheetRunControls.label_for("run_scene", true), "■ Stop") and ok
	ok = _check("host + client stops the game it started too",
		EventSheetRunControls.label_for("host_client", true), "■ Stop") and ok
	ok = _check("there is no Preview run: Godot's own F5 and F6 are not repeated",
		EventSheetRunControls.has_run("preview_project") or EventSheetRunControls.has_run("preview_layout"), false) and ok
	# Re-choosing moves the face between adopters. A face left in its old run's list would be
	# relabelled by a run it no longer performs, so it leaves before it joins.
	controls.release(face)
	controls.adopt("debug_layout", face)
	controls.refresh()
	ok = _check("a re-chosen face wears the new run", face.text, _t("🐞 Debug scene")) and ok
	ok = _check("and the run it left has no adopters holding it",
		(controls._buttons["run_scene"] as Array).size(), 0) and ok
	face.free()
	return ok


## THE WATCH. The face's words used to be recomputed only when the SHEET started a run or the choice
## changed, so a game closed from its own window - or played and stopped from Godot's own play bar -
## left the strip's one primary control reading "■ Stop" while nothing was running. Clicking still
## did the right thing, because activate() re-asks, but a button that says Stop when nothing is
## running is a button that lies.
##
## The transition is driven through poll_step rather than through a real game, so the whole
## start/stop/start cycle is pinned by VALUE without an editor behind it: a tick that finds nothing
## changed relabels nothing, and a tick that finds a change relabels everything adopted.
static func _test_the_watch_keeps_the_face_honest() -> bool:
	var controls: EventSheetRunControls = EventSheetRunControls.new()
	var face: Button = Button.new()
	var expanded: Button = Button.new()
	controls.adopt("run_scene", face)
	controls.adopt("host_client", expanded)
	controls.refresh()
	var ok: bool = _check("a tick that finds nothing running changes nothing",
		controls.poll_step(false), false)
	ok = _check("a game started outside the sheet is noticed", controls.poll_step(true), true) and ok
	ok = _check("and the face says Stop without anyone pressing it", face.text, _t("■ Stop")) and ok
	ok = _check("every adopted button hears the same news", expanded.text, _t("■ Stop")) and ok
	ok = _check("a second tick while it still runs relabels nothing",
		controls.poll_step(true), false) and ok
	ok = _check("and a game closed from its own window puts the words back",
		controls.poll_step(false), true) and ok
	ok = _check("the face is itself again", face.text, _t("Run Scene")) and ok
	ok = _check("and so is the one beside it", expanded.text, _t("Play as host + client")) and ok
	# The watch itself: one timer, on the DOCK rather than among the strip's pinned children, and a
	# second build never leaves two of them ticking.
	var host: Node = Node.new()
	controls.watch(host)
	var first: Node = controls._poll_timer
	controls.watch(host)
	ok = _check("the watch is a timer on the host", first is Timer, true) and ok
	ok = _check("and re-building the strip replaces it rather than adding a second",
		controls._poll_timer != first, true) and ok
	face.free()
	expanded.free()
	host.free()
	return ok


## THE ADD TOOLBAR ONLY ADDS. It used to end with a separator and four run buttons, which put a
## second way to start a game one strip below the first. Its children are the eight Add gestures,
## and nothing else.
static func _test_the_add_toolbar_only_adds() -> bool:
	var root: Node = Node.new()
	var toolbar: EventSheetBeginnerToolbar = EventSheetBeginnerToolbar.new()
	var strip: Control = toolbar.build(root)
	var labels: PackedStringArray = PackedStringArray()
	for child: Node in strip.get_children():
		labels.append(_t(str((child as Button).text)) if child is Button else str(child.get_class()))
	var rule: String = "VSeparator"
	var ok: bool = _check("the Add toolbar is the eight Add gestures and nothing else", labels,
		PackedStringArray([_t("+ Event"), _t("+ Sub-event"), rule, _t("+ Condition"), _t("+ Action"), rule,
			_t("+ Group"), _t("+ Comment"), rule, _t("+ Variable"), _t("+ Function")]))
	var first: Button = strip.get_child(0)
	ok = _check("each is a flat button a screen reader can name, with its name leading the tooltip",
		[first.theme_type_variation, first.accessibility_name, first.tooltip_text.get_slice("\n", 0)],
		[&"FlatButton", _t("Event"), _t("Event")]) and ok
	var missing: PackedStringArray = PackedStringArray()
	for entry: Variant in EventSheetBeginnerToolbar.BUTTONS:
		var path: String = "res://addons/eventsheet/icons/%s.svg" % str((entry as Array)[0])
		var image: Image = Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(path)) != OK or image.get_size() != Vector2i(16, 16):
			missing.append(path)
	ok = _check("every button has a 16 px drawing of its own", missing, PackedStringArray()) and ok
	root.free()
	return ok


static func _t(text: String) -> String:
	return EventSheetL10n.translate(text)


## A dropdown entry as the popup builds it: the run's words, then its key from the ONE shortcut
## table. Nothing in this file types a key name.
static func _with_key(label: String, action: String) -> String:
	var binding: String = EventSheetShortcuts.binding_for(action)
	return _t(label) if binding.is_empty() else "%s  (%s)" % [_t(label), binding]


static func _editor() -> EventSheetEditor:
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	return editor


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("play_button_test", label, actual, expected)
