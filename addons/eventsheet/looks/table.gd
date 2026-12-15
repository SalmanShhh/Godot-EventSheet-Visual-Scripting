@tool
extends EventSheetInspectorLook

## Editable table
## Every element a row of cells. Columns: name:type (String, int, float, bool, color, enum(a|b)).

## The kinds of property this look can be put on.
@export var works_on: String = "Array,Array[Dictionary]"
## Columns
## item:String, count:int
@export var columns: String = ""
## Weight column
## The number column each row's share is worked out from. Leave empty for none.
@export var weight_column: String = ""

## The door the plugin hands in: opens a .tres in the sheet editor's table view. Unset, no link is drawn.
var open_table: Callable = Callable()

## The sentence the preview card says under a variable that wears this look.
const PREVIEW_SENTENCE := "Shown as an editable table."

## Which tables the person folded, by edited object and property, for as long as the editor runs: the
## Inspector rebuilds its rows on every selection, and a table folded a moment ago stays folded.
static var _folded: Dictionary = {}

var _table: Control
var _fold: Button
var _panel: PanelContainer
var _open_path: String = ""
var _odds: Control = null
var _roll: Control = null
## The class a typed list holds (`LootTableEntry`), told by the Inspector before the look is built. When it is
## set the columns are that class's exported fields and a row is one entry; the marker then names no columns.
var entry_class: String = ""
## The line under the grid of a table still holding its rows the older way.
var _old_note: Label = null
## The grid of a list whose rows hold parts of their own (a storylet and its choices): rows that open. Null for a flat list.
var _nested: Control = null
## Whether the grid is showing rows the table has not moved to its typed list yet.
var _showing_older: bool = false

const TYPED_ROWS_PATH: String = "res://addons/eventforge/typed_rows.gd"
const CONVERSION_PATH: String = "res://addons/eventforge/table_conversion.gd"
const NESTED_TABLE_PATH: String = "res://addons/eventsheet/editor/inspector/nested_table.gd"
const NESTED_CONVERSION_PATH: String = "res://addons/eventforge/nested_conversion.gd"


## A table with no columns leaves the plain list, as without this plugin.
func _can_draw() -> bool:
	return not _columns().is_empty()


func _look_built() -> void:
	_fold = Button.new()
	_fold.toggle_mode = true
	_fold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fold.toggled.connect(_on_fold_toggled)
	add_child(_fold)
	add_focusable(_fold)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", EventSheetLookStyle.panel_box())
	if not entry_class.is_empty() and load(TYPED_ROWS_PATH).is_nested_class(entry_class):
		_nested = load(NESTED_TABLE_PATH).new()
		_nested.connect("changed", _on_nested_changed)
		_panel.add_child(_nested)
	else:
		_table = EventSheetAttributeDrawers.widgets().DrawerTable.new(_columns())
		_table.call("set_weight_column", _weight_column())
		_table.connect("value_changed", _on_table_changed)
		_panel.add_child(_table)
	add_child(_panel)
	set_bottom_editor(_panel)
	draw_background = false


## The rows of the field as plain values, and whether they are the older rows of a table not yet moved over.
func _rows_to_show(value: Variant) -> Array:
	if entry_class.is_empty():
		return value if value is Array else []
	if _nested != null:
		return _nested_rows_to_show(value)
	var typed_rows: GDScript = load(TYPED_ROWS_PATH)
	var shown: Array = typed_rows.rows_of(value, _columns())
	_showing_older = false
	var edited: Object = field_object()
	var conversion: GDScript = load(CONVERSION_PATH)
	var own_list: Dictionary = conversion.list_named(edited, field_name())
	if shown.is_empty() and edited is Resource and not own_list.is_empty() and conversion.list_is_old(edited as Resource, own_list):
		var found: Dictionary = conversion.rows_for(edited as Resource, field_name())
		if bool(found["ok"]):
			_showing_older = true
			return found["rows"] as Array
	return shown


## The entries a grid of opening rows shows: the list as it stands, or - for a book or a plan still holding its parts the
## older way - the entries the older rows would make, until the first change moves them across.
func _nested_rows_to_show(value: Variant) -> Array:
	_showing_older = false
	if value is Array and not (value as Array).is_empty():
		return value as Array
	var edited: Object = field_object()
	var nested: GDScript = load(NESTED_CONVERSION_PATH)
	if edited is Resource and nested.is_old(edited):
		_showing_older = true
		return nested.entries_from_analysis(edited as Resource, nested.analyse(edited as Resource))
	return value as Array if value is Array else []


func _value_shown(value: Variant) -> void:
	# Guard by VALUE, not a one-shot flag: the echo from our own commit (and from the `changed` signal we
	# fire for the live preview) carries a value equal to what the grid already shows, so we skip the
	# rebuild and the cell being typed in keeps focus. Only an external change (undo, reselecting the
	# asset) brings a different value that actually rebuilds the grid.
	var incoming: Array = _rows_to_show(value)
	if _old_note != null:
		_old_note.visible = _showing_older
	if _nested != null:
		_nested.call("setup", entry_class, _fold_key(), str((field_object().get_script() as Script).get_global_name()) if field_object() != null and field_object().get_script() != null else "", _weight_column())
		_nested.call("set_entries", incoming)
		_show_odds(load(TYPED_ROWS_PATH).rows_of(incoming, _columns()))
		_show_fold(incoming.size())
		return
	_show_odds(incoming)
	_offer_open_link(field_object())
	_show_fold(incoming.size())
	if incoming == _table.call("get_value"):
		return
	_table.call("set_value", incoming)
	_show_fold(incoming.size())


