class_name BodyValidator
extends RefCounted
## Checks a Body tree before it is used (Planets team). BodyGenerator runs it at the end of
## every generate_root(); hand-made trees (tests, authored .tres) can call it directly.
## Returns plain-English problems; empty = valid.
##
## Checks: every body has a type and a unique id; the root's type may be a root; each child is
## allowed by its parent's type; physical bodies have a diameter in their type's range,
## organizational ones have none; orbits are valid and every Orbit.around / group member names
## something that exists; the tree is no deeper than [param max_depth].


static func validate(root: Body, is_root: bool = true, max_depth: int = -1) -> PackedStringArray:
	var out := PackedStringArray()
	if root == null:
		out.append("no body")
		return out
	if is_root and (root.type == null or not root.type.can_be_root):
		out.append("%s: type %s cannot be a root" % [root.id, root.type.type_id if root.type else &"none"])
	var seen := {}
	_check(root, 0, max_depth, seen, out)
	return out


static func _check(body: Body, depth: int, max_depth: int, seen: Dictionary, out: PackedStringArray) -> void:
	var tag := String(body.id)
	if body.id == &"":
		out.append("a body has no id")
	elif seen.has(body.id):
		out.append("%s: id used twice" % tag)
	seen[body.id] = true
	if body.type == null:
		out.append("%s: no type" % tag)
		return
	if max_depth >= 0 and depth > max_depth:
		out.append("%s: deeper than %d" % [tag, max_depth])
	if body.type.is_physical() and not body.has_diameter():
		out.append("%s: physical body without a diameter" % tag)
	elif not body.type.diameter_in_range(body.diameter_km):
		out.append("%s: diameter %.0f km outside %s range" % [tag, body.diameter_km, body.type.type_id])
	if body.orbit:
		for p in body.orbit.validate():
			out.append("%s: orbit %s" % [tag, p])
	var child_ids := {}
	for c in body.children:
		if c == null:
			out.append("%s: empty child slot" % tag)
			continue
		child_ids[c.id] = true
		if c.type and not body.type.allows_child(c.type):
			out.append("%s: %s may not hold %s" % [tag, body.type.type_id, c.type.type_id])
		if c.orbit and c.orbit.around != &"" and body.find_group(c.orbit.around) == null:
			out.append("%s: orbits unknown group %s" % [c.id, c.orbit.around])
	for g in body.orbital_groups:
		for m in g.member_ids:
			if not child_ids.has(m):
				out.append("%s: group %s lists %s, not a child" % [tag, g.id, m])
	for c in body.children:
		if c:
			_check(c, depth + 1, max_depth, seen, out)
