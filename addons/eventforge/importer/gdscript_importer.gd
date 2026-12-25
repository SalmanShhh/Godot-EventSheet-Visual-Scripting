# EventForge - GDScript importer
# Parses generated/handwritten GDScript back into an EventSheetResource: the `extends`
# host class, top-level exported variables (with their Inspector @export_group/@export_subgroup
# grouping absorbed onto the variable), enums, signals, and functions.
#
# ACE-level lifting IS shipped: EventSheetACELifter.attempt_lift() reverse-matches generated `if`
# chains and action templates back into real events/conditions/actions, gated by a byte-identical
# verify-lift (anything that doesn't reproduce exactly stays a verbatim RawCodeRow - the lossless rule
# always wins).
@tool
class_name EventSheetGDScriptImporter
extends RefCounted

## Typed variables for called nodes: taken out of a file before it is read, put back by the compiler. Loaded by
## path, and only for a file that declares an `@onready` variable, so the first open of every other file never
## compiles it.
const NODE_VARIABLES_PATH := "res://addons/eventforge/compiler/node_variables.gd"

## The lift that takes a generated `_validate_property` back onto its variables. Loaded by path, and
## only for a file that carries the generated function's doc line, so the first open of every other
## file never compiles it.
const INSPECTOR_CONDITION_LIFT_PATH := "res://addons/eventforge/importer/inspector_condition_lift.gd"
## The lift that reads the block a variable's Save choice writes back into the choices. Loaded by path
## for the same reason, and only for a file carrying that block's doc line.
const SAVE_CHOICE_LIFT_PATH := "res://addons/eventforge/importer/save_choice_lift.gd"
## The looks that keep Godot's own export line (look_lines.gd, loaded by path), and the head of the comment
## line that names one.
const LOOK_LINES_PATH := "res://addons/eventforge/look_lines.gd"
const LOOK_COMMENT_HEAD := "# @inspector_look "
## How a file's lines are written where a sheet writes them otherwise (file_layout.gd, loaded by path).
const FILE_LAYOUT_PATH := "res://addons/eventforge/file_layout.gd"
## The marker words the compiler writes from structured attributes of their own (`drawer` and the keys
## beside it). Any other `eventsheet:` word is a look that is a file, kept as `look` and `look_args`.
const LEGACY_MARKER_WORDS: PackedStringArray = ["progress_bar", "min_max", "vector_dial", "toggle_row", "unit", "corners",
	"swatch_row", "texture_preview", "curve_editor", "table", "table_row", "cards"]

## Whether the file being read writes its own `_validate_property`. A group show-if comment is read as
## the variable's option only then: with no function behind it the compile would write one the file
## does not have, so the comment stays the plain line it is.
var _source_writes_validate_property: bool = false
## Off only while a file is read again whole, after its Save choice block failed to read back.
var _cut_save_block: bool = true
## Compiled once: the declaration head `_without_spaced_colon` looks for.
static var _spaced_colon_matcher: RegEx = null


## ── GDScript-backed sheets (open ANY .gd as a sheet, losslessly) ─────────────
## Unlike import_source (structural import into a normal sheet), external import keeps the
## .gd file as the single source of truth. THE LOSSLESS RULE: every line lands in exactly
## one ordered row - declarations are lifted to first-class rows ONLY when re-emitting them
## reproduces the original line byte-for-byte (verify-lift); everything else is preserved
## verbatim as GDScript block rows. Saving an untouched file therefore reproduces it
## exactly (guarded by golden round-trip tests).


## How many times a file has been put through the external importer this process, counted for one
## reason: opening a script as a sheet is the most expensive thing the Project Doctor does, and the
## audit's whole performance story is that it does it ONCE PER FILE. A wall-clock budget cannot tell
## a lost share from a slow machine, so the audit reports this count beside the number of distinct
## files it opened and the suite pins the two as equal. DIAGNOSTIC ONLY - nothing reads it to decide
## anything, and no emitted byte depends on it.
static var external_imports: int = 0


## lift=false stops after the raw line pass: rows and verbatim code blocks, no ACE-level lifting.
## That pass is effectively instant on any real file, so the editor can paint a readable sheet the
## moment a .gd is opened and run the (much slower) lift behind it - see EventSheetOpenJob.
func import_external(script_path: String, lift: bool = true) -> EventSheetResource:
	# Counted before the guard, so the number is CALLS rather than successes - a caller that asks
	# twice for a file that is not there has still asked twice, which is the thing being measured.
	external_imports += 1
	if not FileAccess.file_exists(script_path):
		return null
	# The path is handed DOWN rather than stamped on the way out: the lifter needs it while it runs, to
	# find the scene(s) whose root uses this script and read the signal connections the Godot editor
	# wrote there. A path stamped afterwards arrives one pass too late.
	var sheet: EventSheetResource = import_external_source(FileAccess.get_file_as_string(script_path), lift, script_path)
	sheet.external_source_path = script_path
	_recover_autoload_identity(sheet, script_path)
	return sheet


## A .gd registered in the project's [autoload] section IS an autoload sheet - recover that identity
## from ProjectSettings (the single source of truth) so opening the .gd round-trips autoload_mode +
## autoload_name without needing a marker comment in the file. Unregistered .gd files open as plain
## sheets (and Project Doctor already flags an autoload sheet that isn't registered).
static func _recover_autoload_identity(sheet: EventSheetResource, script_path: String) -> void:
	if sheet == null or script_path.is_empty():
		return
	for property: Dictionary in ProjectSettings.get_property_list():
		var setting_name: String = str(property.get("name", ""))
		if not setting_name.begins_with("autoload/"):
			continue
		# Autoload values are the script path, optionally prefixed with "*" (enabled singleton).
		if _autoload_target_matches(str(ProjectSettings.get_setting(setting_name, "")).trim_prefix("*"), script_path):
			sheet.autoload_mode = true
			sheet.autoload_name = setting_name.trim_prefix("autoload/")
			return


## Whether an [autoload] target points at script_path. Handles both res:// values and uid:// values
## (Godot 4.4+ frequently stores autoloads by UID once a .uid sidecar exists) by resolving the uid.
static func _autoload_target_matches(target: String, script_path: String) -> bool:
	if target == script_path:
		return true
	if target.begins_with("uid://"):
		var uid: int = ResourceUID.text_to_id(target)
		if uid != ResourceUID.INVALID_ID and ResourceUID.has_id(uid):
			return ResourceUID.get_id_path(uid) == script_path
	return false


## Reads a script into a sheet. A file whose annotation comments are written with one hash (or that has none)
## is read as if they had two - every reader below was written for that spelling - and the sheet remembers
## the spelling, so saving it writes the one hash back. A file that mixes the two spellings is read as it
## stands: its two-hash lines are annotations and its one-hash lines stay comments, which cannot move a byte.
func import_external_source(source: String, lift: bool = true, script_path: String = "") -> EventSheetResource:
	# Windows endings, spaces, a missing last newline: read past them when the sheet can write them back,
	# else keep only the last-newline part and read the text as it stands.
	var layouts: GDScript = load(FILE_LAYOUT_PATH)
	var read: Dictionary = layouts.read(source)
	var sheet: EventSheetResource = null
	if not (read["layout"] as Dictionary).is_empty():
		sheet = _import_typed(read["text"], lift, script_path)
		sheet.file_layout = read["layout"]
		if not _writes_back(sheet, source):
			var unread: bool = (read["layout"] as Dictionary).has("crlf") or (read["layout"] as Dictionary).has("indent")
			read = layouts.read_frame(source)
			if unread:
				read["layout"]["unread"] = true
			sheet = null
	if sheet == null:
		sheet = _import_typed(read["text"], lift, script_path)
		sheet.file_layout = read["layout"]
	if not script_path.is_empty() and layouts.starts_with_bom(script_path):
		sheet.file_layout["bom"] = true
	return sheet


