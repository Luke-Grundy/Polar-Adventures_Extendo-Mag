// Procedural pixel planets for worlds that don't need a playable terrain map yet.
// One shader, several looks, picked with planet_type (after the planet kinds in Deep-Fold's
// Pixel Planets: no-atmosphere, gas giant, lava world, ice world, dry world). Written from
// scratch; shares the dither and noise helpers with pixel_planet.gdshader so they sit together.
shader_type canvas_item;
#include "res://world/solar_system/shaders/noise.gdshaderinc"

// 0 barren / no atmosphere, 1 gas giant, 2 lava world, 3 ice world, 4 dry world
uniform int planet_type = 0;
uniform float pixels = 64.0;
// Size of the sprite relative to the planet's radius (2.0 leaves room for rings).
uniform float extent = 1.0;
uniform float seed = 0.0;
uniform float spin_speed = 0.05;
uniform float axial_tilt = 0.2;
uniform vec2 light_dir = vec2(-0.7, -0.3);
uniform int light_bands = 4;
uniform vec4 color_a : source_color = vec4(0.30, 0.28, 0.32, 1.0); // darkest
uniform vec4 color_b : source_color = vec4(0.48, 0.45, 0.48, 1.0);
uniform vec4 color_c : source_color = vec4(0.66, 0.63, 0.64, 1.0);
uniform vec4 color_d : source_color = vec4(0.84, 0.82, 0.80, 1.0); // lightest
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.15, 1.0); // lava / highlights
uniform vec4 atmosphere_color : source_color = vec4(0.6, 0.8, 1.0, 0.0);
uniform float atmosphere_width = 0.08;
uniform bool has_ring = false;
uniform vec4 ring_color : source_color = vec4(0.85, 0.75, 0.55, 1.0);
uniform float ring_inner = 1.35;
uniform float ring_outer = 1.85;
uniform float ring_squash = 0.28;
uniform vec4 night_color : source_color = vec4(0.03, 0.03, 0.08, 1.0);

vec3 rot_z(vec3 v, float a) {
	float c = cos(a); float s = sin(a);
	return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z);
}

vec3 rot_y(vec3 v, float a) {
	float c = cos(a); float s = sin(a);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

vec3 pick4(float v) {
	if (v < 0.25) return color_a.rgb;
	if (v < 0.5) return color_b.rgb;
	if (v < 0.75) return color_c.rgb;
	return color_d.rgb;
}

// distance to the nearest random point in a 3D cell grid (for craters)
float cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float best = 8.0;
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z));
		vec3 h = vec3(hash3(i + o), hash3(i + o + 17.1), hash3(i + o + 41.7));
		best = min(best, length(o + h - f));
	}
	return best;
}

