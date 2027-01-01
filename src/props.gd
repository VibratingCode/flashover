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


func car(c := Color(0.16, 0.2, 0.26), ready := false) -> void:
	_car_shape(c)
	# seats, trim and wiring; then the tyres, which take a lot of lighting and a lot of putting out; then what is in the tank
	fuel(Vector3(-0.8, 0.25, -2.0), Vector3(0.8, 1.25, 2.0), 0.7, 300 if ready else 380, 0.9)
	for x: float in [-0.8, 0.8]:
		for z: float in [-1.31, 1.31]: fuel(Vector3(x - 0.15, 0.0, z - 0.33), Vector3(x + 0.15, 0.5, z + 0.33), 0.8, 330, 1.0)
	fuel(Vector3(-0.5, 0.0, -1.7), Vector3(0.5, 0.3, -1.0), 0.9, 260.0, 1.0)
	solid(Vector3(-0.88, 0, -2.15), Vector3(0.88, 0.9, 2.15))
	solid(Vector3(-0.75, 0.9, -1.4), Vector3(0.75, 1.42, 0.8))


func _car_shape(c: Color) -> void:
	b.model("car", c)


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


# ---------------------------------------------------------------- public buildings
# What a school, a ward and a shop are full of. Steel does not burn; laminate,
# foam, paper, cloth and cardboard do, and a shop is mostly the last three.

const STEEL := Color(0.62, 0.64, 0.66)


## A pupil's table and chair.
func pupil_desk(c := Color(0.72, 0.6, 0.4)) -> void:
	b.use(Color(0.2, 0.22, 0.24), 0, 0.4, 0.7)
	for x in [-1, 1]:
		for z in [-1, 1]: b.cyl(Vector3(x * 0.27, 0.32, z * 0.2), 0.013, 0.64, 8)
	b.use(c, 7, 0.4).box(Vector3(0, 0.655, 0), Vector3(0.62, 0.03, 0.46), 0.008)
	b.use(Color(0.85, 0.84, 0.8), 18, 0.8).box(Vector3(rng.randf_range(-0.12, 0.12), 0.675, rng.randf_range(-0.05, 0.05)), Vector3(0.21, 0.008, 0.29), 0.0)
	fuel(Vector3(-0.31, 0.3, -0.23), Vector3(0.31, 0.68, 0.23), 0.45, 320, 0.7)
	solid(Vector3(-0.31, 0, -0.23), Vector3(0.31, 0.67, 0.23))
	var k := t
	t = k * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)).scaled(Vector3(0.82, 0.82, 0.82)), Vector3(0, 0, -0.5))
	b.at(t)
	_chair(Color(0.16, 0.3, 0.5))
	t = k
	b.at(t)


## A whiteboard on the wall behind you as you place it (it faces +z).
func whiteboard(w := 2.4) -> void:
	b.use(Color(0.7, 0.71, 0.72), 0, 0.4, 0.6).box(Vector3(0, 1.45, 0.012), Vector3(w + 0.06, 1.26, 0.024), 0.006)
	b.use(Color(0.93, 0.94, 0.93), 0, 0.12).box(Vector3(0, 1.45, 0.026), Vector3(w, 1.2, 0.006), 0.0)
	b.use(Color(0.7, 0.71, 0.72), 0, 0.4, 0.6).box(Vector3(0, 0.83, 0.06), Vector3(w * 0.7, 0.02, 0.07), 0.004)
	b.use(Color(0.1, 0.16, 0.5), 0, 0.5)
	for i in 4:
		var y := 1.85 - i * 0.16
		b.box(Vector3(-w * 0.18 + rng.randf_range(-0.1, 0.1), y, 0.03), Vector3(w * rng.randf_range(0.3, 0.5), 0.012, 0.002), 0.0)


