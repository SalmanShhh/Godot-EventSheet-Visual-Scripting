# Godot EventSheets - ProjectSettings registration
#
# Every eventsheets/* setting, registered the Godot way: visible and documented in
# Project Settings instead of existing only as invisible get_setting() defaults.
# Registration is value-neutral - defaults equal the in-code fallbacks, and values
# matching the initial value are never written to project.godot (no git noise).
# Readers keep their get_setting(name, default) form, so tests that reset a setting
# to null keep working (null erases; the fallback takes over).
@tool
class_name EventSheetSettings
extends RefCounted

## Named rather than written inline below, because a constant Dictionary's values must themselves be
## constant expressions - and because the default being EMPTY is the load-bearing half of the
## skipped-folders setting: it is what makes registering it change nothing for a project that has
## never heard of it.
const DEFAULT_SKIPPED_FOLDERS: PackedStringArray = []
## Likewise for the extra vocabulary paths: empty means "only what the project declares", as before.
const DEFAULT_EXTRA_PATHS: PackedStringArray = []

## Clicking a script in the FileSystem or the Inspector opens it as a sheet. Its old key was
## `auto_preview_gd_on_select`, from the days it opened a read-only preview; [constant RENAMED_SETTINGS]
## carries a project that ticked the old key over to this one.
const OPEN_SCRIPTS_SETTING: String = "eventsheets/editor/open_scripts_as_event_sheets"
const OPEN_SCRIPTS_DOC: String = "When on, clicking a script in the FileSystem or the Inspector opens it as an event sheet you can edit, instead of in the Script editor. A script the sheet cannot read still opens in the Script editor. Off by default; right-click a script, then Open as Event Sheet, works either way."

## Read by the export hook, which leaves the plugin's own files out of a game unless this is off.
const LEAVE_OUT_SETTING: String = "eventsheets/export/leave_out_plugin_files"
const LEAVE_OUT_DOC: String = "When on, an exported game does not carry the files of this plugin (addons/eventforge and addons/eventsheet), which a game does not need. A file of the plugin that your game uses is still exported, and the Output panel says which file of yours needs it. Turn it off to export them all."

## Old key -> new key. A project that set the old key keeps its choice: the value is read once,
## written under the new key, and the old key is dropped.
const RENAMED_SETTINGS: Dictionary = {
	"eventsheets/editor/auto_preview_gd_on_select": OPEN_SCRIPTS_SETTING,
}

