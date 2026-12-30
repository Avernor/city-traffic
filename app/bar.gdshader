shader_type canvas_item;
// A stop line that shines in the colour of its light.

varying vec2 p;
varying vec2 half_size;
varying vec3 paint;

void vertex() {
	paint = COLOR.rgb;
	half_size = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) / 2.0;
	float metre = half_size.y * 2.0; // a light is a metre deep
	p = sign(VERTEX) * (half_size + 1.6 * metre);
	VERTEX = p / half_size / 2.0;
	p /= metre;
	half_size /= metre;
}

void fragment() {
	vec2 q = max(abs(p) - half_size + 0.25, 0.0);
	float d = length(q) - 0.25;
	float pixel = max(fwidth(p.x) + fwidth(p.y), 0.0001) * 0.7;
	float shine = step(0.25, max(paint.r, max(paint.g, paint.b)) - min(paint.r, min(paint.g, paint.b)));
	float solid = clamp(0.5 - d / pixel, 0.0, 1.0);
	COLOR = vec4(mix(paint, vec3(1.0), 0.15 * solid), max(solid, shine * 0.55 * pow(max(1.0 - max(d, 0.0) / 1.6, 0.0), 2.0)));
}
