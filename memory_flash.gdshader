shader_type canvas_item;

// A pilot's memory bleeding into their half of the view: tinted drift blue, torn and staticky.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float static_amt : hint_range(0.0, 1.0) = 0.2;
uniform vec4 tint : source_color = vec4(0.35, 0.7, 1.0, 1.0);
uniform float inner_left = 0.0;    // 1 = feather the left edge (right-half rect), 0 = the right edge

float rand(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float row = floor(uv.y * 60.0);
	float tear = (rand(vec2(row, floor(TIME * 12.0))) - 0.5) * 0.06 * static_amt;
	vec4 src = texture(TEXTURE, uv + vec2(tear, 0.0));
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = tint.rgb * (0.2 + lum * 1.15);
	float n = rand(uv * vec2(320.0, 180.0) + vec2(TIME * 37.0, TIME * 11.0));
	col = mix(col, vec3(n) * tint.rgb * 1.4, static_amt * 0.45);
	col *= 0.85 + 0.15 * sin(uv.y * 420.0);
	// Fade out toward the centre line and the screen border so it reads as bleeding in
	float x_in = mix(1.0 - uv.x, uv.x, inner_left);
	float feather = smoothstep(0.0, 0.25, x_in) * smoothstep(0.0, 0.08, uv.y) * smoothstep(0.0, 0.08, 1.0 - uv.y);
	COLOR = vec4(col, strength * src.a * feather);
}
