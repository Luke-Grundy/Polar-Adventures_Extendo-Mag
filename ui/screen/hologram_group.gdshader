// Hologram look for a CanvasGroup (the trail map): processes everything drawn inside the group.
shader_type canvas_item;
render_mode unshaded;
#include "res://ui/screen/hologram.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV + vec2(holo_glitch(px.y, 1.0 / SCREEN_PIXEL_SIZE.x), 0.0);
	vec4 c = textureLod(screen_texture, uv, 0.0);
	if (c.a > 0.0001) c.rgb /= c.a;
	COLOR = hologram(c, px);
}
