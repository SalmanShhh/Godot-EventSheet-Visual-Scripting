# EventSheets - the question every code-coverage test asks: when a script is opened as a sheet, is any
# row drawn as plain code?
#
# A script opened as a sheet should read as events from top to bottom. A row that is drawn as the raw
# line it came from is code the sheet could not read, and nothing says what it does. This file opens a
# list of scripts the way the editor opens a `.gd`, reads every row the canvas draws through the same
# reader the reading dump uses, and names each row that is still code as `<file>:<line>: <first line>`.
# There is no list of files or shapes that are let off: a row is code, or it is not.
#
# A script that opens and saves back is also held to the byte: the sheet it opens as writes the very
# bytes it was read from, so nothing read here was bought by changing a file.
@tool
extends RefCounted

const LINES := preload("res://tools/reading_lines.gd")

## Set to anything in the environment to hold every verb and condition to the words-are-not-the-code check.
const ECHO_VARIABLE: String = "EVENTFORGE_CODE_ROWS_ECHO"


## Every row drawn as code in the scripts at `paths`, as `<path>:<line>: <first line of the row>`, and
## every script whose sheet does not write its own bytes back, as `<path>: not byte-exact`.
static func problems(paths: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for path: String in paths:
		found.append_array(problems_of(path))
	return found


## The same for one script on disk.
static func problems_of(path: String) -> PackedStringArray:
	# A checkout whose git writes CRLF into the working tree holds the same script the plugin reads as LF.
	var source: String = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	if source.is_empty():
		return PackedStringArray(["%s: unreadable or empty" % path])
	return problems_of_source(source, path)


## The same for a source text that stands for the script at `path`.
static func problems_of_source(source: String, path: String) -> PackedStringArray:
	return read_source(source, path)["code"]


## What opening a script shows of it, as {code: every row drawn as code (as problems_of_source names them), untrue:
## every variable row that states a value its code does not hold, rows: how many rows the canvas draws, functions:
## every function the canvas draws as a card holding its code}. One reading of the canvas answers all four.
static func read_source(source: String, path: String) -> Dictionary:
	var found: PackedStringArray = PackedStringArray()
	var untrue: PackedStringArray = PackedStringArray()
	var drawn: int = 0
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true, path)
	if sheet == null:
		return {"code": PackedStringArray(["%s: does not open as a sheet" % path]), "untrue": untrue, "rows": 0, "functions": PackedStringArray()}
	if sheet.external_source_path.is_empty():
		sheet.external_source_path = path
	var written: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	if written.strip_edges() != source.strip_edges():
		found.append("%s: not byte-exact" % path)
	var seen: Dictionary = {}
	var functions: PackedStringArray = PackedStringArray()
	# Set to anything: the words-are-the-code check runs over every verb and condition, not only the ids this
	# family of rows added. A measurement of the older rows, and not a check of the suite.
	var every_echo: bool = not OS.get_environment(ECHO_VARIABLE).is_empty()
	for reading: Variant in LINES.readings_of_sheet(sheet, path):
		drawn += 1
		var row: Resource = reading.resource
		var claimed: String = untrue_declaration(row, " ".join(reading.plain), path)
		if not claimed.is_empty():
			untrue.append(claimed)
		var echoed: String = echo_of(row, " ".join(reading.plain), every_echo)
		if not echoed.is_empty() and not seen.has(echoed):
			seen[echoed] = true
			found.append("%s:%d: %s (the row's words are its own code)" % [path, line_of(source, echoed), echoed.left(100)])
		# A function the canvas draws as a card holding its code. A function the canvas draws nothing of (the host
		# binding a behaviour writes from its host) is no card and is not named.
		if row is RawCodeRow and ((row as RawCodeRow).code.begins_with("func ") or (row as RawCodeRow).code.begins_with("static func ")):
			var function_code: String = (row as RawCodeRow).code.strip_edges()
			if not seen.has(function_code):
				seen[function_code] = true
				functions.append("%s:%d: %s" % [path, line_of(source, function_code), function_code.split("\n")[0].left(100)])
			continue
		if not (row is RawCodeRow) or reading.path != LINES.Path.VERBATIM:
			continue
		var code: String = (row as RawCodeRow).code.strip_edges()
		if code.is_empty() or code.begins_with("#") or seen.has(code):
			continue
		seen[code] = true
		found.append("%s:%d: %s" % [path, line_of(source, code), code.split("\n")[0].left(100)])
	return {"code": found, "untrue": untrue, "rows": drawn, "functions": functions}


