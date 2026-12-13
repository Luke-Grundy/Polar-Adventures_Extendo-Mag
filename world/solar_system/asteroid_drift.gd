class_name AsteroidDrift
extends Node2D
## Asteroids that drift across the edges of the wall screen's space view (Planets team).
## Each one enters from off screen, crosses part of the view in a straight line while tumbling,
## and leaves again; a new one turns up every few seconds. They are Deep-Fold's Asteroid
## (pixel_planets/Asteroids), redrawn at their pixel size with set_pixels(), never scaled.
##
## Seeded: the world seed's "asteroids" stream decides sizes, paths, speeds, colours and timing,
## so the same seed always gives the same asteroids.
##
## OrbitView adds this as "Asteroids" and calls set_screen(); it draws above everything except
## the lens flare (asteroids are close to the camera, passing between us and the planets).

const ASTEROID_SCENE := "res://world/solar_system/pixel_planets/Asteroids/Asteroid.tscn"

## Most asteroids on screen at once.
@export var max_count := 3
## Seconds between new asteroids (random within this range).
@export var spawn_every := Vector2(3.0, 8.0)
## Size range on screen (px across).
@export var size_px := Vector2i(10, 22)
## Speed range across the screen (px per second).
@export var speed := Vector2(10.0, 24.0)
## Tumble speed range (turns per second).
@export var tumble := Vector2(0.03, 0.12)
## 0 = hidden, 1 = fully shown.
var strength := 1.0
## The star on screen, to light the rocks from its side (OrbitView keeps it current).
var star_position := Vector2(200, 150)

var _screen := Rect2(0, 0, 400, 300)
var _rng := RandomNumberGenerator.new()
var _next_spawn := 0.0
var _rocks: Array[Dictionary] = []   # {node, velocity, spin, turn}


func _ready() -> void:
	var tree := get_tree()
	var world_seed = tree.root.get_node_or_null("WorldSeed") if tree else null
	if world_seed:
		_rng = world_seed.rng("asteroids")
	else:
		_rng.seed = hash("asteroids")
	# start with one already on its way, so the view is never empty at first
	_spawn(true)
	_next_spawn = _rng.randf_range(spawn_every.x, spawn_every.y)


func set_screen(rect: Rect2) -> void:
	_screen = rect


func _process(delta: float) -> void:
	modulate.a = strength
	_next_spawn -= delta
	if _next_spawn <= 0.0:
		_next_spawn = _rng.randf_range(spawn_every.x, spawn_every.y)
		if _rocks.size() < max_count:
			_spawn(false)
	for i in range(_rocks.size() - 1, -1, -1):
		var r: Dictionary = _rocks[i]
		var node: Node2D = r.node
		node.position += (r.velocity as Vector2) * delta
		r.turn = float(r.turn) + float(r.spin) * delta
		var rock := node.get_child(0) as Control
		rock.set_custom_time(r.turn)
		# the holder moves smoothly; the rock inside snaps to whole screen pixels
		rock.position = (node.position - rock.size * 0.5).round() - node.position
		# lit from the star's side (Deep-Fold wants a point in UV space)
		rock.set_light(Vector2(0.5, 0.5) + (star_position - node.position).normalized() * 0.35)
		if not _screen.grow(40.0).has_point(node.position):
			node.queue_free()
			_rocks.remove_at(i)


## A new asteroid just outside one edge, heading across a corner or side of the screen.
func _spawn(already_inside: bool) -> void:
	var px := _rng.randi_range(size_px.x, size_px.y)
	var edge := _rng.randi_range(0, 3)
	var c := _screen.get_center()
	var half := _screen.size * 0.5 + Vector2(px, px)
	var along := _rng.randf_range(-0.9, 0.9)
	var start: Vector2
	match edge:
		0: start = c + Vector2(-half.x, along * half.y)    # left
		1: start = c + Vector2(half.x, along * half.y)     # right
		2: start = c + Vector2(along * half.x, -half.y)    # top
		_: start = c + Vector2(along * half.x, half.y)     # bottom
	# aim across the screen but off-centre, so they skim the edges rather than cross the middle
	var target := c + Vector2(_rng.randf_range(-1, 1) * half.x * 0.8, _rng.randf_range(-1, 1) * half.y * 0.8)
	var target_edge := (target - c) * 1.6 + c
	var velocity := (target_edge - start).normalized() * _rng.randf_range(speed.x, speed.y)
	if already_inside:
		start += velocity * _rng.randf_range(2.0, 6.0)

	var holder := Node2D.new()
	holder.name = "Asteroid%d" % _rng.randi_range(0, 9999)
	holder.position = start
	var rock: Control = (load(ASTEROID_SCENE) as PackedScene).instantiate()
	rock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(rock)
	rock.rng.seed = _rng.randi()
	rock.randomize_colors()
	rock.set_seed(_rng.randi())
	rock.set_pixels(px)
	rock.set_light(Vector2(0.3, 0.3))
	rock.override_time = true
	add_child(holder)
	_rocks.append({node = holder, velocity = velocity,
			spin = _rng.randf_range(tumble.x, tumble.y) * (1.0 if _rng.randf() < 0.5 else -1.0),
			turn = _rng.randf()})
