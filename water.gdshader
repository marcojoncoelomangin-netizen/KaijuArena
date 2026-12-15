shader_type spatial;
render_mode cull_disabled;

uniform vec4 shallow_color : source_color = vec4(0.1, 0.45, 0.5, 0.55);
uniform vec4 fresnel_color : source_color = vec4(0.7, 0.85, 0.9, 1.0);
uniform float wave_height = 0.35;
uniform float wave_speed = 1.0;
uniform float foam = 0.0;          // 0..1 whitecaps on crests, set by weather

varying float crest;

float wave(vec2 p, float t) {
	float h = sin(p.x * 0.15 + t * wave_speed) * 0.5;
	h += sin(p.y * 0.2 + t * wave_speed * 1.3) * 0.3;
	h += sin((p.x + p.y) * 0.5 + t * wave_speed * 2.0) * 0.2;
	return h * wave_height;
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float e = 0.5;
	float h  = wave(p, TIME);
	float hx = wave(p + vec2(e, 0.0), TIME);
	float hz = wave(p + vec2(0.0, e), TIME);
	VERTEX.y += h;
	crest = h / max(wave_height, 0.001);
	NORMAL = normalize(vec3(h - hx, e, h - hz));
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(shallow_color.rgb, fresnel_color.rgb, fresnel);
	ALBEDO = mix(ALBEDO, vec3(0.9, 0.95, 1.0), smoothstep(0.35, 0.6, crest) * foam * 0.7);
	ALPHA = mix(shallow_color.a, 0.9, fresnel);
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
