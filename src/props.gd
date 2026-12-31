class_name Props
extends RefCounted
## Placeholder furniture, each piece built from primitives with matching fuel load and collision.

var b: MeshBatch
var sim: FireSim
var body: StaticBody3D
var t := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var pid := 0                    # which placement a collider belongs to, for the map audit

const WOOD := [Color(0.36, 0.2, 0.1), Color(0.5, 0.33, 0.18), Color(0.22, 0.13, 0.08), Color(0.62, 0.47, 0.3)]
const CLOTH := [Color(0.18, 0.27, 0.33), Color(0.42, 0.2, 0.14), Color(0.28, 0.3, 0.24), Color(0.46, 0.42, 0.36), Color(0.2, 0.18, 0.26)]


func place(p: Vector3, turns := 0) -> void:
	t = Transform3D(Basis(Vector3.UP, -PI * 0.5 * turns), p)
	pid += 1
	b.at(t)


func fuel(a: Vector3, c: Vector3, cap: float, ign: float, st: float, kind := 1.0) -> void:
	var p := t * a
	var q := t * c
	sim.fuel_box(Vector3(minf(p.x, q.x), minf(p.y, q.y), minf(p.z, q.z)), Vector3(maxf(p.x, q.x), maxf(p.y, q.y), maxf(p.z, q.z)), cap, ign, st, kind)


func solid(a: Vector3, c: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = (c - a).abs()
	s.shape = bx
	s.transform = Transform3D(t.basis, t * ((a + c) * 0.5))
	s.set_meta("pid", pid)
	if OS.is_debug_build():
		var st := get_stack()
		if st.size() > 1: s.set_meta("prop", str(st[1].function))
	body.add_child(s)


func pick(arr: Array): return arr[rng.randi() % arr.size()]


func sofa(w := 2.0) -> void:
	var c: Color = pick(CLOTH)
	b.model("sofa_wide" if w > 1.5 else "armchair", c)
	fuel(Vector3(-w * 0.5, 0, -0.43), Vector3(w * 0.5, 0.75, 0.43), 0.85, 290, 1.0)
	solid(Vector3(-w * 0.5, 0, -0.45), Vector3(w * 0.5, 0.52, 0.43))
	solid(Vector3(-w * 0.5, 0.5, -0.45), Vector3(w * 0.5, 0.87, -0.2))


func coffee_table() -> void:
	b.use(pick(WOOD), 7, 0.45)
	b.box(Vector3(0, 0.4, 0), Vector3(1.1, 0.04, 0.6), 0.01)
	b.box(Vector3(0, 0.15, 0), Vector3(1.0, 0.025, 0.5), 0.006)
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * 0.49, 0.2, z * 0.24), Vector3(0.05, 0.4, 0.05), 0.006)
	b.use(Color(0.7, 0.68, 0.62), 0, 0.5).box(Vector3(-0.2, 0.43, 0.06), Vector3(0.28, 0.025, 0.2), 0.003)
	b.use(Color(0.3, 0.42, 0.5), 0, 0.5).box(Vector3(-0.17, 0.452, 0.05), Vector3(0.24, 0.02, 0.18), 0.003)
	b.use(Color(0.85, 0.83, 0.78), 0, 0.2).cyl(Vector3(0.28, 0.465, -0.08), 0.04, 0.09, 14)
	fuel(Vector3(-0.55, 0, -0.3), Vector3(0.55, 0.42, 0.3), 0.5, 320, 0.7)
	solid(Vector3(-0.55, 0, -0.3), Vector3(0.55, 0.42, 0.3))


func tv() -> void:
	b.use(pick(WOOD), 7, 0.5)
	b.box(Vector3(0, 0.27, 0), Vector3(1.6, 0.42, 0.42), 0.008)
	b.use(Color(0.12, 0.08, 0.06), 7, 0.5)
	for i in 3: b.box(Vector3(-0.52 + i * 0.52, 0.27, 0.215), Vector3(0.49, 0.36, 0.015), 0.004)
	b.use(Color(0.015, 0.015, 0.018), 0, 0.18).box(Vector3(0, 0.95, 0.0), Vector3(1.35, 0.78, 0.045), 0.008)
	b.use(Color(0.05, 0.07, 0.1), 21, 0.08, 0.0, 0.6).box(Vector3(0, 0.955, 0.024), Vector3(1.31, 0.73, 0.002), 0.0)
	b.use(Color(0.02, 0.02, 0.02), 0, 0.4).box(Vector3(0, 0.52, 0), Vector3(0.4, 0.09, 0.2), 0.01)
	fuel(Vector3(-0.8, 0, -0.21), Vector3(0.8, 1.3, 0.21), 0.6, 330, 0.8)
	solid(Vector3(-0.8, 0, -0.22), Vector3(0.8, 1.35, 0.22))


func bookcase(w := 1.0, h := 1.95) -> void:
	var wc: Color = pick(WOOD)
	b.use(wc, 7, 0.55)
	for s in [-1, 1]: b.box(Vector3(s * (w * 0.5 - 0.015), h * 0.5, 0), Vector3(0.03, h, 0.3), 0.004)
	b.box(Vector3(0, h * 0.5, -0.14), Vector3(w, h, 0.015), 0.0)
	var k := int(h / 0.37)
	for i in k + 1: b.box(Vector3(0, 0.05 + i * (h - 0.07) / k, 0), Vector3(w - 0.03, 0.028, 0.29), 0.003)
	for i in k:
		var y := 0.066 + i * (h - 0.07) / k
		var x := -w * 0.5 + 0.05
		while x < w * 0.5 - 0.2:
			var run := rng.randf_range(0.14, 0.4)
			run = minf(run, w * 0.5 - 0.05 - x)
			var bh := rng.randf_range(0.2, 0.29)
			b.use(Color(0.5, 0.4, 0.3), 18, 0.7).slab(Vector3(x, y, -0.11), Vector3(x + run, y + bh, 0.07 + rng.randf() * 0.03), 0.0)
			x += run + (0.0 if rng.randf() < 0.6 else rng.randf_range(0.04, 0.16))
	fuel(Vector3(-w * 0.5, 0, -0.15), Vector3(w * 0.5, h, 0.15), 0.95, 300, 0.95)
	solid(Vector3(-w * 0.5, 0, -0.15), Vector3(w * 0.5, h, 0.15))


