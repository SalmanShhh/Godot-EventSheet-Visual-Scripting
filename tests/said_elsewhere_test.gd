# Godot EventSheets - two places that say a name. A rename names the other scripts that still use it, and the
# Rename window counts exactly the rows it changes; the Doctor says a sheet translates text only when it does.
@tool
class_name SaidElsewhereTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "said_elsewhere"


static func run() -> bool:
	var ok: bool = _other_script_pins()
	ok = _window_count_pins() and ok
	return _translation_pins() and ok


static func _other_script_pins() -> bool:
	var named: PackedStringArray = EventSheetRenameRefactor.hand_written_callers("purse_coins", "")
	return SUPPORT.pins(TEST_NAME, [
		["a script that reads the variable is named", named.has("rename_reads_purse.gd"), true],
		["a text in quotes is not a use", named.has("rename_quotes_purse.gd"), false],
		["a script with a variable of its own is not named", named.has("rename_own_purse.gd"), false],
		["a few names and then a count", EventSheetRenameRefactor.named(PackedStringArray(["a", "b", "c", "d", "e", "f", "g", "h"])), "a, b, c, d, e, f, +2"],
	])


## A value that holds the name after quoted words is one of the rows changed, never one of the rows left.
static func _window_count_pins() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen("extends CharacterBody2D\n\nvar speed: float = 200.0\n\n\nfunc _physics_process(_delta: float) -> void:\n\tvelocity.x = Input.get_axis(\"ui_left\", \"ui_right\") * speed\n\tprint(\"speed\")\n")
	var changed: int = int(EventSheetRefactor.rename_member(sheet.duplicate(true), "speed", "move_speed")["count"])
	return SUPPORT.pins(TEST_NAME, [
		["rows announced", EventSheetRenameReceipt.row_lines(sheet, "speed", "move_speed").size(), changed],
		["only the text is said to be left", Array(EventSheetRenameReceipt.mention_lines(sheet, "speed")), ["\"speed\""]],
	])


static func _translation_pins() -> bool:
	var doctor: GDScript = EventSheetProjectDoctor
	return SUPPORT.pins(TEST_NAME, [
		["Set Text writes str(", doctor._translates_text("\ttext = str(\"Score\")\n"), false],
		["tr() in a comment or a text", doctor._translates_text("# tr(\"a\")\n\tprint(\"tr(x)\")\n"), false],
		["a call of tr()", doctor._translates_text("\ttext = tr(\"Score\")\n"), true],
		["a call of atr()", doctor._translates_text("\ttext = atr(\"Score\")\n"), true],
		["a call of tr_n()", doctor._translates_text("\ttext = tr_n(\"coin\", \"coins\", 2)\n"), true],
		["setting the language", doctor._translates_text("\tTranslationServer.set_locale(\"fr\")\n"), true],
	])
