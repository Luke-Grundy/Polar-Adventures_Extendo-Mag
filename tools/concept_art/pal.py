"""Polar Adventures arctic master palette (v1, Art & Design)."""

def h(x):
    x = x.lstrip('#')
    return tuple(int(x[i:i + 2], 16) for i in (0, 2, 4))

# name: (hex, ramp, use)
PALETTE = [
    # Night sky / storm ramp (shadows live here, never pure black)
    ("void", "#0b1026", "night", "deepest shadow, night sky top; outline darkest"),
    ("abyss", "#141d3f", "night", "night sky, window glass, deep crevasse"),
    ("storm", "#1d2b53", "night", "carried-over UI background; dusk sky; shadow on snow at night"),
    ("dusk", "#2b3f73", "night", "far mountains at night, shadow side of ice"),
    ("slate", "#3d5a99", "night", "sky mid band, distant ridges"),
    # Snow and ice ramp (cool)
    ("glacier", "#4a6fa5", "snow", "deep snow shadow, ice cliff shade"),
    ("frost", "#6c93c4", "snow", "snow shadow side, sky low band"),
    ("powder", "#9cbde0", "snow", "snow midtone"),
    ("rime", "#c9def0", "snow", "snow lit face"),
    ("white", "#ebf3fa", "snow", "snow highlight, snow caps on top faces"),
    ("light", "#ebe1d2", "snow", "carried-over UI text; low warm sunlight on snow"),
    # Deep ice / water
    ("trench", "#1a4a72", "ice", "open water, deep ice"),
    ("berg", "#2e86ab", "ice", "glacial ice body"),
    ("melt", "#59b4d9", "ice", "lake ice, ice highlights"),
    ("glint", "#a3e1f0", "ice", "specular on ice and glass"),
    # Brutalist concrete (cool grey, slight blue)
    ("char", "#2c303b", "concrete", "concrete deep shadow, gaps under cantilevers"),
    ("basalt", "#474d5b", "concrete", "concrete shadow face"),
    ("cement", "#6b7180", "concrete", "concrete mid face"),
    ("ash", "#9499a3", "concrete", "concrete lit face"),
    ("bone", "#c3c1ba", "concrete", "concrete highlight, panel seams in light"),
    # Rock
    ("coal", "#262230", "rock", "rock shadow"),
    ("shale", "#433a4a", "rock", "rock mid"),
    ("flint", "#6a5e6b", "rock", "rock lit"),
    # Warm accents (the only warm saturated colours: life and danger)
    ("ember", "#c4472f", "accent", "beacon tips, danger markers, station livery"),
    ("signal", "#f08a3c", "accent", "crew parka, flags, marker poles"),
    ("lamp", "#ffc56b", "accent", "interior window light"),
    ("glow", "#ffe9b0", "accent", "lamp core, sun disc"),
    # Aurora
    ("deepgreen", "#147a63", "aurora", "aurora base"),
    ("aurora", "#2fd18a", "aurora", "aurora body"),
    ("mint", "#9df5c4", "aurora", "aurora core"),
    # Rover livery (from the 8-wheel truck ref)
    ("rovernavy", "#235f80", "rover", "rover shadow"),
    ("rover", "#3d9cc4", "rover", "rover body"),
    ("roversky", "#8fd0e8", "rover", "rover highlight"),
]

P = {n: h(x) for n, x, _, _ in PALETTE}
