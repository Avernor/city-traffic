shader_type canvas_item;
// Asphalt with its markings. UV: metres along and across the road, from its middle.
// CUSTOM0: metres from its middle to the kerb, and its length. COLOR: r = all its lanes / 8 (0: inside a junction),
// g = 1 for the wider strip under it, b = (flow + 3 * place) / 8, a = opacity.
// flow: 0 both ways, 1 one way, 2 one way against the line. place: 0 on the ground, 1 bridge, 2 tunnel.

global uniform vec4 light : source_color; // of the day
const vec3 PAVEMENT = vec3(0.906, 0.878, 0.808);
const vec3 KERB = vec3(0.725, 0.710, 0.655);
const vec3 ASPHALT = vec3(0.337, 0.380, 0.447);
const vec3 PAINT = vec3(0.97, 0.97, 0.94);
const vec3 YELLOW = vec3(1.0, 0.80, 0.30);
const vec3 RAIL = vec3(0.98, 0.97, 0.93);
const float LANE = 3.5;
const float MOUTH = 16.0; // metres of a tunnel road before it goes under

varying vec4 kind;
varying flat vec2 room;

void vertex() {
	kind = COLOR;
	room = CUSTOM0.xy;
}

// How much of this pixel a line covers whose middle is `d` metres away.
float line(float d, float width, float pixel) {
	return clamp((width / 2.0 - d) / pixel + 0.5, 0.0, 1.0) * min(1.0, width / pixel);
}

// An arrow that points along x: a stem and a head.
float arrow(vec2 p, float pixel) {
	float stem = line(abs(p.y), 0.34, pixel) * step(-1.9, p.x) * step(p.x, 0.5);
	float head = clamp(((1.9 - p.x) * 0.52 - abs(p.y)) / pixel + 0.5, 0.0, 1.0) * step(0.3, p.x);
	return max(stem, head);
}

void fragment() {
	float pixel = max(fwidth(UV.y), 0.0001);
	float d = abs(UV.y);
	float lanes = round(kind.r * 8.0);
	int code = int(round(kind.b * 8.0));
	int flow = code % 3;
	int place = code / 3;
	float edge = room.x;
	bool under = kind.g > 0.5;
	float from_end = min(UV.x, room.y - UV.x);
	float up = place == 1 ? smoothstep(4.0, 16.0, from_end) : 0.0;
	float half_width = edge + (under ? mix(2.0, 1.3, up) : 0.3);
	vec3 color = ASPHALT;
	if (under) {
		color = mix(KERB, PAVEMENT, clamp((d - edge - 0.55) / pixel + 0.5, 0.0, 1.0));
		color = mix(color, KERB, line(abs(d - half_width + 0.12), 0.24, pixel));
		color = mix(color, mix(RAIL, vec3(0.62, 0.66, 0.70), step(d, edge + 0.6)), up);
	} else if (lanes > 0.5) {
		// Worn by the wheels.
		float across = flow == 0 ? UV.y : UV.y + lanes * LANE / 2.0;
		color *= 1.0 - 0.05 * smoothstep(0.55, 0.0, abs(abs(fract(across / LANE) - 0.5) * LANE - 0.8));
		float dash = step(fract(UV.x / 9.0), 0.4);
		float border = round(across / LANE); // the nearest line between two lanes
		float last = flow == 0 ? lanes / 2.0 - 0.5 : lanes - 0.5;
		bool between = abs(border) < last && abs(border) > 0.5;
		if (between) color = mix(color, PAINT, line(abs(across - border * LANE), 0.2, pixel) * dash);
		if (flow == 0) {
			color = lanes > 2.5 ? mix(color, YELLOW, line(abs(d - 0.24), 0.18, pixel)) : mix(color, PAINT, line(d, 0.22, pixel) * dash);
		} else {
			float ahead = flow == 1 ? UV.x : -UV.x;
			float big = clamp(pixel * 5.0, 1.0, lanes > 1.5 ? 2.8 : 1.6); // from far away: larger ones, in a single row
			vec2 p = vec2((fract(ahead / 24.0) - 0.5) * 24.0, (fract(across / LANE) - 0.5) * LANE);
			if (big > 1.3) p = vec2((fract(ahead / 24.0 / big) - 0.5) * 24.0, UV.y / big);
			color = mix(color, big > 1.3 ? mix(PAINT, YELLOW, 0.45) : PAINT, 0.95 * arrow(p, pixel / (big > 1.3 ? big : 1.0)) * step(0.0, across) * step(across, lanes * LANE));
		}
		color = mix(color, PAINT, 0.55 * line(abs(d - edge + 0.25), 0.14, pixel));
	}
	float opacity = 1.0;
	if (place == 2) { // into the dark, and then only its outline on the ground
		float below = smoothstep(MOUTH - 7.0, MOUTH, from_end);
		color = mix(color, vec3(0.10, 0.12, 0.17), below);
		float hidden = step(MOUTH, from_end);
		float rim = line(abs(d - edge), 0.5, pixel) * step(fract(UV.x / 5.0), 0.55);
		color = mix(color, mix(vec3(0.16, 0.22, 0.30), vec3(1.0), rim), hidden);
		opacity = mix(1.0, under ? 0.0 : 0.16 + 0.55 * rim, hidden);
		float arch = line(abs(from_end - MOUTH), 1.6, max(fwidth(UV.x), 0.0001));
		color = mix(color, PAVEMENT, arch);
		opacity = max(opacity, arch);
	}
	COLOR = vec4(color * light.rgb, kind.a * opacity * clamp((half_width - d) / pixel + 0.5, 0.0, 1.0));
	if (code == 8 && lanes < 0.5) COLOR = vec4(0.08, 0.16, 0.20, 0.30 * smoothstep(edge + 0.8, edge - 0.8, d)); // the shadow of a bridge
}
