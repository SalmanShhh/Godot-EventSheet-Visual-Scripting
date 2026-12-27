# Godot EventSheets - RENAME, with everything it touches listed before it touches any of it.
#
# A function's own head row offers Rename, and so does a variable's menu, and the first thing the
# reader sees is not a text field with an OK button: it is the list. Every row of this sheet that
# calls the name, as the words it says now beside the words it would say. Every other file in the
# project that calls it by that name, named, counted, and marked as one this will not touch. Only
# then the button.
#
# NEVER ON OPEN, NEVER ON SAVE. Nothing here happens by itself. A rename is one edit a person
# approved after reading what it would do, applied through the sheet's own undo funnel, so one
# Ctrl+Z puts the whole of it back.
#
# WHAT IT WILL NOT TOUCH, AND WHY IT SAYS SO. The callers index answers BY NAME: a file listed here
# may be calling a different function that happens to share the spelling, and the index cannot tell.
# Being plainly approximate about who calls something costs a reader one glance; being quietly wrong
# about it costs them a broken game. So other files are listed with their counts and left exactly as
# they are, and the receipt says which ones under their own heading rather than in a note afterwards.
# A rename that claimed "6 rows in 3 sheets" and touched four would be worse than saying nothing.
#
# AND WHAT IT WILL WRITE OUTSIDE THIS SHEET, under its own heading too. A sheet that INCLUDES this
# one is rewritten and SAVED by the shipped includers pass - a closed file, written to disk, outside
# the one Ctrl+Z the status line promises. Those files used to be reported only afterwards, which is
# the same defect as the counts above with the sign reversed: the receipt listed less than the button
# touched. They are named before the button exists, and the sentence says they are saved rather than
# undone.
#
# THE SECOND GESTURE IT DRAWS is the door under an outside rename: a row whose name was renamed out
# from under it, and the file's own last save proving what the name became. Same receipt, same
# funnel, same rule that what is shown is what lands - which is why it is this file and not a second
# one that draws it.
#
# The receipt builders are STATIC AND PURE, so the words a reader is shown are pinned by the suite
# rather than assumed.
@tool
class_name EventSheetRenameReceipt
extends RefCounted

const SAVE_CHOICES := preload("res://addons/eventforge/compiler/save_choices.gd")
const FUNCTION_LOCKS := preload("res://addons/eventsheet/editor/interaction/function_locks.gd")
## Reads the project's scenes and resources as text: loaded by path, only when a variable rename opens.
const SCENE_VALUES_PATH: String = "res://addons/eventsheet/editor/dock/scene_values.gd"

## The least width of the window and of its Changes tree's height, at 1x.
const WINDOW_WIDTH := 480.0
const TREE_HEIGHT := 236.0
## More other files than this are listed folded: one line each.
const FILES_SHOWN_OPEN := 5
const OTHER_FILES_PATH: String = "res://addons/eventsheet/editor/dock/rename_other_files.gd"

var _dock: Node = null
var _dialog: ConfirmationDialog = null
var _name_edit: LineEdit = null
## What is wrong with the typed name, one line under it. Hidden while nothing is.
var _problem: EventSheetPopupUI.StateNote = null
var _changes_label: Label = null
## Every match, grouped by file. Ticked is what the button writes; unticked is named and left.
var _tree: Tree = null
var _old_name: String = ""
## The other files that call this name, read ONCE when the dialog opens rather than per keystroke -
## the walk imports every project script that mentions the word, which is not a thing to do while
## somebody is typing.
var _elsewhere: Array[Dictionary] = []
## How many files of the shipped behaviour packs say the name and were left out of that list.
var _left_out: int = 0
## The lines of other scripts the tree offers, as their tree items.
var _other_lines: Array[TreeItem] = []
## The ticks a person changed, "path:line" -> bool, kept while the tree is redrawn under their typing.
var _chosen: Dictionary = {}
var _scenes_left: int = 0
## The outside-rename door's finding, held only while its own confirm is open.
var _finding: Dictionary = {}
## Reads this sheet's rows for the rename, made when the window opens.
var _reader: RefCounted = null
## The sheets that INCLUDE this one and say the name - the files the button will rewrite and save.
## Re-read whenever the typed name changes, because a name nothing over there says is a file this
## will not write.
var _includers: PackedStringArray = PackedStringArray()
## Every sheet that includes this one, found once per opening, null until asked for.
var _including: Variant = null
## The scenes and resources that store a value for the variable being renamed: found once, when the
## window opens, by reading their text (nothing is loaded). They are rewritten with the rename, in the
## same undo step, except the ones listed unticked, which are left as they are.
var _scene_scan: Dictionary = {}
var _scenes_note: Label = null
## The short warnings under the tree, one line each, shown only when they apply.
var _saved_at_once_note: EventSheetPopupUI.StateNote = null
var _callers_note: EventSheetPopupUI.StateNote = null
var _scenes_left_note: EventSheetPopupUI.StateNote = null
## Shown when the variable has a Save choice: what the rename does to values players already saved,
## and the one-time fallback read that keeps them loading.
var _saved_box: Control = null
var _saved_note: EventSheetPopupUI.StateNote = null
var _keep_old: CheckBox = null


