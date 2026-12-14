# EventForge module - Editor Tools vocabulary (build @tool / EditorScript sheets by events).
#
# The everyday editor-automation calls you reach for when a sheet is a tool rather than a game
# script: open / save / play a scene, rescan the project, select or inspect a node, save a resource,
# make a folder, and two combined builders (add a node to the edited scene, or pack a node into a
# .tscn) that would otherwise be three lines each. On top of those sit three heavier chores that are
# still one pickable row: render a scene to a PNG, preview a weighted table's real odds, and stamp a
# build version - plus the On Project Export trigger and its two flag conditions, which turn a tool
# sheet into a bake step the exporter runs. They compile to the exact plain Godot the editor
# exposes - EditorInterface, ResourceSaver, DirAccess, Engine, plus SubViewport / RenderingServer,
# RandomNumberGenerator and ConfigFile for the three heavy ones - with ZERO plugin references, honouring
# the parity covenant. These are editor-only: use them in a Tool sheet (Sheet Type -> Tool, which
# emits @tool + extends EditorScript + On Editor Run). Grouped under "Editor Tools".
@tool
class_name EventForgeToolingACEs
extends RefCounted

const F := preload("res://addons/eventforge/registration/ace_factory.gd")

const CAT := "Editor Tools"

## The pages the rows below are filed on, all under the same "Editor Tools: " root the tool-sheet
## gate and the "Editor" object label test the prefix of. Everything that is a one-off CHORE - open a
## scene, select a node, ask the editor a question - stays on the flat root, because that is the page
## a reader lands on and it should not be empty; the rows that belong to one named surface get a page.
const CAT_FILES := "Editor Tools: Files & folders"
const CAT_PIPELINE := "Editor Tools: Import & export"
const CAT_COMMAND := "Editor Tools: Command tool"

## The page the three undoable edits are filed on. Spelled out rather than imported so this module
## keeps its own list of pages, and spelled EXACTLY as editor_object_aces.gd spells it on purpose:
## that file opened the page (with the Undo History expression on it) and wrote its blurb, the blurb
## merge keeps the first answer registered for a name, and these three belong beside that expression
## because they are what a reader does with it. The two files reach the history two different ways
## for a reason worth saying out loud: Undo History compiles to `get_undo_redo()`, an EditorPlugin
## method, so it only exists on an Editor plugin sheet; these three compile to
## EditorInterface.get_editor_undo_redo(), which any tool script can reach, so they also work in the
## Tool sheet an author writes first.
const CAT_UNDO := "Editor Tools: Undo history"


