@tool
class_name EventSheetStartPage
extends RefCounted

# THE START WINDOW. Everything a session starts with, in three tabs:
#
#   New      a filter over one tree of starters: the empty sheet, then the shipped starters by shelf
#            and the playable showcases
#   Recent   opening a script of the project, then the sheets and scenes this project was last in
#   Learn    the tutorials, the tours and What's new
#
# Each row is a name with a short line beside it; the longer words are the row's tooltip. A click
# selects, and the main button, Enter or a double-click does what the row is for.
#
# It opens from Sheet ▸ Start page, and only from there: it does not open by itself.
#
# Nothing here is a new way to do anything: every row calls the starter builder, the open path, or
# the Manual, all of which already exist.

const _META_KEY: String = "eventsheets_start_page_on_startup"

## The shelf each showcase folder sits on. A showcase says what it DOES in the about comment its
## sheet opens with, and `pitch_from_about` turns that into the line a card shows - but nothing in
## the file says which shelf a reader looks on for it, so the genre stays written down here. It is
## the one fact this page can fall behind a new showcase on, which is why the suite pins it: a
## folder under demo/showcase with no entry fails.
const SHOWCASE_KINDS: Dictionary = {
	"boomer_level": "First person",
	"carousel": "Feel",
	"combo_fighter": "Fighting",
	"draw_lab": "Toy",
	"editor_tools": "Systems",
	"enemy_stats": "Data",
	"family_arena": "Arcade",
	"fps_arena": "First person",
	"hierarchy_playground": "Toy",
	"htn_agent": "AI",
	"input_rebind": "Systems",
	"inspector_playground": "Toy",
	"input_gestures": "Systems",
	"menu_starter": "Menus",
	"object_pooling": "Systems",
	"mirror_and_flip": "Toy",
	"options_and_quick_save": "Systems",
	"path_chase": "Platformer",
	"pin_modes": "Toy",
	"platformer_pathfinding": "Platformer",
	"platformer_shooter": "Platformer",
	"quest_fsm": "Adventure",
	"raycast_lab": "Toy",
	"raycast_lab_3d": "Toy",
	"retro_room": "First person",
	"skate_park": "Sports",
	"skate_park_3d": "Sports",
	"skill_tree": "Systems",
	"starfall": "Arcade",
	"swarm": "Arcade",
	"top_down_shooter": "Arcade",
	"traversal_course": "Platformer",
	"traversal_course_3d": "First person",
	"uhtn_planning": "AI",
	"utility_ai": "AI",
}

## The pitches still WRITTEN here rather than read off the showcase. They were written for this page
## back when it listed a handful of showcases by hand, and they still read better on a card than the showcase's own opening clause does. Every
## other folder gets its line from the showcase itself, and an entry here retires the day its
## showcase says it as well - nothing else has to change when it does.
const SHOWCASE_PITCHES: Dictionary = {
	"platformer_shooter": "A platformer with a weapon, enemies and pickups, playable right now.",
	"editor_tools": "Three tools that run in the editor: rename the selection, a checklist panel and a grid snap.",
	"starfall": "Falling objects, a score and a fail state - the whole loop in one small scene.",
	"menu_starter": "A title screen, options and a pause menu that already talk to each other.",
	"quest_fsm": "A quest that remembers where you are, as a state machine you can read.",
	"family_arena": "Every enemy moves itself, and one family rule strikes them all.",
	"swarm": "Hundreds of things moving at once, and still readable.",
	"draw_lab": "Draw shapes from events - a sandbox for the Drawing pack.",
	"input_rebind": "A rebinding screen that saves what the player chose.",
	"options_and_quick_save": "Options, controls and an F5 quick save that all come back next time.",
	"skate_park": "A board that keeps its speed, a rail to grind and a chain to bank.",
	"skate_park_3d": "The same run in three dimensions, with a bank you launch off.",
	"traversal_course": "Ledges, a wall shaft, a ladder, a vault and a pool - one station per traversal move.",
	"traversal_course_3d": "The same five traversal moves in metres, with no controller pack anywhere.",
}

## What a card falls back to when a showcase neither names a pitch here nor describes itself.
const SHOWCASE_UNDESCRIBED: String = "A playable example you can open and take apart."

## What a card falls back to when a folder has no shelf yet. It is a visible word rather than an
## empty one, so a missing entry reads as missing on the page as well as in the suite.
const SHOWCASE_UNSHELVED: String = "Showcase"

