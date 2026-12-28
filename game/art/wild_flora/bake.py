"""Bake Fernshore's realtime flora meshes. Python 3.10+, numpy, Godot 4.
    python bake.py path/to/godot
The game uses only the resulting .res. Coordinates are metres in Godot axes.
Authoring colours are sRGB. Vertex alpha is a material code for flora.gdshader.
"""
import math
from pathlib import Path
import random
import struct
import subprocess
import sys
import tempfile

import numpy as np

HOME = Path(__file__).resolve().parent
TAU = 2 * math.pi
UP = np.array([0., 1., 0.])
O = UP * 0
GOLD = 2.39996323  # phyllotaxis
WOOD, ROCK, GREEN, DECIDUOUS, GRASS, FLOWER, WAX = (0, .15, .30, .45, .6, .75, .9)
GLOW = 1.
R = random.Random()
u = R.uniform


def ray(a):
    return np.array([math.cos(a), 0., math.sin(a)])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), .00001)


def rgb(s):
    return np.frombuffer(bytes.fromhex(s), dtype=np.uint8) / 255. if isinstance(s, str) else np.asarray(s)


def lerp(a, b, t):
    return a + (b - a) * t


def hue(a, b, t):
    return lerp(rgb(a), rgb(b), t)


def rings(n, sides):
    a = np.arange(n - 1)[:, None] * sides + np.arange(sides)[None, :]
    b = np.arange(n - 1)[:, None] * sides + (np.arange(sides)[None, :] + 1) % sides
    return np.stack([np.stack([a, a+sides, b], -1), np.stack([b, a+sides, b+sides], -1)]).reshape(-1, 3)


class Model:
    def __init__(self, seed):
        R.seed(seed)
        self.v, self.c, self.f, self.n = [], [], [], []
        self.count = 0

    def add(self, verts, faces, color, mode, normals=None):
        v = np.asarray(verts).reshape(-1, 3)
        f = np.asarray(faces).reshape(-1, 3)
        c = np.empty((len(v), 4))
        c[:, :3] = rgb(color)
        c[:, 3] = mode
        if normals is None:
            n = np.zeros_like(v)
            a, b, d = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
            np.add.at(n, f.ravel(), np.repeat(np.cross(b-a, d-a), 3, axis=0))
        else:
            n = np.broadcast_to(normals, v.shape)
        self.v.append(v)
        self.n.append(n)
        self.c.append(c)
        self.f.append(f + self.count)
        self.count += len(v)

    def branch(self, pts, widths, color, sides=6, mode=WOOD, rough=.13, cap=None):
        """Tapered, fluted branch. Transport the cross-section along the stem."""
        v = np.asarray(pts).reshape(-1, 3)
        w = np.broadcast_to(widths, len(v))
        axis = unit(np.gradient(v, axis=0))
        across = ray(u(0, TAU)) if abs(axis[0, 1]) > .7 else UP
        x = []
        for t in axis:
            across = unit(across - t * np.dot(across, t))
            x.append(across)
        x = np.array(x)
        y = np.cross(x, axis)
        a = np.arange(sides) * TAU / sides
        r = np.array([u(1-rough, 1+rough) for _ in a])
        n = x[:, None] * np.cos(a)[None, :, None] + y[:, None] * np.sin(a)[None, :, None]
        verts = v[:, None, :] + n * (w[:, None] * r[None, :])[:, :, None]
        flutes = np.array([u(.78, 1.16) for _ in a])
        shade = np.linspace(.75, 1.07, len(v))[:, None] * flutes[None, :]
        col = shade.reshape(-1, 1) * rgb(color)
        self.add(verts, rings(len(v), sides), col, mode, n.reshape(-1, 3))
        if cap is not None:
            self.add([v[-1], *verts[-1]], [[0, i+1, (i+1) % sides+1] for i in range(sides)],
                     cap, mode, axis[-1])

    def bulb(self, p, radii, color, mode=ROCK, n=7, levels=4, rough=.06, bend=O, flat=0.):
        """An irregular ellipsoid. Flat facets break up crystalline and rock surfaces."""
        a = np.arange(n) * (TAU/n) + u(0, TAU)
        q = np.linspace(-math.pi / 2, math.pi / 2, levels+1)
        v = np.stack([np.outer(np.cos(q), np.cos(a)), np.outer(np.sin(q), np.ones(n)),
                      np.outer(np.cos(q), np.sin(a))], -1).reshape(-1, 3)
        var = np.array([u(-rough, rough) for _ in v])
        var[:n], var[-n:] = 0, 0
        norms = unit(v / np.maximum(radii, .001))
        color = rgb(color) * (.86 + v[:, 1:2]*.18 + var[:, None]*.6)
        v = p + v*radii*(1+var[:, None]) + v[:, 1:2]*bend
        f = rings(levels+1, n)
        # Keep just one triangle per sector where the latitude closes.
        a, b, d = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        fn = np.cross(b-a, d-a)
        good = np.linalg.norm(fn, axis=1) > 1e-10
        f = f[good]
        if flat:
            ni = unit(lerp(norms[f], unit(fn[good])[:, None], flat))
            self.add(v[f], np.arange(f.size), color[f].reshape(-1, 3), mode, ni.reshape(-1, 3))
        else:
            self.add(v, f, color, mode, norms)

    def leaf(self, root, to, width, color, mode=GREEN, fold=.36, normal=UP, lean=0.):
        """Lanceolate blade with a folded midrib and warmer tip."""
        side = unit(np.cross(to, normal)) * width
        mid = root + to*.48 + normal*width*lean
        spine = mid + normal*width*fold
        c = rgb(color)
        self.add([root, mid-side, spine, mid+side, root+to],
                 [[0, 2, 1], [1, 2, 4], [2, 3, 4], [0, 3, 2]],
                 [c*.59, c*.91, c*1.1, c, c*1.16], mode,
                 [normal, normal-side/(width+.001)*.45, normal, normal+side/(width+.001)*.45, normal])

    def write(self, out, name):
        v, c, f, n = [np.concatenate(q) for q in (self.v, self.c, self.f, self.n)]
        assert np.all(np.isfinite(v)) and f.max() < len(v)
        n = unit(n)
        n[np.linalg.norm(n, axis=1)<.1] = UP
        key = name.encode()
        out.write(struct.pack('<I', len(key)) + key + struct.pack('<II', len(v), len(f)))
        # PackedVector3Array, PackedColorArray and PackedInt32Array.
        for t, buf in [(36, v), (36, n), (37, np.clip(c, 0., 1.)), (30, f[:, ::-1].ravel())]:
            b = buf.astype('<i4' if t == 30 else '<f4').tobytes()
            out.write(struct.pack('<III', 8 + len(b), t, len(buf)) + b)