## What a row states when it states a type's zero.
const ZEROES: PackedStringArray = ["0", "0, 0", "0, 0, 0", "\"\"", "false"]

## The values a declaration may be written with and still be one of those zeros.
const ZERO_SPELLINGS: PackedStringArray = ["0", "0.0", "\"\"", "false", "Vector2.ZERO", "Vector3.ZERO", "Vector2i.ZERO",
	"Vector3i.ZERO", "Vector2(0, 0)", "Vector2(0.0, 0.0)", "Vector3(0, 0, 0)", "Vector3(0.0, 0.0, 0.0)", "&\"\""]

## The rows that declare a local variable.
const LOCAL_DECLARATIONS: PackedStringArray = ["SetLocalVar", "SetLocalVarTyped", "SetLocalVarInferred",
	"SetLocalConst", "SetLocalConstTyped", "SetLocalConstInferred"]


## The name and the written value of a row that declares a local variable, {} for any other row: a Local
## Variable action of an event, or the local a function or a variable row declares.
static func declaration_of(row: Resource) -> Dictionary:
	if row is ACEAction and LOCAL_DECLARATIONS.has((row as ACEAction).ace_id):
		var params: Dictionary = (row as ACEAction).params
		return {"name": str(params.get("name", "")), "value": str(params.get("value", ""))}
	if row is LocalVariable:
		return {"name": (row as LocalVariable).name, "value": str((row as LocalVariable).default_value)}
	return {}


## `<path>: <name> is drawn <words> but the code says <value>` when a row draws a type's zero for a variable
## whose code is written with something else, else "".
static func untrue_declaration(row: Resource, words: String, path: String) -> String:
	var declared: Dictionary = declaration_of(row)
	if declared.is_empty():
		return ""
	words = words.strip_edges()
	# Only a row that reads `<type> <name> = <value>` states a value for the variable; a row that happens to hold
	# an equals sign somewhere in its words is another reading.
	if words.contains(" = ") and not words.substr(0, words.find(" = ")).ends_with(str(declared["name"])):
		return ""
	var stated: String = words.substr(words.find(" = ") + 3).strip_edges() if words.contains(" = ") else words
	var written: String = str(declared["value"]).strip_edges()
	# A value that branches (`a if b else ""`) is drawn as the pair of rows it is, the local holding the last arm
	# until a branch gives it another: that arm is a value the code holds.
	if written.contains(" if ") and written.contains(" else "):
		var last_arm: String = written.substr(written.rfind(" else ") + 6).rstrip(")").strip_edges()
		if last_arm == stated or (ZEROES.has(stated) and ZERO_SPELLINGS.has(last_arm)):
			return ""
	if ZEROES.has(stated) and not ZERO_SPELLINGS.has(written):
		return "%s: %s is drawn %s but the code says %s" % [path, str(declared["name"]), words, written]
	return ""


## The ace ids whose rows must read in words. A row of one of them whose words are its own source line is
## code in a row's clothes, and is named like any other.
const WORDED_IDS: PackedStringArray = ["KeepOnlyBits", "TurnBitsOn", "FlipBits", "ShiftBitsLeft", "ShiftBitsRight",
	"KeepRemainder", "RaiseToPower", "DeclareLocalVar", "DoNothing"]


## The code a drawn action or condition stands for when its words are that code, else "". With `every` the
## check runs over every ace id (a measurement); by default only over the ids this family of rows added.
static func echo_of(row: Resource, words: String, every: bool = false) -> String:
	var code: String = ""
	if row is ACEAction and (every or WORDED_IDS.has((row as ACEAction).ace_id)):
		code = EventSheetActionCodegen.generate_action(row as ACEAction)
	elif row is ACECondition and every:
		code = EventSheetConditionCodegen.generate_condition(row as ACECondition)
	if code.is_empty() or code.contains("\n") or is_comparison(code):
		return ""
	var spoken: String = " ".join(words.split(" ", false))
	var written: String = " ".join(code.split(" ", false))
	return code if spoken == written or spoken.ends_with(" " + written) else ""


## True when a line is one comparison (`score > best_score`). A comparison row keeps its symbol: it is short,
## exact and read the same way by everyone, so the repeat check does not count it. A line joined with `and` /
## `or` is not one comparison and is still asked.
static func is_comparison(code: String) -> bool:
	if code.contains(" and ") or code.contains(" or "):
		return false
	for symbol: String in [" == ", " != ", " <= ", " >= ", " < ", " > "]:
		if code.contains(symbol):
			return true
	return false