func init(dock: Node) -> void:
	_dock = dock


## Opens Rename over one of this sheet's functions or variables, the field holding `typed` when a
## table cell already took the new name. Nothing is changed until the button.
func open(function_name: String, typed: String = "") -> void:
	if _dock == null or _dock._current_sheet == null:
		return
	_old_name = function_name.strip_edges()
	if _old_name.is_empty():
		return
	_finding = {}
	_including = null
	_reader = reader_of(_dock._current_sheet, _old_name)
	var split: Dictionary = split_elsewhere(EventSheetFindReferences.find_in_project_rows(_old_name),
		str(_dock._current_sheet_path), own_markers(_dock._current_sheet, str(_dock._current_sheet_path)),
		func(path: String) -> String: return FileAccess.get_file_as_string(path))
	_chosen.clear()
	_elsewhere = split["listed"]
	_left_out = int(split["left_out"])
	_build_dialog()
	_keep_old.button_pressed = false
	_name_edit.editable = true
	_name_edit.text = typed if not typed.is_empty() else _old_name
	_scene_scan = {}
	_fill()
	if _dock.is_inside_tree():
		EventSheetPopupUI.popup_fitted(_dialog)
		_name_edit.grab_focus()
		_name_edit.select_all()
	_look_through_scenes()


## Opens the same receipt for an outside rename the file itself proved - the door under a row whose
## name went away while somebody was renaming it somewhere else. The new name is not typed here: it
## is what the save said, and a field the reader could edit would turn evidence back into a guess.
func open_for_finding(finding: Dictionary) -> void:
	if _dock == null or _dock._current_sheet == null:
		return
	_finding = finding
	_including = null
	_old_name = str(finding.get("subject", ""))
	_chosen.clear()
	_elsewhere = []
	_left_out = 0
	_build_dialog()
	_scene_scan = {}
	_keep_old.button_pressed = false
	_scenes_note.visible = false
	_name_edit.text = str(finding.get("to", ""))
	_name_edit.editable = false
	_fill()
	if _dock.is_inside_tree():
		EventSheetPopupUI.popup_fitted(_dialog)


## Every row of one sheet that says `old_name`, as the words it says now beside the words it would
## say. Two lines never merge into one: a receipt whose rows are counted but not shown is a count.
static func row_lines(sheet: EventSheetResource, old_name: String,
		new_name: String, reader: RefCounted = null) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if sheet == null or old_name.strip_edges().is_empty():
		return lines
	# A sheet variable's declaration is not a row, and it is the first thing the button renames.
	if sheet.variables.has(old_name):
		lines.append("var %s → var %s" % [old_name, new_name])
	# A function's head is the same: not a row that says the name but the line that declares it, and
	# the button renames it first. Without it, a function nothing in its own file calls read "rewrites
	# the 0 row(s) in this sheet" while the button went on to rewrite its declaration.
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null and event_function.function_name == old_name:
			var head: String = EventSheetCompiler._function_header_line(event_function)
			lines.append("%s → %s" % [head, EventSheetRefactor.rename_in_code(head, old_name, new_name)])
	var asked: RefCounted = reader if reader != null else reader_of(sheet, old_name)
	asked.new_name = new_name
	lines.append_array(asked.lines_apart(sheet))
	# A row that says the name in quotes, or on another object, is not rewritten, so it is not listed
	# here (mention_lines lists it under its own heading).
	for reference: Dictionary in _references(sheet, old_name, asked):
		if str(reference["reads"]) == RENAMED:
			var before: String = str(reference["preview"]).strip_edges()
			lines.append("%s → %s" % [before, EventSheetRefactor.rename_in_code(before, old_name, new_name)])
	return lines


## The rows of one sheet that say the name and are left exactly as they are, as written: only inside a
## text in quotes, or with `elsewhere` only on another object or in a node path.
static func mention_lines(sheet: EventSheetResource, old_name: String, elsewhere: bool = false,
		reader: RefCounted = null) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if sheet == null or old_name.strip_edges().is_empty():
		return lines
	for reference: Dictionary in _references(sheet, old_name, reader):
		if str(reference["reads"]) == (ELSEWHERE if elsewhere else QUOTED):
			lines.append(_shown_where(reference))
	return lines


## A value that is only the name reads as nothing by itself: the row's whole line is shown for it.
static func _shown_where(reference: Dictionary) -> String:
	var said: String = str(reference["preview"]).strip_edges()
	if reference.get("ace") == null or said != str(reference["symbol"]):
		return said
	var ace: Resource = reference["ace"]
	var line: String = EventSheetActionCodegen.generate_action(ace as ACEAction) if ace is ACEAction \
		else EventSheetConditionCodegen.generate_condition(ace as ACECondition)
	return said if line.is_empty() else line


