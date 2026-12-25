# The Start window at the smallest size it can be made. A language whose words are longer must not push the Create
# and Cancel buttons past the window's bottom edge, and neither column of a list may push the other off its side:
# the lists scroll inside what they are given, and both columns are clipped to their share and wrap.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "start_window_smallest_test"


static func run() -> bool:
	var ok: bool = true
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var page: EventSheetStartPage = EventSheetStartPage.new()
	page.init(dock)
	page._build()
	var window: ConfirmationDialog = page._window
	var first_locale: String = EventSheetL10n.get_locale()
	for locale: String in EventSheetL10n.available_locales():
		EventSheetL10n.set_locale(locale)
		page._fill()
		var asked: Vector2 = window.get_contents_minimum_size()
		ok = SUPPORT.pin_value(TEST_NAME, "%s: the window asks for no more than its least size (%s of %s)" % [locale, Vector2i(asked), window.min_size],
			asked.x <= float(window.min_size.x) and asked.y <= float(window.min_size.y), true) and ok
	EventSheetL10n.set_locale(first_locale)
	for list: Tree in page._lists:
		ok = SUPPORT.pins(TEST_NAME, [
			["a list never scrolls sideways", list.scroll_horizontal_enabled, false],
			["neither column widens for its words", [list.is_column_clipping_content(0), list.is_column_clipping_content(1)], [true, true]],
			["the name column has the larger share", [list.get_column_expand_ratio(0), list.get_column_expand_ratio(1)],
				[EventSheetStartPage.NAME_SHARE, 1]],
		]) and ok
	dock.free()
	return ok
