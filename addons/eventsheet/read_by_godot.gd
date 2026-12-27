# Godot EventSheets - a mark for how far Godot has read the project's scripts.
#
# Nothing here loads this file: project_reading.gd asks whether it is loaded. When Godot reads every script
# of a project it reaches this one, and a script with static variables stays loaded from then on. The file
# stands last in the plugin's folder, so by then Godot has read the whole plugin.
#
# DELIBERATELY NO `class_name`: a class that can be named can be loaded by accident.
@tool
extends RefCounted

## When it was read, in milliseconds since the editor started.
static var seen_at: int = Time.get_ticks_msec()
## True when the editor's main thread read it, which it does with a file that is new or changed.
static var by_main_thread: bool = OS.get_thread_caller_id() == OS.get_main_thread_id()
