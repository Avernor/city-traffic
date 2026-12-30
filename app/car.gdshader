shader_type canvas_item;
// One car seen from above, nose at UV.x = 1. COLOR: r picks the car, g = brake light, b = impatience, a = opacity.

// 0 close by, 1 when the whole city is on screen: cars get wider and their brake lights longer, to stay readable.
global uniform vec4 light : source_color; // of the day
uniform float far = 0.0;
// 0: draws the cars on the ground, 1: on bridges, 2: in tunnels. The opacity of a car is higher by twice this.
// 1 at night, when the headlights shine.
uniform float night = 0.0;
const float BEAM = 13.0; // metres
uniform int height = 0;

const float ROOM = 1.5; // metres around the car, for its shadow and its glow
const vec3 PAINTS[8] = vec3[](vec3(0.98, 0.98, 0.96), vec3(0.93, 0.33, 0.29), vec3(0.20, 0.51, 0.90), vec3(0.99, 0.77, 0.20),
	vec3(0.16, 0.66, 0.60), vec3(0.25, 0.30, 0.40), vec3(0.96, 0.55, 0.24), vec3(0.62, 0.47, 0.85));

varying vec4 data;
varying vec2 p; // metres from the middle of the car
varying vec2 drop; // where its shadow falls

void vertex() {
	data = COLOR;
	int level = int(data.a / 2.0);
	data.a -= 2.0 * float(level);
	p = sign(VERTEX) * (vec2(2.25, 1.0) + ROOM);
	if (night > 0.5 && VERTEX.x > 0.0) p.x += BEAM;
	if (night > 0.5) p.y *= 1.5;
	VERTEX = p / vec2(4.5, 2.0);
	vec2 ahead = normalize(MODEL_MATRIX[0].xy);
	drop = vec2(dot(vec2(0.45, 0.6), ahead), dot(vec2(0.45, 0.6), vec2(-ahead.y, ahead.x)));
	VERTEX.y *= 1.0 + 0.45 * far;
	if (level != height) VERTEX = vec2(0.0);
}

// Distance to a rounded box around `centre`, in metres.
float away(vec2 q, vec2 centre, vec2 size, float radius) {
	q = abs(q - centre) - size / 2.0 + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

float box(vec2 centre, vec2 size, float radius, float pixel) {
	return clamp(0.5 - away(p, centre, size, radius) / pixel, 0.0, 1.0);
}

void fragment() {
	float pixel = max(max(fwidth(p.x), fwidth(p.y)), 0.0001);
	int kind = int(data.r * 40.0);
	bool van = kind % 7 == 3;
	bool taxi = kind % 13 == 5;
	vec3 paint = taxi ? PAINTS[3] : PAINTS[kind % 8];
	vec3 glass = vec3(0.13, 0.20, 0.29);
	vec3 color = paint * (0.84 + 0.10 * step(p.y, 0.0));
	if (van) {
		color = mix(color, glass, box(vec2(1.25, 0.0), vec2(0.8, 1.6), 0.2, pixel));
		color = mix(color, paint, box(vec2(-0.65, 0.0), vec2(2.9, 1.6), 0.12, pixel));
	} else {
		color = mix(color, glass, box(vec2(-0.25, 0.0), vec2(2.7, 1.55), 0.4, pixel));
		color = mix(color, min(paint * 1.06, vec3(1.0)), box(vec2(-0.35, 0.0), vec2(1.5, 1.35), 0.3, pixel));
		if (taxi) color = mix(color, vec3(1.0), box(vec2(-0.35, 0.0), vec2(0.45, 1.0), 0.1, pixel));
	}
	color *= light.rgb;
	color = mix(color, vec3(1.0, 0.97, 0.75), step(1.85, p.x) * step(0.42, abs(p.y)));
	float lamp = mix(0.45, 1.5, far);
	color = mix(color, vec3(1.0, 0.13, 0.12), data.g * step(p.x, lamp - 2.25) * max(far, step(0.30, abs(p.y))));

	float body = clamp(0.5 - away(p, vec2(0.0), vec2(4.5, 1.9), 0.6) / pixel, 0.0, 1.0);
	float dark = 0.34 * (1.0 - smoothstep(-0.25, 0.3, away(p - drop, vec2(0.0), vec2(4.4, 1.8), 0.6)));
	// Drivers who wait get hot.
	float hot = smoothstep(0.25, 1.0, data.b) * pow(max(1.0 - max(away(p, vec2(0.0), vec2(4.5, 1.9), 0.6), 0.0) / ROOM, 0.0), 1.5);
	vec4 below = mix(vec4(0.08, 0.13, 0.20, dark), vec4(1.0, 0.27, 0.16, 0.85), hot);
	if (night > 0.5) {
		float ahead = (p.x - 2.0) / BEAM;
		float beam = step(0.0, ahead) * pow(clamp(1.0 - ahead, 0.0, 1.0), 1.6) * smoothstep(1.0, 0.0, abs(p.y) / (0.9 + 2.2 * max(ahead, 0.0)));
		below = mix(below, vec4(1.0, 0.93, 0.68, 1.0), 0.6 * beam * (1.0 - body));
	}
	COLOR = vec4(mix(below.rgb, color, body), data.a * mix(below.a, 1.0, body));
}
