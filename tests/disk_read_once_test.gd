# Godot EventSheets - what a vocabulary refresh remembers of the disk is read again when the disk changes.
#
# A refresh keeps each script's `extends` line and shares one set of file stamps between its two scans, a sheet's
# words are kept for the pictures that show it again, and the project's input actions are read once per build of
# the built-in vocabulary. A stamp is whole seconds and a length, so the rewrites here keep both.
@tool
class_name DiskReadOnceTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "disk_read_once_test"
const FINGERPRINTS := preload("res://tools/doc_shots/fingerprints.gd")
const ACTION := "zz_read_once_action"


static func run() -> bool:
	var passed: bool = _a_refresh_reads_a_rewritten_script()
	passed = _a_rewritten_sheet_is_read_again() and passed
	return _one_build_reads_the_actions_once() and passed


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _names(definitions: Array[ACEDefinition]) -> Array:
	return definitions.map(func(definition: ACEDefinition) -> String: return definition.display_name)


## One refresh asks the block-kind scan and the pack vocabulary with one set of stamps; the next starts afresh.
static func _a_refresh_reads_a_rewritten_script() -> bool:
	var path: String = SUPPORT.own_path("zz_read_once_provider.gd")
	var written: String = "extends Node\n\n\n## @ace_action\n## @ace_name(\"Hop Once\")\nfunc hop() -> void:\n\tpass\n"
	var rewritten: String = written.replace("extends Node", "extends Nodf").replace("Hop Once", "Hop Also")
	# Both writes land in one second, so the stamp of the second is the stamp of the first.
	while fmod(Time.get_unix_time_from_system(), 1.0) > 0.2:
		OS.delay_msec(10)
	_write(path, written)
	var stats: Dictionary = {}
	var before: bool = EventSheetBlockRegistry._could_extend_block_kind(path, {}, stats)
	_write(path, rewritten)
	var after: bool = EventSheetBlockRegistry._could_extend_block_kind(path, {}, {})
	var passed: bool = SUPPORT.check(TEST_NAME,
		"rewritten in the same second at the same length, its extends line is read again", [before, after], [false, true])
	_write(path, written)
	passed = SUPPORT.check(TEST_NAME, "a script publishes what it declares",
		_names(EventSheetPackVocabularyCache.definitions_for([path] as Array[String], stats)).has("Hop Once"), true) and passed
	_write(path, rewritten)
	var names: Array = _names(EventSheetPackVocabularyCache.definitions_for([path] as Array[String], {}))
	return SUPPORT.check(TEST_NAME, "and after a rewrite, what it declares now", [names.has("Hop Also"), names.has("Hop Once")],
		[true, false]) and passed


static func _a_rewritten_sheet_is_read_again() -> bool:
	var path: String = SUPPORT.own_path("zz_read_once_sheet.gd")
	_write(path, "extends Node\n\n\nfunc _ready() -> void:\n\tqueue_free()\n")
	var sources: PackedStringArray = PackedStringArray([path])
	var first: String = FINGERPRINTS.reading(sources)
	var passed: bool = SUPPORT.check(TEST_NAME, "an unchanged sheet reads the same twice",
		FINGERPRINTS.reading(sources), first)
	_write(path, "extends Node\n\n\nfunc _ready() -> void:\n\tprint(42)\n\tqueue_free()\n")
	return SUPPORT.check(TEST_NAME, "a rewritten sheet gets a new reading",
		FINGERPRINTS.reading(sources) == first, false) and passed


static func _built() -> PackedStringArray:
	var rows: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		var defaults: PackedStringArray = PackedStringArray()
		for param: Variant in descriptor.params:
			defaults.append("%s %s" % [param.default_value, param.options])
		rows.append("%s::%s %s %s" % [descriptor.provider_id, descriptor.ace_id, descriptor.codegen_template,
			",".join(defaults)])
	return rows


static func _one_build_reads_the_actions_once() -> bool:
	var first: PackedStringArray = _built()
	var passed: bool = SUPPORT.check(TEST_NAME, "two builds give the same ids, templates and defaults", _built(), first)
	passed = SUPPORT.check(TEST_NAME, "no action is remembered between builds",
		EventForgeACEFactory.input_action_options().has("\"%s\"" % ACTION), false) and passed
	ProjectSettings.set_setting("input/" + ACTION, {"deadzone": 0.5, "events": []})
	var offered: bool = EventForgeACEFactory.input_action_options().has("\"%s\"" % ACTION)
	var in_the_build: bool = "\n".join(_built()).contains(ACTION)
	ProjectSettings.set_setting("input/" + ACTION, null)
	passed = SUPPORT.check(TEST_NAME, "an action added between two builds appears in the second",
		[offered, in_the_build], [true, true]) and passed
	# The shipped starter rows are read off the registered vocabulary, which must say what the modules say.
	var apart: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		if seen.has(descriptor.ace_id):
			continue
		seen[descriptor.ace_id] = true
		var registered: ACEDescriptor = ACERegistry.find_descriptor("Core", descriptor.ace_id)
		if descriptor.provider_id == "Core" and (registered == null
				or registered.codegen_template != descriptor.codegen_template):
			apart.append(descriptor.ace_id)
	return SUPPORT.check(TEST_NAME, "the registered templates are the modules' own", apart, PackedStringArray()) and passed
