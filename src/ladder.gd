class_name Ladder
extends Node3D
## A way up the outside of the building, and a way down it that does not go
## through the fire.
##
## There are two. The ground ladder is an aluminium extension ladder off the
## side of the engine: the crew carry it round, foot it, raise it against the
## wall under a window and run the fly section up to the sill. The aerial is
## the turntable ladder on the engine itself: it stays bedded along the body
## until you call for it, then lifts, swings and runs out to the window.
##
## Either one is climbed a rung at a time. At the head of it the window is in
## front of your face: if the glass is still in, it has to come out before
## anybody goes through it.

var g: Node
var aerial := false
var window: HouseWindow = null
var foot := Vector3.ZERO      ## where your feet are on the bottom rung (the turntable, for the aerial)
var head := Vector3.ZERO      ## where your feet are at the top: a metre short of the tip, hands on the last rungs
var tip := Vector3.ZERO       ## the top of the ladder, on the sill
var mount := Vector3.ZERO     ## where you stand on the ground to get onto it
var into := Vector3.ZERO      ## where you are standing once you are through the window
var footed := false            ## raised, run out and footed: fit to climb
var busy := false             ## moving
var footer: Node3D = null     ## the firefighter footing a ground ladder, while it goes up

var _pivot: Node3D            # sits at the foot, and is turned to lie along the ladder
var _parts: Array = []        # the sections, bottom first
var _sect := 4.0              # length of one section
var _ext := 0.0               # 0 nested, 1 run out to the full length
var _want_len := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _phase := ""
var _t := 0.0
var _rams: Array = []
var _said := false
var _steps := Vector3.ZERO    # the foot of the steps up the side of the engine
var _base: Node3D             # the turntable deck, which turns with the ladder
var _rise := 0.0              # a ground ladder going up: 0 flat on the grass, 1 against the wall
var _out := Vector3.BACK      # the way out from the wall
var _from := Transform3D.IDENTITY

const ALLOY := Color(0.74, 0.75, 0.76)
const PITCH := 72.0           # degrees: a quarter of the height out from the wall, as the drill has it
const REACH_GROUND := 10.5    # metres of ladder off the side of the engine
const REACH_AERIAL := 30.0
const BED := 0.07             # the aerial lies a few degrees up when bedded, clear of the light bar
const HEEL := 0.55            # how far above the deck the heel pin is


func length() -> float:
	return foot.distance_to(head)


## The way up it, as a line you climb: the ladder itself, and for the aerial
## the steps up the side of the engine first.
func line() -> PackedVector3Array:
	if aerial: return PackedVector3Array([_steps, _steps + Vector3(0, foot.y - _steps.y, 0), foot, head])
	return PackedVector3Array([foot, head])


func span() -> float:
	var l := line()
	var d := 0.0
	for i in l.size() - 1: d += l[i].distance_to(l[i + 1])
	return d


## Where your feet are, t metres up it.
func where(t: float) -> Vector3:
	var l := line()
	for i in l.size() - 1:
		var seg := l[i].distance_to(l[i + 1])
		if t <= seg or i == l.size() - 2:
			var a := (l[i + 1] - l[i]) / maxf(seg, 0.001)
			var up := Vector3.UP - a * Vector3.UP.dot(a)
			return l[i] + a * clampf(t, 0.0, seg) + (up.normalized() * 0.06 if up.length() > 0.05 else Vector3.ZERO)
		t -= seg
	return head


func axis() -> Vector3:
	return (head - foot).normalized()


## The face you climb on: square to the ladder, on the side away from the wall.
func face() -> Vector3:
	var a := axis()
	return (Vector3.UP - a * Vector3.UP.dot(a)).normalized()


## Can somebody go through at the top?
func open() -> bool:
	return window == null or window.broken


# ------------------------------------------------------------------ where it can go

