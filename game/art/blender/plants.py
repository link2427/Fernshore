"""blender -b --factory-startup -P plants.py -- conifer leafy small rocks     (any of these)"""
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
