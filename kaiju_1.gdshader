shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform bool use_texture = false;
uniform float snap_grid = 160.0;     // lower = wobblier
uniform float color_levels = 24.0;   // lower = more banding

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = vec2(snap_grid, snap_grid * 0.5625);
	clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	POSITION = clip;
}

void fragment() {
	vec3 c = base_color.rgb;
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = floor(c * color_levels) / color_levels;
}
