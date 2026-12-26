# EventSheet - what has already been offered this session, as a set of "kind:name" keys.
#
# One budget for the whole editor: a drafted description, or the one reading suggestion a session may
# make, is shown once and never again, whichever window asks. It is a file of its own, naming nothing,
# because the first sheet of a session asks it before the drafts and the Manual are read.
#
# Session-only on purpose: this is a conversation, not a preference, so nothing here is saved.
@tool
extends RefCounted

static var _offered: Dictionary = {}


## Whether this may be offered now, and books it when the answer is yes.
static func spend(kind: String, name: String) -> bool:
	var key: String = "%s:%s" % [kind, name]
	if _offered.has(key):
		return false
	_offered[key] = true
	return true


## Whether an offer has already been spent, without spending one.
static func was_offered(kind: String, name: String) -> bool:
	return _offered.has("%s:%s" % [kind, name])


## Forgets every offer. Tests only: the budget lives as long as the editor does.
static func clear() -> void:
	_offered.clear()
