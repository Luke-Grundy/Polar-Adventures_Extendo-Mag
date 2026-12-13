"""Expedition rover at mining haul-truck scale, with a walk-in cabin.

    blender -b -P build_rover.py -- --out source_art/rover/rover.blend --glb assets/models/props/rover.glb
    (or: python build_rover.py ... with `pip install bpy==5.2.5`)

Look: Luke's blue 8x8 arctic truck scaled up to haul-truck size (~14 x 8 x 7.5 m, 3.6 m wheels).
Cabin mood: a cramped, industrial, retro-futurist bridge (boxy CRT monitors, banks of chunky
toggles, ribbed ceiling with pipes, dim practical lamps). Original design, built from boxes.

Faces +Z, origin at ground centre, 1 unit = 1 m. Materials are named after Art & Design palette
constants (world/props/art_palette.gd) and carry that colour. Named empties for the game:
  Exterior_CabShell    roof + upper cab walls: hide for the interior camera
  Cam_Interior(_Target) over-the-shoulder camera spot and look target inside the cabin
  Seat_Pilot, Seat_Copilot, Station_Nav, Station_Engineer   crew spots (feet position)
  Door_Exit            outside the side hatch, where crew step off at stops
  Screen_Wall, Screen_Diag   quads for SubViewport UIs (wall screen, diagnostics)
  Light_<colour>_<n>   practical lamp positions (the Godot helper adds OmniLights)
"""
import sys, math, argparse
import bpy
from mathutils import Vector, Euler

PAL = {
    "VOID": "0b1026", "ABYSS": "141d3f", "STORM": "1d2b53", "DUSK": "2b3f73",
    "CHAR": "2c303b", "BASALT": "474d5b", "CEMENT": "6b7180", "ASH": "9499a3", "BONE": "c3c1ba",
    "COAL": "262230", "SHALE": "433a4a", "FLINT": "6a5e6b",
    "EMBER": "c4472f", "SIGNAL": "f08a3c", "LAMP": "ffc56b", "GLOW": "ffe9b0",
    "DEEPGREEN": "147a63", "AURORA": "2fd18a", "MINT": "9df5c4",
    "ROVER_NAVY": "235f80", "ROVER": "3d9cc4", "ROVER_SKY": "8fd0e8", "WHITE": "ebf3fa",
}

# cabin box (interior, metres)
CAB_X = 3.2
CAB_FLOOR = 3.0
CAB_CEIL = 5.6
CAB_Z0, CAB_Z1 = 1.8, 6.0


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--glb", default=None)
    return p.parse_args(argv)


def mat(key):
    m = bpy.data.materials.get(key)
    if m:
        return m
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    h = PAL[key]
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = 1.0
    if key in ("LAMP", "GLOW", "AURORA", "MINT", "SIGNAL", "EMBER") :
        m["screen_or_lamp"] = True
    return m