static func get_descriptors() -> Array[ACEDescriptor]:
	var descriptors: Array[ACEDescriptor] = []

	# ── Scene lifecycle (open / save / play the scene you are editing) ──
	descriptors.append(F.act("OpenSceneInEditor", "Open Scene In Editor", "EditorInterface.open_scene_from_path({path})", CAT, "open scene {path}", "Opens a scene file in the editor as the current edited scene.").param("path", "\"res://scene.tscn\"", "Scene Path", "The .tscn to open as the edited scene.", "scene_path"))
	descriptors.append(F.act("SaveEditedScene", "Save Current Scene", "EditorInterface.save_scene()", CAT, "save current scene", "Saves the scene currently open in the editor."))
	descriptors.append(F.act("SaveEditedSceneAs", "Save Scene As", "EditorInterface.save_scene_as({path})", CAT, "save scene as {path}", "Saves the current scene to a new path.").param("path", "\"res://scene.tscn\"", "Scene Path", "Where to save a copy of the current scene.", "scene_path"))
	descriptors.append(F.act("PlayCurrentScene", "Play Current Scene", "EditorInterface.play_current_scene()", CAT, "play current scene", "Runs the scene open in the editor, as if you pressed Play Scene."))
	descriptors.append(F.act("StopPlayingScene", "Stop Playing", "EditorInterface.stop_playing_scene()", CAT, "stop playing", "Stops the running game started from the editor."))
	descriptors.append(F.act("RescanProjectFiles", "Rescan Project Files", "EditorInterface.get_resource_filesystem().scan()", CAT, "rescan project files", "Re-imports the FileSystem dock so files written by a tool show up right away."))

	# ── Selection + inspector (drive what the editor is focused on) ──
	descriptors.append(F.act("SelectNodeInEditor", "Select Node In Editor", "EditorInterface.get_selection().clear()\nEditorInterface.get_selection().add_node({node})", CAT, "select {node} in editor", "Clears the current selection and selects a node in the Scene dock.").param_typed("Node", "node", "self", "Node", "The node to select in the Scene dock.", "expression"))
	descriptors.append(F.act("InspectInEditor", "Inspect In Editor", "EditorInterface.inspect_object({object})", CAT, "inspect {object}", "Shows a node or resource in the Inspector dock.").param_typed("Object", "object", "self", "Object", "The node or resource to show in the Inspector.", "expression"))

	# ── Files + resources (write what a tool generates back to disk) ──
	descriptors.append(F.act("SaveResourceToFile", "Save Resource To File", "ResourceSaver.save({resource}, {path})", CAT_FILES, "save {resource} to {path}", "Writes a resource out to a file on disk.").param_typed("Resource", "resource", "Resource.new()", "Resource", "The resource to write to disk.", "expression").param("path", "\"res://data.tres\"", "Path", "Where to save it (a .tres / .res path).", "expression"))
	descriptors.append(F.act("EnsureFolderExists", "Make Sure Folder Exists", "DirAccess.make_dir_recursive_absolute({path})", CAT_FILES, "make sure folder {path} exists", "Creates a folder (and any missing parents) so a tool can write into it.").param("path", "\"res://generated\"", "Folder", "The folder to create (parents are made too).", "expression"))
	descriptors.append(F.cond("ResourceFileExists", "Resource Exists", "ResourceLoader.exists({path})", CAT_FILES, "resource {path} exists", "True when a resource file already exists at the given path.").param("path", "\"res://data.tres\"", "Path", "The resource path to test.", "expression"))

	# ── Combined builders (three lines of scene-building in one pickable row) ──
	descriptors.append(F.act("AddNodeToEditedScene", "Add Node To Edited Scene", "var __node_{uid} = {node}\n{parent}.add_child(__node_{uid})\n__node_{uid}.owner = EditorInterface.get_edited_scene_root()", CAT, "add {node} under {parent}", "Adds a new node to the edited scene AND sets its owner, so it is saved with the scene.").param_typed("Node", "node", "Node2D.new()", "Node", "The node to add (for example Sprite2D.new()).", "expression").param_typed("Node", "parent", "EditorInterface.get_edited_scene_root()", "Parent", "The node to add it under.", "expression"))
	descriptors.append(F.act("SaveNodeAsScene", "Save Node As Scene", "var __scene_{uid} = PackedScene.new()\n__scene_{uid}.pack({node})\nResourceSaver.save(__scene_{uid}, {path})", CAT_FILES, "save {node} as scene {path}", "Packs a node and its children into a PackedScene and saves it as a .tscn file.").param_typed("Node", "node", "self", "Node", "The node (with its children) to turn into a scene.", "expression").param("path", "\"res://saved.tscn\"", "Path", "Where to save the .tscn.", "expression"))

	# ── The three edits the editor can take back ──────────────────────────────────────────────────
	# Add Node To Edited Scene above changes the open scene the direct way, which is right for a tool
	# the author runs on their own project and wrong for one anybody else runs: the change lands, and
	# the reader's Ctrl+Z walks past it into whatever they did before. These three make the same three
	# changes through the editor's own undo manager instead, so one Ctrl+Z takes them back.
	#
	# NONE OF THEM DOES ANYTHING ON ITS OWN, and that is the engine's design rather than a limitation
	# of these rows: adding a do/undo pair to the manager only describes the change, and committing
	# the action is what performs it. The compiler writes that commit - one create_action before the
	# first undoable row of an event and one commit_action after the last - so every undoable row of
	# one event lands as ONE step in the history rather than as three. There is nothing to pick for
	# it and nothing to remember: picking one of these rows is the whole gesture.
	descriptors.append(F.act("SetPropertyUndoable", "Set Property (Undoable)", _set_property_undoable_template(), CAT_UNDO, "set {property} of {target} to {value}, undoably", "Changes one property of a node in the open scene as an undo step, so Ctrl+Z puts the old value back. The old value is read when the step is built, which is why this row has to be reached before anything else changes that property.").param_typed("Node", "target", "EditorInterface.get_edited_scene_root()", "On", "The node whose property changes. It has to be a node in the scene the editor has open, or the history has nothing to put the change back onto.", "expression").param("property", "name", "Property", "The property's own name, written bare - position, visible, modulate - exactly as Set Property writes it.", "property_reference").param("value", "\"Renamed\"", "To", "The value to set it to.", "expression"))
	descriptors.append(F.act("AddNodeUndoable", "Add Node (Undoable)", _add_node_undoable_template(), CAT_UNDO, "add {node} under {parent}, undoably", "Adds a new node to the open scene as an undo step, with its owner set so it is saved with the scene - the undoable twin of Add Node To Edited Scene. Ctrl+Z takes the node back out, and the step keeps a reference to it so redo can put the same node back.").param_typed("Node", "node", "Node2D.new()", "Node", "The node to add, for example Sprite2D.new().", "expression").param_typed("Node", "parent", "EditorInterface.get_edited_scene_root()", "Under", "The node it goes under, in the scene the editor has open.", "expression"))
	descriptors.append(F.act("RemoveNodeUndoable", "Remove Node (Undoable)", _remove_node_undoable_template(), CAT_UNDO, "remove {node} from the scene, undoably", "Takes a node out of the open scene as an undo step, so Ctrl+Z puts it back where it was with its owner restored. The node is detached rather than freed, which is what lets the step hold on to it until the history forgets the step.").param_typed("Node", "node", "EditorInterface.get_selection().get_selected_nodes().pop_front()", "Node", "The node to take out of the open scene. It keeps its own children; only its parent lets go of it.", "expression"))

	# ── Editor state (guards + queries a tool sheet reads) ──
	descriptors.append(F.cond("IsInEditor", "Is In Editor", "Engine.is_editor_hint()", CAT, "running in the editor", "True when the script is running inside the editor (a @tool script), not the running game."))
	descriptors.append(F.expr("EditedSceneRoot", "Edited Scene Root", "EditorInterface.get_edited_scene_root()", CAT, "edited scene root", "Returns the root node of the scene currently open in the editor."))
	descriptors.append(F.expr("EditorSelectedNodes", "Selected Nodes", "EditorInterface.get_selection().get_selected_nodes()", CAT, "selected nodes", "Returns the array of nodes currently selected in the Scene dock."))
	descriptors.append(F.expr("EditorUiScale", "Editor Scale", "EditorInterface.get_editor_scale()", CAT, "editor scale", "Returns the editor's display scale (1.0 at 100%), for sizing tool UI."))

	# ── Rendering + data previews (the heavy chores that stay one pickable row) ──
	descriptors.append(F.act("RenderSceneToImage", "Render Scene To Image", _render_scene_template(), CAT, "render {scene_path} to {save_path} at {width}x{height}", "Instantiates a scene into an off-screen viewport, lets it settle for a frame, and saves what it shows as a PNG - thumbnails, store shots, doc figures, baked sprites. Needs a windowed editor: a headless run has no renderer, so it warns and writes nothing.").param("scene_path", "\"res://scene.tscn\"", "Scene", "The scene to render. It needs its own camera (or a Control layout) - the renderer photographs what that scene shows.", "scene_path").param_typed("int", "width", "512", "Width", "Image width in pixels.", "expression").param_typed("int", "height", "512", "Height", "Image height in pixels.", "expression").param("save_path", "\"res://thumbnail.png\"", "Save To", "Where to write the PNG.", "expression"))
	descriptors.append(F.act("PreviewTableRolls", "Preview Table Rolls", _preview_table_rolls_template(), CAT, "preview {rolls} rolls of {table}", "Rolls a weighted table many times and reports what actually came out: per entry the rolled percent, the percent its weight implies, and the gap between them. Pure maths - it runs anywhere, and the same seed always gives the same numbers.").param("table", "\"res://loot_table.tres\"", "Table", "A weighted table: the path to a table resource, the resource itself, or a plain Dictionary of value to weight.", "expression").param_typed("int", "rolls", "1000", "Rolls", "How many draws to simulate.", "expression").param_typed("int", "seed", "12345", "Seed", "The random seed. The same seed always produces the same report.", "expression").param("save_path", "\"\"", "Save To", "Optional file to write the report to. Leave empty to print it to the Output panel only.", "expression").deprecated("It reads only a table's older entries list, so a table whose rows have been turned over to typed entries reports nothing to roll. The replacement reads exactly the same words and also reads typed rows.", "Core::PreviewTableRollsRows").succeeded_by("Core::PreviewTableRollsRows"))
	descriptors.append(F.act("PreviewTableRollsRows", "Preview Table Rolls", _preview_table_rolls_rows_template(), CAT, "preview {rolls} rolls of {table}", "Rolls a weighted table many times and reports what actually came out: per entry the rolled percent, the percent its weight implies, and the gap between them. Pure maths - it runs anywhere, and the same seed always gives the same numbers.").param("table", "\"res://loot_table.tres\"", "Table", "A weighted table: the path to a table resource, the resource itself, or a plain Dictionary of value to weight.", "expression").param_typed("int", "rolls", "1000", "Rolls", "How many draws to simulate.", "expression").param_typed("int", "seed", "12345", "Seed", "The random seed. The same seed always produces the same report.", "expression").param("save_path", "\"\"", "Save To", "Optional file to write the report to. Leave empty to print it to the Output panel only.", "expression"))

	# ── Project export bake step (the trigger + the flags the exporter hands it) ──
	descriptors.append(F.trig("OnProjectExport", "On Project Export", "_on_project_export", CAT_PIPELINE, "On project export (bake step)", "Runs while a project export is starting, before the files are written - the place to stamp a build number, bake a data file, or strip debug content."))
	descriptors.append(F.act("WriteVersionStamp", "Write Version Stamp", _write_version_stamp_template(), CAT_PIPELINE, "write version stamp to {path}", "Writes a small build stamp file: the version string plus the date and time the stamp was written. The timestamp is read when the tool runs, so the generated code stays identical every save.").param("path", "\"res://build_stamp.cfg\"", "Save To", "Where to write the stamp file (a ConfigFile the game reads back with ConfigFile.load).", "expression").param("version", "ProjectSettings.get_setting(\"application/config/version\", \"0.0.0\")", "Version", "The version string to record. Defaults to the project's own version setting.", "expression"))
	descriptors.append(F.cond("ExportIsDebug", "Export Is Debug", "is_debug", CAT_PIPELINE, "the export is a debug build", "True when the export that triggered this bake step is a debug build. Use it inside On Project Export to keep test content out of release builds."))
	descriptors.append(F.cond("ExportHasFeature", "Export Has Feature", "features.has({feature})", CAT_PIPELINE, "the export has feature {feature}", "True when the export preset that triggered this bake step carries the given feature tag - the way to bake different data for mobile, web or desktop.").param("feature", "\"mobile\"", "Feature", "A feature tag of the export preset (mobile, web, windows, or one you added yourself).", "feature_tag"))

	# ── The import reaction. Deliberately shaped like the bake step above: a plain named
	# handler the editor's import hook calls, so an opened tool reads it straight back as this event.
	descriptors.append(F.trig("OnFileImported", "On File Imported", "_on_files_imported", CAT_PIPELINE, "On file imported", "Runs just after Godot finishes importing assets - the paths that landed arrive as `paths`. The place to rename what a designer dropped in, check an atlas for the wrong settings, or write a manifest."))
	# (There is deliberately no "Imported Paths" expression. `paths` is the handler's own argument, so
	# a row carrying it only compiles inside On File Imported - and an expression that does not stand
	# on its own is one the picker would offer everywhere and break everywhere else. Inside the event
	# the identifier is simply there to write.)

	# ── The command tool: the four rows a script the Godot binary runs headless is made of.
	# The READING of each of these already ships (a hand-written tools/*.gd reads "Command tool ▸ On
	# run", "Finish with code 1", "Command tool.Arguments"), and these are the picker's half of that
	# same sentence: each row emits EXACTLY the line the reading recognises, so a tool authored here
	# and one typed by hand are the same file and re-open as the same rows.
	descriptors.append(F.trig("OnCommandToolRun", "On Run", "_init", CAT_COMMAND, "On run", "Where a command tool starts. The Godot binary runs the script as its whole main loop, so this is not a node's ready - nothing is in a scene tree and nothing is on screen. Finish with an exit code when the work is done."))
	descriptors.append(F.expr("CommandToolArguments", "Arguments", "OS.get_cmdline_user_args()", CAT_COMMAND, "Command tool.Arguments", "The words typed after the `--` on the command line, as a list of text. Everything before the `--` belongs to Godot itself, so this is only what the caller meant for this tool."))
	descriptors.append(F.act("CommandToolFinish", "Finish", "quit()", CAT_COMMAND, "Finish", "Ends the tool, reporting success. Whatever called it - a shell script, a build step, a test runner - reads that as \"this worked\"."))
	descriptors.append(F.act("CommandToolFinishWithCode", "Finish With Code", "quit({code})", CAT_COMMAND, "Finish with code {code}", "Ends the tool with an exit code. Use it for the failure paths - a missing argument, a file that would not load - so a script calling this tool can tell that it did not work.").param_typed("int", "code", "1", "Code", "The exit code. 0 means success; anything else means something went wrong, and is what makes a build step fail instead of passing quietly.", "expression"))

	return descriptors


