"""Import a rigged base character (glTF/GLB/FBX), cut it to a PS1-style poly
budget, and save a .blend ready for render_pixel.py.

    blender -b -P import_base.py -- --src Superhero_Male.gltf --tris 1500 --out base_male.blend \
        --anims UAL1.glb --height 1.75

  --src     the character file (e.g. Quaternius Universal Base Characters, CC0)
  --anims   optional extra files whose actions share the same skeleton
            (e.g. Quaternius Universal Animation Library); their actions are kept
            and the extra armatures/meshes are deleted
  --tris    target triangle count across all meshes (Mega Man Legends-era: ~800-2000)
  --height  rescale so the character stands this tall (metres)
"""
import sys, argparse, os
import bpy
from mathutils import Vector


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--src", required=True)
    p.add_argument("--anims", nargs="*", default=[])
    p.add_argument("--tris", type=int, default=1500)
    p.add_argument("--height", type=float, default=1.75)
    p.add_argument("--out", required=True)
    return p.parse_args(argv)


def load(path):
    before = set(bpy.data.objects)
    ext = os.path.splitext(path)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        raise SystemExit(f"unsupported: {path}")
    return [o for o in bpy.data.objects if o not in before]


def tri_count(objs):
    n = 0
    for o in objs:
        o.data.calc_loop_triangles()
        n += len(o.data.loop_triangles)
    return n


def main():
    a = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = load(a.src)
    rig = next(o for o in objs if o.type == "ARMATURE")
    meshes = [o for o in objs if o.type == "MESH"]
    for extra in a.anims:
        new = load(extra)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
    for act in bpy.data.actions:
        act.use_fake_user = True

    before = tri_count(meshes)
    if a.tris and before > a.tris:
        ratio = a.tris / before
        for o in meshes:
            m = o.modifiers.new("PS1_Decimate", "DECIMATE")
            m.ratio = ratio
            m.use_collapse_triangulate = True
            # keep it non-destructive: apply later with Ctrl+A if you like the result
    # rescale the rig so the tallest vertex sits at --height
    deps = bpy.context.evaluated_depsgraph_get()
    top = max((o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box)
    s = a.height / top if top > 0 else 1.0
    rig.scale = rig.scale * s
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    after = before * (a.tris / before if before > a.tris else 1)
    print(f"imported {len(meshes)} meshes, {before} -> ~{int(after)} tris, "
          f"{len(bpy.data.actions)} actions: {[x.name for x in bpy.data.actions][:12]}")


if __name__ == "__main__":
    main()
