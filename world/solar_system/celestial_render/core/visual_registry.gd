class_name VisualRegistry
extends RefCounted
## Picks the BodyVisualHandler for each Body (Planets team, #165). Handlers are asked in order;
## the first whose can_handle() says yes draws the body. register() puts a handler in front,
## so a new kind of Body is one handler class and one register() call.

var handlers: Array[BodyVisualHandler] = []


## The standard set: star, moon, planet, then the catch-all marker.
static func default_registry() -> VisualRegistry:
	var r := VisualRegistry.new()
	r.handlers = [StarVisualHandler.new(), MoonVisualHandler.new(), PlanetVisualHandler.new(),
			MarkerVisualHandler.new()]
	return r


## Adds [param handler] ahead of the others (it wins ties).
func register(handler: BodyVisualHandler) -> void:
	handlers.push_front(handler)


func handler_for(body: Body) -> BodyVisualHandler:
	for h in handlers:
		if h.can_handle(body):
			return h
	return null
