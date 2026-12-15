"""The five Arctic locations from Art & Design's polar_trail design docs (issue #45).

    python build_locations.py -- --blend-dir source_art/locations --glb-dir assets/models/props
    (Blender 5.2 LTS: `blender -b -P build_locations.py -- ...`, or `pip install bpy==5.2.5`)

Builds one .blend + one .glb per location, named after the landmark icon PropFactory looks up:

    station             research station: stacked brutalist blocks, cantilever, tower, annex
    dome_habitat        geodesic dome dug into a snow bank, airlock, cylinder habitat on legs
    depot_outbuilding   the depot's ribbed drum, two fuel tanks, barrels, sled, odd tracks, Pole marker
    frozen_lake         black lake ice with cracks, a thin-ice patch, snow banks, a polar bear
    landing_site        20 m pad of striped poles and flags, H marker, the five supply crates

Look (docs/design/style_guide.md): low poly, palette colours only, 32x32 pixel textures mapped
at 48 texels per metre (one texel is one screen pixel at the game camera), white snow caps on
every top face, drifts on the windward (-X) side. Materials are named after the palette
colour (flat) or TEX_<name> (textured); palette_prop.gd turns both into the shared toon look.

Axes: built straight in game coordinates through G() (x right, y up, z front). No root turn:
glTF export maps Blender -Y to +Z, so G() writes z into -Y. Origin = ground centre.
Named empties for the game:
    Light_<COLOUR>_<n>   practical lamps (palette_prop adds OmniLights)
    Windows_*            meshes palette_prop darkens when lights_on is false (power cut)
"""
import sys, os, math, argparse, random
import bpy
import bmesh
from mathutils import Vector, Euler

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_rover  # noqa: E402
from build_rover import PAL, mat, group  # noqa: E402

# the rest of the Art & Design palette (world/props/art_palette.gd) that the rover didn't need
PAL.update({
    "SLATE": "3d5a99", "GLACIER": "4a6fa5", "FROST": "6c93c4", "POWDER": "9cbde0",
    "RIME": "c9def0", "LIGHT": "ebe1d2", "TRENCH": "1a4a72", "BERG": "2e86ab", "MELT": "59b4d9",
    "GLINT": "a3e1f0",
})

TEX = 32                 # texture size in pixels
TEXELS_PER_M = 48.0      # style guide: one texel per screen pixel at 1 m = 48 px


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--blend-dir", required=True)
    p.add_argument("--glb-dir", required=True)
    p.add_argument("--only", default="", help="comma list of location names")
    return p.parse_args(argv)


# --- coordinates ---------------------------------------------------------------------------------

def G(x, y, z):
    """Game position (x right, y up, z front) -> Blender (x, -z, y)."""
    return (x, -z, y)


def GS(sx, sy, sz):
    """Game size -> Blender size."""
    return (sx, sz, sy)


def _place(o, parent, name, key, rot):
    o.name = name
    o.rotation_euler = Euler((math.radians(rot[0]), -math.radians(rot[2]), math.radians(rot[1])))
    o.data.materials.append(material(key))
    o.parent = parent
    return o


def box(parent, name, size, pos, key, rot=(0, 0, 0)):
    """size and pos in game axes; rot = degrees about game x, y (yaw), z."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=G(*pos))
    o = bpy.context.active_object
    o.scale = GS(*size)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _place(o, parent, name, key, rot)


def cyl(parent, name, r, h, pos, key, rot=(0, 0, 0), seg=12):
    """Upright cylinder (game y), h tall, centred on pos."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=h, location=G(*pos))
    return _place(bpy.context.active_object, parent, name, key, rot)


def cone(parent, name, r1, r2, h, pos, key, rot=(0, 0, 0), seg=8):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r1, radius2=r2, depth=h, location=G(*pos))
    return _place(bpy.context.active_object, parent, name, key, rot)