## How a showcase written before class descriptions spells its description: a closing comment row whose first mark is the bold title.
const ABOUT_PREFIX: String = "# [b]"

## How far into an about comment the "Title - " lead may reach. Past that the dash is punctuation in
## a sentence rather than the separator after a name, and cutting there would eat the pitch.
const ABOUT_LEAD_LIMIT: int = 48

const SHOWCASE_DIR: String = "res://demo/showcase"

## The window's size when it opens and the smallest it can be made, at the editor's own scale. A list
## scrolls inside whatever it is given, so the buttons stay in view at any size.
const WINDOW_SIZE := Vector2i(640, 430)
const SMALLEST_SIZE := Vector2i(460, 360)
## The least height a list keeps, so it still shows several rows.
const LIST_LEAST_HEIGHT: float = 150.0
## How the two columns share a list: the name, then the line beside it. Both are clipped and wrap, so
## neither can push the other off the window's edge.
const NAME_SHARE: int = 2
## A shelf whose heading in the tree is shorter than its name in the starter table.
const SHELF_WORDS: Dictionary = {"UI and menus": "Menus"}
## The starter that starts with nothing, listed above the shelves.
const EMPTY_STARTER_ID: int = 0

var _dock: Control = null
var _window: ConfirmationDialog = null
var _tabs: TabContainer = null
var _filter: LineEdit = null
## One tree per tab, in the tabs' order, and the section of `sections()` each one shows.
var _lists: Array[Tree] = []
var _sections: Array = []
## The row picked in the tab being looked at; {} while nothing is.
var _chosen: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock


## Whether the page should open by itself when the workspace has no sheet. The menu entry ignores
## this - a reader who turned the startup half off can still ask for the page.
static func opens_on_startup() -> bool:
	var settings: Object = EventSheetEditorSettings.current()
	if settings == null:
		return true
	return bool(settings.call("get_project_metadata", "eventsheets", _META_KEY, true))


static func set_opens_on_startup(on: bool) -> void:
	var settings: Object = EventSheetEditorSettings.current()
	if settings != null:
		settings.call("set_project_metadata", "eventsheets", _META_KEY, on)


const SHELF_EDITOR_TOOLS: String = "Editor tools"
const SHELF_SHOWCASES: String = "Showcases"
## The first row of the Behaviours shelf: the New behaviour form, for when no sheet is open yet to
## reach it from the Sheet menu.
const MAKERS: Dictionary = {
	"Behaviours": {"label": "New behaviour…", "tag": "Your own", "target": "behaviour", "line": "A behaviour of your own",
		"pitch": "Make a behaviour of your own: its name, what it works on, where it is listed, then open it as a sheet."},
}


