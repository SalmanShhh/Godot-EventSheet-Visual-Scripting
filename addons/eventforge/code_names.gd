# Godot EventSheets - which words of a piece of GDScript are one class, one member of a class or one
# parameter, and the rename that rewrites exactly those.
#
# A name in code is not a word in a text. `$Player/Sprite` and `%Player` name nodes, `"Player"` is a
# text, `{Player = 1}` is a key, `body.health` is whatever body has. So the code is read first (texts,
# comments and node paths blanked, every offset kept) and each word is then asked what stands before it.
# The same reading serves a script file and one value of a row, so an open sheet and a file on disk
# answer alike. One object holds one rename: what it changed and what it left are counted as it goes.
# Loaded by path, so nothing that never renames compiles it.
@tool
extends RefCounted

## A class: types, `Player.new()`, `is Player`. Never a member after a dot.
const CLASS := 0
## A variable or function of the open script: bare, on self, or on a value typed as this class.
const MEMBER := 1
## A parameter or a variable of one event: only the bare name.
const LOCAL := 2

const _TEXT := "(?:\"\"\"(?:[^\"\\\\]|\\\\[\\s\\S]|\"(?!\"\"))*+(?:\"\"\"|\\z)|'''(?:[^'\\\\]|\\\\[\\s\\S]|'(?!''))*+(?:'''|\\z)" \
	+ "|\"(?:[^\"\\\\]|\\\\[\\s\\S])*+\"|'(?:[^'\\\\]|\\\\[\\s\\S])*+'|[\"'][^\\n]*)"
const _STEP := "(?:%%?(?:%s|\\.\\.?|\\w+))" % _TEXT
const _PATH_REST := "(?:[ \\t]*/[ \\t]*%s)*" % _STEP
const _TOKENS := "(?<note>#[^\\n]*)|(?<text>%s)|(?<path>\\$/?%s%s)|(?<unique>%%(?:%s|[^\\W\\d]\\w*)%s)" % [
	_TEXT, _STEP, _PATH_REST, _TEXT, _PATH_REST]
## The marks a text and a node path leave in the blanked code.
const _TEXT_MARK := "\u0001"
const _PATH_MARK := "\u0002"
## Words a value can follow, so a `%` after one of them starts a node name.
const _BEFORE_VALUE := ["return", "in", "and", "or", "not", "if", "elif", "while", "await", "is", "as", "else", "match", "when", "assert"]
## Calls whose first text names a member of the object they are called on.
const _NAMES_OWN := ["call", "call_deferred", "callv", "has_method", "rpc", "rpc_id", "set", "get", "set_deferred"]
## Calls that take a member's name as text somewhere: what is not certainly this one is counted as left.
const _NAMES_ANY := ["call", "call_deferred", "callv", "has_method", "rpc", "rpc_id", "set", "get", "set_deferred",
	"Callable", "create", "connect", "disconnect", "is_connected", "emit_signal", "call_group", "call_group_flags",
	"propagate_call", "tween_property", "add_do_method", "add_undo_method", "add_do_property", "add_undo_property",
	"set_indexed", "get_indexed", "set_group", "set_group_flags"]
const _BARE_SUPER := "(?<![\\w.])super(?=[ \\t]*\\()"
const _TEXT_TYPES := ["String", "StringName", "NodePath"]
## What a variable's attributes hold that is words for a person, never a name of the script.
const _WORDS := ["tooltip", "category", "group", "group_prefix", "subgroup", "label", "action_label", "suffix", "description"]

## The lines a condition with a memory writes around its test: `__held += delta`.
const _CONDITION_LINES := ["codegen_prelude", "codegen_on_true", "codegen_on_exit"]
const _LIFTER_PATH := "res://addons/eventforge/importer/ace_lifter.gd"

static var _tokens: RegEx = null
## What an opened file's own lines for an event are kept under.
const _FILE_LINES: Array[StringName] = [&"__source_trigger_header", &"__source_connect_line", &"__source_lambda_connect",
	&"__source_lambda_in_place"]
static var _slots: RegEx = null

var old_name: String = ""
var new_name: String = ""
var kind: int = MEMBER
## The class the member belongs to, "" when the script has no name.
var class_word: String = ""
## False when the code read is another script that is not one of this class: a bare name is not ours then.
var own: bool = true
## True rewrites the words inside texts too.
var in_texts: bool = false
## False leaves the words of comments alone.
var in_notes: bool = true
var count: int = 0
var left: int = 0
## How many bare `super(...)` calls were given the name they run.
var supers: int = 0
## How many blocks of code were rewritten.
var in_blocks: int = 0
## Where the code being read stands: what is declared around it. `_scopes` covers a whole text.
var _scope: Dictionary = {}
var _scopes: Array[Dictionary] = []
## The classes whose bare names are this class's: itself, and those written inside the file that extend it.
var _ours: PackedStringArray = PackedStringArray()
var _map: Dictionary = {}
## What a row that names no object acts on: the parent in a behaviour, the node of a "With node" event. "" is this object.
var _host: String = ""
var _node: String = ""
## The same node for each event that stands in such an event, by instance id.
var _nodes: Dictionary = {}
## The lines lines_apart() listed for rows that say the name in no value of theirs.
var own_lines: Dictionary = {}
## What the sheet read by look() compiles to.
var echo: Dictionary = {}
var _word: RegEx = null
var _said: RegEx = null


## A pattern in which a word is a whole GDScript name: the letters of every language count as letters.
static func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)" + pattern)


static func of(rename_kind: int, from: String, to: String, of_class: String = "") -> RefCounted:
	var made: RefCounted = new()
	made.kind = rename_kind
	made.old_name = from
	made.new_name = to
	made.class_word = of_class
	made._word = _re("\\b%s\\b" % from)
	made._said = _re("(?<![\\w.$%%/])%s\\b" % from)
	return made


## The code with its texts, comments and node paths blanked, every other character where it was:
## {"plain", "texts": [Vector2i(start, end)], "notes": the same for comments}.
static func read(code: String) -> Dictionary:
	if _tokens == null:
		_tokens = _re(_TOKENS)
	var plain: PackedStringArray = PackedStringArray()
	var texts: Array[Vector2i] = []
	var notes: Array[Vector2i] = []
	var from: int = 0
	var at: int = 0
	while true:
		var found: RegExMatch = _tokens.search(code, at)
		if found == null:
			break
		var start: int = found.get_start()
		var end: int = found.get_end()
		if not found.get_string("unique").is_empty() and _follows_value(code, start):
			at = start + 1  # `total % amount`: a remainder
			continue
		plain.append(code.substr(from, start - from))
		if not found.get_string("note").is_empty():
			notes.append(Vector2i(start, end))
			plain.append(" ".repeat(end - start))
		elif not found.get_string("text").is_empty():
			texts.append(Vector2i(start, end))
			plain.append(_TEXT_MARK.repeat(end - start))
		else:
			plain.append(_PATH_MARK.repeat(end - start))
		from = end
		at = end
	plain.append(code.substr(from))
	return {"plain": "".join(plain), "texts": texts, "notes": notes}


