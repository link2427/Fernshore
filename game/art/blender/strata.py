"""Bake the eight ground materials. Run with Python 3, numpy, scipy and Pillow.

The diffuse atlas stores sRGB and linear elevation. The companion atlas packs
linear normal XY (+Y up), roughness and ambient occlusion. Each tile is a
torus, with eight texels of overlap on all sides for filtered sampling.
"""
from pathlib import Path
import math

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

ART = Path(__file__).resolve().parent.parent
N, PAD = 512, 8
Y, X = np.indices((N, N), dtype=float)
TAU = math.tau
clip = lambda x: np.clip(x, 0, 1)


def mix(a, b, t):
    t = clip(t)[..., None]
    return (1 - t) * a + t * b


def noise(size, stretch=1):
    """Tileable octave with unit standard deviation."""
    v = rng.normal(size=(max(2, round(N / size)), max(2, round(N / size / stretch))))
    v = map_coordinates(v, (Y * len(v) / N, X * v.shape[1] / N), mode="grid-wrap")
    return (v - v.mean()) / v.std()


def weather(scale, stretch=1):
    return sum((0.54 ** k) * noise(scale / 2 ** k, stretch) for k in range(5))


def cells(n, warp, aspect=1):
    """A dislocated fracture network. Return distance from seams and block IDs."""
    bounds = np.array([N, N * aspect])
    points = cKDTree(rng.random((n, 2)) * bounds, boxsize=bounds)
    xy = np.stack([X + warp * weather(18), (Y + warp * weather(18)) * aspect], -1)
    dist, idx = points.query(xy % bounds, k=2, workers=2)
    return (dist[..., 1] - dist[..., 0]) * .5, idx[..., 0]


def blurred(v, radius):
    return gaussian_filter(v, radius, mode="wrap")


def stamp(x, y, angle, length, radius):
    """Local coordinates of a pebble or a leaf, on a wraparound grid."""
    c, s = math.cos(angle), math.sin(angle)
    w = int(abs(c) * length + abs(s) * radius) + 2
    h = int(abs(s) * length + abs(c) * radius) + 2
    i = np.arange(round(x) - w, round(x) + w + 1)
    j = np.arange(round(y) - h, round(y) + h + 1)[:, None]
    dx, dy = i - x, j - y
    return (j % N, i % N), (dx * c + dy * s) / length, (dy * c - dx * s) / radius


def leaf(rgb, z, x, y, angle, length, width, tint, stem=False):
    """Bent pointed leaf with a raised rib or a woody rachis."""
    grid, u, v = stamp(x, y, angle, length, width * 2)
    v = v * 2 + (1 - u * u) * rng.uniform(-.65, .65)
    shape = 1 - .3 * u if stem else clip(1 - u * u) ** .76
    edge = np.minimum(width * (shape - abs(v)), length * (1 - abs(u)))
    if not stem:
        edge += .17 * np.sin(u * length * 1.8)
    mask = clip(edge + .45)
    rib = np.exp(-abs(v) * 5)
    curl = .25 * rib + .55 * clip(shape - abs(v))
    col = (.76 + curl * .36 + .14 * u)[..., None] * tint
    rgb[grid] = mix(rgb[grid], col, mask)
    z[grid] += mask * (.33 + curl) * min(2.0, width)


