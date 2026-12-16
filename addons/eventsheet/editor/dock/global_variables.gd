@tool
class_name EventSheetGlobalVariables
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")
# GLOBAL VARIABLES - one value the whole project shares.
#
# On the sheet a global is a row you add at the top of any sheet. In Godot it lives on an autoload,
# and that is deliberately kept as the truth: one place, no second variable system, nothing magic
# for the compiler to invent. What this file adds is the GESTURE - Add ▸ Global variable… from any
# sheet at all - plus the two readings that make a global visible where it is used rather than only
# where it is declared:
#
#   Add ▸ Global variable…  name / type / value / write into: [Game ▾]
#   ▸ Global variables used here    Score · Lives  (from Game)
#
# The writer does not poke at another file behind the user's back: it OPENS the autoload sheet the
# way the Include bar's "open as a sheet" opens anything, then adds the variable there through the
# ordinary undo funnel. So the line that lands is the line the Add variable dialog would have
# written, the user sees where their global went, and Ctrl+Z on that tab takes it back. A global made
# along the way is a project setting on Godot's own undo history: after the variable is undone,
# Edit > Undo takes the autoload entry out too, in that order, so the sheet never names a global that
# is already gone. The new script file stays on disk either way.

## What an autoload's script has to end in for the sheet to be able to write a variable into it.
const SHEET_EXTENSIONS: PackedStringArray = ["gd", "tres"]
## Read by path, and only for a project that autoloads a sheet: the first open of any other
## project never compiles the project-wide search.
const FIND_REFERENCES_PATH := "res://addons/eventsheet/editor/dock/find_references.gd"

## script path -> {"stamp": modified time, "declared": the scan}. See declared_globals.
static var _declared_cache: Dictionary = {}


## Every autoload the project has registered that the sheet can open, in project order:
## [{"name": "Game", "path": "res://game.gd"}]. Walking ProjectSettings is cheap enough to do per
## gesture and nothing caches it - the Project Settings dialog can add one at any moment.
static func autoload_sheets() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for property_info: Dictionary in ProjectSettings.get_property_list():
		var setting: String = str(property_info.get("name", ""))
		if not setting.begins_with("autoload/"):
			continue
		var singleton: String = setting.trim_prefix("autoload/").strip_edges()
		var path: String = str(ProjectSettings.get_setting(setting, "")).trim_prefix("*").strip_edges()
		if singleton.is_empty() or not SHEET_EXTENSIONS.has(path.get_extension()):
			continue
		found.append({"name": singleton, "path": path})
	return found


## The globals THIS sheet reads or writes: [{"autoload": "Game", "name": "Score"}], deduplicated and
## in the order a reader meets them. Derived from what the rows actually say, in the two spellings a
## row can say it in:
##
##   `Game.Score` in a parameter, an expression or a script block - one qualified string, which is
##   what a hand-written line and a typed expression both leave behind; and
##   the OBJECT column holding `Game` while another cell holds `Score` - which is what a PICKED row
##   stores, because the picker files the object and the property in separate parameters.
##
## The second spelling is only paired when the autoload actually declares that name, so a value cell
## reading `0` or a variable of this sheet's own can never be mistaken for a global. The list
## therefore cannot claim a global the file does not touch, and cannot miss one just because of how
## the row that uses it happens to be stored.
static func used_here(sheet: EventSheetResource) -> Array[Dictionary]:
	var used: Array[Dictionary] = []
	if sheet == null:
		return used
	var paths: Dictionary = {}
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in autoload_sheets():
		paths[str(entry.get("name", ""))] = str(entry.get("path", ""))
		names.append(str(entry.get("name", "")))
	if paths.is_empty():
		return used
	var fragments: Array = load(FIND_REFERENCES_PATH).text_fragments(sheet)
	# row -> the autoload its object column names. Gathered first, because the property cell can be
	# read before the object cell is.
	var owner_of_row: Dictionary = {}
	for fragment: Dictionary in fragments:
		if str(fragment.get("kind", "")) != "param":
			continue
		var cell: String = str(fragment.get("text", "")).strip_edges()
		if paths.has(cell):
			owner_of_row[fragment.get("row")] = cell
	var declared_by_owner: Dictionary = {}
	var seen: Dictionary = {}
	var pattern: RegEx = RegEx.new()
	# Members only: `Game.Score`, never `Game.add_score()` - a call is the autoload's verb, and the
	# folder is about VALUES. The trailing look-ahead is done by hand because RegEx has none here:
	# the match keeps the character after the name so an opening bracket can be rejected.
	pattern.compile("\\b(%s)\\.([A-Za-z_][A-Za-z0-9_]*)(.?)" % "|".join(names))
	for fragment: Dictionary in fragments:
		var text: String = str(fragment.get("text", ""))
		for found: RegExMatch in pattern.search_all(text):
			if found.get_string(3) == "(":
				continue
			_remember_global(used, seen, found.get_string(1), found.get_string(2))
		var owner: String = str(owner_of_row.get(fragment.get("row"), ""))
		if owner.is_empty() or str(fragment.get("kind", "")) != "param":
			continue
		var bare: String = text.strip_edges()
		if bare == owner or not bare.is_valid_identifier():
			continue
		if not declared_by_owner.has(owner):
			declared_by_owner[owner] = declared_names(str(paths[owner]))
		if (declared_by_owner[owner] as PackedStringArray).has(bare):
			_remember_global(used, seen, owner, bare)
	return used


