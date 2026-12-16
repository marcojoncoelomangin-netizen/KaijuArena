shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform bool use_texture = false;

uniform float snap_grid = 180.0;
uniform float color_levels = 12.0;
uniform float dither = 0.55;
uniform float blotch = 0.18;
uniform float facet = 1.0;
uniform float jitter = 0.0;
uniform float jitter_fps = 12.0;

uniform vec4 rim_color : source_color = vec4(0.42, 0.52, 0.68, 1.0);
uniform float rim_strength = 0.22;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

uniform float wear = 0.0;
uniform vec4 wear_color : source_color = vec4(0.08, 0.08, 0.09, 1.0);
uniform float shore_band = 0.0;
uniform float water_y = 0.0;
uniform vec4 shore_color : source_color = vec4(0.12, 0.16, 0.18, 1.0);

varying vec3 v_world;
varying vec3 v_local;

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
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
	if (jitter > 0.0 && snap_grid > 0.0) {
		vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vec2 grid = vec2(snap_grid, snap_grid * 0.5625);
		float tick = floor(TIME * jitter_fps);
		vec2 j = vec2(hash13(VERTEX * 3.0 + tick), hash13(VERTEX.zxy * 3.0 + tick + 2.3)) - 0.5;
		vec2 ndc = clip.xy / max(clip.w, 0.0001);
		ndc = floor(ndc * grid + 0.5 + j * jitter) / grid;
		clip.xy = ndc * clip.w;
		POSITION = clip;
	}
}

void fragment() {
	vec3 c = base_color.rgb;
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}
	if (blotch > 0.0) {
		float n1 = hash13(floor(v_world * 0.35));
		float n2 = hash13(floor(v_world * 1.1) + 13.7);
		c *= 1.0 - blotch * 0.5 + blotch * (n1 * 0.7 + n2 * 0.3);
	}
	if (wear > 0.0) {
		float w1 = hash13(floor(v_world * 0.6) + 7.3);
		c = mix(c, wear_color.rgb, wear * smoothstep(0.35, 0.9, w1));
	}
	if (shore_band > 0.0) {
		float dy = v_world.y - water_y;
		float band = 1.0 - smoothstep(0.0, shore_band, dy);
		c = mix(c, shore_color.rgb, band * 0.65);
	}
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(fn, VIEW) < 0.0) {
		fn = -fn;
	}
	NORMAL = normalize(mix(NORMAL, fn, facet));
	float rim = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 2.5);
	vec3 col = c + rim_color.rgb * rim * rim_strength;
	int bi = int(mod(FRAGCOORD.x, 4.0)) + 4 * int(mod(FRAGCOORD.y, 4.0));
	float d = (BAYER[bi] / 16.0 - 0.5) * dither;
	col = floor(col * color_levels + d + 0.5) / color_levels;
	ALBEDO = col;
	EMISSION = emission_color.rgb * emission_energy;
}
