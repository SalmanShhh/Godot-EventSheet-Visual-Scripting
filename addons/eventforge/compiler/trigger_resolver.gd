# EventForge - Trigger resolver
# Maps EventForge trigger IDs to generated GDScript function signatures, and - for
# signal-backed triggers - to the signal that must be connected in `_ready` (the compiler
# emits the connection; handlers used to be generated but never connected). Custom signal
# triggers from reflection providers use the "signal:<name>" id convention, with their
# argument signature baked onto the event as `trigger_args` at apply time.
@tool
class_name EventSheetTriggerResolver
extends RefCounted

## The four group-filtered touch triggers, read through the one file every reader of them shares.
## Loaded by path rather than by class name so this resolver stays usable before the editor's class
## cache has seen the new script.
const CollisionFilters := preload("res://addons/eventforge/registration/collision_filters.gd")

## The eight EDGE triggers - the step a standing state changed - read through the one file every
## reader of them shares. Loaded by path for the same reason the filters are.
const CollisionEdges := preload("res://addons/eventforge/registration/collision_edges.gd")


## The trigger id a TOP-LEVEL event actually compiles as. A blank event - no trigger picked - means
## in an event sheet exactly what it looks like: it runs every tick, so it compiles as the every-tick
## trigger would, conditions and all. Nothing is stored on the row (a blank event stays blank on
## disk); this is only the compiler's reading of "blank".
const EVERY_TICK_TRIGGER_ID: String = "OnProcess"

## The vocabulary module the every-tick trigger belongs to. A blank event borrows it too, so a blank
## event and an every-tick event picked from the list group into the SAME handler instead of asking
## for two `_process` functions (which would not parse).
const EVERY_TICK_TRIGGER_PROVIDER_ID: String = "Core"


## The trigger id to compile an event with, resolving a blank trigger to the every-tick one.
static func effective_trigger_id(event: EventRow) -> String:
	return event.trigger_id if not event.trigger_id.is_empty() else EVERY_TICK_TRIGGER_ID


## Returns a stable trigger-group key. The source path is part of the key because the same
## signal from different source nodes needs different handlers.
static func get_trigger_key(event: EventRow) -> String:
	var trigger_id: String = effective_trigger_id(event)
	var provider_id: String = event.trigger_provider_id
	if event.trigger_id.is_empty():
		provider_id = EVERY_TICK_TRIGGER_PROVIDER_ID
	if CollisionEdges.is_edge(trigger_id):
		# An edge is a MOMENT of a callback, not a callback of its own: landing is a moment of the
		# physics step, a first overlap a moment of the arrival signal. So an edge event groups into
		# the handler that callback already owns - two functions of one name would not parse - and
		# which moment it answers is the gate condition under it, which is a term of its own `if`.
		trigger_id = CollisionEdges.host_trigger_for(trigger_id)
	if trigger_id == MENU_TRIGGER_ID:
		# Every item of ONE menu shares a single handler, for the same reason every notification
		# shares `_notification`: the engine calls one function with the id that was chosen, and which
		# item an event answers is a case inside it. The menu is therefore part of the key, and the
		# item is not.
		return "%s::%s::%s" % [provider_id, trigger_id, menu_variable_of(event)]
	if trigger_id == ANIMATION_EVENT_TRIGGER_ID:
		# Two animation events with different names are two functions the track can call, so the
		# name is part of the key. Two rows sharing a name are one function, which is what lets a
		# single "hit" key drive several things.
		return "%s::%s::%s" % [provider_id, trigger_id, animation_event_name_of(event)]
	if trigger_id == STATE_ENTERING_TRIGGER_ID or trigger_id == STATE_LEAVING_TRIGGER_ID:
		# One object's own state, for exactly the reason the game's mode below shares a handler: the
		# object raises one signal for a change, and two same-named functions do not parse.
		trigger_id = "OnStateChanged"
	if trigger_id == MODE_ENTERING_TRIGGER_ID or trigger_id == MODE_LEAVING_TRIGGER_ID:
		# Entering and leaving are ONE handler: the engine raises one signal for a change, and two
		# same-named functions do not parse. Which mode each row is about, and which side of the
		# change it answers, become the tests inside it - which is also what lets the emitter put
		# every leaving row before every entering one.
		trigger_id = "OnModeChanged"
	if trigger_id.begins_with(NOTIFICATION_PREFIX):
		# Every notification a sheet reacts to shares ONE `_notification` handler: the engine calls
		# that single function for every notification, and two same-named functions do not parse.
		# Which notification an event wants rides on its own id and becomes a case inside the handler.
		trigger_id = "OnNotification"
	if CollisionFilters.is_filtered(trigger_id):
		# Two filters on the same signal are two FUNCTIONS, not two halves of one: each opens with
		# its own early return, and a single function cannot hold two of those. The group is
		# therefore part of the key, exactly as an animation event's name is.
		#
		# The SIGNAL replaces the id in the key, not the id itself: "On collision with" and "On
		# overlap with" are one engine signal read from the blocking and the noticing side, so two
		# such rows on one node and one group are two halves of ONE handler. Keying them apart would
		# ask for the same function name twice, which does not parse.
		#
		# And the group rides in the key as its HANDLER SUFFIX rather than as the text the row holds,
		# because the suffix is what names the function below. Keyed on the raw text, `"enemies"` and
		# `&"enemies"` are two keys that resolve to one name - two `func _on_body_entered_enemies` and
		# two identical connect lines in one file, which does not parse. One normalisation, both
		# readings.
		return "%s::%s::%s::%s" % [provider_id,
			str((CollisionFilters.FILTERED_TRIGGERS[trigger_id] as Dictionary)["stem"]),
			event.trigger_source_path,
			CollisionFilters.handler_suffix(CollisionFilters.group_of(event))]
	# A plain signal handler is the signal and the object it comes off, whoever made the event: a
	# picked one names a pack and marks a global `autoload:`, one read back from the file has neither
	# and may carry another id (On Signal, a built-in trigger). Kept apart, `_ready` connects twice.
	# A line with a flag or a bind is a handler of its own: an event joining a one-shot would run once.
	var signature: Dictionary = resolve_trigger(event)
	var signal_name: String = str(signature.get("signal_name", ""))
	var asked: String = str(event.get_meta("__source_connect_line", "")).strip_edges().get_slice(".connect(", 1).trim_suffix(")")
	if not signal_name.is_empty() and str(signature.get("function_name", "")) == "_on%s_%s" % [
			_identifier_for_source(event.trigger_source_path.strip_edges(), event.readable_handler_name), signal_name]:
		if not asked.is_empty() and not asked.is_valid_identifier():
			return "%s::%s::%s::kept" % [provider_id, trigger_id, event.trigger_source_path]
		return "::signal:%s::%s" % [signal_name, _connected_object(event)]
	return "%s::%s::%s" % [provider_id, trigger_id, event.trigger_source_path]


