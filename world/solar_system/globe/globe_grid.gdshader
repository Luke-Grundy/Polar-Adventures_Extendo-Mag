// Planet globe, layer 3 of 3: the GRID.
// Longitude/latitude lines on a sphere just above the surface. Lines are kept
// `line_px` screen pixels wide everywhere, including near the edge.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform float spacing_deg = 15.0;
uniform float line_px = 1.0;
uniform float meridian_max_lat_deg = 80.0; // stop meridians before they bunch up at the poles
uniform vec4 line_color : source_color = vec4(1.0, 0.9, 0.3, 0.6);
uniform float opacity : hint_range(0.0, 1.0) = 1.0; // PlanetGlobe.set_grid_opacity() fades it in

varying vec3 sphere_pos;

void vertex() {
	sphere_pos = VERTEX;
}

// How much `v` changes from one screen pixel to the next (exact, not fwidth's |dx|+|dy|).
float per_pixel(float v) {
	return length(vec2(dFdx(v), dFdy(v)));
}

void fragment() {
	vec3 p = normalize(sphere_pos);
	float lon = atan(p.x, p.z);
	float lat = asin(clamp(p.y, -1.0, 1.0));
	float step_rad = radians(spacing_deg);

	// Distance to the nearest parallel / meridian, measured in screen pixels.
	float lat_px = per_pixel(lat);
	// atan jumps from PI to -PI at the back meridian; the same angle measured from the
	// opposite side jumps somewhere else, so the smaller of the two is always right.
	float lon_px = min(per_pixel(lon), per_pixel(atan(-p.x, -p.z)));
	float to_parallel = abs(fract(lat / step_rad + 0.5) - 0.5) * step_rad / lat_px;
	float to_meridian = abs(fract(lon / step_rad + 0.5) - 0.5) * step_rad / lon_px;

	float half_w = line_px * 0.5 + 0.1; // a hair over half a pixel so lines never break up
	bool on_parallel = to_parallel < half_w;
	bool on_meridian = to_meridian < half_w && abs(lat) < radians(meridian_max_lat_deg);
	if (!on_parallel && !on_meridian) {
		discard;
	}
	ALBEDO = line_color.rgb;
	ALPHA = line_color.a * opacity;
}