## True when what stands before `at` is a value, which makes a `%` there the remainder of a division.
static func _follows_value(code: String, at: int) -> bool:
	var index: int = at - 1
	while index >= 0 and (code[index] == " " or code[index] == "\t"):
		index -= 1
	if index < 0:
		return false
	if code[index] in [")", "]", "}", "\"", "'"]:
		return true
	return _is_word(code[index]) and not _BEFORE_VALUE.has(_word_ending_at(code, index))


static func _is_word(character: String) -> bool:
	return character == "_" or character.is_valid_int() or character.to_upper() != character.to_lower() \
		or character.unicode_at(0) > 127


static func _word_ending_at(plain: String, index: int) -> String:
	var start: int = index
	while start >= 0 and _is_word(plain[start]):
		start -= 1
	return plain.substr(start + 1, index - start)


## The last character before `at` that is not a space, a line break or a `\` at a line's end, or -1.
static func _before(plain: String, at: int) -> int:
	var index: int = at - 1
	while index >= 0 and plain[index] in [" ", "\t", "\n", "\r", "\\"]:
		index -= 1
	return index


## The bracket `at` stands in, or -1.
static func _open_bracket(plain: String, at: int) -> int:
	var depth: int = 0
	for index: int in range(at - 1, -1, -1):
		var character: String = plain[index]
		if character in [")", "]", "}"]:
			depth += 1
		elif character in ["(", "[", "{"]:
			if depth == 0:
				return index
			depth -= 1
	return -1


static func _closing(plain: String, open: int) -> int:
	var depth: int = 0
	for index: int in range(open, plain.length()):
		if plain[index] in ["(", "[", "{"]:
			depth += 1
		elif plain[index] in [")", "]", "}"]:
			depth -= 1
			if depth == 0:
				return index
	return plain.length()