## What a rename does to one place that says the name.
const RENAMED := "renamed"
const QUOTED := "quoted"
const ELSEWHERE := "elsewhere"


## Every place of the sheet that says the name, each with what the rename makes of it under "reads" -
## asked of the reading the button's rename uses, with the row's own declarations around it.
static func _references(sheet: EventSheetResource, old_name: String, reader: RefCounted) -> Array:
	var found: Array = []
	var asked: RefCounted = reader if reader != null else reader_of(sheet, old_name)
	for reference: Dictionary in EventSheetFindReferences.find_in_sheet(sheet, old_name):
		if str(reference.get("preview", "")).strip_edges().is_empty():
			continue
		reference["symbol"] = old_name
		asked.at_row(reference.get("row") as Resource)
		if str(reference.get("kind", "")) in ["comment", "group", "local"]:
			reference["reads"] = RENAMED
		elif str(reference.get("kind", "")) == "default":
			# Read in the function's whole line, because a parameter before it may wear the name.
			var span: Vector2i = reference["span"]
			var written: Array = Array(asked.uses(str(reference["head"]))["mine"]).filter(func(at: int) -> bool: return at >= span.x and at < span.y)
			reference["reads"] = RENAMED if not written.is_empty() \
				else QUOTED if _only_in_text(str(reference["text"]), old_name) else ELSEWHERE
		elif reference.get("ace") != null:
			var held: Dictionary = asked.in_value(reference["ace"], str(reference["field"]))
			reference["reads"] = RENAMED if int(held["mine"]) > 0 else ELSEWHERE if int(held["left"]) > 0 \
				and not _only_in_text(str(reference["text"]), old_name) else QUOTED if _only_in_text(str(reference["text"]), old_name) else ELSEWHERE
		else:
			var said: Dictionary = asked.uses(str(reference["text"]))
			reference["reads"] = RENAMED if not (said["mine"] as PackedInt32Array).is_empty() \
				else QUOTED if _only_in_text(str(reference["text"]), old_name) else ELSEWHERE
		found.append(reference)
	return found


## What reads this sheet's rows for a rename of `old_name`: made once per window, it compiles the sheet.
static func reader_of(sheet: EventSheetResource, old_name: String) -> RefCounted:
	var names: GDScript = EventSheetRefactor.code_names()
	var reader: RefCounted = names.of(names.MEMBER, old_name, old_name, sheet.custom_class_name.strip_edges())
	reader.look(sheet)
	return reader


## True when `text` says `old_name` only inside quotes, never in code.
static func _only_in_text(text: String, old_name: String) -> bool:
	var plain: String = str(EventSheetRefactor.code_names().read(text)["plain"])
	return RegEx.create_from_string("(*UCP)\\b%s\\b" % old_name).search(plain) == null \
		and RegEx.create_from_string("(*UCP)[\"'][^\"']*\\b%s\\b" % old_name).search(text) != null


## The same matches as row_lines, one for one, each spoken as the line of code its row writes: a match
## held in one value of a row reads as the bare name otherwise, four times over. A match whose row has no
## line of its own keeps the words row_lines gave it.
static func shown_lines(sheet: EventSheetResource, old_name: String, new_name: String, reader: RefCounted = null) -> PackedStringArray:
	var asked: RefCounted = reader if reader != null else reader_of(sheet, old_name)
	var lines: PackedStringArray = row_lines(sheet, old_name, new_name, asked)
	var rows: Array = []
	for reference: Dictionary in _references(sheet, old_name, asked):
		if str(reference["reads"]) == RENAMED:
			rows.append(reference)
	if rows.is_empty():
		return lines
	var code: PackedStringArray = str(asked.echo.get("output", "")).split("\n")
	var source_map: Array = asked.echo.get("source_map", []) as Array
	var taken: Dictionary = {}
	var first: int = lines.size() - rows.size()
	asked.new_name = new_name
	for index: int in rows.size():
		var row: Resource = (rows[index] as Dictionary).get("row", null) as Resource
		if row == null:
			continue
		asked.at_row(row)
		var span: Vector2i = EventSheetLineRowMapper.range_for_resource(source_map, row)
		if str((rows[index] as Dictionary)["kind"]) == "default":
			span = _head_lines(code, str((rows[index] as Dictionary)["head"]))
		for line_number: int in range(maxi(span.x, 1), mini(span.y, code.size()) + 1):
			var said: String = code[line_number - 1].strip_edges()
			if taken.has(line_number) or asked.own_lines.has(said) or (asked.uses(said)["mine"] as PackedInt32Array).is_empty():
				continue
			taken[line_number] = true
			lines[first + index] = "%s → %s" % [said, asked.text(said)]
			break
	return lines


## The first and last line of the code that a function's own line takes, counted from 1.
static func _head_lines(code: PackedStringArray, head: String) -> Vector2i:
	var written: PackedStringArray = head.split("\n")
	for index: int in range(code.size() - written.size() + 1):
		if code.slice(index, index + written.size()) == written:
			return Vector2i(index + 1, index + written.size())
	return Vector2i.ZERO


