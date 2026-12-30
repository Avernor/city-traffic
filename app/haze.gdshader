shader_type canvas_item;
// Clouds around the edge of the map, so that roads and cars come out of them. The mesh is in metres.

global uniform vec4 light : source_color; // of the day
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float now = 0.0; // seconds. TIME would keep a paused game drawing
uniform bool simple = false;
uniform vec4 inside; // left, top, right, bottom of the map
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 beyond = max(inside.xy - at, at - inside.zw);
	float out_there = length(max(beyond + 45.0, 0.0));
	float puff = simple ? 38.0 : texture(noise, at / 260.0 + vec2(now * 0.004, 0.0)).r * 60.0 + texture(noise, at / 70.0 - vec2(now * 0.006, 0.0)).r * 18.0;
	float depth = out_there + puff - 48.0;
	COLOR = vec4(light.rgb * mix(vec3(0.86, 0.93, 0.95), vec3(0.97, 0.985, 0.98), smoothstep(12.0, 34.0, depth)), smoothstep(0.0, 26.0, depth) * smoothstep(0.0, 14.0, out_there));
}
