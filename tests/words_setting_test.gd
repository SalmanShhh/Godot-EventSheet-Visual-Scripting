# EventForge - the words the sheet lets you choose (Menu ▸ Tools ▸ Words…).
#
# Familiar Words used to be one toggle over a fixed table. It is now a per-user CHOICE per word,
# per state: the word with the toggle on and the word with it off are picked separately, because
# the point of the toggle is two vocabularies rather than one.
#
# Everything user-facing reads EventSheetWords.word(key), so this pins the values that helper
# hands back - not counts, and not the store (which needs an editor).
@tool
class_name WordsSettingTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _check("an inheritance set reads as Family with Familiar Words on",
		EventSheetWords.familiar_default("inheritance_set"), "Family") and all_passed
	all_passed = _check("and as Base class with it off",
		EventSheetWords.plain_default("inheritance_set"), "Base class") and all_passed
	all_passed = _check("Kind is offered as well as the two defaults",
		EventSheetWords.choices("inheritance_set"),
		PackedStringArray(["Family", "Base class", "Kind"])) and all_passed
	all_passed = _check("a scene reads as Layout with Familiar Words on",
		EventSheetWords.familiar_default("layout"), "Layout") and all_passed
	all_passed = _check("and as Scene with it off",
		EventSheetWords.plain_default("layout"), "Scene") and all_passed
	all_passed = _check("a Godot group reads as Family (group) with Familiar Words on",
		EventSheetWords.familiar_default("group"), "Family (group)") and all_passed
	all_passed = _check("a collapsible block of rows reads as Section by default, Group in the Familiar preset",
		[EventSheetWords.word_for("section_block", false, {}), EventSheetWords.word_for("section_block", true, {})],
		["Section", "Group"]) and all_passed
	all_passed = _check("a newly added block starts with the word the page shows for it, and that word is the saved text",
		EventSheetWords.new_section_name(), EventSheetWords.word("section_block")) and all_passed
	all_passed = _check("a sheet other sheets include reads as Shared sheet by default, Include in the Familiar preset",
		[EventSheetWords.word_for("shared_sheet", false, {}), EventSheetWords.word_for("shared_sheet", true, {})],
		["Shared sheet", "Include"]) and all_passed
	all_passed = _check("the picker's built-in card reads as System in both, and is a word the page can change",
		[EventSheetWords.word_for("system_card", false, {}), EventSheetWords.word_for("system_card", true, {}),
		EventSheetWords.word_for("system_card", false, {"plain": {"system_card": "Built-in"}})],
		["System", "System", "Built-in"]) and all_passed
	all_passed = _check("the node-group word keeps Godot's own word by default, so Group means one thing",
		EventSheetWords.word_for("group", false, {}), "Group") and all_passed
	all_passed = _check("the word-following menu labels, by default",
		[EventSheetWords.shared_sheet_menu_label(), EventSheetWords.manage_shared_label(), EventSheetWords.extract_shared_label()],
		["Shared sheet…", "Manage Shared Sheets…", "Extract Selection to Shared Sheet…"]) and all_passed
	all_passed = _check("a typed-in word is made into a sheet phrase",
		EventSheetWords.title_case("link sheet"), "Link Sheet") and all_passed
	all_passed = _check("a word with one honest name reads the same either way",
		EventSheetWords.familiar_default("opacity"), EventSheetWords.plain_default("opacity")) and all_passed
	all_passed = _check("queue_free reads as Destroy in the Familiar preset",
		EventSheetWords.word_for("destroy", true, {}), "Destroy") and all_passed
	all_passed = _check("and as Queue free in Godot's",
		EventSheetWords.word_for("destroy", false, {}), "Queue free") and all_passed
	all_passed = _check("_process reads as On process by default",
		EventSheetWords.word_for("every_tick", false, {}), "On process") and all_passed
	all_passed = _check("and as Every tick in the Familiar preset",
		EventSheetWords.word_for("every_tick", true, {}), "Every tick") and all_passed
	all_passed = _check("the default preset is Godot's, for a reader who never chose",
		EventSheetWords.preset(), EventSheetWords.PRESET_GODOT) and all_passed
	for pair: Array in [
		["scene_ready", "On start of layout", "On ready"],
		["scene_exit", "On end of layout", "On exit tree"],
		["node_enter", "On created", "On enter tree"],
		["node_exit", "On destroyed", "On exit tree"],
		["every_physics_tick", "Every physics tick", "On physics process"],
	]:
		all_passed = _check("%s reads %s in the Familiar preset and %s in Godot's" % [pair[0], pair[1], pair[2]],
			[EventSheetWords.word_for(str(pair[0]), true, {}), EventSheetWords.word_for(str(pair[0]), false, {})],
			[pair[1], pair[2]]) and all_passed
	all_passed = _check("Array / Dictionary read as list / table",
		EventSheetWords.word_for("collection", true, {}), "list / table") and all_passed
	all_passed = _check("the reader is the Manual",
		EventSheetWords.word_for("manual", true, {}), "Manual") and all_passed
	all_passed = _check("an attached pack is a Behavior",
		EventSheetWords.word_for("behavior", true, {}), "Behavior") and all_passed

	# The choice itself: one state at a time, and a typed word wins over both defaults.
	var chosen: Dictionary = {"familiar": {"inheritance_set": "Kind"}}
	all_passed = _check("a word chosen for the Familiar Words state wins there",
		EventSheetWords.word_for("inheritance_set", true, chosen), "Kind") and all_passed
	all_passed = _check("and leaves the other state on its own default",
		EventSheetWords.word_for("inheritance_set", false, chosen), "Base class") and all_passed
	var typed: Dictionary = {"plain": {"layout": "Screen"}}
	all_passed = _check("a word you type is the word the sheet reads",
		EventSheetWords.word_for("layout", false, typed), "Screen") and all_passed
	all_passed = _check("an empty choice falls back to the default",
		EventSheetWords.word_for("layout", false, {"plain": {"layout": "  "}}), "Scene") and all_passed
	all_passed = _check("an unknown key hands back the key rather than an empty label",
		EventSheetWords.word_for("not_a_word", true, {}), "not_a_word") and all_passed

	# The page's own order and labels - what a reader sees down the left column. The fourteen GAME words
	# lead, unchanged; the editor-building wave appended its twenty-four words after them, which is the
	# order the page fixes (the plugin, then its surfaces, then its shapes, then the code idioms).
	var game_words: Array[String] = ["inheritance_set", "layout", "every_tick", "behavior",
		"group", "collection", "opacity", "destroy", "instantiate", "angle", "overlaps", "body_entered",
		"body_exited", "manual"]
	var expected_keys: Array[String] = game_words.duplicate()
	expected_keys.append_array(EventSheetWords.EDITOR_KEYS)
	expected_keys.append_array(["scene_ready", "scene_exit", "node_enter", "node_exit", "every_physics_tick"])
	expected_keys.append_array(["section_block", "shared_sheet", "system_card"])
	all_passed = _check("the page lists every word in the approved order",
		EventSheetWords.keys(), expected_keys) and all_passed
	all_passed = _check("the game words still lead it",
		EventSheetWords.keys().slice(0, 14), game_words) and all_passed
	all_passed = _check("and the editor words follow, starting with the plugin itself",
		EventSheetWords.keys()[14], "editor_plugin") and all_passed
	all_passed = _check("each row says what it names",
		EventSheetWords.names_what("group"), "a Godot group") and all_passed
	all_passed = _check("the state's store name is the one already written to disk",
		EventSheetWords.state_key(true), "familiar") and all_passed

	all_passed = _the_window_edits_the_words_in_use() and all_passed
	return all_passed