func rug(w: float, d: float, c: Color) -> void:
	b.use(c, 8, 1.0).box(Vector3(0, 0.032, 0), Vector3(w, 0.02, d), 0.004)
	b.use(c.darkened(0.45), 8, 1.0).box(Vector3(0, 0.034, 0), Vector3(w - 0.24, 0.02, d - 0.24), 0.0)
	b.use(c.lightened(0.1), 8, 1.0).box(Vector3(0, 0.036, 0), Vector3(w - 0.4, 0.02, d - 0.4), 0.0)
	fuel(Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0.1, d * 0.5), 0.3, 310, 0.6)


func dining(n := 4) -> void:
	var wc: Color = pick(WOOD)
	b.use(wc, 7, 0.38)
	b.box(Vector3(0, 0.74, 0), Vector3(1.7, 0.045, 0.95), 0.012)
	b.box(Vector3(0, 0.67, 0), Vector3(1.5, 0.08, 0.75), 0.004)
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * 0.76, 0.36, z * 0.39), Vector3(0.07, 0.72, 0.07), 0.01)
	b.use(Color(0.86, 0.85, 0.82), 0, 0.15).cyl(Vector3(0, 0.79, 0), 0.07, 0.06, 18, 0.15)
	b.use(Color(0.75, 0.3, 0.06), 0, 0.6)
	for i in 4: b.ball(Vector3(cos(i * 1.7) * 0.06, 0.84, sin(i * 1.7) * 0.06), Vector3.ONE * 0.042, 10, 6)
	fuel(Vector3(-0.85, 0.5, -0.45), Vector3(0.85, 0.76, 0.45), 0.6, 320, 0.8)
	solid(Vector3(-0.85, 0, -0.48), Vector3(0.85, 0.77, 0.48))
	var base := t
	for i in n:
		var side := -1 if i % 2 == 0 else 1
		var x := -0.42 if i < 2 else 0.42
		t = base * Transform3D(Basis(Vector3.UP, (0.0 if side < 0 else PI) + rng.randf_range(-0.12, 0.12)), Vector3(x, 0, side * 0.72))
		b.at(t)
		_chair(wc)
	t = base
	b.at(t)


func _chair(wc: Color) -> void:
	b.use(wc, 7, 0.5)
	for x in [-1, 1]:
		b.box(Vector3(x * 0.19, 0.22, 0.18), Vector3(0.035, 0.44, 0.035), 0.005)
		b.box(Vector3(x * 0.19, 0.48, -0.19), Vector3(0.035, 0.96, 0.035), 0.005)
	b.box(Vector3(0, 0.455, 0), Vector3(0.44, 0.035, 0.42), 0.01)
	for y in [0.66, 0.8, 0.92]: b.box(Vector3(0, y, -0.19), Vector3(0.36, 0.06, 0.018), 0.004)
	fuel(Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.9, 0.2), 0.4, 320, 0.7)


func counter(w: float, sink := false) -> void:
	b.use(Color(0.78, 0.79, 0.76), 0, 0.42).box(Vector3(0, 0.49, -0.02), Vector3(w, 0.78, 0.56), 0.004)
	b.use(Color(0.07, 0.07, 0.07), 0, 0.7).box(Vector3(0, 0.05, -0.05), Vector3(w, 0.1, 0.48), 0.0)
	var k := maxi(1, int(round(w / 0.5)))
	for i in k:
		var cw := w / k
		var x := -w * 0.5 + cw * (i + 0.5)
		b.use(Color(0.83, 0.84, 0.81), 0, 0.4)
		b.box(Vector3(x, 0.42, 0.268), Vector3(cw - 0.012, 0.58, 0.02), 0.005)
		b.box(Vector3(x, 0.8, 0.268), Vector3(cw - 0.012, 0.14, 0.02), 0.005)
		b.use(Color(0.6, 0.6, 0.6), 0, 0.25, 1.0)
		b.box(Vector3(x, 0.8, 0.292), Vector3(0.12, 0.012, 0.014), 0.003)
		b.box(Vector3(x + cw * 0.36, 0.6, 0.292), Vector3(0.012, 0.12, 0.014), 0.003)
	b.use(Color(0.13, 0.13, 0.14), 10, 0.25).box(Vector3(0, 0.9, 0), Vector3(w, 0.04, 0.62), 0.006)
	if sink:
		b.use(Color(0.55, 0.56, 0.57), 0, 0.28, 1.0)
		b.box(Vector3(0, 0.918, 0.02), Vector3(0.6, 0.008, 0.42), 0.003)
		b.use(Color(0.12, 0.12, 0.125), 0, 0.4, 1.0).box(Vector3(0, 0.921, 0.02), Vector3(0.52, 0.006, 0.34), 0.002)
		b.use(Color(0.7, 0.7, 0.7), 0, 0.15, 1.0)
		b.cyl(Vector3(0, 1.04, -0.22), 0.015, 0.26, 10)
		b.tube(Vector3(0, 1.16, -0.22), Vector3(0, 1.13, -0.02), 0.013, 0.011, 10)
	fuel(Vector3(-w * 0.5, 0.0, -0.3), Vector3(w * 0.5, 0.88, 0.3), 0.6, 340, 0.75)
	solid(Vector3(-w * 0.5, 0, -0.31), Vector3(w * 0.5, 0.92, 0.31))


