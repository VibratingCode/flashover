class_name Victim
extends Node3D
## Someone who needs carrying out. Carbon monoxide, heat and thin air add up to a dose (after Purser and Stewart);
## the mat outside stops the clock.

signal state_changed(v)
static var indoors := Rect2(-7.1, -5.1, 14.2, 10.2)   # the footprint of the building on this call, so a casualty knows when they are out
var sim: FireSim
var sfx: Sfx
var label := "Occupant"
var child := false
var room := ""
var fig: Figure
var hp := 1.0
var state := "down" # down, carried, safe, dead_safe
var found := false
var cohb := 0.0                 # share of blood taken up by carbon monoxide
var burns := 0.0
var hypoxia := 0.0
var _t := 0.0
var _cough := randf_range(3.0, 9.0)
var _smoke := 0.0                     # how thick the air they are lying in is
static var care := 1.0                # how much of the smoke somebody on a firefighter's shoulder still takes in
static var revive := 0.0              # seconds after they stop breathing that the medics can still get them back
var revived := false
var _stopped := 0.0                   # when they stopped breathing, in seconds on the clock
static var _hush := 0.0               # nobody starts coughing before this, anywhere


func setup(s: FireSim, sound: Sfx, p: Vector3, yaw: float, kid: bool, sd: int, who := "") -> void:
	sim = s
	sfx = sound
	child = kid
	fig = Figure.make("civ", sd, kid, who)
	fig.mat.set_shader_parameter("ext_k", 0.0)
	fig.mat.set_shader_parameter("body_temp", 41.0)
	add_child(fig)
	position = p
	rotation.y = yaw
	fig.set_pose("lie")


func chest() -> Vector3:
	return global_position + Vector3(0, 0.25, 0)


func pick_up(holder: Node3D) -> void:
	state = "carried"
	found = true
	reparent(holder, false)
	hang(holder.global_position, 0.0, 1.6)
	fig.set_pose("carried")
	state_changed.emit(self)


## Over the left shoulder: chest down the back, legs in front.
func hang(feet: Vector3, yaw: float, eye: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	global_transform = Transform3D(b * Basis(Vector3.UP, 0.12), feet + b * Vector3(-0.33, maxf(eye - 0.33, 0.45), 0.10))


func put_down(world: Node3D, p: Vector3, yaw: float, safe: bool) -> void:
	reparent(world, false)
	transform = Transform3D(Basis(Vector3.UP, yaw), p)
	if safe and hp <= 0.0 and revive > 0.0 and Time.get_ticks_msec() * 0.001 - _stopped < revive:
		hp = 0.12            # not well, but breathing: the medics got there in time
		revived = true
	state = ("safe" if hp > 0.0 else "dead_safe") if safe else "down"
	fig.set_pose("sit" if safe and hp > 0.35 else "lie")
	fig.mat.set_shader_parameter("ext_k", 1.0 if safe else 0.0)
	state_changed.emit(self)


func _process(dt: float) -> void:
	if state in ["safe", "dead_safe"]: return
	_t += dt
	if hp > 0.0:
		# People cough because of what they are breathing, so in clean air they
		# do not; and somebody far gone has stopped. One person coughs at a time
		# in the whole building: two at once from two rooms is not a clue to
		# where anybody is, it is a noise.
		_cough -= dt
		if _cough < 0.0:
			var now := Time.get_ticks_msec() * 0.001
			if _smoke < 0.03 or hp < 0.22: _cough = randf_range(2.0, 4.0)
			elif now < _hush: _cough = _hush - now + randf_range(0.5, 2.5)
			else:
				_cough = randf_range(7.0, 15.0) / clampf(0.6 + _smoke * 3.0, 0.6, 1.6)
				_hush = now + 3.2
				sfx.play_at("cough_child" if child else "cough", global_position + Vector3(0, 0.3, 0), -7.0 + 5.0 * clampf(hp, 0.0, 1.0), 0.04)
	if _t < 0.5: return
	var s := sim.sample(global_position + Vector3(0, 0.2 if state == "down" else 0.1, 0))
	_smoke = s.s
	if state == "carried": fig.mat.set_shader_parameter("ext_k", 0.0 if indoors.has_point(Vector2(global_position.x, global_position.z)) else 1.0)
	if hp > 0.0 and sim.running:
		var m := _t / 60.0
		var rmv := 8.5 * (0.6 if child else 1.0)       # litres breathed a minute, lying still
		var mask := care if state == "carried" else 1.0   # oxygen and a mask on the way out
		cohb += 3.317e-7 * pow(s.co * 10000.0, 1.036) * rmv * m * (2.2 if child else 1.0) * mask # small bodies fill faster
		if s.t > 45.0: burns += pow(minf(s.t, 600.0), 3.61) / 4.1e8 * m
		var o2: float = s.o * 20.9
		if o2 < 15.0: hypoxia += m / exp(8.13 - 0.54 * (20.9 - o2))
		hp = clampf(1.0 - cohb / 0.55 - burns - hypoxia, 0.0, 1.0)
		if hp <= 0.0:
			_stopped = Time.get_ticks_msec() * 0.001
			state_changed.emit(self)
	_t = 0.0
