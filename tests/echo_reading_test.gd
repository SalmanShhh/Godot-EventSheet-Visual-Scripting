# Godot EventSheets - a line that only repeats its own code reads as the object it is about and the
# words of what is done to it, and a line the reading cannot place is left alone.
@tool
class_name EchoReadingTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const SUPPORT_ROWS := preload("res://tests/code_rows_support.gd")
const P := "echo_reading_test"


## The object, a bar, then the segments' text with the spacing runs folded to one space.
static func shown(read: Dictionary) -> String:
	if read.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for segment: Variant in (read["segments"] as Array):
		var text: String = str((segment as Dictionary)["text"]).strip_edges()
		if not text.is_empty():
			parts.append(text)
	return "%s | %s" % [read["object"], " ".join(parts)]


static func run() -> bool:
	var context: Dictionary = {"script_object": "MyScript", "self_object": "MyScript",
		"variable_types": {"button": "Button"}}
	var ok: bool = SUPPORT.pins(P, [
		["a function the script wrote", shown(EventSheetEchoReading.condition("_is_shipped(scene_path)", context)), "MyScript | is shipped scene_path"],
		["the leading underscore is dropped and the rest become spaces", shown(EventSheetEchoReading.condition("_took_written_statement(a, b)", context)), "MyScript | took written statement a b"],
		["a call on a Godot class", shown(EventSheetEchoReading.condition("Engine.has_singleton(\"EditorInterface\")", context)), "Engine | has singleton \"EditorInterface\""],
		["a call on a value the script holds", shown(EventSheetEchoReading.condition("directory.current_is_dir()", context)), "directory | current is dir"],
		["a true or false property of a known class is on", shown(EventSheetEchoReading.condition("button.button_pressed", context)), "button | button pressed is on"],
		["and is off under not", shown(EventSheetEchoReading.condition("not button.button_pressed", context)), "button | button pressed is off"],
		["a question by name is a flag", shown(EventSheetEchoReading.condition("item.is_enabled", context)), "item | is enabled is on"],
		["a cast, then a call", shown(EventSheetEchoReading.statement("(source_object as Node).free()", context)), "source_object | as Node free"],
		["a change written as code", shown(EventSheetEchoReading.statement("add_color.a *= 0.55", context)), "add_color | Multiply a by 0.55"],
		["an addition", shown(EventSheetEchoReading.statement("stats.total += amount", context)), "stats | Add amount to total"],
		["a plain set", shown(EventSheetEchoReading.statement("(row as Button).text = label", context)), "row | as Button Set text to label"],
		["not a flag when nothing says the member is true or false", shown(EventSheetEchoReading.condition("node.parent", context)), ""],
		["two questions joined with and are left alone", shown(EventSheetEchoReading.condition("a.is_ok() and b.is_ok()", context)), ""],
		["a comparison is left alone", shown(EventSheetEchoReading.condition("_count(x) == other.size()", context)), ""],
		["a bool() wrapper asks the call inside it", shown(EventSheetEchoReading.condition("bool(cancelled.call())", context)), "cancelled | call"],
		["a global function is left to the grammar", shown(EventSheetEchoReading.condition("is_finite(value)", context)), ""],
		["a flag on a receiver of unknown class, by a name that is a flag everywhere", shown(EventSheetEchoReading.condition("event.pressed", context)), "event | pressed is on"],
		["a call on the answer of another call is left alone", shown(EventSheetEchoReading.condition("get_tree().has_group(name)", context)), ""],
		["a call carries the own-method key only for the script's own function", str(EventSheetEchoReading.condition("_is_shipped(p)", context).get("own_method", "")), "_is_shipped"],
		["a call on another object carries none", str(EventSheetEchoReading.condition("directory.current_is_dir()", context).get("own_method", "")), ""],
		["the words of a name", EventSheetEchoReading.words_of("_has_property"), "has property"],
	])
	ok = SUPPORT.check(P, "a comparison is not counted as a repeat", SUPPORT_ROWS.is_comparison("score > best_score"), true) and ok
	ok = SUPPORT.check(P, "a joined line is still asked", SUPPORT_ROWS.is_comparison("a > b and c()"), false) and ok
	return ok

