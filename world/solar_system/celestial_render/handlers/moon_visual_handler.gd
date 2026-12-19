class_name MoonVisualHandler
extends PlanetVisualHandler
## Moons (Luke: "data now, draw later"; this is the first place they are drawn). They have no
## PlanetInfo in the data, so this makes a look-only one per moon, kept here (never stored on
## the Body): a Deep-Fold airless or ice world, colours seeded from "planet:<moon id>" like
## every planet.

## Big moons (km) get the ice look, smaller ones stay bare rock.
var ice_from_km := 300.0

var _looks := {}   # Body -> PlanetInfo (look only)


func _init() -> void:
	handler_name = "Moon"


func can_handle(body: Body) -> bool:
	return body.type != null and body.type.type_id == &"moon"


func planet_info_for(body: Body) -> PlanetInfo:
	if not _looks.has(body):
		var p := PlanetInfo.new()
		p.id = body.id
		p.display_name = body.display_name
		p.look = PlanetInfo.Look.ICE if body.diameter_km >= ice_from_km else PlanetInfo.Look.BARREN
		p.system_seed = body.body_seed
		p.has_ring = false
		p.axial_tilt_deg = 0.0
		_looks[body] = p
	return _looks[body]


func release_visual(inst: BodyVisualInstance) -> void:
	if inst and inst.body:
		_looks.erase(inst.body)
	super(inst)