func _import_typed(source: String, lift: bool, script_path: String) -> EventSheetResource:
	var typed: Dictionary = {}
	if source.contains("
@onready var "):
		var node_variables: GDScript = load(NODE_VARIABLES_PATH)
		typed = node_variables.expand(source)
	if not typed.is_empty():
		# A file that declares typed variables for its nodes (compiler/node_variables.gd) is read as if it
		# wrote the paths, so its rows are the rows the same file would have with `$Path`. The sheet then
		# has to write the file back exactly; one that does not is read as it stands, as before.
		var read: EventSheetResource = _import_spelled(str(typed["text"]), lift, script_path)
		read.typed_node_variables = true
		read.node_variable_types = typed["types"]
		if typed["below_exports"]:
			read.set_meta(&"__node_block_below_exports", true)
		if _writes_back(read, source):
			return read
	return _import_spelled(source, lift, script_path)


func _import_spelled(source: String, lift: bool, script_path: String) -> EventSheetResource:
	var spelling: String = EventSheetAnnotationLine.spelling_of(source)
	if spelling != EventSheetAnnotationLine.ONE and spelling != "none":
		return _import_canonical(source, lift, script_path)
	var canonical: String = EventSheetAnnotationLine.canonical_text(source)
	var one_hash: EventSheetResource = _import_canonical(canonical, lift, script_path, true)
	one_hash.annotation_gate_canonical = false
	if spelling == "none" or _writes_back(one_hash, source):
		return one_hash
	return _import_canonical(source, lift, script_path)


## Whether a sheet read from `source` writes it back exactly. Asked only of a file with one-hash annotations,
## and only to be safe: a reading that cannot is thrown away and the file is read as it stands.
static func _writes_back(sheet: EventSheetResource, source: String) -> bool:
	var held_path: String = sheet.external_source_path
	sheet.external_source_path = "user://__annotation_spelling_check.gd"
	var written: String = str(EventSheetCompiler.echo(sheet, true).get("output", ""))
	sheet.external_source_path = held_path
	return written == source


func _import_canonical(source: String, lift: bool = true, script_path: String = "", one_hash: bool = false) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	# A file read from disk always knows its spelling before the first byte gate runs, so a sheet that has no
	# file path yet is never taken for one built from rows.
	sheet.annotation_spelling = EventSheetAnnotationLine.ONE if one_hash else EventSheetAnnotationLine.TWO
	sheet.annotation_gate_canonical = one_hash
	sheet.host_class = _parse_host_class(source)
	_source_writes_validate_property = source.contains("func _validate_property(")
	# The Save choice block is cut off the tail first and read back onto the variables below.
	var save_cut: Dictionary = {}
	if _cut_save_block and source.contains(EventSheetCompiler.SaveChoices.DOC):
		save_cut = load(SAVE_CHOICE_LIFT_PATH).cut(source)
	var lines: PackedStringArray = str(save_cut.get("prefix", source)).split("\n")
	# A trailing "\n" yields one empty trailing element; the compiler re-appends the final
	# newline, so drop exactly that element to keep round-trips byte-identical.
	if lines.size() > 0 and lines[lines.size() - 1].is_empty():
		lines.remove_at(lines.size() - 1)
	# Lines (blanks/comments/annotations/unliftable code) accumulate here and flush as one
	# verbatim block row whenever a liftable construct or a function boundary is reached.
	var pending: PackedStringArray = PackedStringArray()
	var index: int = 0
	while index < lines.size():
		var line: String = lines[index]
		# A MOMENT BLOCK is a function of one exact shape, so it is probed BEFORE the function
		# branch below - which would otherwise claim the whole `func` as a verbatim block and the
		# moment would never be seen. Byte-gated inside the kind: a coroutine that is not that
		# exact shape stays the plain function it always was.
		var lifted_moment: Dictionary = _try_lift_moment_block(lines, index)
		if not lifted_moment.is_empty():
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_moment["row"])
			index += int(lifted_moment["consumed"])
			continue
		# Top-level function: emitted as its OWN block row (one row per function gives the
		# sheet useful granularity and per-function provenance without lossy lifting).
		if line.begins_with("func ") or line.begins_with("static func "):
			# Only the CONTIGUOUS block of `##` doc / `## @ace_*` / `@rpc` lines directly above a
			# function is that function's header. Anything above the last blank line (a class-level
			# doc paragraph, a note about the section) belongs to the file, so it flushes as its own
			# row - otherwise the lifter absorbed a class doc as the first verb's doc and dropped the
			# blank between them, which failed the byte-verify and reverted every verb in the file.
			var last_blank: int = -1
			var head_has_text: bool = false
			for scan_index: int in range(pending.size()):
				if pending[scan_index].strip_edges().is_empty():
					last_blank = scan_index
			for scan_index: int in range(maxi(last_blank, 0)):
				if not pending[scan_index].strip_edges().is_empty():
					head_has_text = true
			# A head of nothing but blank lines is the function's own separator and stays with the
			# header row (the lifter reads the gap from the row's leading blanks).
			if last_blank >= 0 and last_blank < pending.size() - 1 and head_has_text:
				var head: PackedStringArray = pending.slice(0, last_blank + 1)
				var tail: PackedStringArray = pending.slice(last_blank + 1)
				var tail_is_header: bool = true
				for tail_line: String in tail:
					if not (tail_line.begins_with("## ") or tail_line == "##" or (tail_line.begins_with("@") and not tail_line.begins_with("@export") and not tail_line.begins_with("@onready"))):
						tail_is_header = false
						break
				if tail_is_header:
					_flush_pending(head, sheet)
					pending = tail
			_flush_pending(pending, sheet)
			var function_lines: PackedStringArray = PackedStringArray([line])
			index += 1
			# A text written over several lines (a plain one, or a triple-quoted one) holds the lines it runs
			# over whatever their indent, so a line of it at column 0 does not end the function.
			var open_text: String = EventForgeValueLines.open_quote_after(line, "")
			var open_triple: bool = line.count("\"\"\"") % 2 == 1
			# A head whose parameters run over several lines goes on until its brackets close, and the line
			# that closes them (`) -> void:`) is written at column 0 as often as not.
			var head_open: int = EventSheetACELifter._bracket_delta(line)
			while index < lines.size():
				var body_line: String = lines[index]
				var is_body: bool = body_line.strip_edges().is_empty() or body_line.begins_with("\t") or body_line.begins_with(" ") \
					or not open_text.is_empty() or open_triple or head_open > 0
				if not is_body:
					break
				function_lines.append(body_line)
				index += 1
				if head_open > 0:
					head_open += EventSheetACELifter._bracket_delta(body_line)
				if body_line.count("\"\"\"") % 2 == 1:
					open_triple = not open_triple
				elif not open_triple and not body_line.contains("\"\"\""):
					open_text = EventForgeValueLines.open_quote_after(body_line, open_text)
			# Trailing blank lines belong to whatever follows, not to the function block. Moved as a
			# slice IN SOURCE ORDER: popping them off the end one at a time reversed the run, which
			# swapped a whitespace-only separator line (a stray lone tab) with the empty line beside
			# it and silently broke the byte round-trip of an otherwise untouched file.
			var first_trailing_blank: int = function_lines.size()
			while first_trailing_blank > 1 and function_lines[first_trailing_blank - 1].strip_edges().is_empty():
				first_trailing_blank -= 1
			for trailing_index: int in range(first_trailing_blank, function_lines.size()):
				pending.append(function_lines[trailing_index])
			function_lines.resize(first_trailing_blank)
			var function_block: RawCodeRow = RawCodeRow.new()
			function_block.code = "\n".join(function_lines)
			sheet.events.append(function_block)
			continue
		# A PROPERTY (a `var …:` declaration followed by indented `set(...)` / `get:` accessor blocks)
		# lifts as a first-class variable with its accessor bodies, so a hand-written property reads and
		# edits as a row instead of a code wall. Byte-gated inside; a non-canonical shape stays verbatim.
		var lifted_property: Dictionary = _try_lift_property(lines, index)
		if not lifted_property.is_empty():
			_absorb_tree_variable_group(lifted_property["var"], pending, line, str(lifted_property["written"]))
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_property["var"])
			index += int(lifted_property["consumed"])
			continue
		# A line that opens a triple-quoted text and leaves it open is the first line of a declaration written
		# over several lines, not a declaration of its own: the written-over lift below reads it whole.
		var opens_long_text: bool = line.count("\"\"\"") % 2 == 1 or EventSheetACELifter.ends_in_continuation(line)
		var lifted: LocalVariable = null if opens_long_text else _try_lift_decorated_variable(line)
		if lifted == null and not opens_long_text:
			lifted = _try_lift_variable(line)
		if lifted != null:
			# A `@warning_ignore(...)` line right above the declaration belongs to it and travels with it.
			var attached: PackedStringArray = _take_attached_annotations(pending)
			var written_declaration: String = line
			if not attached.is_empty():
				lifted.leading_lines = attached
				written_declaration = "\n".join(attached) + "\n" + line
				if EventSheetCompiler._emit_tree_variable_line(lifted) != written_declaration:
					lifted.leading_lines = PackedStringArray()
					pending.append_array(attached)
					written_declaration = line
			_absorb_tree_variable_group(lifted, pending, written_declaration)
			_flush_pending(pending, sheet)
			sheet.events.append(lifted)
			index += 1
			continue
		# A declaration whose value runs over several lines is still ONE variable row, its value read
		# on one line; the lines it was written over are kept and written back. Byte-gated inside.
		var lifted_written: Dictionary = _try_lift_written_variable(lines, index)
		if not lifted_written.is_empty():
			_absorb_tree_variable_group(lifted_written["var"], pending, str(lifted_written["written"]))
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_written["var"])
			index += int(lifted_written["consumed"])
			continue
		var lifted_enum: EnumRow = _try_lift_enum(line)
		if lifted_enum != null:
			_absorb_enum_description(lifted_enum, pending)
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_enum)
			index += 1
			continue
		var lifted_signal: SignalRow = _try_lift_signal(line)
		if lifted_signal != null:
			_absorb_signal_trigger_annotations(lifted_signal, pending, line, EventSheetAnnotationLine.intends_hash(sheet))
			if not lifted_signal.trigger:
				var attached_signal: PackedStringArray = _take_attached_annotations(pending)
				if not attached_signal.is_empty():
					lifted_signal.leading_lines = attached_signal
					if "\n".join(EventSheetCompiler._emit_signal_annotations(lifted_signal, EventSheetAnnotationLine.intends_hash(sheet))) != "\n".join(attached_signal):
						lifted_signal.leading_lines = PackedStringArray()
						pending.append_array(attached_signal)
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_signal)
			index += 1
			continue
		# An Inspector heading with notes between it and the variable under it is that variable's group when the
		# variable takes it; the heading is a row of its own only when it does not.
		if (line.begins_with("@export_group(") or line.begins_with("@export_subgroup(") or line.begins_with("@export_category(")) \
				and _heading_joins_variable(lines, index, pending):
			pending.append(line)
			index += 1
			continue
		var lifted_block: Dictionary = _try_lift_custom_block(lines, index)
		if not lifted_block.is_empty():
			if lifted_block["row"] is EnumRow:
				_absorb_enum_description(lifted_block["row"] as EnumRow, pending)
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_block["row"])
			index += int(lifted_block["consumed"])
			continue
		var lifted_as_written: Dictionary = {}
		if not _line_opens_collection_value(line):
			lifted_as_written = _try_lift_declaration_as_written(lines, index)
		elif line.begins_with("const ") or line.begins_with("var ") or line.begins_with("static var ") or line.begins_with("@export"):
			# A literal over several lines goes the structured way when it can; one it cannot hold (notes between
			# its entries, a text over lines) is one declaration whose value stays as written.
			var literal_end: int = EventSheetACELifter._statement_end_through_texts(lines, index, 400)
			if literal_end > index and CollectionDeclRow.parse(lines.slice(index, literal_end + 1), false, true) == null:
				lifted_as_written = _try_lift_declaration_as_written(lines, index)
		if not lifted_as_written.is_empty():
			_absorb_tree_variable_group(lifted_as_written["var"], pending, str(lifted_as_written["written"]))
			_flush_pending(pending, sheet)
			sheet.events.append(lifted_as_written["var"])
			index += int(lifted_as_written["consumed"])
			continue
		pending.append(line)
		index += 1
	_flush_pending(pending, sheet)
	# Recover identity fields from the source text: emission keeps the prelude verbatim
	# (so these never affect bytes), but lint, the identity banner, and the lifter's
	# annotation regeneration ($Class.fn templates for behaviors) all need them.
	if source.begins_with("@tool\n") or source.contains("\n@tool\n"):
		sheet.tool_mode = true
	var class_name_regex: RegEx = RegEx.new()
	if class_name_regex.compile("(?m)^class_name ([A-Za-z_][A-Za-z0-9_]*)") == OK:
		var class_match: RegExMatch = class_name_regex.search(source)
		if class_match != null:
			sheet.custom_class_name = class_match.get_string(1)
	# Recover the custom node icon (`@icon("res://…")`) so the sheet banner shows it and a re-save
	# regenerates it. The annotation line itself stays in the verbatim prelude block, so this is
	# metadata only - no double-emit.
	var icon_regex: RegEx = RegEx.new()
	if icon_regex.compile("(?m)^@icon\\(\"([^\"]+)\"\\)") == OK:
		var icon_match: RegExMatch = icon_regex.search(source)
		if icon_match != null:
			sheet.custom_class_icon = icon_match.get_string(1)
	# Recover addon tags (`## @ace_tags(a, b)`) so picker categorization / search round-trips. The
	# annotation line stays in the verbatim prelude block, so this is metadata only - no double-emit.
	var tags_regex: RegEx = RegEx.new()
	if tags_regex.compile("(?m)^## @ace_tags\\(([^)]*)\\)") == OK:
		var tags_match: RegExMatch = tags_regex.search(source)
		if tags_match != null:
			var recovered_tags: PackedStringArray = PackedStringArray()
			for tag: String in tags_match.get_string(1).split(","):
				var trimmed_tag: String = tag.strip_edges()
				if not trimmed_tag.is_empty():
					recovered_tags.append(trimmed_tag)
			sheet.addon_tags = recovered_tags
	# Recover the class-level category default and the expose-all opt-in. Metadata only
	# (the lines stay in the verbatim prelude) - exactly like @ace_tags, so no double-emit.
	# Search the HEADER only (above class_name/extends): @ace_category also appears
	# per-member in class bodies, and a member's category must never become the default.
	var header_end: int = source.find("\nclass_name ")
	if header_end < 0:
		header_end = source.find("\nextends ")
	var header: String = source.substr(0, header_end) if header_end >= 0 else ""
	var class_category_regex: RegEx = RegEx.new()
	if class_category_regex.compile("(?m)^## @ace_category\\(\"([^\"]*)\"\\)") == OK:
		var class_category_match: RegExMatch = class_category_regex.search(header)
		if class_category_match != null:
			sheet.addon_category = class_category_match.get_string(1)
	var expose_all_regex: RegEx = RegEx.new()
	if expose_all_regex.compile("(?m)^## @ace_expose_all(\\(node\\))?$") == OK:
		var expose_all_match: RegExMatch = expose_all_regex.search(header)
		if expose_all_match != null:
			sheet.ace_expose_all_mode = "node" if not expose_all_match.get_string(1).is_empty() else "all"
	# Recover the Family marker (`## @ace_family(Name)`) so a family-typed sheet re-opens as a family.
	# Metadata only (the line stays in the verbatim prelude) - exactly like @ace_tags above, so it can't
	# double-emit. The group/vars/ACEs are all derived from the class, so the bare name is enough.
	var family_regex: RegEx = RegEx.new()
	if family_regex.compile("(?m)^## @ace_family\\(") == OK:
		sheet.is_family = family_regex.search(source) != null
	# Recover the Test marker (`## @ace_test_sheet`) so a test .gd re-opens as a Test sheet and the
	# runner and the sheet agree on what this file is. Metadata only (the line stays in the verbatim
	# prelude), exactly like @ace_family above, so it can never double-emit.
	sheet.test_mode = source.contains("\n## @ace_test_sheet\n") or source.begins_with("## @ace_test_sheet\n")
	# Recover the dependency declaration (`## @ace_requires(a, b)`). Metadata only, HEADER
	# scoped (a member-level occurrence must never become the class declaration), and the
	# split+strip is the exact inverse of the emitter's ", ".join - or bytes drift.
	var requires_regex: RegEx = RegEx.new()
	if requires_regex.compile("(?m)^## @ace_requires\\(([^)]*)\\)") == OK:
		var requires_match: RegExMatch = requires_regex.search(header)
		if requires_match != null:
			var recovered_requires: PackedStringArray = PackedStringArray()
			for requires_token: String in requires_match.get_string(1).split(","):
				var trimmed_requirement: String = requires_token.strip_edges()
				if not trimmed_requirement.is_empty():
					recovered_requires.append(trimmed_requirement)
			sheet.addon_requires = recovered_requires
	# Recover the pack identity metadata (version/author/help) - header-scoped and
	# metadata-only like everything above, exact inverses of the emitter's forms.
	var version_regex: RegEx = RegEx.new()
	if version_regex.compile("(?m)^## @ace_version\\(([^)]*)\\)") == OK:
		var version_match: RegExMatch = version_regex.search(header)
		if version_match != null:
			sheet.addon_version = version_match.get_string(1).strip_edges()
	var provider_regex: RegEx = RegEx.new()
	if provider_regex.compile("(?m)^## @ace_provider_id\\(([^)]*)\\)") == OK:
		var provider_match: RegExMatch = provider_regex.search(header)
		if provider_match != null:
			sheet.addon_provider_id = provider_match.get_string(1).strip_edges()
	var author_regex: RegEx = RegEx.new()
	if author_regex.compile("(?m)^## @ace_author\\(\"([^\"]*)\"\\)") == OK:
		var author_match: RegExMatch = author_regex.search(header)
		if author_match != null:
			sheet.addon_author = author_match.get_string(1)
	var help_regex: RegEx = RegEx.new()
	if help_regex.compile("(?m)^## @ace_help\\(\"([^\"]*)\"\\)") == OK:
		var help_match: RegExMatch = help_regex.search(header)
		if help_match != null:
			sheet.addon_help_url = help_match.get_string(1)
	# Recover the class description: the `##` doc block immediately after `extends` (no blank
	# between). The host-member doc and signal annotations are separated from `extends` by a blank
	# line, so they never match. A block that runs straight into a member is that member's doc
	# comment, the way Godot reads it, so the block must end at a blank line, a comment or the end.
	# A `## @ace_...` line is the sheet's own annotation (a group header written under `extends`), so
	# the block stops there rather than reading the annotation as the class's prose.
	# Only the FIRST `extends` line is the class's own: a later one at column 0 sits inside a string
	# (inner classes are indented), so a `##` line under it is the string's text, not the class's doc,
	# and the save, which reads the block under that same first line, would otherwise write it there.
	# Metadata only in external mode (the lines stay verbatim).
	var description_regex: RegEx = RegEx.new()
	var first_extends_regex: RegEx = RegEx.new()
	var first_extends: RegExMatch = null
	if first_extends_regex.compile("(?m)^extends .+\\n") == OK:
		first_extends = first_extends_regex.search(source)
	if first_extends != null and description_regex.compile("(?m)^extends .+\\n((?:##(?! @ace_).*\\n)++)(?=\\n|#|\\z)") == OK:
		var description_match: RegExMatch = description_regex.search(source, first_extends.get_start())
		if description_match != null and description_match.get_start() == first_extends.get_start():
			var doc_lines: PackedStringArray = PackedStringArray()
			for doc_line: String in description_match.get_string(1).split("\n"):
				if doc_line == "##":
					doc_lines.append("")
				elif doc_line.begins_with("## "):
					doc_lines.append(doc_line.substr(3))
				elif doc_line.begins_with("##"):
					doc_lines.append(doc_line.substr(2))
			while not doc_lines.is_empty() and doc_lines[doc_lines.size() - 1].is_empty():
				doc_lines.remove_at(doc_lines.size() - 1)
			sheet.class_description = "\n".join(doc_lines)
	var host_regex: RegEx = RegEx.new()
	if source.contains("\nextends Node\n") and host_regex.compile("(?m)^var host: ([A-Za-z_][A-Za-z0-9_]*) = null$") == OK:
		var host_match: RegExMatch = host_regex.search(source)
		if host_match != null:
			sheet.behavior_mode = true
			sheet.host_class = host_match.get_string(1)
	if not save_cut.is_empty() and not load(SAVE_CHOICE_LIFT_PATH).apply(sheet, save_cut, source):
		_cut_save_block = false
		var whole: EventSheetResource = import_external_source(source, lift, script_path)
		_cut_save_block = true
		return whole
	# A generated _validate_property goes back onto the variables it came from (byte-gated inside), before
	# the statement lift below would read it as an ordinary function.
	if source.contains("\n" + EventSheetCompiler.INSPECTOR_CONDITIONS_DOC + "\n"):
		load(INSPECTOR_CONDITION_LIFT_PATH).lift(sheet, source)
	# Tier 2: reverse template matching lifts trailing trigger functions, sheet functions
	# (with their @ace annotation blocks), and trailing comments into real rows - verified
	# by a byte-identical recompile and reverted otherwise (the lossless rule always wins).
	if lift:
		# Which file this source came from, for the one question the lifter cannot answer from the
		# text: which scene(s) wire signals to it. Handed over as a hint rather than by stamping
		# `external_source_path` early, because that field also switches the compiler onto its external
		# emission path - and the lift runs several before/after compiles of its own that must keep
		# comparing like with like. Cleared after, so an in-memory import never inherits a stale path.
		EventSheetACELifter.set_scene_source_path(script_path)
		EventSheetACELifter.attempt_lift(sheet, source)
		EventSheetACELifter.set_scene_source_path("")
	return sheet


