// Shared hologram look (see-through blue projection, after the hologram screens in
// The Empire Strikes Back): tints toward cyan while keeping some of the original hue, makes dark
// areas see-through, adds scanlines, a slow travelling bright band, flicker and the odd glitch line.
uniform vec4 holo_tint : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.6;
uniform float opacity : hint_range(0.0, 1.0) = 0.88;
uniform float min_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float scanline_period = 3.0;
uniform float scanline_dim : hint_range(0.0, 1.0) = 0.45;
uniform float flicker_amount : hint_range(0.0, 1.0) = 0.06;
uniform float glitch_rate : hint_range(0.0, 1.0) = 0.015;

float holo_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// horizontal offset (in UV) for glitching rows of pixels
float holo_glitch(float px_y, float width_px) {
	float row = floor(px_y / 5.0);
	float t = floor(TIME * 9.0);
	return holo_hash(vec2(row, t)) < glitch_rate ? (holo_hash(vec2(t, row)) - 0.5) * 12.0 / width_px : 0.0;
}

vec4 hologram(vec4 c, vec2 px) {
	if (c.a <= 0.001) return vec4(0.0);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c.rgb, holo_tint.rgb * (0.25 + lum * 1.15), tint_mix);
	if (mod(floor(px.y), scanline_period) < 1.0) col *= 1.0 - scanline_dim;
	float band = smoothstep(0.0, 0.08, fract(px.y / 260.0 - TIME * 0.12)) * smoothstep(0.16, 0.08, fract(px.y / 260.0 - TIME * 0.12));
	col += holo_tint.rgb * band * 0.18;
	float flick = 1.0 - flicker_amount * (0.5 + 0.5 * sin(TIME * 47.0)) * step(0.7, holo_hash(vec2(floor(TIME * 12.0), 3.1)));
	col *= flick;
	float a = c.a * opacity * mix(min_alpha, 1.0, clamp(lum * 1.6, 0.0, 1.0));
	return vec4(col, a);
}
