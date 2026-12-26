# Godot EventSheets - the Feedback Player's row of doors wraps instead of widening the Inspector.
#
# The buttons under the list used to be words in one row that asked for about 520 px, which pushed the Inspector that
# wide. They are icons in Godot's wrapping row now, so the row asks for no more than the widest thing in it. Each says
# its name first in its tooltip and to a screen reader, the keyboard reaches it, and a theme without its icon (here, no
# editor at all) leaves the word on it.
@tool
class_name FeedbackStripWrapTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const STRIP := preload("res://addons/eventsheet/editor/inspector/feedback_player_strip.gd")


static func run() -> bool:
	var strip: VBoxContainer = STRIP.new()
	var rows: Array = strip.find_children("*", "HFlowContainer", true, false)
	var row: Control = rows[0] as Control if not rows.is_empty() else null
	var widest: float = 0.0
	var names: PackedStringArray = PackedStringArray()
	var unsaid: PackedStringArray = PackedStringArray()
	var total: float = 0.0
	var stop_says: String = ""
	if row != null:
		for child: Node in row.get_children():
			var wanted: float = (child as Control).get_combined_minimum_size().x
			widest = maxf(widest, wanted)
			total += wanted
		for node: Node in row.find_children("*", "Button", true, false):
			var button: Button = node as Button
			names.append(button.text)
			if button.text == "Stop":
				stop_says = button.tooltip_text
			if button.accessibility_name != button.text or not button.tooltip_text.begins_with(button.text + "\n") \
					or button.focus_mode != Control.FOCUS_ALL:
				unsaid.append(button.text)
	var asked: float = row.get_combined_minimum_size().x if row != null else -1.0
	strip.free()
	return SUPPORT.pins("feedback strip wrap", [
		["the doors sit in one wrapping row", rows.size(), 1],
		["every door is there, in groups", names, PackedStringArray(["Play", "Stop", "Skip", "Repeat the preview",
			"Debug view", "Save as file", "Load from file", "Find what plays this"])],
		["each says its name first, and the keyboard reaches it", unsaid, PackedStringArray()],
		["Stop says that it puts everything back", stop_says, "Stop\nStops the preview and puts everything back as it was."],
		["the row asks for no more than the widest thing in it", asked <= widest + 1.0, true],
		["and that is far less than the doors side by side", asked < total * 0.5, true],
	])
