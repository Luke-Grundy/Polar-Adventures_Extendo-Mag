class_name BodyVisualInstance
extends Node3D
## One Body drawn in the 3D celestial scene (Planets team, #165): the existing 2D pixel visual
## (PlanetSprite, StarSprite or BodyVisual) drawn into its own small SubViewport, shown on a
## Sprite3D billboard at the Body's 3D spot.
##
## Pixel density: the Sprite3D's pixel_size is set every frame so one texel covers exactly one
## screen pixel at the body's depth (pixel_size = depth / focal), and the 2D visual is redrawn
## at its true size (set_diameter(px), px = focal * units / depth). Nothing is ever scaled, so
## planets keep the wall screen's 1:1 pixels however near or far they are. The billboard's
## centre is snapped so texel edges land on screen pixel edges (no shimmer as it moves).
##
## Tree:
##   BodyVisualInstance (this, named after the Body id)
##     Canvas  (SubViewport: transparent, 2D only, sized to the visual)
##       <visual> (PlanetSprite / StarSprite / BodyVisual, centred)
##     Sprite  (Sprite3D showing Canvas)

var body: Body
var handler: BodyVisualHandler
## The 2D visual inside Canvas (has set_diameter(px)).
var visual: Node2D
## Canvas size compared with the body's diameter (room for rings, atmosphere, corona).
var extent := 1.25
## Current drawn diameter (px) and canvas side (px).
var diameter_px := 0
var canvas_px := 0
## Where the body is this frame: screen position (px, snapped) and depth along the view.
var screen_pos := Vector2.ZERO
var depth := 0.0

var canvas: SubViewport
var sprite: Sprite3D


func build(p_body: Body, p_handler: BodyVisualHandler, p_visual: Node2D, p_extent: float) -> void:
	body = p_body
	handler = p_handler
	visual = p_visual
	extent = p_extent
	name = String(body.id).replace("/", "_")
	canvas = SubViewport.new()
	canvas.name = "Canvas"
	canvas.transparent_bg = true
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	canvas.size = Vector2i(4, 4)
	add_child(canvas)
	visual.name = "Visual"
	canvas.add_child(visual)
	sprite = Sprite3D.new()
	sprite.name = "Sprite"
	sprite.texture = canvas.get_texture()
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.double_sided = true
	# opaque texels write depth (planets hide the orbit lines behind them); soft edges blend
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	add_child(sprite)


## Redraw at [param px] screen pixels across (whole pixels, never scaled).
func set_diameter_px(px: int) -> void:
	px = maxi(1, px)
	if px == diameter_px:
		return
	diameter_px = px
	if visual.has_method("set_diameter"):
		visual.set_diameter(px)
	# same parity as the body so its centre sits on the same half/whole pixel as the canvas's
	var margin := ceili(px * (extent - 1.0) * 0.5) + 1
	canvas_px = px + margin * 2
	canvas.size = Vector2i(canvas_px, canvas_px)
	visual.position = Vector2(canvas_px, canvas_px) * 0.5


## One texel = one screen pixel at this body's depth: [param units_per_px] = depth / focal.
func set_texel_size(units_per_px: float) -> void:
	sprite.pixel_size = maxf(0.00001, units_per_px)


## How the sprite turns (RenderContext.Billboard). The renderer turns this node for the
## modes that are not Sprite3D's own camera billboard.
func set_billboard(mode: RenderContext.Billboard) -> void:
	basis = Basis()
	match mode:
		RenderContext.Billboard.CAMERA_FACING:
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_:
			sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			sprite.rotation = Vector3.ZERO
