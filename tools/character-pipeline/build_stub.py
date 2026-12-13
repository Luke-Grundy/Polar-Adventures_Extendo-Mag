"""Build a rigged low-poly crew stub for Polar Adventures.

Run with Blender 5.2:
    blender -b -P build_stub.py -- --role scientist --out crew_scientist.blend
or with the `bpy` pip module (5.2.x):
    python build_stub.py --role engineer --out crew_engineer.blend

What you get:
  * One mesh, rigidly skinned (each part 100% on one bone), so it never
    stretches and reads cleanly at ~76 px tall.
  * A humanoid armature with Mixamo-style bone names (Hips, Spine, LeftArm...)
    so Mixamo / Rigify / Godot retargeting can map it later.
  * Actions "Idle" (4 frames) and "Walk" (8 frames), keyed procedurally.
  * Material names end in a palette key (e.g. "M_coat") that the pixel
    renderer looks up in palettes.json.
Everything is generated here from primitives: no third-party assets.
"""
import sys, math, argparse
import bpy, bmesh
from mathutils import Matrix, Vector, Euler

ROLES = ("scientist", "historian", "engineer")


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--role", choices=ROLES, default="scientist")
    p.add_argument("--out", default=None, help=".blend path to save")
    p.add_argument("--glb", default=None, help="optional .glb export path")
    return p.parse_args(argv)


# ---------------------------------------------------------------- skeleton
# name: (head, tail, parent). Metres, character faces -Y, 1.75 m tall.
BONES = {
    "Hips":          ((0, 0, 0.95), (0, 0, 1.05), None),
    "Spine":         ((0, 0, 1.05), (0, 0, 1.25), "Hips"),
    "Spine1":        ((0, 0, 1.25), (0, 0, 1.45), "Spine"),
    "Neck":          ((0, 0, 1.45), (0, 0, 1.53), "Spine1"),
    "Head":          ((0, 0, 1.53), (0, 0, 1.78), "Neck"),
}
for side, sx in (("Left", 1), ("Right", -1)):
    BONES.update({
        f"{side}Shoulder": ((0.05 * sx, 0, 1.42), (0.25 * sx, 0, 1.42), "Spine1"),
        f"{side}Arm":      ((0.27 * sx, 0, 1.42), (0.29 * sx, 0, 1.15), f"{side}Shoulder"),
        f"{side}ForeArm":  ((0.29 * sx, 0, 1.15), (0.30 * sx, -0.02, 0.92), f"{side}Arm"),
        f"{side}Hand":     ((0.30 * sx, -0.02, 0.92), (0.30 * sx, -0.03, 0.82), f"{side}ForeArm"),
        f"{side}UpLeg":    ((0.10 * sx, 0, 0.95), (0.10 * sx, 0, 0.50), "Hips"),
        f"{side}Leg":      ((0.10 * sx, 0, 0.50), (0.10 * sx, 0.02, 0.09), f"{side}UpLeg"),
        f"{side}Foot":     ((0.10 * sx, 0.02, 0.09), (0.10 * sx, -0.12, 0.03), f"{side}Leg"),
    })