func wall_cabinet(w: float) -> void:
	b.use(Color(0.78, 0.79, 0.76), 0, 0.42).box(Vector3(0, 1.82, -0.13), Vector3(w, 0.7, 0.33), 0.004)
	var k := maxi(1, int(round(w / 0.45)))
	for i in k:
		var cw := w / k
		var x := -w * 0.5 + cw * (i + 0.5)
		b.use(Color(0.83, 0.84, 0.81), 0, 0.4).box(Vector3(x, 1.82, 0.043), Vector3(cw - 0.01, 0.68, 0.018), 0.005)
		b.use(Color(0.6, 0.6, 0.6), 0, 0.25, 1.0).box(Vector3(x + cw * 0.36, 1.58, 0.06), Vector3(0.012, 0.12, 0.014), 0.003)
	fuel(Vector3(-w * 0.5, 1.5, -0.3), Vector3(w * 0.5, 2.15, 0.0), 0.6, 330, 0.85)


func stove() -> void:
	b.use(Color(0.5, 0.5, 0.51), 0, 0.32, 0.9).box(Vector3(0, 0.45, 0), Vector3(0.75, 0.9, 0.62), 0.01)
	b.use(Color(0.015, 0.015, 0.015), 0, 0.12).box(Vector3(0, 0.45, 0.312), Vector3(0.58, 0.4, 0.012), 0.004)
	b.use(Color(0.7, 0.7, 0.7), 0, 0.2, 1.0).tube(Vector3(-0.3, 0.71, 0.345), Vector3(0.3, 0.71, 0.345), 0.012, 0.012)
	b.use(Color(0.02, 0.02, 0.02), 0, 0.3).box(Vector3(0, 0.905, 0), Vector3(0.73, 0.02, 0.6), 0.004)
	for x in [-1, 1]:
		for z in [-1, 1]:
			b.use(Color(0.03, 0.03, 0.03), 0, 0.7, 0.5).cyl(Vector3(x * 0.18, 0.925, z * 0.14), 0.09, 0.02, 16)
	b.use(Color(0.1, 0.1, 0.1), 0, 0.4)
	for i in 5:
		b.at(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.28 + i * 0.14, 0.82, 0.32)))
		b.cyl(Vector3.ZERO, 0.022, 0.03, 12)
	b.at(t)
	b.use(Color(0.25, 0.25, 0.26), 0, 0.35, 0.9).cyl(Vector3(-0.18, 0.99, 0.14), 0.12, 0.12, 20)
	b.tube(Vector3(-0.18, 1.03, 0.26), Vector3(-0.1, 1.05, 0.48), 0.012, 0.014)
	fuel(Vector3(-0.3, 0.75, -0.3), Vector3(0.3, 1.0, 0.3), 0.5, 290, 0.9)
	solid(Vector3(-0.38, 0, -0.31), Vector3(0.38, 0.92, 0.31))


func hood() -> void:
	b.use(Color(0.5, 0.5, 0.51), 0, 0.3, 0.9).box(Vector3(0, 1.62, -0.06), Vector3(0.76, 0.12, 0.48), 0.01)
	b.box(Vector3(0, 2.1, -0.18), Vector3(0.32, 0.9, 0.24), 0.006)


func fridge() -> void:
	b.use(Color(0.66, 0.67, 0.68), 0, 0.42, 0.3).box(Vector3(0, 0.9, 0), Vector3(0.82, 1.78, 0.7), 0.015)
	b.use(Color(0.74, 0.75, 0.76), 0, 0.36, 0.3)
	b.box(Vector3(-0.205, 1.2, 0.36), Vector3(0.4, 1.14, 0.04), 0.012)
	b.box(Vector3(0.205, 1.2, 0.36), Vector3(0.4, 1.14, 0.04), 0.012)
	b.box(Vector3(0, 0.34, 0.36), Vector3(0.81, 0.54, 0.04), 0.012)
	b.use(Color(0.75, 0.75, 0.75), 0, 0.18, 1.0)
	for s in [-1, 1]: b.tube(Vector3(s * 0.035, 0.9, 0.41), Vector3(s * 0.035, 1.6, 0.41), 0.01, 0.01)
	fuel(Vector3(-0.4, 0, -0.35), Vector3(0.4, 1.75, 0.35), 0.4, 380, 0.7)
	solid(Vector3(-0.41, 0, -0.36), Vector3(0.41, 1.8, 0.38))


func bed(w := 1.6, c := Color(0.3, 0.36, 0.44)) -> void:
	var wc: Color = pick(WOOD)
	b.use(wc, 7, 0.5)
	b.box(Vector3(0, 0.2, 0), Vector3(w + 0.06, 0.16, 2.06), 0.01)
	b.box(Vector3(0, 0.55, -1.03), Vector3(w + 0.1, 1.1, 0.06), 0.015)
	for x in [-1, 1]: b.box(Vector3(x * w * 0.48, 0.06, 0.96), Vector3(0.07, 0.12, 0.07), 0.006)
	b.use(Color(0.82, 0.8, 0.75), 6, 0.95).box(Vector3(0, 0.38, 0), Vector3(w, 0.24, 2.0), 0.06)
	b.at(t * Transform3D(Basis.from_scale(Vector3(w / 1.6, 1, 1)), Vector3.ZERO)).model("duvet", c.lightened(0.06))
	b.at(t)
	b.use(Color(0.88, 0.87, 0.84), 6, 0.95)
	var k := 2 if w > 1.2 else 1
	for i in k:
		var x := (float(i) - (k - 1) * 0.5) * w * 0.48
		b.at(t * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(x, 0.56, -0.74)))
		b.model("pillow", Color(0.88, 0.87, 0.84))
	b.at(t)
	fuel(Vector3(-w * 0.5, 0, -1.0), Vector3(w * 0.5, 0.56, 1.0), 0.9, 285, 1.0)
	solid(Vector3(-w * 0.5 - 0.03, 0, -1.05), Vector3(w * 0.5 + 0.03, 0.52, 1.03))


