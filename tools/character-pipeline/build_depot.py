"""North Pole Fuel Depot as a megastructure: the goal landmark, visible across the whole region.

    blender -b -P build_depot.py -- --out source_art/depot/depot.blend --glb assets/models/props/depot_mesh.glb

Original design ("fuel citadel"): a terraced octagonal podium carrying a ring of giant spherical
fuel tanks, a tapering refinery spire with ring decks, four satellite towers joined by sky bridges, a flare stack at
the top, and four landing pads on the apron. Sized against the 2.56 x 1.6 km trail region
(mountains up to ~120 m): about 240 m across and 330 m to the flare tip, so it dominates the
skyline from the wide camera and fills the frame from the close one.

Palette and conventions follow build_rover.py (Art & Design palette names, +Z front,
origin at ground centre, Light_<COLOUR>_<n> markers for practical lights).
"""
import sys, os, math, argparse
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_rover import box, cyl, group, marker, mat, V, S  # noqa: E402


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--glb", default=None)
    return p.parse_args(argv)


def sphere(parent, name, r, pos, key, seg=12, rings=7):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=r, location=pos)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat(key))
    o.parent = parent
    return o


def cone(parent, name, r1, r2, depth, pos, key, seg=8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r1, radius2=r2, depth=depth, location=pos,
                                    rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat(key))
    o.parent = parent
    return o


def podium(root):
    g = group("Podium", root)
    lights = []
    tiers = [(120.0, 22.0, "BASALT"), (92.0, 20.0, "CEMENT"), (66.0, 16.0, "BASALT")]
    y = 0.0
    for i, (r, h, key) in enumerate(tiers):
        cyl(g, f"Tier_{i}", r, h, V(0, y + h / 2, 0), key, seg=8)
        cyl(g, f"Tier_{i}_Snow", r + 0.6, 1.2, V(0, y + h + 0.4, 0), "WHITE", seg=8)
        cyl(g, f"Tier_{i}_Windows", r + 0.3, 1.6, V(0, y + h * 0.55, 0), "LAMP", seg=8)
        for k in range(8):
            a = (k + 0.5) / 8 * 2 * math.pi
            lights.append(("LAMP", V(math.sin(a) * (r + 6), y + h * 0.55, math.cos(a) * (r + 6))))
        y += h
    # gate in the front face of the bottom tier, with a ramp down to the apron
    box(g, "Gate", S(24, 14, 4), V(0, 7, 117.5), "CHAR")
    box(g, "Gate_Lintel", S(30, 3, 5), V(0, 15.5, 118), "SIGNAL")
    box(g, "Gate_Lamp", S(20, 1, 1), V(0, 13, 120.2), "GLOW")
    lights.append(("GLOW", V(0, 10, 128)))
    return g, lights, y


def tanks(root, deck_y):
    g = group("Tanks", root)
    for k in range(8):
        a = (k + 0.5) / 8 * 2 * math.pi
        if k in (0, 7):             # leave the gate side clear
            continue
        x, z = math.sin(a) * 104, math.cos(a) * 104
        # spherical tanks sit on the first terrace, ringed with a coloured band and legs
        sphere(g, f"Tank_{k}", 13, V(x, 22 + 17, z), "BONE")
        cyl(g, f"Tank_{k}_Band", 13.4, 3, V(x, 22 + 17, z), "SIGNAL" if k % 2 else "EMBER", seg=12)
        for j in range(4):
            b = j / 4 * 2 * math.pi + a
            cyl(g, f"Tank_{k}_Leg_{j}", 0.9, 10, V(x + math.sin(b) * 9, 22 + 5, z + math.cos(b) * 9), "CHAR", seg=6)
        sphere(g, f"Tank_{k}_Frost", 6, V(x, 22 + 28.5, z), "WHITE", seg=8, rings=4)
    return g


def spire(root, base_y):
    g = group("Spire", root)
    lights = []
    h = 250.0
    cone(g, "Spire_Core", 46, 16, h, V(0, base_y + h / 2, 0), "CEMENT", seg=8)
    cone(g, "Spire_Fins", 50, 0.5, h * 0.92, V(0, base_y + h * 0.46, 0), "BASALT", seg=4, rot=(0, 0, 45))
    # ring decks with lit windows
    for i in range(6):
        t = (i + 1) / 7
        y = base_y + h * t
        r = 46 + (16 - 46) * t
        cyl(g, f"Deck_{i}", r + 6, 3, V(0, y, 0), "CHAR", seg=8)
        cyl(g, f"Deck_{i}_Lights", r + 6.2, 1, V(0, y + 2, 0), "LAMP" if i % 2 else "GLOW", seg=8)
        cyl(g, f"Deck_{i}_Snow", r + 6.4, 0.6, V(0, y + 1.6, 0), "WHITE", seg=8)
        lights.append(("LAMP", V(r + 12, y, 0)))
    # vertical light seams up the four faces
    for k in range(4):
        a = k / 4 * 2 * math.pi + math.pi / 8
        box(g, f"Seam_{k}", S(2, h * 0.8, 2),
            V(math.sin(a) * 31, base_y + h * 0.42, math.cos(a) * 31), "ROVER_SKY",
            rot=(math.degrees(math.atan2(30, h)) * math.cos(a), 0, -math.degrees(math.atan2(30, h)) * math.sin(a)))
    top = base_y + h
    # crown: control ring, flare stack, aviation lights
    cyl(g, "Crown", 22, 10, V(0, top + 5, 0), "ROVER_NAVY", seg=8)
    cyl(g, "Crown_Glass", 22.3, 4, V(0, top + 6, 0), "AURORA", seg=8)
    cyl(g, "FlareStack", 3, 60, V(8, top + 40, 0), "BASALT", seg=6)
    cone(g, "Flare", 5, 0.5, 16, V(8, top + 78, 0), "SIGNAL", seg=6)
    cone(g, "Flare_Core", 2.5, 0.3, 10, V(8, top + 76, 0), "GLOW", seg=6)
    lights.append(("SIGNAL", V(8, top + 78, 0)))
    for k in range(4):
        a = k / 4 * 2 * math.pi
        box(g, f"AirLight_{k}", S(2, 2, 2), V(math.sin(a) * 22, top + 11, math.cos(a) * 22), "EMBER")
        lights.append(("EMBER", V(math.sin(a) * 25, top + 11, math.cos(a) * 25)))
    return g, lights, top


