# Godot EventSheets - the words about every juice card field that the kinds themselves do not carry (editor-only, UI-free).
#
# A kind's fields come from three files that write them in place. Two things about a field were left out of most of them:
# a brief sentence saying what it is, and what the card plays as when a saved list does NOT hold the word at all. Both live
# here, side by side, and are put on the fields when the vocabulary is built, so the card editor (its tooltips and what an
# empty box shows), the Inspector of a typed card and the classes written from these descriptions all read one place.
#
# `ABSENT` is NOT the number a new card starts with. A card saved without a word plays as the Juice Player reads the word
# when it is missing (a saved Shake with no amount is 1.0 strong, a new one is 0.4), and turning an old list into typed cards
# has to write exactly that, never the new-card number. A word not listed under its kind plays as its own zero: 0, false,
# empty, or no node.
#
# Loaded BY PATH from the card schema, so the first open of the editor does not compile it.
@tool
extends RefCounted

## What a word plays as when a saved card leaves it out, for each kind. Only the words that are not their own zero.
const ABSENT: Dictionary = {
	"shake": {"amount": 1.0},
	"hitstop": {"amount": 1.0},
	"slowmo": {"amount": 1.0},
	"flash": {"amount": 1.0},
	"punch": {"amount": 1.0},
	"zoom": {"amount": 1.0},
	"shockwave": {"amount": 1.0},
	"chromatic": {"amount": 1.0},
	"pulse": {"amount": 1.0, "angle": 30.0, "longest": 24.0, "from": "here", "linger": 0.45, "echo_gap": 0.1, "apart": 3.0},
	"hold": {"amount": 1.0},
	"sound": {"bus": "Master", "pitch": 1.0, "heard_from": "here"},
	"fade_bus": {"amount": 1.0},
	"vibrate": {"weak": 0.5, "strong": 0.5, "controller": "all"},
	"loop_back": {"to_hold": true, "to_loop_start": true, "loops": 1},
	"tween_property": {"amount": 1.0, "trans": "linear", "ease": "in_out"},
	"play_player": {"amount": 1.0},
	"particles": {"do": "restart"},
	"spawn_scene": {"at": "here"},
	"show_hide": {"do": "flash"},
	"squash_stretch": {"amount": 0.3},
	"punch_position": {"y": -10.0},
	"punch_rotation": {"amount": 10.0},
	"shader_value": {"trans": "sine", "only_this": true},
	"push": {"direction": "away", "speed": 300.0, "y": -1.0, "scaled": true},
	"force_for_a_time": {"y": -400.0},
	"gravity_for_a_time": {"amount": 0.2},
	"pop": {"amount": 1.3},
	"pause_player": {"mode": "pause"},
	"collision_layer_for": {"layer": 1, "part": "mask"},
	"remove_node": {"after_list": true},
	"draw_order": {"z_index": 10},
	"switch_node": {"do": "for_a_time", "visible": true, "process": true},
	"rotate_by": {"degrees": 45.0},
	"rotate_to": {"degrees": 90.0},
	"rotation_shake": {"degrees": 10.0, "fade_out": true},
	"light": {"back": true, "back_seconds": 0.2, "ease": "out", "energy_to": 3.0, "colour_to": Color(1.0, 0.6, 0.2)},
	"scene_look": {"property": "glow_intensity", "back_seconds": 0.3},
	"bus_effect": {"bus": "Master", "how": "muffle", "to": 400.0, "back_seconds": 0.2},
	"sound_speed": {"speed": 0.5, "back_seconds": 0.3},
	"spring": {"property": "scale"},
	"slow_object": {"speed": 0.3},
	"animation_parameter": {"back": true, "back_seconds": 0.2},
	"chromatic_shake": {"amount": 12.0, "mode": "reducing", "direction": "wander"},
	"grayscale": {"amount": 1.0, "shape": "screen", "fade_in": 0.2, "fade_out": 0.4, "screen_x": 0.5, "screen_y": 0.5, "reach": 800.0, "softness": 0.2},
	"position_shake": {"amount": 8.0, "fade_out": true, "weight_x": 1.0, "weight_y": 1.0, "weight_z": 1.0, "jumps": 30.0},
}

## The words a kind may leave out and mean something by it: the player tells a card that holds the word from one that does
## not, whatever number the word would hold. A typed card keeps these empty until they are set.
const OPTIONAL: Dictionary = {
	"spring": ["damping", "frequency"],
	"scene_look": ["to"],
	"light": ["energy_from", "colour_from"],
}

