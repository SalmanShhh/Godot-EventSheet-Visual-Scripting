# Godot EventSheets - Every colour in the Theme Editor has a dark swatch and a light one.
#
# The window previews the theme as a dark or a light editor draws it (the sheet itself always wears the side
# that matches Godot's editor), a colour picked for the Light column is a step of the window's own undo list,
# the menu on a colour ties its two sides, a word colour that would read badly on its ground carries the
# warning icon on that value, Recolour All fills both columns at once, and a theme nobody gave a light colour
# saves with no light line at all.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const FILES := preload("res://tests/theme_window_files_test.gd")
const LIGHT_PATH := "res://addons/eventsheet/theme/light_colors.gd"
const P := "theme_window_light_test"
const STARTER := "res://addons/eventsheet/themes/editor_native_theme.tres"
const PALE := Color(0.91, 0.93, 0.92, 1.0)
## A colour that sits on the 8-bit steps a picture holds. Between two steps (0.92 is 234.6 of 255) Godot 4.7 draws the
## lower one and Godot 4.8 the nearer one, so only a colour like this is drawn alike by both.
const DRAWN := Color8(232, 237, 234)
const PAPER := Color(0.97, 0.98, 0.97, 1.0)


static func run() -> bool:
	var ok: bool = true
	ok = _preview_as() and ok
	ok = _a_light_swatch() and ok
	ok = _the_chain() and ok
	ok = _an_auto_swatch() and ok
	ok = _hard_to_read() and ok
	ok = _the_file() and ok
	ok = _quick_style_twice() and ok
	ok = _the_tick_and_the_words() and ok
	ok = _generate_reads() and ok
	ok = _two_light_colours_move_two() and ok
	return ok


static func _light() -> GDScript:
	return load(LIGHT_PATH)


## Picks a colour for a token's light cell, the way the picker over the list does.
static func _pick_light(window: EventSheetThemeEditor, block: Resource, token: String, colour: Color) -> void:
	window._tree.open_picker(window._tree.item_of(block, token), window._tree.LIGHT_COLUMN)
	window._tree.pick(colour)
	window._tree.picker_popup.popup_hide.emit()


static func _row(window: EventSheetThemeEditor, block: Resource, token: String) -> TreeItem:
	return window._tree.item_of(block, token)


## The pixel in the middle of a row's light swatch, or clear where the cell says "auto".
static func _light_shown(window: EventSheetThemeEditor, block: Resource, token: String) -> Array:
	var item: TreeItem = _row(window, block, token)
	var icon: Texture2D = item.get_icon(window._tree.LIGHT_COLUMN)
	if icon == null:
		return [item.get_text(window._tree.LIGHT_COLUMN), Color(0, 0, 0, 0)]
	var image: Image = icon.get_image()
	return [item.get_text(window._tree.LIGHT_COLUMN), image.get_pixel(image.get_width() / 2, image.get_height() / 2)]


static func _preview_as() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_preview.tres", Color("#202020"))
	var theme: EventSheetEditorStyle = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetEditorStyle
	var dark_value: Color = theme.event_style.sheet_background_color
	_light().set_entry(theme.event_style, "sheet_background_color", PALE)
	ResourceSaver.save(theme, path)
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	var dark_first: bool = window._light_side.preview_light
	var dark_ground: Color = window._preview_viewport.get_editor_style().event_style.sheet_background_color
	window._light_side.set_preview_light(true)
	var light_ground: Color = window._preview_viewport.get_editor_style().event_style.sheet_background_color
	var edits: int = window._edits.size()
	var ok: bool = SUPPORT.pins(P + ": Preview as", [
		["a window opens on the editor's own mode (dark with no editor)", dark_first, false],
		["the dark preview draws the colour the theme has always held", dark_ground, dark_value],
		["the light preview draws the light colour", light_ground, PALE],
		["switching the preview is not an edit", edits, 0],
		["and the title stays unchanged", window._dialog.title.contains("(changed)"), false],
		["the chosen side is the pressed button", window._light_side._light_button.button_pressed and not window._light_side._dark_button.button_pressed, true],
		["and a pressed button has a look of its own in every editor theme", window._light_side._light_button.has_theme_stylebox_override("pressed"), true],
	])
	window._dialog.free()
	dock.free()
	return ok