def blob(parent, name, size, pos, key, rot=(0, 0, 0), seg=8, rings=5):
    """Low-poly ellipsoid; size = full extents in game axes."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=0.5, location=G(*pos))
    o = bpy.context.active_object
    o.scale = GS(*size)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _place(o, parent, name, key, rot)


def wedge(parent, name, size, pos, key, rot=(0, 0, 0)):
    """Snow drift: a box whose top slopes from full height at -x down to the ground at +x."""
    o = box(parent, name, size, pos, key, rot)
    for v in o.data.vertices:
        if v.co.z > 0 and v.co.x > 0:       # top edge on the +x side drops to the base
            v.co.z = -size[1] / 2
    return o


def link_between(parent, name, a, b, r, key, seg=4):
    """Thin cylinder from game point a to b (guy wires, pipes)."""
    pa, pb = Vector(G(*a)), Vector(G(*b))
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=(pb - pa).length, location=(pa + pb) / 2)
    o = bpy.context.active_object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(pb - pa)
    o.data.materials.append(material(key))
    o.parent = parent
    return o


def marker(parent, name, pos):
    return build_rover.marker(parent, name, G(*pos))


# --- 32x32 palette textures ----------------------------------------------------------------------
# Each painter returns a TEX x TEX grid of palette keys, row 0 at the top. Only palette colours,
# so the toon shader's bands stay on the ramps. Built from fixed seeds: rebuilds are identical.

def _grid(fill):
    return [[fill] * TEX for _ in range(TEX)]


def tex_concrete():
    """Board-formed concrete: 16 x 16 formwork seams as dotted lines, tie holes, a few stains."""
    g = _grid("CEMENT")
    r = random.Random(1)
    for y in range(TEX):
        for x in range(TEX):
            if y % 16 == 15 and x % 2 == 0:
                g[y][x] = "BASALT"
            elif x % 16 == 0 and y % 2 == 1:
                g[y][x] = "BASALT"
            elif (x % 16, y % 16) in ((4, 4), (12, 4), (4, 11), (12, 11)):
                g[y][x] = "CHAR"
            elif r.random() < 0.05:
                g[y][x] = "ASH"
    for sx in (6, 23):       # stain drips under the ties
        for y in range(5, 5 + r.randint(4, 8)):
            g[y][sx] = "BASALT"
    return g


def tex_snow():
    """Packed snow: rime body, short sastrugi ridges (powder line with a white top pixel)."""
    g = _grid("RIME")
    r = random.Random(2)
    for _ in range(9):
        x0, y0, n = r.randrange(TEX), r.randrange(1, TEX), r.randint(3, 6)
        for i in range(n):
            g[y0][(x0 + i) % TEX] = "POWDER"
            g[y0 - 1][(x0 + i) % TEX] = "WHITE"
    return g


def tex_ice():
    """Black lake ice: storm/trench mottling, abyss cracks with a melt highlight, glints."""
    g = _grid("STORM")
    r = random.Random(3)
    for y in range(TEX):
        for x in range(TEX):
            if ((x // 16) + (y // 16)) % 2 == 0:
                g[y][x] = "TRENCH"
    x, y = 0, 9
    while x < TEX:                     # one crack wandering across, tiling at the edges
        g[y % TEX][x] = "ABYSS"
        g[(y - 1) % TEX][x] = "MELT"
        x += 1
        y += r.choice((-1, 0, 0, 1))
    for y in range(20, TEX):           # a branch running down
        g[y][17 + (y % 3 == 0)] = "ABYSS"
    g[4][26] = "GLINT"
    g[27][7] = "GLINT"
    return g


def tex_thin_ice():
    """Thin ice: lighter melt and berg, many fine cracks."""
    g = _grid("BERG")
    r = random.Random(4)
    for y in range(TEX):
        for x in range(TEX):
            if r.random() < 0.15:
                g[y][x] = "MELT"
    for k in range(4):
        x, y = 0, 4 + k * 8
        while x < TEX:
            g[y % TEX][x] = "TRENCH"
            x += 1
            y += r.choice((-1, 0, 1))
    return g


def tex_ribbed():
    """Drum and tank metal: bone bands, vertical ribs every 8 px (ash with a white edge)."""
    g = _grid("BONE")
    for y in range(TEX):
        for x in range(TEX):
            if x % 8 == 0:
                g[y][x] = "ASH"
            elif x % 8 == 1:
                g[y][x] = "WHITE"
            elif y % 16 == 0:
                g[y][x] = "ASH"
    return g


def tex_faded_band():
    """The depot's faded ember livery: ember dithered into bone at about 55% (Bayer 2x2)."""
    g = _grid("BONE")
    for y in range(TEX):
        for x in range(TEX):
            if (x + y) % 2 == 0 or (x % 4 == 1 and y % 4 == 1):
                g[y][x] = "EMBER"
    return g


def tex_glass():
    """Dome glass at night: abyss with storm panes and the odd glint or lamp-lit panel."""
    g = _grid("ABYSS")
    for y in range(TEX):
        for x in range(TEX):
            if (x + y) % 11 == 0:
                g[y][x] = "STORM"
            if x - y == 6 or x - y == -20:
                g[y][x] = "GLINT"
    for y in range(20, 26):
        for x in range(4, 10):
            g[y][x] = "LAMP"
    return g


