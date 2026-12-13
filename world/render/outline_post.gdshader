// Full-screen outline pass for the 3D pixel-art world: where depth jumps (an object in front of
// something farther away), darken the nearer pixel. One pixel wide at the low render resolution.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float depth_threshold = 1.2;   // world units
uniform float outline_darken : hint_range(0.0, 1.0) = 0.35;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float view_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, d * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float d = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = 0.0;
	far = max(far, view_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - d);
	far = max(far, view_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - d);
	far = max(far, view_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - d);
	far = max(far, view_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX) - d);
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	ALBEDO = far > depth_threshold ? c * (1.0 - outline_darken) : c;
}
