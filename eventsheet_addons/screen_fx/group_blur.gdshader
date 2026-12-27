// Group Blur - the objects under one CanvasGroup out of focus, and nothing else on the screen.
//
// Put group_blur.tres on the CanvasGroup's Material. The group's own picture is averaged with its
// transparency, so soft edges stay soft and no dark rim appears around them.
//
// The blur reaches past the objects: keep the CanvasGroup's Fit Margin and Clear Margin at Blur Size
// or more, or it is cut off at the edge. The margins count screen pixels too.
shader_type canvas_item;
render_mode unshaded;

// The picture of everything under the CanvasGroup, with colour already multiplied by alpha.
uniform sampler2D group_picture : hint_screen_texture, repeat_disable, filter_linear;

// How far towards blurred. 0 is the group unchanged.
uniform float strength : hint_range(0.0, 1.0) = 1.0;

// How far the blur reaches at full strength, in screen pixels.
uniform float blur_size : hint_range(0.0, 32.0) = 8.0;

const int SAMPLES = 40;
// The angle that spreads the samples evenly over a circle.
const float GOLDEN_ANGLE = 2.39996323;

void fragment() {
	float reach = blur_size * clamp(strength, 0.0, 1.0);
	vec4 sum = textureLod(group_picture, SCREEN_UV, 0.0);
	float total = 1.0;
	if (reach > 0.0) {
		for (int i = 1; i <= SAMPLES; i++) {
			float away = sqrt(float(i) / float(SAMPLES));
			float angle = float(i) * GOLDEN_ANGLE;
			vec2 apart = vec2(cos(angle), sin(angle)) * away * reach * SCREEN_PIXEL_SIZE;
			// Less weight further out, or the blur ends in a visible ring.
			float weight = exp(-2.0 * away * away);
			sum += textureLod(group_picture, SCREEN_UV + apart, 0.0) * weight;
			total += weight;
		}
	}
	vec4 seen = sum / total;
	if (seen.a > 0.0001) {
		seen.rgb /= seen.a;
	}
	COLOR *= seen;
}