## The node half of the same receipt: the reference as the rows write it, the reference they would
## write, and how many of them there are.
##
## Counted BY DOING IT, on a throwaway copy of the sheet, through the very function the button runs.
## A count worked out any other way is a second implementation of the rewrite, and a receipt that
## promised four rows while the button moved five would be the version of this feature nobody trusts.
static func node_lines(sheet: EventSheetResource, from_reference: String,
		to_reference: String) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if sheet == null or from_reference.is_empty() or to_reference.is_empty():
		return lines
	var copy: EventSheetResource = sheet.duplicate(true)
	if copy == null:
		return lines
	var moved: int = EventSheetRefactor.replace_node_reference(copy.events, from_reference,
		to_reference)
	for entry: Variant in copy.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null:
			moved += EventSheetRefactor.replace_node_reference(
				event_function.events if not event_function.events.is_empty()
					else event_function.rows, from_reference, to_reference)
	for _hit: int in moved:
		lines.append("%s → %s" % [from_reference, to_reference])
	return lines


## The words a file has to contain to be pointing at THIS script: its path and, when it declares one, its
## class name. The name index only knows that a row somewhere says the word, never whose member it is.
static func own_markers(sheet: EventSheetResource, own_path: String) -> PackedStringArray:
	var markers: PackedStringArray = PackedStringArray([own_path])
	if sheet != null and not sheet.custom_class_name.is_empty():
		markers.append(sheet.custom_class_name)
	return markers


## The other files that say this name, sorted by path so two machines draw the same receipt, as
## {"listed": [{path, count}], "left_out": how many were not listed}. `found` is the index's answer
## ([{sheet, count}]); `source_of` reads a file's text. The sheet being renamed is left out of its own
## list. A file in a shipped behaviour pack folder is listed only when its text refers to this script
## (one of `markers`): a pack has variables and functions of its own, `speed` among them, and the index
## cannot tell its `speed` from the one being renamed, so a bare match there says nothing about this script.
static func split_elsewhere(found: Array, own_path: String, markers: PackedStringArray,
		source_of: Callable) -> Dictionary:
	var listed: Array[Dictionary] = []
	var left_out: int = 0
	for entry: Dictionary in found:
		var path: String = str(entry.get("sheet", ""))
		if path.is_empty() or path == own_path:
			continue
		if FUNCTION_LOCKS.is_shipped_pack_file(path) and not _refers_to(str(source_of.call(path)), markers):
			left_out += 1
			continue
		listed.append({"path": path, "count": int(entry.get("count", 0))})
	listed.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return str(left["path"]) < str(right["path"]))
	return {"listed": listed, "left_out": left_out}


static func _refers_to(text: String, markers: PackedStringArray) -> bool:
	for marker: String in markers:
		if not marker.is_empty() and text.contains(marker):
			return true
	return false


## One line per other file that says the name and is left exactly as it is, with its count.
static func elsewhere_lines(others: Array[Dictionary]) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in others:
		lines.append(EventSheetL10n.translate("%s - %d row(s)") % [
			str(entry["path"]).get_file(), int(entry["count"])])
	return lines


## One line per sheet that includes this one and says the name. These are the files the button writes OUTSIDE this sheet's undo step, so they are named
## rather than counted.
static func includer_lines(includers: PackedStringArray) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for path: String in includers:
		lines.append(path.get_file())
	return lines


## The one sentence behind the Changes label: who calls this name, how much of it moves, and what is written
## outside this sheet. It leads with the files because that is the fact a reader is deciding on -
## "am I about to break enemy.gd" - and it ends with the part that is not about undo, because a
## closed sheet this rewrites is saved to disk and Ctrl+Z here does not reach it.
static func summary_text(here: int, others: Array[Dictionary],
		includers: PackedStringArray = PackedStringArray(), left_out: int = 0) -> String:
	var written: String = "" if includers.is_empty() \
		else EventSheetL10n.translate(" %d sheet(s) that include this one are rewritten and SAVED, which one Ctrl+Z here does not undo.") % includers.size()
	if left_out > 0:
		written = EventSheetL10n.translate(" %d file(s) of the behaviours that ship with this plugin also say that name, and nothing in them refers to this script, so they are not listed.") % left_out + written
	if others.is_empty():
		return EventSheetL10n.translate("%d row(s) in this sheet, and nothing else in the project calls it by that name.") % here + written
	var names: PackedStringArray = PackedStringArray()
	var rows: int = 0
	for entry: Dictionary in others:
		names.append(str(entry["path"]).get_file())
		rows += int(entry["count"])
	# A common name is called from hundreds of files: the sentence names three and counts the rest,
	# and the card under it lists every one.
	if names.size() > 3:
		names = names.slice(0, 3)
		names.append("+%d" % (others.size() - 3))
	return EventSheetL10n.translate("Called by %s - %d row(s) in %d other file(s). This rewrites the %d row(s) in this sheet and leaves those exactly as they are.") % [
		" · ".join(names), rows, others.size(), here] + written


