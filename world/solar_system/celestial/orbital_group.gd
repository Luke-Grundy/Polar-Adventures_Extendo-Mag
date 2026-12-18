class_name OrbitalGroup
extends Resource
## Bodies that orbit one shared point (Planets team), e.g. the two stars of a binary circling
## their barycentre. Lives on the parent Body's [member Body.orbital_groups]; it does not change
## who owns whom (the stars are still plain children of their star system).
##
## A member's Orbit has [member Orbit.around] = this group's [member id] and is measured from the
## barycentre. Other children can circle the barycentre too (a planet round both stars of a
## binary): they also set around = this id but are not listed as members.
##
## The barycentre is a point, not a Body: it has no size, type or children.

## Unique among the parent's groups, e.g. &"binary".
@export var id: StringName
## Ids of the parent's children that make up the group (the stars of a binary).
@export var member_ids: Array[StringName] = []
## How the barycentre itself moves round the parent's centre. null = it stays at the centre.
@export var barycentre_orbit: Orbit
