# Godot EventSheets - MCP server (protocol core)
# A Model Context Protocol server exposing event sheets to AI assistants: list/read sheets (.tres and
# .gd), browse the ACE registry, compile (dry-run by default), lint GDScript blocks, explain a line,
# verify the round trip, and edit rows - insert, edit, delete, comments, variable properties and
# renames. JSON-RPC 2.0, transport-free: the stdio loop lives in run_mcp_server.gd and the editor's
# live link in mcp_live_link.gd, and both hand each message to handle_message here, so tests drive it
# directly.
#
# WHERE A SHEET COMES FROM, and where an edit goes. With `live_host` unset (the headless stdio server,
# CI, the tests) every tool reads the file on disk and every edit writes it: a `.tres` through
# ResourceSaver, a `.gd` only when the bytes it would write open as a sheet and save back unchanged.
# Either way the script the edited sheet writes must be one Godot loads, asked before anything changes.
# With `live_host` set (the running editor answering through its live link) a sheet open in a tab is
# read as the tab holds it, unsaved edits included, and an edit goes through the dock's own undo
# funnel - the open tab redraws, the step lands in the editor's history, Ctrl+Z takes it back, and
# the file is written when the person saves, as for any other edit.
@tool
class_name EventSheetMCPServer
extends RefCounted

## The oldest handshake version, answered to a client that names none.
const PROTOCOL_VERSION := "2024-11-05"
## The handshake, the per-request protocol and the tool list: what is answered without this file.
const PROTOCOL := preload("res://addons/eventsheet/mcp/mcp_protocol.gd")
const ARGUMENTS := preload("res://addons/eventsheet/mcp/mcp_arguments.gd")
const ACE_LIST := preload("res://addons/eventsheet/mcp/mcp_ace_list.gd")
const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")
const STATEMENTS := preload("res://addons/eventsheet/mcp/mcp_statements.gd")
const FUNCTIONS := preload("res://addons/eventsheet/mcp/mcp_functions.gd")
const RENAMES := preload("res://addons/eventsheet/mcp/mcp_renames.gd")
const SHEET_READ := preload("res://addons/eventsheet/mcp/mcp_sheet_read.gd")
const LOAD_CHECK := preload("res://addons/eventsheet/mcp/mcp_load_check.gd")
## Loaded by path: it builds rows with the canvas's builder, which only read_sheet needs.
const ROW_WORDS_PATH := "res://addons/eventsheet/mcp/mcp_row_words.gd"
const SHIPPED_PACKS := preload("res://addons/eventforge/shipped_pack_folders.gd")
const EVENT_SHEET_EDITOR_PATH := "res://addons/eventforge/editor/event_sheet_editor.gd"
## The contract gate behind `verify`, loaded by path when first asked: it reads the migration report,
## and naming it here would make the first answer of every session wait ten seconds for its compile.
const VERIFY_PATH := "res://addons/eventforge/verify.gd"
## The public API, for the Doctor - loaded by path for the same reason: it names most of the plugin.
const API_PATH := "res://addons/eventsheet/api/eventsheets.gd"
const SAFE_FILE_PATH := "res://addons/eventforge/safe_file.gd"
const FAILURE_WORDS_PATH := "res://addons/eventforge/failure_words.gd"

## Off-switch marker. The editor (View ▸ MCP Server) creates/removes this; the stdio server is a
## SEPARATE long-lived process, so it re-checks the file live per request rather than caching a
## setting. `user://` resolves to the same place for editor + server (same project), and the file is
## per-machine + uncommitted. Absent = ON (the default). The editor's live link reads it too.
const DISABLED_MARKER := "user://eventsheets_mcp_disabled"

## The folder the plugin's own behaviour packs live in. Its shipped folders are the plugin's code,
## not the project's, so list_sheets leaves them out the way it leaves out addons/.
const PACKS_ROOT := "res://eventsheet_addons/"

## The variable fields set by variable_properties: what the variable shows in the Inspector and how.
## Its name, type and starting value are the row's own edits (rename, edit_row), not export options.
const VARIABLE_ROW_FIELDS: PackedStringArray = ["exported", "export_hint", "options", "attributes", "description"]
const VARIABLE_ENTRY_FIELDS: PackedStringArray = ["exported", "options", "attributes", "description"]

## Test/override hook: null = consult the live marker; true/false force the state.
static var enabled_override: Variant = null

## The running editor, when this server answers through its live link: an object with
## `sheet_open_at(path) -> EventSheetResource` (the tab's live sheet, or null), `open_tabs() -> Array`
## ([{path, unsaved}]) and `edit_sheet(path, label, mutation) -> Dictionary` ({} or {"error"}). Null
## for the headless server, which reads and writes files.
var live_host: Object = null

## The workspace built only to read its vocabulary off, loaded by path when list_aces is first
## asked: naming its class here would compile the whole editor before the server answered anything.
var _registry_editor: Object = null
var _registry: EventSheetACERegistry = null


## Whether the server is currently allowed to serve tools. Live (re-read each call) so the
## editor toggle takes effect without the AI client reconnecting.
static func is_enabled() -> bool:
	if enabled_override != null:
		return bool(enabled_override)
	return not FileAccess.file_exists(DISABLED_MARKER)


## The tools that change a sheet. The live link opens the sheet such a call names in a tab before
## the call runs, so the edit has a tab to land in and an undo step to land as.
static func edits_sheet(tool_name: String) -> bool:
	return tool_name in ["apply_snippet", "edit_row", "delete_row", "comment", "rename", "variable_properties"]