def tex_stripe():
    """Marker poles: signal and white bands, 8 texels (1/6 m) each."""
    g = _grid("SIGNAL")
    for y in range(TEX):
        if (y // 8) % 2:
            g[y] = ["WHITE"] * TEX
    return g


def tex_pole_marker():
    """The striped Pole: ember and white bands."""
    g = tex_stripe()
    return [["EMBER" if c == "SIGNAL" else c for c in row] for row in g]


def tex_pad():
    """Landing pad surface: calm packed snow, a few powder tread marks and orange paint flecks."""
    g = _grid("RIME")
    r = random.Random(5)
    for y in range(TEX):
        for x in range(TEX):
            if ((x // 16) + (y // 16)) % 2 == 0 and (x * 7 + y * 3) % 31 == 0:
                g[y][x] = "POWDER"
    for _ in range(3):
        g[r.randrange(TEX)][r.randrange(TEX)] = "SIGNAL"
    return g


def tex_fur():
    """Polar bear fur: rime with light (warm white) and powder tufts."""
    g = _grid("RIME")
    r = random.Random(6)
    for y in range(TEX):
        for x in range(TEX):
            v = r.random()
            if v < 0.12:
                g[y][x] = "LIGHT"
            elif v < 0.2:
                g[y][x] = "POWDER"
    return g


TEXTURES = {
    "CONCRETE": tex_concrete, "SNOW": tex_snow, "ICE": tex_ice, "THIN_ICE": tex_thin_ice,
    "RIBBED": tex_ribbed, "FADED_BAND": tex_faded_band, "GLASS": tex_glass, "STRIPE": tex_stripe,
    "POLE_STRIPE": tex_pole_marker, "PAD": tex_pad, "FUR": tex_fur,
}


def _srgb(h):
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def material(key):
    """Flat palette material (PAL key) or a textured one (TEXTURES key -> TEX_<key>)."""
    if key not in TEXTURES:
        return mat(key)
    name = "TEX_" + key
    m = bpy.data.materials.get(name)
    if m:
        return m
    grid = TEXTURES[key]()
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    px = []
    for row in reversed(grid):              # Blender images start at the bottom row
        for k in row:
            px += _srgb(PAL[k]) + [1.0]
    img.pixels = px
    img.pack()
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Roughness"].default_value = 1.0
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    t.interpolation = "Closest"          # exported as a NEAREST glTF sampler
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


def world_uvs():
    """Box-project every textured mesh in world space at 48 texels per metre, so textures line
    up across parts and never stretch (the style guide's single texel density)."""
    bpy.context.view_layer.update()
    scale = TEXELS_PER_M / TEX
    for o in bpy.data.objects:
        if o.type != "MESH" or not any(m and m.name.startswith("TEX_") for m in o.data.materials):
            continue
        mw = o.matrix_world
        nm = mw.to_3x3().inverted().transposed()
        bm = bmesh.new()
        bm.from_mesh(o.data)
        uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            n = (nm @ f.normal).normalized()
            ax = max(range(3), key=lambda i: abs(n[i]))
            for loop in f.loops:
                w = mw @ loop.vert.co
                if ax == 2:      # top / bottom
                    loop[uv].uv = (w.x * scale, w.y * scale)
                elif ax == 0:    # faces looking along x: u along y, v up
                    loop[uv].uv = (w.y * scale, w.z * scale)
                else:
                    loop[uv].uv = (w.x * scale, w.z * scale)
        bm.to_mesh(o.data)
        bm.free()


# --- shared parts -------------------------------------------------------------------------------

def block(g, name, size, pos, wall="CONCRETE", lip=0.15, footing=3.0):
    """A building block standing on y = pos.y with a snow cap (lip over the front) and a
    footing that runs below ground so uneven terrain never shows a gap."""
    sx, sy, sz = size
    x, y, z = pos
    box(g, name, size, (x, y + sy / 2, z), wall)
    box(g, name + "_Snow", (sx + 0.1, 0.3, sz + lip), (x, y + sy + 0.15, z + lip / 2), "WHITE")
    if y <= 0.01:
        box(g, name + "_Footing", (sx + 0.2, footing, sz + 0.2), (x, -footing / 2 + 0.4, z), "BASALT")
    return (x, y + sy, z)


def drift(g, name, length, h, pos):
    """Snow banked against a wall on the windward (-x) side: pos is the wall's foot."""
    wedge(g, name, (h * 1.8, h, length), (pos[0] - h * 0.9, h / 2, pos[2]), "SNOW")


def lamp_pole(g, name, pos, h=1.6, key="EMBER"):
    cyl(g, name, 0.05, h, (pos[0], h / 2, pos[2]), "CEMENT", seg=4)
    box(g, name + "_Lamp", (0.16, 0.16, 0.16), (pos[0], h + 0.08, pos[2]), key)


def mast(g, name, base, h, lean=0.0):
    """A thin mast with an ember beacon tip; lean in degrees toward +x."""
    x, y, z = base
    r = math.radians(lean)
    top = (x + math.sin(r) * h, y + math.cos(r) * h, z)
    link_between(g, name, base, top, 0.06, "ASH", seg=4)
    box(g, name + "_Beacon", (0.2, 0.2, 0.2), top, "EMBER")
    return top


# --- 1. Research station -------------------------------------------------------------------------

def station(root):
    """research_station.md: low wing (left), tall core with a cantilevered upper volume
    overhanging left, slim tower (right), annex with a dish behind. About 40 x 15 m."""
    g = group("Station", root)
    lights = []
    storey = 2.6
    # low wing: livery panel and a row of small windows
    block(g, "LowWing", (14, storey * 1.4, 11), (-13, 0, 0))
    box(g, "LowWing_Livery", (3.5, 2.2, 0.1), (-17.5, 1.9, 5.55), "EMBER")
    for i in range(5):
        box(g, f"Windows_LowWing_{i}", (1.0, 0.7, 0.1), (-13.5 + i * 2.0, 2.2, 5.55), "LAMP")
    lights.append(("LAMP", (-10, 2.2, 7)))
    # core: three storeys, lit double door
    block(g, "Core", (10, storey * 2, 12), (0, 0, 0))
    box(g, "Core_Door", (2.2, 2.1, 0.12), (0, 1.05, 6.05), "GLOW")
    box(g, "Core_DoorFrame", (3.0, 0.4, 0.5), (0, 2.3, 6.2), "BASALT")
    box(g, "Core_Step", (3.0, 0.3, 1.0), (0, 0.15, 6.5), "CEMENT")
    for i in range(3):
        box(g, f"Windows_Core_{i}", (1.4, 1.0, 0.1), (-3 + i * 3, storey + 1.2, 6.05), "LAMP")
    lights.append(("GLOW", (0, 1.4, 7.5)))
    # cantilever: overhangs the low wing by about a quarter, long observation band
    top = block(g, "Cantilever", (16, storey * 1.2, 11), (-4, storey * 2, 0.5))
    box(g, "Windows_Observation", (15.2, 1.1, 0.1), (-4, storey * 2 + 1.5, 6.05), "LAMP")
    for i in range(9):    # mullions every 1.8 m
        box(g, f"Cantilever_Mullion_{i}", (0.12, 1.1, 0.14), (-11.2 + i * 1.8, storey * 2 + 1.5, 6.08), "CHAR")
    box(g, "Cantilever_Soffit", (6, 0.2, 11), (-9, storey * 2 - 0.1, 0.5), "BASALT")
    lights.append(("LAMP", (-4, storey * 2 + 1.5, 7.5)))
    lights.append(("LAMP", (-10, storey * 2 - 1.0, 3)))
    mast(g, "Mast_Cantilever_A", (-8, top[1] + 0.3, -2), 5.0)
    mast(g, "Mast_Cantilever_B", (-1, top[1] + 0.3, -3), 3.5, lean=9)   # the bent antenna
    # tower: vent slots, tall mast with beacon
    t = block(g, "Tower", (4.5, storey * 4, 4.5), (7.5, 0, -2))
    for i in range(4):
        box(g, f"Tower_Vent_{i}", (2.6, 0.25, 0.1), (7.5, 3 + i * 1.6, 0.27), "CHAR")
    beacon = mast(g, "Mast_Tower", (7.5, t[1] + 0.3, -2), 6.0)
    lights.append(("EMBER", beacon))
    # annex: two window bands, one dark, dish on the roof
    a = block(g, "Annex", (8, storey * 1.6, 9), (14, 0, -1.5))
    box(g, "Windows_Annex_Lit", (6.5, 0.7, 0.1), (14, 1.4, 3.05), "LAMP")
    box(g, "Annex_DarkBand", (6.5, 0.7, 0.1), (14, 3.0, 3.05), "ABYSS")
    cyl(g, "Dish_Stand", 0.15, 1.2, (15, a[1] + 0.6, -3), "ASH", seg=6)
    cone(g, "Dish", 1.4, 0.2, 0.5, (15, a[1] + 1.4, -3), "BONE", rot=(-35, 0, 0), seg=10)
    lights.append(("LAMP", (14, 1.4, 4.5)))
    # drifts on the windward walls and a buried barrel row at the wing
    drift(g, "Drift_LowWing", 11, 1.6, (-20, 0, 0))
    drift(g, "Drift_Core", 6, 1.0, (-5, 0, -3))
    for i in range(3):
        cyl(g, f"Barrel_{i}", 0.3, 0.9, (-19.5 + i * 0.7, 0.3, 6.6), "EMBER" if i == 1 else "CEMENT", seg=8)
    return g, lights


# --- 2. Dome habitat ----------------------------------------------------------------------------

def half_icosphere(name, r, sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object
    o.name = name
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(o.data)
    bm.free()
    return o


def dome_habitat(root):
    """dome_habitat.md: 12 m geodesic dome set into a snow bank, barrel-vault airlock in front,
    4 m cylinder habitat on 1 m legs with portholes and a guyed mast, red guide lights."""
    g = group("DomeHabitat", root)
    lights = []
    # glass shell (one inner skin), then the lattice as real struts over it
    glass = half_icosphere("Dome_Glass", 5.9)
    glass.data.materials.append(material("GLASS"))
    glass.parent = g
    lattice = half_icosphere("Dome_Lattice", 6.0)
    lattice.data.materials.append(material("BONE"))
    lattice.parent = g
    w = lattice.modifiers.new("Struts", "WIREFRAME")
    w.thickness = 0.16
    w.use_even_offset = False
    bpy.context.view_layer.objects.active = lattice
    bpy.ops.object.modifier_apply(modifier="Struts")
    cyl(g, "Dome_Ring", 6.15, 0.5, (0, 0.25, 0), "CEMENT", seg=20)
    box(g, "Dome_Beacon", (0.3, 0.4, 0.3), (0, 6.2, 0), "EMBER")
    lights.append(("EMBER", (0, 6.6, 0)))
    lights.append(("LAMP", (-2, 1.5, 2)))      # the lit panels glow out through the glass
    # dug in: a snow bank wrapped round the back and windward side
    for i, a in enumerate(range(100, 280, 30)):
        rad = math.radians(a)
        blob(g, f"Bank_{i}", (5.5, 3.6 - abs(a - 190) / 60, 4.5),
             (math.sin(rad) * 7.2, 0.6, math.cos(rad) * 7.2), "SNOW", rot=(0, a, 0))
    # airlock: barrel vault out of the front, lit door, warm spill on the snow
    vault = cyl(g, "Airlock", 1.5, 4.0, (0, 0.2, 7.0), "RIBBED", rot=(90, 0, 0), seg=10)
    bm = bmesh.new()
    bm.from_mesh(vault.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(0, 1, 0), clear_inner=True)
    bm.to_mesh(vault.data)
    bm.free()
    box(g, "Airlock_Snow", (2.6, 0.25, 3.8), (0, 1.75, 7.0), "WHITE")
    box(g, "Airlock_Door", (1.1, 1.5, 0.1), (0, 0.85, 9.02), "GLOW")
    box(g, "Door_Spill", (1.6, 0.03, 2.2), (0, 0.02, 10.2), "LIGHT")
    lights.append(("GLOW", (0, 1.2, 9.8)))
    # guide-light poles leading to the door
    for i in range(4):
        lamp_pole(g, f"GuidePole_{i}", (-1.6 if i % 2 else 1.6, 0, 10.5 + i * 2.2))
        lights.append(("EMBER", (-1.6 if i % 2 else 1.6, 1.8, 10.5 + i * 2.2)))
    # cylinder habitat on splayed legs, portholes, seam
    hx, hz = 10.5, 1.5
    cyl(g, "Habitat", 2.0, 5.0, (hx, 3.5, hz), "RIBBED", seg=14)
    cyl(g, "Habitat_Snow", 2.08, 0.3, (hx, 6.15, hz), "WHITE", seg=14)
    cyl(g, "Habitat_Seam", 2.04, 0.2, (hx, 3.5, hz), "CEMENT", seg=14)
    for k in range(4):
        a = math.radians(45 + k * 90)
        link_between(g, f"Habitat_Leg_{k}", (hx + math.sin(a) * 1.4, 1.05, hz + math.cos(a) * 1.4),
                     (hx + math.sin(a) * 2.1, -0.4, hz + math.cos(a) * 2.1), 0.12, "BASALT", seg=6)
    for k, a in enumerate((-30, 10, 50)):
        r = math.radians(a)
        cyl(g, f"Windows_Porthole_{k}", 0.32, 0.12, (hx + math.sin(r) * 2.02, 4.4, hz + math.cos(r) * 2.02),
            "LAMP" if k != 1 else "GLINT", rot=(90, a, 0), seg=8)
    lights.append(("LAMP", (hx, 4.4, hz + 2.8)))
    box(g, "Habitat_Ladder", (0.5, 1.2, 0.1), (hx, 0.6, hz + 2.05), "ASH")
    # guyed mast beside the habitat
    mx, mz = 14.0, -1.5
    top = mast(g, "Mast", (mx, 0, mz), 8.0)
    lights.append(("EMBER", top))
    for k, (dx, dz) in enumerate(((3.5, 2.5), (-1.5, -3.5))):
        link_between(g, f"Mast_Guy_{k}", (mx, 6.5, mz), (mx + dx, 0, mz + dz), 0.02, "ASH", seg=3)
    return g, lights


# --- 3. Fuel depot outbuilding --------------------------------------------------------------------

def depot_outbuilding(root):
    """fuel_depot.md (now the small outbuilding by the megastructure's gate): 14 m ribbed drum
    with a snow-loaded dome lid, two horizontal tanks on saddles, barrels, a sled, the odd
    tracks, and the striped Pole marker."""
    g = group("DepotOutbuilding", root)
    lights = []
    cyl(g, "Drum", 7.0, 4.0, (0, 2.0, 0), "RIBBED", seg=24)
    cyl(g, "Drum_Footing", 7.15, 2.5, (0, -0.85, 0), "BASALT", seg=24)
    cyl(g, "Drum_FadedBand", 7.05, 0.9, (0, 2.9, 0), "FADED_BAND", seg=24)
    lid = blob(g, "Drum_Lid", (14.2, 3.0, 14.2), (0, 4.0, 0), "WHITE", seg=16, rings=8)
    bm = bmesh.new()
    bm.from_mesh(lid.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(lid.data)
    bm.free()
    cyl(g, "Drum_Eave", 7.25, 0.25, (0, 4.05, 0), "RIME", seg=24)
    # door with steps on the front, one lit window, one dark
    box(g, "Drum_Door", (1.4, 2.2, 0.6), (0, 1.1, 6.85), "CEMENT")
    box(g, "Drum_DoorLight", (1.0, 1.9, 0.1), (0, 1.0, 7.17), "LAMP")
    for i in range(2):
        box(g, f"Drum_Step_{i}", (1.8, 0.25, 0.5), (0, 0.12 + i * 0.25 - 0.25, 7.6 - i * 0.4), "CEMENT")
    for k, a in enumerate((-35, 35)):
        r = math.radians(a)
        box(g, f"Windows_Drum_{k}" if k == 0 else f"Drum_DarkWindow_{k}", (1.0, 0.7, 0.2),
            (math.sin(r) * 7.0, 2.3, math.cos(r) * 7.0), "LAMP" if k == 0 else "ABYSS", rot=(0, a, 0))
    lights.append(("LAMP", (math.sin(math.radians(-35)) * 8, 2.3, math.cos(math.radians(-35)) * 8)))
    lights.append(("LAMP", (0, 1.2, 8.0)))
    # two tanks stacked on saddles to the right, livery stripes, pipe into the drum
    for k, y in enumerate((1.6, 3.7)):
        cyl(g, f"Tank_{k}", 1.0, 8.0, (11.0, y, 0), "RIBBED", rot=(90, 0, 0), seg=10)
        cyl(g, f"Tank_{k}_Stripe", 1.03, 0.5, (11.0, y, 2.2), "FADED_BAND", rot=(90, 0, 0), seg=10)
        box(g, f"Tank_{k}_Snow", (1.3, 0.25, 7.6), (11.0, y + 1.0, 0), "WHITE")
    for s in (-2.8, 2.8):
        box(g, f"Saddle_{s:+.0f}", (2.4, 0.7, 0.5), (11.0, 0.35, s), "BASALT")
        box(g, f"Saddle_Upper_{s:+.0f}", (0.4, 1.4, 0.4), (12.1, 2.6, s), "BASALT")
    link_between(g, "Pipe", (10.0, 1.6, 3.6), (6.7, 1.0, 2.2), 0.18, "ASH", seg=6)
    # half-buried barrels and a sled on the left
    r = random.Random(45)
    for i in range(6):
        x, z = -9.0 + r.uniform(-1.5, 1.5), 2.5 + r.uniform(-2.5, 2.5)
        cyl(g, f"Barrel_{i}", 0.3, 0.9, (x, 0.25, z), "EMBER" if i % 3 == 0 else "CEMENT",
            rot=(r.uniform(-12, 12), 0, r.uniform(-12, 12) + (80 if i == 4 else 0)), seg=8)
        box(g, f"Barrel_{i}_Snow", (0.9, 0.3, 0.9), (x + 0.15, 0.05, z), "SNOW")
    box(g, "Sled_Deck", (1.1, 0.12, 2.6), (-11.5, 0.45, -2.0), "BONE")
    for s in (-0.5, 0.5):
        box(g, f"Sled_Runner_{s:+.1f}", (0.08, 0.3, 2.9), (-11.5 + s, 0.22, -2.0), "CHAR")
    box(g, "Sled_Load", (0.9, 0.5, 1.2), (-11.5, 0.75, -2.4), "CEMENT")
    # the odd tracks: two rows of prints crossing the scene, the next chapter's hook
    for i in range(18):
        z = -12 + i * 1.4
        x = -4 + math.sin(i * 0.35) * 1.5 + (0.35 if i % 2 else -0.35)
        box(g, f"Track_{i}", (0.35, 0.04, 0.55), (x - 14, 0.02, z), "FROST")
    # the striped North Pole marker with its globe, and flags
    cyl(g, "PoleMarker", 0.15, 3.0, (-5.5, 1.5, 9.0), "POLE_STRIPE", seg=8)
    blob(g, "PoleMarker_Globe", (0.7, 0.7, 0.7), (-5.5, 3.3, 9.0), "BONE", seg=10, rings=6)
    for k, (dx, dz) in enumerate(((-1.6, 1.0), (1.4, 1.2), (-1.2, -1.4), (1.5, -1.2))):
        cyl(g, f"FlagPole_{k}", 0.04, 1.6, (-5.5 + dx, 0.8, 9.0 + dz), "STRIPE", seg=4)
        box(g, f"Flag_{k}", (0.5, 0.35, 0.03), (-5.25 + dx, 1.4, 9.0 + dz), "SIGNAL")
    return g, lights


# --- 4. Frozen lake -----------------------------------------------------------------------------

def frozen_lake(root):
    """frozen_lake.md: a calm sheet of black lake ice in a snow rim, cracks, a lighter thin-ice
    patch, and a polar bear crossing for scale. The generator decides real lakes; this is the
    look kit for one, placed as a landmark."""
    g = group("FrozenLake", root)
    r = random.Random(7)
    n, base = 18, 15.0
    radii = [base * (0.8 + 0.35 * r.random()) for _ in range(n)]
    # ice sheet: an irregular polygon a hair above the ground
    verts = [G(0, 0.06, 0)] + [G(math.sin(i / n * math.tau) * radii[i], 0.06, math.cos(i / n * math.tau) * radii[i] * 0.75)
                               for i in range(n)]
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    me = bpy.data.meshes.new("LakeIce")
    me.from_pydata(verts, [], faces)
    me.update()
    ice = bpy.data.objects.new("LakeIce", me)
    bpy.context.scene.collection.objects.link(ice)
    ice.data.materials.append(material("ICE"))
    ice.parent = g
    # a skirt under the sheet so slopes never show daylight under it
    cyl(g, "LakeBed", base * 0.85, 2.0, (0, -1.0, 0), "TRENCH", seg=12).scale = (1, 0.75, 1)
    # thin ice: a lighter patch where cracks spread (the hazard)
    blob(g, "ThinIce", (7.0, 0.04, 4.5), (4.5, 0.09, -2.0), "THIN_ICE", seg=10, rings=3)
    # snow rim: low banks round the shore, thicker on the windward side
    for i in range(n * 2):
        t = i / 2
        a = t / n * math.tau
        rr = (radii[int(t)] + radii[(int(t) + 1) % n]) / 2 + 1.2
        h = 0.4 + (0.5 if math.sin(a) < -0.3 else 0.0) + r.random() * 0.25
        blob(g, f"Shore_{i}", (6.5, h * 2, 3.6), (math.sin(a) * rr, 0.0, math.cos(a) * rr * 0.75),
             "SNOW", rot=(0, math.degrees(math.atan2(math.sin(a), math.cos(a) * 0.75)) + 90, 0), seg=8, rings=4)
    # pressure-cracked slabs pushed up at one shore
    for i in range(3):
        box(g, f"IceSlab_{i}", (1.8, 0.35, 1.2), (-9 + i * 1.6, 0.25, -8.5 + i * 0.4), "MELT",
            rot=(r.uniform(-25, 25), r.uniform(0, 90), r.uniform(-20, 20)))
    bear(g, (-3.0, 0.06, 3.0), 35)
    return g, []


def bear(parent, pos, yaw):
    """Polar bear, 2.4 m nose to tail, standing on all fours. Static for now (rig later)."""
    b = group("PolarBear", parent)
    b.location = G(*pos)
    b.rotation_euler = Euler((0, 0, math.radians(yaw)))
    blob(b, "Bear_Body", (1.1, 1.05, 1.9), (0, 1.0, 0), "FUR", seg=10, rings=6)
    blob(b, "Bear_Haunch", (1.0, 1.0, 0.9), (0, 1.05, -0.55), "FUR", seg=8, rings=5)
    blob(b, "Bear_Neck", (0.7, 0.7, 0.8), (0, 1.05, 0.95), "FUR", seg=8, rings=5)
    blob(b, "Bear_Head", (0.5, 0.48, 0.62), (0, 1.1, 1.4), "FUR", seg=8, rings=5)
    box(b, "Bear_Nose", (0.14, 0.12, 0.1), (0, 1.06, 1.72), "COAL")
    for s in (-0.16, 0.16):
        box(b, f"Bear_Ear_{s:+.2f}", (0.1, 0.1, 0.06), (s, 1.36, 1.3), "RIME")
        box(b, f"Bear_Eye_{s:+.2f}", (0.05, 0.05, 0.05), (s, 1.17, 1.62), "COAL")
    for k, (x, z) in enumerate(((-0.32, 0.55), (0.32, 0.65), (-0.32, -0.6), (0.32, -0.5))):
        box(b, f"Bear_Leg_{k}", (0.3, 0.75, 0.34), (x, 0.38, z), "FUR")
        box(b, f"Bear_Paw_{k}", (0.32, 0.1, 0.4), (x, 0.05, z + 0.04), "POWDER")
    return b


# --- 5. Landing site ----------------------------------------------------------------------------

CRATES = ("LAMP", "ROVER", "EMBER", "WHITE", "CEMENT")   # food, water, fuel, oxygen, equipment


def landing_site(root):
    """north_pole_landing_site.md (now any landing site): 20 m pad marked by striped poles with
    orange corner flags, an ember H, the five supply crates dropped beside it under a spent
    chute, pressure ridges behind. landing_site.tscn adds Rover_Stop at the pad centre (so the
    rover starts on the pad) and the crash wreck beside it."""
    g = group("LandingSite", root)
    lights = []
    half = 10.0
    box(g, "Pad", (20, 0.6, 20), (0, -0.2, 0), "PAD")
    # H marker
    box(g, "Pad_H_Left", (1.2, 0.04, 8), (-3, 0.12, 0), "EMBER")
    box(g, "Pad_H_Right", (1.2, 0.04, 8), (3, 0.12, 0), "EMBER")
    box(g, "Pad_H_Bar", (4.8, 0.04, 1.2), (0, 0.12, 0), "EMBER")
    # marker poles every 5 m round the edge (16 poles), flags at the corners
    edge = sorted({(x, z) for i in range(5) for x, z in ((-half + i * 5, -half), (-half + i * 5, half),
                                                         (-half, -half + i * 5), (half, -half + i * 5))})
    for k, (x, z) in enumerate(edge):
        cyl(g, f"Pole_{k}", 0.06, 1.5, (x, 0.75, z), "STRIPE", seg=6)
    for c, (x, z) in enumerate(((-half, -half), (half, -half), (-half, half), (half, half))):
        box(g, f"Flag_{c}", (0.7, 0.45, 0.03), (x + 0.36, 1.25, z), "SIGNAL")
        lights.append(("SIGNAL", (x, 1.6, z)))
    # the five supply crates (data/supplies colours), two of each, beside the pad
    r = random.Random(13)
    for i, key in enumerate(CRATES):
        for j in range(2):
            x, z = half + 2.2 + j * 1.0, -3.2 + i * 1.3
            box(g, f"Crate_{i}_{j}", (0.8, 0.8, 0.8), (x, 0.4, z), key, rot=(0, r.uniform(-15, 15), 0))
            box(g, f"Crate_{i}_{j}_Band", (0.84, 0.12, 0.84), (x, 0.45, z), "CHAR" if key != "CEMENT" else "BONE",
                rot=(0, 0, 0))
    box(g, "Crate_Top_0", (0.8, 0.8, 0.8), (half + 2.7, 1.2, -1.9), CRATES[0], rot=(0, 12, 0))
    blob(g, "Chute", (3.2, 0.35, 2.4), (half + 4.8, 0.1, 1.5), "BONE", seg=10, rings=4)
    box(g, "Chute_Stripe", (3.0, 0.05, 0.4), (half + 4.8, 0.27, 1.5), "SIGNAL", rot=(0, 20, 0))
    # pressure ridges on the far side
    for i in range(9):
        x, z = -half + 1 + i * 2.4, -half - 4.0 + r.uniform(-0.8, 0.8)
        cone(g, f"Ridge_{i}", r.uniform(1.0, 1.6), 0.15, r.uniform(1.0, 2.0), (x, 0.4, z), "MELT" if i % 3 == 0 else "RIME",
             rot=(r.uniform(-25, 25), r.uniform(0, 90), r.uniform(-25, 25)), seg=4)
    blob(g, "Ridge_Bank", (24, 1.2, 4.0), (0, 0.0, -half - 4.0), "SNOW", seg=10, rings=4)
    return g, lights


LOCATIONS = {
    "station": station,
    "dome_habitat": dome_habitat,
    "depot_outbuilding": depot_outbuilding,
    "frozen_lake": frozen_lake,
    "landing_site": landing_site,
}


def build(name, blend_dir, glb_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = group(name.title().replace("_", ""))
    _, lights = LOCATIONS[name](root)
    for i, (key, p) in enumerate(lights):
        marker(root, f"Light_{key}_{i}", p)
    world_uvs()
    os.makedirs(blend_dir, exist_ok=True)
    os.makedirs(glb_dir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(blend_dir, name + ".blend"))
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                lo = Vector(map(min, lo, w))
                hi = Vector(map(max, hi, w))
    bpy.ops.export_scene.gltf(filepath=os.path.join(glb_dir, name + "_mesh.glb"), export_extras=True)
    size = hi - lo
    print(f"LOCATION {name}: tris={tris} size x={size.x:.1f} z={size.y:.1f} m h={hi.z:.1f} m")


def main():
    a = parse_args()
    names = [n for n in a.only.split(",") if n] or list(LOCATIONS)
    for n in names:
        build(n, a.blend_dir, a.glb_dir)


if __name__ == "__main__":
    main()
