@tool
class_name LookListTest
extends RefCounted

## The list the Looks window picks an Inspector look from: the ids it shows, the selected one and the
## one sentence on each row; and the pictures the preview reads its colours from.

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true
	ok = _model() and ok
	ok = _pictures() and ok
	ok = _picking() and ok
	return ok


static func _option() -> OptionButton:
	var option: OptionButton = OptionButton.new()
	EventSheetPopupUI.add_described_item(option, "Two number fields", "The Inspector shows the type's own editor.\nWrites @export", "")
	EventSheetPopupUI.add_described_item(option, "Linked fields", "The fields kept in the same ratio.\nWrites link", "link")
	EventSheetPopupUI.add_described_item(option, "Direction dial", "Drag a handle round a circle to aim.\nWrites dial", "vector_dial")
	EventSheetPopupUI.add_described_item(option, "Min-max range", "Two handles on one slider.\nWrites range", "min_max")
	option.select(2)
	return option


static func _model() -> bool:
	var option: OptionButton = _option()
	var model: Array[Dictionary] = EventSheetLookList.model(option)
	var ids: Array = []
	var selected: Array = []
	for entry: Dictionary in model:
		ids.append(entry["id"])
		selected.append(entry["selected"])
	var rows: Array = [
		["the rows come in the order the choices were added", ids, ["", "link", "vector_dial", "min_max"]],
		["only the chosen look is marked", selected, [false, false, true, false]],
		["a row's sentence is the first line of its description", model[1]["sentence"], "The fields kept in the same ratio."],
		["a row's title is the name shown", model[2]["title"], "Direction dial"],
		["a row remembers which option item it stands for", model[3]["index"], 3],
	]
	var list: EventSheetLookList = EventSheetLookList.new(option)
	list.rebuild()
	rows.append(["the list builds a row for every choice", list.look_ids(), PackedStringArray(["", "link", "vector_dial", "min_max"])])
	rows.append(["a row is one line, the name alone", list.get_item_text(2), "Direction dial"])
	rows.append(["and the chosen look's row is the selected one", list.get_selected_items(), PackedInt32Array([2])])
	list.free()
	option.free()
	return SUPPORT.pins("look_list_test", rows)


static func _picking() -> bool:
	var option: OptionButton = _option()
	var list: EventSheetLookList = EventSheetLookList.new(option)
	list.rebuild()
	list.item_selected.emit(3)
	var rows: Array = [["picking a row picks the look", option.selected, 3]]
	list.free()
	option.free()
	return SUPPORT.pins("look_list_test", rows)


static func _pictures() -> bool:
	var rows: Array = []
	for look_id: String in EventSheetLookMinis.drawn_ids():
		var known: bool = look_id in ["table", "table_row", "cards"] or not EventSheetInspectorLooks.by_id(look_id).is_empty()
		rows.append(["the picture of %s belongs to a look that exists" % look_id, known, true])
	var colour_keys: Array = []
	for key: String in EventSheetLookMinis.theme_colours().keys():
		colour_keys.append(key)
	colour_keys.sort()
	var wanted: Array = EventSheetLookMinis.COLOUR_KEYS.duplicate()
	wanted.sort()
	var drawn: PackedStringArray = EventSheetLookMinis.drawn_ids()
	rows.append(["Your own hint has a picture of its own", drawn.has("custom"), true])
	rows.append(["Saved but hidden has a picture of its own", drawn.has("storage"), true])
	rows.append(["the editor colour set carries every colour the painter takes", colour_keys, wanted])
	return SUPPORT.pins("look_list_test", rows)
