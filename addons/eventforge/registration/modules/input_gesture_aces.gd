# EventForge module - Input Gestures: holds, double presses and two controls at once.
#
# A dash on a double press, a charged shot that fires when the control has been down for 0.6 s, a tap
# that does one thing and a hold that does another, two buttons pressed together, a short run of
# controls pressed one after another. Godot's Input Map knows a control is down; it does not know for
# HOW LONG, how often, or beside what. Everybody who needs those writes a float per control and some
# arithmetic, and gets one of three things subtly wrong: frames where seconds were meant, a clock that
# keeps running in a pause, a hold that fires on every tick instead of once.
#
# These rows are that arithmetic, spelled once. Each one is STATEFUL exactly like Every X Seconds and
# Trigger Once: applying it gives the sheet its own small member (`__held_<id>`, a float or two), a
# line that keeps it up to date on every tick before the event's `if`, and a line that settles it
# when the event fires. Nothing is added to the scene and nothing has to be set up first.
#
# THE CLOCK IS THE `delta` OF THE FUNCTION THE EVENT IS IN. Not `Time.get_ticks_msec()`: the engine
# clock keeps counting in a pause, so a hold would finish behind the pause menu. `delta` stops when
# the tree pauses and follows `Engine.time_scale`, which is what a held control should do. The rows
# therefore need a per-frame trigger (Every tick, or a physics tick), like Every X Seconds does.
#
# Every control is a `{action}` slot of the Input Map, picked like Is Action Pressed. Every time and
# every control is also an expression: a variable of the sheet, a player option from the Game
# Settings behaviour, a rebound control. A typed name writes `&"jump"`; a variable or an expression
# writes the plain value (the compiler leaves the `&` off), which Godot reads the same way.
#
# A half-done gesture is never saved: the members start fresh when a game loads, so a hold cannot
# finish the moment a save is loaded.
#
# Module contract: see ace_factory.gd - ace_ids/templates are API (compatibility
# covenant); this file only changes where the descriptors are AUTHORED.
@tool
class_name EventForgeInputGestureACEs
extends RefCounted

const F := preload("res://addons/eventforge/registration/ace_factory.gd")

const GESTURES := "Input Gestures"


static func get_descriptors() -> Array[ACEDescriptor]:
	var descriptors: Array[ACEDescriptor] = []
	_presses(descriptors)
	_holds(descriptors)
	_together(descriptors)
	return descriptors


## The control picker every row here uses: the project's Input Map, like Is Action Pressed. `id` is
## the slot, `which` the entry of the map the default is taken from (a pair of controls needs two).
static func _control(id: String, label: String, hint: String, which: int = 0) -> ACEParam:
	var options: Array[String] = F.input_action_options()
	var fallback: String = "\"ui_accept\"" if which == 0 else "\"ui_cancel\""
	var chosen: String = options[which] if options.size() > which else fallback
	return F.make_param(id, "String", chosen, label, hint, "input_action", options)


static func _presses(descriptors: Array[ACEDescriptor]) -> void:
	descriptors.append(F.cond("OnDoublePress", "On Double Press", "Input.is_action_just_pressed(&{action}) and __gap_{uid} <= {seconds}", GESTURES, "On double press of {action} within {seconds} s", "True on the frame a control is pressed a second time within the time given - the dash on a double tap of move right. A key or a pad button has no double press of its own in Godot; the mouse's double-click is the only one. The first press still does what it does: nothing is held back, so the control never feels late. A fast third press starts a new double press instead of firing twice. Needs a per-frame trigger.").param_built(_control("action", "Control", "The control to press twice. Picked from the Input Map, or a variable holding its name.")).param("seconds", "0.25", "Within", "The longest gap between the two presses, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __since_{uid}: float = INF\nvar __gap_{uid}: float = INF",
		"__gap_{uid} = __since_{uid}\n__since_{uid} = 0.0 if Input.is_action_just_pressed(&{action}) else __since_{uid} + delta",
		"__since_{uid} = INF").featured())
	descriptors.append(F.cond("OnTap", "On Tap", "Input.is_action_just_released(&{action}) and __before_{uid} < {seconds}", GESTURES, "On tap of {action} under {seconds} s", "True on the frame a control comes up before the time given - a tap, as against a hold. A tap can only be told apart when the control is released, so nothing waits for it before then. With On Held For on the same control, a tap does one thing and a hold another. Needs a per-frame trigger.").param_built(_control("action", "Control", "The control that was tapped. Picked from the Input Map, or a variable holding its name.")).param("seconds", "0.6", "Under", "How long the control may stay down and still be a tap, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __held_{uid}: float = 0.0\nvar __before_{uid}: float = 0.0",
		"__before_{uid} = __held_{uid}\n__held_{uid} = __held_{uid} + delta if Input.is_action_pressed(&{action}) else 0.0"))