## Steel lockers, a bank `w` wide.
func lockers(w := 1.8, c := Color(0.2, 0.34, 0.5)) -> void:
	var n := maxi(1, int(round(w / 0.3)))
	var d := w / n
	b.use(Color(0.3, 0.31, 0.33), 0, 0.5, 0.6).box(Vector3(0, 0.9, 0), Vector3(w, 1.8, 0.45), 0.006)
	for i in n:
		var x := -w * 0.5 + d * (i + 0.5)
		b.use(c.darkened(rng.randf() * 0.12), 0, 0.42, 0.45).box(Vector3(x, 0.92, 0.226), Vector3(d - 0.012, 1.72, 0.012), 0.004)
		b.use(Color(0.1, 0.1, 0.11), 0, 0.5, 0.6)
		for k in 4: b.box(Vector3(x, 1.55 + k * 0.035, 0.234), Vector3(d * 0.55, 0.012, 0.004), 0.0)
		b.use(STEEL, 0, 0.3, 0.9).box(Vector3(x + d * 0.3, 0.95, 0.24), Vector3(0.018, 0.07, 0.016), 0.003)
	fuel(Vector3(-w * 0.5, 0.1, -0.2), Vector3(w * 0.5, 1.7, 0.2), 0.35, 360, 0.6)
	solid(Vector3(-w * 0.5, 0, -0.225), Vector3(w * 0.5, 1.8, 0.235))


## Steel shelving, `w` wide and `h` high, stacked with `stock`: "boxes",
## "linen", "goods" or "files". Cardboard and cloth: a great deal of fuel.
func shelving(w := 2.0, h := 1.9, stock := "boxes", deep := 0.45) -> void:
	b.use(Color(0.36, 0.38, 0.4), 0, 0.45, 0.7)
	for x in [-1, 1]:
		for z in [-1, 1]: b.box(Vector3(x * (w * 0.5 - 0.02), h * 0.5, z * (deep * 0.5 - 0.02)), Vector3(0.04, h, 0.04), 0.003)
	var k := maxi(2, int(h / 0.45))
	for i in k + 1:
		var y := 0.12 + i * (h - 0.16) / k
		b.use(Color(0.5, 0.52, 0.54), 0, 0.45, 0.6).box(Vector3(0, y, 0), Vector3(w - 0.02, 0.025, deep - 0.02), 0.003)
		if i == k: break
		var x := -w * 0.5 + 0.06
		var room := (h - 0.16) / k - 0.05
		while x < w * 0.5 - 0.16:
			var run := minf(rng.randf_range(0.2, 0.46), w * 0.5 - 0.05 - x)
			var bh := room * rng.randf_range(0.55, 0.98)
			match stock:
				"linen":
					var n := maxi(1, int(bh / 0.06))
					for j in n: b.use(Color(0.86, 0.87, 0.88).darkened(rng.randf() * 0.1).lerp(Color(0.6, 0.76, 0.8), 0.5 if (j + i) % 4 == 0 else 0.0), 6, 0.95).box(Vector3(x + run * 0.5, y + 0.02 + (j + 0.5) * bh / n, 0), Vector3(run - 0.02, bh / n - 0.006, deep - 0.1), 0.012)
				"goods":
					var col: Color = pick([Color(0.75, 0.74, 0.7), Color(0.12, 0.13, 0.15), Color(0.6, 0.14, 0.1), Color(0.14, 0.3, 0.55), Color(0.8, 0.62, 0.1)])
					b.use(col, 0, 0.5).box(Vector3(x + run * 0.5, y + 0.014 + bh * 0.5, 0), Vector3(run - 0.03, bh, deep - 0.12), 0.01)
					b.use(Color(0.92, 0.92, 0.9), 0, 0.6).box(Vector3(x + run * 0.5, y + 0.014 + bh * 0.5, deep * 0.5 - 0.058), Vector3(run * 0.6, bh * 0.45, 0.002), 0.0)
				"files":
					var n := maxi(1, int(run / 0.07))
					for j in n: b.use(pick([Color(0.1, 0.12, 0.3), Color(0.4, 0.08, 0.06), Color(0.1, 0.1, 0.1), Color(0.1, 0.3, 0.16)]), 0, 0.6).box(Vector3(x + (j + 0.5) * run / n, y + 0.014 + room * 0.44, -0.02), Vector3(run / n - 0.006, room * 0.88, deep - 0.16), 0.003)
				_:
					b.use(Color(0.55, 0.42, 0.26).darkened(rng.randf() * 0.18), 18, 0.9).box(Vector3(x + run * 0.5, y + 0.014 + bh * 0.5, rng.randf_range(-0.02, 0.02)), Vector3(run - 0.02, bh, deep - 0.1), 0.006)
			x += run + rng.randf_range(0.0, 0.08)
	fuel(Vector3(-w * 0.5, 0.1, -deep * 0.5), Vector3(w * 0.5, h, deep * 0.5), 1.0, 290, 0.95)
	solid(Vector3(-w * 0.5, 0, -deep * 0.5), Vector3(w * 0.5, h, deep * 0.5))