## Blurbs for the three pages this module opens. The root "Editor Tools" blurb is not named here:
## it is seeded elsewhere and the merge keeps the first answer registered for a name.
static func section_descriptions() -> Dictionary:
	return {
		CAT_FILES: "Writing what a tool generates back to the project: a resource to a file, a node as a scene, a folder to put them in, and the question of whether one is already there.",
		CAT_PIPELINE: "The two moments the editor calls a tool without being asked: just after assets are imported, and while a project export is starting.",
		CAT_COMMAND: "A script the Godot binary runs headless from the command line: where it starts, the arguments it was handed, and the exit code it finishes with.",
	}


## Set Property (Undoable). The undo half reads the property's CURRENT value at the moment the step
## is built, which is the only moment it is still the old one - reading it later would file the new
## value as the thing to go back to. The property name rides in bare (`position`) exactly as the
## plain Set Property row takes it, and is quoted into a StringName here because that is what the
## manager's own method wants; that shared spelling is what lets the Doctor offer this row as a
## respelling of a plain one without rewriting a single value.
##
## THE TARGET IS READ ONCE, into a local, exactly as both rows below it do. It arrives as whatever
## expression the field holds, and the row beside this one ships
## `EditorInterface.get_selection().get_selected_nodes().pop_front()` as its own default - an
## expression that answers something DIFFERENT every time it is asked. Written three times, the do
## half, the undo half and the old-value read would each have been filed against a different object.
static func _set_property_undoable_template() -> String:
	return "\n".join(PackedStringArray([
		"var __node_{uid}: Node = {target}",
		"var __undo_{uid} := EditorInterface.get_editor_undo_redo()",
		"__undo_{uid}.add_do_property(__node_{uid}, &\"{property}\", {value})",
		"__undo_{uid}.add_undo_property(__node_{uid}, &\"{property}\", __node_{uid}.{property})",
	]))


