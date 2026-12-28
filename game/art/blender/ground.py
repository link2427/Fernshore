"""Ground that repeats without a seam, seen by the same slanting camera.   blender -b --factory-startup -P ground.py -- grass litter sand rock"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import types
src = open(os.path.join(ART, "blender", "plants.py"), encoding="utf8").read().split("# ------------------------------------------------------------\nwant")[0].replace("import *\nfrom mathutils", "import *\nfrom mathutils")
P = types.ModuleType("plants"); P.__file__ = os.path.join(ART, "blender", "plants.py"); exec(compile(src, "plants", "exec"), P.__dict__)
W = 6.0; D = W / math.sin(ELEV); S = 2048
rng = P.rng = np.random.default_rng(3)

def wave(n, slope, low, seed, high=1e9):
    """Noise that repeats, -1 to 1: `low` is the largest wave, in parts of the tile"""
    r = np.random.default_rng(seed); f = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]) * n
    a = np.where((f >= low) & (f < high), np.maximum(f, 1e-6) ** -slope, 0)
    x = np.real(np.fft.ifft2(a * np.exp(2j * np.pi * r.random((n, n))))); return x / np.abs(x).max()

def cells(n, many, seed):
    """Distance to the crack between the two nearest of `many` stones, repeating"""
    p = np.random.default_rng(seed).random((many, 2)); g = (np.arange(n) + 0.5) / n; a = np.full((n, n), 9.0); b = a.copy(); who = np.zeros((n, n), int)
    for i, (x, y) in enumerate(p):
        dx = np.abs(g - x); dy = np.abs(g - y); d = np.hypot(np.minimum(dx, 1 - dx)[None], np.minimum(dy, 1 - dy)[:, None])
        near = d < a; b = np.where(near, a, np.minimum(b, d)); who = np.where(near, i, who); a = np.where(near, d, a)
    return b - a, who

def land(h, col, mat, smooth=True):
    """The surface itself, from heights and colours on a square grid"""
    n = len(h); h = np.pad(h, ((0, 1), (0, 1)), "wrap"); col = np.pad(col, ((0, 1), (0, 1), (0, 0)), "wrap"); k = np.linspace(-0.5, 0.5, n + 1)
    v = np.stack([np.broadcast_to(k * W, (n + 1, n + 1)), np.broadcast_to(k[:, None] * D, (n + 1, n + 1)), h], -1)
    i = (np.arange(n)[:, None] * (n + 1) + np.arange(n)).ravel(); f = np.concatenate([np.stack([i, i + 1, i + n + 2], -1), np.stack([i, i + n + 2, i + n + 1], -1)])
    m = Model(); m.add(v.reshape(-1, 3), f, col.reshape(-1, 3)); return m.make([mat], "land", (0,) if smooth else ())

def spots(n): return np.stack([(rng.random(n) - 0.5) * W, (rng.random(n) - 0.5) * D, np.zeros(n)], -1)
def height(h, p): n = len(h); return h[((p[:, 1] / D + 0.5) * n).astype(int) % n, ((p[:, 0] / W + 0.5) * n).astype(int) % n]
def tone(a, b, k): return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * np.clip(k, 0, 1)[..., None]

def field(m, n, tall, lean, width, cols, h, thick=None, mat=0):
    """Blades of grass all over"""
    p = spots(n)
    if thick is not None: p = p[height(thick, p) > rng.random(n)]
    n = len(p); p[:, 2] = height(h, p) - 0.005; a = rng.random(n) * 2 * np.pi; w = P.ways(a); H = rng.uniform(*tall, n); L = rng.uniform(*lean, n) * H; side = np.stack([-w[:, 1], w[:, 0], 0 * a], -1)
    t = np.linspace(0, 1, 5); v = p[:, None] + w[:, None] * (L[:, None] * t ** 1.8)[..., None] + UP * (H[:, None] * (t - 0.42 * t ** 2.2 * np.minimum(1.5, L / H * 1.3)[:, None]))[..., None]
    wd = width * rng.uniform(0.6, 1.3, n)[:, None] * (1.02 - t ** 1.8); q = np.stack([v - side[:, None] * wd[..., None], v + side[:, None] * wd[..., None]], 2).reshape(n, 10, 3)
    k = np.arange(4)[:, None] * 2; f = np.concatenate([k + [0, 1, 3], k + [0, 3, 2]]); c = tone(*cols, rng.random(n)); dead = rng.random(n) < 0.10; c[dead] = tone([0.17, 0.12, 0.05], [0.30, 0.23, 0.10], rng.random(dead.sum()))
    m.add(q.reshape(-1, 3), (f[None] + np.arange(n)[:, None, None] * 10).reshape(-1, 3), (c[:, None] * np.repeat(0.6 + 0.5 * t, 2)[None, :, None]).reshape(-1, 3), mat)

def strew(m, n, shape, size, cols, h, mat=0, up=0.25, lift=0.012):
    p = spots(n); p[:, 2] = height(h, p) + rng.random(n) * lift
    m.scatter(shape, p, frames(unit(P.ways(rng.random(n) * 7) + UP * rng.normal(0, up, (n, 1))), unit(UP + rng.normal(0, up, (n, 3)))), np.stack([rng.uniform(*size[0], n), rng.uniform(*size[1], n), np.full(n, size[2])], -1), tone(*cols, rng.random(n)), mat)

def grass():
    h = wave(512, 1.6, 2, 1) * 0.035; land(h, tone([0.030, 0.022, 0.012], [0.060, 0.044, 0.024], wave(512, 0.8, 8, 2) * 0.5 + 0.5), material("soil", 0, 0.95))
    m = Model(); thick = np.clip(0.75 + wave(512, 1.2, 3, 3) * 0.9, 0.25, 1)
    field(m, 150000, (0.04, 0.11), (0.3, 1.5), 0.0036, ([0.062, 0.092, 0.022], [0.150, 0.172, 0.048]), h, thick)
    field(m, 16000, (0.10, 0.19), (0.3, 1.2), 0.0034, ([0.085, 0.115, 0.030], [0.200, 0.205, 0.070]), h, np.clip(wave(512, 1.4, 3, 4) * 2.2, 0, 1))
    strew(m, 5000, P.LEAF, ((0.015, 0.035), (0.02, 0.04), 0.03), ([0.055, 0.095, 0.022], [0.115, 0.155, 0.040]), h, 0, 0.3, 0.05)      # clover
    strew(m, 900, P.LEAF, ((0.03, 0.07), (0.03, 0.05), 0.06), ([0.14, 0.08, 0.03], [0.25, 0.17, 0.07]), h, 0, 0.3, 0.05)
    return m.make([material("grass", 0.30, 0.55)])

def litter():
    h = wave(512, 1.5, 2, 11) * 0.05; land(h, tone([0.020, 0.014, 0.009], [0.050, 0.034, 0.020], wave(512, 0.8, 8, 12) * 0.5 + 0.5), material("soil", 0, 0.95, 0.8, 60))
    m = Model(); browns = ([0.055, 0.032, 0.016], [0.205, 0.125, 0.055])
    strew(m, 26000, P.LEAF, ((0.05, 0.13), (0.05, 0.10), 0.13), browns, h, 0, 0.30, 0.03)
    strew(m, 5000, P.LEAF, ((0.05, 0.11), (0.05, 0.09), 0.12), ([0.20, 0.13, 0.05], [0.32, 0.23, 0.10]), h, 0, 0.35, 0.04)
    strew(m, 60000, P.SLIP, ((0.03, 0.07), (0.018, 0.026), 0.02), ([0.06, 0.036, 0.016], [0.24, 0.145, 0.060]), h, 0, 0.15, 0.04)      # needles
    p = spots(420); a = P.ways(rng.random(420) * 7)
    for q, w in zip(p, a):
        l = rng.uniform(0.10, 0.42); s = np.array([-w[1], w[0], 0]); t = np.linspace(-0.5, 0.5, 6)[:, None]; z = height(h, q[None])[0] + 0.022
        m.tube(q + w * l * t + s * rng.normal(0, 0.05) * np.sin(t * 5) + UP * z, np.linspace(0.008, 0.003, 6) * rng.uniform(0.6, 1.6), tone([0.05, 0.035, 0.025], [0.17, 0.13, 0.095], np.array([rng.random()]))[0], 1, 6)
    field(m, 26000, (0.03, 0.07), (0.3, 1.3), 0.0030, ([0.045, 0.070, 0.016], [0.105, 0.130, 0.035]), h, np.clip(wave(512, 1.2, 3, 14) * 2.4 - 0.2, 0, 1))
    return m.make([material("dead", 0.12, 0.7), material("stick", 0, 0.9, 0.8, 40.0, vary=0.3)], smooth=(1,))

def sand():
    n = 1400; k = np.arange(n) / n; warp = wave(n, 1.7, 2, 21); y = k[:, None] * 34 * 2 * np.pi + warp * 7
    h = wave(n, 1.7, 2, 22) * 0.022 + np.abs(np.sin(y / 2)) * 0.007 * np.clip(0.55 + wave(n, 1.5, 2, 23) * 1.4, 0, 1) + wave(n, 0.35, 60, 24) * 0.0035
    land(h, tone([0.250, 0.190, 0.115], [0.400, 0.325, 0.215], wave(n, 0.5, 6, 25) * 1.1 + 0.5), material("sand", 0, 0.92, 0.35, 260.0, vary=0.14))
    m = Model(); pebble = P.ball(8)
    strew(m, 5200, pebble, ((0.002, 0.0055), (0.002, 0.005), 0.003), ([0.07, 0.055, 0.04], [0.45, 0.40, 0.32]), h, 0, 0.1, 0.002)
    strew(m, 260, pebble, ((0.008, 0.022), (0.007, 0.017), 0.008), ([0.09, 0.08, 0.07], [0.34, 0.31, 0.27]), h, 0, 0.1, 0.002)
    strew(m, 170, P.LEAF, ((0.012, 0.03), (0.02, 0.04), 0.05), ([0.50, 0.42, 0.34], [0.70, 0.65, 0.58]), h, 0, 0.2, 0.004)      # bits of shell
    return m.make([material("bits", 0, 0.6)], smooth=(0,))

def rock():
    n = 1600; a, who = cells(n, 26, 31); b, w2 = cells(n, 150, 32); r = np.random.default_rng(33); g = (np.arange(n) + 0.5) / n
    warp = (wave(n, 1.5, 3, 34) * n * 0.035).astype(int); iy = (np.arange(n)[:, None] + warp) % n; ix = (np.arange(n)[None] + np.roll(warp, 311, 0)) % n
    a, who, b, w2 = a[iy, ix], who[iy, ix], b[iy, ix], w2[iy, ix]
    ridge = 1 - np.abs(wave(n, 1.35, 2, 35)) * 3.0
    h = wave(n, 1.6, 1.5, 36) * 0.16 + r.uniform(0, 0.11, 26)[who] + r.uniform(0, 0.022, 150)[w2] - (0.02 + 0.10 * np.clip(0.4 + wave(n, 1.3, 2, 42) * 2, 0, 1)) * np.exp(-a * 190) - 0.018 * np.exp(-b * 260) + ridge * 0.035 + wave(n, 1.45, 5, 37) * 0.075 + wave(n, 0.6, 90, 41) * 0.006
    c = tone([0.105, 0.100, 0.092], [0.215, 0.203, 0.183], wave(n, 1.0, 3, 38) * 1.0 + 0.5) * r.uniform(0.85, 1.15, 26)[who][..., None] * (0.35 + 0.65 * (1 - np.exp(-a * 120)))[..., None]
    lichen = np.clip((wave(n, 1.1, 6, 39) - 0.20) * 9, 0, 1) * 0.55; c = c + (np.array([0.25, 0.25, 0.17]) - c) * lichen[..., None]
    land(h, c, material("rock", 0, 0.88, 0.7, 45.0, vary=0.22))
    m = Model(); moss = np.clip(np.exp(-a * 70) * 1.5 - 0.25 + wave(n, 1.2, 3, 40) * 0.8, 0, 1)
    field(m, 60000, (0.008, 0.026), (0.3, 1.2), 0.0032, ([0.030, 0.045, 0.010], [0.085, 0.105, 0.028]), h, moss)
    strew(m, 1500, P.ball(8), ((0.004, 0.017), (0.004, 0.013), 0.007), ([0.08, 0.075, 0.07], [0.25, 0.235, 0.21]), h, 0, 0.2, 0.003)
    return m.make([material("moss", 0.1, 0.8)])

want = sys.argv[sys.argv.index("--") + 1:]
# the average colour each had before: the ground shader is tuned to it
MEAN = {"grass": (0.343, 0.377, 0.166), "litter": (0.232, 0.183, 0.107), "sand": (0.755, 0.660, 0.488), "rock": (0.385, 0.370, 0.345)}
stage(128)
for name in want:
    {"grass": grass, "litter": litter, "sand": sand, "rock": rock}[name]()
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:      # neighbours, so that plants reach over the edges and shade the other side
        for x in (-1, 0, 1):
            for y in (-1, 0, 1):
                if x or y: q = bpy.data.objects.new("copy", o.data); q.location = (x * W, y * D, 0); bpy.context.collection.objects.link(q)
    aim(W, W, 0.5, S / W)
    c, a, n = shoot(); c = film(c)
    low = np.stack([np.real(np.fft.ifft2(np.fft.fft2(c[..., i]) * (np.hypot(np.fft.fftfreq(S)[:, None], np.fft.fftfreq(S)[None]) * S < 3.5))) for i in range(3)], -1)
    c = c - 0.75 * (low - low.mean((0, 1)))                                    # large patches would give the repeat away
    print(name, "mean", c.mean((0, 1)).round(3), flush=True)
    was = os.path.join(tempfile.gettempdir(), "fern_mean_%s.txt" % name)
    c = c * (np.array(MEAN[name]) / c.mean((0, 1)))
    save("ground_%s.webp" % name, np.clip(c, 0, 1))
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]: bpy.data.objects.remove(o)
