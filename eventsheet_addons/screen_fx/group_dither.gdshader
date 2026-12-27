// Group Dither - the objects under one CanvasGroup in a few colours and a pattern of dots, and
// nothing else on the screen.
//
// Put group_dither.tres on the CanvasGroup's Material. The dots move with the group, so they stay
// still on it while the camera moves. Only the colour is dithered: see-through stays see-through.
shader_type canvas_item;
render_mode unshaded;

// The picture of everything under the CanvasGroup, with colour already multiplied by alpha.
uniform sampler2D group_picture : hint_screen_texture, repeat_disable, filter_nearest;

// How far towards the dithered picture. 0 is the group unchanged.
uniform float strength : hint_range(0.0, 1.0) = 1.0;

// How many levels red, green and blue each keep. 2 is the harshest.
uniform float levels : hint_range(2.0, 32.0) = 4.0;

// How big one dot of the pattern is, in screen pixels.
uniform float dot_size : hint_range(1.0, 8.0) = 1.0;

// Where the group stands on the screen, in pixels.
varying flat vec2 group_at;

void vertex() {
	group_at = (CANVAS_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
}

// The ordered 4 by 4 pattern: each cell of the tile has its own place from 0 to 15.
float threshold_at(vec2 cell) {
	float x = mod(floor(cell.x), 4.0);
	float y = mod(floor(cell.y), 4.0);
	float x_low = mod(x, 2.0);
	float x_high = floor(x * 0.5);
	float y_low = mod(y, 2.0);
	float y_high = floor(y * 0.5);
	float place = x_low * 8.0 + y_low * 4.0 + x_high * 2.0 + y_high;
	return (place + 0.5) / 16.0;
}

void fragment() {
	vec4 seen = textureLod(group_picture, SCREEN_UV, 0.0);
	if (seen.a > 0.0001) {
		seen.rgb /= seen.a;
	}
	vec2 cell = floor((floor(SCREEN_UV / SCREEN_PIXEL_SIZE) - floor(group_at)) / max(dot_size, 1.0));
	float step_count = max(levels - 1.0, 1.0);
	float nudge = (threshold_at(cell) - 0.5) / step_count;
	vec3 dithered = floor(clamp(seen.rgb + vec3(nudge), vec3(0.0), vec3(1.0)) * step_count + 0.5) / step_count;
	seen.rgb = mix(seen.rgb, dithered, clamp(strength, 0.0, 1.0));
	COLOR *= seen;
}