## Add Node (Undoable). The owner is set in the SAME step as the parenting, because a node added to
## the edited scene without an owner is not saved with it - the trap Add Node To Edited Scene exists
## to close, kept closed here. The reference is added because between the undo and a redo the node
## belongs to nobody: without it the manager would let it be collected and the redo would put back
## nothing.
static func _add_node_undoable_template() -> String:
	return "\n".join(PackedStringArray([
		"var __node_{uid}: Node = {node}",
		"var __undo_{uid} := EditorInterface.get_editor_undo_redo()",
		"__undo_{uid}.add_do_method({parent}, \"add_child\", __node_{uid})",
		"__undo_{uid}.add_do_method(__node_{uid}, \"set_owner\", EditorInterface.get_edited_scene_root())",
		"__undo_{uid}.add_do_reference(__node_{uid})",
		"__undo_{uid}.add_undo_method({parent}, \"remove_child\", __node_{uid})",
	]))


## Remove Node (Undoable). The parent is read into the step while the node still has one, so the undo
## half knows where to put it back; asking for it inside the undo half would ask a node that has
## already been detached. The owner is restored on the way back for the same reason it is set on the
## way in - a node put back without one would not be saved with the scene. The reference is held by
## the UNDO side here, which is the mirror of the row above it: after the do half runs, the detached
## node belongs to nobody until the undo puts it back.
##
## AND THE PLACE AMONG ITS SIBLINGS IS PART OF WHERE IT WAS. `add_child` re-adds as the LAST child,
## so an undo of a node that was not last would silently reorder the scene - and sibling order is
## draw order for a CanvasItem and layout order inside a container. The index is read on the way in
## and the undo half moves the node back to it, which is exactly the pair the editor's own scene tree
## writes for this.
static func _remove_node_undoable_template() -> String:
	return "\n".join(PackedStringArray([
		"var __node_{uid}: Node = {node}",
		"var __parent_{uid}: Node = __node_{uid}.get_parent()",
		"var __index_{uid}: int = __node_{uid}.get_index()",
		"var __undo_{uid} := EditorInterface.get_editor_undo_redo()",
		"__undo_{uid}.add_do_method(__parent_{uid}, \"remove_child\", __node_{uid})",
		"__undo_{uid}.add_undo_method(__parent_{uid}, \"add_child\", __node_{uid})",
		"__undo_{uid}.add_undo_method(__parent_{uid}, \"move_child\", __node_{uid}, __index_{uid})",
		"__undo_{uid}.add_undo_method(__node_{uid}, \"set_owner\", EditorInterface.get_edited_scene_root())",
		"__undo_{uid}.add_undo_reference(__node_{uid})",
	]))


