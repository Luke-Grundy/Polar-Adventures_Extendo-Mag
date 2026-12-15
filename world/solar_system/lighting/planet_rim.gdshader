// Rim light and eclipse corona for one planet (PlanetRimLight draws it over the planet).
// Pixel coords: one texel = one screen pixel. The planet disc is `planet_px` across in the
// middle of a `pixels`-wide square; the extra room outside it is for the corona.
//   rim:     the last `rim_width` px inside the disc edge, brightest on the sun's side;
//            a full ring when the sun is straight behind (light.xy ~ 0).
//   corona:  sun glow just outside the disc, only while the planet covers the star (eclipse).
shader_type canvas_item;
render_mode blend_mix;

uniform float pixels = 32.0;
uniform float planet_px = 24.0;
uniform vec3 light = vec3(0.0, 0.0, 1.0); // view frame: x right, y up, z to camera
uniform float rim = 0.0;                  // 0..1 backlight amount
uniform float eclipse = 0.0;              // 0..1 share of the star covered
uniform vec4 rim_color : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform vec4 corona_color : source_color = vec4(1.0, 0.86, 0.58, 1.0);
uniform float rim_width = 2.0;
uniform float corona_px = 5.0;
uniform float corona_strength = 0.85;
uniform int levels = 3;
uniform float shade = 0.0;                // darken the disc towards night_color (backlit)
uniform vec4 night_color : source_color = vec4(0.02, 0.02, 0.06, 1.0);

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 px = floor(UV * pixels);
	vec2 p = px + 0.5 - vec2(pixels * 0.5);   // from the centre, y down
	float r = length(p);
	float R = planet_px * 0.5;
	float th = bayer4(px);
	float n = float(levels);
	vec2 sun2 = vec2(light.x, -light.y);
	float side = length(sun2);
	vec2 dir = r > 0.0 ? p / r : vec2(0.0);
	// 1 on the sun's side of the edge, 0 opposite; a full ring as the sun goes straight behind
	float facing = side > 0.001 ? dot(dir, sun2 / side) : 1.0;
	float spread = mix(1.0, smoothstep(-0.4, 1.0, facing), clamp(side * 2.5, 0.0, 1.0));
	vec4 col = vec4(0.0);
	if (r <= R) {
		float edge = R - r;
		if (shade > 0.0) {
			col = vec4(night_color.rgb, shade);
		}
		if (edge < rim_width && rim > 0.0) {
			float fall = 1.0 - edge / rim_width;
			float a = rim * spread * fall;
			float q = clamp(floor(a * n + th) / n, 0.0, 1.0);
			if (q > 0.0) {
				col = vec4(rim_color.rgb, q * rim_color.a);
			}
		}
	} else if (eclipse > 0.0 && corona_px > 0.0) {
		float out_px = r - R;
		if (out_px < corona_px) {
			float fall = 1.0 - out_px / corona_px;
			float a = eclipse * fall * fall * mix(1.0, spread, 0.5);
			float q = clamp(floor(a * n + th) / n, 0.0, 1.0);
			col = vec4(corona_color.rgb, q * corona_strength);
		}
	}
	COLOR = col;
}