# ---------------------------------------------------------------- mesh kit
class Kit:
    """Accumulates primitives into one bmesh, tracking bone + material."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []          # palette keys, index = material slot
        self.groups = {}        # bone -> [vert indices] (filled at end)
        self.layer = self.bm.verts.layers.int.new("bone")

    def _slot(self, key):
        if key not in self.mats:
            self.mats.append(key)
        return self.mats.index(key)

    def _tag(self, verts, bone, mat):
        slot = self._slot(mat)
        faces = {f for v in verts for f in v.link_faces}
        for f in faces:
            f.material_index = slot
            f.smooth = False
        for v in verts:
            v[self.layer] = list(BONES).index(bone)

    def box(self, bone, mat, center, size, taper=1.0, rot=(0, 0, 0)):
        """Box; taper scales the top face (x and y) relative to bottom."""
        m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = r["verts"]
        for v in verts:
            t = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * t, v.co.y * size[1] * t, v.co.z * size[2]))
            v.co = m @ v.co
        self._tag(verts, bone, mat)
        return verts

    def cyl(self, bone, mat, center, r1, r2, depth, seg=8, rot=(0, 0, 0), scale=(1, 1, 1)):
        m = (Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
             @ Matrix.Diagonal((*scale, 1)))
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=seg,
                                  radius1=r1, radius2=r2, depth=depth, matrix=m)
        self._tag(r["verts"], bone, mat)
        return r["verts"]

    def ball(self, bone, mat, center, radius, scale=(1, 1, 1), seg=10, rings=6):
        m = Matrix.Translation(center) @ Matrix.Diagonal((*scale, 1))
        r = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings,
                                      radius=radius, matrix=m)
        self._tag(r["verts"], bone, mat)
        return r["verts"]

    def limb(self, bone, mat, r1, r2, pad=0.0, seg=8, scale=(1, 1, 1)):
        """Tapered cylinder along a bone's head->tail."""
        h, t, _ = BONES[bone]
        h, t = Vector(h), Vector(t)
        d = t - h
        center = (h + t) / 2
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_euler()
        # create_cone: radius1 at -depth/2 (=head side after rotation), radius2 at tail
        return self.cyl(bone, mat, center, r1, r2, d.length + pad, seg=seg, rot=rot, scale=scale)


def body(k, role):
    """Shared base body: arctic layers everywhere, so the base is a parka."""
    top = {"scientist": "parka", "historian": "coat", "engineer": "suit"}[role]
    legs = {"scientist": "pants", "historian": "pants", "engineer": "suit"}[role]
    # torso: bulky parka block, slightly tapered to shoulders
    k.box("Spine", top, (0, 0, 1.17), (0.38, 0.24, 0.26), taper=1.0)
    k.box("Spine1", top, (0, 0, 1.36), (0.40, 0.25, 0.20), taper=0.92)
    k.box("Hips", legs, (0, 0, 1.00), (0.34, 0.22, 0.14))
    # neck + head
    k.cyl("Neck", "skin", (0, 0, 1.49), 0.06, 0.06, 0.08, seg=6)
    k.box("Head", "skin", (0, -0.005, 1.63), (0.18, 0.20, 0.22), taper=0.95)
    k.box("Head", "skin", (0, -0.10, 1.62), (0.04, 0.03, 0.05))           # nose
    for sx in (1, -1):
        k.box("Head", "eye", (0.045 * sx, -0.103, 1.655), (0.03, 0.01, 0.025))
        side = "Left" if sx > 0 else "Right"
        # arms: puffy sleeves, gloves
        k.limb(f"{side}Arm", top, 0.075, 0.065, pad=0.06)
        k.limb(f"{side}ForeArm", top, 0.065, 0.055, pad=0.02)
        k.box(f"{side}Hand", "glove", (0.30 * sx, -0.03, 0.86), (0.08, 0.09, 0.12))
        # legs + boots
        k.limb(f"{side}UpLeg", legs, 0.085, 0.07, pad=0.04)
        k.limb(f"{side}Leg", legs, 0.07, 0.06, pad=0.02)
        k.box(f"{side}Foot", "boot", (0.10 * sx, -0.03, 0.07), (0.12, 0.26, 0.14))
        k.box(f"{side}Foot", "boot", (0.10 * sx, -0.03, 0.01), (0.13, 0.27, 0.02))  # sole