## The object a plain signal handler is connected to, spelled one way. A bare name on the file's own
## connect line is a global or a variable, which a child node of the same name is not.
static func _connected_object(event: EventRow) -> String:
	var source: String = event.trigger_source_path.strip_edges()
	if source == "self":
		return ""
	var line: String = str(event.get_meta("__source_connect_line", "")).strip_edges()
	if not source.is_empty() and not source.begins_with("%") and line.begins_with(source + "."):
		return "autoload:" + source
	return source


## The trigger every menu item's event carries. The menu it belongs to and the item's id ride in
## its trigger params, because both of them are things the author typed rather than parts of the id.
const MENU_TRIGGER_ID: String = "OnMenuItemChosen"

## The trigger an animation's method track raises. The event's NAME is what the track calls, so
## it rides in the trigger params and becomes part of the handler name (and of the trigger key: two
## differently named animation events are two different functions, not two halves of one).
const ANIMATION_EVENT_TRIGGER_ID: String = "OnAnimationEvent"


## The plain-words event name an animation-event row carries ("hit frame"), "" for any other
## trigger. Blank falls back to "event" so a half-filled row still compiles to something callable.
static func animation_event_name_of(event: EventRow) -> String:
	if effective_trigger_id(event) != ANIMATION_EVENT_TRIGGER_ID:
		return ""
	var named: String = str(event.trigger_params.get("event_name", "")).strip_edges()
	return named if not named.is_empty() else "event"


## The function an animation's method track calls for an event name: "hit frame" -> `_on_hit_frame`.
## Everything about the name that is not an identifier collapses to an underscore, so the words the
## author typed and the function the track must name can never disagree.
static func animation_event_handler_name(event_name: String) -> String:
	var safe: String = ""
	for index: int in range(event_name.length()):
		var glyph: String = event_name[index]
		var is_letter: bool = glyph.to_lower() != glyph.to_upper()
		safe += glyph if (is_letter or glyph.is_valid_int() or glyph == "_") else "_"
	safe = safe.to_snake_case().strip_edges().lstrip("_").rstrip("_")
	while safe.contains("__"):
		safe = safe.replace("__", "_")
	return "_on_%s" % (safe if not safe.is_empty() else "event")

## The trigger source path the seven connection triggers carry, expanded by the emitter into the
## `multiplayer.` prefix of their `_ready` connect line. A global source like "@tree" / "@window"
## rather than a node path, because `multiplayer` is the scene tree's own MultiplayerAPI and there is
## no node to look up.
const MULTIPLAYER_SOURCE: String = "@multiplayer"


## The `member:` source-path prefix a menu handler is connected through. A menu is a VARIABLE of the
## script, not a node the sheet looked up by path, so the `_ready` line that wires it reads
## `sheet_popup.id_pressed.connect(...)` - the spelling every hand-written menu already uses.
const MEMBER_SOURCE_PREFIX: String = "member:"


## The parameter a blend tree keeps its state machine's playback object under. Frozen alongside the
## rows that write it: the travel and jump verbs address the same string.
const PLAYBACK_PARAMETER: String = "parameters/playback"


## The source a state-machine trigger connects through, as a `member:` expression rather than as a
## node path - because the signal is not on the AnimationTree node at all. It is on the playback
## object the tree keeps under `parameters/playback`, so the `_ready` line has to reach through the
## tree to it: `get_node("Anim").get("parameters/playback").state_started.connect(...)`, or the bare
## `get("parameters/playback")...` when the sheet IS the tree. The `member:` prefix is the seam for
## exactly this - a source that is an EXPRESSION of the script rather than a node it looks up.
static func playback_source(source_path: String) -> String:
	var reach: String = "get(\"%s\")" % PLAYBACK_PARAMETER
	if not source_path.strip_edges().is_empty():
		reach = "get_node(\"%s\").%s" % [source_path.strip_edges(), reach]
	return "%s%s" % [MEMBER_SOURCE_PREFIX, reach]


## The menu variable a menu-item event names, "" for any other trigger.
static func menu_variable_of(event: EventRow) -> String:
	if effective_trigger_id(event) != MENU_TRIGGER_ID:
		return ""
	return str(event.trigger_params.get("menu", "")).strip_edges()


## The item id a menu-item event answers, "" for any other trigger.
static func menu_item_id_of(event: EventRow) -> String:
	if effective_trigger_id(event) != MENU_TRIGGER_ID:
		return ""
	return str(event.trigger_params.get("item", "")).strip_edges()


