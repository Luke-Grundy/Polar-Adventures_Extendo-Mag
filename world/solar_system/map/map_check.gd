extends SceneTree
## Headless check for RegionMap (Planets team, map).
##   godot --headless --path . -s world/solar_system/map/map_check.gd
## Saves user://region_polar.png and user://region_site.png (scaled x2, nearest) and prints timings.

const RegionMapScript := preload("res://world/solar_system/map/region_map.gd")

var _fail := 0


func _initialize() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var planet = registry.get_planet(&"terra")
	var region = registry.get_region(&"terra", &"polar_trail")
	RegionMapScript.clear_cache()

	# timings (first call builds, second is the cache)
	var t0 := Time.get_ticks_usec()
	var polar: Image = RegionMapScript.polar_image(planet, region)
	var t1 := Time.get_ticks_usec()
	var site: Image = RegionMapScript.site_image(planet, region)
	var t2 := Time.get_ticks_usec()
	RegionMapScript.polar_image(planet, region)
	RegionMapScript.site_image(planet, region)
	var t3 := Time.get_ticks_usec()
	print("[map_check] polar 288x288: %d ms, site 640x400: %d ms, cached: %.2f ms" % [
		(t1 - t0) / 1000, (t2 - t1) / 1000, (t3 - t2) / 1000.0])
	_check(polar.get_size() == Vector2i(288, 288), "polar image is 288x288")
	_check(site.get_size() == Vector2i(640, 400), "site image is 640x400")

	# every checked site pixel uses the texture slot the 3D ground gets at that map px
	var data: Dictionary = RegionMapScript.site_data(planet, region)
	var sampler: Callable = PolarTerrain.region_sampler(planet, region)
	var slots: PackedByteArray = data.slots
	var bad := 0
	var exact := 0
	var n := 0
	var counts := {}
	for y in range(3, 400, 37):
		for x in range(5, 640, 41):
			var s: Vector2 = sampler.call(Vector2(x, y))
			var raw_slot: int = TerrainStyle.BIOME_TEXTURE[int(s.y)]
			# Arctic rule: sea ice -> SNOW, open water -> SEABED, land -> SNOW / ROCK / TUNDRA
			var b := int(s.y)
			var got := slots[y * 640 + x]
			n += 1
			var ok := got == TerrainStyle.Tex.SNOW if b == Biomes.SEA_ICE else (
				got == TerrainStyle.Tex.SEABED if Biomes.is_water(b) else
				got in [TerrainStyle.Tex.SNOW, TerrainStyle.Tex.ROCK, TerrainStyle.Tex.TUNDRA])
			if not ok:
				bad += 1
			if got == raw_slot:
				exact += 1
			counts[TerrainStyle.TEX_NAMES[got]] = counts.get(TerrainStyle.TEX_NAMES[got], 0) + 1
			# and the pixel is drawn from that slot's ramp (or the seabed ramp for open water)
			var c := site.get_pixel(x, y)
			var ramp: Array = TerrainStyle.RAMPS[got if not (Biomes.is_water(int(s.y)) and int(s.y) != Biomes.SEA_ICE) else TerrainStyle.Tex.SEABED]
			var allowed := [Color(ramp[0]).darkened(0.3).to_html(false)]   # contour on deep shadow
			for hx in ramp:
				allowed.append(hx)
			var in_ramp := c.to_html(false) in allowed
			if not in_ramp:
				bad += 1
	_check(bad == 0, "site pixels follow the Arctic ground rule and its ramp (%d/%d bad)" % [bad, n])
	print("[map_check] slots seen %s" % [counts])

	var markers: Array = RegionMapScript.poi_markers(region.make_trail_map(planet, 1234))
	_check(markers.size() > 0 and markers[0].has("map_position") and markers[0].has("icon"), "poi markers (%d)" % markers.size())

	_save(polar, "user://region_polar.png")
	_save(site, "user://region_site.png")
	print("All map checks passed." if _fail == 0 else "%d map check(s) FAILED." % _fail)
	quit(_fail)


func _save(img: Image, path: String) -> void:
	var big := img.duplicate() as Image
	big.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	big.save_png(path)
	print("[map_check] saved ", ProjectSettings.globalize_path(path))


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fail += 1
