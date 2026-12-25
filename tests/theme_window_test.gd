# Godot EventSheets - The Theme Editor window does what it says.
#
# A second open edits the new theme (not the first one's leftovers), Reading Comfort never writes the
# unsaved workbench theme into the open sheet, Recolour All starts from the open theme, a row of the
# list reads in plain words while its tooltip keeps the exact file line, the swatches that drive nothing
# are not shown (and are not lost from a saved file), and the descriptions say what the UI says.
@tool
class_name ThemeWindowTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const CHOICES := preload("res://addons/eventsheet/theme/theme_choices.gd")
const P := "theme_window_test"
const FILES := preload("res://tests/theme_window_files_test.gd")

## Swatches nothing in the editor reads. They stay in saved files; the form just does not show them.
const DEAD_TOKENS := [
	"group_badge_background_color", "group_badge_foreground_color",
	"pattern_chip_background_color", "pattern_chip_foreground_color",
	"minimap_band_text_color", "drawer_accent_bright_color", "drawer_handle_color",
	"drawer_info_background_color", "drawer_info_border_color", "drawer_info_text_color",
	"drawer_header_text_color",
]


static func run() -> bool:
	var ok: bool = true
	ok = _reopen() and ok
	ok = _reading_comfort() and ok
	ok = _recolour_window() and ok
	ok = _quick_style_seed() and ok
	ok = _plain_labels() and ok
	ok = _dead_swatches() and ok
	ok = _descriptions() and ok
	ok = _menu_tick() and ok
	ok = _status_words() and ok
	ok = _preview_width() and ok
	return ok


## The status bar's words wear a colour moved until it reads on the editor's panel, for a sheet theme made
## for the other brightness (near-black at 65% on a dark panel, or pale on a light one).
static func _status_words() -> bool:
	var ink: GDScript = load("res://addons/eventsheet/theme/readable_ink.gd")
	var dark_panel: Color = EventSheetPopupUI.panel_fill()
	var light_theme_ink: Color = Color(0.08, 0.09, 0.11, 0.65)
	var moved: Color = ink.on_editor_panels(light_theme_ink)
	var light_ground: Color = Color("#e6e6e6")
	var pale: Color = ink.move(Color("#e8bd73"), [light_ground])
	var faded: Color = ink.move(light_theme_ink, [Color("#e6e6e6"), Color("#ffffff")])
	var faded_dark: Color = ink.move(Color(0.95, 0.96, 0.98, 0.65), [Color("#292929"), Color("#000000")])
	var shown_light: float = ink.worst_contrast_shown(faded, [Color("#e6e6e6"), Color("#ffffff")])
	var shown_dark: float = ink.worst_contrast_shown(faded_dark, [Color("#292929"), Color("#000000")])
	return SUPPORT.pins(P + ": status", [
		["a translucent word is judged as it shows: on the light panels it reads", shown_light >= 4.5, true],
		["and on the dark panels", shown_dark >= 4.5, true],
		["a near-black word reads on a dark panel", EventSheetEditorThemeDeriver.contrast_ratio(moved, dark_panel) >= 4.5, true],
		["amber is moved on a light ground and stays amber", [EventSheetEditorThemeDeriver.contrast_ratio(pale, light_ground) >= 4.5, pale.r > pale.b], [true, true]],
		["a colour that already reads is left as it is", ink.move(Color.WHITE, [dark_panel]), Color.WHITE],
	])


## The sample sheet is never wider than its pane: below the narrowest sheet width it is zoomed out.
static func _preview_width() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	window._prepare(dock, null)
	window._preview_scroll.size = Vector2(480.0, 400.0)
	window._fit_preview_width()
	var narrow: float = window._preview_viewport.get("_zoom_factor")
	window._preview_scroll.size = Vector2(900.0, 400.0)
	window._fit_preview_width()
	var ok: bool = SUPPORT.pins(P + ": preview", [
		["a narrow pane zooms the sample out to fit", narrow, 0.75],
		["a wide one draws it at full size", window._preview_viewport.get("_zoom_factor"), 1.0],
	])
	window._dialog.free()
	dock.free()
	return ok