def roots(m, r, color, prop=False):
    for i in range(8):
        w = ray(i*GOLD)
        h = r*u(.67, 1.26)
        reach = w * r * u(1.7, 3.2)
        if prop:
            h += .94
            reach *= 2.25
        fork = reach*.79 + ray(i*GOLD+.9)*.076
        m.branch([UP*h, reach*.45 + UP*h*.26, fork + UP*h*.06, reach-UP*.17],
                 np.array([.47, .33, .16, .04])*r, color, 5)


def stump(i, resin=False, honey=False):
    m = Model(123+i)
    r = u(.23, .3)
    h = u(.42, .58) + (.73 if resin or honey else 0)
    p = UP*h + ray(i)*.09
    color = '704634'
    roots(m, r, color)
    m.branch([-UP*.14, UP*.12, p], [r*1.35, r*1.18, r], color, 12, cap='ca9259')
    # Fresh cut heartwood and axe splinters.
    for k, ring in enumerate(['b87744', 'd79555', 'ab693c', 'd8a266']):
        m.branch([p+UP*.006*k, p+UP*.006*(k+1)], r*(.80-.18*k), ring, 10, cap=ring)
    for k in range(6):
        a = ray(u(0, TAU))
        t = p + a*r*.9
        m.branch([t-UP*.12, t + a*.03 + UP*u(.04,.23)], [.04, .001], 'b9814a', 4)
    if resin:
        for k in range(12):
            a = ray(k*GOLD)
            p0 = a*r + UP*u(.33, .96)
            m.bulb(p0, [.07, u(.07, .23), .083], hue('dd6613','ffb62c', u(0,1)), WAX)
    if honey:
        for k in range(6):
            rr = .29 - abs(k-2)*.04
            m.bulb(p+.28*ray(1.3)+UP*(k*.1-.49), [rr,.102,rr], hue('b3561b','ffd768',k/6), WAX, 9)
        m.bulb(p+.55*ray(1.3)-UP*.32, [.075,.06,.045], '522b24')
    return m


def spruce(i, red=False, kind='spruce'):
    """Overlapping whorls of sawtoothed, drooping sprays around a central leader."""
    m = Model(420+i+200*red)
    h = u(5.1, 7.) * (1.95 if red else 1.)
    r = (.52 if red else .208)*u(.9,1.15)
    bark = '804630' if red else '644533'
    bend = ray(i)*u(.04,.34)
    def stem(t):
        return UP*t*h + bend*(t*t) + ray(t*8)*.053*t
    roots(m,r,bark)
    m.branch([stem(t) for t in [-.04,0,.05,.22,.41,.62,.78,1]],
             r*np.array([1.7,1.49,1.14,.94,.77,.54,.32,.03]), bark, 12, rough=.20)
    base = u(.34,.48) if red else u(.14,.26)
    reach = (2.55 if red else 1.6)*u(.83,1.15)
    leaf = ['577b44','467653','456a50','5b7436'][i%4]
    if kind == 'wollemi':
        base, reach, leaf = .27, 1.65, '5e925f'
    if kind == 'cheiro':
        base, reach, leaf = .16, 2.17, 'a59b51'
    if kind == 'araucar':
        base, reach, leaf = .43, 2.16, '488664'
    for k in range(15):
        t = lerp(base, .99, k/14)
        length = reach * (1.05-k/15)**.77
        if kind == 'araucar':
            length = reach * (1.03 - k*.029)
            if k%2: continue
        elif kind == 'wollemi':
            length *= 1.17 - .19 * math.cos(k*.58)
        elif kind == 'cheiro':
            length = reach * (1.07-k/15)**.48
        many = 7 if k<9 else 5
        for j in range(many):
            a = k*GOLD + (j+u(-.18,.18))*TAU/many
            w = ray(a)
            side = ray(a+math.pi/2)
            l = length*u(.78,1.18)
            p = stem(t) + UP*u(-.12,.12)
            arc = u(.31,.56)
            def twig(x):
                if kind == 'araucar':
                    return p + w*x*l + UP*l*(.42*x**4-.13*math.sin(x*2.3))
                if kind == 'wollemi':
                    return p + w*x*l + UP*l*(.04*x-.11*math.sin(x*2.4))
                if kind == 'cheiro':
                    return p + w*x*l + UP*l*(.62*x*x+.28*x)
                return p + w*x*l + UP*l*(.08*x - arc*math.sin(x*2.1) + (k/15)**3*.62*x)
            color = hue('1e392f', leaf, u(.27,.95) + k*.018)
            if k<10 or kind == 'araucar':
                m.branch([p, twig(.42)-UP*.054, twig(.85)-UP*.033], [.03,.021,.002], '503522', 4)
            if kind == 'araucar':
                for sign in (-1,1):
                    for n in range(8):
                        t0 = .11+n*.112
                        d = UP*(.19+.48*t0) + w*.33 + side*sign*(.12+.26*math.sin(t0*math.pi))
                        m.leaf(twig(t0), d, .105, color*u(.76,1.16))
                if k>8:
                    m.bulb(twig(.99), [.086,.132,.086], '9c8242', WAX)
            # Layered, jagged edges and a raised spine cast soft needle-like shadows.
            for sign in (-1,1):
                verts, shades, normals, faces = [], [], [], []
                for n in range(18):
                    x = n/17
                    b = twig(x)
                    proj = (1.-x**1.7)*l * (.29 if n%2 else .11)*u(.74,1.23)
                    if kind == 'wollemi':
                        proj = (.25 if n%2 else .06)*l*math.sin(math.pi*x)**.45
                    if kind == 'araucar':
                        proj *= .48
                    tint = color * (.69+x*.45)
                    verts.extend([b, b+(side*sign+w*.84)*proj - UP*proj*.55])
                    shades.extend([tint*.87,tint*u(.89,1.39)])
                    normals.extend([UP+w*.15,UP+side*sign*.68+w*.31])
                    if n:
                        z = 2*n
                        faces.extend([[z-2,z-1,z],[z,z-1,z+1]])
                m.add(verts,faces,shades,GREEN,normals)
            if k<10:
                for x in (.32,.62,.88):
                    m.leaf(twig(x), w*l*.29+UP*l*u(.03,.19), l*.043, color*1.13)
    for k in range(24):
        m.leaf(stem(.96), ray(k*GOLD)*u(.04,.23)+UP*u(.12,.49), .048, leaf)
    if kind == 'cheiro':
        m.v = [v*[.8,.58,.8] for v in m.v]
    return m


