shader_type canvas_item;
render_mode skip_vertex_transform;
// Houses seen from straight above, by a camera that is not infinitely high: what is tall leans away from the middle
// of the screen. UV: x = height in metres, y = metres down the roof, -1 for what is
// plain, or below -2 for walls, where it counts the metres along the wall.

global uniform vec4 light : source_color; // of the day
uniform float dark = 0.0; // 1 at night, when the windows are lit
uniform vec2 middle; // of the screen
uniform float lean = 0.002; // for each metre of height

void vertex() {
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	VERTEX += (VERTEX - middle) * UV.x * lean;
}

void fragment() {
	float tiles = step(0.0, UV.y) * smoothstep(0.72, 0.8, fract(UV.y / 1.3)) * (1.0 - smoothstep(0.15, 0.4, fwidth(UV.y)));
	float windows = step(UV.y, -2.0) * step(0.42, fract(-UV.y / 2.8)) * step(0.42, fract(UV.x / 3.1)) * step(1.3, UV.x);
	float lit = dark * step(0.45, fract(sin(dot(vec2(floor(-UV.y / 2.8), floor(UV.x / 3.1)) + floor(COLOR.rg * 40.0), vec2(12.9, 78.2))) * 43.7));
	COLOR = vec4(mix(COLOR.rgb * light.rgb * (1.0 - 0.13 * tiles), mix(vec3(0.33, 0.45, 0.55) * light.rgb, vec3(1.0, 0.82, 0.42), lit), max(0.6, lit) * windows), COLOR.a);
}