## The handler name a menu's events share: `_on_<menu>_id_pressed`, with the menu's own spelling
## reduced to a safe identifier fragment (`_dock._view_menu` -> `dock_view_menu`).
static func menu_handler_name(menu_variable: String) -> String:
	var bare: String = menu_variable.strip_edges().replace("self.", "").replace(".", "_").lstrip("_")
	return "_on_%s_id_pressed" % (bare if not bare.is_empty() else "menu")


## The two triggers that answer a change of the game's mode. They share one handler and therefore
## one key; the mode each row names rides in its trigger params, as the menu's item does.
const MODE_ENTERING_TRIGGER_ID: String = "OnEnteringMode"
const MODE_LEAVING_TRIGGER_ID: String = "OnLeavingMode"

## And the two that answer a change of ONE OBJECT's own state. Same shape one level down: they share
## a handler and therefore a key, and the state each row names rides in its trigger params.
const STATE_ENTERING_TRIGGER_ID: String = "OnEnteringState"
const STATE_LEAVING_TRIGGER_ID: String = "OnLeavingState"

## The two triggers that answer a node joining or leaving a group. Unlike the pairs above they do
## NOT share a handler: they ride two different scene-tree signals, so each has its own function.
## Spelled here rather than reached for through the module, because the resolver is on the compiler's
## boot path and naming a registration module from it would drag the whole vocabulary in.
const GROUP_JOINS_TRIGGER_ID: String = "OnNodeJoinsGroup"
const GROUP_LEAVES_TRIGGER_ID: String = "OnNodeLeavesGroup"


## Trigger ids of the form "OnNotification:<NAME>" - one per engine notification constant a sheet
## reacts to (NAME is the constant without its `NOTIFICATION_` prefix stripped: the id carries the
## full constant, so the emitted case is the constant itself).
const NOTIFICATION_PREFIX: String = "OnNotification:"


## The notification constant an "OnNotification:<NAME>" event names, or "" for any other trigger.
static func notification_constant_for(trigger_id: String) -> String:
	if not trigger_id.begins_with(NOTIFICATION_PREFIX):
		return ""
	return trigger_id.substr(NOTIFICATION_PREFIX.length())


## The trigger id whose SIGNATURE this event compiles under. It is the event's own id for every
## trigger but the eight edges, each of which is a moment of a callback something else already owns
## and therefore shares that callback's handler (see get_trigger_key, which groups them the same way
## for the same reason).
static func _handler_trigger_id(event: EventRow) -> String:
	var trigger_id: String = effective_trigger_id(event)
	if CollisionEdges.is_edge(trigger_id):
		return CollisionEdges.host_trigger_for(trigger_id)
	return trigger_id