## Appends one global to the running list unless it is already on it.
static func _remember_global(used: Array[Dictionary], seen: Dictionary, autoload_name: String,
		variable_name: String) -> void:
	var key: String = "%s.%s" % [autoload_name, variable_name]
	if seen.has(key):
		return
	seen[key] = true
	used.append({"autoload": autoload_name, "name": variable_name})


## Just the NAMES an autoload declares, for the membership test above.
static func declared_names(script_path: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in declared_globals(script_path):
		names.append(str(entry.get("name", "")))
	return names


## The folded head folder's note: "Score · Lives  (from Game)", or "" when the file touches none.
## Two autoloads read as "Score · Lives  (from Game, Save)" - the source is part of the answer,
## because a reader who wants to change one has to know which file to open.
static func used_here_note(used: Array[Dictionary]) -> String:
	if used.is_empty():
		return ""
	var names: PackedStringArray = PackedStringArray()
	var sources: PackedStringArray = PackedStringArray()
	for entry: Dictionary in used:
		names.append(str(entry.get("name", "")))
		var source: String = str(entry.get("autoload", ""))
		if not source.is_empty() and not sources.has(source):
			sources.append(source)
	return EventSheetL10n.translate("%s  (from %s)") % [" · ".join(names), ", ".join(sources)]


## What an autoload DECLARES, read straight off its script text: [{"name", "type", "value"}]. A light
## scan, not a lift - it answers the Object bar's hover ("Score = 0") for a file nobody has opened,
## and being wrong about an exotic declaration costs a hover note, never a written line.
static func declared_globals(script_path: String) -> Array[Dictionary]:
	var declared: Array[Dictionary] = []
	if not FileAccess.file_exists(script_path):
		return declared
	# The row builder asks this once per autoload per REBUILD, so the read is keyed by the file's
	# modified time: an autoload that has not been touched costs a stat, not a parse, and one that
	# has is re-read on the very next rebuild. Never a plain cache - a stale global list would say
	# "not declared on Game" about a variable the user just added.
	var stamp: int = FileAccess.get_modified_time(script_path)
	var cached: Variant = _declared_cache.get(script_path)
	if cached is Dictionary and int((cached as Dictionary).get("stamp", -1)) == stamp:
		return (cached as Dictionary).get("declared", declared)
	var text: String = FileAccess.get_file_as_string(script_path)
	var pattern: RegEx = RegEx.new()
	pattern.compile("^(?:@export[^\\n]*\\n)?(?:static )?(?:var|const) +([A-Za-z_][A-Za-z0-9_]*) *(?::=|: *([A-Za-z0-9_\\[\\], ]+?) *=|=) *(.+)$")
	for line: String in text.split("\n"):
		# Members only: a `var` inside a function is indented, and is nobody else's global.
		if line.begins_with("\t") or line.begins_with(" "):
			continue
		var found: RegExMatch = pattern.search(line)
		if found == null:
			continue
		declared.append({
			"name": found.get_string(1),
			"type": found.get_string(2).strip_edges(),
			"value": found.get_string(3).strip_edges()
		})
	_declared_cache[script_path] = {"stamp": stamp, "declared": declared}
	return declared


## One global's value for a hover: "Score = 0", or just the name when the file does not say.
static func hover_text(autoload_name: String, variable_name: String, declared: Array[Dictionary]) -> String:
	for entry: Dictionary in declared:
		if str(entry.get("name", "")) == variable_name:
			return "%s.%s = %s" % [autoload_name, variable_name, str(entry.get("value", ""))]
	return "%s.%s" % [autoload_name, variable_name]


# ── The gesture (editor only) ──────────────────────────────────────────────────────────────────

var _dock: Control = null
var _dialog: ConfirmationDialog = null
var _name_edit: LineEdit = null
var _type_picker: OptionButton = null
var _value_edit: LineEdit = null
var _target_picker: OptionButton = null
var _preview: Label = null
var _new_sheet_note: EventSheetPopupUI.StateNote = null


func init(dock: Control) -> void:
	_dock = dock


## Add ▸ Global variable… (V). Offered on ANY sheet: a global belongs to the project, so the sheet
## you happen to be looking at is never the reason you cannot declare one.
func open() -> void:
	if _dock == null or not _dock.is_inside_tree():
		return
	_build_dialog()
	_refresh_targets()
	_name_edit.text = ""
	_value_edit.text = "0"
	_type_picker.selected = 0
	_refresh_preview()
	EventSheetWindowPlacement.popup_centered(_dialog, Vector2i(int(EventSheetPalette.scaled_f(460.0)), int(EventSheetPalette.scaled_f(280.0))))
	_name_edit.grab_focus()


func _build_dialog() -> void:
	if _dialog != null:
		return
	var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Add global variable"), Vector2i.ZERO,
		_dock, EventSheetL10n.translate("Add"), _on_confirmed, true)
	_dialog = parts["window"]
	var form: VBoxContainer = parts["box"]
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Score"
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh_preview())
	_dialog.register_text_enter(_name_edit)
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Name"), _name_edit))
	_type_picker = OptionButton.new()
	for word: String in EventSheetVariableSentence.TYPE_WORD_ORDER:
		_type_picker.add_item(EventSheetL10n.translate(word))
		_type_picker.set_item_metadata(_type_picker.item_count - 1,
			str(EventSheetVariableSentence.TYPE_WORD_TO_GDSCRIPT.get(word, "Variant")))
	_type_picker.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Type"), _type_picker))
	_value_edit = LineEdit.new()
	_value_edit.text_changed.connect(func(_text: String) -> void: _refresh_preview())
	_dialog.register_text_enter(_value_edit)
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Value"), _value_edit))
	_target_picker = OptionButton.new()
	_target_picker.item_selected.connect(func(_index: int) -> void:
		_refresh_preview()
		_new_sheet_note.say(EventSheetL10n.translate("This makes a new global sheet and adds it to Project Settings > Globals. Ctrl+Z takes the variable out; Edit > Undo in Godot then takes the global out of Project Settings. The new file stays.")
			if (_target_picker.get_item_metadata(_index) as Dictionary).is_empty() else "", EventSheetPopupUI.TONE_WARNING))
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Write into"), _target_picker))
	_new_sheet_note = EventSheetPopupUI.StateNote.new()
	form.add_child(_new_sheet_note)
	_preview = Label.new()
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A width of its own: with none, the first layout wraps it a letter a line and the window opens
	# twice the height of its form.
	_preview.custom_minimum_size.x = EventSheetPalette.scaled_f(EventSheetPopupUI.HINT_WRAP_WIDTH)
	form.add_child(EventSheetPopupUI.panel_section(_preview))
	form.add_child(EventSheetPopupUI.hint_label(EventSheetL10n.translate(
		"A global lives on an autoload - one file the whole project can read.")))
	EventSheetL10n.apply_to(_dialog)


