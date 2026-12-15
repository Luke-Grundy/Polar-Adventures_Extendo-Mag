@tool
class_name CodexBlock
extends Resource
## Base for one piece of a codex page. Each subclass is drawn by its view in
## ui/main_menu/codex/views/ (CodexBlockView.make picks it).

## Optional small heading above the block (Press Start 2P).
@export var heading := ""
## Optional one-line caption under the block.
@export var caption := ""


func validate() -> PackedStringArray:
	return PackedStringArray()
