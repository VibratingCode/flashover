class_name Sfx
extends Node3D
## The mix.
##
## Five buses. [b]World[/b] carries everything that happens in a place and owns
## the room: a reverb whose size and damping follow the space you are standing
## in, and a filter that shuts as a wall comes between you and a sound, as the
## mask fogs, or as a blast takes your hearing. [b]Close[/b] is your own body,
## which no room touches. [b]Radio[/b] is band-limited and squashed the way a
## set is, and ducks the world while it talks. [b]Ui[/b] is dry. [b]Master[/b]
## holds the limiter, so nothing — no blast, no alarm — can ever spike.

## Where each bus sits before anything moves it. A steady bed around -20 dBFS
## leaves the glass, the blasts and the building coming down somewhere to go.
const WORLD_DB := -11.0
const CLOSE_DB := -8.0
const RADIO_DB := -4.0

const BUS_WORLD := "World"
const BUS_CLOSE := "Close"
const BUS_RADIO := "Radio"
const BUS_UI := "Ui"

## Loops, and the bus each one lives on.
const LOOPS := {
	fire_sub = BUS_WORLD, fire_body = BUS_WORLD, fire_crackle = BUS_WORLD, fire_hiss = BUS_WORLD,
	water_jet = BUS_CLOSE, water_fog = BUS_CLOSE, water_hit = BUS_WORLD, steam = BUS_WORLD,
	breath_calm = BUS_CLOSE, breath_work = BUS_CLOSE, breath_hard = BUS_CLOSE,
	heart = BUS_CLOSE, low_air = BUS_CLOSE, pass_pre = BUS_CLOSE, pass_full = BUS_CLOSE,
	engine = BUS_WORLD, pump = BUS_WORLD, siren = BUS_WORLD, smoke_alarm = BUS_WORLD,
	rain = BUS_WORLD, rain_in = BUS_WORLD, wind = BUS_WORLD,
}

## One-shots. A name ending in a digit is one take of several; ask for the stem.
const SHOTS := [
	"pop0", "pop1", "pop2", "pop3", "crack0", "crack1", "crack2", "crack3",
	"flashover", "rollover", "vent",
	"steam_burst0", "steam_burst1", "steam_burst2",
	"gear0", "gear1", "gear2", "reg_click", "hose_drag",
	"step0", "step1", "step2", "step3", "step4", "step5",
	"step_soft0", "step_soft1", "step_soft2", "step_soft3",
	"door_open", "door_close", "door_locked", "door_force", "garage",
	"glass0", "glass1", "glass2", "wood_hit0", "wood_hit1", "wood_hit2", "wood_hit3",
	"wood_break", "debris0", "debris1", "debris2", "debris3", "collapse", "boom",
	"evac", "cough0", "cough1", "cough2", "cough3", "cough4", "cough_child0", "cough_child1", "cough_child2", "moan",
	"radio", "radio_on", "radio_off", "click", "tick", "ack", "good", "bad", "valve", "whoosh",
]

## How a room sounds: [reverb seconds, damping, wet].
const ROOMS := {
	outside = [0.25, 0.9, 0.04],
	tile = [1.5, 0.18, 0.34],
	wood = [0.85, 0.42, 0.24],
	carpet = [0.55, 0.72, 0.15],
	hard = [2.2, 0.12, 0.42],
}

var bank := {}
var takes := {}                       # stem -> [names]
var pool: Array[AudioStreamPlayer3D] = []
var loops := {}
var fire_bed := {}                    # the four fire layers, at the main seat
var fire_far: Array[AudioStreamPlayer3D] = []
var ui: AudioStreamPlayer
var radio_out: AudioStreamPlayer
var breath_now := "breath_calm"

