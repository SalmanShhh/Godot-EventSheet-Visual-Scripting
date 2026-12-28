# EventForge - plugin teardown symmetry test.
# "Easy to remove without breaking the project" depends on _exit_tree fully undoing
# _enter_tree. This guards the contract statically: every EditorPlugin lifecycle add_* the
# plugin performs must have a matching remove_* so disabling the plugin leaves no orphan
# autoload, inspector/export/debugger plugin, or context menu behind.
@tool
class_name PluginTeardownTest
extends RefCounted

## It changes what the whole checkout shares and times nothing, so it runs in the serial tail.
const NEEDS_OWN_CHECKOUT := true

const SUPPORT := preload("res://tests/support.gd")
const PLUGIN_PATH: String = "res://addons/eventforge/plugin.gd"

# EditorPlugin add_/remove_ pairs the plugin uses (the lifecycle resources it registers).
const LIFECYCLE: Array[String] = [
	"autoload_singleton",
	"context_menu_plugin",
	"inspector_plugin",
	"export_plugin",
	"debugger_plugin",
]


static func run() -> bool:
	var passed: bool = true
	var source: String = FileAccess.get_file_as_string(PLUGIN_PATH)
	passed = _check("plugin.gd is readable", not source.is_empty(), true) and passed
	for resource: String in LIFECYCLE:
		var adds: bool = source.contains("add_%s(" % resource)
		var removes: bool = source.contains("remove_%s(" % resource)
		# Only require the remove when the plugin actually adds that resource type.
		if adds:
			passed = _check("add_%s has a paired remove_%s" % [resource, resource], removes, true) and passed
	# The main-screen editor is add_child'd to the main screen; _exit_tree must free it so the
	# workspace tab disappears on disable.
	passed = _check("the main-screen editor is freed in _exit_tree",
		source.contains("get_editor_main_screen") and (source.contains("queue_free()") or source.contains(".free()")), true) and passed
	# From Godot 4.8 the workspace sits in a dock of the plugin's own, which has to be taken out again.
	var exit_tree: String = source.get_slice("func _exit_tree()", 1).get_slice("\nfunc ", 0)
	passed = _check("the workspace dock is removed and freed in _exit_tree",
		[exit_tree.contains("\"remove_dock\", _workspace_dock"), exit_tree.contains("_workspace_dock.queue_free()"),
		exit_tree.contains("hold_show_workspace(Callable())")], [true, true, true]) and passed
	return passed


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("plugin_teardown_test", label, actual, expected)
