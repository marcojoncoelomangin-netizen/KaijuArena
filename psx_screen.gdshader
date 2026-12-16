shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

uniform float pixel_scale : hint_range(1.0, 6.0, 0.5) = 1.5;
uniform float color_levels : hint_range(16.0, 128.0, 1.0) = 64.0;
uniform float dither_strength : hint_range(0.0, 1.0, 0.05) = 0.2;
uniform float scanline_strength : hint_range(0.0, 1.0, 0.05) = 0.06;
uniform float aberration_px : hint_range(0.0, 8.0, 0.25) = 0.75;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.05) = 0.22;

float bayer4x4(vec2 pos) {
	int x = int(mod(floor(pos.x), 4.0));
	int y = int(mod(floor(pos.y), 4.0));
	int idx = y * 4 + x;
	float m = 0.0;
	if (idx == 0) m = 0.0 / 16.0;
	else if (idx == 1) m = 8.0 / 16.0;
	else if (idx == 2) m = 2.0 / 16.0;
	else if (idx == 3) m = 10.0 / 16.0;
	else if (idx == 4) m = 12.0 / 16.0;
	else if (idx == 5) m = 4.0 / 16.0;
	else if (idx == 6) m = 14.0 / 16.0;
	else if (idx == 7) m = 6.0 / 16.0;
	else if (idx == 8) m = 3.0 / 16.0;
	else if (idx == 9) m = 11.0 / 16.0;
	else if (idx == 10) m = 1.0 / 16.0;
	else if (idx == 11) m = 9.0 / 16.0;
	else if (idx == 12) m = 15.0 / 16.0;
	else if (idx == 13) m = 7.0 / 16.0;
	else if (idx == 14) m = 13.0 / 16.0;
	else m = 5.0 / 16.0;
	return m - 0.5;
}

void fragment() {
	vec2 px_size = SCREEN_PIXEL_SIZE * max(pixel_scale, 1.0);
	vec2 uv = floor(SCREEN_UV / px_size) * px_size + px_size * 0.5;

	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	float edge_dist = length(centered);
	vec2 ca_offset = SCREEN_PIXEL_SIZE * aberration_px * (0.25 + edge_dist * 0.75);

	float r = texture(screen_tex, clamp(uv + ca_offset, vec2(0.001), vec2(0.999))).r;
	float g = texture(screen_tex, clamp(uv, vec2(0.001), vec2(0.999))).g;
	float b = texture(screen_tex, clamp(uv - ca_offset, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r, g, b);

	vec2 dither_coord = floor(FRAGCOORD.xy / max(pixel_scale, 1.0));
	float dither = bayer4x4(dither_coord) * (dither_strength / max(color_levels, 1.0));
	col = clamp(col + dither, 0.0, 1.0);
	col = floor(col * color_levels + 0.5) / color_levels;

	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159265));
	col *= scan;

	float vig = clamp(1.0 - edge_dist * edge_dist * vignette_strength * 0.65, 0.0, 1.0);
	col *= vig;

	COLOR = vec4(col, 1.0);
}