## What renaming `old_name` does to values players already saved, in plain words - or "" when it has no
## Save choice that reads a value back (Never and Save only lose nothing). Players' values are stored
## under the variable's name, so the new name finds nothing until it is saved again.
static func left_behind_text(sheet: EventSheetResource, old_name: String) -> String:
	for variable: Dictionary in SAVE_CHOICES.variables_of(sheet):
		if variable["name"] == old_name and str(variable["choice"]) in ["auto", "load", "manual"]:
			return EventSheetL10n.translate("Values players already saved under %s will not load after the rename: their save files keep them under the old name.") % old_name
	return ""


## THE EDIT, through the one rename writer the inline name fields use too: one undoable step over
## this sheet - the declaration and every row that says the name - and then the shipped includers
## pass, which rewrites and saves the closed sheets that include this one. Nothing outside those is
## touched, which is what the receipt said before the button existed. The small receipt after it
## names the places it landed.
func confirm() -> void:
	if _dock == null or _dock._current_sheet == null:
		return
	if _is_node_gesture():
		_point_the_nodes(_name_edit.text.strip_edges())
		return
	var new_name: String = _name_edit.text.strip_edges()
	var old_name: String = _old_name
	# Kept inside the rename's own edit, so one Ctrl+Z takes back the name and the fallback together.
	var keep_old: Callable = func() -> void:
		SAVE_CHOICES.keep_loading(_dock._current_sheet, new_name, "", old_name)
	if _dock._rename.rename_everywhere(_old_name, new_name,
			keep_old if _saved_box.visible and _keep_old.button_pressed else Callable(), other_file_edits(new_name)):
		_dock._rename.show_done(_old_name, new_name)


## The node half of the same button: every row of this sheet that reaches the old node, pointed at
## the new one in one undoable step. It goes through the refactor core's token-safe replace, so
## `$Torch` never touches `$TorchHolder`.
func _point_the_nodes(new_reference: String) -> void:
	var moved: Array[int] = [0]
	if not _dock._perform_undoable_sheet_edit(
			EventSheetL10n.translate("Point rows at %s") % new_reference, func() -> bool:
				moved[0] = EventSheetRefactor.replace_node_reference(
					_dock._current_sheet.events, _old_name, new_reference)
				for entry: Variant in _dock._current_sheet.functions:
					var event_function: EventFunction = entry as EventFunction
					if event_function != null:
						moved[0] += EventSheetRefactor.replace_node_reference(
							event_function.events if not event_function.events.is_empty()
								else event_function.rows, _old_name, new_reference)
				return moved[0] > 0):
		_dock._set_status(EventSheetL10n.translate("\"%s\" appears nowhere in this sheet.")
			% _old_name, true)
		return
	_dock._set_status(EventSheetRenameRefactor.done_text(moved[0], PackedStringArray()))


func _build_dialog() -> void:
	if _dialog != null:
		return
	_dialog = ConfirmationDialog.new()
	_dialog.visible = false
	_dialog.ok_button_text = EventSheetL10n.translate("Rename")
	_dialog.confirmed.connect(confirm)
	_dock.add_child(_dialog)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(WINDOW_WIDTH)
	_dialog.add_child(box)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var name_label: Label = Label.new()
	name_label.text = EventSheetL10n.translate("New name") + ":"
	grid.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(_text: String) -> void: _fill())
	grid.add_child(_name_edit)
	_dialog.register_text_enter(_name_edit)
	_name_edit.keep_editing_on_text_submit = true
	var under: Control = Control.new()
	under.visible = false
	grid.add_child(under)
	_problem = _line_note()
	grid.add_child(_problem)
	_problem.visibility_changed.connect(func() -> void: under.visible = _problem.visible)
	_changes_label = EventSheetPopupUI.section_header(EventSheetL10n.translate("Changes:"))
	_changes_label.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(_changes_label)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.item_edited.connect(func() -> void:
		var item: TreeItem = _tree.get_edited()
		var place: Dictionary = item.get_metadata(0)
		_chosen["%s:%d" % [place["path"], int(place["line"])]] = item.is_checked(0)
		_draw_warnings(_scenes_left)
		_refresh_problem())
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_stylebox("panel", "TreeSecondary"):
		_tree.theme_type_variation = &"TreeSecondary"
	# Every word in it is already the reader's: names and code are never translated.
	_tree.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_tree.custom_minimum_size.y = EventSheetPalette.scaled_f(TREE_HEIGHT)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# A tick that cannot be clicked greys its whole line too, so the words are given their colour back.
	_tree.add_theme_color_override("font_disabled_color", theme.get_color("font_color", "Tree")
		if theme != null and theme.has_color("font_color", "Tree") else EventSheetPopupUI.text_color())
	box.add_child(_tree)
	_scenes_note = Label.new()
	_scenes_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scenes_note.custom_minimum_size.x = EventSheetPalette.scaled_f(WINDOW_WIDTH)
	_scenes_note.visible = false
	box.add_child(_scenes_note)
	_saved_at_once_note = _line_note()
	box.add_child(_saved_at_once_note)
	_callers_note = _line_note()
	box.add_child(_callers_note)
	_scenes_left_note = _line_note()
	box.add_child(_scenes_left_note)
	var saved_column: VBoxContainer = VBoxContainer.new()
	_saved_note = _line_note()
	saved_column.add_child(_saved_note)
	_keep_old = CheckBox.new()
	_keep_old.text = EventSheetL10n.translate("Keep loading the old name")
	_keep_old.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("The save code reads the old name once, while the new name has nothing saved yet. It is plain code at the end of the script."))
	saved_column.add_child(_keep_old)
	_saved_box = saved_column
	box.add_child(_saved_box)


