shader_type canvas_item;
// Road works, drawn as a strip over a road (Strips in map_view.gd). UV: metres along and across it.

uniform int kind = 0; // 0: a plan, 1: a new road is uncovered, 2: an old road crumbles away
uniform vec4 paint : source_color = vec4(0.18, 0.5, 0.95, 0.85);
uniform float half_width = 3.5;
uniform float arrows = 1.0; // for a plan: whether to show the direction
uniform float length_m = 100.0;
uniform float done = 0.0; // 0 to 1, for kinds 1 and 2
uniform sampler2D noise : repeat_enable, filter_linear;

void fragment() {
	float d = abs(UV.y);
	float pixel = max(fwidth(UV.y), 0.0001);
	float inside = clamp((half_width - d) / pixel + 0.5, 0.0, 1.0);
	if (kind == 0) {
		float arrow = step(0.62, fract((UV.x + d * 0.8) / 9.0 - TIME * 0.9)) * step(d, half_width * 0.62);
		float rim = clamp((d - half_width + 0.6) / pixel + 0.5, 0.0, 1.0);
		COLOR = vec4(mix(paint.rgb, vec3(1.0), max(arrow * arrows * 0.75, rim * 0.9)), paint.a * inside);
	} else if (kind == 1) {
		float front = done * (length_m + 16.0);
		float ahead = UV.x - front + 16.0; // from the bright edge
		COLOR = vec4(mix(vec3(1.0), paint.rgb, smoothstep(0.0, 14.0, ahead)), paint.a * inside * step(0.0, ahead));
	} else {
		float left = texture(noise, UV / 110.0).r * 1.2 - 0.1 - done * 1.2;
		COLOR = vec4(mix(vec3(0.70, 0.60, 0.44), vec3(0.337, 0.380, 0.447), smoothstep(0.0, 0.25, left)), inside * smoothstep(-0.12, 0.0, left));
	}
}
