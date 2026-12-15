@tool
extends VBoxContainer

## A typed list of Resources whose rows OPEN: under an arrow a row shows the lists it holds, each as a grid of its own,
## nested as deep as the entries go (a storylet holds choices, a choice holds rules). It is the grid look of a list of
## Resources when the entry class holds parts of its own, and any project's own list of Resources gets it.
##
## Nothing here changes a Resource in place. An edit builds a copy of the part that changed and of every part above it,
## leaves every other part where it is (so a scorer shared by three ways stays one scorer), and hands the new list to
## the Inspector, which owns undo: one edit is one undo step, and Ctrl+Z puts the old objects back. The widget finds
## a part again by its PATH (an index, then a field name and an index, and so on down), never by holding the object, so
## a row stays right across an edit. Only a row drawn open builds its parts, so a long list stays light.

signal changed(entries: Array)

const ROWS_PATH: String = "res://addons/eventforge/typed_rows.gd"
const PAGE_ROWS: int = 25
## Which rows the person opened, by edited object, field and path, for as long as the editor runs: the Inspector
## rebuilds its rows on every selection.
static var _open: Dictionary = {}

var editable: bool = true
var _key: String = ""
var _entry_class: String = ""
## The class the top list belongs to (the book or plan), so an Add button can leave out the words both names share.
var _owner_class: String = ""
## The number column each row of the top list is weighed by, when the table has one; it stays in the row.
var _weight_column: String = ""
var _entries: Array = []
var _rows: GDScript = load(ROWS_PATH)
## The page of the top list shown, from 0; a list longer than PAGE_ROWS is read a page at a time.
var _page: int = 0


## Tells the widget what the top list holds and a key that keeps its open rows (the edited object and field).
func setup(entry_class: String, key: String, owner_class: String = "", weight_column: String = "") -> void:
	_entry_class = entry_class
	_key = key
	_owner_class = owner_class
	_weight_column = weight_column


## Shows these entries (a typed list of Resources). The same list again draws nothing.
func set_entries(entries: Array) -> void:
	if entries == _entries and get_child_count() > 0:
		return
	_entries = entries
	_rebuild()


func entries() -> Array:
	return _entries


## How many rows the top list holds.
func row_count() -> int:
	return _entries.size()


## Opens or closes the row at a path, as a click on its arrow does.
func set_open(path: Array, open: bool) -> void:
	_open[_open_key(path)] = open
	_rebuild()


func is_open(path: Array) -> bool:
	return bool(_open.get(_open_key(path), false))


func _open_key(path: Array) -> String:
	return "%s:%s" % [_key, ".".join(PackedStringArray(path.map(func(step: Variant) -> String: return str(step))))]


func _rebuild() -> void:
	for stale: Node in get_children():
		remove_child(stale)
		stale.queue_free()
	if _entry_class.is_empty():
		return
	add_child(_level(_entries, _entry_class, [], []))


# ── One level: a header, the rows, their open parts, an Add button ────────────────────────────────────────────


## The grid of one list: `list` holds entries of `entry_class`, `owner_path` + `field` say where the list lives
## (an empty owner path and field are the top list).
func _level(list: Array, entry_class: String, owner_path: Array, field: Array) -> Control:
	var schema: Dictionary = _rows.schema_of(entry_class)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(EventSheetLookStyle.px(3.0)))
	var columns: Array = _row_columns(schema, owner_path.is_empty() and field.is_empty())
	if not list.is_empty():
		box.add_child(_header(columns))
	var first: int = 0
	var last: int = list.size()
	if owner_path.is_empty() and field.is_empty() and list.size() > PAGE_ROWS:
		_page = clampi(_page, 0, (list.size() - 1) / PAGE_ROWS)
		first = _page * PAGE_ROWS
		last = mini(list.size(), first + PAGE_ROWS)
		box.add_child(_pager(list.size()))
	for index: int in range(first, last):
		var path: Array = owner_path + field + [index] if not field.is_empty() else owner_path + [index]
		box.add_child(_row(list[index] as Object, index, list.size(), schema, columns, path, owner_path, field))
		if is_open(path):
			box.add_child(_details(list[index] as Object, schema, columns, path))
	var add: Button = Button.new()
	add.text = EventSheetL10n.translate("Add %s") % _words_of(entry_class, _owner_class if field.is_empty() else _owner_of(owner_path))
	var add_icon: Texture2D = EventSheetLookStyle.icon(&"Add")
	add.icon = add_icon
	add.alignment = HORIZONTAL_ALIGNMENT_LEFT
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.disabled = not editable
	add.pressed.connect(_on_add.bind(owner_path, field, entry_class))
	box.add_child(add)
	return box


