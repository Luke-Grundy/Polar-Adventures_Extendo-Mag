@tool
class_name CodexText
extends CodexBlock
## A paragraph. Lines starting with "- " become bullet points.

@export_multiline var text := ""


func validate() -> PackedStringArray:
	return PackedStringArray() if not text.strip_edges().is_empty() else PackedStringArray(["empty text"])
