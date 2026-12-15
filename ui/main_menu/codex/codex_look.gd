@tool
class_name CodexLook
extends Resource
## Colours and spacing shared by every codex view. Edit codex_look.tres in the Inspector to
## restyle the whole codex. Defaults follow the hologram cyan of the control room and
## ArtPalette accents.

@export_group("Text")
@export var text_color := Color(0.75, 0.95, 1.0)
@export var dim_color := Color(0.45, 0.7, 0.85)
@export var heading_color := Color("ffc56b")  ## ArtPalette.LAMP
@export var number_color := Color("9df5c4")  ## ArtPalette.MINT

@export_group("Lines and fills")
@export var line_color := Color(0.45, 0.85, 1.0, 0.85)
@export var fill_color := Color(0.1, 0.35, 0.55, 0.25)
@export var row_alt_color := Color(0.1, 0.35, 0.55, 0.12)
@export var header_fill_color := Color(0.2, 0.55, 0.8, 0.35)
@export var marker_color := Color("f08a3c")  ## ArtPalette.SIGNAL

@export_group("Bar colours")
@export var bar_colors := {
	"cyan": Color("59b4d9"),
	"mint": Color("2fd18a"),
	"lamp": Color("ffc56b"),
	"signal": Color("f08a3c"),
	"frost": Color("9cbde0"),
}

@export_group("Spacing")
## Vertical gap between blocks on a page, in pixels.
@export var block_gap := 10
## Height of one bar in a CodexBars chart.
@export var bar_height := 7
## Row pitch of a CodexBars chart.
@export var bar_pitch := 11
## Gap between boxes in a CodexFlow diagram (the arrow is drawn in it).
@export var flow_gap := 14
## Widest a CodexFlow box may grow before its detail text wraps.
@export var flow_box_max := 128


func bar_color(name: String) -> Color:
	return bar_colors.get(name, bar_colors["cyan"])
