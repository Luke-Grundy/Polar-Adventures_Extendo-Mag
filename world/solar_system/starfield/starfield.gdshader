// Starfield (Planets team): stars fixed in space behind the wall screen's space views.
//
// Every pixel turns into a view direction from the camera (cam_right / cam_up / cam_forward,
// fed each frame by Starfield from OrbitView). The sky is a cube round the camera; each cube
// face is cut into cells and every cell may hold one star at a seeded spot. A star's spot is
// projected back to the screen and drawn as a whole-pixel shape round that pixel, so stars stay
// crisp, never blur, and turn with the camera exactly as distant stars should.
//
// sky_focal_px is the sky's own lens: the stars only rotate with the camera and do not zoom
// when the camera's focal length changes (that keeps the star density the same at every pose).
//
// Layers, back to front: background, dithered nebula band, dust specks, bright spiked stars.
// The look comes from a StarfieldStyle resource (starfield_style.gd apply_to()).
shader_type canvas_item;
render_mode unshaded;

// --- view (set by Starfield) -------------------------------------------------------------------
uniform vec2 view_size = vec2(400.0, 300.0);
uniform vec2 screen_center = vec2(200.0, 150.0);
uniform vec3 cam_right = vec3(1.0, 0.0, 0.0);
uniform vec3 cam_up = vec3(0.0, 1.0, 0.0);
uniform vec3 cam_forward = vec3(0.0, 0.0, -1.0);
uniform float sky_focal_px = 260.0;
uniform float cell_px = 28.0;
uniform float dust_cell_px = 14.0;
uniform float sky_seed = 0.0;
uniform float time_s = 0.0;

// --- style (StarfieldStyle) --------------------------------------------------------------------
uniform vec4 background : source_color = vec4(0.0);
uniform float nebula_strength = 0.0;
uniform vec4 nebula_color_a : source_color = vec4(0.07, 0.06, 0.13, 1.0);
uniform vec4 nebula_color_b : source_color = vec4(0.12, 0.11, 0.22, 1.0);
uniform float nebula_scale = 2.2;
uniform float nebula_band = 0.6;
uniform bool nebula_dither = true;
uniform float dust_density = 0.5;
uniform float dust_square_share = 0.25;
uniform vec4 dust_color : source_color = vec4(0.45, 0.55, 0.7, 1.0);
uniform float dust_brightness = 0.55;
uniform float star_density = 0.35;
uniform vec4 star_color_0 : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform vec4 star_color_1 : source_color = vec4(0.45, 0.95, 0.95, 1.0);
uniform vec4 star_color_2 : source_color = vec4(0.7, 0.5, 0.95, 1.0);
uniform vec4 star_color_3 : source_color = vec4(0.45, 0.55, 1.0, 1.0);
uniform vec3 star_color_cuts = vec3(0.5, 0.75, 0.875);
uniform int spike_length = 4;
uniform float spike_share = 0.45;
uniform float spike_vertical = 1.0;
uniform float spike_brightness = 0.75;
uniform float glow = 0.35;
uniform float core_white = 0.7;
uniform float twinkle_share = 0.08;
uniform float twinkle_speed = 0.6;
uniform float twinkle_floor = 0.3;
uniform int twinkle_steps = 4;
uniform bool twinkle_spikes = true;

// --- hashing -----------------------------------------------------------------------------------