def fern(i, kind='fern'):
    m = Model(510+i)
    palm = kind in ('palm','nypa')
    low = kind == 'fern'
    h = u(4.15,5.42) if palm else u(2.36,3.13) if not low else .058
    if kind == 'nypa': h = u(.26,.54)
    if kind == 'cycad': h = u(.72,2.17)
    p = UP*h + ray(i)*h*u(.035,.23)
    if not low:
        bark = '936644' if palm else '6e482f'
        roots(m,.217,bark)
        def stem(t):
            return p*t + ray(i+2.)*.23*math.sin(t*math.pi)
        m.branch([stem(t) for t in [-.04,.08,.34,.62,.88,1]], [.33,.24,.18,.16,.16,.24], bark, 11)
        for j in range(12):
            t = j/12
            r = .20+.03*math.cos(6*t)
            m.branch([stem(t),stem(t+.021)], [r*.94,r*1.09], 'ae7a4f', 9)
        for j in range(32):
            a = ray(j*GOLD)
            m.leaf(p + a*.14 - UP*u(0,.51), a*u(.1,.28)-UP*u(.19,.57), .098, '9b6534', WOOD, normal=a)
        if palm:
            for j in range(6):
                m.bulb(p+ray(j*GOLD)*.29-UP*u(.12,.34), [.128,.19,.128], 'b7872e', WAX)
    fronds = 9 if low else 27 if kind=='cycad' else 23
    pairs = 6 if low else 15
    for k in range(fronds):
        a = k*GOLD+u(-.24,.24)
        w, side = ray(a), ray(a+math.pi/2)
        f = k/fronds
        length = (.52 if low else 2.45 if palm else 2.0)*u(.87,1.12)
        rise = length*(.66+f*.63)
        drop = length*(.86-f*.21)
        color = hue('246041' if low else '295137','a8bd42' if palm else '88af46',u(.0,.48)+.46*f)
        if kind == 'nypa':
            rise,drop = length*(1.43+f*.48),length*(.84-f*.22)
            color = hue('165347','87a94c',u(.14,.51)+.41*f)
        elif kind == 'cycad':
            length *= .84
            rise,drop = length*(.66+f*.79), length*(.73-f*.19)
            color = hue('183f32','85ad57',u(.03,.49)+.42*f)
        if k==i*3 and not low:
            color = rgb('ac772d')
        def curve(x):
            return p + w*x*length*(1.05-f*f*.51) + UP*(rise*x-drop*x*x)
        if not low:
            m.branch([curve(t) for t in np.linspace(0,1,7)], np.linspace(.032,.006,7), color*1.2, 4, GREEN)
        else:
            m.leaf(p, curve(.94)-p, .041, color, GRASS, lean=4.)
        for n in range(pairs):
            t = .06 + .91*(n/pairs)
            width = (.07+.14*math.sin(t*math.pi)**.8)*length*(1-t**3)
            for sign in (-1,1):
                d = unit(side*sign+w*(.26+t*.56)-UP*(.55 if palm else .27))
                m.leaf(curve(t),d*width*u(.88,1.2)+w*length/pairs*.77,length/pairs*.51,
                       color*u(.88,1.16),GRASS if low else GREEN,lean=.48)
        m.leaf(curve(.89),curve(1.05)-curve(.89), length*.035,color,GRASS if low else GREEN)
    if kind == 'cycad':
        m.bulb(p+UP*.44,[.14,.42,.14],'e69034',WAX,10,7,.19)
    return m