static func _holds(descriptors: Array[ACEDescriptor]) -> void:
	descriptors.append(F.cond("OnHeldFor", "On Held For", "__held_{uid} >= {seconds} and __held_{uid} - delta < {seconds}", GESTURES, "On {action} held for {seconds} s", "True on the ONE frame a control has been down for the time given - a charged shot, a hold-to-confirm. It fires once and not on every tick after, so it needs no flag of its own. Is Held For is the form that stays true. Needs a per-frame trigger.").param_built(_control("action", "Control", "The control to hold. Picked from the Input Map, or a variable holding its name.")).param("seconds", "0.6", "For", "How long it must be down, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __held_{uid}: float = 0.0",
		"__held_{uid} = __held_{uid} + delta if Input.is_action_pressed(&{action}) else 0.0").featured())
	descriptors.append(F.cond("IsHeldFor", "Is Held For", "__held_{uid} >= {seconds}", GESTURES, "{action} has been held for {seconds} s", "True on every frame after a control has been down for the time given, for as long as it stays down - keep charging, keep running. On Held For is the form that is true on the one frame it is reached. Needs a per-frame trigger.").param_built(_control("action", "Control", "The control being held. Picked from the Input Map, or a variable holding its name.")).param("seconds", "0.6", "For", "How long it must have been down, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __held_{uid}: float = 0.0",
		"__held_{uid} = __held_{uid} + delta if Input.is_action_pressed(&{action}) else 0.0"))
	descriptors.append(F.act("CountHoldTime", "Count Hold Time", "{variable} = {variable} + delta if Input.is_action_pressed(&{action}) else 0.0", GESTURES, "Count hold time of {action} in {variable}", "Adds the frame's seconds to a number variable of yours while the control is down, and puts it back to 0 when the control comes up - what a charge bar reads. The variable is yours: set it as a number, and read it anywhere. Put it under Every tick.").param_built(_control("action", "Control", "The control whose hold is counted. Picked from the Input Map, or a variable holding its name.")).param("variable", "charge", "Count in", "The number variable that holds how long the control has been down.", "variable_reference").featured())


static func _together(descriptors: Array[ACEDescriptor]) -> void:
	descriptors.append(F.cond("OnPressedTogether", "On Pressed Together", "(Input.is_action_just_pressed(&{first}) and __second_{uid} <= {seconds}) or (Input.is_action_just_pressed(&{second}) and __first_{uid} <= {seconds})", GESTURES, "On {first} and {second} pressed together within {seconds} s", "True on the frame the second of two controls goes down, when the first went down within the time given - in either order, because nobody presses two buttons on the same frame. A guard break on block and attack. 0.08 s is about five frames at 60 fps. Needs a per-frame trigger.").param_built(_control("first", "First control", "One of the two controls. Picked from the Input Map, or a variable holding its name.", 0)).param_built(_control("second", "Second control", "The other control. Picked from the Input Map, or a variable holding its name.", 1)).param("seconds", "0.08", "Within", "The longest gap between the two presses, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __first_{uid}: float = INF\nvar __second_{uid}: float = INF",
		"__first_{uid} = 0.0 if Input.is_action_just_pressed(&{first}) else __first_{uid} + delta\n__second_{uid} = 0.0 if Input.is_action_just_pressed(&{second}) else __second_{uid} + delta",
		"__first_{uid} = INF\n__second_{uid} = INF"))
	descriptors.append(F.cond("OnPressedInOrder", "On Pressed In Order", "__order_{uid}({controls}, {seconds})", GESTURES, "On {controls} pressed in order, each within {seconds} s", "True on the frame the last control of a short run goes down, each one within the time given of the one before - down, down and right, attack. A wrong control starts the run again. Long move lists with priorities and scores stay the Combo Box behaviour's job. Needs a per-frame trigger.").param("controls", "[\"ui_down\", \"ui_right\", \"ui_accept\"]", "Controls", "The controls in the order they are pressed, as a list of Input Map names, or a variable holding such a list.", "expression").param("seconds", "0.3", "Each within", "The longest gap between one press and the next, in seconds. A number, a variable, or a player option.", "expression").stateful(
		"var __step_{uid}: int = 0\nvar __since_{uid}: float = 0.0\n\nfunc __order_{uid}(controls: Array, within: float) -> bool:\n\tif controls.is_empty():\n\t\treturn false\n\tif __step_{uid} > 0 and __since_{uid} > within:\n\t\t__step_{uid} = 0\n\tif Input.is_action_just_pressed(controls[__step_{uid}]):\n\t\t__step_{uid} += 1\n\t\t__since_{uid} = 0.0\n\t\tif __step_{uid} >= controls.size():\n\t\t\t__step_{uid} = 0\n\t\t\treturn true\n\telse:\n\t\tfor control: Variant in controls:\n\t\t\tif Input.is_action_just_pressed(control):\n\t\t\t\t__step_{uid} = 1 if control == controls[0] else 0\n\t\t\t\t__since_{uid} = 0.0\n\treturn false",
		"__since_{uid} += delta"))


static func section_descriptions() -> Dictionary:
	return {
		GESTURES: "Holds, double presses and two controls at once, on the controls in the Input Map. Each row keeps its own small variable and counts with the frame's delta, so it stops in a pause and follows the time scale.",
	}