## Where a ladder to this window would stand: {ok, head, foot, into, out, why}.
static func plan(game: Node, w: HouseWindow, from_pivot := Vector3.INF) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = game.get_viewport().get_world_3d().direct_space_state
	var out := Vector3.ZERO
	out[w.axis] = w.outward
	var sill := w.global_position
	# the floor inside
	var inside := w.centre() - out * 0.85
	var fl := space.intersect_ray(PhysicsRayQueryParameters3D.create(inside, inside - Vector3(0, 4.0, 0), 1))
	var into: Vector3 = ((fl.position as Vector3) + Vector3(0, 0.05, 0)) if fl else inside - Vector3(0, 1.4, 0)
	if from_pivot != Vector3.INF:
		var at := sill + out * 0.25 - Vector3(0, 0.05, 0)
		var far := from_pivot.distance_to(at)
		if far > REACH_AERIAL: return {ok = false, why = "That one is past the reach of the aerial: %d metres." % int(far)}
		if at.y < from_pivot.y - 0.6: return {ok = false, why = "That window is below the turntable. Use a ground ladder or the door."}
		var q := PhysicsRayQueryParameters3D.create(from_pivot + Vector3(0, 0.6, 0), at + out * 0.3 + Vector3(0, 0.4, 0), 1)
		var hit := space.intersect_ray(q)
		if hit and (hit.position as Vector3).distance_to(from_pivot) > 3.5:
			return {ok = false, why = "The building is in the way of the aerial from where the engine stands."}
		var ax := (at - from_pivot).normalized()
		return {ok = true, tip = at, head = at - ax * 0.9, foot = from_pivot, into = into, out = out}
	# a ground ladder: its tip on the sill, its foot a quarter of the height out from the wall
	var top := sill + out * 0.12 - Vector3(0, 0.05, 0)
	var probe := top + out * 1.0
	var gr := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe - Vector3(0, 14.0, 0), 1))
	if not gr: return {ok = false, why = "There is nothing under that window to stand a ladder on."}
	var gy: float = (gr.position as Vector3).y
	var rise: float = top.y - gy
	if rise < 1.9: return {ok = false, why = "You can reach that window from the ground."}
	var run: float = rise / tan(deg_to_rad(PITCH))
	var foot := Vector3(top.x, gy, top.z) + out * run
	var fr := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 1.0, 0), foot - Vector3(0, 1.5, 0), 1))
	if not fr or absf((fr.position as Vector3).y - gy) > 0.5 or (fr.normal as Vector3).y < 0.85:
		return {ok = false, why = "No footing under that window: the ground falls away."}
	foot.y = (fr.position as Vector3).y
	if foot.distance_to(top) > REACH_GROUND: return {ok = false, why = "That window is too high for the ladder on the engine."}
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 0.35, 0), top + out * 0.1, 1)):
		return {ok = false, why = "Something is in the way under that window: a roof or a porch. Pick another."}
	var axis := (top - foot).normalized()
	return {ok = true, tip = top, head = top - axis * 1.0, foot = foot, into = into, out = out}


# ------------------------------------------------------------------ building it

## The ladder off the side of the engine, pitched to a window.
func pitch_to(game: Node, w: HouseWindow, where: Dictionary) -> void:
	g = game
	aerial = false
	window = w
	head = where.head
	tip = where.tip
	foot = where.foot
	mount = foot + where.out * 0.55
	into = where.into
	_out = where.out
	var flat: Vector3 = where.out
	_yaw = atan2(-flat.x, -flat.z)            # facing the wall
	_pivot = Node3D.new()
	_pivot.position.y = 0.05
	add_child(_pivot)
	_want_len = foot.distance_to(tip) + 0.25  # a rung above the sill
	_sect = clampf(_want_len * 0.5 + 0.7, 3.2, 6.0)
	for k in 2: _parts.append(_ground_section(_sect, 0.44 - k * 0.07, k))
	_rise = 0.0
	_ext = 0.0
	_phase = "carry"
	busy = true
	visible = false                           # still on the engine
	_pose()


## Where the one footing it stands: beside the foot, out of the climber's way.
func side_spot() -> Vector3:
	return mount + Vector3(_out.z, 0.0, -_out.x) * 0.75


## Off the engine and onto a shoulder.
func shoulder(who: Node3D) -> void:
	footer = who
	visible = true
	_t = 0.0


## Back onto the engine, or simply gone: it is being moved.
func strike() -> void:
	footed = false
	busy = false
	queue_free()