func _line_note() -> EventSheetPopupUI.StateNote:
	var note: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(WINDOW_WIDTH - 80.0))
	note.plain = true
	return note


## Draws the matches for the name currently typed. What is ticked is what would land: the tree and the
## button read the same sheet and the same two names.
func _fill() -> void:
	_dialog.title = EventSheetL10n.translate("Rename %s") % _old_name
	var new_name: String = _name_edit.text.strip_edges()
	var node_gesture: bool = _is_node_gesture()
	var lines: PackedStringArray = node_lines(_dock._current_sheet, _old_name, new_name) \
		if node_gesture else row_lines(_dock._current_sheet, _old_name, new_name, _reader)
	# Worked out per NAME rather than once: a name nothing over there says is a file this will not
	# write, and listing it ticked anyway would be a receipt for an edit that does not happen.
	_includers = PackedStringArray() if node_gesture or new_name.is_empty() \
			or str(_dock._current_sheet_path).is_empty() \
		else _dock._rename.includers_of(_old_name, new_name,
			EventSheetProjectFind.list_project_sheets())
	_draw_tree(lines)
	# A node reference is not an identifier, so the identifier rules are not the ones that decide it:
	# what makes that gesture legal is the evidence behind it, which was decided before the door
	# appeared. Only a typed rename is held to the sheet's own naming rules.
	if node_gesture:
		_name_edit.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("The reference the scene's last save holds now, so it is not typed here."))
		_problem.say("")
		_dialog.get_ok_button().disabled = new_name.is_empty()
		return
	_name_edit.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("A snake_case name nothing else in this sheet uses."))
	# The name it opened with is no problem yet - nothing has been typed - so it only keeps the button off.
	_refresh_problem()


## What is wrong with the typed name, under the field: a name Rename cannot write keeps its button off.
func _refresh_problem() -> void:
	if _is_node_gesture():
		return
	var new_name: String = _name_edit.text.strip_edges()
	var problem: String = "" if new_name == _old_name else EventSheetRefactor.validate_new_name(_dock._current_sheet, _old_name, new_name)
	if problem.is_empty() and new_name != _old_name:
		# The outside-rename door made no reader of its own, so the writer makes one.
		if _including == null:
			_including = _dock._rename.sheets_including(EventSheetProjectFind.list_project_sheets())
		problem = _dock._rename.clash_line(_old_name, new_name, _reader if _finding.is_empty() else null, _including)
		if problem.is_empty():
			problem = _other_files_clash(new_name)
	_problem.say(problem)
	_dialog.get_ok_button().disabled = new_name == _old_name or not problem.is_empty()


## The same question for the ticked lines of the other scripts.
func _other_files_clash(new_name: String) -> String:
	if not new_name.is_valid_unicode_identifier():
		return ""
	var reader: GDScript = load(OTHER_FILES_PATH)
	var clash: GDScript = load(_dock._rename.CLASH_PATH)
	var ticked: Dictionary = _ticked_lines()
	for path: Variant in ticked:
		var source: String = FileAccess.get_file_as_string(str(path))
		var said: String = clash.line(clash.at_offsets(source, reader.places_of(source, _old_name, ticked[path],
			_dock._current_sheet.custom_class_name.strip_edges()), _old_name, new_name), str(path).get_file(), new_name)
		if not said.is_empty():
			return said
	return ""


## The lines of the other scripts that are ticked: {path: [line numbers]}.
func _ticked_lines() -> Dictionary:
	var ticked: Dictionary = {}
	for item: TreeItem in _other_lines:
		if not item.is_checked(0):
			continue
		var place: Dictionary = item.get_metadata(0)
		if not ticked.has(place["path"]):
			ticked[place["path"]] = []
		(ticked[place["path"]] as Array).append(place["line"])
	return ticked


