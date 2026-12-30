shader_type canvas_item;
// Asphalt with its markings. UV: metres along and across the road, from its middle.
// COLOR: r = half the lanes each way (0: inside a junction), g = 1 for the wider strip under it, a = opacity.

const vec3 PAVEMENT = vec3(0.906, 0.878, 0.808);
const vec3 KERB = vec3(0.725, 0.710, 0.655);
const vec3 ASPHALT = vec3(0.337, 0.380, 0.447);
const vec3 PAINT = vec3(0.97, 0.97, 0.94);
const vec3 YELLOW = vec3(1.0, 0.80, 0.30);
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
	float edge = max(lanes, 0.5) * LANE;
	float half_width = edge + (kind.g > 0.5 ? 2.0 : 0.3);
	vec3 color = kind.g > 0.5 ? mix(KERB, PAVEMENT, clamp((d - edge - 0.55) / pixel + 0.5, 0.0, 1.0)) : ASPHALT;
	if (kind.g > 0.5) color = mix(color, KERB, line(abs(d - half_width + 0.12), 0.24, pixel));
	if (kind.g < 0.5 && lanes > 0.5) {
		// Worn by the wheels.
		color *= 1.0 - 0.05 * smoothstep(0.55, 0.0, abs(abs(fract(d / LANE) - 0.5) * LANE - 0.8));
		float dash = step(fract(UV.x / 9.0), 0.4);
		float middle = lanes > 1.5 ? line(abs(d - 0.24), 0.18, pixel) : line(d, 0.22, pixel) * dash;
		float between = lanes > 1.5 ? line(abs(d - LANE), 0.2, pixel) * dash : 0.0;
		color = mix(color, lanes > 1.5 ? YELLOW : PAINT, middle);
		color = mix(color, PAINT, max(between, 0.55 * line(abs(d - edge + 0.25), 0.14, pixel)));
	}
	COLOR = vec4(color, kind.a * clamp((half_width - d) / pixel + 0.5, 0.0, 1.0));
}
