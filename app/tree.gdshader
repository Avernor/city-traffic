shader_type canvas_item;
render_mode skip_vertex_transform;
// A tree from above. COLOR: r = which tree, g = which green. Leans like the houses (raised.gdshader).

global uniform vec4 light : source_color; // of the day
uniform vec2 middle;
uniform vec3 dark_a : source_color = vec3(0.24, 0.52, 0.33);
uniform vec3 light_a : source_color = vec3(0.42, 0.70, 0.40);
uniform vec3 dark_b : source_color = vec3(0.36, 0.56, 0.27);
uniform vec3 light_b : source_color = vec3(0.62, 0.76, 0.34);
uniform float lean = 0.002;
uniform float now = 0.0; // seconds. TIME would keep a paused game drawing
uniform bool shadow = false;
varying vec2 kind;

void vertex() {
	kind = COLOR.rg;
	float size = length(MODEL_MATRIX[0].xy);
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	if (shadow) {
		VERTEX += vec2(0.26, 0.34) * size;
	} else {
		VERTEX += (MODEL_MATRIX[3].xy - middle) * 7.0 * lean + vec2(sin(now * 1.3 + kind.r * 40.0), cos(now * 1.1 + kind.r * 30.0)) * 0.012 * size;
	}
}

float crown(vec2 p, float turn) {
	return length(p) * (1.0 + 0.09 * cos(atan(p.y, p.x) * 6.0 + turn));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.2;
	float turn = kind.r * 50.0;
	float edge = fwidth(p.x) * 1.2;
	float whole = 1.0 - smoothstep(1.0 - edge, 1.0, crown(p, turn));
	if (shadow) {
		COLOR = vec4(0.10, 0.22, 0.24, 0.26 * whole);
	} else {
		vec3 dark = mix(dark_a, dark_b, kind.g);
		vec3 bright = mix(light_a, light_b, kind.g);
		vec3 color = mix(dark, mix(dark, bright, 0.55), 1.0 - smoothstep(0.78, 0.78 + edge, crown(p + vec2(0.12, 0.15), turn + 1.0)));
		color = mix(color, bright, 1.0 - smoothstep(0.46, 0.46 + edge, crown(p + vec2(0.24, 0.30), turn + 2.0)));
		COLOR = vec4(color * light.rgb, whole);
	}
}
