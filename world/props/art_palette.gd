@tool
class_name ArtPalette
extends RefCounted
## Art & Design master palette v1 (docs/design/style_guide.md). Use these instead of ad-hoc hex
## values so every prop, UI element and terrain ramp stays on the same 33 colours.

# Night / shadow ramp
const VOID := Color("0b1026")
const ABYSS := Color("141d3f")
const STORM := Color("1d2b53")
const DUSK := Color("2b3f73")
const SLATE := Color("3d5a99")
# Snow
const GLACIER := Color("4a6fa5")
const FROST := Color("6c93c4")
const POWDER := Color("9cbde0")
const RIME := Color("c9def0")
const WHITE := Color("ebf3fa")
const LIGHT := Color("ebe1d2")
# Ice / water
const TRENCH := Color("1a4a72")
const BERG := Color("2e86ab")
const MELT := Color("59b4d9")
const GLINT := Color("a3e1f0")
# Concrete
const CHAR := Color("2c303b")
const BASALT := Color("474d5b")
const CEMENT := Color("6b7180")
const ASH := Color("9499a3")
const BONE := Color("c3c1ba")
# Rock
const COAL := Color("262230")
const SHALE := Color("433a4a")
const FLINT := Color("6a5e6b")
# Warm accents: people, lights, danger only
const EMBER := Color("c4472f")
const SIGNAL := Color("f08a3c")
const LAMP := Color("ffc56b")
const GLOW := Color("ffe9b0")
# Aurora
const DEEPGREEN := Color("147a63")
const AURORA := Color("2fd18a")
const MINT := Color("9df5c4")
# Rover livery
const ROVER_NAVY := Color("235f80")
const ROVER := Color("3d9cc4")
const ROVER_SKY := Color("8fd0e8")

## Supply crate colours, keyed like data/supplies.
const CRATES := {
	&"food": LAMP,
	&"water": ROVER,
	&"fuel": EMBER,
	&"oxygen": WHITE,
	&"equipment": CEMENT,
}

## All 33 colours in ramp order (for palette-snap shaders and tools).
const ALL: Array[Color] = [
	VOID, ABYSS, STORM, DUSK, SLATE,
	GLACIER, FROST, POWDER, RIME, WHITE, LIGHT,
	TRENCH, BERG, MELT, GLINT,
	CHAR, BASALT, CEMENT, ASH, BONE,
	COAL, SHALE, FLINT,
	EMBER, SIGNAL, LAMP, GLOW,
	DEEPGREEN, AURORA, MINT,
	ROVER_NAVY, ROVER, ROVER_SKY,
]
