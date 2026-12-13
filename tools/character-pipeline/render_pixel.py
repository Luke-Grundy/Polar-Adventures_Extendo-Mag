"""Render a rigged crew .blend to pixel-art sprites.

    blender -b crew_scientist.blend -P render_pixel.py -- --role scientist --outdir sprites/scientist
    python render_pixel.py --blend crew_scientist.blend --role scientist --outdir sprites/scientist

How it works (per frame, per direction), all in Cycles so it runs headless:
  1. ID pass    - every material emits its slot number -> exact material per pixel
  2. Light pass - everything white diffuse under one sun -> how lit each pixel is
  3. Depth pass - emission = camera distance -> where to draw inner outlines
Each pass renders at SS x the sprite size, then is reduced per sprite pixel
(majority material, mean light). Light is cut into 3 bands and looked up in
palettes.json ([shadow, mid, light] per material), then a 1 px dark outline is
added around the silhouette and on depth breaks (arm in front of body, etc.).
Result: crisp, palette-locked sprites with no blur and no stray colours.
"""
import sys, os, json, math, argparse
import numpy as np
import bpy
from mathutils import Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
DIRS = {"S": 0, "SE": 45, "E": 90, "NE": 135, "N": 180, "NW": 225, "W": 270, "SW": 315}
CHAR_TOP = 1.80   # metres, top of tallest hat


def parse_args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--blend", default=None, help="open this .blend (bpy-module mode)")
    p.add_argument("--role", required=True)
    p.add_argument("--outdir", required=True)
    p.add_argument("--palettes", default=os.path.join(HERE, "palettes.json"))
    p.add_argument("--preset", choices=("game", "course"), default="game",
                   help="game = 64x96 cell, 76 px tall (reference density); course = 64x64, 56 px")
    p.add_argument("--cell", default=None, help="sprite cell WxH in px (overrides preset)")
    p.add_argument("--px-height", type=float, default=None, help="character height in px (overrides preset)")
    p.add_argument("--elev", type=float, default=30, help="camera elevation in degrees")
    p.add_argument("--dirs", default="S,SE,E,NE,N,NW,W,SW")
    p.add_argument("--actions", default="Idle,Walk",
                   help="comma list; 'Name:N' samples N frames evenly over an imported action")
    p.add_argument("--ss", type=int, default=4, help="supersampling factor")
    p.add_argument("--depth-break", type=float, default=0.12, help="metres for inner outline")
    p.add_argument("--no-inner", action="store_true")
    p.add_argument("--mode", choices=("auto", "palette", "albedo"), default="auto",
                   help="palette = palettes.json ramps per material; albedo = keep the model's own "
                        "(painted) colours, shade in 3 bands and snap to a small palette")
    p.add_argument("--colors", type=int, default=24, help="albedo mode: palette size")
    p.add_argument("--rig", default=None, help="armature object name (default: first armature)")
    a = p.parse_args(argv)
    cell, ph = {"game": ("64x96", 76), "course": ("64x64", 56)}[a.preset]
    a.cell = a.cell or cell
    a.px_height = a.px_height or ph
    return a


def hex2rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def setup_scene(a, W, H):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = W * a.ss, H * a.ss
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.view_settings.view_transform = "Standard"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (1, 1, 1, 1)
    bg.inputs[1].default_value = 0.18              # ambient fill so shadows aren't black

    e = math.radians(a.elev)
    ppm = a.px_height / (CHAR_TOP * math.cos(e) + 0.25 * math.sin(e))
    cam_d = bpy.data.cameras.new("PixelCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = max(W, H) / ppm
    cam = bpy.data.objects.new("PixelCam", cam_d)
    sc.collection.objects.link(cam)
    # put feet ~5 px above the bottom edge
    zc = (H / 2 - 5) / ppm / math.cos(e)
    dist = 20.0
    cam.location = Vector((0, -dist * math.cos(e), zc + dist * math.sin(e)))
    cam.rotation_euler = Euler((math.radians(90) - e, 0, 0))
    sc.camera = cam

    sun_d = bpy.data.lights.new("Sun", "SUN")
    sun_d.energy = math.pi
    sun_d.angle = 0.0
    sun = bpy.data.objects.new("Sun", sun_d)
    sc.collection.objects.link(sun)
    # key light from camera-left, above, slightly in front (fixed to the camera)
    sun.rotation_euler = Euler((math.radians(40), 0, math.radians(-35)))
    return sc


def make_override(kind):
    m = bpy.data.materials.new(f"OVR_{kind}")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if kind == "light":
        d = nt.nodes.new("ShaderNodeBsdfDiffuse")
        d.inputs["Color"].default_value = (0.8, 0.8, 0.8, 1)
        nt.links.new(d.outputs[0], out.inputs[0])
    else:  # depth: emission strength = camera ray length
        lp = nt.nodes.new("ShaderNodeLightPath")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (1, 1, 1, 1)
        nt.links.new(lp.outputs["Ray Length"], em.inputs["Strength"])
        nt.links.new(em.outputs[0], out.inputs[0])
    return m


def render_exr(sc, path, samples, filt):
    sc.cycles.samples = samples
    sc.cycles.filter_width = filt
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)[::-1]   # top row first