## One group per file, its matches under it. Ticked rows are written by Rename; unticked ones are named
## and left exactly as they are, because the name alone does not prove they mean this one. The ticks
## cannot be clicked: a rename is written in full or not at all, and what it never writes it never will.
func _draw_tree(lines: PackedStringArray) -> void:
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var node_gesture: bool = _is_node_gesture()
	var own_path: String = str(_dock._current_sheet.external_source_path)
	if own_path.is_empty():
		own_path = str(_dock._current_sheet_path)
	var own: String = EventSheetL10n.translate("This sheet") if own_path.is_empty() \
		else EventSheetL10n.translate("%s (this sheet)") % own_path.get_file()
	var here: TreeItem = _match(root, own, not lines.is_empty(), own_path, "GDScript")
	for line: String in (lines if node_gesture or lines.is_empty()
			else shown_lines(_dock._current_sheet, _old_name, _name_edit.text.strip_edges(), _reader)):
		_match(here, line, true)
	if not node_gesture:
		for line: String in mention_lines(_dock._current_sheet, _old_name, false, _reader):
			_match(here, EventSheetL10n.translate("Left as it is, in quotes: %s") % line, false)
		for line: String in mention_lines(_dock._current_sheet, _old_name, true, _reader):
			_match(here, EventSheetL10n.translate("Left as it is, not this one: %s") % line, false)
	for path: String in _includers:
		var included: TreeItem = _match(root, path.get_file(), true, path, "Object")
		_match(included, EventSheetL10n.translate("Includes this sheet: rewritten and saved, not undone by Ctrl+Z"), true)
	var values: GDScript = load(SCENE_VALUES_PATH)
	var counts: Dictionary = _scene_scan.get("counts", {})
	var left: Dictionary = {}
	for entry: Dictionary in _scene_scan.get("unchanged", []):
		left[str(entry["path"])] = str(entry["why"])
	var scenes: Array = counts.keys()
	scenes.sort()
	if not scenes.is_empty():
		left.merge(values.clashes(scenes, values.scripts_of(_dock._current_sheet), _old_name,
			_name_edit.text.strip_edges()))
	for path: String in scenes:
		var written: bool = not left.has(path)
		var scene: TreeItem = _match(root, values.shown(path), written, path, "PackedScene")
		var stored: String = EventSheetL10n.translate("%d value(s) stored under this name") % int(counts[path])
		_match(scene, stored if written else "%s - %s" % [stored, left[path]], written)
	# A sheet that includes this one is written, so it is not also listed as left.
	var others: Array[Dictionary] = _left_elsewhere()
	_draw_other_files(root, others)
	if _left_out > 0:
		var packs: TreeItem = _tree.create_item(root)
		var said: String = EventSheetL10n.translate("Not listed: %d file(s) of the shipped behaviours") % _left_out
		packs.set_text(0, said)
		packs.set_tooltip_text(0, EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
			" %d file(s) of the behaviours that ship with this plugin also say that name, and nothing in them refers to this script, so they are not listed.").strip_edges() % _left_out))
		packs.set_custom_color(0, EventSheetPopupUI.muted_text_color())
	_changes_label.tooltip_text = EventSheetPopupUI.wrapped_tooltip(
		summary_text(lines.size(), others, _includers, _left_out))
	_scenes_left = left.size()
	_draw_warnings(_scenes_left)


## Every other script that says the name, the ones certain to break first and the person's own before
## the shipped behaviours. Each line is shown; a certain one is ticked, and any one can be ticked or not.
func _draw_other_files(root: TreeItem, others: Array[Dictionary]) -> void:
	_other_lines.clear()
	if _is_node_gesture():
		return
	var reader: GDScript = load(OTHER_FILES_PATH)
	var files: Array[Dictionary] = []
	for entry: Dictionary in others:
		var path: String = str(entry["path"])
		var lines: Array[Dictionary] = []
		if path.get_extension() == "gd":
			lines = reader.uses(FileAccess.get_file_as_string(path), _old_name, _dock._current_sheet.custom_class_name.strip_edges())
		files.append({"path": path, "count": int(entry["count"]), "lines": lines,
			"sure": lines.any(func(line: Dictionary) -> bool: return bool(line["certain"])),
			"shipped": FUNCTION_LOCKS.is_shipped_pack_file(path) or path.begins_with("res://addons/")})
	files.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["sure"] != b["sure"]:
			return bool(a["sure"])
		if a["shipped"] != b["shipped"]:
			return bool(b["shipped"])
		return str(a["path"]) < str(b["path"]))
	var shown: int = 0
	for file: Dictionary in files:
		var path: String = str(file["path"])
		var held: bool = _dock._external_watcher.held_unsaved(path)
		var group: TreeItem = _match(root, path.get_file(), bool(file["sure"]) and not held, path, "GDScript")
		if (file["lines"] as Array).is_empty() or held:
			_match(group, EventSheetL10n.translate("Unsaved changes in its tab: not changed") if held
				else EventSheetL10n.translate("%d row(s) left as they are: they may mean something else") % int(file["count"]), false)
		else:
			for line: Dictionary in file["lines"]:
				var item: TreeItem = _match(group, str(line["text"]),
					bool(_chosen.get("%s:%d" % [path, int(line["line"])], line["certain"])), path)
				item.set_editable(0, true)
				item.set_auto_translate_mode(0, Node.AUTO_TRANSLATE_MODE_DISABLED)
				item.set_metadata(0, {"path": path, "line": int(line["line"])})
				item.set_tooltip_text(0, EventSheetPopupUI.wrapped_tooltip("%s:%d  %s" % [path, int(line["line"]) + 1, line["text"]]))
				_other_lines.append(item)
		shown += 1
		group.collapsed = shown > FILES_SHOWN_OPEN and not bool(file["sure"])