func _refresh_targets() -> void:
	_target_picker.clear()
	for entry: Dictionary in autoload_sheets():
		_target_picker.add_item("%s  (%s)" % [str(entry.get("name", "")), str(entry.get("path", "")).get_file()])
		_target_picker.set_item_metadata(_target_picker.item_count - 1, entry)
	_target_picker.add_item(EventSheetWords.new_global_sheet_label())
	_target_picker.set_item_metadata(_target_picker.item_count - 1, {})
	_target_picker.selected = 0


## The row the sheet will show, live, in the shape - the same preview the Add variable dialog
## gives, because the dialog's whole job is to write one row.
func _refresh_preview() -> void:
	var word: String = str(EventSheetVariableSentence.TYPE_WORD_ORDER[maxi(_type_picker.selected, 0)])
	_preview.text = "%s %s = %s" % [
		EventSheetVariableSentence.chip_text(EventSheetVariableSentence.SCOPE_GLOBAL, word),
		_name_edit.text.strip_edges() if not _name_edit.text.strip_edges().is_empty() else "Score",
		_value_edit.text.strip_edges()
	]


func _on_confirmed() -> void:
	var picked: Dictionary = _target_picker.get_item_metadata(_target_picker.selected)
	add_global(_name_edit.text, str(_type_picker.get_item_metadata(_type_picker.selected)), _value_edit.text, picked)


