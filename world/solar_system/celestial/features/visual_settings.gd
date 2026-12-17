class_name VisualSettings
extends Resource
## How a BodyType is drawn (Planets team). Read by BodyRenderer; the wall screen's OrbitView
## still uses PlanetInfo until it migrates. Display size comes from ScaleManager, never from
## here: these are only clamps and colours.

## Which visual a renderer makes. New values go at the end.
enum DrawAs { NONE, STAR, PIXEL_PLANET, DISC, BLACK_HOLE, MARKER }

static var _fallback: VisualSettings

@export var draw_as: DrawAs = DrawAs.DISC
@export var color: Color = Color(0.8, 0.8, 0.8)
## Rim, ring or accretion-disk colour.
@export var secondary_color: Color = Color(0.5, 0.5, 0.5)
## Never drawn smaller / larger than this many px across (pixel density stays 1:1 inside).
@export_range(1, 64) var min_px: int = 1
@export_range(1, 512) var max_px: int = 256
@export var show_label: bool = false


## Shared default for types without a visual block. Read only.
static func fallback() -> VisualSettings:
	if _fallback == null:
		_fallback = VisualSettings.new()
	return _fallback
