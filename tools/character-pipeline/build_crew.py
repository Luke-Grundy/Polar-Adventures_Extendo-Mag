"""Build a detailed crew member from a Quaternius Universal Base Character (CC0)
and retarget Mixamo animation clips onto it.

    blender -b -P build_crew.py -- --role engineer --quat "<Universal Base Characters[Standard] folder>" \
        --mixamo mixamo_base.glb --out crew_engineer.blend --glb crew_engineer.glb

What it does
  1. Imports the base body (glTF, UE-style skeleton: pelvis, spine_01, thigh_l...) + a hairstyle.
  2. Makes outfit layers as "shells" of the body: each body vertex is assigned to one layer
     (coat, pants, boots, gloves...) by its main bone and height, the layer copies those faces
     and pushes them out along the normal. Shells keep the body's skin weights, so they bend
     with the rig. Body faces under clothing are deleted.
  3. Adds role props (hard hat, goggles, scarf, case...) as small boxes weighted to one bone.
  4. Cuts everything to a PS1 budget (--tris, default 2000) and shrinks textures to 256/64 px,
     nearest-filtered: the Mega Man Legends look (few polys, detail painted in the texture).
  5. Retargets every action in --mixamo onto the Quaternius skeleton (world-space rotation
     deltas, hips translation scaled by leg length) and bakes them as actions.
Material names are palette keys (coat, pants, boot, glove, skin, hair...) for the toon shader.
"""
import sys, os, math, argparse, json
import bpy, bmesh
from mathutils import Vector, Matrix, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))

FAMILIES = {
    "HAND": ("hand_", "index_", "middle_", "ring_", "pinky_", "thumb_"),
    "FOOT": ("foot_", "ball_"),
    "LEG": ("thigh_", "calf_"),
    "ARM": ("upperarm_", "lowerarm_", "clavicle_"),
    "TORSO": ("spine_", "pelvis"),
    "HEAD": ("neck_", "Head"),
}

# layer: (palette key, families, zmin, zmax, offset m). First match wins.
ROLES = {
    "scientist": {
        "body": "Female", "hair": ["Hair_Buns"], "skin": "Light",
        "layers": [
            ("glove", ("HAND",), -9, 9, 0.012),
            ("boot", ("FOOT", "LEG"), -9, 0.30, 0.028),
            ("fur", ("TORSO", "HEAD"), 1.38, 1.50, 0.045),
            ("parka", ("TORSO", "ARM", "LEG"), 0.80, 1.38, 0.035),
            ("pants", ("LEG", "TORSO"), -9, 0.80, 0.016),
        ],
        "props": [("goggle", "Head", "brow", (1.08, 1.1, 0.22)),
                  ("case", "hand_r", "hand_below", (0.07, 0.26, 0.18))],
    },
    "historian": {
        "body": "Male", "hair": ["Hair_SimpleParted", "Hair_Beard"], "skin": "Dark",
        "layers": [
            ("glove", ("HAND",), -9, 9, 0.012),
            ("boot", ("FOOT", "LEG"), -9, 0.26, 0.026),
            ("scarf", ("TORSO", "HEAD"), 1.40, 1.55, 0.05),
            ("coat", ("TORSO", "ARM", "LEG"), 0.48, 1.40, 0.04),
            ("pants", ("LEG",), -9, 0.48, 0.016),
        ],
        "props": [("satchel", "pelvis", "hip_r", (0.07, 0.22, 0.18)),
                  ("book", "hand_l", "hand_below", (0.05, 0.16, 0.20))],
    },
    "engineer": {
        "body": "Male", "hair": ["Hair_Buzzed"], "skin": "Light",
        "layers": [
            ("glove", ("HAND",), -9, 9, 0.014),
            ("boot", ("FOOT", "LEG"), -9, 0.28, 0.028),
            ("reflect", ("TORSO",), 1.10, 1.16, 0.034),
            ("suit", ("TORSO", "ARM", "LEG"), 0.28, 1.50, 0.028),
        ],
        "props": [("hardhat", "Head", "top", (1.12, 1.12, 0.35)),
                  ("wrench", "hand_r", "hand_below", (0.03, 0.05, 0.26))],
    },
}