var _world := 0
var _close := 0
var _radio := 0
var _verb: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
var _duck := 0.0                      # how hard the radio is holding the world down
var _ring := 0.0                      # hearing taken by a blast, 0..1
var _room := [0.85, 0.42, 0.24]
var _want := [0.85, 0.42, 0.24]
var _occl := 0.0
var _crack_t := 0.0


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
	_buses()
	for n in LOOPS:
		var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		bank[n] = s
	for n in SHOTS:
		bank[n] = load("res://audio/%s.wav" % n)
		var stem: String = n.rstrip("0123456789")
		if stem != n:
			if not takes.has(stem): takes[stem] = []
			takes[stem].append(n)
	# a pool for everything that happens once, somewhere
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 48.0
		p.bus = BUS_WORLD
		p.attenuation_filter_cutoff_hz = 9000
		p.attenuation_filter_db = -14.0
		add_child(p)
		pool.append(p)
	# the fire's four layers, all at the seat of the main body of fire
	for n in ["fire_sub", "fire_body", "fire_crackle", "fire_hiss"]:
		fire_bed[n] = _voice3d(n, 7.0 if n == "fire_sub" else 5.0, 60.0)
	for i in 2:
		fire_far.append(_voice3d("fire_body", 4.5, 45.0))
	# loops you hear from where they are
	loops["engine"] = _voice3d("engine", 7.0, 60.0)
	loops["pump"] = _voice3d("pump", 4.0, 40.0)
	loops["smoke_alarm"] = _voice3d("smoke_alarm", 5.0, 45.0)
	loops["steam"] = _voice3d("steam", 4.0, 30.0)
	loops["water_hit"] = _voice3d("water_hit", 4.0, 30.0)
	# loops that are simply around you, or inside the mask
	for n in ["water_jet", "water_fog", "breath_calm", "breath_work", "breath_hard",
			"heart", "low_air", "pass_pre", "pass_full", "rain", "rain_in", "wind", "siren"]:
		var p := AudioStreamPlayer.new()
		p.stream = bank[n]
		p.bus = LOOPS[n]
		p.volume_db = -80
		add_child(p)
		loops[n] = p
	ui = AudioStreamPlayer.new()
	ui.bus = BUS_UI
	ui.max_polyphony = 4
	add_child(ui)
	radio_out = AudioStreamPlayer.new()
	radio_out.bus = BUS_RADIO
	radio_out.max_polyphony = 3
	add_child(radio_out)


func _buses() -> void:
	if AudioServer.get_bus_index(BUS_WORLD) >= 0:
		_find_buses()
		return
	var make := func(name: String) -> int:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
		return i
	_world = make.call(BUS_WORLD)
	_close = make.call(BUS_CLOSE)
	_radio = make.call(BUS_RADIO)
	make.call(BUS_UI)
	AudioServer.set_bus_volume_db(_world, WORLD_DB)
	AudioServer.set_bus_volume_db(_close, CLOSE_DB)
	AudioServer.set_bus_volume_db(_radio, RADIO_DB)

	# the room you are standing in
	_verb = AudioEffectReverb.new()
	_verb.room_size = 0.6
	_verb.damping = 0.4
	_verb.wet = 0.2
	_verb.dry = 1.0
	_verb.spread = 0.9
	_verb.predelay_msec = 12.0
	AudioServer.add_bus_effect(_world, _verb)
	# walls, the mask, and what a blast leaves you with
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 20000.0
	_muffle.resonance = 0.2
	AudioServer.add_bus_effect(_world, _muffle)
	var glue := AudioEffectCompressor.new()
	glue.threshold = -16.0
	glue.ratio = 3.0
	glue.attack_us = 8000.0
	glue.release_ms = 180.0
	AudioServer.add_bus_effect(_world, glue)

	# your own body: close, dry, and a little compressed so it never disappears
	var body := AudioEffectCompressor.new()
	body.threshold = -20.0
	body.ratio = 4.0
	body.attack_us = 4000.0
	body.release_ms = 120.0
	AudioServer.add_bus_effect(_close, body)

	# the set: 350 Hz to 3 kHz, squashed, with the edge a small speaker gives
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 340.0
	AudioServer.add_bus_effect(_radio, hp)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3200.0
	AudioServer.add_bus_effect(_radio, lp)
	var squash := AudioEffectCompressor.new()
	squash.threshold = -24.0
	squash.ratio = 8.0
	squash.attack_us = 2000.0
	squash.release_ms = 90.0
	AudioServer.add_bus_effect(_radio, squash)
	var grit := AudioEffectDistortion.new()
	grit.mode = AudioEffectDistortion.MODE_OVERDRIVE
	grit.drive = 0.18
	grit.post_gain = -2.0
	AudioServer.add_bus_effect(_radio, grit)