## The three tabs, as [{id, title, entries}] where each entry is
## {kind, label, tag, line, pitch, shelf, target}: `line` is what stands beside the name (the kind
## word `tag` when there is none), `pitch` the row's tooltip, `shelf` the group it sits under (New
## only; "" sits above the groups). Pure, so a test pins the window's contents without building it.
##   kind "open_script"  target = "" (the Open file picker)
##   kind "template"     target = the starter id, as text
##   kind "editor_tool"  target = "" (the list of editor tool shapes)
##   kind "showcase"     target = the folder path (its tooltip comes from `abouts`, {folder: about text})
##   kind "recent"       target = the file path
##   kind "learn"        target = the Manual doc id
##   kind "practice_tours" target = "" (the list of the eight tours to pick from)
##   kind "shooter_tour" target = "" (the ten-step walk that builds a top-down shooter)
##   kind "this_editor"  target = "" (only in the plugin's own repo)
static func sections(showcases: PackedStringArray, recents: Array,
		is_editor_project: bool = false, abouts: Dictionary = {}) -> Array:
	var templates: Array = []
	for starter: Dictionary in _starters_by_shelf():
		var shelf: String = str(starter["shelf"])
		# The Behaviours shelf opens on the form that makes one of your own.
		var maker: Dictionary = MAKERS.get(shelf, {})
		if not maker.is_empty() and not shelves(templates).has(shelf):
			templates.append(maker.merged({"kind": "maker", "shelf": shelf}))
		var entry: Dictionary = {"kind": "template", "label": str(starter["label"]).get_slice(" (", 0).trim_suffix(" Starter"),
			"tag": str(starter["kind"]), "line": str(starter.get("line", "")), "pitch": str(starter["pitch"]),
			"shelf": shelf, "target": str(starter["id"]), "host": str(starter.get("host", "Node"))}
		if int(starter["id"]) == EMPTY_STARTER_ID:
			entry.merge({"label": "Empty sheet", "shelf": ""}, true)
			templates.push_front(entry)
		else:
			templates.append(entry)
	templates.append({"kind": "editor_tool", "label": "Editor Tool…", "tag": "@tool", "line": "Runs inside the editor",
		"pitch": "A sheet whose events run INSIDE the editor - batch renames, scene checks, one-click chores.",
		"shelf": SHELF_EDITOR_TOOLS, "target": ""})
	for showcase: String in showcases:
		var about: String = str(SHOWCASE_PITCHES.get(showcase, ""))
		if about.is_empty():
			about = pitch_from_about(str(abouts.get(showcase, "")))
		templates.append({"kind": "showcase", "label": showcase.capitalize(),
			"tag": str(SHOWCASE_KINDS.get(showcase, SHOWCASE_UNSHELVED)),
			"pitch": about if not about.is_empty() else SHOWCASE_UNDESCRIBED, "shelf": SHELF_SHOWCASES,
			"target": "%s/%s" % [SHOWCASE_DIR, showcase]})
	var recent_entries: Array = [{"kind": "open_script", "label": "Open an existing script…", "tag": "Your scripts",
		"pitch": "Any script in this project reads as a sheet, and saving it untouched leaves the file exactly as it was.",
		"target": ""}]
	# The contributor's door, and only in the editor's own repo.
	if is_editor_project:
		recent_entries.append({"kind": "this_editor",
			"label": "This is the editor's own project - open its source as sheets", "tag": "",
			"pitch": "Every file the editor is built from, grouped by what it does, read the way your own scripts are.",
			"target": ""})
	for path: Variant in recents:
		# The health card's short form is the second column: how many events the sheet has and how
		# its tests last went, read from the file rather than by loading it.
		recent_entries.append({"kind": "recent", "label": str(path).get_file(),
			"tag": EventSheetHealthCard.brief_for_path(str(path), str(path).get_base_dir()),
			"pitch": str(path), "target": str(path)})
	var learn: Array = []
	for tutorial: Dictionary in EventSheetDocTutorials.tutorials():
		learn.append({"kind": "learn", "label": str(tutorial.get("title", "")),
			"tag": EventSheetDocTutorials.minutes_label(int(tutorial.get("minutes", 0))), "pitch": str(tutorial.get("lead", "")),
			"target": EventSheetDocTutorials.doc_id(str(tutorial.get("id", "")))})
	if load("res://addons/eventsheet/editor/dock/shooter_tour.gd").is_offered():
		learn.append({"kind": "shooter_tour", "label": EventSheetL10n.translate("Build a top-down shooter"),
			"tag": EventSheetL10n.translate("10 steps"),
			"pitch": EventSheetL10n.translate("Ten steps beside your sheet, each ticked off when its row lands."),
			"target": ""})
	learn.append({"kind": "practice_tours", "label": EventSheetL10n.translate("Learn GDScript by building"),
		"tag": EventSheetL10n.translate("8 short tours"),
		"pitch": EventSheetL10n.translate("One idea per tour - variables, if, loops, functions, signals, waiting, match, your own class - each done by typing a line and checked on a small practice game."),
		"target": ""})
	learn.append({"kind": "learn", "label": "What's new", "tag": "since you last looked",
		"pitch": "What changed in the editor since you last looked.", "target": EventSheetDocReference.whats_new_id()})
	return [
		{"id": "new", "title": "New", "entries": templates},
		{"id": "recent", "title": "Recent", "entries": recent_entries},
		{"id": "learn", "title": "Learn", "entries": learn},
	]