## Writes one global into `target` ({} = "make me a global sheet"), the only path that puts a global
## anywhere. THIS dialog calls it with what its fields hold; the Add variable dialog calls it
## with what ITS fields hold when its Scope dropdown says Global - so a global written from either
## place lands as the same line, in the same file, under the same one undo step.
func add_global(raw_name: String, type_name: String, value_text: String, target: Dictionary) -> void:
	var variable_name: String = EventSheetIdentifierRules.sanitize(raw_name)
	if variable_name.is_empty() or not EventSheetIdentifierRules.is_valid(variable_name):
		_dock._set_status("\"%s\" can't be a variable name (letters/digits/underscores, not a GDScript keyword)." % raw_name, true)
		return
	var made_new: bool = target.is_empty()
	if made_new:
		# "New global sheet…". The project has no autoload to write into yet (or the reader wants a
		# second one), so make it here rather than sending them away to make it and come back.
		target = _create_global_sheet(variable_name)
		if target.is_empty():
			return
	var value: Variant = ReadingDoors.variable_dialog()._parse_default(type_name, value_text)
	var path: String = str(target.get("path", ""))
	# Open (or focus) the autoload as a sheet FIRST, then write into it through the ordinary funnel:
	# the user sees where their global went, and the undo step lands on the tab that owns the file.
	_dock._navigate.record_current()
	_dock._navigate.open_or_focus(path)
	# A .gd is read on a worker thread: an edit made before that ends is kept apart from the read and its
	# "Opening ..." line would cover the line this adds, so the write waits for the read (a few frames).
	while _dock.is_inside_tree() and _dock._open_progress.is_opening(path):
		await _dock.get_tree().process_frame
	_dock._navigate.open_or_focus(path)
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet == null or str(sheet.get("external_source_path")) != path:
		_dock._set_status("Open %s and add %s there - it could not be opened from here." % [path.get_file(), variable_name], true)
		return
	if _dock._perform_undoable_sheet_edit("Add global variable %s" % variable_name, func() -> bool:
			return write_global(_dock._current_sheet, variable_name, type_name, value)):
		_dock._refresh_after_edit()
		_dock._mark_dirty(("Added global variable %s to %s, a new autoload (see it in Project Settings > Globals > Autoload)." if made_new
			else "Added global variable %s to %s.") % [variable_name, str(target.get("name", ""))])
	else:
		_dock._set_status("%s already declares %s." % [str(target.get("name", "")), variable_name], true)


## Creates a fresh autoload sheet and registers it in the project's [autoload] list, returning the
## {name, path} entry the rest of the confirm path expects (or {} when it could not be made).
##
## Nothing new is invented here: it builds the sheet the Autoload starter builds, saves it where a
## Godot project keeps its globals, and registers it through the SAME _register_autoload_entry() the
## compile-and-register path the dock owns - so a sheet made this way is indistinguishable from one
## made by hand, and the autoload stays the single truth about where a global lives.
##
## The name is chosen rather than asked for, because the dialog's question is "what global do you
## want", not "what shall the file be called" - and a second one lands as Globals2, Globals3, so the
## gesture never fails on a name that is taken. Rename it later like any other sheet.
func _create_global_sheet(for_variable: String) -> Dictionary:
	var autoload_name: String = _fresh_global_name()
	var path: String = "res://%s.gd" % autoload_name.to_snake_case()
	var sheet: EventSheetResource = build_global_sheet(autoload_name, path)
	var problem: String = _dock._register_autoload_entry(sheet, path, true)
	if not problem.is_empty():
		_dock._set_status(problem, true)
		return {}
	# The reading caches which names are autoloads; a global added a moment ago has to read as one.
	EventSheetSentence.clear_autoload_cache()
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_dock._set_status("Made %s and added it as an autoload (Project Settings > Globals > Autoload) - %s will live there." % [path.get_file(), for_variable])
	return {"name": autoload_name, "path": path}