def satellites(root, base_y):
    """Four secondary towers on the diagonals, tied to the spire by sky bridges."""
    g = group("Satellites", root)
    lights = []
    for k in range(4):
        a = k / 4 * 2 * math.pi + math.pi / 4
        x, z = math.sin(a) * 96, math.cos(a) * 96
        h = 150.0 + 20 * (k % 2)
        cyl(g, f"Tower_{k}", 11, h, V(x, 22 + h / 2, z), "BASALT", seg=8)
        cyl(g, f"Tower_{k}_Cap", 13, 6, V(x, 22 + h + 3, z), "ROVER_NAVY", seg=8)
        cyl(g, f"Tower_{k}_Snow", 13.3, 1, V(x, 22 + h + 6.4, z), "WHITE", seg=8)
        for j in range(5):
            cyl(g, f"Tower_{k}_Band_{j}", 11.3, 1.2, V(x, 22 + 20 + j * 26, z), "LAMP", seg=8)
        box(g, f"Tower_{k}_Beacon", S(2, 2, 2), V(x, 22 + h + 8, z), "EMBER")
        lights.append(("EMBER", V(x, 22 + h + 10, z)))
        # sky bridge to the spire at 120 m
        y = 120.0
        mx, mz = math.sin(a) * 66, math.cos(a) * 66
        o = box(g, f"Bridge_{k}", S(6, 5, 52), V(mx, y, mz), "CEMENT")
        o.rotation_euler = Euler((0, 0, -a))
        o2 = box(g, f"Bridge_{k}_Glass", S(6.2, 1.5, 50), V(mx, y + 0.5, mz), "GLOW")
        o2.rotation_euler = Euler((0, 0, -a))
    return g, lights


def apron(root):
    g = group("Apron", root)
    lights = []
    # four landing pads on the ground around the podium, between the diagonals
    for k in range(4):
        a = k / 4 * 2 * math.pi + math.pi / 4
        x, z = math.sin(a) * 150, math.cos(a) * 150
        cyl(g, f"Pad_{k}", 18, 1.0, V(x, 0.5, z), "CHAR", seg=12)
        cyl(g, f"Pad_{k}_Ring", 16, 1.1, V(x, 0.55, z), "SIGNAL", seg=12)
        cyl(g, f"Pad_{k}_Inner", 14.5, 1.2, V(x, 0.6, z), "CHAR", seg=12)
        box(g, f"Pad_{k}_H1", S(2.5, 1.3, 12), V(x - 4, 0.65, z), "WHITE")
        box(g, f"Pad_{k}_H2", S(2.5, 1.3, 12), V(x + 4, 0.65, z), "WHITE")
        box(g, f"Pad_{k}_H3", S(6, 1.3, 2.5), V(x, 0.65, z), "WHITE")
        marker(g, f"LandingPad_{k}", V(x, 1.1, z))
        lights.append(("SIGNAL", V(x, 4, z)))
        # pipeline from pad to podium
        px, pz = math.sin(a) * 128, math.cos(a) * 128
        o = cyl(g, f"Pipe_{k}", 1.4, 40, V(px, 2, pz), "ASH", seg=6)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(V(math.sin(a), 0, math.cos(a))))
    return g, lights


def main():
    a = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = group("Depot")
    _, l1, deck = podium(root)
    tanks(root, deck)
    _, l2, top = spire(root, deck)
    _, l4 = satellites(root, deck)
    _, l3 = apron(root)
    lights = l1 + l2 + l3 + l4
    for i, (key, p) in enumerate(lights):
        marker(root, f"Light_{key}_{i}", p)
    marker(root, "Rover_Stop", V(0, 0, 135))      # in front of the gate
    root.rotation_euler = Euler((0, 0, math.radians(180)))
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    if a.glb:
        bpy.ops.export_scene.gltf(filepath=a.glb, export_extras=True)
    print(f"DEPOT tris={tris} top={top + 86:.0f} m lights={len(lights)}")


if __name__ == "__main__":
    main()
