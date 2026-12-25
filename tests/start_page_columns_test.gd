# The Start window's two columns. A row is a name and a short line: both wrap at their spaces, the tooltip holds the
# whole of the name, and at the narrowest the window can be made no single word of either is wider than its column,
# in any language the plugin speaks.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "start_page_columns_test"
## What a list spends on margins, the fold arrows, the row's icon and its scroll bar, at 1x.
const ROW_FRAME: float = 90.0


static func run() -> bool:
	var scale: float = EventSheetPalette.scaled_f(1.0)
	var share: float = float(EventSheetStartPage.NAME_SHARE)
	var room: float = (float(EventSheetStartPage.SMALLEST_SIZE.x) - ROW_FRAME) * scale
	var folders: PackedStringArray = EventSheetStartPage.showcase_folders()
	var sections: Array = EventSheetStartPage.sections(folders, [], true, EventSheetStartPage.showcase_abouts(folders))
	var font: Font = ThemeDB.fallback_font
	var table: Array = []
	var first_locale: String = EventSheetL10n.get_locale()
	var page: EventSheetStartPage = EventSheetStartPage.new()
	var checked: int = 0
	var without_tip: int = 0
	var without_wrap: int = 0
	for locale: String in EventSheetL10n.available_locales():
		EventSheetL10n.set_locale(locale)
		var too_wide: Array = []
		var unworded: Array = _unworded(locale, sections[0])
		table.append(["%s: every name and line of New has its words" % locale, unworded, []])
		for section: Variant in sections:
			var list: Tree = EventSheetStartPage._new_list()
			page._fill_list(list, (section as Dictionary)["entries"])
			for item: TreeItem in EventSheetStartPage._rows(list):
				checked += 1
				if not item.get_tooltip_text(0).replace("\n", " ").contains(item.get_text(0)):
					without_tip += 1
				for column: int in 2:
					if item.get_autowrap_mode(column) != TextServer.AUTOWRAP_WORD:
						without_wrap += 1
					var column_room: float = room * (share if column == 0 else 1.0) / (share + 1.0)
					for word: String in item.get_text(column).split(" ", false):
						# Chinese, Japanese and Korean letters break between any two, so they hold no word to keep whole.
						if word.unicode_at(0) < 0x2E80 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x > column_room:
							too_wide.append(word)
			list.free()
		table.append(["%s: every word fits its column at the narrowest" % locale, too_wide, []])
	EventSheetL10n.set_locale(first_locale)
	table.append(["every row was looked at (%d)" % checked, checked > 40, true])
	table.append(["each carries its whole name in its tooltip", without_tip, 0])
	table.append(["and each wraps at its spaces, never in the middle of a word", without_wrap, 0])
	return SUPPORT.pins(P, table)


## The starters' names and lines that the language has no row for. A showcase is named after its folder.
static func _unworded(locale: String, section: Dictionary) -> Array:
	var missing: Array = []
	if locale == "en":
		return missing
	var catalog: Dictionary = EventSheetL10n._catalogs.get(locale, {})
	for entry: Dictionary in section["entries"]:
		if str(entry["kind"]) == "showcase":
			continue
		for key: String in ["label", "line"]:
			if not catalog.has(str(entry.get(key, ""))):
				missing.append(str(entry.get(key, "")))
	return missing