static func _a_light_swatch() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_swatch.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	var block: Resource = window._working_style.event_style
	_pick_light(window, block, "row_background_color", PAPER)
	var held: Variant = _light().entry_of(block, "row_background_color")
	var ok: bool = SUPPORT.pins(P + ": a light swatch", [
		["the pick becomes the theme's light colour", held, PAPER],
		["it is one step on the window's undo list", window._edits.size(), 1],
		["and the title says the window has changes", window._dialog.title.contains("(changed)"), true],
		["the dark colour is where it was", block.get("row_background_color"), Color("#202020")],
	])
	window.undo_edit()
	ok = SUPPORT.pins(P + ": undo of a light swatch", [
		["undo takes the light colour away", _light().entry_of(block, "row_background_color"), null],
		["the cell says auto again", _light_shown(window, block, "row_background_color")[0], "auto"],
	]) and ok
	window.redo_edit()
	ok = SUPPORT.check(P, "redo puts it back", _light().entry_of(block, "row_background_color"), PAPER) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _the_chain() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_chain.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	var block: Resource = window._working_style.event_style
	var side: Dictionary = window._light_side.light_side(block, "row_background_color")
	var row: TreeItem = _row(window, block, "row_background_color")
	var ok: bool = SUPPORT.pins(P + ": a theme with no light colour", [
		["a colour starts linked: the light side is the dark colour", side["linked"], true],
		["it holds no light colour", side["own"], false],
		["so the cell says auto", row.get_text(window._tree.LIGHT_COLUMN), "auto"],
		["and its tooltip says why", row.get_tooltip_text(window._tree.LIGHT_COLUMN).get_slice("\n", 0), "Same as Dark"],
	])
	window._tree.open_menu(row, window._tree.LIGHT_COLUMN)
	var menu: PopupMenu = window._tree.menu
	ok = SUPPORT.pins(P + ": the menu of a linked colour", [
		["the three ways to tie the sides", range(menu.item_count).map(func(index: int) -> String: return menu.get_item_text(index)),
			["Same in Both", "Give Light Its Own", "Work It Out From the Editor"]],
		["only its own colour is on offer", range(menu.item_count).map(func(index: int) -> bool: return menu.is_item_disabled(index)),
			[true, false, true]],
	]) and ok
	window._tree.choose(window._tree.MENU_OWN)
	ok = SUPPORT.pins(P + ": Give Light Its Own", [
		["light gets a colour of its own, starting from the dark one", _light().entry_of(block, "row_background_color"), Color("#202020")],
		["shown as a swatch", _light_shown(window, block, "row_background_color"), ["", Color("#202020")]],
	]) and ok
	window._tree.open_menu(row, window._tree.LIGHT_COLUMN)
	window._tree.choose(window._tree.MENU_SAME)
	ok = SUPPORT.check(P, "Same in Both takes the light colour away again", _light().entry_of(block, "row_background_color"), null) and ok
	_pick_light(window, block, "row_background_color", PAPER)
	window._tree.open_menu(row, window._tree.LIGHT_COLUMN)
	window._tree.choose(window._tree.MENU_WORK_OUT)
	ok = SUPPORT.pins(P + ": Work It Out From the Editor", [
		["no light colour is left", _light().entry_of(block, "row_background_color"), null],
		["and it was one step", window._edits.size(), 4],
	]) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _an_auto_swatch() -> bool:
	var dock: Control = FILES.recorder_dock()
	var window: EventSheetThemeEditor = FILES.open_window(STARTER, dock)
	var block: Resource = window._working_style.event_style
	var side: Dictionary = window._light_side.light_side(block, "sheet_background_color")
	var row: TreeItem = _row(window, block, "sheet_background_color")
	var ok: bool = SUPPORT.pins(P + ": a theme that follows the editor", [
		["a colour the editor's greys change has an auto light side", side["linked"] == false and side["own"] == false, true],
		["the cell says auto", row.get_text(window._tree.LIGHT_COLUMN), "auto"],
		["its tooltip says it is worked out", row.get_tooltip_text(window._tree.LIGHT_COLUMN).get_slice("\n", 0), "Worked Out From the Editor"],
	])
	_pick_light(window, block, "sheet_background_color", DRAWN)
	ok = SUPPORT.check(P, "the theme holds the colour that was picked", _light().entry_of(block, "sheet_background_color"), DRAWN) and ok
	ok = SUPPORT.check(P, "picking a colour ends the auto", _light_shown(window, block, "sheet_background_color"), ["", DRAWN]) and ok
	window._tree.open_picker(row, window._tree.LIGHT_COLUMN)
	window._tree.pick(PAPER)
	window._tree.pick(Color("#dddddd"))
	ok = SUPPORT.check(P, "every colour of one picking is one undo step", window._edits.size(), 2) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _hard_to_read() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_contrast.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	var block: Resource = window._working_style.event_style
	var row: TreeItem = _row(window, block, "comment_text_color")
	var calm: bool = not is_marked(window, _row(window, block, "object_label_color"), window._tree.DARK_COLUMN)
	_pick_light(window, block, "comment_row_background_color", Color("#f6edc6"))
	_pick_light(window, block, "comment_text_color", Color("#e9ddb0"))
	window._light_side.set_preview_light(true)
	var sentence: String = window._light_side.contrast_sentence(block, "comment_text_color")
	var finding: Dictionary = window._light_side.finding(block, "comment_text_color", true)
	var ok: bool = SUPPORT.pins(P + ": a word colour on its ground", [
		["a colour that reads well carries no mark", calm, true],
		["a light colour that is too pale carries one on the value it is about", is_marked(window, row, window._tree.LIGHT_COLUMN), true],
		["the ratio is under the bar for words", float(finding["ratio"]) < 4.5, true],
		["its sentence says the ratio, the ground and the side", sentence.begins_with("Contrast ") and sentence.contains(" : 1 on comment_row_background_color (Light); 4.5 : 1 reads comfortably."), true],
		["nothing stops a save", window.save_button_text().is_empty() or window.save() == OK, true],
	])
	window._dialog.free()
	dock.free()
	return ok