## The parameters written between two offsets of blanked code, a comma inside a default's own brackets being
## part of that default: {"name", "type", "at": where the name stands, "value_at": where its default starts, or
## -1, "end": where it ends}. A parameter is known from its "end" on, which is how GDScript reads the head.
static func parameters(plain: String, from: int, to: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var head: RegEx = _re("\\G[\\s.]*(\\w+)\\s*(?::\\s*([\\w.]+(?:\\[[^\\n=]*\\])?))?[^=]*(=)?")
	while from < to:
		var end: int = from
		var depth: int = 0
		while end < to and (depth > 0 or plain[end] != ","):
			depth += 1 if plain[end] in ["(", "[", "{"] else -1 if plain[end] in [")", "]", "}"] else 0
			end += 1
		var said: RegExMatch = head.search(plain, from, end)
		if said != null:
			found.append({"name": said.get_string(1), "type": said.get_string(2), "at": said.get_start(1),
				"value_at": said.get_end(3), "end": end})
		from = end + 1
	return found


# -- what a script declares ------------------------------------------------------------------------


## Reads what a whole script declares, so the words of its functions are read against it. Call before
## text() on a file, or before sheet() with what the sheet compiles to.
func read_script(code: String) -> void:
	var plain: String = str(read(code)["plain"])
	_ours = PackedStringArray([class_word]) if not class_word.is_empty() else PackedStringArray()
	var top: Dictionary = {"start": 0, "end": plain.length(), "declares": "", "param": false, "mine": {}}
	_members(top, plain, "")
	top["shared"] = top["lends"]
	top["unknown"] = not bool(top["owns"])
	_scopes.clear()
	_scopes.append(top)
	_scopes.append_array(_blocks(plain, top))
	_scope = top


## What the lines at `indent` declare for a script or a class: "owns" when one of them is the name, and
## "lends" when a class written inside can say it too (a constant, an enum, a class).
func _members(scope: Dictionary, plain: String, indent: String) -> void:
	scope["owns"] = false
	scope["lends"] = false
	for found: RegExMatch in _re("(?m)^%s(?:@\\w+(?:\\([^\\n]*?\\))?[ \\t]+)*(?:static[ \\t]+)?(var|const|func|signal|class|enum)[ \\t]+([^\\n]*)" % indent).search_all(plain):
		var word: String = found.get_string(1)
		var rest: String = found.get_string(2)
		if word in ["var", "const"]:
			_declare(scope, "%s %s" % [word, rest])
		if _re("^%s\\b" % old_name).search(rest) == null:
			continue
		scope["owns"] = true
		scope["lends"] = word in ["const", "class", "enum"]
		if not word in ["var", "const"]:
			scope["declares"] = "type" if word in ["class", "enum"] else "value"
	for found: RegExMatch in _re("(?m)^%senum\\s*\\{([^}]*)\\}" % indent).search_all(plain):
		if _re("(?:^|,)\\s*%s\\b" % old_name).search(found.get_string(1)) != null:
			scope["declares"] = "value"
			scope["owns"] = true
			scope["lends"] = true


## The functions of a script and the classes written inside it with theirs, in the order they start.
## Each is {"name", "start", "end", "around": what it stands in, "declares", "param", "mine"}, and one with a
## parameter of the name also "head": what _at() reads its own line by. A class also
## says "foreign": a bare name in it is its own, never this script's, save one the script lends ("shared").
func _blocks(plain: String, around: Dictionary) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	_find_ours(plain)
	var starts: RegEx = _re("(?m)^([ \\t]*)[^\\s\\)\\]\\}]")
	for found: RegExMatch in _re("(?m)^([ \\t]*)(?:@\\w+(?:\\([^\\n]*?\\))?[ \\t]*)*(?:static[ \\t]+)?(?:func[ \\t]+(\\w+)[ \\t]*\\(|class[ \\t]+(\\w+)([^\\n]*))").search_all(plain):
		var parent: Dictionary = around
		for index: int in range(blocks.size() - 1, -1, -1):
			if found.get_start() < int(blocks[index]["end"]):
				parent = blocks[index]
				break
		if not is_same(parent, around) and not parent.has("base"):
			continue
		var is_class: bool = not found.get_string(3).is_empty()
		var close: int = found.get_end() if is_class else _closing(plain, found.get_end() - 1)
		var end: int = plain.length()
		var line: int = plain.find("\n", close)
		while line >= 0:
			var next: RegExMatch = starts.search(plain, line + 1)
			if next == null:
				break
			if next.get_string(1).length() <= found.get_string(1).length():
				end = next.get_start()
				break
			line = plain.find("\n", next.get_end())
		var block: Dictionary = {"name": found.get_string(2) + found.get_string(3), "start": found.get_start(), "end": end,
			"around": parent, "declares": parent.get("declares", ""), "param": false, "mine": {}}
		if is_class:
			_read_class(block, found.get_string(4), plain.substr(close, end - close), starts)
		else:
			for key: String in ["foreign", "shared", "unknown", "fields"]:
				if parent.has(key):
					block[key] = parent[key]
			_declare(block, plain.substr(found.get_start(), end - found.get_start()))
			block["mine"] = (parent.get("mine", {}) as Dictionary).merged(block["mine"], true)
			for parameter: Dictionary in parameters(plain, found.get_end(), close):
				if parameter["name"] == old_name:
					block["head"] = {"before": block.duplicate().merged({"declares": parent.get("declares", "")}, true),
						"name_at": parameter["at"], "known_from": parameter["end"]}
					block["param"] = true
					break
		blocks.append(block)
	return blocks


## Adds the classes written in this code that extend this one, in whatever order they stand.
func _find_ours(plain: String) -> void:
	if _ours.is_empty() or not plain.contains("class "):
		return
	var heads: Array[RegExMatch] = _re("(?m)^[ \\t]*class[ \\t]+(\\w+)[ \\t]+extends[ \\t]+([\\w.]+)").search_all(plain)
	var grew: bool = true
	while grew:
		grew = false
		for head: RegExMatch in heads:
			if _ours.has(head.get_string(2)) and not _ours.has(head.get_string(1)):
				_ours.append(head.get_string(1))
				grew = true


func _read_class(block: Dictionary, header: String, body: String, starts: RegEx) -> void:
	var around: Dictionary = block["around"]
	var first: RegExMatch = starts.search(body, body.find("\n") + 1)
	var indent: String = first.get_string(1) if first != null else "\t"
	_members(block, body, indent)
	var base: RegExMatch = _re("^[ \\t]*extends[ \\t]+([\\w.]+)").search(header)
	if base == null:
		base = _re("(?m)^%sextends[ \\t]+([\\w.]+)" % indent).search(body)
	block["base"] = base.get_string(1) if base != null else ""
	block["foreign"] = not _ours.has(str(block["base"]))
	if not bool(block["foreign"]):
		_ours.append(str(block["name"]))
	block["shared"] = bool(around.get("shared", false)) and not bool(block["owns"])
	block["unknown"] = bool(around.get("unknown", false)) and not bool(block["owns"])
	block["fields"] = block["mine"]


## True where a bare name is not this script's: inside a class written in the file that does not extend it.
func _is_foreign() -> bool:
	return kind == MEMBER and bool(_scope.get("foreign", false)) and not bool(_scope.get("shared", false))


## What a piece of code declares around its own lines, when it holds whole functions or classes.
func _pieces(plain: String) -> Array[Dictionary]:
	if kind == LOCAL or _re("(?m)^[ \\t]*(?:static[ \\t]+)?(?:func|class)[ \\t]+\\w").search(plain) == null:
		return []
	var around: Dictionary = _scope
	var first: RegExMatch = _re("(?m)^(?:static[ \\t]+)?(?:func|class)[ \\t]+(\\w+)").search(plain)
	if first != null and _scope.has("around") and str(_scope["name"]) == first.get_string(1):
		around = _scope["around"]
	var blocks: Array[Dictionary] = _blocks(plain, around)
	blocks.push_front(around)
	return blocks


## Adds the variables, constants, loop variables and parameters one stretch of code declares: whether
## each is typed as the class, and whether one of them wears the name being renamed.
func _declare(scope: Dictionary, plain: String) -> void:
	var mine: Dictionary = scope["mine"]
	var value_is_mine: RegEx = _re("^%s\\s*\\.\\s*new\\s*\\([^()\\n]*\\)\\s*$|\\bas\\s+%s\\s*$" % [class_word, class_word]) \
		if not class_word.is_empty() else null
	var declared: Array[Array] = []
	for found: RegExMatch in _re("\\b(var|const)[ \\t]+(\\w+)[ \\t]*(?::[ \\t]*([\\w.]+(?:\\[[^\\n=]*\\])?))?[ \\t]*(:?=[ \\t]*([^\\n;]*))?").search_all(plain):
		var typed: String = found.get_string(3)
		var is_mine: bool = typed == class_word if not typed.is_empty() \
			else found.get_string(4).begins_with(":") and value_is_mine != null and value_is_mine.search(found.get_string(5)) != null
		declared.append([found.get_string(2), is_mine, found.get_string(1) == "const"])
	for found: RegExMatch in _re("\\bfor[ \\t]+(\\w+)[ \\t]*(?::[ \\t]*([\\w.]+(?:\\[[^\\n]*?\\])?))?[ \\t]+in\\b").search_all(plain):
		declared.append([found.get_string(1), found.get_string(2) == class_word, false])
	for found: RegExMatch in _re("\\bfunc\\b[ \\t]*\\w*[ \\t]*\\(").search_all(plain):
		for parameter: Dictionary in parameters(plain, found.get_end(), _closing(plain, found.get_end() - 1)):
			declared.append([parameter["name"], parameter["type"] == class_word, false])
	for entry: Array in declared:
		var name: String = str(entry[0])
		mine[name] = bool(entry[1]) and not class_word.is_empty() and bool(mine.get(name, true))
		if name == old_name:
			scope["declares"] = "type" if bool(entry[2]) else "value"


## True when the script read declares the name itself.
func declares_it() -> bool:
	return not _scopes.is_empty() and not str(_scopes[0]["declares"]).is_empty()


func _scope_at(offset: int) -> Dictionary:
	return _innermost(_scopes, offset)


static func _innermost(blocks: Array[Dictionary], offset: int) -> Dictionary:
	for index: int in range(blocks.size() - 1, 0, -1):
		if offset >= int(blocks[index]["start"]) and offset < int(blocks[index]["end"]):
			return blocks[index]
	return blocks[0] if not blocks.is_empty() else {}


## The scope a word at `offset` is read in. A default is read before its own parameter and the ones after it
## are there, so in `func hit(amount = health, health = 1)` the first `health` is the script's.
static func _at(blocks: Array[Dictionary], offset: int) -> Dictionary:
	var scope: Dictionary = _innermost(blocks, offset)
	var head: Dictionary = scope.get("head", {})
	if head.is_empty() or offset == int(head["name_at"]) or offset >= int(head["known_from"]):
		return scope
	return head["before"]


# -- which words are the name ----------------------------------------------------------------------


## Where `code` says the name as what is renamed, and where it says it as something else:
## {"mine": offsets, "left": offsets, "left_texts": the same for a name in quotes}. `whole` reads each function against its own declarations.
func uses(code: String, whole: bool = false, in_pieces: bool = true) -> Dictionary:
	var mine: PackedInt32Array = PackedInt32Array()
	var others: PackedInt32Array = PackedInt32Array()
	var quoted: PackedInt32Array = PackedInt32Array()
	if _word.search(code) == null:
		return {"mine": mine, "left": others, "left_texts": quoted}
	var parts: Dictionary = read(code)
	var plain: String = parts["plain"]
	var stands: Dictionary = _scope
	var blocks: Array[Dictionary] = []
	if whole:
		blocks = _scopes
	elif in_pieces:
		blocks = _pieces(plain)
	for found: RegExMatch in _word.search_all(plain):
		var at: int = found.get_start()
		if not blocks.is_empty():
			_scope = _at(blocks, at)
		match _reads_as(plain, at):
			1: mine.append(at)
			2: others.append(at)
	for note: Vector2i in (parts["notes"] if in_notes else []):
		if not blocks.is_empty():
			_scope = _at(blocks, note.x)
		if _is_foreign():
			continue
		if code.substr(note.x, note.y - note.x).lstrip("# ").begins_with("@"):
			continue  # a mark the editor reads back, not words
		for found: RegExMatch in _said.search_all(code.substr(note.x, note.y - note.x)):
			mine.append(note.x + found.get_start())
	for text: Vector2i in parts["texts"]:
		if not blocks.is_empty():
			_scope = _at(blocks, text.x)
		if in_texts:
			if _is_foreign():
				continue
			for found: RegExMatch in _said.search_all(code.substr(text.x, text.y - text.x)):
				mine.append(text.x + found.get_start())
		elif kind == MEMBER and code.substr(text.x + 1, text.y - text.x - 2) == old_name:
			match _text_reads_as(plain, text.x):
				1: mine.append(text.x + 1)
				2: quoted.append(text.x + 1)
	mine.sort()
	_scope = stands
	return {"mine": mine, "left": others, "left_texts": quoted}


## 1 the name being renamed, 2 the same word on something else, 0 no use of it at all.
func _reads_as(plain: String, at: int) -> int:
	var before: int = _before(plain, at)
	var last: String = plain[before] if before >= 0 else ""
	if last == "." and (before == 0 or plain[before - 1] != "."):
		if kind != MEMBER:
			return 0
		if _is_foreign() and _word_ending_at(plain, _before(plain, before)) == "self":
			return 0
		return 1 if _is_this_object(plain, before) else 2
	if (last == "{" or last == ",") and _is_key(plain, at, before):
		return 0
	if kind == LOCAL:
		return 1
	if kind == MEMBER:
		if _is_foreign():
			return 2 if bool(_scope.get("unknown", false)) else 0
		return 1 if own and not bool(_scope.get("param", false)) else 2 if not own else 0
	var word: String = _word_ending_at(plain, before) if before >= 0 and _is_word(last) else ""
	if word in ["var", "const", "func", "signal", "class", "enum", "for"]:
		return 0
	match str(_scope.get("declares", "")):
		"type":
			return 0
		"value":
			if word in ["is", "as", "extends"] or (word == "not" and _word_ending_at(plain, _before(plain, before - 2)) == "is"):
				return 1
			if last == ">" and before > 0 and plain[before - 1] == "-":
				return 1
			if last == ":":
				if plain.substr(before, at - before).contains("\n"):
					return 0  # the first word of a block, not a type
				var open: int = _open_bracket(plain, at)
				return 1 if open < 0 or plain[open] != "{" else 0
			if last == "[" or last == ",":
				var bracket: int = _open_bracket(plain, at)
				return 1 if bracket > 0 and plain[bracket] == "[" and _word_ending_at(plain, bracket - 1) in ["Array", "Dictionary"] else 0
			return 0
	return 1


## `{name = 1}` and a value an enum declares: the word is a key there, not the name.
static func _is_key(plain: String, at: int, before: int) -> bool:
	var open: int = before if plain[before] == "{" else _open_bracket(plain, at)
	if open < 0 or plain[open] != "{":
		return false
	var after: RegExMatch = _re("\\G\\w+\\s*=(?!=)").search(plain, at)
	return after != null or _re("\\benum\\b\\s*\\w*\\s*$").search(plain.substr(maxi(open - 80, 0), mini(open, 80))) != null


## Whether what stands before the dot at `dot` is this object, or a value typed as its class.
func _is_this_object(plain: String, dot: int) -> bool:
	var end: int = _before(plain, dot)
	if end < 0:
		return false
	var mine: Dictionary = _scope.get("mine", {})
	if plain[end] == ")":
		var open: int = _open_bracket(plain, end)
		if class_word.is_empty() or open < 0:
			return false
		if _re("\\bas\\s+%s\\s*$" % class_word).search(plain.substr(open + 1, end - open - 1)) != null:
			return true
		return _re("(?<![\\w.])%s\\s*\\.\\s*new\\s*$" % class_word).search(plain.substr(0, open)) != null
	if not _is_word(plain[end]):
		return false
	var name: String = _word_ending_at(plain, end)
	var further: int = _before(plain, end - name.length() + 1)
	if further >= 0 and plain[further] == ".":
		# `self.friend.name`, and nothing deeper.
		var fields: Dictionary = _scope.get("fields", _scopes[0]["mine"] if not _scopes.is_empty() else {})
		return own and bool(fields.get(name, false)) \
			and _word_ending_at(plain, _before(plain, further)) == "self"
	if name == "self":
		return own and not bool(_scope.get("foreign", false))
	return bool(mine.get(name, name == class_word and not class_word.is_empty()))


## The same question for a text that is exactly the name: `call_deferred("name")`, `Callable(self, "name")`.
func _text_reads_as(plain: String, at: int) -> int:
	var start: int = at - 1 if at > 0 and plain[at - 1] in ["&", "^"] else at
	var open: int = _open_bracket(plain, start)
	if open <= 0 or plain[open] != "(":
		return 0
	var end: int = _before(plain, open)
	var callee: String = _word_ending_at(plain, end) if end >= 0 else ""
	if not _NAMES_ANY.has(callee):
		return 0
	var given: String = plain.substr(open + 1, start - open - 1).strip_edges()
	var dot: int = _before(plain, end - callee.length() + 1)
	var on_something: bool = dot >= 0 and plain[dot] == "."
	if callee in _NAMES_OWN and given.is_empty():
		if on_something:
			return 1 if _is_this_object(plain, dot) else 2
		return 1 if own and not bool(_scope.get("foreign", false)) else 2
	if callee in ["Callable", "create", "tween_property"] and given.ends_with(",") and given.count(",") == 1:
		return 1 if _is_this_object(given.trim_suffix(",") + ".", given.length() - 1) else 2
	return 2


## Every place the word stands in the code, whatever it means there.
func named_at(code: String) -> Array:
	return _word.search_all(str(read(code)["plain"])).map(func(found: RegExMatch) -> int: return found.get_start())


## What the code says at `at`, with what it is said on: `player.speed`, or the word in its quotes.
func said_at(code: String, at: int) -> String:
	var start: int = at
	while start > 0 and (_is_word(code[start - 1]) or code[start - 1] in [".", "$", "%", "/"]):
		start -= 1
	if start < at and code[start] == ".":
		return code.substr(code.rfind("\n", at) + 1).get_slice("\n", 0).strip_edges()  # on the answer of a call
	if start > 0 and code[start - 1] in ["\"", "'"]:
		return "\"%s\"" % code.substr(start, at + old_name.length() - start)
	return code.substr(start, at + old_name.length() - start)


# -- rewriting ------------------------------------------------------------------------------------


## `code` with the name rewritten where it is the name. `whole` for a whole script, after read_script().
func text(code: String, whole: bool = false) -> String:
	return value("", code, whole)


## The same for a value that stands behind `lead` in the code, which says what it is there. `in_pieces` when
## the two together are the head of a function.
func value(lead: String, code: String, whole: bool = false, in_pieces: bool = lead.is_empty()) -> String:
	if code.is_empty():
		return code
	if _word.search(code) == null:
		return _with_named_super(code)
	var found: Dictionary = uses(lead + code, whole, in_pieces)
	left += (found["left"] as PackedInt32Array).size() + (found["left_texts"] as PackedInt32Array).size()
	return _with_named_super(_written(code, found["mine"], lead.length()))


## Inside the function being renamed a bare `super(...)` runs the parent's function of the same name, so
## it is given that name: `super.take_damage(...)`.
func _with_named_super(code: String) -> String:
	if kind != MEMBER or not code.contains("super"):
		return code
	var plain: String = str(read(code)["plain"])
	var found: Array[RegExMatch] = _re(_BARE_SUPER).search_all(plain)
	if found.is_empty():
		return code
	var blocks: Array[Dictionary] = _pieces(plain)
	var out: String = code
	for index: int in range(found.size() - 1, -1, -1):
		var scope: Dictionary = _scope if blocks.is_empty() else _innermost(blocks, found[index].get_start())
		if _runs_parent_of_old_name(scope):
			out = out.insert(found[index].get_end(), "." + old_name)
			supers += 1
	return out


## True in the script's own function of the old name. A class written inside the file that extends this one
## is renamed with it, so its `super(...)` stays right.
func _runs_parent_of_old_name(scope: Dictionary) -> bool:
	return str(scope.get("name", "")) in [old_name, new_name] and not scope.has("base") \
		and not (scope.get("around", {}) as Dictionary).has("base")


func _written(code: String, offsets: PackedInt32Array, shift: int) -> String:
	var out: String = code
	for index: int in range(offsets.size() - 1, -1, -1):
		var at: int = offsets[index] - shift
		if at < 0 or at >= code.length():
			continue
		count += 1
		out = out.substr(0, at) + new_name + out.substr(at + old_name.length())
	return out


## A comment or a description: words, so the name changes and a node path or a member keeps its own.
func words(said: String) -> String:
	if not in_notes or _is_foreign():
		return said
	var offsets: PackedInt32Array = PackedInt32Array()
	for found: RegExMatch in _said.search_all(said):
		offsets.append(found.get_start())
	return _written(said, offsets, 0)


## Reads what a sheet compiles to, so each of its rows is read where its lines stand.
func look(target: EventSheetResource) -> void:
	stand_in(target)
	echo = EventSheetCompiler.echo(target)
	var output: String = str(echo.get("output", ""))
	read_script(output)
	var starts: PackedInt32Array = PackedInt32Array([0])
	var break_at: int = output.find("\n")
	while break_at >= 0:
		starts.append(break_at + 1)
		break_at = output.find("\n", break_at + 1)
	for entry: Variant in echo.get("source_map", []):
		var line: int = int((entry as Dictionary).get("start", 1)) - 1
		if line >= 0 and line < starts.size():
			_map[str((entry as Dictionary).get("uid", ""))] = _scope_at(starts[line])


## Reads the rows that follow as rows of this sheet: what they act on when they name no object.
func stand_in(target: EventSheetResource) -> void:
	_host = "host" if target.behavior_mode else ""
	_nodes.clear()
	_note_nodes(target.events, "")
	for entry: Variant in target.functions:
		if entry is EventFunction:
			_note_nodes((entry as EventFunction).events + (entry as EventFunction).rows, "")


func _note_nodes(entries: Array, node: String) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			_note_nodes((entry as EventGroup).events + (entry as EventGroup).rows, node)
		elif entry is EventRow:
			var own_node: String = (entry as EventRow).with_node_target.strip_edges()
			var here: String = own_node if not own_node.is_empty() else node
			if not here.is_empty():
				_nodes[(entry as EventRow).get_instance_id()] = here
			_note_nodes((entry as EventRow).sub_events, here)


## Reads what follows as code of this row.
func at_row(row: Resource) -> void:
	_node = str(_nodes.get(row.get_instance_id(), "")) if row != null else ""
	_scope = _map.get(str(row.get_instance_id()), _scopes[0] if not _scopes.is_empty() else {}) if row != null else {}


## Every place the name is written in one sheet. The declaration goes with it, except that of a class,
## whose line the caller writes.
func sheet(target: EventSheetResource) -> int:
	if target == null:
		return 0
	look(target)
	var top: Dictionary = _scope
	if kind == MEMBER and target.variables.has(old_name):
		var rebuilt: Dictionary = {}
		for key: Variant in target.variables:
			rebuilt[new_name if str(key) == old_name else key] = target.variables[key]
		target.variables = rebuilt
		count += 1
	for key: Variant in target.variables:
		if target.variables[key] is Dictionary:
			_described(target.variables[key])
	for entry: Variant in target.functions:
		if entry is EventFunction:
			_scope = _function_scope(entry as EventFunction, top)
			_function(entry as EventFunction)
	_scope = top
	if kind == CLASS and target.host_class == old_name:
		target.host_class = new_name
		count += 1
	rows(target.events)
	return count


func _function_scope(function: EventFunction, top: Dictionary) -> Dictionary:
	for scope: Dictionary in _scopes:
		if str(scope.get("name", "")) == function.function_name and is_same(scope.get("around"), top) and not scope.has("base"):
			return scope
	# The function as its own line says it: its parameters are what it declares.
	var made: Dictionary = {"name": function.function_name, "around": top, "declares": top.get("declares", ""), "param": false,
		"mine": (top.get("mine", {}) as Dictionary).duplicate()}
	for key: String in ["foreign", "shared", "unknown", "fields"]:
		if top.has(key):
			made[key] = top[key]
	for parameter: ACEParam in function.params:
		if parameter == null:
			continue
		(made["mine"] as Dictionary)[parameter.id] = parameter.type_name == class_word and not class_word.is_empty()
		if parameter.id == old_name and not bool(made["param"]):
			made["head"] = {"before": made.duplicate(), "name_at": -1, "known_from": 0}
			made["param"] = true
			made["declares"] = "value"
	return made


func _function(function: EventFunction) -> void:
	if kind == MEMBER and function.function_name == old_name and not bool(_scope.get("foreign", false)):
		function.function_name = new_name
		count += 1
	if kind == CLASS:
		function.return_type_name = value("func _() -> ", function.return_type_name)
	var body: Dictionary = _scope
	_scope = (body.get("head", {}) as Dictionary).get("before", body)
	for parameter: ACEParam in function.params:
		if parameter != null:
			if kind == CLASS:
				parameter.type_name = value("var _: ", parameter.type_name)
			_default(parameter)
			if _name_of(parameter) == old_name:
				_scope = body
	_scope = body
	rows(function.events if not function.events.is_empty() else function.rows)


## The defaults of the parameters after the one renamed, which is what may say it. It may already wear its new name.
func later_defaults(parameters_of: Array[ACEParam]) -> void:
	var known: bool = false
	for parameter: ACEParam in parameters_of:
		if parameter == null:
			continue
		if known:
			_default(parameter)
		known = known or _name_of(parameter) in [old_name, new_name]


## A default written `a := 3` or `a: int=3` in an opened file is held with the name or with the type.
func _default(parameter: ACEParam) -> void:
	parameter.gdscript_default = text(parameter.gdscript_default)
	var before_it: bool = not bool(_scope.get("param", false))
	if parameter.id.contains("="):
		parameter.id = value("func _(", parameter.id, false, before_it)
	elif parameter.type_name.contains("="):
		parameter.type_name = value("func _(_: ", parameter.type_name, false, before_it)


static func _name_of(parameter: ACEParam) -> String:
	return parameter.id if not parameter.id.contains("=") else parameter.id.get_slice("=", 0).trim_suffix(" ").trim_suffix(":").strip_edges()


## One variable as a sheet keeps it in its table.
func _described(descriptor: Dictionary) -> void:
	var type_name: String = str(descriptor.get("type", ""))
	if kind == CLASS and descriptor.get("type") is String:
		descriptor["type"] = value("var _: ", type_name)
	if descriptor.get("default") is String and (bool(descriptor.get("expression", false)) or not _TEXT_TYPES.has(type_name)):
		descriptor["default"] = text(str(descriptor["default"]))
	if descriptor.get("attributes") is Dictionary:
		_attributes(descriptor["attributes"])


func _attributes(attributes: Dictionary) -> void:
	if kind != MEMBER:
		return
	for key: Variant in attributes:
		if attributes[key] is String and not _WORDS.has(str(key)):
			attributes[key] = text(str(attributes[key]))
		elif attributes[key] is Dictionary:
			_attributes(attributes[key])


func _variable(variable: LocalVariable) -> void:
	if kind != CLASS and variable.name == old_name and not (kind == MEMBER and bool(_scope.get("foreign", false))):
		variable.name = new_name
		count += 1
	if kind == CLASS:
		variable.type_name = value("var _: ", variable.type_name)
	if variable.default_value is String and (variable.expression_default or not _TEXT_TYPES.has(variable.type_name)):
		variable.default_value = text(str(variable.default_value))
		if not variable.written_value.is_empty():
			variable.written_value = _laid_out(variable.written_value)
	variable.setter_body = text(variable.setter_body)
	variable.getter_body = text(variable.getter_body)
	if kind == MEMBER:
		variable.setter_name = text(variable.setter_name)
		variable.getter_name = text(variable.getter_name)
	_attributes(variable.attributes)


## The lines a value was written over follow the value, so the row keeps its line breaks.
func _laid_out(layout: Dictionary) -> Dictionary:
	var counted: Vector3i = Vector3i(count, left, supers)
	var moved: Dictionary = EventForgeValueLines.rewritten(layout, text)
	count = counted.x
	left = counted.y
	supers = counted.z
	return moved


func rows(entries: Array) -> void:
	for entry: Variant in entries:
		if entry is Resource:
			_row(entry as Resource)


func _row(row: Resource) -> void:
	var around: Dictionary = _scope
	if kind != LOCAL and _map.has(str(row.get_instance_id())):
		_scope = _map[str(row.get_instance_id())]
	if row is CommentRow:
		(row as CommentRow).text = words((row as CommentRow).text)
	elif row is RawCodeRow:
		var written: String = text((row as RawCodeRow).code)
		in_blocks += int(written != (row as RawCodeRow).code)
		(row as RawCodeRow).code = written
	elif row is LocalVariable:
		_variable(row as LocalVariable)
	elif row is EventGroup:
		var group: EventGroup = row as EventGroup
		group.description = words(group.description)
		rows(group.local_variables)
		rows(group.events if not group.events.is_empty() else group.rows)
	elif row is EventRow:
		_event(row as EventRow)
	elif row is FunctionAnchorRow:
		# Where the function stands in an opened file: without it the renamed one is written at the end.
		if kind == MEMBER and (row as FunctionAnchorRow).function_name == old_name and not bool(_scope.get("foreign", false)):
			(row as FunctionAnchorRow).function_name = new_name
	elif row is SignalRow:
		if kind == CLASS:
			for index: int in range((row as SignalRow).params.size()):
				(row as SignalRow).params[index] = value("func _(", (row as SignalRow).params[index])
	elif row is InnerClassRow:
		if (row as InnerClassRow).body != null:
			(row as InnerClassRow).header = text((row as InnerClassRow).header)
			_inner_class(row as InnerClassRow)
	elif row is CollectionDeclRow:
		(row as CollectionDeclRow).rewrite_text(text)
	elif row is MatchRow:
		(row as MatchRow).match_expression = text((row as MatchRow).match_expression)
		(row as MatchRow).branches_text = text((row as MatchRow).branches_text)
		for branch: MatchCase in (row as MatchRow).cases:
			if branch != null:
				branch.pattern = text(branch.pattern)
				rows(branch.events)
	elif row is TimelineRow:
		for step: TimelineStep in (row as TimelineRow).steps:
			if step != null and step.action != null:
				rows([step.action])
	elif row is ACEAction or row is ACECondition:
		_ace(row)
	_scope = around


## The rows of a class written inside the file, read as that class's own code.
func _inner_class(inner: InnerClassRow) -> void:
	if not _scope.has("base") or str(_scope["name"]) != inner.inner_class_name():
		var blocks: Array[Dictionary] = _blocks(str(read("\n".join(EventSheetCompiler.inner_class_lines(inner)))["plain"]), _scope)
		if blocks.is_empty():
			return
		_scope = blocks[0]
	var its: Dictionary = _scope
	rows(inner.body.events)
	for entry: Variant in inner.body.functions:
		if entry is EventFunction:
			_scope = _function_scope(entry as EventFunction, its)
			_function(entry as EventFunction)
	_scope = its


func _event(event: EventRow) -> void:
	var around: String = _node
	_node = str(_nodes.get(event.get_instance_id(), event.with_node_target.strip_edges()))
	if _node.is_empty():
		_node = around
	event.trigger_args = value("func _(", event.trigger_args, false, true)
	if event.trigger != null:
		_ace(event.trigger)
	event.debug_break_condition = text(event.debug_break_condition)
	event.with_node_target = text(event.with_node_target)
	for local: LocalVariable in event.local_variables:
		if local != null:
			_variable(local)
	_file_lines(event)
	rows(event.conditions)
	for pick: PickFilter in event.pick_filters:
		if pick != null:
			pick.iterator_name = value("for ", pick.iterator_name) if kind != CLASS else value("", pick.iterator_name)
			if kind == CLASS:
				pick.iterator_type = value("var _: ", pick.iterator_type)
			pick.collection_value = text(pick.collection_value)
			pick.source_expression = text(pick.source_expression)
			pick.predicate_expression = text(pick.predicate_expression)
			pick.order_by_expression = text(pick.order_by_expression)
			rows(pick.filter_conditions)
	rows(event.actions)
	rows(event.sub_events)
	_node = around


## The lines an opened file wrote for the event, kept with it: its handler's own line and its connect.
func _file_lines(event: EventRow) -> void:
	var counted: Vector2i = Vector2i(count, left)
	for key: StringName in _FILE_LINES:
		if not event.has_meta(key):
			continue
		var held: Variant = event.get_meta(key)
		if held is String:
			event.set_meta(key, text(held))
		elif held is Dictionary:
			var spelled: Dictionary = (held as Dictionary).duplicate()
			for part: Variant in spelled:
				if spelled[part] is String:
					spelled[part] = text(spelled[part])
			event.set_meta(key, spelled)
	if kind == CLASS:
		# A type in that line is the one the event's own parameters already counted.
		count = counted.x
		left = counted.y


## One action or condition. Its values are read where its line puts them: `{target}.{method}(...)` says
## the method is the target's, and a value between quotes is a text.
func _ace(row: Resource) -> void:
	var params: Dictionary = row.get("params")
	if row.get("comment") is String:
		row.set("comment", words(str(row.get("comment"))))
	var template: String = _template_of(row)
	var settled: String = _template(row, template)
	var reads_new: bool = settled != template
	if reads_new:
		row.set("codegen_template", settled)
		template = settled
	if row is ACECondition:
		for part: String in _CONDITION_LINES:
			row.set(part, _template(row, str(row.get(part))))
	if row is ACEAction:
		var named: String = _with_named_super(template)
		if named != template:
			row.set("codegen_template", named)
			template = named
	var spelled: Dictionary = _spelled(template, _acts_on(row, template))
	var places: Dictionary = spelled["places"]
	var found: Dictionary = uses(str(spelled["line"]))
	for key: Variant in params:
		if not (params[key] is String) or _word.search(str(params[key])) == null:
			continue
		if not places.has(str(key)):
			params[key] = text(str(params[key]))
			continue
		var start: int = int(places[str(key)])
		var end: int = start + str(params[key]).length()
		var here: PackedInt32Array = PackedInt32Array()
		for at: int in found["mine"]:
			if at >= start and at < end:
				here.append(at)
		for at: int in Array(found["left"]) + Array(found["left_texts"]):
			left += 1 if at >= start and at < end else 0
		params[key] = _written(str(params[key]), here, start)
	_name_supers(template, params)
	if row is ACEAction:
		var written: Dictionary = (row as ACEAction).written_params
		for key: Variant in written.keys():
			if written[key] is Dictionary:
				written[key] = _laid_out(written[key])
	if reads_new:
		_read_again(row)


## The line a row writes: its own, or the one its kind of row has.
static func _template_of(row: Resource) -> String:
	var template: String = str(row.get("codegen_template"))
	if not template.strip_edges().is_empty():
		return template
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(str(row.get("provider_id")), str(row.get("ace_id")))
	return descriptor.codegen_template if descriptor != null else ""


## A row's values with the object it acts on filled in, as the compiler fills it.
func _acts_on(row: Resource, template: String) -> Dictionary:
	var params: Dictionary = row.get("params")
	if row is ACEAction:
		params = EventSheetActionCodegen._params_with_scope_target(row as ACEAction, _node, template)
	return EventSheetActionCodegen._params_with_host(params, _host, template)


## The code one row writes on one line, switched on and as it is before it is inverted.
func _line_of(row: Resource) -> String:
	var copy: Resource = row.duplicate()
	copy.set("enabled", true)
	if copy is ACEAction:
		(copy as ACEAction).written_params = {}
		return EventSheetActionCodegen.generate_action(copy as ACEAction, _node, _host)
	(copy as ACECondition).negated = false
	return EventSheetConditionCodegen.generate_condition(copy as ACECondition, _host)


## A built-in row whose own words were renamed is not that row any more: `position = 5` sets a property,
## `x = 5` a variable. It becomes the row an opened file shows for the line, and where there is none it keeps
## its kind and writes the renamed line.
func _read_again(row: Resource) -> void:
	if str(row.get("provider_id")) != "Core" or not str(row.get("member_declaration") if row is ACECondition else "").is_empty():
		return
	var line: String = _line_of(row)
	var read_as: Resource = load(_LIFTER_PATH).lift_one_line(line, row is ACECondition)
	if read_as == null or read_as.get_script() != row.get_script() or _line_of(read_as) != line:
		return
	var params: Dictionary = read_as.get("params")
	var written: Dictionary = {}
	for key: Variant in ((row as ACEAction).written_params if row is ACEAction else {}):
		var held: Variant = (row as ACEAction).written_params[key]
		var now: Variant = key if str(key) == EventForgeValueLines.STATEMENT else params.find_key((row as ACEAction).params.get(key))
		if now == null:
			return
		written[now] = held
	for property: String in ["provider_id", "ace_id", "params", "codegen_template", "folds_literals", "display_text"]:
		if property in row:
			row.set(property, read_as.get(property))
	if row is ACEAction:
		(row as ACEAction).written_params = written


## The same for a `super(...)` one of a row's values says, where it is code in the row's line.
func _name_supers(template: String, params: Dictionary) -> void:
	if kind != MEMBER or not _runs_parent_of_old_name(_scope) or not str(params.values()).contains("super"):
		return
	var spelled: Dictionary = _spelled(template, params)
	var found: Array[RegExMatch] = _re(_BARE_SUPER).search_all(str(read(str(spelled["line"]))["plain"]))
	for index: int in range(found.size() - 1, -1, -1):
		for key: String in spelled["places"]:
			var at: int = found[index].get_end() - int(spelled["places"][key])
			if found[index].get_start() >= int(spelled["places"][key]) and at <= str(params[key]).length():
				params[key] = str(params[key]).insert(at, "." + old_name)
				supers += 1


## The lines of a sheet a rename writes that no row shows under the name: the bare `super(...)` of the
## function itself, and the code of a class written inside the file. Each as "before → after".
func lines_apart(target: EventSheetResource) -> PackedStringArray:
	var listed: PackedStringArray = PackedStringArray()
	var inner: Dictionary = {}
	for row: Variant in target.events:
		if row is InnerClassRow:
			inner[str((row as InnerClassRow).get_instance_id())] = true
	var spans: Array = (echo.get("source_map", []) as Array).filter(func(entry: Dictionary) -> bool: return inner.has(str(entry.get("uid", ""))))
	var at: int = 0
	var number: int = 0
	for line: String in str(echo.get("output", "")).split("\n"):
		number += 1
		var in_class: bool = spans.any(func(entry: Dictionary) -> bool: return number >= int(entry["start"]) and number <= int(entry["end"]))
		if line.contains(old_name if in_class else "super"):
			_scope = _scope_at(at)
			var said: String = line.strip_edges()
			var named: bool = not (uses(said)["mine"] as PackedInt32Array).is_empty()
			if named if in_class else not named and _with_named_super(said) != said:
				listed.append("%s → %s" % [said, text(said)])
		at += line.length() + 1
	own_lines.clear()
	_own_lines(target.events, listed)
	for entry: Variant in target.functions:
		if entry is EventFunction:
			_own_lines((entry as EventFunction).events if not (entry as EventFunction).events.is_empty() else (entry as EventFunction).rows, listed)
	return listed


## The rows that say the name in the words of their line and in none of their values: `value = 5`.
func _own_lines(entries: Array, listed: PackedStringArray) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			_own_lines((entry as EventGroup).events if not (entry as EventGroup).events.is_empty() else (entry as EventGroup).rows, listed)
		elif entry is EventRow:
			at_row(entry as EventRow)
			for row: Variant in (entry as EventRow).conditions + (entry as EventRow).actions:
				if (row is ACEAction or row is ACECondition) and _says_it_itself(row as Resource):
					for said: String in _line_of(row as Resource).split("\n"):
						if not (uses(said)["mine"] as PackedInt32Array).is_empty():
							own_lines[said.strip_edges()] = true
							listed.append("%s → %s" % [said.strip_edges(), text(said).strip_edges()])
							break
			_own_lines((entry as EventRow).sub_events, listed)


func _says_it_itself(row: Resource) -> bool:
	if _own_words(row, _template_of(row)).is_empty():
		return false
	return not (row.get("params") as Dictionary).keys().any(func(key: Variant) -> bool:
		return _word.search(str(row.get("params")[key])) != null and int(in_value(row, str(key))["mine"]) > 0)


## The defaults a function's own line gives its parameters that say the name: [{"text": the default, "said":
## the parameter as it is written, "span": where the default stands in the line}].
static func defaults_in(head: String, said_by: RegEx) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not head.contains("=") or said_by.search(head) == null:
		return found
	var plain: String = str(read(head)["plain"])
	var open: int = plain.find("(")
	for parameter: Dictionary in (parameters(plain, open + 1, _closing(plain, open)) if open >= 0 else []):
		var from: int = int(parameter["value_at"])
		var held: String = head.substr(from, int(parameter["end"]) - from).strip_edges() if from >= 0 else ""
		if said_by.search(held) != null:
			found.append({"text": held, "span": Vector2i(from, int(parameter["end"])),
				"said": head.substr(int(parameter["at"]), int(parameter["end"]) - int(parameter["at"])).strip_edges()})
	return found


## The line a row's values make, and where each value starts in it: {"line", "places"}.
static func _spelled(template: String, params: Dictionary) -> Dictionary:
	if _slots == null:
		_slots = _re("\\{(,?)\\s*([A-Za-z_]\\w*)(\\.?)\\}")
	var line: String = ""
	var places: Dictionary = {}
	var parts: Dictionary = {}
	var from: int = 0
	template = EventSheetActionCodegen.collapse_optional_segments(template, params)
	for slot: RegExMatch in _slots.search_all(template):
		line += template.substr(from, slot.get_start() - from)
		from = slot.get_end()
		var key: String = slot.get_string(2)
		var held: String = str(params.get(key, ""))
		if held.strip_edges().is_empty():
			continue
		if slot.get_string(1) == ",":
			line += ", "
		# In `{name}_scene` the value is a part of another word: the place that says it whole is the one read.
		var part: bool = (not line.is_empty() and _is_word(line[-1])) or (from < template.length() and _is_word(template[from]))
		if not places.has(key) or (parts.has(key) and not part):
			places[key] = line.length()
			parts.erase(key)
			if part:
				parts[key] = true
		line += held
		if slot.get_string(3) == ".":
			line += "."
	line += template.substr(from)
	return {"line": line, "places": places}


## What one value of a row holds: {"mine", "left"}, how many uses of each.
func in_value(row: Resource, key: String) -> Dictionary:
	var copy: Resource = row.duplicate()
	var held: Dictionary = row.get("params")
	copy.set("params", {}.merged(held))
	if copy is ACEAction:
		(copy as ACEAction).written_params = {}
	for other: Variant in held:
		if str(other) != key and held[other] is String and _word.search(str(held[other])) != null:
			(copy.get("params") as Dictionary)[other] = _word.sub(str(held[other]), "_", true)
	var counted: Vector3i = Vector3i(count, left, supers)
	count = 0
	left = 0
	copy.set("comment", "")
	_ace(copy)
	var said: Dictionary = {"mine": count, "left": left}
	count = counted.x
	left = counted.y
	supers = counted.z
	return said


## A row's line can say the name itself, between its slots: `amount = {amount}`.
func _template(row: Resource, template: String) -> String:
	return _written(template, _own_words(row, template), 0)


## Where the words of a row's line, not its values, say the name. They are read behind the object the row acts on.
func _own_words(row: Resource, template: String) -> PackedInt32Array:
	var own_words: PackedInt32Array = PackedInt32Array()
	if _word.search(template) == null:
		return own_words
	var params: Dictionary = _acts_on(row, template)
	var plain: String = ""
	var pieces: Array[Vector3i] = []
	var from: int = 0
	for slot: RegExMatch in _re("\\{([^{}\\n]*?)(\\.?)\\}").search_all(template):
		pieces.append(Vector3i(plain.length(), from, slot.get_start() - from))
		plain += template.substr(from, slot.get_start() - from)
		from = slot.get_end()
		if slot.get_string(2).is_empty():
			plain += _PATH_MARK.repeat(slot.get_string().length())
			continue
		var object: String = str(params.get(slot.get_string(1), "")).strip_edges()
		plain += object + "." if not object.is_empty() else ""
	pieces.append(Vector3i(plain.length(), from, template.length() - from))
	plain += template.substr(from)
	# The texts and notes in a built-in line are the plugin's words, not the user's.
	var said: Vector2i = Vector2i(int(in_texts), int(in_notes))
	if str(row.get("codegen_template")).strip_edges().is_empty():
		in_texts = false
		in_notes = false
	for at: int in uses(plain)["mine"]:
		for piece: Vector3i in pieces:
			if at >= piece.x and at < piece.x + piece.z:
				own_words.append(at - piece.x + piece.y)
	in_texts = bool(said.x)
	in_notes = bool(said.y)
	return own_words
