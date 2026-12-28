"""Shared tools for the Blender scripts that make Fernshore's pictures.
Blender: x right, y away from the viewer, z up, metres. Pictures are taken by one slanting camera, the same as in the game."""
import bpy, sys, os, math, tempfile
import numpy as np
import OpenImageIO as oiio

ELEV = 0.87
SUN = np.array([-0.50, -0.34, 0.98])
ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
UP = np.array([0.0, 0.0, 1.0])

def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

def frames(along, up):
    """Rotation matrices whose x follows `along` and whose z is as near `up` as it can be. Rows of N."""
    x = unit(along)
    y = unit(np.cross(up, x) + 1e-7)
    return np.stack([x, y, np.cross(x, y)], axis=-1)

class Model:
    """Triangles gathered in numpy: far quicker than making them one by one in Blender"""
    def __init__(self):
        self.v, self.f, self.c, self.m, self.n = [], [], [], [], 0
    def add(self, v, f, col, mat=0):
        v = np.asarray(v, np.float32).reshape(-1, 3)
        col = np.broadcast_to(np.asarray(col, np.float32), (len(v), 3))
        self.v.append(v); self.f.append(np.asarray(f, np.int64).reshape(-1, 3) + self.n)
        self.c.append(col); self.m.append(np.full(len(self.f[-1]), mat, np.int32)); self.n += len(v)
    def scatter(self, shape, at, turn, size, col, mat=0):
        """Copies of a small shape (points, triangles[, light of each point]) at many places"""
        tv, tf = np.asarray(shape[0], float), np.asarray(shape[1])
        n = len(at)
        size = np.broadcast_to(np.asarray(size, float).reshape(-1, 1) if np.ndim(size) < 2 else size, (n, 3))
        v = np.einsum("nij,nkj->nki", turn, tv[None] * size[:, None]) + np.asarray(at)[:, None]
        f = tf[None] + np.arange(n)[:, None, None] * len(tv)
        c = np.repeat(np.broadcast_to(col, (n, 3))[:, None], len(tv), 1)
        if len(shape) > 2: c = c * np.asarray(shape[2])[None, :, None]
        self.add(v.reshape(-1, 3), f.reshape(-1, 3), c.reshape(-1, 3), mat)
    def tube(self, pts, rad, col, mat=1, sides=9, rough=0.0, rng=None):
        pts = np.asarray(pts, float); rad = np.broadcast_to(rad, len(pts))
        d = np.gradient(pts, axis=0)
        fr = frames(d, np.where(np.abs(unit(d)[:, 2:]) > 0.9, [[0, 1.0, 0]], [[0, 0, 1.0]]))
        a = np.arange(sides) * 2 * np.pi / sides
        r = rad[:, None] * (1 + (rough * rng.normal(size=(len(pts), sides)) if rough else 0))
        v = pts[:, None] + r[..., None] * (fr[:, None, :, 1] * np.cos(a)[None, :, None] + fr[:, None, :, 2] * np.sin(a)[None, :, None])
        i = np.arange(len(pts) - 1)[:, None] * sides; k = np.arange(sides); q = (k + 1) % sides
        A, B, C, D = i + k, i + q, i + sides + q, i + sides + k
        self.add(v.reshape(-1, 3), np.concatenate([np.stack([A, B, C], -1).reshape(-1, 3), np.stack([A, C, D], -1).reshape(-1, 3)]), col, mat)
    def make(self, mats, name="thing", smooth=()):
        v, f, c, m = np.concatenate(self.v), np.concatenate(self.f), np.concatenate(self.c), np.concatenate(self.m)
        me = bpy.data.meshes.new(name)
        me.vertices.add(len(v)); me.vertices.foreach_set("co", v.astype(np.float32).ravel())
        me.loops.add(len(f) * 3); me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
        me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, len(f) * 3, 3, dtype=np.int32))
        for x in mats: me.materials.append(x)
        me.polygons.foreach_set("material_index", m)
        me.polygons.foreach_set("use_smooth", np.isin(m, smooth))
        me.update(calc_edges=True)
        at = me.attributes.new("col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        return ob

# ------------------------------------------------------------ materials
def material(name, through=0.0, rough=0.6, bump=0.0, bump_size=60.0, stretch=(1, 1, 1), vary=0.0, snow=False, coat=0.0, moss=0.0):
    """Colour from the points of the model, broken up by noise; `through` lets light shine through leaves"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree; N = t.nodes; L = t.links
    b = N["Principled BSDF"]
    col = N.new("ShaderNodeAttribute"); col.attribute_name = "col"
    out = col.outputs["Color"]
    geo = N.new("ShaderNodeNewGeometry")
    def noise(size, detail=6.0, scale=(1, 1, 1)):
        mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = scale
        L.new(geo.outputs["Position"], mp.inputs["Vector"])
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = size; n.inputs["Detail"].default_value = detail
        L.new(mp.outputs["Vector"], n.inputs["Vector"])
        return n.outputs["Fac"] if "Fac" in n.outputs else n.outputs[0]
    def ramp(x, a, z):
        r = N.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = a; r.inputs["From Max"].default_value = z
        L.new(x, r.inputs["Value"]); return r.outputs["Result"]
    def mix(f, a, z, how="MIX"):
        x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = how
        ins = [i for i in x.inputs if i.type == "RGBA"]; fac = x.inputs[0]
        if hasattr(f, "links"): L.new(f, fac)
        else: fac.default_value = f
        for s, y in zip(ins, (a, z)):
            if hasattr(y, "links"): L.new(y, s)
            else: s.default_value = (*y, 1.0)
        return [o for o in x.outputs if o.type == "RGBA"][0]
    if vary:
        n = ramp(noise(bump_size * 0.35, 8.0, stretch), 0.32, 0.68)
        out = mix(1.0, out, mix(n, (1 - vary,) * 3, (1 + vary,) * 3), "MULTIPLY")
    if moss or snow:
        z = N.new("ShaderNodeSeparateXYZ"); L.new(geo.outputs["Normal"], z.inputs[0])
        ad = N.new("ShaderNodeMath"); ad.operation = "ADD"
        L.new(z.outputs["Z"], ad.inputs[0])
        L.new(ramp(noise(2.6 if moss else 1.6, 8.0), 0.35, 0.65), ad.inputs[1])
        if moss: out = mix(ramp(ad.outputs[0], 1.72 - moss, 2.30 - moss), out, mix(noise(60.0), (0.022, 0.032, 0.008), (0.075, 0.095, 0.026)))
        if snow: out = mix(ramp(ad.outputs[0], 0.62, 0.90), out, (0.80, 0.85, 0.93))
    L.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    if coat: b.inputs["Coat Weight"].default_value = coat
    if bump:
        h = N.new("ShaderNodeBump"); h.inputs["Strength"].default_value = min(1.0, bump); h.inputs["Distance"].default_value = 0.02
        L.new(noise(bump_size, 10.0, stretch), h.inputs["Height"]); L.new(h.outputs[0], b.inputs["Normal"])
    if through:
        tr = N.new("ShaderNodeBsdfTranslucent"); L.new(mix(1.0, out, (1.25, 1.35, 0.55), "MULTIPLY"), tr.inputs["Color"])
        ms = N.new("ShaderNodeMixShader"); ms.inputs[0].default_value = through
        L.new(b.outputs[0], ms.inputs[1]); L.new(tr.outputs[0], ms.inputs[2])
        L.new(ms.outputs[0], N["Material Output"].inputs["Surface"])
    return m

# ------------------------------------------------------------ the camera and the light
def stage(samples=192):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    import addon_utils
    addon_utils.enable("cycles")
    p = bpy.context.preferences.addons["cycles"].preferences
    try:
        p.compute_device_type = "OPTIX"; p.get_devices()
        for d in p.devices: d.use = d.type == "OPTIX"
        s.cycles.device = "GPU"
    except Exception: s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = False
    s.cycles.use_adaptive_sampling = False
    s.cycles.max_bounces = 6
    s.cycles.sample_clamp_indirect = 4.0
    s.render.film_transparent = True
    s.render.use_persistent_data = False
    s.render.image_settings.media_type = "MULTI_LAYER_IMAGE" if hasattr(s.render.image_settings, "media_type") else None
    s.render.image_settings.file_format = "OPEN_EXR_MULTILAYER"
    s.render.image_settings.color_depth = "16"
    s.view_layers[0].use_pass_normal = True
    w = bpy.data.worlds.new("sky"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.50, 0.55, 0.62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.05
    l = bpy.data.lights.new("sun", "SUN"); l.energy = 9.0; l.angle = 0.02; l.color = (1.0, 0.89, 0.72)
    o = bpy.data.objects.new("sun", l); bpy.context.collection.objects.link(o)
    from mathutils import Vector
    o.rotation_euler = Vector(SUN).to_track_quat("Z", "Y").to_euler()
    c = bpy.data.cameras.new("cam"); c.type = "ORTHO"; c.clip_end = 200
    o = bpy.data.objects.new("cam", c); bpy.context.collection.objects.link(o); s.camera = o
    return s

def aim(wide, high, foot, per_m):
    s = bpy.context.scene; o = s.camera
    s.render.resolution_x = int(round(wide * per_m)); s.render.resolution_y = int(round(high * per_m)); s.render.resolution_percentage = 100
    o.data.ortho_scale = max(wide, high)
    o.rotation_euler = (math.pi / 2 - ELEV, 0, 0)
    up = np.array([0, math.sin(ELEV), math.cos(ELEV)]); back = np.array([0, -math.cos(ELEV), math.sin(ELEV)])
    o.location = up * (foot - 0.5) * high + back * 60

def shoot():
    """Takes the picture and gives its layers as arrays: colour (light, unmultiplied), alpha, normal"""
    p = os.path.join(tempfile.gettempdir(), "fern_%d.exr" % os.getpid())
    s = bpy.context.scene; s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    i = oiio.ImageInput.open(p); names, parts, k = [], [], 0
    while i.seek_subimage(k, 0):
        names += [(i.spec().getattribute("name") or "") + "." + x for x in i.spec().channelnames]; parts.append(np.array(i.read_image(k, 0, 0, i.spec().nchannels, "float"))); k += 1
    i.close(); os.remove(p); px = np.concatenate(parts, -1)
    def get(kind, ch): return px[..., [n for n, x in enumerate(names) if kind in x and x.endswith("." + ch)][0]]
    a = get("Combined", "A"); k = np.maximum(a, 1e-4)
    return np.stack([get("Combined", x) for x in "RGB"], -1) / k[..., None], np.clip(a, 0, 1), np.stack([get("Normal", x) for x in "XYZ"], -1)

def film(c): c = np.maximum(c, 0); return np.clip(c * (1 + c * 0.12) / (1 + c * 0.62), 0, 1) ** (1 / 2.2)

def save(name, px):
    px = (np.clip(px, 0, 1) * 255 + 0.5).astype(np.uint8)
    p = os.path.join(ART, name)
    sp = oiio.ImageSpec(px.shape[1], px.shape[0], px.shape[2], "uint8"); sp.attribute("oiio:UnassociatedAlpha", 1)      # the colour is not multiplied yet
    o = oiio.ImageOutput.create(p); o.open(p, sp); o.write_image(px); o.close()

def bleed(rgb, a):
    """Lets the colour run past the edge, so no dark rim appears when the picture is scaled"""
    c, w = rgb * a[..., None], a.copy()
    for _ in range(6):
        for ax in (0, 1):
            c = c + np.roll(c, 1, ax) + np.roll(c, -1, ax); w = w + np.roll(w, 1, ax) + np.roll(w, -1, ax)
        c /= 9; w /= 9
    return np.where(a[..., None] > 0.02, rgb, c / np.maximum(w, 1e-5)[..., None])

def portrait(name, wide, high, foot, per_m=130, shadow_wide=2.4):
    """The picture, its normals and its shadow, as the game wants them"""
    s = bpy.context.scene
    things = [o for o in s.objects if o.type == "MESH"]
    aim(wide, high, foot, per_m)
    bpy.ops.mesh.primitive_plane_add(size=80); g = bpy.context.object; g.is_holdout = True      # hides what is under the ground
    g.visible_diffuse = g.visible_glossy = g.visible_shadow = g.visible_transmission = False
    c, a, n = shoot()
    bpy.data.objects.remove(g)
    c = bleed(film(c), a)
    save(name + ".png", np.concatenate([c, a[..., None]], -1))
    n = unit(n); up = np.array([0, math.sin(ELEV), math.cos(ELEV)])
    n2 = np.stack([n[..., 0], n @ up, np.zeros(a.shape)], -1)
    half = (n2[0::2, 0::2][: n2.shape[0] // 2, : n2.shape[1] // 2] + n2[1::2, 1::2][: n2.shape[0] // 2, : n2.shape[1] // 2]) / 2
    alpha = a[0::2, 0::2][: half.shape[0], : half.shape[1]]
    save(name + "_n.png", np.concatenate([half[..., :2] * 0.5 + 0.5, np.zeros((*alpha.shape, 1)), alpha[..., None]], -1))
    for o in things: o.visible_camera = False
    bpy.ops.mesh.primitive_plane_add(size=80); g = bpy.context.object; g.is_shadow_catcher = True
    back = s.world.node_tree.nodes["Background"].inputs[1]; was = back.default_value; back.default_value = 0.10
    keep = s.cycles.samples; s.cycles.samples = 64
    aim(wide * shadow_wide, high * shadow_wide, foot, per_m * 0.28)
    _, a, _ = shoot()
    save(name + "_shadow.png", np.concatenate([np.zeros((*a.shape, 3)), a[..., None]], -1))
    s.cycles.samples = keep; back.default_value = was
    bpy.data.objects.remove(g)
    for o in things:
        me = o.data; bpy.data.objects.remove(o)
        if me.users == 0: bpy.data.meshes.remove(me)
    print("made", name, flush=True)