## A hospital bed: steel frame on castors, foam mattress, blanket, a locker
## beside it and a drip stand. The head is at -z.
func hospital_bed(c := Color(0.55, 0.72, 0.78)) -> void:
	b.use(STEEL, 0, 0.35, 0.8)
	for x in [-1, 1]:
		b.tube(Vector3(x * 0.44, 0.5, -1.0), Vector3(x * 0.44, 0.5, 1.0), 0.02, 0.02, 8)
		for z in [-1, 1]:
			b.cyl(Vector3(x * 0.44, 0.27, z * 0.92), 0.018, 0.46, 8)
			b.use(Color(0.08, 0.08, 0.09), 0, 0.6).cyl(Vector3(x * 0.44, 0.05, z * 0.92), 0.05, 0.035, 12)
			b.use(STEEL, 0, 0.35, 0.8)
	for z in [-1.02, 1.02]:
		var top := 1.05 if z < 0.0 else 0.85
		for x in [-1, 1]: b.cyl(Vector3(x * 0.44, (0.5 + top) * 0.5, z), 0.018, top - 0.5, 8)
		b.tube(Vector3(-0.44, top, z), Vector3(0.44, top, z), 0.018, 0.018, 8)
		b.use(Color(0.8, 0.8, 0.78), 0, 0.5).box(Vector3(0, (0.56 + top) * 0.5, z), Vector3(0.82, top - 0.62, 0.02), 0.006)
		b.use(STEEL, 0, 0.35, 0.8)
	b.use(Color(0.86, 0.87, 0.88), 6, 0.95).box(Vector3(0, 0.6, 0), Vector3(0.86, 0.14, 1.96), 0.04)
	b.use(c, 6, 0.95).box(Vector3(0, 0.665, 0.3), Vector3(0.9, 0.06, 1.34), 0.03)
	b.use(Color(0.9, 0.9, 0.9), 6, 0.95).box(Vector3(0, 0.7, -0.76), Vector3(0.56, 0.09, 0.36), 0.04)
	fuel(Vector3(-0.45, 0.4, -1.0), Vector3(0.45, 0.75, 1.0), 0.85, 290, 1.0)
	solid(Vector3(-0.47, 0, -1.05), Vector3(0.47, 0.68, 1.05))
	# bedside locker
	b.use(Color(0.78, 0.74, 0.66), 7, 0.5).box(Vector3(0.78, 0.4, -0.78), Vector3(0.42, 0.8, 0.42), 0.012)
	b.use(Color(0.6, 0.56, 0.5), 7, 0.5).box(Vector3(0.78, 0.55, -0.565), Vector3(0.36, 0.2, 0.006), 0.0)
	b.use(Color(0.86, 0.9, 0.92), 0, 0.1).cyl(Vector3(0.72, 0.87, -0.8), 0.035, 0.14, 12)
	fuel(Vector3(0.57, 0, -0.99), Vector3(0.99, 0.8, -0.57), 0.5, 320, 0.8)
	solid(Vector3(0.57, 0, -0.99), Vector3(0.99, 0.8, -0.57))
	# drip stand
	b.use(STEEL, 0, 0.3, 0.9).cyl(Vector3(-0.7, 0.95, -0.85), 0.012, 1.9, 8)
	for a in 5: b.tube(Vector3(-0.7, 0.04, -0.85), Vector3(-0.7 + cos(a * 1.257) * 0.22, 0.03, -0.85 + sin(a * 1.257) * 0.22), 0.012, 0.012, 6)
	b.tube(Vector3(-0.8, 1.88, -0.85), Vector3(-0.6, 1.88, -0.85), 0.008, 0.008, 6)
	b.use(Color(0.85, 0.9, 0.92), 0, 0.12).box(Vector3(-0.79, 1.7, -0.85), Vector3(0.1, 0.24, 0.035), 0.02)


