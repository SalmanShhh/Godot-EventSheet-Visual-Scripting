# EventForge - the GDScript style-guide gate (docs.godotengine.org GDScript style guide).
#
# Sweeps every HAND-WRITTEN .gd (addons / tests / tools) and fails on:
#   1. `extends` before `class_name` (the guide puts class_name first)
#   2. a top-level func/class without two blank lines above it (counting its attached
#      comment/annotation block; multiline strings are skipped so fixtures with column-0
#      `func` INSIDE """...""" never false-positive)
#   3. camelCase function/variable names (with a small documented allowlist: resource
#      properties that are public API - renaming them would break saved .tres files and the
#      pack-author compatibility covenant)
#   4. a run of tabs in the MIDDLE of a code line - a `\` line continuation that got joined with
#      its next line's indentation. It still parses, which is why nobody sees it, but the line is
#      unreadable and the next edit tends to break it
#
# eventsheet_addons/*.gd, demo/sheets AND demo/showcase are COMPILER OUTPUT (build_examples.gd
# emits the showcases the same way the packs are emitted, and showcase_examples_test.gd pins
# them as byte-exact round-trip artifacts). Their formatting is the emitter's contract - single
# blank between functions, byte-stable regeneration - a deliberate, documented deviation from the
# two-blank rule; the gate does not scan them.
#
# tools/pack_builders/src/*.gd is a THIRD kind: hand-written files that BECOME compiler output.
# They hold the behaviour code a pack ships, as real GDScript rather than as quoted string
# literals, and a blank line in one of them is a blank line in the emitted pack - so re-spacing
# one to two blanks would move bytes in a drift-gated tree. They are scanned (class_name order and
# snake_case still apply, and they are swept for personal paths like everything else) with ONE
# rule exempted: the two-blank rule, for the same emitter's-contract reason the generated trees
# are exempt. The gate prints how many of those exemptions it took, so the debt is a number on the
# page rather than a silence, and it burns down as packs are re-spaced by the emitter - never by
# hand.
@tool
class_name StyleGuideTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const SCAN_ROOTS: Array[String] = ["res://addons", "res://tests", "res://tools"]
## The behaviour library, and the file that declares it. Spelled here and compared in run(), so
## loading this file to check a few scripts does not load the editor's classes.
const LIBRARY_ROOT := "res://addons/eventsheet_library"
const PACK_LIBRARY_PATH := "res://addons/eventsheet/ace/pack_library.gd"

## The one tree whose blank lines are emitted bytes rather than formatting - see the header. Every
## other style rule still applies to it.
const SINGLE_BLANK_TREE: String = "res://tools/pack_builders/src/"

## Public-API resource properties frozen for compatibility (saved .tres files + pack authors
## reference them by name); everything else must be snake_case.
const NAMING_ALLOWLIST: Array[String] = ["listName", "nodeType", "initialValue", "displayText"]

## Rule 4's pattern, compiled once for the whole sweep rather than once per line.
static var _joined: RegEx = null


static func run() -> bool:
	var violations: PackedStringArray = PackedStringArray()
	var exempted: PackedStringArray = PackedStringArray()
	var scanned: int = 0
	for root: String in SCAN_ROOTS:
		scanned += _scan_directory(root, violations, exempted)
	for violation: String in violations:
		print("  style: %s" % violation)
	if not exempted.is_empty():
		print("  style: %d two-blank exemptions in %s (emitted bytes, not formatting)" % [
			exempted.size(), SINGLE_BLANK_TREE])
	var all_passed: bool = true
	all_passed = _check("every hand-written script passes the style gate (%d scanned)" % scanned, violations.size(), 0) and all_passed
	all_passed = _check("a joined line continuation is caught, and ordinary lines are not", [
		joined_continuation("\tif a and not b.is_empty() \t\t\tand c != d:"),
		joined_continuation("\tif a and not b.is_empty() \\"),
		joined_continuation("\tlines.append(\"\tsaid.append(text)\")"),
		joined_continuation("\tvar x: int = 1  # a comment \t\there"),
	], [true, false, false, false]) and all_passed
	all_passed = _check("the library left out is the folder the plugin adds packs from",
		str(load(PACK_LIBRARY_PATH).LIBRARY_ROOT), LIBRARY_ROOT) and all_passed
	return all_passed


