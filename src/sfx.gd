class_name Sfx
extends Node3D
## Sound: one-shots in the world, plus loops that follow the simulation.

var bank := {}
var pool: Array[AudioStreamPlayer3D] = []
var ui: AudioStreamPlayer
var loops := {}
var fire: Array[AudioStreamPlayer3D] = []
const LOOPS := ["fire", "water", "steam", "rain", "breath", "smoke_alarm", "low_air", "siren", "engine"]


## Overall loudness, 0 to 1. A limiter sits behind it so no blast or alarm can spike.
static func master(v: float) -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -9.0
		lim.release = 0.25
		AudioServer.add_bus_effect(0, lim)
	AudioServer.set_bus_mute(0, v <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


func _ready() -> void:
	for n in ["fire", "water", "steam", "rain", "breath", "wood_hit", "wood_break", "glass", "door", "door_locked", "garage", "step0", "step1", "step2", "step3", "boom", "whoosh", "radio", "smoke_alarm", "low_air", "siren", "engine", "cough", "cough_child", "good", "click", "valve", "evac"]:
		var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
		if n in LOOPS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		bank[n] = s
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 45.0
		add_child(p)
		pool.append(p)
	ui = AudioStreamPlayer.new()
	ui.max_polyphony = 4
	add_child(ui)
	for i in 3: fire.append(_loop3d("fire", 5.0))
	for n in ["water", "steam", "breath", "low_air", "rain", "siren"]:
		var p := AudioStreamPlayer.new()
		p.stream = bank[n]
		p.volume_db = -80
		add_child(p)
		loops[n] = p
	loops["engine"] = _loop3d("engine", 6.0)
	loops["alarm"] = _loop3d("smoke_alarm", 5.0)


func _loop3d(n: String, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = bank[n]
	p.unit_size = unit
	p.max_distance = 50.0
	p.volume_db = -80
	p.attenuation_filter_cutoff_hz = 3500
	add_child(p)
	return p


func play_at(n: String, p: Vector3, db := 0.0, pitch := 0.06) -> void:
	for a in pool:
		if not a.playing:
			a.stream = bank[n]
			a.global_position = p
			a.volume_db = db
			a.pitch_scale = randf_range(1.0 - pitch, 1.0 + pitch)
			a.play()
			return


func play_ui(n: String, db := -6.0) -> void:
	ui.stream = bank[n]
	ui.volume_db = db
	ui.play()


## Loop volume 0..1; stops the voice entirely when silent.
func level(n: String, v: float, dt := 0.1) -> void:
	_lvl(loops[n], v, dt)


func _lvl(p: Node, v: float, dt: float) -> void:
	var cur := db_to_linear(p.volume_db)
	cur = lerpf(cur, v, minf(1.0, dt * 9.0))
	p.volume_db = linear_to_db(maxf(cur, 0.0001))
	if cur < 0.004 and v <= 0.0:
		if p.playing: p.stop()
	elif not p.playing: p.play(randf() * 1.5)


func fires(clusters: Array, dt: float) -> void:
	for i in 3:
		var v := 0.0
		if i < clusters.size():
			fire[i].global_position = fire[i].global_position.lerp(clusters[i][0], 0.2) if fire[i].playing else clusters[i][0]
			v = clampf(0.25 + clusters[i][1] / 9.0, 0.0, 1.5)
		_lvl(fire[i], v, dt * 0.4)


func silence() -> void:
	for k in loops: loops[k].stop(); loops[k].volume_db = -80
	for f in fire: f.stop(); f.volume_db = -80