## Resolves trigger metadata for code generation:
## - function_name/args: the handler signature to emit
## - signal_name: non-empty for signal-backed triggers (the compiler emits
##   `<source>.<signal_name>.connect(<function_name>)` in `_ready`)
## - source_path: the node whose signal fires ("" = self); baked into the handler name so
##   "On landed (Platform)" and "On landed (Boss)" coexist.
static func resolve_trigger(event: EventRow, keep_number: bool = false) -> Dictionary:
	var source_path: String = event.trigger_source_path.strip_edges()
	var source_token: String = _identifier_for_source(source_path, event.readable_handler_name and not keep_number)
	match _handler_trigger_id(event):
		"OnReady":
			return _lifecycle("_ready", "")
		"OnProcess":
			return _lifecycle("_process", "delta: float")
		"OnPhysicsProcess":
			return _lifecycle("_physics_process", "delta: float")
		"OnInput":
			return _lifecycle("_input", "event: InputEvent")
		"OnUnhandledInput":
			return _lifecycle("_unhandled_input", "event: InputEvent")
		"OnUnhandledKeyInput":
			return _lifecycle("_unhandled_key_input", "event: InputEvent")
		"OnInputEvent":
			# Input that landed ON this body: the collision shape the click hit rides along, so
			# the handler can tell which part of the object was picked.
			return _lifecycle("_input_event", "viewport: Viewport, event: InputEvent, shape_idx: int")
		"OnControlInput":
			# Input that landed on this UI element, after the global handlers passed on it.
			return _lifecycle("_gui_input", "event: InputEvent")
		"OnDraw":
			# The object's own paint pass. Runs when the node is asked to redraw (`queue_redraw()`),
			# which is why it classifies as a reaction rather than a per-frame tick below.
			return _lifecycle("_draw", "")
		"OnEnterTree":
			return _lifecycle("_enter_tree", "")
		"OnExitTree":
			return _lifecycle("_exit_tree", "")
		"OnRetired":
			# Retiring and destroying leave by the same door: a pool takes a node back by removing it
			# from the tree, and a free takes it out of the tree as well, so the node's own
			# `tree_exiting` is raised for either. A connection rather than the `_exit_tree` virtual
			# beside it, so a sheet can hear about its retirement without spending the one override
			# every script has. That door is also the way a node leaves to be REPARENTED and the way
			# a pool hands one out again, so the handler opens with the guard `retire_guard_lines`
			# below writes - the signal says "left the tree", and the guard is what makes the handler
			# say "retired".
			return _signal_backed("_on%s_retired" % source_token, "", "tree_exiting", source_path)
		"OnSpawnSkipped":
			# The answer a spawn row gives when the arena was full. A plain signal the sheet declares
			# for itself (`signal spawn_skipped(scene)`), which is why nothing here invents a name:
			# the spawn row emits it and this connects the handler to it.
			return _signal_backed("_on%s_spawn_skipped" % source_token, "scene: PackedScene",
				"spawn_skipped", source_path)
		"OnWorldLookBlended":
			# The moment a whole world finished crossing over to a saved look. Built exactly like the
			# skipped spawn above and for the same reason: a plain signal the sheet declares for
			# itself (`signal world_look_blended(look)`), raised by the blend and connected here, so
			# nothing invents a name and both halves are ordinary Godot.
			return _signal_backed("_on%s_world_look_blended" % source_token, "look: String",
				"world_look_blended", source_path)
		"OnSequenceStep":
			# A cell the sequencer's play head crossed. The same plain-signal shape as the two above:
			# the sheet declares `signal sequence_stepped(track, step, name)`, the head raises it and
			# this connects the handler, so a rhythm is answered with ordinary Godot.
			return _signal_backed("_on%s_sequence_stepped" % source_token,
				"track: String, step: int, name: String", "sequence_stepped", source_path)
		"OnEditorRun":
			return _lifecycle("_run", "")
		"OnCommandToolRun":
			# A command tool is a SceneTree script: the engine builds it and that IS the program,
			# so `_init` is not "on created" the way it is on a node - it is the whole run. Same
			# reasoning as OnPluginEnabled sharing _enter_tree: one engine callback, a different name
			# because a reader of a command tool is looking for a different idea. The reading side
			# already files a SceneTree script's `_init` under "Command tool ▸ On run", so a tool
			# authored from this row and one typed by hand are the same file.
			return _lifecycle("_init", "")
		"OnProjectExport":
			# The project-export bake step. Not an engine virtual: the editor's export hook calls this
			# function by name on the compiled Editor Tool script (that is the whole seam), and hands it
			# the two facts a bake step needs - whether the export is a debug build, and the preset's
			# feature tags. Plain GDScript on both sides, so the emitted script keeps zero plugin
			# dependency and simply does nothing when nobody calls it.
			return _lifecycle("_on_project_export", "is_debug: bool, features: PackedStringArray")
		"OnFileImported":
			# The import reaction, built the same way and for the same reasons as the bake step above:
			# not an engine virtual, but a plain named function the editor's import hook calls with the
			# paths that just landed. A plain function is also what lets an opened tool read back - a
			# connection spelled through EditorInterface would strand the whole handler as code.
			return _lifecycle("_on_files_imported", "paths: PackedStringArray")
		"OnNoiseHeard":
			# The receiving half of Make Noise. Not an engine virtual and deliberately not a
			# signal either: the noise maker walks the listening group and CALLS this by name, which
			# is the only spelling that works when the listeners are not connected to anything and
			# come and go with the level. Plain GDScript on both sides, so a compiled guard has zero
			# plugin dependency and simply never runs when nothing makes a noise.
			return _lifecycle("hear", "at: Variant")
		"OnAlerted":
			# The receiving half of Alert Enemies Within, built exactly like On Noise Heard above
			# and for the same reason: the alerter walks the group and CALLS this by name, because the
			# enemies of a level are not connected to anything and come and go with it.
			return _lifecycle("alerted", "who: Variant")
		"OnLockedDoorTried":
			# The door's own answer to being tried without its key. Try Door calls it by name on
			# the door, so the handler is a plain function taking the key that was wanted - no signal
			# to connect, and a door with no such event simply has nothing to run.
			return _lifecycle("locked_door_tried", "key: Variant")
		"OnPluginEnabled":
			# An EditorPlugin's `_enter_tree` is not "on created" - it is the moment the plugin was
			# switched on, which is when a plugin hangs its dock and adds its menu items. Same function
			# as OnEnterTree, a different name because a reader of a plugin looks for a different idea.
			return _lifecycle("_enter_tree", "")
		"OnPluginDisabled":
			return _lifecycle("_exit_tree", "")
		"OnEditorObjectSelected":
			return _lifecycle("_edit", "object: Object")
		"OnDrawOver2DViewport":
			return _lifecycle("_forward_canvas_draw_over_viewport", "overlay: Control")
		"On2DViewportInput":
			# The one editor virtual that ANSWERS: true means this plugin consumed the input and the
			# viewport must not also act on it. The handler therefore carries a `bool` return type, and
			# an event that never returns would not parse - which is why the starter ends with a return.
			return _lifecycle("_forward_canvas_gui_input", "event: InputEvent", "bool")
		"OnDrawGizmo":
			return _lifecycle("_redraw", "")
		"OnLookBuilt":
			# The three functions Godot's Inspector calls on an Inspector look (a script extending
			# EventSheetInspectorLook). Plain functions on both sides: the base class calls them by name.
			return _lifecycle("_look_built", "")
		"OnValueShown":
			return _lifecycle("_value_shown", "value: Variant")
		"OnValueChangedFromOutside":
			return _lifecycle("_value_changed_from_outside", "value: Variant")
		"OnTestStart":
			# A Test sheet's start. Signal-backed on the sheet itself: the sheet declares
			# `signal test_started(test_name: String)` (the compiler emits it for a test sheet) and a
			# runner emits it with the test's name, so the trigger has a real signal behind it and the
			# name arrives as the handler's argument - not a bare hook nobody can raise by hand.
			return _signal_backed("_on_test_started", "test_name: String", "test_started", "")
		MODE_ENTERING_TRIGGER_ID, MODE_LEAVING_TRIGGER_ID:
			# The game's mode changed. Signal-backed on the sheet itself, like the two above: the
			# Edit modes dialog declares `signal mode_changed(from_mode: int, to_mode: int)` and the
			# Go to / Push rows emit it, so both halves of the question - what we left and what we
			# are entering - arrive as the handler's arguments.
			return _signal_backed("_on_mode_changed", "from_mode: int, to_mode: int", "mode_changed", "")
		STATE_ENTERING_TRIGGER_ID, STATE_LEAVING_TRIGGER_ID:
			# This object's own state changed. Signal-backed on the sheet itself, exactly like the
			# game's mode above: the Declare states dialog writes `signal state_changed(from_state:
			# int, to_state: int)` and the `state` variable's own setter emits it, so both halves of
			# the question - what we left and what we are entering - arrive as the handler's
			# arguments and a hand-written assignment announces itself too.
			return _signal_backed("_on_state_changed", "from_state: int, to_state: int",
				"state_changed", "")
		"OnSomethingWentWrong":
			# A script error, anywhere in the running game. Signal-backed on the sheet itself the same
			# way the test start is: the compiler declares `signal something_went_wrong(report)` and
			# emits a logger that announces each failing line to it once per run. It is not a debugger
			# feature - it ships, because the player is not in the editor.
			return _signal_backed("_on_something_went_wrong", "report: String", "something_went_wrong", "")
		"OnPostTick":
			# Godot's "post-tick": SceneTree.process_frame fires ONCE after every node's _process this
			# frame - for logic that must run after everything else updated (a camera that follows after
			# movement, end-of-frame cleanup). Connected on get_tree() (the "@tree" global source), not self.
			return _signal_backed("_on_post_tick", "", "process_frame", "@tree")
		"OnPhysicsPostTick":
			# The physics-tick sibling: SceneTree.physics_frame, after every _physics_process this step.
			return _signal_backed("_on_physics_post_tick", "", "physics_frame", "@tree")
		"OnLastOfCrowdDestroyed":
			# The scene tree's own node_removed signal, which fires as ANY node leaves and hands the
			# handler the node that is going. Which crowd an event is about is not part of the
			# connection - it is the gate condition applying the trigger adds underneath, so every
			# crowd on the sheet shares this one handler and each says its own question in the sheet.
			# Connected on get_tree() (the "@tree" global source), not self.
			return _signal_backed("_on_node_removed", "node: Node", "node_removed", "@tree")
		GROUP_JOINS_TRIGGER_ID:
			# The tree's own node_added, which fires as ANY node enters the world and hands the
			# handler the node that arrived. Which group the event is about is not part of the
			# connection - it is the Is In Group condition applying the trigger adds underneath, so
			# every group on the sheet shares this one handler and each says its own question in the
			# sheet. Connected on get_tree() (the "@tree" global source), not self.
			return _signal_backed("_on_node_joined_group", "node: Node", "node_added", "@tree")
		GROUP_LEAVES_TRIGGER_ID:
			# The departure half, on the tree's node_removed. Its own handler name rather than the
			# crowd trigger's `_on_node_removed`, because the two answer different questions off the
			# same signal and a shared function would put one event's body under the other's gate.
			return _signal_backed("_on_node_left_group", "node: Node", "node_removed", "@tree")
		"OnLocaleChanged":
			# The translation-changed NOTIFICATION (the engine has no signal for it):
			# compiles to the _notification virtual; applying the trigger auto-adds the
			# "Language Just Changed" gate condition so only that notification runs.
			return _lifecycle("_notification", "what: int")
		"OnProjectFilesChanged":
			# The editor's own file watcher: EditorInterface.get_resource_filesystem() reports
			# every import, move, delete and add through one signal. Connected on that global source
			# ("@editor_files"), not self - a tool script is not the filesystem.
			return _signal_backed("_on_project_files_changed", "", "filesystem_changed", "@editor_files")
		"OnPreferencesChanged":
			# The user changed something in Editor Settings. Same shape as the file watcher, on
			# the editor's settings object ("@editor_preferences").
			return _signal_backed("_on_preferences_changed", "", "settings_changed", "@editor_preferences")
		"OnCloseRequested":
			# The window's close button (X) / an app-quit request - for save-on-quit or a confirm dialog.
			# Connected on the root window (the "@window" global source), not self.
			return _signal_backed("_on_close_requested", "", "close_requested", "@window")
		"OnFilesDropped":
			# The player dragged files from their desktop onto the game window. The window itself
			# raises it, so it connects on the same "@window" global source the close request does -
			# `get_window().files_dropped.connect(...)`, which is the line a hand-written project
			# already writes. Desktop platforms only; a web or mobile build never raises it.
			return _signal_backed("_on_files_dropped", "files: PackedStringArray", "files_dropped", "@window")
		"OnFileChosen":
			# The two answers to an Ask row. There is no signal to connect: a chooser is another
			# window that answers minutes later, and the emitted Ask line routes both of its endings
			# into these two functions BY NAME - the native callback through a small lambda beside
			# it, the FileDialog fallback through its own two signals. So they compile to plain named
			# functions, exactly as an animation's method-track hook does.
			return _lifecycle("_on_file_chosen", "path: String")
		"OnAskCancelled":
			return _lifecycle("_on_ask_cancelled", "")
		"OnUnpackProgress":
			# The three answers an unpack raises, on the same seam as the two above and for the same
			# reason: the emitted ZIPReader loop calls them BY NAME as it goes, so there is nothing
			# to connect and nothing to await. A sheet with an unpack row and none of these does not
			# parse, which is the plainest way a missing answer can announce itself.
			return _lifecycle("_on_unpack_progress", "entries: int, bytes: int, total: int")
		"OnUnpackRefused":
			return _lifecycle("_on_unpack_refused", "entry: String, reason: String")
		"OnUnpackFinished":
			return _lifecycle("_on_unpack_finished", "entries: int, bytes: int, skipped: int")
		"OnRevealFinished":
			# The end of a typed line, on the same seam as the three above and for the same reason:
			# a rich text label's own `finished` signal is about the document being LOADED, not about
			# a reveal running out, so there is nothing to connect. The reveal's tween calls this
			# function BY NAME on its last callback, and Skip Reveal calls it directly, which is what
			# makes an early skip and a reveal that ran out the same moment.
			return _lifecycle("_on_reveal_finished", "")
		"OnPlayerJoined":
			# The seven things the connection itself says - five off MultiplayerAPI's own signals and
			# the two SceneMultiplayer adds for the handshake, all on the same property. They
			# connect on the "@multiplayer" global source (`multiplayer.` in the emitted line), not on
			# self and not on a node: `multiplayer` is a property every node already has, and it is the
			# spelling every hand-written multiplayer script uses - which is what lets the importer read
			# one back as this trigger instead of as a nameless helper.
			return _signal_backed("_on_player_joined", "id: int", "peer_connected", MULTIPLAYER_SOURCE)
		"OnPlayerLeft":
			return _signal_backed("_on_player_left", "id: int", "peer_disconnected", MULTIPLAYER_SOURCE)
		"OnJoinedTheHost":
			return _signal_backed("_on_joined_the_host", "", "connected_to_server", MULTIPLAYER_SOURCE)
		"OnJoinFailed":
			return _signal_backed("_on_join_failed", "", "connection_failed", MULTIPLAYER_SOURCE)
		"OnTheHostLeft":
			return _signal_backed("_on_the_host_left", "", "server_disconnected", MULTIPLAYER_SOURCE)
		"OnPlayerAuthenticating":
			# The handshake's two, on the same object. Each carries the peer id and nothing else -
			# the bytes the peer sent reach the auth callback, not the signal, so a second argument
			# here would be a connection Godot refuses at runtime.
			return _signal_backed("_on_player_authenticating", "id: int", "peer_authenticating", MULTIPLAYER_SOURCE)
		"OnAuthenticationFailed":
			return _signal_backed("_on_authentication_failed", "id: int", "peer_authentication_failed", MULTIPLAYER_SOURCE)
		"OnBodyEntered":
			return _signal_backed("_on%s_body_entered" % source_token, "body: Node", "body_entered", source_path)
		"OnAreaEntered":
			return _signal_backed("_on%s_area_entered" % source_token, "area: Area2D", "area_entered", source_path)
		"OnBodyExited":
			return _signal_backed("_on%s_body_exited" % source_token, "body: Node", "body_exited", source_path)
		"OnAreaExited":
			return _signal_backed("_on%s_area_exited" % source_token, "area: Area2D", "area_exited", source_path)
		"OnCollisionWithGroup", "OnCollisionWithGroup3D", "OnOverlapWithGroup", "OnOverlapWithGroup3D", \
				"OnStoppedCollidingWithGroup", "OnStoppedCollidingWithGroup3D", \
				"OnOverlapEndedWithGroup", "OnOverlapEndedWithGroup3D":
			# The same two engine signals the bare triggers above use. What makes these filtered is not
			# the connection but the FIRST LINE of the handler - an early return the compiler writes
			# from the group on the row - so the group rides in the handler's name, and two filters on
			# one signal end up in two functions instead of one that cannot say both.
			var filter: Dictionary = CollisionFilters.FILTERED_TRIGGERS[effective_trigger_id(event)]
			return _signal_backed("_on%s_%s%s" % [source_token, str(filter["stem"]),
				CollisionFilters.handler_suffix(CollisionFilters.group_of(event))],
				"body: Node", str(filter["signal"]), source_path)
		"OnTimeout":
			return _signal_backed("_on%s_timeout" % source_token, "", "timeout", source_path)
		"OnAnimationFinished":
			return _signal_backed("_on%s_animation_finished" % source_token, "anim_name: StringName", "animation_finished", source_path)
		"OnAnimationFrame":
			# The sprite says which frame it just moved to; WHICH frame the event answers is the
			# condition under it, exactly as a notification's constant is a case under `_notification`.
			# One handler per sprite, so every frame event on the same sprite shares it.
			return _signal_backed("_on%s_frame_changed" % source_token, "", "frame_changed", source_path)
		"OnAnimationReachedMarker":
			# The mixer says it has just been stepped; WHICH crossing the event answers is the
			# condition under it, exactly as the frame question is under On Animation Frame. One
			# handler per player, so every marker event on the same player shares it.
			return _signal_backed("_on%s_mixer_updated" % source_token, "", "mixer_updated", source_path)
		"OnAnimationStateEntered":
			# A state machine's two moments are signals on its PLAYBACK object rather than on the
			# tree node, so the connect line reaches through the tree to it - which is the line a
			# hand-written project writes to hear the same thing.
			return _signal_backed("_on%s_state_entered" % source_token, "state: StringName",
				"state_started", playback_source(source_path))
		"OnAnimationStateLeft":
			return _signal_backed("_on%s_state_left" % source_token, "state: StringName",
				"state_finished", playback_source(source_path))
		ANIMATION_EVENT_TRIGGER_ID:
			# An animation METHOD TRACK calls a function on the script by name - there is no signal
			# to connect, the animation itself is the caller. So the event compiles to that named
			# function and nothing else, the same way the noise hook above does: plain GDScript on both
			# sides, and a track that names it finds it.
			return _lifecycle(animation_event_handler_name(animation_event_name_of(event)), "")
		"OnSpawned":
			# The scene side's own three, on the NODE rather than on `multiplayer`: a spawner says
			# what it just made and what it just took away, a synchronizer says that new values landed.
			# Ordinary node signal triggers, so the `_ready` connect line reads exactly as a
			# hand-written `$Spawner.spawned.connect(...)` does.
			return _signal_backed("_on%s_spawned" % source_token, "node: Node", "spawned", source_path)
		"OnDespawned":
			return _signal_backed("_on%s_despawned" % source_token, "node: Node", "despawned", source_path)
		"OnSynchronized":
			return _signal_backed("_on%s_synchronized" % source_token, "", "synchronized", source_path)
		"OnButtonPressed":
			return _signal_backed("_on%s_pressed" % source_token, "", "pressed", source_path)
		"OnButtonToggled":
			return _signal_backed("_on%s_toggled" % source_token, "toggled_on: bool", "toggled", source_path)
		"OnParticlesFinished":
			return _signal_backed("_on%s_finished" % source_token, "", "finished", source_path)
		"OnTreeEntered":
			return _signal_backed("_on%s_tree_entered" % source_token, "", "tree_entered", source_path)
		"OnTreeExiting":
			return _signal_backed("_on%s_tree_exiting" % source_token, "", "tree_exiting", source_path)
		"OnTreeExited":
			return _signal_backed("_on%s_tree_exited" % source_token, "", "tree_exited", source_path)
		"OnRenamed":
			return _signal_backed("_on%s_renamed" % source_token, "", "renamed", source_path)
		"OnChildEnteredTree":
			return _signal_backed("_on%s_child_entered_tree" % source_token, "node: Node", "child_entered_tree", source_path)
		"OnChildExitingTree":
			return _signal_backed("_on%s_child_exiting_tree" % source_token, "node: Node", "child_exiting_tree", source_path)
		MENU_TRIGGER_ID:
			# One handler per MENU, connected to the menu variable itself. The item this event
			# answers becomes a case of that handler's `match id:` - see get_trigger_key and the
			# emitter, exactly as the notification triggers work.
			var menu_variable: String = menu_variable_of(event)
			return _signal_backed(menu_handler_name(menu_variable), "id: int", "id_pressed",
				"%s%s" % [MEMBER_SOURCE_PREFIX, menu_variable])
		"OnSignal":
			var signal_name: String = str(event.trigger_params.get("signal_name", "eventforge_signal"))
			return _signal_backed("_on%s_%s" % [source_token, signal_name], str(event.trigger_params.get("args", "")).strip_edges(), signal_name, source_path)
		_:
			# One engine notification. Every such event compiles into the SAME `_notification`
			# handler as a case of its `match what:` - see get_trigger_key and the emitter.
			if event.trigger_id.begins_with(NOTIFICATION_PREFIX):
				return _lifecycle("_notification", "what: int")
			# Custom signal triggers from reflection providers/addons ("signal:<name>").
			if event.trigger_id.begins_with("signal:"):
				var custom_signal: String = event.trigger_id.trim_prefix("signal:")
				return _signal_backed("_on%s_%s" % [source_token, custom_signal], event.trigger_args, custom_signal, source_path)
			return {"function_name": "", "args": "", "signal_name": "", "source_path": ""}