def floor(litter):
    patches = weather(53)
    tufts = weather(9)
    grains = noise(1)
    z = patches * .85 + .50 * tufts + .23 * grains
    if litter:
        rgb = mix([39, 27, 19], [78, 58, 42], .46 + .23 * tufts + .11 * patches)
        for _ in range(3800):
            x, y = rng.random(2) * N
            tint = np.array([124, 82, 46]) * rng.uniform(.35, 1.2)
            leaf(rgb, z, x, y, rng.random() * TAU, rng.uniform(3, 12), rng.uniform(.45, 1.1), tint)
        for _ in range(140):
            x, y = rng.random(2) * N
            a = rng.random() * TAU
            for i in range(rng.integers(2, 5)):
                a += rng.normal() * .32
                d = rng.uniform(4, 10)
                hx, hy = d * math.cos(a), d * math.sin(a)
                leaf(rgb, z, x + hx, y + hy, a, d + .65, 1.65 - .22 * i, [110, 80, 48], True)
                x, y = x + 2 * hx, y + 2 * hy
        for _ in range(560):
            x, y = rng.random(2) * N
            leaf(rgb, z, x, y, rng.random() * TAU, rng.uniform(5, 13), rng.uniform(1.8, 5),
                 np.array([142, 95, 44]) * rng.uniform(.45, 1.24))
    else:
        speck = noise(2)
        rgb = mix([47, 54, 31], [126, 139, 56], .46 + .14 * patches + .20 * tufts + .12 * speck)
        z += .22 * speck
        # Moss cushions, interspersed with sterile shoots of small lycophytes.
        for _ in range(1700):
            x, y = rng.random(2) * N
            if patches[int(y), int(x)] < -.6 and rng.random() < .72:
                continue
            tint = np.array([107, 131, 51]) * rng.uniform(.68, 1.27)
            for i in range(rng.integers(3, 7)):
                a = i * 2.4 + x
                d = rng.uniform(1.8, 5)
                leaf(rgb, z, x + d * math.cos(a), y + d * math.sin(a), a, d,
                     rng.uniform(.7, 1.9), tint * rng.uniform(.8, 1.19))
    # Fallen fronds at various stages of decay.
    for _ in range(62 if litter else 25):
        x, y = rng.random(2) * N
        a = rng.random() * TAU
        curl = rng.uniform(-.08, .08)
        tint = np.array([163, 114, 56] if litter else [139, 153, 56]) * rng.uniform(.55, 1.06)
        steps = rng.integers(8, 16)
        for i in range(steps):
            d = 5.2 * (1 - (i / steps) ** 1.55)
            a += curl
            for side in [-1, 1]:
                b = a + side * (1.13 - .45 * i / steps)
                leaf(rgb, z, x + d * math.cos(b), y + d * math.sin(b), b, d,
                     1.25, tint * rng.uniform(.85, 1.16))
            dx, dy = math.cos(a) * 1.8, math.sin(a) * 1.8
            leaf(rgb, z, x + dx, y + dy, a, 2, .67, tint * 1.2, True)
            x, y = x + dx * 2, y + dy * 2
    rgb *= (1 + grains * .095)[..., None]
    return rgb, z, .76 + tufts * .06 - grains * .035, 1.36


def beach():
    grain = noise(1)
    swell = weather(70)
    phase = TAU * (17 * Y + 3 * X) / N + noise(63) * 1.9 + weather(30) * .21
    ridge = abs(np.sin(phase / 2)) ** .67 * clip(.72 + .34 * swell)
    z = .55 * swell + 1.65 * ridge + .16 * grain
    rgb = mix([163, 136, 93], [221, 202, 158], .17 + .60 * ridge + .12 * weather(8))
    rgb *= (1 + grain * .062)[..., None]
    rough = .84 + .05 * noise(4) + .03 * grain
    for _ in range(1300):
        x, y = rng.random(2) * N
        shell = rng.random() < .10
        width = rng.uniform(2.4, 6.5) if shell else rng.uniform(.65, 2)
        grid, u, v = stamp(x, y, rng.random() * TAU, width, width * rng.uniform(.58, 1))
        if shell:
            r = np.hypot(u + .74, v)
            fan = np.arctan2(v, .76 + u)
            ridges = np.cos(27 * fan)
            edge = np.minimum(1.54 - r + .035 * ridges, .70 * (u + .76) - abs(v))
            col = [239, 224, 193] * (.90 + .09 * ridges)[..., None]
            bulge = clip(edge * 1.5) + .13 * ridges
        else:
            edge = 1 - u * u - v * v
            col = np.array([144, 124, 94]) * rng.uniform(.54, 1.42)
            bulge = clip(edge) ** .5
        mask = clip(edge * width + .45)
        rgb[grid] = mix(rgb[grid], col, mask)
        z[grid] += mask * (.24 + bulge * width * .43)
        rough[grid] -= mask * .29
    return rgb, z, rough, 1.48


