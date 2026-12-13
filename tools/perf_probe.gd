extends SceneTree
## Performance probe (Performance team). Plays one seeded run and measures each stage of the game
## for a fixed number of frames, then prints a table and writes JSON.
##
##   godot --path . -s tools/perf_probe.gd                       # on Luke's PC (real GPU)
##   xvfb-run -a godot --path . --rendering-driver vulkan -s tools/perf_probe.gd   # cloud
##
## Env: SEED (default "aurora"), SECONDS per stage (default 3; fly-ins run until they finish), OUT (default
## res://.perf/perf_<renderer>.json; .perf/ is git-ignored), SKIP_DRIVE=1 skips driving stages
## (cloud llvmpipe can crash once Terrain3D is seen through a moving perspective camera).
##
## Per stage it reports:
##   frame   wall time between frames (what the player feels; vsync is turned off for the probe)
##   script  time spent in _process callbacks this frame (all nodes, measured with a last-priority node)
##   rcpu    render-thread CPU time (frame setup + root and world/wall-screen viewports)
##   gpu     GPU time of the root viewport + the pixel world / wall-screen SubViewport
##   draws   draw calls, objects and primitives in view (rendering monitors)
## plus load times (report scene, trail scene build until first playable frame).

const STAGES_NOTE := "frame/script/rcpu/gpu in ms: avg, p95, max"

var _seconds := 3.0
## Scrub stage length in frames (the rover is moved by hand once per frame).
const SCRUB_FRAMES := 240
var _results: Array[Dictionary] = []
var _loads := {}
var _last_usec := 0
var _process_start := 0
var _process_ms := 0.0


## Runs after every other node's _process so its tick minus the process_frame tick = script time.
class ProcessEnd extends Node:
	var probe
	func _init() -> void:
		process_priority = 1 << 30
	func _process(_d: float) -> void:
		probe._process_ms = (Time.get_ticks_usec() - probe._process_start) / 1000.0


func _initialize() -> void:
	call_deferred("_go")


