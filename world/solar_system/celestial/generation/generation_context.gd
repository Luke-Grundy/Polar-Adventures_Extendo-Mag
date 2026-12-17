class_name GenerationContext
extends RefCounted
## What a generator needs to know while making one body (Planets team): its own seeded random
## numbers, where it is in the tree, the limits and the shared budget. BodyGenerator makes a new
## context for every body with descend(); generators never keep state of their own.

## Shared between every context of one generate_root() call.
class Budget extends RefCounted:
	## Bodies that may still be made.
	var remaining: int = 0
	## Notes about things the limits cut (for tests and debugging).
	var notes: PackedStringArray = PackedStringArray()

## Seeded from the body's own seed: same seed, same rolls.
var rng: RandomNumberGenerator
var body_seed: int = 0
## Depth of the body being made (root = 0).
var depth: int = 0
var max_depth: int = 6
var max_children: int = 32
## The body that will own this one (null for a root).
var parent: Body
var budget: Budget
## Extra inputs for special generators, e.g. {"landable": PlanetInfo} for the home system.
var options: Dictionary = {}


static func for_root(root_seed: int, p_max_depth: int, p_max_children: int, max_total: int,
		p_options: Dictionary = {}) -> GenerationContext:
	var ctx := GenerationContext.new()
	ctx.body_seed = root_seed
	ctx.rng = RandomNumberGenerator.new()
	ctx.rng.seed = root_seed
	ctx.max_depth = p_max_depth
	ctx.max_children = p_max_children
	ctx.budget = Budget.new()
	ctx.budget.remaining = max_total
	ctx.options = p_options
	return ctx


## Context for a child of [param p_parent] with its own seed, one level deeper.
func descend(p_parent: Body, child_seed: int) -> GenerationContext:
	var ctx := GenerationContext.new()
	ctx.body_seed = child_seed
	ctx.rng = RandomNumberGenerator.new()
	ctx.rng.seed = child_seed
	ctx.depth = depth + 1
	ctx.max_depth = max_depth
	ctx.max_children = max_children
	ctx.parent = p_parent
	ctx.budget = budget
	ctx.options = options
	return ctx