def canopy(i, kind):
    """Forked branches ending in overlapping leaf clusters with open edges."""
    m = Model(736+i)
    dead = kind in ('deadtree','bare')
    dry = kind == 'deadtree'
    prop, acacia, cypress = (kind == k for k in ('mangrove','acacia','cypress'))
    h = u(2.14, 2.92) * (1.38 if cypress else .68 if prop else 1.)
    radius = .27 if not cypress else .38
    bark = '8c7150' if dry else '64402b' if not prop else '62463b'
    roots(m, radius, bark, prop)
    bend = ray(i)*u(.08,.39)
    def stem(t):
        return UP*h*t + ray(t*6.6)*.1*t + bend*t*t
    m.branch([stem(k) for k in [-.09, .04, .27, .5, .76, 1.]],
             radius*np.array([1.63,1.38,1.,.87,.74,.56]),bark,11)
    tone = ['74a138','669548','849d3b','4f8c4e'][i%4]
    tone = '87a642' if prop else '557f4e' if cypress else 'a9a543' if acacia else tone
    if kind == 'ginkgo': tone = '81a744'
    if kind == 'archaeanthus': tone = '518c42'
    mode = GREEN if prop else DECIDUOUS
    arms = 9
    for a in range(arms):
        angle = a*GOLD + u(-.25,.25)
        w = ray(angle)
        q = a/(arms-1)
        start = stem(.54 + .46*q)
        length = u(1.0,1.46) * (1.-.78*q*q) * (1.45 if acacia else .72 if cypress else 1.)
        rise = u(.86, 1.29) * (.86 + q*.72) * (1.35 if cypress else .71 if acacia else 1.)
        if kind == 'ginkgo':
            length *= .82
            rise *= 1.27+q*.44
        elbow = start + w*length*.44 + UP*rise*u(.26,.57) + ray(angle+1.5)*u(-.19,.19)
        end = start + w*length + UP*rise
        m.branch([start, elbow, end], [.146,.092,.051], bark, 7)
        for j in range(4):
            d = ray(angle + (j-1.5)*1.0 + u(-.29,.29))
            origin = lerp(elbow,end,u(.12,1.))
            twig = origin+d*u(.29,.64) + UP*u(.16,.69)
            top = twig+d*u(.12,.35)+UP*u(.04,.47)
            m.branch([origin,twig,top],[.057,.037,.005],bark,5)
            if dead:
                for k in range(3):
                    b = ray(k*GOLD+angle)
                    t = lerp(origin,top,u(.2,1.))
                    m.branch([t,t+b*.21+UP*.11,t+b*.34+UP*u(.03,.44)],[.022,.014,.001],bark,4)
                continue
            radii = np.array([.69,.25 if acacia else .51,.68])*u(.76,1.25)
            radii *= np.array([.72,1.56,.72]) if cypress else 1.
            color = hue('244c33',tone,u(.36,.8)+q*.31)
            if kind == 'archaeanthus' and j%2 == 0:
                for b in range(3):
                    limb = top+(ray(b*2.1)*.74 + UP*.63)*radii
                    blossom(m,limb,u(.111,.169),'fff0cc',8)
            m.bulb(top,radii*.76,color*.72,mode,n=7,levels=4,rough=.32,flat=.74)
            # Spiral sprays follow the entire crown including the sunlit top.
            # Tip groups point slightly outwards and cast shadows on the cluster.
            for k in range(47):
                y = lerp(-.64, .98, k/46)
                normal = ray(k*GOLD)*math.sqrt(1.-y*y) + UP*y
                limb = top+normal*radii*u(.64,.94)
                axis = unit(normal+UP*1.46)
                v = normal*u(.17,.33) + ray(k)*.18
                c = color*u(.68,1.29)*(.91+y*.15)
                if kind == 'ginkgo':
                    center = limb+v
                    lateral = unit(np.cross(axis,v))*.134
                    m.add([limb, center-lateral, center+v*.16, center+lateral],
                          [[0,1,2],[0,2,3]], [c*.58,c,c*1.14,c*.93], mode, axis)
                    continue
                m.leaf(limb,v,.13,c,mode,normal=axis)
                if k%2:
                    m.leaf(limb, normal*.22-ray(k)*.19, .098,c*1.13,mode,normal=axis)
            if cypress or prop:
                for k in range(3):
                    limb = top+ray(k*2.1)*radii[0]*.75
                    m.leaf(limb,-UP*u(.53,1.43)+ray(k)*.17,.071,'778651',mode,normal=ray(k))
    return m


def bamboo(i,tall):
    m = Model(344+i)
    for k in range(12 if tall else 7):
        d = ray(k*GOLD)
        h = u(5.16,8.76) if tall else u(1.12,2.25)
        r = u(.047,.081) if tall else u(.03,.049)
        tilt = d*u(.04,.15)*h
        p = d*u(.04,.65 if tall else .32)
        n = 13 if tall else 6
        color = hue('486931','b2b448', u(0.,1.))
        def stem(t):
            return p + h*t*UP + tilt*(.48*t+.52*t*t)
        m.branch([stem(-.1),stem(.4),stem(.75),stem(1.)], [r*1.1,r,r*.81,r*.35],color,6,GREEN)
        for j in range(n):
            t = (j+.92)/n
            m.branch([stem(t-.006),stem(t)],r*(1.16-.37*t),color*1.36,6,GREEN)
            if t < .35: continue
            w = ray(j*GOLD+k)
            tip = stem(t) + (w+UP*u(.0,.89)) * u(.42,.72) * (1. if tall else .64)
            m.branch([stem(t),tip],[.018,.004],color,3,GREEN)
            for q in range(6):
                v = w + ray(q*GOLD)*.79 - UP*u(-.26,1.1)
                m.leaf(lerp(stem(t),tip,u(.28,1.)),v*u(.19,.36),.047,color*u(.76,1.13))
    return m


def cactus(i):
    m = Model(135+i)
    h = u(2.54,3.65)
    r = .245
    for k in range(4):
        a = ray(k*GOLD)
        height = h*(.18+k*.21)
        l = u(.44,.71)
        end = UP*(height+u(.38,.92)) + a*l
        w = u(.12,.19)
        color = hue('3d805a','93a253',u(0,1))
        if k==3:
            end,w = UP*h,r
            points = [-UP*.16, UP*.29]
        else:
            p = UP*height
            points = [p,p+a*l*.68,p+a*l+UP*.15]
        m.branch([*points, end, end+UP*w*.68,end+UP*w*.96],
                 [w]*len(points)+[w,w*.72,w*.25], color,10,GREEN,.18,cap=color)
        for j in range(9):
            v = ray(j*GOLD)
            m.leaf(end+UP*w*.94, v*u(.074,.17)+UP*u(.07,.15),.062,
                   hue('e23741','fa9c42',u(0,1)),FLOWER)
    return m


