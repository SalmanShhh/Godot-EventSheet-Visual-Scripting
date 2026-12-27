# Godot EventSheets - the five ways an effect silently does nothing.
#
# Every one of these runs without an error and shows nothing on screen, which is what makes shaders
# the part of a game people give up on. All five are facts the plugin can already read from the sheet
# plus the attached scene, before the game is run once:
#
#   a dial the shader does not have - a uniform renamed (or mistyped) and every row naming the old
#                     name goes on being a call Godot accepts, returns from, and acts on in no way.
#   a shared material - a `.tres` worn by twelve nodes is ONE object, so turning a dial on the goblin
#                     the player hit turns it on all twelve. The fix is one row.
#   no material at all - dial rows aimed at a node the scene gives no material: every one of them
#                     reaches through a null and does nothing.
#   an undeclared global - `RenderingServer.global_shader_parameter_set("wind_strength", …)` where
#                     Project Settings declares no such global: every shader reading it sees zero.
#   a screen effect left on - a full-screen rect wearing a screen-reading shader, visible with every
#                     dial still at rest, redrawing the whole screen every frame for nothing.
#
# THE SPLIT. The first four are about the ROWS and carry the event they are about, so the canvas says
# them under the row. The last is a fact of a SCENE and is found without a sheet at all, because a
# rect left on is left on whether or not anybody wrote a row about it.
#
# EVERY ONE IS AMBER, never red: all of them compile and run, and only the screen disagrees.
#
# TWO OF THEM HAVE ONE STEP TO TAKE, so they carry it: a dial the shader nearly declares offers the
# declared name as a button (the same gesture as the "Use hp" a misspelled variable offers), and a
# shared material offers the row that gives this node its own copy. The other three are a material to
# assign, a setting to write and a rect to hide - and a wrong guess in a fix button costs more than no
# guess at all.
#
# NOTHING IS STORED. Every finding is derived from the rows and the files on every ask, so a fixed
# sheet stops reporting with nothing to clean up, and a project with no shaders in it gets none.
#
# PURE + STATIC: no viewport, no dialog, no display server, so every word is pinned headless.
@tool
class_name EventSheetEffectFindings
extends RefCounted

## The five findings, by id. Frozen: the note rows, the Doctor and the tests address one by these.
const KIND_UNKNOWN_DIAL := "effect-dial-the-shader-does-not-declare"
const KIND_SHARED_MATERIAL := "effect-dials-on-a-shared-material"
const KIND_NO_MATERIAL := "effect-rows-on-a-node-wearing-none"
const KIND_UNDECLARED_GLOBAL := "shader-global-the-project-does-not-declare"
const KIND_IDLE_SCREEN_EFFECT := "screen-effect-drawing-while-idle"

## AND THE SAME FACT FROM THE OTHER DIRECTION. The five above are all about rows that turn a dial ON
## a material. This one is about a row that would REPLACE the material outright: a screen-reading
## blend mode hands the item a shader of its own, and an item already wearing somebody's shader
## cannot be given a second one. The blend refuses at run time rather than throwing that effect away,
## which is right - and is also invisible until somebody runs the game and wonders why the glow never
## appeared. So it is said here, before the game is run once.
const KIND_BLEND_OVER_SHADER := "blend-mode-on-an-item-already-wearing-a-shader"

## AND THE TWO THE MATERIAL WORDS EARN, which are the same fact under two more roofs: a material is
## one object, and the sheet has to say who else is wearing it before a reader believes a row only
## moved the thing they were looking at.
##
## The first is INFORMATION and nothing else, because the words already do the right thing. Every
## material word emits the own-it lines before it writes, so a mesh sharing a `.tres` with eleven
## others is not a problem to fix - it is a fact worth knowing, and the note says how many and who.
## There is no fix door on it because there is nothing left to do.
##
## The second is a row that really does nothing: blending and lighting on a 2D item live on a
## CanvasItemMaterial, and an item wearing a SHADER has none. The material words are written to leave
## that shader alone rather than to overwrite somebody's effect, so the value goes nowhere - which is
## exactly the silent kind of nothing this whole file exists to say out loud.
const KIND_MESH_SHARED_MATERIAL := "material-word-on-a-material-other-meshes-wear"
const KIND_MATERIAL_WORD_ON_A_SHADER := "material-word-on-an-item-wearing-a-shader"

## AND THE ONE THE POST STACK EARNS, which is about ORDER rather than about a material at all. A post
## effect covers the whole viewport, so whether the interface is graded, blurred and dimmed along
## with the game comes down to which of two CanvasLayers has the higher number - and neither of them
## was chosen for that. A sheet that puts something on the post stack in a scene that also carries an
## interface layer, and never says which side of it the effects belong on, has left the look of its
## own interface to two numbers picked for other reasons.
##
## No fix door: below and above are both right answers to different scenes (a health bar wants to
## stay readable; a cutscene letterbox wants the whole screen), and a wrong guess in a button costs
## more than no guess at all. The row that settles it is named in the words instead.
const KIND_POST_ORDER_UNSAID := "post-effects-and-an-interface-layer-in-no-set-order"

## Which half of the material vocabulary a row belongs to, as the module files its own writing rows.
const MATERIAL_MESH_ROWS := "mesh"
const MATERIAL_SPRITE_ROWS := "sprite"