## Render Scene To Image. Honest degradation first: a headless run (the test suite, a CI export, any
## `--headless` invocation) has no renderer at all, so the emitted code SAYS so and writes nothing
## rather than silently saving a blank or crashing on a null texture - the same rule the repo's own
## preview harnesses live by. The viewport is parented to the editor's base control because that is
## the one Control an EditorScript can always reach, and it is freed again on the way out.
static func _render_scene_template() -> String:
	return "\n".join(PackedStringArray([
		"var __shot_{uid}: PackedScene = (load({scene_path}) as PackedScene) if ResourceLoader.exists({scene_path}) else null",
		"if DisplayServer.get_name() == \"headless\":",
		"\tpush_warning(\"[Render Scene To Image] This run has no display - rendering needs a windowed editor, so nothing was written to %s.\" % {save_path})",
		"elif __shot_{uid} == null:",
		"\tpush_warning(\"[Render Scene To Image] No scene at %s - nothing rendered.\" % {scene_path})",
		"else:",
		"\tvar __shot_view_{uid} := SubViewport.new()",
		"\t__shot_view_{uid}.size = Vector2i(int({width}), int({height}))",
		"\t__shot_view_{uid}.transparent_bg = true",
		"\t__shot_view_{uid}.own_world_3d = true",
		"\t__shot_view_{uid}.render_target_update_mode = SubViewport.UPDATE_ALWAYS",
		"\tEditorInterface.get_base_control().add_child(__shot_view_{uid})",
		"\t__shot_view_{uid}.add_child(__shot_{uid}.instantiate())",
		"\tawait __shot_view_{uid}.get_tree().process_frame",
		"\tawait RenderingServer.frame_post_draw",
		"\t__shot_view_{uid}.get_texture().get_image().save_png({save_path})",
		"\t__shot_view_{uid}.queue_free()",
	]))