## Lifts a PROPERTY (a `var …:`-suffixed declaration plus its indented `set(param):` / `get:` accessor
## blocks) to a variable row carrying setter_body / getter_body. Returns {var, consumed} or {} when this
## is not a property or the byte-gate fails. The declaration itself (minus the trailing `:`) reuses
## _try_lift_variable so all the existing typing/@export/default handling applies; the accessor bodies are
## stored verbatim + dedented, and the whole block is re-emitted and compared against the source lines -
## a non-canonical shape (unusual spacing, extra members, a getter-before-setter order) degrades to raw.
func _try_lift_property(lines: PackedStringArray, index: int) -> Dictionary:
	var header: String = lines[index]
	# A declaration whose value runs over several lines and closes on a line ending in `:` is read on one
	# line; the lines are kept on the variable's own written value and the byte gate below compares them.
	var header_extra: int = 0
	var header_written: String = ""
	var header_joined: Dictionary = {}
	# A note at the end of the head (`var x = null:  # why`) is read apart from the code before it.
	var head_note: Dictionary = {}
	if header.contains("#") and not header.strip_edges().ends_with(":"):
		head_note = EventSheetACELifter.trailing_note_of(header)
		if not head_note.is_empty() and str(head_note["code"]).ends_with(":"):
			header = str(head_note["code"])
		else:
			head_note = {}
	if not header.strip_edges().ends_with(":"):
		var open: int = EventSheetACELifter._bracket_delta(header)
		if open <= 0:
			return {}
		var closing: int = index
		while open > 0 and closing + 1 < lines.size() and closing - index < 40:
			closing += 1
			open += EventSheetACELifter._bracket_delta(lines[closing])
		if open != 0 or not lines[closing].strip_edges().ends_with(":"):
			return {}
		header_joined = EventForgeValueLines.join(lines.slice(index, closing + 1))
		if header_joined.is_empty():
			return {}
		header = str(header_joined["text"])
		header_written = str(header_joined["written"])
		header_extra = closing - index
	if not header.strip_edges().ends_with(":"):
		return {}
	# Only a plain/exported/onready var opens a property here (const/static properties are out of scope).
	var declaration: String = header.substr(0, header.length() - 1)  # drop the trailing ':'
	if not (declaration.begins_with("var ") or declaration.begins_with("static var ") or declaration.begins_with("@onready var ") or declaration.begins_with("@export")):
		return {}
	var lifted: LocalVariable = _try_lift_variable(declaration)
	if lifted == null:
		return {}
	# Collect the indented accessor block: consecutive lines that begin with a tab (or a blank line
	# INSIDE the block). Stops at the first column-0 line.
	var block: PackedStringArray = PackedStringArray([lines[index] if not head_note.is_empty() else (header if header_extra == 0 else header_written)])
	var scan: int = index + 1 + header_extra
	while scan < lines.size():
		var body_line: String = lines[scan]
		if body_line.strip_edges().is_empty() or body_line.begins_with("\t"):
			block.append(body_line)
			scan += 1
		else:
			break
	# Trailing blank lines belong to whatever follows, not to this property.
	while block.size() > 1 and block[block.size() - 1].strip_edges().is_empty():
		block.remove_at(block.size() - 1)
		scan -= 1
	var accessor_block: PackedStringArray = block
	if header_extra > 0 or not head_note.is_empty():
		accessor_block = PackedStringArray([header])
		accessor_block.append_array(block.slice(1))
	var accessors: Dictionary = _parse_property_accessors(accessor_block)
	if accessors.is_empty():
		return {}
	lifted.setter_body = str(accessors.get("setter_body", ""))
	lifted.getter_body = str(accessors.get("getter_body", ""))
	lifted.setter_param = str(accessors.get("setter_param", "value"))
	lifted.setter_name = str(accessors.get("setter_name", ""))
	lifted.getter_name = str(accessors.get("getter_name", ""))
	if accessors.has("layout"):
		lifted.set_meta(EventSheetCompiler.ACCESSOR_LAYOUT_META, accessors["layout"])
	if not head_note.is_empty():
		lifted.trailing_comment = str(head_note["note"])
		lifted.trailing_marker = "" if str(head_note["marker"]) == EventSheetCompiler.ACTION_NOTE_MARKER else str(head_note["marker"])
	if header_extra > 0:
		lifted.written_value = EventForgeValueLines.layout_of(header_joined, str(lifted.default_value))
		if lifted.written_value.is_empty():
			return {}
	# Byte-gate: the re-emitted property (declaration + accessors) must reproduce the collected block exactly.
	if EventSheetCompiler._emit_tree_variable_line(lifted) != "\n".join(block):
		return {}
	return {"var": lifted, "consumed": scan - index, "written": "\n".join(block)}


## Parses a property's accessor block (header line + indented body) into {setter_body, getter_body,
## setter_param} - or, for the other spelling, {setter_name, getter_name}. Recognizes the canonical
## `\tset(<param>):` and `\tget:` headers with `\t\t`-indented bodies, and the named form
## `\tset = <function>,` / `\tget = <function>` that points at functions written elsewhere in the file.
## Returns {} for any shape the emitter would not reproduce (so the byte-gate stays authoritative).
func _parse_property_accessors(block: PackedStringArray) -> Dictionary:
	var named: Dictionary = _parse_named_accessors(block)
	if not named.is_empty():
		return named
	var setter_lines: PackedStringArray = PackedStringArray()
	var getter_lines: PackedStringArray = PackedStringArray()
	var setter_param: String = "value"
	var mode: String = ""  # "set" / "get"
	var saw_setter: bool = false
	var saw_getter: bool = false
	# The accessors in the order written, and which were written on their header's own line
	# (`get: return _panel().tree`). Handed to emission only when it is not the canonical shape.
	var layout: PackedStringArray = PackedStringArray()
	for i: int in range(1, block.size()):
		var line: String = block[i]
		var inline_setter: int = line.find("): ") if line.begins_with("\tset(") else -1
		if line.begins_with("\tset(") and line.ends_with("):") and not saw_setter:
			mode = "set"
			saw_setter = true
			setter_param = line.substr(5, line.length() - 7)  # between "\tset(" and "):"
			layout.append("set")
		elif line == "\tget:" and not saw_getter:
			mode = "get"
			saw_getter = true
			layout.append("get")
		elif inline_setter > 5 and not saw_setter and not line.substr(inline_setter + 3).strip_edges().is_empty():
			mode = ""
			saw_setter = true
			setter_param = line.substr(5, inline_setter - 5)
			setter_lines.append(line.substr(inline_setter + 3))
			layout.append("set" + EventSheetCompiler.INLINE_ACCESSOR)
		elif line.begins_with("\tget: ") and not saw_getter and not line.substr(6).strip_edges().is_empty():
			mode = ""
			saw_getter = true
			getter_lines.append(line.substr(6))
			layout.append("get" + EventSheetCompiler.INLINE_ACCESSOR)
		elif (line.begins_with("\t\t") or line.strip_edges().is_empty()) and not mode.is_empty():
			var body: String = line.substr(2) if line.begins_with("\t\t") else line  # dedent two tabs
			if mode == "set":
				setter_lines.append(body)
			else:
				getter_lines.append(body)
		else:
			# An unexpected one-tab line (a second property member, etc.), or a two-tab line before any
			# accessor header or under a one-line one - not our shape, so it stays verbatim.
			return {}
	if not saw_setter and not saw_getter:
		return {}
	var accessors: Dictionary = {
		"setter_body": "\n".join(setter_lines),
		"getter_body": "\n".join(getter_lines),
		"setter_param": setter_param,
	}
	if layout != PackedStringArray(["set", "get"]) and layout != PackedStringArray(["set"]) \
			and layout != PackedStringArray(["get"]):
		accessors["layout"] = layout
	return accessors


## The NAMED spelling of a property, or {} when the block is not written that way:
##
##     var health: int = 100:
##         set = _set_health,
##         get = _get_health
##
## It is asked FIRST because the two forms cannot be mixed and this one is decided by its very first
## line - `\tset = ` can be nothing else. The functions themselves are ordinary functions further down
## the file and are lifted as such; all this reads is which two the declaration points at.
##
## Strict about the comma, because Godot's grammar is: it separates the two and only appears when
## both are there. Any other punctuation, any order but setter-then-getter, or anything past the two
## lines, is a shape the emitter would not write back, so the block stays verbatim and nothing is lost.
func _parse_named_accessors(block: PackedStringArray) -> Dictionary:
	# One accessor line, or two with a comma between them, and nothing else.
	if block.size() < 2 or block.size() > 3:
		return {}
	if not (block[1].begins_with("\tset = ") or block[1].begins_with("\tget = ")):
		return {}
	var name_regex: RegEx = RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*$")
	var names: Dictionary = {"setter_name": "", "getter_name": ""}
	for index: int in range(1, block.size()):
		var line: String = block[index]
		# The comma separates the two lines, so every line but the last has one and the last has none.
		var last: bool = index == block.size() - 1
		if line.ends_with(",") != (not last):
			return {}
		if not last:
			line = line.substr(0, line.length() - 1)
		var key: String = "setter_name" if line.begins_with("\tset = ") else "getter_name"
		if not (line.begins_with("\tset = ") or line.begins_with("\tget = ")):
			return {}
		# Setter then getter, once each - the order the emitter writes and the only one it can put back.
		if not str(names[key]).is_empty() or (key == "setter_name" and not str(names["getter_name"]).is_empty()):
			return {}
		var named: String = line.substr(7)
		if name_regex.search(named) == null:
			return {}
		names[key] = named
	return names


## Lifts a top-level variable declaration to an ordered tree-variable row, but ONLY when the
## compiler's canonical emission reproduces the source line exactly (the verify-lift rule);
## otherwise the line stays verbatim in a block row and nothing is lost.
func _try_lift_variable(line: String, collection_as_text: bool = false) -> LocalVariable:
	# An `@onready var <name>: <Type> = <expr>` restores a first-class onready row (an editable variable,
	# not a stranded verbatim block): strip the annotation, parse the declaration, and flag onready. The
	# compiler re-emits the default VERBATIM for onready, and the byte-verify below still gates it - if the
	# re-emission doesn't reproduce the ORIGINAL line exactly, it reverts to a verbatim block, lossless.
	var onready_prefixed: bool = line.begins_with("@onready var ")
	# A `static var` is a class-level shared member; strip the `static ` prefix (7 chars) so the same
	# declaration parser handles it, then flag is_static below (mirrors the @onready handling).
	var static_prefixed: bool = line.begins_with("static var ")
	var declaration: String = line
	if onready_prefixed:
		declaration = line.substr(9)  # drop the "@onready " prefix (9 chars)
	elif static_prefixed:
		declaration = line.substr(7)  # drop the "static " prefix (7 chars)
	if not (declaration.begins_with("var ") or declaration.begins_with("@export") or declaration.begins_with("const ")):
		return null
	# A STATIC declaration ending in `:` opens an inline getter/setter property (`static var x: int = 0:`
	# then `set(v):`). Lifting only the declaration line orphans the accessor body and captures a nonsense
	# `0:` default, and editing that default re-emits non-parsing GDScript - so leave the whole property a
	# verbatim block. Scoped to the static path: the drawer/clamp machinery deliberately lifts a hinted
	# setter-suffixed var (`@export_custom(...) var hp: int = 120:`) and re-emits it byte-exactly.
	if static_prefixed and declaration.strip_edges().ends_with(":"):
		return null
	# A value that leaves a bracket open goes on over the next lines (`var waves = [` then `\t1,` then
	# `]`). This line alone would read as a variable whose value is `[`, with the rest of it stranded
	# in code blocks after it, so moving or editing that row writes a file that no longer parses. The
	# whole declaration stays one block of code; the multi-line collection lift may still claim it.
	if EventSheetACELifter._bracket_delta(declaration) > 0:
		return null
	# A string literal left open at the end of the line runs on over the next lines. This line alone
	# would read as a variable whose value is the opening quote and a word, with the rest stranded in
	# code blocks after it; the multi-line lift takes the whole literal instead.
	if not _open_string_quote(declaration, "").is_empty():
		return null
	# The inferred-type walrus (`var hp := 100`, `const SPEED := 2.5`, `@export var x := ...`):
	# beginner-style files declare everything this way, and the typed parser cannot represent it.
	# Keep the default as verbatim source text and flag the spelling so emission reproduces it;
	# the byte-verify at the end gates the round-trip exactly like the typed path.
	var walrus_at: int = declaration.find(" := ")
	if walrus_at > 0 and not declaration.strip_edges().ends_with(":"):
		var walrus_keyword: String = ""
		var walrus_exported: bool = false
		var walrus_hint: String = ""
		if declaration.begins_with("var "):
			walrus_keyword = "var "
		elif declaration.begins_with("const "):
			walrus_keyword = "const "
		elif declaration.begins_with("@export var "):
			walrus_keyword = "@export var "
			walrus_exported = true
		elif declaration.begins_with("@export_") and declaration.find(" var ") > 0 and declaration.find(" var ") < walrus_at:
			# A hinted export (`@export_range(1, 1000) var row_size := 100`): the annotation is kept as written.
			walrus_hint = declaration.substr(0, declaration.find(" var "))
			walrus_keyword = walrus_hint + " var "
			walrus_exported = true
		if not walrus_keyword.is_empty():
			var walrus_name: String = declaration.substr(walrus_keyword.length(), walrus_at - walrus_keyword.length()).strip_edges()
			var walrus_default: String = declaration.substr(walrus_at + 4)
			# Shapes other lifts own stay theirs: a default ending in an OPEN bracket is the head
			# of a multi-line collection literal (the Declare row's lift), and a `const` preload or a `var`
			# load is the preload row's. Claiming either here would strand their structured editors.
			var walrus_trimmed: String = walrus_default.strip_edges()
			if walrus_trimmed.ends_with("{") or walrus_trimmed.ends_with("[") \
					or (walrus_keyword == "const " and walrus_trimmed.begins_with("preload(")) \
					or (walrus_keyword == "var " and walrus_trimmed.begins_with("load(")):
				return null
			if walrus_name.is_valid_identifier() and not walrus_trimmed.is_empty():
				var inferred: LocalVariable = LocalVariable.new()
				inferred.name = walrus_name
				inferred.type_name = "Variant"
				inferred.default_value = walrus_default
				inferred.expression_default = true
				inferred.inferred_type = true
				inferred.is_constant = walrus_keyword == "const "
				inferred.exported = walrus_exported
				inferred.export_hint = walrus_hint
				inferred.onready = onready_prefixed
				inferred.is_static = static_prefixed
				if EventSheetCompiler._emit_tree_variable_line(inferred) == line:
					return inferred
				return null
	var parsed: Dictionary = EventSheetVariableParser.new().parse(declaration)
	if parsed.size() != 1:
		return null
	var variable_name: String = str(parsed.keys()[0])
	var descriptor: Dictionary = parsed[variable_name]
	var lifted: LocalVariable = LocalVariable.new()
	lifted.name = variable_name
	lifted.type_name = str(descriptor.get("type", "Variant"))
	lifted.default_value = descriptor.get("default", null)
	lifted.exported = bool(descriptor.get("exported", false))
	lifted.options = PackedStringArray(descriptor.get("options", []))
	lifted.export_hint = str(descriptor.get("hint", ""))
	# A `const` declaration restores a first-class constant variable (green "const" pill, editable in the
	# dialog) instead of degrading to a verbatim block. Byte-gated below like every other lift.
	lifted.is_constant = bool(descriptor.get("constant", false))
	lifted.onready = onready_prefixed
	lifted.is_static = static_prefixed
	# A typed declaration with NO initial value (`@export var spark: PackedScene`, `var target: Node2D`)
	# is how a slot for the Inspector or `_ready` is usually written. The parser reads it as an empty
	# default; the flag keeps the spelling, so the gate below compares like with like instead of
	# against a `= null` the file never had. Read off the declaration rather than the parsed default,
	# because `= null` written out is a different line. Any `=` at all (inside a hint's quotes, say)
	# leaves the flag off and the line to whichever reading it had before.
	lifted.no_default = lifted.default_value == null and not declaration.contains("=") \
		and not lifted.is_constant
	# An exported packed list written with a bare list (`= []`) keeps that spelling until its owner changes it
	# (the editor opens such a list empty, which the row says); a new variable is never written that way.
	lifted.kept_list_spelling = lifted.exported and lifted.default_value is Array \
		and not lifted.is_constant and not lifted.onready \
		and load(EventSheetCompiler.PACKED_LISTS).is_packed(lifted.type_name)
	# A declaration with no type at all (`@export var damage = 3`, `var _cooldown = 0.0`): the row
	# still needs a type to read and edit by, so it takes the one the value implies, and the flag
	# keeps the `: int` out of the file. An @onready's value is a node lookup that implies nothing, so
	# `@onready var label = $Label` reads as Variant. Not for a line ending in `:` (a property header
	# whose accessors this line cannot hold). With no value at all (`var score`) there is nothing to imply
	# a type, so the row reads as Variant and the file keeps writing no type - except for an export, which
	# Godot cannot place in the Inspector without a type or a value, so `@export var spark` stays code.
	lifted.untyped = bool(descriptor.get("untyped", false)) \
		and not declaration.strip_edges().ends_with(":") \
		and not (lifted.no_default and lifted.exported)
	# With no `=` to stop at, the parser reads a trailing comment as part of the TYPE
	# (`PackedScene # set in the Inspector`). The line would still round-trip, but the row would
	# carry a type no picker or value check knows, so that spelling keeps its code block.
	if lifted.no_default and declaration.contains("#"):
		return null
	# A String default that appeared UNQUOTED in the source is a bare code expression (Vector2.ZERO,
	# Color.RED, Type.CONST), not a literal - mark it so it re-emits verbatim rather than quoted. The
	# byte-verify below still gates it: if the flagged re-emission doesn't reproduce the line, revert.
	# (Skipped for onready - its branch already emits the default verbatim, no flag needed.)
	if lifted.default_value is String and not lifted.is_constant and not lifted.onready \
			and line.contains("= %s" % str(lifted.default_value)) and not line.contains("\"%s\"" % str(lifted.default_value)):
		lifted.expression_default = true
	if lifted.untyped:
		lifted.type_name = "Variant" if lifted.expression_default or lifted.onready \
			else _implied_type_name(lifted.default_value)
	# An Inspector button is a Callable knob, and Godot's own spelling for it carries no type
	# annotation - the annotation names the button, the value names the function it calls. It is
	# pulled into structured attributes BEFORE the gate below rather than after it, the way every
	# other hint family is, because the generic hinted emission (`var bake: Variant = _bake`) could
	# never pass that gate and the whole declaration used to stay a verbatim block.
	_extract_tool_button(lifted)
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		# A typed default the parser turned into a real VALUE (`Vector2(24, 16)` becomes a Vector2)
		# re-emits in canonical form (`Vector2(24.0, 16.0)`) - the same value, different bytes, so the
		# whole declaration used to stay a code block. Fall back to keeping the SOURCE text as a bare
		# expression, the treatment `Vector2.ZERO` already gets: the line then round-trips exactly and
		# the row still edits as a variable. Strictly safe - it only ever rescues a line that was
		# going to stay raw, and only when the re-emission matches byte-for-byte.
		# NOT for a collection: an Array or Dictionary kept as text would lose the structured
		# collection editor the variable dialog gives it, which is a worse row than a code block.
		# Those keep the documented behaviour of staying verbatim until they are written canonically -
		# except a list written over several lines (`collection_as_text`), which as code would be a
		# block of its own, and as text is one row whose value folds to its count.
		if not collection_as_text and (typeof(lifted.default_value) == TYPE_ARRAY or typeof(lifted.default_value) == TYPE_DICTIONARY):
			return null
		var equals: int = line.find(" = ")
		if equals < 0:
			return null
		lifted.default_value = line.substr(equals + 3)
		lifted.expression_default = true
		lifted.kept_list_spelling = lifted.exported and not lifted.is_constant and not lifted.onready \
			and load(EventSheetCompiler.PACKED_LISTS).expression_for(lifted.type_name, str(lifted.default_value)) != str(lifted.default_value)
		# A constant that wrote no type reads as the type Godot infers for its value (`float`, `PackedScene`);
		# the file keeps writing none.
		if lifted.is_constant and lifted.untyped:
			lifted.type_name = inferred_expression_type(str(lifted.default_value))
		if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
			return null
	_extract_drawer_from_hint(lifted, line)
	_extract_color_no_alpha(lifted, line)
	_extract_exp_easing(lifted, line)
	_extract_placeholder(lifted, line)
	_extract_structured_hint(lifted, line)
	_extract_custom_hint(lifted, line)
	return lifted


