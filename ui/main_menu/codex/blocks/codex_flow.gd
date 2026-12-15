@tool
class_name CodexFlow
extends CodexBlock
## A diagram of boxes joined by arrows, laid out left to right and wrapping onto new rows.
## Each step is "Title" or "Title: detail" (the detail prints under the title, smaller).

@export var steps := PackedStringArray()
## Draw a return arrow from the last box back to the box at this index. -1 = no loop.
@export var loop_to := -1
## Label on the loop arrow (e.g. "next stop").
@export var loop_label := ""


func title_of(i: int) -> String:
	return steps[i].get_slice(":", 0).strip_edges()


func detail_of(i: int) -> String:
	var at := steps[i].find(":")
	return steps[i].substr(at + 1).strip_edges() if at >= 0 else ""


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if steps.size() < 2:
		problems.append("flow needs at least 2 steps")
	if loop_to >= steps.size():
		problems.append("loop_to %d is past the last step" % loop_to)
	return problems