## The ticked lines of the other scripts, as the files the rename's one step writes: {path: {before, after}}.
func other_file_edits(new_name: String) -> Dictionary:
	var ticked: Dictionary = _ticked_lines()
	var edits: Dictionary = {}
	for path: Variant in ticked:
		var before: String = FileAccess.get_file_as_string(str(path))
		var after: String = load(OTHER_FILES_PATH).rewritten(before, _old_name, new_name, ticked[path],
			_dock._current_sheet.custom_class_name.strip_edges())
		if after != before:
			edits[path] = {"before": before, "after": after}
	return edits


## The other files that say the name and do not include this sheet.
func _left_elsewhere() -> Array[Dictionary]:
	return _elsewhere.filter(func(entry: Dictionary) -> bool: return not _includers.has(str(entry["path"])))


## One row of the tree: a tick that shows whether Rename writes it. The whole text is on hover, so a
## line wider than the tree is never only half said.
func _match(parent: TreeItem, text: String, written: bool, path: String = "", icon_name: String = "") -> TreeItem:
	var item: TreeItem = _tree.create_item(parent)
	item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
	item.set_checked(0, written)
	item.set_editable(0, false)
	item.set_text(0, text)
	item.set_tooltip_text(0, EventSheetPopupUI.wrapped_tooltip(path if not path.is_empty() else text))
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and not icon_name.is_empty() and theme.has_icon(icon_name, "EditorIcons"):
		item.set_icon(0, theme.get_icon(icon_name, "EditorIcons"))
	if not written:
		item.set_custom_color(0, EventSheetPopupUI.muted_text_color())
	return item


## What would break or cannot be undone, one short line each.
func _draw_warnings(scenes_left: int) -> void:
	_saved_at_once_note.say("" if _includers.is_empty() else EventSheetL10n.translate(
		"%d other sheet(s) are saved at once. Ctrl+Z does not undo that.") % _includers.size(),
		EventSheetPopupUI.TONE_WARNING)
	var left_files: Dictionary = {}
	for entry: Dictionary in _left_elsewhere():
		left_files[str(entry["path"])] = true
	for item: TreeItem in _other_lines:
		if item.is_checked(0):
			left_files.erase(str((item.get_metadata(0) as Dictionary)["path"]))
	var others: int = left_files.size()
	_callers_note.say("" if others == 0 else EventSheetL10n.translate(
		"%d other file(s) use this name and are not changed.") % others, EventSheetPopupUI.TONE_WARNING)
	_scenes_left_note.say("" if scenes_left == 0 else EventSheetL10n.translate(
		"%d scene or resource file(s) are not changed: see the list.") % scenes_left, EventSheetPopupUI.TONE_WARNING)
	# Only a typed rename of this sheet's own variable: the outside-rename door already happened.
	var left_behind: String = "" if not _finding.is_empty() else left_behind_text(_dock._current_sheet, _old_name)
	_saved_note.say(left_behind, EventSheetPopupUI.TONE_WARNING)
	_saved_box.visible = not left_behind.is_empty()


## Looks through the project's scenes and resources, as text, for values stored under this variable's
## name - only for an exported variable, the one kind a scene stores a value for. The line saying it is
## looking is drawn first and the reading starts two frames later, so the window is on screen while a big
## project is read.
func _look_through_scenes() -> void:
	_scenes_note.visible = false
	var values: GDScript = load(SCENE_VALUES_PATH)
	if not values.is_exported_variable(_dock._current_sheet, _old_name):
		return
	var asked_for: String = _old_name
	_scenes_note.text = EventSheetL10n.translate("Looking through %d scenes and resources for values stored under this name...") % values.file_count()
	_scenes_note.visible = true
	if _dock.is_inside_tree():
		await _dock.get_tree().process_frame
		await _dock.get_tree().process_frame
		if _old_name != asked_for or _dialog == null or not _dialog.visible:
			return
	_scene_scan = values.stored_for(_dock, asked_for, "")
	_scenes_note.visible = false
	_fill()


## Takes a known list of including sheets instead of the walk's, so a preview can put one in front of
## the reader without a project behind it.
func draw_includers(paths: PackedStringArray) -> void:
	_includers = paths
	_draw_tree(row_lines(_dock._current_sheet, _old_name, _name_edit.text.strip_edges()))


## True while this dialog is drawing the node half of the outside-rename door - the one gesture whose
## "name" is a `$Path` or a `%Name` rather than an identifier.
func _is_node_gesture() -> bool:
	return str(_finding.get("kind", "")) == EventSheetRenameFindings.KIND_NODE_GONE