## The sheet a new global lives on. It carries NO class name: Godot refuses a script whose
## `class_name` equals the name of the autoload it is registered as ("Class hides an autoload
## singleton"), and the autoload name already addresses the script project-wide.
static func build_global_sheet(autoload_name: String, path: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.autoload_mode = true
	sheet.autoload_name = autoload_name
	sheet.host_class = "Node"
	sheet.class_description = "Project-wide values every sheet can read and write by name. Registered as an autoload: Project Settings > Globals > Autoload."
	return sheet


## The index just past the leading head lines of an opened .gd: blank lines, comments, annotations,
## `extends` and `class_name`. 0 for a sheet that has none.
static func _after_head(sheet: EventSheetResource) -> int:
	var index: int = 0
	while index < sheet.events.size():
		var raw: RawCodeRow = sheet.events[index] as RawCodeRow
		if raw == null:
			break
		var line: String = raw.code.strip_edges()
		if not (line.is_empty() or line.begins_with("#") or line.begins_with("@") or line.begins_with("extends ") or line.begins_with("class_name ")):
			break
		index += 1
	return index


## The first `Globals`, `Globals2`, `Globals3`… that is neither a registered autoload nor a file on
## disk, so the gesture never fails on a name somebody already used.
func _fresh_global_name() -> String:
	var taken: Dictionary = {}
	for entry: Dictionary in autoload_sheets():
		taken[str(entry.get("name", ""))] = true
	var attempt: int = 1
	while attempt < 100:
		var candidate: String = "Globals" if attempt == 1 else "Globals%d" % attempt
		if not taken.has(candidate) and not ProjectSettings.has_setting("autoload/%s" % candidate) \
				and not FileAccess.file_exists("res://%s.gd" % candidate.to_snake_case()):
			return candidate
		attempt += 1
	return "Globals"


## Appends the global to the autoload sheet as an ordinary member variable - the same LocalVariable
## the Add variable dialog places, so the emitted `var` line is identical either way. Refuses a name
## the file already declares rather than shadowing it.
static func write_global(sheet: EventSheetResource, variable_name: String, type_name: String,
		value: Variant) -> bool:
	if sheet == null or variable_name.is_empty():
		return false
	for entry: Variant in sheet.events:
		var existing: LocalVariable = entry as LocalVariable
		if existing != null and existing.name == variable_name:
			return false
	if sheet.variables.has(variable_name):
		return false
	var variable: LocalVariable = LocalVariable.new()
	variable.name = variable_name
	variable.type_name = type_name
	variable.default_value = value
	# A global is read and written by other files, never by the Inspector - an @export on it would
	# claim it is a per-instance designer knob, which is the one thing a global is not.
	variable.exported = false
	# Straight after the declarations already at the top of the file, so the head stays one block.
	# A file with no declarations yet starts after its head (extends, class_name, annotations and doc
	# lines), never above it: a `var` ahead of `extends` is a parse error.
	var insert_at: int = _after_head(sheet)
	for index: int in range(sheet.events.size()):
		if sheet.events[index] is LocalVariable:
			insert_at = index + 1
	# A `##` line straight above a declaration reads as that declaration's own doc, so the class doc
	# a head may end on is parted from the first variable by a blank line.
	if insert_at > 0 and insert_at == _after_head(sheet) and sheet.events[insert_at - 1] is RawCodeRow \
			and (sheet.events[insert_at - 1] as RawCodeRow).code.strip_edges().begins_with("##"):
		var gap: RawCodeRow = RawCodeRow.new()
		gap.code = ""
		sheet.events.insert(insert_at, gap)
		insert_at += 1
	sheet.events.insert(insert_at, variable)
	return true