def talus():
    grit = weather(6)
    z = .56 * weather(28) + .47 * grit
    rgb = mix([58, 48, 43], [98, 85, 74], .5 + .3 * grit)
    rough = .83 + .055 * grit
    bunch = noise(62)
    for _ in range(8200):
        x, y = rng.random(2) * N
        width = (1.4 + rng.random() ** 5 * 13.5) * (1 + .32 * np.tanh(bunch[int(y), int(x)]))
        grid, u, v = stamp(x, y, rng.random() * TAU, width, width * rng.uniform(.5, 1.0))
        # Faceted stones with a shallow crown, chipped shoulders and steep sides.
        turn = rng.uniform(-.35, .35)
        edge = np.minimum(1 - abs(u + v * turn), .96 - abs(v - u * turn))
        edge = np.minimum(edge, 1.3 - abs(u) - abs(v)) + .044 * grit[grid]
        t = clip(edge * 2.2)
        bulge = .61 * t + .35 * edge + .13 * u
        col = np.array([114, 110, 105]) + rng.normal() * np.array([14, 5, -7])
        col *= rng.uniform(.62, 1.39)
        mask = clip(edge * width + .5)
        rgb[grid] = mix(rgb[grid], col * (.85 + .15 * t)[..., None], mask)
        z[grid] = z[grid] * (1 - .55 * mask) + mask * (.4 + width ** .67 * bulge)
        rough[grid] -= mask * rng.uniform(.04, .18)
    speck = noise(1)
    return rgb * (1 + .061 * speck)[..., None], z + .15 * speck, rough, 1.12


def cliff(basalt):
    """Two scales of fractures intersect weathered beds or vertical igneous joints."""
    speck = noise(1)
    flecks = weather(10)
    wear = weather(44)
    minor, bits = cells(310, 1.28)
    split = np.exp(-minor / 1.4) * clip(.31 + .38 * wear + .13 * flecks)
    if basalt:
        along = X + weather(58, .7) * 2.9 + .6 * flecks
        # Offset, irregular column widths, with several planes per column.
        widths = rng.uniform(22, 51, 15)
        bounds = np.r_[0., np.cumsum(widths)] * N / widths.sum()
        along %= N
        col = np.searchsorted(bounds, along, side="right") - 1
        u = (along - bounds[col]) / (bounds[col + 1] - bounds[col])
        peak = rng.uniform(.22, .79, len(widths))[col]
        profile = np.minimum(u / peak, (1 - u) / (1 - peak))
        joint = np.exp(-np.minimum(u, 1 - u) * 14)
        cross, blocks = cells(94, 1.0, 2.4)
        cross = np.exp(-cross / 2.1) * clip(.5 + .38 * noise(50))
        tint = rng.normal(size=len(widths))[col]
        z = 8.5 * profile + 2.6 * tint - 6 * joint - 4.9 * cross + 1.3 * wear
        rgb = mix([42, 46, 56], [106, 99, 87], .42 + .20 * tint + .16 * wear + .15 * profile)
        rgb = mix(rgb, [127, 83, 54], clip(.54 * weather(13) - .65) * .59)
        grooves = .43 * joint + .30 * cross
    else:
        depth = Y + noise(68, 1.6) * 7.5 + 1.78 * weather(11, 2.7) + .52 * flecks
        thickness = rng.uniform(11, 56, 16)
        bounds = np.r_[0., np.cumsum(thickness)] * N / thickness.sum()
        depth %= N
        bed = np.searchsorted(bounds, depth, side="right") - 1
        v = (depth - bounds[bed]) / (bounds[bed + 1] - bounds[bed])
        layer = rng.normal(size=len(thickness))[bed]
        cut, block = cells(69, 1.77, 1.45)
        joint = np.exp(-cut / 2.25) * clip(.75 + .29 * wear)
        seam = np.exp(-np.minimum(v, 1 - v) * 15)
        stripe = np.sin(depth * TAU * 72 / N + noise(19, 3.5) * 1.6)
        z = 2.4 * layer + 1.8 * rng.normal(size=69)[block] + 1.7 * wear + .54 * stripe
        z += 2.35 * np.sin(v * math.pi) - 5.6 * joint - 4.6 * seam
        rgb = mix([93, 62, 47], [187, 162, 118], .43 + .14 * layer + .11 * wear + .08 * stripe)
        grooves = .36 * joint + .26 * seam
    z += .63 * flecks + .22 * speck - 2.6 * split + .55 * rng.normal(size=310)[bits]
    rgb *= (1 - grooves - .20 * split + .052 * flecks + .058 * speck)[..., None]
    return rgb, z, .76 + .049 * wear + .061 * flecks + .17 * grooves, 1.08