## The curtain round a bed space: a rail under the ceiling and the cloth
## drawn part of the way. `w` along x.
func bed_screen(w := 2.2, c := Color(0.5, 0.66, 0.6)) -> void:
	b.use(STEEL, 0, 0.35, 0.8).tube(Vector3(-w * 0.5, 2.05, 0), Vector3(w * 0.5, 2.05, 0), 0.012, 0.012, 6)
	for x in [-w * 0.5, w * 0.5]: b.tube(Vector3(x, 2.05, 0), Vector3(x, 2.6, 0), 0.008, 0.008, 6)
	var run := w * rng.randf_range(0.35, 0.6)
	var n := int(run / 0.09)
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * run / n
		b.use(c.darkened(0.1 * (i % 2)), 6, 0.95).box(Vector3(x, 1.18, 0.018 * (1 if i % 2 == 0 else -1)), Vector3(run / n + 0.01, 1.7, 0.03), 0.012)
	fuel(Vector3(-w * 0.5, 0.35, -0.1), Vector3(-w * 0.5 + run, 2.0, 0.1), 0.5, 250, 0.9)


## A reception desk or a shop counter: a solid front, a worktop, a screen and a keyboard.
func reception(w := 2.4, c := Color(0.3, 0.42, 0.5)) -> void:
	b.use(c, 0, 0.5).box(Vector3(0, 0.52, 0.28), Vector3(w, 1.04, 0.06), 0.008)
	b.use(Color(0.8, 0.78, 0.72), 7, 0.4).box(Vector3(0, 1.06, 0.2), Vector3(w + 0.06, 0.04, 0.3), 0.008)
	b.box(Vector3(0, 0.74, -0.08), Vector3(w, 0.035, 0.62), 0.006)
	for x in [-1, 1]: b.use(c.darkened(0.15), 0, 0.5).box(Vector3(x * (w * 0.5 - 0.02), 0.37, -0.06), Vector3(0.04, 0.74, 0.66), 0.006)
	b.use(Color(0.02, 0.02, 0.025), 0, 0.3).box(Vector3(-w * 0.2, 1.0, -0.05), Vector3(0.5, 0.32, 0.03), 0.006)
	b.use(Color(0.25, 0.4, 0.6), 21, 0.1, 0.0, 0.7).box(Vector3(-w * 0.2, 1.0, -0.067), Vector3(0.47, 0.28, 0.002), 0.0)
	b.use(Color(0.05, 0.05, 0.055), 0, 0.4).box(Vector3(-w * 0.2, 0.8, -0.05), Vector3(0.06, 0.12, 0.05), 0.004)
	b.box(Vector3(-w * 0.2, 0.765, -0.24), Vector3(0.4, 0.016, 0.13), 0.004)
	b.use(Color(0.85, 0.84, 0.8), 18, 0.8).box(Vector3(w * 0.25, 0.77, -0.12), Vector3(0.3, 0.05, 0.22), 0.004)
	fuel(Vector3(-w * 0.5, 0, -0.38), Vector3(w * 0.5, 1.05, 0.32), 0.7, 320, 0.85)
	solid(Vector3(-w * 0.5, 0, -0.39), Vector3(w * 0.5, 1.06, 0.33))


## A row of `n` linked waiting-room seats, facing +z.
func seats(n := 3, c := Color(0.16, 0.3, 0.42)) -> void:
	var w := n * 0.55
	b.use(Color(0.2, 0.21, 0.23), 0, 0.4, 0.7)
	b.box(Vector3(0, 0.36, -0.02), Vector3(w, 0.04, 0.05), 0.004)
	for x in [-w * 0.5 + 0.1, w * 0.5 - 0.1]:
		b.box(Vector3(x, 0.18, -0.02), Vector3(0.04, 0.36, 0.04), 0.004)
		b.box(Vector3(x, 0.015, 0.0), Vector3(0.05, 0.03, 0.5), 0.004)
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * 0.55
		b.use(c, 8, 0.9).box(Vector3(x, 0.43, 0.03), Vector3(0.48, 0.07, 0.44), 0.03)
		b.at(t * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(x, 0.72, -0.2)))
		b.box(Vector3.ZERO, Vector3(0.48, 0.44, 0.06), 0.03)
		b.at(t)
	fuel(Vector3(-w * 0.5, 0.3, -0.25), Vector3(w * 0.5, 0.95, 0.25), 0.55, 300, 0.85)
	solid(Vector3(-w * 0.5, 0, -0.26), Vector3(w * 0.5, 0.5, 0.26))


