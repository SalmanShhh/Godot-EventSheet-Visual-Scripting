@tool
class_name EventSheetNavigate
extends RefCounted
# Ctrl+Click go-to-definition. Every zero-config addon ACE already carries its own address - its
# provider_id IS the addon script's class_name (that's how the scanner registers it) - so Ctrl+Clicking
# a behaviour-pack verb in a consumer sheet opens THAT BEHAVIOUR AS A SHEET: the jump the script editor
# can't make (it lands you in raw text) and other event-sheet tools can't make at all (their behaviors
# are sealed). Built-in Core/module ACEs have no user-meaningful definition file, so they resolve to
# nothing and Ctrl+Click keeps its multi-select meaning there (the viewport's probe arbitrates per cell).
#
# A row that calls a function of this sheet leads to that function too: Ctrl+Click on its name, or Go to
# Function on the right-click menu. The same three answers give the call its hover words.
#
# ONE helper on the dock (the future home of the back/forward jump history); the viewport stays a dumb
# emitter: it asks can_navigate() to pick the gesture and emits navigate_requested when it wins.

## The right-click item's id, far outside the ids the menus' own dispatchers match.
const MENU_GO_TO_FUNCTION := 9760

var _dock: Control = null
# class_name -> res:// script path over the addon folders; built once per session, invalidated never
# (adding an addon script means a rescan on next editor start, same as ACE discovery itself).
var _class_script_cache: Dictionary = {}
var _cache_built: bool = false


func init(dock: Control) -> void:
	_dock = dock


## The viewport's per-cell probe: true when Ctrl+Clicking this span jumps somewhere real.
func can_navigate(row_data: EventRowData, metadata: Dictionary) -> bool:
	return not resolve_target(row_data, metadata).is_empty()


## Where a cell's ACE leads: {"kind": "sheet", "path", "provider"} for an addon-backed verb, {} when
## there is nowhere meaningful to go (built-ins, non-ACE spans).
func resolve_target(row_data: EventRowData, metadata: Dictionary) -> Dictionary:
	# The head's Include bar carries its target on the span itself: it is a lens over the `extends`
	# line, so there is no ACE to resolve it from.
	var include_path: String = str(metadata.get("include_path", "")).strip_edges()
	if not include_path.is_empty():
		return {"kind": "sheet", "path": include_path, "provider": ""}
	if row_data == null or not (row_data.source_resource is EventRow):
		return {}
	var kind: String = str(metadata.get("kind", ""))
	if kind not in ["condition", "action", "trigger"]:
		return {}
	var view: EventSheetViewport = _dock._active_view()
	if view == null:
		return {}
	var function: EventFunction = _function_behind(view, row_data, metadata)
	if function != null:
		# Only the name itself leads there: a Ctrl+Click elsewhere on the cell still adds it to the selection.
		if on_name(row_data, metadata, function, view._drag_pointer_position.x, view._get_font()):
			return {"kind": "function", "name": function.function_name}
		return {}
	var ace: Resource = view._resolve_ace_resource(row_data.source_resource, kind, int(metadata.get("ace_index", -1)))
	var provider: String = ""
	if ace is ACECondition:
		provider = (ace as ACECondition).provider_id
	elif ace is ACEAction:
		provider = (ace as ACEAction).provider_id
	if provider.strip_edges().is_empty() or provider == "Core":
		return {}
	var path: String = _script_path_for_class(provider)
	if path.is_empty():
		return {}
	return {"kind": "sheet", "path": path, "provider": provider}


## The jump: open the defining behaviour script AS A SHEET (the lossless .gd-as-events open),
## remembering where you came from so Alt+Left walks straight back.
func navigate(row_data: EventRowData, _span_index: int, metadata: Dictionary) -> void:
	var target: Dictionary = resolve_target(row_data, metadata)
	if target.is_empty():
		return
	if str(target.get("kind")) == "function":
		go_to_function(str(target.get("name")))
		return
	record_current()
	open_or_focus(str(target.get("path")))
	if str(metadata.get("include_path", "")).strip_edges().is_empty():
		_dock._set_status("Opened %s - the behaviour that defines this action (Alt+Left jumps back)." % str(target.get("path")).get_file())
	else:
		_dock._set_status("Opened %s - the sheet this one includes (Alt+Left jumps back)." % str(target.get("path")).get_file())

# ── Calls of this sheet's own functions ────────────────────────────────────────────────────────


