shader_type canvas_item;
// Meadows, in soft patches. The mesh is in metres.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float large = texture(noise, at / 620.0).r;
	float small = texture(noise, at / 90.0 + 0.3).r;
	vec3 color = mix(vec3(0.592, 0.784, 0.443), vec3(0.659, 0.835, 0.494), smoothstep(0.44, 0.50, large + (small - 0.5) * 0.12));
	color = mix(color, vec3(0.745, 0.871, 0.545), smoothstep(0.60, 0.64, large + (small - 0.5) * 0.10));
	COLOR = vec4(color * (0.97 + 0.06 * small), 1.0);
}