def group(name, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    if parent:
        e.parent = parent
    return e


def box(parent, name, size, pos, key, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat(key))
    o.parent = parent
    return o


def cyl(parent, name, r, depth, pos, key, rot=(0, 0, 0), seg=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=depth, location=pos,
                                        rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat(key))
    o.parent = parent
    return o


def marker(parent, name, pos, rot=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "ARROWS"
    e.location = pos
    e.rotation_euler = Euler([math.radians(a) for a in rot])
    bpy.context.scene.collection.objects.link(e)
    e.parent = parent
    return e


# Blender is Z-up, Y-forward(-Y). We build in Blender axes: X right, Y = -forward... simpler:
# build with Blender +Y as the truck's front; glTF export (+Y up) maps Blender +Y -> glTF -Z,
# so we mirror at the end by rotating the root 180 deg about Z so the front ends up at glTF +Z.
def V(x, y_up, z_fwd):
    """Game coords (x right, y up, z forward) -> Blender (x, y=z_fwd, z=y_up)."""
    return (x, z_fwd, y_up)


def S(sx, sy_up, sz_fwd):
    return (sx, sz_fwd, sy_up)


def exterior(root):
    ext = group("Exterior", root)
    shell = group("Exterior_CabShell", root)
    # wheels: 4 axles, 3.6 m tyres with hub
    for side in (-1, 1):
        for i, z in enumerate((4.7, 1.6, -1.6, -4.7)):
            cyl(ext, f"Tyre_{side}_{i}", 1.8, 1.5, V(side * 3.35, 1.8, z), "CHAR", rot=(0, 90, 0), seg=14)
            cyl(ext, f"Hub_{side}_{i}", 0.75, 1.54, V(side * 3.35, 1.8, z), "BONE", rot=(0, 90, 0), seg=10)
            for k in range(7):  # chunky tread blocks around the tyre
                a = k / 7 * 2 * math.pi
                box(ext, f"Tread_{side}_{i}_{k}", S(1.52, 0.35, 0.5),
                    V(side * 3.35, 1.8 + math.sin(a) * 1.78, z + math.cos(a) * 1.78), "COAL",
                    rot=(-math.degrees(a), 0, 0))
    # chassis, grey belly skirt, axle housings
    box(ext, "Chassis", S(4.6, 1.1, 13.0), V(0, 2.3, 0), "BASALT")
    box(ext, "Skirt", S(6.0, 1.0, 11.6), V(0, 3.0, -0.2), "CEMENT")
    # rear hab module
    box(ext, "Hab", S(7.0, 3.4, 8.4), V(0, 5.2, -2.6), "ROVER")
    box(ext, "Hab_Stripe", S(7.04, 0.25, 8.2), V(0, 4.0, -2.6), "WHITE")
    box(ext, "Hab_RoofEdge", S(7.0, 0.2, 8.4), V(0, 6.95, -2.6), "ROVER_SKY")
    for side in (-1, 1):
        for i, z in enumerate((-0.4, -2.2, -4.0)):
            box(ext, f"Porthole_{side}_{i}", S(0.06, 0.7, 0.9), V(side * 3.52, 5.5, z), "ABYSS")
    box(ext, "RoofRack", S(5.0, 0.35, 5.0), V(0, 7.2, -3.4), "CHAR")
    for i in range(4):
        box(ext, f"RoofCrate_{i}", S(1.0, 0.7, 1.0), V(-1.8 + i * 1.2, 7.7, -4.2), ["EMBER", "SIGNAL", "ROVER_NAVY", "CEMENT"][i])
    cyl(ext, "Antenna", 0.05, 3.5, V(2.8, 8.9, -5.8), "BONE", seg=6)
    cyl(ext, "Dish", 0.8, 0.15, V(-2.4, 7.8, -1.2), "ASH", rot=(60, 0, 0), seg=12)
    # front cab: lower walls stay visible; upper walls + roof are the removable shell
    box(ext, "Cab_FloorBlock", S(7.0, 0.5, 4.6), V(0, CAB_FLOOR - 0.25, 3.9), "ROVER_NAVY")
    for side in (-1, 1):
        box(ext, f"Cab_LowerWall_{side}", S(0.3, 1.0, 4.4), V(side * 3.45, CAB_FLOOR + 0.5, 3.9), "ROVER")
        box(shell, f"Cab_UpperWall_{side}", S(0.3, 1.6, 4.4), V(side * 3.45, CAB_FLOOR + 1.8, 3.9), "ROVER")
        box(shell, f"Cab_SideWindow_{side}", S(0.34, 0.8, 2.0), V(side * 3.45, CAB_FLOOR + 1.6, 4.4), "ABYSS")
    box(shell, "Cab_Roof", S(7.0, 0.35, 4.6), V(0, CAB_CEIL + 0.17, 3.9), "ROVER")
    box(shell, "Cab_LightBar", S(4.0, 0.25, 0.3), V(0, CAB_CEIL + 0.5, 5.8), "GLOW")
    # sloped nose + windscreen band (front wall of the cabin)
    box(ext, "Nose", S(7.0, 1.4, 1.6), V(0, CAB_FLOOR + 0.4, 6.7), "ROVER", rot=(0, 0, 0))
    box(shell, "Windscreen_Frame", S(7.0, 2.2, 0.3), V(0, CAB_FLOOR + 1.6, 6.15), "ROVER_NAVY", rot=(-18, 0, 0))
    box(shell, "Windscreen", S(6.2, 1.4, 0.34), V(0, CAB_FLOOR + 1.75, 6.17), "ABYSS", rot=(-18, 0, 0))
    box(ext, "Bumper", S(7.6, 0.6, 0.6), V(0, 2.4, 7.0), "CHAR")
    for side in (-1, 1):
        box(ext, f"Headlight_{side}", S(0.7, 0.5, 0.1), V(side * 2.6, 3.3, 7.52), "GLOW")
        box(ext, f"Mirror_{side}", S(0.15, 1.0, 0.5), V(side * 3.95, CAB_FLOOR + 2.0, 5.6), "CHAR")
    # side hatch + ladder (crew exit, right side)
    box(ext, "Hatch", S(0.1, 2.0, 1.1), V(3.52, CAB_FLOOR + 1.0, 2.4), "ROVER_NAVY")
    box(ext, "Hatch_Lamp", S(0.12, 0.15, 0.3), V(3.55, CAB_FLOOR + 2.15, 2.4), "SIGNAL")
    for i in range(5):
        box(ext, f"Ladder_{i}", S(0.08, 0.06, 0.9), V(3.7, 0.5 + i * 0.55, 2.4), "ASH")
    box(ext, "Emblem", S(0.06, 0.8, 0.8), V(3.53, 5.4, -5.6), "EMBER")


def interior(root):
    inn = group("Interior", root)
    lights = []
    # floor, back bulkhead, inner wall faces (thin, so the shell can be hidden)
    box(inn, "Floor", S(6.4, 0.1, 4.2), V(0, CAB_FLOOR + 0.05, 3.9), "SHALE")
    for i in range(6):  # floor grating strips
        box(inn, f"Grate_{i}", S(6.2, 0.02, 0.08), V(0, CAB_FLOOR + 0.11, 2.2 + i * 0.7), "COAL")
    box(inn, "Bulkhead", S(6.4, 2.6, 0.2), V(0, CAB_FLOOR + 1.3, CAB_Z0 - 0.1), "BASALT")
    box(inn, "Bulkhead_Door", S(1.1, 2.1, 0.06), V(-2.2, CAB_FLOOR + 1.05, CAB_Z0 + 0.02), "CHAR")
    box(inn, "Bulkhead_DoorLamp", S(0.25, 0.12, 0.06), V(-2.2, CAB_FLOOR + 2.25, CAB_Z0 + 0.04), "EMBER")
    lights.append(("EMBER", V(-2.2, CAB_FLOOR + 2.25, CAB_Z0 + 0.3)))
    # ceiling ribs + pipes (stay with the interior so the cabin still reads cramped)
    for i in range(5):
        box(inn, f"Rib_{i}", S(6.4, 0.18, 0.15), V(0, CAB_CEIL - 0.1, 2.2 + i * 0.9), "CHAR")
    for x, r, key in ((-2.4, 0.09, "CEMENT"), (-2.1, 0.06, "EMBER"), (2.3, 0.11, "ASH"), (2.65, 0.06, "DEEPGREEN")):
        cyl(inn, f"Pipe_{x}", r, 4.2, V(x, CAB_CEIL - 0.3, 3.9), key, rot=(90, 0, 0), seg=6)
    # wall screen on the bulkhead (live solar system UI goes here)
    box(inn, "Screen_Wall_Frame", S(2.6, 1.5, 0.25), V(0.9, CAB_FLOOR + 1.6, CAB_Z0 + 0.12), "CHAR")
    box(inn, "Screen_Wall", S(2.3, 1.25, 0.02), V(0.9, CAB_FLOOR + 1.6, CAB_Z0 + 0.26), "DEEPGREEN")
    lights.append(("AURORA", V(0.9, CAB_FLOOR + 1.6, CAB_Z0 + 0.9)))
    # front console along the windscreen: three deep CRT monitors and switch decks
    box(inn, "Console", S(6.0, 1.0, 0.9), V(0, CAB_FLOOR + 0.5, 5.4), "BASALT")
    box(inn, "Console_Top", S(6.0, 0.12, 1.0), V(0, CAB_FLOOR + 1.02, 5.35), "CHAR", rot=(12, 0, 0))
    for i, x in enumerate((-2.0, 0.0, 2.0)):
        box(inn, f"CRT_{i}", S(0.9, 0.75, 0.8), V(x, CAB_FLOOR + 1.5, 5.55), "CEMENT")
        box(inn, f"CRT_{i}_Glass", S(0.7, 0.55, 0.04), V(x, CAB_FLOOR + 1.5, 5.13), "AURORA" if i != 1 else "SIGNAL")
        lights.append(("AURORA" if i != 1 else "SIGNAL", V(x, CAB_FLOOR + 1.5, 4.7)))
        for k in range(6):  # toggle switches
            box(inn, f"Toggle_{i}_{k}", S(0.06, 0.1, 0.06), V(x - 0.4 + k * 0.16, CAB_FLOOR + 1.12, 5.0), "BONE")
        box(inn, f"Indicator_{i}", S(0.5, 0.05, 0.05), V(x, CAB_FLOOR + 1.1, 4.9), "EMBER" if i == 1 else "LAMP")
    # seats
    for name, x in (("Pilot", -1.3), ("Copilot", 1.3)):
        box(inn, f"Seat_{name}_Base", S(0.7, 0.5, 0.7), V(x, CAB_FLOOR + 0.3, 4.3), "COAL")
        box(inn, f"Seat_{name}_Back", S(0.7, 0.9, 0.15), V(x, CAB_FLOOR + 0.95, 3.95), "SHALE", rot=(-10, 0, 0))
        marker(inn, f"Seat_{name}", V(x, CAB_FLOOR + 0.1, 4.6), rot=(0, 0, 0))
    # side wall switch banks (left: engineering, right: comms) + diagnostics screen
    for side in (-1, 1):
        box(inn, f"SwitchBank_{side}", S(0.35, 1.2, 2.4), V(side * 3.0, CAB_FLOOR + 1.4, 3.6), "BASALT")
        for r in range(4):
            for c in range(7):
                key = "BONE" if (r + c) % 3 else ("LAMP" if side < 0 else "AURORA")
                box(inn, f"Switch_{side}_{r}_{c}", S(0.08, 0.1, 0.1),
                    V(side * 2.8, CAB_FLOOR + 1.0 + r * 0.25, 2.7 + c * 0.3), key)
    box(inn, "Screen_Diag_Frame", S(0.2, 0.8, 1.1), V(-2.85, CAB_FLOOR + 2.25, 4.6), "CHAR")
    box(inn, "Screen_Diag", S(0.02, 0.6, 0.9), V(-2.74, CAB_FLOOR + 2.25, 4.6), "SIGNAL")
    lights.append(("SIGNAL", V(-2.2, CAB_FLOOR + 2.25, 4.6)))
    # centre nav table with a flat CRT map
    box(inn, "NavTable", S(1.4, 0.9, 1.0), V(0, CAB_FLOOR + 0.45, 2.9), "BASALT")
    box(inn, "NavTable_Map", S(1.2, 0.04, 0.8), V(0, CAB_FLOOR + 0.92, 2.9), "AURORA")
    lights.append(("MINT", V(0, CAB_FLOOR + 1.6, 2.9)))
    # overhead lamps (dim, warm)
    for i, z in enumerate((2.6, 4.4)):
        box(inn, f"Lamp_{i}", S(0.8, 0.08, 0.25), V(0, CAB_CEIL - 0.2, z), "LAMP")
        lights.append(("LAMP", V(0, CAB_CEIL - 0.45, z)))
    marker(inn, "Station_Nav", V(0, CAB_FLOOR + 0.1, 2.2))
    marker(inn, "Station_Engineer", V(-2.4, CAB_FLOOR + 0.1, 3.4), rot=(0, 0, 0))
    for i, (key, p) in enumerate(lights):
        marker(inn, f"Light_{key}_{i}", p)
    return inn


def main():
    a = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = group("Rover")
    exterior(root)
    interior(root)
    # cabin camera spot: high in the back corner behind the copilot seat, looking forward over
    # the seats, nav table and CRTs to the windscreen. Blender x is mirrored in Godot, so this is
    # Godot rover space (1.9, 5.0, 2.6) looking at (-0.9, 3.8, 5.6), matching CameraRig's
    # cabin_eye / cabin_look. It sits between Rib_0 (z 2.2) and Rib_1 (z 3.1), 0.14 m from the
    # nearest pipe, below the lamps' x range: keep the 1 m column above it free, because the
    # camera drops in through the open roof along it (tests/camera_check.gd checks this).
    marker(root, "Cam_Interior", V(-1.9, CAB_CEIL - 0.6, 2.6))
    marker(root, "Cam_Interior_Target", V(0.9, CAB_FLOOR + 0.8, 5.6))
    marker(root, "Door_Exit", V(4.6, 0.0, 2.4))
    # game front (+Z) is Blender +Y; glTF export maps Blender -Y to +Z, so turn the root around
    root.rotation_euler = Euler((0, 0, math.radians(180)))
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    if a.glb:
        bpy.ops.export_scene.gltf(filepath=a.glb, export_extras=True)
    print(f"ROVER tris={tris}")


if __name__ == "__main__":
    main()
