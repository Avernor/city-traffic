shader_type canvas_item;
render_mode skip_vertex_transform;
// Houses seen from straight above, by a camera that is not infinitely high: what is tall leans away from the middle
// of the screen. UV: x = height in metres, y = metres down the roof, -1 for what is
// plain, or below -2 for walls, where it counts the metres along the wall.

uniform vec2 middle; // of the screen
uniform float lean = 0.002; // for each metre of height

void vertex() {
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	VERTEX += (VERTEX - middle) * UV.x * lean;
}

void fragment() {
	float tiles = step(0.0, UV.y) * smoothstep(0.72, 0.8, fract(UV.y / 1.3)) * (1.0 - smoothstep(0.15, 0.4, fwidth(UV.y)));
	float windows = step(UV.y, -2.0) * step(0.42, fract(-UV.y / 2.8)) * step(0.42, fract(UV.x / 3.1)) * step(1.3, UV.x);
	COLOR = vec4(mix(COLOR.rgb * (1.0 - 0.13 * tiles), vec3(0.33, 0.45, 0.55), 0.6 * windows), COLOR.a);
}
