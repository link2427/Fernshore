"""Paints the sculptures of people and animals with Cycles materials and dresses them in hair, fur and feathers.
See bake/model.gd for the order of the steps."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
RAW = sys.argv[sys.argv.index("--") + 1]; NAMES = sys.argv[sys.argv.index("--") + 2:]; SIZE = 2048
rng = np.random.default_rng(9)

# ------------------------------------------------------------ materials, written as sums
class Brush:
    """Sockets that can be added and multiplied, so a material reads like a formula"""
    def __init__(self, name):
        self.m = bpy.data.materials.new(name); self.m.use_nodes = True; self.t = self.m.node_tree; self.t.nodes.clear()
        s = self.t.nodes.new("ShaderNodeSeparateXYZ"); self.co = self.t.nodes.new("ShaderNodeTexCoord").outputs["Object"]; self.t.links.new(self.co, s.inputs[0])
        self.x, self.y, self.z = (Num(self, o) for o in s.outputs)      # as in the game: y up, z the way it faces
        self.y, self.z = self.z, self.y * -1.0
    def link(self, v, to):
        if isinstance(v, Num): self.t.links.new(v.o, to)
        elif hasattr(v, "is_output"): self.t.links.new(v, to)
        elif isinstance(v, (tuple, list)): to.default_value = (*v, 1.0) if to.type == "RGBA" else v
        else: to.default_value = v
    def own(self):
        """The colour the sculpture itself has at that place"""
        n = self.t.nodes.new("ShaderNodeAttribute"); n.attribute_name = "col"; return n.outputs["Color"]
    def math(self, op, a, b=0.0):
        n = self.t.nodes.new("ShaderNodeMath"); n.operation = op; self.link(a, n.inputs[0]); self.link(b, n.inputs[1]); return Num(self, n.outputs[0])
    def at(self, stretch):
        """stretch is given as x, up, forward"""
        n = self.t.nodes.new("ShaderNodeMapping"); n.inputs["Scale"].default_value = (stretch[0], stretch[2], stretch[1]); self.t.links.new(self.co, n.inputs["Vector"]); return n.outputs[0]
    def noise(self, size, detail=6.0, stretch=(1, 1, 1), warp=0.0):
        n = self.t.nodes.new("ShaderNodeTexNoise"); self.t.links.new(self.at(stretch), n.inputs["Vector"]); n.inputs["Scale"].default_value = size; n.inputs["Detail"].default_value = detail; n.inputs["Distortion"].default_value = warp; return Num(self, n.outputs[0])
    def cells(self, size, stretch=(1, 1, 1), edge=True):
        n = self.t.nodes.new("ShaderNodeTexVoronoi"); n.feature = "DISTANCE_TO_EDGE" if edge else "F1"; self.t.links.new(self.at(stretch), n.inputs["Vector"]); n.inputs["Scale"].default_value = size; return Num(self, n.outputs["Distance"])
    def step(self, x, a, b):
        n = self.t.nodes.new("ShaderNodeMapRange"); n.interpolation_type = "SMOOTHSTEP"; self.link(x, n.inputs["Value"])
        if a > b: n.inputs["From Min"].default_value, n.inputs["From Max"].default_value, n.inputs["To Min"].default_value, n.inputs["To Max"].default_value = b, a, 1.0, 0.0
        else: n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = a, b
        return Num(self, n.outputs[0])
    def mix(self, a, b, f, how="MIX"):
        n = self.t.nodes.new("ShaderNodeMix"); n.data_type = "RGBA"; n.blend_type = how; s = [i for i in n.inputs if i.type == "RGBA"]; self.link(f, n.inputs[0]); self.link(a, s[0]); self.link(b, s[1]); return [o for o in n.outputs if o.type == "RGBA"][0]
    def times(self, c, k):
        n = self.t.nodes.new("ShaderNodeCombineColor"); [self.link(k, i) for i in n.inputs[:3]]; return self.mix(c, n.outputs[0], 1.0, "MULTIPLY")
    def near(self, x, y, z, sx, sy, sz):
        """0 at a point, 1 on the shell of an egg around it"""
        return self.math("SQRT", ((self.x - x) * (1 / sx)) ** 2 + ((self.y - y) * (1 / sy)) ** 2 + ((self.z - z) * (1 / sz)) ** 2)
    def done(self, colour, height, deep=0.004):
        e = self.t.nodes.new("ShaderNodeEmission"); self.link(colour, e.inputs[0]); d = self.t.nodes.new("ShaderNodeBsdfDiffuse"); b = self.t.nodes.new("ShaderNodeBump"); b.inputs["Distance"].default_value = deep; b.inputs["Strength"].default_value = 1.0
        self.link(height, b.inputs["Height"]); self.t.links.new(b.outputs[0], d.inputs["Normal"]); o = self.t.nodes.new("ShaderNodeOutputMaterial"); self.t.links.new(e.outputs[0], o.inputs[0]); self.e, self.d, self.o = e, d, o
        self.pic = self.t.nodes.new("ShaderNodeTexImage"); self.t.nodes.active = self.pic; self.pic.select = True; return self
    def show(self, what, image): self.t.links.new((self.e if what == "colour" else self.d).outputs[0], self.o.inputs[0]); self.pic.image = image; self.t.nodes.active = self.pic

class Num:
    def __init__(self, b, o): self.b, self.o = b, o
    def __add__(self, k): return self.b.math("ADD", self, k)
    def __sub__(self, k): return self.b.math("SUBTRACT", self, k)
    def __mul__(self, k): return self.b.math("MULTIPLY", self, k)
    def __pow__(self, k): return self.b.math("MULTIPLY", self, self)
    def __radd__(self, k): return self + k
    def __rmul__(self, k): return self * k
    def __rsub__(self, k): return self.b.math("SUBTRACT", k, self)
    def abs(self): return self.b.math("ABSOLUTE", self)
    def sin(self): return self.b.math("SINE", self)

def person(j):
    head = j["head"]; out = {}
    b = Brush("skin"); f = b.noise(9); c = b.mix((0.42, 0.225, 0.135), (0.56, 0.335, 0.215), b.step(f, 0.35, 0.65))
    c = b.mix(c, (0.50, 0.17, 0.105), b.step(b.noise(4), 0.52, 0.75) * 0.35)      # warmer where the blood is near
    c = b.mix(c, (0.52, 0.17, 0.11), b.step(b.near(0, head[1] - 0.018, head[2] + 0.10, 0.075, 0.034, 0.05), 1.0, 0.3) * 0.45)      # cheeks and nose
    c = b.mix(c, (0.40, 0.095, 0.075), b.step(b.near(0, head[1] - 0.052, head[2] + 0.095, 0.027, 0.0095, 0.05), 1.1, 0.7) * 0.85)      # lips
    c = b.mix(c, (0.10, 0.035, 0.025), b.step(b.near(0, head[1] - 0.052, head[2] + 0.10, 0.027, 0.0022, 0.05), 1.1, 0.6))
    ax = b.x.abs()
    c = b.mix(c, (0.070, 0.040, 0.025), b.step((((ax - 0.036) * (1 / 0.021)) ** 2 + ((b.y - head[1] - 0.043 + ax * 0.10) * (1 / 0.0060)) ** 2) + b.noise(300) * 0.5, 1.5, 0.7) * b.step(b.z, head[2] + 0.05, head[2] + 0.07))      # brows
    c = b.mix(c, (0.23, 0.10, 0.07), b.step(((ax - 0.034) * (1 / 0.022)) ** 2 + ((b.y - head[1] - 0.020) * (1 / 0.013)) ** 2, 1.4, 0.4) * b.step(b.z, head[2] + 0.04, head[2] + 0.07) * 0.6)      # the hollows of the eyes
    dirt = b.step(b.noise(13, 9), 0.50, 0.68)
    c = b.mix(c, (0.17, 0.105, 0.062), dirt * 0.45); c = b.mix(c, (0.72, 0.52, 0.36), b.step(b.noise(160, 2), 0.66, 0.76) * 0.16)
    out[1] = b.done(c, b.noise(420, 3) * 0.10 + b.cells(260) * 0.35 + b.noise(38, 5) * 0.55 + b.noise(24, 4, (1, 0.25, 1)) * 0.5)
    b = Brush("hide"); f = b.noise(7, 9); crease = b.noise(26, 6, (1, 0.22, 1), 0.6); fine = b.noise(170, 4)      # neutral: the game gives each player a tint
    side = b.step(b.z.abs(), 0.013, 0.004) * b.step(b.x.abs(), 0.08, 0.10); st = (b.y * 210.0).sin()
    c = b.mix((0.115,) * 3, (0.47, 0.46, 0.44), b.step(f * 0.6 + crease * 0.4, 0.30, 0.70)); c = b.mix(c, (0.085, 0.075, 0.065), b.step(b.noise(5.0, 8), 0.54, 0.70) * 0.62)      # dark blotches
    c = b.mix(c, (0.58, 0.56, 0.52), b.step(b.noise(60, 5), 0.58, 0.74) * 0.35); c = b.mix(c, (0.075, 0.062, 0.050), b.step(b.y + b.noise(18) * 0.12, 0.80, 0.66) * 0.72)      # muddy hem
    c = b.mix(c, (0.055, 0.045, 0.038), side * b.step(st, -0.1, 0.3) * 0.9)
    out[2] = b.done(c, crease * 1.5 + f * 0.8 + fine * 0.22 + b.cells(120) * 0.25 - side * b.step(st, -0.1, 0.3) * 0.8, 0.007)
    b = Brush("hair"); s = b.noise(120, 6, (1, 0.12, 1)); out[3] = b.done(b.mix((0.020, 0.012, 0.008), (0.115, 0.066, 0.036), b.step(s, 0.35, 0.68)), s, 0.006)
    b = Brush("wraps"); w = (b.y * 105.0 + b.x * 34.0 + b.noise(12) * 3.0).sin(); f = b.noise(22, 8)
    c = b.mix((0.050, 0.031, 0.019), (0.200, 0.130, 0.076), b.step(f, 0.32, 0.68)); c = b.mix(c, (0.020, 0.013, 0.009), b.step(w, -0.72, -0.95)); c = b.mix(c, (0.075, 0.055, 0.038), b.step(b.y, 0.11, 0.03) * 0.7)
    out[4] = b.done(c, b.step(w, -1.0, -0.2) * 1.0 + f * 0.6 + b.noise(150) * 0.2, 0.007)
    b = Brush("belt"); s = b.noise(60, 6, (0.4, 1.6, 0.4)); out[5] = b.done(b.mix((0.030, 0.018, 0.011), (0.150, 0.090, 0.048), b.step(s, 0.3, 0.7)), s + (b.y * 420.0 + b.x * 30.0).sin() * 0.25, 0.006)
    b = Brush("eye"); r = b.near(0, 0, 0, 1, 1, 1); d = ((ax2 := b.x.abs()) - 0.034) ** 2; e = b.math("SQRT", d + (b.y - head[1] - 0.019) ** 2)
    out[6] = b.done(b.mix(b.mix((0.012, 0.010, 0.010), (0.12, 0.065, 0.030), b.step(e, 0.0022, 0.0030)), (0.62, 0.58, 0.53), b.step(e, 0.0052, 0.0062)), 0.0)
    b = Brush("pelt"); s = b.noise(95, 6, (1, 0.3, 1)); c = b.mix((0.030, 0.019, 0.012), (0.190, 0.130, 0.080), b.step(s * 0.5 + b.noise(8) * 0.5, 0.34, 0.66)); out[7] = b.done(c, s, 0.01)
    b = Brush("tooth"); out[8] = b.done(b.mix((0.30, 0.22, 0.12), (0.70, 0.62, 0.47), b.step(b.noise(70), 0.35, 0.6)), b.noise(120))
    return out

def fernback(j):
    y0 = j["body"][1]; hd = j["head"]; out = {}
    b = Brush("hide"); f = b.noise(4, 9); up = b.step(b.y + f * 0.24 - 0.12, y0 - 0.22, y0 + 0.26)
    c = b.mix((0.215, 0.165, 0.108), (0.098, 0.086, 0.054), up); c = b.mix(c, (0.052, 0.053, 0.034), b.step(b.noise(3.1, 9, warp=0.6), 0.50, 0.62) * up * 0.85)
    c = b.mix(c, (0.180, 0.150, 0.085), b.step(b.noise(6.5, 8), 0.57, 0.68) * up * 0.7); c = b.mix(c, (0.215, 0.125, 0.065), b.step(b.noise(2.2, 6), 0.55, 0.72) * 0.35)
    plate, small = b.cells(17, (1, 1, 0.8)), b.cells(48); wr = b.noise(9.5, 7, (1, 1, 3.4), 1.4); fold = b.noise(5.5, 5, (0.8, 0.8, 4.2), 0.9)
    crack = b.step(plate, 0.0, 0.055); c = b.times(c, crack * 0.26 + 0.76); c = b.times(c, b.step(small, 0.0, 0.05) * 0.18 + 0.84); c = b.times(c, b.step(wr, 0.30, 0.55) * 0.45 + 0.66)
    c = b.mix(c, (0.115, 0.088, 0.060), b.step(b.y + b.noise(11) * 0.18, 0.40, 0.12) * 0.75); c = b.mix(c, (0.045, 0.040, 0.034), b.step(b.z, hd[2] + 0.12, hd[2] + 0.17) * 0.85)      # mud, and the beak
    out[20] = b.done(c, crack * 0.40 + b.step(small, 0.0, 0.07) * 0.20 + b.step(wr, 0.25, 0.62) * 1.3 + fold * 1.4 + b.noise(140, 3) * 0.10, 0.016)
    b = Brush("plates"); h = b.step(b.y, y0 + 0.28, y0 + 0.66); s = b.noise(34, 7, (1, 0.30, 1.7)); v = b.noise(9, 8, (1, 0.6, 1), 1.8)
    c = b.mix((0.090, 0.084, 0.056), (0.310, 0.185, 0.080), h); c = b.mix(c, (0.40, 0.29, 0.15), b.step(b.y, y0 + 0.50, y0 + 0.72) * 0.6); c = b.times(c, b.step(s, 0.28, 0.66) * 0.75 + 0.42); c = b.mix(c, (0.085, 0.030, 0.022), b.step((v - 0.5).abs(), 0.030, 0.006) * 0.55)      # veins
    out[21] = b.done(c, s * 1.2 + b.step((v - 0.5).abs(), 0.04, 0.0) * 0.4 + b.cells(60) * 0.3, 0.010)
    b = Brush("nails"); s = b.noise(60, 5, (2, 0.3, 1)); out[22] = b.done(b.mix((0.055, 0.045, 0.034), (0.27, 0.225, 0.165), b.step(s, 0.3, 0.7)), s, 0.004)
    b = Brush("eye"); out[6] = b.done((0.030, 0.016, 0.008), 0.0); return out

def duskrunner(j):
    y0 = j["body"][1]; hd = j["head"]; out = {}
    b = Brush("skin"); f = b.noise(6, 9); up = b.step(b.y + f * 0.2 - 0.1 - b.math("MAXIMUM", b.z - 0.4, 0.0) * 0.6, y0 - 0.13, y0 + 0.13)
    c = b.mix((0.34, 0.25, 0.155), (0.120, 0.080, 0.050), up); bar = b.noise(6.2, 5, (0.30, 0.55, 2.2), 0.6); c = b.mix(c, (0.038, 0.027, 0.021), b.step(bar, 0.52, 0.60) * b.step(up, 0.2, 0.8) * 0.9)
    small, big = b.cells(70), b.cells(26, (1, 1, 0.7)); wr = b.noise(16, 7, (1, 1, 3.0), 1.2)
    head = b.step(b.z, hd[2] - 0.10, hd[2] + 0.02)
    c = b.mix(c, (0.105, 0.062, 0.040), head * 0.6); c = b.mix(c, (0.030, 0.021, 0.018), head * b.step((b.y - hd[1] - 0.028 + (b.z - hd[2] - 0.06) * 0.10).abs(), 0.026, 0.010) * 0.85)
    c = b.mix(c, (0.33, 0.25, 0.165), head * b.step(b.y, hd[1] - 0.020, hd[1] - 0.045)); leg = b.step(b.y, 0.44, 0.30)
    c = b.mix(c, (0.205, 0.165, 0.095), leg * 0.75); c = b.times(c, b.step(small, 0.0, 0.055) * 0.40 + 0.66); c = b.times(c, b.step(wr, 0.28, 0.58) * 0.45 + 0.68)
    band = b.step(((b.y * 170.0).sin()), -1.0, -0.3); c = b.times(c, 1.0 - leg * (1.0 - band) * 0.45)      # scutes on the shins
    out[30] = b.done(c, b.step(small, 0.0, 0.07) * 0.45 + b.step(big, 0.0, 0.05) * 0.35 + b.step(wr, 0.25, 0.62) * 0.9 + leg * band * 0.6, 0.009)
    b = Brush("quills"); out[31] = b.done(b.mix((0.035, 0.022, 0.016), (0.24, 0.115, 0.050), b.step(b.noise(30), 0.35, 0.65)), 0.0)
    b = Brush("teeth"); out[32] = b.done(b.mix((0.42, 0.32, 0.19), (0.74, 0.67, 0.52), b.step(b.noise(80), 0.3, 0.6)), 0.0)
    b = Brush("eye"); d = b.z - hd[2] - 0.066; e = b.near(0, hd[1] + 0.030, hd[2] + 0.066, 1.0, 0.017, 0.017)
    out[33] = b.done(b.mix(b.mix((0.70, 0.36, 0.035), (0.30, 0.10, 0.015), b.step(e, 0.35, 0.9)), (0.006, 0.005, 0.005), b.step(d.abs(), 0.0050, 0.0036)), 0.0)
    b = Brush("claws"); s = b.noise(70, 4); out[34] = b.done(b.mix((0.022, 0.018, 0.016), (0.12, 0.10, 0.085), b.step(s, 0.4, 0.75)), s, 0.002)
    return out

FEATHERED = {"palecrest": 1.0, "nestrobber": 0.8, "ashstrider": 1.0, "skyrake": 0.45}
BRISTLY = {"rotback": 1.0}
SMOOTH = {"gloomfang": 0.45}
def beast(name):
    """The other animals: their own colours and marks, with the skin worked out in detail"""
    out = {}; fine = 1.0 if name in ("longshade", "old_king") else 1.25 if name in ("nestrobber", "gloomfang") else 1.0
    b = Brush("skin"); c = b.own(); f = b.noise(5 * fine, 9); wr = b.noise(11 * fine, 7, (1, 1, 3.2), 1.3); fold = b.noise(6 * fine, 5, (0.8, 0.8, 4.0), 0.9)
    if name in FEATHERED or name in BRISTLY:
        s = b.noise(75, 6, (1, 1, 0.25)); c = b.times(c, b.step(s, 0.25, 0.7) * 0.6 + 0.55); out[1] = b.done(c, s + b.step(wr, 0.25, 0.6) * 0.4, 0.008)
    else:
        k = SMOOTH.get(name, 1.0); big, small = b.cells(21 * fine, (1, 1, 0.8)), b.cells(46 * fine)
        c = b.times(c, b.step(f, 0.3, 0.7) * 0.4 + 0.78); c = b.times(c, b.step(big, 0.0, 0.07) * 0.18 * k + 1 - 0.16 * k); c = b.times(c, b.step(small, 0.0, 0.055) * 0.14 * k + 1 - 0.12 * k); c = b.times(c, b.step(wr, 0.28, 0.56) * 0.34 + 0.74)
        c = b.mix(c, (0.11, 0.085, 0.058), b.step(b.y + b.noise(11) * 0.16, 0.24, 0.05) * 0.55)
        out[1] = b.done(c, b.step(big, 0.0, 0.07) * 0.45 * k + b.step(small, 0.0, 0.07) * 0.14 * k + b.step(wr, 0.25, 0.62) * 1.2 + fold * 1.1 + b.noise(150, 3) * 0.10, 0.0065)
    b = Brush("deco"); s = b.noise(34, 7, (1, 0.5, 1.4)) if name in ("thornwall", "mirehorn", "old_king", "tidejaw", "bellower", "longshade") else b.noise(80, 6, (1, 1, 0.25)); c = b.times(b.own(), b.step(s, 0.26, 0.7) * 0.75 + 0.50); out[2] = b.done(c, s * 1.2 + b.cells(44) * 0.3, 0.009)
    b = Brush("horn"); s = b.noise(48, 6, (1.4, 0.35, 1.0)); out[3] = b.done(b.times(b.own(), b.step(s, 0.28, 0.7) * 0.70 + 0.55), s + (b.noise(9) * 40.0).sin() * 0.12, 0.005)
    b = Brush("teeth"); out[4] = b.done(b.times(b.own(), b.noise(80) * 0.5 + 0.7), 0.0)
    b = Brush("eye"); out[5] = b.done(b.own(), 0.0)
    b = Brush("soft"); s = b.noise(24, 8); v = b.step((b.noise(9, 7, warp=1.6) - 0.5).abs(), 0.030, 0.005); c = b.times(b.own(), b.step(s, 0.28, 0.7) * 0.55 + 0.68); c = b.times(c, 1.0 - v * 0.35); out[6] = b.done(c, s + v * 0.3 + b.noise(110) * 0.15, 0.008)
    return out

def coat(j):
    b = Brush("fur"); s = b.noise(95, 6, (1, 0.3, 1)); return {2: b.done(b.times(b.own(), b.step(s * 0.5 + b.noise(9) * 0.5, 0.3, 0.68) * 0.9 + 0.35), s, 0.010)}

# ------------------------------------------------------------ hair, fur and feathers
def strands(at, nor, way, long, wide, lift, root, tip, bend=0.25, parts=4):
    """Narrow leaves lying along the body. Gives points, triangles, normals, colours and which point each grows from"""
    n = len(at); way = unit(way - nor * np.sum(way * nor, 1, keepdims=True)); side = unit(np.cross(nor, way)); t = np.linspace(0, 1, parts)
    lift = np.broadcast_to(lift, n); long = np.broadcast_to(long, n); wide = np.broadcast_to(wide, n)
    v = at[:, None] - nor[:, None] * 0.003 + way[:, None] * (long[:, None] * t)[..., None] + nor[:, None] * (long[:, None] * lift[:, None] * (t * (1 + bend) - bend * 2 * t * t) + 0.002)[..., None]
    w = wide[:, None] * np.array([0.75, 1.0, 0.75, 0.05])[None] if parts == 4 else wide[:, None] * (1 - t[None] ** 2 * 0.95)
    p = np.stack([v - side[:, None] * w[..., None], v + side[:, None] * w[..., None]], 2).reshape(n, parts * 2, 3)
    k = np.arange(parts - 1)[:, None] * 2; f = np.concatenate([k + [0, 1, 3], k + [0, 3, 2]]); f = np.concatenate([f, f[:, ::-1]]) if False else f
    c = root[:, None] + (tip - root)[:, None] * np.repeat(t, 2)[None, :, None]
    m = np.repeat(nor[:, None], parts * 2, 1) + side[:, None] * (np.tile([-0.45, 0.45], parts))[None, :, None] + way[:, None] * 0.15
    return p.reshape(-1, 3), (f[None] + np.arange(n)[:, None, None] * parts * 2).reshape(-1, 3), unit(m.reshape(-1, 3)), c.reshape(-1, 3), np.repeat(np.arange(n), parts * 2)

def pick(ok, n, area):
    i = np.flatnonzero(ok); p = area[i] / area[i].sum(); return rng.choice(i, n, p=p)
def tone(a, b, k): return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * np.clip(k, 0, 1)[:, None]
def swirl(p, s, seed):
    """Cheap smooth noise in 3D, about -1 to 1"""
    r = np.random.default_rng(seed); return sum(np.sin(p @ (unit(r.normal(size=3)) * s * f) + r.random() * 7) for f in (1, 1.7, 2.6, 3.9)) / 2.6

def dress(kind, V, N, sort, area, j, col):
    """In the game's directions: y up, z forward"""
    out = []; J = lambda n: rng.normal(0, 1, (n, 3))
    if kind == "coat":
        i = pick(sort == 2, 11000, area); p, n = V[i], N[i]; k = np.clip(0.5 + 0.45 * swirl(p, 24, 2) + rng.normal(0, 0.2, len(i)), 0, 1)
        arm = np.abs(p[:, 0]) > 0.24; way = np.where(arm[:, None], np.stack([np.sign(p[:, 0]), -0.5 + 0 * k, 0 * k], -1), np.array([[0, -1.0, 0]]))
        out.append((strands(p, n, way + J(len(i)) * 0.25, rng.uniform(0.030, 0.060, len(i)), 0.0044, rng.uniform(0.12, 0.45, len(i)), tone([0.20] * 3, [0.36] * 3, k), tone([0.36] * 3, [0.86, 0.83, 0.79], k)), i, 0.08))
    if kind in FEATHERED or kind in BRISTLY:
        much = FEATHERED.get(kind, 0.8); own = np.clip(col["own"], 0, 1); y, z = V[:, 1], V[:, 2]; bristle = kind in BRISTLY
        low = {"palecrest": 0.36, "nestrobber": 0.42, "ashstrider": 0.86, "skyrake": 0.40, "rotback": 0.24}[kind]; face = col["head"][2] - (0.02 if kind != "rotback" else 0.3)
        cover = (sort == 1) & (y > low) & (z < face) & ((np.abs(V[:, 0]) < 0.30) | (kind != "skyrake")); i = pick(cover, int(10000 * much), area); p, n = V[i], N[i]; zz = p[:, 2]
        way = np.stack([0 * zz, np.where(zz > 0.30, -0.75, -0.22), -np.ones(len(i))], -1) + J(len(i)) * (0.13 if not bristle else 0.22)
        c = own[i] * rng.uniform(0.70, 1.22, (len(i), 1)); L = np.interp(zz, [-1.0, -0.4, 0.2, face - 0.1, face], [0.13, 0.11, 0.09, 0.06, 0.03]) * rng.uniform(0.7, 1.25, len(i)) * (0.8 if kind == "skyrake" else 1.0)
        out.append((strands(p, n, way, L, L * (0.12 if not bristle else 0.045) + 0.002, rng.uniform(0.03, 0.22 if not bristle else 0.5, len(i)), c * 0.45, np.clip(c * 1.08, 0, 1)), i, 0.12))
    if kind == "person":
        hd = j["head"]; i = pick(sort == 3, 5200, area); p, n = V[i], N[i]; q = p - hd
        way = np.stack([q[:, 0] * 2.2, -0.55 - 4 * np.maximum(0, 0.10 - q[:, 1]), -0.55 - 0 * q[:, 1]], -1) + J(len(i)) * 0.16; k = np.clip(0.45 + 0.35 * swirl(p, 60, 1) + rng.normal(0, 0.18, len(i)), 0, 1)
        front = q[:, 2] > 0.055; L = np.where(front, rng.uniform(0.02, 0.05, len(i)), np.where(q[:, 1] < 0.02, rng.uniform(0.07, 0.16, len(i)), rng.uniform(0.05, 0.10, len(i))))
        out.append((strands(p, n, way, L, 0.0040, rng.uniform(0.02, 0.30, len(i)), tone([0.10, 0.07, 0.05], [0.25, 0.17, 0.11], k), tone([0.17, 0.12, 0.085], [0.46, 0.33, 0.22], k)), i, 0.35))
        i = pick(sort == 7, 6500, area); p, n = V[i], N[i]; k = np.clip(0.5 + 0.45 * swirl(p, 26, 2) + rng.normal(0, 0.2, len(i)), 0, 1)
        out.append((strands(p, n, np.array([[0, -1.0, 0]]) + p * [1.2, 0, 1.2] + J(len(i)) * 0.33, rng.uniform(0.030, 0.062, len(i)), 0.0042, rng.uniform(0.15, 0.60, len(i)), tone([0.12, 0.085, 0.06], [0.25, 0.19, 0.14], k), tone([0.26, 0.19, 0.13], [0.68, 0.57, 0.44], k)), i, 0.08))
        low = V[:, 1] < V[sort == 2][:, 1].min() + 0.055; i = pick((sort == 2) & low, 420, area); p, n = V[i], N[i]; k = rng.random(len(i))      # fringe
        out.append((strands(p, n, np.array([[0, -1.0, 0]]) + J(len(i)) * 0.12, rng.uniform(0.03, 0.08, len(i)), 0.0050, 0.05, tone([0.17, 0.12, 0.08], [0.33, 0.25, 0.17], k), tone([0.13, 0.095, 0.065], [0.40, 0.30, 0.20], k)), i, 0.05))
    if kind == "duskrunner":
        b, hd = j["body"], j["head"]; skin = sort == 30; y, z = V[:, 1] - b[1], V[:, 2]
        cover = skin & (V[:, 1] > 0.50) & (z < hd[2] - 0.055); i = pick(cover, 9000, area * np.where(z < -0.45, 1.6, 1.0)); p, n = V[i], N[i]; yy, zz = p[:, 1] - b[1], p[:, 2]
        way = np.stack([0 * yy, np.where(zz > 0.42, -0.75, -0.16), -np.ones(len(i))], -1) + J(len(i)) * 0.13
        up = np.clip((yy + 0.10 - np.maximum(zz - 0.4, 0) * 0.6 + 0.05 * swirl(p, 14, 3)) / 0.22, 0, 1); bar = np.clip(swirl(p * [0.3, 0.5, 1], 17, 4) * 2.6 - 0.35, 0, 1)
        c = tone([0.55, 0.46, 0.36], [0.33, 0.245, 0.175], up); c = c + (np.array([0.13, 0.095, 0.075]) - c) * (bar * np.clip(up * 1.6, 0, 1))[:, None] * 0.92; c = c * rng.uniform(0.72, 1.18, (len(i), 1))
        L = np.interp(zz, [-1.5, -0.6, 0.1, 0.5, 0.66], [0.13, 0.10, 0.085, 0.065, 0.035]) * rng.uniform(0.75, 1.25, len(i))
        out.append((strands(p, n, way, L, L * 0.115 + 0.002, rng.uniform(0.02, 0.20, len(i)), c * 0.42, c), i, 0.12))
        i = pick(skin & (np.abs(V[:, 0]) < 0.035) & (N[:, 1] > 0.55) & (V[:, 1] > 0.75) & (z < hd[2] - 0.03) & (z > -0.25), 620, area); p, n = V[i], N[i]; k = rng.random(len(i))      # the mane
        out.append((strands(p, n, np.array([[0, 0.1, -1.0]]) + J(len(i)) * 0.18, rng.uniform(0.09, 0.17, len(i)), 0.0065, rng.uniform(0.40, 0.95, len(i)), tone([0.10, 0.07, 0.055], [0.20, 0.12, 0.08], k), tone([0.21, 0.13, 0.095], [0.46, 0.27, 0.17], k)), i, 0.12))
        arm = skin & (np.abs(V[:, 0]) > 0.13) & (z > 0.22) & (z < 0.50) & (V[:, 1] < b[1] - 0.10) & (V[:, 1] > 0.50); i = pick(arm, 420, area); p, n = V[i], N[i]; k = rng.random(len(i))      # small wings on the arms
        out.append((strands(p, n * [1, 0.4, 0.4], np.array([[0, -0.55, -1.0]]) + J(len(i)) * 0.12, rng.uniform(0.10, 0.19, len(i)), 0.0115, 0.10, tone([0.13, 0.09, 0.07], [0.24, 0.16, 0.10], k), tone([0.20, 0.14, 0.10], [0.50, 0.33, 0.20], (np.sin(k * 40) + 1) / 2)), i, 0.12))
        i = pick(skin & (z < -1.02), 520, area); p, n = V[i], N[i]; w = np.stack([np.sign(p[:, 0] + rng.normal(0, 0.02, len(i))) * 0.55, 0 * i, -np.ones(len(i))], -1); far = np.clip((-1.02 - p[:, 2]) / 0.5, 0, 1); k = (np.sin(p[:, 2] * 45) + 1) / 2      # the fan of the tail
        out.append((strands(p, unit(n * 0.3 + [0, 1, 0]), w + J(len(i)) * 0.06, 0.12 + 0.14 * far, 0.013, 0.02, tone([0.16, 0.10, 0.07], [0.35, 0.22, 0.13], k), tone([0.12, 0.09, 0.075], [0.46, 0.35, 0.25], k)), i, 0.12))
    return out