## The class of the part at a path: the owner of a list below it.
func _owner_of(path: Array) -> String:
	var node: Object = _object_at(_entries, path) if not path.is_empty() else null
	var script: Script = node.get_script() as Script if node != null else null
	return str(script.get_global_name()) if script != null else ""


## "UHTNScorerInput" under "UHTNScorer" as "input": the words of the class name, without the ones both names begin with
## and without a closing "Entry". What an Add button says.
func _words_of(entry_class: String, owner_class: String = "") -> String:
	var words: PackedStringArray = _name_words(entry_class)
	var shared: PackedStringArray = _name_words(owner_class)
	var common: int = 0
	while common < words.size() and common < shared.size() and words[common] == shared[common]:
		common += 1
	words = words.slice(common)
	if words.size() > 1 and words[words.size() - 1].to_lower() == "entry":
		words = words.slice(0, words.size() - 1)
	if words.is_empty() or (words.size() == 1 and words[0].to_lower() == "entry"):
		words = _name_words(entry_class).slice(0, 1)
	for position: int in words.size():
		# An acronym (UHTN) keeps its capitals; every other word is plain lower case.
		words[position] = words[position] if words[position].length() > 1 and words[position] == words[position].to_upper() else words[position].to_lower()
	return " ".join(words)


## "UHTNScorerInput" as ["UHTN", "scorer", "input"], the way Godot cuts a class name into words.
func _name_words(class_name_text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var word: String = ""
	for index: int in class_name_text.length():
		var letter: String = class_name_text[index]
		var upper: bool = letter == letter.to_upper() and letter != letter.to_lower()
		var next_lower: bool = index + 1 < class_name_text.length() and class_name_text[index + 1] == class_name_text[index + 1].to_lower() and class_name_text[index + 1] != class_name_text[index + 1].to_upper()
		var before_lower: bool = index > 0 and class_name_text[index - 1] == class_name_text[index - 1].to_lower() and class_name_text[index - 1] != class_name_text[index - 1].to_upper()
		if upper and not word.is_empty() and (before_lower or next_lower):
			out.append(word)
			word = ""
		word += letter
	if not word.is_empty():
		out.append(word)
	return out


func _pager(count: int) -> Control:
	var line: HBoxContainer = HBoxContainer.new()
	var before: Button = Button.new()
	before.text = "‹"
	before.disabled = _page <= 0
	before.pressed.connect(_turn.bind(-1))
	line.add_child(before)
	var label: Label = Label.new()
	var from: int = _page * PAGE_ROWS + 1
	label.text = EventSheetL10n.translate("Rows %d-%d of %d") % [from, mini(count, from + PAGE_ROWS - 1), count]
	label.add_theme_color_override("font_color", EventSheetLookStyle.quiet())
	line.add_child(label)
	var after: Button = Button.new()
	after.text = "›"
	after.disabled = (_page + 1) * PAGE_ROWS >= count
	after.pressed.connect(_turn.bind(1))
	line.add_child(after)
	return line


func _turn(step: int) -> void:
	_page += step
	_rebuild()


## The columns a row draws. A row that holds parts keeps its text columns (and the number its share is worked out from)
## in the line and puts the other plain values inside, where the board names them; a row with no parts shows them all.
func _row_columns(schema: Dictionary, top: bool) -> Array:
	var columns: Array = []
	var parts: bool = _has_parts(schema)
	for column: Dictionary in schema["columns"]:
		var long: bool = (schema["texts"] as Array).has(str(column.get("name", "")))
		if long:
			continue
		if not parts or str(column.get("type", "String")) == "String" or (top and str(column.get("name", "")) == _weight_column):
			columns.append(column)
	return columns


## The plain values a row holds that its line leaves out.
func _inside_columns(schema: Dictionary, shown: Array) -> Array:
	var columns: Array = []
	for column: Dictionary in schema["columns"]:
		if not shown.has(column) and not (schema["texts"] as Array).has(str(column.get("name", ""))):
			columns.append(column)
	return columns


func _header(columns: Array) -> Control:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_child(_spacer(EventSheetLookStyle.px(22.0)))
	for column: Dictionary in columns:
		var head: Label = Label.new()
		head.text = head_label(str(column.get("name", "")))
		head.add_theme_color_override("font_color", EventSheetLookStyle.quiet())
		# The full field name, then its note: the heading itself is the plain words, never cut.
		var about: String = str(column.get("about", "")).strip_edges()
		head.tooltip_text = str(column.get("name", "")) if about.is_empty() else "%s\n%s" % [str(column.get("name", "")), about]
		_size_cell(head, column)
		line.add_child(head)
	var summary: Control = Control.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.size_flags_stretch_ratio = 1.4
	summary.custom_minimum_size.x = EventSheetLookStyle.px(110.0)
	line.add_child(summary)
	line.add_child(_spacer(EventSheetLookStyle.px(26.0)))
	return line


func _spacer(width: float) -> Control:
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = width
	return gap


## A field name as the words a person reads at the top of its column: "value_is_key" as "value is key".
static func head_label(field: String) -> String:
	return field.replace("_", " ").strip_edges()


## The room a column's heading needs to be read whole, and so the least its cells may be.
static func head_room(column: Dictionary) -> float:
	var words: String = head_label(str(column.get("name", "")))
	return EventSheetLookStyle.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, EventSheetLookStyle.font_size()).x + EventSheetLookStyle.px(8.0)


