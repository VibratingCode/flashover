"""People for Flashover: firefighters, medics and the people you carry out.

Each one is modelled standing, facing +z with y up and the feet on the ground,
weighted to a small skeleton, lit into its own colours, and written as one
binary skinned mesh the game loads directly.

    blender -b --factory-startup --python people.py -- <models dir> [--look <png dir>] [names...]

A vertex is 21 floats: position, normal, colour, tint slot, metal, pattern,
roughness, four bone numbers and four weights. Tint slot 0 keeps the colour it
was given; 1 to 4 are multiplied by a colour the game supplies, so one model
can be many people.
"""
import bpy, bmesh, sys, math, os, struct
import numpy as np
from mathutils import Vector, Matrix, noise

args = sys.argv[sys.argv.index('--') + 1:]
OUT = args[0]
LOOK = None
if '--look' in args:
    LOOK = args[args.index('--look') + 1]
    args = args[:args.index('--look')] + args[args.index('--look') + 2:]
ONLY = args[1:]
os.makedirs(OUT, exist_ok=True)

import addon_utils
addon_utils.enable('cycles')
pr = bpy.context.preferences.addons['cycles'].preferences
pr.compute_device_type = 'OPTIX'
pr.get_devices()
for d in pr.devices: d.use = d.type == 'OPTIX'
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'GPU'
sc.cycles.samples = 48
sc.world = sc.world or bpy.data.worlds.new('w')

V3 = lambda *a: Vector(a)

# ------------------------------------------------------------------ skeleton
# The same joints the game poses. Rest pose is standing with the arms down.
def skeleton(shoulder=0.215, elbow=0.02):
    J = {
        'hip': (None, V3(0, 0.92, 0)),
        'head': ('hip', V3(0, 1.54, 0)),
    }
    for s, t in ((-1, 'L'), (1, 'R')):
        J['arm' + t] = ('hip', V3(s * shoulder, 1.38, 0))
        J['fore' + t] = ('arm' + t, V3(s * (shoulder + elbow), 1.10, 0))
        J['leg' + t] = ('hip', V3(s * 0.095, 0.89, 0))
        J['shin' + t] = ('leg' + t, V3(s * 0.095, 0.47, 0))
    return J

ORDER = ['hip', 'head', 'armL', 'foreL', 'armR', 'foreR', 'legL', 'shinL', 'legR', 'shinR']
J = skeleton()


def ss(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


TOPST = []


def side_sign(side):
    return -1.0 if side == 'L' else 1.0


def weigh(p, rig):
    """Bone weights for a point, by which part of the body it belongs to."""
    w = {}
    if rig in ORDER:
        return {rig: 1.0}
    side = 'L' if p.x < 0 else 'R'
    if rig == 'head':                         # hood and neck follow the head from the collar up
        k = ss(1.47, 1.55, p.y)
        return {'head': k, 'hip': 1 - k}
    if rig == 'arm':
        sh = J['arm' + side][1]; el = J['fore' + side][1]
        a = ss(-0.05, 0.05, (sh - p).y + abs(p.x - sh.x) * 0.5 - 0.02)     # under the shoulder: the arm's
        d = (el - sh).normalized()
        e = ss(-0.045, 0.045, (p - el).dot(d))
        return {'hip': 1 - a, 'arm' + side: a * (1 - e), 'fore' + side: a * e}
    if rig == 'top':                          # a shirt in one piece: body in the middle, sleeves outside
        sh = J['arm' + side][1]; el = J['fore' + side][1]
        # the body of the shirt is whatever lies on the trunk's own outline; past it is sleeve
        st = TOPST
        k = next((i for i in range(len(st) - 1) if st[i][0] <= p.y <= st[i + 1][0]), 0 if p.y < st[0][0] else len(st) - 2)
        f = min(1.0, max(0.0, (p.y - st[k][0]) / (st[k + 1][0] - st[k][0])))
        Wt, Dt, zo = (st[k][i] + (st[k + 1][i] - st[k][i]) * f for i in (1, 2, 3))
        a = ss(1.07, 1.32, math.sqrt((p.x / Wt) ** 2 + ((p.z - zo) / Dt) ** 2))
        a = max(a, ss(sh.x * side_sign(side) + 0.0, sh.x * side_sign(side) + 0.05, abs(p.x)))
        e = ss(-0.045, 0.045, (p - el).dot((el - sh).normalized()))
        hp = J['leg' + side][1]
        lg = 0.5 * ss(0.0, 0.16, hp.y - p.y) * ss(0.0, 0.05, abs(p.x)) * (1 - a)
        return {'hip': (1 - a) - lg, 'leg' + side: lg, 'arm' + side: a * (1 - e), 'fore' + side: a * e}
    if rig in ('leg', 'torso'):
        hp = J['leg' + side][1]; kn = J['shin' + side][1]
        if rig == 'torso':                    # a coat's skirt goes half way with the thigh under it
            a = 0.5 * ss(0.0, 0.16, hp.y - p.y) * ss(0.0, 0.05, abs(p.x))
            return {'hip': 1 - a, 'leg' + side: a}
        a = ss(-0.07, 0.07, hp.y - p.y - 0.02)
        e = ss(-0.05, 0.05, kn.y - p.y)
        # between the legs the crotch belongs to the pelvis
        mid = 1.0 - ss(0.0, 0.035, abs(p.x)) * 1.0
        a *= 1.0 - mid * ss(0.0, 0.1, p.y - 0.70)
        return {'hip': 1 - a, 'leg' + side: a * (1 - e), 'shin' + side: a * e}
    raise ValueError(rig)


# ------------------------------------------------------------------- helpers
def wipe():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)


def obj(name, bm, look, rig, slot=0):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    o['look'] = look; o['rig'] = rig; o['slot'] = slot
    return o


