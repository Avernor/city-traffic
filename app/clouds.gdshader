shader_type canvas_item;
// Clouds that close over the whole screen and open again.

uniform float closed = 0.0; // 0 to 1
uniform vec2 room = vec2(1280.0, 600.0);
uniform sampler2D noise : repeat_enable, filter_linear;

void fragment() {
	vec2 from_middle = (UV - 0.5) * room / room.y;
	float puff = texture(noise, UV * room / 900.0).r * 0.7 + texture(noise, UV * room / 260.0).r * 0.22;
	float far = length(from_middle) / length(vec2(room.x / room.y, 1.0) * 0.5); // 0 in the middle, 1 in the corners
	float depth = far + puff * 0.6 - mix(1.65, -0.02, closed);
	COLOR = vec4(mix(vec3(0.86, 0.93, 0.95), vec3(0.97, 0.985, 0.98), smoothstep(0.06, 0.20, depth)), smoothstep(0.0, 0.10, depth));
}