## A cell takes its share of the row by kind: text stretches, a number or a tick keeps the room it needs. No column is
## narrower than its own heading, so a heading is never cut.
func _size_cell(cell: Control, column: Dictionary) -> void:
	match str(column.get("type", "String")):
		"int", "float":
			cell.custom_minimum_size.x = maxf(EventSheetLookStyle.text_room("99999"), head_room(column))
			cell.size_flags_horizontal = Control.SIZE_FILL
		"bool":
			cell.custom_minimum_size.x = maxf(EventSheetLookStyle.px(28.0), head_room(column))
			cell.size_flags_horizontal = Control.SIZE_FILL
		_:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio = 1.0
			cell.custom_minimum_size.x = maxf(EventSheetLookStyle.px(48.0), head_room(column))


func _row(entry: Object, index: int, count: int, schema: Dictionary, columns: Array, path: Array, owner_path: Array, field: Array) -> Control:
	var line: HBoxContainer = HBoxContainer.new()
	var arrow: Button = Button.new()
	arrow.flat = true
	var has_parts: bool = _has_parts(schema)
	arrow.disabled = not has_parts
	arrow.icon = EventSheetLookStyle.icon(&"GuiTreeArrowDown" if is_open(path) else &"GuiTreeArrowRight") if has_parts else null
	arrow.custom_minimum_size.x = EventSheetLookStyle.px(22.0)
	arrow.tooltip_text = EventSheetL10n.translate("Open this row to see what it holds.") if has_parts else ""
	arrow.pressed.connect(func() -> void: set_open(path, not is_open(path)))
	arrow.gui_input.connect(_on_row_menu.bind(arrow, index, count, owner_path, field))
	line.add_child(arrow)
	for column: Dictionary in columns:
		var cell: Control = _cell(entry, column, path)
		_size_cell(cell, column)
		line.add_child(cell)
	var summary: Label = Label.new()
	summary.text = _summary(entry, schema)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.size_flags_stretch_ratio = 1.4
	# What does not fit on one line wraps between words, and the whole of it is on hover; it is never cut mid-word.
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size.x = EventSheetLookStyle.px(110.0)
	summary.tooltip_text = summary.text
	summary.add_theme_color_override("font_color", EventSheetLookStyle.quiet())
	line.add_child(summary)
	var remove: Button = EventSheetLookStyle.icon_button(&"Remove", "✕", EventSheetL10n.translate("Remove this row"))
	remove.disabled = not editable
	remove.pressed.connect(_on_remove.bind(owner_path, field, index))
	line.add_child(remove)
	return line