func _ground_section(l: float, w: float, k: int) -> Node3D:
	var b := MeshBatch.new()
	b.ext = 1.0
	b.use(ALLOY, 0, 0.32, 0.92)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * w * 0.5, l * 0.5, 0), Vector3(0.028, l, 0.074), 0.006)
		# the channel a rail is rolled to: a lip each side
		for z: float in [-0.037, 0.037]: b.box(Vector3(s * (w * 0.5 - 0.012), l * 0.5, z), Vector3(0.05, l, 0.006), 0.0)
	var n := int(l / 0.3)
	for i in n:
		var y := 0.18 + i * 0.3
		if y > l - 0.1: break
		b.use(ALLOY, 13, 0.4, 0.9).tube(Vector3(-w * 0.5, y, 0), Vector3(w * 0.5, y, 0), 0.017, 0.017, 10)
	if k == 0:
		# feet: a swivel shoe with a rubber tread, and the spurs for soft ground
		for s: float in [-1.0, 1.0]:
			b.use(Color(0.05, 0.05, 0.05), 0, 0.9).box(Vector3(s * w * 0.5, 0.02, 0.02), Vector3(0.07, 0.04, 0.16), 0.01)
			b.use(Color(0.55, 0.06, 0.03), 0, 0.4).box(Vector3(s * w * 0.5, 0.2, 0), Vector3(0.036, 0.3, 0.08), 0.004)
		# the pawls' rope and its pulley
		b.use(Color(0.78, 0.74, 0.62), 0, 0.9).tube(Vector3(w * 0.5 - 0.05, 0.4, 0.05), Vector3(w * 0.5 - 0.05, l - 0.15, 0.05), 0.006, 0.006, 6)
		b.use(Color(0.1, 0.1, 0.1), 0, 0.5).cyl(Vector3(w * 0.5 - 0.05, l - 0.12, 0.05), 0.035, 0.02, 12)
	else:
		# the fly: pawls that lock on a rung, and caps so it slides on the wall and not into it
		for s: float in [-1.0, 1.0]:
			b.use(Color(0.5, 0.5, 0.52), 0, 0.3, 1.0).box(Vector3(s * (w * 0.5 + 0.02), 0.22, -0.02), Vector3(0.03, 0.2, 0.05), 0.004)
			b.use(Color(0.72, 0.3, 0.04), 0, 0.5).box(Vector3(s * w * 0.5, l - 0.05, 0), Vector3(0.05, 0.1, 0.09), 0.012)
	var mi := b.instance(Looks.surf)
	mi.position.z = 0.05 * k             # the fly rides on the wall side of the bed
	_pivot.add_child(mi)
	return mi


## The turntable ladder on the engine, bedded along the body until it is called for.
func bed_on(game: Node, at: Transform3D) -> void:
	g = game
	aerial = true
	global_transform = at
	foot = at * Vector3(0, HEEL, 0)
	head = foot + at.basis.x * 3.0
	tip = head
	# the steps up to the turntable are on the side of the engine that faces the building
	_steps = at * Vector3(0.0, 0.0, -1.32)
	_steps.y = 0.05
	mount = _steps + at.basis.z * -0.5
	_sect = 7.4
	# the turntable: a deck that turns, a pedestal, and the heel the ladder hinges on
	var b := MeshBatch.new()
	b.ext = 1.0
	b.use(Color(0.1, 0.1, 0.11), 13, 0.5, 0.6).cyl(Vector3(0, 0.06, 0), 0.82, 0.12, 28)
	b.use(Color(0.42, 0.015, 0.012), 0, 0.2, 0.1).cyl(Vector3(0, 0.2, 0), 0.5, 0.18, 24)
	b.use(Color(0.62, 0.63, 0.65), 0, 0.2, 1.0)
	for s: float in [-1.0, 1.0]: b.box(Vector3(-0.05, 0.42, s * 0.53), Vector3(0.6, 0.5, 0.06), 0.01)
	# the operator's pedestal and its rail
	b.use(Color(0.14, 0.14, 0.15), 0, 0.4, 0.5).box(Vector3(-0.3, 0.55, -0.62), Vector3(0.3, 0.9, 0.22), 0.02)
	b.use(Color(0.9, 0.75, 0.1), 0, 0.5).tube(Vector3(-0.5, 0.12, -0.75), Vector3(-0.5, 1.05, -0.75), 0.018, 0.018, 8)
	b.tube(Vector3(-0.5, 1.05, -0.75), Vector3(0.1, 1.05, -0.75), 0.018, 0.018, 8)
	_base = Node3D.new()
	add_child(_base)
	_base.add_child(b.instance(Looks.surf))
	# the steps: folding rungs down the side of the body
	var sb := MeshBatch.new()
	sb.ext = 1.0
	var deck: float = at.origin.y
	for i in int(deck / 0.3):
		sb.use(Color(0.62, 0.63, 0.65), 13, 0.4, 0.9).box(Vector3(0.0, -deck + 0.3 + i * 0.3, -1.27), Vector3(0.46, 0.03, 0.12), 0.006)
	for s: float in [-1.0, 1.0]: sb.use(Color(0.9, 0.75, 0.1), 0, 0.5).tube(Vector3(s * 0.26, -deck + 0.5, -1.3), Vector3(s * 0.26, 0.5, -1.3), 0.016, 0.016, 8)
	add_child(sb.instance(Looks.surf))
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, HEEL, 0)
	add_child(_pivot)
	for k in 5: _parts.append(_aerial_section(_sect, 0.92 - k * 0.1, k))
	for s: float in [-1.0, 1.0]:
		var rb := MeshBatch.new()
		rb.ext = 1.0
		rb.use(Color(0.12, 0.12, 0.13), 0, 0.35, 0.8).tube(Vector3.ZERO, Vector3(0, 0.55, 0), 0.07, 0.07, 14)
		rb.use(Color(0.8, 0.82, 0.84), 0, 0.12, 1.0).tube(Vector3(0, 0.5, 0), Vector3(0, 1.0, 0), 0.04, 0.04, 12)
		var ram := rb.instance(Looks.surf)
		ram.set_meta("side", s)
		add_child(ram)
		_rams.append(ram)
	_yaw = 0.0
	_pitch = BED
	_ext = 0.0
	_phase = ""
	_pose()