## Handles one JSON-RPC message. Returns the response Dictionary, or null for
## notifications (which never get responses). Both protocol eras are settled by PROTOCOL; only a tool
## call it could not answer on its own runs here.
func handle_message(message: Dictionary) -> Variant:
	var front: Dictionary = PROTOCOL.front(message, is_enabled())
	if front.has("reply"):
		return front["reply"]
	return PROTOCOL.seal(message, _handle_tool_call(message))


func _handle_tool_call(message: Dictionary) -> Dictionary:
	var params: Dictionary = message.get("params", {}) if message.get("params") is Dictionary else {}
	var read: Dictionary = ARGUMENTS.of(params)
	if read.has("error"):
		return PROTOCOL.tool_error(message, read["error"])
	var arguments: Dictionary = read["arguments"]
	var outcome: Dictionary
	match str(params.get("name", "")):
		"list_sheets":
			outcome = _tool_list_sheets()
		"read_sheet":
			outcome = _tool_read_sheet(arguments)
		"list_aces":
			outcome = _tool_list_aces(arguments)
		"compile_sheet":
			outcome = _tool_compile_sheet(arguments)
		"lint_block":
			outcome = _tool_lint_block(arguments)
		"apply_snippet":
			outcome = _tool_apply_snippet(arguments)
		"edit_row":
			outcome = _tool_edit_row(arguments)
		"delete_row":
			outcome = _tool_delete_row(arguments)
		"comment":
			outcome = _tool_comment(arguments)
		"variable_properties":
			outcome = _tool_variable_properties(arguments)
		"rename":
			outcome = _tool_rename(arguments)
		"explain":
			outcome = _tool_explain(arguments)
		"verify":
			outcome = _tool_verify(arguments)
		"run_doctor":
			outcome = _tool_run_doctor()
		_:
			outcome = {"error": "Unknown tool: %s" % str(params.get("name", ""))}
	if outcome.is_empty():
		# Every tool answers something: nothing at all means it stopped on a script error.
		outcome = {"error": "%s stopped before it had an answer. Read the sheet again to see how it stands." % str(params.get("name", ""))}
	if outcome.has("error"):
		return PROTOCOL.tool_error(message, str(outcome.get("error")))
	return _result(message, {
		"content": [{"type": "text", "text": JSON.stringify(outcome, "  ")}]
	})

# ── Tools: reading ────────────────────────────────────────────────────────────


## Every event sheet in the project: each stored `.tres` sheet (header pre-filter) and each `.gd`
## script, since any script opens as a sheet and `.gd` is the default format. The plugin's own code
## (addons/ and the behaviour packs it ships) is left out; a pack the project made itself is listed.
## In the editor, the sheets open in its tabs are named too, with whether each has unsaved edits.
func _tool_list_sheets() -> Dictionary:
	var sheets: Array = []
	_scan_for_sheets("res://", sheets)
	# Path order, always - the directory walk hands files back in filesystem order (near-alphabetical
	# on NTFS, hash order on ext4), so an unsorted listing answers the same question differently per
	# platform.
	sheets.sort()
	var listing: Dictionary = {"sheets": sheets}
	if live_host != null:
		listing["open_in_editor"] = live_host.call("open_tabs")
	return listing


## A script of a pack this plugin ships, or one of the runtime scripts at the packs folder's root.
static func _is_plugin_pack_script(path: String) -> bool:
	if not path.begins_with(PACKS_ROOT):
		return false
	var below: String = path.trim_prefix(PACKS_ROOT)
	if not below.contains("/"):
		return true
	return SHIPPED_PACKS.FOLDERS.has(below.get_slice("/", 0))


func _scan_for_sheets(directory_path: String, into: Array) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry: String = directory.get_next()
	while not entry.is_empty():
		var full_path: String = directory_path.path_join(entry)
		if directory.current_is_dir():
			# A folder holding .gdignore is one Godot itself does not import, so nothing in it is a sheet.
			if not entry.begins_with(".") and entry != "addons" and not FileAccess.file_exists(full_path.path_join(".gdignore")):
				_scan_for_sheets(full_path, into)
		elif entry.ends_with(".tres"):
			var header: String = FileAccess.get_file_as_string(full_path).left(400)
			if header.contains("EventSheetResource") or header.contains("event_sheet.gd"):
				into.append(full_path)
		elif entry.ends_with(".gd") and not _is_plugin_pack_script(full_path):
			into.append(full_path)
		entry = directory.get_next()
	directory.list_dir_end()


