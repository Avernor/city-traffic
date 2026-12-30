shader_type canvas_item;
render_mode skip_vertex_transform;
// Houses seen from straight above, by a camera that is not infinitely high: what is tall leans away from the middle
// of the screen. UV: x = height in metres, y = metres down the roof, or negative for walls.

uniform vec2 middle; // of the screen
uniform float lean = 0.002; // for each metre of height

void vertex() {
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	VERTEX += (VERTEX - middle) * UV.x * lean;
}

void fragment() {
	float tiles = step(0.0, UV.y) * smoothstep(0.72, 0.8, fract(UV.y / 1.3)) * (1.0 - smoothstep(0.15, 0.4, fwidth(UV.y)));
	COLOR = vec4(COLOR.rgb * (1.0 - 0.13 * tiles), COLOR.a);
}