## Preview Table Rolls. Reads BOTH shipped weighted-table shapes and the hand-written one:
## a table resource exposing an `entries` Array of {value|item|id, weight} dictionaries (what
## RandomTableResource and LootTableResource save), and a plain Dictionary of value to weight.
## A String is treated as a path and loaded - and a path that resolves to nothing is NAMED in the
## report, so "nothing to roll" never has to be guessed at. Everything after that is arithmetic over
## a seeded RandomNumberGenerator, so the report is identical on every machine and in a headless run.
##
## One authoring rule this template had to learn: a codegen template may not contain a literal `{}`.
## Every brace pair in a template is read as a parameter placeholder - by the reverse-lifter, which
## turns each one into a named regex capture - so an empty pair compiles to `(?<>.+?)` and makes the
## whole pattern invalid, spamming the console on every import. Build the empty dictionary with
## `Dictionary()` instead.
static func _preview_table_rolls_template() -> String:
	return "\n".join(PackedStringArray([
		"var __tbl_{uid}: Variant = {table}",
		"var __tbl_from_{uid}: String = str(__tbl_{uid}) if __tbl_{uid} is String else \"\"",
		"if __tbl_{uid} is String:",
		"\t__tbl_{uid} = load(__tbl_{uid}) if ResourceLoader.exists(__tbl_{uid}) else null",
		"var __tbl_src_{uid}: Variant = (__tbl_{uid} as Object).get(\"entries\") if __tbl_{uid} is Object else __tbl_{uid}",
		"var __tbl_rows_{uid}: Array = []",
		"if __tbl_src_{uid} is Dictionary:",
		"\tfor __tbl_key_{uid}: Variant in (__tbl_src_{uid} as Dictionary):",
		"\t\t__tbl_rows_{uid}.append([str(__tbl_key_{uid}), maxf(float((__tbl_src_{uid} as Dictionary)[__tbl_key_{uid}]), 0.0)])",
		"elif __tbl_src_{uid} is Array:",
		"\tfor __tbl_entry_{uid}: Variant in (__tbl_src_{uid} as Array):",
		"\t\tvar __tbl_dict_{uid}: Dictionary = __tbl_entry_{uid} if __tbl_entry_{uid} is Dictionary else Dictionary()",
		"\t\tvar __tbl_name_{uid}: String = str(__tbl_dict_{uid}.get(\"value\", __tbl_dict_{uid}.get(\"item\", __tbl_dict_{uid}.get(\"id\", \"entry %d\" % __tbl_rows_{uid}.size()))))",
		"\t\t__tbl_rows_{uid}.append([__tbl_name_{uid}, maxf(float(__tbl_dict_{uid}.get(\"weight\", 0.0)), 0.0)])",
		"var __tbl_total_{uid}: float = 0.0",
		"for __tbl_row_{uid}: Array in __tbl_rows_{uid}:",
		"\t__tbl_total_{uid} += float(__tbl_row_{uid}[1])",
		"var __tbl_out_{uid}: PackedStringArray = PackedStringArray()",
		"__tbl_out_{uid}.append(\"Table roll preview - %d rolls, seed %d\" % [maxi(int({rolls}), 0), int({seed})])",
		"if __tbl_total_{uid} <= 0.0:",
		"\tif __tbl_{uid} == null and not __tbl_from_{uid}.is_empty():",
		"\t\t__tbl_out_{uid}.append(\"(no table at %s - nothing to roll)\" % __tbl_from_{uid})",
		"\telse:",
		"\t\t__tbl_out_{uid}.append(\"(no entry has a weight above zero - nothing to roll)\")",
		"else:",
		"\tvar __tbl_rng_{uid} := RandomNumberGenerator.new()",
		"\t__tbl_rng_{uid}.seed = int({seed})",
		"\tvar __tbl_hits_{uid}: PackedInt32Array = PackedInt32Array()",
		"\t__tbl_hits_{uid}.resize(__tbl_rows_{uid}.size())",
		"\tfor __tbl_i_{uid}: int in maxi(int({rolls}), 0):",
		"\t\tvar __tbl_pick_{uid}: float = __tbl_rng_{uid}.randf() * __tbl_total_{uid}",
		"\t\tvar __tbl_walk_{uid}: float = 0.0",
		"\t\tfor __tbl_j_{uid}: int in __tbl_rows_{uid}.size():",
		"\t\t\t__tbl_walk_{uid} += float((__tbl_rows_{uid}[__tbl_j_{uid}] as Array)[1])",
		"\t\t\tif __tbl_pick_{uid} < __tbl_walk_{uid}:",
		"\t\t\t\t__tbl_hits_{uid}[__tbl_j_{uid}] += 1",
		"\t\t\t\tbreak",
		"\t__tbl_out_{uid}.append(\"entry | rolled | expected | delta\")",
		"\tfor __tbl_k_{uid}: int in __tbl_rows_{uid}.size():",
		"\t\tvar __tbl_got_{uid}: float = 100.0 * float(__tbl_hits_{uid}[__tbl_k_{uid}]) / float(maxi(int({rolls}), 1))",
		"\t\tvar __tbl_want_{uid}: float = 100.0 * float((__tbl_rows_{uid}[__tbl_k_{uid}] as Array)[1]) / __tbl_total_{uid}",
		"\t\t__tbl_out_{uid}.append(\"%s | %.2f%% | %.2f%% | %+.2f%%\" % [str((__tbl_rows_{uid}[__tbl_k_{uid}] as Array)[0]), __tbl_got_{uid}, __tbl_want_{uid}, __tbl_got_{uid} - __tbl_want_{uid}])",
		"print(\"\\n\".join(__tbl_out_{uid}))",
		"if not str({save_path}).is_empty():",
		"\tvar __tbl_file_{uid} := FileAccess.open({save_path}, FileAccess.WRITE)",
		"\tif __tbl_file_{uid} != null:",
		"\t\t__tbl_file_{uid}.store_string(\"\\n\".join(__tbl_out_{uid}) + \"\\n\")",
		"\t\t__tbl_file_{uid}.close()",
	]))


