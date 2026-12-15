@tool
class_name CodexStats
extends CodexBlock
## A row of big-number tiles ("2,398" over "checks").

@export var values := PackedStringArray()
@export var labels := PackedStringArray()


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if values.is_empty():
		problems.append("no stats")
	if values.size() != labels.size():
		problems.append("%d values but %d labels" % [values.size(), labels.size()])
	return problems