def bush(i,fruit):
    m = Model(667+i)
    for k in range(19):
        lean = ((k+.6)/19)**.54
        w = ray(k*GOLD)
        p = w*.65*lean + UP*u(.82,1.03)*(1.0-.6*lean*lean)
        m.branch([O, p*.47- w*.08, p], [.034,.019,.007], '835c38', 4)
        for q in range(16):
            stem = lerp(O,p,u(.45,1.1))
            v = ray(q*GOLD+k)*u(.12,.23) + w*.09 + UP*u(-.024,.19)
            color = hue('275234','7fa542',u(.08,1.))
            m.leaf(stem,v,.082,color,DECIDUOUS)
        if (k*7)%19 < fruit*5:
            for q in range(4):
                v = p+ray(q*GOLD)*.047 + UP*(.10-q*.019)
                m.bulb(v, .062, hue('b31631','ff4942',u(0.,.8)), WAX, n=6,levels=3)
    return m


def blades(i,kind):
    m = Model(655+i)
    big = kind in ('tuft','reed','cattail')
    dry = kind == 'dryblade'
    reed = kind in ('reed','cattail')
    r = .26 if big else .38
    height = .83 if big and not reed else 1.41 if reed else [.31,.40,.49][i]
    colors = ('628047','d2c34c') if reed else ('456d40','bbc84f') if big else (
        ('a87e46','eec875') if dry else [('426637','a7b948'),('476f36','aabe57'),('386133','8ea740')][i])
    for k in range(65 if big else 24):
        a = k*GOLD
        w = ray(a)
        side = ray(a+math.pi/2)
        p = ray(u(0,TAU))*r*math.sqrt(u(0.,1.)) - UP*.041
        h = height*u(.61,1.19)
        width = u(.027,.063) if big else u(.027,.046)
        lean = u(.18,.88)*h
        c = hue(*colors,u(.04,1.))
        if big:
            m.leaf(p, w*lean+UP*(h-.4*lean), width, c, GRASS, lean=3.4)
        else:
            mid = p + w*lean*.28 + UP*h*.58
            m.add([p-side*width,p+side*width,mid-side*width*.78,mid+side*width*.78,
                   p+w*lean+UP*(h-.24*lean)],[[0,1,2],[2,1,3],[3,4,2]],
                  [c*.46,c*.47,c*.97,c,c*1.24],GRASS,unit(UP+w*.28))
    if big:
        for k in range(10 if reed else 5):
            a = ray(k*GOLD)
            p = a*u(.07,.31)
            tip = p+UP*height*u(1.,1.25)+a*.12
            m.branch([p,tip], [.016,.008],'b3a147',4,GRASS)
            if reed:
                m.bulb(tip,[.046,.21,.046],'8b4a25',FLOWER,n=5)
            else:
                for j in range(3):
                    m.bulb(tip+UP*j*.044+ray(j*GOLD)*.022,[.042,.072,.041],'f5d690',FLOWER,n=5,levels=3)
    return m


def blossom(m,p,size,color,n=6):
    for k in range(n):
        w = ray(k*TAU/n)
        m.leaf(p,w*size+UP*size*u(.1,.43),size*.45,color,FLOWER,fold=.22)
    m.bulb(p+UP*size*.27,size*.34,'ffb90f',FLOWER,n=5,levels=3)


def flowers(i):
    m = Model(650+i)
    color = ('fbe9cc','ffb527','bd86e4')[i]
    for j in range(3):
        w = ray(j*GOLD)
        p = w*u(.04,.21)
        tip = p + UP*u(.21,.46) + w*.068
        m.branch([p,tip],[.013,.008],'789442',3,GRASS)
        blossom(m,tip,u(.051,.083),color)
        for k in range(3):
            m.leaf(p,ray(k*GOLD+j)*.11+UP*u(.04,.23),.043,'80993d',GRASS)
    return m


def herb(name):
    m = Model(sum(map(ord,name)))
    bell = name in ('foxglove','comfrey')
    stem = 'c3483a' if name == 'sorrel' else '748b3c'
    sizes = {'willow':1.43,'foxglove':1.18,'comfrey':.85,'plantain':.49,'lungwort':.44}
    leaf = {'willow':'78914a','wormwood':'a5b596','moss':'c3d476','plantain':'7d983d','mint':'539850'}
    tall = sizes.get(name,.67)
    if name == 'moss':
        for j in range(17):
            m.bulb(ray(j*GOLD)*u(.02,.36),[.18,.14,.17],rgb(leaf[name])*u(.71,1.14),GRASS)
        return m
    for k in range(7):
        w = ray(k*GOLD)
        p = w*u(.04,.23)
        tip = p + UP*tall*u(.71,1.17) + w*.099
        m.branch([p,tip], [.019,.009],stem,4,GRASS)
        for j in range(7):
            t = j/11
            q = lerp(p,tip,t)
            a = ray(j*GOLD+k)
            l = u(.13,.29) * (1.-t*.57)
            c = rgb(leaf.get(name,'639339')) * u(.73,1.16)
            d = a*l+UP*u(.03,.21)
            width = .092 if name in ('plantain','lungwort') else .032 if name == 'willow' else .064
            m.leaf(q,d,width,c,GRASS)
            if name == 'lungwort':
                m.bulb(q+d*.54+UP*.035,.021,'ededac',FLOWER,n=5,levels=3)
        if bell:
            for j in range(7):
                t = .52+j*.074
                q = lerp(p,tip,t)
                d = ray(j*GOLD+k)
                v = q+d*.115 - UP*.046
                m.branch([q,q+d*.066,v],[.019,.044,.054],
                         hue('842e91','ff91c0',u(.1,1.)),6,FLOWER,cap='5e214a')
        elif name in ('sorrel','plantain'):
            m.bulb(tip,[.042,.13,.042],'ba4131' if name=='sorrel' else 'c89357',FLOWER)
        elif name in ('yarrow','valerian','hemlock'):
            for j in range(6):
                q = tip + ray(j*GOLD)*u(.01,.084)
                blossom(m,q,.039,'fca3c3' if name == 'valerian' else 'fff5cd',5)
        elif name=='marigold':
            blossom(m,tip,.122,'ff7922',10)
            blossom(m,tip+UP*.034,.068,'ffbe12',7)
        elif name=='mint':
            m.bulb(tip,[.051,.082,.051],'deb3ef',FLOWER)
    return m