func nightstand(lamp := true) -> void:
	b.use(pick(WOOD), 7, 0.5).box(Vector3(0, 0.27, 0), Vector3(0.44, 0.5, 0.38), 0.008)
	b.use(Color(0.15, 0.1, 0.07), 7, 0.5)
	for y in [0.18, 0.39]: b.box(Vector3(0, y, 0.192), Vector3(0.4, 0.18, 0.012), 0.004)
	if lamp:
		b.use(Color(0.55, 0.42, 0.3), 0, 0.3).cyl(Vector3(0, 0.62, 0), 0.05, 0.2, 14, 0.025)
		b.use(Color(1.0, 0.8, 0.55), 21, 0.9, 0.0, 1.3).cyl(Vector3(0, 0.82, 0), 0.13, 0.2, 18, 0.09, false)
	fuel(Vector3(-0.2, 0, -0.18), Vector3(0.2, 0.55, 0.18), 0.5, 320, 0.7)
	solid(Vector3(-0.22, 0, -0.19), Vector3(0.22, 0.54, 0.19))


func wardrobe(w := 1.4) -> void:
	var wc: Color = pick(WOOD)
	b.use(wc, 7, 0.5).box(Vector3(0, 1.02, 0), Vector3(w, 2.0, 0.55), 0.008)
	b.use(wc.lightened(0.05), 7, 0.45)
	for s in [-1, 1]: b.box(Vector3(s * w * 0.25, 1.04, 0.282), Vector3(w * 0.5 - 0.02, 1.86, 0.02), 0.006)
	b.use(Color(0.6, 0.55, 0.4), 0, 0.25, 1.0)
	for s in [-1, 1]: b.ball(Vector3(s * 0.05, 1.05, 0.31), Vector3.ONE * 0.018, 8, 6)
	fuel(Vector3(-w * 0.5, 0, -0.27), Vector3(w * 0.5, 1.95, 0.27), 0.95, 310, 0.95)
	solid(Vector3(-w * 0.5, 0, -0.28), Vector3(w * 0.5, 2.02, 0.28))


func dresser(w := 1.1) -> void:
	var wc: Color = pick(WOOD)
	b.use(wc, 7, 0.5).box(Vector3(0, 0.44, 0), Vector3(w, 0.84, 0.45), 0.008)
	for i in 3:
		b.use(wc.lightened(0.06), 7, 0.45).box(Vector3(0, 0.18 + i * 0.26, 0.23), Vector3(w - 0.05, 0.235, 0.018), 0.006)
		b.use(Color(0.6, 0.55, 0.4), 0, 0.25, 1.0)
		for s in [-1, 1]: b.ball(Vector3(s * w * 0.25, 0.18 + i * 0.26, 0.25), Vector3.ONE * 0.016, 8, 6)
	b.use(Color(0.6, 0.66, 0.7), 0, 0.12, 0.35).box(Vector3(0, 1.32, -0.19), Vector3(w * 0.7, 0.8, 0.02), 0.003)
	b.use(Color(0.78, 0.82, 0.85), 0, 0.1, 0.3).quad(Vector3(-w * 0.33, 0.95, -0.178), Vector3(-w * 0.33, 1.7, -0.178), Vector3(-w * 0.12, 1.7, -0.178), Vector3(w * 0.06, 0.95, -0.178))
	b.use(wc, 7, 0.5).box(Vector3(0, 1.32, -0.2), Vector3(w * 0.7 + 0.08, 0.88, 0.02), 0.004)
	fuel(Vector3(-w * 0.5, 0, -0.22), Vector3(w * 0.5, 0.86, 0.22), 0.8, 315, 0.85)
	solid(Vector3(-w * 0.5, 0, -0.23), Vector3(w * 0.5, 0.86, 0.23))


func desk() -> void:
	b.use(pick(WOOD), 7, 0.45)
	b.box(Vector3(0, 0.73, 0), Vector3(1.3, 0.035, 0.62), 0.006)
	b.box(Vector3(0.44, 0.36, 0), Vector3(0.4, 0.7, 0.56), 0.006)
	b.box(Vector3(-0.62, 0.36, 0), Vector3(0.035, 0.7, 0.56), 0.004)
	b.use(Color(0.02, 0.02, 0.025), 0, 0.3).box(Vector3(-0.1, 1.05, -0.16), Vector3(0.6, 0.36, 0.03), 0.006)
	b.use(Color(0.25, 0.4, 0.6), 21, 0.1, 0.0, 0.8).box(Vector3(-0.1, 1.055, -0.143), Vector3(0.57, 0.32, 0.002), 0.0)
	b.use(Color(0.05, 0.05, 0.055), 0, 0.4).box(Vector3(-0.1, 0.82, -0.17), Vector3(0.06, 0.16, 0.05), 0.004)
	b.box(Vector3(-0.1, 0.757, 0.1), Vector3(0.42, 0.018, 0.14), 0.004)
	fuel(Vector3(-0.65, 0, -0.3), Vector3(0.65, 0.76, 0.3), 0.7, 320, 0.8)
	solid(Vector3(-0.65, 0, -0.31), Vector3(0.65, 0.75, 0.31))
	var k := t
	t = k * Transform3D(Basis(Vector3.UP, PI + 0.4), Vector3(-0.1, 0, 0.62))
	b.at(t)
	_chair(Color(0.16, 0.16, 0.18))
	t = k
	b.at(t)


