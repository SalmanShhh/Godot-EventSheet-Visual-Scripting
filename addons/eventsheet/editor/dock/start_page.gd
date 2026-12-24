@tool
class_name EventSheetStartPage
extends RefCounted

# THE START PAGE. Everything a session starts with, on one page instead of three:
#
#   New from template   "Open an existing script" first, then the shipped starters by shelf (2D,
#                       3D, menus, behaviours, project-wide, game shapes, data, editor tools) and
#                       the playable showcases; chips above narrow it to one shelf
#   Recent              the sheets and scenes this project was last in
#   Learn               the tutorials, and What's new
#
# Each row shows its kind beside its name. A click selects and the help strip at the foot says what
# the row is and what opening it does; Open, Enter or a double-click opens it.
#
# It opens from Sheet ▸ Start page, and only from there: it does not open by itself. A first run
# shows the Welcome window instead, and a project with nothing open shows the empty tab. The
# "when nothing is open" checkbox at its foot stores a setting that nothing reads yet.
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

## What a column's cells may ask for, in unscaled pixels. A kind (the quiet word beside a name) wraps past TAG_LIMIT; a name
## is never squeezed under NAME_FLOOR before the window is too small to help, and is shown whole up to NAME_LIMIT, past which it
## wraps. CELL_SLACK is the room a row spends on its icon, the gaps and the scroll bar; CELL_GAP the breathing space between
## a name and its kind.
const TAG_LIMIT: float = 110.0
const NAME_FLOOR: float = 64.0
const NAME_LIMIT: float = 230.0
## What a name column keeps for its longest single word beyond the word itself (an icon and the cell's own margins), and the most it
## will keep for one: a word wider than that is trimmed, with the whole name in the tooltip.
const WORD_PAD: float = 20.0
const WORD_LIMIT: float = 96.0
const CELL_SLACK: float = 56.0
const CELL_GAP: float = 14.0
## What a column may be squeezed to when the window is made smaller: a kind no wider than TAG_LEAST, a name no narrower than
## NAME_FLOOR, and the room an icon, the gaps and the scroll bar need.
const TAG_LEAST: float = 80.0
const LEAST_SLACK: float = 36.0
## How much more of the window than its words ask for the template column is given.
const TEMPLATE_WEIGHT: float = 1.3
## The least a column may be given before its words stop reading: its kind at its narrowest, then room for a few words of a
## name on one line. A window too narrow to give every column that much puts the columns on more rows (the page scrolls
## down) instead of squeezing them until a name breaks one word to a line.
const READABLE_NAME: float = 96.0
## What a column's card spends on its own frame and padding, beside the row's icon and gaps (CELL_SLACK).
const CARD_PAD: float = 30.0
## The least height a list keeps once the columns are on more than one row, so each still shows several entries.
const LIST_LEAST_HEIGHT: float = 150.0

var _dock: Control = null
var _window: Window = null
var _columns_scroll: ScrollContainer = null
## The rows the columns sit in, one box on top of another; each holds as many columns as the window gives room to read.
var _columns_stack: VBoxContainer = null
var _cards: Array[PanelContainer] = []
var _readable: PackedFloat32Array = PackedFloat32Array()
var _laid_out_as: Array[int] = []
var _lists: Array[Tree] = []
var _strip: EventSheetPopupUI.HelpStrip = null
var _opens_value: Label = null
var _open_button: Button = null
## The row the reader picked last, from whichever column; {} while nothing is picked.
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


static func _set_opens_on_startup(on: bool) -> void:
	var settings: Object = EventSheetEditorSettings.current()
	if settings != null:
		settings.call("set_project_metadata", "eventsheets", _META_KEY, on)