## True when a line of CODE carries a run of tabs after a space, part way along it: the shape a
## `\` continuation takes once something joins it with the indentation of the line below. Text
## inside a string or after a comment is not code, so the scan stops at the first quote or `#`.
static func joined_continuation(line: String) -> bool:
	if _joined == null:
		_joined = RegEx.create_from_string("^\\t*[^\\t\"#][^\"#]*?\\S \\t+\\S")
	return _joined.search(line) != null


static func _scan_directory(dir_path: String, violations: PackedStringArray, exempted: PackedStringArray) -> int:
	var scanned: int = 0
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		var full_path: String = dir_path.path_join(entry)
		if dir.current_is_dir():
			# The behaviour library is the shipped packs copied byte for byte (tools/build_library.gd),
			# compiler output like eventsheet_addons/ itself, and Godot never imports it.
			if not entry.begins_with(".") and full_path != LIBRARY_ROOT:
				scanned += _scan_directory(full_path, violations, exempted)
		elif entry.get_extension() == "gd":
			_scan_file(full_path, violations, exempted)
			scanned += 1
		entry = dir.get_next()
	dir.list_dir_end()
	return scanned


static func _scan_file(path: String, violations: PackedStringArray, exempted: PackedStringArray) -> void:
	var source: String = FileAccess.get_file_as_string(path)
	# COMPILER OUTPUT is exempt: it keeps single-blank formatting by design and has no class_name, so
	# holding it to the hand-written style guide would fail every generated file. The exemption is by
	# CONTENT (the emitted banner) rather than by directory, so a golden or a pack stays exempt wherever
	# it lives - which is what let the compiler's golden fixture move under res://tests at all.
	if source.begins_with("# AUTO-GENERATED by EventForge"):
		return
	var lines: PackedStringArray = source.split("\n")
	var single_blank_by_design: bool = path.begins_with(SINGLE_BLANK_TREE)
	var extends_line: int = -1
	var class_name_line: int = -1
	var in_string: bool = false
	var name_regex: RegEx = RegEx.new()
	name_regex.compile("^\\t*(?:static func |func |(?:@export[a-z_()\" ,0-9.]*\\s+)?var )([A-Za-z_][A-Za-z0-9_]*)")
	for index: int in range(lines.size()):
		var line: String = lines[index]
		if in_string:
			if line.count("\"\"\"") % 2 == 1:
				in_string = false
			continue
		if extends_line < 0 and line.begins_with("extends "):
			extends_line = index
		if class_name_line < 0 and line.begins_with("class_name "):
			class_name_line = index
		if line.begins_with("func ") or line.begins_with("static func ") or (line.begins_with("class ") and line.contains(":")):
			var anchor: int = index
			while anchor > 0 and (lines[anchor - 1].begins_with("#") or lines[anchor - 1].begins_with("@")):
				anchor -= 1
			if anchor >= 2 and not (lines[anchor - 1].strip_edges().is_empty() and lines[anchor - 2].strip_edges().is_empty()):
				if single_blank_by_design:
					exempted.append("%s:%d" % [path, index + 1])
				else:
					violations.append("%s:%d needs two blank lines above the declaration" % [path, index + 1])
		var name_match: RegExMatch = name_regex.search(line)
		if name_match != null:
			var declared: String = name_match.get_string(1)
			if declared.to_lower() != declared and not NAMING_ALLOWLIST.has(declared):
				violations.append("%s:%d '%s' is not snake_case" % [path, index + 1, declared])
		if joined_continuation(line):
			violations.append("%s:%d has a run of tabs mid-line (a joined line continuation)" % [path, index + 1])
		if line.count("\"\"\"") % 2 == 1:
			in_string = true
	if extends_line >= 0 and class_name_line >= 0 and extends_line < class_name_line:
		violations.append("%s: class_name must come before extends" % path)


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("style_guide_test", label, actual, expected)