# ── Trigger tempo ───────────────────────────────────────────────────────
# The four TEMPO classes a trigger id falls into - HOW OFTEN the event runs, the #1 comprehension +
# perf fact, surfaced as a coloured badge on the row. Co-located with resolve_trigger ON PURPOSE so the
# two id censuses can never drift; trigger_tempo_exhaustiveness_test asserts every id resolve_trigger
# recognises also has a tempo class.
const TEMPO_EVERY_TICK := "every_tick"  # ⟳ runs every frame - the hot path
const TEMPO_INPUT := "input"            # ⌨ an input event
const TEMPO_ONCE := "once"              # ▶ runs once (setup)
const TEMPO_SIGNAL := "signal"          # ➜ reacts to a signal - the honest default


## Classifies a trigger id into its tempo class. Every-tick = per-frame lifecycle + the post-tick twins;
## input = the input handlers; once = _ready / editor-run; everything else - signal-backed triggers,
## "signal:<name>" custom signals, and any UNKNOWN id - is a signal (the honest default, matching the
## shipped green ➜ badge so unclassified ids never look broken).
static func tempo_class_for(trigger_id: String) -> String:
	match trigger_id:
		"OnProcess", "OnPhysicsProcess", "OnPostTick", "OnPhysicsPostTick", \
				"OnLanded", "OnLanded3D", "OnLeftTheGround", "OnLeftTheGround3D":
			# The two floor edges are moments of the physics step, so they are asked EVERY step even
			# though they answer on almost none of them. The badge says the tempo the event really
			# runs at, not the tempo it fires at, because that is the number a hot path is about.
			return TEMPO_EVERY_TICK
		"OnInput", "OnUnhandledInput", "OnUnhandledKeyInput", "OnInputEvent", "On2DViewportInput", \
				"OnControlInput":
			return TEMPO_INPUT
		"OnDrawOver2DViewport", "OnDrawGizmo":
			# A paint pass runs whenever the editor repaints that surface - the hot path of a tool.
			return TEMPO_EVERY_TICK
		"OnReady", "OnEditorRun", "OnCommandToolRun", "OnProjectExport", "OnFileImported", \
				"OnEnterTree", "OnExitTree", "OnPluginEnabled", "OnPluginDisabled":
			# The tree callbacks run once per lifetime of the object, like _ready does.
			return TEMPO_ONCE
		_:
			return TEMPO_SIGNAL


