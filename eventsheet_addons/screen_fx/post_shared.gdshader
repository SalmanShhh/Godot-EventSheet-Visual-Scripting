// Shared pass - several neighbours of the post stack in one go, over one copy of the screen.
//
// Every effect in here reads nothing but its own pixel, so the next one can start from the colour the
// last one arrived at instead of from the screen. The stack hands over a short list: which effects,
// in which order, and the dials of each. Only the ones on the list are worked out.
//
// Each function below is the effect's own file with the screen taken as `seen`. The stack uses this
// file when two or more of them follow each other, and the effect's own file when one stands alone.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;

// How many effects are on the list, which they are, and what each one's dials hold: the strength
// first, then its own in the order the stack lists them, two groups of four for each effect.
uniform int effect_count = 0;
uniform int effect_kinds[8];
uniform vec4 effect_dials[16];
uniform vec4 effect_colours[8] : source_color;

// The colour grade's lookup table.
uniform sampler2D grade_table : source_color, filter_linear;

// How many levels a channel of the screen can hold, or 0 for a screen of 16 bit floats (HDR 2D).
uniform float levels_kept = 255.0;

// Between two effects the colour is rounded the way the screen rounds it when each one is drawn by
// itself: written as a 16 bit float, except to a screen of 10 bits, and then kept in whole levels.
vec3 as_the_screen_holds(vec3 colour) {
	vec3 held = colour;
	if (levels_kept < 1000.0) {
		held = uintBitsToFloat(floatBitsToUint(colour) & uvec3(4294959104u));
	}
	if (levels_kept > 0.0) {
		held = floor(clamp(held, vec3(0.0), vec3(1.0)) * levels_kept + 0.5) / levels_kept;
	}
	return held;
}

vec3 vignette(vec3 seen, vec2 screen_uv, float strength, vec4 vignette_color, float softness) {
	float out_from_middle = length(screen_uv - vec2(0.5)) * 1.4142;
	float shade = smoothstep(1.0 - softness, 1.0, out_from_middle) * strength;
	return mix(seen, vignette_color.rgb, shade * vignette_color.a);
}

vec3 letterbox(vec3 seen, vec2 screen_uv, float strength, vec4 bar_colour, float bar_depth, float feather) {
	float depth = bar_depth * clamp(strength, 0.0, 1.0);
	float edge = max(feather, 0.0005);
	float from_top = smoothstep(depth, depth - edge, screen_uv.y);
	float from_bottom = smoothstep(1.0 - depth, 1.0 - depth + edge, screen_uv.y);
	float covered = clamp(from_top + from_bottom, 0.0, 1.0) * bar_colour.a;
	return mix(seen, bar_colour.rgb, covered);
}

vec3 scanlines(vec3 seen, vec2 screen_uv, float time, float strength, float line_count, float roll_speed) {
	float phase = screen_uv.y * line_count + time * roll_speed;
	float line = 0.5 + 0.5 * cos(phase * 6.2831853);
	return mix(seen, vec3(0.0), line * strength);
}

vec3 desaturate(vec3 seen, vec2 screen_uv, vec2 pixel_size, float strength, vec4 drain_towards, float reach, float softness, bool colour_inside, vec2 centre) {
	float grey = dot(seen, vec3(0.2126, 0.7152, 0.0722));
	vec3 drained = vec3(grey) * drain_towards.rgb;
	float share = 1.0;
	if (reach >= 0.0) {
		float away = length((screen_uv - centre) / pixel_size);
		float edge = max(reach, 0.0001);
		float soft = max(clamp(softness, 0.0, 1.0) * edge, 0.5);
		share = 1.0 - smoothstep(edge - soft, edge, away);
		if (colour_inside) {
			share = 1.0 - share;
		}
	}
	return mix(seen, drained, clamp(strength, 0.0, 1.0) * share);
}

vec3 saturate_colours(vec3 seen, float strength, float saturation) {
	float grey = dot(seen, vec3(0.2126, 0.7152, 0.0722));
	vec3 boosted = mix(vec3(grey), seen, saturation);
	return clamp(mix(seen, boosted, clamp(strength, 0.0, 1.0)), vec3(0.0), vec3(1.0));
}

vec3 graded(vec3 colour, float steps) {
	vec3 held = clamp(colour, vec3(0.0), vec3(1.0));
	float last = steps - 1.0;
	float blue = held.b * last;
	float low = floor(blue);
	float high = min(low + 1.0, last);
	vec2 inside = vec2(held.r, held.g) * (last / steps) + vec2(0.5 / steps);
	vec3 lower = textureLod(grade_table, vec2((low + inside.x) / steps, inside.y), 0.0).rgb;
	vec3 upper = textureLod(grade_table, vec2((high + inside.x) / steps, inside.y), 0.0).rgb;
	return mix(lower, upper, blue - low);
}

