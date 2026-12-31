class_name Monitor
extends Node3D
## The gun on top of the engine.
##
## A master stream: four hand lines' worth of water through one tip, thrown
## from the street onto a roof or through a window. Nobody carries it and
## nobody stands in front of it. The pump operator lays it on a word from
## you, and it takes him a few seconds to swing it round, more with the old
## hand-wheel gun than with the one he steers from a screen.
##
## It drinks. The tank is gone in a minute and a half, so he will not open it
## until the hydrant is on.

const TIP := Vector3(0, 0.34, -0.95)   # the tip, from the pivot, with the barrel level
var g: Node
var lpm := 1900.0
var bar := 7.0
var slew := 0.32              # radians a second the operator can swing it
var on := false
var flow := 0.0               # 0 shut, 1 fully open: it comes up over a second
var target := Vector3.ZERO
var landing := Vector3.INF    # where the water is arriving, when it is
var _yaw := 0.0
var _pitch := 0.25
var _want_yaw := 0.0
var _want_pitch := 0.25
var _head: Node3D
var _barrel: Node3D
var _arc: MeshInstance3D
var _mesh: ImmediateMesh
var _mat: ShaderMaterial
var _splash: CPUParticles3D
var _acc := 0.0
var _foam := false
var _told := false
var _watch := 0.0
var _saw := Vector3.ZERO      # seconds seen going in through the roof, onto sound roof, into a room
var _work := 0.0
var _sweep := 0.0


func setup(game: Node, remote: bool) -> void:
	g = game
	lpm = 3800.0 if remote else 1900.0
	slew = 0.9 if remote else 0.32
	var b := MeshBatch.new()
	b.ext = 1.0
	var steel := Color(0.62, 0.63, 0.65)
	b.use(steel, 0, 0.25, 0.9).cyl(Vector3(0, 0.06, 0), 0.2, 0.12, 20)
	b.use(Color(0.5, 0.02, 0.015), 0, 0.3, 0.2).cyl(Vector3(0, 0.2, 0), 0.11, 0.2, 16)
	add_child(b.instance(Looks.body(0.0, 1.0)))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.3, 0)
	add_child(_head)
	_barrel = Node3D.new()
	_head.add_child(_barrel)
	var c := MeshBatch.new()
	c.ext = 1.0
	# the waterway: up, over and forward, as a real monitor's is, then the barrel
	c.use(Color(0.5, 0.02, 0.015), 0, 0.3, 0.2)
	c.tube(Vector3(0, 0, 0), Vector3(0, 0.2, 0.12), 0.07, 0.07, 12)
	c.tube(Vector3(0, 0.2, 0.12), Vector3(0, 0.34, -0.08), 0.07, 0.065, 12)
	c.tube(Vector3(0, 0.34, -0.08), Vector3(0, 0.34, -0.7), 0.06, 0.05, 14)
	c.use(steel, 0, 0.2, 1.0).tube(Vector3(0, 0.34, -0.7), Vector3(0, 0.34, -0.95), 0.055, 0.04, 14)
	c.use(Color(0.05, 0.05, 0.055), 0, 0.5).box(Vector3(0.13, 0.3, 0.0), Vector3(0.05, 0.16, 0.16), 0.01)
	if remote:
		c.use(Color(0.08, 0.08, 0.09), 0, 0.4).box(Vector3(0, 0.46, -0.3), Vector3(0.1, 0.08, 0.16), 0.015)
		c.use(Color(0.1, 0.5, 1.0), 0, 0.2, 0.0, 3.0).box(Vector3(0, 0.46, -0.385), Vector3(0.05, 0.03, 0.006), 0.0)
	else: # the hand wheel
		c.use(Color(0.05, 0.05, 0.055), 0, 0.5)
		for k in 8:
			var a := TAU * k / 8.0
			var a2 := TAU * (k + 1) / 8.0
			c.tube(Vector3(-0.16, 0.3 + sin(a) * 0.11, cos(a) * 0.11), Vector3(-0.16, 0.3 + sin(a2) * 0.11, cos(a2) * 0.11), 0.012, 0.012, 6)
		c.tube(Vector3(-0.16, 0.3, 0), Vector3(-0.06, 0.3, 0), 0.014, 0.014, 6)
	_barrel.add_child(c.instance(Looks.body(0.0, 1.0)))
	_mesh = ImmediateMesh.new()
	_arc = MeshInstance3D.new()
	_arc.mesh = _mesh
	_arc.top_level = true
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = Looks.make("arc")
	_mat.render_priority = 4
	_arc.material_override = _mat
	add_child(_arc)
	_splash = CPUParticles3D.new()
	_splash.top_level = true
	_splash.emitting = false
	_splash.amount = 90
	_splash.lifetime = 0.9
	_splash.direction = Vector3.UP
	_splash.spread = 65.0
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 6.5
	_splash.gravity = Vector3(0, -7.0, 0)
	_splash.scale_amount_min = 0.5
	_splash.scale_amount_max = 1.6
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.albedo_color = Color(0.62, 0.68, 0.74, 0.16)
	pm.albedo_texture = _puff()
	pm.vertex_color_use_as_albedo = true
	qm.material = pm
	_splash.mesh = qm
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	_splash.color_ramp = ramp
	add_child(_splash)
	_yaw = PI * 0.5    # stowed pointing back along the hose bed
	_want_yaw = PI * 0.5
	_lay()


