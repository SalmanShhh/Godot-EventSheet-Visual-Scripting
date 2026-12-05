# Godot EventSheets - the In code line of the Parameters window is a box you can type in.
#
# What this pins: for every action and condition of the vocabulary filled with its defaults, the line
# the row writes reads back as the same row writing the same line (the boxes and the line agree), and
# the window itself - a typed line fills the boxes and stays as typed, a box rewrites the line, a line
# that is another row offers the switch, a line no row writes can be kept as GDScript.
@tool
class_name TypedInCodeLineTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "typed_in_code_line_test"

## A cached registry: building one costs more than any test here.
static var _registry: EventSheetACERegistry = null


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _test_every_builtin_row_agrees_with_its_line() and all_passed
	all_passed = _test_the_parameters_window_line() and all_passed
	return all_passed


static func _registry_of() -> EventSheetACERegistry:
	if _registry == null:
		_registry = EventSheetACERegistry.new()
		_registry.refresh_from_sources([], true)
	return _registry


## For every action and condition of the vocabulary filled with its defaults, the line the row writes
## is read back. Where it reads back as the SAME row, that row writes exactly that line again (the
## boxes and the line agree); where it reads as another row or as none, the typed-line door offers
## that instead, which is the honest answer. The count of rows that come back as themselves is pinned
## from below so the check cannot quietly stop testing.
static func _test_every_builtin_row_agrees_with_its_line() -> bool:
	var registry: EventSheetACERegistry = _registry_of()
	var disagree: PackedStringArray = PackedStringArray()
	var same: int = 0
	for definition: ACEDefinition in registry.get_all_definitions():
		if definition.provider_id != "Core" or bool(definition.metadata.get("hidden", false)):
			continue
		var is_condition: bool = definition.ace_type == ACEDefinition.ACEType.CONDITION
		if not is_condition and definition.ace_type != ACEDefinition.ACEType.ACTION:
			continue
		var values: Dictionary = {}
		for parameter: Variant in definition.parameters:
			if parameter is Dictionary:
				values[str((parameter as Dictionary).get("id", ""))] = str((parameter as Dictionary).get("default_value", ""))
		var line: String = ACEParamsDialog.row_code_line(definition, values)
		if line.is_empty() or line.contains("\n") or line.contains("{"):
			continue
		var answer: Dictionary = EventSheetCodeLine.read(line, registry, is_condition)
		if not EventSheetCodeLine.is_same_row(answer, definition):
			continue
		same += 1
		var again: String = ACEParamsDialog.row_code_line(definition, answer["params"] as Dictionary)
		if again != line:
			disagree.append("%s: wrote %s, read back and wrote %s" % [definition.id, line, again])
	return SUPPORT.pins(NAME, [
		["no row reads back as itself and then writes another line", ", ".join(disagree), ""],
		["a good many rows read back as themselves", same > 150, true],
	])



static func _test_the_parameters_window_line() -> bool:
	var registry: EventSheetACERegistry = _registry_of()
	var host: Node = Node.new()
	var dialog: ACEParamsDialog = ACEParamsDialog.new()
	dialog.init_dialog(host, registry)
	var definition: ACEDefinition = registry.find_definition("Core", "SetVelocityY")
	if definition == null:
		return SUPPORT.check(NAME, "Set velocity Y is in the vocabulary", false, true)
	dialog.open_with_values(definition, {"mode": "append_action"}, {"y": "-jump_speed"})
	var strip: EventSheetPopupUI.HelpStrip = dialog._help_strip
	var rows: Array = [["the line is a box the reader can type in", strip.code_line.edit != null and strip.code_line.edit.visible, true],
		["it opens on the line the boxes write", strip.code_line.edit.text, "velocity.y = -jump_speed"]]
	# Typing the same row with another value fills the box above and leaves the line as typed.
	strip.code_line.edit.text = "velocity.y = -jump_speed * 1.5"
	strip.code_line.typed.emit(strip.code_line.edit.text)
	rows.append(["a typed value fills the box", str(dialog._current_values().get("y", "")), "-jump_speed * 1.5"])
	rows.append(["and the line stays as typed", strip.code_line.edit.text, "velocity.y = -jump_speed * 1.5"])
	rows.append(["and the note names the idea", strip.code_line.note_label.text.begins_with("In GDScript: assignment"), true])
	# A box rewrites the line.
	dialog._write_field("y", "5")
	rows.append(["filling a box rewrites the line", strip.code_line.edit.text, "velocity.y = 5"])
	# A line that is another row offers the switch.
	strip.code_line.edit.text = "position.y -= 40"
	strip.code_line.typed.emit(strip.code_line.edit.text)
	rows.append(["another row is named", strip.code_line.note_label.text.begins_with("That line is a different row"), true])
	rows.append(["with a switch and a keep", strip.code_line.note_doors.get_child_count(), 2])
	# Keep puts the line the boxes write back.
	(strip.code_line.note_doors.get_child(1) as Button).pressed.emit()
	rows.append(["keeping the row restores its line", strip.code_line.edit.text, "velocity.y = 5"])
	rows.append(["and clears the note", strip.code_line.note_box.visible, false])
	# A line no row writes can stay code.
	strip.code_line.edit.text = "print(1) ; print(2)"
	strip.code_line.typed.emit(strip.code_line.edit.text)
	rows.append(["a line with no row offers Keep as GDScript", (strip.code_line.note_doors.get_child(0) as Button).text, "Keep as GDScript"])
	var kept: Array[String] = []
	dialog.gdscript_line_kept.connect(func(line: String, _context: Dictionary) -> void: kept.append(line))
	(strip.code_line.note_doors.get_child(0) as Button).pressed.emit()
	rows.append(["pressing it keeps that line", ",".join(kept), "print(1) ; print(2)"])
	host.free()
	return SUPPORT.pins(NAME, rows)
