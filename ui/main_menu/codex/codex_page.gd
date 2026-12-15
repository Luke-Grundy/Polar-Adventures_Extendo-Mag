@tool
class_name CodexPage
extends Resource
## One page of the in-game Systems codex: a game system described with tables, charts and
## diagrams instead of prose. Add a page by saving a new CodexPage .tres in data/codex/;
## CodexScreen lists every page in that folder, no code change needed.

## Short unique id, also the file name (e.g. world_seed).
@export var id: StringName
## Page title, shown in the list and as the page heading.
@export var title := ""
## Sidebar group the page sits under (World, Trail, Rover, Rendering, Art, Story, Tools...).
@export var category := "General"
## Position inside its category: lower comes first.
@export var order := 0
## Team that owns the system (see the team table in docs/CONTEXT.md).
@export var team := ""
## When the content was last checked against the game (e.g. 2026-12-15, or a tag).
@export var updated := ""
## One or two lines: what the system is for.
@export_multiline var summary := ""
## The page body, drawn top to bottom. Mix CodexText, CodexTable, CodexBars, CodexFlow, CodexStats.
@export var blocks: Array[CodexBlock] = []
## Files a reader opens to change the system (res:// or repo paths).
@export var files := PackedStringArray()


## Problems that would draw a broken page. Empty = fine. run_checks calls this for every page.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("page has no id")
	if title.is_empty():
		problems.append("%s: no title" % id)
	for i in blocks.size():
		if blocks[i] == null:
			problems.append("%s: block %d is empty" % [id, i])
			continue
		for p in blocks[i].validate():
			problems.append("%s block %d: %s" % [id, i, p])
	return problems
