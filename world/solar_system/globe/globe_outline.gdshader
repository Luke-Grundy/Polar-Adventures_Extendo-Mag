// Outline for the flight path's rocket on the globe: the rocket's own meshes drawn again, inside
// out (only back faces) and pushed out along their normals by `grow`, in one flat colour.
// What sticks out around the rocket is the outline.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 color : source_color = vec4(0.06, 0.08, 0.12, 1.0);
// how far to push the shell out, in world units (planet_globe sets one screen pixel)
uniform float grow = 0.01;

void vertex() {
	VERTEX += NORMAL * grow;
}

void fragment() {
	ALBEDO = color.rgb;
}
