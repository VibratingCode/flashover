class_name Street
extends Node3D
## Everything outside the house: yard, road, neighbours, engine company and ambulance.

var body: StaticBody3D
var truck_xf := Transform3D(Basis(), Vector3(-3.2, 0, 15.4))
var pump_pos := Vector3.ZERO
var tool_pos := Vector3.ZERO
var hydrant_pos := Vector3(8.6, 0, 12.35)
var triage_pos := Vector3(3.6, 0, 12.6)
var figures: Array[Figure] = []
var ground_mat: ShaderMaterial
var truck_mat: ShaderMaterial
var grass: MultiMeshInstance3D
var _t := 0.0
var floods := 1.0
var exposure := 1.0


func _solid(a: Vector3, b: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = (b - a).abs()
	s.shape = bx
	s.position = (a + b) * 0.5
	body.add_child(s)


func build(wet: float, sd: int, half: Vector2, pit := Rect2()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	body = StaticBody3D.new()
	add_child(body)
	ground_mat = Looks.make("surface")
	ground_mat.set_shader_parameter("ground_wet", wet)
	truck_mat = Looks.body(0.0, 1.0)
	RenderingServer.global_shader_parameter_set("truck_pos", truck_xf.origin)
	var ground_mat2 := Looks.body(0.0, 1.0)
	var g := MeshBatch.new()
	g.ext = 1.0
	if pit.size.x > 0.0: # a cellar needs the earth taken out from under the house
		_solid(Vector3(-80, -1, -60), Vector3(80, 0, pit.position.y))
		_solid(Vector3(-80, -1, pit.end.y), Vector3(80, 0, 60))
		_solid(Vector3(-80, -1, pit.position.y), Vector3(pit.position.x, 0, pit.end.y))
		_solid(Vector3(pit.end.x, -1, pit.position.y), Vector3(80, 0, pit.end.y))
	else:
		_solid(Vector3(-80, -1, -60), Vector3(80, 0, 60))
	var drive_x := 4.25 if half.x > 6.9 and half.y > 4.9 else 9.6
	# ground is laid as strips so nothing overlaps
	g.use(Color(0.13, 0.19, 0.07), 12, 1.0)
	_ground(g, -60, 60, -50, -10.2)
	for r in [[-60.0, drive_x - 1.9], [drive_x + 1.9, 60.0]]:
		g.use(Color(0.13, 0.19, 0.07), 12, 1.0)
		_ground(g, r[0], r[1], -10.2, 11.0)
	g.use(Color(0.5, 0.49, 0.46), 10, 0.9)
	_ground(g, drive_x - 1.9, drive_x + 1.9, half.y + 0.1, 12.9)
	g.use(Color(0.13, 0.19, 0.07), 12, 1.0)
	_ground(g, drive_x - 1.9, drive_x + 1.9, -10.2, half.y + 0.1)
	g.use(Color(0.52, 0.51, 0.48), 10, 0.9)
	_ground(g, -60, drive_x - 1.9, 11.0, 12.9)
	_ground(g, drive_x + 1.9, 60, 11.0, 12.9)
	for x in range(-40, 41): g.use(Color(0.2, 0.2, 0.19), 0, 1.0).slab(Vector3(x * 1.5 - 0.01, 0, 11.0), Vector3(x * 1.5 + 0.01, 0.003, 12.9))
	g.use(Color(0.55, 0.54, 0.5), 10, 0.9).slab(Vector3(-60, -0.15, 12.9), Vector3(60, 0.02, 13.1), 0.0)
	g.use(Color(0.13, 0.13, 0.135), 11, 0.9)
	_ground(g, -60, 60, 13.1, 21.5, -0.0)
	g.use(Color(0.62, 0.5, 0.12), 11, 0.8)
	for s in [-0.1, 0.1]: g.slab(Vector3(-60, 0, 17.3 + s - 0.05), Vector3(60, 0.004, 17.3 + s + 0.05))
	g.use(Color(0.52, 0.51, 0.48), 10, 0.9)
	g.slab(Vector3(-60, -0.15, 21.5), Vector3(60, 0.02, 23.4))
	g.use(Color(0.13, 0.19, 0.07), 12, 1.0)
	_ground(g, -60, 60, 23.4, 60)
	add_child(g.instance(ground_mat))
	# front walk
	var w := MeshBatch.new()
	var walk_x := -0.5 if half.y > 4.9 else -2.0
	for i in 7: w.use(Color(0.5, 0.48, 0.44), 10, 0.9).box(Vector3(walk_x, 0.012, half.y + 2.4 + i * 0.68), Vector3(1.25, 0.05, 0.6), 0.015)
	_yard(w, rng, half, drive_x)
	_neighbours(w, rng)
	_hydrant(w)
	add_child(w.instance(ground_mat2))
	_grass(rng, half, drive_x, walk_x)
	_truck()
	_ambulance()
	_people()


func _ground(g: MeshBatch, x0: float, x1: float, z0: float, z1: float, y := 0.0) -> void:
	g.quad(Vector3(x0, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1))


func _tree(b: MeshBatch, p: Vector3, h: float, rng: RandomNumberGenerator, solid := true) -> void:
	b.use(Color(0.24, 0.17, 0.11), 16, 1.0)
	b.tube(p, p + Vector3(0.1, h * 0.45, 0), 0.22, 0.14, 10)
	for i in 6:
		var a := i * 1.1 + rng.randf()
		var q := p + Vector3(0.1, h * (0.34 + 0.03 * i), 0)
		b.use(Color(0.24, 0.17, 0.11), 16, 1.0).tube(q, q + Vector3(cos(a) * h * 0.22, h * 0.22, sin(a) * h * 0.22), 0.08, 0.03, 6)
	for i in 13:
		var a := i * 2.4
		var r := h * 0.24 * sqrt((i + 1) / 13.0)
		var c := p + Vector3(cos(a) * r, h * (0.62 + 0.26 * rng.randf()), sin(a) * r)
		var s := h * rng.randf_range(0.12, 0.19)
		b.use(Color(0.1, 0.19, 0.06).lightened(rng.randf() * 0.06), 17, 1.0).ball(c, Vector3(s, s * 0.78, s), 12, 8)
	if solid: _solid(p - Vector3(0.22, 0, 0.22), p + Vector3(0.22, 3, 0.22))


func _yard(b: MeshBatch, rng: RandomNumberGenerator, half: Vector2, drive_x: float) -> void:
	_tree(b, Vector3(-9.4, 0, 8.6), 6.8, rng)
	_tree(b, Vector3(-13.5, 0, -6.5), 8.2, rng)
	_tree(b, Vector3(12.8, 0, -8.4), 7.4, rng)
	_tree(b, Vector3(1.5, 0, -14.0), 8.5, rng)
	# foundation shrubs
	for i in 9:
		var x := -half.x + 0.5 + i * 0.62
		if absf(x - (-0.5)) < 1.6 or x > drive_x - 2.2: continue
		var s := rng.randf_range(0.28, 0.42)
		b.use(Color(0.1, 0.2, 0.07), 17, 1.0).ball(Vector3(x, s * 0.8, half.y + 0.75), Vector3(s, s, s), 12, 8)
	# side and back fence
	for side in [-15.6, 15.6]:
		for i in 13:
			var z := -14.0 + i * 1.8
			if z > 7.5: continue
			b.use(Color(0.4, 0.31, 0.21), 7, 0.9).box(Vector3(side, 0.85, z), Vector3(0.1, 1.7, 0.1), 0.006)
			for k in 11: b.use(Color(0.44, 0.34, 0.23).darkened(rng.randf() * 0.15), 7, 0.9).box(Vector3(side, 0.82, z + 0.09 + k * 0.163), Vector3(0.022, 1.56, 0.15), 0.0)
		_solid(Vector3(side - 0.08, 0, -14), Vector3(side + 0.08, 1.8, 7.7))
	for i in 17:
		for k in 11: b.use(Color(0.44, 0.34, 0.23).darkened(rng.randf() * 0.15), 7, 0.9).box(Vector3(-15.5 + i * 1.83 + k * 0.166, 0.82, -14.6), Vector3(0.155, 1.56, 0.022), 0.0)
	_solid(Vector3(-15.6, 0, -14.7), Vector3(15.6, 1.8, -14.5))
	# mailbox and bins
	var mx := drive_x - 2.5
	b.use(Color(0.4, 0.31, 0.21), 7, 0.9).box(Vector3(mx, 0.5, 10.7), Vector3(0.09, 1.0, 0.09), 0.006)
	b.use(Color(0.08, 0.1, 0.13), 0, 0.35, 0.5).box(Vector3(mx, 1.1, 10.7), Vector3(0.2, 0.22, 0.46), 0.05)
	b.use(Color(0.5, 0.05, 0.03), 0, 0.4).box(Vector3(mx + 0.12, 1.2, 10.75), Vector3(0.012, 0.18, 0.06), 0.002)
	for i in 2:
		var bx := half.x + 0.8
		b.use([Color(0.05, 0.16, 0.08), Color(0.05, 0.1, 0.22)][i], 0, 0.5).box(Vector3(bx, 0.5, 2.6 + i * 0.8), Vector3(0.6, 0.95, 0.62), 0.04)
		b.box(Vector3(bx, 1.0, 2.6 + i * 0.8), Vector3(0.66, 0.07, 0.7), 0.025)
		_solid(Vector3(bx - 0.3, 0, 2.3 + i * 0.8), Vector3(bx + 0.3, 1.0, 2.9 + i * 0.8))
	# street lamps and poles
	for x in [-16.0, 14.0]:
		b.use(Color(0.12, 0.13, 0.13), 0, 0.5, 0.7).cyl(Vector3(x, 2.9, 22.3), 0.08, 5.8, 12, 0.05)
		b.tube(Vector3(x, 5.75, 22.3), Vector3(x, 5.95, 20.7), 0.045, 0.04, 8)
		b.box(Vector3(x, 5.93, 20.4), Vector3(0.28, 0.1, 0.7), 0.03)
		b.use(Color(1.0, 0.72, 0.4), 0, 0.5, 0.0, 9.0).box(Vector3(x, 5.875, 20.4), Vector3(0.2, 0.015, 0.5), 0.0)
	for x in [-30.0, -8.0, 18.0, 42.0]:
		b.use(Color(0.23, 0.17, 0.12), 16, 1.0).cyl(Vector3(x, 4.2, 24.4), 0.14, 8.4, 10, 0.1)
		b.box(Vector3(x, 7.8, 24.4), Vector3(0.12, 0.12, 2.0), 0.0)
	b.use(Color(0.01, 0.01, 0.01), 0, 0.8)
	for seg in [[-30.0, -8.0], [-8.0, 18.0], [18.0, 42.0]]:
		for z in [-0.85, 0.85]:
			var last := Vector3(seg[0], 7.9, 24.4 + z)
			for i in range(1, 11):
				var u := i / 10.0
				var p := Vector3(lerpf(seg[0], seg[1], u), 7.9 - 0.7 * (1.0 - pow(2.0 * u - 1.0, 2.0)), 24.4 + z)
				b.tube(last, p, 0.012, 0.012, 4, false)
				last = p


func _neighbours(b: MeshBatch, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.5, 0.46, 0.38), Color(0.34, 0.4, 0.44), Color(0.52, 0.5, 0.48), Color(0.4, 0.26, 0.2), Color(0.42, 0.46, 0.38)]
	var i := 0
	for d in [[-27.0, -1.0, 0], [27.5, -1.0, 0], [-24.0, 32.5, 1], [-4.0, 32.5, 1], [16.0, 32.5, 1], [37.0, 32.5, 1], [-46.0, -1.0, 0], [47.0, -1.0, 0], [-10.0, -30.0, 0], [14.0, -31.0, 0]]:
		var c: Color = cols[i % 5]
		var two := i % 3 != 1
		var h := 5.6 if two else 2.9
		var s := Vector3(11.5 + rng.randf() * 2.0, h, 8.5)
		var p := Vector3(d[0], h * 0.5, d[1])
		var f := -1.0 if d[2] == 1 else 1.0
		b.use(c, 2, 0.8).box(p, s, 0.0)
		b.use(Color(0.16, 0.16, 0.17), 4, 0.95)
		var y := h
		var e := s * 0.5 + Vector3(0.4, 0, 0.5)
		var x0: float = d[0] - e.x
		var x1: float = d[0] + e.x
		b.quad(Vector3(x0, y - 0.2, d[1] + e.z), Vector3(x0, y + 2.1, d[1]), Vector3(x1, y + 2.1, d[1]), Vector3(x1, y - 0.2, d[1] + e.z))
		b.quad(Vector3(x1, y - 0.2, d[1] - e.z), Vector3(x1, y + 2.1, d[1]), Vector3(x0, y + 2.1, d[1]), Vector3(x0, y - 0.2, d[1] - e.z))
		b.use(c, 2, 0.8)
		b.tri(Vector3(x0 + 0.4, y, d[1] - s.z * 0.5), Vector3(x0 + 0.4, y + 1.9, d[1]), Vector3(x0 + 0.4, y, d[1] + s.z * 0.5))
		b.tri(Vector3(x1 - 0.4, y, d[1] + s.z * 0.5), Vector3(x1 - 0.4, y + 1.9, d[1]), Vector3(x1 - 0.4, y, d[1] - s.z * 0.5))
		for fl in (2 if two else 1):
			for k in 4:
				var wx: float = d[0] - s.x * 0.5 + s.x * (k + 0.5) / 4.0
				if fl == 0 and k == 2:
					b.use(Color(0.2, 0.09, 0.06), 7, 0.5).box(Vector3(wx, 1.05, d[1] + f * s.z * 0.5), Vector3(1.0, 2.1, 0.1), 0.01)
					continue
				var lit := rng.randf() < 0.42
				b.use(Color(0.85, 0.84, 0.8), 0, 0.5).box(Vector3(wx, 1.5 + fl * 2.75, d[1] + f * s.z * 0.5), Vector3(1.55, 1.35, 0.08), 0.01)
				b.use(Color(1.0, 0.72, 0.4) if lit else Color(0.02, 0.025, 0.03), 0, 0.08, 0.0, rng.randf_range(0.5, 1.5) if lit else 0.0).box(Vector3(wx, 1.5 + fl * 2.75, d[1] + f * (s.z * 0.5 + 0.03)), Vector3(1.35, 1.15, 0.05), 0.0)
				b.use(Color(0.85, 0.84, 0.8), 0, 0.5).box(Vector3(wx, 1.5 + fl * 2.75, d[1] + f * (s.z * 0.5 + 0.05)), Vector3(0.04, 1.15, 0.04), 0.0)
		_solid(p - s * 0.5, p + s * 0.5)
		if d[2] == 1: _tree(b, Vector3(d[0] + 8.0, 0, 27.0), rng.randf_range(5.5, 8.0), rng, false)
		i += 1


func _hydrant(b: MeshBatch) -> void:
	var p := hydrant_pos
	b.use(Color(0.62, 0.45, 0.04), 0, 0.45, 0.2)
	b.cyl(p + Vector3(0, 0.05, 0), 0.17, 0.1, 18)
	b.cyl(p + Vector3(0, 0.36, 0), 0.105, 0.6, 18)
	b.cyl(p + Vector3(0, 0.62, 0), 0.14, 0.05, 18)
	b.ball(p + Vector3(0, 0.66, 0), Vector3(0.115, 0.12, 0.115))
	b.cyl(p + Vector3(0, 0.81, 0), 0.03, 0.07, 6)
	b.use(Color(0.75, 0.74, 0.7), 0, 0.4, 0.4)
	for s in [-1, 1]: b.tube(p + Vector3(s * 0.08, 0.46, 0), p + Vector3(s * 0.19, 0.46, 0), 0.055, 0.055, 12)
	b.tube(p + Vector3(0, 0.42, 0.08), p + Vector3(0, 0.42, 0.22), 0.075, 0.075, 14)
	_solid(p - Vector3(0.15, 0, 0.15), p + Vector3(0.15, 0.8, 0.15))
	# triage tarp
	b.use(Color(0.5, 0.12, 0.05), 6, 0.8).box(triage_pos + Vector3(0, 0.035, 0), Vector3(3.0, 0.02, 1.6), 0.004)
	b.use(Color(0.85, 0.83, 0.75), 6, 0.8)
	b.box(triage_pos + Vector3(0, 0.046, 0), Vector3(0.7, 0.004, 0.2), 0.0)
	b.box(triage_pos + Vector3(0, 0.046, 0), Vector3(0.2, 0.004, 0.7), 0.0)
	# cones
	for q in [Vector3(-10.5, 0, 14.0), Vector3(-10.8, 0, 15.8), Vector3(-10.2, 0, 17.4)]:
		b.use(Color(0.75, 0.2, 0.02), 0, 0.5).cyl(q + Vector3(0, 0.3, 0), 0.13, 0.56, 16, 0.025)
		b.box(q + Vector3(0, 0.02, 0), Vector3(0.36, 0.04, 0.36), 0.01)
		b.use(Color(0.9, 0.9, 0.9), 15, 0.3).cyl(q + Vector3(0, 0.34, 0), 0.098, 0.12, 16, 0.076, false)


func _grass(rng: RandomNumberGenerator, half: Vector2, drive_x: float, walk_x: float) -> void:
	var blade := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * 2.1
		var o := Vector3(cos(a), 0, sin(a)) * 0.03
		var s := Vector3(-sin(a), 0, cos(a)) * 0.012
		var tip := o * 2.2 + Vector3(0, 0.09 + 0.03 * k, 0)
		st.set_normal(Vector3(0, 1, 0))
		st.set_uv(Vector2(0, 0)); st.add_vertex(o - s)
		st.set_uv(Vector2(0, 0)); st.add_vertex(o + s)
		st.set_uv(Vector2(0, 1)); st.add_vertex(tip)
	st.commit(blade)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = blade
	var pts: Array[Transform3D] = []
	for i in 9000:
		var p := Vector3(rng.randf_range(-15.4, 15.4), 0, rng.randf_range(-13.0, 10.95))
		if absf(p.x) < half.x + 0.25 and absf(p.z) < half.y + 0.3: continue
		if absf(p.x - drive_x) < 2.0 and p.z > half.y: continue
		if absf(p.x - walk_x) < (1.45 if p.z < half.y + 2.0 else 0.7) and p.z > half.y: continue
		pts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), p))
	m.instance_count = pts.size()
	for i in pts.size(): m.set_instance_transform(i, pts[i])
	grass = MultiMeshInstance3D.new()
	grass.multimesh = m
	grass.material_override = Looks.make("grass")
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass)