uint hash_u(uint x) {
	x ^= x >> 16u; x *= 0x7feb352du;
	x ^= x >> 15u; x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

// Four random numbers 0..1 for a cell on a cube face, per layer.
vec4 cell_rand(ivec2 c, int face, int layer) {
	uint h = hash_u(uint(c.x) * 73856093u ^ uint(c.y) * 19349663u ^ uint(face * 8 + layer) * 83492791u
			^ uint(sky_seed));
	uint a = hash_u(h);
	uint b = hash_u(a);
	uint d = hash_u(b);
	return vec4(float(h & 0xffffu), float(a & 0xffffu), float(b & 0xffffu), float(d & 0xffffu)) / 65535.0;
}

// --- cube sky ----------------------------------------------------------------------------------

// Which cube face a direction hits (0..5) and where on it (-1..1).
int cube_face(vec3 d, out vec2 uv) {
	vec3 a = abs(d);
	if (a.x >= a.y && a.x >= a.z) {
		uv = d.zy / a.x;
		return d.x > 0.0 ? 0 : 1;
	} else if (a.y >= a.z) {
		uv = d.xz / a.y;
		return d.y > 0.0 ? 2 : 3;
	}
	uv = d.xy / a.z;
	return d.z > 0.0 ? 4 : 5;
}

// The direction for a spot on a cube face (inverse of cube_face).
vec3 face_dir(int face, vec2 uv) {
	if (face == 0) return normalize(vec3(1.0, uv.y, uv.x));
	if (face == 1) return normalize(vec3(-1.0, uv.y, uv.x));
	if (face == 2) return normalize(vec3(uv.x, 1.0, uv.y));
	if (face == 3) return normalize(vec3(uv.x, -1.0, uv.y));
	if (face == 4) return normalize(vec3(uv.x, uv.y, 1.0));
	return normalize(vec3(uv.x, uv.y, -1.0));
}

vec3 pixel_dir(vec2 p) {
	vec2 o = p + 0.5 - screen_center;
	return normalize(cam_forward * sky_focal_px + cam_right * o.x - cam_up * o.y);
}

// Screen pixel of a sky direction; false when it is behind the camera.
bool to_screen(vec3 d, out ivec2 px) {
	float q = dot(d, cam_forward);
	if (q <= 0.01) return false;
	vec2 s = screen_center + vec2(dot(d, cam_right), -dot(d, cam_up)) / q * sky_focal_px;
	px = ivec2(floor(s));
	return true;
}

// --- nebula ------------------------------------------------------------------------------------

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		ivec3 c = ivec3(i + o);
		float h = float(hash_u(uint(c.x) * 73856093u ^ uint(c.y) * 19349663u ^ uint(c.z) * 83492791u
				^ uint(sky_seed) * 2654435761u) & 0xffffu) / 65535.0;
		vec3 w = mix(1.0 - f, f, o);
		n += h * w.x * w.y * w.z;
	}
	return n;
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += vnoise(p) * a;
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s / 0.9375;
}

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

vec4 nebula(vec3 d, ivec2 p) {
	if (nebula_strength <= 0.0) return vec4(0.0);
	// band round a seeded great circle
	float sa = fract(sky_seed * 0.000173) * 6.2832;
	vec3 axis = normalize(vec3(sin(sa) * 0.6, 1.0, cos(sa) * 0.6));
	float band = 1.0 - abs(dot(d, axis));
	float mask = mix(1.0, smoothstep(0.55, 1.0, band), nebula_band);
	float n = fbm(d * nebula_scale + 3.7);
	float dens = clamp((n - 0.35) * 2.6, 0.0, 1.0) * mask * nebula_strength;
	float level;
	if (nebula_dither) {
		float b = BAYER[(p.y & 3) * 4 + (p.x & 3)] / 16.0;
		level = floor(clamp(dens * 3.0 + b, 0.0, 3.0));
	} else {
		level = floor(dens * 3.0 + 0.5);
	}
	if (level < 1.0) return vec4(0.0);
	return mix(nebula_color_a, nebula_color_b, (level - 1.0) * 0.5);
}

// --- stars -------------------------------------------------------------------------------------

vec3 star_tint(float r) {
	if (r < star_color_cuts.x) return star_color_0.rgb;
	if (r < star_color_cuts.y) return star_color_1.rgb;
	if (r < star_color_cuts.z) return star_color_2.rgb;
	return star_color_3.rgb;
}

