// The look of the first 3D consoles. The four shaders of this folder share this file and differ
// only in their render modes: which sides of a triangle are drawn, and whether you see through it.

group_uniforms retro;
/** How far the corners jump onto the screen grid. 0 is Godot's own picture, 1 is right on the grid. A script may set more, which goes past it. */
uniform float wobble : hint_range(0.0, 1.0, 0.01) = 1.0;
/** Lines of the screen grid from top to bottom. Fewer lines wobble more. */
uniform float grid_height : hint_range(60.0, 1080.0, 1.0) = 240.0;
/** How much textures bend on surfaces seen at an angle. 0 is Godot's own picture. */
uniform float warp : hint_range(0.0, 1.0, 0.01) = 1.0;

// Named like the properties of StandardMaterial3D, and meaning the same.
group_uniforms material;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_nearest, repeat_enable;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform bool vertex_color_use_as_albedo = false;
uniform bool vertex_color_is_srgb = false;
/** Shows the texture and colour as they are, with no light or shadow on them. */
uniform bool unshaded = false;
#ifndef SEE_THROUGH
/** Pixels of the texture with less alpha than this are cut out. 0 cuts nothing. */
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0, 0.01) = 0.0;
#endif

// The texture position times a weight, and the weight.
varying vec3 warped_uv;


void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Not for a shadow, which is drawn from the light, where the screen grid means nothing. Not for a
	// corner behind the camera either: it has no place on the screen.
	if (!IN_SHADOW_PASS && clip.w > 0.0) {
		vec2 half_grid = 0.5 * grid_height * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		vec2 on_screen = clip.xy / clip.w;
		vec2 to_grid = round(on_screen * half_grid) / half_grid - on_screen;
		// A pulse goes past the grid, but not at the edge of the screen: Godot does not draw what is
		// outside, so a corner pulled in from there would show a gap.
		float to_edge = 1.0 - max(abs(on_screen.x), abs(on_screen.y));
		// Only the picture of the corner moves. VERTEX stays, so light, shadow and fog do too.
		mat4 shift = mat4(1.0);
		shift[3].xy = to_grid * min(wobble, max(1.0, 8.0 * to_edge));
		PROJECTION_MATRIX = shift * PROJECTION_MATRIX;
	}

	// Godot stretches a texture with the distance to the camera, clip.w, taken into account. Weighing
	// the texture position with that same distance takes it out again.
	float weight = pow(max(clip.w, 0.05), warp);
	warped_uv = vec3((UV * uv1_scale.xy + uv1_offset.xy) * weight, weight);

	if (!vertex_color_use_as_albedo) {
		COLOR = vec4(1.0);
	} else if (vertex_color_is_srgb && !OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}


void fragment() {
	vec4 color = albedo_color * texture(albedo_texture, warped_uv.xy / warped_uv.z) * COLOR;
	if (unshaded) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = color.rgb;
	} else {
		ALBEDO = color.rgb;
	}
	ALPHA = color.a;
#ifndef SEE_THROUGH
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
#endif
}