## The button's words: how many rows the table holds. It is down while the table is open.
func _show_fold(rows: int) -> void:
	_fold.text = EventSheetL10n.translate("Table (1 row)") if rows == 1 else EventSheetL10n.translate("Table (%d rows)") % rows
	var open: bool = not _folded.get(_fold_key(), false)
	_fold.set_pressed_no_signal(open)
	_panel.visible = open
	var picture: Texture2D = EventSheetLookStyle.icon(&"GuiTreeArrowDown" if open else &"GuiTreeArrowRight")
	_fold.icon = picture


func _on_fold_toggled(open: bool) -> void:
	_folded[_fold_key()] = not open
	_panel.visible = open
	_show_fold(_row_count())


## How many rows the grid holds now.
func _row_count() -> int:
	if _nested != null:
		return int(_nested.call("row_count"))
	return (_table.call("get_value") as Array).size()


func _fold_key() -> String:
	var edited: Object = field_object()
	return "%d:%s" % [edited.get_instance_id() if edited != null else 0, field_name()]


## The odds of a weighted table, as one labelled row above the field: a bar and a line of words.
func _rows_above_field() -> Array[Control]:
	if _weight_column().is_empty():
		return []
	_odds = load("res://addons/eventsheet/editor/inspector/odds_bar.gd").new()
	_odds.set_meta("row_label", EventSheetL10n.translate("Chances"))
	return [_odds]


## The roll button and its counts, under the table, for a weighted table.
func _rows_under_field() -> Array[Control]:
	var rows: Array[Control] = []
	if not entry_class.is_empty():
		_old_note = EventSheetLookStyle.message_line(EventSheetL10n.translate("Works as it is. The first change you make here saves it the new way. Ctrl+Z takes it back."))
		_old_note.visible = false
		# A line of words under the grid takes the whole width of the panel, label column included.
		_old_note.set_meta("spans_row", true)
		rows.append(_old_note)
	if _weight_column().is_empty():
		return rows
	_roll = load("res://addons/eventsheet/editor/inspector/roll_panel.gd").new()
	rows.append(_roll)
	return rows


func _show_odds(rows: Array) -> void:
	var label_column: String = load("res://addons/eventsheet/editor/inspector/weight_math.gd").first_text_column(_columns())
	if _odds != null:
		_odds.call("set_rows", rows, _weight_column(), label_column)
	if _roll != null:
		_roll.call("set_rows", rows, _weight_column(), label_column)


## A change anywhere in a grid of opening rows: the new list, a part changed and every part above it copied. The first
## change of a book or plan still holding its parts the older way moves them across in the same undo step.
func _on_nested_changed(entries: Array) -> void:
	_show_odds(load(TYPED_ROWS_PATH).rows_of(entries, _columns()))
	var edited: Object = field_object()
	if _showing_older and edited is Resource and load(CONVERSION_PATH).edit_step(edited as Resource, entries, EventSheetL10n.translate("Edit table"), null, field_name()):
		_showing_older = false
		if _old_note != null:
			_old_note.visible = false
	else:
		set_field_value(entries)
	_show_fold(entries.size())
	if edited is Resource:
		(edited as Resource).emit_changed()


func _on_table_changed(rows: Array) -> void:
	_show_odds(rows)
	if entry_class.is_empty():
		set_field_value(rows)
	elif _showing_older and field_object() is Resource and load(CONVERSION_PATH).edit_step(field_object() as Resource, rows, EventSheetL10n.translate("Edit table"), null, field_name()):
		# The older rows moved to the typed list together with this edit, as one undo step.
		_showing_older = false
		if _old_note != null:
			_old_note.visible = false
	else:
		var typed_rows: GDScript = load(TYPED_ROWS_PATH)
		set_field_value(typed_rows.entries_from(rows, entry_class, _columns(), field_value()))
	_show_fold(rows.size())
	# Writing the value onto the resource through the inspector does NOT fire the resource's `changed`
	# signal, so live-preview listeners (the DrawingPrefab preview panel, a DrawingPrefabStamp) would
	# never repaint on a table edit. Emit `changed` explicitly so they refresh from the just-written
	# value; the echo it may provoke is a no-op (equal value).
	var edited: Object = field_object()
	if edited is Resource:
		(edited as Resource).emit_changed()


## The column each row's share is worked out from: the marker's trailing `weight=` part, or this
## look's own question when it was put on a variable by hand.
func _weight_column() -> String:
	var named: String = EventSheetAttributeDrawers.table_weight_column(_columns(), marker_args.slice(1))
	return named if not named.is_empty() else weight_column.strip_edges()


func _columns() -> Array:
	if not entry_class.is_empty() and (marker_args.is_empty() or str(marker_args[0]).is_empty()):
		return load(TYPED_ROWS_PATH).columns_of(entry_class)
	return EventSheetAttributeDrawers.parse_table_columns(str(marker_args[0]) if marker_args.size() > 0 else "", marker_args.slice(1))


## "Open as a table" under the grid, for a list kept in a file of its own: the file opens in the
## table view of the sheet editor. A list inside a scene or a sub-resource has no file to open.
func _offer_open_link(edited: Object) -> void:
	var path: String = file_of(edited) if open_table.is_valid() else ""
	if path == _open_path:
		return
	_open_path = path
	_table.set("open_table", open_table.bind(path) if not path.is_empty() else Callable())
	_table.call("_rebuild")


## The file an edited object is kept in, when it is a .tres or .res of its own; "" otherwise.
static func file_of(edited: Object) -> String:
	var path: String = (edited as Resource).resource_path if edited is Resource else ""
	return path if path.get_extension() in ["tres", "res"] and not path.contains("::") else ""
