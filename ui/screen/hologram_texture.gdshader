// Hologram look for anything that draws a texture: the wall screen's SubViewportContainer.
shader_type canvas_item;
#include "res://ui/screen/hologram.gdshaderinc"

uniform vec2 size_px = vec2(400.0, 300.0);
// 1 = full hologram, 0 = the plain picture (the solar system and planet views use 0).
uniform float holo_amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 px = UV * size_px;
	vec2 uv = UV + vec2(holo_glitch(px.y, size_px.x), 0.0);
	vec4 plain = texture(TEXTURE, UV);
	COLOR = mix(plain, hologram(texture(TEXTURE, uv), px), holo_amount);
}