## The menu's starters with each shelf gathered into one run, the shelves in the order they first
## appear and the starters in menu order within a shelf. The menu interleaves them (Keycard Door is
## a 3D starter listed after two menus), and the list draws a heading wherever the shelf changes, so
## without this the page reads a second "3D" heading under "UI and menus".
static func _starters_by_shelf() -> Array[Dictionary]:
	var order: PackedStringArray = PackedStringArray()
	var by_shelf: Dictionary = {}
	for starter: Dictionary in EventSheetStarterTemplates.MENU_STARTERS:
		if not EventSheetStarterTemplates.is_offered(starter):
			continue
		var shelf: String = str(starter["shelf"])
		if not by_shelf.has(shelf):
			order.append(shelf)
			by_shelf[shelf] = []
		(by_shelf[shelf] as Array).append(starter)
	var grouped: Array[Dictionary] = []
	for shelf: String in order:
		for starter: Variant in by_shelf[shelf]:
			grouped.append(starter as Dictionary)
	return grouped


## The shelves of the New tab in the order they first appear.
static func shelves(entries: Array) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for entry: Variant in entries:
		var shelf: String = str((entry as Dictionary).get("shelf", ""))
		if not shelf.is_empty() and not found.has(shelf):
			found.append(shelf)
	return found


## The editor icon a row wears in front of its name, by the editor's own icon names: a starter wears
## the class its script extends, a recent sheet a file, a showcase a scene, a lesson the help mark.
## Pure, so a test pins every row's icon without an editor theme to draw it from.
static func row_icon(entry: Dictionary) -> String:
	if str(entry.get("kind", "")) == "template" and str(entry.get("target", "")) == str(EMPTY_STARTER_ID):
		return "GDScript"
	match str(entry.get("kind", "")):
		"open_script":
			return "Load"
		"template":
			return str(entry.get("host", "Node"))
		"maker":
			return "Add"
		"editor_tool":
			return "Tools"
		"showcase":
			return "PackedScene"
		"recent":
			return "File"
		"learn", "practice_tours", "shooter_tour":
			return "Help"
	return "Folder"


## The texture for `icon_name`: the class's own icon, else its nearest ancestor's that the editor
## theme carries (Resource has no art of its own and wears Object's, as the Scene dock does). Null
## outside the editor, where the row keeps only its words.
static func _icon_texture(icon_name: String) -> Texture2D:
	var candidate: String = icon_name
	while not candidate.is_empty():
		var found: Texture2D = EventSheetEditorIcons.icon(candidate)
		if found != null:
			return found
		candidate = str(ClassDB.get_parent_class(StringName(candidate))) if ClassDB.class_exists(StringName(candidate)) else ""
	return null


## What opening a row does, said before it is opened.
static func opens_line(entry: Dictionary) -> String:
	var target: String = str(entry.get("target", ""))
	match str(entry.get("kind", "")):
		"open_script":
			return EventSheetL10n.translate("The file picker, at this project's scripts.")
		"template":
			return EventSheetL10n.translate("%s as a new unsaved sheet - Save As… keeps it.") % str(entry.get("label", ""))
		"maker":
			return EventSheetL10n.translate("The New behaviour form.")
		"editor_tool":
			return EventSheetL10n.translate("The list of editor tool kinds, to pick which one to start from.")
		"showcase":
			return EventSheetL10n.translate("%s in Godot's scene editor - press Play to try it.") % showcase_scene(target).get_file()
		"recent":
			return EventSheetL10n.translate("%s in the sheet editor.") % target
		"learn":
			return EventSheetL10n.translate("This lesson in the Manual, beside the sheet.")
		"shooter_tour":
			return EventSheetL10n.translate("The tour window opens beside your sheet.")
		"practice_tours":
			return EventSheetL10n.translate("A list of the eight tours; the one you pick opens a practice sheet and the tour window beside it.")
	return EventSheetL10n.translate("The editor's own source.")


## The showcase folders on disk, sorted. Empty when the project has no demo folder, which is the
## normal case for a user's own project - the column simply carries the starters then.
static func showcase_folders() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(SHOWCASE_DIR):
		return found
	for folder: String in DirAccess.get_directories_at(SHOWCASE_DIR):
		found.append(folder)
	found.sort()
	return found