func _find_buses() -> void:
	_world = AudioServer.get_bus_index(BUS_WORLD)
	_close = AudioServer.get_bus_index(BUS_CLOSE)
	_radio = AudioServer.get_bus_index(BUS_RADIO)
	for i in AudioServer.get_bus_effect_count(_world):
		var e := AudioServer.get_bus_effect(_world, i)
		if e is AudioEffectReverb: _verb = e
		elif e is AudioEffectLowPassFilter: _muffle = e


func _voice3d(n: String, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = bank[n] if bank.has(n) else load("res://audio/%s.wav" % n)
	p.unit_size = unit
	p.max_distance = far
	p.volume_db = -80
	p.bus = BUS_WORLD
	p.attenuation_filter_cutoff_hz = 6000
	p.attenuation_filter_db = -18.0
	add_child(p)
	return p


# ------------------------------------------------------------------ playing

## One take of `n`. Pass a stem such as "step" to get a different take each time.
func pick(n: String) -> String:
	if takes.has(n): return str(takes[n][randi() % takes[n].size()])
	return n


func play_at(n: String, p: Vector3, db := 0.0, pitch := 0.06) -> void:
	var name := pick(n)
	if not bank.has(name): return
	var quietest: AudioStreamPlayer3D = null
	for a in pool:
		if not a.playing:
			quietest = a
			break
		if quietest == null or a.volume_db < quietest.volume_db: quietest = a
	if quietest == null: return
	quietest.stream = bank[name]
	quietest.global_position = p
	quietest.volume_db = db
	quietest.pitch_scale = maxf(0.3, randf_range(1.0 - pitch, 1.0 + pitch))   # a spread over 1 must not ask for a pitch of nothing
	quietest.play()


func play_ui(n: String, db := -6.0) -> void:
	var name := pick(n)
	if not bank.has(name): return
	ui.stream = bank[name]
	ui.volume_db = db
	ui.play()


## Over the radio: band-limited, squashed, and it holds the world down while it talks.
func play_radio(n: String, db := -6.0) -> void:
	var name := pick(n)
	if not bank.has(name): return
	radio_out.stream = bank[name]
	radio_out.volume_db = db
	radio_out.play()
	_duck = maxf(_duck, 1.0)


## A blast close by: the mix drops away and comes back over a few seconds.
func deafen(amount := 1.0) -> void:
	_ring = clampf(_ring + amount, 0.0, 1.0)


# ------------------------------------------------------------------ the room

## Describe the space the listener is in, so the reverb can follow them.
## `kind` is a flooring name, or "outside", or "hard" for bare concrete.
func space(kind: String, size := 1.0) -> void:
	var r: Array = ROOMS.get(kind, ROOMS.wood)
	_want = [r[0] * clampf(size, 0.6, 1.6), r[1], r[2]]


## 0 is a clear line to what you are hearing, 1 is a wall in the way.
func occlude(v: float) -> void:
	_occl = clampf(v, 0.0, 1.0)


func _process(dt: float) -> void:
	for i in 3:
		_room[i] = lerpf(_room[i], _want[i], minf(1.0, dt * 2.5))
	if _verb:
		_verb.room_size = clampf(_room[0] * 0.42, 0.0, 1.0)
		_verb.damping = _room[1]
		_verb.wet = _room[2] * (1.0 - _ring * 0.4)
	# A wall takes the top off. So does a blast, for longer.
	_ring = maxf(0.0, _ring - dt * 0.33)
	if _muffle:
		var open := lerpf(20000.0, 900.0, _occl)
		_muffle.cutoff_hz = minf(open, lerpf(20000.0, 420.0, _ring * _ring))
	_duck = maxf(0.0, _duck - dt * 1.6)
	if radio_out and radio_out.playing: _duck = 1.0
	AudioServer.set_bus_volume_db(_world, WORLD_DB - 7.0 * _duck - 9.0 * _ring)
	AudioServer.set_bus_volume_db(_close, CLOSE_DB - 3.0 * _duck - 4.0 * _ring)


# ------------------------------------------------------------------ the fire

## Mix the four beds against what the fire is actually doing.
##
## `heat` is how hard it is burning where you are, `size` how much of it there
## is, `air` how much is moving. Apart the beds are noise; moving against each
## other they are a fire in a room.
func fires(clusters: Array, dt: float, heat: float, size: float, air: float) -> void:
	var seat: Vector3 = clusters[0][0] if clusters.size() > 0 else Vector3.ZERO
	var strength: float = clusters[0][1] if clusters.size() > 0 else 0.0
	var on := clusters.size() > 0 and strength > 0.05
	for n in fire_bed:
		var p: AudioStreamPlayer3D = fire_bed[n]
		if on: p.global_position = p.global_position.lerp(seat, 0.25) if p.playing else seat
	var near: float = clampf(0.25 + strength / 11.0, 0.0, 1.0)
	_lvl(fire_bed.fire_sub, (0.18 + size * 0.42) * near if on else 0.0, dt * 0.35)
	_lvl(fire_bed.fire_body, (0.22 + heat * 0.38) * near if on else 0.0, dt * 0.5)
	_lvl(fire_bed.fire_crackle, (0.12 + heat * 0.3) * near if on else 0.0, dt * 0.8)
	_lvl(fire_bed.fire_hiss, (0.06 + air * 0.26) * near if on else 0.0, dt * 0.7)
	for i in fire_far.size():
		var v := 0.0
		var j := i + 1
		if j < clusters.size():
			fire_far[i].global_position = fire_far[i].global_position.lerp(clusters[j][0], 0.2) if fire_far[i].playing else clusters[j][0]
			v = clampf(0.08 + clusters[j][1] / 26.0, 0.0, 0.34)
		_lvl(fire_far[i], v, dt * 0.4)
	# and the odd pop or split out of it, where it is burning
	if on:
		_crack_t -= dt
		if _crack_t <= 0.0:
			_crack_t = randf_range(0.25, 1.6) / maxf(0.25, size * 2.0 + 0.3)
			var at: Vector3 = clusters[randi() % clusters.size()][0]
			at += Vector3(randf_range(-1, 1), randf_range(-0.5, 0.8), randf_range(-1, 1))
			if randf() < 0.72: play_at("pop", at, randf_range(-14.0, -5.0), 0.2)
			else: play_at("crack", at, randf_range(-16.0, -7.0), 0.18)


## Breathing follows what you are doing: three rhythms, crossfaded.
func breathe(work: float, v: float, dt: float) -> void:
	var want := "breath_calm"
	if work > 0.62: want = "breath_hard"
	elif work > 0.3: want = "breath_work"
	if want != breath_now and db_to_linear(loops[breath_now].volume_db) < 0.25:
		breath_now = want
	for n in ["breath_calm", "breath_work", "breath_hard"]:
		_lvl(loops[n], v if n == breath_now else 0.0, dt * (1.4 if n == breath_now else 1.0))


# ------------------------------------------------------------------ plumbing

## Loop volume 0..1; stops the voice entirely when silent.
func level(n: String, v: float, dt := 0.1) -> void:
	if loops.has(n): _lvl(loops[n], v, dt)


func _lvl(p: Node, v: float, dt: float) -> void:
	var cur := db_to_linear(p.volume_db)
	cur = lerpf(cur, v, minf(1.0, dt * 9.0))
	p.volume_db = linear_to_db(maxf(cur, 0.0001))
	if cur < 0.004 and v <= 0.0:
		if p.playing: p.stop()
	elif not p.playing:
		p.play(randf() * 1.5)


func silence() -> void:
	for k in loops:
		loops[k].stop()
		loops[k].volume_db = -80
	for k in fire_bed:
		fire_bed[k].stop()
		fire_bed[k].volume_db = -80
	for f in fire_far:
		f.stop()
		f.volume_db = -80
	for p in pool: p.stop()
	_ring = 0.0
	_duck = 0.0
	_occl = 0.0