func crib() -> void:
	b.use(Color(0.85, 0.83, 0.78), 0, 0.45)
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * 0.62, 0.5, z * 0.34), Vector3(0.05, 1.0, 0.05), 0.008)
	for z in [-1, 1]:
		b.box(Vector3(0, 0.95, z * 0.34), Vector3(1.24, 0.04, 0.03), 0.006)
		b.box(Vector3(0, 0.36, z * 0.34), Vector3(1.24, 0.04, 0.03), 0.006)
		for i in 11: b.cyl(Vector3(-0.52 + i * 0.104, 0.65, z * 0.34), 0.008, 0.6, 6)
	for x in [-1, 1]:
		b.box(Vector3(x * 0.62, 0.95, 0), Vector3(0.03, 0.04, 0.66), 0.006)
		for i in 5: b.cyl(Vector3(x * 0.62, 0.65, -0.24 + i * 0.12), 0.008, 0.6, 6)
	b.use(Color(0.6, 0.72, 0.78), 6, 0.95).box(Vector3(0, 0.44, 0), Vector3(1.18, 0.12, 0.62), 0.03)
	fuel(Vector3(-0.6, 0.2, -0.34), Vector3(0.6, 0.9, 0.34), 0.6, 290, 0.9)
	solid(Vector3(-0.64, 0, -0.36), Vector3(0.64, 0.97, 0.36))


func toys() -> void:
	b.use(Color(0.65, 0.5, 0.3), 7, 0.6).box(Vector3(0, 0.2, 0), Vector3(0.7, 0.4, 0.42), 0.01)
	for i in 9:
		var c := Color.from_hsv(rng.randf(), 0.65, 0.7)
		var p := Vector3(rng.randf_range(-0.8, 0.8), 0.07, rng.randf_range(0.3, 1.0))
		b.use(c, 0, 0.4)
		if i % 2 == 0: b.box(p, Vector3.ONE * 0.1, 0.012)
		else: b.ball(p, Vector3.ONE * 0.07, 12, 8)
	b.use(Color(0.45, 0.28, 0.15), 6, 1.0)
	b.ball(Vector3(0.05, 0.52, 0.03), Vector3(0.12, 0.13, 0.1))
	b.ball(Vector3(0.05, 0.69, 0.04), Vector3(0.09, 0.085, 0.085))
	for s in [-1, 1]:
		b.ball(Vector3(0.05 + s * 0.07, 0.76, 0.03), Vector3.ONE * 0.032, 8, 6)
		b.ball(Vector3(0.05 + s * 0.12, 0.55, 0.08), Vector3(0.04, 0.08, 0.04), 8, 6)
	fuel(Vector3(-0.35, 0, -0.2), Vector3(0.35, 0.6, 0.2), 0.7, 280, 1.0)
	solid(Vector3(-0.35, 0, -0.21), Vector3(0.35, 0.4, 0.21))


func bath() -> void:
	b.use(Color(0.86, 0.86, 0.85), 0, 0.12)
	b.box(Vector3(0, 0.27, 0.35), Vector3(1.7, 0.54, 0.06), 0.02)
	b.box(Vector3(0, 0.27, -0.35), Vector3(1.7, 0.54, 0.06), 0.02)
	for s in [-1, 1]: b.box(Vector3(s * 0.82, 0.27, 0), Vector3(0.06, 0.54, 0.7), 0.02)
	b.box(Vector3(0, 0.1, 0), Vector3(1.62, 0.12, 0.66), 0.02)
	b.use(Color(0.7, 0.7, 0.7), 0, 0.15, 1.0).tube(Vector3(-0.8, 0.8, 0), Vector3(-0.62, 0.77, 0), 0.02, 0.016)
	solid(Vector3(-0.85, 0, -0.38), Vector3(0.85, 0.55, 0.38))


func toilet() -> void:
	b.use(Color(0.88, 0.88, 0.87), 0, 0.12)
	b.cyl(Vector3(0, 0.18, 0.08), 0.12, 0.36, 18, 0.18)
	b.ball(Vector3(0, 0.38, 0.12), Vector3(0.19, 0.06, 0.25))
	b.box(Vector3(0, 0.58, -0.2), Vector3(0.4, 0.38, 0.18), 0.03)
	solid(Vector3(-0.2, 0, -0.3), Vector3(0.2, 0.44, 0.35))


func basin() -> void:
	counter(0.9, true)
	b.use(Color(0.82, 0.81, 0.78), 0, 0.4).box(Vector3(0, 1.55, -0.295), Vector3(0.66, 0.86, 0.02), 0.006)
	b.use(Color(0.6, 0.66, 0.7), 0, 0.12, 0.35).box(Vector3(0, 1.55, -0.283), Vector3(0.58, 0.78, 0.004), 0.0)
	b.use(Color(0.78, 0.82, 0.85), 0, 0.1, 0.3).quad(Vector3(-0.29, 1.3, -0.28), Vector3(-0.29, 1.94, -0.28), Vector3(-0.12, 1.94, -0.28), Vector3(0.05, 1.3, -0.28))


