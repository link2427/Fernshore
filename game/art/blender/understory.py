"""Bake Fernshore's 16 x 20 understory. Run with Python, NumPy, Numba and Pillow.
Each cell is a new three-dimensional specimen. Geometry is in the coordinates
of kit.py. Two orthographic depth passes give the sun and the player's views.
Root at (0.5, 0.76). RGB normals point right, up and towards the player.

Row order follows the terrain scatter. These are reconstructed growth forms,
not identifications of fossil species. For posture and gross form see
https://www.bas.ac.uk/data/our-data/collections/geological-collections/fossils-from-the-antarctic/
and https://www.geol.umd.edu/~tholtz/G331/lectures/331macroecol.html
The living analogues Zamia and Marsilea inform leaflet and fan shapes.
"""
from math import pi, sin, cos, exp, sqrt, tau
from pathlib import Path
from random import Random

import numpy as np
from numba import njit
from PIL import Image

ART = Path(__file__).resolve().parent.parent
CELL = 128
COLS = 20
SS = 4
ELEV = .87
CAMERA = np.array([[1., 0, 0], [0, -sin(ELEV), -cos(ELEV)], [0, -cos(ELEV), sin(ELEV)]])
SUN = np.array([-.56, .35, .98])
SUN /= np.linalg.norm(SUN)
right = np.cross(SUN, [0, -1, 0])
right /= np.linalg.norm(right)
LIGHT = np.array([right, np.cross(right, SUN), SUN])

# Midtones in the same range as the colour-managed Cycles portraits.
PALETTES = [
    ['78883a', '67883c', '71934c'], ['687f3b', '8a994c', '548165'],
    ['60823d', '8b9848', '617c37'], ['65853e', '859945', '55805a'],
    ['4c7345', '688445', '547963'], ['60763e', '7d944a', '58816a'],
    ['77a04f', '609048', '96a45b'], ['52815a', '778d47', '60856b'],
    ['718635', '939348', '697837'], ['5b8248', '78904c', '637b3e'],
    ['799642', '88984c', '6c864a'], ['a59855', '89905c', '978146'],
    ['a5753a', 'be984e', '996944'], ['3a6547', '556f47', '487464'],
    ['92a743', '789247', '819747'], ['688948', '59905c', '799943'],
]


class V(tuple):
    __slots__ = ()

    def __new__(cls, x, y, z):
        return tuple.__new__(cls, (x, y, z))

    def __add__(self, v):
        return V(self[0]+v[0], self[1]+v[1], self[2]+v[2])

    def __sub__(self, v):
        return V(self[0]-v[0], self[1]-v[1], self[2]-v[2])

    def __mul__(self, k):
        return V(self[0]*k, self[1]*k, self[2]*k)

    def unit(self):
        return self * (1/max(.0001, sqrt(self[0]**2 + self[1]**2 + self[2]**2)))

    def cross(self, v):
        x, y, z = self
        return V(y*v[2]-z*v[1], z*v[0]-x*v[2], x*v[1]-y*v[0])


def rgb(h):
    return V(*bytes.fromhex(h))


def polar(a):
    return V(cos(a), sin(a), 0)


O, Z = V(0, 0, 0), V(0, 0, 1)
STEM = rgb('977340')