## The description a showcase carries, or "" when it carries none. A showcase sheet says what it is in its
## class description (a script that closes on a `#` paragraph instead is read the same way), so the page reads
## that instead of keeping a second copy of it that can disagree. The folder-named script is asked first: a folder with several sheets (an
## enemy, a door, a pickup) has exactly one that is the showcase, and it is named after the folder.
static func showcase_about(folder: String) -> String:
	var folder_path: String = "%s/%s" % [SHOWCASE_DIR, folder]
	var scripts: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(folder_path):
		if file_name.get_extension() == "gd":
			scripts.append(file_name)
	scripts.sort()
	var ordered: PackedStringArray = PackedStringArray()
	if scripts.has("%s.gd" % folder):
		ordered.append("%s.gd" % folder)
	for file_name: String in scripts:
		if not ordered.has(file_name):
			ordered.append(file_name)
	for file_name: String in ordered:
		var source: String = FileAccess.get_file_as_string("%s/%s" % [folder_path, file_name])
		for line: String in source.split("\n"):
			if line.begins_with(ABOUT_PREFIX):
				return line.substr(2).strip_edges()
		var described: String = _class_doc_about(source)
		if not described.is_empty():
			return described
	return ""


## The last paragraph of the class description a script opens with (the `##` lines right after `extends`),
## when it starts with the bold title the card reads, else "". A showcase says what it is there; a paragraph
## above it, when there is one, belongs to the script as a class and is not the page's line.
static func _class_doc_about(source: String) -> String:
	var paragraphs: PackedStringArray = PackedStringArray()
	var current: PackedStringArray = PackedStringArray()
	var seen_extends: bool = false
	for line: String in source.split("\n"):
		if not seen_extends:
			seen_extends = line.begins_with("extends ")
			continue
		if not line.begins_with("##"):
			break
		var said: String = line.substr(2).strip_edges()
		if said.is_empty():
			if not current.is_empty():
				paragraphs.append(" ".join(current))
				current = PackedStringArray()
		else:
			current.append(said)
	if not current.is_empty():
		paragraphs.append(" ".join(current))
	if paragraphs.is_empty() or not paragraphs[paragraphs.size() - 1].begins_with("[b]"):
		return ""
	return paragraphs[paragraphs.size() - 1]


## Every showcase folder and the about comment it opens with, {folder: about text}, ready for
## `columns`. Reading the folders is a disk walk and `columns` is pure, so the walk happens here.
static func showcase_abouts(folders: PackedStringArray) -> Dictionary:
	var found: Dictionary = {}
	for folder: String in folders:
		found[folder] = showcase_about(folder)
	return found


## The ONE line a card shows, cut out of a showcase's about comment. The about text is a paragraph
## written for somebody already reading the sheet, so the card takes the first thing it says and
## stops: at the end of the first sentence, at the colon that introduces a list, or at the "and"
## that opens a second clause, whichever comes first. The bold title in front is dropped with the
## rest of the marks, because the card already carries the name.
static func pitch_from_about(about: String) -> String:
	var text: String = _without_marks(about)
	var lead: int = text.find(" - ")
	if lead > 0 and lead <= ABOUT_LEAD_LIMIT:
		text = text.substr(lead + 3)
	var cut: int = text.length()
	for ending: String in [". ", ": ", ", and "]:
		var at: int = text.find(ending)
		if at < 0:
			continue
		# The sentence keeps its full stop; the other two are joins, and the pitch ends before them.
		cut = mini(cut, at + 1 if ending == ". " else at)
	text = text.substr(0, cut).strip_edges()
	if text.is_empty():
		return ""
	if not text.ends_with("."):
		text = "%s." % text
	# The clause was the middle of a sentence and the card is a line of its own, so it gets a
	# sentence's capital to sit beside the pitches written here, which have always had one.
	return text.substr(0, 1).to_upper() + text.substr(1)


## The same text without its display marks. A card is a Button - it shows the characters it is
## given, so a `[b]` left in reads as three of them.
static func _without_marks(text: String) -> String:
	var marks: RegEx = RegEx.create_from_string("\\[/?[a-zA-Z][^\\]]*\\]")
	return marks.sub(text, "", true) if marks != null else text


## The showcase folders this page has no shelf for. The genre is the one fact the page still writes
## down itself, so it is the one a new showcase can leave behind; the suite pins this empty.
static func showcases_without_a_shelf() -> PackedStringArray:
	var missing: PackedStringArray = PackedStringArray()
	for folder: String in showcase_folders():
		if not SHOWCASE_KINDS.has(folder):
			missing.append(folder)
	return missing


## Shelves and pitches naming a folder that is not there - a showcase renamed or retired with its
## entry left behind. Sorted, so the suite names them in one order on every filesystem.
static func shelves_without_a_showcase() -> PackedStringArray:
	var folders: PackedStringArray = showcase_folders()
	var stale: PackedStringArray = PackedStringArray()
	for folder: Variant in SHOWCASE_KINDS.keys():
		if not folders.has(str(folder)):
			stale.append(str(folder))
	for folder: Variant in SHOWCASE_PITCHES.keys():
		if not folders.has(str(folder)) and not stale.has(str(folder)):
			stale.append(str(folder))
	stale.sort()
	return stale