## An oil-fired furnace: a steel cabinet, a burner on the front, a flue up and
## away through the wall. Not much of it burns, but the oil line does.
func furnace() -> void:
	b.use(Color(0.3, 0.32, 0.33), 0, 0.55, 0.6).box(Vector3(0, 0.75, 0), Vector3(0.7, 1.5, 0.75), 0.03)
	b.use(Color(0.2, 0.21, 0.22), 0, 0.5, 0.7).box(Vector3(0, 0.34, 0.39), Vector3(0.46, 0.34, 0.05), 0.015)
	b.use(Color(0.07, 0.07, 0.07), 0, 0.6).box(Vector3(0, 0.34, 0.42), Vector3(0.3, 0.07, 0.012), 0.004)
	b.use(Color(0.55, 0.12, 0.08), 0, 0.45, 0.5).box(Vector3(0.2, 0.2, 0.5), Vector3(0.22, 0.26, 0.26), 0.03)
	b.use(Color(0.72, 0.6, 0.2), 0, 0.3, 0.9).tube(Vector3(0.32, 0.12, 0.5), Vector3(0.5, 0.12, 0.2), 0.012, 0.012, 8)
	b.use(Color(0.85, 0.83, 0.78), 0, 0.6).box(Vector3(-0.18, 1.2, 0.381), Vector3(0.2, 0.12, 0.004), 0.0)
	b.use(Color(0.46, 0.47, 0.48), 0, 0.4, 0.8)
	b.tube(Vector3(0, 1.5, -0.05), Vector3(0, 2.0, -0.05), 0.1, 0.1, 14)
	b.tube(Vector3(0, 2.0, -0.05), Vector3(0, 2.05, -0.42), 0.1, 0.1, 14)
	fuel(Vector3(-0.1, 0, 0.3), Vector3(0.4, 0.5, 0.7), 0.55, 300, 1.0)
	solid(Vector3(-0.36, 0, -0.38), Vector3(0.36, 1.5, 0.39))


## The hot water cylinder beside it, lagged, with its pipes.
func water_heater() -> void:
	b.use(Color(0.8, 0.78, 0.7), 6, 0.9).cyl(Vector3(0, 0.85, 0), 0.26, 1.4, 20)
	b.use(Color(0.3, 0.3, 0.3), 0, 0.5, 0.5).cyl(Vector3(0, 0.09, 0), 0.24, 0.18, 16)
	b.use(Color(0.7, 0.42, 0.2), 0, 0.3, 0.9)
	b.tube(Vector3(-0.1, 1.55, 0), Vector3(-0.1, 2.1, 0), 0.014, 0.014, 8)
	b.tube(Vector3(0.1, 1.55, 0), Vector3(0.1, 2.1, 0), 0.014, 0.014, 8)
	for y in [0.5, 1.2]: b.use(Color(0.2, 0.2, 0.2), 0, 0.5).cyl(Vector3(0, y, 0), 0.265, 0.03, 20)
	solid(Vector3(-0.26, 0, -0.26), Vector3(0.26, 1.55, 0.26))


func washer() -> void:
	for s in [-1, 1]:
		b.use(Color(0.82, 0.82, 0.82), 0, 0.3).box(Vector3(s * 0.33, 0.45, 0), Vector3(0.62, 0.88, 0.6), 0.015)
		b.at(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.33, 0.45, 0.3)))
		b.use(Color(0.5, 0.5, 0.52), 0, 0.25, 0.9).cyl(Vector3.ZERO, 0.2, 0.04, 24)
		b.use(Color(0.03, 0.035, 0.04), 0, 0.08).cyl(Vector3(0, 0.012, 0), 0.155, 0.04, 24)
		b.at(t)
		b.use(Color(0.08, 0.08, 0.09), 0, 0.3).box(Vector3(s * 0.33, 0.83, 0.3), Vector3(0.56, 0.08, 0.01), 0.002)
	fuel(Vector3(-0.6, 0, -0.3), Vector3(0.6, 0.85, 0.3), 0.45, 360, 0.75)
	solid(Vector3(-0.65, 0, -0.3), Vector3(0.65, 0.9, 0.3))


func plant() -> void:
	b.use(Color(0.6, 0.32, 0.2), 0, 0.8).cyl(Vector3(0, 0.17, 0), 0.13, 0.34, 16, 0.17)
	b.use(Color(0.14, 0.3, 0.1), 17, 0.8)
	for i in 14:
		var a := i * 2.4
		var r := 0.12 + 0.02 * i
		var p0 := Vector3(0, 0.34, 0)
		var p1 := Vector3(cos(a) * r, 0.62 + i * 0.045, sin(a) * r)
		b.tube(p0, p1, 0.008, 0.005, 5, false)
		b.ball(p1 + Vector3(cos(a), 0.1, sin(a)) * 0.08, Vector3(0.09, 0.03, 0.09), 8, 5)
	fuel(Vector3(-0.2, 0.3, -0.2), Vector3(0.2, 1.1, 0.2), 0.25, 330, 0.7)
	solid(Vector3(-0.17, 0, -0.17), Vector3(0.17, 0.9, 0.17))


func curtains(w: float, h: float, sill: float) -> void:
	var c: Color = pick([Color(0.6, 0.55, 0.46), Color(0.34, 0.38, 0.42), Color(0.5, 0.3, 0.24)])
	b.use(Color(0.2, 0.2, 0.2), 0, 0.4, 0.8).tube(Vector3(-w * 0.5 - 0.3, sill + h + 0.14, 0.09), Vector3(w * 0.5 + 0.3, sill + h + 0.14, 0.09), 0.012, 0.012)
	b.use(c, 6, 1.0)
	for s in [-1, 1]:
		for i in 6:
			var x: float = s * (w * 0.5 + 0.22 - i * 0.07)
			b.cyl(Vector3(x, (sill + h + 0.14 + 0.12) * 0.5, 0.08 + 0.02 * (i % 2)), 0.036, sill + h + 0.02, 7)
	for s in [-1, 1]:
		var x: float = s * (w * 0.5 + 0.05)
		fuel(Vector3(x - 0.15, 0.2, 0.02), Vector3(x + 0.15, sill + h + 0.1, 0.14), 0.4, 270, 1.0)