class Plant:
    def __init__(self, row, col):
        self.faces = []
        rng = Random(2817 + 123*row + col)
        self.r, self.i, self.choice = rng.uniform, rng.randint, rng.choice
        self.base = rgb(self.choice(PALETTES[row])) * self.r(.9, 1.1)
        self.row, self.col = row, col

    def quad(self, a, b, c, d, ink):
        self.faces.append((a, b, c, ink))
        self.faces.append((a, c, d, ink))

    def stem(self, a, b, w, tone=STEM, end=.78, sides=4):
        d = (b-a).unit()
        side = d.cross(V(.61, -.97, .1)).unit()
        up = d.cross(side)
        last = side*w
        for j in range(1, sides+1):
            theta = j*tau/sides
            off = (side*cos(theta) + up*sin(theta))*w
            self.quad(a+last, a+off, b+off*end, b+last*end, tone)
            last = off

    def leaf(self, p, length, side, arch, ink, cuts=4, roundness=.75, vein=False):
        # Two planes fold either side of the midrib. Straight, curved, cupped
        # and drooping blades all use the same cross-section.
        ridge = side.cross(length).unit()
        if ridge[2] < 0:
            ridge = ridge * -1
        ridge = ridge * (.2 * sqrt(sum(k*k for k in side)))
        l = r = m = p
        for j in range(1, cuts+1):
            u = j/cuts
            w = sin(pi*u)**roundness
            q = p + length*u + Z*(4*arch*u*(1-u))
            a, b = q-side*w, q+side*w
            c = q+ridge*w
            tone = ink*(.74+.47*u)
            self.quad(l, a, c, m, tone)
            self.quad(m, c, b, r, tone*.95)
            if vein:
                self.stem(m, c, .27*(1-.6*u), tone*1.37)
            l, r, m = a, b, c

    def fan(self, p, a, size, lift, tone, width=.86, notch=.29):
        # Wedge-shaped leaf with radial pleats and a shallow central split.
        pad = width > 2
        n = 36 if pad else 12
        for k in range(n+1):
            f = 2*k/n-1
            t = size*(1-(notch if 2*k == n else 0)-.08*f*f)
            rib = polar(a+f*width)*t
            rim = p + rib + Z*(lift*t + (k%2)*(.014 if pad else .05)*size)
            if pad and k%3 == 0:
                self.stem(p+Z*.09, p+rib*.80+Z*(lift*t), .24, tone*1.31, .34)
            if k:
                self.faces.append((p, prev, rim, tone*self.r(.92, 1.1)))
            prev = rim

    def spike(self, p, radius, height, ink):
        # Scaly cone or spore-bearing strobilus.
        self.stem(p, p+Z*height, radius*.77, ink*.7, .44, 7)
        for j in range(27):
            u = j/27
            d = polar(j*2.4)
            q = p + Z*(u*height) + d*(radius*(.62+.35*sin(u*pi)-u*.29))
            self.leaf(q, d*(.52*radius)+Z*(height*.19), d.cross(Z)*(.59*radius), .05, ink*self.r(.8, 1.29), 2)

    def pinna(self, p, d, span, lift, droop, wide, count, cycad, tone):
        # Pinnae grow in two ranks, tilted into slightly different planes.
        side = d.cross(Z)
        skew = self.r(-.2, .2)
        p0 = p
        for j in range(1, count+1):
            u = j/count
            q = p + d*(span*u) + Z*(u*(lift-droop*u)) + side*(span*skew*u*u)
            self.stem(p0, q, .76-.54*u, (tone*.48+STEM*.7)*(.7+.5*u))
            f = (u-.12)/.93
            if f > 0:
                w = wide*(sin(pi*f)**(.42 if cycad else .69))*(1.12-.38*u)
                for sign in [-1, 1]:
                    if self.row == 12 and self.r(0, 1) < .22:
                        continue
                    ray = side*(sign*w) + d*(w*(.36+.36*u)) + Z*(w*(.28+skew*sign))
                    width = (.45+.63*sin(pi*f))*(1.67 if cycad else 1.0)
                    perp = (d + Z*((lift-2*droop*u)/span)).unit()
                    self.leaf(q, ray, perp*width, w*.13, tone*((.72+.4*u)*self.r(.9, 1.18)), 3, .55)
            p0 = q

    def fern(self):
        row, r = self.row, self.r
        fork, cycad, dry = row == 2, row in [4, 11], row == 12
        stem = r(12, 24) if row == 4 else 3 if not dry else 0
        if cycad:
            self.stem(O, Z*stem, 6, STEM*.68, .93, 9)
            for j in range(int(stem*3)):
                d = polar(j*2.4)
                p = Z*(j/3)+d*5.4
                self.leaf(p, d*1.74+Z*4, d.cross(Z)*2, .4, STEM*r(.7, 1.06), 3, .55)
            if self.col % 3:
                self.spike(Z*stem, 4.6, 13, rgb(self.choice(['db7b38', 'a67b43', 'bc5830'])))
        n = self.i(3, 6) if dry else self.i(5, 9) if fork else self.i(9, 17)
        a = r(0, tau)
        for k in range(n):
            u = k/n
            d = polar(k*2.4+a+r(-.18, .18))
            tone = self.base*r(.85, 1.18)
            span = (51-26*u)*r(.83, 1.15)
            lift, drop = (r(40, 54)+u*18, r(30, 39)-u*18)
            if dry:
                lift, drop = r(7, 15), r(5, 10)
            if fork:
                p = d*(span*.34)+Z*(lift*.45)
                self.stem(O, p, .82, tone*.8)
                for s in [-1, 1]:
                    self.pinna(p, (d+d.cross(Z)*(.53*s)).unit(), span*.72, lift*.53,
                               drop*.75, 5.2, 13, False, tone)
            else:
                if cycad:
                    lift *= 1.13
                self.pinna(Z*stem, d, span, lift, drop, r(8.3, 12.7),
                           13 if cycad else 18, cycad, tone)
        if row == 3 and self.col % 3:
            # Fiddlehead rising above mature fronds.
            a = r(0, 6)
            head = polar(a)*r(6, 18)+Z*r(52, 77)
            prev = head
            self.stem(O, head, 1.15, self.base)
            for k in range(19):
                t = k*.46
                q = head + (V(1, .12, 0)*(-cos(t))+Z*sin(t))*(6-.28*k)+V(6, .72, 0)
                self.stem(prev, q, 1.14, self.base*1.28)
                prev = q

    def tufts(self):
        r, row = self.r, self.row
        moss = row == 8
        n = self.i(52, 68) if moss else self.i(6, 11) if row == 0 else self.i(1, 3)
        a = r(0, 6)
        for k in range(n):
            d = polar(k*2.4+a)
            p = d*(sqrt(k/n)*(40 if moss else 21))
            tone = self.base*r(.75, 1.16)
            if row == 1:    # quillwort
                for j in range(self.i(26, 48)):
                    b = polar(j*2.4+a)
                    t = r(.1, 1)
                    self.leaf(p, b*(t*r(29, 46))+Z*(r(27, 52)*(1.26-t)),
                              b.cross(Z)*r(.74, 2), r(2, 9), tone*r(.86, 1.25), 5)
            else:
                height = r(6, 12)*(1.5-k/n) if moss else r(24, 54)
                end = d*r(1, 6) if moss else d*r(13, 34)
                v = end + Z*height
                self.stem(p, p+v, 1, tone)
                many = 19 if moss else 62
                for j in range(many):
                    u = j/many
                    b = polar(j*2.4+a)
                    w = (7.4 if moss else 9)*(1-.46*u)
                    self.leaf(p+v*u, b*w+Z*(r(3, 7)+u*3), b.cross(Z)*1.96,
                              .5, tone*(.76+u*.55), 2)
                if r(0, 1) < (.06 if moss else .17):
                    self.stem(p+v, p+v+Z*12, .45, STEM)
                    self.stem(p+v+Z*12, p+v+Z*(16 if moss else 21), 1.37, rgb('d6aa57'), .38)

    def horsetail(self):
        r = self.r
        for k in range(self.i(6, 13)):
            d = polar(k*2.4+self.col)
            p = d*(sqrt(k/13)*32)
            height = r(41, 106)
            v = Z*height+d*r(4, 18)
            many = self.i(8, 12)
            tone = self.base*r(.86, 1.2)
            fertile = r(0, 1) < .17
            for j in range(many):
                u = j/many
                q = p+v*u
                self.stem(q, q+v*(1/many), 1.33-u*.54, tone, .95)
                self.stem(q, q+Z*1.67, 1.58-u*.56, tone*.48, 1.02)
                if j and not fertile:
                    for m in range(10):
                        b = polar(j*.67+m*tau/10)
                        size = r(13, 20)*(1.1-u)
                        self.leaf(q, b*size+Z*(size*.91), b.cross(Z)*.78,
                                  -size*.17, tone*(.86+.3*u), 2)
            if fertile:
                self.spike(p+v, 2.1, 7.2, rgb('a26a36'))

    def bloom(self, p, size, tone):
        for j in range(13):
            d = polar(j*2.4)
            self.leaf(p, d*(size*(1-.045*j))+Z*(size*(.34+.025*j)), d.cross(Z)*(.29*size),
                      -size*.1, tone*self.r(.91, 1.1), 4, .58)
        self.stem(p+Z*(size*.21), p+Z*(size*.53), size*.25, rgb('f6bf56'), .86, 7)

    def aquatic(self):
        r = self.r
        lily = self.row == 7
        many = self.i(4, 7) if lily else self.i(11, 21)
        tone = rgb(self.choice(['fff4cc', 'fbd8ca', 'ece6e8']))
        angle = r(0, tau)
        for k in range(many):
            a = angle+2.4*k
            p = polar(a)*(sqrt(k/many)*37)+Z*r(0, 2)
            green = self.base*r(.8, 1.19)
            if lily:
                self.fan(p, a, r(13, 22), .08, green, pi-.13, 0)
                if k == 0 or (k == 2 and self.col % 4 == 0):
                    self.bloom(p+Z*3, r(9, 14), tone)
            else:
                for j in range(4):
                    self.fan(p, a+j*pi/2, r(6, 10), .23, green, .72, 0)

    def seedling(self):
        r, row = self.r, self.row
        herb, maiden = row == 10, row == 15
        many = self.i(4, 8) if herb or maiden else self.i(1, 3)
        flower = rgb(self.choice(['fee9be', 'ffd887', 'f2dbd5', 'dddcae']))
        for k in range(many):
            a = k*2.4 + self.col
            d = polar(a)
            end = d*r(8, 31) + Z*(r(28, 56) if herb or maiden else r(56, 101))
            self.stem(O, end, .85 if herb or maiden else 1.56, STEM*.72, .37)
            for j in range(6 if herb or maiden else 13):
                u = .28+j*(.11 if herb or maiden else .053)
                b = polar(a+j*2.4)
                p = end*u
                branch = b*(r(10, 29)*(1.45-u)) + Z*r(5, 14)
                tone = self.base*r(.81, 1.25)
                self.stem(p, p+branch, .59 if herb or maiden else .86, STEM)
                if row == 13:    # whorls of short scale leaves
                    for m in range(35):
                        v = m/35
                        c = polar(m*2.4)
                        self.leaf(p+branch*v, b*5+c*(6-4*v)+Z*5,
                                  c.cross(Z)*1.7, .62, tone*(.67+.66*v), 2)
                elif row == 14 or maiden:
                    for m in range(3 if maiden else 4):
                        side = a+j*2.4+.9*(m-1)
                        q = p+branch*(.52+.16*m)
                        self.fan(q, side, r(5, 8) if maiden else r(9, 15), r(.17, .59),
                                 tone, .9 if maiden else 1.13, .16 if maiden else .46)
                else:
                    for sign in [-1, 1]:
                        v = (b+b.cross(Z)*(.9*sign)).unit()
                        length = r(10, 17) if herb else r(15, 25)
                        self.leaf(p+branch*(1 if sign == 1 else .65), v*length+Z*r(-7, 6),
                                  v.cross(Z)*(length*.32), 3.4, tone, 7, .66, True)
            if herb:
                self.bloom(end+Z*6, r(6, 10), flower)
                self.stem(end, end+Z*6, .58, self.base)

    def build(self):
        if self.row in [0, 1, 8]:
            self.tufts()
        elif self.row in [2, 3, 4, 11, 12]:
            self.fern()
        elif self.row == 5:
            self.horsetail()
        elif self.row in [6, 7]:
            self.aquatic()
        else:
            self.seedling()
        return np.asarray(self.faces, dtype=np.float32)


