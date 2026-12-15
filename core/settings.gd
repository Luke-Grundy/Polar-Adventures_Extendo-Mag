extends Node
## Player settings (autoload "Settings"), saved to user://settings.cfg so they survive restarts.
##
## Every setting has a key, a default and the config section it is saved under (see SETTINGS).
## Read one with Settings.get_value(&"micro_zoom"); change one with Settings.set_value(), which
## saves the file, applies it (window, vsync, debug overlay...) and emits `changed`.
## The settings screen (ui/main_menu/settings/) is just a view over this node.
##
## Other scripts should reach it with get_node_or_null("/root/Settings") when they may run
## without autoloads (tests, -s scripts, editor previews).

## Emitted after a setting changes (key = the setting's name, e.g. &"window_mode").
signal changed(key: StringName)

const PATH := "user://settings.cfg"

enum WindowMode { WINDOWED, FULLSCREEN }
enum SeedMode { RANDOM, LOCKED }
## Sun lens flare on the wall screen: SEED = each solar system's seed picks the shape,
## PICK = always the shape in sun_flare_shape.
enum FlareMode { SEED, PICK }
## Wall screen star sky: SEED = each solar system's seed picks the Starfield style,
## PICK = always the style in starfield_style.
enum StarfieldMode { SEED, PICK }
## How planets in space are lit: SUN = from the real sun direction in 3D (phases, backlit night
## sides), CLASSIC = the old Pixel Planets look, always lit side-on towards the sun on screen.
enum PlanetLightMode { SUN, CLASSIC }

## key -> [config section, default]. Add a setting here and it is saved and loaded for free.
const SETTINGS := {
	# --- display ---
	&"window_mode": ["display", WindowMode.WINDOWED],
	## Whole-number window scale of the 640x480 base size (2 = 1280x960, the old default).
	&"window_scale": ["display", 2],
	&"vsync": ["display", true],
	## Frame cap; 0 = no cap.
	&"max_fps": ["display", 0],
	&"sun_flare_mode": ["display", FlareMode.SEED],
	## The picked flare shape (OrbitView.FlareShape value: 0 = the old streak, 1-9 = presets).
	&"sun_flare_shape": ["display", 1],
	## The original Pixel Planets sun effects (StarSprite.set_effects); off = today's sun.
	&"sun_sunspots": ["display", false],
	&"sun_blobs": ["display", false],
	&"sun_storms": ["display", false],
	&"starfield_mode": ["display", StarfieldMode.SEED],
	## The picked star sky (Starfield.Style value: 0 = Nebula drift ... see starfield/ presets).
	&"starfield_style": ["display", 0],
	&"planet_light_mode": ["display", PlanetLightMode.SUN],
	## Rim light through a backlit planet's edge, and the sun's corona round it in an eclipse.
	&"planet_rim_light": ["display", true],
	## Settings > Visuals sliders: VisualTuning tuner id -> value. Only moved sliders are saved.
	&"visual_tuning": ["visuals", {}],
	# --- gameplay ---
	## Camera while the rover drives: 0 = Micro (close iso), 1 = Macro (wide). CameraRig.Mode values.
	&"travel_camera": ["gameplay", 1],
	## Micro camera zoom step while driving (1 = 48 px per metre, 2 = 24 px per metre...).
	## Feeds TrailWorld3D.drive_zoom; stops always show at zoom 1.
	&"micro_zoom": ["gameplay", 2],
	## How fast panel text types out, in characters per second; 0 = all at once.
	&"text_speed": ["gameplay", 0],
	# --- world seed ---
	&"seed_mode": ["seed", SeedMode.RANDOM],
	## The seed every Play uses while seed_mode is LOCKED: a number or any word.
	&"locked_seed": ["seed", ""],
	# --- debug ---
	## The F3 debug overlay (fps, location, supplies) on from launch.
	&"debug_overlay": ["debug", false],
}

## Settings that start from their default every launch (Luke: always open windowed at
## 1280x960; Settings can switch for the session). They are still saved, just not loaded.
const SESSION_ONLY: Array[StringName] = [&"window_mode", &"window_scale"]