## The function of this sheet that a condition or action cell calls, or null. A function body that is not
## unlocked still answers: following a call reads, it writes nothing.
func _function_behind(view: EventSheetViewport, row_data: EventRowData, metadata: Dictionary) -> EventFunction:
	var owner_row: EventRow = row_data.source_resource as EventRow
	if owner_row == null and row_data.source_resource is EventFunction:
		owner_row = (row_data.source_resource as EventFunction).lane_event()
	var index: int = int(metadata.get("ace_index", -1))
	if owner_row == null or index < 0:
		return null
	var cells: Array = []
	match str(metadata.get("kind", "")):
		"condition":
			cells = owner_row.conditions
		"action":
			cells = owner_row.actions
	if index >= cells.size() or not (cells[index] is Resource):
		return null
	return called_function(view._sheet, cells[index])


## The function of `sheet` that `ace` is a call of: a Call row, a call on self, a condition or a line that
## is one call and nothing else. Null for every other row, and for a name two functions share.
static func called_function(sheet: EventSheetResource, ace: Resource) -> EventFunction:
	var wanted: String = ""
	if ace is RawCodeRow:
		wanted = _name_of_call((ace as RawCodeRow).code)
	elif (ace is ACEAction or ace is ACECondition) and str(ace.get("provider_id")) in ["", "Core"]:
		var params: Dictionary = ace.get("params")
		if params.is_empty():
			params = ace.get("parameters")
		match str(ace.get("ace_id")):
			"CallFunction":
				wanted = str(params.get("function_name", "")).strip_edges()
			"CallMethod":
				if str(params.get("target", "")).strip_edges() in ["", "self"]:
					wanted = str(params.get("method", "")).strip_edges()
			"ExpressionIsTrue":
				wanted = _name_of_call(str(params.get("expr", "")))
	if sheet == null or wanted.is_empty():
		return null
	var found: Array = sheet.functions.filter(func(entry: Variant) -> bool:
		return entry is EventFunction and (entry as EventFunction).function_name == wanted)
	return found[0] as EventFunction if found.size() == 1 else null


## "heal" for `heal(1)`, `self.heal(1)`, `await heal(1)` and `not heal(1)`; "" for anything that is more than
## one call, and for a call on another object.
static func _name_of_call(code: String) -> String:
	var text: String = code.strip_edges().trim_prefix("not ").trim_prefix("await ").trim_prefix("self.")
	var open_at: int = text.find("(")
	if open_at <= 0 or not text.ends_with(")") or not text.substr(0, open_at).is_valid_ascii_identifier():
		return ""
	var depth: int = 0
	for at: int in range(open_at, text.length()):
		if text[at] == "(":
			depth += 1
		elif text[at] == ")":
			depth -= 1
			if depth == 0:
				return text.substr(0, open_at) if at == text.length() - 1 else ""
	return ""


## Whether `x` lies on the function's name in the cell's words. The painter leaves where a cell's words
## begin on the span ("text_at": x and font size).
static func on_name(row_data: EventRowData, metadata: Dictionary, function: EventFunction, x: float, font: Font) -> bool:
	var text_at: Vector2 = metadata.get("text_at", Vector2.ZERO)
	for span: EventSheetSemanticSpan in row_data.spans:
		if not is_same(span.metadata, metadata):
			continue
		# As written, as published, or as words: the row may say any of the three.
		for said: String in [function.ace_display_name.strip_edges(), function.function_name,
				function.function_name.replace("_", " ").strip_edges()]:
			var at: int = -1 if said.is_empty() else span.text.findn(said)
			if at < 0:
				continue
			var from_x: float = text_at.x + font.get_string_size(span.text.left(at), HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(text_at.y)).x
			var width: float = font.get_string_size(span.text.substr(at, said.length()), HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(text_at.y)).x
			return text_at.y > 0.0 and x >= from_x and x <= from_x + width
	return false


## Folds open what hides the function, brings its row into view and selects it.
func go_to_function(function_name: String) -> void:
	var view: EventSheetViewport = _dock._active_view()
	view._input_handlers._jump_to_function(function_name)


## Go to Function on the condition and action menus, there only when the right-clicked cell is such a call.
func offer_function(menu: PopupMenu) -> void:
	if menu != _dock._action_context_menu and menu != _dock._condition_context_menu:
		return
	var old: int = menu.get_item_index(MENU_GO_TO_FUNCTION)
	if old >= 0:
		menu.remove_item(old)
	var view: EventSheetViewport = _dock._active_view()
	if view == null or _dock._context_row == null:
		return
	var function: EventFunction = _function_behind(view, _dock._context_row, _dock._context_hit.get("span_metadata", {}))
	if function == null:
		return
	menu.add_item(EventSheetL10n.translate("Go to Function"), MENU_GO_TO_FUNCTION)
	menu.set_item_metadata(menu.get_item_index(MENU_GO_TO_FUNCTION), function.function_name)
	if not menu.id_pressed.is_connected(_on_menu_id):
		menu.id_pressed.connect(_on_menu_id.bind(menu))


func _on_menu_id(id: int, menu: PopupMenu) -> void:
	if id == MENU_GO_TO_FUNCTION:
		go_to_function(str(menu.get_item_metadata(menu.get_item_index(id))))


