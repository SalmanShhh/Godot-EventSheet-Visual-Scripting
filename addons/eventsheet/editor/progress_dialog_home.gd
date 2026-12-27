# Godot EventSheets - Godot's progress window never stays inside a window that is thrown away.
#
# Godot has one progress window for the whole editor ("Scanning actions...", "Importing"). To show it, it
# moves it into the window that is open just then, and leaves it in there once hidden. When that window is
# freed, the progress window is freed with it, and Godot crashes the next time it has progress to show. So as
# soon as it is hidden it goes back to the editor's main window. Godot moves it to where it is needed each
# time it shows it, so nothing else changes.
#
# DELIBERATELY NO `class_name`: the plugin reaches it by path at boot, where every class named is compiled.
@tool
extends RefCounted

const PROGRESS_CLASS := "ProgressDialog"


## Called by the plugin when it starts.
static func watch(progress: Node, root: Window) -> void:
	if progress == null or progress.is_connected(&"visibility_changed", bring_back_soon.bind(progress, root)):
		return
	progress.connect(&"visibility_changed", bring_back_soon.bind(progress, root))
	bring_back_soon(progress, root)


## Called by the plugin when it stops.
static func stop(progress: Node, root: Window) -> void:
	if progress != null and progress.is_connected(&"visibility_changed", bring_back_soon.bind(progress, root)):
		progress.disconnect(&"visibility_changed", bring_back_soon.bind(progress, root))


## Godot's progress window, null in a Godot that has none by that name. It is mostly a child of the main window.
static func find(root: Window) -> Node:
	for child: Node in root.get_children():
		if child.is_class(PROGRESS_CLASS):
			return child
	return root.find_children("*", PROGRESS_CLASS, true, false).pop_front()


## Not at once: Godot refuses to move a node while it is hiding it. The end of the frame still comes before
## the windows closed in it are freed.
static func bring_back_soon(progress: Node, root: Window) -> void:
	bring_back.call_deferred(progress, root)


## Moves the hidden progress window out of the window it was shown in. Variants, because either can be gone
## by the end of the frame when the editor closes.
static func bring_back(progress: Variant, root: Variant) -> void:
	if is_instance_valid(progress) and is_instance_valid(root) and not progress.get(&"visible") and progress.get_parent() != root:
		progress.reparent(root, false)