func _aerial_section(l: float, w: float, k: int) -> Node3D:
	var b := MeshBatch.new()
	b.ext = 1.0
	var paint := Color(0.83, 0.83, 0.81)
	var hand := 0.5 - k * 0.04          # how high the handrail stands
	b.use(paint, 0, 0.3, 0.55)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * w * 0.5, l * 0.5, 0), Vector3(0.05, l, 0.09), 0.008)
		b.tube(Vector3(s * w * 0.5, 0.1, hand), Vector3(s * w * 0.5, l - 0.1, hand), 0.022, 0.022, 8)
		# the lacing between rail and handrail: what makes it a beam
		var bays := int(l / 0.62)
		for i in bays:
			var y0 := 0.1 + i * (l - 0.2) / bays
			var y1 := 0.1 + (i + 1) * (l - 0.2) / bays
			b.tube(Vector3(s * w * 0.5, y0, 0.04), Vector3(s * w * 0.5, (y0 + y1) * 0.5, hand), 0.012, 0.012, 6)
			b.tube(Vector3(s * w * 0.5, (y0 + y1) * 0.5, hand), Vector3(s * w * 0.5, y1, 0.04), 0.012, 0.012, 6)
	var n := int(l / 0.33)
	for i in n:
		var y := 0.2 + i * 0.33
		if y > l - 0.1: break
		b.use(Color(0.6, 0.61, 0.63), 13, 0.45, 0.9).tube(Vector3(-w * 0.5, y, 0), Vector3(w * 0.5, y, 0), 0.02, 0.02, 10)
	if k == 4:
		# the tip: red so the operator can see it against a wall, a lamp, and the rollers
		b.use(Color(0.75, 0.05, 0.03), 0, 0.3).box(Vector3(0, l - 0.05, 0.0), Vector3(w + 0.08, 0.1, 0.12), 0.01)
		for s: float in [-1.0, 1.0]: b.box(Vector3(s * w * 0.5, l - 0.6, hand), Vector3(0.05, 1.2, 0.05), 0.01)
		b.use(Color(1.0, 0.95, 0.8), 0, 0.1, 0.0, 6.0).box(Vector3(0, l - 0.12, hand + 0.06), Vector3(0.16, 0.08, 0.08), 0.01)
	var mi := b.instance(Looks.surf)
	mi.position.z = 0.03 * k
	_pivot.add_child(mi)
	return mi


# ------------------------------------------------------------------ moving it

## Send the aerial to a window, or with null, bed it again.
func send(w: HouseWindow, where: Dictionary) -> void:
	window = w
	footed = false
	busy = true
	_said = false
	if w == null:
		_phase = "in_home"
		return
	head = where.head
	tip = where.tip
	into = where.into
	_phase = "in"            # whatever it was doing, it comes in first: nobody swings a ladder that is run out


func _aim() -> Array:
	# yaw and pitch from the heel to the head, in the engine's own frame
	var l: Vector3 = global_transform.affine_inverse() * tip - _pivot.position
	return [atan2(-l.z, l.x), atan2(l.y, Vector2(l.x, l.z).length()), l.length()]