## The shelf a row sits on when it is the reader's own project rather than a starter. It leads the
## column: a project that already has scripts is the common case, so opening one comes first.
const SHELF_YOUR_PROJECT: String = "Your project"
const SHELF_EDITOR_TOOLS: String = "Editor tools"
const SHELF_SHOWCASES: String = "Showcases"
## The first row of the Behaviours shelf: the New behaviour form, for when no sheet is open yet to
## reach it from the Sheet menu.
const MAKERS: Dictionary = {
	"Behaviours": {"label": "New behaviour…", "tag": "Your own", "target": "behaviour",
		"pitch": "Make a behaviour of your own: its name, what it works on, where it is listed, then open it as a sheet."},
}


## The three columns, as [{id, title, entries}] where each entry is
## {kind, label, tag, pitch, shelf, target}: `tag` is the kind word drawn beside the name, `pitch`
## the line the help strip says, `shelf` the heading it sits under (templates only). Pure, so a test
## pins the page's contents without building it.
##   kind "open_script"  target = "" (the Open file picker)
##   kind "template"     target = the starter id, as text
##   kind "editor_tool"  target = "" (the list of editor tool shapes)
##   kind "showcase"     target = the folder path (its line comes from `abouts`, {folder: about text})
##   kind "recent"       target = the file path
##   kind "learn"        target = the Manual doc id
##   kind "practice_tours" target = "" (the list of the eight tours to pick from)
##   kind "shooter_tour" target = "" (the ten-step walk that builds a top-down shooter)
##   kind "this_editor"  target = "" (only in the plugin's own repo)
static func columns(showcases: PackedStringArray, recents: Array,
		is_editor_project: bool = false, abouts: Dictionary = {}) -> Array:
	var templates: Array = [{"kind": "open_script", "label": "Open an existing script…", "tag": "Your scripts",
		"pitch": "Any script in this project reads as a sheet, and saving it untouched leaves the file exactly as it was.",
		"shelf": SHELF_YOUR_PROJECT, "target": ""}]
	for starter: Dictionary in _starters_by_shelf():
		# The Behaviours shelf opens on the form that makes one of your own.
		var maker: Dictionary = MAKERS.get(str(starter["shelf"]), {})
		if not maker.is_empty() and shelves(templates).find(str(starter["shelf"])) < 0:
			var made: Dictionary = maker.merged({"kind": "maker", "shelf": str(starter["shelf"])})
			templates.append(made)
		templates.append({"kind": "template", "label": str(starter["label"]).get_slice(" (", 0),
			"tag": str(starter["kind"]), "pitch": str(starter["pitch"]), "shelf": str(starter["shelf"]),
			"target": str(starter["id"]), "host": str(starter.get("host", "Node"))})
	templates.append({"kind": "editor_tool", "label": "Editor Tool…", "tag": "@tool",
		"pitch": "A sheet whose events run INSIDE the editor - batch renames, scene checks, one-click chores.",
		"shelf": SHELF_EDITOR_TOOLS, "target": ""})
	for showcase: String in showcases:
		var line: String = str(SHOWCASE_PITCHES.get(showcase, ""))
		if line.is_empty():
			line = pitch_from_about(str(abouts.get(showcase, "")))
		templates.append({"kind": "showcase", "label": showcase.capitalize(),
			"tag": str(SHOWCASE_KINDS.get(showcase, SHOWCASE_UNSHELVED)),
			"pitch": line if not line.is_empty() else SHOWCASE_UNDESCRIBED, "shelf": SHELF_SHOWCASES,
			"target": "%s/%s" % [SHOWCASE_DIR, showcase]})
	var recent_entries: Array = []
	for path: Variant in recents:
		# The health card's short form is the Recent list's second column: how many events the
		# sheet has and how its tests last went, read from the file rather than by loading it.
		recent_entries.append({"kind": "recent", "label": str(path).get_file(),
			"tag": EventSheetHealthCard.brief_for_path(str(path), str(path).get_base_dir()),
			"pitch": str(path), "target": str(path)})
	var learn: Array = []
	for tutorial: Dictionary in EventSheetDocTutorials.tutorials():
		learn.append({"kind": "learn", "label": str(tutorial.get("title", "")),
			"tag": EventSheetDocTutorials.minutes_label(int(tutorial.get("minutes", 0))), "pitch": str(tutorial.get("lead", "")),
			"target": EventSheetDocTutorials.doc_id(str(tutorial.get("id", "")))})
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
	var built: Array = [
		{"id": "templates", "title": "New from template", "entries": templates},
		{"id": "recent", "title": "Recent", "entries": recent_entries},
		{"id": "learn", "title": "Learn", "entries": learn},
	]
	# The contributor's door, and only in the editor's own repo. A game project's Start page is
	# exactly what it always was.
	if is_editor_project:
		built.append({"id": "this_editor", "title": "This editor", "entries": [{
			"kind": "this_editor",
			"label": "This is the editor's own project - open its source as sheets", "tag": "",
			"pitch": "Every file the editor is built from, grouped by what it does, read the way your own scripts are.",
			"target": ""
		}]})
	return built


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