# ------------------------------------------------------------
REST = {"person": {"head": np.array([0, 1.58, 0.05])}, "fernback": {"body": np.array([0, 0.66, 0]), "head": np.array([0, 0.44, 1.0])}, "duskrunner": {"body": np.array([0, 0.83, 0]), "head": np.array([0, 1.30, 0.66])}}
for name in NAMES:
    s = stage(16); s.render.image_settings.media_type = "IMAGE"; kind = "person" if name.startswith("person") else name; j = REST.get(kind, {}); own = kind not in REST; kind = "coat" if name == "wear_coat" else kind
    d = open(os.path.join(RAW, name + ".in"), "rb").read(); n, m = np.frombuffer(d, np.int32, 2); at = 8
    def take(k, t=np.float32, many=None):
        global at
        a = np.frombuffer(d, t, (many or n * k), at); at += a.nbytes; return a.reshape(-1, k) if k > 1 else a
    V, N, UV, gloss, which, much, idx = take(3), take(3), take(2), take(1), take(4), take(4), take(3, np.int32, m); paint = np.zeros((n, 3), np.float32)
    if own:
        paint = take(4)[:, :3] ** 2.2
        if kind != "coat": g = paint @ [0.35, 0.5, 0.15]; k = {"ashstrider": 0.85, "nestrobber": 0.72, "gloomfang": 0.8, "rotback": 0.8}.get(name, 0.58); paint = (g[:, None] + (paint - g[:, None]) * k) * [0.80, 0.76, 0.70] * (0.72 if k < 0.6 else 0.85)      # the colours of living things
        paint = paint.astype(np.float32)
    j["own"] = paint ** (1 / 2.2); j["head"] = j.get("head", np.array([0, 0, V[np.round(UV[:, 0]) == 5][:, 2].mean() if (np.round(UV[:, 0]) == 5).any() else 9.0]))
    B = np.stack([V[:, 0], -V[:, 2], V[:, 1]], -1); F = idx[:, ::-1]; sort = np.round(UV[:, 0]).astype(int)
    mats = beast(kind) if own and kind != "coat" else {"person": person, "fernback": fernback, "duskrunner": duskrunner, "coat": coat}[kind](j); order = sorted(k for k in mats if (sort == k).any())
    mo = Model(); mo.add(B, F, paint if own else (1, 1, 1)); mo.m = [np.array([order.index(k) for k in sort[F[:, 0]]], np.int32)]
    ob = mo.make([mats[k].m for k in order], name, tuple(range(len(order)))); me = ob.data
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=0.0015, area_weight=0.6); bpy.ops.object.mode_set(mode="OBJECT")
    bake = s.render.bake; bake.margin = 6; pics = {}
    for what, typ, samples in (("colour", "EMIT", 4), ("relief", "NORMAL", 4), ("shade", "AO", 48)):
        im = bpy.data.images.new(what, SIZE, SIZE, float_buffer=True, is_data=True); s.cycles.samples = samples
        for k in order: mats[k].show("colour" if what == "colour" else "relief", im)
        if typ == "NORMAL": bake.normal_space = "OBJECT"; bake.normal_r, bake.normal_g, bake.normal_b = "POS_X", "POS_Z", "NEG_Y"
        s.world.light_settings.distance = 0.22
        bpy.ops.object.bake(type=typ); px = np.empty(SIZE * SIZE * 4, np.float32); im.pixels.foreach_get(px); pics[what] = px.reshape(SIZE, SIZE, 4)[::-1, :, :3]
    def half(x): return (x[0::2, 0::2] + x[1::2, 0::2] + x[0::2, 1::2] + x[1::2, 1::2]) / 4
    ao = np.clip(half(pics["shade"]).mean(-1, keepdims=True), 0.12, 1) ** 0.85
    save("models/%s_skin.png" % name, np.concatenate([np.clip(half(pics["colour"]), 0, 1) ** (1 / 2.2), ao], -1)); save("models/%s_relief.png" % name, half(pics["relief"]))
    # every point once for each place it has in the pictures
    loop = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", loop); uv = np.empty(len(loop) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    key = np.stack([loop.astype(np.int64), np.round(uv[:, 0] * 16384).astype(np.int64), np.round(uv[:, 1] * 16384).astype(np.int64)], -1); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); back = back.ravel(); src = loop[first]
    e = np.cross(V[idx[:, 1]] - V[idx[:, 0]], V[idx[:, 2]] - V[idx[:, 0]]); fa = np.linalg.norm(e, axis=1) / 2; area = np.zeros(n); [np.add.at(area, idx[:, k], fa / 3) for k in range(3)]
    parts = [[V[src], N[src], UV[src], np.stack([uv[first, 0], 1 - uv[first, 1]], -1), np.concatenate([np.ones((len(src), 3)), gloss[src, None]], 1), which[src], much[src]]]; faces = [back.reshape(-1, 3)[:, ::-1]]; total = len(src)
    for (p, f, nn, c, grow), i, shine in dress(kind, V, N, sort, area, j, j):
        g = i[grow]; q = len(p); parts.append([p, nn, np.stack([50.0 + sort[g], np.clip(UV[g, 1] * 0.75 + 0.25, 0, 1)], -1), np.zeros((q, 2)), np.concatenate([c, np.full((q, 1), shine)], 1), which[g], much[g]])
        faces.append(f + total); total += q
    I = np.concatenate(faces).astype(np.int32)
    with open(os.path.join(RAW, name + ".out"), "wb") as o:
        o.write(np.array([total, I.size], np.int32).tobytes())
        for k in range(7): o.write(np.concatenate([p[k] for p in parts]).astype(np.float32).tobytes())
        o.write(I.tobytes())
    print("made", name, total, "points", len(I), "triangles", flush=True)