func _process(dt: float) -> void:
	if not busy: return
	_t += dt
	if not aerial:
		match _phase:
			"carry":
				# on a shoulder, flat, half of it ahead and half behind, until it is where it is wanted
				if footer == null or not is_instance_valid(footer): return
				var f: Transform3D = footer.global_transform
				global_transform = Transform3D(Basis(Vector3.UP, footer.rotation.y), f.origin + Vector3(0, 1.38, 0) + f.basis.x * 0.3 + f.basis.z * (_sect * 0.5))
				var at := side_spot()
				if Vector2(f.origin.x - at.x, f.origin.z - at.z).length() < 1.1 and absf(f.origin.y - at.y) < 1.0:
					_phase = "lay"
					_t = 0.0
					_from = global_transform
					if g: g.sfx.play_at("gear", foot + Vector3.UP, -6.0)
				return
			"lay":
				# off the shoulder and down on its feet, pointing away from the wall
				var k := clampf(_t / 0.9, 0.0, 1.0)
				k = k * k * (3.0 - 2.0 * k)
				global_transform = _from.interpolate_with(Transform3D(Basis(Vector3.UP, _yaw), foot), k)
				if k >= 1.0:
					_phase = "raise"
					if g: g.sfx.play_at("step", foot, -4.0)
			"raise":
				_rise = move_toward(_rise, 1.0, dt * 0.42)
				if _rise >= 1.0:
					_phase = "extend"
					if g: g.sfx.play_at("click", foot + Vector3.UP, 0.0)
			"extend":
				var was := int(_ext * 14.0)
				_ext = move_toward(_ext, 1.0, dt * 0.55)
				if int(_ext * 14.0) != was and g: g.sfx.play_at("click", foot + axis() * length() * 0.5, -8.0, 0.12)   # the pawls going over the rungs
				if _ext >= 1.0: _done()
		_pose()
		return
	var want := _aim()
	match _phase:
		"in", "in_home":
			_ext = move_toward(_ext, 0.0, dt * 0.12)
			if _ext <= 0.0: _phase = "lift" if _phase == "in" else "home"
		"lift":
			var clear: float = maxf(want[1], deg_to_rad(24.0))
			_pitch = move_toward(_pitch, clear, dt * 0.15)
			if is_equal_approx(_pitch, clear): _phase = "swing"
		"swing":
			_yaw = move_toward(_yaw, _yaw + wrapf(want[0] - _yaw, -PI, PI), dt * 0.2)
			if absf(wrapf(want[0] - _yaw, -PI, PI)) < 0.002:
				_yaw = want[0]
				_phase = "lower"
		"lower":
			_pitch = move_toward(_pitch, want[1], dt * 0.13)
			if is_equal_approx(_pitch, want[1]): _phase = "out"
		"out":
			_want_len = want[2] + 0.15
			var full: float = _sect + 4.0 * (_sect - 0.9)
			var need: float = clampf((_want_len - _sect) / (full - _sect), 0.0, 1.0)
			_ext = move_toward(_ext, need, dt * 0.05)
			if is_equal_approx(_ext, need): _done()
		"home":
			_yaw = move_toward(_yaw, _yaw + wrapf(0.0 - _yaw, -PI, PI), dt * 0.3)
			if absf(wrapf(_yaw, -PI, PI)) < 0.002:
				_yaw = 0.0
				_pitch = move_toward(_pitch, BED, dt * 0.22)
				if is_equal_approx(_pitch, BED):
					busy = false
					_phase = ""
	_pose()


func _done() -> void:
	busy = false
	footed = true
	_phase = ""
	if g and not _said:
		_said = true
		g.ladder_ready(self)


func _pose() -> void:
	if not aerial:
		# flat on the grass pointing away from the wall, up through the vertical, then in against the sill
		var r := _rise * _rise * (3.0 - 2.0 * _rise)
		_pivot.rotation.x = lerpf(-PI * 0.5, PI * 0.5 - deg_to_rad(PITCH), r)
		var over: float = _want_len - _sect
		if _parts.size() > 1: _parts[1].position.y = maxf(over, 0.0) * _ext
		return
	# The heel: the ladder runs along its own Y, its rungs across X, its handrails up Z.
	# Bedded it points along the engine; it lifts about the heel pin and the deck turns under it.
	var bed := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	_pivot.basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, _pitch) * bed
	_base.rotation.y = _yaw
	var step: float = (_sect - 0.9) * _ext
	for k in _parts.size(): _parts[k].position.y = step * k
	# the rams push on the base section, a couple of metres up it
	for ram: Node3D in _rams:
		var side: float = ram.get_meta("side")
		var a := Basis(Vector3.UP, _yaw) * Vector3(0.72, 0.22, side * 0.3)
		var hold: Vector3 = _pivot.position + _pivot.basis * Vector3(side * 0.3, 2.1, -0.06)
		var d := hold - a
		var y := d.normalized()
		var x := Vector3(0, 0, 1).cross(y)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		ram.transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), a)
