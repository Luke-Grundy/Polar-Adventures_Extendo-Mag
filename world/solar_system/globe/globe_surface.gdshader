// Planet globe, layer 1 of 3: the SURFACE.
// A real 3D sphere. Each pixel works out its own longitude/latitude from the
// sphere's model-space position and samples the planet's equirectangular
// surface map (the same map PlanetSprite and the game world use), so turning
// the globe node turns the planet.
//
// Lighting comes from the scene's DirectionalLight3D ("Sun"), squashed into
// a few flat bands with an ordered (Bayer) dither so it reads as pixel art.
//
// Map convention (solar system generator):
//   lon in [-PI, PI), east = +x      lat in [-PI/2, PI/2], north = +y
//   u = lon / TAU + 0.5              v = 0.5 - lat / PI
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, shadows_disabled;
#include "res://world/solar_system/shaders/noise.gdshaderinc"

// --- What the surface looks like -------------------------------------------
uniform sampler2D surface_map : source_color, filter_nearest, repeat_enable;
// Non-Earth planets: no map, just noise coloured from the planet palette.
uniform bool use_palette = false;
uniform bool palette_bands = false; // stretch the noise into stripes (gas giants)
uniform vec4 color_a : source_color = vec4(0.2, 0.2, 0.2, 1.0); // darkest
uniform vec4 color_b : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform vec4 color_c : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform vec4 color_d : source_color = vec4(0.8, 0.8, 0.8, 1.0); // lightest
uniform float palette_seed = 0.0;
uniform float palette_scale = 2.5;

// --- Lighting ---------------------------------------------------------------
uniform int light_bands = 5;
uniform bool dither = true;
uniform float ambient : hint_range(0.0, 1.0) = 0.04; // how much day colour the night side keeps
uniform vec4 night_color : source_color = vec4(0.03, 0.04, 0.10, 1.0);

// --- Marker (a ring around a spot on the surface, e.g. the landing region) ---
uniform bool show_marker = false;
uniform vec2 marker_lonlat = vec2(0.0);
uniform float marker_radius = 0.08;      // ring radius, radians of arc
uniform float marker_thickness = 0.35;   // ring width as a fraction of the radius
uniform vec4 marker_color : source_color = vec4(0.95, 0.82, 0.42, 1.0);

varying vec3 sphere_pos; // model-space position: turns with the globe

vec3 sph(float lon, float lat) {
	float c = cos(lat);
	return vec3(c * sin(lon), sin(lat), c * cos(lon));
}

void vertex() {
	sphere_pos = VERTEX;
}

vec3 palette_color(vec3 p) {
	vec3 q = p * palette_scale + vec3(palette_seed);
	if (palette_bands) {
		q = vec3(q.x * 0.25, q.y * 4.0, q.z * 0.25);
	}
	float n = fbm(q);
	if (n < 0.38) { return color_a.rgb; }
	if (n < 0.50) { return color_b.rgb; }
	if (n < 0.62) { return color_c.rgb; }
	return color_d.rgb;
}

void fragment() {
	vec3 p = normalize(sphere_pos);
	float lon = atan(p.x, p.z);
	float lat = asin(clamp(p.y, -1.0, 1.0));

	vec3 col;
	if (use_palette) {
		col = palette_color(p);
	} else {
		vec2 uv = vec2(fract(lon / TAU + 0.5), clamp(0.5 - lat / PI, 0.001, 0.999));
		col = textureLod(surface_map, uv, 0.0).rgb;
	}

	// Day colour goes to ALBEDO (lit by light() below); the night side gets a
	// faint glow through EMISSION so it is dark blue rather than pure black.
	ALBEDO = col;
	EMISSION = night_color.rgb + col * ambient;

	if (show_marker) {
		float ang = acos(clamp(dot(p, sph(marker_lonlat.x, marker_lonlat.y)), -1.0, 1.0));
		if (abs(ang - marker_radius) < marker_radius * marker_thickness) {
			ALBEDO = vec3(0.0);
			EMISSION = marker_color.rgb; // unlit: visible on the night side too
		}
	}
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float bands = float(light_bands);
	float th = dither ? bayer4(FRAGCOORD.xy) : 0.5;
	float q = clamp(floor(ndl * bands + th) / bands, 0.0, 1.0);
	// LIGHT_COLOR already includes PI (Godot's PBR convention), so divide it out.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * q / PI;
}
