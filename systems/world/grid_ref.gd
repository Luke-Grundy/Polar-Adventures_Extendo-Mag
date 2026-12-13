@tool
class_name GridRef
extends RefCounted
## Square-grid coordinates for placing and naming locations (columns A, B, C... rows 1, 2, 3...).
## The trail map uses 40 px cells on its 640x400 map, a 16 x 10 grid.

const CELL := 40.0


static func cell_of(map_pos: Vector2, cell := CELL) -> Vector2i:
	return Vector2i(floori(map_pos.x / cell), floori(map_pos.y / cell))


static func label(map_pos: Vector2, cell := CELL) -> String:
	var c := cell_of(map_pos, cell)
	return column_name(c.x) + str(c.y + 1)


static func column_name(index: int) -> String:
	var name := ""
	var i := index
	while true:
		name = String.chr(65 + i % 26) + name
		@warning_ignore("integer_division")
		i = i / 26 - 1
		if i < 0:
			break
	return name
