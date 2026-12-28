@tool
class_name EventSheetSharedSheetDialogs
extends RefCounted
# Shared event sheets: the two gestures.
#
#  Sheet ▸ New shared sheet…   makes a script whose whole job is to be included, and asks the one
#                              question that is answered per shared sheet rather than per includer:
#                              is it a BASE CLASS (the including script extends it) or a HELPER (the
#                              including script keeps one, calls it each tick and forwards its
#                              triggers to it)?
#  Add ▸ Include sheet…        wires the open script to one, in whichever way that shared sheet
#                              already said. Nothing is asked twice.
#
# Both are ordinary Godot underneath - inheritance or composition - so a project that deletes the
# addon keeps working. All the writing lives in EventSheetSharedSheets (static, pure, pinned
# headless); this file is the shell.

var _dock: Control = null

var new_window: Window = null
var name_edit: LineEdit = null
var wiring_picker: OptionButton = null
var preview_label: Label = null


func init(dock: Control) -> void:
	_dock = dock


func open_new_shared_sheet() -> void:
	_build_new_window()
	_refresh_preview()
	EventSheetWindowPlacement.popup_centered(new_window, Vector2i(560, 320))


func _build_new_window() -> void:
	if new_window != null:
		return
	new_window = Window.new()
	new_window.title = EventSheetL10n.translate("New Shared Sheet")
	new_window.size = Vector2i(560, 320)
	new_window.close_requested.connect(func() -> void: new_window.hide())
	var body: VBoxContainer = EventSheetPopupUI.form_box()
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Pause Handling"
	name_edit.text_changed.connect(func(_text: String) -> void: _refresh_preview())
	body.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Called"), name_edit))
	wiring_picker = OptionButton.new()
	wiring_picker.add_item(EventSheetL10n.translate("as a base class"), 0)
	wiring_picker.add_item(EventSheetL10n.translate("as a helper"), 1)
	wiring_picker.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	body.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Included"), wiring_picker,
		EventSheetPopupUI.LABEL_MIN_WIDTH,
		EventSheetL10n.translate("As a base class, the including script extends it and its events simply are that script's events. As a helper, the including script keeps one of it and forwards its triggers to it - use this when the script already has a base class it needs.")))
	preview_label = Label.new()
	body.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Ships as"), preview_label))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var create_button: Button = Button.new()
	create_button.text = EventSheetL10n.translate("Create")
	create_button.pressed.connect(_create_shared_sheet)
	buttons.add_child(create_button)
	body.add_child(buttons)
	new_window.add_child(EventSheetPopupUI.window_body(body))
	_dock.add_child(new_window)


func chosen_wiring() -> String:
	return EventSheetSharedSheets.WIRING_HELPER if wiring_picker.selected == 1 else EventSheetSharedSheets.WIRING_BASE_CLASS


func _refresh_preview() -> void:
	var shared_class: String = EventSheetSharedSheets.class_name_for(name_edit.text)
	preview_label.text = "class_name %s  ·  %s" % [shared_class,
		EventSheetL10n.translate(EventSheetSharedSheets.wiring_words(chosen_wiring()))]


func _create_shared_sheet() -> void:
	var display_name: String = name_edit.text.strip_edges()
	if display_name.is_empty():
		_dock._set_status(EventSheetL10n.translate("A shared sheet needs a name."), true)
		return
	var path: String = "res://%s.gd" % EventSheetSharedSheets.class_name_for(display_name).to_snake_case()
	if FileAccess.file_exists(path):
		_dock._set_status(EventSheetL10n.translate("%s already exists.") % path.get_file(), true)
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_dock._set_status(EventSheetL10n.translate("Could not write %s.") % path.get_file(), true)
		return
	file.store_string(EventSheetSharedSheets.new_shared_sheet_source(display_name, chosen_wiring()))
	file.close()
	new_window.hide()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		load("res://addons/eventsheet/editor/project_reading.gd").tell(PackedStringArray([path]))
	_dock._set_status(EventSheetL10n.translate("Made %s - include it from any script with Add > %s") % [path.get_file(), EventSheetWords.shared_sheet_menu_label()])
	_dock._load_sheet_from_path(path)


## Add ▸ Include sheet…: browse to a shared sheet and wire the open script to it.
func open_include_sheet() -> void:
	EventSheetPopupUI.browse_file(_dock, ["*.gd ; Shared sheet"], include_shared_sheet, {"plain": true,
		"title": EventSheetL10n.translate(EventSheetWords.title_case(EventSheetWords.shared_sheet_phrase())), "size": Vector2i(820, 560)})


## Wires the open script to the shared sheet at `path`. Returns what happened, so the menu item and
## a test read the same answer. The open sheet is saved first: the include is written into the FILE,
## which is the only place a base class or a member can honestly live.
func include_shared_sheet(path: String) -> Dictionary:
	var target: String = str(_dock._current_sheet_path)
	if target.is_empty() or not target.ends_with(".gd"):
		var refusal: Dictionary = {"ok": false, "error": EventSheetL10n.translate("Save this sheet as a script first - an include is written into the file.")}
		_dock._set_status(str(refusal["error"]), true)
		return refusal
	_dock._sheet_io._on_save_requested()
	var before_text: String = FileAccess.get_file_as_string(target)
	var result: Dictionary = EventSheetSharedSheets.apply_include(before_text, FileAccess.get_file_as_string(path), path)
	if not bool(result["ok"]):
		_dock._set_status(str(result["error"]), true)
		return result
	var after_text: String = str(result["text"])
	# The script as it reads WITH the include, lifted from the new text without writing a byte, so the step
	# below can swap it in. The include is one undoable edit like any other: the funnel keeps the sheet as it
	# was and as it becomes, and writes the file as it was or as it becomes with each Undo and Redo.
	var included: EventSheetResource = load("res://addons/eventforge/importer/gdscript_importer.gd").new().import_external_source(
		after_text, true, target)
	if included == null:
		_dock._set_status(EventSheetL10n.translate("Could not write %s.") % target.get_file(), true)
		return {"ok": false, "error": "write failed"}
	included.external_source_path = target
	included.read_only = false
	included.autoload_mode = _dock._current_sheet.autoload_mode
	included.autoload_name = _dock._current_sheet.autoload_name
	if _dock._current_sheet.editor_style != null:
		included.editor_style = _dock._current_sheet.editor_style
	EventSheetBackups.backup_sheet(target)
	var changed: bool = _dock._perform_undoable_sheet_edit("Include Shared Sheet", func() -> bool:
		_dock._current_sheet = included
		return true,
		{target: {"before": before_text, "after": after_text}})
	if not changed or FileAccess.get_file_as_string(target) != after_text:
		_dock._set_status(EventSheetL10n.translate("Could not write %s.") % target.get_file(), true)
		return {"ok": false, "error": "write failed"}
	_dock._set_status(EventSheetL10n.translate("Included %s %s.") % [path.get_file(),
		EventSheetL10n.translate(EventSheetSharedSheets.wiring_words(str(result["wiring"])))]
		+ " " + EventSheetL10n.translate("Ctrl+Z takes it out again."))
	return result
