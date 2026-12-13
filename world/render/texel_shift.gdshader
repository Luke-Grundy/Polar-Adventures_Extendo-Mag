shader_type canvas_item;
// Texel snapping, part 2 (part 1 is PixelWorldView._snap_ortho).
// The camera only ever moves in whole texels, so the low-res picture never shimmers. To keep the
// motion smooth anyway, the finished picture is slid by the leftover fraction of a texel here.
// The SubViewport renders one spare texel on every side, so sliding never shows an empty edge.

// Slide in screen pixels of the PixelWorldView control. Set by PixelWorldView every frame.
uniform vec2 shift_px = vec2(0.0);

void vertex() {
	VERTEX += shift_px;
}
