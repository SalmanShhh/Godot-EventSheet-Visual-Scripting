# EventForge - how the parameters of a function are written: read from the text between the brackets of a `func`
# line and written back to the same bytes. A parameter holds its name, its type and its default apart, so each
# can be changed alone, and beside them the signs it was written with where those are not the usual ones:
# `a := 2` takes its type from the default, `a:int=2` and `a,b` leave the spaces out.
#
# Loaded by path, by what reads and writes a function.
@tool
extends RefCounted


## What stands before a parameter, between its name and its type, and before its default, unless it says otherwise.
## The fourth sign of a parameter is the space after the last one: `func g( a, b )`.
const USUAL: Array[String] = [", ", ": ", " = ", ""]

static var _one: RegEx = null


## The parameters written in `text`, in order.
static func read(text: String) -> Array[ACEParam]:
	if _one == null:
		_one = RegEx.create_from_string("^([^\\s:=]+)(?:(\\s*:\\s*)([^\\s:=](?:[^=]*[^\\s:=])?))?(?:(\\s*:?\\s*=\\s*)(\\S.*))?$")
	var params: Array[ACEParam] = []
	for piece: PackedStringArray in _pieces(text):
		var param: ACEParam = ACEParam.new()
		var found: RegExMatch = _one.search(piece[1])
		# A type left out is EMPTY and not "Variant", which is a type a parameter can really be given.
		param.type_name = found.get_string(3) if found != null else ""
		param.id = found.get_string(1) if found != null else piece[1]
		param.gdscript_default = found.get_string(5) if found != null else ""
		var signs: Array[String] = [piece[0], found.get_string(2) if found != null else "", found.get_string(4) if found != null else "", piece[2]]
		var usual: bool = true
		for index: int in range(signs.size()):
			usual = usual and (signs[index].is_empty() or signs[index] == USUAL[index])
		if not usual:
			param.written_signs = PackedStringArray(signs)
		params.append(param)
	return params


## The text cut at the commas between parameters: [the comma with its spaces, the parameter, the spaces after the
## last]. Before the first there is no comma, only the spaces.
static func _pieces(text: String) -> Array[PackedStringArray]:
	var pieces: Array[PackedStringArray] = []
	if text.strip_edges().is_empty():
		return pieces
	var from: int = text.length() - text.strip_edges(true, false).length()
	var sign_before: String = text.substr(0, from)
	var depth: int = 0
	var quote: String = ""
	var at: int = from
	while at < text.length():
		var letter: String = text[at]
		if not quote.is_empty():
			if letter == "\\":
				at += 1
			elif letter == quote:
				quote = ""
		elif letter == "\"" or letter == "'":
			quote = letter
		elif letter in ["(", "[", "{"]:
			depth += 1
		elif letter in [")", "]", "}"]:
			depth -= 1
		elif letter == "," and depth == 0:
			var piece: String = text.substr(from, at - from)
			var kept: String = piece.strip_edges(false, true)
			var next: int = at + 1
			while next < text.length() and text[next] == " ":
				next += 1
			pieces.append(PackedStringArray([sign_before, kept, ""]))
			sign_before = piece.substr(kept.length()) + text.substr(at, next - at)
			from = next
			at = next
			continue
		at += 1
	var last: String = text.substr(from).strip_edges(false, true)
	pieces.append(PackedStringArray([sign_before, last, text.substr(from + last.length())]))
	return pieces


## The text between the brackets for these parameters.
static func text_of(params: Array[ACEParam]) -> String:
	var text: String = ""
	var last: ACEParam = null
	for param: ACEParam in params:
		var written: String = one(param) if param != null else ""
		if written.is_empty():
			continue
		# A parameter that is first now has no comma before it, and one that is not needs one.
		var before: String = _sign(param, 0)
		if last == null:
			before = "" if before.contains(",") else before
		elif not before.contains(","):
			before = USUAL[0]
		text += before + written
		last = param
	return text if last == null else text + _sign(last, 3)


## One parameter as the code writes it. A type given to one written `:=` takes the colon over.
static func one(param: ACEParam) -> String:
	var written: String = param.id if not param.id.is_empty() else param.name
	if written.is_empty():
		return ""
	if not param.type_name.is_empty():
		written += _sign(param, 1) + param.type_name
	var default_text: String = param.gdscript_default.strip_edges()
	if not default_text.is_empty():
		written += (_sign(param, 2) if param.type_name.is_empty() else _sign(param, 2).replace(":", "")) + default_text
	return written


## The type and the default as a row says them after the name: "int = 2", or ":= 2" where the default is what
## gives the type.
static func after_name(param: ACEParam) -> String:
	var type_name: String = param.type_name.strip_edges()
	var default_text: String = param.gdscript_default.strip_edges()
	if type_name.is_empty() and not default_text.is_empty() and _sign(param, 2).contains(":"):
		return ":= " + default_text
	return (type_name if not type_name.is_empty() else "Variant") + (" = " + default_text if not default_text.is_empty() else "")


static func _sign(param: ACEParam, index: int) -> String:
	var signs: PackedStringArray = param.written_signs
	return signs[index] if index < signs.size() and not signs[index].is_empty() else USUAL[index]


## A parameter as the windows carry it, and one made of that again.
static func fields(param: ACEParam) -> Dictionary:
	return {"id": param.id, "type_name": param.type_name, "default": param.gdscript_default,
		"description": param.description, "signs": param.written_signs}


static func made_of(entry: Dictionary) -> ACEParam:
	var param: ACEParam = ACEParam.new()
	param.id = str(entry.get("id"))
	param.type_name = str(entry.get("type_name", "Variant"))
	param.gdscript_default = str(entry.get("default", ""))
	param.description = str(entry.get("description", ""))
	param.written_signs = entry.get("signs", PackedStringArray())
	return param