def stone(i, kind):
    m = Model(96+i)
    palette = {'rock':('64616a','a59d8b'), 'clay':('975439','d98a58'),
               'flint':('383642','7e8392'), 'salt':('ffe4d0','fbfaf1'),
               'obsidian':('171526','61538b'), 'pebble':('615d54','bab1a6')}
    large = kind == 'rock'
    width = .67 if large else .22 if kind=='pebble' else .47
    sharp = kind in ('salt','obsidian','flint')
    for k in range(11 if large else 5):
        w = ray(k*GOLD)
        r = width * (1. if k==0 else u(.2,.74) if k<4 else u(.08,.34))
        p = w * (0 if k==0 else u(.62,1.34)*width)
        c = hue(*palette[kind],u(.18,.93))
        h = r* (u(.76,1.42) if large else u(.18,.41) if kind=='clay' else u(.37,.84))
        m.bulb(p+UP*h*.33, [r,h,r*u(.62,1.22)], c, ROCK,
               n=9 if large else 6, levels=5 if large else 3, rough=.23, flat=.81)
        if sharp:
            for q in range(3):
                d = (w+ray(q*GOLD))*.22
                l = (UP+d)*r*u(.84,2.38)*(.54 if kind=='flint' else 1.)
                v = p+ray(q*GOLD)*r*.36
                m.branch([v,v+l*.71,v+l],[r*.29,r*.21,.001],
                         c*u(.81,1.23),5,WAX,rough=.22)
    return m


def finds(i,name):
    m = Model(191+i)
    if name == 'driftwood':
        for k in range(4):
            w = ray(i+k*.43)
            p = w*u(-.92,-.29)
            q = w*u(.26,.92) + UP*.18
            color = hue('8d6040','e8c58d',u(.12,1.))
            m.branch([p,(p+q)*.42+UP*.13,q],[.091,.086,.052],color,7,cap='ffe1a0')
            v = ray(u(0,6))*.23 + UP*.21
            m.branch([.28*p+.72*q, q*.31+v], [.054,.023],color,5,cap='f5cd80')
    if name == 'shell':
        for k in range(5):
            p = ray(k*GOLD)*u(.06,.31)+UP*.03
            a = u(0,TAU)
            col = hue('d87e60','ffeab9',u(0,1))
            for j in range(11):
                h = math.sin(math.pi*j/10)
                w = ray(a+(j-5)*.21)
                m.branch([p,p+w*.092+UP*h*.055,p+w*.178],
                         [.007,.033,.016],col*(1.12 if j%2 else .86),4,WAX,cap=col)
    if name=='coconut':
        for k in range(3):
            p = ray(k*GOLD)*.23+UP*.125
            m.bulb(p,[.19,.17,.19],hue('774124','cc8b3d',u(0,1)))
            for j in range(3):
                m.bulb(p+UP*.16+ray(j*GOLD)*.046,.025,'3e2017',ROCK,n=5,levels=3)
            m.leaf(p-UP*.09,ray(k*GOLD)*.34,.083,'abb43c')
    if name=='mushroom':
        for k in range(7):
            p = ray(k*GOLD)*u(.02,.36)
            r = u(.084,.172)
            tip = p+UP*r*u(1.21,2.34)
            m.branch([p,tip],[r*.44,r*.26],'f9d6a7',7)
            m.bulb(tip,[r,r*.47,r], 'c8532a' if i else 'e58c31', WAX,n=10)
            for j in range(5):
                m.bulb(tip+ray(j*GOLD)*r*.52+UP*r*.38,r*.12,'ffedbe',WAX,n=5,levels=3)
    if name=='lily':
        for k in range(6):
            p = ray(k*GOLD)*u(.07,.4)+UP*(.036+.004*k)
            m.bulb(p,[.19,.024,.18],hue('428154','9dae38',u(0,1)),GREEN,n=9,levels=3)
            if k<2:
                blossom(m,p+UP*.021,.132,'ff87ac' if i else 'fff0d6',8)
                blossom(m,p+UP*.063,.087,'fff6d9')
    if name=='coral':
        color = ['d24b66','e67e46','9972c0','e4a04c'][i]
        for k in range(8):
            w = ray(k*GOLD)
            p = w*.18-UP*.08
            tip = p+w*.16+UP*u(.22,.63)
            m.branch([p,tip],[.066,.047],color,6,WAX,cap='ffcfc3')
            for q in range(4):
                d = ray(q*GOLD)*.091
                t = lerp(p,tip,u(.26,.8))
                m.branch([t,t+d,t+d+UP*.19],[.042,.03,.018],color,5,WAX,cap='ffcfc3')
    return m


def landmark(name):
    if name=='giant':
        m = canopy(9,'leafy')
        m.v = [v*[3.33,4.24,3.33] for v in m.v]
        return m
    m = Model(889+len(name))
    if name=='arch':
        for k in range(17):
            a = k*math.pi/16
            p = ray(.21)*math.cos(a)*4.6+UP*math.sin(a)*7.
            m.bulb(p,[1.59,1.36,1.41],rgb('9c8161')*u(.8,1.15),ROCK,9,5,.26,flat=.84)
    elif name=='bones':
        for k in range(17):
            p = ray(-.1)*(k-8)*.94 + UP*.26 + ray(1.5)*math.sin(k*.34)
            m.bulb(p,[.55,.39,.43],'d7c69b')
            if k<4 or k>14: continue
            for s in (-1,1):
                a = ray(1.47)*s
                m.branch([p,p+a*1.53+UP*.55,p+a*2.6+UP*1.71,
                          p+a*2.91+UP*2.81,p+a*2.36+UP*u(3.21,4.17)],
                         [.21,.19,.17,.14,.018],'f2e3bd',8)
    else:
        m.bulb(UP*1.3,[.76,1.95,.67],'82786a',ROCK,8,4,.16,flat=.94)
    return m