## A clothes rail, `w` long, hung full. Nothing in a shop burns faster.
func rack(w := 1.8) -> void:
	b.use(STEEL, 0, 0.3, 0.9)
	for x in [-1, 1]:
		b.cyl(Vector3(x * w * 0.5, 0.78, 0), 0.016, 1.56, 8)
		b.tube(Vector3(x * w * 0.5, 0.02, -0.28), Vector3(x * w * 0.5, 0.02, 0.28), 0.016, 0.016, 6)
	b.tube(Vector3(-w * 0.5, 1.55, 0), Vector3(w * 0.5, 1.55, 0), 0.014, 0.014, 8)
	var x := -w * 0.5 + 0.06
	while x < w * 0.5 - 0.06:
		var th := rng.randf_range(0.035, 0.07)
		var ln := rng.randf_range(0.6, 1.1)
		var col: Color = pick([Color(0.12, 0.14, 0.22), Color(0.5, 0.1, 0.1), Color(0.8, 0.78, 0.72), Color(0.2, 0.3, 0.24), Color(0.1, 0.1, 0.1), Color(0.55, 0.45, 0.3), Color(0.3, 0.4, 0.6)])
		b.use(col, 6, 0.95).box(Vector3(x + th * 0.5, 1.5 - ln * 0.5, 0), Vector3(th, ln, rng.randf_range(0.38, 0.48)), 0.014)
		x += th + 0.008
	fuel(Vector3(-w * 0.5, 0.4, -0.25), Vector3(w * 0.5, 1.55, 0.25), 0.9, 240, 1.0)
	solid(Vector3(-w * 0.5, 0, -0.24), Vector3(w * 0.5, 1.56, 0.24))


## A low display table piled with folded stock.
func display_table(w := 1.4, d := 0.8) -> void:
	b.use(pick(WOOD), 7, 0.4).box(Vector3(0, 0.7, 0), Vector3(w, 0.05, d), 0.01)
	for x in [-1, 1]: for z in [-1, 1]: b.box(Vector3(x * (w * 0.5 - 0.06), 0.34, z * (d * 0.5 - 0.06)), Vector3(0.06, 0.68, 0.06), 0.006)
	var nx := int(w / 0.34)
	for i in nx:
		for k in 2:
			var n := rng.randi_range(2, 5)
			var col: Color = pick([Color(0.14, 0.18, 0.3), Color(0.7, 0.68, 0.62), Color(0.45, 0.12, 0.1), Color(0.2, 0.32, 0.26), Color(0.1, 0.1, 0.11)])
			for j in n: b.use(col.darkened(rng.randf() * 0.1), 6, 0.95).box(Vector3(-w * 0.5 + 0.2 + i * (w - 0.4) / maxf(1.0, nx - 1.0), 0.745 + j * 0.04, (k - 0.5) * d * 0.5), Vector3(0.28, 0.038, 0.3), 0.01)
	fuel(Vector3(-w * 0.5, 0.3, -d * 0.5), Vector3(w * 0.5, 0.95, d * 0.5), 0.8, 260, 0.95)
	solid(Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0.78, d * 0.5))


## A bench for the middle of a concourse, and a planter to go at the end of it.
func bench(w := 1.8) -> void:
	b.use(Color(0.2, 0.21, 0.23), 0, 0.45, 0.7)
	for x in [-1, 1]: b.box(Vector3(x * (w * 0.5 - 0.15), 0.2, 0), Vector3(0.06, 0.4, 0.42), 0.006)
	for i in 4: b.use(Color(0.5, 0.34, 0.18), 7, 0.5).box(Vector3(0, 0.43, -0.165 + i * 0.11), Vector3(w, 0.04, 0.095), 0.008)
	fuel(Vector3(-w * 0.5, 0.3, -0.2), Vector3(w * 0.5, 0.48, 0.2), 0.4, 340, 0.7)
	solid(Vector3(-w * 0.5, 0, -0.22), Vector3(w * 0.5, 0.45, 0.22))