def gear(k, role):
    if role == "scientist":
        # fur-trimmed hood down around the neck, goggles on forehead, sample case
        k.cyl("Spine1", "fur", (0, 0.01, 1.47), 0.17, 0.15, 0.07, seg=10)
        k.box("Head", "hair", (0, 0.02, 1.75), (0.19, 0.20, 0.05))
        k.box("Head", "hair", (0, 0.07, 1.67), (0.19, 0.08, 0.14))
        k.box("Head", "goggle", (0, -0.095, 1.71), (0.19, 0.03, 0.04))
        k.box("Spine", "accent", (0, -0.125, 1.17), (0.06, 0.01, 0.28))      # zip stripe
        k.box("RightHand", "case", (-0.32, -0.04, 0.74), (0.06, 0.24, 0.17))  # sample case
    elif role == "historian":
        # long duffle coat skirt, scarf, ushanka, satchel strap + bag, book
        k.box("Hips", "coat", (0, 0, 0.78), (0.40, 0.27, 0.36), taper=0.88)
        k.cyl("Neck", "scarf", (0, 0, 1.48), 0.11, 0.10, 0.07, seg=8)
        k.box("Spine1", "scarf", (0.06, -0.13, 1.33), (0.06, 0.02, 0.18))
        k.box("Head", "hat", (0, 0.0, 1.76), (0.22, 0.23, 0.08))
        for sx in (1, -1):
            k.box("Head", "hat", (0.11 * sx, 0.0, 1.66), (0.03, 0.18, 0.14))   # ear flaps
        k.box("Spine1", "strap", (0, -0.13, 1.28), (0.05, 0.01, 0.42), rot=(0, math.radians(40), 0))
        k.box("Hips", "satchel", (-0.21, -0.04, 0.95), (0.06, 0.20, 0.16))
        k.box("LeftHand", "book", (0.32, -0.06, 0.84), (0.04, 0.14, 0.18))
        k.box("Head", "hair", (0, 0.03, 1.60), (0.185, 0.17, 0.08))           # beard/hair back
    else:  # engineer
        # coveralls with reflective bands, hard hat, tool belt, wrench
        k.box("Head", "hardhat", (0, 0.0, 1.765), (0.21, 0.23, 0.07), taper=0.85)
        k.box("Head", "hardhat", (0, -0.03, 1.735), (0.23, 0.28, 0.015))      # brim
        k.box("Hips", "belt", (0, 0, 1.05), (0.36, 0.24, 0.05))
        k.box("Hips", "tools", (0.18, -0.06, 1.0), (0.05, 0.10, 0.10))
        for sx in (1, -1):
            side = "Left" if sx > 0 else "Right"
            k.cyl(f"{side}Leg", "reflect", (0.10 * sx, 0.01, 0.30), 0.072, 0.072, 0.04, seg=8)
        k.box("Spine", "reflect", (0, 0, 1.22), (0.385, 0.245, 0.04))
        k.box("RightHand", "wrench", (-0.31, -0.05, 0.72), (0.025, 0.04, 0.24))
        k.box("Head", "hair", (0, 0.07, 1.64), (0.185, 0.08, 0.10))


# ---------------------------------------------------------------- assembly
def make_material(key):
    """Mix(Diffuse white, Emission id) controlled by node 'PASS' for the renderer.
    The viewport colour is a neutral preview; real colours live in palettes.json."""
    m = bpy.data.materials.new(f"M_{key}")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse"); bsdf.name = "LIGHT"
    bsdf.inputs["Color"].default_value = (0.8, 0.8, 0.8, 1)
    emi = nt.nodes.new("ShaderNodeEmission"); emi.name = "ID"
    mix = nt.nodes.new("ShaderNodeMixShader"); mix.name = "PASS"
    mix.inputs[0].default_value = 0.0
    nt.links.new(bsdf.outputs[0], mix.inputs[1])
    nt.links.new(emi.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])
    m["palette_key"] = key
    return m