// surface colour and "emissive" amount for a point on the unit sphere
vec4 surface(vec3 p, vec2 px) {
	vec3 q = p + vec3(seed);
	float th = bayer4(px);
	if (planet_type == 1) {
		// gas giant: warped latitude bands with a slow storm
		float warp = fbm(q * 2.5 + vec3(0.0, 0.0, TIME * 0.03)) * 1.6;
		float band = sin(p.y * 9.0 + warp * 2.2) * 0.5 + 0.5;
		float storm = smoothstep(0.22, 0.12, length(vec2(atan(p.x, p.z) - 0.9, (p.y + 0.35) * 2.2)));
		vec3 col = pick4(clamp(band + (th - 0.5) * 0.2, 0.0, 0.999));
		col = mix(col, glow_color.rgb, storm);
		return vec4(col, 0.0);
	} else if (planet_type == 2) {
		// lava world: dark crust, glowing rivers that also glow on the night side
		float n = fbm(q * 3.0);
		float river = abs(fbm(q * 2.2 + vec3(5.0)) - 0.5);
		if (river < 0.035) return vec4(glow_color.rgb, 1.0);
		if (river < 0.06) return vec4(mix(glow_color.rgb, color_c.rgb, 0.5), 0.6);
		return vec4(pick4(clamp(n * 0.9 - 0.1 + (th - 0.5) * 0.15, 0.0, 0.62)), 0.0);
	} else if (planet_type == 3) {
		// ice world: pale sheets, blue cracks, a little drifting cloud
		float n = fbm(q * 2.4);
		vec3 col = pick4(clamp(0.5 + n * 0.6 + (th - 0.5) * 0.15, 0.25, 0.999));
		float crack = abs(fbm(q * 4.0 + vec3(3.0)) - 0.5);
		if (crack < 0.02) col = color_a.rgb;
		float cloud = fbm(rot_y(p, TIME * 0.02) * 3.0 + vec3(seed + 9.0));
		if (cloud > 0.62) col = mix(col, vec3(1.0), 0.7);
		return vec4(col, 0.0);
	} else if (planet_type == 4) {
		// dry world: dunes and dusty highlands, a few craters
		float n = fbm(q * 2.0) + sin(p.y * 20.0 + fbm(q * 4.0) * 6.0) * 0.04;
		float c = cells(q * 3.0);
		vec3 col = pick4(clamp(n + (th - 0.5) * 0.15, 0.0, 0.999));
		if (c < 0.18) col = color_a.rgb;
		return vec4(col, 0.0);
	}
	// barren: rock tones and cratered pits with bright rims
	float n = fbm(q * 2.6);
	float c = cells(q * 3.2);
	float v = n + (th - 0.5) * 0.15;
	if (c < 0.22) v -= 0.3;
	else if (c < 0.27) v += 0.25;
	return vec4(pick4(clamp(v, 0.0, 0.999)), 0.0);
}

void fragment() {
	vec2 px = floor(UV * pixels);
	vec2 c = ((px + 0.5) / pixels * 2.0 - 1.0) * extent;
	c.y = -c.y;
	float d = length(c);
	vec3 L = normalize(vec3(light_dir.x, -light_dir.y, 0.3));
	float th = bayer4(px);
	vec4 out_col = vec4(0.0);

	// ring behind the planet (upper half of the ellipse)
	vec2 rc = rot_z(vec3(c, 0.0), -axial_tilt).xy;
	float rr = length(vec2(rc.x, rc.y / ring_squash));
	bool on_ring = has_ring && rr > ring_inner && rr < ring_outer && abs(fract(rr * 6.0) - 0.5) > 0.08;
	float ring_shade = clamp(0.55 + 0.45 * sign(-rc.x * L.x), 0.35, 1.0);

	if (d <= 1.0) {
		vec3 n = vec3(c, sqrt(max(0.0, 1.0 - d * d)));
		float diff = clamp(dot(n, L), 0.0, 1.0);
		vec3 p = rot_z(n, axial_tilt);
		p = rot_y(p, TIME * spin_speed);
		vec4 s = surface(p, px);
		float bands = float(light_bands);
		float q = clamp(floor(diff * bands + th) / bands, 0.0, 1.0);
		vec3 shaded = mix(night_color.rgb, s.rgb, max(q, 0.05));
		shaded = mix(shaded, s.rgb, s.a * (1.0 - q)); // emissive on the night side
		out_col = vec4(shaded, 1.0);
		if (on_ring && rc.y < 0.0) {
			out_col = vec4(ring_color.rgb * ring_shade, 1.0);
		}
	} else {
		if (on_ring) {
			out_col = vec4(ring_color.rgb * ring_shade, 1.0);
		} else if (atmosphere_color.a > 0.0 && d < 1.0 + atmosphere_width) {
			float rim = 1.0 - (d - 1.0) / atmosphere_width;
			float lit = clamp(dot(normalize(vec3(c, 0.0)), L) * 0.8 + 0.45, 0.0, 1.0);
			float a = floor(rim * rim * lit * 3.0 + th) / 3.0;
			if (a > 0.0) out_col = vec4(atmosphere_color.rgb, atmosphere_color.a * a);
		}
	}
	if (out_col.a <= 0.0) discard;
	COLOR = out_col;
}
