class_name Fx
extends Node3D
## GPU particles and glows driven by the simulation: flames, embers, smoke plume, near wisps, hose stream.

var sim: FireSim
var flames: GPUParticles3D
var embers: GPUParticles3D
var seats: GPUParticles3D       # body of flame on whatever feeds the fire
var seat_p: ShaderMaterial
var plume: GPUParticles3D
var water: GPUParticles3D
var wisps: MultiMeshInstance3D
var halos: MultiMeshInstance3D
var flame_p: ShaderMaterial
var ember_p: ShaderMaterial
var plume_p: ShaderMaterial
var water_p: ShaderMaterial
var water_m: ShaderMaterial
var _strength := {}
var glow := 0.0
var steam_p: ShaderMaterial
var jet: MeshInstance3D
var jet_m: ShaderMaterial
var foam := false               # the hand line is carrying foam
var haze: MultiMeshInstance3D
var steam: GPUParticles3D
var mist: GPUParticles3D
var mist_p: ShaderMaterial
var _spots: Array = [Vector4(0, -30, 0, 0), Vector4(0, -30, 0, 0)]
var hiss := 0.0                 # how hard water is boiling off right now, for the sound
var _boil := PackedVector4Array()
var _boil_i := 0


func _quad(s := Vector2.ONE) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = s
	return q


func _emitter(n: int, life: float, proc: String, mat: ShaderMaterial, prio: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/%s.gdshader" % proc)
	p.process_material = pm
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.fixed_fps = 0
	p.interpolate = false
	p.draw_pass_1 = _quad()
	mat.render_priority = prio
	p.material_override = mat
	p.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 70, 80))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func setup(s: FireSim) -> void:
	sim = s
	var phone := OS.get_name() == "Android"
	var fm := Looks.make("flame")
	fm.set_shader_parameter("sheet", load("res://textures/flame_sheet.png"))
	flames = _emitter(360, 0.85, "flame_p", fm, 2)
	flame_p = flames.process_material
	flame_p.set_shader_parameter("list_tex", sim.list_tex)
	flame_p.set_shader_parameter("face_tex", sim.face_tex)
	flame_p.set_shader_parameter("surf_tex", sim.surf_tex)
	flame_p.set_shader_parameter("spread", 90)
	seats = _emitter(24 if phone else 56, 1.15, "flame_p", fm, 2)
	seat_p = seats.process_material
	seat_p.set_shader_parameter("list_tex", sim.list_tex)
	seat_p.set_shader_parameter("face_tex", sim.face_tex)
	seat_p.set_shader_parameter("surf_tex", sim.surf_tex)
	seat_p.set_shader_parameter("spread", 14)
	seat_p.set_shader_parameter("seat", true)
	embers = _emitter(110 if phone else 420, 2.6, "flame_p", _plain("ember"), 3)
	ember_p = embers.process_material
	ember_p.set_shader_parameter("list_tex", sim.list_tex)
	ember_p.set_shader_parameter("face_tex", sim.face_tex)
	ember_p.set_shader_parameter("surf_tex", sim.surf_tex)
	ember_p.set_shader_parameter("embers", true)
	ember_p.set_shader_parameter("spread", 140)
	var pm := Looks.make("plume")
	pm.set_shader_parameter("puff", load("res://textures/puff.png"))
	plume = _emitter(110, 8.0, "plume_p", pm, 1)
	plume_p = plume.process_material
	plume_p.set_shader_parameter("plume_tex", sim.plume_tex)
	water_m = Looks.make("water")
	water = _emitter(1100 if phone else 3600, 1.15, "water_p", water_m, 4)
	water_p = water.process_material
	water_p.set_shader_parameter("face_tex", sim.face_tex)
	water_p.set_shader_parameter("mat_tex", sim.mat_tex)
	water.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	set_water(Vector3.ZERO, Vector3.FORWARD, 0.0, 0.0)
	var sm := Looks.make("steam")
	sm.set_shader_parameter("puff", load("res://textures/puff_sheet.png"))
	steam = _emitter(48 if phone else 150, 1.4 if phone else 1.9, "steam_p", sm, 4)
	steam_p = steam.process_material
	steam_p.set_shader_parameter("face_tex", sim.face_tex)
	_boil.resize(8)
	# a short tube of unbroken water at the tip
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 14
	tube.rings = 16
	tube.cap_top = false
	tube.cap_bottom = false
	var st := SurfaceTool.new()
	st.create_from(tube, 0)
	jet = MeshInstance3D.new()
	jet.mesh = st.commit()
	jet_m = Looks.make("jet")
	jet_m.render_priority = 4
	jet.material_override = jet_m
	jet.custom_aabb = AABB(Vector3(-4, -4, -5), Vector3(8, 8, 8))
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jet)
	if not phone:
		# fine spray hanging where the stream has just been
		var mm2 := Looks.make("steam")
		mm2.set_shader_parameter("puff", load("res://textures/puff_sheet.png"))
		mist = _emitter(90, 1.1, "mist_p", mm2, 4)
		mist_p = mist.process_material
		mist_p.set_shader_parameter("flow", 0.0)
		var hz := MultiMesh.new()
		hz.transform_format = MultiMesh.TRANSFORM_3D
		hz.use_colors = true
		hz.mesh = _quad(Vector2(2, 2))
		hz.instance_count = 4
		haze = MultiMeshInstance3D.new()
		haze.multimesh = hz
		haze.material_override = _plain("haze")
		haze.material_override.set_shader_parameter("noise_tex", Looks.noise)
		haze.material_override.render_priority = 0
		haze.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
		haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		haze.layers = 2
		add_child(haze)
	# wisps
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad()
	mm.instance_count = 26
	for i in 26:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), 1))
	wisps = MultiMeshInstance3D.new()
	wisps.multimesh = mm
	var wm := Looks.make("wisp")
	wm.set_shader_parameter("puff", load("res://textures/puff.png"))
	wm.render_priority = 5
	wisps.material_override = wm
	wisps.custom_aabb = AABB(Vector3(-50, -10, -50), Vector3(100, 40, 100))
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wisps)
	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.use_colors = true
	hm.mesh = _quad(Vector2(2, 2))
	hm.instance_count = 8
	halos = MultiMeshInstance3D.new()
	halos.multimesh = hm
	halos.material_override = Looks.make("halo")
	halos.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halos)
	sim.updated.connect(_on_sim)