## Words a kind writes into a plain step only together, because the player reads a card that holds ANY of them differently
## from one that holds none (a shake with a fade tick or a curve is a timed shake, a tween with a node or a target is the
## whole tween). Each entry lists them, and a plain test (GDScript over the card's own members, or empty) that also counts as
## "set to something the plain form does not say"; a word that differs from what it plays as when missing counts too.
const TOGETHER: Dictionary = {
	"pulse": [{"keys": ["angle", "longest", "from"]}, {"keys": ["linger", "echo_gap"]}, {"keys": ["apart"]}],
	"shake": {"keys": ["fade_in", "fade_out", "curve"], "also": "seconds > 0.0"},
	"tween_property": {"keys": ["node", "to", "from", "trans", "ease", "relative", "back"], "also": ""},
}

## One brief sentence for each field that has none of its own, by kind and word.
const HELP: Dictionary = {
	"stop_sound": {"effect": "The Sound card above to stop. Left empty, every sound this player started is stopped.", "seconds": "How long the sound takes to fade out. 0 cuts it at once."},
	"fade_bus": {"effect": "The audio bus to fade.", "amount": "The volume the bus fades to, in decibels. 0 is full, negative is quieter.", "seconds": "How long the fade takes."},
	"vibrate": {"controller": "Which controller buzzes: every one, the one used last, or one by number.", "weak": "How hard the weak motor turns, from 0 to 1.", "strong": "How hard the strong motor turns, from 0 to 1.", "seconds": "How long the controller buzzes."},
	"pause": {"seconds": "How long the list waits before the next card."},
	"tween_property": {"node": "The node whose property changes. Left empty, the object this player is under.", "effect": "The property to change, such as rotation or modulate.", "from": "Where the property starts. Left empty, it starts from where it is now.", "to": "The value the property ends at.", "seconds": "How long the change takes.", "trans": "The shape of the movement between the two values.", "ease": "Which end of the movement is slow.", "back": "On: the property goes back to where it started once it arrives.", "relative": "On: the value is added to what the property holds, instead of replacing it."},
	"emit_signal": {"node": "The node whose signal is fired. Left empty, this player.", "effect": "The word sent out through On Juice Signal when no node signal is picked.", "signal": "The signal of the node to fire.", "args": "The values handed to the signal, in order."},
	"play_player": {"player": "The Juice Player to play along with this one.", "effect": "The name of a player to play, typed, when none is picked.", "amount": "How strong the other player's play is, as a share of this one's."},
	"particles": {"node": "The particles node to act on.", "do": "Play the burst again from the start, start it going, or stop it.", "seconds": "How long the particles are counted as lasting, so a Hold can wait for them."},
	"spawn_scene": {"scene": "The scene to add to the game.", "at": "Where the scene appears: at this object, or at a node you pick.", "node": "The node the scene appears at."},
	"animation": {"node": "The Animation Player to play.", "animation": "The clip to play.", "seconds": "How long the clip is stretched to. 0 plays it at its own speed."},
	"sprite_animation": {"node": "The animated sprite to play.", "animation": "The animation to play.", "seconds": "How long the animation is stretched to. 0 plays it at its own speed."},
	"show_hide": {"node": "The node to show or hide. Left empty, the object this player is under.", "do": "Show it, hide it, or show it for a time and then hide it again.", "seconds": "How long it stays shown."},
	"squash_stretch": {"amount": "How far the object squashes and stretches, as a share of its size.", "seconds": "How long it takes."},
	"punch_position": {"x": "How far the object is knocked sideways, in pixels.", "y": "How far the object is knocked down, in pixels. Negative is up.", "seconds": "How long it takes to settle back."},
	"punch_rotation": {"amount": "How far the object is knocked round, in degrees.", "seconds": "How long it takes to settle back."},
	"shader_value": {"node": "The node whose shader value changes. Left empty, the object this player is under.", "parameter": "The shader value to change.", "to": "The value it moves to.", "seconds": "How long the change takes.", "trans": "The shape of the movement.", "back": "On: the value goes back to where it started.", "only_this": "On: this object gets a copy of the material, so others using it do not change."},
	"push": {"body": "The body to push. Left empty, the object this player is under.", "direction": "Away from a node, the way it is already moving, or a fixed direction.", "from": "The node the body is pushed away from.", "x": "The fixed direction, sideways.", "y": "The fixed direction, up and down. Negative is up.", "z": "The fixed direction, in depth.", "speed": "How hard the push is.", "scaled": "On: a softer play of the list pushes less."},
	"force_for_a_time": {"body": "The body to push. Left empty, the object this player is under.", "x": "The force, sideways.", "y": "The force, up and down. Negative is up.", "z": "The force, in depth.", "seconds": "How long the force is held."},
	"gravity_for_a_time": {"body": "The body whose gravity changes. Left empty, the object this player is under.", "amount": "How much gravity the body feels. 1 is normal, 0 floats.", "seconds": "How long the change lasts."},
	"freeze_body": {"body": "The body to freeze. Left empty, the object this player is under.", "seconds": "How long it stays frozen."},
	"pop": {"node": "The node to pop. Left empty, the object this player is under.", "amount": "The size it grows to, as a share of its own. 1.3 is a third bigger.", "seconds": "How long it takes."},
	"fade": {"node": "The node to fade. Left empty, the object this player is under.", "amount": "How see-through it ends, from 0 (gone) to 1 (as it is).", "seconds": "How long the fade takes."},
	"grab_focus": {"node": "The control that takes the keyboard focus."},
	"count_to": {"node": "The label that counts.", "to": "The number it counts to, as text, or the name of a variable that holds it.", "seconds": "How long the count takes."},
	"reveal_text": {"node": "The label whose letters appear one by one.", "speed": "How many letters appear each second. 0 spreads them over the card's own seconds."},
	"fill_bar": {"node": "The bar that fills.", "to": "The value it fills to, as text, or the name of a variable that holds it.", "seconds": "How long the fill takes."},
	"call_method": {"node": "The node whose method is called.", "method": "The method to call.", "args": "The values handed to the method, in order."},
	"pause_player": {"player": "The Juice Player to pause or resume. Left empty, this player.", "mode": "Pause it, resume it, or flip whichever it is now."},
	"collision_for": {"node": "The collision shape to switch off.", "seconds": "How long it stays off."},
	"collision_layer_for": {"node": "The body whose layers change.", "part": "Change what it sees (its mask) or what it is on (its layer).", "layer": "Which layer number changes, from 1 to 32.", "on": "On: the layer is switched on. Off: it is switched off.", "seconds": "How long the layer stays changed."},
	"remove_node": {"node": "The node to remove. Left empty, the object this player is under.", "after_list": "On: the node goes when the whole list has finished. Off: at once."},
	"draw_order": {"node": "The node that is drawn in front. Left empty, the object this player is under.", "z_index": "The draw order it takes. Higher is in front.", "seconds": "How long it stays in front."},
	"switch_node": {"node": "The node to switch. Left empty, the object this player is under.", "do": "Switch it off for a time, switch it off, or switch it back on.", "visible": "On: it is hidden while off.", "process": "On: its scripts stop running while off.", "collision": "On: its collision is disabled while off.", "seconds": "How long it stays off."},
	"look_at": {"node": "The node that turns. Left empty, the object this player is under.", "target": "The node it turns to face.", "seconds": "How long the turn takes."},
	"rotate_by": {"node": "The node that turns. Left empty, the object this player is under.", "degrees": "How far it turns from where it is, in degrees.", "seconds": "How long the turn takes."},
	"rotate_to": {"node": "The node that turns. Left empty, the object this player is under.", "degrees": "The angle it turns to, in degrees.", "seconds": "How long the turn takes."},
	"rotation_shake": {"node": "The node that shakes round. Left empty, the object this player is under.", "degrees": "How far it swings either way, in degrees.", "seconds": "How long the shake lasts."},
	"light": {"node": "The light that flares. Left empty, the object this player is under.", "energy_from": "How bright it starts. Left empty, it starts from where it is.", "energy_to": "How bright the flare gets.", "colour_from": "The colour it starts. Left empty, it starts from where it is.", "colour_to": "The colour the flare turns to.", "seconds": "How long the flare takes to arrive.", "back": "On: the light fades back to how it was.", "back_seconds": "How long it takes to fade back.", "ease": "The shape of the flare."},
	"scene_look": {"node": "The world environment or camera that changes. Left empty, the scene's own.", "property": "Which part of the look changes.", "to": "The value it moves to.", "seconds": "How long the change takes.", "back_seconds": "How long it takes to go back."},
	"bus_effect": {"bus": "The audio bus that changes.", "how": "What happens to the bus: one setting of one audio effect moves, or one of its effects is switched on.", "to": "The value it moves to.", "slot": "Which effect on the bus, counting from 0.", "delay_ms": "The time between echoes.", "seconds": "How long the change is held.", "back_seconds": "How long it takes to go back."},
	"sound_speed": {"speed": "How fast every sound of the game plays. 1 is unchanged, 0.5 half as fast and an octave lower.", "seconds": "How long it holds that speed.", "back_seconds": "How long it takes to walk back to the speed the game had.", "follow_time": "On: the sound keeps to the game's time scale, so a Slowmo or a Hitstop is heard. Speed is not read."},
	"spring": {"node": "The node that springs. Left empty, the object this player is under.", "property": "The property that is kicked and swings back, such as scale.", "kick": "How far the property is kicked.", "damping": "How quickly the swinging dies away. Higher settles sooner.", "frequency": "How many swings each second."},
	"slow_object": {"node": "The node that slows. Left empty, the object this player is under.", "speed": "How fast it plays. 1 is normal, 0 is stopped.", "seconds": "How long it stays slow."},
	"animation_parameter": {"node": "The animation tree to change.", "parameter": "The parameter to change.", "to": "The value it moves to.", "seconds": "How long the change takes.", "back": "On: the parameter goes back to where it was.", "back_seconds": "How long it takes to go back."},
	"chromatic_shake": {"amount": "How far the colours split apart, in pixels.", "seconds": "How long the shake lasts.", "mode": "Close steadily, or hold and then snap shut.", "direction": "Wander in every direction, or split along one angle.", "angle": "The angle the colours split along, in degrees."},
	"grayscale": {"amount": "How grey it gets, from 0 to 1.", "shape": "Grey the whole screen, or a circle that grows from this object or from a place on the screen.", "seconds": "How long it stays grey.", "fade_in": "How long the colour takes to drain.", "fade_out": "How long the colour takes to return.", "stay": "On: it stays grey until another card brings the colour back.", "screen_x": "Where the circle starts, across the screen: 0 left, 1 right.", "screen_y": "Where the circle starts, down the screen: 0 top, 1 bottom.", "reach": "How wide the circle grows, in pixels.", "softness": "How soft the circle's edge is: 0 sharp, 1 soft.", "colour_inside": "On: the colour stays inside the circle and the outside goes grey."},
	"position_shake": {"node": "The node that shakes. Left empty, the object this player is under.", "amount": "How far it moves either way, in pixels (metres in 3D).", "seconds": "How long the shake lasts.", "weight_x": "How much of the amount goes sideways.", "weight_y": "How much of the amount goes up and down.", "weight_z": "How much of the amount goes in depth, for a 3D node.", "jumps": "How many times a second it jumps to a new place."},
}


