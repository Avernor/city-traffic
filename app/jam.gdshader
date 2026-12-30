shader_type canvas_item;
// A wash over the roads that shows how slow their traffic is. COLOR.r: 0 free, 1 standing still.
// UV and CUSTOM0 as in road.gdshader.

varying float load;
varying flat vec2 room;

void vertex() {
	load = COLOR.r;
	room = CUSTOM0.xy;
}

void fragment() {
	float d = abs(UV.y);
	float pixel = max(fwidth(UV.y), 0.0001);
	vec3 color = mix(vec3(0.20, 0.80, 0.50), vec3(1.0, 0.80, 0.22), smoothstep(0.10, 0.45, load));
	color = mix(color, vec3(0.93, 0.24, 0.20), smoothstep(0.45, 0.85, load));
	float inside = clamp((room.x + 1.4 - d) / pixel + 0.5, 0.0, 1.0);
	COLOR = vec4(color, inside * mix(0.62, 0.92, smoothstep(room.x - 0.6, room.x + 0.4, d)));
}