## The type Godot infers for the value of a constant that wrote none: the resource class a `preload` /
## `load` of a file reads as, or the type a constant expression of built-in functions and constructors
## evaluates to (`tan(deg_to_rad(30))` is a float, `Vector2i(1, 0)` a Vector2i). "Variant" when it settles
## nothing - a name from elsewhere in the file, say, which only the running script can resolve.
static func inferred_expression_type(expression: String) -> String:
	var text: String = expression.strip_edges()
	if text.begins_with("preload(") or text.begins_with("load("):
		var path: String = text.get_slice("\"", 1)
		match path.get_extension().to_lower():
			"tscn", "scn":
				return "PackedScene"
			"gd":
				return "GDScript"
			"png", "jpg", "jpeg", "webp", "svg", "bmp", "tga", "exr", "hdr":
				return "Texture2D"
			"ogg", "wav", "mp3":
				return "AudioStream"
			"gdshader":
				return "Shader"
			"ttf", "otf", "woff", "woff2":
				return "FontFile"
		return "Resource"
	var parsed: Expression = Expression.new()
	if parsed.parse(text) != OK:
		return "Variant"
	var result: Variant = parsed.execute([], null, false, true)
	if parsed.has_execute_failed() or typeof(result) == TYPE_NIL:
		return "Variant"
	return type_string(typeof(result))


## The `@warning_ignore(...)` lines at the tail of `pending`, taken off it: the annotations a declaration
## right below them carries with it, so the row stays one row instead of leaving a code block above it.
static func _take_attached_annotations(pending: PackedStringArray) -> PackedStringArray:
	var taken: PackedStringArray = PackedStringArray()
	while not pending.is_empty() and pending[pending.size() - 1].begins_with("@warning_ignore("):
		taken.insert(0, pending[pending.size() - 1])
		pending.remove_at(pending.size() - 1)
	return taken


## Lifts a declaration dressed in a spelling the plain lift does not know: a note at the end of its line
## (`const SPEED = 160 # Pixels/second.`, whose words and spacing ride on the row) and a type written with a
## space before its colon (`var tween : Tween`, remembered as spaced_colon). The declaration is read without
## the dressing and the row writes it back. Byte-gated like every lift - the row must write the whole line
## back - and null when the line has neither or the row cannot.
func _try_lift_decorated_variable(line: String) -> LocalVariable:
	var code: String = line
	var noted: Dictionary = {}
	if line.contains("#"):
		noted = EventSheetACELifter.trailing_note_of(line)
		if not noted.is_empty():
			code = str(noted["code"])
	var unspaced: String = _without_spaced_colon(code)
	var spaced: bool = unspaced != code
	if noted.is_empty() and not spaced:
		return null
	var lifted: LocalVariable = _try_lift_variable(unspaced)
	if lifted == null:
		return null
	lifted.spaced_colon = spaced
	if not noted.is_empty():
		lifted.trailing_comment = str(noted["note"])
		lifted.trailing_marker = "" if str(noted["marker"]) == EventSheetCompiler.ACTION_NOTE_MARKER else str(noted["marker"])
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		return null
	return lifted


## `declaration` with the space before its type's colon taken out (`var tween : Tween` becomes
## `var tween: Tween`), or the declaration unchanged when it has none.
static func _without_spaced_colon(declaration: String) -> String:
	if _spaced_colon_matcher == null:
		_spaced_colon_matcher = RegEx.create_from_string("^((?:@\\w+(?:\\([^)]*\\))? )*(?:static )?(?:var|const) \\w+) : ")
	var found: RegExMatch = _spaced_colon_matcher.search(declaration)
	if found == null:
		return declaration
	return found.get_string(1) + ": " + declaration.substr(found.get_end())


## Lifts a declaration whose value runs over several lines - inside open brackets, or after a `\` -
## to one variable row: {var, consumed, written}, or {} when it is not one. The lines are joined onto
## one (EventForgeValueLines), the joined declaration is lifted like any other, and the variable keeps
## the lines its value was written over. Byte-gated: the declaration must come back exactly as written.
## A value that opens a collection on its first line is the Declare row's, so it is left to that lift.
func _try_lift_written_variable(lines: PackedStringArray, index: int) -> Dictionary:
	var head: String = lines[index]
	if not (head.begins_with("var ") or head.begins_with("const ") or head.begins_with("static var ") \
			or head.begins_with("@export var ") or head.begins_with("@onready var ")):
		return {}
	var stripped: String = head.strip_edges()
	# A table or list with a text written over several lines inside it is one declaration whose value is kept
	# as written; the canonical collections without such a text go the structured way below.
	var text_end: int = _text_declaration_end(lines, index)
	if text_end > index:
		var whole: PackedStringArray = lines.slice(index, text_end + 1)
		return _lift_text_declaration("\n".join(whole), whole.size())
	if stripped.ends_with("{") or stripped.ends_with("["):
		# A table or list literal goes the structured way; a value that only ends on a bracket (`... % [`, a
		# call's open arguments) is an ordinary written-over value.
		var value_at: int = head.find(" = ")
		var value_width: int = 3
		var walrus_at: int = head.find(" := ")
		if walrus_at >= 0 and (value_at < 0 or walrus_at < value_at):
			value_at = walrus_at
			value_width = 4
		var value_head: String = head.substr(value_at + value_width).strip_edges() if value_at >= 0 else ""
		if value_head.begins_with("[") or value_head.begins_with("{") or stripped.ends_with("([") or stripped.ends_with("({"):
			return {}
	if head.count("\"\"\"") % 2 == 1:
		return _lift_triple_quoted_variable(lines, index)
	var open_quote: String = _open_string_quote(head, "")
	if not open_quote.is_empty():
		return _lift_multiline_string_variable(lines, index, open_quote)
	var last: int = index
	var open: int = EventSheetACELifter._bracket_delta(head)
	if open > 0:
		while open > 0 and last + 1 < lines.size() and not lines[last + 1].strip_edges().is_empty():
			last += 1
			open += EventSheetACELifter._bracket_delta(lines[last])
		if open > 0:
			return {}
	else:
		while EventSheetACELifter.ends_in_continuation(lines[last]) and last + 1 < lines.size() \
				and lines[last + 1].begins_with("\t"):
			last += 1
	if last == index:
		return {}
	var run: PackedStringArray = lines.slice(index, last + 1)
	var joined: Dictionary = EventForgeValueLines.join(run)
	if joined.is_empty():
		return {}
	var text: String = str(joined["text"])
	var lifted: LocalVariable = _try_lift_variable(text, true)
	if lifted == null:
		lifted = _typed_expression_variable(text)
	if lifted == null:
		return {}
	# The value is kept as the text it was written as: that text is what the lines are kept for.
	if not (lifted.default_value is String):
		var equals: int = text.find(" = ")
		if equals < 0:
			return {}
		lifted.default_value = text.substr(equals + 3)
		lifted.expression_default = true
	lifted.written_value = EventForgeValueLines.layout_of(joined, str(lifted.default_value))
	if lifted.written_value.is_empty() or EventSheetCompiler._emit_tree_variable_line(lifted) != str(joined["written"]):
		return {}
	return {"var": lifted, "consumed": run.size(), "written": str(joined["written"])}


## The quote still open at the end of `line` when it starts inside a string opened with `quote_in`
## ("" for none): `"` or `'` when the line leaves a string literal unfinished, "" when every string it
## opens is closed. Escapes are skipped and a `#` outside a string ends the line. A triple-quoted
## string is not this lift's, so a line that holds one reads as closed.
static func _open_string_quote(line: String, quote_in: String) -> String:
	if line.contains("\"\"\"") or line.contains("'''"):
		return ""
	var quote: String = quote_in
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			break
		index += 1
	return quote


## A declaration whose string literal runs over several lines - `var note := "one` then `two"` - lifted
## whole: {var, consumed, written}, or {} when it cannot be. The line breaks are part of the value, so the
## lines are kept exactly as written (nothing is joined) and the value stays the verbatim text. Byte-gated
## like every lift: the row must write back the very lines it was read from.
func _lift_multiline_string_variable(lines: PackedStringArray, index: int, open_quote: String) -> Dictionary:
	var last: int = index
	var quote: String = open_quote
	while not quote.is_empty() and last + 1 < lines.size():
		last += 1
		quote = _open_string_quote(lines[last], quote)
	if not quote.is_empty():
		return {}
	var run: PackedStringArray = lines.slice(index, last + 1)
	var text: String = "\n".join(run)
	var lifted: LocalVariable = _try_lift_variable(text, true)
	if lifted == null:
		lifted = _typed_expression_variable(text)
	if lifted == null:
		return {}
	if not (lifted.default_value is String):
		return {}
	if EventSheetCompiler._emit_tree_variable_line(lifted) != text:
		return {}
	return {"var": lifted, "consumed": run.size(), "written": text}


## The last line of a declaration that starts at `index` and holds a plain text written over several lines
## (the text open at the end of a line), found by walking characters with the quotes and brackets of the lines
## in view; -1 when no line leaves a text open, or the declaration never closes within 400 lines.
func _text_declaration_end(lines: PackedStringArray, index: int) -> int:
	var depth: int = 0
	var quote: String = ""
	var saw_text_break: bool = false
	var last: int = mini(lines.size(), index + 400)
	for scan: int in range(index, last):
		var line: String = lines[scan]
		var at: int = 0
		while at < line.length():
			var character: String = line[at]
			if not quote.is_empty():
				if character == "\\":
					at += 2
					continue
				if quote.length() == 3:
					if line.substr(at, 3) == quote:
						quote = ""
						at += 3
						continue
				elif character == quote:
					quote = ""
			elif character == "\"" or character == "'":
				if line.substr(at, 3) == character.repeat(3):
					quote = character.repeat(3)
					at += 3
					continue
				quote = character
			elif character == "#":
				break
			elif character in "([{":
				depth += 1
			elif character in ")]}":
				depth -= 1
			at += 1
		if not quote.is_empty() and quote.length() == 1:
			saw_text_break = true
		if quote.is_empty() and depth <= 0:
			return scan if saw_text_break and scan > index else -1
	return -1