## What a call says on hover: the function's description, then each parameter that has ## words, with its
## name and type. "" for a row that is no such call, or one with nothing written.
static func call_words(sheet: EventSheetResource, ace: Resource) -> String:
	var function: EventFunction = called_function(sheet, ace)
	if function == null:
		return ""
	var lines: PackedStringArray = PackedStringArray()
	for entry: Variant in function.params:
		var param: ACEParam = entry as ACEParam
		if param != null and not param.get_param_description().strip_edges().is_empty():
			lines.append("%s (%s): %s" % [param.id, param.type_name,
				EventSheetBBCodeLite.literal(param.get_param_description().strip_edges())])
	var description: String = function.description.strip_edges()
	if not lines.is_empty():
		description += ("" if description.is_empty() else "\n\n") + "\n".join(lines)
	return description


# ── Jump history (Alt+Left / Alt+Right) - the licence for fearless clicking ─────────────────────
# Two stacks of sheet paths. Every jump-away records the CURRENT file-backed sheet on the back stack
# and clears the forward stack (a new branch of history, exactly like a browser); Back/Forward move a
# path between the stacks and load it. Unsaved in-memory sheets have no path to return to, so they are
# skipped rather than recorded as dead entries.
var _back_stack: PackedStringArray = PackedStringArray()
var _forward_stack: PackedStringArray = PackedStringArray()


## Remember the current sheet before jumping somewhere else. Call this before any history-worthy load
## (Ctrl+Click, the palette's sheet search); skips unsaved sheets and de-dupes consecutive entries.
func record_current() -> void:
	var current: String = _current_history_path()
	if current.is_empty():
		return
	if _back_stack.size() > 0 and _back_stack[_back_stack.size() - 1] == current:
		return
	_back_stack.append(current)
	_forward_stack.clear()


func go_back() -> void:
	_history_step(_back_stack, _forward_stack, "Nothing to go back to yet - Ctrl+Click a row or open a sheet first.")


func go_forward() -> void:
	_history_step(_forward_stack, _back_stack, "Nothing ahead - Alt+Left goes back first.")


## Pops from one stack onto the other and loads the popped sheet (skipping entries whose file has
## vanished since, so a renamed pack never wedges the history).
func _history_step(from_stack: PackedStringArray, to_stack: PackedStringArray, empty_message: String) -> void:
	while from_stack.size() > 0:
		var path: String = from_stack[from_stack.size() - 1]
		from_stack.remove_at(from_stack.size() - 1)
		if not FileAccess.file_exists(path):
			continue
		var current: String = _current_history_path()
		if not current.is_empty():
			to_stack.append(current)
		open_or_focus(path)
		return
	_dock._set_status(empty_message, true)


## Opens a sheet by path - RE-FOCUSING its tab when that file is already open instead of importing a
## duplicate copy. The tab store dedupes by sheet OBJECT, and every .gd load imports a fresh resource,
## so without this every Back/Forward (or repeated Ctrl+Click) would stack duplicate tabs.
func open_or_focus(path: String) -> void:
	for index: int in range(_dock._open_tabs.size()):
		var tab: Dictionary = _dock._open_tabs[index]
		var tab_sheet: EventSheetResource = tab.get("sheet")
		if str(tab.get("path", "")) == path or (tab_sheet != null and tab_sheet.external_source_path == path):
			_dock._activate_tab(index)
			return
	_dock._load_sheet_from_path(path)


func _current_history_path() -> String:
	var sheet: EventSheetResource = _dock.get_current_sheet()
	if sheet != null and not sheet.external_source_path.is_empty():
		return sheet.external_source_path
	return str(_dock._current_sheet_path)


## class_name → script path over the addon folders. A script's class_name is a single top-of-file
## declaration, so a cheap line scan resolves it without loading the script. A script that kept the
## provider id its rows were saved under (`@ace_provider_id`) answers to that name too, and wins it:
## the old class name may now be a thin shell that only extends the class holding the code.
func _script_path_for_class(target_class: String) -> String:
	if not _cache_built:
		_cache_built = true
		var kept: Dictionary = {}
		for script_path: String in EventSheetAddonScanner.list_addon_scripts():
			var source: String = FileAccess.get_file_as_string(script_path)
			for line: String in source.split("\n", false, 40):
				if line.begins_with("class_name "):
					_class_script_cache[line.trim_prefix("class_name ").strip_edges()] = script_path
					break
				if line.begins_with("## @ace_provider_id(") or line.begins_with("# @ace_provider_id("):
					kept[line.get_slice("(", 1).get_slice(")", 0).strip_edges()] = script_path
		_class_script_cache.merge(kept, true)
	return str(_class_script_cache.get(target_class, ""))