def cave(i, kind):
    m = Model(904 + i)
    ores = {'copper': ('c2613a', '70c79f'), 'iron': ('aa5835', 'cf9968'),
            'coal': ('181529', '454256'), 'salt': ('e9bab4', 'ffe4df'),
            'flint': ('65667f', 'b7bbe1'), 'clay': ('934c38', 'cc7e54')}
    if kind in ores or kind == 'spent':
        for k in range(8):
            a = ray(k * GOLD)
            r = .51 if k == 0 else u(.15, .36)
            p = a * (0. if k == 0 else .48)
            h = r * (.23 if kind == 'spent' else u(.65, 1.08))
            m.bulb(p, [r, h, r], hue('4b4857', '83757d', u(0, 1)), ROCK,
                   n=7, rough=.23, flat=.88)
            if kind == 'spent':
                continue
            for j in range(4):
                v = ray(j*GOLD+k)
                s = r*u(.16, .39)
                center = p + v*r*.54 + UP*h*.77
                m.bulb(center, [s, s*1.34, s], hue(*ores[kind], u(0, 1)), WAX,
                       n=6, levels=3, rough=.29, flat=.88)
    if kind in ('icespike', 'crystal', 'stalagmite'):
        rock = kind == 'stalagmite'
        colors = {'icespike': ('5099d9', 'b8f5ff'), 'crystal': ('6748c6', 'db86fb'),
                  'stalagmite': ('806a57', 'ccad84')}[kind]
        mode = ROCK if rock else GLOW
        for k in range(9):
            a = ray(k*GOLD)
            p = a * (k/18.) - UP*.12
            h = u(1.17, 1.86) * (1. - k/12.)
            w = .29 - k*.018
            v = (UP + a*u(.04, .47)) * h
            color = hue(*colors, u(.11, .79))
            if rock:
                m.branch([p, p+v*.21, p+v*.57, p+v], [w, w*.72, w*.42, .009],
                         color, 8, mode, .29, cap=color)
            else:
                m.branch([p, p+v*.18, p+v*.78, p+v], [w*.56, w*.81, w*.7, .001],
                         color, 5, mode, .09, cap=color)
                m.branch([p+v*.74, p+v*.79], w*.73, colors[1], 5, mode)
    if kind in ('glowcap', 'giantcap', 'stub'):
        giant = kind == 'giantcap'
        colors = ('407cc9', '84e5ff') if giant else ('198d8c', '70ffcb')
        for k in range(6):
            p = ray(k*GOLD)*k*.088 - UP*.037
            r = u(.12, .24)*(3.15 if giant and k < 2 else 1.)
            tip = p + UP * r * (.65 if kind == 'stub' else u(1.57, 2.41))
            m.branch([p, (p+tip)*.5+ray(k)*r*.2, tip], [r*.42, r*.24, r*.34],
                     '96bbb5', 9, ROCK, cap='c1d1c3')
            if kind == 'stub':
                continue
            m.bulb(tip, [r, r*.52, r], hue(*colors, u(.06, .43)), GLOW, 12, 5)
            for j in range(18):
                a = ray(j*GOLD)
                m.branch([tip-UP*r*.24, tip+a*r*.94], [r*.084, r*.05], colors[1], 4, GLOW)
                m.bulb(tip+a*r*.62+UP*r*.41, r*.079, colors[1], GLOW, 5, 3)
    if kind == 'bones':
        for k in range(8):
            p = ray(k*GOLD)*u(.14,.56) + UP*u(.03,.14)
            a = ray(k+u(.0,1.))*u(.14,.36)
            m.branch([p-a, p+a], [.032,.04], 'dbcca7', 6, ROCK)
            for sign in (-1,1):
                m.bulb(p+a*sign, .068, 'd6cbad', ROCK, 6)
        skull = UP*.19
        m.bulb(skull,[.23,.21,.3],'e3d6ae',ROCK)
        for side in (-1,1):
            m.bulb(skull+[side*.097,.06,.23], .067, '514343', ROCK, 6)
    if kind == 'fish':
        for k in range(4):
            a = k*GOLD
            p = ray(a)*u(.24,.48)
            v = ray(a+1.5)
            m.branch([p-v*.22,p-v*.071,p+v*.12,p+v*.24],
                     [.019,.063,.089,.012],'b9e3ec',8,WAX,cap='86bbcb')
            m.leaf(p-v*.18,-v*.19,.105,'82bbca',WAX)
            m.bulb(p+v*.103+UP*.079,.02,'232332',ROCK,5,3)
    return m