## A soft round blob, so the splash is mist and not confetti.
static func _puff() -> Texture2D:
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			im.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2.0))
	return ImageTexture.create_from_image(im)


func _lay() -> void:
	_head.rotation.y = _yaw
	_barrel.rotation.x = _pitch


## Where the tip is, and which way it points, in the world.
func tip() -> Vector3:
	return _barrel.global_transform * TIP


func bore() -> Vector3:
	return -_barrel.global_basis.z


## Lay the gun on a point. Returns false if it is out of reach.
func aim_at(p: Vector3) -> bool:
	target = p
	var o := _head.global_position
	var flat := Vector3(p.x - o.x, 0, p.z - o.z)
	var local := global_basis.inverse() * flat
	_want_yaw = atan2(-local.x, -local.z)
	# Find the elevation that lands the water nearest the point. There is no
	# formula for it once the air has had its say and there is a house in the
	# way, so he does what an operator does: tries it high and low and walks
	# it on. A flat shot that would pass through the point is no good if the
	# front wall is in front of it.
	var space := get_world_3d().direct_space_state
	var best := 1e9
	var best_miss := 1e9
	var hole: bool = g.house.roof_y(p) != -INF and absf(p.y - g.house.roof_y(p)) < 0.6 and g.house.roof_state(p) == 2
	var dirf := flat.normalized()
	var from := o + Vector3(0, 0.34, 0) + dirf * 0.95
	var fine := 0.0
	for pass_i in 2:
		for k in (36 if pass_i == 0 else 17):
			var el := deg_to_rad(-12.0 + k * 2.0) if pass_i == 0 else fine + deg_to_rad((k - 8) * 0.25)
			var pts := Jet.path(space, from, dirf * cos(el) + Vector3.UP * sin(el), bar, true, [], true, g.house)
			# how near the water passes to the mark before something stops it
			var miss := 1e9
			for i in range(1, pts.size()):
				miss = minf(miss, Geometry3D.get_closest_point_to_segment(p, pts[i - 1], pts[i]).distance_to(p))
			# and where it ends up. Through a hole in a roof the mark is the room
			# under the hole, not the hole: water that passes the right place and
			# comes down in the next garden has done nothing.
			var last: Vector3 = pts[pts.size() - 1]
			var want := p
			if hole: want = Vector3(p.x, g.house.fh * (g.house.floors - 1) + 0.3, p.z)
			var off := Vector2(last.x - want.x, last.z - want.z).length()
			var score := miss + minf(off, 12.0) * (0.6 if hole else 0.25)
			if hole and not Jet.went_in: score += 6.0
			if score < best:
				best = score
				best_miss = miss
				_want_pitch = el
		fine = _want_pitch
	return best_miss < 2.5


func open(foam: bool) -> void:
	on = true
	_told = false
	_watch = 0.0
	_saw = Vector3.ZERO
	_foam = foam


func shut() -> void:
	on = false


