"""blender -b --factory-startup -P plants.py -- conifer leafy small rocks tall wet dry bamboo     (any of these)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from mathutils import noise as mn, Vector

rng = np.random.default_rng(1)
lerp = lambda a, b, k: np.asarray(a) + (np.asarray(b) - np.asarray(a)) * k
def ways(a): return np.stack([np.cos(a), np.sin(a), np.zeros_like(a)], -1)
def shades(a, b, k): return lerp(np.array(a)[None], np.array(b)[None], np.asarray(k)[:, None])

# small shapes ------------------------------------------------
LEAF = (np.array([[0, 0, 0], [0.30, 0.20, 0.05], [0.68, 0.17, 0.03], [1, 0, -0.10], [0.68, -0.17, 0.03], [0.30, -0.20, 0.05], [0.33, 0, 0], [0.68, 0, -0.02]]),
        np.array([[0, 6, 1], [6, 2, 1], [6, 7, 2], [7, 3, 2], [0, 5, 6], [6, 5, 4], [6, 4, 7], [7, 4, 3]]))
SLIP = (np.array([[0, 0.10, 0], [0, -0.10, 0], [0.55, 0.11, 0.04], [0.55, -0.11, 0.04], [1, 0, -0.04]]), np.array([[0, 1, 2], [1, 3, 2], [2, 3, 4]]))

def needles(many, long, wide, spread, seed, flat=0.0):
    """A twig, one unit long, covered in needles"""
    r = np.random.default_rng(seed)
    t = np.linspace(0, 1, many) ** 0.9; a = r.random(many) * 2 * np.pi
    d = np.stack([np.full(many, 1 - spread) + r.normal(0, 0.12, many), np.cos(a) * spread, np.sin(a) * spread * (1 - flat)], -1)
    d = unit(d); L = long * (1.1 - 0.55 * t) * r.uniform(0.75, 1.15, many)
    o = np.stack([t, 0 * t, -0.10 * t * t], -1)
    s = unit(np.cross(d, r.normal(size=(many, 3)))) * wide
    v = np.stack([o - s, o + s, o + d * L[:, None]], 1).reshape(-1, 3)
    return v, np.arange(many * 3).reshape(-1, 3), np.tile([0.72, 0.72, 1.18], many)

def spruce(s, snow=False, bare=False):
    global rng; rng = np.random.default_rng(100 + s)
    m = Model(); tall = [6.9, 6.2, 6.5][s]
    bark = np.array([0.075, 0.050, 0.034])
    z = np.linspace(0, tall, 30)
    m.tube(np.stack([0.05 * np.sin(z * 0.7 + s), 0.04 * np.cos(z * 0.9), z], -1), 0.20 * (1 - z / tall) ** 0.8 + 0.012 + 0.10 * np.exp(-z * 6), bark, 1, 14, 0.05, rng)
    for k in range(6):
        w = ways(np.array(k * 1.05 + s))
        m.tube([UP * 0.16, w * 0.2 + UP * 0.07, w * 0.42 - UP * 0.03], [0.09, 0.06, 0.02], bark, 1, 7, 0.08, rng)
    twig = [needles(64, 0.34, 0.016, 0.62, k) for k in range(5)]
    at, along, size, tone = [], [], [], []
    y = 0.95
    while y < tall - 0.06:
        part = y / tall
        reach = (1.62 * (1 - part) ** 0.86 + 0.03) * rng.uniform(0.86, 1.08)
        many = rng.integers(7, 10) if part < 0.8 else 6
        for b in range(many):
            a = rng.random() * 0.5 + b * 2 * np.pi / many + y * 3.1
            w = ways(np.array(a)); side = np.array([-w[1], w[0], 0]); l = reach * rng.uniform(0.72, 1.08)
            t = np.linspace(0, 1, 9)[:, None]
            if bare and rng.random() < 0.35: continue
            sag = (0.42 * (1 - part) + 0.08) * l
            pts = UP * y + w * l * t + UP * (-sag * np.sin(t * 2.2) + 0.12 * l * t ** 3 + 0.25 * part * l * t) + side * (rng.normal() * 0.10 * t ** 2)
            m.tube(pts, np.linspace(0.026, 0.005, 9) * (0.6 + l * 0.4), bark * 0.9, 1, 5)
            if bare:
                for q in range(5):
                    p0 = pts[rng.integers(3, 8)]; m.tube([p0, p0 + (w + side * rng.choice([-1, 1]) * 0.9) * 0.14 * l - UP * 0.05], [0.007, 0.003], bark * 0.8, 1, 4)
                continue
            n = int(30 + 62 * l)
            u = rng.random(n) ** 0.62; sd = rng.choice([-1.0, 1.0], n)
            i = np.clip(u * 8, 0, 7.99); p = pts[i.astype(int)] + (pts[i.astype(int) + 1] - pts[i.astype(int)]) * (i % 1)[:, None]
            off = rng.random(n) * (1 - u * 0.75) * 0.40 * l
            d = unit(w[None] * rng.uniform(0.5, 1.0, n)[:, None] + side[None] * (sd * rng.uniform(0.35, 1.1, n))[:, None] - UP[None] * rng.uniform(0.18, 0.60, n)[:, None])
            p = p + side[None] * (sd * off)[:, None] + w[None] * (off * 0.45)[:, None] - UP[None] * (off * 0.30 + rng.random(n) * 0.03)[:, None]
            at.append(p); along.append(d); size.append(rng.uniform(0.13, 0.23, n)); tone.append(np.clip(u * 0.75 + rng.normal(0, 0.18, n), 0, 1))
        y += (0.20 if part < 0.75 else 0.13) * rng.uniform(0.8, 1.2)
    if not bare:
        n = 60; h = rng.random(n); at.append(np.stack([0 * h, 0 * h, tall - 0.9 + 1.1 * h], -1)); along.append(unit(ways(rng.random(n) * 7) * 0.8 + UP * (0.3 + h[:, None]))); size.append(0.24 - 0.13 * h); tone.append(np.ones(n))
        at, along, size, tone = map(np.concatenate, (at, along, size, tone))
        which = rng.integers(0, 5, len(at))
        col = shades([0.040, 0.070, 0.024], [0.135, 0.180, 0.055], tone)
        old = rng.random(len(at)) < 0.025; col[old] = [0.15, 0.085, 0.035]
        for k in range(5):
            q = which == k
            m.scatter(twig[k], at[q], frames(along[q], unit(UP + rng.normal(0, 0.3, (q.sum(), 3)))), size[q], col[q], 0)
    m.make([material("needle", 0.18, 0.55, snow=snow), BARK()], smooth=(1,))

def BARK(): return material("bark", 0, 0.9, 1.0, 26.0, (1, 1, 0.22), 0.45)
def GREEN(): return material("leaf", 0.32, 0.42)

def araucaria():
    """Monkey puzzle: a tall trunk, ropes of overlapping scales in a wide crown"""
    global rng; rng = np.random.default_rng(12)
    m = Model(); tall = 6.7; bark = np.array([0.060, 0.043, 0.031])
    z = np.linspace(0, tall, 40)
    m.tube(np.stack([0.06 * np.sin(z * 0.6), 0 * z, z], -1), 0.21 * (1 - 0.72 * z / tall) + 0.10 * np.exp(-z * 7) + 0.008 * np.sin(z * 26), bark, 1, 16, 0.03, rng)
    for k in range(6):
        w = ways(np.array(k * 1.05)); m.tube([UP * 0.15, w * 0.22 + UP * 0.06, w * 0.46 - UP * 0.03], [0.10, 0.07, 0.02], bark, 1, 7, 0.08, rng)
    r = np.random.default_rng(5); n = 90; t = np.linspace(0, 1, n); a = np.arange(n) * 2.399
    o = np.stack([t, np.cos(a) * 0.09, np.sin(a) * 0.09], -1); d = unit(np.stack([np.full(n, 0.85), np.cos(a), np.sin(a)], -1)); q = frames(d, np.stack([-np.ones(n), np.cos(a), np.sin(a)], -1))
    rope = Model(); rope.scatter(SLIP, o, q, np.array([[0.20, 0.42, 0.20]]) * (1.1 - 0.45 * t)[:, None], np.ones(3))
    rope = (np.concatenate(rope.v), np.concatenate(rope.f), np.tile([0.55, 0.55, 0.95, 0.95, 1.25], n))
    at, along, size, tone = [], [], [], []
    for ring in range(11):
        f = ring / 10; y = lerp(3.0, tall - 0.05, f); reach = lerp(1.95, 0.50, f ** 1.7); many = 8 if ring < 8 else 6
        for b in range(many):
            w = ways(np.array(b * 2 * np.pi / many + ring * 0.71 + rng.normal(0, 0.12))); side = np.array([-w[1], w[0], 0]); l = reach * rng.uniform(0.82, 1.08)
            t = np.linspace(0, 1, 9)[:, None]
            pts = UP * y + w * l * t + UP * l * (-0.34 * t + 0.46 * t ** 2.4) + UP * 0.25 * f * t
            m.tube(pts, np.linspace(0.034, 0.012, 9), bark * 0.8, 1, 6)
            for k in range(1, 8):
                at.append(pts[k]); along.append(unit(pts[k + 1] - pts[k])); size.append(0.24 * l + 0.05); tone.append(0.3 + 0.5 * k / 8)
                if k > 1:
                    for sd in (-1, 1):
                        L = l * 0.40 * (1.15 - k / 9) * rng.uniform(0.8, 1.15); d = unit(w * 0.75 + side * sd * 0.9 + UP * rng.uniform(-0.05, 0.25))
                        for h in range(2): at.append(pts[k] + d * L * h * 0.52); along.append(unit(d + UP * 0.35 * h)); size.append(L * 0.60 + 0.04); tone.append(0.25 + 0.4 * h + rng.random() * 0.35)
    for k in range(14): at.append(np.array([0, 0, tall - 0.30 + 0.02 * k])); along.append(unit(ways(np.array(k * 2.4)) * 0.7 + UP)); size.append(0.26); tone.append(0.9)
    at, along, size, tone = map(np.array, (at, along, size, tone))
    m.scatter(rope, at, frames(along, np.tile(UP, (len(at), 1))), np.stack([size, np.full(len(at), 0.34), np.full(len(at), 0.34)], -1), shades([0.040, 0.075, 0.032], [0.120, 0.165, 0.060], np.clip(tone, 0, 1)), 0)
    m.make([material("scale", 0.12, 0.38), BARK()], smooth=(1,))

def fronds(m, roots, way, long, rise, droop, wide, pairs, col, fine=True, twist=0.0):
    """Arching feathered leaves. fine: every leaflet is itself a small feather, as on ferns"""
    for i in range(len(roots)):
        w = unit(way[i]); side = np.array([-w[1], w[0], 0]); t = np.linspace(0, 1, pairs + 1)[:, None]
        bend = rng.normal(0, 0.10) * long[i]
        pts = roots[i] + w * long[i] * (t - 0.14 * t * t) + UP * (rise[i] * t - droop[i] * t * t) + side * bend * t * t
        m.tube(pts[:: max(1, pairs // 14)], np.linspace(0.013, 0.003, len(pts[:: max(1, pairs // 14)])), np.array([0.10, 0.085, 0.030]), 2, 5)
        on = unit(np.gradient(pts, axis=0)); up = unit(np.cross(on, side)); up *= np.sign(up[:, 2:3] + 1e-6)
        k = np.arange(1, pairs + 1); f = k / pairs
        env = wide[i] * np.sin(np.minimum(1, f * 0.98 + 0.13) * np.pi * 0.93) ** 0.8 + 0.012
        for sd in (-1, 1):
            d = unit(side * sd + on[k] * 0.38 - UP * rng.uniform(0.10, 0.32, (pairs, 1)) + rng.normal(0, 0.05, (pairs, 3)))
            c = np.broadcast_to(col[i], (pairs, 3)) * rng.uniform(0.80, 1.20, (pairs, 1))
            if not fine:
                m.scatter(LEAF, pts[k], frames(d, up[k]), np.stack([env, np.full(pairs, 0.045), np.full(pairs, 0.05)], -1), c, 0); continue
            q = 11; u = (np.arange(q) + 0.4) / q
            o = pts[k][:, None] + d[:, None] * (env[:, None] * u[None])[..., None] - UP * (0.10 * env[:, None] * u[None] ** 2)[..., None]
            for s2 in (-1, 1):
                e = unit(on[k][:, None] * s2 + d[:, None] * 0.55 + rng.normal(0, 0.06, (pairs, q, 3)))
                z = np.repeat(up[k][:, None], q, 1)
                L = (0.33 * long[i] / pairs * 2.2 * (1.1 - 0.75 * u))[None] * np.minimum(1, env / wide[i] * 1.4)[:, None]
                m.scatter(SLIP, o.reshape(-1, 3), frames(e.reshape(-1, 3), z.reshape(-1, 3)), np.stack([L.ravel(), np.full(pairs * q, 0.095), np.full(pairs * q, 0.05)], -1), np.repeat(c, q, 0) * rng.uniform(0.85, 1.15, (pairs * q, 1)), 0)

def STALK(): return material("stalk", 0.1, 0.6)

def tree_fern(s, bare=False):
    global rng; rng = np.random.default_rng(1100 + s)
    m = Model(); top = np.array([rng.uniform(-0.3, 0.3), 0, [2.9, 0, 2.5][s]]); bark = np.array([0.060, 0.038, 0.024])
    t = np.linspace(0, 1, 22)[:, None]; pts = top * t + np.array([0.10, 0, 0]) * np.sin(t * 3.0)
    m.tube(pts, np.linspace(0.20, 0.125, 22), bark, 1, 14, 0.10, rng)
    n = 2600; f = rng.random(n); a = rng.random(n) * 2 * np.pi; o = ways(a)      # the shaggy coat of old roots
    p = top * f[:, None] + np.array([0.10, 0, 0]) * np.sin(f * 3)[:, None] + o * lerp(0.19, 0.12, f)[:, None]
    m.scatter(SLIP, p, frames(unit(o * 0.45 - UP + rng.normal(0, 0.22, (n, 3))), o), np.stack([rng.uniform(0.07, 0.17, n), np.full(n, 0.07), np.full(n, 0.1)], -1), shades(bark * 0.7, [0.15, 0.095, 0.055], rng.random(n)), 1)
    if not bare:
        for ring, (many, l, rise, droop, wide) in enumerate([(9, 2.05, 0.60, 1.35, 0.37), (9, 1.85, 1.10, 1.25, 0.36), (6, 1.10, 1.05, 0.55, 0.20)]):
            a = np.arange(many) * 2 * np.pi / many + ring * 0.35 + rng.normal(0, 0.10, many)
            col = shades([0.050, 0.095, 0.022], [0.125, 0.175, 0.040], np.clip(rng.random(many) * 0.6 + ring * 0.2, 0, 1))
            if ring == 0: col[s % 5] = [0.17, 0.095, 0.035]; col[(s + 4) % 9] = [0.14, 0.10, 0.035]
            fronds(m, np.tile(top, (many, 1)), ways(a), l * rng.uniform(0.88, 1.08, many), np.full(many, rise) * rng.uniform(0.8, 1.2, many), np.full(many, droop) * rng.uniform(0.85, 1.15, many), np.full(many, wide), 44, col)
        for k in range(4):
            w = ways(np.array(k * 1.7)); t = np.linspace(0, 1, 18)[:, None]      # young leaves still rolled up
            m.tube(top + UP * 0.42 * t + w * (0.05 * t + 0.045 * np.sin(t * 9) * t), np.linspace(0.022, 0.012, 18), [0.10, 0.11, 0.035], 2, 7)
    m.make([GREEN(), BARK(), STALK()], smooth=(1, 2))

def broadleaf(bare=False):
    global rng; rng = np.random.default_rng(306)
    m = Model(); bark = np.array([0.072, 0.056, 0.041]); ends = []
    def grow(p, d, l, r, level):
        n = 7; pts = [p]; q = d
        for k in range(n):
            q = unit(q + rng.normal(0, [0.035, 0.10, 0.13, 0.13][level], 3) + UP * (0.05 if level < 2 else -0.03)); pts.append(pts[-1] + q * l / n)
        m.tube(pts, np.linspace(r, r * 0.55, n + 1), bark, 1, 12 if level == 0 else 7 if level < 3 else 4, 0.04, rng)
        if level == 3: ends.append((np.array(pts), q)); return
        kids = [9, 7, 7][level]
        for k in range(kids):
            i = n if k == 0 else rng.integers([6, 3, 2][level], n + 1)
            a = rng.random() * 0.8 + k * 2.399; e = frames(q[None], UP[None] + 1e-3)[0]
            out = e[:, 1] * np.cos(a) + e[:, 2] * np.sin(a)
            nd = unit(q * [0.62, 0.8, 0.8][level] + out * [1.05, 0.9, 0.9][level] + UP * [0.30, 0.06, 0.0][level])
            grow(pts[i], nd, l * rng.uniform(0.50, 0.72) * [0.86, 0.95, 0.85][level], r * [0.50, 0.50, 0.42][level], level + 1)
    grow(np.zeros(3), unit([0.03, 0, 1]), 2.45, 0.235, 0)
    for k in range(6):
        w = ways(np.array(k * 1.05)); m.tube([UP * 0.20, w * 0.27 + UP * 0.07, w * rng.uniform(0.34, 0.50) - UP * 0.05], [0.13, 0.09, 0.03], bark, 1, 7, 0.08, rng)
    if not bare:
        for pts, d in ends:
            n = 34; i = rng.integers(1, len(pts), n); a = ways(rng.random(n) * 7)
            dd = unit(a + d * 0.6 + UP * rng.uniform(-0.45, 0.30, (n, 1)))
            c = shades([0.036, 0.072, 0.016], [0.115, 0.155, 0.036], np.clip(rng.random(n) * 0.7 + 0.3 * rng.random(), 0, 1))
            m.scatter(LEAF, pts[i] + rng.normal(0, 0.035, (n, 3)), frames(dd, unit(UP + rng.normal(0, 0.45, (n, 3)))), np.stack([rng.uniform(0.09, 0.145, n), np.full(n, 0.135), np.full(n, 0.2)], -1), c, 0)
    m.make([GREEN(), BARK()], smooth=(1,))

def ball(n=12):
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, n, endpoint=False), np.linspace(0, np.pi, n // 2 + 1)); v = np.stack([np.sin(b) * np.cos(a), np.sin(b) * np.sin(a), np.cos(b)], -1).reshape(-1, 3)
    f = []
    for y in range(n // 2):
        for x in range(n): p, q = y * n + x, y * n + (x + 1) % n; f += [[p, p + n, q], [q, p + n, q + n]]
    return v, np.array(f)

def bush(s, berries):
    global rng; rng = np.random.default_rng(500 + s)
    m = Model(); bark = np.array([0.10, 0.07, 0.045]); tips = []
    for k in range(26):
        a = k * 2.399; lean = np.sqrt((k + 0.5) / 26); w = ways(np.array(a)); l = rng.uniform(0.62, 0.86)
        t = np.linspace(0, 1, 8)[:, None]; pts = w * lean * 0.68 * (t * 0.6 + t * t * 0.4) + UP * l * (t - 0.30 * lean * t * t) * (1.05 - 0.35 * lean)
        m.tube(pts, np.linspace(0.013, 0.004, 8), bark, 1, 5)
        for j in range(2, 8):
            for h in range(4):
                d = unit(ways(np.array(rng.random() * 7)) + w * 0.4 + UP * rng.uniform(-0.1, 0.8)); e = pts[j] + d * rng.uniform(0.08, 0.16); m.tube([pts[j], e], [0.004, 0.002], bark, 1, 3); tips.append((pts[j], e, d))
    n = len(tips); A = np.array([x[0] for x in tips]); B = np.array([x[1] for x in tips]); D = np.array([x[2] for x in tips])
    for k in range(9):
        f = rng.random((n, 1)); d = unit(D * 0.5 + rng.normal(0, 0.7, (n, 3)) + UP * 0.15)
        m.scatter(LEAF, lerp(A, B, f), frames(d, unit(UP + rng.normal(0, 0.4, (n, 3)))), np.stack([rng.uniform(0.055, 0.095, n), np.full(n, 0.095), np.full(n, 0.12)], -1), shades([0.030, 0.066, 0.016], [0.095, 0.145, 0.036], rng.random(n)), 0)
    order = np.argsort(-(B[:, 2] * 1.1 - B[:, 1] * 0.6 + rng.random(n) * 0.5))
    for g in order[: berries * 15]:
        k = 4; p = B[g] + D[g] * 0.02 + rng.normal(0, 0.016, (k, 3)) + UP * 0.012; r = rng.uniform(0.015, 0.021, k)
        m.scatter(ball(), p, np.tile(np.eye(3), (k, 1, 1)), r, shades([0.30, 0.008, 0.012], [0.52, 0.025, 0.02], rng.random(k)), 2)
    m.make([GREEN(), BARK(), material("berry", 0, 0.22, coat=0.5)], smooth=(1, 2))

def blades(m, n, spread, tall, lean, width, cols, mat=0, dead=0.0):
    a = rng.random(n) * 2 * np.pi; w = ways(a); root = ways(rng.random(n) * 7) * (np.sqrt(rng.random(n)) * spread)[:, None]
    h = rng.uniform(*tall, n); le = rng.uniform(*lean, n) * h; side = np.stack([-w[:, 1], w[:, 0], 0 * a], -1)
    t = np.linspace(0, 1, 7); v = root[:, None] + w[:, None] * (le[:, None] * t ** 2.1)[..., None] + UP * (h[:, None] * (t - 0.33 * t ** 2.4 * np.minimum(1.6, le / h * 1.7)[:, None]))[..., None]
    wd = width * rng.uniform(0.7, 1.3, n)[:, None] * (1.02 - t ** 1.6)
    pts = np.stack([v - side[:, None] * wd[..., None], v + side[:, None] * wd[..., None]], 2).reshape(n, 14, 3)
    k = np.arange(6)[:, None] * 2; f = np.concatenate([k + [0, 1, 3], k + [0, 3, 2]]); c = shades(*cols, rng.random(n))
    if dead: c[rng.random(n) < dead] = [0.24, 0.17, 0.07]
    m.add(pts.reshape(-1, 3), (f[None] + np.arange(n)[:, None, None] * 14).reshape(-1, 3), (c[:, None] * np.repeat(0.80 + 0.45 * t, 2)[None, :, None]).reshape(-1, 3), mat)

def tuft(s, cut=False):
    global rng; rng = np.random.default_rng(700 + s); m = Model()
    blades(m, 520, 0.10, (0.10, 0.22) if cut else (0.45, 0.98), (0.05, 0.75), 0.0050, ([0.33, 0.25, 0.09], [0.19, 0.19, 0.055]), dead=0.15)
    if not cut:
        for k in range(16):      # seed heads
            w = ways(np.array(rng.random() * 7)); h = rng.uniform(0.85, 1.12); l = rng.uniform(0.15, 0.4); t = np.linspace(0, 1, 8)[:, None]; p = w * l * t ** 2 + UP * h * (t - 0.18 * t ** 3)
            m.tube(p, 0.003, [0.30, 0.23, 0.10], 0, 4); q = 46; f = rng.random(q); i = lerp(p[5], p[7], f[:, None])
            m.scatter(SLIP, i, frames(unit((p[7] - p[5]) + rng.normal(0, 0.10, (q, 3))), rng.normal(size=(q, 3))), np.stack([np.full(q, 0.045), np.full(q, 0.05), np.full(q, 0.05)], -1), [0.42, 0.31, 0.14], 0)
    m.make([material("straw", 0.30, 0.5)])

def sprouts(s):
    global rng; rng = np.random.default_rng(710 + s); m = Model()
    blades(m, 150, 0.16, (0.12, 0.34), (0.15, 0.95), 0.0052, ([0.045, 0.078, 0.016], [0.105, 0.138, 0.034]), dead=0.08)
    m.make([material("grass", 0.32, 0.45)])

def low_fern(s):
    global rng; rng = np.random.default_rng(800 + s); m = Model()
    for many, l, rise, droop, wide in ((8, 0.82, 0.42, 0.46, 0.16), (6, 0.62, 0.62, 0.42, 0.13), (3, 0.34, 0.42, 0.18, 0.06)):
        a = np.arange(many) * 2 * np.pi / many + rng.random() * 6 + rng.normal(0, 0.14, many)
        fronds(m, np.tile(UP * 0.03, (many, 1)), ways(a), l * rng.uniform(0.85, 1.1, many), np.full(many, rise), np.full(many, droop), np.full(many, wide), 34, shades([0.045, 0.090, 0.020], [0.120, 0.170, 0.042], rng.random(many)))
    m.make([GREEN(), BARK(), STALK()], smooth=(2,))

def cycad():
    global rng; rng = np.random.default_rng(1201); m = Model(); bark = np.array([0.085, 0.060, 0.040])
    m.tube([[0, 0, 0], [0, 0, 0.13], [0, 0, 0.27]], [0.13, 0.14, 0.09], bark, 1, 14, 0.06, rng)
    n = 260; a = rng.random(n) * 7; o = ways(a); m.scatter(SLIP, o * 0.125 + UP * rng.uniform(0.02, 0.27, (n, 1)), frames(unit(o + UP * 0.8), UP + o), np.array([[0.06, 0.16, 0.2]]), shades(bark, bark * 2.2, rng.random(n)), 1)
    for many, l, rise, droop, wide in ((11, 0.86, 0.26, 0.40, 0.135), (9, 0.74, 0.55, 0.42, 0.13), (5, 0.42, 0.62, 0.20, 0.08)):
        a = np.arange(many) * 2 * np.pi / many + rng.random() * 6 + rng.normal(0, 0.08, many)
        fronds(m, np.tile(UP * 0.26, (many, 1)), ways(a), l * rng.uniform(0.9, 1.08, many), np.full(many, rise), np.full(many, droop), np.full(many, wide), 40, shades([0.032, 0.070, 0.022], [0.085, 0.135, 0.040], rng.random(many)), fine=False)
    k = 150; h = np.arange(k) / k; m.scatter(SLIP, ways(np.arange(k) * 2.399) * (0.055 * np.sin(h * 2.6 + 0.4))[:, None] + UP * (0.27 + 0.20 * h)[:, None], frames(unit(ways(np.arange(k) * 2.399) + UP * 0.7), UP[None] + ways(np.arange(k) * 2.399)), np.array([[0.034, 0.12, 0.2]]), [0.20, 0.115, 0.045], 1)
    m.make([material("cycad", 0.16, 0.50), BARK(), STALK()], smooth=(2,))

def horsetail():
    global rng; rng = np.random.default_rng(1302); m = Model()
    for k in range(17):
        o = ways(np.array(rng.random() * 7)) * np.sqrt(rng.random()) * 0.40; tall = rng.uniform(0.45, 0.90); c = shades([0.065, 0.105, 0.030], [0.135, 0.170, 0.055], [rng.random()])[0]
        n = int(tall / 0.05); f = np.linspace(0, 1, n); p = o + np.outer(f ** 1.6, o * 0.35 + rng.normal(0, 0.03, 3)) + UP * (tall * f)[:, None]
        m.tube(p, np.linspace(0.011, 0.004, n), c * 0.85, 2, 7)
        for i in range(2, n):
            q = 15; a = np.arange(q) * 2 * np.pi / q + i; d = unit(ways(a) + UP * rng.uniform(0.45, 0.85, (q, 1))); L = 0.19 * (1.06 - f[i]) * min(1, f[i] * 5) + 0.012
            m.scatter(SLIP, np.tile(p[i], (q, 1)), frames(d, np.tile(UP, (q, 1))), np.stack([np.full(q, L), np.full(q, 0.024), np.full(q, 0.05)], -1), c * rng.uniform(0.8, 1.25, (q, 1)), 0)
    m.make([material("tail", 0.22, 0.45), BARK(), STALK()], smooth=(2,))

# stones ------------------------------------------------------
def boulder(m, at, size, seed, col, mat=0, detail=6, cuts=16):
    import bmesh
    r = np.random.default_rng(seed); b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=detail, radius=1.0)
    v = np.array([x.co[:] for x in b.verts]); f = np.array([[x.index for x in q.verts] for q in b.faces]); b.free()
    n = unit(r.normal(size=(cuts, 3)) * [1, 1, 0.8]); h = r.uniform(0.62, 1.0, cuts)      # flat broken faces
    dot = v @ n.T; k = np.where(dot > 0.05, h / np.maximum(dot, 0.05), 9.0); k = np.sort(k, 1); rad = np.minimum(1.0, k[:, 0] - 0.05 * np.exp(-(k[:, 1] - k[:, 0]) * 14))
    o = Vector(r.uniform(-50, 50, 3)); t = np.empty(len(v)); u = np.empty(len(v))
    for i, p in enumerate(v):
        q = Vector(p); t[i] = mn.fractal(q * 1.7 + o, 1.0, 2.1, 7); u[i] = mn.ridged_multi_fractal(q * 1.5 + o, 0.9, 2.2, 6, 1.0, 2.0)
    rad = rad * (1 + 0.085 * t + 0.030 * (u - 1.4))
    m.add(v * rad[:, None] * size + at, f, np.asarray(col) * (1 + 0.30 * np.clip(t, -1, 1))[:, None], mat)

def STONE(moss): return material("stone", 0, 0.85, 0.8, 30.0, vary=0.34, moss=moss)

def rock(s):
    global rng; rng = np.random.default_rng(40 + s); m = Model()
    col = [[0.155, 0.148, 0.135], [0.135, 0.132, 0.126], [0.170, 0.155, 0.130], [0.128, 0.128, 0.130]][s]
    boulder(m, [0, 0, 0.17], [[0.66, 0.52, 0.52], [0.58, 0.56, 0.60], [0.70, 0.50, 0.44], [0.60, 0.54, 0.55]][s], 10 + s, col)
    boulder(m, [0.42 - 0.8 * (s % 2), -0.26, 0.04], [0.27, 0.23, 0.19], 20 + s, col, detail=5)
    boulder(m, [-0.38 + 0.7 * (s % 2), -0.34, 0.02], [0.15, 0.13, 0.11], 30 + s, col, detail=5)
    for k in range(26):
        w = ways(np.array(rng.random() * 7)) * rng.uniform(0.58, 0.95) * [1, 0.85, 1]; z = rng.uniform(0.012, 0.045)
        boulder(m, w + UP * z * 0.3, np.array([1.2, 1, 0.75]) * z, 100 + k, np.array(col) * rng.uniform(0.7, 1.15), detail=2)
    m.make([STONE(0.62)], smooth=(0,))

def campfire():
    global rng; rng = np.random.default_rng(77); m = Model()
    for k in range(11):
        w = ways(np.array(k * 2 * np.pi / 11 + rng.normal(0, 0.06))); boulder(m, w * 0.54 + UP * 0.05, np.array([rng.uniform(0.12, 0.17), rng.uniform(0.11, 0.15), rng.uniform(0.10, 0.14)]), 60 + k, np.array([0.125, 0.118, 0.108]) * rng.uniform(0.7, 1.1), detail=4)
    for k in range(7):
        a = k * 0.9 + 0.3; w = ways(np.array(a)); t = np.linspace(0, 1, 12)[:, None]; L = lerp(w * 0.44 + UP * 0.05, -w * 0.05 + UP * 0.30, t)
        c = shades([0.11, 0.070, 0.042], [0.010, 0.009, 0.009], np.clip(np.repeat(t[:, 0], 11) * 2.4 - 0.4, 0, 1)); m.tube(L, 0.050 + 0.004 * rng.normal(size=12), c, 1, 11, 0.07, rng)
    n = 900; p = ways(rng.random(n) * 7) * (np.sqrt(rng.random(n)) * 0.45)[:, None]; m.scatter(LEAF, p + UP * rng.uniform(0.005, 0.03, (n, 1)), frames(rng.normal(size=(n, 3)) * [1, 1, 0.3], np.tile(UP, (n, 1))), rng.uniform(0.02, 0.07, n), shades([0.02, 0.018, 0.017], [0.23, 0.22, 0.21], rng.random(n) ** 2), 1)
    m.make([STONE(0.0), BARK()], smooth=(0, 1))

# the other kinds of land --------------------------------------
def roots(m, r, n, far, bark, high=0.5):
    for k in range(n):
        w = ways(np.array(k * 2 * np.pi / n + rng.normal(0, 0.15))); L = far * rng.uniform(0.75, 1.15)
        m.tube([UP * high, w * r * 0.75 + UP * high * 0.45, w * (r + L * 0.45) + UP * high * 0.13, w * (r + L) - UP * 0.08], [r * 0.55, r * 0.40, r * 0.24, 0.02], bark * rng.uniform(0.85, 1.15), 1, 9, 0.06, rng)

def redwood(s, bare=False):
    global rng; rng = np.random.default_rng(1500 + s)
    m = Model(); tall = [17.2, 16.0][s]; bark = np.array([0.078, 0.034, 0.019])
    z = np.linspace(0, tall, 46); a = np.arange(26) * 2 * np.pi / 26
    r = 0.80 * (1 - z / tall) ** 0.75 + 0.03 + 0.30 * np.exp(-z * 1.6)
    rib = 1 + 0.075 * np.sin(a * 9 + np.sin(z[:, None] * 0.5) * 1.5) + 0.03 * rng.normal(size=(46, 26))      # deep furrows run up the bark
    v = np.stack([np.cos(a) * r[:, None] * rib, np.sin(a) * r[:, None] * rib, np.repeat(z[:, None], 26, 1)], -1)
    i = np.arange(45)[:, None] * 26; k = np.arange(26); q = (k + 1) % 26
    m.add(v.reshape(-1, 3), np.concatenate([np.stack([i + k, i + q, i + 26 + q], -1).reshape(-1, 3), np.stack([i + k, i + 26 + q, i + 26 + k], -1).reshape(-1, 3)]), (bark * (0.75 + 0.5 * (rib - 0.9) / 0.2)[..., None]).reshape(-1, 3), 1)
    roots(m, 0.72, 9, 0.65, bark, 0.8)
    twig = [needles(60, 0.30, 0.020, 0.55, 60 + k, 0.6) for k in range(4)]; at, along, size, tone = [], [], [], []
    y = 5.4
    while y < tall - 0.1:
        part = (y - 5.4) / (tall - 5.4); reach = (2.75 * (1 - part) ** 0.7 * min(1, 0.55 + part * 3) + 0.10) * rng.uniform(0.8, 1.1)
        for b in range(8 if part < 0.85 else 5):
            w = ways(np.array(rng.random() * 0.6 + b * 0.785 + y * 2.3)); side = np.array([-w[1], w[0], 0]); l = reach * rng.uniform(0.6, 1.1); t = np.linspace(0, 1, 8)[:, None]
            if bare and rng.random() < 0.6: continue
            pts = UP * y + w * l * t + UP * l * (-0.40 * t + 0.22 * t ** 3) + side * rng.normal() * 0.12 * t * t
            m.tube(pts, np.linspace(0.06, 0.008, 8) * (0.4 + l * 0.3), bark * 0.8, 1, 5)
            if bare: continue
            n = int(26 + 50 * l); u = rng.random(n) ** 0.65; sd = rng.choice([-1.0, 1.0], n); j = np.clip(u * 7, 0, 6.99); p = pts[j.astype(int)] + (pts[j.astype(int) + 1] - pts[j.astype(int)]) * (j % 1)[:, None]
            off = rng.random(n) * (1 - u * 0.7) * 0.42 * l
            at.append(p + side * (sd * off)[:, None] - UP * (off * 0.3 + rng.random(n) * 0.06)[:, None]); along.append(unit(w * rng.uniform(0.4, 1.0, (n, 1)) + side * (sd * rng.uniform(0.3, 1.0, n))[:, None] - UP * rng.uniform(0.1, 0.6, (n, 1)))); size.append(rng.uniform(0.24, 0.42, n)); tone.append(np.clip(u * 0.7 + rng.normal(0, 0.2, n), 0, 1))
        y += rng.uniform(0.28, 0.42)
    if not bare:
        at, along, size, tone = map(np.concatenate, (at, along, size, tone)); which = rng.integers(0, 4, len(at)); col = shades([0.030, 0.066, 0.022], [0.105, 0.160, 0.046], tone)
        for k in range(4): q = which == k; m.scatter(twig[k], at[q], frames(along[q], unit(UP + rng.normal(0, 0.3, (q.sum(), 3)))), size[q], col[q], 0)
    m.make([material("needle", 0.18, 0.55), material("redbark", 0, 0.95, 1.0, 14.0, (1, 1, 0.10), 0.40)], smooth=(1,))

def palm(s, bare=False):
    global rng; rng = np.random.default_rng(1600 + s)
    m = Model(); bark = np.array([0.110, 0.086, 0.062]); t = np.linspace(0, 1, 60)[:, None]
    top = np.array([[0.9, 0.1, 4.7], [-0.7, 0, 4.1]][s]); pts = top * [1, 1, 0] * t ** 1.8 + UP * top[2] * t
    m.tube(pts, 0.125 + 0.10 * np.exp(-t[:, 0] * 14) - 0.035 * t[:, 0] + 0.012 * (np.arange(60) % 3 == 0), bark, 1, 16, 0.03, rng)
    if not bare:
        for many, l, rise, droop, wide in ((9, 2.35, 0.35, 1.75, 0.50), (10, 2.30, 1.10, 1.65, 0.50), (6, 1.55, 1.45, 0.75, 0.32)):
            a = np.arange(many) * 2 * np.pi / many + rng.random() * 6 + rng.normal(0, 0.12, many); col = shades([0.055, 0.098, 0.022], [0.125, 0.170, 0.040], rng.random(many))
            if l > 2.32: col[0] = [0.20, 0.13, 0.05]; col[4] = [0.16, 0.12, 0.05]
            fronds(m, np.tile(top, (many, 1)), ways(a), l * rng.uniform(0.88, 1.08, many), np.full(many, rise) * rng.uniform(0.8, 1.2, many), np.full(many, droop) * rng.uniform(0.85, 1.15, many), np.full(many, wide), 58, col, fine=False)
        k = 7; p = top + ways(np.arange(k) * 0.9) * 0.17 - UP * 0.12; m.scatter(ball(), p, np.tile(np.eye(3), (k, 1, 1)), np.array([[0.10, 0.10, 0.13]]), [0.11, 0.085, 0.035], 1)
    m.make([material("palm", 0.22, 0.38), BARK(), STALK()], smooth=(1, 2))

def spread(m, bark, seed_dir, high, r, kids, long, out, lift, level_max, bent=0.12):
    """A branching trunk; gives the ends of the twigs"""
    ends = []
    def grow(p, d, l, r, level):
        n = 7; pts = [p]; q = d
        for k in range(n): q = unit(q + rng.normal(0, bent * (0.4 if level == 0 else 1), 3) + UP * (0.05 if level < 2 else -0.02)); pts.append(pts[-1] + q * l / n)
        m.tube(pts, np.linspace(r, r * 0.55, n + 1), bark, 1, 14 if level == 0 else 8 if level < 3 else 4, 0.05, rng)
        if level == level_max: ends.append((np.array(pts), q)); return
        for k in range(kids[level]):
            i = n if k == 0 else rng.integers([5, 3, 2, 2][level], n + 1); a = rng.random() * 0.8 + k * 2.399; e = frames(q[None], UP[None] + 1e-3)[0]
            nd = unit(q * 0.6 + (e[:, 1] * np.cos(a) + e[:, 2] * np.sin(a)) * out[level] + UP * lift[level]); grow(pts[i], nd, long[level] * rng.uniform(0.75, 1.2), r * [0.55, 0.5, 0.45, 0.5][level], level + 1)
    grow(np.zeros(3), unit(seed_dir), high, r, 0); return ends

def leaves(m, ends, each, long, wide, cols, flat=0.45, spray=0.05, hang=0.0):
    for pts, d in ends:
        i = rng.integers(1, len(pts), each); dd = unit(ways(rng.random(each) * 7) + d * 0.5 + UP * (rng.uniform(-0.40, 0.35, (each, 1)) - hang))
        m.scatter(LEAF, pts[i] + rng.normal(0, spray, (each, 3)), frames(dd, unit(UP + rng.normal(0, flat, (each, 3)))), np.stack([rng.uniform(*long, each), np.full(each, wide), np.full(each, 0.2)], -1), shades(*cols, np.clip(rng.random(each) * 0.7 + 0.3 * rng.random(), 0, 1)), 0)

def mangrove(s):
    global rng; rng = np.random.default_rng(1700 + s); m = Model(); bark = np.array([0.095, 0.070, 0.052])
    inner = Model(); ends = spread(inner, bark, [0.06, 0, 1], 1.0, 0.19, [7, 6, 5], [1.35, 0.85, 0.50], [1.15, 0.9, 0.9], [0.30, 0.10, 0.05], 3, 0.14)
    for v, f, c, k in zip(inner.v, inner.f, inner.c, inner.m): m.v.append(v + np.float32([0, 0, 0.95])); m.f.append(f - f.min() + m.n); m.c.append(c); m.m.append(k); m.n += len(v)
    ends = [(p + UP * 0.95, d) for p, d in ends]
    for k in range(17):      # it stands on its roots
        w = ways(np.array(k * 2.399)); l = rng.uniform(0.7, 1.75); t = np.linspace(0, 1, 9)[:, None]; h = rng.uniform(0.9, 1.5)
        m.tube(UP * h + w * l * t ** 0.8 - UP * (h + 0.1) * t ** 2.4, np.linspace(0.055, 0.030, 9), bark * rng.uniform(0.7, 1.1), 1, 7, 0.05, rng)
    leaves(m, ends, 58, (0.13, 0.21), 0.17, ([0.034, 0.070, 0.018], [0.105, 0.150, 0.036])); m.make([GREEN(), BARK()], smooth=(1,))

def cypress(s):
    global rng; rng = np.random.default_rng(1800 + s); m = Model(); bark = np.array([0.062, 0.050, 0.038]); tall = [7.6, 7.0][s]; z = np.linspace(0, tall, 34)
    m.tube(np.stack([0.10 * np.sin(z * 0.5 + s), 0 * z, z], -1), 0.27 * (1 - z / tall) ** 0.7 + 0.02 + 0.42 * np.exp(-z * 1.5), bark, 1, 18, 0.05, rng); roots(m, 0.52, 8, 0.55, bark, 0.9)
    for k in range(9): w = ways(np.array(rng.random() * 7)) * rng.uniform(1.0, 1.7); m.tube([w - UP * 0.05, w + UP * 0.12, w + UP * rng.uniform(0.2, 0.42)], [0.09, 0.07, 0.03], bark, 1, 8, 0.08, rng)
    twig = [needles(56, 0.30, 0.018, 0.6, 80 + k, 0.7) for k in range(4)]
    for k in range(44):
        f = (k + 0.5) / 44; y = lerp(2.5, tall - 0.1, f); w = ways(np.array(k * 2.399)); side = np.array([-w[1], w[0], 0]); l = (2.05 * (1 - f) ** 0.55 + 0.25) * rng.uniform(0.75, 1.1); t = np.linspace(0, 1, 8)[:, None]
        pts = UP * y + w * l * t + UP * l * (0.22 * t - 0.30 * t * t); m.tube(pts, np.linspace(0.05, 0.008, 8), bark, 1, 6)
        n = int(46 * l + 16); u = rng.random(n) ** 0.7; j = np.clip(u * 7, 0, 6.99); sd = rng.choice([-1., 1.], n); off = rng.random(n) * 0.42 * l * (1.1 - u); p = pts[j.astype(int)] + (pts[j.astype(int) + 1] - pts[j.astype(int)]) * (j % 1)[:, None] + side * (sd * off)[:, None] + UP * rng.normal(0, 0.05, (n, 1))
        m.scatter(twig[k % 4], p, frames(unit(w * 0.7 + side * sd[:, None] * rng.uniform(0.3, 1.1, (n, 1)) + UP * rng.uniform(-0.3, 0.2, (n, 1))), unit(UP + rng.normal(0, 0.3, (n, 3)))), rng.uniform(0.20, 0.34, n), shades([0.040, 0.072, 0.024], [0.115, 0.150, 0.050], rng.random(n)), 0)
        for g in range(6):      # grey moss hangs from the boughs
            o = pts[rng.integers(2, 8)] + side * rng.normal(0, 0.18); L = rng.uniform(0.25, 0.75); q = 26; h = rng.random(q)
            m.scatter(SLIP, o - UP * (h * L)[:, None] + rng.normal(0, 0.028, (q, 3)), frames(unit(-UP + rng.normal(0, 0.28, (q, 3))), rng.normal(size=(q, 3))), np.stack([np.full(q, 0.16), np.full(q, 0.028), np.full(q, 0.03)], -1), shades([0.13, 0.14, 0.105], [0.24, 0.25, 0.19], rng.random(q)), 0)
    m.make([material("needle", 0.18, 0.55), BARK()], smooth=(1,))

def bamboo(s, tall=(6.5, 9.2), canes=24, wide=0.75, cut=False):
    global rng; rng = np.random.default_rng(1900 + s); m = Model()
    for k in range(canes):
        o = ways(np.array(k * 2.399)) * np.sqrt((k + 0.5) / canes) * wide; h = rng.uniform(*tall); r = rng.uniform(0.032, 0.050) * (1 if h > 1 else 1.2); n = max(3, int(h / 0.34)); f = np.linspace(0, 1, n * 3 + 1); lean = o * 0.9 + rng.normal(0, 0.25, 3) * [1, 1, 0]
        pts = o + np.outer(f ** 2.2, lean) * (0 if cut else 1) + UP * (h * (f - (0 if cut else 0.10) * f ** 3))[:, None]; ring = np.arange(len(f)) % 3 == 0
        c = shades([0.120, 0.150, 0.045], [0.245, 0.235, 0.085], [rng.random()])[0]; col = np.repeat(np.where(ring[:, None], c * 1.35, c), 9, 0); rad = r * (1 - 0.65 * f) * np.where(ring, 1.12, 1.0)
        m.tube(pts, rad if not cut else r, col, 1, 9)
        if cut: m.tube([pts[-1] - UP * 0.01, pts[-1] + UP * 0.004], [r * 0.95, r * 0.6], [0.40, 0.34, 0.20], 1, 9); continue
        for j in range(int(len(f) * 0.24), len(f), 1):
            for g in range(2):
                w = ways(np.array(rng.random() * 7)); L = rng.uniform(0.25, 0.62) * min(1, h / 5 + 0.3); e = pts[j] + w * L + UP * L * rng.uniform(0.0, 0.5); m.tube([pts[j], (pts[j] + e) / 2 + UP * 0.05, e], [0.005, 0.004, 0.002], c, 1, 3)
                q = 9; b = lerp(pts[j], e, rng.uniform(0.3, 1.05, (q, 1))); m.scatter(LEAF, b, frames(unit(w * 0.8 + rng.normal(0, 0.55, (q, 3)) - UP * 0.45), unit(UP + rng.normal(0, 0.4, (q, 3)))), np.stack([rng.uniform(0.14, 0.25, q), np.full(q, 0.055), np.full(q, 0.15)], -1), shades([0.052, 0.092, 0.020], [0.140, 0.180, 0.046], rng.random(q)), 0)
    m.make([GREEN(), material("cane", 0, 0.35)], smooth=(1,))

def acacia(s):
    global rng; rng = np.random.default_rng(2000 + s); m = Model(); bark = np.array([0.090, 0.064, 0.044])
    ends = spread(m, bark, [0.10 - 0.2 * s, 0, 1], 1.7, 0.21, [6, 6, 6], [2.35, 1.15, 0.60], [1.35, 0.95, 0.9], [0.62, 0.10, 0.02], 3, 0.10); roots(m, 0.20, 6, 0.3, bark, 0.3)
    q = [(p * [1, 1, 0.45] + UP * 1.95 * (p[:, 2:] > 1.6), d * [1, 1, 0.2]) for p, d in ends] if False else ends
    leaves(m, q, 130, (0.060, 0.115), 0.075, ([0.066, 0.086, 0.026], [0.170, 0.180, 0.062]), 0.3, 0.085); m.make([GREEN(), BARK()], smooth=(1,))

def deadtree(s):
    global rng; rng = np.random.default_rng(2100 + s); m = Model(); bark = np.array([0.105, 0.088, 0.072]) * [1, 0.85, 0.7][s]
    spread(m, bark, [[0.12, 0, 1], [-0.15, 0, 1], [0.05, 0.05, 1]][s], [2.6, 2.1, 2.4][s], 0.22, [5, 4, 4], [1.55, 0.85, 0.42], [0.95, 0.9, 0.9], [0.45, 0.15, 0.1], 3, 0.18); roots(m, 0.20, 6, 0.42, bark, 0.35)
    m.make([GREEN(), material("deadwood", 0, 0.9, 1.0, 20.0, (1, 1, 0.12), 0.45)], smooth=(1,))

def cactus(s):
    global rng; rng = np.random.default_rng(2200 + s); m = Model()
    def arm(pts, r):
        pts = np.array(pts, float); t = np.linspace(0, len(pts) - 1, 34); i = np.minimum(t.astype(int), len(pts) - 2); p = pts[i] + (pts[i + 1] - pts[i]) * (t - i)[:, None]
        for _ in range(5): p[1:-1] = (p[:-2] + p[1:-1] * 2 + p[2:]) / 4
        g = len(p); rad = r * np.sqrt(np.clip(1 - (np.clip(np.arange(g) - (g - 5), 0, 4.0) / 4.05) ** 2, 0.02, 1)); d = np.gradient(p, axis=0); fr = frames(d, np.where(np.abs(unit(d)[:, 2:]) > 0.9, [[0, 1.0, 0]], [[0, 0, 1.0]])); k = 72; a = np.arange(k) * 2 * np.pi / k
        rib = 1 + 0.13 * np.abs(np.cos(a * 6)) ** 0.7 - 0.06; o = fr[:, None, :, 1] * np.cos(a)[None, :, None] + fr[:, None, :, 2] * np.sin(a)[None, :, None]; v = p[:, None] + o * (rad[:, None] * rib)[..., None]
        i = np.arange(g - 1)[:, None] * k; b = np.arange(k); q = (b + 1) % k; c = shades([0.026, 0.048, 0.020], [0.085, 0.125, 0.048], (rib - 0.94) / 0.13)
        m.add(v.reshape(-1, 3), np.concatenate([np.stack([i + b, i + q, i + k + q], -1).reshape(-1, 3), np.stack([i + b, i + k + q, i + k + b], -1).reshape(-1, 3)]), np.tile(c, (g, 1)), 1)
        m.scatter(ball(), p[-1][None] - d[-1][None] / np.linalg.norm(d[-1]) * r * 0.05, np.eye(3)[None], np.array([[r * 0.34, r * 0.34, r * 0.16]]), [0.07, 0.10, 0.04], 1)
        for h in range(0, g - 1):
            for e in range(0, k, 6): m.scatter(SLIP, np.repeat(v[h, e][None], 5, 0), frames(unit(o[h, e] + rng.normal(0, 0.55, (5, 3))), rng.normal(size=(5, 3))), np.array([[0.055, 0.022, 0.03]]), [0.50, 0.43, 0.28], 0)
    arm([[0, 0, -0.1], [0, 0, 2], [0.03, 0, [4.1, 3.4][s]]], 0.27)
    arm([[0, 0, 1.6], [0.62, -0.05, 1.5], [0.72, -0.05, 2.0], [0.70, 0, 2.9]], 0.165)
    if s == 0: arm([[0, 0, 2.1], [-0.60, 0.05, 2.0], [-0.70, 0.05, 2.5], [-0.68, 0, 3.3]], 0.16)
    m.make([material("spine", 0, 0.6), material("cactus", 0, 0.5, 0.25, 40.0, vary=0.18)], smooth=(1,))

def reed(s):
    global rng; rng = np.random.default_rng(2300 + s); m = Model(); blades(m, 170, 0.42, (0.9, 1.7), (0.05, 0.40), 0.0085, ([0.075, 0.105, 0.028], [0.190, 0.190, 0.065]), dead=0.15)
    for k in range(20):
        o = ways(np.array(rng.random() * 7)) * np.sqrt(rng.random()) * 0.45; h = rng.uniform(1.5, 2.2); w = ways(np.array(rng.random() * 7)) * rng.uniform(0.05, 0.3); t = np.linspace(0, 1, 9)[:, None]; p = o + w * t ** 2 + UP * h * t
        m.tube(p, np.linspace(0.008, 0.004, 9), [0.21, 0.19, 0.075], 0, 5); q = 90; f = rng.random(q); i = lerp(p[7], p[8] + UP * 0.05, f[:, None])
        m.scatter(SLIP, i, frames(unit(w * 0.4 + UP * 0.7 + rng.normal(0, 0.35, (q, 3))), rng.normal(size=(q, 3))), np.stack([np.full(q, 0.10), np.full(q, 0.022), np.full(q, 0.05)], -1), shades([0.20, 0.135, 0.085], [0.36, 0.27, 0.17], rng.random(q)), 0)
    m.make([material("reed", 0.28, 0.5)])

def cattail(s):
    global rng; rng = np.random.default_rng(2350 + s); m = Model(); blades(m, 60, 0.20, (0.8, 1.7), (0.05, 0.45), 0.0085, ([0.050, 0.082, 0.022], [0.120, 0.150, 0.042]), dead=0.1)
    for k in range(6):
        o = ways(np.array(k * 2.4)) * rng.uniform(0.05, 0.28); h = rng.uniform(1.2, 1.75); m.tube([o, o + UP * h * 0.5, o + UP * h], [0.008, 0.007, 0.005], [0.12, 0.14, 0.05], 2, 6); c = o + UP * h * 0.80
        m.tube([c, c + UP * 0.02, c + UP * 0.11, c + UP * 0.20, c + UP * 0.22], [0.008, 0.026, 0.029, 0.026, 0.006], [0.085, 0.042, 0.020], 1, 10)
    m.make([material("reed", 0.28, 0.5), BARK(), STALK()], smooth=(1, 2))

def flower(s):
    global rng; rng = np.random.default_rng(2400 + s); m = Model(); blades(m, 90, 0.24, (0.10, 0.26), (0.15, 0.9), 0.005, ([0.045, 0.078, 0.016], [0.105, 0.138, 0.034]))
    c = [[0.62, 0.60, 0.54], [0.60, 0.40, 0.05], [0.26, 0.16, 0.38]][s]
    for k in range(13):
        o = ways(np.array(k * 2.4)) * np.sqrt((k + 0.5) / 13) * 0.32; h = rng.uniform(0.16, 0.34); m.tube([o, o + UP * h], [0.004, 0.003], [0.07, 0.10, 0.03], 1, 4); q = 9; a = np.arange(q) * 2 * np.pi / q + rng.random(); up = unit(UP + rng.normal(0, 0.25, 3)); w = unit(ways(a) + UP * 0.25)
        m.scatter(LEAF, np.tile(o + UP * h, (q, 1)), frames(w, np.tile(up, (q, 1))), np.stack([np.full(q, 0.038), np.full(q, 0.044), np.full(q, 0.05)], -1), np.array(c) * rng.uniform(0.8, 1.15, (q, 1)), 0); m.scatter(ball(), (o + UP * (h + 0.004))[None], np.eye(3)[None], 0.011, [0.42, 0.26, 0.03], 1)
    m.make([material("petal", 0.3, 0.5), STALK()], smooth=(1,))

def dryblade(s):
    global rng; rng = np.random.default_rng(2450 + s); m = Model(); blades(m, 110, 0.12, (0.15, 0.42), (0.2, 1.0), 0.0052, ([0.36, 0.28, 0.13], [0.22, 0.17, 0.075])); m.make([material("straw", 0.30, 0.5)])

def lily(s):
    global rng; rng = np.random.default_rng(2500 + s); m = Model()
    for k in range(5):
        o = ways(np.array(k * 2.4 + s)) * [0.0, 0.26, 0.30, 0.36, 0.38][k]; r = rng.uniform(0.09, 0.17); g = 28; a = np.linspace(0.18, 2 * np.pi - 0.18, g) + k * 1.3; rim = o + ways(a) * r * (1 + 0.02 * np.sin(a * 9))[:, None] + UP * (0.012 + 0.006 * np.sin(a * 5))[:, None]
        v = np.concatenate([[o + UP * 0.006], lerp(o + UP * 0.007, rim, 0.6), rim]); i = np.arange(g - 1); f = np.concatenate([np.stack([0 * i, 1 + i, 2 + i], -1), np.stack([1 + i, 1 + g + i, 2 + g + i], -1), np.stack([1 + i, 2 + g + i, 2 + i], -1)]); c = shades([0.045, 0.085, 0.026], [0.080, 0.125, 0.036], [rng.random()])[0]
        m.add(v, f, c * np.concatenate([[1.5], np.where(np.arange(g) % 3 == 0, 1.3, 0.95), np.full(g, 0.85)])[:, None], 0)
    if s == 0:
        for ring, (q, e) in enumerate(((10, 0.35), (8, 0.8), (6, 1.6))): a = np.arange(q) * 2 * np.pi / q + ring * 0.3; w = unit(ways(a) + UP * e); m.scatter(LEAF, np.tile([0.13, -0.05, 0.02], (q, 1)), frames(w, np.tile(UP, (q, 1))), np.stack([np.full(q, 0.085), np.full(q, 0.085), np.full(q, 0.1)], -1), [0.70, 0.60, 0.60], 0)
    m.make([material("pad", 0.12, 0.28)], smooth=(0,))

def driftwood(s):
    global rng; rng = np.random.default_rng(2550 + s); m = Model(); bark = np.array([0.165, 0.140, 0.112])
    for a, b, r in (([-1.05, 0.05, 0.10], [0.95, 0.15, 0.13], 0.12), ([-0.35, -0.38, 0.08], [0.75, 0.42, 0.30], 0.065), ([0.10, 0.38, 0.12], [0.85, -0.42, 0.10], 0.055))[: 3 - s]:
        t = np.linspace(0, 1, 16)[:, None]; p = lerp(np.array(a), np.array(b), t) + np.cumsum(rng.normal(0, 0.014, (16, 3)), 0); m.tube(p, r * np.linspace(1.1, 0.55, 16), bark, 1, 12, 0.09, rng)
        for k in range(3): i = rng.integers(3, 14); d = unit(rng.normal(size=3) * [1, 1, 0.4] + UP * 0.4); m.tube([p[i], p[i] + d * rng.uniform(0.12, 0.30)], [r * 0.4, 0.012], bark, 1, 6, 0.08, rng)
    m.make([GREEN(), material("deadwood", 0, 0.9, 1.0, 20.0, (0.12, 1, 1), 0.40)], smooth=(1,))

# ------------------------------------------------------------
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["conifer", "leafy", "small", "rocks"]
C, L_, B, T, F, G, R, K = (4.4, 6.6, 0.86), (5.2, 5.2, 0.78), (1.9, 1.7, 0.72), (1.7, 1.6, 0.70), (1.9, 1.7, 0.60), (1.0, 0.9, 0.66), (2.2, 2.2, 0.66), (1.6, 1.6, 0.55)
stage(); 
def take(name, box, wide=2.4, per_m=130): portrait(name, *box, per_m=per_m, shadow_wide=wide)
if "try" in want:
    spruce(0); take("conifer0", C); tree_fern(0); take("leafy0", L_); broadleaf(); take("leafy1", L_); araucaria(); take("conifer2", C)
if "conifer" in want:
    for s in (0, 1): spruce(s); take("conifer%d" % s, C)
    araucaria(); take("conifer2", C)
    for s in range(3): spruce(s, snow=True); take("conifer_snow%d" % s, C)
    spruce(1, bare=True); take("conifer_bare", C)
if "leafy" in want:
    for s in (0, 2): tree_fern(s); take("leafy%d" % s, L_)
    broadleaf(); take("leafy1", L_); broadleaf(True); take("leafy_bare", L_); tree_fern(0, True); take("leafy_stem", L_)
if "small" in want:
    for s in range(2):
        for b in range(4): bush(s, b); take("bush%d_%d" % (s, b), B, per_m=170)
    for s in range(3): tuft(s); take("tuft%d" % s, T, per_m=170); sprouts(s); take("blades%d" % s, G, per_m=170)
    tuft(1, True); take("tuft_cut", T, per_m=170)
    low_fern(0); take("fern0", F, per_m=170); cycad(); take("fern1", F, per_m=170); horsetail(); take("fern2", F, per_m=170)
if "rocks" in want:
    for s in range(4): rock(s); take("rock%d" % s, R, 1.5, 170)
    campfire(); take("campfire", K, 1.3, 170)
if "tall" in want:
    for s in range(2): redwood(s); take("redwood%d" % s, (8.0, 13.4, 0.92), 1.9, 100)
    redwood(0, True); take("redwood_bare", (8.0, 13.4, 0.92), 1.9, 100)
    for s in range(2): palm(s); take("palm%d" % s, (6.0, 6.4, 0.88), per_m=115)
    palm(0, True); take("palm_bare", (6.0, 6.4, 0.88), per_m=115)
if "wet" in want:
    for s in range(2): mangrove(s); take("mangrove%d" % s, (6.2, 5.6, 0.80), per_m=115); cypress(s); take("cypress%d" % s, (5.2, 8.0, 0.88), per_m=115)
    for s in range(2): reed(s); take("reed%d" % s, (2.0, 2.4, 0.80), per_m=150); cattail(s); take("cattail%d" % s, (1.2, 2.0, 0.80), per_m=150); lily(s); take("lily%d" % s, (1.1, 0.8, 0.55), per_m=150)
if "dry" in want:
    for s in range(2): acacia(s); take("acacia%d" % s, (7.4, 6.0, 0.86), per_m=115); cactus(s); take("cactus%d" % s, (2.6, 3.8, 0.86)); dryblade(s); take("dryblade%d" % s, (1.0, 0.9, 0.66), per_m=170); driftwood(s); take("driftwood%d" % s, (2.6, 1.6, 0.58), 1.6)
    for s in range(3): deadtree(s); take("deadtree%d" % s, (4.4, 5.4, 0.86)); flower(s); take("flower%d" % s, (0.9, 0.9, 0.66), per_m=170)
if "bamboo" in want:
    for s in range(3): bamboo(s); take("bamboo_tall%d" % s, (4.0, 7.4, 0.90), per_m=115)
    for s in range(2): bamboo(10 + s, (1.6, 2.6), 14, 0.36); take("bamboo_stalks%d" % s, (2.0, 2.6, 0.80), per_m=150)
    bamboo(20, (0.12, 0.35), 15, 0.62, True); take("bamboo_cut", (1.8, 1.6, 0.66), per_m=150)
