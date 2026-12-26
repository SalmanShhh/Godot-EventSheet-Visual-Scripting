// Double vision - everything is seen twice, and the two copies drift slowly, for a drunk or dizzy player.
//
// One of the post stack's own effects: the stack gives every entry its own full-screen rectangle
// wearing one of these files, and turns `strength` from the rows. At 0 the screen arrives back
// exactly as it was drawn, which is the value an entry rests at.
//
// It reads the screen back twice per pixel of the viewport while it is on, and keeps no older picture.
shader_type canvas_item;

// Whatever has already been drawn this frame, including every post effect under this one.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;

// How far apart the two copies are, as a share of `apart`. 0 is the screen unchanged.
uniform float strength : hint_range(0.0, 1.0) = 0.0;

// How far apart the two copies are at full strength, in percent of the screen width.
uniform float apart : hint_range(0.0, 10.0) = 3.0;

// How fast the two copies wander. 0 holds them still.
uniform float drift_speed : hint_range(0.0, 4.0) = 0.8;

// Where in its wander it starts, 0 to 6.3.
uniform float phase : hint_range(0.0, 6.3) = 0.0;

void fragment() {
	float drift = TIME * drift_speed + phase;
	vec2 shift = vec2(0.8 + 0.2 * cos(drift), 0.35 * sin(drift * 1.3)) * apart * 0.01 * strength * 0.5;
	COLOR = vec4(mix(texture(screen, SCREEN_UV - shift).rgb, texture(screen, SCREEN_UV + shift).rgb, 0.5), 1.0);
}