## The shelves of the template column in the order they first appear - the filter chips' order.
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


## What opening a row does, said before it is opened - the strip's OPENS line.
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


## Sheet ▸ Start page, and the no-sheet startup.
func open() -> void:
	_build()
	_fill()
	EventSheetWindowPlacement.popup_centered(_window)


func _build() -> void:
	if _window != null:
		return
	_window = Window.new()
	_window.title = EventSheetL10n.translate("Start - open a sheet or make one")
	_window.size = Vector2i(EventSheetPalette.scaled(1240), EventSheetPalette.scaled(640))
	_window.min_size = Vector2i(EventSheetPalette.scaled(760), EventSheetPalette.scaled(420))
	_window.close_requested.connect(_window.hide)
	var outer: VBoxContainer = EventSheetPopupUI.form_box()
	_columns_stack = VBoxContainer.new()
	_columns_stack.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(12.0)))
	_columns_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The columns scroll inside the window when it is too short for them (a language whose words wrap to more
	# lines asks for more height than the window's smallest size): the strip and the Open and Close buttons under
	# them stay in view and in reach, instead of being pushed past the window's bottom edge.
	_columns_scroll = ScrollContainer.new()
	_columns_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_columns_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns_scroll.add_child(_columns_stack)
	_columns_scroll.resized.connect(_arrange)
	outer.add_child(_columns_scroll)
	_strip = EventSheetPopupUI.help_strip("", "", "", "", EventSheetPalette.scaled_f(640.0))
	_opens_value = _strip.add_line(EventSheetL10n.translate("Opens"))
	outer.add_child(_strip)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", EventSheetPopupUI.ROW_SEPARATION)
	var startup_check: CheckBox = CheckBox.new()
	startup_check.text = "Show this page when nothing is open"
	startup_check.tooltip_text = "Off means the Start page only opens from Sheet ▸ Start page."
	startup_check.button_pressed = opens_on_startup()
	startup_check.toggled.connect(_set_opens_on_startup)
	startup_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(startup_check)
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_window.hide)
	foot.add_child(close_button)
	_open_button = Button.new()
	_open_button.text = "Open"
	_open_button.pressed.connect(func() -> void: activate(_chosen))
	foot.add_child(_open_button)
	outer.add_child(foot)
	# The painted body is what the window holds, so IT fills the window (window_body anchors it):
	# anchoring the box INSIDE a wrapper that does not fill left all three columns collapsed to their
	# titles in the top-left corner - the page opened, and it opened empty.
	_window.add_child(EventSheetPopupUI.window_body(outer))
	_dock.add_child(_window)


