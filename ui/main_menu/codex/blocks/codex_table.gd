@tool
class_name CodexTable
extends CodexBlock
## A table. Each row is one string with cells split by "|", e.g. "Galley | food | 56".

## Column titles. The row cell count must match.
@export var columns := PackedStringArray()
## One string per row, cells separated by "|".
@export var rows := PackedStringArray()


func cells(row: int) -> PackedStringArray:
	var out := PackedStringArray()
	for c in rows[row].split("|"):
		out.append(c.strip_edges())
	return out


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if columns.is_empty():
		problems.append("table has no columns")
	for r in rows.size():
		if cells(r).size() != columns.size():
			problems.append("row %d has %d cells, expected %d" % [r, cells(r).size(), columns.size()])
	return problems