def reduce(idp, lip, dep, ss, nmat):
    H, W = idp.shape[0] // ss, idp.shape[1] // ss
    blk = lambda a: a.reshape(H, ss, W, ss).transpose(0, 2, 1, 3).reshape(H, W, ss * ss)
    alpha = blk(idp[..., 3])
    ids = np.where(alpha > 0.5, np.rint(blk(idp[..., 0])).astype(int), 0)   # 0 = empty
    light = blk(lip[..., 0])
    depth = blk(dep[..., 0])
    counts = np.stack([(ids == i).sum(-1) for i in range(nmat + 1)], -1)
    opaque = counts[..., 1:].sum(-1) >= (ss * ss) / 2
    mode = np.argmax(counts[..., 1:], -1) + 1
    sel = ids == mode[..., None]
    n = np.maximum(sel.sum(-1), 1)
    lmean = (light * sel).sum(-1) / n
    dmean = np.where(sel, depth, np.inf).min(-1)
    mode = np.where(opaque, mode, 0)
    return mode, lmean, dmean


def compose(mode, light, depth, ramps, outline, bands, depth_break, inner=True):
    H, W = mode.shape
    out = np.zeros((H, W, 4), np.uint8)
    opaque = mode > 0
    band = np.digitize(light, bands)                  # 0,1,2
    for i, ramp in ramps.items():
        m = mode == i
        for b in range(3):
            mb = m & (band == b)
            out[mb, :3] = ramp[b]
    out[opaque, 3] = 255
    # inner outline: a pixel whose neighbour is much nearer to the camera
    if inner:
        inner_mask = np.zeros_like(opaque)
        d = np.where(opaque, depth, np.inf)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = np.full_like(d, np.inf)
            ys, yd = (slice(dy, None), slice(None, -dy)) if dy > 0 else \
                     (slice(None, dy), slice(-dy, None)) if dy < 0 else (slice(None), slice(None))
            xs, xd = (slice(dx, None), slice(None, -dx)) if dx > 0 else \
                     (slice(None, dx), slice(-dx, None)) if dx < 0 else (slice(None), slice(None))
            nb[yd, xd] = d[ys, xs]
            inner_mask |= opaque & (nb < d - depth_break)
        out[inner_mask, :3] = outline
    # outer outline: empty pixels touching the silhouette (4-neighbour)
    grow = np.zeros_like(opaque)
    grow[1:] |= opaque[:-1]; grow[:-1] |= opaque[1:]
    grow[:, 1:] |= opaque[:, :-1]; grow[:, :-1] |= opaque[:, 1:]
    edge = grow & ~opaque
    out[edge, :3] = outline
    out[edge, 3] = 255
    return out


SHADE = (np.array([0.58, 0.62, 0.78]), np.array([1.0, 1.0, 1.0]), np.array([1.12, 1.08, 0.98]))