vec3 colour_grade(vec3 seen, float strength, float lut_size) {
	if (lut_size < 2.0) {
		return seen;
	} else {
		return mix(seen, graded(seen, lut_size), clamp(strength, 0.0, 1.0));
	}
}

vec3 seen_as(vec3 colour, int kind) {
	if (kind == 1) {
		return vec3(
			dot(colour, vec3(0.567, 0.433, 0.0)),
			dot(colour, vec3(0.558, 0.442, 0.0)),
			dot(colour, vec3(0.0, 0.242, 0.758)));
	}
	if (kind == 2) {
		return vec3(
			dot(colour, vec3(0.625, 0.375, 0.0)),
			dot(colour, vec3(0.7, 0.3, 0.0)),
			dot(colour, vec3(0.0, 0.3, 0.7)));
	}
	if (kind == 3) {
		return vec3(
			dot(colour, vec3(0.95, 0.05, 0.0)),
			dot(colour, vec3(0.0, 0.433, 0.567)),
			dot(colour, vec3(0.0, 0.475, 0.525)));
	}
	return colour;
}

vec3 correct_colours(vec3 seen, float strength, int vision, float spread_green, float spread_blue) {
	if (vision == 0) {
		return seen;
	} else {
		vec3 lost = seen - seen_as(seen, vision);
		vec3 pushed = vec3(
			0.0,
			lost.r * spread_green + lost.g,
			lost.r * spread_blue + lost.b);
		vec3 readable = clamp(seen + pushed, vec3(0.0), vec3(1.0));
		return mix(seen, readable, clamp(strength, 0.0, 1.0));
	}
}

vec3 see_as(vec3 seen, float strength, int vision) {
	vec3 simulated = seen_as(seen, vision);
	return mix(seen, simulated, clamp(strength, 0.0, 1.0));
}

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

vec3 dither(vec3 seen, vec2 pixel, float strength, float levels, float dot_size) {
	vec2 cell = floor(pixel / max(dot_size, 1.0));
	float step_count = max(levels - 1.0, 1.0);
	float nudge = (threshold_at(cell) - 0.5) / step_count;
	vec3 dithered = floor(clamp(seen + vec3(nudge), vec3(0.0), vec3(1.0)) * step_count + 0.5) / step_count;
	return mix(seen, dithered, clamp(strength, 0.0, 1.0));
}

float speck(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 film_grain(vec3 seen, vec2 pixel, float time, float strength, float grain_size, float grain_speed) {
	vec2 cell = floor(pixel / max(grain_size, 1.0));
	float frame = floor(time * max(grain_speed, 0.001));
	float noise = speck(cell + vec2(frame, frame * 1.7)) - 0.5;
	return clamp(seen + vec3(noise) * strength * 0.5, vec3(0.0), vec3(1.0));
}

void fragment() {
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	for (int at = 0; at < effect_count; at++) {
		vec4 dials = effect_dials[at * 2];
		vec4 more = effect_dials[at * 2 + 1];
		vec4 colour = effect_colours[at];
		switch (effect_kinds[at]) {
			case 0:
				seen = vignette(seen, SCREEN_UV, dials.x, colour, dials.y);
				break;
			case 1:
				seen = letterbox(seen, SCREEN_UV, dials.x, colour, dials.y, dials.z);
				break;
			case 2:
				seen = scanlines(seen, SCREEN_UV, TIME, dials.x, dials.y, dials.z);
				break;
			case 3:
				seen = desaturate(seen, SCREEN_UV, SCREEN_PIXEL_SIZE, dials.x, colour, dials.y, dials.z, dials.w > 0.5, more.xy);
				break;
			case 4:
				seen = saturate_colours(seen, dials.x, dials.y);
				break;
			case 5:
				seen = colour_grade(seen, dials.x, dials.y);
				break;
			case 6:
				seen = correct_colours(seen, dials.x, int(dials.y), dials.z, dials.w);
				break;
			case 7:
				seen = see_as(seen, dials.x, int(dials.y));
				break;
			case 8:
				seen = dither(seen, FRAGCOORD.xy, dials.x, dials.y, dials.z);
				break;
			case 9:
				seen = film_grain(seen, FRAGCOORD.xy, TIME, dials.x, dials.y, dials.z);
				break;
		}
		seen = as_the_screen_holds(seen);
	}
	COLOR = vec4(seen, 1.0);
}
