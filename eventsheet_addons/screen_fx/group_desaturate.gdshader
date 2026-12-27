// Group Desaturate - the colour drains out of the objects under one CanvasGroup, and out of nothing
// else on the screen.
//
// Put group_desaturate.tres on the CanvasGroup's Material.
shader_type canvas_item;
render_mode unshaded;

// The picture of everything under the CanvasGroup, with colour already multiplied by alpha.
uniform sampler2D group_picture : hint_screen_texture, repeat_disable, filter_nearest;

// How much colour is gone. 0 is the group unchanged, 1 is grey.
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 seen = textureLod(group_picture, SCREEN_UV, 0.0);
	if (seen.a > 0.0001) {
		seen.rgb /= seen.a;
	}
	// The grey a person would see this colour as, by the weights the eye uses.
	float grey = dot(seen.rgb, vec3(0.2126, 0.7152, 0.0722));
	seen.rgb = mix(seen.rgb, vec3(grey), clamp(strength, 0.0, 1.0));
	COLOR *= seen;
}
