// Ghosting - the picture from a moment ago stays and fades while the new one shows through, for a drunk or dazed player.
//
// One of the post stack's own effects: the stack gives every entry its own full-screen rectangle
// wearing one of these files, and turns `strength` from the rows. At 0 the screen arrives back
// exactly as it was drawn, which is the value an entry rests at. A screen on which nothing moves
// arrives back as it was drawn at any strength.
//
// It reads the screen back and one kept picture, so it costs two reads per pixel of the viewport while it is on. The
// layer keeps that picture and hands over everything below the first three dials.
shader_type canvas_item;
render_mode unshaded;

// Whatever has already been drawn this frame, including every post effect under this one.
uniform sampler2D screen : hint_screen_texture, filter_nearest;

// How strongly the old picture shows. 0 is the screen unchanged; 1 shows about half of it.
uniform float strength : hint_range(0.0, 1.0) = 0.0;

// Real seconds until an old picture is nearly gone (a twentieth left) at full strength.
uniform float linger : hint_range(0.1, 1.5) = 0.45;

// Real seconds between two old pictures, which is what makes separate copies and not one long smear.
uniform float echo_gap : hint_range(0.05, 0.2) = 0.1;

// The kept picture, and how many seconds lie between it and the one before it. 0 is no picture yet.
uniform sampler2D older : filter_nearest, repeat_disable;
uniform float aged = 0.0;

// True when the viewport keeps its picture in 16 bits, whose steps shrink in the dark.
uniform bool deep = false;

// Another number every frame, so the rounding below falls differently each time.
uniform int roll = 0;

// Boxes of the screen (left, top, right, bottom, each 0 to 1) that are left alone, for the interface.
uniform vec4 sharp_boxes[16];
uniform int sharp_count = 0;

void fragment() {
	vec3 now = texture(screen, SCREEN_UV).rgb;
	bool left_alone = aged <= 0.0 || strength <= 0.0;
	for (int i = 0; i < sharp_count; i++) {
		vec4 box = sharp_boxes[i];
		if (SCREEN_UV.x >= box.x && SCREEN_UV.y >= box.y && SCREEN_UV.x <= box.z && SCREEN_UV.y <= box.w) {
			left_alone = true;
		}
	}
	// Leave without reading the kept picture at all: before its first copy it can hold nonsense, and
	// nonsense times zero is still nonsense that would then be kept for ever.
	vec3 left = vec3(0.0);
	if (!left_alone) {
		float keep = strength * exp(-3.0 * max(aged, clamp(echo_gap, 0.05, 0.2)) / max(linger, 0.05));
		vec3 away = texture(older, SCREEN_UV).rgb - now;
		// Round up or down by chance, weighted by the fraction. On average the fade is exact at
		// any frame rate, and no pixel stays stuck one rounding step short, which would leave a stain.
		uint mixed = uint(FRAGCOORD.x) * 1973u + uint(FRAGCOORD.y) * 9277u + uint(roll) * 26699u;
		mixed = (mixed ^ (mixed >> 16u)) * 73244475u;
		mixed = (mixed ^ (mixed >> 16u)) * 73244475u;
		float chance = float((mixed ^ (mixed >> 16u)) & 65535u) / 65536.0;
		vec3 grid = vec3(1.0 / 255.0);
		if (deep) {
			grid = exp2(floor(log2(max(now + abs(away), vec3(0.0001))))) / 1024.0;
		}
		left = sign(away) * floor(abs(away) * keep / grid + vec3(chance)) * grid;
		left = sign(left) * min(abs(left), abs(away));
	}
	COLOR = vec4(now + left, 1.0);
}