func _plain(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m


func set_water(p: Vector3, dir: Vector3, flow: float, fog: float, bar := 7.0) -> void:
	water_p.set_shader_parameter("nozzle", p)
	water_p.set_shader_parameter("aim", dir)
	water_p.set_shader_parameter("flow", flow)
	water_p.set_shader_parameter("fog", fog)
	water_m.set_shader_parameter("fog", fog)
	water_p.set_shader_parameter("half_a", Stream.half(fog))
	water_p.set_shader_parameter("speed", Stream.speed(fog, bar))
	water_p.set_shader_parameter("drag", Stream.drag(fog))
	if jet == null: return
	jet_m.set_shader_parameter("fog", fog)
	jet_m.set_shader_parameter("half_a", Stream.half(fog))
	jet_m.set_shader_parameter("speed", Stream.speed(fog, bar))
	jet_m.set_shader_parameter("flow", flow)
	jet_m.set_shader_parameter("foam", 1.0 if foam else 0.0)
	jet.visible = flow > 0.03
	if jet.visible: jet.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), p)
	if mist_p:
		mist_p.set_shader_parameter("nozzle", p)
		mist_p.set_shader_parameter("aim", dir)
		mist_p.set_shader_parameter("flow", flow)
		mist_p.set_shader_parameter("fog", fog)


## How much of each effect to draw: 0 handheld, 1 balanced, 2 high.
func detail(q: int) -> void:
	if mist == null: return
	seats.amount_ratio = [0.5, 0.8, 1.0][q]
	embers.amount_ratio = [0.3, 0.7, 1.0][q]
	water.amount_ratio = [0.4, 0.75, 1.0][q]
	steam.amount_ratio = [0.35, 0.7, 1.0][q]
	mist.amount_ratio = [0.3, 0.7, 1.0][q]
	haze.visible = q > 1


## Water has landed on something; k is how hot it was, 0 to 1.
func sizzle(p: Vector3, k: float) -> void:
	if k < 0.05: return
	_boil_i = (_boil_i + 1) % 8
	_boil[_boil_i] = Vector4(p.x, p.y, p.z, k)
	hiss = maxf(hiss, k)


func _on_sim() -> void:
	flame_p.set_shader_parameter("count", sim.burn_cells)
	ember_p.set_shader_parameter("count", sim.burn_cells)
	seat_p.set_shader_parameter("count", sim.burn_cells)
	plume_p.set_shader_parameter("count", sim.plume_count)
	plume_p.set_shader_parameter("wind", sim.wind)


func _process(dt: float) -> void:
	hiss = maxf(0.0, hiss - dt * 2.0)
	for i in 8: _boil[i].w = maxf(0.0, _boil[i].w - dt * 1.6)
	steam_p.set_shader_parameter("src", _boil)
	var tot := 0.0
	var c := Vector3.ZERO
	for i in 8:
		var k := 0.0
		var p := Vector3(0, -30, 0)
		if i < sim.clusters.size():
			p = sim.clusters[i][0] + Vector3(0, 0.25, 0)
			k = clampf(sim.clusters[i][1] / 6.0, 0.0, 1.0)
			tot += sim.clusters[i][1]
			c += sim.clusters[i][0] * sim.clusters[i][1]
		var damp := 0.0
		if hiss > 0.0:
			for b in _boil: damp = maxf(damp, b.w * clampf(1.6 - p.distance_to(Vector3(b.x, b.y, b.z)), 0.0, 1.0))
		k *= 1.0 - 0.6 * damp
		var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.013 + i * 2.1) * sin(Time.get_ticks_msec() * 0.0071 + i)
		halos.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lerpf(0.9, 2.4, k)), p))
		halos.multimesh.set_instance_color(i, Color(0.42, 0.13, 0.03) * k * fl)
		# the two strongest fires light the room directly, each with its own flicker
		if i < 2:
			var fs := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.017 + i * 3.0) * sin(Time.get_ticks_msec() * 0.0093 + i) + 0.10 * sin(Time.get_ticks_msec() * 0.041 + i * 5.0)
			var to := Vector4(p.x, p.y + 0.35 + 0.05 * fs, p.z, k * fs * 1.5)
			var was: Vector4 = _spots[i]
			_spots[i] = to if Vector3(was.x - to.x, was.y - to.y, was.z - to.z).length() > 3.0 and was.w < 0.03 else was.lerp(to, minf(1.0, dt * 7.0))
			RenderingServer.global_shader_parameter_set("seat_a" if i == 0 else "seat_b", _spots[i])
		if haze and i < 4:
			haze.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lerpf(0.6, 1.3, k)), p + Vector3(0, 0.9, 0)))
			haze.multimesh.set_instance_color(i, Color(k, 0, 0))
	glow = lerpf(glow, clampf(tot / 26.0, 0.0, 2.2), minf(1.0, dt * 2.0))
	if tot > 0.0: c /= tot
	var fk := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0053)
	RenderingServer.global_shader_parameter_set("fire_glow", Vector4(c.x, c.y + 1.0, c.z, glow * fk))
