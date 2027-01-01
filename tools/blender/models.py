"""Models for Flashover, authored in game axes (x right, y up, -z forward) and written as small binary meshes.
blender -b --factory-startup --python models.py -- <models dir> [names...]"""
import bpy, bmesh, sys, math, os, struct
import numpy as np
from mathutils import Vector, noise, Matrix
args = sys.argv[sys.argv.index('--') + 1:]; OUT = args[0]; ONLY = args[1:]; os.makedirs(OUT, exist_ok=True)
import addon_utils; addon_utils.enable('cycles'); pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
for d in pr.devices: d.use = d.type == 'OPTIX'
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'GPU'; sc.cycles.samples = 64; sc.gravity = (0, -9.81, 0)
sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.light_settings.distance = 0.12
def wipe():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
def obj(name, bm, look=None):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o['look'] = look or [1, 1, 1, 1, 6, 0.9, 0]; return o
def act(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
def mod(o, kind, **k):
    m = o.modifiers.new('m', kind)
    for a, b in k.items(): setattr(m, a, b)
    act(o); bpy.ops.object.modifier_apply(modifier=m.name); return o
# look = r g b tint(1 = takes the colour given in game) pattern roughness metal
def sweep(name, pts, rad, look, seg=20, oval=1.0, wob=None, cap=True):
    """Tube through points with a radius at each; wob(t, a) adds to the radius."""
    P = [Vector(p) for p in pts]; bm = bmesh.new(); rings = []; up = Vector((0.03, 1, 0.02))
    for i, p in enumerate(P):
        z = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); u = up if abs(z.dot(up)) < 0.95 else Vector((1, 0, 0)); x = z.cross(u).normalized(); y = x.cross(z)
        r = rad[i] if hasattr(rad, '__len__') else rad
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg; q = r + (wob(i / (len(P) - 1), a) if wob else 0); ring.append(bm.verts.new(p + x * math.cos(a) * q * oval + y * math.sin(a) * q))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if cap: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return obj(name, bm, look)
def curve(pts, n):                                       # Catmull-Rom
    P = [Vector(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; out = []; m = len(P) - 3
    for i in range(n + 1):
        t = i / n * m; k = min(int(t), m - 1); f = t - k; a, b, c, d = P[k:k + 4]
        out.append(0.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return out
def lathe(name, prof, look, c=(0, 0.07), seg=40, flute=None):
    """prof: (z, r). Turned around the barrel axis."""
    bm = bmesh.new(); rings = []
    for z, r in prof: rings.append([bm.verts.new((c[0] + math.cos(2 * math.pi * k / seg) * (r - (flute(z, k) if flute else 0)), c[1] + math.sin(2 * math.pi * k / seg) * (r - (flute(z, k) if flute else 0)), z)) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return obj(name, bm, look)
def box(name, ctr, size, look, bev=0.01, seg=3, sub=0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.transform(bm, matrix=Matrix.Translation(ctr) @ Matrix.Diagonal((*size, 1)), verts=bm.verts); o = obj(name, bm, look)
    mod(o, 'BEVEL', width=bev, segments=seg, limit_method='NONE')
    if sub: mod(o, 'SUBSURF', levels=sub)
    return o
def join(objs, look=None):
    act(objs[0]); [o.select_set(True) for o in objs]; bpy.ops.object.join(); o = bpy.context.object
    if look: o['look'] = look
    return o
def bumps(o, amp, scale, along=(1, 1, 1), seed=0.0):
    me = o.data; me.update(); n = [v.normal.copy() for v in me.vertices]
    for v, nn in zip(me.vertices, n): v.co += nn * amp * noise.fractal(Vector((v.co.x * scale * along[0] + seed, v.co.y * scale * along[1], v.co.z * scale * along[2])), 0.9, 2.0, 4)
def cushion(name, ctr, size, look, puff=0.42, wr=0.006, seed=0.0, piping=True, rot=None, n=26):
    """Stuffed cushion: full in the middle, pinched at the corners, with a corded seam."""
    w, h, d = size; bm = bmesh.new(); g = {}
    for sd in (1, -1):
        for i in range(n + 1):
            for j in range(n + 1):
                u, v = i / n * 2 - 1, j / n * 2 - 1; ed = max(1 - u ** 6, 0) * max(1 - v ** 6, 0); y = sd * h * 0.5 * ed ** puff
                pin = 1 - 0.045 * (abs(u * v) ** 3); x, z = u * w * 0.5 * pin * (1 - 0.03 * (1 - v * v) * u * u * 0), v * d * 0.5 * pin
                q = noise.fractal(Vector((x * 5 + seed, z * 5, sd * 2.0)), 0.8, 2.1, 3) * wr * 1.5 + abs(noise.noise(Vector((u * 2.2 + seed, v * 2.2, seed)))) * wr
                key = (i, j, sd if 0 < i < n and 0 < j < n else 0)
                if key not in g: g[key] = bm.verts.new((x, y + sd * q * ed, z))
        for i in range(n):
            for j in range(n):
                k = [g[(a, b, sd if 0 < a < n and 0 < b < n else 0)] for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                try: bm.faces.new(k)
                except ValueError: pass
    M = Matrix.Translation(ctr) @ (rot or Matrix()); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); out = []
    if piping:
        ring = [(u, -1) for u in np.linspace(-1, 1, 14)[:-1]] + [(1, v) for v in np.linspace(-1, 1, 14)[:-1]] + [(u, 1) for u in np.linspace(1, -1, 14)[:-1]] + [(-1, v) for v in np.linspace(1, -1, 14)]
        pts = [Vector((u * w * 0.5 * (1 - 0.045 * abs(u * v) ** 3), 0, v * d * 0.5 * (1 - 0.045 * abs(u * v) ** 3))) for u, v in ring]; p = sweep(name + 'p', pts, 0.0065, [look[0] * 0.8, look[1] * 0.8, look[2] * 0.8] + look[3:], 6, cap=False); p.data.transform(M); out.append(p)
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts); return [obj(name, bm, look)] + out
FACE = {}; LOOKS = {}                                    # per object: each face's slot, and the look for each slot
def save(name, crease=35, ao=0.12, floor=0.35, limit=None):
    """Bake creases into the colours, then write one mesh."""
    sc.world.light_settings.distance = ao; objs = [o for o in sc.objects if o.type == 'MESH' and not o.get('skip')]; V = []; I = []; base = 0
    for o in objs:
        if limit and len(o.data.polygons) * 2 > limit: mod(o, 'DECIMATE', ratio=limit / (len(o.data.polygons) * 2))
        me = o.data; act(o); FACE[o.name] = [f.material_index for f in me.polygons]; bpy.ops.object.shade_smooth_by_angle(angle=math.radians(crease)); a = me.color_attributes.new('ao', 'FLOAT_COLOR', 'POINT'); me.color_attributes.active_color = a; me.materials.clear(); me.materials.append(bpy.data.materials.get('m') or bpy.data.materials.new('m'))
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: act(o); bpy.ops.object.bake(type='AO', target='VERTEX_COLORS')
    for o in objs:
        me = o.data; me.calc_loop_triangles(); L = o['look']; col = me.color_attributes['ao'].data; seen = {}; many = LOOKS.get(o.name); fl = FACE.get(o.name, [])
        for t in me.loop_triangles:
            mi = fl[t.polygon_index] if many and t.polygon_index < len(fl) else 0
            if many: L = many[min(mi, len(many) - 1)]
            for li, vi, nn in zip(t.loops, t.vertices, t.split_normals):
                p = o.matrix_world @ me.vertices[vi].co; key = (vi, mi, round(nn[0], 2), round(nn[1], 2), round(nn[2], 2))
                if key not in seen:
                    k = floor + (1 - floor) * min(col[vi].color[0], 1.0); shade = o.get('paint'); c = L[:3]
                    if shade == 'edge' and p.z < -0.122: c = [0.7, 0.7, 0.72]
                    if shade == 'palm': f = max(0.0, min(1.0, (0.012 - p.x) / 0.03)); c = [c[i] * (1 - f) + (0.42, 0.27, 0.12)[i] * f for i in range(3)]
                    if shade == 'cup': f = max(0.0, min(1.0, (0.060 - math.hypot(p.x, p.y)) / 0.02)); c = [c[i] * (1 - f) + (0.42, 0.27, 0.12)[i] * f for i in range(3)]
                    seen[key] = base; base += 1; V.append((*p, *nn, c[0] * k, c[1] * k, c[2] * k, L[3], L[6], L[4], L[5]))
                I.append(seen[key])
    I = np.array(I, np.int32).reshape(-1, 3)[:, ::-1].reshape(-1)       # the engine winds the other way
    with open(f'{OUT}/{name}.mesh3', 'wb') as f: f.write(struct.pack('<ii', len(V), len(I))); f.write(np.array(V, np.float32).tobytes()); f.write(I.tobytes())
    print('MODEL', name, 'verts', len(V), 'tris', len(I) // 3)
LEATHER = [0.30, 0.17, 0.065, 0, 6, 0.8, 0]; DARK = [0.045, 0.042, 0.04, 0, 0, 0.75, 0]; COAT = [0.46, 0.35, 0.17, 0, 6, 0.95, 0]; STEEL = [0.55, 0.56, 0.58, 0, 0, 0.25, 1]; RED = [0.62, 0.035, 0.02, 0, 0, 0.35, 0]; RUB = [0.022, 0.022, 0.024, 0, 0, 0.7, 0]; BRASS = [0.72, 0.52, 0.16, 0, 0, 0.3, 1]
def hand():                                              # right glove closed on a grip at the origin
    parts = [box('palm', (0.034, -0.008, 0.012), (0.03, 0.098, 0.082), LEATHER, 0.012, 4)]
    for k, y in enumerate((0.030, 0.005, -0.020, -0.044)):
        L = (1.0, 1.06, 1.0, 0.88)[k]; pts = curve([(0.036, y, -0.018), (0.031, y + 0.001, -0.046 * L), (0.004, y, -0.056 * L), (-0.026, y - 0.002, -0.044 * L), (-0.036, y - 0.003, -0.012)], 16)
        r = [0.0150 - 0.0022 * i / 16 + 0.0012 * math.exp(-((i - 5) / 1.6) ** 2) + 0.001 * math.exp(-((i - 11) / 1.6) ** 2) for i in range(17)]; r[0] = 0.013; r[-1] = 0.0085; parts.append(sweep('f', pts, r, LEATHER, 14))
    parts.append(sweep('t', curve([(0.034, 0.018, 0.034), (0.020, 0.044, 0.030), (-0.010, 0.050, 0.010), (-0.030, 0.043, -0.018), (-0.036, 0.036, -0.036)], 16), [0.019, 0.019, 0.0185, 0.018, 0.0175, 0.017, 0.0165, 0.016, 0.016, 0.0162, 0.016, 0.0155, 0.015, 0.0145, 0.0135, 0.012, 0.008], LEATHER, 14))
    parts.append(sweep('w', curve([(0.034, -0.008, 0.035), (0.031, -0.014, 0.07), (0.030, -0.026, 0.105), (0.031, -0.036, 0.135)], 10), [0.036, 0.037, 0.0365, 0.035, 0.034, 0.034, 0.035, 0.038, 0.041, 0.043, 0.044], LEATHER, 24, 0.82))
    g = join(parts); mod(g, 'REMESH', mode='VOXEL', voxel_size=0.0019); mod(g, 'SMOOTH', factor=0.5, iterations=3); bumps(g, 0.0011, 75, seed=3); bumps(g, 0.0016, 26, (1, 0.6, 1), 9); g['paint'] = 'palm'
    for k, y in enumerate((0.030, 0.005, -0.020, -0.044)):   # knuckle guards, stitched strap
        p = box('k', (0.0, 0.0, 0.0), (0.011, 0.019, 0.026), DARK, 0.004, 3); p.data.transform(Matrix.Translation((0.0425, y, -0.043)) @ Matrix.Rotation(0.72, 4, 'Y'))
    p = box('bk', (0.0515, -0.008, 0.012), (0.007, 0.07, 0.05), DARK, 0.003, 3); bumps(p, 0.001, 60)
    sweep('st', [(0.0305, -0.0215, 0.092), (0.0302, -0.0265, 0.108)], [0.0375, 0.038], DARK, 26, 0.84, cap=False)
    def fold(t, a):                                      # slack cloth: slanted, broken creases, tighter near the cuff
        u = t * 15 + 0.55 * math.sin(a + 0.8) + 0.9 * noise.noise(Vector((t * 3, math.cos(a), math.sin(a)))); q = noise.noise(Vector((u, math.cos(a) * 0.9 + 4, math.sin(a) * 0.9)))
        return 0.0075 * (0.45 - min(abs(q) * 2.2, 1.0)) * (0.55 + 0.6 * math.exp(-t * 4)) + 0.004 * noise.noise(Vector((t * 5, math.cos(a) * 1.3, math.sin(a) * 1.3 + 7)))
    axis = lambda t: Vector((0.031 + 0.045 * t, -0.036 - 0.16 * t - 0.012 * math.sin(t * 3.1), 0.118 + 0.48 * t)); rad = lambda t: 0.052 + 0.034 * t
    N = 100; s = sweep('sl', [axis(i / N) for i in range(N + 1)], [rad(i / N) for i in range(N + 1)], COAT, 40, 1.0, fold)
    for a, b, look, up in ((0.075, 0.09, [0.75, 0.82, 0.10, 0, 15, 0.35, 0], 0.0012), (0.09, 0.108, [0.75, 0.76, 0.78, 0, 15, 0.25, 0], 0.0018), (0.108, 0.123, [0.75, 0.82, 0.10, 0, 15, 0.35, 0], 0.0012)):
        m = 8; T = [a + (b - a) * i / m for i in range(m + 1)]; sweep('tr', [axis(t) for t in T], [rad(t) + up for t in T], look, 40, 1.0, lambda q, an, a=a, b=b: fold(a + (b - a) * q, an) + 0.0006, cap=False)
    sweep('hem', [axis(-0.012), axis(0.0), axis(0.018)], [0.0545, 0.0565, 0.0545], [0.36, 0.27, 0.12, 0, 6, 0.9, 0], 40)
    save('hand', 50, 0.05, 0.3, 9000)
def hand_hold():                                         # left glove cupped under the nozzle barrel: the barrel runs along z through the origin
    R = 0.041; A = lambda deg, rho, z: (rho * math.cos(math.radians(deg)), rho * math.sin(math.radians(deg)), z)
    at = lambda deg, rho, z: Matrix.Rotation(math.radians(deg), 4, 'Z') @ Matrix.Translation((rho, 0, z))
    p = box('palm', (0, 0, 0), (0.030, 0.084, 0.098), LEATHER, 0.012, 4); p.data.transform(at(238, R + 0.017, -0.002)); parts = [p]
    Z = (-0.040, -0.014, 0.011, 0.035)                   # index is the one furthest forward: the palm is up and the arm comes from the left
    for k, z in enumerate(Z):
        e = (382, 390, 384, 370)[k]; rho = R + 0.0148; pts = curve([A(256, rho + 0.002, z), A(282, rho, z), A(310, rho, z), A(338, rho, z - 0.001), A(362, rho, z - 0.002), A(e, rho - 0.0015, z - 0.003)], 16)
        r = [0.0150 - 0.0022 * i / 16 + 0.0012 * math.exp(-((i - 5) / 1.6) ** 2) + 0.001 * math.exp(-((i - 11) / 1.6) ** 2) for i in range(17)]; r[0] = 0.013; r[-1] = 0.0085; parts.append(sweep('f', pts, r, LEATHER, 14))
    parts.append(sweep('t', curve([A(222, R + 0.019, -0.034), A(198, R + 0.018, -0.042), A(172, R + 0.017, -0.048), A(148, R + 0.0165, -0.053), A(128, R + 0.015, -0.056)], 16), [0.019, 0.019, 0.0185, 0.018, 0.0175, 0.017, 0.0165, 0.016, 0.016, 0.0162, 0.016, 0.0155, 0.015, 0.0145, 0.0135, 0.012, 0.008], LEATHER, 14))
    d = Vector((-0.40, -0.70, 0.59)).normalized(); w0 = Vector(A(214, R + 0.024, 0.010)); W = lambda m: w0 + d * m   # the forearm: down, back and to the left, to where an elbow would be
    parts.append(sweep('w', curve([W(-0.012), W(0.024), W(0.059), W(0.09)], 10), [0.036, 0.037, 0.0365, 0.035, 0.034, 0.034, 0.035, 0.038, 0.041, 0.043, 0.044], LEATHER, 24, 0.86))
    g = join(parts); mod(g, 'REMESH', mode='VOXEL', voxel_size=0.0019); mod(g, 'SMOOTH', factor=0.5, iterations=3); bumps(g, 0.0011, 75, seed=5); bumps(g, 0.0016, 26, (1, 0.6, 1), 11); g['paint'] = 'cup'
    for z in Z:                                          # knuckle guards, back plate, stitched strap
        p = box('k', (0, 0, 0), (0.011, 0.026, 0.019), DARK, 0.004, 3); p.data.transform(at(298, R + 0.0335, z))
    p = box('bk', (0, 0, 0), (0.007, 0.052, 0.07), DARK, 0.003, 3); p.data.transform(at(238, R + 0.0345, -0.002)); bumps(p, 0.001, 60)
    sweep('st', [W(0.047), W(0.063)], [0.0375, 0.038], DARK, 26, 0.88, cap=False)
    def fold(t, a):
        u = t * 15 + 0.55 * math.sin(a + 2.1) + 0.9 * noise.noise(Vector((t * 3 + 9, math.cos(a), math.sin(a)))); q = noise.noise(Vector((u, math.cos(a) * 0.9 + 1, math.sin(a) * 0.9)))
        return 0.0075 * (0.45 - min(abs(q) * 2.2, 1.0)) * (0.55 + 0.6 * math.exp(-t * 4)) + 0.004 * noise.noise(Vector((t * 5, math.cos(a) * 1.3, math.sin(a) * 1.3 + 3)))
    axis = lambda t: W(0.073 + 0.5 * t) + Vector((0, -0.012 * math.sin(t * 3.1), 0)); rad = lambda t: 0.052 + 0.034 * t
    N = 100; sweep('sl', [axis(i / N) for i in range(N + 1)], [rad(i / N) for i in range(N + 1)], COAT, 40, 1.0, fold)
    for a, b, look, up in ((0.075, 0.09, [0.75, 0.82, 0.10, 0, 15, 0.35, 0], 0.0012), (0.09, 0.108, [0.75, 0.76, 0.78, 0, 15, 0.25, 0], 0.0018), (0.108, 0.123, [0.75, 0.82, 0.10, 0, 15, 0.35, 0], 0.0012)):
        m = 8; T = [a + (b - a) * i / m for i in range(m + 1)]; sweep('tr', [axis(t) for t in T], [rad(t) + up for t in T], look, 40, 1.0, lambda q, an, a=a, b=b: fold(a + (b - a) * q, an) + 0.0006, cap=False)
    sweep('hem', [axis(-0.012), axis(0.0), axis(0.018)], [0.0545, 0.0565, 0.0545], [0.36, 0.27, 0.12, 0, 6, 0.9, 0], 40)
    save('hand_hold', 50, 0.05, 0.3, 9000)
def nozzle():
    pts = []; g = box('grip', (0, 0, 0), (1, 1, 1), RUB, 0.18, 4, 1)
    for v in g.data.vertices:
        y = v.co.y; v.co.x *= 0.036; v.co.z = v.co.z * (0.046 + 0.006 * (0.5 - y)) - 0.0035 * math.cos((y - 0.05) * 25) * (v.co.z < 0) * 1.4; v.co.y = y * 0.135 - 0.02; v.co.z += -0.10 * v.co.y * 0.35
    lathe('body', [(0.10, 0.026), (0.10, 0.031), (0.095, 0.033), (0.06, 0.033), (0.055, 0.0305), (0.035, 0.0305), (0.03, 0.037), (-0.03, 0.037), (-0.035, 0.0305), (-0.06, 0.0305), (-0.064, 0.0335), (-0.098, 0.0335), (-0.10, 0.031)], STEEL)
    lathe('swivel', [(0.10, 0.033), (0.102, 0.042), (0.112, 0.044), (0.118, 0.041), (0.128, 0.041), (0.134, 0.044), (0.156, 0.044), (0.16, 0.040), (0.162, 0.03)], BRASS)
    for k in range(4):
        a = k * math.pi / 2 + 0.4; p = box('lug', (0, 0, 0), (0.016, 0.012, 0.02), BRASS, 0.003, 2); p.data.transform(Matrix.Translation((math.cos(a) * 0.046, 0.07 + math.sin(a) * 0.046, 0.145)) @ Matrix.Rotation(a, 4, 'Z'))
    lathe('red', [(-0.10, 0.031), (-0.102, 0.037), (-0.115, 0.0385), (-0.16, 0.0405), (-0.185, 0.046), (-0.19, 0.045), (-0.192, 0.04)], RED, seg=48, flute=lambda z, k: 0.0022 * (0.5 + 0.5 * math.cos(k * math.pi / 2)) if -0.17 < z < -0.112 else 0)
    lathe('bumper', [(-0.19, 0.040), (-0.191, 0.049), (-0.197, 0.053), (-0.235, 0.0545), (-0.246, 0.052), (-0.25, 0.046), (-0.249, 0.034), (-0.232, 0.030)], RUB, seg=72, flute=lambda z, k: 0.0045 if (k // 3) % 3 == 0 and -0.238 < z < -0.196 else 0)
    lathe('stem', [(-0.20, 0.012), (-0.236, 0.013), (-0.243, 0.019), (-0.247, 0.019), (-0.248, 0.012)], STEEL)
    for k in range(18):
        a = 2 * math.pi * k / 18; p = box('tooth', (0, 0, 0), (0.007, 0.004, 0.01), RUB, 0.001, 1); p.data.transform(Matrix.Translation((math.cos(a) * 0.036, 0.07 + math.sin(a) * 0.036, -0.247)) @ Matrix.Rotation(a, 4, 'Z'))
    Y = [0.78, 0.58, 0.04, 0, 0, 0.42, 0]
    sweep('bail', curve([(0.0385, 0.066, 0.0), (0.0415, 0.10, 0.004), (0.041, 0.142, 0.014), (0.03, 0.163, 0.018), (0, 0.168, 0.019), (-0.03, 0.163, 0.018), (-0.041, 0.142, 0.014), (-0.0415, 0.10, 0.004), (-0.0385, 0.066, 0.0)], 48), 0.0068, Y, 14, 1.5)
    for s in (-1, 1): lathe('piv', [(0.011, 0.001), (0.011, 0.0), (0.011, 0.013), (0.0, 0.015), (-0.004, 0.015)], STEEL, (0, 0), 20).data.transform(Matrix.Translation((s * 0.040, 0.068, 0.0)) @ Matrix.Rotation(math.pi / 2 * s, 4, 'Y'))
    sweep('hosep', curve([(0, 0.07, 0.15), (0.001, 0.066, 0.22), (0.008, 0.04, 0.34), (0.02, -0.02, 0.5)], 60), 0.0275, [0.5, 0.42, 0.22, 0, 6, 0.95, 0], 28, wob=lambda t, a: 0.0009 * math.sin(t * 190 + a) + 0.0008 * math.cos(a * 9))
    save('nozzle', 32, 0.04, 0.3)
def axe():
    n = 46; pts = [Vector((0, -0.13 + 0.755 * i / n, 0.010 * math.sin(i / n * 5.2) * (1 - i / n) + 0.004)) for i in range(n + 1)]; r = [0.0145 + 0.0065 * math.exp(-(i / 3.2) ** 2) + 0.002 * (i / n) for i in range(n + 1)]; r[0] = 0.012
    h = sweep('haft', pts, r, [0.70, 0.46, 0.08, 0, 7, 0.45, 0], 20, 0.72); bumps(h, 0.0007, 40, (1, 0.2, 1))
    for i in range(7): sweep('wrap', [(0, -0.07 + i * 0.021, 0.004), (0, -0.054 + i * 0.021, 0.004)], [0.0172, 0.0172], RUB, 18, 0.76)
    out = [(0.57, 0.03), (0.565, -0.02), (0.560, -0.06), (0.535, -0.105), (0.512, -0.142), (0.545, -0.150), (0.60, -0.153), (0.655, -0.150), (0.688, -0.142), (0.665, -0.105), (0.64, -0.06), (0.636, -0.02), (0.635, 0.03), (0.63, 0.07), (0.612, 0.12), (0.592, 0.178), (0.586, 0.176), (0.583, 0.12), (0.575, 0.07)]
    bm = bmesh.new(); th = lambda z: 0.0165 if -0.03 < z <= 0.04 else (max(0.0009, 0.0165 * (1 - (-z - 0.03) / 0.123) ** 0.9) if z < 0 else max(0.002, 0.0165 * (1 - (z - 0.04) / 0.15)))
    zs = sorted({round(z, 3) for z in np.linspace(-0.153, 0.178, 44)}); O = np.array(out)
    def span(z):
        ys = []
        for a, b in zip(O, np.roll(O, -1, 0)):
            if (a[1] - z) * (b[1] - z) <= 0 and a[1] != b[1]: ys.append(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]))
        return (min(ys), max(ys)) if ys else (0.59, 0.61)
    rows = []
    for z in zs:
        lo, hi = span(max(-0.1525, min(0.1775, z))); m = 8; t = th(z); c = min(0.006, (hi - lo) * 0.25)
        prof = [(t * 0.55, lo)] + [(t, lo + c + (hi - lo - 2 * c) * i / m) for i in range(m + 1)] + [(t * 0.55, hi)]; rows.append([bm.verts.new((x, y, z)) for x, y in prof] + [bm.verts.new((-x, y, z)) for x, y in prof[::-1]])
    for a, b in zip(rows, rows[1:]):
        for k in range(len(a)): bm.faces.new((a[k], a[(k + 1) % len(a)], b[(k + 1) % len(a)], b[k]))
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); o = obj('head', bm, [0.56, 0.025, 0.018, 0, 0, 0.36, 0.2]); o['paint'] = 'edge'; bumps(o, 0.0004, 70)
    save('axe', 30, 0.05, 0.4)
def sofa(w, name):
    C = [1, 1, 1, 1, 6, 0.95, 0]; D = [0.86, 0.86, 0.86, 1, 6, 0.95, 0]; k = 3 if w > 1.8 else (2 if w > 1.2 else 1); cw = (w - 0.44) / k
    o = box('base', (0, 0.235, 0.0), (w - 0.04, 0.24, 0.80), D, 0.035, 4); bumps(o, 0.002, 9)
    b = box('back', (0, 0.55, -0.345), (w - 0.05, 0.60, 0.17), C, 0.075, 6, 1); bumps(b, 0.004, 7)
    for s in (-1, 1):                                    # rolled arms with a front panel
        x = s * (w * 0.5 - 0.105); P = [(x, 0.40, -0.40 + 0.82 * i / 24) for i in range(25)]; a = sweep('arm', P, [0.106 + 0.004 * math.sin(i * 0.9) for i in range(25)], C, 28, 1.0); mod(a, 'BEVEL', width=0.02, segments=3, angle_limit=0.9); bumps(a, 0.0035, 8, seed=s * 4.0)
        q = box('armb', (x, 0.24, 0.01), (0.17, 0.30, 0.82), C, 0.03, 4); bumps(q, 0.003, 9)
        lathe('roll', [(0.425, 0.0), (0.4249, 0.09), (0.418, 0.099), (0.412, 0.10)], D, (x, 0.40), 32); sweep('cord', [(x + math.cos(t) * 0.1, 0.40 + math.sin(t) * 0.1, 0.421) for t in np.linspace(0, 2 * math.pi, 40)], 0.006, D, 6, cap=False)
    for i in range(k):
        x = -w * 0.5 + 0.22 + cw * (i + 0.5); cushion('seat', (x, 0.435, 0.075), (cw - 0.006, 0.185, 0.70), C, 0.30, 0.010, i * 3.1)
        cushion('bk', (x, 0.695, -0.205), (cw - 0.012, 0.21, 0.46), C, 0.46, 0.014, 7 + i * 2.3, rot=Matrix.Rotation(math.pi / 2 - 0.16, 4, 'X'))
    T = [0.72, 0.47, 0.16, 0, 6, 0.95, 0]; cushion('throw', (-w * 0.5 + 0.40, 0.68, -0.02), (0.40, 0.17, 0.40), T, 0.55, 0.012, 21, rot=Matrix.Rotation(0.35, 4, 'Y') @ Matrix.Rotation(math.pi / 2 - 0.35, 4, 'X'))
    for x in (-1, 1):
        for z in (-1, 1): sweep('foot', [(x * (w * 0.5 - 0.1), 0.0, z * 0.33), (x * (w * 0.5 - 0.1), 0.06, z * 0.33), (x * (w * 0.5 - 0.1), 0.12, z * 0.33)], [0.018, 0.026, 0.032], [0.10, 0.06, 0.035, 0, 7, 0.4, 0], 14)
    save(name, 60, 0.14, 0.32)
def car(name='car'):
    """A five-door hatchback. Front is +z. The body is one lofted shell with its glass let into it; the paint takes the colour given in game."""
    PAINT = [1, 1, 1, 1, 0, 0.2, 0.45]; GLASS = [0.014, 0.018, 0.022, 0, 0, 0.03, 0]; BLACK = [0.022, 0.022, 0.024, 0, 0, 0.6, 0]; ALLOY = [0.6, 0.61, 0.63, 0, 0, 0.22, 1]
    # stations from the tail forward: z, half width, underside, belt, top, cabin
    S = [(-2.15, 0.56, 0.40, 0.60, 0.68, 0), (-2.11, 0.79, 0.29, 0.80, 0.88, 0), (-1.99, 0.86, 0.23, 0.93, 1.02, 0), (-1.84, 0.875, 0.21, 0.94, 1.13, 1),
         (-1.42, 0.885, 0.20, 0.94, 1.40, 1), (-1.28, 0.885, 0.20, 0.94, 1.425, 1), (-0.30, 0.89, 0.20, 0.93, 1.46, 1), (-0.21, 0.89, 0.20, 0.93, 1.46, 1),
         (0.52, 0.885, 0.20, 0.92, 1.41, 1), (1.14, 0.87, 0.20, 0.91, 1.00, 1), (1.27, 0.865, 0.20, 0.90, 0.955, 0), (1.80, 0.84, 0.22, 0.80, 0.87, 0),
         (2.07, 0.77, 0.29, 0.70, 0.75, 0), (2.15, 0.55, 0.40, 0.58, 0.63, 0)]
    bm = bmesh.new(); rings = []; cl = bm.edges.layers.float.get('crease_edge') or bm.edges.layers.float.new('crease_edge')
    for z, hw, bot, belt, top, cab in S:
        rw, ry = (hw - 0.15 - 0.11 * min((top - belt) / 0.5, 1.0), top - 0.045) if cab else (hw - 0.07, top - 0.02)
        half = [(0, bot), (hw * 0.78, bot), (hw - 0.012, bot + 0.10), (hw, (bot + belt) * 0.5 + 0.02), (hw - 0.014, belt), (rw, ry), (rw * 0.6, top), (0, top + 0.014)]
        rings.append([bm.verts.new((x, y, z)) for x, y in half] + [bm.verts.new((-x, y, z)) for x, y in half[6:0:-1]])
    glass_side = {5, 7}; pillar = {6}; n = 14
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])); sg = k if k <= 6 else 13 - k
            f.material_index = 1 if (sg == 4 and i in glass_side) or (sg in (5, 6) and i in (3, 8)) else (2 if sg == 0 or (sg == 1 and 0 < i < len(S) - 2) or (sg == 4 and i in pillar) else 0)
    bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rows = {4: 0.75, 5: 0.55, 2: 0.5, 9: 0.55, 10: 0.75, 12: 0.5}      # belt, roof edge and sill, each side: kept as lines down the car
    for ri, ring in enumerate(rings):
        for k in range(n):
            e = bm.edges.get((ring[k], ring[(k + 1) % n]))
            if e and ri in (0, len(rings) - 1): e[cl] = 0.45          # the bumper faces stay faces
        if ri < len(rings) - 1:
            for k, cr in rows.items():
                e = bm.edges.get((ring[k], rings[ri + 1][k]))
                if e: e[cl] = cr
    body = obj('body', bm, PAINT)
    for nm in ('paint', 'glass', 'black'): body.data.materials.append(bpy.data.materials.get(nm) or bpy.data.materials.new(nm))
    print('SLOTS before', np.bincount([f.material_index for f in body.data.polygons])); mod(body, 'SUBSURF', levels=3); print('SLOTS after subsurf', np.bincount([f.material_index for f in body.data.polygons]))
    # wheel arches: cut them, then black the housings
    R = 0.39; AX = [(1.31, 0.325), (-1.31, 0.325)]
    for wz, wy in AX:
        for sx in (-1, 1):
            cb = bmesh.new(); bmesh.ops.create_cone(cb, cap_ends=True, segments=40, radius1=R, radius2=R, depth=0.7); bmesh.ops.transform(cb, matrix=Matrix.Translation((sx * 0.85, wy, wz)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'), verts=cb.verts); c = obj('cut', cb)
            m = body.modifiers.new('b', 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.object = c; m.solver = 'EXACT'; act(body); bpy.ops.object.modifier_apply(modifier=m.name); bpy.data.objects.remove(c, do_unlink=True)
    for f in body.data.polygons:
        c = f.center
        for wz, wy in AX:
            d = math.hypot(c.y - wy, c.z - wz)
            rad = Vector((0, c.y - wy, c.z - wz)).normalized()
            if abs(c.x) > 0.45 and ((abs(d - R) < 0.012 and f.normal.dot(rad) < -0.6) or (d < R and abs(abs(c.x) - 0.5) < 0.012 and abs(f.normal.x) > 0.9)): f.material_index = 2
    print('SLOTS after arches', np.bincount([f.material_index for f in body.data.polygons])); LOOKS[body.name] = [PAINT, GLASS, BLACK, BLACK]
    # wheels
    for wz, wy in AX:
        for sx in (-1, 1):
            T = lathe('tyre', [(-0.100, 0.215), (-0.108, 0.285), (-0.098, 0.318), (-0.07, 0.325), (0.07, 0.325), (0.098, 0.318), (0.108, 0.285), (0.100, 0.215)], RUB, (0, 0), 40)
            rim = lathe('rim', [(0.092, 0.0), (0.094, 0.05), (0.07, 0.075), (0.066, 0.185), (0.09, 0.205), (0.102, 0.217), (0.085, 0.22), (-0.09, 0.22)], ALLOY, (0, 0), 40)
            parts = [T, rim]
            for q in range(5):
                a = q * 2 * math.pi / 5; sp = box('spoke', (math.cos(a) * 0.125, math.sin(a) * 0.125, 0.078), (0.17, 0.045, 0.02), ALLOY, 0.008, 2); sp.data.transform(Matrix.Translation((math.cos(a) * 0.125, math.sin(a) * 0.125, 0)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((-math.cos(a) * 0.125, -math.sin(a) * 0.125, 0))); parts.append(sp)
            hub = box('hub', (0, 0, -0.02), (0.30, 0.30, 0.10), BLACK, 0.05, 3); parts.append(hub)
            for o in parts: o.data.transform(Matrix.Translation((sx * 0.79, wy, wz)) @ Matrix.Rotation(sx * math.pi / 2, 4, 'Y'))
    # lamps, grille, plates, mirrors, handles
    LAMP = [0.92, 0.92, 0.86, 0, 0, 0.08, 0]; TAIL = [0.55, 0.02, 0.015, 0, 0, 0.12, 0]; PLATE = [0.85, 0.85, 0.8, 0, 0, 0.5, 0]; bits = []
    for sx in (-1, 1):
        bits.append(box('head', (sx * 0.58, 0.69, 2.0), (0.38, 0.13, 0.22), LAMP, 0.05, 4, 1)); bits.append(box('tail', (sx * 0.67, 0.93, -2.0), (0.26, 0.2, 0.2), TAIL, 0.05, 4, 1))
        bits.append(box('fog', (sx * 0.62, 0.36, 2.06), (0.16, 0.07, 0.1), LAMP, 0.02, 3)); bits.append(box('refl', (sx * 0.62, 0.42, -2.07), (0.2, 0.05, 0.1), TAIL, 0.015, 3))
        mr = box('mirror', (sx * 0.985, 1.0, 0.78), (0.17, 0.11, 0.09), PAINT, 0.035, 4, 1); st = box('stalk', (sx * 0.9, 0.965, 0.8), (0.12, 0.03, 0.05), BLACK, 0.01, 2)
        for hz in (0.3, -0.72): box('handle', (sx * 0.895, 0.87, hz), (0.02, 0.028, 0.15), ALLOY, 0.008, 3)
    box('grille', (0, 0.5, 2.1), (0.95, 0.15, 0.1), BLACK, 0.03, 3); box('intake', (0, 0.33, 2.09), (1.1, 0.1, 0.1), BLACK, 0.03, 3)
    box('plate_f', (0, 0.42, 2.148), (0.5, 0.11, 0.012), PLATE, 0.003, 2); box('plate_r', (0, 0.62, -2.135), (0.5, 0.11, 0.012), [0.85, 0.7, 0.1, 0, 0, 0.5, 0], 0.003, 2)
    sweep('exhaust', [(0.45, 0.24, -1.7), (0.45, 0.23, -2.0), (0.45, 0.23, -2.13)], 0.03, ALLOY, 14)
    for wz in (1.14, -0.255, -1.35):                         # shut lines, laid onto the body
        ln = sweep('shut', [(0.95, 0.3 + 0.62 * t / 12, wz + (0.1 * (t / 12) ** 2 if wz > 1 else 0)) for t in range(13)], 0.004, BLACK, 6); mod(ln, 'MIRROR', use_axis=(True, False, False)); m = ln.modifiers.new('s', 'SHRINKWRAP'); m.target = body; m.offset = 0.0015; m.wrap_method = 'NEAREST_SURFACEPOINT'; act(ln); bpy.ops.object.modifier_apply(modifier=m.name)
    save(name, 40, 0.25, 0.72)
def pillow(): cushion('p', (0, 0, 0), (0.64, 0.19, 0.42), [1, 1, 1, 1, 6, 0.95, 0], 0.5, 0.016, 5.0, piping=False, n=30); save('pillow', 80, 0.08, 0.5)
def duvet():                                             # falls over a 1.6 m bed and settles
    w = 1.6; m = box('mat', (0, 0.25, 0.0), (w, 0.50, 2.0), COAT, 0.05, 4); m['skip'] = 1; m.modifiers.new('c', 'COLLISION'); m.collision.thickness_outer = 0.012; m.collision.cloth_friction = 12
    f = box('flo', (0, -0.05, 0), (6, 0.1, 6), COAT, 0.001, 1); f['skip'] = 1; f.modifiers.new('c', 'COLLISION')
    bm = bmesh.new(); nx, nz = 84, 62; sx, sz = 2.36, 1.72; g = [[bm.verts.new(((i / nx - 0.5) * sx, 0.60 + 0.02 * noise.noise(Vector((i * 0.2, j * 0.2, 0))), 0.25 + (j / nz - 0.5) * sz + 0.02 * math.sin(i * 0.3))) for j in range(nz + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz): bm.faces.new((g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j]))
    o = obj('duv', bm, [1, 1, 1, 1, 6, 0.95, 0]); c = o.modifiers.new('cl', 'CLOTH'); s = c.settings; s.quality = 7; s.mass = 0.5; s.tension_stiffness = 12; s.compression_stiffness = 8; s.bending_stiffness = 1.4; s.air_damping = 2; c.collision_settings.collision_quality = 3; c.collision_settings.use_self_collision = False; c.point_cache.frame_end = 60
    for fr in range(1, 61): sc.frame_set(fr)
    act(o); bpy.ops.object.modifier_apply(modifier='cl'); mod(o, 'SOLIDIFY', thickness=0.035, offset=1.0); mod(o, 'SMOOTH', factor=0.5, iterations=2); bumps(o, 0.007, 6); save('duvet', 80, 0.12, 0.35, 14000)
for n, f in dict(hand=hand, hand_hold=hand_hold, nozzle=nozzle, axe=axe, sofa_wide=lambda: sofa(2.1, 'sofa_wide'), armchair=lambda: sofa(1.0, 'armchair'), pillow=pillow, duvet=duvet, car=car).items():
    if ONLY and n not in ONLY: continue
    wipe(); f()
    if True:                                             # contact sheet
        for o in sc.objects:
            if o.get('skip'): o.hide_render = True; continue
        mt = bpy.data.materials['m']; mt.use_nodes = True; nt = mt.node_tree; bs = nt.nodes['Principled BSDF']; bs.inputs['Base Color'].default_value = (0.35, 0.3, 0.24, 1); bs.inputs['Roughness'].default_value = 0.6
        pts = np.array([o.matrix_world @ v.co for o in sc.objects if o.type == 'MESH' and not o.get('skip') for v in o.data.vertices]); c = (pts.min(0) + pts.max(0)) / 2; R = np.linalg.norm(pts.max(0) - pts.min(0))
        cd = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cd); sc.collection.objects.link(co); sc.camera = co; e = Vector(c) + Vector((-0.75, 0.62, 0.95) if n in ('hand', 'hand_hold', 'nozzle', 'axe') else (0.6, 0.6, 1.0)).normalized() * R * 1.75; co.location = e
        z = (e - Vector(c)).normalized(); x = Vector((0, 1, 0)).cross(z).normalized(); y = z.cross(x); co.rotation_euler = Matrix((x, y, z)).transposed().to_euler(); cd.clip_start = 0.01
        l = bpy.data.lights.new('l', 'SUN'); l.energy = 3; lo = bpy.data.objects.new('l', l); sc.collection.objects.link(lo); lo.rotation_euler = co.rotation_euler; lo.rotation_euler.x -= 0.7; lo.rotation_euler.z += 0.5
        sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[1].default_value = 0.6; sc.render.resolution_x = sc.render.resolution_y = 420; sc.cycles.samples = 32; sc.render.filepath = f'{OUT}/../_prev_{n}.png'; bpy.ops.render.render(write_still=True); sc.cycles.samples = 64