MIXAMO_MAP = {
    "Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03",
    "Neck": "neck_01", "Head": "Head",
}
for S, s in (("Left", "l"), ("Right", "r")):
    MIXAMO_MAP.update({
        f"{S}Shoulder": f"clavicle_{s}", f"{S}Arm": f"upperarm_{s}", f"{S}ForeArm": f"lowerarm_{s}",
        f"{S}Hand": f"hand_{s}", f"{S}UpLeg": f"thigh_{s}", f"{S}Leg": f"calf_{s}",
        f"{S}Foot": f"foot_{s}", f"{S}ToeBase": f"ball_{s}",
    })
    for f, q in (("Thumb", "thumb"), ("Index", "index"), ("Middle", "middle"), ("Ring", "ring"), ("Pinky", "pinky")):
        for i in (1, 2, 3):
            MIXAMO_MAP[f"{S}Hand{f}{i}"] = f"{q}_0{i}_{s}"


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--role", choices=list(ROLES), required=True)
    p.add_argument("--quat", required=True, help="unzipped 'Universal Base Characters[Standard]' folder")
    p.add_argument("--mixamo", default=None, help="glb/fbx with Mixamo-rig actions to retarget")
    p.add_argument("--palettes", default=os.path.join(HERE, "palettes.json"))
    p.add_argument("--tris", type=int, default=2000)
    p.add_argument("--tex", type=int, default=256, help="skin texture size")
    p.add_argument("--out", required=True)
    p.add_argument("--glb", default=None)
    return p.parse_args(argv)


def family(name):
    for fam, prefixes in FAMILIES.items():
        if name.startswith(prefixes):
            return fam
    return None