## True when the value of a declaration line opens a table or list literal (the structured Declare rows read
## those when they can).
func _line_opens_collection_value(line: String) -> bool:
	var at: int = line.find(" = ")
	if at < 0:
		return false
	var value: String = line.substr(at + 3).strip_edges()
	return value.ends_with("[") or value.ends_with("{") or value.ends_with("([") or value.ends_with("({")


## A declaration the other lifts could not take - a value with escaped quotes, a long text built over lines
## with `\\` and `+`, a literal with notes between its entries - read as one variable row whose value stays the
## text exactly as the file wrote it. {var, consumed, written}, or {} when this is not a declaration with a
## value, or the row would not write the same lines back. With `whole_piece` the declaration must run to the
## end of `lines` (the caller holds one piece of the file).
func _try_lift_declaration_as_written(lines: PackedStringArray, index: int, whole_piece: bool = false) -> Dictionary:
	var head: String = lines[index]
	if not (head.begins_with("const ") or head.begins_with("var ") or head.begins_with("static var ") \
			or head.begins_with("@export") or head.begins_with("@onready var ")) or not head.contains(" = "):
		return {}
	var last: int = EventSheetACELifter._statement_end_through_texts(lines, index, 400)
	if last < index or (whole_piece and last != lines.size() - 1):
		return {}
	# A declaration on one line that the ordinary lift refused stays as it is written, except a list or a table
	# whose spelling the structured rows cannot hold as it stands (an escaped quote inside a text, odd spacing):
	# that one is a row whose value is kept as the text it was written as.
	if last == index and not _is_collection_on_one_line(head):
		return {}
	var run: PackedStringArray = lines.slice(index, last + 1)
	if run[run.size() - 1].strip_edges(false, true).ends_with(":"):
		return {}
	return _lift_text_declaration("\n".join(run), run.size())


## Whether the variable under an Inspector heading takes the heading as its own group. Asked when the line under
## the heading is a note (a doc, a look mark), because the heading then reads as a row of its own unless the
## variable below takes it. The variable is lifted ahead of time with the heading and its notes among the lines
## above it, and the heading is its group when that lift used the heading's line up.
func _heading_joins_variable(lines: PackedStringArray, index: int, pending: PackedStringArray) -> bool:
	var at: int = index + 1
	while at < lines.size() and lines[at].begins_with("#"):
		at += 1
	if at == index + 1 or at >= lines.size():
		return false
	var probe: PackedStringArray = pending.duplicate()
	probe.append_array(lines.slice(index, at))
	var kept: int = pending.size()
	var lifted_property: Dictionary = _try_lift_property(lines, at)
	if not lifted_property.is_empty():
		_absorb_tree_variable_group(lifted_property["var"], probe, lines[at], str(lifted_property["written"]))
		return probe.size() <= kept
	var lifted: LocalVariable = _try_lift_decorated_variable(lines[at])
	if lifted == null:
		lifted = _try_lift_variable(lines[at])
	if lifted == null:
		return false
	_absorb_tree_variable_group(lifted, probe, lines[at])
	return probe.size() <= kept


## Whether a declaration line holds a list or a table written out on that one line (`const WORDS: Array = [...]`).
static func _is_collection_on_one_line(line: String) -> bool:
	var equals: int = line.find(" = ")
	var width: int = 3
	var walrus: int = line.find(" := ")
	if walrus >= 0 and (equals < 0 or walrus < equals):
		equals = walrus
		width = 4
	if equals < 0:
		return false
	var value: String = line.substr(equals + width).strip_edges()
	return (value.begins_with("[") and value.ends_with("]")) or (value.begins_with("{") and value.ends_with("}"))


## A declaration whose value is a triple-quoted text running over several lines - `const CODE: String = """`
## ... `"""` - lifted whole as one variable row: {var, consumed, written}, or {} when it cannot be. The lines
## are kept exactly as written and the value stays the text as the file spells it, break for break. Byte-gated
## like every lift: the row must write back the very lines it was read from.
func _lift_triple_quoted_variable(lines: PackedStringArray, index: int) -> Dictionary:
	var last: int = index
	var parity: int = lines[index].count("\"\"\"") % 2
	while parity == 1 and last + 1 < lines.size():
		last += 1
		parity = (parity + lines[last].count("\"\"\"")) % 2
	if parity != 0:
		return {}
	var run: PackedStringArray = lines.slice(index, last + 1)
	return _lift_text_declaration("\n".join(run), run.size())


## A declaration whose value holds a text written over several lines, lifted whole from its `text` (the
## lines as written): the head is read through a stand-in with an empty text for a value, and the value
## stays the text exactly as the file spells it, quotes and breaks included. {var, consumed, written}, or {}
## when the row would not write the same lines back.
func _lift_text_declaration(text: String, consumed: int) -> Dictionary:
	var equals: int = text.find(" = ")
	var walrus: int = text.find(" := ")
	var cut: int = equals
	var cut_width: int = 3
	if walrus >= 0 and (equals < 0 or walrus < equals):
		cut = walrus
		cut_width = 4
	if cut < 0:
		return {}
	var stand_in: String = text.substr(0, cut + cut_width) + "\"\""
	var lifted: LocalVariable = _try_lift_variable(stand_in, true)
	if lifted == null:
		return {}
	lifted.default_value = text.substr(cut + cut_width)
	lifted.expression_default = true
	if EventSheetCompiler._emit_tree_variable_line(lifted) != text:
		return {}
	return {"var": lifted, "consumed": consumed, "written": text}


func _typed_expression_variable(text: String) -> LocalVariable:
	var found: RegExMatch = RegEx.create_from_string(
		"^(static var|const|var|@export var) ([A-Za-z_][A-Za-z0-9_]*): ([^=]+?) = (.+)$").search(text)
	if found == null:
		return null
	var variable: LocalVariable = LocalVariable.new()
	variable.name = found.get_string(2)
	variable.type_name = found.get_string(3)
	variable.default_value = found.get_string(4)
	variable.expression_default = true
	variable.is_constant = found.get_string(1) == "const"
	variable.is_static = found.get_string(1) == "static var"
	variable.exported = found.get_string(1) == "@export var"
	variable.kept_list_spelling = variable.exported and not variable.is_constant \
		and load(EventSheetCompiler.PACKED_LISTS).expression_for(variable.type_name, str(variable.default_value)) != str(variable.default_value)
	return variable


## The type an untyped declaration's parsed value implies: a whole number is int, a decimal float,
## and so on. "Variant" when the value is code (`State.IDLE`) and says nothing on its own.
static func _implied_type_name(value: Variant) -> String:
	match typeof(value):
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_VECTOR2, TYPE_COLOR, TYPE_ARRAY, TYPE_DICTIONARY:
			return type_string(typeof(value))
	return "Variant"


## @export_color_no_alpha round-trip: pull the bare hint into the structured `no_alpha` attribute so a
## reopened Color shows the dialog's "No alpha" tick instead of a verbatim hint. Verify-gated like the
## drawer recovery - if the structured re-emission doesn't reproduce the line exactly, revert.
func _extract_color_no_alpha(lifted: LocalVariable, line: String) -> void:
	if lifted.export_hint.strip_edges() != "@export_color_no_alpha":
		return
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	attrs["no_alpha"] = true
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## @export_exp_easing round-trip: bare hint → structured `exp_easing` attribute (the float easing tick).
func _extract_exp_easing(lifted: LocalVariable, line: String) -> void:
	if lifted.export_hint.strip_edges() != "@export_exp_easing":
		return
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	attrs["exp_easing"] = true
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## @export_placeholder("hint") round-trip: pull the quoted hint text into the structured `placeholder`
## attribute (the dialog's Placeholder field). Verify-gated like the others.
## `@export_tool_button("Bake", "Bake") var bake = _bake` into structured attributes: the
## annotation's arguments verbatim (so emission reproduces the author's own spelling, icon or no
## icon) plus the button's label, which is what the row shows. The caller's byte gate is the only
## gate this needs - a hint whose arguments this cannot re-spell fails there and stays verbatim.
func _extract_tool_button(lifted: LocalVariable) -> void:
	var hint: String = lifted.export_hint.strip_edges()
	if not hint.begins_with("@export_tool_button(") or not hint.ends_with(")"):
		return
	var arguments: String = hint.substr("@export_tool_button(".length())
	arguments = arguments.substr(0, arguments.length() - 1)
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	attrs["tool_button"] = {"args": arguments, "label": _extract_first_quoted(hint)}
	# A button written `var go: Callable = f` keeps its type word; the plain `var go = f` never had one.
	if lifted.type_name == "Callable":
		(attrs["tool_button"] as Dictionary)["typed"] = true
	lifted.attributes = attrs
	lifted.export_hint = ""


func _extract_placeholder(lifted: LocalVariable, line: String) -> void:
	if not lifted.export_hint.strip_edges().begins_with("@export_placeholder("):
		return
	var text: String = _extract_first_quoted(lifted.export_hint)
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	attrs["placeholder"] = text
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## Tier 3 round-trip: if the lifted variable's export_hint is a custom-drawer marker
## (`@export_custom(PROPERTY_HINT_NONE, "eventsheet:<drawer>…")`), pull it into structured
## attributes.drawer (+ range bounds for progress_bar/vector_dial) and clear export_hint - so a reopened
## drawer is an editable drawer in the Variable dialog, not a verbatim @export_custom block. Verify-gated:
## if re-emission from the structured form doesn't reproduce the exact line, revert (byte-safety wins).
func _extract_drawer_from_hint(lifted: LocalVariable, line: String) -> void:
	var hint: String = lifted.export_hint.strip_edges()
	if not hint.begins_with("@export_custom(") or hint.find("\"eventsheet:") == -1:
		return
	var marker: String = _extract_first_quoted(hint)
	if not marker.begins_with("eventsheet:"):
		return
	var parts: PackedStringArray = marker.split(":")
	if parts.size() < 2 or str(parts[1]).strip_edges().is_empty():
		return
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	attrs["drawer"] = parts[1]
	# A word the compiler has no arm of its own for is a look that is a FILE: its name and its values in
	# order, kept as the two attributes any such look has. A look whose file is not installed is carried
	# the same way, so the marker survives a round trip and the Inspector draws a plain field.
	if not LEGACY_MARKER_WORDS.has(str(parts[1])):
		attrs.erase("drawer")
		attrs["look"] = parts[1]
		attrs["look_args"] = Array(parts.slice(2))
	# progress_bar / min_max carry min:max, vector_dial carries a single max magnitude - recovered into the
	# same `range` dict the emitter reads, so the marker re-emits byte-for-byte.
	if (parts[1] == "progress_bar" or parts[1] == "min_max") and parts.size() >= 4:
		attrs["range"] = {"min": parts[2], "max": parts[3]}
	elif parts[1] == "vector_dial" and parts.size() >= 3:
		attrs["range"] = {"max": parts[2]}
	elif parts[1] == "toggle_row" and parts.size() >= 3:
		var toggle_options: Array = []
		for toggle_option: String in str(parts[2]).split(","):
			if not toggle_option.strip_edges().is_empty():
				toggle_options.append(toggle_option)
		if toggle_options.is_empty():
			return
		attrs["toggle_options"] = toggle_options
		# The optional tails, walked positionally: "segmented", then "icons=<source>". The icon
		# source is rejoined because a res:// path carries colons the marker split apart.
		for tail_index: int in range(3, parts.size()):
			var tail: String = str(parts[tail_index])
			if tail == "segmented":
				attrs["toggle_segmented"] = true
			elif tail.begins_with("icons="):
				attrs["toggle_icons"] = ":".join(PackedStringArray(Array(parts).slice(tail_index))).substr(6)
				break
	elif parts[1] == "unit" and parts.size() >= 3:
		# "kinds=a|b|c,store=b" recovers into the same unit_kinds / unit_store the emitter reads,
		# so the marker re-emits byte-for-byte and the dialog reopens the look editable.
		var unit_kinds: Array = []
		var unit_store: String = ""
		for token: String in str(parts[2]).split(","):
			var trimmed_token: String = token.strip_edges()
			if trimmed_token.begins_with("kinds="):
				for unit_id: String in trimmed_token.substr(6).split("|"):
					if not unit_id.strip_edges().is_empty():
						unit_kinds.append(unit_id.strip_edges())
			elif trimmed_token.begins_with("store="):
				unit_store = trimmed_token.substr(6).strip_edges()
		if unit_kinds.is_empty():
			return
		attrs["unit_kinds"] = unit_kinds
		if not unit_store.is_empty():
			attrs["unit_store"] = unit_store
	elif parts[1] == "table_row":
		# "table_row:<array>:<column>" recovers into the two names the emitter reads; anything else
		# (a missing name, an extra part) is left as the verbatim @export_custom it came in as.
		if parts.size() != 4:
			return
		attrs["table_row_table"] = parts[2]
		attrs["table_row_column"] = parts[3]
	elif parts[1] == "cards" and parts.size() >= 3:
		# "kind=k,schema=n,stripes=s" recovers into the same three attributes the emitter reads, so
		# the marker re-emits byte-for-byte. A marker without its schema names nothing to draw, so
		# it is left as the verbatim @export_custom it came in as.
		var cards_schema: String = ""
		for cards_token: String in str(parts[2]).split(","):
			var cards_trimmed: String = cards_token.strip_edges()
			if cards_trimmed.begins_with("kind="):
				attrs["cards_kind_key"] = cards_trimmed.substr(5).strip_edges()
			elif cards_trimmed.begins_with("schema="):
				cards_schema = cards_trimmed.substr(7).strip_edges()
			elif cards_trimmed.begins_with("stripes="):
				attrs["cards_stripe_key"] = cards_trimmed.substr(8).strip_edges()
		if cards_schema.is_empty():
			return
		attrs["cards_schema"] = cards_schema
	elif parts[1] == "table" and parts.size() >= 3:
		# The column schema (name=type pairs) recovers into the same table_columns the emitter
		# reads, so the marker re-emits byte-for-byte and the dialog reopens it editable.
		var columns: Array = []
		for pair: String in str(parts[2]).split(","):
			var eq: int = pair.find("=")
			if eq > 0:
				var lifted_type: String = pair.substr(eq + 1)
				# A fixed-choice column recovers into the same {type:"enum", options:[...]} shape the
				# editor + emitter use, so the marker re-emits byte-for-byte and the dropdown survives.
				var enum_options: Array = EventSheetCompiler.table_enum_options(lifted_type)
				if not enum_options.is_empty():
					columns.append({"name": pair.substr(0, eq), "type": "enum", "options": enum_options})
				else:
					columns.append({"name": pair.substr(0, eq), "type": lifted_type})
		# Each column's own Default and Description ride the parts after the columns.
		var peeled: Dictionary = EventSheetCompiler.peel_table_weight(Array(parts.slice(3)))
		if columns.is_empty() or not EventSheetCompiler.read_table_column_notes(columns, peeled["parts"]):
			return
		attrs["table_columns"] = columns
		if not str(peeled["weight"]).is_empty():
			attrs["table_weight_column"] = str(peeled["weight"])
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## A `##` line that is a variable's DOC comment rather than an annotation: `## @ace_tags(…)` and its
## siblings are recovered elsewhere and are never tooltips.
static func _is_variable_doc_line(line: String) -> bool:
	return line.begins_with("## ") and not line.begins_with("## @")


