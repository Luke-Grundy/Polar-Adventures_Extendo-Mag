// Flat-colour, unlit pieces of the flight path on the globe (dots, rocket, flame).
// The globe camera never rotates, so quads facing +Z already face the viewer.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.82, 0.42, 1.0);
// > 0: flicker between color and flicker_color this many times a second (rocket flame)
uniform float flicker_rate = 0.0;
uniform vec4 flicker_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);

void fragment() {
	vec4 c = color;
	if (flicker_rate > 0.0 && fract(TIME * flicker_rate) > 0.5) {
		c = flicker_color;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