## Sheet ▸ Start page. It opens on New with the empty sheet picked and the filter ready to type in.
func open() -> void:
	_build()
	_fill()
	EventSheetWindowPlacement.popup_centered(_window, Vector2i(Vector2(WINDOW_SIZE) * EventSheetPalette.scaled_f(1.0)))
	_filter.grab_focus.call_deferred()


func _build() -> void:
	if _window != null:
		return
	_window = ConfirmationDialog.new()
	_window.min_size = Vector2i(Vector2(SMALLEST_SIZE) * EventSheetPalette.scaled_f(1.0))
	# A row decides whether the window goes away: the list of tours opens over it.
	_window.dialog_hide_on_ok = false
	_window.confirmed.connect(func() -> void: activate(_chosen))
	_tabs = TabContainer.new()
	_window.add_child(_tabs)
	for index: int in 3:
		var page: VBoxContainer = VBoxContainer.new()
		_tabs.add_child(page)
		if index == 0:
			_filter = LineEdit.new()
			_filter.clear_button_enabled = true
			_filter.text_changed.connect(func(_typed: String) -> void:
				_fill_list(_lists[0], (_sections[0] as Dictionary)["entries"], _filter.text)
				_pick_first(_lists[0]))
			_filter.gui_input.connect(_on_filter_input)
			page.add_child(_filter)
			_window.register_text_enter(_filter)
		var list: Tree = _new_list()
		list.item_selected.connect(func() -> void: _choose(list.get_selected().get_metadata(0) as Dictionary))
		list.item_activated.connect(func() -> void: activate(_chosen))
		page.add_child(list)
		_lists.append(list)
	_tabs.tab_changed.connect(func(index: int) -> void: _show_choice(index))
	_dock.add_child(_window)


static func _new_list() -> Tree:
	var list: Tree = EventSheetPopupUI.table(PackedStringArray(), LIST_LEAST_HEIGHT)
	list.columns = 2
	list.select_mode = Tree.SELECT_ROW
	list.scroll_horizontal_enabled = false
	list.set_column_expand_ratio(0, NAME_SHARE)
	list.set_column_expand_ratio(1, 1)
	list.set_column_clip_content(0, true)
	list.set_column_clip_content(1, true)
	return list


## Puts the words of the language spoken now on the window and fills the three lists afresh.
func _fill() -> void:
	var folders: PackedStringArray = showcase_folders()
	_sections = sections(folders, _dock.get_open_sheets_state().get("recent", []),
		EventSheetThisEditor.is_editor_project(), showcase_abouts(folders))
	_window.title = EventSheetL10n.translate("Event Sheets")
	_window.cancel_button_text = EventSheetL10n.translate("Cancel")
	_filter.placeholder_text = EventSheetL10n.translate("Filter Starters")
	if EventSheetEditorIcons.icon("Search") != null:
		_filter.right_icon = EventSheetEditorIcons.icon("Search")
	_filter.clear()
	for index: int in _lists.size():
		_tabs.set_tab_title(index, EventSheetL10n.translate(str((_sections[index] as Dictionary)["title"])))
		_fill_list(_lists[index], (_sections[index] as Dictionary)["entries"])
		_pick_first(_lists[index])
	_tabs.current_tab = 0
	_show_choice(0)


## A shelf's heading in the reader's language.
static func shelf_heading(shelf_name: String) -> String:
	return EventSheetL10n.translate(shelf_name)


