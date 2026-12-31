class_name HouseWindow
extends Node3D
## Pane that cracks with heat, breaks under tools, and vents the room when it goes.

signal broke(w)
var sim: FireSim
var sfx: Node
var axis := 2
var outward := 1.0
var width := 1.5
var height := 1.25
var cells_a := Vector3i.ZERO
var cells_b := Vector3i.ZERO
var broken := false
var stress := 0.0
var limit := 1.0
var pane: MeshInstance3D
var mat: ShaderMaterial
var body: StaticBody3D
var _t := -1.0


func build() -> void:
	limit = randf_range(14.0, 34.0)
	mat = Looks.make("glass")
	var inward := Vector3.ZERO
	inward[axis] = -outward
	mat.set_shader_parameter("inward", inward)
	var q := QuadMesh.new()
	q.size = Vector2(width - 0.06, height - 0.06)
	pane = MeshInstance3D.new()
	pane.mesh = q
	pane.material_override = mat
	pane.position.y = height * 0.5
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	body = StaticBody3D.new()
	body.collision_layer = 1 | 4
	body.set_meta("owner_node", self)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.05)
	cs.shape = bs
	cs.position.y = height * 0.5
	body.add_child(cs)
	add_child(body)
	if axis == 0: rotation.y = PI * 0.5


func centre() -> Vector3:
	return global_position + Vector3(0, height * 0.5, 0)


func inside_point() -> Vector3:
	var p := centre()
	p[axis] -= outward * 0.5
	return p


func strike(_from: Vector3) -> bool:
	if broken: return false
	shatter()
	return true


func shatter() -> void:
	if broken: return
	broken = true
	sim.set_faces(axis, cells_a, cells_b, 1.0)
	body.queue_free()
	if sfx:
		sfx.play_at("glass", centre(), 4.0)
		sfx.play_at("vent", centre(), -4.0)
	# jagged remains around the frame
	var b := MeshBatch.new()
	b.use(Color(0.5, 0.58, 0.6), 0, 0.08)
	var n := 22
	for i in n:
		var side := i % 4
		var u := randf()
		var l := randf_range(0.05, 0.22)
		var w := randf_range(0.05, 0.14)
		var hw := width * 0.5 - 0.03
		match side:
			0: b.tri(Vector3(lerpf(-hw, hw, u) - w, 0.03, 0), Vector3(lerpf(-hw, hw, u), 0.03 + l, 0), Vector3(lerpf(-hw, hw, u) + w, 0.03, 0))
			1: b.tri(Vector3(lerpf(-hw, hw, u) - w, height - 0.03, 0), Vector3(lerpf(-hw, hw, u) + w, height - 0.03, 0), Vector3(lerpf(-hw, hw, u), height - 0.03 - l, 0))
			2: b.tri(Vector3(-hw, height * u - w, 0), Vector3(-hw, height * u + w, 0), Vector3(-hw + l, height * u, 0))
			3: b.tri(Vector3(hw, height * u - w, 0), Vector3(hw - l, height * u, 0), Vector3(hw, height * u + w, 0))
	pane.queue_free()
	var mi := b.instance(Looks.roof, false)
	add_child(mi)
	_shards()
	broke.emit(self)


func _shards() -> void:
	var p := CPUParticles3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(0.07, 0.09, 0.004)
	tm.material = Looks.roof
	p.mesh = tm
	p.amount = 90
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width * 0.5, height * 0.5, 0.02)
	p.direction = Vector3(0, 0.2, outward)
	p.spread = 40
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 3.2
	p.angular_velocity_min = -500
	p.angular_velocity_max = 500
	p.angle_max = 360
	p.particle_flag_rotate_y = false
	p.scale_amount_min = 0.3
	p.scale_amount_max = 1.4
	p.position.y = height * 0.5
	add_child(p)
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


func _process(_dt: float) -> void:
	if broken: return
	if _t < 0.0: _t = sim.clock + randf() * 0.5
	var step := sim.clock - _t
	if step < 0.5: return
	var s := sim.sample(inside_point())
	var hot: float = maxf(s.t, sim.sample(inside_point() + Vector3(0, 0.4, 0)).t)
	if hot > 230.0: stress += step * (hot - 230.0) / 150.0
	else: stress = maxf(0.0, stress - step * 0.3)
	_t = sim.clock
	mat.set_shader_parameter("crack", clampf(stress / limit * 1.6 - 0.6, 0.0, 1.0))
	if stress > limit: shatter()