## Structured JSON view of a sheet (.tres, or any .gd opened as a sheet). Every row carries its
## `address`, which the editing tools take back; a `.gd` sheet's rows also carry the file `lines`
## each one is written on. In the editor, a sheet open in a tab is read as the tab holds it.
func _tool_read_sheet(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var sheet: EventSheetResource = _sheet_for_reading(path)
	if sheet == null:
		return {"error": "Not an event sheet: %s" % path}
	var context: Dictionary = _read_context(sheet)
	var payload: Dictionary = {
		"path": path,
		"host_class": sheet.host_class,
		"behavior_mode": sheet.behavior_mode,
		"custom_class_name": sheet.custom_class_name,
		"includes": Array(sheet.includes),
		"variables": sheet.variables,
		"functions": SHEET_READ.functions(sheet.functions, context),
		"rows": SHEET_READ.rows(sheet.events, "", context)
	}
	if live_host != null:
		payload["read_from"] = "editor" if _live_sheet(path) != null else "disk"
	return payload


## What read_sheet needs beside the rows: the canvas's words for them, and for a sheet written to a
## `.gd` the script it saves to (written nowhere) and the lines each row is on. A stored sheet's
## generated file is not its source, so it is given no line numbers.
func _read_context(sheet: EventSheetResource) -> Dictionary:
	var context: Dictionary = SHEET_READ.new_context()
	_ensure_registry()
	context["words"] = load(ROW_WORDS_PATH).of(sheet, _registry)
	if sheet.external_source_path.is_empty():
		return context
	var emitted: Dictionary = EventSheetCompiler.echo(sheet)
	context["written"] = str(emitted.get("output", "")).split("\n")
	for entry: Variant in emitted.get("source_map", []):
		if entry is Dictionary:
			var key: String = str((entry as Dictionary).get("uid", ""))
			if not (context["lines"] as Dictionary).has(key):
				context["lines"][key] = [int((entry as Dictionary).get("start", 0)), int((entry as Dictionary).get("end", 0))]
	return context


## Composition-policy enforcement over MCP: when the
## project restricts include sources to a tag, addon ACEs without that tag disappear
## from list_aces - an AI assistant told "only approved addons" is policy-BOUND, not
## policy-advised. Core builtins always list.
func _policy_allows_definition(definition: ACEDefinition) -> bool:
	var include_sources: String = str(EventSheetCompiler._addon_policy("include_sources", "anywhere"))
	if not include_sources.begins_with("tagged:"):
		return true
	if definition.provider_id == "Core":
		return true
	var required_tag: String = include_sources.trim_prefix("tagged:").strip_edges()
	var definition_tags: Array = definition.metadata.get("tags", []) if definition.metadata.get("tags") is Array else []
	return definition_tags.has(required_tag)


## The vocabulary, or the part of it asked for (see ACE_LIST), under the project's include policy.
func _tool_list_aces(arguments: Dictionary) -> Dictionary:
	_ensure_registry()
	var allowed: Array = []
	for definition: ACEDefinition in _registry.get_all_definitions():
		if _policy_allows_definition(definition):
			allowed.append(definition)
	return ACE_LIST.answer(allowed, arguments)


## Compiles a sheet. Dry-run by default (output returned, nothing overwritten), and in the editor the
## dry run compiles the tab as it is, unsaved edits included. write_output=true compiles the FILE to
## its real output path.
func _tool_compile_sheet(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var write_output: bool = bool(arguments.get("write_output", false))
	var sheet: EventSheetResource = _load_sheet(path) if write_output else _sheet_for_reading(path)
	if sheet == null:
		return {"error": "Not an event sheet: %s" % path}
	var result: Dictionary = EventSheetCompiler.compile(sheet, "") if write_output else EventSheetCompiler.echo(sheet)
	return {
		"success": bool(result.get("success", false)),
		"errors": result.get("errors", []),
		"warnings": result.get("warnings", []),
		"wrote_file": write_output and bool(result.get("success", false)),
		"output": str(result.get("output", ""))
	}


## Compile-checks a GDScript block/expression against an optional sheet's context.
func _tool_lint_block(arguments: Dictionary) -> Dictionary:
	var sheet: EventSheetResource = null
	if not str(arguments.get("sheet_path", "")).is_empty():
		sheet = _sheet_for_reading(str(arguments.get("sheet_path", "")))
	var verdict: Dictionary = EventSheetGDScriptLint.lint(
		str(arguments.get("code", "")),
		bool(arguments.get("in_flow", true)),
		sheet
	)
	return {"ok": bool(verdict.get("ok", false)), "problem": str(verdict.get("error", ""))}


## Which row one line of a `.gd` became: the file is opened the way the editor opens it, saved back
## the way the editor saves it (written nowhere), and the line looked up in what that save maps each
## row to. A file that does not save back byte for byte is told so, because there its line numbers
## no longer mean the same lines. Reads the file on disk - the line is a line of the file.
func _tool_explain(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var number: int = int(arguments.get("line", 0))
	if not path.ends_with(".gd") or not FileAccess.file_exists(path):
		return {"error": "explain reads a .gd file: %s" % path}
	var source: String = FileAccess.get_file_as_string(path)
	var file_lines: PackedStringArray = source.split("\n")
	if number < 1 or number > file_lines.size():
		return {"error": "%s has no line %d (it has %d)." % [path, number, file_lines.size()]}
	var answer: Dictionary = {"path": path, "line": number, "text": file_lines[number - 1]}
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true, path)
	if sheet == null:
		answer["row"] = null
		answer["reason"] = "this file does not open as a sheet"
		return answer
	sheet.external_source_path = path
	var emitted: Dictionary = EventSheetCompiler.echo(sheet)
	if str(emitted.get("output", "")) != source:
		answer["row"] = null
		answer["reason"] = "this file does not save back byte for byte, so no line number maps"
		return answer
	var source_map: Array = emitted.get("source_map", []) as Array
	var row: Resource = EventSheetLineRowMapper.resource_for_line(source_map, number)
	if row == null:
		answer["row"] = null
		answer["reason"] = "no row is written on this line"
		return answer
	var address: String = ROW_EDITS.address_of(sheet, row)
	var range_lines: Vector2i = EventSheetLineRowMapper.range_for_resource(source_map, row)
	answer["row"] = address if not address.is_empty() else null
	answer["kind"] = ROW_EDITS.kinds_of([row])[0]
	answer["lines"] = [range_lines.x, range_lines.y]
	var detail: Dictionary = SHEET_READ.row(row, address, SHEET_READ.new_context())
	if not detail.is_empty():
		answer["detail"] = detail
	if address.is_empty():
		answer["reason"] = "the row has no address of its own"
	return answer


## The standing contracts over files, the way addons/eventforge/cli/verify_sheets.gd checks them: each file parses,
## opens as a sheet and saves back byte for byte, holds no doubled baked local, and has no migration
## row waiting on a person. No paths = the whole project, which reads every script and is slow; name
## the files changed. Read-only.
func _tool_verify(arguments: Dictionary) -> Dictionary:
	var requested: PackedStringArray = PackedStringArray()
	var given: Variant = arguments.get("paths", [])
	if given is Array:
		for entry: Variant in given as Array:
			requested.append(str(entry))
	elif given is String and not str(given).is_empty():
		requested.append(str(given))
	var gate: Script = load(VERIFY_PATH)
	var result: Dictionary = gate.call("run", requested, PackedStringArray(), "res://addons/eventsheet/mcp/run_mcp_server.gd")
	var failures: Array = []
	for failure: Variant in result.get("failures", []):
		if failure is Dictionary:
			failures.append({
				"check": str((failure as Dictionary).get("check", "")),
				"path": str((failure as Dictionary).get("path", "")),
				"line": int((failure as Dictionary).get("line", 0)),
				"message": str((failure as Dictionary).get("message", "")),
				"text": str(gate.call("failure_line", failure as Dictionary))
			})
	return {
		"files": int(result.get("files", 0)),
		"passed": failures.is_empty(),
		"failures": failures,
		"verdict": str(gate.call("verdict", result))
	}

# ── Tools: editing ────────────────────────────────────────────────────────────


## Inserts rows from snippet text OR plain GDScript (converted through the same lossless lift the
## editor's paste uses). With no `parent` they go at the top level; `parent` names an event or a group
## by address and they go inside it. `position` is the index among that level's rows (default: the
## end). Bare statements go inside an event, as what it does. A whole function becomes events or a
## function of the sheet, and one for a trigger the sheet already has adds its events there (FUNCTIONS).
## dry_run answers what the call would do - the row kinds, and the reason when it would be refused - and
## writes nothing.
func _tool_apply_snippet(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var parent: String = str(arguments.get("parent", ""))
	var position: int = int(arguments.get("position", -1))
	var sent: Dictionary = _sent_text(str(arguments.get("text", "")))
	if (sent["rows"] as Array).is_empty() and not bool(sent["in_sheet"]):
		return {"error": "Nothing to apply: not a snippet and no convertible GDScript rows."}
	var change: Callable = func(sheet: EventSheetResource) -> Dictionary:
		var target: Dictionary = ROW_EDITS.resolve(sheet, parent)
		if target.has("error"):
			return {"error": str(target.get("error"))}
		var holder: EventRow = target.get("row") as EventRow
		var placed: Dictionary = _rows_for(sheet, sent, parent, holder)
		if placed.has("error"):
			return placed
		var rows: Array = placed["rows"]
		var kinds: Array = ROW_EDITS.kinds_of(rows)
		if bool(placed["in_function"]) and holder != null:
			STATEMENTS.pour_into(holder, rows, position)
			return {"applied": kinds.size(), "kinds": kinds, "wrote": sent["wrote"]}
		var refused: String = FUNCTIONS.add(sheet, parent, position, placed["whole"]) if placed.has("whole") \
			else ROW_EDITS.insert(sheet, parent, position, rows)
		if not refused.is_empty():
			return {"error": refused}
		return _with_functions({"applied": kinds.size(), "kinds": kinds}, sent, placed)
	if bool(arguments.get("dry_run", false)):
		return _preview(path, change, sent)
	var outcome: Dictionary = _mutate(path, "Add Rows", change)
	if not outcome.has("error") and not outcome.has("undo"):
		outcome["hint"] = "Run compile_sheet to regenerate the script."
	return outcome


## What an apply_snippet call would do, on a copy: the row kinds, with `refused` when it would not go in.
func _preview(path: String, change: Callable, sent: Dictionary) -> Dictionary:
	var sheet: EventSheetResource = _sheet_for_reading(path)
	if sheet == null:
		return {"error": "Not an event sheet: %s" % path}
	var refused: String = script_edit_refusal(path)
	if refused.is_empty():
		refused = round_trip_refusal(path)
	var tried: Dictionary = {}
	if refused.is_empty():
		tried = _try(path, sheet, change)
		refused = str(tried.get("error", ""))
	var kinds: Array = (tried.get("answer", {}) as Dictionary).get("kinds", ROW_EDITS.kinds_of(sent["rows"] as Array))
	var preview: Dictionary = {"dry_run": true, "rows": kinds.size(), "kinds": kinds}
	if not refused.is_empty():
		preview["refused"] = refused
	return preview


## Replaces the row at `row` with the rows `text` converts to (snippet text or GDScript), in place. For
## an event, statements - alone, or in the function the event belongs to - keep its trigger and its If /
## Else If / Else place.
func _tool_edit_row(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var address: String = str(arguments.get("row", ""))
	var sent: Dictionary = _sent_text(str(arguments.get("text", "")))
	if (sent["rows"] as Array).is_empty() and not bool(sent["in_sheet"]):
		return {"error": "Nothing to put in its place: not a snippet and no convertible GDScript rows."}
	return _mutate(path, "Edit Row", func(sheet: EventSheetResource) -> Dictionary:
		if address.strip_edges().is_empty():
			return {"error": ROW_EDITS.replace(sheet, address, [sheet])}
		var target: Dictionary = ROW_EDITS.resolve(sheet, address)
		if target.has("error"):
			return {"error": str(target.get("error"))}
		var placed: Dictionary = _rows_for(sheet, sent, address, target.get("parent") as EventRow, true)
		if placed.has("error"):
			return placed
		var rows: Array = placed["rows"]
		if bool(placed["in_function"]) and target.get("row") is EventRow:
			var edited: Dictionary = STATEMENTS.edit_event(sheet, address, rows)
			if edited.has("error"):
				return edited
			var answer: Dictionary = {"edited": address, "kinds": edited["kinds"], "wrote": sent["wrote"]}
			if bool(edited["kept_conditions"]):
				answer["kept"] = "The row keeps its conditions, and these lines are now what it does. To change the conditions too, send the whole if."
			return answer
		if bool(placed["in_function"]):
			for row: Variant in rows:
				STATEMENTS.place_under(row, null if target.get("parent") is EventRow else STATEMENTS.event_around(sheet, address))
		var refused: String = FUNCTIONS.put_in_place(sheet, address, placed["whole"]) if placed.has("whole") \
			else ROW_EDITS.replace(sheet, address, rows)
		if not refused.is_empty():
			return {"error": refused}
		return _with_functions({"edited": address, "kinds": ROW_EDITS.kinds_of(rows)}, sent, placed))


## `answer` with what an edit that holds whole functions adds to it: the ones that joined a function the
## sheet already had, where the new functions of the sheet are, and the lines left out because the sheet
## says them itself. `functions` and `wrote` are for _try, which takes them off again.
static func _with_functions(answer: Dictionary, sent: Dictionary, placed: Dictionary) -> Dictionary:
	answer["functions"] = sent["functions"]
	if not placed.has("whole"):
		return answer
	var whole: Dictionary = placed["whole"]
	answer["wrote"] = whole["wrote"]
	if not (whole["joined"] as Array).is_empty():
		answer["joined"] = (whole["joined"] as Array).map(func(one: Dictionary) -> String: return str(one["name"]))
	if not (whole["functions"] as Array).is_empty():
		answer["added_functions"] = (whole["functions"] as Array).map(
			func(function: EventFunction) -> String: return ROW_EDITS.FUNCTION_PREFIX + function.function_name)
	if not (whole["left_out"] as Array).is_empty():
		answer["left_out"] = whole["left_out"]
	return answer


## What a call's `text` holds: {"rows": what it converts to on its own, "statements": whether it is bare
## statements, which only mean something inside an event, "in_sheet": whether it is read in the sheet it is
## for (statements and whole functions), "text": it, tidied, "wrote" and "functions": the statements and the
## function names the edited sheet must end up writing, see _try}.
func _sent_text(text: String) -> Dictionary:
	if EventSheetSnippet.is_snippet_text(text):
		return {"rows": ROW_EDITS.rows_from_text(text), "statements": false, "in_sheet": false, "text": text, "wrote": "", "functions": []}
	var tidied: String = STATEMENTS.tidy(text)
	if STATEMENTS.are_statements(tidied):
		return {"rows": [], "statements": true, "in_sheet": true, "text": tidied, "wrote": tidied, "functions": []}
	if FUNCTIONS.holds_functions(tidied):
		return {"rows": [], "statements": false, "in_sheet": true, "text": tidied, "wrote": "", "functions": STATEMENTS.function_names(tidied)}
	return {"rows": ROW_EDITS.rows_from_text(tidied), "statements": false, "in_sheet": false, "text": tidied, "wrote": "", "functions": []}


## The rows a call puts at `address`: {"rows": fresh copies, "in_function": whether they are rows of the
## function that place is in}, or {"error"}. `inside` is the event they go into, or null. A whole
## function, a signal and the like cannot go inside an event; the event's own function is read as its body.
## Whole functions answer as "whole" too, what FUNCTIONS.read made of them. `replacing` = the row at
## `address` goes, so they are read in the sheet without it.
func _rows_for(sheet: EventSheetResource, sent: Dictionary, address: String, inside: EventRow, replacing: bool = false) -> Dictionary:
	var around: Resource = STATEMENTS.around(sheet, address)
	var snippet: bool = EventSheetSnippet.is_snippet_text(str(sent["text"]))
	var member: String = "" if snippet else STATEMENTS.member_line(str(sent["text"]))
	if not bool(sent["statements"]) and around != null and not snippet:
		var body: String = STATEMENTS.body_for(str(sent["text"]), around)
		# In a function's body a `var` line is a local, not a member of the script.
		if body.is_empty() and around is EventFunction and member.is_empty():
			body = str(sent["text"])
		if not body.is_empty():
			sent.merge({"statements": true, "text": body, "wrote": body}, true)
	if bool(sent["statements"]):
		if around == null:
			return {"error": STATEMENTS.no_place("the top level of the sheet" if address.strip_edges().is_empty() else "row %s" % address, str(sent["text"]))}
		if not sent.has("read"):
			sent["read"] = STATEMENTS.rows_in(sheet, around, str(sent["text"]))
		var read: Dictionary = sent["read"]
		return read if read.has("error") else {"rows": _copies(read["rows"] as Array), "in_function": true}
	if not member.is_empty() and (inside != null or around is EventFunction):
		return {"error": "`%s` belongs to the whole script, so it cannot go inside an event or a function. Send it for the top level, or send only the lines to run here. Nothing was changed." % member}
	if around is EventFunction and (sent["rows"] as Array).any(func(row: Variant) -> bool: return row is EventRow and not (row as EventRow).trigger_id.is_empty()):
		return {"error": "An event with a trigger cannot go inside a function: the function would never say it. Send it for the top level. Nothing was changed."}
	if bool(sent["in_sheet"]):
		if not sent.has("read"):
			var around_it: EventSheetResource = sheet
			if replacing:
				around_it = sheet.duplicate(true)
				ROW_EDITS.delete(around_it, address)
			sent["read"] = FUNCTIONS.read(around_it, str(sent["text"]))
		if (sent["read"] as Dictionary).has("error"):
			return sent["read"]
		var whole: Dictionary = FUNCTIONS.copy_of(sent["read"])
		return {"rows": FUNCTIONS.everything(whole), "in_function": false, "whole": whole}
	return {"rows": _copies(sent["rows"] as Array), "in_function": false}


## `rows` as objects of their own, so an edit tried on a copy of the sheet and then made shares nothing.
static func _copies(rows: Array) -> Array:
	return rows.map(func(row: Variant) -> Variant: return (row as Resource).duplicate(true))


## Deletes the row at `row`, with every row under it.
func _tool_delete_row(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var address: String = str(arguments.get("row", ""))
	return _mutate(path, "Delete Row", func(sheet: EventSheetResource) -> Dictionary:
		var target: Dictionary = ROW_EDITS.resolve(sheet, address)
		var kind: String = "" if target.has("error") else str(ROW_EDITS.kinds_of([target.get("row")])[0])
		var refused: String = ROW_EDITS.delete(sheet, address)
		if not refused.is_empty():
			return {"error": refused}
		return {"deleted": address, "kind": kind})


## A comment row. With `row`, that comment's text is rewritten; without it, a new comment goes in at
## `parent` / `position`, read as apply_snippet reads them.
func _tool_comment(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var text: String = str(arguments.get("text", ""))
	if text.strip_edges().is_empty():
		return {"error": "A comment needs text."}
	if arguments.has("row"):
		var address: String = str(arguments.get("row", ""))
		return _mutate(path, "Edit Comment", func(sheet: EventSheetResource) -> Dictionary:
			var target: Dictionary = ROW_EDITS.resolve(sheet, address)
			if target.has("error"):
				return {"error": str(target.get("error"))}
			if not (target.get("row") is CommentRow):
				return {"error": "Row %s is not a comment." % address}
			(target.get("row") as CommentRow).text = text
			return {"edited": address})
	var parent: String = str(arguments.get("parent", ""))
	var position: int = int(arguments.get("position", -1))
	return _mutate(path, "Add Comment", func(sheet: EventSheetResource) -> Dictionary:
		var comment_row: CommentRow = CommentRow.new()
		comment_row.text = text
		var refused: String = ROW_EDITS.insert(sheet, parent, position, [comment_row])
		if not refused.is_empty():
			return {"error": refused}
		return {"added": ROW_EDITS.address_of(sheet, comment_row)})


## A variable's export options, read - and with `set`, written. A `.gd` sheet's variables are rows;
## a stored sheet keeps most of its own in the sheet's variable table, and both are answered here.
func _tool_variable_properties(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var variable_name: String = str(arguments.get("name", ""))
	var changes: Dictionary = arguments.get("set", {}) if arguments.get("set") is Dictionary else {}
	if changes.is_empty():
		var sheet: EventSheetResource = _sheet_for_reading(path)
		if sheet == null:
			return {"error": "Not an event sheet: %s" % path}
		return _variable_properties_of(sheet, variable_name)
	return _mutate(path, "Variable Properties", func(sheet: EventSheetResource) -> Dictionary:
		var variable: LocalVariable = _variable_row(sheet, variable_name)
		var allowed: PackedStringArray = VARIABLE_ROW_FIELDS if variable != null else VARIABLE_ENTRY_FIELDS
		for key: Variant in changes:
			if not allowed.has(str(key)):
				return {"error": "%s is not an export option here (%s can be set)." % [str(key), ", ".join(allowed)]}
		if variable != null:
			for key: Variant in changes:
				match str(key):
					"options":
						variable.options = PackedStringArray(changes[key] as Array) if changes[key] is Array else PackedStringArray()
					"attributes":
						if not (changes[key] is Dictionary):
							return {"error": "attributes takes an object."}
						variable.attributes = (changes[key] as Dictionary).duplicate(true)
					"exported":
						variable.exported = bool(changes[key])
					_:
						variable.set(str(key), str(changes[key]))
			return _variable_properties_of(sheet, variable_name)
		if not sheet.variables.has(variable_name):
			return {"error": "No variable named %s on this sheet." % variable_name}
		var descriptor: Dictionary = (sheet.variables[variable_name] as Dictionary).duplicate(true) if sheet.variables[variable_name] is Dictionary else {}
		for key: Variant in changes:
			descriptor[str(key)] = changes[key]
		sheet.variables[variable_name] = descriptor
		return _variable_properties_of(sheet, variable_name))


func _variable_row(sheet: EventSheetResource, variable_name: String) -> LocalVariable:
	for variable: LocalVariable in ROW_EDITS.variable_rows(sheet):
		if variable.name == variable_name:
			return variable
	return null


func _variable_properties_of(sheet: EventSheetResource, variable_name: String) -> Dictionary:
	var variable: LocalVariable = _variable_row(sheet, variable_name)
	if variable != null:
		return {
			"name": variable.name,
			"row": ROW_EDITS.address_of(sheet, variable),
			"type": variable.type_name,
			"default": variable.default_value,
			"exported": variable.exported,
			"export_hint": variable.export_hint,
			"options": Array(variable.options),
			"attributes": variable.attributes,
			"description": variable.description,
			"onready": variable.onready,
			"constant": variable.is_constant,
			"static": variable.is_static
		}
	if sheet.variables.has(variable_name) and sheet.variables[variable_name] is Dictionary:
		var descriptor: Dictionary = sheet.variables[variable_name] as Dictionary
		return {
			"name": variable_name,
			"row": null,
			"type": str(descriptor.get("type", "")),
			"default": descriptor.get("default"),
			"exported": bool(descriptor.get("exported", false)),
			"options": Array(descriptor.get("options", [])) if descriptor.get("options") is Array or descriptor.get("options") is PackedStringArray else [],
			"attributes": descriptor.get("attributes", {}),
			"description": str(descriptor.get("description", ""))
		}
	return {"error": "No variable named %s on this sheet." % variable_name}


## Renames a variable or a function across the sheet - its declaration and every place the sheet
## names it, the way the editor's Rename Everywhere does within one sheet.
func _tool_rename(arguments: Dictionary) -> Dictionary:
	var path: String = str(arguments.get("path", ""))
	var old_name: String = str(arguments.get("from", ""))
	var new_name: String = str(arguments.get("to", ""))
	return _mutate(path, "Rename %s" % old_name, func(sheet: EventSheetResource) -> Dictionary:
		var ahead: Dictionary = RENAMES.look_ahead(sheet, old_name, new_name)
		var refused: String = ahead["refused"]
		if refused.is_empty() and _variable_row(sheet, new_name) != null:
			refused = "A variable named \"%s\" already exists." % new_name
		if not refused.is_empty():
			return {"error": refused}
		var renamed: Dictionary = EventSheetRefactor.rename_member(sheet, old_name, new_name)
		if int(renamed["count"]) == 0:
			return {"error": ahead["none"]}
		var answer: Dictionary = {"renamed": old_name, "to": new_name, "places": int(renamed["count"]), "left": int(renamed["left"])}
		if int(renamed["left"]) > 0:
			answer["left_note"] = ahead["left_note"]
		return answer)


## The Project Doctor through the public API, so extension-registered checks
## (EventSheets.register_doctor_check) report over MCP exactly like built-ins.
func _tool_run_doctor() -> Dictionary:
	return load(API_PATH).doctor()

# ── Where sheets come from, and where edits go ────────────────────────────────


## The sheet a tab of the running editor holds for `path`, or null (no editor, or not open there).
func _live_sheet(path: String) -> EventSheetResource:
	if live_host == null or path.is_empty():
		return null
	return live_host.call("sheet_open_at", path) as EventSheetResource


## The sheet to READ for `path`: the editor's tab when one holds it, the file otherwise.
func _sheet_for_reading(path: String) -> EventSheetResource:
	var live: EventSheetResource = _live_sheet(path)
	return live if live != null else _load_sheet(path)


## Runs `change` (sheet -> {"error"} or the answer) on the sheet at `path` and keeps what it did.
##
## Whatever the sheet, the edit is tried first and kept only when Godot loads the script it leads to and
## no Else loses its If (see _try). Any gate failing refuses the edit and leaves everything as it was.
##
## In the editor: through the dock's undo funnel, as one step named `label` - the open tab redraws,
## Ctrl+Z takes it back, and the file is written when the person saves it.
##
## Headless: on the file. A `.tres` is saved through ResourceSaver. A `.gd` is written only when it also
## opens as a sheet and saves back byte for byte before the edit, or rows the edit never touched could
## come out different.
func _mutate(path: String, label: String, change: Callable) -> Dictionary:
	if live_host == null and path.get_extension() not in ["gd", "tres"]:
		return {"error": "Not an event sheet: %s (a .tres sheet or a .gd script)." % path}
	if live_host == null and not FileAccess.file_exists(path):
		return {"error": "Not an event sheet: %s" % path}
	var refused: String = script_edit_refusal(path)
	if refused.is_empty():
		refused = round_trip_refusal(path)
	if not refused.is_empty():
		return {"error": refused}
	var sheet: EventSheetResource = _live_sheet(path) if live_host != null else _load_sheet(path)
	if sheet == null:
		return {"error": "%s is not open in the editor." % path if live_host != null else "Not an event sheet: %s" % path}
	var tried: Dictionary = _try(path, sheet, change)
	if tried.has("error"):
		return {"error": tried["error"]}
	var outcome: Dictionary = tried["answer"]
	if live_host != null:
		var done: Dictionary = live_host.call("edit_sheet", path, label, func(open_sheet: EventSheetResource) -> bool:
			return not change.call(open_sheet).has("error"))
		if done.has("error"):
			return done
		outcome.merge({"where": "editor", "undo": label, "saved": false}, true)
		return outcome
	EventSheetBackups.backup_sheet(path)
	if path.ends_with(".gd"):
		var files: GDScript = load(SAFE_FILE_PATH)
		var bytes: PackedByteArray = files.text_bytes(str(tried["text"]), bool(sheet.file_layout.get("bom", false)))
		var written: int = files.write(path, bytes)
		if written != files.WRITTEN:
			return {"error": load(FAILURE_WORDS_PATH).write_failed(path, written == files.DAMAGED)}
	else:
		# The sheet that was loaded, not the copy: its rows keep the ids the file knows them by.
		change.call(sheet)
		var save_error: Error = ResourceSaver.save(sheet, path)
		if save_error != OK:
			return {"error": load(FAILURE_WORDS_PATH).save_failed(path, save_error)}
	outcome["saved"] = true
	return outcome


## Makes `change` on a copy of `sheet` and asks every gate about the result, writing nothing:
## {"answer", "text": the script it writes} or {"error"}.
##
## A sheet whose script Godot already refused before the edit is held to the other gates only, and the
## answer says so in `loads` and `note`: it may be the very thing being repaired.
func _try(path: String, sheet: EventSheetResource, change: Callable) -> Dictionary:
	var is_script: bool = not sheet.external_source_path.is_empty()
	var before: Dictionary = EventSheetCompiler.echo(sheet)
	var trial: EventSheetResource = sheet.duplicate(true)
	if live_host != null and is_script:
		# The dock writes a sheet in the newer spelling from its first edit on, so that is what is asked about.
		trial.typed_node_variables = true
	var owners: Dictionary = ROW_EDITS.else_owners(trial)
	var places: Dictionary = ROW_EDITS.places(trial)
	var answer: Dictionary = change.call(trial)
	if answer.is_empty():
		return {"error": "The edit stopped before it was done, so nothing was changed."}
	if answer.has("error"):
		return answer
	var lines_sent: String = str(answer.get("wrote", ""))
	var functions_sent: Array = answer.get("functions", [])
	answer.erase("wrote")
	answer.erase("functions")
	var lost_else: String = ROW_EDITS.else_refusal(owners, places, trial)
	if not lost_else.is_empty():
		return {"error": lost_else}
	var emitted: Dictionary = EventSheetCompiler.echo(trial)
	if not bool(emitted.get("success", false)) and (is_script or bool(before.get("success", false))):
		return {"error": "The edited sheet does not compile, so nothing was written: %s" % "; ".join(PackedStringArray(emitted.get("errors", [])))}
	var text: String = str(emitted.get("output", ""))
	if is_script:
		var reopened: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text, true, path)
		if reopened == null:
			return {"error": "The edited file would not open as a sheet again, so nothing was written."}
		reopened.external_source_path = path
		if str(EventSheetCompiler.echo(reopened).get("output", "")) != text:
			return {"error": "The edited file would not save back byte for byte, so nothing was written."}
		if live_host == null and answer.has("added_functions"):
			# The file is read again for the next call, and may open a function as a code row instead.
			answer["added_functions"] = (answer["added_functions"] as Array).filter(
				func(address: String) -> bool: return ROW_EDITS.function_of(reopened, address) != null)
	var lost: String = STATEMENTS.lost_line(lines_sent, text)
	if not lost.is_empty():
		return {"error": "No row here would write the line `%s`, so nothing was changed.%s" % [lost, "" if not functions_sent.is_empty() else " Send the whole function instead."]}
	for function_name: String in functions_sent:
		if not text.contains("func %s(" % function_name):
			return {"error": "The function %s would not be written: it is not one this edit can add. Nothing was changed." % function_name}
	var script_path: String = path if is_script else EventSheetCompiler._resolve_output_path(sheet, "")
	var before_text: String = str(before.get("output", ""))
	var problems: Array = LOAD_CHECK.ask(script_path, [text, before_text])
	if problems.is_empty():
		return {"error": "Godot could not be asked whether the edited script loads, so nothing was changed. Try again."}
	var now: String = LOAD_CHECK.words(problems[0] as Array, script_path, text)
	var then: String = LOAD_CHECK.words(problems[1] as Array, script_path, before_text)
	if not now.is_empty() and then.is_empty():
		return {"error": "%s would not load in Godot with this edit, so nothing was changed. In the script it would write, %s" % [path, now]}
	answer["loads"] = now.is_empty()
	if not then.is_empty():
		answer["note"] = "Godot did not load this script before the edit either (%s), so the edit was not refused for that. %s" \
			% [then, "It loads now." if now.is_empty() else ("It still does not load." if now == then else "It still does not load: %s." % now)]
	return {"answer": answer, "text": text}


## Why a `.gd` is never edited as a sheet, or "": a file a merge has not finished with is not
## GDScript yet, and a file its owner marked to stay code is shown and left alone. The live link asks
## this too, before it opens a tab for an edit.
static func script_edit_refusal(path: String) -> String:
	if path.get_extension() != "gd":
		return ""
	if EventSheetConflictGuard.blocks_file(path):
		return "%s still holds merge conflict markers - finish the merge before editing it." % path
	if EventSheetInteropDoctor.stays_code(path):
		return "%s is marked to stay code, so it is not edited as a sheet." % path
	if load(SAFE_FILE_PATH).is_foreign_text(path):
		return load(FAILURE_WORDS_PATH).not_utf8(path)
	return ""


## Why the `.gd` at `path` on disk may not be edited as a sheet because it does not open as one, or
## does not save back byte for byte; "" when it does (and for anything not a `.gd`).
static func round_trip_refusal(path: String) -> String:
	if path.get_extension() != "gd" or not FileAccess.file_exists(path):
		return ""
	var source: String = FileAccess.get_file_as_string(path)
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true, path)
	if sheet == null:
		return "%s does not open as a sheet." % path
	sheet.external_source_path = path
	if str(EventSheetCompiler.echo(sheet).get("output", "")) != source:
		return "%s does not save back byte for byte as a sheet, so editing it here could change lines the edit never touched. Nothing was written." % path
	return ""


## Loads a sheet from a .tres resource or any .gd file, off disk.
func _load_sheet(path: String) -> EventSheetResource:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	if path.ends_with(".gd"):
		return EventSheetGDScriptImporter.new().import_external(path)
	# CACHE_MODE_IGNORE: the server is long-lived - a cached resource would silently
	# serve stale sheets after the user edits them in the editor.
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource


## The ACE registry, bootstrapped exactly like the editor (builtins + zero-config addons).
func _ensure_registry() -> void:
	if _registry != null:
		return
	_registry_editor = load(EVENT_SHEET_EDITOR_PATH).new()
	_registry_editor.call("setup", EventSheetResource.new())
	_registry = _registry_editor.get("_ace_registry") as EventSheetACERegistry


func _result(message: Dictionary, result: Variant) -> Dictionary:
	return {"jsonrpc": "2.0", "id": request_id(message), "result": result}


## The request's id as the client wrote it (a whole number goes back whole).
static func request_id(message: Dictionary) -> Variant:
	return PROTOCOL.request_id(message)