def prepare_albedo(mats):
    """Give each material an Emission(albedo) path behind a 'PASS' mix node.
    Albedo = whatever feeds the Principled BSDF Base Color (texture or colour)."""
    for m in mats:
        if m is None or not m.use_nodes or "PASS" in m.node_tree.nodes:
            continue
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if out is None:
            continue
        emi = nt.nodes.new("ShaderNodeEmission"); emi.name = "ID"
        mix = nt.nodes.new("ShaderNodeMixShader"); mix.name = "PASS"
        src = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        if bsdf is not None:
            bc = bsdf.inputs["Base Color"]
            if bc.links:
                nt.links.new(bc.links[0].from_socket, emi.inputs["Color"])
            else:
                emi.inputs["Color"].default_value = bc.default_value
        if src is not None:
            nt.links.new(src, mix.inputs[1])
        nt.links.new(emi.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
        for n in nt.nodes:                      # crisp PS1-style texels
            if n.type == "TEX_IMAGE":
                n.interpolation = "Closest"


def reduce_albedo(alp, lip, dep, ss):
    H, W = alp.shape[0] // ss, alp.shape[1] // ss
    blk = lambda a: a.reshape(H, ss, W, ss).transpose(0, 2, 1, 3).reshape(H, W, ss * ss)
    alpha = blk(alp[..., 3]) > 0.5
    n = np.maximum(alpha.sum(-1), 1)
    col = np.stack([(blk(alp[..., c]) * alpha).sum(-1) / n for c in range(3)], -1)
    light = (blk(lip[..., 0]) * alpha).sum(-1) / n
    depth = np.where(alpha, blk(dep[..., 0]), np.inf).min(-1)
    opaque = alpha.sum(-1) >= ss * ss / 2
    return opaque, col, light, depth


def lin2srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def kmeans(pts, k, iters=12, seed=0):
    rng = np.random.default_rng(seed)
    k = min(k, len(pts))
    cen = pts[rng.choice(len(pts), k, replace=False)].astype(float)
    for _ in range(iters):
        lab = np.argmin(((pts[:, None] - cen[None]) ** 2).sum(-1), 1)
        for j in range(k):
            if (lab == j).any():
                cen[j] = pts[lab == j].mean(0)
    return np.rint(cen).astype(np.uint8)


def shade_albedo(opaque, col, light, bands):
    band = np.digitize(light, bands)
    rgb = lin2srgb(col)
    for b in range(3):
        rgb = np.where((band == b)[..., None], np.clip(rgb * SHADE[b], 0, 1), rgb)
    return (rgb * 255).astype(np.uint8)


def snap(rgb, opaque, palette):
    flat = rgb[opaque].astype(int)
    lab = np.argmin(((flat[:, None] - palette[None].astype(int)) ** 2).sum(-1), 1)
    out = rgb.copy()
    out[opaque] = palette[lab]
    return out


def outline_pass(out, opaque, depth, outline, depth_break, inner=True):
    if inner:
        inner_mask = np.zeros_like(opaque)
        d = np.where(opaque, depth, np.inf)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = np.full_like(d, np.inf)
            nb[max(dy, 0):d.shape[0] + min(dy, 0), max(dx, 0):d.shape[1] + min(dx, 0)] = \
                d[max(-dy, 0):d.shape[0] + min(-dy, 0), max(-dx, 0):d.shape[1] + min(-dx, 0)]
            inner_mask |= opaque & (nb < d - depth_break)
        out[inner_mask, :3] = outline
    grow = np.zeros_like(opaque)
    grow[1:] |= opaque[:-1]; grow[:-1] |= opaque[1:]
    grow[:, 1:] |= opaque[:, :-1]; grow[:, :-1] |= opaque[:, 1:]
    edge = grow & ~opaque
    out[edge, :3] = outline
    out[edge, 3] = 255
    return out


def save_png(arr, path):
    from PIL import Image
    Image.fromarray(arr, "RGBA").save(path)


def main():
    a = parse_args()
    if a.blend:
        bpy.ops.wm.open_mainfile(filepath=a.blend)
    W, H = map(int, a.cell.lower().split("x"))
    os.makedirs(os.path.join(a.outdir, "frames"), exist_ok=True)
    tmp = os.path.join(a.outdir, "_tmp")
    os.makedirs(tmp, exist_ok=True)

    pal = json.load(open(a.palettes))
    role_pal = {**pal["shared"], **pal.get(a.role, {})}
    outline = hex2rgb(pal["outline"])

    sc = setup_scene(a, W, H)
    rig = sc.objects[a.rig] if a.rig else next(o for o in sc.objects if o.type == "ARMATURE")
    meshes = [o for o in sc.objects if o.type == "MESH" and o.visible_get()]
    mats = []
    for o in meshes:
        for m in o.data.materials:
            if m is not None and m not in mats:
                mats.append(m)
    mode_ = a.mode
    if mode_ == "auto":
        mode_ = "palette" if all("palette_key" in m for m in mats) else "albedo"
    if mode_ == "albedo":
        prepare_albedo(mats)
    palette_cache = None
    ramps = {}
    for i, m in enumerate(mats if mode_ == "palette" else [], start=1):
        key = m.get("palette_key", m.name[2:])
        if key not in role_pal:
            raise SystemExit(f"palettes.json has no ramp for material key '{key}'")
        ramps[i] = [hex2rgb(c) for c in role_pal[key]]
        m.node_tree.nodes["ID"].inputs["Color"].default_value = (float(i), 0, 0, 1)
    ovr_light, ovr_depth = make_override("light"), make_override("depth")
    vl = sc.view_layers[0]

    meta = {"role": a.role, "cell": [W, H], "elev": a.elev, "px_height": a.px_height,
            "dirs": a.dirs.split(","), "actions": {}}
    for act_spec in a.actions.split(","):
        act_name, _, nreq = act_spec.partition(":")
        act = bpy.data.actions[act_name]
        if rig.animation_data is None:
            rig.animation_data_create()
        rig.animation_data.action = act
        if rig.animation_data.action_slot is None and len(act.slots):
            rig.animation_data.action_slot = act.slots[0]
        f0, f1 = act.frame_range
        if nreq:
            n = int(nreq)
            frame_at = lambda f: f0 + (f1 - f0) * f / n          # loop: skip last == first
        else:
            n = int(act.get("frames", int(f1)))
            frame_at = lambda f: f + 1
        act_name = act_name.replace(" ", "_")
        meta["actions"][act_name] = n
        dirs = a.dirs.split(",")
        sheet = np.zeros((H * len(dirs), W * n, 4), np.uint8)
        for r, dname in enumerate(dirs):
            rig.rotation_mode = "XYZ"
            rig.rotation_euler = Euler((0, 0, math.radians(DIRS[dname])))
            for f in range(n):
                fr = frame_at(f)
                sc.frame_set(int(fr), subframe=fr - int(fr))
                for m in mats:
                    m.node_tree.nodes["PASS"].inputs[0].default_value = 1.0
                vl.material_override = None
                idp = render_exr(sc, f"{tmp}/id.exr", 1, 0.01)
                for m in mats:
                    m.node_tree.nodes["PASS"].inputs[0].default_value = 0.0
                vl.material_override = ovr_light
                lip = render_exr(sc, f"{tmp}/light.exr", 16, 1.0)
                vl.material_override = ovr_depth
                dep = render_exr(sc, f"{tmp}/depth.exr", 1, 0.01)
                vl.material_override = None
                if mode_ == "palette":
                    mode, light, depth = reduce(idp, lip, dep, a.ss, len(mats))
                    spr = compose(mode, light, depth, ramps, outline, pal["bands"],
                                  a.depth_break, inner=not a.no_inner)
                else:
                    opaque, col, light, depth = reduce_albedo(idp, lip, dep, a.ss)
                    rgb = shade_albedo(opaque, col, light, pal["bands"])
                    if palette_cache is None:      # one palette per character, from its first frame
                        palette_cache = kmeans(rgb[opaque], a.colors)
                        meta["palette"] = ["#%02x%02x%02x" % tuple(c) for c in palette_cache]
                    spr = np.zeros((H, W, 4), np.uint8)
                    spr[..., :3] = snap(rgb, opaque, palette_cache)
                    spr[opaque, 3] = 255
                    spr = outline_pass(spr, opaque, depth, outline, a.depth_break, not a.no_inner)
                save_png(spr, os.path.join(a.outdir, "frames",
                                           f"{a.role}_{act_name.lower()}_{dname}_{f:02d}.png"))
                sheet[r * H:(r + 1) * H, f * W:(f + 1) * W] = spr
        save_png(sheet, os.path.join(a.outdir, f"{a.role}_{act_name.lower()}_sheet.png"))
        print(f"{a.role} {act_name}: {len(dirs)} dirs x {n} frames")
    json.dump(meta, open(os.path.join(a.outdir, f"{a.role}_sheet.json"), "w"), indent=2)
    for fn in os.listdir(tmp):
        os.remove(os.path.join(tmp, fn))
    os.rmdir(tmp)


if __name__ == "__main__":
    main()
