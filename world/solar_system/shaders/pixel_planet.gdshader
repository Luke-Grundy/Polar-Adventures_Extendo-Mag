// Pixel planet: projects an equirectangular surface map onto a lit, pixelated
// sphere. Style inspired by Deep-Fold's "Pixel Planets" (MIT), but instead of
// generating terrain inside the shader it samples the SAME map the 2D game
// world is built from, so the planet always matches the playable terrain.
//
// center_lon / center_lat choose which (lon, lat) faces the camera. Spinning
// the planet = animating center_lon. The world minimap sets both from the
// game camera so the planet always shows where you are.
shader_type canvas_item;
#include "res://world/solar_system/shaders/noise.gdshaderinc"

uniform sampler2D surface_map : filter_nearest, repeat_enable;
uniform sampler2D effect_map : filter_nearest, repeat_enable;
uniform sampler2D marker_map : filter_nearest, repeat_enable; // cities / landmarks
uniform bool show_markers = true;
uniform float pixels = 96.0;
uniform float center_lon = 0.0;
uniform float center_lat = 0.0;
uniform float axial_tilt = 0.0;
uniform vec2 light_dir = vec2(-0.7, -0.3);
uniform float light_depth = 0.25; // lower = harsher terminator, 0 dir = front-lit
uniform float ambient : hint_range(0.0, 1.0) = 0.04;
uniform int light_bands = 5;
uniform bool dither = true;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.4;
uniform float cloud_speed = 0.04;
uniform float cloud_scale = 2.6;
uniform float cloud_seed = 0.0;
uniform vec4 cloud_color : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform vec4 night_color : source_color = vec4(0.03, 0.04, 0.10, 1.0);
uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.7, 1.0, 0.65);
uniform float atmosphere_width = 0.1;
uniform float effect_strength = 0.85;
uniform bool show_marker = false;
uniform vec2 marker_lonlat = vec2(0.0);
uniform float marker_radius = 0.08;
uniform vec4 marker_color : source_color = vec4(1.0, 0.25, 0.35, 1.0);
uniform bool show_grid = false;

vec3 rot_x(vec3 v, float a) {
	float c = cos(a); float s = sin(a);
	return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z);
}

vec3 rot_z(vec3 v, float a) {
	float c = cos(a); float s = sin(a);
	return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z);
}

vec3 sph(float lon, float lat) {
	float c = cos(lat);
	return vec3(c * sin(lon), sin(lat), c * cos(lon));
}

void fragment() {
	float total = 1.0 + atmosphere_width;
	vec2 px = floor(UV * pixels);
	vec2 c = ((px + 0.5) / pixels * 2.0 - 1.0) * total;
	c.y = -c.y;
	float d = length(c);
	vec3 L = normalize(vec3(light_dir.x, -light_dir.y, light_depth));
	float th = dither ? bayer4(px) : 0.5;

	if (d > 1.0) {
		if (d > total) { discard; }
		float rim = 1.0 - (d - 1.0) / atmosphere_width;
		float lit = clamp(dot(normalize(vec3(c, 0.0)), L) * 0.8 + 0.45, 0.0, 1.0);
		float a = rim * rim * lit;
		float q = floor(a * 3.0 + th) / 3.0;
		if (q <= 0.0) { discard; }
		COLOR = vec4(atmosphere_color.rgb, atmosphere_color.a * q);
	} else {
		vec3 n = vec3(c, sqrt(max(0.0, 1.0 - d * d)));
		float diff = dot(n, L);
		vec3 p = rot_z(n, axial_tilt);
		p = rot_x(p, -center_lat);
		float lat = asin(clamp(p.y, -1.0, 1.0));
		float lon = atan(p.x, p.z) + center_lon;
		vec2 muv = vec2(fract(lon / TAU + 0.5), clamp(0.5 - lat / PI, 0.001, 0.999));

		vec3 col = texture(surface_map, muv).rgb;
		vec4 fx = texture(effect_map, muv);
		col = mix(col, fx.rgb, fx.a * effect_strength);

		if (cloud_cover > 0.0) {
			vec3 cp = sph(lon + TIME * cloud_speed, lat) * cloud_scale + vec3(cloud_seed);
			float cn = fbm(cp + vec3(0.0, 0.0, TIME * 0.02));
			float cut = mix(0.8, 0.42, cloud_cover);
			if (cn > cut) {
				col = mix(col, cloud_color.rgb, cn > cut + 0.05 ? 1.0 : 0.55);
			}
		}

		float light = clamp(diff, 0.0, 1.0);
		float bands = float(light_bands);
		float q = clamp(floor(light * bands + th) / bands, 0.0, 1.0);
		vec3 shaded = mix(night_color.rgb + col * 0.06, col, max(q, ambient));
		// effects glow a little on the night side (fires, aurora)
		shaded = mix(shaded, fx.rgb, fx.a * 0.3 * (1.0 - q));

		if (show_markers) {
			vec4 mk = texture(marker_map, muv);
			// city lights: always bright, strongest on the night side
			shaded = mix(shaded, mk.rgb, mk.a * mix(1.0, 0.7, q));
		}
		if (show_grid) {
			float gl = abs(fract(lon / (PI / 6.0) + 0.5) - 0.5);
			float gt = abs(fract(lat / (PI / 6.0) + 0.5) - 0.5);
			if (gl < 0.035 || gt < 0.035) { shaded = mix(shaded, vec3(1.0, 0.9, 0.3), 0.6); }
		}
		if (show_marker) {
			float ang = acos(clamp(dot(sph(lon, lat), sph(marker_lonlat.x, marker_lonlat.y)), -1.0, 1.0));
			if (abs(ang - marker_radius) < marker_radius * 0.4) { shaded = marker_color.rgb; }
		}
		COLOR = vec4(shaded, 1.0);
	}
}
