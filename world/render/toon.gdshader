// Toon shading for the 3D pixel-art world: vertex colour (or albedo) lit in a few hard bands,
// with shadows. Rendered into a low-res viewport and upscaled without filtering.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform int bands = 3;
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec3 c = albedo.rgb;
	if (use_vertex_color) c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float b = float(bands);
	float q = floor(ndl * b + 0.5) / b;
	DIFFUSE_LIGHT += mix(shadow_floor, 1.0, q) * LIGHT_COLOR;
}