@njit
def raster(points, n):
    # Topmost triangle and camera depth at each supersample.
    depth = np.full((n, n), -999., np.float32)
    hit = np.full((n, n), -1, np.int32)
    for k in range(len(points)):
        x0, y0, z0 = points[k, 0]
        x1, y1, z1 = points[k, 1]
        x2, y2, z2 = points[k, 2]
        area = (x1-x0)*(y2-y0) - (x2-x0)*(y1-y0)
        if abs(area) < .00001:
            continue
        for y in range(max(0, int(min(y0, y1, y2))), min(n, int(max(y0, y1, y2))+1)):
            for x in range(max(0, int(min(x0, x1, x2))), min(n, int(max(x0, x1, x2))+1)):
                b = ((x+.5-x0)*(y2-y0)-(y+.5-y0)*(x2-x0))/area
                c = ((y+.5-y0)*(x1-x0)-(x+.5-x0)*(y1-y0))/area
                if b < 0 or c < 0 or b+c > 1:
                    continue
                z = z0+(z1-z0)*b+(z2-z0)*c
                if z > depth[y, x]:
                    hit[y, x] = k
                    depth[y, x] = z
    return hit, depth


@njit
def expose(hits, depths, shadow, inks, normals, sun, ground, contact, seed):
    rgb = np.zeros((CELL, CELL, 4), np.float32)
    normal = np.zeros((CELL, CELL, 3), np.float32)
    n = len(hits)
    m = len(shadow)
    for y in range(n):
        for x in range(n):
            i, j = y//SS, x//SS
            u, v = (x+.5)/SS-CELL*.5, (y+.5)/SS-CELL*.76
            k = hits[y, x]
            depth = depths[y, x] if k >= 0 else v*CAMERA[1, 2]/-CAMERA[2, 2]
            s = int((u*sun[0, 0]+v*sun[0, 1]+depth*sun[0, 2])*SS+m*.5)
            t = int((u*sun[1, 0]+v*sun[1, 1]+depth*sun[1, 2])*SS+m*.5)
            w = u*sun[2, 0]+v*sun[2, 1]+depth*sun[2, 2]
            lit = 0.
            stride = 2 if k >= 0 else 5
            if stride <= s < m-stride and stride <= t < m-stride:
                for dx in [-1, 0, 1]:
                    for dy in [-1, 0, 1]:
                        lit += int(shadow[t+dy*stride, s+dx*stride] < w+.83)/9.
            else:
                lit = 1.
            if k == -1:
                footprint = (u/57.)**2+(v/(23. if v > 0 else 41.))**2
                edge = max(0., min(1., (1.-footprint)*1.45))
                opacity = edge*(contact*exp(-.5*((u/13.)**2+(v/6.2)**2))+.13*(1-lit)*ground)
                rgb[i, j, 0] += 19*opacity
                rgb[i, j, 1] += 22*opacity
                rgb[i, j, 2] += 17*opacity
                rgb[i, j, 3] += opacity
                normal[i, j, 2] += opacity
                continue
            nx, ny, nz = normals[k]
            tilt = nx*sun[2, 0]+ny*sun[2, 1]+nz*sun[2, 2]
            up = ny*CAMERA[1, 2]+nz*CAMERA[2, 2]
            h = v*CAMERA[1, 2]+depth*CAMERA[2, 2]
            ao = .77 + .23*min(1., max(0., h*.058))
            sheen = max(0., (tilt+nz)/sqrt(2.+2.*sun[2, 2]))**24 * lit
            key = (.17+.48*abs(tilt))*lit
            diffuse = (.64+.11*up+key)*ao
            grain = 1.+.054*sin(x*50.32+y*73.037+seed)
            rgb[i, j, 0] += inks[k, 0]*grain*(diffuse+.05*key) + 38*sheen
            rgb[i, j, 1] += inks[k, 1]*grain*diffuse + 39*sheen
            rgb[i, j, 2] += inks[k, 2]*grain*(diffuse-.08*key+.06) + 36*sheen
            rgb[i, j, 3] += 1.
            normal[i, j, 0] += nx
            normal[i, j, 1] -= ny
            normal[i, j, 2] += nz
    return rgb, normal