func _env(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else fallback


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_seconds = float(_env("SECONDS", "3"))
	var seed_text := _env("SEED", "aurora")
	var skip_drive := _env("SKIP_DRIVE", "0") == "1"
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(func(): _process_start = Time.get_ticks_usec())
	var end := ProcessEnd.new()
	end.probe = self
	root.add_child(end)

	# --- incident report / wall screen --------------------------------------------------------
	var t0 := Time.get_ticks_usec()
	var report = load("res://ui/incident_report/incident_report.tscn").instantiate()
	root.add_child(report)
	current_scene = report
	await process_frame
	_loads["report_ready_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	await _wait(10)
	var screen_vp: SubViewport = _find_subviewport(report)
	t0 = Time.get_ticks_usec()
	report._seed_field.text = seed_text
	report._seed_field.text_submitted.emit(seed_text)
	await process_frame
	_loads["seed_build_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	await _wait(20)
	await _measure("wall SYSTEM idle", screen_vp)
	for stage in ["ORBIT", "PLANET", "REGION", "SITE"]:
		report._map.refine()
		await _measure("wall %s fly-in" % stage, screen_vp, func(): return not report._map._busy)
		await _measure("wall %s idle" % stage, screen_vp)
	var site = report._map.trail_map.landing_sites()[0]
	report._map.selected_site = site
	report._map._announce_site(site)
	report._map.site_selected.emit(site)
	await _wait(10)
	report._on_submit()
	var scene_path: String = report._map.region.scene_path
	report.queue_free()
	await _wait(2)

	# --- 3D trail ---------------------------------------------------------------------------
	t0 = Time.get_ticks_usec()
	var trail: Node = load(scene_path).instantiate()
	trail.travel_camera = CameraRig.Mode.MICRO if skip_drive else CameraRig.Mode.MACRO
	root.add_child(trail)
	current_scene = trail
	for i in 3000:
		await process_frame
		if trail.terrain != null and trail.is_processing() and trail.travel != null:
			break
	_loads["trail_build_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	var world_vp: SubViewport = trail.view.viewport
	trail.travel.paused = true
	trail.hud._close_panel()
	trail.camera_rig.set_mode(CameraRig.Mode.MICRO, true)
	await _wait(20)
	await _measure("trail Micro parked", world_vp)
	trail.camera_rig.set_mode(CameraRig.Mode.CABIN, true)
	await _wait(20)
	if not skip_drive:
		await _measure("trail Cabin parked", world_vp)
	var gs := root.get_node("GameState")
	var edge = trail.trail_map.edges_from(gs.current_landmark_id)[0]
	if skip_drive:
		# scrub the rover along the trail instead of driving it (Micro only)
		trail.camera_rig.set_mode(CameraRig.Mode.MICRO, true)
		await _measure("trail Micro scrub", world_vp, Callable(), func(i: int):
			trail._on_progressed(edge, edge.distance_km * float(i) / SCRUB_FRAMES))
	else:
		trail.travel.paused = false
		t0 = Time.get_ticks_usec()
		trail._drive(edge)
		_loads["drive_start_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
		trail.camera_rig.set_mode(CameraRig.Mode.MICRO, true)
		await _measure("trail Micro driving", world_vp)
		trail.camera_rig.set_mode(CameraRig.Mode.MACRO, true)
		await _wait(10)
		await _measure("trail Macro driving", world_vp)

	_report()
	quit()


## Samples frames for [member _seconds], or, with [param done], until it returns true (at most
## 30 s). Time-based so a fast PC measures the same moments as a slow one: a fly-in is measured
## to its end, including the stage change. [param step] runs before each frame (frame index) and
## then the stage lasts SCRUB_FRAMES frames.
func _measure(name: String, sub_vp: SubViewport, done := Callable(), step := Callable()) -> void:
	if sub_vp != null:
		RenderingServer.viewport_set_measure_render_time(sub_vp.get_viewport_rid(), true)
	var frame_ms := PackedFloat32Array()
	var cpu_ms := PackedFloat32Array()
	var rcpu_ms := PackedFloat32Array()
	var gpu_ms := PackedFloat32Array()
	var draws := 0
	var objects := 0
	var prims := 0
	_last_usec = Time.get_ticks_usec()
	var start := Time.get_ticks_usec()
	var limit := (30.0 if done.is_valid() else _seconds) * 1000000.0
	var i := 0
	while true:
		if step.is_valid():
			step.call(i)
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append((now - _last_usec) / 1000.0)
		_last_usec = now
		cpu_ms.append(_process_ms)
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		var rcpu := RenderingServer.get_frame_setup_time_cpu() \
			+ RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		if sub_vp != null:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(sub_vp.get_viewport_rid())
			rcpu += RenderingServer.viewport_get_measured_render_time_cpu(sub_vp.get_viewport_rid())
		gpu_ms.append(gpu)
		rcpu_ms.append(rcpu)
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects = maxi(objects, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		i += 1
		if step.is_valid():
			if i >= SCRUB_FRAMES:
				break
		elif done.is_valid():
			if i >= 10 and done.call():
				break
		if Time.get_ticks_usec() - start > limit:
			break
	_results.append({
		"stage": name, "frames": frame_ms.size(),
		"frame": _stats(frame_ms), "script": _stats(cpu_ms), "rcpu": _stats(rcpu_ms), "gpu": _stats(gpu_ms),
		"draws": draws, "objects": objects, "primitives": prims,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
	})


func _stats(values: PackedFloat32Array) -> Array:
	if values.is_empty():
		return [0, 0, 0]
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for v in values:
		total += v
	return [snappedf(total / values.size(), 0.01),
		snappedf(sorted[int(sorted.size() * 0.95) - (1 if sorted.size() > 1 else 0)], 0.01),
		snappedf(sorted[-1], 0.01)]


func _find_subviewport(node: Node) -> SubViewport:
	for child in node.find_children("*", "SubViewport", true, false):
		return child
	return null


func _report() -> void:
	var info := {
		"godot": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(),
		"window": DisplayServer.window_get_size(),
		"seed": _env("SEED", "aurora"),
	}
	print("\n== perf_probe  %s | %s %s | %s" % [info.godot, info.renderer, info.driver, info.gpu])
	print("   loads: ", _loads)
	print("   %s" % STAGES_NOTE)
	print("%-22s %-18s %-18s %-18s %-18s %6s %6s %8s %6s" % ["stage", "frame", "script", "rcpu", "gpu", "draws", "objs", "prims", "nodes"])
	for r in _results:
		print("%-22s %-18s %-18s %-18s %-18s %6d %6d %8d %6d" % [r.stage, _fmt(r.frame), _fmt(r.script), _fmt(r.rcpu), _fmt(r.gpu),
			r.draws, r.objects, r.primitives, r.nodes])
	var out := _env("OUT", "res://.perf/perf_%s.json" % info.driver)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"info": info, "loads": _loads, "stages": _results}, "  "))
		print("wrote ", ProjectSettings.globalize_path(out))


func _fmt(s: Array) -> String:
	return "%.1f / %.1f / %.1f" % s