func _has_parts(schema: Dictionary) -> bool:
	for part: String in ["lists", "refs", "words", "maps", "texts"]:
		if not (schema[part] as Array).is_empty():
			return true
	return false


## "1 change, 2 choices": what a row holds, for the line beside it.
func _summary(entry: Object, schema: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for list: Dictionary in schema["lists"]:
		var held: Variant = entry.get(str(list["field"]))
		var count: int = (held as Array).size() if held is Array else 0
		if count > 0:
			parts.append("%d %s" % [count, _noun(str(list["field"]), count)])
	for map_field: String in schema["maps"]:
		var held: Variant = entry.get(map_field)
		if held is Dictionary and not (held as Dictionary).is_empty():
			parts.append("%d %s" % [(held as Dictionary).size(), _noun(map_field, (held as Dictionary).size())])
	for ref: Dictionary in schema["refs"]:
		var held: Variant = entry.get(str(ref["field"]))
		if held is Object:
			var named: String = (held as Resource).resource_name if held is Resource else ""
			parts.append("%s: %s" % [str(ref["field"]), named if not named.is_empty() else "set"])
	for word_field: String in schema["words"]:
		var held: Variant = entry.get(word_field)
		if held is Array and not (held as Array).is_empty():
			parts.append(", ".join(PackedStringArray(held)))
	if parts.is_empty():
		return _when_empty(entry, schema)
	return ", ".join(parts)


## What a row says when every list it holds is empty, read from the note on the list: a field described "... A task with none
## is a step your sheet runs." leaves "a step your sheet runs" beside a row that has nothing in it. No note, no words.
func _when_empty(entry: Object, schema: Dictionary) -> String:
	var script: Script = entry.get_script() as Script if entry != null else null
	var entry_class: String = str(script.get_global_name()) if script != null else ""
	for list: Dictionary in schema["lists"]:
		var note: String = str(_notes_of(entry_class).get(str(list["field"]), ""))
		var at: int = note.find(" with none is ")
		if at >= 0:
			return note.substr(at + " with none is ".length()).strip_edges().trim_suffix(".")
	return ""


## The `##` note above each field of a class, kept for as long as the editor runs.
static var _notes: Dictionary = {}


func _notes_of(entry_class: String) -> Dictionary:
	if not _notes.has(entry_class):
		var script: Script = _rows.script_of(entry_class)
		_notes[entry_class] = _rows.notes_in(script.source_code) if script != null and script.has_source_code() else {}
	return _notes[entry_class]


## "changes" as "change" when there is one of them.
func _noun(field: String, count: int) -> String:
	var plain: String = field.replace("_", " ")
	return plain.trim_suffix("s") if count == 1 and plain.ends_with("s") else plain


# ── Cells ─────────────────────────────────────────────────────────────────────────────────────────────────────


func _cell(entry: Object, column: Dictionary, path: Array) -> Control:
	var name: String = str(column.get("name", ""))
	var current: Variant = entry.get(name)
	match str(column.get("type", "String")):
		"int", "float":
			var spin: Range = EventSheetLookStyle.number_field("", EventSheetLookStyle.NO_COLOUR, false)
			EventSheetLookStyle.open_number_field(spin, 1.0 if str(column.get("type")) == "int" else 0.01)
			spin.set_value_no_signal(float(current))
			EventSheetLookStyle.set_number_field_locked(spin, not editable)
			spin.tooltip_text = str(column.get("about", ""))
			spin.value_changed.connect(func(number: float) -> void: _set_field(path, name, int(number) if str(column.get("type")) == "int" else number))
			return spin
		"bool":
			var check: CheckBox = CheckBox.new()
			check.button_pressed = bool(current)
			check.disabled = not editable
			check.tooltip_text = str(column.get("about", ""))
			check.toggled.connect(func(pressed: bool) -> void: _set_field(path, name, pressed))
			return check
		"enum":
			var choice: OptionButton = OptionButton.new()
			choice.disabled = not editable
			choice.tooltip_text = str(column.get("about", ""))
			var options: Array = column.get("options", []) as Array
			for position: int in options.size():
				choice.add_item(str((options[position] as Dictionary).get("label", "")))
				if str((options[position] as Dictionary).get("key", "")) == str(current):
					choice.select(position)
			choice.item_selected.connect(func(chosen: int) -> void: _set_field(path, name, int(str((options[chosen] as Dictionary).get("key", "0")))))
			return choice
	var edit: LineEdit = LineEdit.new()
	edit.text = str(current)
	edit.editable = editable
	edit.tooltip_text = str(column.get("about", ""))
	edit.text_changed.connect(func(text: String) -> void: _set_field(path, name, text))
	return edit


# ── What an open row holds ────────────────────────────────────────────────────────────────────────────────────


func _details(entry: Object, schema: Dictionary, shown: Array, path: Array) -> Control:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(EventSheetLookStyle.px(14.0)))
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", EventSheetLookStyle.panel_box())
	margin.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(EventSheetLookStyle.px(6.0)))
	panel.add_child(box)
	for column: Dictionary in _inside_columns(schema, shown):
		var named: HBoxContainer = HBoxContainer.new()
		var label: Label = _caption(str(column.get("name", "")))
		label.custom_minimum_size.x = EventSheetLookStyle.px(90.0)
		named.add_child(label)
		var cell: Control = _cell(entry, column, path)
		if str(column.get("type", "String")) in ["int", "float"]:
			cell.custom_minimum_size.x = EventSheetLookStyle.px(90.0)
		else:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.add_child(cell)
		box.add_child(named)
	for field: String in schema["texts"]:
		box.add_child(_caption(field))
		var area: TextEdit = TextEdit.new()
		area.text = str(entry.get(field))
		area.custom_minimum_size.y = EventSheetLookStyle.px(64.0)
		area.scroll_fit_content_height = true
		area.editable = editable
		area.text_changed.connect(func() -> void: _set_field(path, field, area.text))
		box.add_child(area)
	for field: String in schema["words"]:
		box.add_child(_caption(field))
		box.add_child(_words(entry, field, path))
	for field: String in schema["maps"]:
		box.add_child(_caption(field))
		box.add_child(_map(entry, field, path))
	for ref: Dictionary in schema["refs"]:
		box.add_child(_caption(str(ref["field"])))
		box.add_child(_ref(entry, str(ref["field"]), str(ref["class"]), path))
	for list: Dictionary in schema["lists"]:
		var held: Variant = entry.get(str(list["field"]))
		var count: int = (held as Array).size() if held is Array else 0
		box.add_child(_caption("%s  (%d)" % [str(list["field"]), count]))
		box.add_child(_level(held as Array if held is Array else [], str(list["class"]), path, [str(list["field"])]))
	return margin