## The line of `source` a piece of code starts on (1 when it cannot be found, because a row is a
## reading and not always a verbatim slice).
static func line_of(source: String, code: String) -> int:
	var at: int = source.find(code.split("\n")[0])
	if at < 0:
		return 1
	return source.count("\n", 0, at) + 1


## The scripts every test of this family reads: the plugin's two folders, its tool scripts, every behaviour pack
## and every showcase.
const ROOTS: PackedStringArray = ["res://addons/eventforge", "res://addons/eventsheet", "res://tools",
	"res://eventsheet_addons", "res://demo/showcase"]

## The slice of the population a process reads, "k/n" (k from 0). The whole population takes minutes a file's
## worth of reading, so CI hands each slice to a process of its own; with nothing set a handful of scripts
## from each folder is read, so the test stays quick on a developer's machine.
const SLICE_VARIABLE: String = "EVENTFORGE_CODE_ROWS_SLICE"

## How many scripts of each folder the quick pass reads.
const QUICK_PER_ROOT: int = 2


## The scripts of slice `slice` ("k/n"), or the quick pass when `slice` is empty. Scripts are dealt out largest
## first, each to the slice holding the least so far, so the slices take about the same time and every process
## computes the same deal from the same files.
static func population(slice: String) -> PackedStringArray:
	var picked: PackedStringArray = PackedStringArray()
	if slice.strip_edges().is_empty():
		for root: String in ROOTS:
			picked.append_array(LINES.scripts_under(root).slice(0, QUICK_PER_ROOT))
		return picked
	var parts: PackedStringArray = slice.split("/")
	var which: int = int(parts[0])
	var count: int = maxi(int(parts[1]) if parts.size() > 1 else 1, 1)
	var sized: Array = []
	for root: String in ROOTS:
		for path: String in LINES.scripts_under(root):
			var handle: FileAccess = FileAccess.open(path, FileAccess.READ)
			sized.append([handle.get_length() if handle != null else 0, path])
	sized.sort_custom(func(left: Array, right: Array) -> bool:
		return int(left[0]) > int(right[0]) or (int(left[0]) == int(right[0]) and str(left[1]) < str(right[1])))
	var loads: PackedInt64Array = PackedInt64Array()
	loads.resize(count)
	for entry: Array in sized:
		var lightest: int = 0
		for index: int in range(1, count):
			if loads[index] < loads[lightest]:
				lightest = index
		loads[lightest] += int(entry[0]) + 2000
		if lightest == which:
			picked.append(str(entry[1]))
	picked.sort()
	return picked


## A guide block as the script it stands for. A block that is a whole script (it names its `extends`) is
## taken as it is; one that is only definitions (functions, variables, constants, signals) gets a class
## to live in; one that is statements is the body of a tool's `_run`, the place the guides mean them to go.
static func as_script(block: String) -> String:
	var definition_starts: PackedStringArray = ["func ", "static func ", "var ", "const ", "signal ", "enum ", "class ",
		"@export", "@onready", "@tool", "@icon", "class_name ", "extends ", "static var ", "@rpc", "@warning_ignore"]
	var statements: bool = false
	for line: String in block.split("\n"):
		if line.is_empty() or line.begins_with(" ") or line.begins_with("\t") or line.begins_with("#") or line.begins_with(")") or line.begins_with("]") or line.begins_with("}"):
			continue
		var is_definition: bool = false
		for start: String in definition_starts:
			if line.begins_with(start):
				is_definition = true
				break
		if not is_definition:
			statements = true
			break
	if block.contains("\nextends ") or block.begins_with("extends ") or block.contains("\n@tool\nextends "):
		return block
	if not statements:
		return "extends Node\n\n\n" + block
	var body: String = ""
	for line: String in block.strip_edges().split("\n"):
		body += "\t" + line + "\n" if not line.is_empty() else "\n"
	return "@tool\nextends EditorScript\n\n\nfunc _run() -> void:\n" + body


## The `gdscript` blocks of a guide, each as a source text, in order.
static func guide_blocks(guide_path: String) -> PackedStringArray:
	var blocks: PackedStringArray = PackedStringArray()
	var inside: bool = false
	var current: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string(guide_path).split("\n"):
		if not inside and line.strip_edges() == "```gdscript":
			inside = true
			current = PackedStringArray()
		elif inside and line.strip_edges() == "```":
			inside = false
			blocks.append("\n".join(current) + "\n")
		elif inside:
			current.append(line)
	return blocks