## One row per entry that `typed` finds - its name, and its line in the quieter second column - under
## the group of its shelf. A recent file keeps its own name, in no language but its own.
func _fill_list(list: Tree, entries: Array, typed: String = "") -> void:
	list.clear()
	var root: TreeItem = list.create_item()
	var wanted: String = typed.strip_edges().to_lower()
	var group: TreeItem = root
	var heading: String = ""
	for entry: Variant in entries:
		var row: Dictionary = entry
		var named: String = str(row.get("label", ""))
		if str(row.get("kind", "")) != "recent":
			named = EventSheetL10n.translate(named)
		var beside: String = str(row.get("line", ""))
		if beside.is_empty():
			beside = str(row.get("tag", ""))
		beside = EventSheetL10n.translate(beside)
		var shelf: String = str(row.get("shelf", ""))
		var shelf_words: String = shelf_heading(str(SHELF_WORDS.get(shelf, shelf.get_slice(" (", 0)))) if not shelf.is_empty() else ""
		if not wanted.is_empty():
			var searched: String = "\n".join([named, beside, shelf_words, EventSheetL10n.translate(str(row.get("tag", "")))])
			if not searched.to_lower().contains(wanted):
				continue
		if shelf != heading:
			heading = shelf
			group = root
			if not shelf.is_empty():
				group = list.create_item(root)
				group.set_text(0, shelf_words)
				var bold: Font = EventSheetPopupUI.editor_font("bold")
				if bold != null:
					group.set_custom_font(0, bold)
				group.set_selectable(0, false)
				group.set_selectable(1, false)
		var item: TreeItem = list.create_item(group)
		item.set_text(0, named)
		var icon: Texture2D = _icon_texture(row_icon(row))
		if icon != null:
			item.set_icon(0, icon)
			item.set_icon_max_width(0, EventSheetPalette.scaled(16))
		item.set_text(1, beside)
		var about: String = str(row.get("pitch", ""))
		if str(row.get("kind", "")) != "recent":
			about = EventSheetL10n.translate(about)
		if str(row.get("kind", "")) == "showcase":
			about = "%s\n%s" % [about, opens_line(row)]
		var tip: String = EventSheetPopupUI.wrapped_tooltip("%s\n%s" % [named, about])
		# A name or a line too long for its column goes on to a second line at a space; a word that
		# cannot fit even alone is clipped, and the tooltip holds the whole of it.
		for column: int in 2:
			item.set_tooltip_text(column, tip)
			# A file's name has no space to wrap at, so it ends in an ellipsis instead of being cut mid letter.
			item.set_autowrap_mode(column, TextServer.AUTOWRAP_OFF if column == 0 and str(row.get("kind", "")) == "recent" else TextServer.AUTOWRAP_WORD)
		item.set_custom_color(1, _line_color())
		item.set_metadata(0, row)


## The second column's grey: between the theme's placeholder and its text, so it is quieter than a name
## and still easy to read on a dark list and a light one.
static func _line_color() -> Color:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null:
		return EventSheetPopupUI.muted_text_color()
	return theme.get_color("font_placeholder_color", "LineEdit").lerp(theme.get_color("font_color", "Label"), 0.4)


## The rows of a list that can be picked, top to bottom.
static func _rows(list: Tree) -> Array[TreeItem]:
	var found: Array[TreeItem] = []
	var item: TreeItem = list.get_root()
	while item != null:
		if item.get_metadata(0) != null:
			found.append(item)
		item = item.get_next_visible()
	return found


## Picks the first row of a list, so Enter has something to open; nothing when the list has no rows.
func _pick_first(list: Tree) -> void:
	list.deselect_all()
	var rows: Array[TreeItem] = _rows(list)
	if not rows.is_empty():
		rows[0].select(0)
		list.scroll_to_item(list.get_root().get_first_child())
	if _lists.find(list) == _tabs.current_tab:
		_show_choice(_tabs.current_tab)


## Up and Down in the filter move the pick in the tree under it.
func _on_filter_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or not (key.keycode == KEY_UP or key.keycode == KEY_DOWN):
		return
	var rows: Array[TreeItem] = _rows(_lists[0])
	if not rows.is_empty():
		var at: int = clampi(rows.find(_lists[0].get_selected()) + (1 if key.keycode == KEY_DOWN else -1), 0, rows.size() - 1)
		rows[at].select(0)
		_lists[0].scroll_to_item(rows[at])
	_filter.accept_event()


## The pick of the tab being looked at is what the main button acts on.
func _show_choice(tab: int) -> void:
	var picked: TreeItem = _lists[tab].get_selected()
	var entry: Dictionary = {}
	if picked != null and picked.get_metadata(0) != null:
		entry = picked.get_metadata(0)
	_choose(entry)


## Remembers the picked row, and names the main button for it: it creates from a starter and opens
## everything else, and is off while nothing is picked.
func _choose(entry: Dictionary) -> void:
	_chosen = entry
	var makes: bool = _tabs.current_tab == 0 and str(entry.get("kind", "")) != "showcase"
	_window.ok_button_text = EventSheetL10n.translate("Create" if makes or entry.is_empty() else "Open")
	_window.get_ok_button().disabled = entry.is_empty()