func planter() -> void:
	b.use(Color(0.5, 0.49, 0.46), 10, 0.9).box(Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.8), 0.03)
	b.use(Color(0.12, 0.09, 0.06), 12, 1.0).box(Vector3(0, 0.6, 0), Vector3(0.7, 0.02, 0.7), 0.0)
	for i in 7:
		var a := i * 0.9
		var s := rng.randf_range(0.2, 0.34)
		b.use(Color(0.1, 0.24, 0.08).darkened(rng.randf() * 0.2), 17, 1.0).ball(Vector3(cos(a) * 0.16, 0.78 + rng.randf() * 0.3, sin(a) * 0.16), Vector3(s, s, s), 10, 7)
	fuel(Vector3(-0.3, 0.6, -0.3), Vector3(0.3, 1.2, 0.3), 0.3, 330, 0.6)
	solid(Vector3(-0.4, 0, -0.4), Vector3(0.4, 0.62, 0.4))


## A round café table with two chairs.
func cafe_table() -> void:
	b.use(Color(0.2, 0.21, 0.23), 0, 0.4, 0.7).cyl(Vector3(0, 0.36, 0), 0.03, 0.72, 10)
	b.cyl(Vector3(0, 0.015, 0), 0.22, 0.03, 18)
	b.use(Color(0.8, 0.78, 0.74), 0, 0.3).cyl(Vector3(0, 0.735, 0), 0.38, 0.03, 28)
	b.use(Color(0.9, 0.9, 0.88), 0, 0.15).cyl(Vector3(0.1, 0.78, 0.05), 0.04, 0.06, 12)
	fuel(Vector3(-0.35, 0.5, -0.35), Vector3(0.35, 0.76, 0.35), 0.35, 330, 0.7)
	solid(Vector3(-0.3, 0, -0.3), Vector3(0.3, 0.75, 0.3))
	var base := t
	for s in [-1, 1]:
		t = base * Transform3D(Basis(Vector3.UP, (0.0 if s < 0 else PI) + rng.randf_range(-0.25, 0.25)), Vector3(0, 0, s * 0.62))
		b.at(t)
		_chair(Color(0.18, 0.18, 0.2))
	t = base
	b.at(t)


## Toilet cubicles along a wall: `n` of them, partitions and doors, a pan in each.
func cubicles(n := 2) -> void:
	var w := 0.9
	var base := t
	for i in n:
		var x := (i - (n - 1) * 0.5) * w
		b.use(Color(0.28, 0.4, 0.46), 0, 0.5)
		b.box(Vector3(x - w * 0.5, 1.05, 0.3), Vector3(0.03, 1.8, 1.5), 0.004)
		if i == n - 1: b.box(Vector3(x + w * 0.5, 1.05, 0.3), Vector3(0.03, 1.8, 1.5), 0.004)
		b.use(Color(0.34, 0.47, 0.53), 0, 0.5).box(Vector3(x + 0.1, 1.05, 1.04), Vector3(0.62, 1.8, 0.03), 0.004)
		b.use(STEEL, 0, 0.3, 0.9).box(Vector3(x - 0.16, 1.0, 1.065), Vector3(0.03, 0.1, 0.02), 0.004)
		t = base * Transform3D(Basis(), Vector3(x, 0, -0.18))
		b.at(t)
		toilet()
	t = base
	b.at(t)
	solid(Vector3(-n * w * 0.5, 0, -0.45), Vector3(n * w * 0.5, 1.95, 1.06))


## Oxygen cylinders chained in a rack against the wall. What they do in a
## fire is the game's business; this is what they look like.
func cylinder_rack(n := 4) -> void:
	var w := n * 0.3 + 0.1
	b.use(Color(0.25, 0.26, 0.28), 0, 0.45, 0.7)
	b.box(Vector3(0, 0.04, 0), Vector3(w, 0.08, 0.36), 0.006)
	b.box(Vector3(0, 1.0, -0.16), Vector3(w, 0.05, 0.04), 0.004)
	for i in n:
		var x := -w * 0.5 + 0.2 + i * 0.3
		b.use(Color(0.08, 0.09, 0.1), 0, 0.4, 0.5).cyl(Vector3(x, 0.72, 0), 0.115, 1.28, 18)
		b.use(Color(0.9, 0.9, 0.88), 0, 0.4, 0.3).cyl(Vector3(x, 1.41, 0), 0.115, 0.1, 18, 0.04)
		b.use(Color(0.6, 0.5, 0.2), 0, 0.35, 0.8).cyl(Vector3(x, 1.5, 0), 0.03, 0.1, 10)
		b.cyl(Vector3(x, 1.56, 0), 0.05, 0.025, 10)
	b.use(STEEL, 0, 0.3, 0.9).box(Vector3(0, 1.02, 0.125), Vector3(w, 0.014, 0.01), 0.0)
	solid(Vector3(-w * 0.5, 0, -0.18), Vector3(w * 0.5, 1.6, 0.18))