func _wheel(b: MeshBatch, p: Vector3, r: float, w: float, base: Transform3D) -> void:
	b.at(base * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p))
	b.use(Color(0.02, 0.02, 0.02), 0, 0.92).cyl(Vector3.ZERO, r, w, 28)
	b.use(Color(0.6, 0.6, 0.62), 0, 0.22, 1.0).cyl(Vector3.ZERO, r * 0.62, w + 0.02, 22)
	b.use(Color(0.14, 0.14, 0.15), 0, 0.5, 0.8).cyl(Vector3.ZERO, r * 0.3, w + 0.06, 16)
	b.use(Color(0.7, 0.7, 0.72), 0, 0.2, 1.0)
	for i in 8: b.cyl(Vector3(cos(i * TAU / 8) * r * 0.45, 0, sin(i * TAU / 8) * r * 0.45), 0.022, w + 0.06, 6)
	b.at(base)


## Pumper: length along X, cab at +X, pump panel facing the house (-Z).
func _truck() -> void:
	var b := MeshBatch.new()
	var red := Color(0.42, 0.015, 0.012)
	var steel := Color(0.62, 0.63, 0.65)
	b.use(Color(0.05, 0.05, 0.055), 0, 0.6, 0.4).box(Vector3(0, 0.62, 0), Vector3(8.6, 0.28, 1.1), 0.02)
	# cab
	b.use(red, 0, 0.16, 0.1)
	b.box(Vector3(2.95, 1.32, 0), Vector3(2.7, 1.3, 2.36), 0.09)
	b.box(Vector3(2.8, 2.3, 0), Vector3(2.4, 0.85, 2.3), 0.12)
	b.use(Color(0.85, 0.85, 0.83), 0, 0.2, 0.0).box(Vector3(2.78, 2.72, 0), Vector3(2.42, 0.12, 2.32), 0.05)
	b.use(Color(0.012, 0.015, 0.018), 0, 0.05)
	b.box(Vector3(4.02, 2.26, 0), Vector3(0.06, 0.66, 2.04), 0.02)
	for s in [-1, 1]:
		b.use(Color(0.012, 0.015, 0.018), 0, 0.05)
		b.box(Vector3(3.42, 2.28, s * 1.155), Vector3(0.9, 0.58, 0.03), 0.02)
		b.box(Vector3(2.2, 2.28, s * 1.155), Vector3(0.88, 0.58, 0.03), 0.02)
		b.use(Color(0.2, 0.008, 0.006), 0, 0.3)
		for x in [3.93, 2.83, 2.76, 1.68]: b.box(Vector3(x, 1.55, s * 1.183), Vector3(0.012, 1.7, 0.01), 0.0)
		b.use(steel, 0, 0.15, 1.0)
		for x in [2.98, 1.86]: b.tube(Vector3(x, 1.62, s * 1.2), Vector3(x + 0.22, 1.62, s * 1.2), 0.016, 0.016)
		b.tube(Vector3(3.95, 1.9, s * 1.2), Vector3(3.95, 2.35, s * 1.42), 0.014, 0.014)
		b.box(Vector3(3.95, 2.2, s * 1.46), Vector3(0.05, 0.42, 0.2), 0.02)
		b.use(steel, 13, 0.35, 0.9).box(Vector3(2.6, 0.62, s * 1.1), Vector3(1.4, 0.06, 0.28), 0.01)
		# reflective stripe
		b.use(Color(0.88, 0.88, 0.8), 15, 0.3).box(Vector3(2.95, 1.2, s * 1.186), Vector3(2.6, 0.16, 0.008), 0.0)
		b.use(Color(0.88, 0.88, 0.8), 15, 0.3).box(Vector3(-2.2, 1.2, s * 1.236), Vector3(4.2, 0.16, 0.008), 0.0)
	# front end
	b.use(steel, 0, 0.15, 1.0).box(Vector3(4.45, 0.72, 0), Vector3(0.45, 0.34, 2.46), 0.05)
	b.use(steel, 0, 0.12, 1.0).box(Vector3(4.31, 1.35, 0), Vector3(0.05, 0.72, 1.1), 0.02)
	b.use(Color(0.03, 0.03, 0.03), 0, 0.5)
	for i in 7: b.box(Vector3(4.34, 1.08 + i * 0.09, 0), Vector3(0.03, 0.035, 1.0), 0.0)
	for s in [-1, 1]:
		b.use(steel, 0, 0.15, 1.0).box(Vector3(4.3, 1.32, s * 0.88), Vector3(0.06, 0.4, 0.5), 0.02)
		b.use(Color(1.0, 0.95, 0.85), 0, 0.05, 0.0, 4.0)
		for k in 2: b.box(Vector3(4.335, 1.24, s * (0.77 + k * 0.23)), Vector3(0.02, 0.15, 0.18), 0.01)
		b.use(Color(1.0, 0.03, 0.02), 19 if s < 0 else 20, 0.1, 0.0, 14.0).box(Vector3(4.335, 1.43, s * 0.88), Vector3(0.02, 0.12, 0.42), 0.01)
	# pump module
	b.use(Color(0.5, 0.51, 0.53), 0, 0.28, 0.95).box(Vector3(1.15, 1.35, 0), Vector3(0.95, 1.55, 2.3), 0.02)
	for s in [-1, 1]:
		var z: float = s * 1.165
		b.use(Color(0.035, 0.035, 0.04), 0, 0.3).box(Vector3(1.15, 1.78, z), Vector3(0.82, 0.58, 0.02), 0.008)
		for i in 6:
			b.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.88 + 0.27 * (i % 3), 1.92 - 0.25 * (i / 3), z + s * 0.012)))
			b.use(steel, 0, 0.15, 1.0).cyl(Vector3.ZERO, 0.095, 0.02, 20)
			b.use(Color(0.9, 0.9, 0.82), 0, 0.3, 0.0, 0.7).cyl(Vector3.ZERO, 0.08, 0.026, 20)
			b.use(Color(0.6, 0.02, 0.02), 0, 0.4).box(Vector3(0.02, 0, 0.012), Vector3(0.07, 0.034, 0.008), 0.0)
			b.at(Transform3D.IDENTITY)
		for i in 5: b.use([Color(0.6, 0.05, 0.04), Color(0.7, 0.6, 0.05), Color(0.05, 0.2, 0.5), Color(0.6, 0.6, 0.6), Color(0.05, 0.35, 0.1)][i], 0, 0.3).box(Vector3(0.83 + i * 0.16, 1.36, z + s * 0.03), Vector3(0.05, 0.09, 0.06), 0.012)
		b.use(steel, 0, 0.18, 1.0)
		for i in 3: b.tube(Vector3(0.86 + i * 0.29, 1.08, z), Vector3(0.86 + i * 0.29, 1.05, z + s * 0.14), 0.05, 0.052, 14)
		b.tube(Vector3(1.15, 0.78, z), Vector3(1.15, 0.78, z + s * 0.16), 0.11, 0.115, 18)
	# body
	b.use(red, 0, 0.16, 0.1).box(Vector3(-1.85, 1.5, 0), Vector3(4.95, 1.75, 2.42), 0.05)
	b.use(steel, 13, 0.3, 0.95).box(Vector3(-1.85, 2.39, 0), Vector3(4.95, 0.05, 2.44), 0.0)
	for s in [-1, 1]:
		for d in [[-0.35, 1.5, 1.5], [-2.0, 1.95, 0.7], [-3.6, 1.5, 1.5]]:
			var w := 1.25 if d[2] > 1.0 else 1.75
			b.use(Color(0.6, 0.61, 0.63), 0, 0.3, 0.95)
			var n := int(d[2] / 0.1)
			for i in n: b.box(Vector3(d[0], d[1] - d[2] * 0.5 + (i + 0.5) * 0.1, s * 1.218), Vector3(w, 0.092, 0.02), 0.008)
			b.use(steel, 0, 0.15, 1.0).tube(Vector3(d[0] - w * 0.4, d[1] - d[2] * 0.5 + 0.07, s * 1.25), Vector3(d[0] + w * 0.4, d[1] - d[2] * 0.5 + 0.07, s * 1.25), 0.014, 0.014)
		b.use(steel, 13, 0.35, 0.9).box(Vector3(-2.0, 1.03, s * 1.2), Vector3(1.5, 0.1, 0.1), 0.02)
		for z in [0]: _wheel(b, Vector3(-2.0, 0.53, s * 1.0), 0.53, 0.42, Transform3D.IDENTITY)
		_wheel(b, Vector3(2.95, 0.53, s * 1.02), 0.53, 0.32, Transform3D.IDENTITY)
		b.use(Color(0.03, 0.03, 0.03), 0, 0.8).box(Vector3(2.95, 0.98, s * 1.17), Vector3(1.35, 0.12, 0.06), 0.02)
		# side beacons
		for x in [-4.1, 0.45]: b.use(Color(1.0, 0.04, 0.02), 19 if (x < 0) == (s < 0) else 20, 0.1, 0.0, 14.0).box(Vector3(x, 2.24, s * 1.235), Vector3(0.36, 0.13, 0.03), 0.012)
	# ladders on the far side, hose bed, deck gun
	b.use(Color(0.72, 0.73, 0.75), 0, 0.3, 0.9)
	for y in [2.5, 2.92]: b.tube(Vector3(-4.2, y, 1.1), Vector3(0.5, y, 1.1), 0.03, 0.03, 8)
	for i in 13: b.tube(Vector3(-4.05 + i * 0.36, 2.5, 1.1), Vector3(-4.05 + i * 0.36, 2.92, 1.1), 0.016, 0.016, 6)
	b.use(Color(0.55, 0.49, 0.3), 6, 0.95)
	for i in 7: b.box(Vector3(-2.3, 2.5, -0.72 + i * 0.2), Vector3(3.8, 0.17, 0.17), 0.05)
	b.use(Color(0.4, 0.4, 0.42), 0, 0.3, 0.9).cyl(Vector3(1.15, 2.3, 0), 0.09, 0.4, 14)
	b.tube(Vector3(1.0, 2.55, 0), Vector3(1.9, 2.95, 0), 0.07, 0.045, 14)
	# rear
	b.use(Color(0.8, 0.6, 0.05), 14, 0.4).box(Vector3(-4.335, 1.4, 0), Vector3(0.02, 1.5, 2.36), 0.0)
	b.use(steel, 13, 0.35, 0.9).box(Vector3(-4.5, 0.6, 0), Vector3(0.45, 0.08, 2.4), 0.01)
	for s in [-1, 1]: b.use(Color(1.0, 0.04, 0.02), 19 if s < 0 else 20, 0.1, 0.0, 12.0).box(Vector3(-4.35, 2.2, s * 1.02), Vector3(0.03, 0.15, 0.3), 0.01)
	# light bar
	b.use(Color(0.1, 0.1, 0.1), 0, 0.4).box(Vector3(3.3, 2.82, 0), Vector3(0.4, 0.06, 1.9), 0.02)
	for i in 8:
		var white := i in [3, 4]
		b.use(Color(1.0, 0.95, 0.9) if white else (Color(1.0, 0.03, 0.02) if i % 2 == 0 else Color(0.05, 0.15, 1.0)), 19 if i % 2 == 0 else 20, 0.1, 0.0, 16.0)
		b.box(Vector3(3.3, 2.92, -0.82 + i * 0.234), Vector3(0.34, 0.13, 0.215), 0.03)
	var mi := b.instance(truck_mat)
	mi.transform = truck_xf
	add_child(mi)
	var o := truck_xf.origin
	_solid(o + Vector3(-4.7, 0, -1.24), o + Vector3(4.6, 3.0, 1.24))
	pump_pos = o + Vector3(1.15, 1.05, -1.45)
	tool_pos = o + Vector3(-0.35, 1.3, -1.35)


