shader_type canvas_item;

// Jaeger optics booting up: the screen is tiled with hexagons that each switch from the drift
// blue to the live feed, from the centre outwards with some noise, flashing as they open.

uniform float progress : hint_range(0.0, 1.0) = 0.0;   // 0 = every cell closed, 1 = all open
uniform float cells_tall = 9.0;
uniform float aspect = 1.7778;
uniform vec4 tint : source_color = vec4(0.03, 0.12, 0.38, 0.9);
uniform vec4 edge : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float grid_alpha = 0.35;                       // lattice strength while still closed

const vec2 S = vec2(1.0, 1.7320508);

// Returns the offset from the nearest hex centre (xy) and that centre's id (zw)
vec4 hex(vec2 p) {
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / S.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * S, p - (hc.zw + 0.5) * S);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, hc.xy) : vec4(h.zw, hc.zw + 0.5);
}

float hex_dist(vec2 p) {
	p = abs(p);
	return max(dot(p, S * 0.5), p.x);    // 0 at the centre, 0.5 on the edge
}

float rand(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	vec2 p = uv * vec2(aspect, 1.0) * cells_tall;
	vec4 h = hex(p);
	vec2 centre = (h.zw * S) / cells_tall / vec2(aspect, 1.0);
	float th = clamp(length(centre) * 0.9 + rand(h.zw) * 0.35, 0.0, 1.0) * 0.85;
	float d = progress - th;                  // > 0 once this cell is open
	float open = step(0.0, d);
	float closed = 1.0 - open;
	float e = smoothstep(0.42, 0.5, hex_dist(h.xy));
	float fresh = open * (1.0 - smoothstep(0.0, 0.12, d));   // just opened: bright edge and flash

	vec3 col = tint.rgb;
	float a = closed * tint.a;
	float line = e * (closed * grid_alpha + fresh);
	col = mix(col, edge.rgb, clamp(line + fresh * 0.5, 0.0, 1.0));
	a = max(a, max(line * edge.a, fresh * 0.45));
	COLOR = vec4(col, a);
}