## An enum's own description: the `##` lines sitting directly above its `enum` line. They leave the
## pending block and become the row's `description`, which writes them back as the same lines in the same
## place, so the file reads back byte for byte. A line that would not be written back exactly as found
## (a trailing-space `## `, an annotation) stops the absorb and stays where it was.
static func _absorb_enum_description(enum_row: EnumRow, pending: PackedStringArray) -> void:
	var taken: PackedStringArray = PackedStringArray()
	var cursor: int = pending.size() - 1
	while cursor >= 0:
		var doc_line: String = pending[cursor]
		if doc_line == "##":
			taken.insert(0, "")
		elif doc_line.begins_with("## ") and not doc_line.begins_with("## @") and not doc_line.substr(3).is_empty():
			taken.insert(0, doc_line.substr(3))
		else:
			break
		cursor -= 1
	if taken.is_empty():
		return
	# A description that opens or closes on an empty line would not read back as one.
	if taken[0].is_empty() or taken[taken.size() - 1].is_empty():
		return
	enum_row.description = "
".join(taken)
	pending.resize(pending.size() - taken.size())


## The `##` description written right above `pending[cursor]` and up: every line of it, read as one
## text with a line break between its lines, as {text, lines} (`lines` is how many it took); {} when the
## line at `cursor` is no description line.
static func _doc_block_above(pending: PackedStringArray, cursor: int) -> Dictionary:
	var doc_lines: PackedStringArray = PackedStringArray()
	var at: int = cursor
	while at >= 0 and _is_variable_doc_line(pending[at]) and not pending[at].substr(3).strip_edges().is_empty():
		doc_lines.insert(0, pending[at].substr(3).strip_edges())
		at -= 1
	if doc_lines.is_empty():
		return {}
	return {"text": "\n".join(doc_lines), "lines": doc_lines.size()}


## When a tree variable lifts, pull a directly-preceding @export_group / @export_subgroup off the pending
## block onto the variable's attributes - but only if the variable's canonical re-emission then reproduces
## those exact lines plus the var line (the verify-lift rule). A wrong guess is reverted, so a grouped var
## becomes a clean grouped variable instead of a stray @export_group GDScript block - without ever risking
## the byte-exact round-trip. (Order matches _emit_variables: @export_group then @export_subgroup.)
## Whether a look comment sits above a run of `## @ace_*` lines that end the pending block: the one shape
## whose annotation lines are carried along so the look can be read through them.
static func _look_above_annotations(pending: PackedStringArray) -> bool:
	var at: int = pending.size() - 1
	var annotations: int = 0
	while at >= 0 and pending[at].begins_with("## @ace_"):
		annotations += 1
		at -= 1
	if annotations == 0:
		return false
	while at >= 0 and (pending[at].begins_with("##") or pending[at].begins_with("@export_") or pending[at].begins_with("# @inspector_")):
		if pending[at].begins_with(LOOK_COMMENT_HEAD):
			return true
		at -= 1
	return false


## The pending block with its closing run of `## @ace_*` words and the `##` description under them swapped
## (words last), when that is the one-hash spelling a built pack writes: the words above the description,
## which Godot needs so the description stays next to the member. {} for any other block, and when the
## swapped block would not let the look comment above be found. The look is read through the swapped copy,
## and the real lines are compared against what the variable writes back.
static func _words_first_view(pending: PackedStringArray) -> PackedStringArray:
	var docs: int = 0
	while docs < pending.size() and _is_variable_doc_line(pending[pending.size() - 1 - docs]) and not pending[pending.size() - 1 - docs].substr(3).strip_edges().is_empty():
		docs += 1
	var words: int = 0
	while docs > 0 and docs + words < pending.size() and pending[pending.size() - 1 - docs - words].begins_with("## @ace_"):
		words += 1
	if docs == 0 or words == 0:
		return PackedStringArray()
	var cut: int = pending.size() - docs - words
	var view: PackedStringArray = pending.slice(0, cut)
	view.append_array(pending.slice(cut + words))
	view.append_array(pending.slice(cut, cut + words))
	return view if _look_above_annotations(view) else PackedStringArray()


## `property_text` is the whole property block (header and accessors) when the declaration is one. Only a look
## comment (`# @inspector_look`) over a property is verified against it; every other line above a property
## keeps being read against the header alone, exactly as before.
func _absorb_tree_variable_group(lifted: LocalVariable, pending: PackedStringArray, var_line: String, property_text: String = "") -> void:
	# A Static local's member answers first and alone: it is a private local's hoisted half, so
	# there is no Inspector grouping below to look for.
	if _absorb_static_local_marker(lifted, pending, var_line):
		return
	# `## @ace_*` lines (a hidden field's `## @ace_hidden`) sit between a look comment and the declaration
	# in a pack. They are carried as the declaration's own leading lines, written back after the doc and the
	# section lines, so the look above them can still be read. Only done when a look comment is there to read.
	var annotation_tail: PackedStringArray = PackedStringArray()
	# A built pack writes the words ABOVE the description (words first). The block is read through a copy
	# with them last, the attribute `words_first` makes the variable write them where they were found, and
	# `original_pending` keeps the real lines for the byte comparison and for a reading that is refused.
	var original_pending: PackedStringArray = PackedStringArray()
	if lifted.leading_lines.is_empty() and not _look_above_annotations(pending):
		var words_first_view: PackedStringArray = _words_first_view(pending)
		if not words_first_view.is_empty():
			original_pending = pending.duplicate()
			pending.clear()
			pending.append_array(words_first_view)
	if lifted.leading_lines.is_empty() and _look_above_annotations(pending):
		while not pending.is_empty() and pending[pending.size() - 1].begins_with("## @ace_"):
			annotation_tail.insert(0, pending[pending.size() - 1])
			pending.remove_at(pending.size() - 1)
		lifted.leading_lines = annotation_tail
	var subgroup_value: String = ""
	var group_value: String = ""
	var meta_count: int = 0
	var cursor: int = pending.size() - 1
	# Godot's own convention writes the section line FIRST and the `##` doc directly above the
	# variable it documents (`@export_group("Aim")` / `## How fast…` / `@export var …`); this plugin's
	# canonical emission writes the doc above the section lines. Both are ordinary, both must lift, so
	# the order the file used is read here and remembered (doc_after_group) for re-emission - a
	# hand-written script whose group line stayed a raw block never grew its settings folder at all.
	var tooltip_value: String = ""
	var doc_after_group: bool = false
	var trailing_doc: Dictionary = _doc_block_above(pending, cursor)
	if not trailing_doc.is_empty():
		tooltip_value = str(trailing_doc["text"])
		doc_after_group = true
		meta_count += int(trailing_doc["lines"])
		cursor -= int(trailing_doc["lines"])
	# A section line may carry the name prefix as its second argument (`@export_group("Bullet",
	# "bullet")`), and an empty group name is the explicit end of the folder before it.
	var subgroup_prefix_value: String = ""
	var group_prefix_value: String = ""
	var group_end_value: bool = false
	var subgroup_end_value: bool = false
	if cursor >= 0 and pending[cursor].begins_with("@export_subgroup(\""):
		var subgroup_arguments: PackedStringArray = _quoted_arguments(pending[cursor])
		subgroup_value = subgroup_arguments[0] if subgroup_arguments.size() > 0 else ""
		subgroup_prefix_value = subgroup_arguments[1] if subgroup_arguments.size() > 1 else ""
		subgroup_end_value = subgroup_value.is_empty()
		meta_count += 1
		cursor -= 1
	if cursor >= 0 and pending[cursor].begins_with("@export_group(\""):
		var group_arguments: PackedStringArray = _quoted_arguments(pending[cursor])
		group_value = group_arguments[0] if group_arguments.size() > 0 else ""
		group_prefix_value = group_arguments[1] if group_arguments.size() > 1 else ""
		group_end_value = group_value.is_empty()
		meta_count += 1
		cursor -= 1
	# A `# @inspector_show_if <var>` sitting directly above the group line scopes the show-if to the
	# WHOLE group rather than to one field. It is read only when a group line was actually found -
	# above anything else the same comment is the field form, which the attribute path owns.
	var group_show_if_value: String = ""
	if _source_writes_validate_property and not group_value.is_empty() and cursor >= 0 \
			and pending[cursor].begins_with("# @inspector_show_if "):
		group_show_if_value = pending[cursor].substr(21).strip_edges()
		if group_show_if_value.is_valid_identifier():
			meta_count += 1
			cursor -= 1
		else:
			group_show_if_value = ""
	var category_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("@export_category(\""):
		category_value = _extract_first_quoted(pending[cursor])
		meta_count += 1
		cursor -= 1
	# A doc comment above the section lines (no blank line - a blank line would sit at pending's tail
	# instead) is the variable's tooltip, per Godot's `##` doc-comment convention, in this plugin's own
	# canonical order. The other order was already taken above, so this only runs when it was not.
	if not doc_after_group:
		var leading_doc: Dictionary = _doc_block_above(pending, cursor)
		if not leading_doc.is_empty():
			tooltip_value = str(leading_doc["text"])
			meta_count += int(leading_doc["lines"])
			cursor -= int(leading_doc["lines"])
	# The flag is only worth carrying when there IS a section line to sit above: with none, the two
	# orders are the same bytes, and a stray flag would be a difference the sheet cannot justify.
	doc_after_group = doc_after_group and not (
		category_value.is_empty() and group_value.is_empty() and subgroup_value.is_empty() and not group_end_value
		and not subgroup_end_value)
	# Inspector decor rides ABOVE the tooltip (canonical emission order: header, info, tooltip, groups) -
	# plain `#` comments the editor renders as a section header / info panel. Recovered into the same
	# attributes the emitter reads so they reopen as editable dialog fields, verify-gated like the rest.
	# The link decor is emitted LAST of the decor block (closest to the variable), so it is read
	# first here. It names both fields; only a line whose FIRST name is this variable belongs to it.
	# Side by side and choices extend the block below the link, so they are read before it.
	# The look line (`# @inspector_look progress_bar`) is the end of the block nearest the variable, so it
	# is read before every other decor line. It is taken only when the variable can wear that look; any
	# other comment of that shape stays an ordinary comment.
	var look_found: Dictionary = {}
	if cursor >= 0 and pending[cursor].begins_with(LOOK_COMMENT_HEAD):
		look_found = load(LOOK_LINES_PATH).lift(pending[cursor].substr(LOOK_COMMENT_HEAD.length()).strip_edges(), lifted)
		if not look_found.is_empty():
			meta_count += 1
			cursor -= 1
	var side_by_side_value: bool = false
	if cursor >= 0 and pending[cursor] == "# @inspector_side_by_side":
		side_by_side_value = true
		meta_count += 1
		cursor -= 1
	var choices_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_choices "):
		choices_value = pending[cursor].substr(21).strip_edges()
		if choices_value.is_valid_identifier():
			meta_count += 1
			cursor -= 1
		else:
			choices_value = ""
	var link_partner_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_link "):
		var link_names: PackedStringArray = pending[cursor].substr(18).strip_edges().split(" ", false)
		if link_names.size() == 2 and link_names[0] == lifted.name and link_names[1].is_valid_identifier():
			link_partner_value = link_names[1]
			meta_count += 1
			cursor -= 1
	var action_value: String = ""
	var action_label_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_action "):
		var action_spec: String = pending[cursor].substr(20).strip_edges()
		var first_space: int = action_spec.find(" ")
		action_value = action_spec.substr(0, first_space) if first_space > 0 else action_spec
		action_label_value = action_spec.substr(first_space + 1).strip_edges() if first_space > 0 else ""
		if action_value.is_valid_identifier():
			meta_count += 1
			cursor -= 1
		else:
			action_value = ""
			action_label_value = ""
	var validate_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_validate "):
		validate_value = pending[cursor].substr(22).strip_edges()
		if validate_value.is_valid_identifier():
			meta_count += 1
			cursor -= 1
		else:
			validate_value = ""
	var required_value: bool = false
	if cursor >= 0 and pending[cursor] == "# @inspector_required":
		required_value = true
		meta_count += 1
		cursor -= 1
	var info_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_info "):
		info_value = pending[cursor].substr(18).strip_edges()
		if not info_value.is_empty():
			meta_count += 1
			cursor -= 1
	var header_value: String = ""
	var header_color_value: String = ""
	if cursor >= 0 and pending[cursor].begins_with("# @inspector_header "):
		header_value = pending[cursor].substr(20).strip_edges()
		var header_tokens: PackedStringArray = header_value.split(" ")
		var last_token: String = header_tokens[header_tokens.size() - 1] if header_tokens.size() > 1 else ""
		if last_token.length() == 7 and last_token.begins_with("#") and last_token.substr(1).is_valid_hex_number():
			header_color_value = last_token
			header_value = header_value.substr(0, header_value.length() - last_token.length()).strip_edges()
		if not header_value.is_empty():
			meta_count += 1
			cursor -= 1
	# Tabs is read after the header; only the texture size line sits above it.
	var tabs_value: bool = false
	if cursor >= 0 and pending[cursor] == "# @inspector_tabs":
		tabs_value = true
		meta_count += 1
		cursor -= 1
	# The texture size line sits above tabs, at the top end of the block, so it is read after it.
	var texture_size_value: Variant = null
	if cursor >= 0 and (pending[cursor] == "# @inspector_texture_size" or pending[cursor].begins_with("# @inspector_texture_size ")):
		var size_words: String = pending[cursor].substr(25).strip_edges()
		var size_parts: PackedStringArray = size_words.split(" ", false)
		var sizes_whole: bool = true
		for size_part: String in size_parts:
			sizes_whole = sizes_whole and size_part.is_valid_int()
		if sizes_whole:
			texture_size_value = " ".join(size_parts)
			meta_count += 1
			cursor -= 1
	var candidate: Dictionary = {}
	if texture_size_value != null:
		candidate["texture_size"] = texture_size_value
	if tabs_value:
		candidate["tabs"] = true
	if side_by_side_value:
		candidate["side_by_side"] = true
	if not choices_value.is_empty():
		candidate["choices_function"] = choices_value
	if not tooltip_value.is_empty():
		candidate["tooltip"] = tooltip_value
	if not validate_value.is_empty():
		candidate["validate"] = validate_value
	if not action_value.is_empty():
		candidate["action"] = action_value
		if not action_label_value.is_empty():
			candidate["action_label"] = action_label_value
	if required_value:
		candidate["required"] = true
	if not info_value.is_empty():
		candidate["info"] = info_value
	if not header_value.is_empty():
		candidate["header"] = header_value
	if not header_color_value.is_empty():
		candidate["header_color"] = header_color_value
	if not category_value.is_empty():
		candidate["category"] = category_value
	if not link_partner_value.is_empty():
		candidate["link_with"] = link_partner_value
	if not group_value.is_empty():
		candidate["group"] = group_value
	if not group_prefix_value.is_empty():
		candidate["group_prefix"] = group_prefix_value
	if group_end_value:
		candidate["group_end"] = true
	if not group_show_if_value.is_empty():
		candidate["group_show_if"] = group_show_if_value
	if not subgroup_value.is_empty():
		candidate["subgroup"] = subgroup_value
	if not subgroup_prefix_value.is_empty():
		candidate["subgroup_prefix"] = subgroup_prefix_value
	if subgroup_end_value:
		candidate["subgroup_end"] = true
	if doc_after_group:
		candidate["doc_after_group"] = true
	if not original_pending.is_empty():
		candidate["words_first"] = true
	if look_found.is_empty() and not annotation_tail.is_empty():
		_restore_pending(pending, annotation_tail, original_pending)
		lifted.leading_lines = PackedStringArray()
		return
	if candidate.is_empty() and look_found.is_empty():
		return
	# MERGE, don't overwrite: a drawer (+ its range bounds) may already have been recovered onto the variable
	# by _extract_drawer_from_hint, and the grouping/tooltip rides alongside it. Overwriting here dropped the
	# drawer whenever a variable carried BOTH a custom drawer AND an @export_group (the common showcase case).
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate() if lifted.attributes is Dictionary else {}
	var saved_options: PackedStringArray = lifted.options
	var merged: Dictionary = saved_attrs.duplicate()
	merged.merge(candidate, true)
	if not look_found.is_empty():
		merged.merge(look_found["attributes"], true)
		for erased: String in look_found["erase"]:
			merged.erase(erased)
		if bool(look_found["clear_options"]):
			lifted.options = PackedStringArray()
	lifted.attributes = merged
	var absorbed: PackedStringArray = PackedStringArray()
	if original_pending.is_empty():
		for index: int in range(pending.size() - meta_count, pending.size()):
			absorbed.append(pending[index])
		absorbed.append_array(annotation_tail)
	else:
		for index: int in range(original_pending.size() - meta_count - annotation_tail.size(), original_pending.size()):
			absorbed.append(original_pending[index])
	absorbed.append(property_text if not property_text.is_empty() and not look_found.is_empty() else var_line)
	if EventSheetCompiler._emit_tree_variable_line(lifted) != "\n".join(absorbed):
		lifted.attributes = saved_attrs  # reverted - keep whatever was already recovered (e.g. the drawer)
		lifted.options = saved_options
		if not annotation_tail.is_empty():
			_restore_pending(pending, annotation_tail, original_pending)
			lifted.leading_lines = PackedStringArray()
		return
	for _removed: int in range(meta_count):
		pending.remove_at(pending.size() - 1)


