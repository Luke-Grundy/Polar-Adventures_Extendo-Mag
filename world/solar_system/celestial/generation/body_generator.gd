class_name BodyGenerator
extends RefCounted
## Builds a Body tree from a root Type and a seed (Planets team). It coordinates; the per-type
## work is done by each type's TypeGenerator (or the shared one).
##
##   var gen := BodyGenerator.new()
##   var system := gen.generate_root(load(".../star_system.tres"), seed)
##
## For every body: pick the generator -> generate() -> make_children() or the type's
## GenerationRules -> recurse -> after_children(). Each child is checked before it is added
## (parent type allows it, depth, children per body, total budget), so a rule set that would
## grow forever (galaxy -> black hole -> galaxy ...) just stops at the limits.
##
## Seeds: a child's seed = Seeds.derive(parent seed, "<type id>:<n>"), n counting children of
## that type. A subtree only depends on its own seed, so the same root seed always gives the
## same tree, and adding a rule for one type does not reshuffle the others.

## Defaults for the safety limits (generate_root arguments override them).
const DEFAULT_MAX_DEPTH := 6
const DEFAULT_MAX_CHILDREN := 32
const DEFAULT_MAX_TOTAL := 4000

## Used for types without their own generator.
var shared_generator := TypeGenerator.new()
## Problems found by the last generate_root() (empty = valid tree).
var last_problems := PackedStringArray()
## Notes about children the limits cut off in the last run.
var last_notes := PackedStringArray()


## Generates a whole tree. Returns null (and pushes an error) if [param type] may not be a root.
## [param options] go to the generators unchanged (e.g. {"landable": terra}).
func generate_root(type: BodyType, root_seed: int, max_depth: int = DEFAULT_MAX_DEPTH,
		max_children: int = DEFAULT_MAX_CHILDREN, max_total: int = DEFAULT_MAX_TOTAL,
		options: Dictionary = {}) -> Body:
	last_problems = PackedStringArray()
	if type == null or not type.can_be_root:
		push_warning("BodyGenerator: %s cannot be a root" % (type.type_id if type else &"null"))
		last_problems.append("type cannot be a root")
		return null
	var ctx := GenerationContext.for_root(root_seed, max_depth, max_children, max_total, options)
	ctx.budget.remaining -= 1
	var root := _make_body(type, ctx, 0, 1, &"")
	root.id = StringName(options.get("root_id", String(type.type_id)))
	_grow(root, ctx)
	last_notes = ctx.budget.notes
	last_problems = BodyValidator.validate(root, true, max_depth)
	return root


## Adds one child of [param type] to [param parent] and grows its subtree. Returns null when a
## limit or a compatibility rule says no. Generators call this from make_children().
## [param preset] (optional, takes the Body) runs after generate() to set fixed values, e.g. a
## planet copied from SolarSystemGen.
func add_child(parent: Body, type: BodyType, parent_ctx: GenerationContext, index: int = 0,
		count: int = 1, preset: Callable = Callable(), child_id: StringName = &"") -> Body:
	if not parent.type.allows_child(type):
		parent_ctx.budget.notes.append("%s may not hold %s" % [parent.type.type_id, type.type_id])
		return null
	if parent_ctx.depth + 1 > parent_ctx.max_depth:
		parent_ctx.budget.notes.append("depth limit under %s" % parent.id)
		return null
	if parent.children.size() >= parent_ctx.max_children:
		parent_ctx.budget.notes.append("child limit on %s" % parent.id)
		return null
	if parent_ctx.budget.remaining <= 0:
		parent_ctx.budget.notes.append("total body budget used up")
		return null
	parent_ctx.budget.remaining -= 1
	var n := parent.children_of_type(type.type_id).size()
	var child_seed := Seeds.derive(parent.body_seed, "%s:%d" % [type.type_id, n])
	var ctx := parent_ctx.descend(parent, child_seed)
	var child := _make_body(type, ctx, index, count, child_id)
	if child.id == &"":
		child.id = StringName("%s/%s%d" % [parent.id, type.type_id, n])
	if preset.is_valid():
		preset.call(child)
	parent.add_child_body(child)
	_grow(child, ctx)
	return child


func _make_body(type: BodyType, ctx: GenerationContext, index: int, count: int,
		body_id: StringName) -> Body:
	var body := Body.new()
	body.id = body_id
	body.type = type
	body.body_seed = ctx.body_seed
	generator_for(type).generate(body, ctx, index, count)
	return body


## Children (by the type's generator or its rules), then the generator's tidy-up.
func _grow(body: Body, ctx: GenerationContext) -> void:
	var gen := generator_for(body.type)
	if not gen.make_children(body, ctx, self):
		apply_rules(body, ctx)
	gen.after_children(body, ctx)


## Runs [param body]'s type rules. Public so a custom make_children() can add its own children
## first and then let the rules do the rest.
func apply_rules(body: Body, ctx: GenerationContext) -> void:
	var fired := {}
	for rule in body.type.generation_rules:
		if rule == null or not rule.applies_to(body, ctx.depth, fired):
			continue
		var n := rule.roll_count(ctx.rng)
		if n <= 0:
			continue
		if rule.exclusive_group != &"":
			fired[rule.exclusive_group] = true
		for i in n:
			if add_child(body, rule.child_type, ctx, i, n) == null:
				break


func generator_for(type: BodyType) -> TypeGenerator:
	return type.generator if type.generator else shared_generator
