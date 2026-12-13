import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
for o in bpy.data.objects:
    info=o.type
    if o.type=='MESH':
        o.data.calc_loop_triangles(); info+=f" tris={len(o.data.loop_triangles)} mats={[m.name for m in o.data.materials if m]} vgroups={len(o.vertex_groups)}"
    if o.type=='ARMATURE': info+=f" bones={len(o.data.bones)} first={[b.name for b in o.data.bones][:8]}"
    print(o.name, info, tuple(round(x,2) for x in o.dimensions))
print("actions", [(a.name, tuple(a.frame_range)) for a in bpy.data.actions])
print("images", [(i.name, tuple(i.size)) for i in bpy.data.images])