## Puts the pending block back as it was before a variable's words were taken off its end: the words
## appended again, or, when the block was read through a words-first copy, the real lines.
static func _restore_pending(pending: PackedStringArray, annotation_tail: PackedStringArray, original_pending: PackedStringArray) -> void:
	if original_pending.is_empty():
		pending.append_array(annotation_tail)
		return
	pending.clear()
	pending.append_array(original_pending)


## A `# @static_local:<row name>` marker directly above a member says the member is the hoisted
## half of a Local row: the variable takes the row's own name back and carries the flag, so the file
## opens as the Static local it was written from instead of an ordinary private member. Byte-gated
## like every other absorb - the canonical re-emission must reproduce the marker AND the declaration
## exactly, or nothing is taken and both lines stay as they are. Returns true when it absorbed.
func _absorb_static_local_marker(lifted: LocalVariable, pending: PackedStringArray, var_line: String) -> bool:
	if pending.is_empty():
		return false
	var marker_line: String = pending[pending.size() - 1]
	var prefix: String = EventSheetCompiler.STATIC_LOCAL_MARKER % ""
	if not marker_line.begins_with(prefix):
		return false
	var row_name: String = marker_line.substr(prefix.length()).strip_edges()
	if not row_name.is_valid_identifier() or LocalVariable.static_local_member(row_name) != lifted.name:
		return false
	var saved_name: String = lifted.name
	lifted.name = row_name
	lifted.static_local = true
	if EventSheetCompiler._emit_tree_variable_line(lifted) != "%s\n%s" % [marker_line, var_line]:
		lifted.name = saved_name
		lifted.static_local = false
		return false
	pending.remove_at(pending.size() - 1)
	return true


## Upgrades a verbatim export hint to structured, dialog-editable attributes for the wider
## hint families: range WITH its modifier tail, checkbox flags, the seven layer-mask grids,
## file/folder pickers, node-path type filters, int-backed enums, and storage. Same contract
## as the older extracts: parse the hint, move it into attributes, and keep the upgrade ONLY
## when the canonical re-emission reproduces the source line byte-exactly - a hand-formatted
## variant stays a verbatim hint, never corrupted.
func _extract_structured_hint(lifted: LocalVariable, line: String) -> void:
	var hint: String = lifted.export_hint.strip_edges()
	if hint.is_empty():
		return
	var candidate: Dictionary = {}
	if hint == "@export_storage":
		candidate["storage"] = true
	elif hint == "@export_custom(PROPERTY_HINT_PASSWORD, \"\")" and lifted.type_name == "String":
		candidate["custom_preset"] = "password"
	elif hint == "@export_custom(PROPERTY_HINT_EXPRESSION, \"\")" and lifted.type_name == "String":
		candidate["custom_preset"] = "expression"
	elif hint == "@export_custom(PROPERTY_HINT_LINK, \"\")" and lifted.type_name in ["Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i"]:
		candidate["custom_preset"] = "link"
	elif hint.begins_with("@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, \"") and lifted.type_name == "String":
		var suggestion_list: String = _extract_first_quoted(hint)
		if not suggestion_list.strip_edges().is_empty():
			candidate["suggestions"] = Array(suggestion_list.split(","))
	elif hint.begins_with("@export_exp_easing(") and lifted.type_name == "float":
		var easing_flags: Array = []
		for easing_flag: String in _quoted_arguments(hint):
			if not easing_flag in ["attenuation", "positive_only"]:
				return
			easing_flags.append(easing_flag)
		if easing_flags.is_empty():
			return
		candidate["exp_easing"] = true
		candidate["exp_easing_flags"] = easing_flags
	elif hint.begins_with("@export_range("):
		var range_spec: Dictionary = _parse_range_hint(hint)
		if range_spec.is_empty():
			return
		candidate["range"] = range_spec
	elif hint.begins_with("@export_flags(") and lifted.type_name == "int":
		candidate["flags"] = _parse_labeled_values(hint)
	elif hint.begins_with("@export_enum(") and lifted.type_name == "int":
		candidate["enum_values"] = _parse_labeled_values(hint)
	elif hint.begins_with("@export_flags_") and lifted.type_name == "int":
		candidate["layers"] = hint.trim_prefix("@export_flags_")
	elif (hint.begins_with("@export_file") or hint.begins_with("@export_global_file")) and lifted.type_name == "String":
		var file_spec: Dictionary = {"mode": "file", "global": hint.begins_with("@export_global_")}
		if hint.begins_with("@export_file_path"):
			file_spec["plain_path"] = true
		var filters: Array = []
		for filter_text: String in _quoted_arguments(hint):
			filters.append(filter_text)
		if not filters.is_empty():
			file_spec["filters"] = filters
		candidate["file"] = file_spec
	elif (hint == "@export_dir" or hint == "@export_global_dir") and lifted.type_name == "String":
		candidate["file"] = {"mode": "dir", "global": hint == "@export_global_dir"}
	elif hint.begins_with("@export_node_path(") and lifted.type_name == "NodePath":
		var node_types: Array = []
		for type_text: String in _quoted_arguments(hint):
			node_types.append(type_text)
		if node_types.is_empty():
			return
		candidate["node_path_types"] = node_types
	else:
		return
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate(true) if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = (lifted.attributes as Dictionary).duplicate(true) if lifted.attributes is Dictionary else {}
	attrs.merge(candidate, true)
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## A free-form `@export_custom(PROPERTY_HINT_RANGE, "0,10", PROPERTY_USAGE_DEFAULT)` - one the named
## families above did not claim - into the structured `custom_hint` {hint, text, usage}, so the hint
## reads and edits as the variable's own fields instead of a line of code. A marker the editor's
## drawers own (`"eventsheet:…"`) is never claimed here. Verify-gated like every extract.
func _extract_custom_hint(lifted: LocalVariable, line: String) -> void:
	var hint: String = lifted.export_hint.strip_edges()
	if not hint.begins_with("@export_custom(") or not hint.ends_with(")"):
		return
	var inside: String = hint.substr("@export_custom(".length(), hint.length() - "@export_custom(".length() - 1)
	var first_comma: int = inside.find(", \"")
	var close_quote: int = inside.find("\"", first_comma + 3) if first_comma > 0 else -1
	if close_quote < 0:
		return
	var text: String = inside.substr(first_comma + 3, close_quote - first_comma - 3)
	var tail: String = inside.substr(close_quote + 1)
	if text.begins_with("eventsheet:") or not (tail.is_empty() or tail.begins_with(", ")):
		return
	var saved_hint: String = lifted.export_hint
	var saved_attrs: Dictionary = (lifted.attributes as Dictionary).duplicate(true) if lifted.attributes is Dictionary else {}
	var attrs: Dictionary = saved_attrs.duplicate(true)
	attrs["custom_hint"] = {"hint": inside.substr(0, first_comma), "text": text, "usage": tail.trim_prefix(", ")}
	lifted.attributes = attrs
	lifted.export_hint = ""
	if EventSheetCompiler._emit_tree_variable_line(lifted) != line:
		lifted.export_hint = saved_hint
		lifted.attributes = saved_attrs


## Parses `@export_range(min, max, step, "modifier", ...)` into the structured range spec.
## The three bounds keep their raw source spelling; only the canonical modifier set is
## accepted ({} on anything else, so the caller leaves the hint verbatim). `@export_range(min, max)`,
## which leaves the step to Godot, reads with an empty step, which the compiler writes back unwritten.
func _parse_range_hint(hint: String) -> Dictionary:
	var open_paren: int = hint.find("(")
	var close_paren: int = hint.rfind(")")
	if open_paren < 0 or close_paren <= open_paren:
		return {}
	var arguments: PackedStringArray = hint.substr(open_paren + 1, close_paren - open_paren - 1).split(", ")
	if arguments.size() == 2 and not arguments[0].strip_edges().is_empty() and not arguments[1].strip_edges().is_empty():
		return {"min": arguments[0], "max": arguments[1], "step": LocalVariable.RANGE_STEP_UNWRITTEN}
	if arguments.size() < 3:
		return {}
	var range_spec: Dictionary = {"min": arguments[0], "max": arguments[1], "step": arguments[2]}
	for index: int in range(3, arguments.size()):
		var modifier: String = arguments[index].trim_prefix("\"").trim_suffix("\"")
		match modifier:
			"or_greater":
				range_spec["or_greater"] = true
			"or_less":
				range_spec["or_less"] = true
			"exp":
				range_spec["exp"] = true
			"hide_slider":
				range_spec["hide_slider"] = true
			"radians_as_degrees", "degrees":
				range_spec["angle"] = modifier
			_:
				if modifier.begins_with("suffix:"):
					range_spec["suffix"] = modifier.trim_prefix("suffix:")
				else:
					return {}
	return range_spec


## Parses the quoted `"Label"` / `"Label:value"` argument list of @export_flags/@export_enum
## into [{label, value}] entries (value kept as its source string).
func _parse_labeled_values(hint: String) -> Array:
	var entries: Array = []
	for argument: String in _quoted_arguments(hint):
		var colon: int = argument.rfind(":")
		if colon > 0:
			entries.append({"label": argument.substr(0, colon), "value": argument.substr(colon + 1)})
		else:
			entries.append({"label": argument, "value": ""})
	return entries


## Every "..."-quoted argument on a hint line, in order.
func _quoted_arguments(hint: String) -> PackedStringArray:
	var arguments: PackedStringArray = PackedStringArray()
	var quote_regex: RegEx = RegEx.new()
	if quote_regex.compile("\"([^\"]*)\"") != OK:
		return arguments
	for quoted: RegExMatch in quote_regex.search_all(hint):
		arguments.append(quoted.get_string(1))
	return arguments


## The text inside the first "..." pair on a line ("" if none).
func _extract_first_quoted(line: String) -> String:
	var open_quote: int = line.find("\"")
	if open_quote < 0:
		return ""
	var close_quote: int = line.find("\"", open_quote + 1)
	if close_quote < 0:
		return ""
	return line.substr(open_quote + 1, close_quote - open_quote - 1)


## Probes every registered Custom Block API kind at this line. Every claim is byte-verify gated
## HERE, a fields claim by re-emitting its fields and a ready-made row ({"resource": ...}) through
## the kind's emit_lines(), so a permissive kind just fails to lift and the lines stay a verbatim
## block. Returns {} when no kind claims, else {"row": Resource, "consumed": int}.
func _try_lift_custom_block(lines: PackedStringArray, index: int) -> Dictionary:
	for kind: EventSheetBlockKind in EventSheetBlockRegistry.all_kinds():
		var claim: Dictionary = kind.lift(lines, index)
		if claim.is_empty():
			continue
		if claim.has("resource"):
			var gated: Dictionary = load("res://addons/eventforge/importer/resource_claim_gate.gd").gate(kind, claim, lines, index)
			if not gated.is_empty():
				return gated
			continue
		var fields: Variant = claim.get("fields")
		if not (fields is Dictionary):
			continue
		var consumed: int = maxi(1, int(claim.get("consumed", 1)))
		# An inflated `consumed` comes from exactly the buggy kinds this gate exists to stop, so it
		# is bounded before anything indexes with it.
		if index + consumed > lines.size():
			continue
		if kind.verified_claim(fields as Dictionary, lines, index, consumed).is_empty():
			continue
		var block_row: CustomBlockRow = CustomBlockRow.new()
		block_row.kind_id = kind.kind_id
		block_row.fields = fields
		return {"row": block_row, "consumed": consumed}
	return {}