const DEFINITIONS: Array[Dictionary] = [
	{"name": "eventsheets/editor/compile_on_save", "default": true, "type": TYPE_BOOL,
		"doc": "Saving a sheet also writes its generated script (F5 can never play-test stale code)."},
	{"name": "eventsheets/editor/backup_count", "default": 10, "type": TYPE_INT,
		"hint": PROPERTY_HINT_RANGE, "hint_string": "0,50,1",
		"doc": "Pre-save backups kept per sheet under user://eventsheet_backups (0 disables)."},
	{"name": "eventsheets/editor/code_on_hover", "default": true, "type": TYPE_BOOL,
		"doc": "Hovering a condition or an action shows the GDScript it writes, and what that idea is called in programming, under its description. Turn it off for the shorter hover."},
	{"name": "eventsheets/editor/restore_session", "default": true, "type": TYPE_BOOL,
		"doc": "Reopen last session's sheet tabs when the editor starts."},
	{"name": "eventsheets/editor/open_code_panel_by_default", "default": false, "type": TYPE_BOOL,
		"doc": "Show the generated-GDScript panel whenever a sheet opens (the Godot-native default from the welcome panel)."},
	# The one setting marked "basic": Project Settings lists it without Advanced Settings, because it
	# is the one a newcomer goes looking for. Its hover reads the documented member of the same name
	# below, which says the same thing as "doc".
	{"name": OPEN_SCRIPTS_SETTING, "default": false, "type": TYPE_BOOL, "basic": true,
		"doc": OPEN_SCRIPTS_DOC},
	{"name": "eventsheets/editor/show_scene_events", "default": false, "type": TYPE_BOOL,
		"doc": "Mark nodes whose script is a sheet with a small ⌗ and their event count - in the Scene dock, and beside the node in the 2D editor. Hover names the triggers. OFF by default: a badge on every node is noise."},
	{"name": "eventsheets/editor/follow_scene_selection", "default": true, "type": TYPE_BOOL,
		"doc": "Keep the Scene dock and the sheet on one selection: picking a node highlights it on the Object bar and offers to filter the sheet's events to it, and picking a row selects the node that row is about. Turn it off to work on one row while clicking around a scene."},
	{"name": "eventsheets/editor/colour_values_read_as", "default": "As written", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "As written,Hex,RGB 0-255,RGB 0-1,HSV,Name",
		"doc": "How a colour value reads on a row: As written (the form you typed it in, the call around a hex or a name dropped), Hex, RGB 0-255, RGB 0-1, HSV or Name. It changes the words on the row only; the file is never touched. A form that cannot say a colour (hex and 0-255 stop at 1) falls back to as written."},
	{"name": "eventsheets/project/vocabulary_doc_path", "default": "res://EVENTSHEETS-VOCABULARY.md", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE, "hint_string": "*.md",
		"doc": "Where Tools → Vocabulary Doc writes the generated project reference."},
	{"name": "eventsheets/theme/default_theme", "default": "", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res",
		"doc": "The theme file every sheet wears unless it chose a look of its own. Empty (the default) matches the editor's own colours. View > Sheet theme > Use For Every Sheet fills it from the theme a sheet wears."},
	{"name": "eventsheets/project/vocabulary_version", "default": "", "type": TYPE_STRING,
		"doc": "The vocabulary version this project's sheets were last edited under. Written when a sheet is saved and only when it changes; commit it - it is what lets a sheet's head band say \"since 0.14\" instead of just \"these rows have a newer spelling\". Blank on a project that has never carried it, which changes nothing except that the band stops naming a version."},
	{"name": "eventsheets/project/templates_dir", "default": "res://eventsheet_templates", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_DIR,
		"doc": "Sheets in this folder join the New… menu as project templates."},
	{"name": "eventsheets/project/snippets_dir", "default": "res://eventsheet_snippets", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_DIR,
		"doc": "Row snippets live here (Save Selection as Snippet… / Insert Snippet…)."},
	{"name": "eventsheets/project/docs_dir", "default": "res://eventsheet_docs", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_DIR,
		"doc": "Your project's own .md guides live here and join the Manual's tree (Menu ▸ Manual…)."},
	# Ask (View ▸ Ask…): plain words in, PROPOSED rows out. Off by default, and off means nothing
	# leaves this machine. Turning it on needs an endpoint of your choosing as well - an "on" with
	# nowhere to ask stays off. Nothing is ever sent without pressing Ask, and nothing is ever
	# applied without pressing "Add these events".
	{"name": "eventsheets/ask/mode", "default": "off", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "off,your own key,a local model",
		"doc": "Whether View ▸ Ask may send anything at all. Off is the default and sends nothing, ever."},
	{"name": "eventsheets/ask/endpoint", "default": "", "type": TYPE_STRING,
		"doc": "An HTTP endpoint that speaks the common chat format. Yours to choose - a hosted one, or one running on this machine."},
	{"name": "eventsheets/ask/model", "default": "", "type": TYPE_STRING,
		"doc": "The model name that endpoint expects."},
	# The key is NOT a project setting: project.godot is committed. It lives in Editor Settings
	# (eventsheets/ask/api_key) with EVENTSHEETS_ASK_API_KEY as the fallback.
	# Which folders the Project Doctor's audit is about. Empty means "all of them", which is what the
	# audit did before this setting existed - a project that declares nothing sees no change at all.
	{"name": "eventsheets/doctor/skipped_folders", "default": DEFAULT_SKIPPED_FOLDERS, "type": TYPE_PACKED_STRING_ARRAY,
		"doc": "Folders the Project Doctor does not audit, by name - matched at any depth, the way addons/ always has been. A test tree, a build-tool tree or a folder of imported samples is code nobody is going to fix a finding in, and walking it is most of what a large audit costs. Empty by default: every folder outside addons/ is audited."},
	# The four the Manual and the Doctor tell a reader to turn on. Each default is what its reader
	# already assumes when the key is absent, so registering them writes nothing to project.godot.
	{"name": "eventsheets/angles/default_unit", "default": "degrees", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "degrees,radians",
		"doc": "What a bare number means in an angle field: degrees (the default) or radians. It changes what is written from then on and never re-reads a value already stored; a value with its unit said (45 deg, 1.2 rad) or written as PI/4 always keeps its own unit."},
	{"name": "eventsheets/doctor/caption_sounds", "default": false, "type": TYPE_BOOL,
		"doc": "Ask the Project Doctor to note, per script, how many one-shot sounds play without a caption beside them, for players who cannot hear them. Off by default: a project that has not decided to caption its audio gets no notes."},
	{"name": "eventsheets/doctor/suggest_error_report", "default": true, "type": TYPE_BOOL,
		"doc": "Let the Project Doctor suggest sending a run's errors to a report file. Turn it off to say once that your game ignores its errors on purpose; the question is never asked again."},
	{"name": "eventsheets/vocabulary/extra_paths", "default": DEFAULT_EXTRA_PATHS, "type": TYPE_PACKED_STRING_ARRAY,
		"doc": "Extra scripts or folders whose code joins the picker's vocabulary, for code that has no class_name. A listed .gd file counts directly and a listed folder is searched in full. Empty by default: declared classes and autoloads are the safe automatic surface."},
	{"name": LEAVE_OUT_SETTING, "default": true, "type": TYPE_BOOL,
		"doc": LEAVE_OUT_DOC},
	{"name": "eventsheets/addons/composition_mode", "default": "allowed", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "allowed,off",
		"doc": "Whether sheets may include other sheets (policy gates, never bytes)."},
	{"name": "eventsheets/addons/max_include_depth", "default": 2, "type": TYPE_INT,
		"hint": PROPERTY_HINT_RANGE, "hint_string": "1,8,1",
		"doc": "How deep include chains may nest."},
	{"name": "eventsheets/addons/depth_overflow", "default": "warn", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "warn,error",
		"doc": "What happens past max_include_depth."},
	{"name": "eventsheets/addons/collision_policy", "default": "warn", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "warn,error,silent",
		"doc": "Symbol collisions between included sheets."},
	{"name": "eventsheets/addons/include_sources", "default": "anywhere", "type": TYPE_STRING,
		"doc": "Where includes may come from (\"anywhere\" or \"tagged:<tag>\")."},
	{"name": "eventsheets/addons/deprecated_tag_blocks", "default": "warn", "type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM, "hint_string": "warn,error,silent",
		"doc": "Including a sheet tagged deprecated."},
]


