// Planet globe, layer 2 of 3: the ATMOSPHERE.
// A sphere slightly bigger than the surface. Draws two things:
//   1. a rim glow around the planet's edge (brighter on the sunlit side),
//   2. drifting clouds over the planet's disc, animated with TIME.
// Unshaded: the sun direction comes in as `sun_dir` (PlanetGlobe sets it).
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://world/solar_system/shaders/noise.gdshaderinc"

// --- Rim glow -----------------------------------------------------------------
uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.7, 1.0, 0.65);
uniform float shell_radius = 1.08; // this mesh's radius / surface radius (glow fades out here)
uniform int rim_steps = 3;         // alpha steps in the glow
uniform vec3 sun_dir = vec3(-0.5, 0.35, 0.8); // view space, pointing TO the sun
uniform float backlight = 0.9;     // rim glow when the sun is behind the planet (0 = none)

// --- Clouds -------------------------------------------------------------------
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.35;
uniform float cloud_speed = 0.04;
uniform float cloud_scale = 2.6;
uniform float cloud_seed = 0.0;
uniform vec4 cloud_color : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform vec4 night_color : source_color = vec4(0.03, 0.04, 0.10, 1.0);
uniform int light_bands = 5;

varying vec3 sphere_pos;

vec3 sph(float lon, float lat) {
	float c = cos(lat);
	return vec3(c * sin(lon), sin(lat), c * cos(lon));
}

void vertex() {
	sphere_pos = VERTEX;
}

void fragment() {
	float th = bayer4(FRAGCOORD.xy);
	vec3 sun = normalize(sun_dir);
	// How far this pixel is from the planet's centre on screen, in surface radii.
	// PlanetGlobe's orthographic camera looks straight down -Z at the globe's
	// centre, so that is just the length of the view-space x/y position.
	float d = length(VERTEX.xy);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (d > 1.0) {
		// 1. Rim glow: strongest right at the surface edge, fading outwards.
		float rim = 1.0 - (d - 1.0) / (shell_radius - 1.0);
		float lit = clamp(dot(NORMAL, sun) * 0.8 + 0.45, 0.0, 1.0);
		// sun behind the planet: light scatters forward through the air, the whole rim glows
		lit = max(lit, clamp(-sun.z, 0.0, 1.0) * backlight);
		float a = floor(rim * rim * lit * float(rim_steps) + th) / float(rim_steps);
		col = atmosphere_color.rgb;
		alpha = atmosphere_color.a * a;
	} else if (cloud_cover > 0.0) {
		// 2. Clouds: 3D noise on the sphere, drifting east over time.
		vec3 p = normalize(sphere_pos);
		float lon = atan(p.x, p.z);
		float lat = asin(clamp(p.y, -1.0, 1.0));
		vec3 cp = sph(lon + TIME * cloud_speed, lat) * cloud_scale + vec3(cloud_seed);
		float cn = fbm(cp + vec3(0.0, 0.0, TIME * 0.02));
		float cut = mix(0.8, 0.42, cloud_cover);
		if (cn > cut) {
			float bands = float(light_bands);
			float q = clamp(floor(clamp(dot(NORMAL, sun), 0.0, 1.0) * bands + th) / bands, 0.0, 1.0);
			col = mix(night_color.rgb, cloud_color.rgb, max(q, 0.04));
			alpha = cn > cut + 0.05 ? 1.0 : 0.55;
		}
	}
	if (alpha <= 0.0) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