## ── On Retired: the one signal, and the line that makes it mean one thing ───────────────────────

## The trigger whose handler opens with the guard below.
const RETIRE_TRIGGER_ID: String = "OnRetired"

## The guard a lifted handler was found carrying, kept on the event so re-emission writes the
## author's own line back rather than the canonical one - and writes NOTHING where the author's
## handler had no guard at all. The byte-verify is absolute: a handler that came in bare and went out
## guarded would revert its whole file to code blocks.
const SOURCE_RETIRE_GUARD_META: String = "__source_retire_guard"

## The runtime the guard asks, and the question it asks it. `tree_exiting` is raised every time a
## node leaves the tree, which a pool does on every SPAWN (it hands a node out by putting it back in
## the tree) and every reparent row does too - so the bare signal fires many times for one node and
## only sometimes means what On Retired says. The guard is the difference: it asks the node whether
## it is on its way out for good, and returns from anything else.
const RETIRE_GUARD_CALL: String = "EventForgePooledNodes.is_retiring"


## The guard lines a retirement handler opens with: the author's own where one was read off the
## source, and the canonical pair for a row the dock applied. Empty for every other trigger, and
## empty for a source this compiler cannot name in an expression (an autoload, the tree, the window)
## - none of which raises `tree_exiting` about a node in the first place.
static func retire_guard_lines(event: EventRow, trigger_id: String, source_path: String) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if event != null and event.has_meta(SOURCE_RETIRE_GUARD_META):
		var recorded: Variant = event.get_meta(SOURCE_RETIRE_GUARD_META)
		for line: Variant in (recorded if recorded is Array or recorded is PackedStringArray else []):
			lines.append(str(line))
		return lines
	if trigger_id != RETIRE_TRIGGER_ID:
		return lines
	var subject: String = retire_guard_subject(source_path)
	if subject.is_empty():
		return lines
	lines.append("\tif not %s(%s):" % [RETIRE_GUARD_CALL, subject])
	lines.append("\t\treturn")
	return lines