def act(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def mod(o, kind, **k):
    m = o.modifiers.new('m', kind)
    for a, b in k.items(): setattr(m, a, b)
    act(o)
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def join(objs):
    act(objs[0])
    for o in objs: o.select_set(True)
    bpy.ops.object.join()
    return bpy.context.object


def curve(pts, n):
    """Catmull-Rom through the points, n pieces."""
    P = [Vector(p) for p in pts]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []; m = len(P) - 3
    for i in range(n + 1):
        t = i / n * m; k = min(int(t), m - 1); f = t - k
        a, b, c, d = P[k:k + 4]
        out.append(0.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return out


def frame(t):
    t = t.normalized()
    if abs(t.y) > 0.6: ax, az = V3(1, 0, 0), V3(0, 0, 1)
    elif abs(t.z) > 0.6: ax, az = V3(1, 0, 0), V3(0, 1, 0)
    else: ax, az = V3(0, 0, 1), V3(0, 1, 0)
    X = (ax - t * ax.dot(t)).normalized()
    Z = az - t * az.dot(t)
    Z = (Z - X * Z.dot(X)).normalized()
    return X, Z


def tube(name, pts, R, look, rig, seg=24, wob=None, cap=True, slot=0):
    """A skin over a path. R is a radius or (across, front-to-back) at each point;
    wob(along 0..1, angle) adds to it, angle 0 at +x and a quarter turn at the front."""
    P = [Vector(p) for p in pts]; n = len(P)
    bm = bmesh.new(); rings = []
    for i, p in enumerate(P):
        X, Z = frame(P[min(i + 1, n - 1)] - P[max(i - 1, 0)])
        r = R[i] if hasattr(R, '__len__') else R
        rx, rz = (r if hasattr(r, '__len__') else (r, r))
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            q = wob(i / (n - 1), a) if wob else 0.0
            ring.append(bm.verts.new(p + X * math.cos(a) * (rx + q) + Z * math.sin(a) * (rz + q)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if cap:
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return obj(name, bm, look, rig, slot)


def loft(name, st, look, rig, n=40, seg=28, wob=None, cap=True, slot=0, x=0.0):
    """A body part from stations (y, across, front-to-back, z offset), smoothed between."""
    P = curve([(x, s[0], s[3] if len(s) > 3 else 0.0) for s in st], n)
    R = curve([(s[1], s[2], 0) for s in st], n)
    return tube(name, P, [(r.x, r.y) for r in R], look, rig, seg, wob, cap, slot)


def ball(name, c, r, look, rig, seg=24, rings=14, slot=0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(c) @ Matrix.Diagonal((*r, 1)) @ Matrix.Rotation(math.pi / 2, 4, 'X'), verts=bm.verts)
    return obj(name, bm, look, rig, slot)


def box(name, c, size, look, rig, bev=0.006, seg=3, rot=None, slot=0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    m = Matrix.Translation(c) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    o = obj(name, bm, look, rig, slot)
    if bev > 0: mod(o, 'BEVEL', width=bev, segments=seg, limit_method='NONE')
    return o


def remesh(o, voxel, smooth=2):
    mod(o, 'REMESH', mode='VOXEL', voxel_size=voxel)
    if smooth: mod(o, 'SMOOTH', factor=0.5, iterations=smooth)
    return o


def bumps(o, amp, scale, along=(1, 1, 1), seed=0.0):
    me = o.data; me.update()
    nn = [v.normal.copy() for v in me.vertices]
    for v, q in zip(me.vertices, nn):
        v.co += q * amp * noise.fractal(Vector((v.co.x * scale * along[0] + seed, v.co.y * scale * along[1], v.co.z * scale * along[2])), 0.9, 2.0, 4)
    return o


def push(o, fn):
    """Move every vertex by fn(position, normal): the sculpting tool."""
    me = o.data; me.update()
    nn = [v.normal.copy() for v in me.vertices]
    for v, q in zip(me.vertices, nn): v.co += fn(v.co, q)
    return o


def gauss(p, c, s):
    d = p - Vector(c)
    return math.exp(-(d.x * d.x / (s[0] * s[0]) + d.y * d.y / (s[1] * s[1]) + d.z * d.z / (s[2] * s[2])))


def fold(t, a, amp=0.007, n=15.0, seed=0.0):
    """Slack cloth: slanted, broken creases."""
    u = t * n + 0.55 * math.sin(a + 0.8 + seed) + 0.9 * noise.noise(Vector((t * 3 + seed, math.cos(a), math.sin(a))))
    q = noise.noise(Vector((u, math.cos(a) * 0.9 + 4 + seed, math.sin(a) * 0.9)))
    return amp * (0.45 - min(abs(q) * 2.2, 1.0)) + amp * 0.55 * noise.noise(Vector((t * 5, math.cos(a) * 1.3 + seed, math.sin(a) * 1.3 + 7)))


def ring(name, y, st, grow, h, look, rig, seg=40, slot=0, zoff=None):
    """A band round a lofted part at height y, standing `grow` proud of it."""
    ys = [s[0] for s in st]
    def at(yy):
        for a, b in zip(st, st[1:]):
            if a[0] <= yy <= b[0]:
                f = (yy - a[0]) / (b[0] - a[0])
                return [a[i] + (b[i] - a[i]) * f for i in range(1, 4)]
        return list(st[-1][1:4]) if yy > ys[-1] else list(st[0][1:4])
    P = []; R = []
    for k in range(5):
        yy = y - h / 2 + h * k / 4
        rx, rz, zo = at(yy)
        P.append((0, yy, zo)); R.append((rx + grow, rz + grow))
    return tube(name, P, R, look, rig, seg, cap=False, slot=slot)


def strap(name, pts, w, th, look, rig, n=24, slot=0):
    """A flat strap along a path, w wide."""
    P = curve(pts, n)
    bm = bmesh.new(); rows = []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        out = V3(p.x, 0, p.z)                          # away from the body's axis
        if out.length < 1e-4: out = V3(0, 0, 1)
        out = (out - t * out.dot(t)).normalized()
        side = t.cross(out).normalized()
        rows.append([bm.verts.new(p + side * (w / 2) * sx + out * th * oz) for sx, oz in ((-1, 0), (-1, 1), (1, 1), (1, 0))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4): bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
    return obj(name, bm, look, rig, slot)


# look = r g b, tint (unused here: the slot does it), pattern, roughness, metal
TAN = [0.62, 0.47, 0.24, 0, 6, 0.95, 0]
LIME = [0.75, 0.82, 0.10, 0, 15, 0.35, 0]
SILVER = [0.75, 0.76, 0.78, 0, 15, 0.25, 0]
BLACK = [0.035, 0.035, 0.038, 0, 0, 0.6, 0]
RUBBER = [0.03, 0.03, 0.032, 0, 0, 0.8, 0]
LEATHER = [0.30, 0.17, 0.065, 0, 6, 0.8, 0]
WEB = [0.07, 0.07, 0.075, 0, 6, 0.9, 0]
STEEL = [0.55, 0.56, 0.58, 0, 0, 0.3, 1]
BRASS = [0.72, 0.55, 0.2, 0, 0, 0.3, 1]
GLASS = [0.02, 0.03, 0.04, 0, 0, 0.06, 0.6]
HOOD = [0.50, 0.45, 0.36, 0, 6, 0.95, 0]
WHITE = [1, 1, 1, 0, 0, 0.45, 0]


def trim(name, y, st, grow, rig, seg=44):
    """The triple band every coat carries: lime, silver, lime."""
    for dy, h, look in ((-0.0185, 0.017, LIME), (0.0, 0.02, SILVER), (0.0185, 0.017, LIME)):
        ring(name, y + dy, st, grow, h, look, rig, seg)


FONT = {'F': ['11111', '10000', '10000', '11110', '10000', '10000', '10000'], 'I': ['11111', '00100', '00100', '00100', '00100', '00100', '11111'],
        'R': ['11110', '10001', '10001', '11110', '10100', '10010', '10001'], 'E': ['11111', '10000', '10000', '11110', '10000', '10000', '11111'],
        '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'], ' ': ['00000'] * 7}


def lettering(name, text, c, w, h, radius, look, base, rig, facing=1, xf=None):
    """Letters stitched on a curved panel: a fine grid, painted from a bitmap.
    facing 1 is a panel on the front of something, -1 on its back (read from behind)."""
    cols = len(text) * 6 - 1
    nx, ny = cols * 5, 7 * 5
    bm = bmesh.new(); grid = []; looks = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx; v = j / ny
            a = (u - 0.5) * w / radius
            row.append(bm.verts.new((c[0] + math.sin(a) * radius, c[1] + (v - 0.5) * h, c[2] + facing * (math.cos(a) - 1.0) * radius)))
            uu = (1.0 - u if facing < 0 else u) * cols; vv = (1.0 - v) * 7
            ci = int(uu // 6); cu = uu - ci * 6
            on = 0 <= ci < len(text) and cu < 5 and 0 <= vv < 7 and FONT[text[ci]][min(int(vv), 6)][int(cu)] == '1'
            looks.append((look, 0) if on else None)
        grid.append(row)
    for j in range(ny):
        for i in range(nx): bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    o = obj(name, bm, base, rig)
    if facing < 0: o.data.flip_normals()
    if xf: o.data.transform(xf)
    o['paint'] = 1
    PAINT[o.name] = looks
    return o


PAINT = {}


# --------------------------------------------------------------- firefighter
def glove(s, wrist, look, scale=1.0, slot=0, bare=False):
    """A hand hanging from a wrist: gauntlet or wrist, palm, four fingers and a thumb."""
    parts = []
    w = Vector(wrist)
    k = scale
    c = 0.6 if bare else 1.0
    parts.append(tube('g', [w + V3(0, 0.03, 0), w + V3(0, -0.03 * k, 0.004), w + V3(0, -0.06 * k, 0.008)], [(0.05 * k * c, 0.046 * k * c), (0.045 * k * (0.75 if bare else 1), 0.04 * k * c), (0.043 * k, 0.03 * k * (0.75 if bare else 1))], look, 'arm', 20))
    parts.append(ball('p', w + V3(0, -0.095 * k, 0.012), (0.046 * k, 0.05 * k, 0.024 * k), look, 'arm', 18, 10))
    for i, dz in enumerate((0.034, 0.012, -0.011, -0.032)):
        L = (0.9, 1.0, 0.95, 0.78)[i] * k
        b = w + V3(-s * 0.004, -0.135 * k, 0.012 + dz * k)
        pts = curve([b, b + V3(-s * 0.006, -0.035 * L, 0.0), b + V3(-s * 0.02, -0.066 * L, 0.0), b + V3(-s * 0.04, -0.082 * L, 0.0)], 8)
        parts.append(tube('f', pts, [0.0125 * k - 0.0003 * j for j in range(9)], look, 'arm', 10))
    b = w + V3(-s * 0.012, -0.085 * k, 0.045 * k)
    parts.append(tube('t', curve([b, b + V3(-s * 0.012, -0.03 * k, 0.022 * k), b + V3(-s * 0.03, -0.055 * k, 0.026 * k)], 6), [0.016 * k, 0.015 * k, 0.0145 * k, 0.014 * k, 0.0135 * k, 0.013 * k, 0.012 * k], look, 'arm', 10))
    g = remesh(join(parts), 0.0035, 3)
    if not bare: bumps(g, 0.0012, 60, seed=s * 3.0)
    mod(g, 'DECIMATE', ratio=0.3)
    g['look'] = look; g['rig'] = 'arm'; g['slot'] = slot
    return g


def boot(s, look, sole, lugs=True):
    """A boot or a shoe: the foot, and a sole with a heel; lugged if it is a working boot."""
    x = s * 0.095
    parts = [tube('b', curve([(x, 0.06, -0.085), (x, 0.062, -0.02), (x, 0.058, 0.06), (x, 0.05, 0.13), (x, 0.042, 0.175)], 16),
                  [(0.046 + 0.008 * math.sin(math.pi * i / 16), 0.05 - 0.012 * i / 16) for i in range(17)], look, 'leg', 20),
             tube('sh', [(x, 0.06, -0.035), (x, 0.2, -0.03), (x, 0.36, -0.025)], [(0.052, 0.062), (0.054, 0.062), (0.06, 0.066)], look, 'leg', 20)]
    b = remesh(join(parts), 0.005, 3)
    mod(b, 'DECIMATE', ratio=0.4)
    b['look'] = look; b['rig'] = 'leg'; b['slot'] = 0
    if lugs:
        box('so', (x, 0.014, 0.045), (0.108, 0.028, 0.285), sole, 'leg', 0.008)
        box('he', (x, 0.006, -0.06), (0.1, 0.03, 0.085), sole, 'leg', 0.006)
        for k in range(5): box('lug', (x, 0.0, 0.02 + k * 0.035), (0.1, 0.012, 0.016), sole, 'leg', 0.002)
    else:
        box('so', (x, 0.012, 0.042), (0.098, 0.022, 0.262), sole, 'leg', 0.009, 4)
    return b


def firefighter(mask=True):
    """Bunker gear, helmet, hood and a breathing set. Slot 1 helmet, 2 the shell, 3 the cylinder."""
    global J
    J = skeleton(0.245, 0.038)
    SHELL = [1, 1, 1, 0, 6, 0.95, 0]
    # ---- trousers and boots
    for s in (-1, 1):
        x = s * 0.1
        st = [(0.20, 0.090, 0.098, 0.0), (0.30, 0.088, 0.096, 0.0), (0.47, 0.090, 0.098, 0.006), (0.66, 0.102, 0.108, 0.0), (0.84, 0.110, 0.115, -0.004), (0.93, 0.105, 0.11, -0.004)]
        leg = loft('trl', st, SHELL, 'leg', 70, 36, lambda t, a, s=s: fold(t, a, 0.008, 13.0, s * 2.0) * (0.5 + 0.8 * math.exp(-((t - 0.45) / 0.2) ** 2) + 0.6 * math.exp(-(t / 0.16) ** 2)), slot=2, x=x)
        box('knee', (x, 0.475, 0.098), (0.11, 0.16, 0.034), [0.42, 0.42, 0.42, 0, 6, 0.9, 0], 'leg', 0.014, 4, slot=2)
        for dy, h, look in ((-0.0185, 0.017, LIME), (0.0, 0.02, SILVER), (0.0185, 0.017, LIME)):
            tube('trt', [(x, 0.30 + dy - h / 2, 0.0), (x, 0.30 + dy + h / 2, 0.0)], [(0.092, 0.1), (0.092, 0.1)], look, 'leg', 36, cap=False)
        boot(s, RUBBER, [0.02, 0.02, 0.02, 0, 0, 0.9, 0])
    # the seat joins the legs
    loft('seat', [(0.74, 0.10, 0.10, 0.0), (0.84, 0.19, 0.125, -0.004), (0.96, 0.195, 0.13, -0.004), (1.02, 0.18, 0.12, 0.0)], SHELL, 'leg', 16, 36, slot=2)
    # ---- coat
    CO = [(0.795, 0.212, 0.166, 0.0), (0.90, 0.212, 0.166, 0.0), (1.05, 0.202, 0.152, 0.0), (1.25, 0.218, 0.158, 0.005), (1.39, 0.232, 0.135, 0.0), (1.46, 0.185, 0.115, 0.0), (1.51, 0.098, 0.094, 0.0)]
    loft('coat', CO, SHELL, 'torso', 90, 56, lambda t, a: fold(t, a, 0.006, 9.0, 5.0) * (0.35 + 0.9 * math.exp(-((t - 0.34) / 0.12) ** 2)), slot=2)
    trim('hem', 0.85, CO, 0.004, 'torso', 56)
    trim('chest', 1.285, CO, 0.004, 'torso', 56)
    box('flap', (0, 1.14, 0.158), (0.075, 0.66, 0.016), SHELL, 'torso', 0.006, slot=2)
    for y in (0.88, 1.02, 1.16, 1.30, 1.42): ball('snap', (0.022, y, 0.168), (0.007, 0.007, 0.004), BRASS, 'torso', 10, 6)
    # collar, standing
    tube('collar', [(0, 1.485, -0.004), (0, 1.52, -0.006), (0, 1.556, -0.01)], [(0.098, 0.1), (0.101, 0.106), (0.106, 0.113)], SHELL, 'hip', 40, cap=True, slot=2)
    # pockets, with flaps
    for s in (-1, 1):
        box('pk', (s * 0.118, 0.935, 0.156), (0.135, 0.15, 0.04), SHELL, 'torso', 0.012, slot=2, rot=Matrix.Rotation(s * 0.42, 4, 'Y'))
        box('pf', (s * 0.118, 0.995, 0.166), (0.142, 0.05, 0.038), SHELL, 'torso', 0.008, slot=2, rot=Matrix.Rotation(s * 0.42, 4, 'Y'))
    # radio on the chest, with its aerial and a lapel mic
    box('radio', (-0.105, 1.335, 0.158), (0.062, 0.115, 0.04), BLACK, 'hip', 0.008, rot=Matrix.Rotation(-0.3, 4, 'Y'))
    tube('aer', [(-0.125, 1.39, 0.16), (-0.13, 1.47, 0.158), (-0.134, 1.53, 0.15)], [0.0045, 0.004, 0.0035], RUBBER, 'hip', 8)
    box('mic', (0.105, 1.40, 0.14), (0.045, 0.06, 0.03), BLACK, 'hip', 0.006, rot=Matrix.Rotation(0.3, 4, 'Y'))
    lettering('name', 'FIRE', (0, 0.925, -0.1715), 0.2, 0.06, 0.24, LIME, [0.05, 0.05, 0.05, 0, 6, 0.9, 0], 'torso', -1)
    # ---- sleeves and gloves
    for s in (-1, 1):
        sh = V3(s * 0.24, 1.40, 0.0); el = V3(s * 0.283, 1.10, 0.0); wr = V3(s * 0.296, 0.885, 0.022)
        P = curve([sh + V3(0, 0.03, 0), sh + V3(s * 0.004, -0.03, 0), el, wr, wr + V3(0, -0.03, 0.003)], 80)
        R = [0.084 - 0.02 * i / 80 + 0.004 * math.exp(-((i / 80 - 0.55) / 0.1) ** 2) for i in range(81)]
        ball('shc', sh + V3(-s * 0.012, 0.02, 0), (0.092, 0.07, 0.094), SHELL, 'arm', 28, 16, slot=2)
        tube('slv', P, R, SHELL, 'arm', 40, lambda t, a, s=s: fold(t, a, 0.008, 15.0, s * 4.0) * (0.45 + 0.9 * math.exp(-((t - 0.55) / 0.14) ** 2)) * ss(0.06, 0.2, t), slot=2)
        for dy, h, look in ((-0.0185, 0.017, LIME), (0.0, 0.02, SILVER), (0.0185, 0.017, LIME)):
            tube('st', [(s * 0.292, 0.955 + dy - h / 2, 0.015), (s * 0.292, 0.955 + dy + h / 2, 0.015)], [0.0765, 0.0765], look, 'arm', 36, cap=False)
            tube('st2', [(s * 0.262, 1.25 + dy - h / 2, 0.0), (s * 0.262, 1.25 + dy + h / 2, 0.0)], [0.0865, 0.0865], look, 'arm', 36, cap=False)
        tube('cuff', [(wr.x, 0.862, 0.024), (wr.x, 0.885, 0.022)], [0.061, 0.063], [0.5, 0.5, 0.5, 0, 6, 0.95, 0], 'arm', 30, slot=2)
        glove(s, (wr.x, 0.865, 0.024), LEATHER, 1.12)
    # ---- hood and head
    ball('hood', (0, 1.668, 0.0), (0.1, 0.128, 0.11), HOOD, 'head', 32, 20)
    tube('neck', [(0, 1.50, 0.0), (0, 1.56, 0.0), (0, 1.62, 0.0)], [(0.08, 0.085), (0.078, 0.084), (0.085, 0.09)], HOOD, 'head', 28)
    if mask:
        lens = ball('lens', (0, 1.66, 0.06), (0.08, 0.088, 0.062), GLASS, 'head', 36, 22)
        tube('rim', [(0.0 + 0.083 * math.cos(a), 1.66 + 0.09 * math.sin(a), 0.052 + 0.02 * math.cos(a * 2)) for a in [2 * math.pi * k / 48 for k in range(49)]], 0.0095, RUBBER, 'head', 10, cap=False)
        tube('reg', [(0, 1.615, 0.105), (0, 1.607, 0.165)], [0.034, 0.036], BLACK, 'head', 24)
        tube('regr', [(0, 1.606, 0.166), (0, 1.605, 0.172)], [0.03, 0.026], [0.6, 0.05, 0.03, 0, 0, 0.4, 0], 'head', 24)
        for s in (-1, 1): ball('emit', (s * 0.056, 1.612, 0.092), (0.016, 0.016, 0.008), STEEL, 'head', 14, 8)
        # the low-pressure hose runs from the regulator over the left shoulder
        tube('lp', curve([(0.03, 1.60, 0.13), (0.09, 1.52, 0.15), (0.14, 1.47, 0.08), (0.13, 1.45, -0.06), (0.07, 1.38, -0.16)], 30), 0.011, RUBBER, 'hip', 10)
        for s in (-1, 1): strap('hs', [(s * 0.075, 1.70, 0.07), (s * 0.1, 1.71, 0.0), (s * 0.07, 1.70, -0.08)], 0.02, 0.004, RUBBER, 'head')
    # ---- helmet: a traditional one, long at the back
    HC = [1, 1, 1, 0, 0, 0.35, 0]
    dome = ball('dome', (0, 1.735, -0.008), (0.118, 0.108, 0.138), HC, 'head', 40, 24, slot=1)
    push(dome, lambda p, n: V3(0, (1.735 - p.y) * 0.9, 0) if p.y < 1.735 else V3(0, 0, 0))
    for k in range(8):
        a = math.pi * k / 4 + math.pi / 8
        pts = [(0.118 * math.cos(a) * math.sin(b), 1.735 + 0.108 * math.cos(b), -0.008 + 0.138 * math.sin(a) * math.sin(b)) for b in [0.12 + 1.4 * i / 12 for i in range(13)]]
        tube('rib', pts, 0.0065, HC, 'head', 8, slot=1)
    tube('comb', [(0, 1.735 + 0.108 * math.cos(b) + 0.004, -0.008 + 0.138 * math.sin(b)) for b in [-1.5 + 3.0 * i / 24 for i in range(25)]], 0.009, HC, 'head', 8, slot=1)
    # brim: narrow at the front, wide and dipping behind
    bm = bmesh.new(); rows = []
    for i in range(64):
        a = 2 * math.pi * i / 64
        back = max(0.0, -math.sin(a))
        ext = 0.03 + 0.012 * abs(math.cos(a)) + 0.105 * back ** 1.6
        row = []
        for j in range(5):
            f = j / 4
            rx = 0.116 + ext * f; rz = 0.136 + ext * f
            row.append(bm.verts.new((rx * math.cos(a), 1.737 - 0.02 * f * f - 0.045 * back ** 2 * f, -0.008 + rz * math.sin(a))))
        rows.append(row)
    for i in range(64):
        a, b = rows[i], rows[(i + 1) % 64]
        for j in range(4): bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    brim = obj('brim', bm, HC, 'head', 1)
    mod(brim, 'SOLIDIFY', thickness=0.009, offset=0.0)
    mod(brim, 'BEVEL', width=0.003, segments=2, limit_method='ANGLE')
    # the front piece: a leather shield with the company number
    SH = Matrix.Translation((0, 1.786, 0.126)) @ Matrix.Rotation(-0.36, 4, 'X')
    DARKL = [0.07, 0.04, 0.025, 0, 6, 0.6, 0]
    box('shield', (0, 0, 0), (0.078, 0.092, 0.009), DARKL, 'head', 0.004).data.transform(SH)
    box('shtop', (0, 0.052, 0), (0.05, 0.03, 0.009), DARKL, 'head', 0.004).data.transform(SH)
    box('shband', (0, -0.034, 0.002), (0.07, 0.014, 0.006), [0.75, 0.7, 0.5, 0, 0, 0.4, 0], 'head', 0.002).data.transform(SH)
    lettering('num', '4', (0, 0.012, 0.0052), 0.034, 0.05, 0.4, [0.92, 0.88, 0.62, 0, 0, 0.4, 0], DARKL, 'head', 1, SH)
    # ear flaps hang from the liner over the hood
    bm = bmesh.new(); rows = []
    for i in range(33):
        a = math.pi * (1.02 + 0.96 * i / 32)
        row = []
        for j in range(5):
            f = j / 4
            row.append(bm.verts.new(((0.108 + 0.004 * f) * math.cos(a), 1.725 - 0.105 * f, -0.006 + (0.122 + 0.006 * f) * math.sin(a))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(4): bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    mod(obj('flaps', bm, [0.05, 0.05, 0.055, 0, 6, 0.95, 0], 'head'), 'SOLIDIFY', thickness=0.006, offset=1.0)
    for s in (-1, 1): strap('chin', [(s * 0.105, 1.715, 0.03), (s * 0.103, 1.64, 0.05), (s * 0.085, 1.585, 0.075)], 0.018, 0.004, WEB, 'head', 10)
    # a wedge and a strip of trim round the crown, as every working helmet has
    for k in range(4):
        a = math.pi / 2 * k + math.pi / 4
        box('tet', (0.112 * math.cos(a), 1.752, -0.008 + 0.131 * math.sin(a)), (0.03, 0.022, 0.004), LIME, 'head', 0.001, rot=Matrix.Rotation(math.pi / 2 - a, 4, 'Y'))
    tube('lamp', [(0.118, 1.72, 0.03), (0.122, 1.72, 0.11)], [0.016, 0.019], BLACK, 'head', 14)
    ball('lampl', (0.122, 1.72, 0.112), (0.016, 0.016, 0.005), [1.0, 0.95, 0.8, 0, 0, 0.2, 0], 'head', 14, 8)
    # ---- breathing set
    box('plate', (0, 1.22, -0.168), (0.25, 0.44, 0.03), BLACK, 'hip', 0.012)
    CYL = [1, 1, 1, 0, 0, 0.4, 0.5]
    tube('cyl', [(0, 1.0 + 0.5 * i / 20, -0.252) for i in range(21)], [0.074 * math.sqrt(max(0.02, 1 - (abs(i - 10) / 10.0) ** 6)) for i in range(21)], CYL, 'hip', 32, slot=3)
    tube('valve', [(0, 0.955, -0.252), (0, 1.0, -0.252)], [0.02, 0.026], STEEL, 'hip', 16)
    tube('wheel', [(0.0, 0.965, -0.252), (0.06, 0.965, -0.252)], [0.012, 0.03], BLACK, 'hip', 12)
    for y in (1.12, 1.38): tube('band', [(0, y - 0.012, -0.252), (0, y + 0.012, -0.252)], [0.077, 0.077], STEEL, 'hip', 32, cap=False)
    for s in (-1, 1):
        strap('sst', [(s * 0.09, 1.40, -0.15), (s * 0.115, 1.475, -0.07), (s * 0.125, 1.485, 0.02), (s * 0.125, 1.40, 0.125), (s * 0.13, 1.25, 0.168), (s * 0.15, 1.07, 0.16)], 0.045, 0.007, WEB, 'hip', 40)
        box('buck', (s * 0.128, 1.33, 0.166), (0.05, 0.03, 0.012), STEEL, 'hip', 0.003)
    ring('belt', 1.045, CO, 0.007, 0.05, WEB, 'hip', 56)
    box('bbuck', (0, 1.045, 0.165), (0.07, 0.055, 0.016), STEEL, 'hip', 0.004)
    strap('cst', [(-0.125, 1.30, 0.166), (0, 1.30, 0.172), (0.125, 1.30, 0.166)], 0.025, 0.005, WEB, 'hip', 10)
    # the gauge hangs on the right strap where you can look down at it
    tube('gh', curve([(-0.08, 1.02, -0.16), (-0.2, 1.05, -0.05), (-0.17, 1.18, 0.12), (-0.135, 1.24, 0.172)], 24), 0.007, RUBBER, 'hip', 8)
    tube('gauge', [(-0.135, 1.24, 0.172), (-0.135, 1.243, 0.19)], [0.024, 0.024], BLACK, 'hip', 18)
    ball('gface', (-0.135, 1.243, 0.191), (0.019, 0.019, 0.003), [0.85, 0.9, 0.8, 0, 0, 0.25, 0], 'hip', 16, 6)


# ----------------------------------------------------------------- pictures
def picture(name):
    """Three views of what was just built, so it can be looked at before it is used."""
    mat = bpy.data.materials.new('pv'); mat.use_nodes = True
    nt = mat.node_tree; b = nt.nodes['Principled BSDF']
    a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'col'
    nt.links.new(a.outputs['Color'], b.inputs['Base Color'])
    r = nt.nodes.new('ShaderNodeAttribute'); r.attribute_name = 'rm'
    sp = nt.nodes.new('ShaderNodeSeparateColor')
    nt.links.new(r.outputs['Color'], sp.inputs['Color'])
    nt.links.new(sp.outputs['Red'], b.inputs['Roughness']); nt.links.new(sp.outputs['Green'], b.inputs['Metallic'])
    tint = {0: (1, 1, 1), 1: (0.62, 0.05, 0.03), 2: (0.62, 0.47, 0.24), 3: (0.75, 0.62, 0.12), 4: (0.2, 0.12, 0.07)}
    tint.update(PREVIEW)
    for o in [o for o in sc.objects if o.type == 'MESH']:
        me = o.data; L = o['look']; s = int(o['slot'])
        c = me.color_attributes.new('col', 'FLOAT_COLOR', 'POINT')
        q = me.color_attributes.new('rm', 'FLOAT_COLOR', 'POINT')
        fn = PAINT.get(o.name)
        for i, v in enumerate(me.vertices):
            lk, sl = (fn[i] if fn else None) or (L, s)
            t = tint.get(sl, (1, 1, 1))
            c.data[i].color = (lk[0] * t[0], lk[1] * t[1], lk[2] * t[2], 1)
            q.data[i].color = (lk[5], lk[6], 0, 1)
        me.materials.clear(); me.materials.append(mat)
        act(o)
        if o.get('soft'): bpy.ops.object.shade_smooth()
        else: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    sc.world.use_nodes = True
    sc.world.node_tree.nodes['Background'].inputs[0].default_value = (0.11, 0.115, 0.12, 1)
    sc.world.node_tree.nodes['Background'].inputs[1].default_value = 0.9
    def aim(o, at, frm):
        z = (Vector(frm) - Vector(at)).normalized(); x = V3(0, 1, 0).cross(z).normalized(); y = z.cross(x)
        o.matrix_world = Matrix((x, y, z)).transposed().to_4x4(); o.location = frm
    for i, (p, e) in enumerate((((3, 4.0, 3.5), 5.0), ((-3.5, 2.0, 1.0), 2.0), ((0, 2.2, -4), 2.5))):
        l = bpy.data.objects.new('l%d' % i, bpy.data.lights.new('l%d' % i, 'SUN')); sc.collection.objects.link(l)
        l.data.energy = e; l.data.angle = 0.3; aim(l, (0, 1.0, 0), p); l['skip'] = 1
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'
    sc.render.resolution_x = 560; sc.render.resolution_y = 1000
    for tag, frm, at, scale in (('front', (1.6, 1.25, 4.0), (0, 0.95, 0), 2.0), ('back', (-1.8, 1.3, -4.0), (0, 0.95, 0), 2.0), ('face', (0.5, 1.72, 2.0), (0, 1.67, 0), 0.52), ('side', (4.0, 1.1, 0.3), (0, 0.95, 0), 2.0)):
        cam.data.ortho_scale = scale; aim(cam, at, frm)
        sc.render.filepath = os.path.join(LOOK, '%s_%s.png' % (name, tag))
        bpy.ops.render.render(write_still=True)
    for o in [o for o in sc.objects if o.type != 'MESH']: bpy.data.objects.remove(o, do_unlink=True)


PREVIEW = {}


# ------------------------------------------------------------------- writing
def save(name, limit=None):
    objs = [o for o in sc.objects if o.type == 'MESH']
    total = sum(len(o.data.polygons) for o in objs)
    for o in objs:
        me = o.data
        if limit and total > limit and len(me.polygons) > 3000 and not o.get('paint'):
            mod(o, 'DECIMATE', ratio=max(0.15, limit / total)); me = o.data
        act(o)
        if o.get('soft'): bpy.ops.object.shade_smooth()
        else: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
        for n in ('col', 'rm'):
            if n in me.color_attributes: me.color_attributes.remove(me.color_attributes[n])
        a = me.color_attributes.new('ao', 'FLOAT_COLOR', 'POINT'); me.color_attributes.active_color = a
        me.materials.clear(); me.materials.append(bpy.data.materials.get('ao') or bpy.data.materials.new('ao'))
    sc.world.light_settings.distance = 0.25
    sc.cycles.samples = 48
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        act(o); bpy.ops.object.bake(type='AO', target='VERTEX_COLORS')
    V = []; I = []; base = 0
    bone = {n: i for i, n in enumerate(ORDER)}
    for o in objs:
        me = o.data; me.calc_loop_triangles(); L = o['look']; rig = o['rig']; slot = float(o['slot'])
        col = me.color_attributes['ao'].data; fn = PAINT.get(o.name); seen = {}
        for t in me.loop_triangles:
            for vi, nn in zip(t.vertices, t.split_normals):
                key = (vi, round(nn[0], 2), round(nn[1], 2), round(nn[2], 2))
                if key not in seen:
                    p = o.matrix_world @ me.vertices[vi].co
                    lk, sl = (fn[vi] if fn else None) or (L, slot)
                    k = 0.3 + 0.7 * min(col[vi].color[0], 1.0)
                    w = sorted(weigh(p, rig).items(), key=lambda q: -q[1])[:4]
                    tot = sum(q[1] for q in w) or 1.0
                    bi = [float(bone[q[0]]) for q in w] + [0.0] * (4 - len(w))
                    bw = [q[1] / tot for q in w] + [0.0] * (4 - len(w))
                    V.append((p.x, p.y, p.z, nn[0], nn[1], nn[2], lk[0] * k, lk[1] * k, lk[2] * k, float(sl), lk[6], lk[4], lk[5], *bi, *bw))
                    seen[key] = base; base += 1
                I.append(seen[key])
    I = np.array(I, np.int32).reshape(-1, 3)[:, ::-1].reshape(-1)       # the engine winds the other way
    V = np.array(V, np.float32); nv = len(V)
    one = np.ones((nv, 1), np.float32); zero = np.zeros((nv, 1), np.float32)
    # one block per vertex stream, in the shapes the engine takes them
    blob = b''.join([
        V[:, 0:3].tobytes(), V[:, 3:6].tobytes(),
        np.hstack([V[:, 6:9], one]).tobytes(),                        # colour
        np.hstack([V[:, 10:11], zero]).tobytes(),                     # metal, glow
        V[:, 11:13].tobytes(),                                        # pattern, roughness
        np.hstack([V[:, 0:3], V[:, 9:10]]).astype(np.float32).tobytes(),   # where it was at rest, and its tint slot
        V[:, 13:17].astype(np.int32).tobytes(), V[:, 17:21].tobytes(), I.tobytes()])
    import zlib
    z = zlib.compress(blob, 9)
    with open(os.path.join(OUT, name + '.skin3'), 'wb') as f:
        f.write(struct.pack('<iii', nv, len(I), len(ORDER)))
        for n in ORDER:
            par, p = J[n]
            f.write(struct.pack('<i3f', bone[par] if par else -1, p.x, p.y, p.z))
        f.write(struct.pack('<ii', len(blob), len(z)))
        f.write(z)
    print('PERSON', name, 'verts', nv, 'tris', len(I) // 3, 'bytes', len(z))


def make(name, fn, limit=None, preview=None):
    if ONLY and name not in ONLY: return
    wipe(); PAINT.clear(); PREVIEW.clear(); PREVIEW.update(preview or {})
    fn()
    for o in sc.objects:
        if o.type == 'MESH': o.data.calc_loop_triangles()
    big = sorted(((len(o.data.loop_triangles), o.name) for o in sc.objects if o.type == 'MESH'), reverse=True)
    print('BUILT', name, 'objects', len(sc.objects), 'tris', sum(b[0] for b in big), big[:7])
    if LOOK:
        picture(name)
    else:
        save(name, limit)


make('firefighter', firefighter, 140000)

# -------------------------------------------------------------------- people
SKIN = [1, 1, 1, 0, 0, 0.55, 0]
HAIR = [1, 1, 1, 0, 0, 0.75, 0]
CLOTH = [1, 1, 1, 0, 6, 0.92, 0]


def head(sex='m', age='adult', hair='short', eyes='closed', big=1.0, beard=False):
    """A head, sculpted as one skin: rings from under the chin to the crown, with the
    face pressed into the front of it. Skin is slot 3; hair, brows and beard slot 4."""
    f = sex == 'f'; old = age == 'old'; kid = age == 'child'
    Y0 = 1.535; ROWS = 118; COLS = 150; TOP = 0.2355
    jaw = 1.07 if not (f or kid) else (0.95 if f else 1.0)
    ST = [(0.000, 0.017, 0.064, 0.030), (0.006, 0.033 * jaw, 0.079, 0.004), (0.020, 0.047 * jaw, 0.087, -0.028), (0.040, 0.058 * jaw, 0.0895, -0.058),
          (0.065, 0.0665, 0.0895, -0.084), (0.090, 0.0725, 0.088, -0.100), (0.115, 0.075, 0.087, -0.108), (0.140, 0.076, 0.089, -0.110)]
    if old: ST[2] = (0.020, 0.052 * jaw, 0.086, -0.028); ST[3] = (0.040, 0.061 * jaw, 0.089, -0.058)
    if kid: ST[3] = (0.040, 0.062, 0.0885, -0.058); ST[4] = (0.065, 0.070, 0.089, -0.084)
    cw = curve([(a[1], a[2], a[3]) for a in ST], 70)
    def shape(y):
        """half width, front and back of the skull at a height above the chin"""
        if y >= 0.14:
            u = min((y - 0.14) / (TOP - 0.14), 0.9995); k = math.sqrt(1 - u * u)
            return 0.076 * k ** 0.92, -0.012 + 0.101 * k ** 0.85, -0.012 - 0.098 * k
        # stations are not evenly spaced: find the piece
        for a, b in zip(range(len(ST) - 1), range(1, len(ST))):
            if ST[a][0] <= y <= ST[b][0]:
                u = (a + (y - ST[a][0]) / (ST[b][0] - ST[a][0])) / (len(ST) - 1) * 70
                k = min(int(u), 69); q = cw[k].lerp(cw[k + 1], u - k)
                return q.x, q.y, q.z
        return ST[0][1:]
    N = 2.45
    def base_z(x, y):
        W, fr, bk = shape(y); zc = (fr + bk) / 2; d = (fr - bk) / 2
        c = min(abs(x) / W, 1.0) ** (N / 2)
        return zc + d * max(0.0, 1 - c * c) ** (1 / N)
    fy = 0.9 if kid else 1.0
    eyeY = 0.118 * fy; eyeX = 0.031 if not kid else 0.0295; browY = eyeY + (0.019 if not f else 0.021)
    tipY = 0.078 * fy; topY = eyeY + 0.006; mouthY = 0.047 * fy
    NO = 0.016 if kid else (0.021 if f else (0.029 if old else 0.026))
    mw = 0.019 if kid else (0.0225 if f else 0.0245)
    LIP = 0.0045 if f else (0.0038 if kid else 0.0032)
    g2 = lambda dx, dy, sx, sy: math.exp(-(dx * dx) / (sx * sx) - (dy * dy) / (sy * sy))
    def hairline(phi):
        K = [(0, .192), (0.5, .190), (0.95, .170), (1.25, .152), (1.42, .114 if not (f or kid) else .128), (1.62, .136), (2.0, .100), (2.6, .050), (3.1416, .042)]
        if hair == 'thin': K = [(0, .23), (0.5, .23), (0.95, .20), (1.25, .16), (1.42, .125), (1.62, .136), (2.0, .100), (2.6, .050), (3.1416, .042)]
        a = abs(phi)
        for (a0, h0), (a1, h1) in zip(K, K[1:]):
            if a <= a1:
                t = (a - a0) / (a1 - a0); t = t * t * (3 - 2 * t)
                return h0 + (h1 - h0) * t
        return K[-1][1]
    HT = {'short': 0.010, 'thin': 0.005, 'long': 0.017, 'bob': 0.019, 'bun': 0.012, 'bald': 0.0}[hair] * (1.15 if kid else 1.0)
    hang = hair in ('long', 'bob')
    W12, F12, B12 = shape(0.125)
    def face(x, y):
        """how far the face stands out from the skull at a point on the front"""
        ax = abs(x); d = 0.0
        d -= (0.0115 if eyes != 'closed' else 0.0098) * g2(ax - eyeX, y - eyeY, 0.0175, 0.012)
        d += (0.0026 if (f or kid) else 0.0046) * math.exp(-((y - browY) / 0.0075) ** 2) * ss(0.06, 0.04, ax)
        t = (topY - y) / (topY - tipY)
        h = NO * (0.2 + 0.8 * max(0.0, min(t, 1.0)) ** 1.35)
        if t < 0: h *= math.exp(-(t / 0.3) ** 2)
        if t > 1: h *= math.exp(-((t - 1) / 0.3) ** 2)
        sg = 0.0058 + 0.0042 * max(0.0, min(t, 1.0)) ** 1.5
        d += h * math.exp(-(x / sg) ** 2)
        d += 0.3 * NO * g2(ax - 0.0118, y - (tipY + 0.0015), 0.0058, 0.006) + 0.14 * NO * g2(x, y - tipY, 0.0085, 0.0075)
        d -= 0.003 * g2(ax - 0.0072, y - (tipY - 0.0085), 0.003, 0.0022)                    # nostrils
        d += 0.0034 * g2(ax - 0.045, y - 0.086 * fy, 0.02, 0.015)                           # cheekbones
        d += 0.0036 * g2(x, y - mouthY, 0.03, 0.022)                                        # the mouth sits on a rise
        m = ss(mw, mw * 0.5, ax)
        d += LIP * math.exp(-((y - (mouthY + 0.0052 - 0.0012 * (1 - m))) / 0.0040) ** 2) * m
        d += LIP * 1.15 * math.exp(-((y - (mouthY - 0.0058)) / 0.0048) ** 2) * ss(mw * 0.9, mw * 0.4, ax)
        d -= 0.0034 * math.exp(-((y - mouthY - 0.0012 * (ax / mw) ** 2) / 0.0015) ** 2) * ss(mw * 1.08, mw * 0.85, ax)
        d -= 0.0018 * g2(ax - mw, y - mouthY, 0.004, 0.004)
        d -= 0.0012 * g2(x, y - (mouthY + 0.0135), 0.0032, 0.0055)                          # philtrum
        d -= 0.003 * g2(x, y - (mouthY - 0.0175), 0.018, 0.005)
        d += (0.0032 if (f or kid) else 0.0048) * g2(x, y - 0.012, 0.018, 0.0105)           # chin
        d -= 0.002 * g2(ax - 0.062, y - (eyeY + 0.02), 0.014, 0.025)                        # temples
        # the fold from the nose to the corner of the mouth
        ax0, ay0, ax1, ay1 = 0.0165, tipY - 0.002, mw + 0.006, mouthY - 0.004
        u = max(0.0, min(1.0, ((ax - ax0) * (ax1 - ax0) + (y - ay0) * (ay1 - ay0)) / ((ax1 - ax0) ** 2 + (ay1 - ay0) ** 2)))
        dist = math.hypot(ax - ax0 - (ax1 - ax0) * u, y - ay0 - (ay1 - ay0) * u)
        d -= (0.0032 if old else (0.0006 if kid else 0.0013)) * math.exp(-(dist / 0.0034) ** 2)
        if eyes == 'closed':
            d += 0.0062 * g2(ax - eyeX, y - eyeY, 0.0125, 0.0066)
            d -= 0.0011 * math.exp(-((y - (eyeY - 0.0042 + 0.0025 * ((ax - eyeX) / 0.013) ** 2)) / 0.0011) ** 2) * ss(0.0145, 0.0105, abs(ax - eyeX))
        if old:
            d += 0.0022 * g2(ax - eyeX, y - (eyeY - 0.0145), 0.012, 0.0042)                 # bags
            d -= 0.0032 * g2(ax - 0.044, y - 0.058, 0.014, 0.02)                            # hollow cheeks
            if browY + 0.012 < y < browY + 0.05: d -= 0.0009 * max(0.0, math.sin(y * 620 + 1.3 * math.sin(x * 60))) ** 3 * ss(0.055, 0.035, ax)
            d -= 0.0009 * max(0.0, math.sin((ax - eyeX - 0.016) * 900)) ** 3 * g2(ax - eyeX - 0.022, y - eyeY, 0.008, 0.008)   # crow's feet
        return d
    bm = bmesh.new(); rows = []; looks = []
    SK = (SKIN, 3); HR = (HAIR, 4)
    LIPC = ([0.86, 0.56, 0.56, 0, 0, 0.42, 0] if not f else [0.84, 0.46, 0.48, 0, 0, 0.38, 0], 3)
    LASH = ([0.5, 0.42, 0.4, 0, 0, 0.6, 0], 3)
    for j in range(ROWS + 1):
        v = j / ROWS
        y = TOP * (v if j < ROWS else 0.9994)
        W, fr, bk = shape(y); zc = (fr + bk) / 2; dz = (fr - bk) / 2
        row = []
        for i in range(COLS):
            phi = math.pi * (2 * i / COLS - 1)
            phi = phi - 0.33 * math.sin(phi)                    # more skin where the face is
            c = math.sin(phi); sn = math.cos(phi)               # phi 0 is the front
            x = W * math.copysign(abs(c) ** (2 / N), c); z = zc + dz * math.copysign(abs(sn) ** (2 / N), sn)
            front = ss(0.0, 0.4, sn)
            lk = None
            if front > 0:
                z += face(x, y) * front
                ax = abs(x)
                if abs(y - (mouthY + 0.0002)) < 0.0098 - 0.0058 * (ax / mw) ** 2 and ax < mw and front > 0.9: lk = LIPC
                if eyes == 'closed' and abs(y - (eyeY - 0.0042 + 0.0025 * ((ax - eyeX) / 0.013) ** 2)) < 0.0014 and abs(ax - eyeX) < 0.0135: lk = LASH
                if beard and y < mouthY + 0.02 + 0.04 * ss(0.03, 0.07, ax) and not (lk is LIPC):
                    if y < mouthY - 0.012 or ax > mw + 0.004 or y > mouthY + 0.008:
                        lk = HR; z += 0.002 + 0.0012 * noise.noise(Vector((x * 300, y * 90, 3)))
            if beard and sn <= 0.4 and y < 0.075 and sn > -0.25 and lk is None:
                lk = HR
            p = V3(x, y, z)
            if HT > 0:
                hl = hairline(phi) + 0.004 * noise.noise(Vector((phi * 9, 0.3, 4.0)))
                k = ss(0.0, 0.016, y - hl)
                if hair == 'thin': k *= ss(0.0, 0.02, (0.192 - 0.04 * sn) - y)
                if k > 0:
                    out = V3(x, max(0.0, y - 0.14) * 0.8, p.z - zc).normalized()
                    tw = ss(0.165, 0.215, y)
                    st = (noise.noise(Vector((phi * 13, y * 16, 1.7))) + 0.45 * noise.noise(Vector((phi * 41, y * 26, 5.1)))) * (1 - tw)
                    st += (noise.noise(Vector((x * 95 + z * 18, z * 9, 2.3))) + 0.45 * noise.noise(Vector((x * 260 + z * 40, z * 14, 6.1)))) * tw
                    p += out * k * (0.004 if hang else HT) * (1.0 + 0.42 * st)
                    if k > 0.35: lk = HR
            row.append(bm.verts.new((p.x, Y0 + p.y, p.z))); looks.append(lk)
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(COLS): bm.faces.new((a[i], a[(i + 1) % COLS], b[(i + 1) % COLS], b[i]))
    cb = bm.verts.new((0, Y0, 0.02)); looks.append(None)
    for i in range(COLS): bm.faces.new((rows[0][(i + 1) % COLS], rows[0][i], cb))
    bm.faces.new(rows[-1][::-1])
    h = obj('head', bm, SKIN, 'head', 3)
    h['paint'] = 1; h['soft'] = 1; PAINT[h.name] = looks
    for s in (-1, 1):
        pts = []
        for k in range(13):
            ax = 0.0115 + 0.041 * k / 12
            by = browY + 0.0028 - 0.0032 * ((ax - 0.028) / 0.022) ** 2
            W_, fr_, bk_ = shape(by)
            pts.append((s * ax, Y0 + by, base_z(ax, by) + face(ax, by) * ss(0.0, 0.4, math.sqrt(max(0.0, 1 - (ax / W_) ** 2))) + 0.0002))
        r0 = 0.0021 if f else 0.0034
        tube('brow', pts, [(0.0013, r0 * (0.75 + 0.25 * math.sin(math.pi * min(1, k / 5))) * (1.0 - 0.6 * max(0, k - 6) / 6)) for k in range(13)], HAIR, 'head', 8, slot=4)
    # ---- ears
    We = shape(0.107)[0]
    for s in (-1, 1):
        c = V3(s * (We + 0.0025), Y0 + 0.107, -0.016)
        R = Matrix.Translation(c) @ Matrix.Rotation(-0.26, 4, 'X') @ Matrix.Rotation(s * 0.38, 4, 'Y')
        parts = [tube('eh', [(0, 0.0285 * math.sin(a), 0.0145 * math.cos(a)) for a in [-1.0 + 4.6 * k / 26 for k in range(27)]], [0.0034 - 0.0006 * abs(k - 13) / 13 for k in range(27)], SKIN, 'head', 8),
                 ball('ep', (-s * 0.0022, 0.002, 0.001), (0.0026, 0.0255, 0.012), SKIN, 'head', 14, 10),
                 ball('el', (0, -0.024, 0.004), (0.0034, 0.0095, 0.0068), SKIN, 'head', 12, 8),
                 ball('et', (0, 0.0, 0.0125), (0.003, 0.006, 0.0045), SKIN, 'head', 10, 8)]
        e = remesh(join(parts), 0.0016, 3)
        mod(e, 'DECIMATE', ratio=0.25)
        e.data.transform(R)
        e['look'] = SKIN; e['rig'] = 'head'; e['slot'] = 3; e['soft'] = 1
    # ---- neck
    nr = 0.041 if kid else (0.045 if f else 0.053)
    tube('neck', [(0, 1.44, -0.03), (0, 1.50, -0.024), (0, Y0 + 0.03, -0.016), (0, Y0 + 0.075, -0.012)], [(nr * 1.12, nr * 1.1), (nr, nr * 1.02), (nr, nr * 1.05), (nr * 1.05, nr * 1.1)], SKIN, 'head', 28, slot=3)
    if not (f or kid): ball('adam', (0, Y0 - 0.022, -0.02 + nr * 0.95), (0.011, 0.014, 0.01), SKIN, 'head', 12, 8, slot=3)
    # ---- open eyes
    if eyes != 'closed':
        ez = base_z(eyeX, eyeY) + face(eyeX, eyeY) + 0.0035 - 0.0115
        for s in (-1, 1):
            ball('eye', (s * eyeX, Y0 + eyeY, ez), (0.0118, 0.0118, 0.0118), [0.9, 0.9, 0.87, 0, 0, 0.2, 0], 'head', 20, 14)
            ball('iris', (s * eyeX, Y0 + eyeY, ez + 0.0106), (0.0058, 0.0058, 0.002), [0.2, 0.13, 0.08, 0, 0, 0.2, 0], 'head', 14, 6)
            ball('pup', (s * eyeX, Y0 + eyeY, ez + 0.0118), (0.0027, 0.0027, 0.0012), [0.01, 0.01, 0.01, 0, 0, 0.2, 0], 'head', 10, 6)
            for up, dy in ((1, 0.0052), (-1, -0.0048)):
                tube('lid', [(s * eyeX + 0.0128 * math.cos(a), Y0 + eyeY + dy * math.sin(a) ** 0.8, ez + 0.0118 * math.sqrt(max(0.08, 1 - math.cos(a) ** 2 * 0.9 - (dy / 0.0118) ** 2 * math.sin(a) ** 2)) + 0.0008) for a in [0.12 + (math.pi - 0.24) * k / 12 for k in range(13)]], 0.0017, SKIN, 'head', 6, slot=3)
    # ---- long hair: a shell over the skull, parted in the middle, hanging straight below the ears
    if hang:
        RN, CN = 46, 66
        bm = bmesh.new(); grid = []
        for jj in range(RN + 1):
            v = jj / RN
            row = []
            for ii in range(CN + 1):
                u = ii / CN
                side = abs(2 * u - 1)                          # 1 at the parting, 0 at the back of the head
                yb = -0.012 if hair == 'bob' else (-0.05 + (-0.15) * ss(0.42, 0.12, side))
                y = yb + (TOP * 0.997 - yb) * v
                a = 1.02 * ss(0.205, 0.12, y) + 0.012
                phi = a + u * (2 * math.pi - 2 * a)
                c = math.sin(phi); sn = math.cos(phi)
                yy = max(y, 0.125)
                W, fr, bk = shape(yy); zc = (fr + bk) / 2; dz = (fr - bk) / 2
                x = W * math.copysign(abs(c) ** (2 / N), c); z = zc + dz * math.copysign(abs(sn) ** (2 / N), sn)
                out = V3(x, max(0.0, yy - 0.14) * 0.8, z - zc)
                out = out.normalized() if out.length > 1e-6 else V3(0, 1, 0)
                tw = ss(0.165, 0.215, y)
                st = (noise.noise(Vector((phi * 13, y * 7, 1.7))) + 0.45 * noise.noise(Vector((phi * 41, y * 11, 5.1)))) * (1 - tw)
                st += (noise.noise(Vector((x * 95 + z * 18, z * 9, 2.3))) + 0.45 * noise.noise(Vector((x * 260 + z * 40, z * 14, 6.1)))) * tw
                pp = V3(x, y, z) + out * (HT * (1.0 + 0.3 * st) + 0.006 * ss(0.125, 0.0, y))
                if y < 0.125:
                    k = (0.125 - y)
                    pp.x *= 1.0 - (0.5 if hair == 'bob' else 0.35) * k * ss(0.0, 0.12, k) / 0.3      # turns under at the ends
                    if hair == 'long' and y < 0.0: pp.z -= (-y) * 0.42 * ss(0.5, 0.2, side); pp.x *= 1.0 + y * 0.9
                row.append(bm.verts.new((pp.x, Y0 + pp.y, pp.z)))
            grid.append(row)
        for a_, b_ in zip(grid, grid[1:]):
            for ii in range(CN): bm.faces.new((a_[ii], a_[ii + 1], b_[ii + 1], b_[ii]))
        o = obj('hairshell', bm, HAIR, 'head', 4)
        mod(o, 'SOLIDIFY', thickness=0.007, offset=0.0)
        o['soft'] = 1
    if hair == 'bun':
        b = ball('bn', (0, Y0 + 0.165, -0.118), (0.04, 0.04, 0.036), HAIR, 'head', 28, 20, slot=4)
        push(b, lambda p, n: n * 0.004 * noise.noise(Vector((math.atan2(p.x, p.y - Y0 - 0.165) * 6, p.z * 60, 1.0))))
    if big != 1.0:
        m = Matrix.Translation((0, 1.50, 0)) @ Matrix.Scale(big, 4) @ Matrix.Translation((0, -1.50, 0))
        for o in [o for o in sc.objects if o.type == 'MESH' and o['rig'] == 'head']: o.data.transform(m)


def person(sex='m', age='adult', outfit='pyjamas', hair='short', eyes='closed', girth=1.0, beard=False):
    """Somebody who lives in the house. Slot 1 the top, 2 the bottoms, 3 skin, 4 hair."""
    global J
    f = sex == 'f'; kid = age == 'child'; old = age == 'old'
    J = skeleton(0.178 if f else 0.192, 0.026)
    g = girth * (0.86 if kid else 1.0)
    head(sex, age, hair, eyes, 1.22 if kid else 1.0, beard)
    sh = 0.93 if f else 1.0                                    # shoulders
    hp = 1.06 if f else 1.0                                    # hips
    wa = 0.88 if f else (1.08 if old else 1.0)                 # waist
    loose = {'pyjamas': 0.02, 'tee': 0.01, 'work': 0.022, 'cardigan': 0.024, 'medic': 0.014}[outfit]
    TO = [(0.80, 0.10 * g, 0.088 * g, 0.0), (0.90, 0.184 * g * hp, 0.112 * g, -0.006), (1.06, 0.146 * g * wa, 0.098 * g * wa, 0.004 if not old else 0.016),
          (1.22, 0.152 * g, 0.106 * g, 0.006), (1.34, 0.158 * g * sh, 0.108 * g, 0.004), (1.405, 0.16 * g * sh, 0.09 * g, -0.006), (1.455, 0.108, 0.07, -0.014), (1.49, 0.062, 0.058, -0.02)]
    top = [(a[0], a[1] + loose, a[2] + loose, a[3]) for a in TO]
    top[-1] = (1.492, 0.062, 0.06, -0.02); top[-2] = (1.458, 0.118 + loose * 0.5, 0.074 + loose * 0.5, -0.014)
    TOPST[:] = top
    lo_y = 0.86 if outfit != 'cardigan' else 0.80
    top[0] = (lo_y, top[1][1] + 0.004, top[1][2] + 0.004, top[1][3])
    bust = (0.026 if outfit != 'tee' else 0.03) if (f and not kid) else 0.0
    tb = (1.275 - lo_y) / (1.492 - lo_y)
    def wob(t, a):
        q = fold(t, a, 0.006 + loose * 0.25, 8.0, 1.0) * (0.4 + 0.8 * math.exp(-((t - 0.3) / 0.14) ** 2)) * ss(1.0, 0.86, t)
        if bust: q += bust * math.exp(-((t - tb) / 0.075) ** 2) * (math.exp(-((a - math.pi / 2 - 0.5) / 0.33) ** 2) + math.exp(-((a - math.pi / 2 + 0.5) / 0.33) ** 2))
        return q
    garment = [loft('top', top, CLOTH, 'torso', 80, 56, wob, slot=1)]
    fz = lambda y: next((a[2] + (b[2] - a[2]) * (y - a[0]) / (b[0] - a[0]) + a[3] + (b[3] - a[3]) * (y - a[0]) / (b[0] - a[0]) for a, b in zip(top, top[1:]) if a[0] <= y <= b[0]), top[3][2])
    if outfit in ('pyjamas', 'cardigan', 'work', 'medic'):
        strap('plk', [(0, y, fz(y) + 0.003) for y in (lo_y + 0.005, 1.0, 1.15, 1.3, 1.44)], 0.03, 0.005, CLOTH, 'torso', 30, slot=1)
        for y in (0.95, 1.07, 1.19, 1.31, 1.42): ball('btn', (0, y, fz(y) + 0.0085), (0.007, 0.007, 0.003), [0.86, 0.84, 0.78, 0, 0, 0.4, 0], 'torso', 10, 6)
        for s in (-1, 1): strap('col', [(s * 0.01, 1.425, fz(1.425) + 0.004), (s * 0.05, 1.468, 0.05), (s * 0.068, 1.488, -0.02), (s * 0.002, 1.492, -0.082)], 0.042, 0.006, CLOTH, 'hip', 16, slot=2 if outfit == 'pyjamas' else 1)
    else:
        tube('nb', [(0, 1.478, -0.02), (0, 1.496, -0.02)], [(0.07, 0.066), (0.066, 0.062)], CLOTH, 'hip', 30, cap=False, slot=1)
    if outfit == 'medic':                                      # a high-visibility waistcoat with its bands
        vest = [(a[0], a[1] + 0.014, a[2] + 0.014, a[3]) for a in top[1:6]]
        loft('vest', vest, [0.8, 0.86, 0.12, 0, 6, 0.8, 0], 'torso', 30, 48, cap=False)
        for y in (1.0, 1.16): ring('vb', y, vest, 0.003, 0.05, SILVER, 'torso', 48)
        box('pch', (0.085, 1.31, vest[3][2] + 0.008), (0.07, 0.085, 0.022), [0.8, 0.86, 0.12, 0, 6, 0.8, 0], 'torso', 0.006)
        box('rad', (-0.09, 1.34, vest[3][2] + 0.012), (0.05, 0.095, 0.03), BLACK, 'hip', 0.006)
    # ---- arms
    short = outfit == 'tee'
    for s in (-1, 1):
        a0 = V3(s * (0.158 * g * sh + 0.012), 1.362, 0.0); el = V3(s * (0.158 * g * sh + 0.054), 1.10, 0.0); wr = V3(s * (0.158 * g * sh + 0.062), 0.862, 0.02)
        r0 = 0.047 * g; r1 = 0.039 * g; r2 = 0.03 * g
        end = 0.34 if short else 1.0
        P = curve([a0, a0 + V3(s * 0.006, -0.06, 0), el, wr], 60)
        n = int(60 * end)
        R = [r0 + (r1 - r0) * min(1, i / 33) + (r2 - r1) * max(0, (i - 33) / 27) + loose * (0.8 if not short else 0.6) for i in range(61)]
        # the sleeve is set into the shoulder, as a sleeve is: it turns there without dragging the body of the shirt with it
        tube('slv', P[:n + 1], R[:n + 1], CLOTH, 'arm', 30, lambda t, a, s=s: fold(t, a, 0.004 + loose * 0.3, 12.0, s * 3.0) * ss(0.1, 0.26, t), slot=1)
        garment.append(ball('shc', a0 + V3(-s * 0.012, -0.004, 0), (0.047 * g + loose * 0.8 + 0.003, 0.062, 0.047 * g + loose * 0.8 + 0.006), CLOTH, 'arm', 28, 18, slot=1))
        if outfit in ('pyjamas', 'cardigan', 'work') and not short:
            tube('cf', [P[n - 3], P[n]], [R[n] + 0.004, R[n] + 0.004], CLOTH, 'arm', 30, slot=2 if outfit == 'pyjamas' else 1)
        if short:
            Rs = [r0 + (r1 - r0) * min(1, i / 33) + (r2 - r1) * max(0, (i - 33) / 27) for i in range(61)]
            arm = tube('arm', P[n - 4:], Rs[n - 4:], SKIN, 'arm', 22, slot=3)
        glove(s, wr + V3(0, 0.0, 0), SKIN, 0.86 if not kid else 0.8, 3, True)
    gm = remesh(join(garment), 0.0065, 3)
    mod(gm, 'DECIMATE', ratio=0.42)
    gm['look'] = CLOTH; gm['rig'] = 'torso'; gm['slot'] = 1
    # ---- legs
    lo = loose * (1.0 if outfit != 'tee' else 0.7)
    for s in (-1, 1):
        x = s * 0.095
        LG = [(0.085, 0.036 * g + lo * 0.6, 0.04 * g + lo * 0.6, -0.006), (0.30, 0.05 * g + lo, 0.054 * g + lo, -0.012), (0.47, 0.052 * g + lo, 0.056 * g + lo, 0.004),
              (0.68, 0.072 * g + lo, 0.078 * g + lo, 0.0), (0.84, 0.084 * g * hp + lo, 0.088 * g + lo, -0.004), (0.9, 0.07 * g + lo * 0.5, 0.078 * g + lo * 0.5, -0.004)]
        loft('trl', LG, CLOTH, 'leg', 60, 30, lambda t, a, s=s: fold(t, a, 0.004 + lo * 0.35, 11.0, s * 2.0) * (0.5 + 0.8 * math.exp(-((t - 0.45) / 0.2) ** 2) + 0.7 * math.exp(-(t / 0.14) ** 2)), slot=2, x=x)
        if outfit == 'pyjamas':
            # bare feet
            ft = [tube('ft', curve([(x, 0.045, -0.06), (x, 0.045, 0.0), (x, 0.036, 0.08), (x, 0.022, 0.15)], 12), [(0.034 + 0.01 * math.sin(math.pi * i / 12), 0.04 - 0.022 * i / 12) for i in range(13)], SKIN, 'leg', 16),
                  tube('ak', [(x, 0.04, -0.03), (x, 0.12, -0.03)], [(0.03, 0.036), (0.032, 0.038)], SKIN, 'leg', 16)]
            for k in range(5): ft.append(ball('toe', (x + s * (0.026 - 0.0135 * k), 0.014, 0.158 - 0.006 * k - (0.004 if k else 0)), (0.0095 - 0.0008 * k, 0.009, 0.014), SKIN, 'leg', 10, 8))
            b = remesh(join(ft), 0.004, 3); mod(b, 'DECIMATE', ratio=0.35); b['look'] = SKIN; b['rig'] = 'leg'; b['slot'] = 3; b['soft'] = 1
        elif outfit == 'cardigan':
            sl = boot(s, [0.3, 0.16, 0.14, 0, 6, 0.9, 0], [0.12, 0.1, 0.08, 0, 0, 0.9, 0], False)
        elif outfit == 'tee':
            boot(s, [0.2, 0.22, 0.26, 0, 6, 0.8, 0], [0.7, 0.7, 0.68, 0, 0, 0.7, 0], False)
        else:
            boot(s, [0.05, 0.045, 0.04, 0, 0, 0.6, 0], [0.02, 0.02, 0.02, 0, 0, 0.9, 0])
    loft('seat', [(0.79, 0.11 * g, 0.066 * g, -0.004), (0.85, 0.162 * g * hp + lo * 0.4, 0.088 * g + lo * 0.5, -0.006), (0.94, 0.16 * g * hp + lo * 0.3, 0.096 * g + lo * 0.3, -0.006), (1.0, 0.14 * g * wa, 0.09 * g, 0.0)], CLOTH, 'leg', 20, 44, slot=2)
    if outfit == 'work':
        for s in (-1, 1): box('pk', (s * 0.1, 0.9, 0.12 * g), (0.1, 0.11, 0.018), CLOTH, 'torso', 0.006, slot=1)
        box('cp', (-0.085, 1.3, top[3][2] + 0.004), (0.085, 0.09, 0.014), CLOTH, 'torso', 0.005, slot=1)
        ring('wb', 1.02, top, 0.004, 0.045, [0.06, 0.05, 0.04, 0, 6, 0.8, 0], 'hip', 48)
    if outfit == 'cardigan':                                   # open front, shawl collar, two pockets
        for s in (-1, 1):
            strap('cd', [(s * 0.03, 0.815, fz(0.82) + 0.002), (s * 0.032, 1.1, fz(1.1) + 0.003), (s * 0.04, 1.34, fz(1.34) + 0.002), (s * 0.066, 1.47, 0.04)], 0.034, 0.007, [0.8, 0.8, 0.8, 0, 6, 0.92, 0], 'torso', 30, slot=1)
            box('cpk', (s * 0.105, 0.92, fz(0.92) - 0.012), (0.085, 0.085, 0.012), [0.9, 0.9, 0.9, 0, 6, 0.92, 0], 'torso', 0.005, slot=1, rot=Matrix.Rotation(s * 0.5, 4, 'Y'))


make('man', lambda: person('m', 'adult', 'pyjamas', 'short'), 120000, {1: (0.25, 0.32, 0.5), 2: (0.2, 0.24, 0.36), 3: (0.78, 0.56, 0.43), 4: (0.12, 0.08, 0.05)})
make('woman', lambda: person('f', 'adult', 'pyjamas', 'long'), 120000, {1: (0.55, 0.3, 0.4), 2: (0.3, 0.26, 0.34), 3: (0.72, 0.5, 0.38), 4: (0.25, 0.14, 0.07)})
make('oldman', lambda: person('m', 'old', 'cardigan', 'thin', girth=1.04), 120000, {1: (0.5, 0.5, 0.46), 2: (0.3, 0.2, 0.14), 3: (0.8, 0.6, 0.5), 4: (0.75, 0.75, 0.74)})
make('oldwoman', lambda: person('f', 'old', 'cardigan', 'bun', girth=1.02), 120000, {1: (0.6, 0.55, 0.62), 2: (0.36, 0.3, 0.42), 3: (0.8, 0.6, 0.5), 4: (0.8, 0.8, 0.8)})
make('boy', lambda: person('m', 'child', 'pyjamas', 'short'), 120000, {1: (0.2, 0.45, 0.6), 2: (0.14, 0.3, 0.45), 3: (0.78, 0.56, 0.43), 4: (0.3, 0.18, 0.08)})
make('girl', lambda: person('f', 'child', 'pyjamas', 'bob'), 120000, {1: (0.7, 0.5, 0.2), 2: (0.6, 0.35, 0.45), 3: (0.6, 0.4, 0.28), 4: (0.06, 0.04, 0.03)})
make('worker', lambda: person('m', 'adult', 'work', 'short', beard=True, girth=1.05), 120000, {1: (0.16, 0.22, 0.36), 2: (0.16, 0.22, 0.36), 3: (0.6, 0.42, 0.3), 4: (0.1, 0.08, 0.06)})
make('casual', lambda: person('f', 'adult', 'tee', 'bob', 'open'), 120000, {1: (0.6, 0.6, 0.55), 2: (0.14, 0.18, 0.3), 3: (0.45, 0.3, 0.2), 4: (0.05, 0.04, 0.03)})
make('medic', lambda: person('m', 'adult', 'medic', 'short', 'open'), 120000, {1: (0.1, 0.16, 0.12), 2: (0.08, 0.12, 0.1), 3: (0.72, 0.5, 0.38), 4: (0.3, 0.2, 0.1)})
make('neighbour', lambda: person('m', 'adult', 'tee', 'short', 'open', girth=1.06), 120000, {1: (0.3, 0.34, 0.3), 2: (0.14, 0.16, 0.22), 3: (0.7, 0.5, 0.38), 4: (0.1, 0.07, 0.05)})
