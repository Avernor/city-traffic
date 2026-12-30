shader_type canvas_item;
// One car seen from above, nose at UV.x = 1. COLOR: r picks the paint, g = brake light, a = opacity.

// 0 close by, 1 when the whole city is on screen: cars get wider and their brake lights longer, to stay readable.
uniform float far = 0.0;

const vec3 PAINTS[7] = vec3[](vec3(0.93, 0.95, 0.96), vec3(0.98, 0.80, 0.33), vec3(0.36, 0.72, 0.95), vec3(0.62, 0.88, 0.76),
	vec3(0.72, 0.76, 0.82), vec3(0.98, 0.62, 0.42), vec3(0.74, 0.68, 0.95));

varying vec4 data;

void vertex() {
	data = COLOR;
	VERTEX.y *= 1.0 + 0.45 * far;
}

// Coverage of a rounded box around `centre`, in metres.
float box(vec2 p, vec2 centre, vec2 size, float radius, float pixel) {
	vec2 q = abs(p - centre) - size / 2.0 + radius;
	return clamp(0.5 - (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius) / pixel, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(4.5, 2.0);
	float pixel = max(max(fwidth(p.x), fwidth(p.y)), 0.0001);
	vec3 paint = PAINTS[int(data.r * 6.999)];
	vec3 color = mix(paint, vec3(0.10, 0.14, 0.18), box(p, vec2(-0.25, 0.0), vec2(2.5, 1.6), 0.35, pixel));
	color = mix(color, paint, box(p, vec2(-0.35, 0.0), vec2(1.5, 1.45), 0.25, pixel));
	float lamp = mix(0.45, 1.5, far);
	color = mix(color, vec3(1.0, 0.16, 0.14), data.g * step(p.x, lamp - 2.25) * max(far, step(0.35, abs(p.y))));
	COLOR = vec4(color, data.a * box(p, vec2(0.0), vec2(4.5, 1.9), 0.55, pixel));
}