## The two one-click repairs: rewrite the row's dial to the declared name it was nearly, and insert
## the row that gives this node its own copy of the material before anything turns a dial on it.
const FIX_PICK_DIAL := "pick_dial"
const FIX_OWN_MATERIAL := "own_material"

## The row that answers the sharing question, by id - the one a reader adds to stop a dial row moving
## every other node wearing the same material file. Naming it by id is exact rather than lazy: this
## row IS the fix, and asking whether a sheet already has one is asking whether the step was taken.
const OWN_MATERIAL_ACE := "EffectOwnMaterial"
const CORE_PROVIDER := "Core"

## What that fix's event runs on. A copy taken every frame is not a fix, and a copy taken after the
## rows that turn dials through it is not one either: this is the one moment that is both once and
## first.
const READY_TRIGGER := "OnReady"

## Where a finding hangs: under the event whose row has the problem, or nowhere in the sheet at all
## (a scene fact, which the Doctor report says instead).
const ANCHOR_EVENT := "event"
const ANCHOR_SCENE := "scene"

## The call a row reaches a GLOBAL uniform through, and where Project Settings keeps the declaration
## that makes one exist. Matched in the line rather than by ace_id, so the shipped rendering rows, a
## pack's own weather verb and a hand-written line lifted from somebody's project are all the same
## finding.
const GLOBAL_CALLS: PackedStringArray = ["global_shader_parameter_set(", "global_shader_parameter_get("]
const GLOBAL_SETTING_PREFIX := "shader_globals/"

## The call that WRITES a dial, and the half of it every dial row shares. A row that only READS one
## harms nobody else wearing the material, so the shared-material finding is about the rows that
## write - asked of the line, because that is the one thing a shipped row, a pack row and a lifted
## line always have in common.
const WRITE_CALL := "set_shader_parameter("
const DIAL_CALL := "shader_parameter("

## How a blend row is recognised, and which modes need a shader of their own. Matched IN THE LINE for
## the same reason the global calls above are: a picked row, a pack's own wrapper around it and a
## line somebody wrote by hand are all the same finding, and none of them is more real than the
## others. The five native words are the modes the renderer draws by itself - they set a field on an
## ordinary material and never replace anything, so a row naming one of them is never this finding.
const BLEND_CALL := ".blend_as("
const BLEND_NATIVE_MODES: PackedStringArray = ["normal", "add", "subtract", "multiply",
	"premultiplied"]

## How a row that puts something on the POST STACK is recognised, and the two rows that settle which
## side of a layer the stack is drawn on. Matched in the line for the same reason as everything above
## it: a picked row, a pack's own wrapper and a hand-written line are all the same finding.
const POST_CALLS: PackedStringArray = [".add_post_effect(", ".pulse_post_effect(", ".use_look(",
	".blend_to_look("]
const POST_ORDER_CALLS: PackedStringArray = [".draw_post_effects_below(",
	".draw_post_effects_above("]

## Where the FROZEN free-string rows keep the dial's name - quoted, and typed rather than picked.
## Kept because a hand-written line naming a dial the shader does not declare lifts to one of those
## by design: there was no dial to pick, so the row that stands for it is the one that takes a name.
const FREE_STRING_PARAM := "param"


