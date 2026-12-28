"""blender -b --factory-startup -P gather.py -- bush tuft reed bamboo herbs finds

Run after plants.py to replace its harvestable plants. Rendered in metres using
the same light and shadow catcher as the trees. Existing game IDs are kept.

Living references for the leaf arrangement, fruit clusters and fertile shoots:
https://www.flower-db.com/ja/flowers/sarcandra-glabra
https://www.nzplants.auckland.ac.nz/en/about/ferns/native-ferns/schizaeaceae-comb-ferns/schizaea.html
https://commons.wikimedia.org/wiki/File:Equisetum_giganteum_1.jpg
https://www.thepollennation.com/equisetum-hyemale-rough-horsetail/
https://www.britishbryologicalsociety.org.uk/learning/species-finder/sphagnum-palustre/
https://www.tandfonline.com/doi/full/10.1080/00173134.2016.1158863
https://www.livescience.com/59399-oldest-mushroom-fossil-on-record.html
https://veliyathgarden.com/products/nipah-palm-live-plant-nypa-fruticans
https://qaafi.uq.edu.au/article/2021/08/healthy-sugar-origin-stingless-bee-honey-revealed
https://kootenaywildcrafting.com/products/canada-tree-resins-a-complete-foraging-usage-guide
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Model, UP, frames, material, np, portrait, stage, unit

TURN = np.pi * 2
GOLDEN = 2.399963


def radial(a):
    return np.stack([np.cos(a), np.sin(a), np.zeros_like(a)], -1)


def disc(n, offset=0.0):
    return radial(np.arange(n) * TURN / n + offset)


def grid(rows, columns):
    i = (np.arange(rows - 1)[:, None] * columns + np.arange(columns - 1)).reshape(-1, 1)
    return np.concatenate((i + [0, columns, 1], i + [1, columns, columns + 1]))


def leaf(teeth=0, arch=0.13, droop=0.14, point=0.85, spots=False):
    # A creased blade with a pale midrib. The edges rise and twist towards the tip.
    u, v = np.meshgrid(np.linspace(0, 1, 19), [-1, -0.61, -0.25, -0.035, 0, 0.035, 0.25, 0.61, 1], indexing="ij")
    w = np.maximum(np.sin(u * np.pi), 0) ** point * (1.15 - u * 0.3)
    edge = np.abs(v) == 1
    w *= 1 - teeth * edge * (np.arange(len(u))[:, None] % 2)
    z = arch * np.sin(u * np.pi) - droop * u ** 3 + w * (0.072 * np.abs(v) + 0.05 * v * np.sin(6 * u))
    z += 0.009 * (v == 0)
    value = (0.74 + 0.39 * u) * (1 + 0.65 * (v == 0) + 0.10 * edge)
    if spots:
        value *= 1 + 2.2 * ((np.sin(u * 54 + v * 13) > 0.65) & (abs(v) > 0.10) & ~edge)
    verts = np.stack([u, w * v, z], -1).reshape(-1, 3)
    return verts, grid(*u.shape), value.ravel()


def fruit():
    a, b = np.meshgrid(np.linspace(0, TURN, 13), np.linspace(0, np.pi, 9))
    v = np.stack([np.sin(b) * np.cos(a), np.sin(b) * np.sin(a), np.cos(b)], -1)
    return v.reshape(-1, 3), grid(*a.shape)


OVAL = leaf(teeth=0.13)
LANCE = leaf(arch=0.065, droop=0.20, point=1.2)
WISP = leaf(arch=0.03, droop=0.07, point=0.3)
FRUIT = fruit()


def berries(m, at, size, col):
    m.scatter(FRUIT, at, np.broadcast_to(np.eye(3), (len(at), 3, 3)), size, col, 2)


def finish(m):
    m.make([material("lamina", 0.24, 0.47, vary=0.19, bump_size=125),
            material("stem", 0.04, 0.67, vary=0.34, bump_size=68, stretch=(1, 1, 0.24)),
            material("fruit", 0, 0.31, coat=0.30)], smooth=(1, 2))


def bush(s, amount):
    # Opposite decussate leaves, glossy fruit spikes at the ends of the shoots.
    # Keep every twig in place while successive clusters are picked.
    rng = np.random.default_rng(410 + s)
    m = Model()
    count = [28, 32][s]
    bark = np.array([0.104, 0.061, 0.033])
    green = np.array([[0.051, 0.125, 0.049], [0.085, 0.130, 0.027]][s])
    ends = []
    for k in range(count):
        part = np.sqrt((k + 0.5) / count)
        out = radial(k * GOLDEN + s)
        t = np.linspace(0, 1, 11)[:, None]
        height = rng.uniform(0.94, 1.21) * (1.0 - 0.58 * part ** 1.9)
        side = radial(rng.random() * TURN) * rng.uniform(0.045, 0.13)
        spread = part * [0.47, 0.54][s] * np.array([1.0, 0.87, 1.0])
        stem = out * spread * (1 - (1 - t) ** 1.6) + UP * t * height + side * np.sin(5.1 * t)
        m.tube(stem, np.linspace(0.014, 0.004, len(t)), bark, 1, 7)
        for i in range(3, 11):
            d = radial(i * np.pi / 2 + 0.43 * k + rng.normal(0, 0.10))
            dirs = np.stack([d, -d]) + 0.4 * out + UP * rng.uniform(-0.02, 0.50, (2, 1))
            length = rng.uniform(0.15, 0.26, 2) * (1.0 - 0.26 * (i == 10))
            size = np.stack([length, length * [0.26, 0.19][s], length], -1)
            turns = frames(dirs, UP + rng.normal(0, 0.35, (2, 3)))
            tone = green * rng.uniform(0.68, 1.32, (2, 1)) * (0.59 + 0.053 * i)
            if i == 10:
                tone *= [1.6, 1.22, 0.85]
            m.scatter(OVAL if not s else LANCE, np.tile(stem[i], (2, 1)), turns, size, tone)
        ends.append(stem[-1])
    # Round berries read clearly at 26 px/m. Darker fruit nest under the greener tips.
    for k in rng.permutation(18)[:amount * 6]:
        start = ends[k]
        axis = unit(rng.normal(0, 0.18, 3) + UP)
        m.tube([start, start + axis * 0.156], [0.006, 0.003], [0.22, 0.095, 0.02], 1, 5)
        j = np.arange(10)
        fruit_at = start + np.outer(0.066 + 0.011 * j, axis) + radial(j * GOLDEN + k) * (0.048 - 0.0025 * j[:, None])
        col = np.array([[0.70, 0.037, 0.010], [0.63, 0.014, 0.045]][s])
        berries(m, fruit_at, rng.uniform(0.022, 0.031, len(j)), col * rng.uniform(0.61, 1.19, (len(j), 1)))
    finish(m)


def tuft(s, cut=False):
    # Strap-like sterile fronds with taller forked fertile fronds, each ending in a comb.
    rng = np.random.default_rng(775 + s)
    m = Model()
    ochre = np.array([[0.29, 0.222, 0.061], [0.24, 0.21, 0.048], [0.33, 0.21, 0.064]][s])
    for k in range(154):
        p = np.sqrt((k + 0.5) / 154)
        out = radial(k * GOLDEN + rng.normal(0, 0.12))
        root = out * p * 0.12
        angle = 0.16 + p ** 2 * [1.30, 1.36, 1.14][s]
        height = rng.uniform(0.56, 0.96) * (1.11 - 0.42 * p)
        t = np.linspace(0, rng.uniform(0.10, 0.24) if cut else 1, 11)[:, None]
        pts = root + out * height * (0.12 * t + 0.54 * angle * t ** 1.85) + UP * height * (t - 0.61 * angle * t ** 2.2)
        side = radial(k * GOLDEN + 1.57 + 0.9 * t[:, 0])
        width = rng.uniform(0.007, 0.018) * (1.03 - 0.99 * t ** 2)
        v = np.stack([pts - side * width, pts + 0.007 * out, pts + side * width], 1)
        tone = ochre * rng.uniform(0.53, 1.20) * (0.64 + 0.64 * t)
        if k % 4 == 1:
            tone *= [0.53, 0.84, 0.55]
        m.add(v, grid(len(t), 3), np.repeat(tone, 3, axis=0))
    if not cut:
        for k in range([16, 22, 12][s]):
            out = radial(k * GOLDEN)
            t = np.linspace(0, 1, 9)[:, None]
            pts = out * (0.04 + rng.uniform(0.06, 0.33) * t ** 1.6) + UP * t * rng.uniform(0.66, 1.02)
            m.tube(pts, np.linspace(0.007, 0.004, len(t)), ochre * 1.3, 1, 6)
            side = radial(k * GOLDEN + 1.57)
            for sign in (-1, 1):
                axis = unit(UP + 0.41 * out + sign * 0.44 * side)
                tip = pts[-1] + axis * 0.16
                m.tube([pts[-1], tip], [0.004, 0.002], ochre, 1, 5)
                j = np.arange(16)
                teeth = pts[-1] + np.outer(0.068 + j * 0.006, axis)
                d = np.outer(2 * (j % 2) - 1, side) + axis * 0.78
                m.scatter(WISP, teeth, frames(d, np.tile(out, (16, 1))),
                          np.array([[0.033, 0.005, 0.022]]), [0.47, 0.275, 0.081])
    finish(m)


def horsetail(s, giant):
    # Two growth habits. Open whorls on large stems, dense unbranched shoots by the water.
    rng = np.random.default_rng(1300 + s + 2 * giant)
    m = Model()
    count = (12 + 4 * s) if giant else (78 - 18 * s)
    for k in range(count):
        part = np.sqrt((k + 0.5) / count)
        out = radial(k * GOLDEN + s)
        base = out * part * (0.32 if giant else 0.39)
        height = (2.55 if giant else 2.04) * (1.0 - part ** 2 * 0.4) * rng.uniform(0.77 if giant else 0.60, 1.06)
        radius = rng.uniform(0.024, 0.035) if giant else rng.uniform(0.009, 0.016)
        n = int(height / (0.19 if giant else 0.16)) + 2
        bend = out * part * rng.uniform(0.13, 0.34) + radial(rng.uniform(0, TURN)) * 0.16
        # Swollen dark sheaths and pale bands at the base of each internode.
        t = ((np.arange(n)[:, None] + [0, 0.055, 0.12, 0.17, 0.96]) / n).ravel()
        spine = base + np.outer(t ** 1.8, bend) + np.outer(height * t, UP)
        green = np.array([0.125, 0.20, 0.048] if giant else [0.054, 0.151, 0.056]) * rng.uniform(0.69, 1.13)
        if k % 10 == 6:
            green = np.array([0.24, 0.16, 0.06])
        colors = np.array([green * 0.46, green * 0.25, [0.36, 0.31, 0.17], green, green * 1.26])
        radii = radius * (1 - 0.61 * t ** 2) * np.tile([1, 1.18, 1.08, 1.0, 1.0], n)
        m.tube(spine, radii, np.repeat(np.tile(colors, (n, 1)), 9, 0), 1, 9)
        if giant or k % 9 == 1:
            for j in range(2 + s, n):
                spokes = 12 + j % 4
                ring = disc(spokes, k * 0.45 + j)
                axis = ring + UP * rng.uniform(0.46, 1.22, (spokes, 1))
                length = (0.33 if giant else 0.16) * (1.0 - (j / n) ** 2) + 0.03
                size = np.stack([length * rng.uniform(0.77, 1.17, spokes),
                                 np.full(spokes, 0.007), np.full(spokes, length * 2.1)], -1)
                m.scatter(WISP, np.tile(spine[j * 5], (spokes, 1)), frames(axis, ring + UP * 2.3),
                          size, green * rng.uniform(0.68, 1.32, (spokes, 1)))
        if k % 4 == s:
            tip = spine[-1]
            r = radii[-1] + 0.015
            cone = tip + np.outer([0.0, 0.014, 0.053, 0.079, 0.097], unit(spine[-1] - spine[-2]))
            m.tube(cone, r * np.array([0.58, 1, 0.93, 0.62, 0.02]), [0.36, 0.20, 0.07], 1, 9, 0.12, rng)
    finish(m)


# The names here are gameplay IDs. The silhouettes and colours preserve the
# gathering clues in medical.gd, including both pairs of lookalike plants.
HERBS = ["yarrow", "hemlock", "plantain", "marigold", "sorrel", "valerian", "comfrey",
         "foxglove", "mint", "wormwood", "lungwort", "moss", "willow", "cut"]
SPECKLED = leaf(spots=True, droop=0.09)
SPOON = leaf(point=0.58, arch=0.15, droop=0.10)
PETAL = leaf(point=0.55, arch=0.04, droop=-0.08)
TOOTHED = leaf(teeth=0.33, arch=0.11)


def moss(m, rng):
    # Swollen gold-green cushion of star-shaped capitula, with a few brown capsules.
    for k in range(9):
        center = radial(k * GOLDEN) * np.sqrt(k / 9) * [0.36, 0.26, 0]
        n = 100
        radius = rng.uniform(0.12, 0.20)
        normal = unit(rng.normal(size=(n, 3)))
        normal[:, 2] = np.abs(normal[:, 2])
        tips = center + normal * radius * np.array([1.0, 1.0, 0.76]) + UP * 0.024
        starts = np.repeat(tips, 9, axis=0)
        dirs = np.repeat(normal, 9, axis=0) * 0.52 + np.tile(disc(9, k), (n, 1)) * 0.74 + UP * 0.23
        sizes = rng.uniform(0.027, 0.047, (len(starts), 1)) * [1, 0.26, 0.80]
        green = np.array([0.31, 0.38, 0.10]) * rng.uniform(0.62, 1.27, (len(starts), 1))
        m.scatter(SPOON, starts, frames(dirs, UP + np.repeat(normal, 9, axis=0)), sizes, green)
        tip = center + UP * (radius * 0.76 + 0.122)
        m.tube([center, tip], [0.0035, 0.002], [0.195, 0.10, 0.041], 1, 5)
        berries(m, tip[None], 0.012, [0.23, 0.12, 0.03])


def leaves(m, rng, at, dirs, lengths, width, tone, shape=OVAL):
    n = len(dirs)
    turns = frames(dirs, UP + rng.normal(0, 0.18, (n, 3)))
    sizes = np.broadcast_to(np.asarray(lengths).reshape(-1, 1), (n, 1)) * [1.0, width, 1.0]
    m.scatter(shape, np.broadcast_to(at, (n, 3)), turns, sizes, tone * rng.uniform(0.70, 1.18, (n, 1)))


def rosette(m, rng, kind, tone):
    n = 22
    shapes = {"lungwort": SPECKLED, "plantain": SPOON, "foxglove": TOOTHED, "sorrel": LANCE}
    widths = {"lungwort": 0.26, "plantain": 0.30, "comfrey": 0.20, "foxglove": 0.22}
    lean = np.linspace(0.27, 1.2, n)[:, None]
    out = radial(GOLDEN * np.arange(n) + rng.random())
    dirs = out + UP * lean
    lengths = rng.uniform(0.37, 0.49, n) * np.linspace(1.05, 0.56, n)
    leaves(m, rng, UP * 0.04, dirs, lengths, widths.get(kind, 0.14), tone, shapes.get(kind, OVAL))


def bloom(m, rng, point, color, radius):
    # Two alternating whorls of five broad tepals and a raised centre.
    for ring in range(2):
        dirs = disc(5, ring * np.pi / 5) + UP * ring * 0.39
        leaves(m, rng, point, dirs, radius * (1.0 - ring * 0.22), 0.40, color, PETAL)
    berries(m, (point + UP * radius * 0.16)[None], radius * 0.25, [0.61, 0.26, 0.028])


def cluster(m, rng, kind, tip):
    color = np.array([0.88, 0.32, 0.48] if kind == "valerian" else [0.79, 0.77, 0.64])
    for j in range(15):
        r = np.sqrt(j / 15)
        pos = tip + radial(j * GOLDEN) * r * 0.109 + UP * (0.085 - r * r * (0.019 if kind == "yarrow" else 0.047))
        m.tube([tip, pos], [0.003, 0.002], [0.10, 0.16, 0.044], 1, 4)
        bloom(m, rng, pos, color, rng.uniform(0.025, 0.039))


def bells(m, rng, kind, stem):
    fox = kind == "foxglove"
    for j in range(10):
        start = stem[-j - 1]
        out = radial(j * GOLDEN)
        p = start + out * 0.058
        m.tube([start, p], [0.006, 0.003], [0.14, 0.18, 0.041], 1, 5)
        d = unit(0.69 * out - UP)
        tube = p + np.outer([0, 0.025, 0.050, 0.068, 0.080], d)
        r = np.array([0.005, 0.024, 0.029, 0.027, 0.033]) * (0.68 + j * 0.047)
        purple = np.array([0.50, 0.067, 0.38] if fox else [0.24, 0.074, 0.48])
        color = np.repeat(purple[None] * np.array([0.5, 0.98, 1.02, 1.10, 1.65])[:, None], 10, 0)
        m.tube(tube, r, color, 0, 10)


def spikes(m, rng, kind, tip):
    red = kind == "sorrel"
    n = 48
    j = np.arange(n)
    centers = tip + np.outer(j * 0.004, UP)
    m.tube([tip, centers[-1]], [0.006, 0.003], [0.25, 0.15, 0.067], 1, 6)
    radius = rng.uniform(0.012, 0.045, n) if red else np.full(n, 0.014)
    at = centers + radial(j * GOLDEN) * radius[:, None] * (1 - 0.61 * (j[:, None] / n) ** 2)
    tone = np.array([0.51, 0.046, 0.036] if red else [0.25, 0.148, 0.051])
    berries(m, at, rng.uniform(0.009, 0.015, n), tone * rng.uniform(0.64, 1.26, (n, 1)))


def herb(kind):
    rng = np.random.default_rng(920 + HERBS.index(kind))
    m = Model()
    if kind == "moss":
        moss(m, rng)
        finish(m)
        return
    shrubby = kind in ("mint", "willow", "wormwood")
    compound = kind in ("yarrow", "hemlock", "valerian")
    stem_colors = {"sorrel": [0.38, 0.032, 0.019], "hemlock": [0.18, 0.057, 0.083],
                   "willow": [0.24, 0.21, 0.18], "wormwood": [0.25, 0.27, 0.19]}
    leaf_colors = {"mint": [0.039, 0.211, 0.087], "willow": [0.124, 0.174, 0.062],
                   "wormwood": [0.24, 0.30, 0.22], "lungwort": [0.037, 0.115, 0.053]}
    bark = stem_colors.get(kind, [0.087, 0.143, 0.032])
    green = np.array(leaf_colors.get(kind, [0.068, 0.158, 0.036]))
    if not (shrubby or compound or kind == "cut"):
        rosette(m, rng, kind, green)
    count = 16 if shrubby or kind == "cut" else 7 if compound or kind == "marigold" else 5
    for k in range(count):
        part = np.sqrt((k + 0.5) / count)
        out = radial(k * GOLDEN + 0.80)
        reach = (0.31 if shrubby or compound else 0.23) * part
        if kind == "cut":
            reach *= 0.3
        high = {"cut": 0.14, "willow": 0.92, "foxglove": 0.94, "comfrey": 0.85, "mint": 0.58,
                "plantain": 0.58, "marigold": 0.51, "lungwort": 0.47}.get(kind, 0.71)
        t = np.linspace(0, 1, 23)[:, None]
        stem = out * (0.034 + reach * t ** 1.47) + UP * t * high * rng.uniform(0.72, 1.02)
        m.tube(stem, np.linspace(0.014, 0.005, len(t)), bark, 1, 7)
        if shrubby:
            for j in range(4, 23, 2):
                n = 2 if kind == "mint" else 4
                dirs = disc(n, k + j * 0.83) + UP * rng.uniform(0.075, 0.91, (n, 1))
                width = {"mint": 0.28, "wormwood": 0.10, "willow": 0.078}[kind]
                shape = TOOTHED if kind == "mint" else LANCE
                leaves(m, rng, stem[j], dirs, rng.uniform(0.083, 0.169, n), width, green, shape)
        elif compound:
            for j in range(3, 18, 3):
                axis = radial(k + j * 0.82) + UP * 0.41
                length = (0.32 - j * 0.009)
                m.tube([stem[j], stem[j] + axis * length], [0.005, 0.002], green, 1, 5)
                u = np.repeat(np.linspace(0.23, 0.97, 12), 2)[:, None]
                start = stem[j] + u * axis * length
                dirs = axis * 0.51 + np.tile(disc(2, k + j * 0.82 + 1.57), (12, 1))
                leaves(m, rng, start, dirs, length * (0.44 - 0.35 * u), 0.146, green, LANCE)
            cluster(m, rng, kind, stem[-1])
        elif kind in ("foxglove", "comfrey"):
            bells(m, rng, kind, stem)
        elif kind in ("sorrel", "plantain"):
            spikes(m, rng, kind, stem[-1])
        elif kind == "marigold":
            bloom(m, rng, stem[-1], np.array([0.95, 0.24, 0.012]), 0.112)
        elif kind == "lungwort":
            bloom(m, rng, stem[-1], np.array([0.59, 0.099, 0.24] if k % 2 else [0.073, 0.135, 0.68]), 0.056)
    finish(m)


def mushrooms(s):
    # Pale stems in a loose arc. The edges of the caps curl back to expose radial gills.
    rng = np.random.default_rng(1008 + s)
    m = Model()
    cream = np.array([0.54, 0.40, 0.25])
    tone = np.array([0.27, 0.081, 0.022] if not s else [0.45, 0.25, 0.079])
    for i in range(8):
        d = radial(i * GOLDEN + s)
        base = d * np.sqrt(i / 8) * [0.34, 0.25, 0]
        h = rng.uniform(0.19, 0.37) * (1.13 - i * 0.041)
        r = h * rng.uniform(0.36, 0.45)
        t = np.linspace(0, 1, 12)[:, None]
        pts = base + t * h * UP + d * t ** 1.5 * h * 0.32
        m.tube(pts, r * (0.20 + 0.10 * (1 - t[:, 0]) ** 3), cream, 0, 10)
        axis = unit(UP + d * 0.25)
        levels = [0.03, -0.16, -0.22, -0.19, 0.02, 0.22, 0.35, 0.46, 0.50, 0.52]
        cap = pts[-1] + np.outer(levels, axis) * r
        radii = np.array([0.20, 0.65, 0.94, 1.0, 0.98, 0.86, 0.67, 0.47, 0.24, 0]) * r
        bands = np.array([cream * 0.6, cream * 0.85, cream, cream * 0.84, tone * 1.32,
                          tone * 1.08, tone, tone * 0.87, tone * 0.83, tone * 0.78])
        color = np.repeat(bands, 54, 0)
        color[:162:2] *= 0.5
        m.tube(cap, radii, color, 1, 54, 0.025, rng)
    m.make([material("stem", 0.12, 0.57), material("cap", 0.04, 0.42, 0.10, 48, vary=0.40)], smooth=(0, 1))


def palm_fruit():
    # A washed-up head of ridged, wedge-shaped palm fruits, with two loose ones.
    m = Model()
    rng = np.random.default_rng(1074)
    center = np.array([-0.19, 0.033, 0.252])
    for k in range(42):
        z = 2 * (k % 40 + 0.5) / 40 - 1
        d = radial(k * GOLDEN) * np.sqrt(1 - z * z) + UP * z
        base = center
        if k >= 40:
            d = np.array([0.81, 0.39, 0.40]) if k == 40 else np.array([0.59, -0.82, 0.24])
            base = np.array([0.26, -0.18, 0.054]) if k == 40 else np.array([0.20, 0.28, 0.052])
        pts = base + np.outer([0, 0.10, 0.22, 0.285, 0.305, 0.33], d)
        brown = np.array([0.14, 0.061, 0.024]) * rng.uniform(0.76, 1.20)
        bands = np.array([[0.47, 0.32, 0.16], brown * 1.52, brown, brown * 0.80, brown * 0.60, brown * 1.55])
        m.tube(pts, [0.036, 0.064, 0.091, 0.082, 0.055, 0.001], np.repeat(bands, 6, 0), 0, 6, 0.08, rng)
    # Split fruit, with the light flesh exposed.
    p = np.array([0.088, -0.285, 0.067])
    bowl = p + np.outer([-0.087, -0.015, 0.016, 0.019, 0.016, -0.028], unit([0.20, -0.38, 1.0]))
    bands = np.array([brown, brown, brown * 1.66, [0.62, 0.48, 0.24], [0.74, 0.68, 0.47], [0.29, 0.17, 0.10]])
    m.tube(bowl, [0.015, 0.108, 0.128, 0.113, 0.084, 0.001], np.repeat(bands, 14, 0), 0, 14)
    m.make([material("husk", 0, 0.58, 0.30, 49, vary=0.52)])


def stump(honey):
    m = Model()
    rng = np.random.default_rng(1108 + honey)
    bark = np.array([0.10, 0.064, 0.041])
    # Split trunk, standing splinters, flaring woody roots and a dark recess.
    top = 1.25 if honey else 1.11
    h = np.array([-0.10, 0.08, 0.18, 0.67, top, top + 0.021, top - 0.009, top - 0.12])
    radii = [0.36, 0.33, 0.29, 0.25, 0.235, 0.205, 0.148, 0.0]
    bands = np.array([bark * 0.60, bark, bark * 1.1, bark, bark * 1.2, bark * 3, bark * 2.4, bark * 0.42])
    m.tube(np.outer(h, UP), radii, np.repeat(bands, 36, 0), 1, 36, 0.06, rng)
    for k in range(11):
        d = radial(k * GOLDEN)
        root = d * rng.uniform(0.40, 0.532)
        m.tube([d * 0.19 + UP * 0.42, d * 0.30 + UP * 0.11, root - UP * 0.028],
               [0.075, 0.083, 0.03], bark, 1, 9, 0.10, rng)
        p = d * 0.217 + UP * top
        m.tube([p - UP * 0.15, p, p + UP * rng.uniform(0.05, 0.29)], [0.043, 0.031, 0.001], bark * 1.82, 1, 5)
    if honey:
        # A stingless bee nest with exposed wax pots, tucked into the hollow side.
        for k in range(48):
            d = radial(k * GOLDEN) * np.sqrt((k + 0.5) / 48)
            p = np.array([0.074 + d[0] * 0.37, -0.35 + np.dot(d, d) * 0.22, 0.86 + d[1] * 0.39])
            axis = unit([d[0] * 0.4, -0.85, 0.92])
            shell = p + np.outer([-0.12, -0.048, -0.012, 0.014, 0.017, -0.036], axis)
            wax = np.array([0.41, 0.191, 0.045]) * rng.uniform(0.65, 1.29)
            bands = np.array([wax * 0.56, wax, wax * 1.12, wax * 1.42, wax * 0.64, wax * 0.11])
            m.tube(shell, [0.046, 0.073, 0.062, 0.048, 0.038, 0.001], np.repeat(bands, 12, 0), 0, 12)
            if k % 4:
                berries(m, (p - axis * 0.016)[None], 0.036, [0.83, 0.30, 0.018])
        swarm = rng.uniform([-0.64, -0.50, 0.51], [0.71, 0.13, 1.47], (22, 3))
        berries(m, swarm, np.array([[0.024, 0.014, 0.014]]), [0.019, 0.010, 0.007])
        berries(m, swarm + UP * 0.011, np.array([[0.009, 0.027, 0.008]]), [0.51, 0.38, 0.19])
    else:
        for k in range(17):
            d = radial(rng.uniform(-2.98, -0.08))
            h = rng.uniform(0.48, 1.02)
            start = d * (0.244 + 0.054 * (1 - h)) + UP * h
            length = rng.uniform(0.10, 0.34)
            points = start + np.outer([0, 0.43, 0.75, 0.91, 1.0], -UP * length + d * 0.041)
            r = rng.uniform(0.43, 1.15)
            amber = np.array([0.72, 0.24, 0.010]) * rng.uniform(0.46, 1.40)
            m.tube(points, np.array([0.046, 0.029, 0.035, 0.041, 0.001]) * r, amber, 2, 10)
            berries(m, start[None], np.array([[0.056, 0.061, 0.099]]) * r, amber * 1.29)
    m.make([material("wax", 0.13, 0.55), material("bark", 0, 0.83, 0.76, 36, (1, 1, 0.21), 0.52),
            material("amber", 0.025, 0.21, coat=0.6)], smooth=(0, 2))


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["bush", "tuft", "reed", "bamboo", "herbs", "finds"]
    stage(samples=96)
    if "bush" in want:
        for s in range(2):
            for amount in range(4):
                bush(s, amount)
                portrait(f"bush{s}_{amount}", 1.9, 1.7, 0.72, per_m=170)
    if "tuft" in want:
        for s in range(3):
            tuft(s)
            portrait(f"tuft{s}", 1.7, 1.6, 0.70, per_m=170)
        tuft(1, True)
        portrait("tuft_cut", 1.7, 1.6, 0.70, per_m=170)
    for kind in ("bamboo", "reed"):
        if kind in want:
            for s in range(2):
                giant = kind == "bamboo"
                horsetail(s, giant)
                portrait(("bamboo_stalks" if giant else "reed") + str(s), 2.0, 2.6 if giant else 2.4, 0.80, per_m=150)
    for name in HERBS:
        if "herbs" in want or name in want:
            herb(name)
            portrait("herb_" + name, 1.3, 1.3, 0.72, per_m=170)
    if "finds" in want:
        for s in range(2):
            mushrooms(s)
            portrait(f"mushroom{s}", 1.2, 1.1, 0.64, per_m=170, shadow_wide=1.6)
        palm_fruit()
        portrait("coconut0", 1.3, 1.0, 0.60, per_m=170, shadow_wide=1.6)
        stump(False)
        portrait("resin0", 1.7, 1.9, 0.76, per_m=170)
        stump(True)
        portrait("honey0", 1.8, 1.9, 0.76, per_m=170)
