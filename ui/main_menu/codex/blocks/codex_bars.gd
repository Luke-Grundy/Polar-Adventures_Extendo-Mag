@tool
class_name CodexBars
extends CodexBlock
## A horizontal bar chart: one bar per label, values on a shared scale.

@export var labels := PackedStringArray()
@export var values := PackedFloat32Array()
## Unit printed after each value (e.g. " ms", " m", "%").
@export var unit := ""
## Scale end. 0 = the largest value.
@export var max_value := 0.0
## Optional marker line (a budget or target). 0 = none.
@export var marker := 0.0
@export var marker_label := ""
## Palette colour name for the bars: cyan, mint, lamp, signal, frost.
@export_enum("cyan", "mint", "lamp", "signal", "frost") var color := "cyan"


func scale_end() -> float:
	var top := max_value
	if top <= 0.0:
		for v in values:
			top = maxf(top, v)
		top = maxf(top, marker)
	return maxf(top, 0.0001)


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if labels.is_empty():
		problems.append("chart has no bars")
	if labels.size() != values.size():
		problems.append("%d labels but %d values" % [labels.size(), values.size()])
	return problems
