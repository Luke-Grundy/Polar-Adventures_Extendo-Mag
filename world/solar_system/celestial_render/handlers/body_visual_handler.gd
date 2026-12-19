class_name BodyVisualHandler
extends RefCounted
## How one kind of Body is drawn in the 3D celestial renderer (Planets team, #165). The
## renderer never checks Body types itself: VisualRegistry asks each handler can_handle() and
## the first yes draws it. A new kind of Body = a new handler registered, no renderer changes.
##
## Override make_canvas_visual() (the 2D pixel visual to draw) and, if needed, canvas_extent()
## and update_visual() (per-frame look, e.g. sun light). create_visual() wraps the 2D visual in
## a BodyVisualInstance (SubViewport + Sprite3D billboard).

## Shown in the bench and docs.
var handler_name := "Body"


func can_handle(_body: Body) -> bool:
	return false


## Builds the 3D visual for [param body]. [param renderer] gives shared info (system_seed).
func create_visual(body: Body, renderer: Node) -> BodyVisualInstance:
	var inst := BodyVisualInstance.new()
	inst.build(body, self, make_canvas_visual(body, renderer), canvas_extent(body))
	return inst


## The 2D pixel visual (must have set_diameter(px)). Override.
func make_canvas_visual(body: Body, _renderer: Node) -> Node2D:
	var v := BodyVisual.new()
	v.setup(body)
	return v


## Canvas side / body diameter: room for rings, atmosphere, corona.
func canvas_extent(_body: Body) -> float:
	return 1.25


## Per-frame look (light, eclipse). Positions and sizes are already set by the renderer.
func update_visual(_inst: BodyVisualInstance, _frame: RenderFrame) -> void:
	pass


func release_visual(inst: BodyVisualInstance) -> void:
	if is_instance_valid(inst):
		inst.queue_free()