## Window scales offered on the settings screen.
const WINDOW_SCALES := [1, 2, 3, 4]
## Frame caps offered on the settings screen (0 = no cap).
const FPS_CAPS := [0, 30, 60, 120, 144]
## Text speeds offered on the settings screen: label -> characters per second (0 = instant).
const TEXT_SPEEDS := {"Instant": 0, "Fast": 120, "Normal": 60, "Slow": 30}
## Base size of the game (project.godot viewport), scaled by window_scale.
const BASE_SIZE := Vector2i(640, 480)

var _values := {}


func _ready() -> void:
	load_settings()
	# window and overlay apply a frame later, once the window and the Debug autoload exist
	apply_all.call_deferred()


## Current value of a setting (its default when never set).
func get_value(key: StringName) -> Variant:
	if _values.has(key):
		return _values[key]
	return SETTINGS[key][1] if SETTINGS.has(key) else null


## Changes a setting, saves the file, applies it and tells listeners.
func set_value(key: StringName, value: Variant) -> void:
	if not SETTINGS.has(key):
		push_warning("Settings: unknown setting " + key)
		return
	if _values.get(key) == value:
		return
	_values[key] = value
	save_settings()
	_apply(key)
	changed.emit(key)


## Sets one Settings > Visuals slider (VisualTuning tuner id); null puts it back to the
## feature's own value. Saved and applied live like any setting.
func set_tuning(id: String, value: Variant) -> void:
	var tuning: Dictionary = get_value(&"visual_tuning").duplicate()
	if value == null:
		tuning.erase(id)
	else:
		tuning[id] = value
	set_value(&"visual_tuning", tuning)


## Puts every setting back to its default (saved and applied).
func reset_to_defaults() -> void:
	for key in SETTINGS:
		_values[key] = SETTINGS[key][1]
	save_settings()
	apply_all()
	for key in SETTINGS:
		changed.emit(key)


func load_settings() -> void:
	_values.clear()
	for key in SETTINGS:
		_values[key] = SETTINGS[key][1]
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in SETTINGS:
		if key in SESSION_ONLY:
			continue
		var section: String = SETTINGS[key][0]
		var value = cfg.get_value(section, key, SETTINGS[key][1])
		# a hand-edited file with the wrong type falls back to the default
		if typeof(value) == typeof(SETTINGS[key][1]):
			_values[key] = value


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in SETTINGS:
		cfg.set_value(SETTINGS[key][0], key, _values[key])
	cfg.save(PATH)


func apply_all() -> void:
	for key in SETTINGS:
		_apply(key)


## Called by the main menu's Play: picks the world seed the run will use.
## RANDOM rolls a new world; LOCKED replays the typed seed (if one is set).
func prepare_run_seed() -> void:
	var locked: String = get_value(&"locked_seed")
	if get_value(&"seed_mode") == SeedMode.LOCKED and locked.strip_edges() != "":
		WorldSeed.set_seed_text(locked)
	else:
		WorldSeed.reroll()


# --- applying -------------------------------------------------------------------------------

func _apply(key: StringName) -> void:
	match key:
		&"window_mode", &"window_scale":
			_apply_window()
		&"vsync":
			if _has_window():
				DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if get_value(&"vsync") else DisplayServer.VSYNC_DISABLED)
		&"max_fps":
			Engine.max_fps = get_value(&"max_fps")
		&"debug_overlay":
			var debug := get_node_or_null("/root/Debug")
			if debug and debug.has_method("set_enabled"):
				# --debug-mode on the command line still wins
				debug.set_enabled(get_value(&"debug_overlay") or debug.from_command_line)
		&"visual_tuning":
			VisualTuning.apply_all()
		# gameplay and seed settings are read when a run starts (trail world, main menu Play)


func _apply_window() -> void:
	if not _has_window():
		return
	if get_value(&"window_mode") == WindowMode.FULLSCREEN:
		# borderless fullscreen; integer stretch keeps pixels whole and adds black bars
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var size := BASE_SIZE * int(get_value(&"window_scale"))
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


## False in headless runs (tests, CI), where window calls would only print errors.
func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"