def build(role):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    k = Kit()
    body(k, role)
    gear(k, role)

    mesh = bpy.data.meshes.new(f"crew_{role}")
    layer = k.bm.verts.layers.int.get("bone")
    vert_bone = [v[layer] for v in k.bm.verts]
    k.bm.to_mesh(mesh)
    k.bm.free()
    obj = bpy.data.objects.new(f"crew_{role}", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for key in k.mats:
        mesh.materials.append(make_material(key))
    names = list(BONES)
    for i, n in enumerate(names):
        idx = [vi for vi, b in enumerate(vert_bone) if b == i]
        vg = obj.vertex_groups.new(name=n)
        if idx:
            vg.add(idx, 1.0, "REPLACE")

    # armature
    arm_data = bpy.data.armatures.new(f"rig_{role}")
    rig = bpy.data.objects.new(f"rig_{role}", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (h, t, parent) in BONES.items():
        b = arm_data.edit_bones.new(n)
        b.head, b.tail = h, t
        b.roll = 0.0
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = (Vector(arm_data.edit_bones[parent].tail) - Vector(h)).length < 1e-4
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.parent = rig
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    animate(rig)
    return rig, obj


# ---------------------------------------------------------------- actions
def key_pose(rig, frame, pose, hips_z=0.0):
    for pb in rig.pose.bones:
        pb.rotation_euler = Euler((0, 0, 0))
        pb.location = Vector((0, 0, 0))
    for name, rot in pose.items():
        rig.pose.bones[name].rotation_euler = Euler([math.radians(a) for a in rot])
    # bone-local Y is "up" for the Hips bone, so lift along local Y
    rig.pose.bones["Hips"].location = Vector((0, hips_z, 0))
    for pb in rig.pose.bones:
        pb.keyframe_insert("rotation_euler", frame=frame)
        pb.keyframe_insert("location", frame=frame)


def new_action(rig, name, n_frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    act["frames"] = n_frames
    return act


def animate(rig):
    # Idle: 4-frame breathing bob
    new_action(rig, "Idle", 4)
    for f in range(4):
        s = math.sin(f / 4 * 2 * math.pi)
        key_pose(rig, f + 1, {
            "Spine1": (2 * s, 0, 0),
            "Head": (-1.5 * s, 0, 0),
            "LeftArm": (0, 0, 4 + 1.5 * s), "RightArm": (0, 0, -4 - 1.5 * s),
        }, hips_z=-0.008 * (1 - s) * 0.5)
    # Walk: 8 frames, contact/down/pass/up x2
    new_action(rig, "Walk", 8)
    for f in range(8):
        ph = f / 8 * 2 * math.pi
        sw = math.sin(ph)                     # +: left leg forward
        bob = -abs(math.cos(ph))              # lowest on contact frames
        lk = max(0.0, -math.sin(ph + 0.6))    # knee bend while leg trails/passes
        rk = max(0.0, math.sin(ph + 0.6))
        key_pose(rig, f + 1, {
            "LeftUpLeg": (-22 * sw, 0, 0), "RightUpLeg": (22 * sw, 0, 0),
            "LeftLeg": (40 * lk, 0, 0), "RightLeg": (40 * rk, 0, 0),
            "LeftFoot": (-10 * lk, 0, 0), "RightFoot": (-10 * rk, 0, 0),
            "LeftArm": (24 * sw, 0, 4), "RightArm": (-24 * sw, 0, -4),
            "LeftForeArm": (-15 - 10 * max(0, sw), 0, 0),
            "RightForeArm": (-15 - 10 * max(0, -sw), 0, 0),
            "Spine": (3, 4 * sw, 0), "Spine1": (0, -6 * sw, 0),
        }, hips_z=0.025 * bob)
    for act in bpy.data.actions:
        for fc in getattr(act, "fcurves", []):
            for kp in fc.keyframe_points:
                kp.interpolation = "CONSTANT"
    rig.animation_data.action = bpy.data.actions["Idle"]


if __name__ == "__main__":
    a = parse_args()
    rig, obj = build(a.role)
    out = a.out or f"crew_{a.role}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=bpy.path.abspath(out) if out.startswith("//") else out)
    if a.glb:
        bpy.ops.export_scene.gltf(filepath=a.glb, export_animations=True,
                                  export_animation_mode="ACTIONS")
    print(f"built {a.role}: {len(obj.data.vertices)} verts, {len(rig.data.bones)} bones -> {out}")
