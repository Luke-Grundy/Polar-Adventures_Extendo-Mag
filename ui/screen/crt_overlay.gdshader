// Wall-screen look: a square yellow grid, scanlines and a soft vignette, drawn over whatever the
// screen shows. Used by the incident report screen and the trail map so they read as one screen.
shader_type canvas_item;

uniform vec4 grid_color : source_color = vec4(0.95, 0.85, 0.25, 0.35);
uniform float grid_cell = 25.0;      // in screen pixels
uniform vec2 grid_offset = vec2(0.0); // where a grid line crosses, in screen pixels
uniform float grid_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.18;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float flicker : hint_range(0.0, 1.0) = 0.0;  // set > 0 for a moment during transitions
uniform vec2 screen_size = vec2(400.0, 300.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 px = UV * screen_size;
	vec4 col = vec4(0.0);
	vec2 g = mod(px - grid_offset, grid_cell);
	if (g.x < 1.0 || g.y < 1.0) {
		col = vec4(grid_color.rgb, grid_color.a * grid_opacity);
	}
	float scan = mod(floor(px.y), 2.0) * scanline_strength;
	col = mix(col, vec4(0.0, 0.0, 0.0, 1.0), scan * (1.0 - col.a));
	vec2 d = UV - 0.5;
	float v = smoothstep(0.35, 0.75, length(d * vec2(1.0, 0.9))) * vignette;
	col = mix(col, vec4(0.0, 0.0, 0.0, 1.0), v);
	if (flicker > 0.0) {
		float n = hash(floor(px / 2.0) + vec2(TIME * 60.0, 0.0));
		col = mix(col, vec4(vec3(n), 1.0), flicker);
	}
	COLOR = col;
}