func _caption(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text.replace("_", " ")
	label.add_theme_color_override("font_color", EventSheetLookStyle.quiet())
	return label


## The names a list of words can point at: the ids of the top list's entries, when the entries have one.
func _known_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for entry: Variant in _entries:
		if entry is Object and (entry as Object).get("id") != null and not str((entry as Object).get("id")).is_empty():
			names.append(str((entry as Object).get("id")))
	return names


## A list of words, each picked from the names the top list knows (a step names a task).
func _words(entry: Object, field: String, path: Array) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	var held: Array = entry.get(field) as Array
	var known: PackedStringArray = _known_names()
	for index: int in held.size():
		var line: HBoxContainer = HBoxContainer.new()
		if known.is_empty():
			var edit: LineEdit = LineEdit.new()
			edit.text = str(held[index])
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.text_changed.connect(func(text: String) -> void: _set_word(path, field, index, text))
			line.add_child(edit)
		else:
			var picker: OptionButton = OptionButton.new()
			picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var chosen: int = -1
			for position: int in known.size():
				picker.add_item(known[position])
				if known[position] == str(held[index]):
					chosen = position
			if chosen < 0:
				picker.add_item(EventSheetL10n.translate("%s (matches no task)") % str(held[index]))
				chosen = known.size()
			picker.select(chosen)
			picker.item_selected.connect(func(position: int) -> void: _set_word(path, field, index, known[position] if position < known.size() else str(held[index])))
			line.add_child(picker)
		var remove: Button = EventSheetLookStyle.icon_button(&"Remove", "✕", EventSheetL10n.translate("Remove this one"))
		remove.pressed.connect(func() -> void: _words_edit(path, field, index, null))
		line.add_child(remove)
		box.add_child(line)
	var add: Button = Button.new()
	add.text = EventSheetL10n.translate("Add one")
	add.icon = EventSheetLookStyle.icon(&"Add")
	add.alignment = HORIZONTAL_ALIGNMENT_LEFT
	add.pressed.connect(func() -> void: _words_edit(path, field, -1, known[0] if not known.is_empty() else ""))
	box.add_child(add)
	return box


## A dictionary of words: a key and a value on each line.
func _map(entry: Object, field: String, path: Array) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	var held: Dictionary = entry.get(field) as Dictionary
	for key: Variant in held.keys():
		var line: HBoxContainer = HBoxContainer.new()
		var key_edit: LineEdit = LineEdit.new()
		key_edit.text = str(key)
		key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_edit.text_submitted.connect(func(text: String) -> void: _map_edit(path, field, str(key), text, null))
		key_edit.focus_exited.connect(func() -> void: _map_edit(path, field, str(key), key_edit.text, null))
		line.add_child(key_edit)
		var value_edit: LineEdit = LineEdit.new()
		value_edit.text = str(held[key])
		value_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value_edit.text_changed.connect(func(text: String) -> void: _map_edit(path, field, str(key), str(key), text, false, false))
		line.add_child(value_edit)
		var remove: Button = EventSheetLookStyle.icon_button(&"Remove", "✕", EventSheetL10n.translate("Remove this one"))
		remove.pressed.connect(func() -> void: _map_edit(path, field, str(key), "", "", true))
		line.add_child(remove)
		box.add_child(line)
	var add: Button = Button.new()
	add.text = EventSheetL10n.translate("Add one")
	add.icon = EventSheetLookStyle.icon(&"Add")
	add.alignment = HORIZONTAL_ALIGNMENT_LEFT
	add.pressed.connect(func() -> void: _map_edit(path, field, "", "key", "value"))
	box.add_child(add)
	return box


## A single Resource a row points at (a way's scorer): picked from the ones the list already holds, or none. What it
## holds shows under it as a list of its own. A Resource more than one row points at is one object, shared.
func _ref(entry: Object, field: String, ref_class: String, path: Array) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	var picker: OptionButton = OptionButton.new()
	picker.add_item(EventSheetL10n.translate("(none)"))
	var found: Array = []
	_collect(_entries, ref_class, found)
	var current: Variant = entry.get(field)
	var chosen: int = 0
	for position: int in found.size():
		var named: String = (found[position] as Resource).resource_name
		picker.add_item(named if not named.is_empty() else EventSheetL10n.translate("(unnamed)"))
		if found[position] == current:
			chosen = position + 1
	picker.add_item(EventSheetL10n.translate("New %s") % _words_of(ref_class))
	picker.select(chosen)
	picker.item_selected.connect(func(position: int) -> void:
		if position == 0:
			_set_field(path, field, null)
		elif position <= found.size():
			_set_field(path, field, found[position - 1])
		else:
			_set_field(path, field, _new_entry(ref_class)))
	box.add_child(picker)
	if current is Object:
		var schema: Dictionary = _rows.schema_of(ref_class)
		for list: Dictionary in schema["lists"]:
			var held: Variant = (current as Object).get(str(list["field"]))
			box.add_child(_caption(str(list["field"])))
			box.add_child(_level(held as Array if held is Array else [], str(list["class"]), path + [field, 0], [str(list["field"])]))
	return box


## Every object of a class the list holds anywhere below it, each once.
func _collect(list: Array, wanted: String, found: Array) -> void:
	for entry: Variant in list:
		if not (entry is Object):
			continue
		var script: Script = (entry as Object).get_script() as Script
		if script != null and str(script.get_global_name()) == wanted and not found.has(entry):
			found.append(entry)
		for info: Dictionary in script.get_script_property_list() if script != null else []:
			var held: Variant = (entry as Object).get(str(info.get("name", "")))
			if held is Array:
				_collect(held, wanted, found)
			elif held is Resource and (held as Resource).get_script() != null:
				_collect([held], wanted, found)


# ── Edits: a copy of the changed part and of every part above it ──────────────────────────────────────────────


## The part at `path` in `list`, or null.
func _object_at(list: Array, path: Array) -> Object:
	var node: Variant = list[int(path[0])] if int(path[0]) < list.size() else null
	if path.size() == 1 or node == null:
		return node as Object
	var below: Variant = (node as Object).get(str(path[1]))
	return _object_at(below as Array if below is Array else [below], path.slice(2))


## `list` with the part at `path` changed by `change` (called with a copy of it), every part above it copied and every
## other part kept as it is.
func _updated(list: Array, path: Array, change: Callable) -> Array:
	var index: int = int(path[0])
	var copy: Resource = _rows.clone_entry(list[index] as Object)
	if path.size() == 1:
		change.call(copy)
	else:
		var field: String = str(path[1])
		var below: Variant = copy.get(field)
		if below is Array:
			copy.set(field, _updated(below as Array, path.slice(2), change))
		else:
			var rebuilt: Array = _updated([below], path.slice(2), change)
			copy.set(field, rebuilt[0])
	var out: Array = list.duplicate()
	out[index] = copy
	return out


## `list` with every part that points at `old` pointing at `replacement`, copying what it must and keeping the rest.
func _swap_refs(list: Array, old: Object, replacement: Object) -> Array:
	var out: Array = list.duplicate()
	for index: int in out.size():
		var entry: Object = out[index] as Object
		var copy: Resource = null
		var script: Script = entry.get_script() as Script
		for info: Dictionary in script.get_script_property_list():
			var field: String = str(info.get("name", ""))
			var held: Variant = entry.get(field)
			var swapped: Variant = held
			if held is Object and held == old:
				swapped = replacement
			elif held is Array and not (held as Array).is_empty() and (held as Array)[0] is Object:
				swapped = _swap_refs(held as Array, old, replacement)
				if _same_objects(swapped as Array, held as Array):
					swapped = held
			if not is_same(swapped, held) and not (swapped is Array and held is Array and _same_objects(swapped as Array, held as Array)):
				if copy == null:
					copy = _rows.clone_entry(entry)
				copy.set(field, swapped)
		if copy != null:
			out[index] = copy
	return out


func _same_objects(left: Array, right: Array) -> bool:
	if left.size() != right.size():
		return false
	for index: int in left.size():
		if not is_same(left[index], right[index]):
			return false
	return true


## Applies `change` at `path` and hands the new list on. A part a Resource inside it is shared with (a scorer) is
## swapped for its changed copy everywhere, so it stays one object.
func _commit(path: Array, change: Callable, rebuild: bool) -> void:
	var updated: Array = _updated(_entries, path, change)
	var shared_at: int = _ref_step(path)
	if shared_at >= 0:
		var old: Object = _object_at(_entries, path.slice(0, shared_at + 2))
		var fresh: Object = _object_at(updated, path.slice(0, shared_at + 2))
		if old != null and fresh != null and old != fresh:
			updated = _swap_refs(updated, old, fresh)
	_entries = updated
	changed.emit(updated)
	if rebuild:
		_rebuild()


## Where in a path the field of a single Resource is stepped through (the step before its index 0), or -1.
func _ref_step(path: Array) -> int:
	var list: Array = _entries
	var step: int = 0
	while step + 1 < path.size():
		var node: Object = list[int(path[step])] as Object if int(path[step]) < list.size() else null
		if node == null:
			return -1
		var below: Variant = node.get(str(path[step + 1]))
		if below is Array:
			list = below as Array
			step += 2
			continue
		return step + 1 if below is Object else -1
	return -1


func _set_field(path: Array, field: String, value: Variant) -> void:
	var change: Callable = func(copy: Resource) -> void:
		copy.set(field, value)
		if field == "id":
			copy.resource_name = str(value)
	# Picking a part for a row to point at changes what is drawn under it; typing in a cell does not.
	_commit(path, change, value == null or value is Resource)


func _set_word(path: Array, field: String, index: int, word: String) -> void:
	var change: Callable = func(copy: Resource) -> void:
		var list: Array = (copy.get(field) as Array).duplicate()
		list[index] = word
		copy.set(field, list)
	_commit(path, change, false)


## Adds a word at the end (`index` -1) or removes the one at `index` (`added` null).
func _words_edit(path: Array, field: String, index: int, added: Variant) -> void:
	var change: Callable = func(copy: Resource) -> void:
		var list: Array = (copy.get(field) as Array).duplicate()
		if added == null:
			list.remove_at(index)
		else:
			list.append(str(added))
		copy.set(field, list)
	_commit(path, change, true)


## Renames a key, changes a value (`value` null keeps the pair's own), adds a pair (`old_key` empty) or removes one.
func _map_edit(path: Array, field: String, old_key: String, new_key: String, value: Variant, remove: bool = false, rebuild: bool = true) -> void:
	if not remove and not old_key.is_empty() and old_key == new_key and value == null:
		return
	var change: Callable = func(copy: Resource) -> void:
		var held: Dictionary = (copy.get(field) as Dictionary).duplicate()
		if old_key.is_empty():
			var fresh: String = new_key
			while held.has(fresh):
				fresh += "_"
			held[fresh] = str(value)
		else:
			var kept: String = str(held.get(old_key, "")) if value == null else str(value)
			if remove or new_key != old_key:
				held.erase(old_key)
			if not remove and not new_key.is_empty():
				held[new_key] = kept
		copy.set(field, held)
	_commit(path, change, rebuild)


func _on_add(owner_path: Array, field: Array, entry_class: String) -> void:
	var change: Callable = func(list: Array) -> Array:
		var out: Array = list.duplicate()
		out.append(_new_entry(entry_class))
		return out
	_edit_list(owner_path, field, change)
	if owner_path.is_empty() and field.is_empty():
		_page = maxi(0, (_entries.size() - 1) / PAGE_ROWS)
		_rebuild()


func _on_remove(owner_path: Array, field: Array, index: int) -> void:
	var change: Callable = func(list: Array) -> Array:
		var out: Array = list.duplicate()
		out.remove_at(index)
		return out
	_edit_list(owner_path, field, change)


func _on_row_menu(event: InputEvent, anchor: Control, index: int, count: int, owner_path: Array, field: Array) -> void:
	if not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_RIGHT or not editable:
		return
	var menu: PopupMenu = PopupMenu.new()
	menu.add_item(EventSheetL10n.translate("Move this row up"), 0)
	menu.add_item(EventSheetL10n.translate("Move this row down"), 1)
	menu.add_item(EventSheetL10n.translate("Copy this row"), 2)
	menu.set_item_disabled(0, index <= 0)
	menu.set_item_disabled(1, index >= count - 1)
	menu.id_pressed.connect(_on_row_menu_pick.bind(index, owner_path, field))
	menu.popup_hide.connect(menu.queue_free)
	anchor.add_child(menu)
	EventSheetWindowPlacement.popup_at(menu, Vector2i(anchor.get_screen_position() + (event as InputEventMouseButton).position))


func _on_row_menu_pick(id: int, index: int, owner_path: Array, field: Array) -> void:
	var change: Callable = func(list: Array) -> Array:
		var out: Array = list.duplicate()
		var moved: Variant = out[index]
		if id == 2:
			out.insert(index + 1, _rows.clone_entry(moved as Object))
		else:
			out.remove_at(index)
			out.insert(index - 1 if id == 0 else index + 1, moved)
		return out
	_edit_list(owner_path, field, change)


## Replaces the list `field` of the part at `owner_path` (the top list when both are empty) with what `change` makes of it.
func _edit_list(owner_path: Array, field: Array, change: Callable) -> void:
	if owner_path.is_empty() and field.is_empty():
		_entries = change.call(_entries)
		changed.emit(_entries)
		_rebuild()
		return
	var name: String = str(field[0])
	var on_part: Callable = func(copy: Resource) -> void:
		var held: Variant = copy.get(name)
		copy.set(name, change.call(held as Array if held is Array else []))
	_commit(owner_path, on_part, true)


func _new_entry(entry_class: String) -> Resource:
	var made: Resource = Resource.new()
	made.set_script(_rows.script_of(entry_class))
	return made