func _fill() -> void:
	# Removed as well as freed: queue_free lands at the end of the frame, so a plain queue_free would
	# leave the second open showing six columns for one frame before settling back to three.
	for child: Node in _columns_stack.get_children():
		_columns_stack.remove_child(child)
		child.queue_free()
	_lists.clear()
	_cards.clear()
	_readable.clear()
	_laid_out_as = []
	_choose({})
	var folders: PackedStringArray = showcase_folders()
	for column: Variant in columns(folders, _dock.get_open_sheets_state().get("recent", []),
			EventSheetThisEditor.is_editor_project(), showcase_abouts(folders)):
		var section: Dictionary = column
		var entries: Array = section.get("entries", [])
		var box: VBoxContainer = EventSheetPopupUI.form_box()
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var list: Tree = Tree.new()
		list.columns = 2
		list.hide_root = true
		list.select_mode = Tree.SELECT_ROW
		# The kind is the quieter, narrower column: it asks for just the room its words need (set below, once the
		# list is in the window and its font is known) and the name takes the rest.
		list.set_column_expand(0, true)
		list.set_column_expand(1, false)
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.item_selected.connect(func() -> void:
			for other: Tree in _lists:
				if other != list:
					other.deselect_all()
			_choose(list.get_selected().get_metadata(0) as Dictionary))
		list.item_activated.connect(func() -> void: activate(_chosen))
		_lists.append(list)
		if str(section.get("id", "")) == "templates":
			box.add_child(_shelf_chips(list, entries))
		_fill_list(list, entries)
		box.add_child(list)
		var card: PanelContainer = EventSheetPopupUI.titled_card(str(section.get("title", "")), box)
		# Without these the cards shrink to their titles: an HBoxContainer hands out no space a
		# child did not ask for. The template column is the one with the most to show.
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards.append(card)
		_fit_column(card, list, section)
	_arrange()


## Gives a column the room its words ask for. The list is in the window by now, so its own font measures the
## translated words: the kind column is as wide as its widest kind (up to a limit, past which a kind wraps) and
## the column shares the row in proportion to what it would like, so a column with nothing in it gives its room
## to the ones with long names, and a long name wraps onto a second line instead of being cut.
func _fit_column(card: PanelContainer, list: Tree, section: Dictionary) -> void:
	var plan: Dictionary = plan_for(section, list.get_theme_font("font"), list.get_theme_font_size("font_size"), EventSheetPalette.scaled(13))
	card.custom_minimum_size.x = float(plan["minimum"])
	_readable.append(readable_width(plan))
	list.custom_minimum_size.y = EventSheetPalette.scaled_f(LIST_LEAST_HEIGHT)
	# The template list is the long one: a name that wraps there costs a row in a list that scrolls, so it is given more of
	# the room than its words alone would earn.
	card.size_flags_stretch_ratio = float(plan["ideal"]) * (TEMPLATE_WEIGHT if str(section.get("id", "")) == "templates" else 1.0)
	list.set_column_custom_minimum_width(0, int(ceil(float(plan["name_floor"]))))
	# A column does not widen for its text: a word wider than the column is trimmed (the row's tooltip holds it whole).
	list.set_column_clip_content(0, true)
	list.set_column_clip_content(1, true)
	# The kind column keeps its words' width while the list has room, and gives way (to what it least needs, then to
	# two lines) as the window is made smaller, so a narrow window wraps instead of pushing a column off its edge.
	var fit_kind: Callable = func() -> void:
		var room: float = maxf(list.size.x * 0.45, float(plan["tag_least"]))
		list.set_column_custom_minimum_width(1, int(ceil(minf(float(plan["tag"]), room))))
	fit_kind.call()
	list.resized.connect(fit_kind)
	# A list whose names wrap holds more than it first measures, and the engine's tree only shows its scroll bar once
	# it has been asked to scroll - so a list cut at its foot looked complete. Asking it to keep its top row where it
	# is, once it has its size and again whenever it is resized, makes the bar show the moment there is more to reach.
	list.resized.connect(_settle_scroll.bind(list), CONNECT_DEFERRED)
	_settle_scroll.call_deferred(list)


## Keeps a list's top row where it is, which makes the tree measure its wrapped rows and show its scroll bar when they
## do not all fit.
static func _settle_scroll(list: Tree) -> void:
	if not is_instance_valid(list) or list.get_root() == null:
		return
	var top: TreeItem = list.get_item_at_position(Vector2(4.0, 4.0))
	if top == null:
		top = list.get_root().get_first_child()
	if top != null:
		list.scroll_to_item(top)


