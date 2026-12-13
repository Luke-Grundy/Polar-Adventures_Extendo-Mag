import bpy, sys
src, out, tris = sys.argv[-3], sys.argv[-2], int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ico = bpy.data.objects.get("Icosphere")
if ico: bpy.data.objects.remove(ico, do_unlink=True)
meshes=[o for o in bpy.data.objects if o.type=='MESH']
tot=0
for o in meshes:
    o.data.calc_loop_triangles(); tot+=len(o.data.loop_triangles)
for o in meshes:
    m=o.modifiers.new("dec","DECIMATE"); m.ratio=tris/tot
    bpy.context.view_layer.objects.active=o
    # move decimate before armature
    while o.modifiers[0].name!="dec": bpy.ops.object.modifier_move_up(modifier="dec")
    bpy.ops.object.modifier_apply(modifier="dec")
n=0
for o in meshes:
    o.data.calc_loop_triangles(); n+=len(o.data.loop_triangles)
print("TRIS", tot, "->", n)
bpy.ops.export_scene.gltf(filepath=out, export_animations=True, export_animation_mode="ACTIONS")