static func _menu_tick() -> bool:
	var paths: Array = ["", "res://a.tres", "res://b.tres"]
	return SUPPORT.pins(P, [
		["no theme on the sheet ticks Match Editor", CHOICES.menu_index_for("", false, paths), 0],
		["a theme from a file ticks its entry", CHOICES.menu_index_for("res://b.tres", true, paths), 2],
		["an applied copy with no file ticks nothing", CHOICES.menu_index_for("", true, paths), -1],
	])


static func _recorder_dock() -> Control:
	var recorder_script: GDScript = GDScript.new()
	recorder_script.source_code = "extends Control\nvar applied: int = 0\nvar last_text: String = \"\"\nfunc apply_theme_style(_style) -> void:\n\tapplied += 1\nfunc _set_status(text: String, _is_error: bool = false) -> void:\n\tlast_text = text\n"
	recorder_script.reload()
	var recorder: Control = Control.new()
	recorder.set_script(recorder_script)
	return recorder


static func _reopen() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	var first: EventSheetEditorStyle = EventSheetThemeEditor.duplicate_style(null)
	first.event_style.row_background_color = Color("#101010")
	var second: EventSheetEditorStyle = EventSheetThemeEditor.duplicate_style(null)
	second.event_style.row_background_color = Color("#202020")
	window._prepare(dock, first)
	var first_working: EventSheetEditorStyle = window._working_style
	window._note.say("something said in the first session", EventSheetPopupUI.TONE_OK)
	window._prepare(dock, second)
	var second_working: EventSheetEditorStyle = window._working_style
	var found: TreeItem = FILES.row(window, "row_background_color")
	var ok: bool = SUPPORT.check(P, "the second open finds the row colour", found != null, true)
	FILES.edit(window, "row_background_color", Color("#303030"))
	ok = SUPPORT.check(P, "an edit after the second open changes the second working theme", second_working.event_style.row_background_color, Color("#303030")) and ok
	ok = SUPPORT.check(P, "and leaves the first session's theme alone", first_working.event_style.row_background_color, Color("#101010")) and ok
	ok = SUPPORT.check(P, "the row's tooltip names the second theme's value",
		FILES.row(window, "row_background_color").get_tooltip_text(0).contains("row_background_color = Color(0.1882"), true) and ok
	ok = SUPPORT.check(P, "Apply says what it does in its tooltip", window._dialog.get_ok_button().tooltip_text, "Apply writes this look into the open sheet only") and ok
	window._dialog.free()
	dock.free()
	return ok


## Reading Comfort is in Editor Settings: the window holds neither of its two settings.
static func _reading_comfort() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	window._prepare(dock, null)
	var said: Array = []
	for control: Node in window._dialog.find_children("*", "Control", true, false):
		var words: String = str(control.get("text")) + " " + str(control.get("placeholder_text"))
		if words.contains("Dyslexia") or words.contains("Reading font") or words.contains("res://"):
			said.append(words)
	var ok: bool = SUPPORT.check(P, "no Reading Comfort control is left in the window", said, [])
	window._dialog.free()
	dock.free()
	return ok


## Recolour All: Reset only refills the six colours; nothing changes until Recolour, which after Reset
## restores the default look and otherwise works the palette out, one undo step either way.
static func _recolour_window() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	var mine: EventSheetEditorStyle = EventSheetThemeEditor.duplicate_style(null)
	mine.event_style.row_background_color = Color("#402020")
	mine.event_style.group_accent_color = Color("#ff0000")
	window._prepare(dock, mine)
	var seeded: Color = window._quick_accent.color
	window._mark_default_look()
	var after_reset: Array = [window.is_changed(), window._working_style.event_style.row_background_color, window._quick_accent.color != seeded]
	window._recolour()
	var standard: Color = EventSheetThemeEditor.duplicate_style(null).event_style.row_background_color
	var after_recolour: Array = [window._edits.size(), window._working_style.event_style.row_background_color]
	window.undo_edit()
	var ok: bool = SUPPORT.pins(P + ": Recolour All", [
		["Reset refills the colours and changes nothing", after_reset, [false, Color("#402020"), true]],
		["Recolour after Reset is the default look, in one step", after_recolour, [1, standard]],
		["and one undo brings the theme back", window._working_style.event_style.row_background_color, Color("#402020")],
	])
	window._dialog.free()
	dock.free()
	return ok