// Adds one layer's stars at pixel p (rgb in .rgb, coverage in .a, max-blended).
void stars_layer(vec3 d, ivec2 p, float cell, int layer, inout vec4 acc) {
	vec2 uv;
	int face = cube_face(d, uv);
	float n = max(2.0, floor(2.0 * sky_focal_px / cell));
	ivec2 c = ivec2(floor((uv * 0.5 + 0.5) * n));
	for (int oy = -1; oy <= 1; oy++) {
		for (int ox = -1; ox <= 1; ox++) {
			ivec2 cc = c + ivec2(ox, oy);
			if (cc.x < 0 || cc.y < 0 || float(cc.x) >= n || float(cc.y) >= n) continue;
			vec4 r = cell_rand(cc, face, layer);
			float density = layer == 0 ? star_density : dust_density;
			if (r.x >= density) continue;
			// spot inside the cell, kept off the edges so shapes rarely cross a cell border
			vec2 spot = (vec2(cc) + 0.2 + 0.6 * r.yz) / n * 2.0 - 1.0;
			ivec2 sp;
			if (!to_screen(face_dir(face, spot), sp)) continue;
			ivec2 dd = p - sp;
			vec4 r2 = cell_rand(cc, face, layer + 4);
			float v = 0.0;
			vec3 col;
			if (layer == 1) {
				// dust: 1 px, or a 2x2 square for a share of them
				bool square = r.w < dust_square_share;
				bool hit = square ? (dd.x >= 0 && dd.y >= 0 && dd.x <= 1 && dd.y <= 1) : (dd == ivec2(0));
				if (!hit) continue;
				v = dust_brightness * mix(0.45, 1.0, r2.x);
				col = dust_color.rgb;
			} else {
				int len = 0;
				float bright = mix(0.55, 1.0, r2.x);
				bool spiked = r.w < spike_share;
				if (spiked) len = max(1, int(round(float(spike_length) * mix(0.45, 1.0, r2.y))));
				else if (r2.y > 0.5) len = 1;
				// a few twinkle: brightness (and spikes) pulse, stepped so pixels stay crisp
				if (r2.z < twinkle_share) {
					float t = 0.5 + 0.5 * sin((time_s * twinkle_speed + r2.w) * 6.2832);
					if (twinkle_steps > 0) t = floor(t * float(twinkle_steps) + 0.5) / float(twinkle_steps);
					float amp = mix(twinkle_floor, 1.0, t);
					bright *= amp;
					len = max(len, spike_length);   // twinklers are the sparkly ones
					if (twinkle_spikes) len = int(round(float(len) * amp));
					spiked = true;
				}
				int ax = abs(dd.x);
				int ay = abs(dd.y);
				vec3 tint = star_tint(r2.w * 0.999 + 0.0005 * r.y);
				if (ax == 0 && ay == 0) {
					v = bright;
					col = mix(tint, vec3(1.0), core_white);
				} else if ((ax == 0 || ay == 0) && ax + ay <= (ax == 0 ? int(round(float(len) * spike_vertical)) : len)) {
					float k = float(ax + ay);
					float arm_len = ax == 0 ? round(float(len) * spike_vertical) : float(len);
					float arm = spiked ? spike_brightness : spike_brightness * 0.45;
					v = bright * arm * (arm_len + 1.0 - k) / arm_len;
					col = tint;
				} else if (spiked && ax == 1 && ay == 1) {
					v = bright * glow;
					col = tint;
				} else {
					continue;
				}
			}
			if (v > acc.a) acc = vec4(col, v);
		}
	}
}

void fragment() {
	ivec2 p = ivec2(floor(UV * view_size));
	vec3 d = pixel_dir(vec2(p));
	vec4 c = background;
	vec4 neb = nebula(d, p);
	c.rgb = mix(c.rgb, neb.rgb, neb.a);
	c.a = neb.a + c.a * (1.0 - neb.a);
	vec4 acc = vec4(0.0);
	stars_layer(d, p, dust_cell_px, 1, acc);
	stars_layer(d, p, cell_px, 0, acc);
	c.rgb = mix(c.rgb, acc.rgb, acc.a);
	c.a = max(c.a, acc.a);
	COLOR = c;
}
