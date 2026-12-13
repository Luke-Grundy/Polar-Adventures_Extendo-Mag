// Hologram look for anything that draws a texture: the wall screen's SubViewportContainer.
shader_type canvas_item;
#include "res://ui/screen/hologram.gdshaderinc"

uniform vec2 size_px = vec2(400.0, 300.0);

void fragment() {
	vec2 px = UV * size_px;
	vec2 uv = UV + vec2(holo_glitch(px.y, size_px.x), 0.0);
	COLOR = hologram(texture(TEXTURE, uv), px);
}
