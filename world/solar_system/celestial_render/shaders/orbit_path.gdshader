// Orbit lines and dots for the 3D celestial renderer (Planets team, #165).
// Unshaded, 1 px lines or points. The mesh sits at the orbit's centre, so VERTEX is the offset
// from it: the line fades with its angle round the orbit from the body (body_offset), full at
// the body and far_alpha on the far side, like the wall screen's dotted orbits. Depth tested,
// so the star and planets hide the parts behind them.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 line_color : source_color = vec4(0.62, 0.8, 1.0, 0.7);
uniform vec3 body_offset = vec3(0.0);
uniform float far_alpha : hint_range(0.0, 1.0) = 0.25;
uniform float fade_angle : hint_range(0.1, 3.1416) = 2.6;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	POINT_SIZE = 1.0;
}

void fragment() {
	float a = 1.0;
	if (length(body_offset) > 0.0001 && length(local_pos) > 0.0001) {
		float ang = acos(clamp(dot(normalize(local_pos), normalize(body_offset)), -1.0, 1.0));
		a = mix(1.0, far_alpha, smoothstep(0.0, fade_angle, ang));
	}
	ALBEDO = line_color.rgb;
	ALPHA = line_color.a * a;
}