## What a column needs to read: its kind as wide as it is drawn, a few words of a name on one line (or the whole name when
## it is shorter), the row's icon and gaps and the card's own frame - never less than the least the plan allows. Pure, so
## the suite pins it without a window.
static func readable_width(plan: Dictionary) -> float:
	var name_room: float = clampf(float(plan["name"]), float(plan["name_floor"]), EventSheetPalette.scaled_f(READABLE_NAME))
	return maxf(float(plan["minimum"]),
		float(plan["tag"]) + name_room + EventSheetPalette.scaled_f(CELL_SLACK) + EventSheetPalette.scaled_f(CARD_PAD))


## How many columns go on each row: the fewest rows that give every column (in the order they are listed) at least
## its `readable` width in `room` pixels, the columns shared out evenly over those rows so no row is left with one
## column beside a full one. A room not known yet (a window not laid out) keeps every column on one row.
static func columns_per_row(readable: PackedFloat32Array, room: float, gap: float) -> Array[int]:
	var count: int = readable.size()
	var rows: Array[int] = []
	if count == 0:
		return rows
	if room <= 0.0:
		rows.append(count)
		return rows
	for row_count: int in range(1, count + 1):
		var per_row: int = ceili(float(count) / float(row_count))
		var fits: bool = true
		var at: int = 0
		while at < count:
			var width: float = 0.0
			var last: int = mini(at + per_row, count)
			for index: int in range(at, last):
				width += readable[index]
			width += gap * float(last - at - 1)
			if width > room:
				fits = false
				break
			at = last
		if fits or row_count == count:
			rows = []
			at = 0
			while at < count:
				rows.append(mini(per_row, count - at))
				at += per_row
			return rows
	return rows


## Puts the columns on rows to suit the window as it is now. Only a change in how many sit on each row moves anything.
func _arrange() -> void:
	if _columns_scroll == null or _cards.is_empty():
		return
	var scroll_bar_room: float = _columns_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var gap: float = EventSheetPalette.scaled_f(12.0)
	var rows: Array[int] = columns_per_row(_readable, _columns_scroll.size.x - scroll_bar_room, gap)
	if rows == _laid_out_as:
		return
	_laid_out_as = rows
	for old_row: Node in _columns_stack.get_children():
		for card: PanelContainer in _cards:
			if card.get_parent() == old_row:
				old_row.remove_child(card)
		_columns_stack.remove_child(old_row)
		old_row.queue_free()
	var at: int = 0
	for row_size: int in rows:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", int(gap))
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for index: int in range(at, at + row_size):
			row.add_child(_cards[index])
		_columns_stack.add_child(row)
		at += row_size