## The Words window: one list in the words in use now, a menu per cell, revert and Reset All.
static func _the_window_edits_the_words_in_use() -> bool:
	EventSheetWords.forget_session()
	var window: EventSheetWordsSettingsDialog = EventSheetWordsSettingsDialog.new()
	var heard: Array[int] = [0]
	window.words_changed.connect(func() -> void: heard[0] += 1)
	var destroy: Callable = func() -> TreeItem: return window._item_of("destroy")
	var ok: bool = _check("it starts on Godot's words",
		[window._use.selected, destroy.call().get_text(1), destroy.call().get_button_count(0)], [0, "Queue free", 0])
	window.open_choices(destroy.call())
	var offered: Array = []
	for index: int in window._menu.item_count:
		offered.append([window._menu.get_item_text(index), window._menu.get_item_tooltip(index).is_empty()])
	ok = _check("its menu offers each word and a typed one, every one with a tooltip", offered,
		[["Destroy", false], ["Queue free", false], ["", true], ["Custom…", false]]) and ok
	window.choose(0)
	ok = _check("a pick is written to the set in use, and the row has its revert arrow",
		[EventSheetWords.word("destroy"), destroy.call().get_text(1), destroy.call().get_button_count(0), heard[0]],
		["Destroy", "Destroy", 1, 1]) and ok
	window.open_choices(destroy.call())
	window.choose(2)
	window._typed.text = "Remove, then free"
	window.close_typed(true)
	ok = _check("a typed word may hold a comma", EventSheetWords.word("destroy"), "Remove, then free") and ok
	window.revert("destroy")
	ok = _check("revert goes back to the default", [EventSheetWords.word("destroy"), EventSheetWords.overrides()],
		["Queue free", {}]) and ok
	window._on_use_selected(2)
	ok = _check("picking a vocabulary sets both switches",
		[EventSheetWords.familiar_words_enabled(), EventSheetWords.verb_words_enabled(), destroy.call().get_text(1)],
		[true, true, "Destroy"]) and ok
	EventSheetWords.set_word("destroy", true, "Vanish")
	window.refresh()
	ok = _check("a changed word does not move Use off its vocabulary", window._use.selected, 2) and ok
	ok = _check("verb words without Familiar Words show as Godot words",
		EventSheetWordsSettingsDialog.use_shown(false, true), EventSheetWords.PRESET_GODOT) and ok
	EventSheetWords.set_familiar_words_enabled(false)
	window.refresh()
	var shown: int = window._use.selected
	# A button outside a scene tree tells nobody of a pick, so its own answer to picking the entry already
	# shown is asked here, and the pick is sent by hand.
	window._use.item_selected.emit(0)
	ok = _check("with only the verb words left on, a pick of the Godot words shown turns them off",
		[shown, window._use.allow_reselect, EventSheetWords.familiar_words_enabled(), EventSheetWords.verb_words_enabled()],
		[0, true, false, false]) and ok
	window._on_use_selected(2)
	EventSheetWords.set_word("destroy", false, "Gone")
	window.reset_all()
	ok = _check("Reset All clears both sets and leaves the switches",
		[EventSheetWords.overrides(), EventSheetWords.familiar_words_enabled()], [{}, true]) and ok
	window._filter.text = "queue_free"
	window._apply_filter()
	ok = _check("the filter keeps the rows that say what is typed", window._list.get_root().get_children().filter(
		func(item: TreeItem) -> bool: return item.visible).size(), 1) and ok
	window.free()
	EventSheetWords.forget_session()
	return ok


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("words_setting_test", label, actual, expected)
