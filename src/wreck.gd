class_name Wreck
extends Node3D
## A car in a fire. It is not one object burning: it is four tyres that let go
## one at a time, gas struts and bumper rams that fire off like shot, glass
## that goes, and on an electric car a battery that will keep coming back
## until it is cold all the way through.

signal bang(p: Vector3, what: String)
var sim: FireSim
var sfx: Sfx
var ev := false
var store := 0.0          ## an electric car's battery: 1 in full runaway, 0 cold right through
var lit := false          ## the battery has gone into runaway
var _wheels: Array = []   # [position, gone]
var _struts := 3
var _strut_t := 0.0
var _glass := false
var _t := 0.0
var _jet := 0.0
var _vent := 0.0
var _cooled := 0.0        # kilograms of water that have landed on the pack since the last look
var _dry := 0.0           # seconds since any did

const PACK_KG := 280.0    ## water the battery takes, put where it counts, before it is cold


func setup(s: FireSim, sound: Sfx, at: Transform3D, electric: bool) -> void:
	sim = s
	sfx = sound
	global_transform = at
	ev = electric
	for x: float in [-0.79, 0.79]:
		for z: float in [1.31, -1.31]: _wheels.append([at * Vector3(x, 0.33, z), false, randf_range(9.0, 38.0)])
	store = 0.0
	_strut_t = randf_range(8.0, 22.0)
	if ev: sim.watered.connect(_watered)


## Water counts against the battery only where it can reach it: low, at the
## sills or on the ground right beside the car. Over the roof it does nothing.
func _watered(p: Vector3, kg: float) -> void:
	var l: Vector3 = global_transform.affine_inverse() * p
	if l.y < 0.6 and absf(l.x) < 1.35 and absf(l.z) < 2.5: _cooled += kg


func pack() -> Vector3:
	return global_transform * Vector3(0, 0.3, -0.1)


func live() -> bool:
	return ev and lit and store > 0.02


func _process(dt: float) -> void:
	if sim == null or not sim.running: return
	_t += dt
	if _t < 0.25: return
	var step := _t
	_t = 0.0
	var body := sim.sample(global_transform * Vector3(0, 0.9, 0))
	var hot: float = maxf(body.t, body.ts * 0.8)
	if hot > 330.0 and not _glass:
		_glass = true
		sfx.play_at("glass", global_transform * Vector3(0, 1.1, 0), -2.0)
	for w: Array in _wheels:
		if w[1]: continue
		var s := sim.sample(w[0])
		if maxf(s.t, s.ts) > 420.0: w[2] -= step       # a tyre takes a while in the fire before it lets go
		if w[2] <= 0.0:
			w[1] = true
			sim.deposit(w[0], 0.2, 0.9, 0.0, 0.0, 120.0, 1.6)
			sfx.play_at("boom", w[0], -7.0, 0.5)
			bang.emit(w[0], "tyre")
	if _struts > 0 and hot > 480.0: _strut_t -= step
	if _struts > 0 and _strut_t <= 0.0:
		_struts -= 1
		_strut_t = randf_range(9.0, 30.0)
		var p: Vector3 = global_transform * Vector3(randf_range(-0.6, 0.6), 0.8, [2.0, -2.0][randi() % 2])
		sfx.play_at("debris", p, 0.0, 0.3)
		sfx.play_at("boom", p, -13.0, 0.9)
		bang.emit(p, "strut")
	if not ev: return
	# --- the battery
	var c := sim.sample(pack())
	if not lit:
		if maxf(c.t, c.ts) > 260.0:
			lit = true
			store = 1.0
			bang.emit(pack(), "battery")
		return
	if store <= 0.0: return
	# water on the pack itself takes the heat out of it; leave it alone and it soaks back up
	if _cooled > 0.0:
		store = maxf(0.0, store - _cooled / PACK_KG)
		_cooled = 0.0
		_dry = 0.0
	else:
		_dry += step
		if _dry > 2.0: store = minf(1.0, store + step / 80.0)
	if store <= 0.0:
		bang.emit(pack(), "cold")
		return
	# cells going off: jets of flame out from under the sills, a few seconds apart, whatever you do above them
	_jet -= step
	_vent -= step
	if _jet <= 0.0:
		_jet = lerpf(4.2, 1.6, store) * randf_range(0.7, 1.3)
		var side := 1.0 if randf() < 0.5 else -1.0
		var at: Vector3 = global_transform * Vector3(side * randf_range(0.5, 1.0), 0.25, randf_range(-1.2, 1.0))
		sim.deposit(at, 0.3, 0.8, 0.0, 0.0, 450.0 * (0.4 + 0.6 * store), 0.3)
		sim.deposit(pack(), 0.3, 0.7, 0.0, 0.0, 250.0 * store)
		sfx.play_at("whoosh", at, lerpf(-12.0, -2.0, store), 0.25)
		if randf() < 0.35: sfx.play_at("boom", at, -16.0, 1.2)
	if _vent <= 0.0:
		_vent = 1.1
		sfx.play_at("valve", pack(), lerpf(-20.0, -7.0, store), 0.2)
