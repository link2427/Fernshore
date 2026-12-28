"""blender -b --factory-startup -t 6 -P canopy.py [-- nypa cycad araucar ginkgo wollemi cheiro archaeanthus]

Island canopy, in the same camera and light as plants.py. The shapes are
reconstructions of growth habits, not assertions about particular species.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import ELEV, UP, Model, frames, material, np, portrait, stage, unit

GOLDEN = 2.39996323
BARK = np.array([0.079, 0.049, 0.030])
SCALE = ([(0, -0.6, 0), (0, 0.6, 0), (0.58, 0.55, 0.17), (0.58, -0.55, 0.17), (1, 0, -0.06), (0.4, 0, 0.48)],
         [(0, 5, 1), (1, 5, 2), (2, 5, 4), (4, 5, 3), (3, 5, 0)], [0.58, 0.58, 0.9, 0.9, 1.2, 1.05])


def radial(a):
    return np.stack([np.cos(a), np.sin(a), np.zeros_like(a)], -1)


def tint(a, b, k):
    return np.array(a) + (np.array(b) - np.array(a)) * np.asarray(k)[..., None]


def wood(m, pts, r, bark=BARK, sides=10):
    m.tube(pts, r, bark, 1, sides, 0.072, rng)


def root_flare(m, radius):
    for k in range(9):
        w = radial(k * GOLDEN)
        p = w * radius
        wood(m, [UP * radius * 2, p + UP * radius, p * 1.55 + UP * 0.06,
                 p * rng.uniform(2, 3) - UP * 0.06], radius * np.array([0.6, 0.43, 0.31, 0.08]))


def cone(m, base, axis, radius, length, color, n=120):
    x = np.arange(n)
    h = (x + 0.5) / n
    rot = frames(axis, np.array([0, 1, 0]))
    w = radial(x * GOLDEN) @ rot.T
    p = base + axis * (h * length)[:, None] + w * (radius * np.sin(h * np.pi) ** 0.55)[:, None]
    sizes = [[radius * 0.65, radius * 0.32, radius * 0.44]]
    m.scatter(SCALE, p, frames(axis + w * 0.75, w), sizes, color * rng.uniform(0.7, 1.25, (n, 1)), 2)


def feather(m, root, w, reach, lift, bend, width, col, palm=False):
    # The rachis carries two files of folded leaflets with a bare length below.
    n = 57 if palm else 40
    side = np.array([-w[1], w[0], 0])
    u = np.linspace(0, 1, n + 1)[:, None]
    p = root + w * reach * u ** (1.48 if palm else 1.08) + UP * (lift * u - bend * u ** 2.6)
    p += side * rng.uniform(-0.15, 0.15) * reach * u ** 2
    m.tube(p[::2], np.linspace(0.043 if palm else 0.019, 0.003, len(p[::2])),
           np.array([0.14, 0.114, 0.042]), 2, 6)
    k = np.arange(15 if palm else 5, n + 1)
    along = unit(np.gradient(p, axis=0))[k]
    up = unit(np.cross(along, side))
    extent = width * np.sin(np.linspace(0.3, 3.05, len(k))) ** 0.72
    for sign in (-1, 1):
        out = side * sign + along * rng.uniform(0.2, 0.54, (len(k), 1)) + up * 0.14
        d = unit(out + rng.normal(0, 0.07, out.shape))
        # Continuous crease down each leaflet, heavier droop on the long palm pinnae.
        t = np.linspace(0, 1, 6)[None, :, None]
        blade = p[k, None] + d[:, None] * (extent * rng.uniform(0.82, 1.14, len(k)))[:, None, None] * t
        blade -= UP * extent[:, None, None] * (0.45 if palm else 0.16) * t ** 2.4
        wide = (0.037 if palm else 0.018) * (0.92 - 0.90 * t ** 3)
        spread = unit(np.cross(up, d))[:, None] * wide
        v = np.stack([blade - spread, blade - up[:, None] * wide * 0.32, blade + spread], 2)
        f = np.arange(5)[:, None, None] * 3 + [[0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5]]
        tone = col * rng.uniform(0.82, 1.16, (len(k), 1, 1)) * (0.72 + t * 0.56)
        m.add(v, f[None] + np.arange(len(k))[:, None, None, None] * 18,
              (tone[:, :, None] * np.array([1.0, 0.86, 1.04])[None, None, :, None]).reshape(-1, 3))


def nypa(s, cut):
    m = Model()
    # The trunk runs along the mud. Only the petioles stand above it.
    for k in range(21):
        w = radial(k * GOLDEN + s * 1.3)
        p = w * rng.uniform(0.08, 0.30)
        wood(m, [p, p * 1.24 + UP * 0.15, p * 1.52 + UP * rng.uniform(0.24, 0.51)],
             [0.108, 0.09, 0.036], BARK * rng.uniform(0.8, 1.6))
        if cut:
            continue
        age = k / 20
        reach = rng.uniform(2.01, 2.55) * (1 - 0.76 * age ** 3)
        col = tint([0.035, 0.089, 0.052], [0.115, 0.205, 0.043], 0.6 * age + rng.random() * 0.4)
        if k < 3:
            col = np.array([0.175, 0.102, 0.039])
        feather(m, p, w, reach, rng.uniform(3.8, 4.35) + age * 0.92,
                (3.55 - 2.97 * age) * rng.uniform(0.8, 1.07), 0.76, col, True)
    if not cut and s != 1:
        for a in (-1.86, -0.75):
            direction = radial(a)
            tip = direction * 0.66 + UP * rng.uniform(0.72, 1.03)
            wood(m, [np.zeros(3), UP * 0.51 + direction * 0.19, tip], [0.051, 0.044, 0.035])
            cone(m, tip, unit(direction + UP), 0.16, 0.32, np.array([0.17, 0.053, 0.024]), 67)
    return m


def cycad(s, cut):
    m = Model()
    many = (1, 3, 2, 1)[s]
    tall = (2.8, 2.45, 3.3, 1.6)[s]
    for j in range(many):
        root = UP * (0.40 if j else 0)
        t = np.linspace(0, 1, 29)[:, None]
        outward = radial(2.88 * j + s * 0.17) * (0.24 if not j else 0.88)
        p = root + outward * np.sin(t * 1.55) + UP * (tall * (1 - 0.28 * j) * t)
        r = (0.285 if many == 1 else 0.197) * (1 - 0.22 * np.sin(t[:, 0] * np.pi))
        wood(m, p, r, sides=18)
        h = np.arange(310)
        w = radial(h * GOLDEN)
        index = (h * (len(p) - 1) / len(h)).astype(int)
        loc = p[index] + w * r[index, None] * 0.96
        # Persistent leaf bases in spirals on the stout stems.
        m.scatter(SCALE, loc, frames(UP + w * 0.56, w), [[0.145, 0.090, 0.094]],
                  tint([0.034, 0.021, 0.011], [0.20, 0.115, 0.065], rng.random(len(h))), 1)
        if cut:
            continue
        span = (1.97, 1.37, 1.71, 1.53)[s] * (1 - 0.10 * j)
        for k in range(32):
            w = radial(k * GOLDEN + s)
            young = k / 32
            col = tint([0.020, 0.072, 0.049], [0.15, 0.235, 0.057],
                       young * 0.65 + rng.random() * 0.35)
            if k < 5:
                col = np.array([0.20, 0.103, 0.039])
            feather(m, p[-1] + w * 0.044, w, span * (1 - 0.68 * young ** 3) * rng.uniform(0.81, 1.04),
                    (young * 1.40 + 0.03) * span * 0.66, (1.1 - young * 0.82) * span * 0.54, 0.22, col)
        if s != 3:
            cone(m, p[-1], UP, 0.135, 0.58, np.array([0.42, 0.16, 0.026]))
    return m


def sprig(flat=False):
    """A unit shoot with overlapping helical scales or two ranks of blades."""
    twig = Model()
    t = np.linspace(0, 1, 16)
    twig.tube(np.stack([t, np.zeros_like(t), 0.12 * t * t], -1), 0.027 - 0.016 * t, np.ones(3), 0, 5)
    t = np.linspace(0, 1, 90 if flat else 105)
    p = np.stack([t, np.zeros_like(t), 0.12 * t * t], -1)
    a = np.arange(len(t)) * GOLDEN
    if flat:
        a = np.arange(len(t)) * np.pi + np.sin(a) * 0.14
    w = np.stack([np.zeros_like(a), np.cos(a), np.sin(a)], -1)
    axis = np.array([1.0, 0.0, 0.0])
    d = unit(w + axis * (0.25 if flat else 1.18) + UP * 0.17)
    sizes = np.array([[0.178, 0.023, 0.013] if flat else [0.139, 0.048, 0.037]])
    sizes = sizes * (1.13 - 0.49 * t[:, None] ** 3)
    twig.scatter(SCALE, p, frames(d, UP if flat else w), sizes, np.ones(3) * (0.63 + 0.53 * t[:, None]))
    return np.concatenate(twig.v), np.concatenate(twig.f), np.concatenate(twig.c)[:, 0]


def sprays(m, shoots, flat=False):
    p, d, lengths, col = (np.array(a) for a in zip(*shoots))
    m.scatter(sprig(flat), p, frames(d, unit(UP + rng.normal(0, 0.26, p.shape))), lengths, col)


def trunk(m, tall, lean, thickness):
    t = np.linspace(0, 1, 55)
    z = tall * t
    pts = UP * z[:, None] + lean * t[:, None] ** 1.2 + radial(z * 1.1) * 0.032
    r = thickness * (1.03 - t * 0.80 + 0.49 * np.exp(-z * 5.5))
    wood(m, pts, r, sides=17)
    root_flare(m, thickness)
    return pts


def araucar(s, cut):
    # A high candelabra crown. The oldest branches shed their lower shoots.
    m = Model()
    tall = (7.8, 6.6, 7.1)[s]
    trunkline = trunk(m, tall, radial(2.0 * s) * 0.27, 0.27)
    shoots = []
    for layer in range(9):
        f = layer / 8
        height = 0.51 + 0.49 * f
        anchor = trunkline[round(54 * height)]
        reach = (2.42 - 1.85 * f ** 1.9) * (0.87 if s == 1 else 1.0)
        for j in range(7):
            if rng.random() < 0.16:
                continue
            w = radial(j * 2 * np.pi / 7 + layer * GOLDEN + rng.normal(0, 0.10))
            side = np.array([-w[1], w[0], 0])
            t = np.linspace(0, 1, 17)[:, None]
            rise = (1.0 - f) * (1.85 if s != 1 else 0.9) + 0.17
            limb = anchor + w * reach * rng.uniform(0.76, 1.02) * t
            limb += UP * (rise * t ** 2 - 0.31 * np.sin(t * np.pi)) + side * rng.normal(0, 0.29) * t * t
            wood(m, limb, np.linspace(0.087 - f * 0.051, 0.016, len(t)), sides=7)
            if cut or layer < 1 and j % 3 != 1:
                continue
            young = rng.random() * 0.62 + 0.38 * f
            color = tint([0.022, 0.057, 0.042], [0.103, 0.178, 0.057], young)
            for k in range(9 if layer < 4 else 5, len(limb), 2):
                for sign in (-1, 1):
                    end = limb[k] + side * sign * rng.uniform(0.21, 0.42) + w * 0.12 + UP * rng.uniform(0.15, 0.36)
                    wood(m, [limb[k], end], [0.022, 0.009], sides=5)
                    for i in range(5):
                        direction = unit(w * 0.36 + UP * rng.uniform(0.05, 1.35) + radial(i * GOLDEN + j))
                        shoots.append((end, direction, rng.uniform(0.26, 0.49), color * rng.uniform(0.8, 1.23)))
            if j == 2 and layer % 3 == 1:
                cone(m, limb[-1], UP, 0.135, 0.29, np.array([0.18, 0.105, 0.039]))
    if shoots:
        sprays(m, shoots)
    return m


def wollemi(s, cut):
    # Close whorls of unbranched lateral axes and flattened, comb-like foliage.
    m = Model()
    shoots = []
    for stem in range(2 if s == 2 else 1):
        tall = (7.7, 7.04, 7.3)[s] - stem * 1.97
        lean = np.array([0.30 if stem == 0 else -0.97, 0, 0])
        trunkline = trunk(m, tall, lean, 0.19 - 0.05 * stem)
        for i in range(14 if s else 21, 55):
            f = (i - 14) / 40
            for j in range(4):
                if rng.random() < 0.22:
                    continue
                w = radial(j * np.pi / 2 + i * GOLDEN + rng.normal(0, 0.15))
                t = np.linspace(0, 1, 11)[:, None]
                reach = (1.65 - 1.19 * f ** 2.6) * rng.uniform(0.69, 1.13) * (1 - stem * 0.3)
                arc = trunkline[i] + w * reach * t - UP * reach * (0.56 - 0.77 * f) * t ** 1.78
                wood(m, arc, np.linspace(0.033, 0.007, 11), sides=5)
                if cut:
                    continue
                color = tint([0.020, 0.064, 0.043], [0.129, 0.205, 0.044], f * 0.61 + rng.random() * 0.39)
                for k in range(0, 10, 2):
                    direction = unit(arc[k + 2] - arc[k])
                    l = np.linalg.norm(arc[k + 2] - arc[k]) * 1.22
                    shoots.append((arc[k], direction, [l, 0.65, l], color))
                if f > 0.77 and j == 0 and s != 1:
                    cone(m, arc[-1], UP, 0.092, 0.19, np.array([0.242, 0.121, 0.034]))
    if shoots:
        sprays(m, shoots, True)
    return m


def branches(m, s, tall, reach, spread, dry=False):
    # The same scaffold supports both living and winter forms.
    bend = radial(s * 1.67) * (0.64 if dry else 0.23)
    stem = trunk(m, tall, bend, 0.16 if dry else 0.22)
    tips = []

    def fork(p, d, length, r, depth):
        t = np.linspace(0.0, 1.0, 7)[:, None]
        curve = unit(d) * t + UP * 0.20 * t * t + np.cumsum(rng.normal(0, 0.045 if dry else 0.024, (7, 3)), axis=0)
        limb = p + (curve - curve[0]) * length
        wood(m, limb, np.linspace(r, r * 0.36, len(t)), BARK * (1.31 if dry else 1.0), 5 + depth * 2)
        if depth == 0:
            tips.append(limb)
            return
        for k in range(5):
            i = rng.integers(2, 7)
            out = radial(k * GOLDEN + rng.random() * 2.2)
            nd = unit(unit(d) * 0.73 + out * 1.02 + UP * rng.uniform(-0.35, 0.38))
            fork(limb[i], nd, length * rng.uniform(0.38, 0.62), r * 0.43, depth - 1)

    for k in range(17):
        f = k / 16
        angle = k * GOLDEN + s + rng.normal(0, 0.20)
        d = radial(angle) + UP * (spread + f * 0.92 + rng.normal(0, 0.22))
        fork(stem[round(21 + f * 33)], d, reach * (1 - f * 0.52) * rng.uniform(0.79, 1.16), 0.075 - f * 0.04, 2)
    return tips


def fan_leaf():
    # Seven incised segments on one petiole, after the Ginkgoites australis fossil.
    m = Model()
    m.add([[0, 0, 0], [0.32, -0.019, 0], [0.32, 0.019, 0]], [[0, 1, 2]], np.ones(3))
    for j in range(7):
        a = (j - 3) * 0.285
        rays = radial(a + np.array([-0.135, 0, 0.135]))
        v = np.array([[0, 0, 0], rays[0] * 0.30, rays[2] * 0.30,
                      rays[0] * 0.68 - UP * 0.047, rays[1] * 0.76 - UP * 0.065, rays[2] * 0.68 - UP * 0.047])
        v[:, 2] += 0.15 * np.abs(v[:, 1])
        m.add(v + [0.30, 0, 0], [[0, 1, 2], [1, 3, 4], [1, 4, 2], [2, 4, 5]],
              np.ones((6, 3)) * np.array([0.63, 0.89, 0.95, 1.16, 1.26, 1.08])[:, None])
    return np.concatenate(m.v), np.concatenate(m.f), np.concatenate(m.c)[:, 0]


def foliage(m, tips, shape, colors, size, each):
    # Color varies in flushes along whole twigs as well as from leaf to leaf.
    branches = np.array(tips)
    n = len(tips) * each
    i = np.repeat(np.arange(len(tips)), each)
    j = rng.integers(1, 7, n)
    root = branches[i, j]
    d = unit(radial(rng.uniform(0, 2 * np.pi, n)) + UP * rng.uniform(-0.53, 0.47, (n, 1)))
    color = tint(*colors, rng.random(len(tips))[i] * 0.58 + rng.random(n) * 0.42)
    m.scatter(shape, root, frames(d, UP + rng.normal(0, 0.36, root.shape)),
              rng.uniform(0.61 * size, size, n), color)


def ginkgo(s, cut):
    m = Model()
    tips = branches(m, s, (4.9, 4.1, 5.3)[s], (1.5, 1.66, 1.45)[s], (0.26, -0.09, 0.60)[s])
    if not cut:
        foliage(m, tips, fan_leaf(), ([0.038, 0.096, 0.028], [0.157, 0.224, 0.048]), 0.158, 24)
    return m


def archaeanthus(s, cut):
    m = Model()
    tips = branches(m, s, (3.64, 3.25, 4.23)[s], (1.78, 1.54, 1.41)[s], (0.01, 0.33, -0.20)[s])
    if not cut:
        # Broad blades with a notch at the apex. Cream tepals on some of the terminal shoots.
        leaf = ([(0, 0, 0), (0.32, -0.27, 0.04), (0.61, -0.34, 0.05), (1, -0.27, -0.08),
                 (0.74, 0, -0.10), (1, 0.27, -0.08), (0.61, 0.34, 0.05), (0.32, 0.27, 0.04), (0.48, 0, -0.015)],
                [(k, (k + 1) % 8, 8) for k in range(8)],
                [0.55, 0.9, 1.1, 1.16, 1.04, 1.16, 0.99, 0.86, 0.76])
        foliage(m, tips, leaf, ([0.025, 0.068, 0.021], [0.091, 0.168, 0.062]), 0.197, 20)
        for limb in tips[s::(9, 16, 24)[s]]:
            a = np.arange(8) * GOLDEN + rng.random()
            d = unit(radial(a) + UP * np.linspace(0.18, 1.55, 8)[:, None])
            m.scatter(SCALE, np.broadcast_to(limb[-1], (8, 3)), frames(d, UP),
                      [[0.102, 0.054, 0.05]], [0.65, 0.52, 0.31])
            cone(m, limb[-1], UP, 0.029, 0.104, np.array([0.29, 0.13, 0.021]), 30)
    return m


def cheiro(s, cut):
    # Cheirolepidiaceae. Low, crooked wood and densely scaled terminal branchlets.
    m = Model()
    tips = branches(m, s, (2.9, 2.1, 3.58)[s], (1.23, 1.05, 1.33)[s], (0.46, 0.05, -0.27)[s], True)
    if not cut:
        shoots = []
        for branch in tips:
            color = tint([0.036, 0.080, 0.065], [0.17, 0.18, 0.068], rng.random())
            for j in range(2, 7):
                d = unit(unit(branch[j] - branch[j - 1]) * 0.76 + UP * 0.43 + radial(j * GOLDEN + rng.random()))
                shoots.append((branch[j], d, rng.uniform(0.18, 0.36), color * rng.uniform(0.74, 1.12)))
        sprays(m, shoots)
    return m


# width, height, ground point, number of living forms
BOXES = {
    "ginkgo": (6.2, 6.6, 0.85, 3),
    "cheiro": (5.6, 5.0, 0.78, 3),
    "archaeanthus": (6.4, 5.8, 0.82, 3),
    "araucar": (7.6, 8.0, 0.87, 3),
    "wollemi": (5.4, 7.0, 0.86, 3),
    "nypa": (6.6, 6.2, 0.69, 3),
    "cycad": (5.6, 5.2, 0.82, 4),
}


def bake(name, s, cut):
    global rng
    rng = np.random.default_rng(4730 + s)
    w, h, foot, _ = BOXES[name]
    m = globals()[name](s, cut)
    # Fit around the root, never crop a frond on the portrait boundary.
    v = np.concatenate(m.v)
    y = v @ np.array([0, np.sin(ELEV), np.cos(ELEV)])
    fit = min(1.0, 0.47 * w / np.max(np.abs(v[:, 0])), (foot - 0.035) * h / max(y.max(), 0.01),
              (0.965 - foot) * h / max(-y.min(), 0.01))
    for part in m.v:
        part *= fit
    print(name, s, "cut" if cut else "", round(fit, 2), m.n, flush=True)
    m.make([material("leaves", 0.23, 0.45, coat=0.09),
            material("bark", 0, 0.94, 0.89, 21.0, (1, 1, 0.17), 0.54),
            material("cones and stems", 0.05, 0.6, 0.27, 38.0, vary=0.26)], smooth=(1,))
    portrait(name + ("_cut" if cut else str(s)), w, h, foot, per_m=98)


if __name__ == "__main__":
    stage(samples=96)
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BOXES)
    for name in names:
        for variant in range(BOXES[name][3]):
            bake(name, variant, False)
        bake(name, 0, True)