## The brief sentence of a field of a kind, or "" when none is written here.
static func help_of(kind: String, key: String) -> String:
	return str((HELP.get(kind, {}) as Dictionary).get(key, ""))


## What a field of a kind plays as when a saved card leaves it out, or null when it plays as its own zero.
static func absent_of(kind: String, key: String) -> Variant:
	return (ABSENT.get(kind, {}) as Dictionary).get(key)


## Puts a brief sentence on every field of every kind that has none, and the word's absent play on every field that has
## one listed here. A field that already says either keeps its own sentence; a listed absent play always wins, because a
## kind that wrote one by hand for the editor's box (a rotation shake's Fade out) must say what the player really does.
static func describe(kinds: Array) -> void:
	for entry: Variant in kinds:
		var kind: Dictionary = entry as Dictionary
		var word: String = str(kind.get("kind", ""))
		for field_entry: Variant in kind.get("fields", []):
			var field: Dictionary = field_entry as Dictionary
			var key: String = str(field.get("key", ""))
			if str(field.get("help", "")).is_empty() and not help_of(word, key).is_empty():
				field["help"] = help_of(word, key)
			if (OPTIONAL.get(word, []) as Array).has(key):
				field["optional"] = true
			if (ABSENT.get(word, {}) as Dictionary).has(key) and not str(field.get("drawer", "")).begins_with("note"):
				field["unset"] = absent_of(word, key)