func _ambulance() -> void:
	var b := MeshBatch.new()
	var o := Transform3D(Basis(Vector3.UP, 0.12), Vector3(6.6, 0, 16.2))
	b.at(o)
	var wh := Color(0.82, 0.83, 0.84)
	b.use(wh, 0, 0.2).box(Vector3(-0.7, 1.65, 0), Vector3(3.7, 2.1, 2.2), 0.06)
	b.box(Vector3(1.95, 1.15, 0), Vector3(1.9, 1.1, 2.0), 0.14)
	b.box(Vector3(1.65, 1.95, 0), Vector3(1.3, 0.8, 1.86), 0.16)
	b.use(Color(0.012, 0.015, 0.018), 0, 0.05).box(Vector3(2.28, 1.95, 0), Vector3(0.1, 0.55, 1.6), 0.04)
	for s in [-1, 1]:
		b.use(Color(0.012, 0.015, 0.018), 0, 0.05).box(Vector3(1.75, 1.95, s * 0.93), Vector3(0.8, 0.48, 0.03), 0.02)
		b.use(Color(0.75, 0.16, 0.03), 15, 0.3).box(Vector3(-0.7, 1.35, s * 1.106), Vector3(3.6, 0.26, 0.01), 0.0)
		b.use(Color(0.05, 0.12, 0.5), 0, 0.4)
		b.box(Vector3(-0.6, 2.05, s * 1.108), Vector3(0.12, 0.55, 0.01), 0.0)
		b.box(Vector3(-0.6, 2.05, s * 1.108), Vector3(0.55, 0.12, 0.01), 0.0)
		_wheel(b, Vector3(1.9, 0.4, s * 0.92), 0.4, 0.26, o)
		_wheel(b, Vector3(-1.5, 0.4, s * 0.98), 0.4, 0.3, o)
		for x in [-2.35, 0.95]: b.use(Color(1.0, 0.04, 0.02), 19 if (x < 0) == (s < 0) else 20, 0.1, 0.0, 14.0).box(Vector3(x, 2.55, s * 1.11), Vector3(0.3, 0.16, 0.03), 0.01)
	b.use(Color(0.55, 0.56, 0.58), 0, 0.2, 1.0).box(Vector3(2.95, 0.6, 0), Vector3(0.2, 0.26, 2.0), 0.04)
	add_child(b.instance(truck_mat))
	var bod := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(5.6, 2.8, 2.24)
	s.shape = bx
	bod.add_child(s)
	bod.transform = o * Transform3D(Basis(), Vector3(0.2, 1.4, 0))
	add_child(bod)