## The plan for one column of `columns()`, its words measured in the language the page speaks now with `font` (the list's own).
static func plan_for(section: Dictionary, font: Font, font_size: int, title_font_size: int) -> Dictionary:
	var widest_name: float = 0.0
	var widest_word: float = 0.0
	var widest_tag: float = 0.0
	for entry: Variant in section.get("entries", []):
		var row: Dictionary = entry
		widest_name = maxf(widest_name, font.get_string_size(EventSheetL10n.translate(str(row.get("label", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
		widest_word = maxf(widest_word, _widest_word(EventSheetL10n.translate(str(row.get("label", ""))), font, font_size))
		widest_tag = maxf(widest_tag, font.get_string_size(EventSheetL10n.translate(str(row.get("tag", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	if (section.get("entries", []) as Array).is_empty():
		widest_name = font.get_string_size(EventSheetL10n.translate("Nothing here yet."), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		widest_word = _widest_word(EventSheetL10n.translate("Nothing here yet."), font, font_size)
	var widest_title: float = font.get_string_size(EventSheetL10n.translate(str(section.get("title", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, title_font_size).x
	var plan: Dictionary = column_plan(widest_name, widest_tag, widest_title, widest_word)
	plan["widest_tag"] = widest_tag
	plan["name"] = widest_name
	return plan


## The width of the widest single word of a text, in the font it is drawn in. A run of Chinese, Japanese or Korean letters
## is not counted: those scripts break between any two letters, so they have no word that must be kept whole.
static func _widest_word(text: String, font: Font, font_size: int) -> float:
	var widest: float = 0.0
	for word: String in text.split(" ", false):
		var breakable: bool = false
		for index: int in word.length():
			if word.unicode_at(index) >= 0x2E80:
				breakable = true
				break
		if not breakable:
			widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	return widest


## How much room a column asks for, from the widest name and the widest kind it holds and the width of its title (all in
## pixels, as drawn): the kind column's width, the least the name column may shrink to, the least the whole column may
## shrink to, and the width it would like. Pure, so the suite pins the sums without a window.
static func column_plan(widest_name: float, widest_tag: float, widest_title: float, widest_word: float = 0.0) -> Dictionary:
	var tag: float = minf(widest_tag, EventSheetPalette.scaled_f(TAG_LIMIT)) + (EventSheetPalette.scaled_f(CELL_GAP) if widest_tag > 0.0 else 0.0)
	var tag_least: float = minf(tag, EventSheetPalette.scaled_f(TAG_LEAST) + (EventSheetPalette.scaled_f(CELL_GAP) if widest_tag > 0.0 else 0.0))
	var slack: float = EventSheetPalette.scaled_f(CELL_SLACK)
	# A name is never squeezed so far that a word of it must be cut: the column keeps room for its longest word.
	var word_room: float = minf(widest_word + EventSheetPalette.scaled_f(WORD_PAD), EventSheetPalette.scaled_f(WORD_LIMIT)) if widest_word > 0.0 else 0.0
	var name_floor: float = minf(widest_name, maxf(EventSheetPalette.scaled_f(NAME_FLOOR), word_room))
	var minimum: float = maxf(widest_title + EventSheetPalette.scaled_f(LEAST_SLACK) * 0.7, tag_least + name_floor + EventSheetPalette.scaled_f(LEAST_SLACK))
	var ideal: float = maxf(minimum, tag + minf(widest_name, EventSheetPalette.scaled_f(NAME_LIMIT)) + slack)
	return {"tag": tag, "tag_least": tag_least, "name_floor": name_floor, "minimum": minimum, "ideal": ideal}


## One row per entry - its name, and its kind in the quieter second column - under the heading of
## each shelf it reaches. `shelf` keeps one shelf only; "" keeps them all.
func _fill_list(list: Tree, entries: Array, shelf: String = "") -> void:
	list.clear()
	var root: TreeItem = list.create_item()
	var heading: String = ""
	for entry: Variant in entries:
		var row: Dictionary = entry
		var row_shelf: String = str(row.get("shelf", ""))
		# The reader's own project stays on top whichever shelf is chosen.
		if not shelf.is_empty() and row_shelf != shelf and row_shelf != SHELF_YOUR_PROJECT:
			continue
		if row_shelf != heading:
			heading = row_shelf
			var head: TreeItem = list.create_item(root)
			head.set_text(0, shelf_heading(heading))
			head.set_custom_color(0, EventSheetPopupUI.accent_color())
			head.set_custom_font(0, EventSheetPopupUI.small_caps_font(list.get_theme_font("font")))
			head.set_custom_font_size(0, EventSheetPalette.scaled(EventSheetPopupUI.SMALL_CAPS_FONT_SIZE))
			head.set_selectable(0, false)
			head.set_selectable(1, false)
		var item: TreeItem = list.create_item(root)
		item.set_text(0, str(row.get("label", "")))
		var icon: Texture2D = _icon_texture(row_icon(row))
		if icon != null:
			item.set_icon(0, icon)
			item.set_icon_max_width(0, EventSheetPalette.scaled(16))
		item.set_text(1, str(row.get("tag", "")))
		item.set_tooltip_text(0, str(row.get("label", "")))
		item.set_tooltip_text(1, str(row.get("tag", "")))
		# A name or a kind too long for its column goes on to a second line at a space, never in the middle of a word; a word
		# that cannot fit even alone is clipped at the column's edge, and the tooltip holds the whole of it.
		item.set_autowrap_mode(0, TextServer.AUTOWRAP_WORD)
		item.set_autowrap_mode(1, TextServer.AUTOWRAP_WORD)
		item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
		item.set_metadata(0, row)
	if root.get_child_count() == 0:
		var empty: TreeItem = list.create_item(root)
		empty.set_text(0, "Nothing here yet.")
		empty.set_autowrap_mode(0, TextServer.AUTOWRAP_WORD)
		empty.set_tooltip_text(0, "Nothing here yet.")
		empty.set_custom_color(0, EventSheetPopupUI.muted_text_color())
		empty.set_selectable(0, false)
		empty.set_selectable(1, false)


## A shelf's heading in the list: the words in the reader's language first, then the capitals. The
## catalog is keyed by the English words as written, so upper-casing the English before the lookup
## would never find a row.
static func shelf_heading(shelf_name: String) -> String:
	return EventSheetL10n.translate(shelf_name).to_upper()


## The chips over the template column: All, then one per shelf. A chip narrows the list to its shelf.
func _shelf_chips(list: Tree, entries: Array) -> HFlowContainer:
	var chips: HFlowContainer = HFlowContainer.new()
	var group: ButtonGroup = ButtonGroup.new()
	var shelf_names: PackedStringArray = PackedStringArray([""])
	shelf_names.append_array(shelves(entries))
	shelf_names.erase(SHELF_YOUR_PROJECT)
	for shelf: String in shelf_names:
		var chip: Button = Button.new()
		# The chip is the heading's first words: "Project-wide", not "Project-wide (autoloads)".
		chip.text = EventSheetL10n.translate(shelf).get_slice(" (", 0) if not shelf.is_empty() else EventSheetL10n.translate("All")
		chip.toggle_mode = true
		chip.button_group = group
		chip.flat = true
		chip.set_pressed_no_signal(shelf.is_empty())
		chip.pressed.connect(func() -> void: _fill_list(list, entries, shelf))
		chips.add_child(chip)
	return chips


## What the help strip says about the chosen row, and whether Open has anything to open.
func _choose(entry: Dictionary) -> void:
	_chosen = entry
	_open_button.disabled = entry.is_empty()
	if entry.is_empty():
		_strip.describe(EventSheetL10n.translate("This entry"),
			EventSheetL10n.translate("Pick a row to see what it is; Open or a double-click opens it."))
		_strip.set_line(_opens_value, "")
		return
	var tag: String = EventSheetL10n.translate(str(entry.get("tag", "")))
	var pitch: String = EventSheetL10n.translate(str(entry.get("pitch", "")))
	_strip.describe(EventSheetL10n.translate("This entry"), pitch if tag.is_empty() else "%s · %s" % [tag, pitch])
	_strip.set_line(_opens_value, opens_line(entry))


## What a row does. Every branch is a path the editor already has.
func activate(entry: Dictionary) -> void:
	var target: String = str(entry.get("target", ""))
	match str(entry.get("kind", "")):
		"open_script":
			_dock._on_open_requested()
		"template":
			_dock._starter._new_sheet_from_template(int(target))
		"maker":
			_dock._new_addon_panel.open()
		"editor_tool":
			_pick_editor_tool()
			return
		"showcase":
			_open_showcase(target)
		"recent":
			_dock.reopen_sheet_path(target)
		"learn":
			_dock.open_documentation(target)
		"shooter_tour":
			load("res://addons/eventsheet/api/eventsheets.gd").start_tour(load("res://addons/eventsheet/editor/dock/shooter_tour.gd").steps())
		"practice_tours":
			_pick_practice_tour()
			return
		"this_editor":
			_open_this_editor_folder()
		_:
			return
	if _window != null:
		_window.hide()


## The editor tool kinds: the window that asks what you want to make, in three groups. The choice made
## there opens that starter like any other row; the Start page steps aside so the window is the only thing open.
func _pick_editor_tool() -> void:
	if _window != null:
		_window.hide()
	_dock._starter.open_tool_window()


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
