shader_type canvas_item;
// Beaches and water, in bands of one colour that follow the shore. The mesh is in metres.
// COLOR: the colour of the band. UV: x = 1 where glints drift, y = 1 for the foam that comes and goes.

global uniform vec4 light : source_color; // of the day
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float now = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float slow = texture(noise, at / 150.0 + vec2(now * 0.006, now * 0.004)).r;
	float ripple = texture(noise, at / vec2(46.0, 26.0) + vec2(slow * 0.6 - now * 0.012, 0.0)).r;
	vec3 color = COLOR.rgb * (1.0 + 0.10 * UV.x * (slow - 0.5));
	color = mix(color, vec3(1.0), 0.35 * UV.x * smoothstep(0.66, 0.70, ripple));
	COLOR = vec4(color * light.rgb, COLOR.a * mix(1.0, 0.35 + 0.65 * smoothstep(0.40, 0.55, slow + 0.12 * sin(now * 0.8)), UV.y));
}
