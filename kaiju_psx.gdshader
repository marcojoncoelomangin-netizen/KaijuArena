shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform bool use_texture = false;
uniform float snap_grid = 96.0;        // lower = chunkier vertex snapping
uniform float color_levels = 10.0;     // lower = harsher banding

uniform float jitter = 0.35;           // vertex "crawl", in snap-grid units
uniform float jitter_fps = 12.0;
uniform float dither = 0.6;            // ordered dither before posterising
uniform float blotch = 0.28;           // blocky low-res mottling
uniform float facet = 1.0;             // 1 = flat shaded faces
uniform vec4 rim_color : source_color = vec4(0.35, 0.5, 0.7, 1.0);
uniform float rim_strength = 0.35;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float damage = 0.0;            // 0 healthy .. 1 near death
uniform vec4 crack_color : source_color = vec4(1.0, 0.35, 0.08, 1.0);

varying vec3 v_obj;
varying vec3 v_part;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

float hash13(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_obj = VERTEX;
	v_part = MODEL_MATRIX[3].xyz;            // differs per body part, so parts don't share a pattern
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = vec2(snap_grid, snap_grid * 0.5625);
	float tick = floor(TIME * jitter_fps);
	vec2 j = vec2(hash13(VERTEX * 7.0 + tick), hash13(VERTEX.zxy * 7.0 + tick + 3.1)) - 0.5;
	vec2 ndc = clip.xy / clip.w;
	ndc = floor(ndc * grid + 0.5 + j * jitter) / grid;
	clip.xy = ndc * clip.w;
	POSITION = clip;
}

void fragment() {
	vec3 c = base_color.rgb;
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}

	// Blocky mottling: two scales of hashed cells stand in for a low-res texture
	float n1 = hash13(floor(v_obj * 1.6 + v_part * 0.37));
	float n2 = hash13(floor(v_obj * 4.0 + v_part * 0.11) + 13.7);
	c *= 1.0 - blotch * 0.5 + blotch * (n1 * 0.7 + n2 * 0.3);

	// Wounds: the more hurt, the darker the hide and the more glowing cracks
	float crack = step(0.80 - damage * 0.22, hash13(floor(v_obj * 2.2 + v_part * 0.5) + 31.0));
	crack *= smoothstep(0.15, 0.5, damage);
	c = mix(c, c * 0.55, damage * 0.6);

	// Flat faces from screen-space derivatives
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(fn, VIEW) < 0.0) {
		fn = -fn;
	}
	NORMAL = normalize(mix(NORMAL, fn, facet));

	float rim = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 2.5);
	vec3 col = c + rim_color.rgb * rim * rim_strength;

	// Ordered dither, then posterise
	int bi = int(mod(FRAGCOORD.x, 4.0)) + 4 * int(mod(FRAGCOORD.y, 4.0));
	float d = (BAYER[bi] / 16.0 - 0.5) * dither;
	col = floor(col * color_levels + d + 0.5) / color_levels;

	ALBEDO = col * (1.0 - crack);
	EMISSION = emission_color.rgb * emission_energy + crack_color.rgb * crack * (1.0 + damage * 2.0);
}