func ready() -> bool:
	return absf(angle_difference(_yaw, _want_yaw)) < 0.03 and absf(_pitch - _want_pitch) < 0.03


func _process(dt: float) -> void:
	if g == null: return
	var dy := angle_difference(_yaw, _want_yaw)
	_yaw += clampf(dy, -slew * dt, slew * dt)
	_pitch += clampf(_want_pitch - _pitch, -slew * 0.6 * dt, slew * 0.6 * dt)
	# On the mark, he works it: a master stream held still drowns one spot.
	_work += dt
	var on_mark := 1.0 if (on and absf(dy) < 0.05) else 0.0
	_sweep = move_toward(_sweep, on_mark, dt * 0.8)
	var reach_m := maxf(Vector2(target.x - global_position.x, target.z - global_position.z).length(), 4.0)
	_head.rotation.y = _yaw + sin(_work * 1.25) * atan(1.3 / reach_m) * _sweep
	_barrel.rotation.x = _pitch + sin(_work * 0.8 + 1.0) * 0.022 * _sweep
	var dry: bool = g.water_left <= 0.0 and not g.hydrant_on
	var want := 1.0 if on and not dry else 0.0
	flow = move_toward(flow, want, dt * (1.2 if want > flow else 2.5))
	landing = Vector3.INF
	_mat.set_shader_parameter("flow", flow)
	_arc.visible = flow > 0.02
	_splash.emitting = false
	if flow <= 0.02:
		_acc = 0.0
		return
	var space := get_world_3d().direct_space_state
	var from := tip()
	var pts := Jet.path(space, from, bore(), bar, true, [], true, g.house)
	var inside := Jet.went_in
	_draw(pts)
	if pts.size() > 2:
		landing = pts[pts.size() - 1]
		_splash.global_position = landing + Vector3(0, 0.1, 0)
		_splash.emitting = flow > 0.4
	if not g.sim.running: return
	if not _told and flow > 0.9 and ready() and landing != Vector3.INF:
		# The operator watches where it goes for a few seconds as he works it
		# about, then says what he sees, once.
		_watch += dt
		if inside: _saw.x += dt
		elif g.house.roof_state(landing) == 1 and landing.y > g.house.fh * g.house.floors - 0.3: _saw.y += dt
		elif g.house.room_at(landing) >= 0: _saw.z += dt
		if _watch >= 3.0:
			_told = true
			if _saw.x > 0.8: g.say("It's going in through the roof.", 3.5)
			elif _saw.y > 1.5: g.say("Roof's still on. I'm washing slates up here: give me a window, or wait for it to come through.", 5.5)
			elif _saw.z > 1.0: g.say("Gun's going in.", 2.5)
	_acc += dt
	if _acc >= FireSim.DT:
		var foaming: bool = _foam and g.foaming(lpm * flow / 60.0 * _acc)
		_mat.set_shader_parameter("foam", 1.0 if foaming else 0.0)
		g.use_water(lpm * flow / 60.0 * _acc)
		Jet.throw(g, space, from, bore(), lpm * flow, bar, 0.04, _acc, [], foaming, 1.7, g.foam_rich if foaming else 1.0)
		_acc = 0.0


## The stream as a ribbon along its real path: two strips at right angles, so
## it has body from any side, widening as it breaks up.
func _draw(pts: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	if pts.size() < 3: return
	var run := 0.0
	var lens := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		run += pts[i].distance_to(pts[i - 1])
		lens.append(run)
	_mat.set_shader_parameter("len", run)
	for side in 2:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pts.size():
			var fwd := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var out := fwd.cross(Vector3.UP).normalized() if side == 0 else fwd.cross(fwd.cross(Vector3.UP)).normalized()
			var w := 0.05 + 0.5 * pow(lens[i] / maxf(run, 1.0), 1.5) * (lpm / 1900.0) ** 0.5
			_mesh.surface_set_uv(Vector2(0, lens[i]))
			_mesh.surface_add_vertex(pts[i] - out * w)
			_mesh.surface_set_uv(Vector2(1, lens[i]))
			_mesh.surface_add_vertex(pts[i] + out * w)
		_mesh.surface_end()