def bake(row, column):
    faces = Plant(row, column).build()
    xyz = faces[:, :3].astype(float)
    # Fit around the fixed pivot, leaving a gutter on all sides.
    proj = xyz@CAMERA.T
    scale = min(56/abs(proj[..., 0]).max(), -88/proj[..., 1].min())
    xyz[..., 1] *= min(.81, 22./max(1., -xyz[..., 1].min()*sin(ELEV)*scale))
    proj = xyz@CAMERA.T
    xyz *= min(scale, -88/proj[..., 1].min())
    proj = xyz@CAMERA.T
    normals = np.cross(proj[:, 1]-proj[:, 0], proj[:, 2]-proj[:, 0])
    normals /= np.maximum(.00001, np.linalg.norm(normals, axis=1))[:, None]
    normals[normals[:, 2] < 0] *= -1
    proj[..., :2] = (proj[..., :2]+[CELL*.5, CELL*.76])*SS
    lit = xyz@LIGHT.T
    lit[..., :2] = (lit[..., :2]+CELL)*SS
    _, shadow = raster(lit, CELL*SS*2)
    hit, depth = raster(proj, CELL*SS)
    water = row in [6, 7]
    color, normal = expose(hit, depth, shadow, faces[:, 3], normals, LIGHT@CAMERA.T,
                           .3 if water else 1., .16 if water else .33, column)
    alpha = color[..., 3]
    color[..., :3] /= np.maximum(.000001, alpha[..., None])
    alpha *= 255./(SS*SS)
    normal /= np.maximum(.00001, np.linalg.norm(normal, axis=2))[..., None]
    normal[alpha < .5] = [0, 0, 1]
    normal = (normal+1)*127.5
    return np.clip(np.dstack((color, normal)).round(), 0, 255).astype(np.uint8)


def strip(row):
    block = np.hstack([bake(row, c) for c in range(COLS)])
    print('Finished row', row, flush=True)
    return block


if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(4) as workers:
        atlas = np.vstack(workers.map(strip, range(16)))
    alpha = atlas[..., 3].reshape(16, CELL, COLS, CELL).transpose(0, 2, 1, 3)
    assert not alpha[:, :, :5].any() and not alpha[:, :, -5:].any()
    assert not alpha[:, :, :, :5].any() and not alpha[:, :, :, -5:].any()
    assert len({a.tobytes() for row in alpha for a in row}) == 16*COLS
    Image.fromarray(atlas[..., :4]).save(ART / 'understory.png')
    Image.fromarray(atlas[..., 4:]).save(ART / 'understory_n.png')