static func _the_file() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_file.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	FILES.edit(window, "row_background_color", Color("#301010"))
	window.save()
	var untouched: String = FileAccess.get_file_as_string(path)
	_pick_light(window, window._working_style.event_style, "row_background_color", PAPER)
	window.save()
	var reread: EventSheetEditorStyle = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetEditorStyle
	var ok: bool = SUPPORT.pins(P + ": the file", [
		["a theme nobody gave a light colour saves with no light line", untouched.contains("light_colors"), false],
		["a light colour is saved with the block it belongs to", _light().entry_of(reread.event_style, "row_background_color"), PAPER],
		["and the dark colour is still the one it has always been", reread.event_style.row_background_color, Color("#301010")],
		["the light line a token writes", window._light_side.light_file_line(window._working_style.event_style, "row_background_color"),
			"light_colors[&\"row_background_color\"] = %s" % var_to_str(PAPER)],
	])
	window._dialog.free()
	dock.free()
	return ok


static func _quick_style_twice() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_quick.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	var block: Resource = window._working_style.event_style
	window._quick_base.color = Color("#1f2622")
	window._quick_light_base.color = Color("#e7eeea")
	window._quick_font.color = Color("#dce6e0")
	window._quick_light_font.color = Color("#14201a")
	window._generate_quick_style()
	var dark_after: Color = block.get("sheet_background_color")
	var light_after: Variant = _light().entry_of(block, "sheet_background_color")
	var ok: bool = SUPPORT.pins(P + ": Quick Style twice", [
		["Generate gives the dark column the dark base", dark_after, Color("#1f2622").darkened(0.25)],
		["and the light column the editor light hand on the light base", light_after, EventSheetEditorThemeDeriver.native_style(Color("#e7eeea")).event_style.sheet_background_color],
		["the light group title is the light text colour", _light().entry_of(block, "group_title_color"), Color("#14201a")],
		["one Generate is one step on the undo list", window._edits.size(), 1],
	])
	window.undo_edit()
	ok = SUPPORT.pins(P + ": undo of Generate", [
		["undo brings the dark colour back", block.get("sheet_background_color") == dark_after, false],
		["and takes the light colours away again", _light().has_entries(window._working_style), false],
	]) and ok
	window.redo_edit()
	ok = SUPPORT.check(P, "redo puts both columns back", _light().entry_of(window._working_style.event_style, "sheet_background_color"), light_after) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _the_tick_and_the_words() -> bool:
	var dock: Control = FILES.recorder_dock()
	var window: EventSheetThemeEditor = FILES.open_window(STARTER, dock)
	var row: TreeItem = window._tree.item_of(window._working_style, "follow_editor_greys")
	var ok: bool = SUPPORT.pins(P + ": the tick that opts a theme in", [
		["the field that follows the editor is worded plainly", [row.get_text(0), row.get_cell_mode(window._tree.DARK_COLUMN)],
			["Follow the editor in light", TreeItem.CELL_MODE_CHECK]],
		["a plain field reads as words", EventSheetThemeEditor.token_label("row_background_color"), "Row background"],
	])
	window._dialog.free()
	dock.free()
	return ok


