class_name Figure
extends Node3D
## Jointed placeholder person. Origin at the feet, facing +Z.

var parts := {}
var mat: ShaderMaterial
var phase := randf() * TAU
var mode := "idle"   # idle, walk, wave, pump, lie, carried, kneel, sit
var scale_k := 1.0


static func make(kind: String, sd := 0, child := false) -> Figure:
	var f := Figure.new()
	f.scale_k = 0.68 if child else 1.0
	f._build(kind, sd)
	f.scale = Vector3.ONE * f.scale_k
	return f


func _joint(n: String, parent: Node3D, p: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = p
	parent.add_child(j)
	parts[n] = j
	return j


func _skin(b: MeshBatch, j: Node3D) -> void:
	var mi := b.instance(mat)
	j.add_child(mi)


func _build(kind: String, sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd * 7919 + 13
	mat = Looks.body(34.0)
	var skin: Color = [Color(0.78, 0.56, 0.43), Color(0.45, 0.28, 0.19), Color(0.66, 0.45, 0.32), Color(0.3, 0.18, 0.12)][r.randi() % 4]
	var hair: Color = [Color(0.08, 0.05, 0.03), Color(0.25, 0.14, 0.07), Color(0.45, 0.33, 0.18), Color(0.35, 0.34, 0.33)][r.randi() % 4]
	var top := Color.from_hsv(r.randf(), 0.35, 0.45)
	var leg := Color.from_hsv(0.6 + r.randf() * 0.1, 0.35, 0.22)
	var gear := kind == "fire"
	if gear: top = Color(0.42, 0.33, 0.17); leg = top; skin = Color(0.03, 0.03, 0.03)
	if kind == "medic": top = Color(0.09, 0.14, 0.24); leg = Color(0.06, 0.07, 0.1)
	var fat := 1.16 if gear else 1.0
	var hip := _joint("hip", self, Vector3(0, 0.92, 0))
	var b := MeshBatch.new()
	b.use(leg, 6, 0.9).ball(Vector3(0, 0.0, 0), Vector3(0.17, 0.14, 0.13) * fat)
	b.use(top, 6, 0.9).ball(Vector3(0, 0.18, 0), Vector3(0.17, 0.2, 0.125) * fat)
	b.ball(Vector3(0, 0.38, 0), Vector3(0.21, 0.19, 0.14) * fat)
	b.use(skin, 0, 0.6).cyl(Vector3(0, 0.56, 0), 0.055, 0.12, 12)
	if gear:
		b.use(Color(0.85, 0.85, 0.3), 15, 0.3)
		for y in [0.08, 0.36]: b.cyl(Vector3(0, y, 0), 0.215 if y > 0.2 else 0.2, 0.05, 20, -1.0, false)
		b.use(Color(0.55, 0.5, 0.1), 0, 0.35, 0.2).tube(Vector3(0, 0.05, -0.23), Vector3(0, 0.45, -0.23), 0.075, 0.07, 14)
	if kind == "medic":
		b.use(Color(0.8, 0.85, 0.2), 15, 0.3)
		for y in [0.2, 0.34]: b.cyl(Vector3(0, y, 0), 0.2, 0.045, 20, -1.0, false)
	_skin(b, hip)
	var head := _joint("head", hip, Vector3(0, 0.62, 0))
	b = MeshBatch.new()
	b.use(skin if not gear else Color(0.5, 0.36, 0.28), 0, 0.55).ball(Vector3(0, 0.11, 0.005), Vector3(0.085, 0.115, 0.1), 18, 12)
	b.ball(Vector3(0, 0.1, 0.105), Vector3(0.014, 0.022, 0.02), 8, 6)
	b.use(Color(0.05, 0.04, 0.04), 0, 0.3)
	for s in [-1, 1]: b.ball(Vector3(s * 0.033, 0.125, 0.092), Vector3(0.012, 0.009, 0.01), 8, 6)
	if gear:
		var hc := Color(0.55, 0.05, 0.03)
		b.use(hc, 0, 0.35).ball(Vector3(0, 0.18, -0.01), Vector3(0.125, 0.12, 0.145), 20, 10)
		b.box(Vector3(0, 0.165, -0.03), Vector3(0.29, 0.018, 0.4), 0.008)
		b.box(Vector3(0, 0.28, -0.01), Vector3(0.025, 0.06, 0.24), 0.01)
		b.use(Color(0.85, 0.8, 0.3), 15, 0.3).box(Vector3(0, 0.215, 0.13), Vector3(0.08, 0.075, 0.01), 0.004)
	else:
		b.use(hair, 0, 0.9).ball(Vector3(0, 0.155, -0.018), Vector3(0.093, 0.09, 0.1), 16, 10)
		if r.randf() < 0.5: b.ball(Vector3(0, 0.06, -0.06), Vector3(0.085, 0.15, 0.06), 12, 8)
	_skin(b, head)
	for s in [-1, 1]:
		var tag := "L" if s < 0 else "R"
		var sh := _joint("arm" + tag, hip, Vector3(s * 0.215 * fat, 0.46, 0))
		b = MeshBatch.new()
		b.use(top, 6, 0.9).ball(Vector3.ZERO, Vector3.ONE * 0.068 * fat, 10, 8)
		b.tube(Vector3.ZERO, Vector3(s * 0.02, -0.28, 0), 0.06 * fat, 0.048 * fat, 12)
		_skin(b, sh)
		var el := _joint("fore" + tag, sh, Vector3(s * 0.02, -0.28, 0))
		b = MeshBatch.new()
		b.use(top if gear or kind == "medic" else skin, 6 if gear else 0, 0.8).ball(Vector3.ZERO, Vector3.ONE * 0.05 * fat, 10, 8)
		b.tube(Vector3.ZERO, Vector3(0, -0.24, 0), 0.047 * fat, 0.036 * fat, 12)
		if gear: b.use(Color(0.85, 0.85, 0.3), 15, 0.3).cyl(Vector3(0, -0.2, 0), 0.052, 0.04, 14, -1.0, false)
		b.use(skin if not gear else Color(0.35, 0.22, 0.1), 0, 0.7).ball(Vector3(0, -0.3, 0.01), Vector3(0.035, 0.075, 0.045), 10, 8)
		_skin(b, el)
		var th := _joint("leg" + tag, hip, Vector3(s * 0.095, -0.03, 0))
		b = MeshBatch.new()
		b.use(leg, 6, 0.9).tube(Vector3.ZERO, Vector3(0, -0.42, 0), 0.085 * fat, 0.062 * fat, 12)
		_skin(b, th)
		var kn := _joint("shin" + tag, th, Vector3(0, -0.42, 0))
		b = MeshBatch.new()
		b.use(leg, 6, 0.9).ball(Vector3.ZERO, Vector3.ONE * 0.063 * fat, 10, 8)
		b.tube(Vector3.ZERO, Vector3(0, -0.38, 0), 0.06 * fat, 0.046 * fat, 12)
		if gear: b.use(Color(0.85, 0.85, 0.3), 15, 0.3).cyl(Vector3(0, -0.28, 0), 0.062, 0.05, 14, -1.0, false)
		b.use(Color(0.04, 0.035, 0.03), 0, 0.6).box(Vector3(0, -0.425, 0.045), Vector3(0.1, 0.085, 0.27), 0.035)
		_skin(b, kn)
	set_pose(mode)


func set_pose(m: String) -> void:
	mode = m
	for k in parts: parts[k].rotation = Vector3.ZERO
	parts.hip.position = Vector3(0, 0.92, 0)
	parts.armL.rotation.z = -0.12
	parts.armR.rotation.z = 0.12
	match m:
		"lie":
			parts.hip.position = Vector3(0, 0.15, 0.1)
			parts.hip.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			parts.head.rotation = Vector3(0.0, 0.5, 0.0)
			parts.armL.rotation = Vector3(0.0, 0, -1.15)
			parts.foreL.rotation = Vector3(-0.0, 0, 0.9)
			parts.armR.rotation = Vector3(0, 0, 0.5)
			parts.legL.rotation = Vector3(0, 0, -0.2)
			parts.legR.rotation = Vector3(-0.35, 0, 0.12)
			parts.shinR.rotation.x = 0.6
		"carried": # folded over a shoulder
			parts.hip.position = Vector3(0, 0, 0)
			parts.hip.rotation = Vector3(1.25, 0, 0)
			parts.head.rotation.x = 0.5
			parts.armL.rotation = Vector3(-1.1, 0, -0.1)
			parts.armR.rotation = Vector3(-1.2, 0, 0.1)
			parts.legL.rotation.x = -1.35
			parts.legR.rotation.x = -1.25
			parts.shinL.rotation.x = 0.4
			parts.shinR.rotation.x = 0.3
		"sit":
			parts.hip.position = Vector3(0, 0.15, 0)
			parts.hip.rotation.x = -0.1
			parts.legL.rotation = Vector3(-1.5, 0, -0.1)
			parts.legR.rotation = Vector3(-1.45, 0, 0.12)
			parts.shinL.rotation.x = 0.5
			parts.shinR.rotation.x = 0.4
			parts.armL.rotation = Vector3(-0.7, 0, 0.1)
			parts.armR.rotation = Vector3(-0.6, 0, -0.1)
			parts.foreL.rotation.x = -0.6
			parts.foreR.rotation.x = -0.7
		"pump":
			parts.armL.rotation = Vector3(-1.1, 0, 0.1)
			parts.armR.rotation = Vector3(-1.3, 0, -0.05)
			parts.foreL.rotation.x = -0.6
			parts.foreR.rotation.x = -0.3
		"cross":
			parts.armL.rotation = Vector3(-0.55, 0, 0.35)
			parts.armR.rotation = Vector3(-0.55, 0, -0.35)
			parts.foreL.rotation = Vector3(-1.4, 0.6, 0)
			parts.foreR.rotation = Vector3(-1.4, -0.6, 0)
		"kneel":
			parts.hip.position = Vector3(0, 0.5, 0)
			parts.legL.rotation.x = -1.45
			parts.shinL.rotation.x = 1.5
			parts.legR.rotation.x = 0.1
			parts.shinR.rotation.x = 1.5
			parts.hip.rotation.x = 0.35
			parts.armL.rotation.x = -1.0
			parts.armR.rotation.x = -1.1


func _process(dt: float) -> void:
	if mode == "carried": return
	phase += dt
	var br := sin(phase * 1.6)
	if mode == "lie":
		parts.head.rotation.x = 0.05 * br
		return
	parts.head.rotation.y = 0.35 * sin(phase * 0.37) + 0.1 * sin(phase * 1.1)
	parts.hip.rotation.z = 0.015 * sin(phase * 0.7)
	match mode:
		"wave":
			parts.armR.rotation = Vector3(-0.2, 0, 2.6 + 0.25 * sin(phase * 5.0))
			parts.foreR.rotation.z = 0.4 * sin(phase * 5.0 + 0.6)
			parts.armL.rotation.z = -0.2
		"pump":
			parts.foreR.rotation.x = -0.35 + 0.12 * sin(phase * 0.9)
		"kneel":
			parts.armL.rotation.x = -1.0 + 0.1 * br
		"walk":
			var s := sin(phase * 7.0)
			var c := cos(phase * 7.0)
			parts.legL.rotation.x = 0.55 * s
			parts.legR.rotation.x = -0.55 * s
			parts.shinL.rotation.x = maxf(0.0, -0.7 * c)
			parts.shinR.rotation.x = maxf(0.0, 0.7 * c)
			parts.armL.rotation = Vector3(-0.45 * s, 0, -0.12)
			parts.armR.rotation = Vector3(0.45 * s, 0, 0.12)
			parts.foreL.rotation.x = -0.5 - 0.2 * s
			parts.foreR.rotation.x = -0.5 + 0.2 * s
			parts.hip.position.y = 0.92 - 0.012 * absf(c)
