// Pixel-art star with a boiling surface and flickering corona.
shader_type canvas_item;
#include "res://world/solar_system/shaders/noise.gdshaderinc"

uniform float pixels = 140.0;
uniform vec4 color_core : source_color = vec4(1.0, 0.97, 0.82, 1.0);
uniform vec4 color_mid : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform vec4 color_edge : source_color = vec4(0.96, 0.48, 0.14, 1.0);
uniform vec4 color_corona : source_color = vec4(1.0, 0.62, 0.2, 1.0);
uniform float corona_width = 0.4;
uniform float speed = 0.12;
uniform float seed = 0.0;

void fragment() {
	float total = 1.0 + corona_width;
	vec2 px = floor(UV * pixels);
	vec2 c = ((px + 0.5) / pixels * 2.0 - 1.0) * total;
	float d = length(c);
	float th = bayer4(px);
	if (d > total) { discard; }
	if (d > 1.0) {
		float ang = atan(c.y, c.x);
		float flame = fbm(vec3(cos(ang) * 2.5, sin(ang) * 2.5, TIME * speed * 3.0 + seed));
		float reach = (d - 1.0) / corona_width;
		float a = (1.0 - reach) * (0.35 + flame);
		a = a * a;
		if (a < th * 0.7) { discard; }
		COLOR = vec4(color_corona.rgb, a > 0.45 ? 0.9 : 0.5);
	} else {
		vec3 n = vec3(c, sqrt(max(0.0, 1.0 - d * d)));
		float t = TIME * speed;
		vec3 p = vec3(n.x * cos(t) - n.z * sin(t), n.y, n.x * sin(t) + n.z * cos(t));
		float f = fbm(p * 3.5 + vec3(seed) + vec3(0.0, t, 0.0));
		float v = d * 0.75 + (f - 0.5) * 0.9 + (th - 0.5) * 0.12;
		vec3 col = v < 0.42 ? color_core.rgb : (v < 0.68 ? color_mid.rgb : color_edge.rgb);
		COLOR = vec4(col, 1.0);
	}
}