## Preview Table Rolls, the successor: the same report and the same words, reading a table of today as well. A
## table resource is asked for its typed list first (`drops`, `outcomes`, `rarity_tiers`) and then the older
## `entries`, rows of both counted when a file holds both; a row is a Dictionary (an older row) or an entry
## resource, and its name is its value, item, id or name. A plain Dictionary of value to weight, a path and a
## resource of the project's own with an `entries` list read as they always did.
static func _preview_table_rolls_rows_template() -> String:
	return "\n".join(PackedStringArray([
		"var __tbl_{uid}: Variant = {table}",
		"var __tbl_from_{uid}: String = str(__tbl_{uid}) if __tbl_{uid} is String else \"\"",
		"if __tbl_{uid} is String:",
		"\t__tbl_{uid} = load(__tbl_{uid}) if ResourceLoader.exists(__tbl_{uid}) else null",
		"var __tbl_srcs_{uid}: Array = []",
		"if __tbl_{uid} is Object:",
		"\tfor __tbl_list_{uid}: String in [\"drops\", \"outcomes\", \"rarity_tiers\", \"entries\"]:",
		"\t\tvar __tbl_got_list_{uid}: Variant = (__tbl_{uid} as Object).get(__tbl_list_{uid})",
		"\t\tif __tbl_got_list_{uid} is Array:",
		"\t\t\t__tbl_srcs_{uid}.append(__tbl_got_list_{uid})",
		"else:",
		"\t__tbl_srcs_{uid}.append(__tbl_{uid})",
		"var __tbl_rows_{uid}: Array = []",
		"for __tbl_src_{uid}: Variant in __tbl_srcs_{uid}:",
		"\tif __tbl_src_{uid} is Dictionary:",
		"\t\tfor __tbl_key_{uid}: Variant in (__tbl_src_{uid} as Dictionary):",
		"\t\t\t__tbl_rows_{uid}.append([str(__tbl_key_{uid}), maxf(float((__tbl_src_{uid} as Dictionary)[__tbl_key_{uid}]), 0.0)])",
		"\telif __tbl_src_{uid} is Array:",
		"\t\tfor __tbl_entry_{uid}: Variant in (__tbl_src_{uid} as Array):",
		"\t\t\tvar __tbl_dict_{uid}: Dictionary = Dictionary()",
		"\t\t\tif __tbl_entry_{uid} is Dictionary:",
		"\t\t\t\t__tbl_dict_{uid} = __tbl_entry_{uid}",
		"\t\t\telif __tbl_entry_{uid} is Object:",
		"\t\t\t\tfor __tbl_field_{uid}: String in [\"value\", \"item\", \"id\", \"name\", \"weight\"]:",
		"\t\t\t\t\tvar __tbl_held_{uid}: Variant = (__tbl_entry_{uid} as Object).get(__tbl_field_{uid})",
		"\t\t\t\t\tif __tbl_held_{uid} != null:",
		"\t\t\t\t\t\t__tbl_dict_{uid}[__tbl_field_{uid}] = __tbl_held_{uid}",
		"\t\t\tvar __tbl_name_{uid}: String = str(__tbl_dict_{uid}.get(\"value\", __tbl_dict_{uid}.get(\"item\", __tbl_dict_{uid}.get(\"id\", __tbl_dict_{uid}.get(\"name\", \"entry %d\" % __tbl_rows_{uid}.size())))))",
		"\t\t\t__tbl_rows_{uid}.append([__tbl_name_{uid}, maxf(float(__tbl_dict_{uid}.get(\"weight\", 0.0)), 0.0)])",
		"var __tbl_total_{uid}: float = 0.0",
		"for __tbl_row_{uid}: Array in __tbl_rows_{uid}:",
		"\t__tbl_total_{uid} += float(__tbl_row_{uid}[1])",
		"var __tbl_out_{uid}: PackedStringArray = PackedStringArray()",
		"__tbl_out_{uid}.append(\"Table roll preview - %d rolls, seed %d\" % [maxi(int({rolls}), 0), int({seed})])",
		"if __tbl_total_{uid} <= 0.0:",
		"\tif __tbl_{uid} == null and not __tbl_from_{uid}.is_empty():",
		"\t\t__tbl_out_{uid}.append(\"(no table at %s - nothing to roll)\" % __tbl_from_{uid})",
		"\telse:",
		"\t\t__tbl_out_{uid}.append(\"(no entry has a weight above zero - nothing to roll)\")",
		"else:",
		"\tvar __tbl_rng_{uid} := RandomNumberGenerator.new()",
		"\t__tbl_rng_{uid}.seed = int({seed})",
		"\tvar __tbl_hits_{uid}: PackedInt32Array = PackedInt32Array()",
		"\t__tbl_hits_{uid}.resize(__tbl_rows_{uid}.size())",
		"\tfor __tbl_i_{uid}: int in maxi(int({rolls}), 0):",
		"\t\tvar __tbl_pick_{uid}: float = __tbl_rng_{uid}.randf() * __tbl_total_{uid}",
		"\t\tvar __tbl_walk_{uid}: float = 0.0",
		"\t\tfor __tbl_j_{uid}: int in __tbl_rows_{uid}.size():",
		"\t\t\t__tbl_walk_{uid} += float((__tbl_rows_{uid}[__tbl_j_{uid}] as Array)[1])",
		"\t\t\tif __tbl_pick_{uid} < __tbl_walk_{uid}:",
		"\t\t\t\t__tbl_hits_{uid}[__tbl_j_{uid}] += 1",
		"\t\t\t\tbreak",
		"\t__tbl_out_{uid}.append(\"entry | rolled | expected | delta\")",
		"\tfor __tbl_k_{uid}: int in __tbl_rows_{uid}.size():",
		"\t\tvar __tbl_got_{uid}: float = 100.0 * float(__tbl_hits_{uid}[__tbl_k_{uid}]) / float(maxi(int({rolls}), 1))",
		"\t\tvar __tbl_want_{uid}: float = 100.0 * float((__tbl_rows_{uid}[__tbl_k_{uid}] as Array)[1]) / __tbl_total_{uid}",
		"\t\t__tbl_out_{uid}.append(\"%s | %.2f%% | %.2f%% | %+.2f%%\" % [str((__tbl_rows_{uid}[__tbl_k_{uid}] as Array)[0]), __tbl_got_{uid}, __tbl_want_{uid}, __tbl_got_{uid} - __tbl_want_{uid}])",
		"print(\"\\n\".join(__tbl_out_{uid}))",
		"if not str({save_path}).is_empty():",
		"\tvar __tbl_file_{uid} := FileAccess.open({save_path}, FileAccess.WRITE)",
		"\tif __tbl_file_{uid} != null:",
		"\t\t__tbl_file_{uid}.store_string(\"\\n\".join(__tbl_out_{uid}) + \"\\n\")",
		"\t\t__tbl_file_{uid}.close()",
	]))



## Write Version Stamp. The parity covenant forbids nondeterministic EMISSION, so nothing about the
## build is baked into the generated code: the code asks the clock at run time, which is also what a
## build stamp actually wants. ConfigFile because the game reads it back in three lines and it stays
## readable in a diff. The save error is READ, not discarded: a stamp aimed at a folder that does not
## exist (or a read-only res:// in a CI export) would otherwise write nothing at all while the export
## reported success, and the game would ship reading a stale stamp.
static func _write_version_stamp_template() -> String:
	return "\n".join(PackedStringArray([
		"var __stamp_{uid} := ConfigFile.new()",
		"__stamp_{uid}.set_value(\"build\", \"version\", {version})",
		"__stamp_{uid}.set_value(\"build\", \"stamped_at\", Time.get_datetime_string_from_system(true))",
		"var __stamp_err_{uid} := __stamp_{uid}.save({path})",
		"if __stamp_err_{uid} != OK:",
		"\tpush_warning(\"[Write Version Stamp] Could not write %s (%s) - the build carries no stamp.\" % [{path}, error_string(__stamp_err_{uid})])",
	]))
