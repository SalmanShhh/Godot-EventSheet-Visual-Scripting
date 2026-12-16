@tool
extends RefCounted

# The Custom ACEs guide leads Path 2 with a small editor plugin that registers its verbs when it is
# switched on and takes them back when it is switched off. The block in the guide is the one run
# here, word for word: it parses, registers on enter, and is gone after exit.

const SUPPORT := preload("res://tests/support.gd")
const P := "custom_rows_guide_example_test"
const GUIDE := "res://docs/GUIDE-CUSTOM-ACES.md"
const HEADING := "### A small editor plugin of your own"


static func run() -> bool:
	var text: String = FileAccess.get_file_as_string(GUIDE)
	var from: int = text.find(HEADING)
	var fence: int = text.find("```gdscript\n", from)
	var close: int = text.find("\n```", fence + 12)
	var code: String = text.substr(fence + 12, close - fence - 12) + "\n"
	var script: GDScript = GDScript.new()
	script.source_code = code
	var parsed: int = script.reload()
	var found_while_on: bool = false
	var gone_after: bool = false
	# An EditorPlugin can only be built inside the editor itself, which this process is not, so the run
	# swaps the base class for a plain Node: the two lifecycle functions and everything they call are
	# the block's own, and the real block above is the one that must parse.
	var runnable: GDScript = GDScript.new()
	runnable.source_code = code.replace("extends EditorPlugin", "extends Node")
	if parsed == OK and runnable.reload() == OK:
		var plugin: Node = runnable.new() as Node
		plugin.call("_enter_tree")
		found_while_on = _listed("MyPlugin", "ShakeCamera")
		plugin.call("_exit_tree")
		gone_after = not _listed("MyPlugin", "ShakeCamera")
		plugin.free()
	return SUPPORT.pins(P, [
		["the guide's plugin block is found", code.contains("register_provider"), true],
		["it parses", parsed, OK],
		["its verb is registered while the plugin is on", found_while_on, true],
		["its verb is taken back when the plugin is off", gone_after, true],
		["the old anchor still leads to the section", text.contains("<a id=\"6-path-2-custom-descriptors-the-eventforge-bridge\"></a>"), true],
	])


static func _listed(provider: String, ace: String) -> bool:
	for entry: Variant in EventForgeBridgeRuntime.shared_descriptors():
		if entry is Dictionary and str((entry as Dictionary).get("provider_id", "")) == provider \
				and str((entry as Dictionary).get("ace_id", "")) == ace:
			return true
	return false
