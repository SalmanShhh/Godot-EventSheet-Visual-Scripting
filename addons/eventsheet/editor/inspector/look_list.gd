# Godot EventSheets - the list the Looks window picks an Inspector look from: one short line per look,
# its sentence on hover. It shows the choices the Variable window's option button holds and writes
# the pick back to it, so everything that reads the option keeps working; the option itself stays
# out of sight.
@tool
class_name EventSheetLookList
extends ItemList

## How many rows are showing before the list scrolls.
const VISIBLE_ROWS: int = 8

var _option: OptionButton = null


func _init(option: OptionButton = null) -> void:
	_option = option
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A project's own look is named by its author, and the shipped names are translated already.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size.y = row_height() * VISIBLE_ROWS
	item_selected.connect(_pick)


func row_height() -> float:
	return EventSheetPalette.scaled_f(24.0)


## What the list shows, one entry per option item: the item's index, the look id, its name, its one
## sentence and whether it is the pick. The rows are built from this.
static func model(option: OptionButton) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for index: int in range(option.item_count):
		entries.append({"index": index, "id": str(option.get_item_metadata(index)), "title": option.get_item_text(index),
			"sentence": option.get_item_tooltip(index).get_slice("\n", 0), "selected": index == option.selected})
	return entries


## Rebuilds the rows from the option's items.
func rebuild() -> void:
	clear()
	for entry: Dictionary in model(_option):
		var row: int = add_item(str(entry["title"]))
		set_item_metadata(row, int(entry["index"]))
		set_item_tooltip(row, EventSheetPopupUI.wrapped_tooltip(str(entry["sentence"])))
	sync_selection()


func _pick(row: int) -> void:
	var index: int = int(get_item_metadata(row))
	_option.select(index)
	_option.item_selected.emit(index)


## Selects the row of the option's current choice.
func sync_selection() -> void:
	if _option == null:
		return
	for row: int in range(item_count):
		if int(get_item_metadata(row)) == _option.selected:
			select(row)
			if is_inside_tree():
				ensure_current_is_visible()
			return


## The look ids in the order the rows show them, for a test to read.
func look_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for row: int in range(item_count):
		ids.append(str(_option.get_item_metadata(int(get_item_metadata(row)))))
	return ids