func _add_figure(kind: String, p: Vector3, look: Vector3, pose: String, sd: int, child := false) -> Figure:
	var f := Figure.make(kind, sd, child)
	add_child(f)
	f.position = p
	var d := look - p
	f.rotation.y = atan2(d.x, d.z)
	f.set_pose(pose)
	figures.append(f)
	return f


func _people() -> void:
	_add_figure("fire", pump_pos + Vector3(-0.55, -1.05, -0.35), pump_pos + Vector3(0, 0, 3), "pump", 1)
	_add_figure("medic", triage_pos + Vector3(1.7, 0, -0.6), triage_pos + Vector3(-3, 0, -6), "cross", 2)
	_add_figure("medic", triage_pos + Vector3(-1.75, 0, 0.3), triage_pos + Vector3(-1, 0, -9), "idle", 5)
	_add_figure("civ", Vector3(-9.0, 0, 22.4), Vector3(0, 0, 0), "cross", 7)
	_add_figure("civ", Vector3(-9.9, 0, 22.2), Vector3(0, 0, 0), "idle", 8)
	_add_figure("civ", Vector3(4.8, 0, 22.5), Vector3(0, 0, 0), "idle", 11)
	_add_figure("civ", Vector3(5.5, 0, 22.3), Vector3(0, 0, 0), "idle", 12, true)


func _process(dt: float) -> void:
	_t += dt
	var a := fmod(_t * 1.6, 1.0)
	var fa := 1.0 if a < 0.08 or (a > 0.14 and a < 0.22) else 0.0
	var fb := 1.0 if (a > 0.5 and a < 0.58) or (a > 0.64 and a < 0.72) else 0.0
	RenderingServer.global_shader_parameter_set("flash", Vector4(fa, fb, floods, exposure))
