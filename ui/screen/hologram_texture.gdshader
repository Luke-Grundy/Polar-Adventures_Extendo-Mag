// Hologram look for anything that draws a texture: the wall screen's SubViewportContainer.
// Also carries the screen's own effects as part of this material (no overlay rectangles on top):
// the square map grid and the static burst when the screen switches feeds.
shader_type canvas_item;
#include "res://ui/screen/hologram.gdshaderinc"

uniform vec2 size_px = vec2(400.0, 300.0);
// 1 = full hologram, 0 = the plain picture (the solar system and planet views use 0).
uniform float holo_amount : hint_range(0.0, 1.0) = 1.0;

// Square grid laid into the picture (map stages). 0 opacity = no grid (space stages).
uniform vec4 grid_color : source_color = vec4(0.45, 0.85, 1.0, 0.45);
uniform float grid_cell = 25.0;       // screen pixels
uniform vec2 grid_offset = vec2(0.0); // where a grid line crosses, in screen pixels
uniform float grid_opacity : hint_range(0.0, 1.0) = 0.0;
// Static burst: set > 0 for a moment during a stage change, then back to 0.
uniform float flicker : hint_range(0.0, 1.0) = 0.0;

float static_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 px = UV * size_px;
	vec2 uv = UV + vec2(holo_glitch(px.y, size_px.x), 0.0);
	vec4 plain = texture(TEXTURE, UV);
	vec4 col = mix(plain, hologram(texture(TEXTURE, uv), px), holo_amount);
	vec2 g = mod(px - grid_offset, grid_cell);
	if (grid_opacity > 0.0 && (g.x < 1.0 || g.y < 1.0)) {
		float a = grid_color.a * grid_opacity;
		col = vec4(mix(col.rgb, grid_color.rgb, a), max(col.a, a));
	}
	if (flicker > 0.0) {
		float n = static_hash(floor(px / 2.0) + vec2(TIME * 60.0, 0.0));
		col = mix(col, vec4(vec3(n), 1.0), flicker);
	}
	COLOR = col;
}
