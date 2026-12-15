extends Node2D
## Planet lighting bench (open lighting_preview.tscn and press F6). One row per planet look,
## one column per phase angle: 0 = sun behind the camera (full disc) .. 180 = sun straight
## behind the planet (rim only). The last column puts the star behind the planet: an eclipse.
## Tune the look in planet_lighting.tres; this scene only lays planets out.

@export_group("Layout")
## Planet size on screen (px).
@export var planet_px := 40
## Room per planet (px).
@export var cell_px := 64
## Phase angles (degrees) for the columns, before the eclipse column.
@export var phases: PackedFloat32Array = PackedFloat32Array([0, 60, 90, 120, 150, 170, 180])
## Light comes from this screen side (x right, y up) as the phase grows.
@export var sun_side := Vector2(-1.0, 0.35)
## Star size behind the eclipsing planet (px), and how far it sits off-centre (px).
@export var star_px := 30
@export var eclipse_offset := Vector2(4, -3)
## Looks shown, one row each (Terra's globe is always the first row).
@export var looks: Array[PlanetInfo.Look] = [PlanetInfo.Look.ISLANDS, PlanetInfo.Look.GAS_GIANT,
		PlanetInfo.Look.ICE, PlanetInfo.Look.LAVA, PlanetInfo.Look.BARREN, PlanetInfo.Look.ASTEROID]

@onready var _holder: Node2D = %Planets


func _ready() -> void:
	var terra: PlanetInfo = load("res://world/planets/terra/planet.tres")
	var row := 0
	_add_row(terra, row, true)
	for look in looks:
		row += 1
		var p := PlanetInfo.new()
		p.id = StringName("preview_%d" % look)
		p.look = look
		p.size_px = planet_px
		if look == PlanetInfo.Look.ICE:
			p.atmosphere_color = Color(0.8, 0.9, 1.0, 0.5)
		elif look == PlanetInfo.Look.ISLANDS:
			p.atmosphere_color = Color(0.45, 0.7, 1.0, 0.65)
		_add_row(p, row, false)


func _add_row(p: PlanetInfo, row: int, globe: bool) -> void:
	var cols := phases.size() + 1
	for c in cols:
		var eclipse := c == phases.size()
		var phase := deg_to_rad(180.0 if eclipse else phases[c])
		var side := sun_side.normalized() * sin(phase)
		var light := Vector3(side.x, side.y, cos(phase))
		var centre := Vector2(cell_px * (c + 0.5), cell_px * (row + 0.5) + 12).round()
		var cover := 0.0
		if eclipse:
			var star := StarSprite.new()
			star.name = "Star_%d" % row
			star.setup(star_px, 7)
			star.position = centre + eclipse_offset
			_holder.add_child(star)
			cover = PlanetLighting.coverage(centre, planet_px * 0.5, star.position, star_px * 0.5)
		var body: Node2D
		if globe:
			var g := PlanetGlobe.new()
			g.setup(p, planet_px)
			_holder.add_child(g)
			g.set_sun(light, cover)
			body = g
		else:
			var s := PlanetSprite.new()
			s.setup(p, planet_px)
			_holder.add_child(s)
			s.set_sun(light, cover)
			body = s
		body.name = "%s_%d" % [p.id, c]
		body.position = centre