static func _quick_style_seed() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	var light: EventSheetEditorStyle = EventSheetThemeEditor.duplicate_style(null)
	light.event_style.group_accent_color = Color("#2a6fd0")
	light.event_style.group_title_color = Color("#1a1a1a")
	light.event_style.row_background_color = Color("#d9d9d9")
	window._prepare(dock, light)
	var seeds: Dictionary = EventSheetThemeEditor.quick_style_seed(light)
	var ok: bool = SUPPORT.check(P, "Quick Style's accent starts from the open theme", window._quick_accent.color, Color("#2a6fd0"))
	ok = SUPPORT.check(P, "its text starts from the open theme", window._quick_font.color, Color("#1a1a1a")) and ok
	ok = SUPPORT.check(P, "its base is the open row colour lifted back one Generate step",
		window._quick_base.color.is_equal_approx(seeds["base"]) and window._quick_base.color.get_luminance() > Color("#d9d9d9").get_luminance(), true) and ok
	var dark: EventSheetEditorStyle = EventSheetThemeEditor.duplicate_style(null)
	dark.event_style.group_accent_color = Color("#ff8800")
	window._prepare(dock, dark)
	ok = SUPPORT.check(P, "and follows the theme of the next open", window._quick_accent.color, Color("#ff8800")) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _plain_labels() -> bool:
	var window: EventSheetThemeEditor = EventSheetThemeEditor.new()
	var dock: Control = _recorder_dock()
	window._prepare(dock, null)
	var row: TreeItem = FILES.row(window, "condition_lane_ratio")
	var ok: bool = SUPPORT.pins(P + ": names", [
		["a row reads in plain words", row.get_text(0), "Condition lane ratio"],
		["a colour is named without the word color", EventSheetThemeEditor.token_label("row_background_color"), "Row background"],
		["the tooltip still gives the exact field name and the file line",
			[row.get_tooltip_text(0).begins_with("condition_lane_ratio: "), row.get_tooltip_text(0).contains("\ncondition_lane_ratio = ")], [true, true]],
	])
	var doubled: Array = []
	for head: TreeItem in window._tree.tree.get_root().get_children():
		var names: Dictionary = {}
		for item: TreeItem in head.get_children():
			if names.has(item.get_text(0)):
				doubled.append(item.get_text(0))
			names[item.get_text(0)] = true
	ok = SUPPORT.check(P, "no two rows of a group share a name", doubled, []) and ok
	window._dialog.free()
	dock.free()
	return ok


static func _dead_swatches() -> bool:
	var shown: Array[String] = []
	var style: EventSheetEditorStyle = EventSheetEditorStyle.new()
	style.ensure_defaults()
	for sub: Resource in [style.event_style, style.reading_style, style.chrome_style]:
		for token: Dictionary in EventSheetThemeEditor.editable_tokens(sub):
			shown.append(str(token["name"]))
	var still_shown: Array[String] = []
	for dead: String in DEAD_TOKENS:
		if shown.has(dead):
			still_shown.append(dead)
	var ok: bool = SUPPORT.check(P, "no swatch that drives nothing is in the form", still_shown, [])
	style.event_style.group_badge_background_color = Color("#123456")
	style.chrome_style.drawer_handle_color = Color("#654321")
	var path: String = "user://theme_window_dead_swatches.tres"
	ResourceSaver.save(style, path)
	var back: EventSheetEditorStyle = load(path) as EventSheetEditorStyle
	ok = SUPPORT.check(P, "a hidden swatch is still saved and loaded",
		[back.event_style.group_badge_background_color, back.chrome_style.drawer_handle_color], [Color("#123456"), Color("#654321")]) and ok
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return ok


static func _descriptions() -> bool:
	var ok: bool = true
	for token_name: String in ["group_row_height", "group_background_color", "group_accent_color", "group_title_color", "group_corner_radius", "minimap_group_color", "minimap_band_color"]:
		var words: String = EventSheetThemeEditor._token_description(token_name)
		ok = SUPPORT.check(P, "%s says Section where the sheet does" % token_name, words.to_lower().contains("group"), false) and ok
	ok = SUPPORT.check(P, "the debugger accent names the tab it tints now",
		EventSheetThemeEditor._token_description("debugger_accent_color").contains("Profile"), false) and ok
	ok = SUPPORT.check(P, "the warning amber names every finding it marks",
		EventSheetThemeEditor._token_description("object_bar_warning_color").contains("finding"), true) and ok
	return ok