func picture() -> void:
	var c := Color.from_hsv(rng.randf(), 0.35, 0.45)
	b.use(Color(0.1, 0.08, 0.06), 7, 0.4).box(Vector3(0, 1.55, 0.02), Vector3(0.62, 0.46, 0.025), 0.006)
	b.use(Color(0.82, 0.8, 0.75), 0, 0.7).box(Vector3(0, 1.55, 0.034), Vector3(0.56, 0.4, 0.004), 0.0)
	b.use(c, 0, 0.6).box(Vector3(0, 1.55, 0.037), Vector3(0.42, 0.28, 0.004), 0.0)
	b.use(c.lightened(0.3), 0, 0.6).box(Vector3(-0.06, 1.5, 0.04), Vector3(0.2, 0.12, 0.004), 0.0)


func workbench() -> void:
	b.use(Color(0.55, 0.42, 0.26), 7, 0.7)
	b.box(Vector3(0, 0.88, 0), Vector3(2.2, 0.06, 0.6), 0.008)
	b.box(Vector3(0, 0.25, 0), Vector3(2.1, 0.03, 0.5), 0.004)
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * 1.03, 0.43, z * 0.24), Vector3(0.08, 0.86, 0.08), 0.006)
	b.use(Color(0.5, 0.4, 0.28), 7, 0.8).box(Vector3(0, 1.5, -0.28), Vector3(2.2, 1.0, 0.02), 0.002)
	b.use(Color(0.5, 0.08, 0.05), 0, 0.35, 0.3).box(Vector3(0.6, 1.05, 0), Vector3(0.5, 0.28, 0.28), 0.015)
	for i in 6:
		b.use(Color(0.45, 0.45, 0.46), 0, 0.35, 0.9).box(Vector3(-0.8 + i * 0.22, 1.55, -0.26), Vector3(0.025, 0.3 + 0.05 * (i % 3), 0.015), 0.003)
	for i in 4:
		b.use(Color.from_hsv(i * 0.23, 0.6, 0.5), 0, 0.4).cyl(Vector3(-0.8 + i * 0.24, 0.36, 0), 0.09, 0.19, 14)
	fuel(Vector3(-1.1, 0.2, -0.3), Vector3(1.1, 1.1, 0.3), 1.0, 290, 1.0)
	solid(Vector3(-1.1, 0, -0.3), Vector3(1.1, 0.92, 0.3))


## A 200 litre steel drum. What is in it burns as a liquid: water will not put it out.
func drum(c := Color(0.1, 0.16, 0.3), down := false) -> void:
	var keep := b.xf
	if down: b.at(keep * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.29, 0.44)))
	b.use(c, 0, 0.38, 0.55).cyl(Vector3(0, 0.44, 0), 0.285, 0.88, 22)
	b.use(c.darkened(0.25), 0, 0.4, 0.6)
	for y in [0.02, 0.3, 0.59, 0.87]: b.cyl(Vector3(0, y, 0), 0.297, 0.03, 22)
	b.use(Color(0.55, 0.56, 0.58), 0, 0.3, 0.9).cyl(Vector3(0.16, 0.885, 0.05), 0.035, 0.02, 10)
	b.use(Color(0.85, 0.62, 0.05), 0, 0.6).box(Vector3(0, 0.46, 0.288), Vector3(0.2, 0.2, 0.004), 0.0)
	b.use(Color(0.6, 0.05, 0.03), 0, 0.6).box(Vector3(0, 0.46, 0.291), Vector3(0.09, 0.11, 0.004), 0.0)
	b.at(keep)
	if down:
		fuel(Vector3(-0.3, 0, -0.02), Vector3(0.3, 0.58, 0.9), 0.95, 110, 1.0, 0.25)
		solid(Vector3(-0.29, 0, 0.0), Vector3(0.29, 0.57, 0.88))
	else:
		fuel(Vector3(-0.3, 0, -0.3), Vector3(0.3, 0.9, 0.3), 0.95, 110, 1.0, 0.25)
		solid(Vector3(-0.27, 0, -0.27), Vector3(0.27, 0.88, 0.27))


## A fuel can: twenty litres, red, the kind in every garage.
func jerrycan() -> void:
	b.use(Color(0.5, 0.04, 0.03), 0, 0.45, 0.2).box(Vector3(0, 0.2, 0), Vector3(0.32, 0.4, 0.15), 0.03)
	b.use(Color(0.06, 0.06, 0.06), 0, 0.5).box(Vector3(-0.09, 0.43, 0), Vector3(0.07, 0.06, 0.07), 0.015)
	b.use(Color(0.4, 0.03, 0.02), 0, 0.5, 0.2).box(Vector3(0.05, 0.43, 0), Vector3(0.16, 0.035, 0.035), 0.012)
	fuel(Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.42, 0.2), 0.9, 110, 1.0, 0.25)
	solid(Vector3(-0.16, 0, -0.08), Vector3(0.16, 0.4, 0.08))


func boxes() -> void:
	for i in 5:
		var s := Vector3(rng.randf_range(0.35, 0.5), rng.randf_range(0.28, 0.4), rng.randf_range(0.32, 0.45))
		var p := Vector3(-0.3 + 0.55 * (i % 2), 0.2 + 0.38 * (i / 2), rng.randf_range(-0.05, 0.05))
		b.use(Color(0.52, 0.38, 0.23), 0, 0.95).box(p, s, 0.004)
		b.use(Color(0.68, 0.56, 0.38), 0, 0.5).box(p + Vector3(0, s.y * 0.5, 0), Vector3(s.x + 0.002, 0.003, 0.05), 0.0)
	fuel(Vector3(-0.55, 0, -0.25), Vector3(0.5, 1.05, 0.25), 0.8, 265, 1.0)
	solid(Vector3(-0.55, 0, -0.25), Vector3(0.5, 1.0, 0.25))