## A steel trolley: dressings in a ward, cups in a café.
func trolley() -> void:
	b.use(STEEL, 0, 0.3, 0.9)
	for x in [-1, 1]:
		for z in [-1, 1]:
			b.cyl(Vector3(x * 0.3, 0.45, z * 0.2), 0.012, 0.82, 8)
			b.use(Color(0.08, 0.08, 0.09), 0, 0.6).cyl(Vector3(x * 0.3, 0.035, z * 0.2), 0.035, 0.03, 10)
			b.use(STEEL, 0, 0.3, 0.9)
	for y in [0.3, 0.84]: b.box(Vector3(0, y, 0), Vector3(0.64, 0.02, 0.44), 0.006)
	b.use(Color(0.88, 0.88, 0.86), 6, 0.9).box(Vector3(-0.1, 0.89, 0.02), Vector3(0.3, 0.08, 0.24), 0.02)
	b.use(Color(0.2, 0.4, 0.6), 0, 0.3).box(Vector3(0.18, 0.9, -0.06), Vector3(0.12, 0.1, 0.12), 0.01)
	fuel(Vector3(-0.3, 0.25, -0.2), Vector3(0.3, 0.95, 0.2), 0.3, 320, 0.6)
	solid(Vector3(-0.32, 0, -0.22), Vector3(0.32, 0.86, 0.22))


## A drinks machine: a lit front, a steel case, and a compressor that can start a fire on its own.
func vending(c := Color(0.55, 0.08, 0.06)) -> void:
	b.use(Color(0.12, 0.12, 0.13), 0, 0.45, 0.4).box(Vector3(0, 0.92, 0), Vector3(0.95, 1.84, 0.8), 0.02)
	b.use(c, 21, 0.3, 0.0, 0.9).box(Vector3(-0.1, 1.05, 0.402), Vector3(0.62, 1.4, 0.004), 0.0)
	b.use(Color(0.03, 0.03, 0.035), 0, 0.3).box(Vector3(0.34, 1.1, 0.402), Vector3(0.16, 0.5, 0.006), 0.004)
	b.box(Vector3(-0.1, 0.22, 0.402), Vector3(0.5, 0.16, 0.006), 0.004)
	fuel(Vector3(-0.45, 0.1, -0.38), Vector3(0.45, 1.8, 0.38), 0.6, 330, 0.8)
	solid(Vector3(-0.475, 0, -0.4), Vector3(0.475, 1.84, 0.4))


## A shop display of televisions and boxed sets on a wall unit.
func tv_wall(w := 2.4) -> void:
	b.use(Color(0.14, 0.15, 0.17), 0, 0.5).box(Vector3(0, 1.0, -0.14), Vector3(w, 2.0, 0.04), 0.004)
	b.box(Vector3(0, 0.25, 0.05), Vector3(w, 0.5, 0.42), 0.01)
	var n := maxi(1, int(w / 1.15))
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w / n)
		b.use(Color(0.02, 0.02, 0.025), 0, 0.25).box(Vector3(x, 1.25, -0.09), Vector3(w / n - 0.12, 0.58, 0.035), 0.008)
		b.use(pick([Color(0.2, 0.36, 0.6), Color(0.5, 0.3, 0.2), Color(0.2, 0.5, 0.36)]), 21, 0.1, 0.0, 1.1).box(Vector3(x, 1.25, -0.071), Vector3(w / n - 0.16, 0.53, 0.002), 0.0)
		b.use(Color(0.5, 0.4, 0.26), 18, 0.9).box(Vector3(x, 0.72, 0.02), Vector3(w / n - 0.3, 0.42, 0.26), 0.006)
	fuel(Vector3(-w * 0.5, 0, -0.16), Vector3(w * 0.5, 1.6, 0.26), 0.85, 300, 0.9)
	solid(Vector3(-w * 0.5, 0, -0.16), Vector3(w * 0.5, 2.0, 0.26))