# The hover Project Settings shows for OPEN_SCRIPTS_SETTING. Godot reads a setting's hover from
# documentation, and a plugin's setting has none, so the settings hover plugin points the row at this
# member's doc comment instead - which must say exactly what OPEN_SCRIPTS_DOC says (a test holds the
# two together). Nothing reads or writes the member; the setting itself lives in ProjectSettings.
## When on, clicking a script in the FileSystem or the Inspector opens it as an event sheet you can edit, instead of in the Script editor. A script the sheet cannot read still opens in the Script editor. Off by default; right-click a script, then Open as Event Sheet, works either way.
## [code]eventsheets/editor/open_scripts_as_event_sheets[/code]
var open_scripts_as_event_sheets: bool = false

# The same for LEAVE_OUT_SETTING, whose hover must say exactly what LEAVE_OUT_DOC says.
## When on, an exported game does not carry the files of this plugin (addons/eventforge and addons/eventsheet), which a game does not need. A file of the plugin that your game uses is still exported, and the Output panel says which file of yours needs it. Turn it off to export them all.
## [code]eventsheets/export/leave_out_plugin_files[/code]
var leave_out_plugin_files: bool = true


## Registers every setting (idempotent; call at plugin load). Values equal to the
## initial value are never persisted into project.godot. Returns true when an old key was carried
## over to its new name, so the caller knows project.godot has a change worth saving.
static func register_all() -> bool:
	var renamed: bool = migrate_renamed()
	# Authoring shortcuts moved to Editor Settings > Shortcuts (EventSheetShortcuts),
	# so they are no longer registered as project settings.
	var definitions: Array[Dictionary] = DEFINITIONS.duplicate()
	for definition: Dictionary in definitions:
		var setting_name: String = str(definition.get("name"))
		if not ProjectSettings.has_setting(setting_name):
			ProjectSettings.set_setting(setting_name, definition.get("default"))
		ProjectSettings.set_initial_value(setting_name, definition.get("default"))
		ProjectSettings.add_property_info({
			"name": setting_name,
			"type": int(definition.get("type", TYPE_STRING)),
			"hint": int(definition.get("hint", PROPERTY_HINT_NONE)),
			"hint_string": str(definition.get("hint_string", "")),
		})
		ProjectSettings.set_as_basic(setting_name, bool(definition.get("basic", false)))
	return renamed


## Moves every [constant RENAMED_SETTINGS] old key the project still carries to its new key: the
## old value is kept unless the new key was already set, and the old key is erased either way.
## Writes nothing to disk; returns true when anything moved.
static func migrate_renamed() -> bool:
	var moved: bool = false
	for old_name: String in RENAMED_SETTINGS:
		if not ProjectSettings.has_setting(old_name):
			continue
		var new_name: String = str(RENAMED_SETTINGS[old_name])
		if not ProjectSettings.has_setting(new_name):
			ProjectSettings.set_setting(new_name, ProjectSettings.get_setting(old_name))
		ProjectSettings.set_setting(old_name, null)
		moved = true
	return moved
