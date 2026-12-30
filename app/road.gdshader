shader_type canvas_item;
// Asphalt with its markings. UV: metres along and across the road, from its middle.
// COLOR: r = half the lanes each way (0: inside a junction), g = 1 for the wider strip under it, a = opacity.

const vec3 KERB = vec3(0.36, 0.44, 0.48);
const vec3 ASPHALT = vec3(0.185, 0.225, 0.26);
const vec3 PAINT = vec3(0.72, 0.78, 0.80);
const float LANE = 3.5;

varying vec4 kind;

void vertex() {
	kind = COLOR;
}

// How much of this pixel a line covers whose middle is `d` metres away.
float line(float d, float width, float pixel) {
	return clamp((width / 2.0 - d) / pixel + 0.5, 0.0, 1.0) * min(1.0, width / pixel);
}

void fragment() {
	float pixel = max(fwidth(UV.y), 0.0001);
	float d = abs(UV.y);
	float lanes = round(kind.r * 2.0);
	float half_width = max(lanes, 0.5) * LANE + (kind.g > 0.5 ? 1.1 : 0.4);
	vec3 color = kind.g > 0.5 ? KERB : ASPHALT;
	if (kind.g < 0.5 && lanes > 0.5) {
		float dash = step(fract(UV.x / 9.0), 0.4);
		float middle = lanes > 1.5 ? line(abs(d - 0.22), 0.16, pixel) : line(d, 0.18, pixel) * dash;
		float between = lanes > 1.5 ? line(abs(d - LANE), 0.16, pixel) * dash : 0.0;
		color = mix(color, PAINT, 0.75 * max(middle, between));
	}
	COLOR = vec4(color, kind.a * clamp((half_width - d) / pixel + 0.5, 0.0, 1.0));
}