## The expression the guard asks about: this node for a self-connected trigger, and the node itself
## for one hung off another node in the scene. A source spelled with a leading token - the tree, the
## window, an autoload, a member - is answered with "" rather than with a guess, because none of them
## is a node this handler is about.
static func retire_guard_subject(source_path: String) -> String:
	if source_path.is_empty():
		return "self"
	if source_path.begins_with("@") or source_path.begins_with("autoload:"):
		return ""
	if source_path.begins_with(MEMBER_SOURCE_PREFIX):
		return ""
	return "get_node(\"%s\")" % source_path


## The guard at the head of a handler read back: the index of the first line AFTER it, or `index`
## itself when the handler opens with something else. Both spellings are read - the `return` on the
## next line and the one-line `: return` - so a hand-written guard opens as the row it is and comes
## back written the way it was.
static func retire_guard_end(lines: PackedStringArray, index: int) -> int:
	if index < 0 or index >= lines.size():
		return index
	var head: String = lines[index].strip_edges()
	if not head.begins_with("if not %s(" % RETIRE_GUARD_CALL):
		return index
	if head.ends_with("return"):
		return index + 1
	if not head.ends_with(":") or index + 1 >= lines.size():
		return index
	if lines[index + 1].strip_edges() == "return":
		return index + 2
	return index