def import_gltf(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def srgb2lin(h):
    c = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def flat_material(key, hexcol):
    m = bpy.data.materials.get(key) or bpy.data.materials.new(key)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = srgb2lin(hexcol)
    b.inputs["Roughness"].default_value = 1.0
    nt.links.new(b.outputs[0], out.inputs[0])
    return m


def simplify_textured(mat, key, size):
    """Keep only the base colour texture, shrink it, nearest filter. Rename to palette key."""
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for inp in ("Normal", "Roughness", "Metallic"):
        for l in list(bsdf.inputs[inp].links):
            nt.links.remove(l)
    bsdf.inputs["Roughness"].default_value = 1.0
    bc = bsdf.inputs["Base Color"]
    if bc.links and bc.links[0].from_node.type == "TEX_IMAGE":
        tn = bc.links[0].from_node
        img = tn.image
        if img and img.size[0] > size:
            img.scale(size, size)
        if img:
            img.pack()
        tn.interpolation = "Closest"
    for n in list(nt.nodes):
        if n.type == "TEX_IMAGE" and not n.outputs[0].links:
            nt.nodes.remove(n)
    mat.name = key


def dominant_bones(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    dom = []
    for v in obj.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        dom.append(names[best.group] if best else None)
    return dom


def build_layers(body, layers, palette):
    mw = body.matrix_world
    dom = dominant_bones(body)
    me = body.data
    assign = [None] * len(me.vertices)
    for vi, v in enumerate(me.vertices):
        fam = family(dom[vi] or "")
        z = (mw @ v.co).z
        for li, (key, fams, zmin, zmax, off) in enumerate(layers):
            # arms/hands are horizontal in the T-pose, so height limits don't apply to them
            if fam in fams and (fam in ("ARM", "HAND") or zmin <= z < zmax):
                assign[vi] = li
                break
    offsets = [layers[a][4] if a is not None else 0.0 for a in assign]
    shells = []
    for li, (key, *_rest) in enumerate(layers):
        faces = [p.index for p in me.polygons
                 if sum(assign[i] == li for i in p.vertices) * 2 > len(p.vertices)]
        if not faces:
            continue
        sh = body.copy()
        sh.data = me.copy()
        sh.name = f"layer_{key}"
        bpy.context.scene.collection.objects.link(sh)
        bm = bmesh.new()
        bm.from_mesh(sh.data)
        bm.faces.ensure_lookup_table()
        bm.verts.ensure_lookup_table()
        # push out along the normal; per-vertex offset so neighbouring layers share seams
        moves = [v.normal * offsets[v.index] for v in bm.verts]
        for v, d in zip(bm.verts, moves):
            v.co += d
        keep = set(faces)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bm.to_mesh(sh.data)
        bm.free()
        sh.data.materials.clear()
        sh.data.materials.append(flat_material(key, palette[key][1]))
        shells.append(sh)
    # delete body faces that are fully covered
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    covered = [f for f in bm.faces if all(assign[v.index] is not None for v in f.verts)]
    bmesh.ops.delete(bm, geom=covered, context="FACES")
    bm.to_mesh(me)
    bm.free()
    return shells


def head_box(body):
    mw = body.matrix_world
    dom = dominant_bones(body)
    pts = [mw @ v.co for i, v in enumerate(body.data.vertices) if dom[i] == "Head"]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def add_prop(rig, key, bone, where, size, palette, hb):
    lo, hi = hb
    hc = (lo + hi) / 2
    hs = hi - lo
    if where == "top":
        center = Vector((hc.x, hc.y, hi.z - hs.z * 0.12))
        dims = Vector((hs.x * size[0], hs.y * size[1], hs.z * size[2]))
    elif where == "brow":
        center = Vector((hc.x, lo.y + hs.y * 0.12, lo.z + hs.z * 0.80))
        dims = Vector((hs.x * size[0], hs.y * 0.18, hs.z * size[2] * 0.6))
    else:
        b = rig.data.bones[bone]
        h = rig.matrix_world @ b.head_local
        if where == "hand_below":
            center = h + Vector((0, -0.02, -0.12))
        else:  # hip_r
            center = h + Vector((-0.2, 0.02, -0.02))
        dims = Vector(size)
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    o = bpy.context.active_object
    o.name = f"prop_{key}"
    o.scale = dims
    bpy.ops.object.transform_apply(scale=True)
    vg = o.vertex_groups.new(name=bone)
    vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    o.data.materials.append(flat_material(key, palette[key][1]))
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
    return o


def decimate_all(objs, target):
    tot = 0
    for o in objs:
        o.data.calc_loop_triangles()
        tot += len(o.data.loop_triangles)
    if tot <= target:
        return tot, tot
    ratio = target / tot
    for o in objs:
        if o.name.startswith("prop_"):
            continue
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("dec", "DECIMATE")
        m.ratio = ratio
        while o.modifiers[0].name != "dec":
            bpy.ops.object.modifier_move_up(modifier="dec")
        bpy.ops.object.modifier_apply(modifier="dec")
    n = 0
    for o in objs:
        o.data.calc_loop_triangles()
        n += len(o.data.loop_triangles)
    return tot, n


# ---------------------------------------------------------------- retarget
def world_rot(obj, m):
    return (obj.matrix_world @ m).to_3x3().normalized().to_quaternion()


def retarget(src, tgt, mapping):
    """Bake every action that animates `src` onto `tgt` (rotation deltas in world space)."""
    sb = {n.replace("mixamorig:", ""): b for n, b in ((b.name, b) for b in src.pose.bones)}
    pairs = {t: sb[s] for s, t in mapping.items() if s in sb and t in tgt.pose.bones}
    src_rest = {t: world_rot(src, p.bone.matrix_local) for t, p in pairs.items()}
    tgt_rest = {t: world_rot(tgt, tgt.data.bones[t].matrix_local) for t in pairs}
    hips_s = pairs["pelvis"]
    s_hip_rest = src.matrix_world @ hips_s.bone.head_local
    t_hip_rest = tgt.matrix_world @ tgt.data.bones["pelvis"].head_local
    scale = t_hip_rest.z / max(s_hip_rest.z, 1e-6)
    order = [b for b in tgt.pose.bones]          # pose.bones is parent-before-child
    tgt_inv = tgt.matrix_world.inverted()
    tgt.animation_data_create()
    src.animation_data_create()
    sc = bpy.context.scene
    made = []
    for act in list(bpy.data.actions):
        if act.get("retargeted"):
            continue
        src.animation_data.action = act
        if src.animation_data.action_slot is None and len(act.slots):
            src.animation_data.action_slot = act.slots[0]
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        new = bpy.data.actions.new(act.name)
        new["retargeted"] = True
        new.use_fake_user = True
        tgt.animation_data.action = new
        for pb in tgt.pose.bones:
            pb.rotation_mode = "QUATERNION"
        for f in range(f0, f1 + 1):
            sc.frame_set(f)
            pose = {}
            for pb in order:
                b = pb.bone
                if b.parent:
                    rel = b.parent.matrix_local.inverted() @ b.matrix_local
                    chain = pose[b.parent.name] @ rel
                else:
                    chain = b.matrix_local.copy()
                if pb.name in pairs:
                    sp = pairs[pb.name]
                    rs = world_rot(src, sp.matrix)
                    rw = rs @ src_rest[pb.name].inverted() @ tgt_rest[pb.name]
                    rot = (tgt_inv.to_3x3().normalized().to_quaternion() @ rw).to_matrix().to_4x4()
                    if pb.name == "pelvis":
                        sh = src.matrix_world @ sp.head
                        pos_w = t_hip_rest + (sh - s_hip_rest) * scale
                        pos = tgt_inv @ pos_w
                    else:
                        pos = chain.to_translation()
                    want = Matrix.Translation(pos) @ rot
                else:
                    want = chain
                pose[pb.name] = want
                if b.parent:
                    basis = (pose[b.parent.name] @ rel).inverted() @ want
                else:
                    basis = b.matrix_local.inverted() @ want
                pb.matrix_basis = basis
                pb.keyframe_insert("rotation_quaternion", frame=f - f0 + 1)
                if pb.name == "pelvis":
                    pb.keyframe_insert("location", frame=f - f0 + 1)
        made.append((new.name, f1 - f0 + 1))
    return made


def main():
    a = parse_args()
    cfg = ROLES[a.role]
    pal = json.load(open(a.palettes))
    palette = {**pal["shared"], **pal.get(a.role, {})}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    base = os.path.join(a.quat, "Base Characters", "Godot - UE", f"Superhero_{cfg['body']}_FullBody.gltf")
    objs = import_gltf(base)
    for o in list(objs):
        if o.name.startswith("Icosphere") or o.name.startswith("Eyebrows"):
            bpy.data.objects.remove(o, do_unlink=True)
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    rig.name = f"rig_{a.role}"
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.lower().startswith("superhero"))
    eyes = next((o for o in bpy.data.objects if o.name.startswith("Eyes")), None)
    # skin tone variant
    tex_dir = os.path.join(a.quat, "Base Characters", "Textures")
    simplify_textured(body.data.materials[0], "skin", a.tex)
    if cfg["skin"]:
        want = [f for f in os.listdir(tex_dir) if cfg["body"] in f and cfg["skin"][:4] in f and "Normal" not in f
                and "Rough" not in f]
        if want:
            tn = next(n for n in body.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
            img = bpy.data.images.load(os.path.join(tex_dir, want[0]))
            img.scale(a.tex, a.tex)
            img.pack()
            tn.image = img
    if eyes:
        simplify_textured(eyes.data.materials[0], "eye", 32)
    hb = head_box(body)
    # hair: "Origin at 0" meshes sit on the head in rest pose; weight them to Head
    hair_dir = os.path.join(a.quat, "Hairstyles", "Origin at 0", "glTF (Godot)")
    for hname in cfg["hair"]:
        for o in import_gltf(os.path.join(hair_dir, f"{hname}.gltf")):
            if o.type != "MESH":
                bpy.data.objects.remove(o, do_unlink=True)
                continue
            o.name = f"hair_{hname}"
            mw = o.matrix_world.copy()
            o.parent = rig
            o.matrix_world = mw
            o.vertex_groups.clear()
            vg = o.vertex_groups.new(name="Head")
            vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
            o.modifiers.new("Armature", "ARMATURE").object = rig
            # the kit tints hair in its own shader; use the palette hair colour instead
            o.data.materials.clear()
            o.data.materials.append(flat_material("hair", palette["hair"][1]))
    shells = build_layers(body, cfg["layers"], palette)
    props = [add_prop(rig, k, b, w, s, palette, hb) for k, b, w, s in cfg["props"]]
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    before, after = decimate_all(meshes, a.tris)
    made = []
    if a.mixamo:
        before_objs = set(bpy.data.objects)
        acts_before = set(bpy.data.actions)
        if a.mixamo.lower().endswith(".fbx"):
            bpy.ops.import_scene.fbx(filepath=a.mixamo)
        else:
            bpy.ops.import_scene.gltf(filepath=a.mixamo)
        new_objs = [o for o in bpy.data.objects if o not in before_objs]
        src = next(o for o in new_objs if o.type == "ARMATURE")
        for act in bpy.data.actions:
            if act in acts_before:
                act["retargeted"] = True     # skip anything that came with the base
        made = retarget(src, rig, MIXAMO_MAP)
        src_actions = [act for act in bpy.data.actions if not act.get("retargeted")]
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        for act in src_actions:
            bpy.data.actions.remove(act)
        for act in bpy.data.actions:
            if act.name.endswith(".001"):
                act.name = act.name[:-4]
        rig.animation_data.action = bpy.data.actions.get("idle") or (bpy.data.actions[0] if bpy.data.actions else None)
    for act in bpy.data.actions:                       # names the game expects
        act.name = {"walking": "walk", "running": "run"}.get(act.name, act.name)
    # drop unused detail maps, shrink anything still large, purge orphans
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        keep = set()
        if bsdf and bsdf.inputs["Base Color"].links:
            keep.add(bsdf.inputs["Base Color"].links[0].from_node)
        for n in list(nt.nodes):
            if n.type in ("TEX_IMAGE", "NORMAL_MAP") and n not in keep:
                nt.nodes.remove(n)
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    for img in bpy.data.images:
        if img.size[0] > a.tex:
            img.scale(a.tex, a.tex)
            img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    if a.glb:
        bpy.ops.export_scene.gltf(filepath=a.glb, export_animations=True, export_animation_mode="ACTIONS",
                                  export_image_format="AUTO")
    print(f"CREW {a.role}: {before} -> {after} tris, actions {made}")


if __name__ == "__main__":
    main()