func car(c := Color(0.16, 0.2, 0.26)) -> void:
	_car_shape(c)
	fuel(Vector3(-0.8, 0.25, -2.0), Vector3(0.8, 1.25, 2.0), 0.7, 380, 0.9)
	solid(Vector3(-0.88, 0, -2.15), Vector3(0.88, 0.9, 2.15))
	solid(Vector3(-0.75, 0.9, -1.4), Vector3(0.75, 1.42, 0.8))


func _car_shape(c: Color) -> void:
	b.use(c, 0, 0.22, 0.35)
	b.box(Vector3(0, 0.58, 0), Vector3(1.76, 0.5, 4.3), 0.13)
	b.box(Vector3(0, 0.78, 1.45), Vector3(1.6, 0.2, 1.2), 0.08)
	b.use(Color(0.015, 0.018, 0.02), 0, 0.06).box(Vector3(0, 1.08, -0.3), Vector3(1.5, 0.52, 2.1), 0.2)
	b.use(c, 0, 0.22, 0.35).box(Vector3(0, 1.34, -0.35), Vector3(1.36, 0.08, 1.6), 0.035)
	for s in [-1, 1]:
		for z in [-1.32, 1.36]:
			b.at(t * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.8, 0.33, z)))
			b.use(Color(0.02, 0.02, 0.02), 0, 0.9).cyl(Vector3.ZERO, 0.33, 0.22, 22)
			b.use(Color(0.5, 0.5, 0.52), 0, 0.3, 0.9).cyl(Vector3(0, -s * 0.02, 0), 0.19, 0.22, 14)
		b.at(t)
		b.use(Color(0.9, 0.9, 0.85), 0, 0.1).box(Vector3(s * 0.62, 0.66, 2.13), Vector3(0.36, 0.14, 0.06), 0.02)
		b.use(Color(0.5, 0.02, 0.02), 0, 0.15, 0.0, 0.15).box(Vector3(s * 0.62, 0.72, -2.13), Vector3(0.36, 0.12, 0.06), 0.02)
	b.use(Color(0.04, 0.04, 0.045), 0, 0.5).box(Vector3(0, 0.5, 2.14), Vector3(0.8, 0.2, 0.05), 0.01)


## A heap of bagged clothes and papers. Light, dry, and it goes up fast.
func heap(w := 0.9, h := 0.8) -> void:
	var n := 3 + rng.randi() % 4
	for i in n:
		var r := rng.randf_range(0.18, 0.3) * (w / 0.9)
		var p := Vector3(rng.randf_range(-w, w) * 0.4, r * 0.85 + rng.randf() * h * 0.35, rng.randf_range(-w, w) * 0.35)
		b.use(pick(CLOTH), 0, 0.9).box(p, Vector3(r * 1.7, r * 1.5, r * 1.6), 0.08)
	fuel(Vector3(-w * 0.55, 0, -w * 0.45), Vector3(w * 0.55, h, w * 0.45), 0.95, 250, 1.05)
	solid(Vector3(-w * 0.55, 0, -w * 0.45), Vector3(w * 0.55, minf(h, 0.85), w * 0.45))


## Newspapers and magazines, stacked to the hip. The classic hoarder fuel.
func stacks(h := 1.0) -> void:
	var y := 0.0
	while y < h:
		var t2 := rng.randf_range(0.08, 0.18)
		var s := Vector3(rng.randf_range(0.3, 0.42), t2, rng.randf_range(0.26, 0.36))
		b.use(Color(0.72, 0.68, 0.56).lerp(Color(0.46, 0.4, 0.3), rng.randf()), 0, 0.98).box(Vector3(rng.randf_range(-0.05, 0.05), y + t2 * 0.5, rng.randf_range(-0.04, 0.04)), s, 0.003)
		y += t2
	fuel(Vector3(-0.28, 0, -0.24), Vector3(0.28, h, 0.24), 1.1, 255, 1.25)
	solid(Vector3(-0.26, 0, -0.22), Vector3(0.26, h, 0.22))


## A stack of plastic tubs. They melt, drip and burn hot.
func tubs(n := 3) -> void:
	# storage totes: a tub, a lid that overhangs it, a grip at each end, a label
	var hue: Color = pick([Color(0.3, 0.36, 0.42), Color(0.42, 0.42, 0.4), Color(0.26, 0.34, 0.3), Color(0.44, 0.38, 0.3)])
	for i in n:
		var y := 0.34 * i
		var c := hue.lightened(rng.randf() * 0.12)
		b.use(c, 0, 0.55).box(Vector3(0, y + 0.15, 0), Vector3(0.56, 0.29, 0.4), 0.025)
		b.use(c.darkened(0.35), 0, 0.5).box(Vector3(0, y + 0.31, 0), Vector3(0.6, 0.035, 0.44), 0.012)
		for sx in [-1.0, 1.0]: b.box(Vector3(sx * 0.285, y + 0.22, 0), Vector3(0.02, 0.035, 0.16), 0.006)
		b.use(Color(0.86, 0.85, 0.8), 0, 0.8).box(Vector3(rng.randf_range(-0.08, 0.08), y + 0.16, 0.201), Vector3(0.16, 0.09, 0.003), 0.0)
	fuel(Vector3(-0.3, 0, -0.22), Vector3(0.3, 0.34 * n, 0.22), 0.7, 330, 1.6)
	solid(Vector3(-0.3, 0, -0.22), Vector3(0.3, 0.34 * n, 0.22))