## What a row does. Every branch is a path the editor already has. The window goes away first: it is a
## dialog, and whatever the row opens may be one too. The list of tours is the exception, since it opens
## over the window.
func activate(entry: Dictionary) -> void:
	var target: String = str(entry.get("target", ""))
	var kind: String = str(entry.get("kind", ""))
	if kind.is_empty():
		return
	if kind == "practice_tours":
		_pick_practice_tour()
		return
	if _window != null:
		_window.hide()
	match kind:
		"open_script":
			_dock._on_open_requested()
		"template":
			_dock._starter._new_sheet_from_template(int(target))
		"maker":
			_dock._new_addon_panel.open()
		"editor_tool":
			# The window that asks what you want to make; the choice made there opens that starter.
			_dock._starter.open_tool_window()
		"showcase":
			_open_showcase(target)
		"recent":
			_dock.reopen_sheet_path(target)
		"learn":
			_dock.open_documentation(target)
		"shooter_tour":
			load("res://addons/eventsheet/api/eventsheets.gd").start_tour(load("res://addons/eventsheet/editor/dock/shooter_tour.gd").steps())
		"this_editor":
			_open_this_editor_folder()


## The eight practice tours as a list to pick from; the one picked opens its practice sheet and tour.
func _pick_practice_tour() -> void:
	var menu: PopupMenu = PopupMenu.new()
	var tours: Array[Dictionary] = load("res://addons/eventsheet/editor/dock/gdscript_tours.gd").tours()
	for index: int in range(tours.size()):
		menu.add_item("%d. %s - %s" % [index + 1, str(tours[index]["title"]), str(tours[index]["blurb"])], index)
	menu.id_pressed.connect(func(id: int) -> void:
		if _window != null:
			_window.hide()
		_dock.start_practice_tour(str(tours[id]["id"])))
	menu.popup_hide.connect(menu.queue_free, CONNECT_DEFERRED)
	_window.add_child(menu)
	var at: Vector2i = Vector2i(_window.get_mouse_position()) + _window.position
	# Shown a moment later: the click that chose this entry is still being released, and a menu that
	# was already open would take that release for a pick of whatever lay under the pointer.
	_window.get_tree().create_timer(0.25).timeout.connect(func() -> void:
		if is_instance_valid(menu):
			EventSheetWindowPlacement.popup_at(menu, at))


## The contributor's door: open the plugin's own script as the first thing they read.
func _open_this_editor_folder() -> void:
	_dock._navigate.open_or_focus(EventSheetThisEditor.PLUGIN_SCRIPT_PATH)
	_dock._set_status("The editor's own source, in the FileSystem dock under the plugin folder. Every file is read-only until you say Edit anyway.")


## The scene a showcase folder runs from. A folder also holds the scenes its main scene spawns (a
## shot, an enemy), so the main one is the scene named after the folder - `<folder>.tscn`, or
## `showcase_<folder>.tscn` - and only a folder with neither falls back to its first scene by name.
## Empty when the folder has no scene at all.
static func showcase_scene(folder_path: String) -> String:
	if not DirAccess.dir_exists_absolute(folder_path):
		return ""
	var names: PackedStringArray = DirAccess.get_files_at(folder_path)
	names.sort()
	var folder: String = folder_path.trim_suffix("/").get_file()
	for wanted: String in ["%s.tscn" % folder, "showcase_%s.tscn" % folder]:
		if names.has(wanted):
			return folder_path.path_join(wanted)
	for file_name: String in names:
		if file_name.get_extension() == "tscn":
			return folder_path.path_join(file_name)
	return ""


## A showcase folder opens its scene in Godot's own editor - the point of a showcase is that it runs.
func _open_showcase(folder_path: String) -> void:
	var scene_path: String = showcase_scene(folder_path)
	if scene_path.is_empty():
		_dock._set_status("That showcase has no scene to open.", true)
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor_interface: Object = Engine.get_singleton("EditorInterface")
		if editor_interface.has_method("open_scene_from_path"):
			editor_interface.call("open_scene_from_path", scene_path)
	_dock._set_status("Opened %s - press Play to try it, then open its scripts as sheets." % scene_path.get_file())