def seedling(row, companion):
    """Low, one-metre colonies. Row numbers mirror scripts/understory.gd.
    Use cheap folded sprays at the edges to keep dense beds affordable."""
    m = Model(row*67 + companion)
    colors = ['789641','638552','749954','629641','699f4e','899943','438356','62893e',
              '749348','739d44','639138','ad9349','948548','3d7751','81a344','689847']
    c = rgb(colors[row])
    if row in (0,1,2,8,12):
        for k in range(18):
            d = ray(k*GOLD)
            p = d*u(.02,.35)-UP*.023
            h = u(.08,.24) if row in (0,8) else u(.22,.56)
            v = d*u(.07,.26) + UP*h
            m.leaf(p,v,.052 if row!=8 else .091,c*u(.78,1.26),GRASS)
            if row in (2,12) and k%2:
                m.leaf(p+v*.46, v*.4 + ray(k*GOLD+1.1)*.15,.035,c,GRASS)
    elif row in (3,4,11,15):
        for k in range(7):
            d = ray(k*GOLD)
            cross = ray(k*GOLD+1.57)
            v = d*u(.31,.54)+UP*u(.15,.49)
            m.leaf(O,v,.044,c,GRASS,lean=2.1)
            for j in range(3):
                f = .21+j*.23
                base = v*f + UP*.084*math.sin(f*math.pi)
                for sign in (-1,1):
                    b = base + v*.23 + sign*cross*(.13-f*.071)
                    width = cross*.041 + d*.052*sign
                    m.add([base,b-width,b+width],[[0,1,2]],[c*.7,c*1.17,c],GRASS,UP)
    elif row == 5:
        for k in range(5):
            p = ray(k*GOLD)*u(.04,.31)
            tip = p + UP*u(.45,.91)
            m.branch([p,tip],[.021,.011],c,4,GRASS)
            for j in range(7):
                m.leaf(lerp(p,tip,.31+.081*j),ray(j*GOLD)*.18+UP*.12,.024,c,GRASS)
            m.bulb(tip,[.038,.095,.038],'9c6739',FLOWER,5,3)
    elif row in (6,7):
        for k in range(7):
            p = ray(k*GOLD)*u(.04,.34)+UP*(.018+.003*k)
            r = u(.08,.19)
            m.bulb(p,[r,.009,r],c*u(.79,1.2),GRASS,7,2)
            if row==7 and k==3:
                blossom(m,p+UP*.022,.098,'fff1cf',8)
    elif row == 13:
        m.branch([O,UP*.92],[.028,.005],'735037',5)
        for k in range(32):
            f = k/32
            m.leaf(UP*(.16+.72*f),ray(k*GOLD)*(.4-f*.36)+UP*(f*.19-.068),
                   .098-f*.078,c*(.68+f*.52),GREEN)
    elif row in (9,14):
        for k in range(4):
            tip = ray(k*GOLD)*u(.14,.29)+UP*u(.38,.75)
            m.branch([O,tip],[.021,.002],'917240',4,GRASS)
            for j in range(7):
                m.leaf(tip*(.39+.08*j),ray(j*GOLD+k)*.19+UP*.091,.093,c*u(.84,1.09),GRASS)
    else:
        color = ['f7c83b','ffdec1','d4a0dd'][companion%3]
        for k in range(3):
            p = ray(k*GOLD)*u(.02,.29)
            tip = p + UP*u(.27,.54)
            m.branch([p,tip],[.014,.008],c,3,GRASS)
            blossom(m,tip,.096,color)
    # Nineteen low companions per stand, matching the island's cover seeds.
    shade = rgb(colors[companion])
    for j in range(19):
        d = ray(j*GOLD)
        p = d*math.sqrt((j+1)/19)*.52
        a = ray(j*GOLD+1.57)*u(.025,.064)
        h = .024 if companion==6 else u(.07,.17) if companion in (0,8) else u(.16,.24)
        tip = p+UP*h+d*.093
        m.add([p-a,p+a,tip,p-d*.048],[[0,1,2],[1,2,3]],
              [shade*.6,shade*.76,shade*u(.92,1.35),shade*.78],GRASS,UP)
    return m


def harvest():
    for row in range(16):
        for small in (0,1,2,6,8,12):
            yield 'stand%d_%d' % (row,small),seedling(row,small)
    for i in range(3):
        for k in ('wollemi','araucar','cheiro'):
            yield k+str(i),spruce(i,kind=k)
        for k in ('ginkgo','archaeanthus'):
            yield k+str(i),canopy(i,k)
        for k in ('cycad','nypa'):
            yield k+str(i),fern(i,k)
    yield 'cycad3',fern(3,'cycad')
    for i in range(4):
        yield 'rock'+str(i),stone(i,'rock')
        yield 'coral'+str(i),finds(i,'coral')
        yield 'conifer'+str(i),spruce(i)
        yield 'leafy'+str(i),canopy(i,'leafy')
        yield 'bare'+str(i),canopy(i,'bare')
    for i in range(3):
        for k in ('fern','treefern','palm'):
            yield k+str(i),fern(i,k)
        for k in ('mangrove','cypress','acacia','deadtree'):
            yield k+str(i),canopy(i,k)
        yield 'redwood'+str(i),spruce(i,True)
        yield 'cactus'+str(i),cactus(i)
        yield 'bamboo_tall'+str(i),bamboo(i,True)
        yield 'stump'+str(i),stump(i)
        yield 'tuft'+str(i),blades(i,'tuft')
        yield 'blades'+str(i),blades(i,'blades')
        yield 'pebble'+str(i),stone(i,'pebble')
        yield 'flower'+str(i),flowers(i)
        for n in range(4):
            yield 'bush%d_%d'%(i,n),bush(i,n)
    for i in range(2):
        for k in ('clay','flint','obsidian','salt'):
            yield k+str(i),stone(i,k)
        for k in ('driftwood','mushroom','shell','coconut','lily'):
            yield k+str(i),finds(i,k)
        for k in ('reed','cattail','dryblade'):
            yield k+str(i),blades(i,k)
        yield 'bamboo'+str(i),bamboo(i,False)
    yield 'resin',stump(1,resin=True)
    yield 'honey',stump(2,honey=True)
    for k in 'yarrow hemlock plantain marigold sorrel valerian comfrey foxglove mint wormwood lungwort moss willow'.split():
        yield 'herb_'+k,herb(k)
    for k in ('giant','arch','bones','stone'):
        yield 'mark_'+k,landmark(k)
    for k in ('copper','iron','coal','flint','salt','clay','fish','stalagmite',
              'crystal','icespike','glowcap','giantcap','bones'):
        for i in range(3 if k in ('stalagmite','glowcap','giantcap','bones','crystal') else 2):
            yield 'cave_'+k+str(i),cave(i,k)
    yield 'cave_stub',cave(0,'stub')
    yield 'cave_spent',cave(0,'spent')


def bake():
    exe = Path(sys.argv[1]).resolve()
    with tempfile.TemporaryDirectory() as folder:
        here = Path(folder)
        (here/'project.godot').write_text('config_version=5\n', encoding='utf8')
        with (here/'plants.bin').open('wb') as stream:
            for name, model in harvest():
                model.write(stream,name)
        subprocess.run([str(exe),'--headless','--path',folder,'--script',str(HOME/'pack.gd'),
                        '--','res://plants.bin',str(HOME/'plants.res')],check=True,timeout=30)


if __name__ == '__main__':
    bake()