## The four findings about ONE SHEET's rows, in sheet order. Each carries the event it is under and
## the lane and slot of the row (so a fix can rewrite it without holding a resource across the undo
## funnel), and the two with a single step to take carry it.
static func findings(sheet: EventSheetResource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if sheet == null:
		return found
	var script_path: String = str(sheet.external_source_path)
	if script_path.strip_edges().is_empty():
		return found
	# One walk, and everything it needs to judge a row read once beside it. `attached` gates the
	# no-material finding alone: a behaviour five scenes wear has no one scene to be missing a
	# material in, and a node spawned at run time is in no scene at all.
	var judged: Dictionary = {
		"wearers": EventSheetSceneEffects.wearers_of_script(script_path),
		# Every node reference the scene really answers to. The no-material finding is only ever said
		# of one of these: a row aimed at a variable, at a node made at run time, or at a name nothing
		# in the scene has is a row nothing here can establish anything about.
		"nodes": EventSheetSceneLights.classes_for_script(script_path),
		"copied": nodes_given_their_own_copy(sheet),
		"attached": not EventSheetSceneLightingFacts.attached_scene(script_path).is_empty(),
		# The MESHES of the attached scene, under the same keys a row's own spelling reduces to. The
		# effects walk beside it answers for CanvasItems only, by design, so a mesh's material comes
		# from the project index - which is also the one place "who else wears this" is answered.
		"meshes": mesh_wearers_of_script(script_path),
		"scene_path": EventSheetSceneLightingFacts.attached_scene(script_path),
		# The sheet itself, for the two whole-sheet facts the post-stack check needs. They are NOT
		# read here: parsing a scene's nodes and walking every row of a sheet to answer them would be
		# paid by every sheet that turns any dial at all, and only a sheet with a post row can ever
		# earn that finding. They are worked out on the first row that could, and kept here after.
		"sheet": sheet,
		# One finding per NODE, not per row: twelve rows turning dials on one shared material are one
		# problem with one fix, and twelve identical notes is how a note stops being read.
		"said": PackedStringArray(),
	}
	_walk(sheet.events, judged, found)
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null:
			_walk(event_function.events, judged, found)
	return found


## The finding about ONE SCENE: a screen effect left drawing while nothing is happening. Found
## without a sheet, because a rect left on is left on whether or not anybody wrote a row about it.
static func scene_findings(scene_path: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for rect: Dictionary in idle_screen_effects(scene_path):
		found.append({
			"kind": KIND_IDLE_SCREEN_EFFECT, "severity": "warning", "anchor": ANCHOR_SCENE,
			"event": null, "subject": str(rect["name"]), "scene_path": scene_path,
			"message": EventSheetL10n.translate("%s covers the screen with %s and every dial is still at rest - the whole screen redraws through the shader each frame for nothing. Hide it until an effect turns it on.") % [
				str(rect["name"]), str(rect["shader_path"]).get_file()],
			"fix": "", "fix_label": ""
		})
	return found


## The nodes of one scene that read the SCREEN and are drawing it back unchanged: visible, wearing a
## shader that samples `hint_screen_texture`, and with every dial still on the value the shader itself
## declares. All three matter: a hidden rect costs nothing, one whose shader does not read the screen is an ordinary
## sprite, and one somebody turned up IS the effect. A CanvasGroup reads its own picture through the same hint.
static func idle_screen_effects(scene_path: String) -> Array[Dictionary]:
	var idle: Array[Dictionary] = []
	for wearer: Dictionary in EventSheetSceneEffects.for_scene(scene_path):
		var shader_path: String = str(wearer.get("shader_path", ""))
		if shader_path.is_empty() or str(wearer.get("class", "")) == "CanvasGroup" or not load(SHADER_UNIFORMS_PATH).reads_the_screen(shader_path):
			continue
		if str((wearer.get("properties", {}) as Dictionary).get("visible", "true")) == "false":
			continue
		if not _every_dial_at_rest(wearer):
			continue
		idle.append({"name": str(wearer.get("name", "")), "path": str(wearer.get("path", "")),
			"scene_path": scene_path, "shader_path": shader_path})
	return idle


## True when nothing has been turned up on this node's material: every dial it overrides still holds
## the value the shader declares for it. An override the shader has no default for counts as turned
## up, because somebody wrote it on purpose.
static func _every_dial_at_rest(wearer: Dictionary) -> bool:
	var overrides: Dictionary = wearer.get("parameters", {})
	for dial_name: Variant in overrides:
		var declared: Dictionary = load(SHADER_UNIFORMS_PATH).find(
			str(wearer.get("shader_path", "")), str(dial_name))
		if str(overrides[dial_name]).strip_edges() \
				!= load(SHADER_UNIFORMS_PATH).gdscript_default(declared):
			return false
	return true


## The findings anchored at one event row - what the canvas hangs under it. Matched by IDENTITY, so
## the caller never has to name a row that has no name.
static func for_event(found: Array[Dictionary], event_row: EventRow) -> Array[Dictionary]:
	var mine: Array[Dictionary] = []
	if event_row == null:
		return mine
	for entry: Dictionary in found:
		if is_same(entry.get("event"), event_row):
			mine.append(entry)
	return mine


## The dial one row names, or "" for every row that names none.
##
## TWO ROWS SPELL IT, and both are read here. A picked dial row keeps the name bare in `dial`. The
## frozen free-string row keeps it QUOTED in `param` - and a hand-written line naming a dial the
## shader does not declare lifts to exactly that row, by design, because there was no dial to pick.
## So the check that finds a typo has to read the row a typo produces, or it only ever finds the
## mistakes nobody made.
static func dial_of(ace: Resource) -> String:
	var named: Dictionary = _dial_slot(ace)
	return str(named.get("dial", ""))


## Which parameter of a row holds the dial's name, and whether it is quoted there - what a one-click
## re-pick has to know before it writes the picked name back into the right slot in the right shape.
static func dial_param_of(ace: Resource) -> String:
	return str(_dial_slot(ace).get("param", ""))


static func _dial_slot(ace: Resource) -> Dictionary:
	if ace == null:
		return {}
	var params: Variant = ace.get("params")
	if not (params is Dictionary):
		return {}
	var picked: String = str((params as Dictionary).get(
		EventForgeEffectDialACEs.DIAL_PARAM, "")).strip_edges()
	if not picked.is_empty():
		return {"dial": picked, "param": EventForgeEffectDialACEs.DIAL_PARAM, "quoted": false}
	var typed: String = str((params as Dictionary).get(FREE_STRING_PARAM, "")).strip_edges()
	# Only a plain quoted literal: a row whose name is a variable or an expression names a dial only
	# the running game knows, and nothing here may claim to have checked it.
	if typed.length() < 2 or not typed.begins_with("\"") or not typed.ends_with("\""):
		return {}
	if not EventSheetLightingFindings.compiled_line(ace).contains(DIAL_CALL):
		return {}
	return {"dial": typed.substr(1, typed.length() - 2), "param": FREE_STRING_PARAM, "quoted": true}


## The node one row is aimed at, as the row spells it - "" meaning the node the sheet is on, which is
## what a blank "On node" means everywhere else too.
static func target_of(ace: Resource) -> String:
	var params: Variant = ace.get("params")
	return str((params as Dictionary).get("target", "")).strip_edges() if params is Dictionary else ""


## The nodes this sheet already gives their own copy of the material, as the reference keys its rows
## address them by. What the head band reads to say "its own copy at runtime" instead of warning, and
## what the shared-material check reads to leave a sheet that has taken the step alone.
static func nodes_given_their_own_copy(sheet: EventSheetResource) -> PackedStringArray:
	var copied: PackedStringArray = PackedStringArray()
	for row: Dictionary in own_material_rows(sheet):
		copied.append(EventSheetSceneEffects.reference_key_of(str(row["target"])))
	return copied


## Every `Make the effect this node's own` row of a sheet, in sheet order, each {"event", "target"}.
static func own_material_rows(sheet: EventSheetResource) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if sheet == null:
		return rows
	_walk_own_rows(sheet.events, rows)
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null:
			_walk_own_rows(event_function.events, rows)
	return rows


## The row a fix inserts, aimed at the node the finding named. Built here rather than in the dock so
## the fix can be proven headless - what it writes is the shipped descriptor's own template, baked
## exactly as the picker would bake it.
static func own_material_action(target: String) -> ACEAction:
	var action := ACEAction.new()
	action.provider_id = CORE_PROVIDER
	action.ace_id = OWN_MATERIAL_ACE
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(CORE_PROVIDER, OWN_MATERIAL_ACE)
	action.codegen_template = descriptor.codegen_template if descriptor != null else ""
	action.params = {"target": "" if target.strip_edges() == EventSheetSceneLights.SELF_REFERENCE \
		else target.strip_edges()}
	return action


## Puts that row at the TOP of a sheet, in an event of its own, ON READY. Both halves matter: the copy
## has to exist before any row turns a dial through it, and a row under no trigger at all is a row
## that runs every frame - which would take a fresh copy sixty times a second and still not be the
## first thing to happen. True when the sheet changed, which is what the undo funnel commits on.
static func insert_own_material(sheet: EventSheetResource, target: String) -> bool:
	if sheet == null:
		return false
	if nodes_given_their_own_copy(sheet).has(EventSheetSceneEffects.reference_key_of(target)):
		return false
	var event_row := EventRow.new()
	event_row.trigger_provider_id = CORE_PROVIDER
	event_row.trigger_id = READY_TRIGGER
	event_row.actions.append(own_material_action(target))
	sheet.events.insert(_first_running_row(sheet), event_row)
	return true


## Where the top of a sheet is, for a row that has to run before the others: before the first row
## that RUNS, and after the file's own header lines. A `.gd` opened as a sheet leads with its comment
## block, its `extends` and its variables, and a new event ahead of those would read as a file that
## starts with an event and then declares what it extends.
static func _first_running_row(sheet: EventSheetResource) -> int:
	for index: int in range(sheet.events.size()):
		var item: Variant = sheet.events[index]
		if item is EventRow or item is EventGroup:
			return index
	return sheet.events.size()


static func _walk_own_rows(items: Array, into: Array[Dictionary]) -> void:
	for item: Variant in items:
		if item is EventGroup:
			_walk_own_rows(EventSheetGroupFacts.children(item as EventGroup), into)
			continue
		var event_row: EventRow = item as EventRow
		if event_row == null:
			continue
		for entry: Variant in event_row.actions:
			if entry is Resource and str((entry as Resource).get("ace_id")) == OWN_MATERIAL_ACE:
				into.append({"event": event_row, "target": target_of(entry as Resource)})
		_walk_own_rows(event_row.sub_events, into)


## One row judged: {} when there is nothing wrong with it, and the first of the four findings it
## earns otherwise. Anything this cannot ESTABLISH is not a finding - the point of every check here
## is that it is never a guess, so a chain that cannot be followed to a shader says nothing at all.
static func _finding_for(ace: Resource, judged: Dictionary, event_row: EventRow, lane: String,
		slot: int) -> Dictionary:
	var global_name: String = global_of(ace)
	if not global_name.is_empty():
		return _undeclared_global(global_name, event_row, lane, slot)
	# The blend row comes before the dial checks because it names no dial: it would otherwise fall
	# straight through them and be judged as nothing at all.
	var about_blend: Dictionary = _blend_over_shader(ace, judged, event_row, lane, slot)
	if not about_blend.is_empty():
		return about_blend
	# And the post-stack rows, for the same reason again: a row that adds an effect to the stack
	# names neither a dial nor a material, so it would fall through every check below it.
	var about_order: Dictionary = _post_order_unsaid(ace, judged, event_row, lane, slot)
	if not about_order.is_empty():
		return about_order
	# And the material words, for the same reason: they name no dial either, so a row about a
	# mesh's colour would fall straight through the three checks below and be judged as nothing.
	var about_material: Dictionary = _material_word_finding(ace, judged, event_row, lane, slot)
	if not about_material.is_empty():
		return about_material
	var dial: String = dial_of(ace)
	if dial.is_empty():
		return {}
	var reference: String = EventSheetSceneEffects.reference_key_of(target_of(ace))
	var wearer: Dictionary = (judged["wearers"] as Dictionary).get(reference, {})
	if wearer.is_empty():
		return _no_material(reference, dial, judged, event_row, lane, slot)
	var shader_path: String = str(wearer.get("shader_path", ""))
	if shader_path.is_empty():
		return {}
	if not load(SHADER_UNIFORMS_PATH).declares(shader_path, dial):
		return _unknown_dial(shader_path, dial, dial_param_of(ace), event_row, lane, slot)
	return _shared_material(wearer, reference, ace, judged, event_row, lane, slot)


## A screen-reading blend aimed at an item the scene already gives a shader. The row is refused at run
## time - replacing somebody's effect to set a blend would be worse than doing nothing - so the look
## never appears, and this is where that is said instead of the player finding out.
##
## Only ever said of an item the attached scene really carries and really gives a shader: a row aimed
## at a variable, at a node made at run time, or at a name nothing in the scene has is a row nothing
## here can establish anything about, and a finding that is a guess is worse than no finding. No fix
## door either: blend a parent, blend a child, or take the shader off are three different answers to
## three different scenes, and a wrong guess in a button costs more than no guess at all.
static func _blend_over_shader(ace: Resource, judged: Dictionary, event_row: EventRow, lane: String,
		slot: int) -> Dictionary:
	var line: String = EventSheetLightingFindings.compiled_line(ace)
	var opened: int = line.find(BLEND_CALL)
	if opened < 0:
		return {}
	var arguments: String = line.substr(opened + BLEND_CALL.length())
	var comma: int = arguments.find(",")
	if comma < 0:
		return {}
	var mode: String = _first_quoted(arguments.substr(comma + 1))
	if mode.is_empty() or BLEND_NATIVE_MODES.has(mode):
		return {}
	var reference: String = EventSheetSceneEffects.reference_key_of(arguments.substr(0, comma))
	var wearer: Dictionary = (judged["wearers"] as Dictionary).get(reference, {})
	var shader_path: String = str(wearer.get("shader_path", ""))
	if shader_path.is_empty() or _already_said(judged, KIND_BLEND_OVER_SHADER, reference):
		return {}
	return _row_finding(KIND_BLEND_OVER_SHADER, reference, EventSheetL10n.translate(
		"%s already wears %s, and an item wears one material - so the %s blend is refused when the game runs and the look never appears. Blend a parent or a child instead, or take the shader off.") % [
			reference, shader_path.get_file(), mode], event_row, lane, slot,
		{"shader_path": shader_path})


## The first quoted word in a piece of an emitted line, or "" when there is none. What a mode word
## looks like in the code: the row writes it quoted, so a value that is anything else - a variable, a
## whole expression - is a mode only the running game knows, and nothing here may claim to have
## checked it.
static func _first_quoted(text: String) -> String:
	var opened: int = text.find("\"")
	if opened < 0:
		return ""
	var closed: int = text.find("\"", opened + 1)
	return "" if closed < 0 else text.substr(opened + 1, closed - opened - 1)


## A dial the shader does not declare, and the declared name it was nearly - the whole of the fix,
## because a name close enough to be a typo is close enough to offer as one click. It carries the
## parameter the name sits in, so the re-pick writes into the slot this particular row keeps it in.
static func _unknown_dial(shader_path: String, dial: String, dial_param: String, event_row: EventRow,
		lane: String, slot: int) -> Dictionary:
	var nearest: String = EventSheetVariableOwners.nearest_name(
		load(SHADER_UNIFORMS_PATH).for_shader(shader_path), dial)
	var message: String = EventSheetL10n.translate("%s declares no dial called %s, so this row does nothing when the game runs.") % [
		shader_path.get_file(), dial]
	if not nearest.is_empty():
		message += " " + EventSheetL10n.translate("Did you mean %s?") % nearest
	return _row_finding(KIND_UNKNOWN_DIAL, dial, message, event_row, lane, slot, {
		"shader_path": shader_path, "to": nearest, "param": dial_param,
		"fix": FIX_PICK_DIAL if not nearest.is_empty() else "",
		"fix_label": EventSheetL10n.translate("Use %s") % nearest if not nearest.is_empty() else ""})


## Dial rows on a node the scene gives no material. Only said of a sheet with ONE attached scene and
## only of a node that scene really has: a behaviour five scenes wear has no single scene to be
## missing a material in, a row aimed at a variable names a node this cannot follow, and a node made
## at run time is in no scene at all - reporting any of them would be a guess dressed as a finding.
static func _no_material(reference: String, dial: String, judged: Dictionary, event_row: EventRow,
		lane: String, slot: int) -> Dictionary:
	if not bool(judged["attached"]) or not (judged["nodes"] as Dictionary).has(reference):
		return {}
	if _already_said(judged, KIND_NO_MATERIAL, reference):
		return {}
	return _row_finding(KIND_NO_MATERIAL, reference, EventSheetL10n.translate(
		"%s wears no material in the scene, so setting %s on it reaches through nothing - every effect row aimed at it does nothing. Give it a ShaderMaterial in the Inspector.") % [
			reference, dial], event_row, lane, slot, {})


## Dials turned on a material FILE other nodes wear. The row is right and does exactly what it says -
## to all of them - so the finding names who else moves, and the fix is the row that gives this node
## its own copy first. A sheet that has already taken that step is never told again.
static func _shared_material(wearer: Dictionary, reference: String, ace: Resource,
		judged: Dictionary, event_row: EventRow, lane: String, slot: int) -> Dictionary:
	var material_path: String = str(wearer.get("material_path", ""))
	if material_path.is_empty() or not writes_a_dial(ace):
		return {}
	if (judged["copied"] as PackedStringArray).has(reference) \
			or _already_said(judged, KIND_SHARED_MATERIAL, reference):
		return {}
	# The count comes from the project index, which is the one place that question is answered. A scan
	# still running answers nothing, and a finding is not raised on an answer that is not in yet.
	if not EventSheetProjectShareIndex.scenes_ready():
		return {}
	var others: Array[Dictionary] = EventSheetProjectShareIndex.other_wearers(material_path,
		"%s|%s" % [str(wearer.get("scene_path", "")), str(wearer.get("path", ""))])
	if others.is_empty():
		return {}
	var names: PackedStringArray = PackedStringArray()
	for other: Dictionary in others:
		names.append(str(other.get("name", "")))
	return _row_finding(KIND_SHARED_MATERIAL, reference, EventSheetL10n.translate(
		"%s is worn by %s as well, and a material is one object - every dial this row turns turns for them too. Give this node its own copy first.") % [
			material_path.get_file(), ", ".join(names)],
		event_row, lane, slot, {"fix": FIX_OWN_MATERIAL,
			"fix_label": EventSheetL10n.translate("Make the effect this node's own"),
			"material_path": material_path})


## The MESHES of a script's attached scene, under the keys a row's own "On node" reduces to - the
## bare name, the node path, and `self` for the node the script is on. The same map shape the effects
## walk builds for CanvasItems, filled from the project index instead, because a mesh wears its
## material somewhere the effects walk deliberately does not read.
static func mesh_wearers_of_script(script_path: String) -> Dictionary:
	var found: Dictionary = {}
	var scene_path: String = EventSheetSceneLightingFacts.attached_scene(script_path)
	if scene_path.is_empty() or not EventSheetProjectShareIndex.scenes_ready():
		return found
	var host: String = str(EventSheetSceneReplication.host_node(script_path).get("node_path", "."))
	for mesh: Dictionary in EventSheetProjectShareIndex.mesh_wearers_in(scene_path):
		for spelling: String in [str(mesh["name"]), str(mesh["path"])]:
			if not spelling.is_empty():
				found[spelling] = mesh
		if EventSheetSceneLights.reference_of(str(mesh["path"]), host) \
				== EventSheetSceneLights.SELF_REFERENCE:
			found[EventSheetSceneLights.SELF_REFERENCE] = mesh
		elif host != ".":
			found[EventSheetNodeReference.path_between(host, str(mesh["path"]))] = mesh
	return found


## What a MATERIAL WORD row earns, or {} for a row that is not one and for one there is nothing to
## say about. Two shapes, and which of them depends only on which half of the vocabulary the row is
## from - a mesh word writes through a copy the row itself takes, and a 2D word cannot write at all
## through somebody's shader.
static func _material_word_finding(ace: Resource, judged: Dictionary, event_row: EventRow,
		lane: String, slot: int) -> Dictionary:
	if ace == null:
		return {}
	var ace_id: String = str(ace.get("ace_id"))
	if ace_id.is_empty():
		return {}
	var writing: Dictionary = EventForgeMaterialACEs.writing_ids()
	var reference: String = EventSheetSceneEffects.reference_key_of(target_of(ace))
	if (writing.get(MATERIAL_SPRITE_ROWS, PackedStringArray()) as PackedStringArray).has(ace_id):
		return _material_word_on_a_shader(reference, judged, event_row, lane, slot)
	if (writing.get(MATERIAL_MESH_ROWS, PackedStringArray()) as PackedStringArray).has(ace_id):
		return _mesh_material_is_shared(reference, judged, event_row, lane, slot)
	return {}


## A blending or lighting word on a 2D item that wears a SHADER. The row is written to leave that shader
## alone - overwriting somebody's effect to set a blend would be worse than doing nothing - so the
## value it carries goes nowhere, and this is where that is said. Only ever said of an item the
## attached scene really carries and really gives a shader: a row aimed at a variable, at a node made
## at run time, or at a name nothing in the scene has is a row nothing here can establish.
static func _material_word_on_a_shader(reference: String, judged: Dictionary, event_row: EventRow,
		lane: String, slot: int) -> Dictionary:
	var wearer: Dictionary = (judged["wearers"] as Dictionary).get(reference, {})
	var shader_path: String = str(wearer.get("shader_path", ""))
	if shader_path.is_empty() or _already_said(judged, KIND_MATERIAL_WORD_ON_A_SHADER, reference):
		return {}
	return _row_finding(KIND_MATERIAL_WORD_ON_A_SHADER, reference, EventSheetL10n.translate(
		"%s wears %s, and blending and lighting live inside a shader rather than on a property - so this row leaves the shader alone and the value goes nowhere. Set it in the shader, or move the row onto a child that wears no shader.") % [
			reference, shader_path.get_file()], event_row, lane, slot,
		{"shader_path": shader_path})


## A material word on a mesh whose material file other meshes wear too. INFORMATION, not a warning:
## every material word gives this mesh its own copy before it writes, so the other wearers are safe
## and there is nothing to fix - which is why the note carries no fix door. It is worth saying all
## the same, because "one .tres, twelve meshes" is the fact a reader has to hold to believe that a
## row about one crate only moved that crate.
static func _mesh_material_is_shared(reference: String, judged: Dictionary, event_row: EventRow,
		lane: String, slot: int) -> Dictionary:
	var mesh: Dictionary = (judged["meshes"] as Dictionary).get(reference, {})
	if mesh.is_empty() or not EventSheetProjectShareIndex.scenes_ready():
		return {}
	if _already_said(judged, KIND_MESH_SHARED_MATERIAL, reference):
		return {}
	var own: String = "%s|%s" % [str(judged["scene_path"]), str(mesh.get("path", ""))]
	var names: PackedStringArray = PackedStringArray()
	var shared: String = ""
	for material_path: String in (mesh.get("materials", PackedStringArray()) as PackedStringArray):
		for other: Dictionary in EventSheetProjectShareIndex.other_wearers(material_path, own):
			var other_name: String = str(other.get("name", ""))
			if not other_name.is_empty() and not names.has(other_name):
				names.append(other_name)
				shared = material_path
	if names.is_empty():
		return {}
	return _row_finding(KIND_MESH_SHARED_MATERIAL, reference, EventSheetL10n.translate(
		"%s is worn by %s as well, and a material is one object. Every material word here gives this mesh its own copy before it writes, so the others are left as they are - this is only worth knowing.") % [
			shared.get_file(), ", ".join(names)], event_row, lane, slot,
		{"severity": "info", "material_path": shared})


## A global uniform Project Settings does not declare. Godot hands every shader reading it a zero and
## says nothing, so the row runs, the value goes nowhere and the weather never changes.
static func _undeclared_global(global_name: String, event_row: EventRow, lane: String,
		slot: int) -> Dictionary:
	if ProjectSettings.has_setting(GLOBAL_SETTING_PREFIX + global_name):
		return {}
	return _row_finding(KIND_UNDECLARED_GLOBAL, global_name, EventSheetL10n.translate(
		"Project Settings > Shader Globals declares no %s, so every shader reading it sees zero however often this row runs. Declare it there.") % global_name,
		event_row, lane, slot, {})


## The global uniform one row names, or "" for every row that names none. Read off the LINE rather
## than off a list of ace_ids: the shipped rendering rows, a pack's own weather verb and a line lifted
## out of somebody's project all reach the same call, and only a quoted name can be checked.
static func global_of(ace: Resource) -> String:
	if ace == null:
		return ""
	var line: String = EventSheetLightingFindings.compiled_line(ace)
	for call_text: String in GLOBAL_CALLS:
		var at: int = line.find(call_text)
		if at < 0:
			continue
		var quoted: String = line.substr(at + call_text.length()).strip_edges().trim_prefix("&")
		if not quoted.begins_with("\""):
			return ""
		var closing: int = quoted.find("\"", 1)
		return quoted.substr(1, closing - 1) if closing > 1 else ""
	return ""


## True when a row WRITES a dial rather than reading one. Asked of the line for the same reason the
## global name is: it is the one thing every spelling of the row has in common.
static func writes_a_dial(ace: Resource) -> bool:
	return EventSheetLightingFindings.compiled_line(ace).contains(WRITE_CALL)


## A post effect put on the screen in a scene that also carries an interface layer, with no row
## anywhere in the sheet saying which side of that layer the effects are drawn on.
##
## Nothing here is broken and nothing errors: the effects land wherever two CanvasLayer numbers put
## them, and the reader finds out which when they see their own health bar go dark. One row settles
## it for the whole stack, which is why this is worth saying before the game is run.
##
## Only ever said when the scene really carries such a layer, so a sheet with no interface, a
## behaviour five scenes wear, and a project whose interface is not on a CanvasLayer at all are all
## said nothing about.
static func _post_order_unsaid(ace: Resource, judged: Dictionary, event_row: EventRow, lane: String,
		slot: int) -> Dictionary:
	# THE ROW FIRST, and the two expensive facts only after it. Almost no sheet has a post row, and
	# the two questions below cost a scene parse and a walk of every row - so the cheap test that
	# rules out every other sheet is the one that runs first.
	if not _says_any_call(EventSheetLightingFindings.compiled_line(ace), POST_CALLS):
		return {}
	if not judged.has("interface_layer"):
		judged["interface_layer"] = interface_layer_of(str(judged.get("scene_path", "")))
		judged["orders_the_post_stack"] = orders_the_post_stack(judged.get("sheet", null))
	var layer_name: String = str(judged.get("interface_layer", ""))
	if layer_name.is_empty() or bool(judged.get("orders_the_post_stack", false)):
		return {}
	if _already_said(judged, KIND_POST_ORDER_UNSAID, layer_name):
		return {}
	return _row_finding(KIND_POST_ORDER_UNSAID, layer_name, EventSheetL10n.translate(
		"A post effect covers the whole viewport, and %s carries this scene's interface - so whether the interface is graded and dimmed along with the game is decided by two layer numbers nobody chose it with. Draw Post Effects Below %s keeps it sharp; Draw Post Effects Above %s covers it too.") % [
			layer_name, layer_name, layer_name], event_row, lane, slot, {})


## True when this sheet says, anywhere, which side of a layer the post stack is drawn on. One row is
## enough for a whole sheet, which is why this is a whole-sheet question rather than a per-row one.
static func orders_the_post_stack(sheet: EventSheetResource) -> bool:
	if sheet == null:
		return false
	if _orders_the_stack_in(sheet.events):
		return true
	for entry: Variant in sheet.functions:
		var event_function: EventFunction = entry as EventFunction
		if event_function != null and _orders_the_stack_in(event_function.events):
			return true
	return false


## The walk under the question above: every row of every event, groups and sub-events included.
static func _orders_the_stack_in(items: Array) -> bool:
	for item: Variant in items:
		if item is EventGroup:
			if _orders_the_stack_in(EventSheetGroupFacts.children(item as EventGroup)):
				return true
			continue
		var event_row: EventRow = item as EventRow
		if event_row == null:
			continue
		for lane_rows: Array in [event_row.conditions, event_row.actions]:
			for entry: Variant in lane_rows:
				if entry is Resource and _says_any_call(
						EventSheetLightingFindings.compiled_line(entry as Resource),
						POST_ORDER_CALLS):
					return true
		if _orders_the_stack_in(event_row.sub_events):
			return true
	return false


## The name of the scene's INTERFACE LAYER: the first CanvasLayer with a Control under it, in the
## order the scene file writes its nodes. "" for a scene with no such layer, which is most scenes and
## every scene this check then says nothing about.
static func interface_layer_of(scene_path: String) -> String:
	if scene_path.strip_edges().is_empty():
		return ""
	var nodes: Array = EventSheetSceneConnections.nodes_of_scene(scene_path)
	for entry: Variant in nodes:
		var node: Dictionary = entry as Dictionary
		if node == null or str(node.get("type", "")) != "CanvasLayer":
			continue
		var under: String = str(node.get("path", "")) + "/"
		for child_entry: Variant in nodes:
			var child: Dictionary = child_entry as Dictionary
			if child == null or not str(child.get("path", "")).begins_with(under):
				continue
			var kind: String = str(child.get("type", ""))
			if COVER_CONTROLS.has(kind):
				continue
			if ClassDB.class_exists(kind) and ClassDB.is_parent_class(kind, "Control"):
				return str(node.get("name", ""))
	return ""


## THE TWO CONTROLS THAT ARE NOT AN INTERFACE. A layer counts as the interface because it holds
## something a player reads or presses; a bare rectangle over the whole screen is the opposite thing -
## it is a cover. The effects layer this very pack builds is a CanvasLayer holding one ColorRect
## called Screen, and so is nearly every hand-rolled fade, so counting those as an interface had the
## sheet advised to draw its post effects below its own post effects.
##
## Anything else - a Label, a Button, a bar, a container - is a reader's business and makes the layer
## an interface, which is what the note is about.
const COVER_CONTROLS: PackedStringArray = ["ColorRect", "TextureRect"]
const SHADER_UNIFORMS_PATH: String = "res://addons/eventforge/importer/shader_uniforms.gd"


## True when the line makes one of these calls. Kept beside the tables it is asked with, so a table
## and its test are one thing.
static func _says_any_call(line: String, calls: PackedStringArray) -> bool:
	for call: String in calls:
		if line.contains(call):
			return true
	return false


## One row finding with its defaults filled in, so every reader of a finding can address every key.
static func _row_finding(kind: String, subject: String, message: String, event_row: EventRow,
		lane: String, slot: int, extra: Dictionary) -> Dictionary:
	var finding: Dictionary = {
		"kind": kind, "severity": "warning", "anchor": ANCHOR_EVENT, "event": event_row,
		"subject": subject, "message": message, "shader_path": "", "to": "", "param": "",
		"fix": "", "fix_label": "", "lane": lane, "index": slot
	}
	finding.merge(extra, true)
	return finding


## True when this kind has already been raised about this node, and marks it raised otherwise. Twelve
## rows turning dials on one shared material are one problem with one fix, and twelve identical notes
## is how a note stops being read.
static func _already_said(judged: Dictionary, kind: String, subject: String) -> bool:
	var key: String = "%s|%s" % [kind, subject]
	var said: PackedStringArray = judged["said"]
	if said.has(key):
		return true
	said.append(key)
	judged["said"] = said
	return false


static func _walk(items: Array, judged: Dictionary, into: Array[Dictionary]) -> void:
	for item: Variant in items:
		if item is EventGroup:
			_walk(EventSheetGroupFacts.children(item as EventGroup), judged, into)
			continue
		var event_row: EventRow = item as EventRow
		if event_row == null:
			continue
		for lane: String in ["condition", "action"]:
			var lane_rows: Array = event_row.conditions if lane == "condition" else event_row.actions
			for slot: int in range(lane_rows.size()):
				if not (lane_rows[slot] is Resource):
					continue
				var found: Dictionary = _finding_for(lane_rows[slot] as Resource, judged,
					event_row, lane, slot)
				if not found.is_empty():
					into.append(found)
		_walk(event_row.sub_events, judged, into)