## Whether a cell carries the warning icon.
static func is_marked(window: EventSheetThemeEditor, item: TreeItem, column: int) -> bool:
	return item != null and item.get_button_count(column) > 0


## What Generate Theme writes reads: no word colour of the shared list is under its bar, in the dark column or
## in the light one, and no value carries a mark.
static func _generate_reads() -> bool:
	var dock: Control = FILES.recorder_dock()
	var path: String = FILES.theme_file("light_generate_reads.tres", Color("#202020"))
	var window: EventSheetThemeEditor = FILES.open_window(path, dock)
	window._generate_quick_style()
	var pairs: GDScript = load("res://addons/eventsheet/theme/theme_contrast_pairs.gd")
	var weak: Array[String] = []
	for side: String in ["dark", "light"]:
		var look: EventSheetEditorStyle = window._light_side.light_look() if side == "light" else window._working_style
		for pair: Array in pairs.PAIRS:
			var measured: Dictionary = pairs.measure(look, pair)
			if float(measured["ratio"]) < float(measured["bar"]):
				weak.append("%s %s %.2f" % [side, pair[2], measured["ratio"]])
	var marked: Array[String] = []
	for head: TreeItem in window._tree.tree.get_root().get_children():
		for item: TreeItem in head.get_children():
			if is_marked(window, item, window._tree.DARK_COLUMN) or is_marked(window, item, window._tree.LIGHT_COLUMN):
				marked.append(str(item.get_meta("token")))
	var ok: bool = SUPPORT.pins(P + ": after Generate", [
		["no pair of the shared list reads under its bar", weak, []],
		["and no value carries a mark", marked, []],
	])
	window._dialog.free()
	dock.free()
	return ok


## A theme given two light colours draws a light editor differently from a dark one in those two colours and
## nothing else: the light look is the dark look with exactly the light colours laid over it.
static func _two_light_colours_move_two() -> bool:
	var theme: EventSheetEditorStyle = ResourceLoader.load("res://demo/themes/nord_theme.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetEditorStyle
	_light().set_entry(theme.event_style, "sheet_background_color", PALE)
	_light().set_entry(theme.event_style, "row_background_color", PAPER)
	var light: EventSheetEditorStyle = EventSheetEditorThemeDeriver.sheet_look(theme, Color("#e6e6e6"))
	var moved: Array[String] = []
	for pair: Array in _light().blocks_of(theme):
		var lit: Resource = _light().blocks_of(light)[_light().blocks_of(theme).find(pair)][1]
		for info: Dictionary in (pair[1] as Resource).get_property_list():
			if int(info.get("type", TYPE_NIL)) == TYPE_COLOR and (pair[1] as Resource).get(str(info["name"])) != lit.get(str(info["name"])):
				moved.append(str(info["name"]))
	moved.sort()
	return SUPPORT.check(P, "two light colours move those two colours and nothing else", moved, ["row_background_color", "sheet_background_color"])