def mud():
    rim, plate = cells(179, 1.66)
    fine, _ = cells(541, 1.18)
    water = weather(58)
    grain = noise(1)
    raised = rng.normal(size=179)[plate]
    edge = np.exp(-rim / 1.8)
    fissure = np.exp(-fine / 1.1) * clip(.25 + noise(28) * .42)
    dry = clip(.63 - water * .28)
    z = 1.1 * weather(26) + .20 * grain
    z += dry * (raised + 1.9 * np.exp(-rim / 6) - 5.3 * edge - 1.9 * fissure)
    rgb = mix([71, 52, 39], [152, 115, 75], dry + .13 * raised + .079 * weather(8))
    rgb *= (1 - dry * (.45 * edge + .23 * fissure) + .053 * grain)[..., None]
    return rgb, z, .37 + .49 * dry + .048 * grain, 1.1


def snow():
    wind = weather(19, 3.1)
    crust = weather(6)
    grain = noise(1)
    drift = Y * 8 / N + X * 2 / N + .5 * noise(74) + .09 * wind
    lip = abs(np.cos(math.pi * drift)) ** .72 * clip(.54 + .33 * noise(47))
    z = 2.2 * weather(78) + .64 * wind + 2.6 * lip + .18 * grain + .14 * crust
    rgb = mix([172, 192, 213], [242, 246, 249], .33 + .18 * lip + .18 * wind + .11 * crust)
    rgb += (grain * 5.6)[..., None]
    return rgb, z, .74 + .063 * crust - .19 * clip(grain - 1.2), 1.13


def bake(surface, target):
    rgb, z, rough, slope = surface
    rgb = np.clip(rgb, 1, 255)
    rgb *= np.array(target) / rgb.mean(axis=(0, 1))
    z = blurred(z, .46) * slope
    dx = (np.roll(z, 1, 1) - np.roll(z, -1, 1)) * .5
    dy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * .5
    inv = .5 / np.sqrt(1 + dx * dx + dy * dy)
    # Occlusion from depressions at the scale of grains, chips and entire ledges.
    cavity = sum(np.maximum(0, blurred(z, r) - z) * w for r, w in [(1.5, .32), (5, .12), (15, .038)])
    ao = .18 + .82 * np.exp(-cavity)
    height = clip(.5 + (z - np.mean(z)) / (5 * np.std(z)))
    diffuse = np.dstack([rgb / 255, height])
    surface = np.dstack([.5 + dx * inv, .5 + dy * inv, clip(rough), ao])
    print(target, "height std, normal RMS, roughness, AO",
          np.round([height.std(), np.sqrt(np.mean(1 - 4 * inv ** 2)), clip(rough).mean(), ao.mean()], 3))
    return [np.pad((clip(a) * 255).round().astype(np.uint8), ((PAD, PAD), (PAD, PAD), (0, 0)), mode="wrap")
            for a in (diffuse, surface)]


if __name__ == "__main__":
    rng = np.random.default_rng(1741)
    tiles = [
        bake(floor(False), [87, 96, 42]), bake(floor(True), [59, 47, 27]),
        bake(beach(), [193, 168, 124]), bake(talus(), [98, 94, 88]),
        bake(cliff(False), [136, 111, 84]), bake(cliff(True), [72, 68, 67]),
        bake(mud(), [113, 85, 58]), bake(snow(), [208, 219, 231]),
    ]
    for atlas, name in zip(zip(*tiles), ["strata.png", "strata_n.png"]):
        rows = [np.concatenate(atlas[i:i+4], axis=1) for i in (0, 4)]
        Image.fromarray(np.vstack(rows)).save(ART / name)
