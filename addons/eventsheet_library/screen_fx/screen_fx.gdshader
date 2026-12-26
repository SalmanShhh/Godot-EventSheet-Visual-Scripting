// Screen FX - the pack's own full-screen effects, on one rectangle that samples what has already been
// drawn.
//
// A full-screen effect in Godot is a CanvasLayer holding a ColorRect whose shader reads
// `hint_screen_texture`: the rectangle covers the viewport, the shader is handed the frame so far,
// and whatever it writes is what the player sees. All of these effects live in one shader on one
// rectangle so the screen is read once per frame rather than once per effect.
//
// Every dial rests at a value that draws the screen back unchanged, so a rectangle nobody has asked
// for anything costs one full-screen copy - which is why the pack hides the rectangle whenever every
// effect is idle, and costs nothing at all at rest.
shader_type canvas_item;

// Whatever has already been drawn this frame - the whole screen, sampled back.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;

// How far the blur reaches, in mip levels of the screen. 0 is sharp.
uniform float blur : hint_range(0.0, 6.0) = 0.0;

// The colour the screen fades towards, and how far it has faded. 0 shows the game.
uniform vec4 fade_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fade_amount : hint_range(0.0, 1.0) = 0.0;

// The shockwave ring: where it started (in screen coordinates, 0 to 1), how far it has travelled,
// and how hard it pushes. A strength of 0 is no ring.
uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_radius : hint_range(0.0, 2.0) = 0.0;
uniform float shock_strength : hint_range(0.0, 1.0) = 0.0;

// How far the red and blue channels are pulled apart, for the moment a hit lands. 0 is aligned.
uniform float chromatic : hint_range(0.0, 1.0) = 0.0;

// A second soft focus, for a blur that comes and goes over whatever Blur is holding.
uniform float blur_pulse : hint_range(0.0, 6.0) = 0.0;

// The directional blur: the length of the smear in pixels and the way it points.
uniform float streak = 0.0;
uniform vec2 streak_way = vec2(1.0, 0.0);

// The motion blur: the camera's move this frame in pixels, how much of it becomes smear, and the
// longest the smear may get. An amount of 0 is none.
uniform vec2 motion_move = vec2(0.0, 0.0);
uniform float motion_amount = 0.0;
uniform float motion_longest = 24.0;

// The radial blur: how far it reaches towards the centre, as a part of the distance.
uniform float zoom_streak : hint_range(0.0, 1.0) = 0.0;
uniform vec2 zoom_centre = vec2(0.5, 0.5);

// How far the colours are flipped, and how far the screen is dimmed (what a flip becomes while no
// flashing is asked for).
uniform float invert : hint_range(0.0, 1.0) = 0.0;
uniform float dim : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 looked_up = SCREEN_UV;
	// The ring: pixels within a band of the travelling radius are pushed outwards from the centre,
	// hardest at the band's middle. Outside the band nothing moves, so the cost of a ring nobody
	// fired is one comparison.
	if (shock_strength > 0.0) {
		vec2 from_centre = SCREEN_UV - shock_center;
		float distance_out = length(from_centre);
		float band = 1.0 - smoothstep(0.0, 0.1, abs(distance_out - shock_radius));
		looked_up += normalize(from_centre + vec2(0.0001)) * band * shock_strength * 0.05;
	}
	float soft = max(blur, blur_pulse);
	// The straight smear (directional and motion together) and the one towards a point.
	vec2 moved = motion_move * motion_amount;
	float moved_length = length(moved);
	if (moved_length > motion_longest) {
		moved *= motion_longest / moved_length;
	}
	vec2 along = (streak_way * streak + moved) * SCREEN_PIXEL_SIZE;
	vec2 inward = (zoom_centre - looked_up) * zoom_streak;
	bool smeared = dot(along, along) + dot(inward, inward) > 0.0;
	// The channels are pulled apart along the line from the centre, which is what a lens does.
	vec2 apart = (looked_up - vec2(0.5)) * chromatic * 0.02;
	vec3 seen;
	if (smeared) {
		// Eight reads of the screen and no more, whatever is smearing it. A split of the channels
		// running at the same time is spread over the same eight: red leans to the first of them,
		// blue to the last.
		vec3 sum = vec3(0.0);
		vec3 weights = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float t = float(i) / 7.0;
			vec3 weight = chromatic > 0.0 ? vec3(1.0 - t, 1.0 - abs(2.0 * t - 1.0), t) : vec3(1.0);
			vec2 at = looked_up + along * (t - 0.5) + inward * t + apart * (1.0 - 2.0 * t);
			sum += textureLod(screen, at, soft).rgb * weight;
			weights += weight;
		}
		seen = sum / weights;
	} else if (chromatic > 0.0) {
		seen = vec3(
			textureLod(screen, looked_up + apart, soft).r,
			textureLod(screen, looked_up, soft).g,
			textureLod(screen, looked_up - apart, soft).b);
	} else {
		seen = textureLod(screen, looked_up, soft).rgb;
	}
	seen = mix(seen, vec3(1.0) - seen, clamp(invert, 0.0, 1.0)) * (1.0 - clamp(dim, 0.0, 1.0));
	COLOR = vec4(mix(seen, fade_color.rgb, clamp(fade_amount, 0.0, 1.0) * fade_color.a), 1.0);
}
