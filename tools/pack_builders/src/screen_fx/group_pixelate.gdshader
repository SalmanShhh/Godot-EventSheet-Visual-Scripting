// Group Pixelate - the objects under one CanvasGroup in big square blocks, and nothing else on the screen.
//
// Put group_pixelate.tres on the CanvasGroup's Material. The blocks move with the group, so they
// stay still on it while the camera moves.
//
// A block can stick out past the objects by half its size. Above 20, raise the CanvasGroup's Fit
// Margin and Clear Margin to half of Pixel Size.
shader_type canvas_item;
render_mode unshaded;

// The picture of everything under the CanvasGroup, with colour already multiplied by alpha.
uniform sampler2D group_picture : hint_screen_texture, repeat_disable, filter_nearest;

// How far towards blocky. 0 is the group unchanged.
uniform float strength : hint_range(0.0, 1.0) = 1.0;

// How wide one block is at full strength, in screen pixels.
uniform float pixel_size : hint_range(1.0, 64.0) = 8.0;

// Where the group stands on the screen, in pixels.
varying flat vec2 group_at;

void vertex() {
	group_at = (CANVAS_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
}

void fragment() {
	// The blocks grow with strength, so a fade from 0 looks like the picture coming apart.
	float block = max(mix(1.0, pixel_size, clamp(strength, 0.0, 1.0)), 1.0);
	vec2 at = SCREEN_UV;
	if (block > 1.0) {
		vec2 from_group = SCREEN_UV / SCREEN_PIXEL_SIZE - group_at;
		vec2 middle = (floor(from_group / block) + 0.5) * block + group_at;
		// The centre of one pixel. The middle of a block of 8 is a corner between four.
		at = (floor(middle) + 0.5) * SCREEN_PIXEL_SIZE;
	}
	vec4 seen = textureLod(group_picture, at, 0.0);
	if (seen.a > 0.0001) {
		seen.rgb /= seen.a;
	}
	COLOR *= seen;
}
