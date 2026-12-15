# The Doctor's damage section walks the project once and asks the type names of the files that walk found.
#
# It used to walk twice, once for "does any set exist" and once for the names, on the main thread. The names asked
# of the files the walk found must be the names the project answers on its own.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "damage_type_names_among_test"


static func run() -> bool:
	var ok: bool = true
	var files: PackedStringArray = EventForgeDamageTypeFacts.project_set_files()
	ok = SUPPORT.check(TEST_NAME, "names among the project's own set files", EventForgeDamageTypeFacts.type_names_among(files), EventForgeDamageTypeFacts.project_type_names()) and ok
	ok = SUPPORT.check(TEST_NAME, "no files, no names", EventForgeDamageTypeFacts.type_names_among(PackedStringArray()), PackedStringArray()) and ok
	ok = SUPPORT.check(TEST_NAME, "the any-set answer is the files' answer", EventForgeDamageTypeFacts.has_any_set(), not files.is_empty()) and ok
	return ok