## Lifts a Moment block: a coroutine of the exact shape a Moment block emits - the fixed
## signature, the Juice runner's waits, an optional loop around a stretch - reads back as the
## block it came from. The cheap name test first, so every other function in a file pays one
## string compare; the kind's own byte gate decides, and a refusal leaves the function exactly
## the verbatim block it has always been.
## Returns {} when nothing is claimed, else {"row": MomentBlockRow, "consumed": int}.
func _try_lift_moment_block(lines: PackedStringArray, index: int) -> Dictionary:
	if not lines[index].begins_with("func %s" % MomentBlockRow.FUNCTION_PREFIX):
		return {}
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind("moment")
	if kind == null:
		return {}
	var claim: Dictionary = kind.lift(lines, index)
	if claim.is_empty() or not claim.has("resource"):
		return {}
	return {"row": claim["resource"], "consumed": maxi(1, int(claim.get("consumed", 1)))}


## Lifts a canonical single-line enum (`enum Name { A, B = 4 }`) to an EnumRow when the
## compiler's emission reproduces the line exactly (the verify-lift rule); multi-line or
## otherwise-formatted enums stay verbatim blocks.
func _try_lift_enum(line: String) -> EnumRow:
	# EnumRow is a registered RESOURCE kind on the Custom Block API - the importer actively
	# dispatches the built-in through the same byte-gated lift contract pack kinds use.
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind("enum")
	if kind == null:
		return null
	var claim: Dictionary = kind.lift(PackedStringArray([line]), 0)
	return claim.get("resource", null) as EnumRow if not claim.is_empty() else null


## Lifts a canonical signal declaration to a SignalRow when re-emission reproduces the
## line exactly (the verify-lift rule); other formats stay verbatim blocks.
func _try_lift_signal(line: String) -> SignalRow:
	# SignalRow is a registered RESOURCE kind on the Custom Block API - the declaration lift
	# dispatches through the same byte-gated contract pack kinds use. The trigger-annotation
	# fold stays at the call site (_absorb_signal_trigger_annotations): it is cross-row pending
	# surgery, not a per-row contract.
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind("signal")
	if kind == null:
		return null
	var claim: Dictionary = kind.lift(PackedStringArray([line]), 0)
	return claim.get("resource", null) as SignalRow if not claim.is_empty() else null


## When a signal lifts, pull a directly-preceding `## @ace_trigger` (+ optional `## @ace_name` /
## `## @ace_category`) block off the pending lines onto the SignalRow - the reverse of the compiler's
## _emit_signal_annotations - so a behaviour's exposed trigger signal reads as ONE first-class "trigger"
## row instead of stranding those annotations in a separate GDScript "setup" block above a bare signal.
## Verify-gated exactly like _absorb_tree_variable_group: the SignalRow's canonical re-emission
## (annotation block + declaration) must reproduce those exact source lines, or the guess is reverted
## (byte-safety always wins). Only a `## @ace_trigger`-anchored block is absorbed; a plain signal keeps
## its bare row, and a stray `## @ace_name` with no `## @ace_trigger` above the signal is left untouched.
func _absorb_signal_trigger_annotations(lifted: SignalRow, pending: PackedStringArray, signal_line: String, description_last: bool = false) -> void:
	# _emit_signal_annotations lays the block down as `## @ace_trigger`, then optional `## @ace_name`,
	# then optional `## @ace_category`. Walk up pending's tail collecting that contiguous run; it must be
	# headed by `## @ace_trigger` (anything else means this isn't a trigger-annotation block).
	var run_start: int = pending.size()
	var ace_name: String = ""
	var ace_category: String = ""
	var cursor: int = pending.size() - 1
	# A one-hash file keeps the description last, directly above the signal: it is read first, walking up.
	var late_doc: PackedStringArray = PackedStringArray()
	if description_last:
		while cursor >= 0:
			var late_text: String = pending[cursor].strip_edges()
			if not late_text.begins_with("##") or late_text.begins_with("## @ace_"):
				break
			late_doc.insert(0, late_text.trim_prefix("##").trim_prefix(" "))
			cursor -= 1
		run_start = cursor + 1
	while cursor >= 0:
		var text: String = pending[cursor].strip_edges()
		if text == "## @ace_trigger":
			run_start = cursor
			break  # the anchor heads the block - stop (lines above belong to whatever precedes it)
		elif text.begins_with("## @ace_name(\"") and text.ends_with("\")"):
			ace_name = _extract_first_quoted(pending[cursor])
			run_start = cursor
			cursor -= 1
		elif text.begins_with("## @ace_category(\"") and text.ends_with("\")"):
			ace_category = _extract_first_quoted(pending[cursor])
			run_start = cursor
			cursor -= 1
		else:
			break
	if run_start >= pending.size() or pending[run_start].strip_edges() != "## @ace_trigger":
		return  # no `## @ace_trigger` anchor → a plain signal; leave the pending block untouched
	# Keep walking up over the plain `##` prose above the anchor: a doc comment over a member IS its
	# description to the analyzer, so leaving it behind here strands the sentence in the block above
	# and ships the trigger with an EMPTY picker description. Absorbed with the annotations, it
	# travels on the row and re-emits in the same place (the byte-verify below is the proof).
	var doc_lines: PackedStringArray = late_doc
	var doc_cursor: int = run_start - 1
	while doc_cursor >= 0 and not description_last:
		var doc_text: String = pending[doc_cursor].strip_edges()
		if not doc_text.begins_with("##") or doc_text.begins_with("## @ace_"):
			break
		doc_lines.insert(0, doc_text.trim_prefix("##").trim_prefix(" "))
		doc_cursor -= 1
	run_start = doc_cursor + 1
	lifted.trigger = true
	lifted.ace_name = ace_name
	lifted.ace_category = ace_category
	lifted.description = "\n".join(doc_lines)
	var absorbed: PackedStringArray = PackedStringArray()
	for index: int in range(run_start, pending.size()):
		absorbed.append(pending[index])
	absorbed.append(signal_line)
	var expected: PackedStringArray = EventSheetCompiler._emit_signal_annotations(lifted, description_last)
	expected.append(EventSheetCompiler._emit_signal_line(lifted))
	if "\n".join(expected) != "\n".join(absorbed):
		# The block wasn't in canonical form (reordered / extra directives) - revert to a plain signal so
		# the annotations stay verbatim in their block and the round-trip is never risked.
		lifted.trigger = false
		lifted.ace_name = ""
		lifted.ace_category = ""
		lifted.description = ""
		return
	for _removed: int in range(pending.size() - run_start):
		pending.remove_at(pending.size() - 1)


## Flushes the accumulated verbatim lines as block rows. A multi-line COLLECTION LITERAL (a
## `const RULES := {` table, an array of defaults) is split off into a row of its own, because a
## literal is one value and deserves to be one row - merged into the surrounding prelude it is
## just more lines in a wall, and the editor can neither collapse nor select it on its own.
##
## Splitting is byte-neutral BY CONSTRUCTION: consecutive RawCodeRows emit by appending their
## lines with no separator, so the pieces re-join exactly. The guard below re-joins them anyway
## and falls back to the single original block if they ever do not - the lossless rule outranks
## any presentation win.
func _flush_pending(pending: PackedStringArray, sheet: EventSheetResource) -> void:
	if pending.is_empty():
		return
	var joined: String = "
".join(pending)
	var pieces: Array[PackedStringArray] = _split_literal_blocks(pending)
	var rejoined: PackedStringArray = PackedStringArray()
	for piece: PackedStringArray in pieces:
		rejoined.append_array(piece)
	if "
".join(rejoined) != joined:
		pieces = [pending.duplicate()]
	for piece: PackedStringArray in pieces:
		# A canonical top-level literal becomes the same structured Declare row a body literal
		# does - one row per entry, no bracket lines, const included. parse() carries its own
		# byte gate, so anything it cannot reproduce exactly stays a verbatim block.
		var decl: CollectionDeclRow = CollectionDeclRow.parse(piece, false, true)
		if decl != null:
			sheet.events.append(decl)
			continue
		# A literal the structured rows cannot hold (notes between its entries, a text over lines) is still one
		# declaration whose value stays as written.
		var notes_end: int = 0
		while notes_end < piece.size() and (piece[notes_end].begins_with("#") or piece[notes_end].strip_edges().is_empty()):
			notes_end += 1
		var declaration_piece: PackedStringArray = piece.slice(notes_end)
		var written_piece: Dictionary = _try_lift_declaration_as_written(declaration_piece, 0, true) if not declaration_piece.is_empty() else {}
		if not written_piece.is_empty():
			if notes_end > 0:
				var notes_row: RawCodeRow = RawCodeRow.new()
				notes_row.code = "\n".join(piece.slice(0, notes_end))
				sheet.events.append(notes_row)
			sheet.events.append(written_piece["var"])
			continue
		var piece_row: RawCodeRow = RawCodeRow.new()
		piece_row.code = "
".join(piece)
		sheet.events.append(piece_row)
	pending.clear()


## Which lines sit INSIDE a triple-quoted string. A multi-line string is ONE value however its
## content is indented, and its body routinely starts at column 0 - so without this a split point
## lands in the middle of a string literal and leaves rows that are fragments of one value.
func _string_interior_mask(pending: PackedStringArray) -> PackedInt32Array:
	var mask: PackedInt32Array = PackedInt32Array()
	var inside: bool = false
	for line: String in pending:
		mask.append(1 if inside else 0)
		if line.count("\"\"\"") % 2 == 1:
			inside = not inside
	return mask


## Splits a run of verbatim lines into pieces so each one can be recognised for what it is: a
## column-0 multi-line collection literal gets a piece of its own, and a run of COMMENTS is
## separated from the code around it. A block that is part note and part code can be read as
## neither, which is why comments sitting above a declaration were still rendering as code.
##
## Line-preserving: the concatenation of the pieces is always the input, which is what makes the
## caller's byte guard hold. Blank lines stay with the piece they are already in.
func _split_literal_blocks(pending: PackedStringArray) -> Array[PackedStringArray]:
	var pieces: Array[PackedStringArray] = []
	var current: PackedStringArray = PackedStringArray()
	var piece_has_code: bool = false
	var piece_has_comment: bool = false
	var interior: PackedInt32Array = _string_interior_mask(pending)
	var index: int = 0
	while index < pending.size():
		var close_index: int = -1 if interior[index] == 1 else _literal_close_index(pending, index)
		if close_index >= 0:
			if not current.is_empty():
				pieces.append(current)
				current = PackedStringArray()
				piece_has_code = false
				piece_has_comment = false
			pieces.append(pending.slice(index, close_index + 1))
			index = close_index + 1
			continue
		var text: String = pending[index].strip_edges()
		var is_comment: bool = text.begins_with("#")
		var is_code: bool = not text.is_empty() and not is_comment
		# Break when the run changes character: code joining a note, or a note joining code.
		# Only ever break at the RUN's own column 0. An indented line continues the statement above it -
		# the body of a `class`, most often - and breaking inside one leaves fragments that are neither
		# a class the canvas can render structurally nor a statement it can render as a row.
		var at_column_zero: bool = not pending[index].begins_with("	") and not pending[index].begins_with(" ") and interior[index] == 0
		# An `@warning_ignore` / `@rpc` line under a `##` doc block is part of the same header: the
		# block documents the declaration the annotation decorates, so the two are never parted.
		var joins_its_doc: bool = is_code and text.begins_with("@") and not text.begins_with("@export") \
				and not text.begins_with("@onready") and _only_doc_lines(current)
		if at_column_zero and not joins_its_doc and ((is_code and piece_has_comment and not piece_has_code) or (is_comment and piece_has_code)):
			pieces.append(current)
			current = PackedStringArray()
			piece_has_code = false
			piece_has_comment = false
		# A new column-0 statement starts a new piece: one declaration per row, so a prelude or a run
		# of leftovers reads as rows rather than one wall. Byte-neutral - verbatim rows re-emit by
		# appending their lines, and the caller re-joins them to prove it before keeping the split.
		# An `@rpc` / `@warning_ignore` annotation BINDS FORWARD to the declaration under it, so never
		# break directly after one - separated, a stacked pair arrives as two annotation rows and the
		# second silently replaces the first.
		var previous_binds_forward: bool = false
		for earlier: String in current:
			if not earlier.strip_edges().is_empty():
				previous_binds_forward = earlier.strip_edges().begins_with("@")
		if is_code and at_column_zero and piece_has_code and not previous_binds_forward and not current.is_empty():
			pieces.append(current)
			current = PackedStringArray()
			piece_has_code = false
			piece_has_comment = false
		current.append(pending[index])
		piece_has_code = piece_has_code or is_code
		piece_has_comment = piece_has_comment or is_comment
		index += 1
	if not current.is_empty():
		pieces.append(current)
	return pieces


## True when the piece so far is a `##` doc block and nothing else (blank lines allowed above it).
static func _only_doc_lines(piece: PackedStringArray) -> bool:
	var saw_doc: bool = false
	for line: String in piece:
		if line.strip_edges().is_empty():
			if saw_doc:
				return false
			continue
		if not (line.begins_with("## ") or line == "##"):
			return false
		saw_doc = true
	return saw_doc


## The index of the line closing a column-0 multi-line collection literal STARTING at `start`, or
## -1 when no literal starts there. The head must sit at column 0 and end on `{` or `[` (a bare
## `(` is a wrapped call, not a literal), every line between must be indented and non-blank, and
## the closing line must sit at column 0 carrying only bracket characters.
func _literal_close_index(pending: PackedStringArray, start: int) -> int:
	var head: String = pending[start]
	if head.is_empty() or head.begins_with("	") or head.begins_with(" "):
		return -1
	var head_text: String = head.strip_edges()
	if not (head_text.ends_with("{") or head_text.ends_with("[")):
		return -1
	for scan: int in range(start + 1, pending.size()):
		var line: String = pending[scan]
		if line.strip_edges().is_empty():
			return -1
		if line.begins_with("	") or line.begins_with(" "):
			continue
		for character: String in line.strip_edges():
			if not (character in "}]),"):
				return -1
		return scan if scan > start + 1 else -1
	return -1


func import_source(source: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = _parse_host_class(source)
	sheet.variables = EventSheetVariableParser.new().parse(source)
	for function_data: Variant in EventSheetFunctionParser.new().parse(source):
		if not (function_data is Dictionary):
			continue
		sheet.functions.append(_build_function(function_data as Dictionary))
	return sheet


func _parse_host_class(source: String) -> String:
	for raw_line: String in source.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.begins_with("extends "):
			return line.substr("extends ".length()).strip_edges()
	return "Node"


func _build_function(function_data: Dictionary) -> EventFunction:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = str(function_data.get("name", ""))
	for param_data: Variant in function_data.get("params", []):
		if not (param_data is Dictionary):
			continue
		var param: ACEParam = ACEParam.new()
		param.id = str((param_data as Dictionary).get("id", ""))
		param.type_name = str((param_data as Dictionary).get("type", "Variant"))
		event_function.params.append(param)
	var body: String = str(function_data.get("body", ""))
	if not body.strip_edges().is_empty():
		var raw_row: RawCodeRow = RawCodeRow.new()
		raw_row.code = body
		event_function.events.append(raw_row)
	return event_function


## Sets `external_imports` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_external_imports(value: int) -> void:
	external_imports = value