## `return_type` is the emitted `-> T`. It is "void" for every engine callback that answers nothing,
## which is all of them but the editor's viewport-input hook, so callers that never ask still get the
## header they always got.
static func _lifecycle(function_name: String, args: String, return_type: String = "void") -> Dictionary:
	return {"function_name": function_name, "args": args, "signal_name": "", "source_path": "", "return_type": return_type}


static func _signal_backed(function_name: String, args: String, signal_name: String, source_path: String) -> Dictionary:
	return {"function_name": function_name, "args": args, "signal_name": signal_name, "source_path": source_path}


## True when `handler_name` is the plain name (no number) this event's handler would have, and not the numbered one
## it was always given. Asked of a handler read from a file: the one whose file already spells the plain name is
## marked, so it writes that name back byte for byte, and every other keeps the name it had.
static func spells_plain_name(event: EventRow, handler_name: String) -> bool:
	if event == null or event.readable_handler_name or event.trigger_source_path.strip_edges().is_empty():
		return false
	var numbered: String = str(resolve_trigger(event).get("function_name", ""))
	if numbered == handler_name:
		return false
	event.readable_handler_name = true
	var plain: String = str(resolve_trigger(event).get("function_name", ""))
	event.readable_handler_name = false
	return plain == handler_name


## "" → "" (self keeps the classic handler names); "Platform" → "_platform";
## "Enemies/Boss" → "_enemies_boss" - a safe identifier fragment for handler names.
static func _identifier_for_source(source_path: String, readable: bool = false) -> String:
	if source_path.is_empty():
		return ""
	# Autoload sources ("autoload:EventBus") token on the singleton name alone,
	# snake-cased for readable handlers (_on_event_bus_game_paused).
	if source_path.begins_with("autoload:"):
		source_path = source_path.trim_prefix("autoload:").to_snake_case()
	# A handler placed now is named after the node alone, without the steps up to it or its %mark.
	source_path = source_path.replace("../", "").trim_prefix("%") if readable else source_path
	# A node above the script's own has only steps up in its path.
	source_path = "parent" if readable and source_path == ".." else source_path
	var token: String = ""
	var normalized: bool = false
	for character in source_path.to_lower():
		# Underscores are legitimate identifier chars (snake_cased autoloads like `event_bus`), so
		# they pass through WITHOUT counting as normalization - only genuinely illegal chars do.
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") or character == "_":
			token += character
		else:
			token += "_"
			normalized = true
	# A path with illegal chars can collapse onto a clean token ("A/B" and "A_B" both -> "_a_b"),
	# which would emit two same-named handler funcs (a parse error). Disambiguate ONLY the
	# illegal-char path with a short stable suffix of the raw path, so the clean source keeps its
	# readable handler name and distinct sources never collide.
	# A handler placed now (`readable`) leaves the number off: the compiler gives the number back to the later
	# of two handlers whose plain names would meet, so nothing collides and nothing else changes.
	if normalized and not readable:
		token += "_" + str(abs(hash(source_path))).substr(0, 4)
	return "_" + token
