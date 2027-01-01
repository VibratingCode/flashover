class_name PropaneTank
extends Node3D
## Heats up in a fire, vents, then bursts. Water buys time.

signal burst(p)
var sim: FireSim
var sfx: Sfx
var heat := 0.0
var gone := false
var _t := 0.0
var _hiss := 0.0
var mesh: MeshInstance3D
var oxygen := false      ## a medical oxygen cylinder: taller, and what it lets go feeds the fire


func setup(s: FireSim, sound: Sfx, p: Vector3) -> void:
	sim = s
	sfx = sound
	position = p
	var b := MeshBatch.new()
	if oxygen:
		b.use(Color(0.08, 0.09, 0.1), 0, 0.4, 0.5).cyl(Vector3(0, 0.66, 0), 0.115, 1.28, 18)
		b.use(Color(0.9, 0.9, 0.88), 0, 0.4, 0.3).cyl(Vector3(0, 1.35, 0), 0.115, 0.1, 18, 0.04)
		b.use(Color(0.6, 0.5, 0.2), 0, 0.35, 0.8).cyl(Vector3(0, 1.44, 0), 0.03, 0.1, 10)
		b.cyl(Vector3(0, 1.5, 0), 0.05, 0.025, 10)
		mesh = b.instance(Looks.surf)
		add_child(mesh)
		return
	b.use(Color(0.78, 0.78, 0.76), 0, 0.3, 0.1)
	b.cyl(Vector3(0, 0.27, 0), 0.155, 0.3, 20)
	b.ball(Vector3(0, 0.42, 0), Vector3(0.155, 0.09, 0.155), 18, 8)
	b.ball(Vector3(0, 0.12, 0), Vector3(0.155, 0.07, 0.155), 18, 8)
	b.cyl(Vector3(0, 0.03, 0), 0.11, 0.06, 18, -1.0, false)
	b.cyl(Vector3(0, 0.56, 0), 0.1, 0.13, 18, -1.0, false)
	b.use(Color(0.7, 0.55, 0.2), 0, 0.3, 0.9).cyl(Vector3(0, 0.55, 0), 0.025, 0.12, 10)
	b.use(Color(0.7, 0.04, 0.03), 0, 0.5).box(Vector3(0, 0.3, 0.154), Vector3(0.14, 0.09, 0.012), 0.0)
	mesh = b.instance(Looks.surf)
	add_child(mesh)


func _process(dt: float) -> void:
	if gone or not sim.running: return
	_t += dt
	_hiss -= dt
	if _t < 0.4: return
	var s := sim.sample(global_position + Vector3(0, 0.4, 0))
	var hot: float = maxf(s.t, s.ts * 0.8)
	heat = clampf(heat + (clampf((hot - 160.0) / 420.0, -0.6, 1.4)) * 0.024 * _t, 0.0, 1.0)
	_t = 0.0
	if heat > 0.55 and _hiss <= 0.0:
		_hiss = lerpf(1.2, 0.35, heat)
		sfx.play_at("valve", global_position, lerpf(-6.0, 2.0, heat))
	if heat >= 1.0:
		gone = true
		mesh.visible = false
		sim.deposit(global_position + Vector3(0, 0.6, 0), 0.25, 2.6, 0.0, 0.0, 700.0, 6.0)
		if oxygen: sim.deposit(global_position + Vector3(0, 1.0, 0), 1.5, 3.2, 0.0, 0.0, 260.0)
		sfx.play_at("boom", global_position, 4.0)
		sfx.deafen(0.9)
		burst.emit(global_position)
