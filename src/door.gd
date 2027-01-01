class_name Door
extends Node3D
## Hinged or overhead door. Swinging it changes the airflow in the simulation.

var sim: FireSim
var sfx: Node
var axis := 0              # plane normal: 0 = x, 2 = z
var width := 1.0
var height := 2.0
var kind := "interior"     # interior, exterior, garage
var locked := false
var broken := false
var hits := 3.0
var open := 0.0
var target := 0.0
var swing := 1.0
var cells_a := Vector3i.ZERO
var cells_b := Vector3i.ZERO
var pivot: Node3D
var body: AnimatableBody3D
var _last_state := -1.0
var _burn := 0.0
var cooked := 0.0            # seconds of hard fire this door has stood; it fails at `life`
var life := 90.0
var _shake := 0.0
static var walker: Node3D      # the player: a door never closes on or traps them
const GAP := 0.004           # leaf to frame, each side and at the head
const JAMB := 0.02           # how far the frame stands into the opening
var _hinge_x := 0.0


func build(mat: Material, tint: Color) -> void:
	life = 75.0 + fposmod(position.x * 12.9898 + position.z * 78.233 + position.y * 3.7, 1.0) * 50.0
	pivot = Node3D.new()
	add_child(pivot)
	body = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1 | 4
	body.set_meta("owner_node", self)
	pivot.add_child(body)
	var b := MeshBatch.new()
	b.ext = 0.0 if kind == "interior" else 0.6
	# What stays on the frame: the seals the leaf shuts against, and a threshold.
	var f := MeshBatch.new()
	f.ext = b.ext
	var clear := width - JAMB * 2.0          # between the faces of the frame
	var head := height - JAMB                # underside of the frame's head
	var rubber := Color(0.045, 0.045, 0.05)
	if kind == "garage":
		var side := 0.006
		var gw := clear - side * 2.0
		var foot := 0.006
		var n := 4
		var h := (head - side - foot) / n
		for i in n:
			b.use(tint, 0, 0.45)
			b.box(Vector3(0, foot + h * (i + 0.5), 0), Vector3(gw, h - 0.006, 0.05), 0.008)
			for k in 4:
				b.use(tint.darkened(0.08), 0, 0.5).box(Vector3(-gw * 0.5 + gw * (k + 0.5) / 4.0, foot + h * (i + 0.5), 0.02), Vector3(gw / 4.0 - 0.16, h - 0.2, 0.03), 0.01)
		b.use(Color(0.5, 0.5, 0.5), 0, 0.3, 1.0).box(Vector3(0, 0.28, 0.06), Vector3(0.3, 0.03, 0.04), 0.006)
		b.use(rubber, 0, 0.9).box(Vector3(0, foot * 0.5 + 0.001, 0), Vector3(gw, foot - 0.002, 0.04), 0.0)   # the bulb along the bottom edge
		f.use(rubber, 0, 0.9)
		for s in [-1, 1]: f.box(Vector3(s * (clear * 0.5 - side * 0.5), head * 0.5, 0), Vector3(side, head, 0.03), 0.0)
		f.box(Vector3(0, head - side * 0.5, 0), Vector3(clear, side, 0.03), 0.0)
		_shape(Vector3(0, height * 0.5, 0), Vector3(width, height, 0.08))
	else:
		var w := clear - GAP * 2.0
		var under := 0.008 if kind == "interior" else 0.015
		var top := head - GAP
		var hh := top - under
		var th := 0.04
		_hinge_x = -clear * 0.5 + GAP
		pivot.position.x = _hinge_x
		var pat := 7 if kind == "exterior" else 0
		b.use(tint, pat, 0.42)
		b.box(Vector3(w * 0.5, under + hh * 0.5, 0), Vector3(w, hh, th), 0.003)
		# two panels over two, each sunk in a moulded border so the leaf reads as joinery and not a slab
		for s in [-1, 1]:
			for r in [[0.2, 0.78], [1.0, hh - 0.14]]:
				for c in 2:
					var px := w * (0.27 + 0.46 * c)
					var py: float = under + (r[0] + r[1]) * 0.5
					var pw := w * 0.36
					var ph: float = r[1] - r[0]
					b.use(tint.darkened(0.2), pat, 0.5)
					b.box(Vector3(px, py, s * (th * 0.5 + 0.0005)), Vector3(pw, ph, 0.001), 0.0)
					b.use(tint.lightened(0.04), pat, 0.42)
					b.box(Vector3(px, py, s * (th * 0.5 + 0.003)), Vector3(pw - 0.05, ph - 0.05, 0.008), 0.004)
		# furniture: lever plates, a latch in the edge, hinge leaves on the other
		b.use(Color(0.72, 0.62, 0.36) if kind == "exterior" else Color(0.65, 0.65, 0.66), 0, 0.22, 1.0)
		for s in [-1, 1]:
			b.tube(Vector3(w - 0.07, 0.98, s * th * 0.5), Vector3(w - 0.07, 0.98, s * 0.065), 0.012, 0.012, 10)
			b.ball(Vector3(w - 0.07, 0.98, s * 0.078), Vector3(0.03, 0.03, 0.022), 12, 8)
			b.tube(Vector3(w - 0.07, 0.98, s * th * 0.5), Vector3(w - 0.07, 0.98, s * (th * 0.5 + 0.004)), 0.028, 0.028, 14)
			if kind == "exterior": b.tube(Vector3(w - 0.07, 1.14, s * th * 0.5), Vector3(w - 0.07, 1.14, s * (th * 0.5 + 0.012)), 0.026, 0.024, 14)
		b.box(Vector3(w - 0.0012, 0.98, 0), Vector3(0.002, 0.16, 0.024), 0.0)
		for hy in [0.22, 1.0, hh - 0.2]: b.box(Vector3(0.0012, under + hy, 0), Vector3(0.002, 0.1, 0.03), 0.0)
		if kind == "exterior":
			b.use(rubber, 0, 0.9).box(Vector3(w * 0.5, under + 0.004, 0), Vector3(w, 0.008, th + 0.004), 0.0)   # the sweep
			f.use(Color(0.62, 0.63, 0.64), 0, 0.3, 1.0).box(Vector3(0, 0.0055, 0), Vector3(clear, 0.011, 0.1), 0.003)
			f.use(rubber, 0, 0.9).box(Vector3(0, 0.013, 0), Vector3(clear, 0.004, 0.02), 0.0)
		# seals in the frame: the leaf shuts against these, and no daylight shows round it
		f.use(rubber, 0, 0.9)
		for s in [-1, 1]: f.box(Vector3(s * (clear * 0.5 - GAP * 0.5), head * 0.5, 0), Vector3(GAP, head, 0.022), 0.0)
		f.box(Vector3(0, head - GAP * 0.5, 0), Vector3(clear, GAP, 0.022), 0.0)
		_shape(Vector3(w * 0.5, height * 0.5, 0), Vector3(w, height, 0.06))
	add_child(f.instance(mat, false))
	var mi := b.instance(mat)
	body.add_child(mi)
	if axis == 0: rotation.y = PI * 0.5
	_apply(true)


func _shape(c: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.position = c
	body.add_child(cs)


func centre() -> Vector3:
	return global_position + Vector3(0, height * 0.5, 0)


## Hotter of the two sides, for "feel the door" checks.
func heat(from: Vector3) -> float:
	var nrm := Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
	var side := signf((from - global_position).dot(nrm))
	# read near the head of the door: heat lies under the ceiling, and a door chars from the top down
	return float(sim.sample(centre() - nrm * side * 0.6 + Vector3(0, height * 0.5 - 0.25, 0)).t)


func use(from: Vector3) -> String:
	if locked and not broken:
		_shake = 1.0
		if sfx: sfx.play_at("door_locked", global_position + Vector3.UP, 0.0)
		return "Locked. Force it with the axe."
	if target > 0.5:
		target = 0.0
	else:
		target = 1.0
		if kind != "garage" and open < 0.05: # once it is moving it keeps its side
			var nrm := global_transform.basis.z
			swing = -1.0 if (from - global_position).dot(nrm) > 0.0 else 1.0
	if sfx: sfx.play_at("garage" if kind == "garage" else ("door_open" if target > 0.5 else "door_close"), global_position + Vector3.UP, 0.0)
	return ""


## Distance from a hand to the nearest part of the door leaf.
func reach(p: Vector3) -> float:
	var l := body.global_transform.affine_inverse() * p
	var x0 := -width * 0.5 if kind == "garage" else 0.0
	return l.distance_to(Vector3(clampf(l.x, x0, x0 + width), clampf(l.y, 0.0, height), 0.0))


func set_open(v: float, from: Vector3) -> void:
	if open < 0.02: swing = -1.0 if (from - global_position).dot(global_transform.basis.z) > 0.0 else 1.0
	target = clampf(v, 0.0, 1.0)


func strike(from: Vector3) -> bool:
	if broken: return false
	_shake = 1.0
	if not locked:
		if target < 0.5: use(from)
		return false
	hits -= 1
	if sfx: sfx.play_at("door_force" if kind != "garage" else "wood_hit", global_position + Vector3.UP, 2.0)
	if hits <= 0:
		broken = true
		locked = false
		use(from)
		if sfx: sfx.play_at("wood_break", global_position + Vector3.UP, 3.0)
		return true
	return false


func _process(dt: float) -> void:
	_shake = maxf(0.0, _shake - dt * 4.0)
	if absf(open - target) > 0.001 or _shake > 0.0:
		open = move_toward(open, target, dt * (0.45 if kind == "garage" else 2.2))
		_apply(false)
	# solid only when shut: an open or moving door can be hit and pointed at, but never blocks the way
	var solid := open < 0.05 and target < 0.5
	if solid and body.collision_layer == 4 and walker and walker.global_position.y < global_position.y + height and walker.global_position.y > global_position.y - 1.0:
		if reach(Vector3(walker.global_position.x, global_position.y + 1.0, walker.global_position.z)) < 0.3: solid = false
	body.collision_layer = 5 if solid else 4
	_burn += dt * (1.0 if kind == "interior" and open < 0.1 else 0.0)
	if _burn > 1.0:
		_burn = 0.0
		# A shut door holds a fire back for a while and then it does not. How long
		# depends on how hard it is being cooked, not on luck: a hollow door in a
		# flashed-over hallway has a minute or two, and it leaks more as it goes.
		var hot := maxf(heat(global_position + Vector3.ONE), heat(global_position - Vector3.ONE))
		if hot > 480.0:
			hits -= 0.02
			cooked += clampf((hot - 480.0) / 220.0, 0.0, 1.4)
			if cooked >= life: target = 1.0; locked = false; broken = true
			else: _apply(false)


func _apply(first: bool) -> void:
	var jig := sin(_shake * 40.0) * _shake * 0.02
	if kind == "garage":
		body.position = Vector3(0, open * (height - 0.12), 0)
	else:
		var e := open * open * (3.0 - 2.0 * open)
		# The hinge carries the leaf clear of the frame as it swings, as a real
		# one does, so the open door stands off the architrave and not in it.
		pivot.position.x = _hinge_x + 0.022 * e
		pivot.rotation.y = swing * e * 1.66 + jig
	var st := 0.02 + snappedf(clampf(cooked / life, 0.0, 1.0) * 0.1, 0.02)   # a door that is burning through lets more past
	if kind == "garage": st = snappedf(open, 0.125)
	elif open > 0.12: st = 1.0 if open > 0.5 else 0.5
	if st != _last_state or first:
		_last_state = st
		if kind == "garage":
			var hc := int(round((cells_b.y - cells_a.y) * open))
			var m := cells_b
			m.y = cells_a.y + hc
			if hc > 0: sim.set_faces(axis, cells_a, m, 1.0)
			if hc < cells_b.y - cells_a.y: sim.set_faces(axis, Vector3i(cells_a.x, cells_a.y + hc, cells_a.z), cells_b, 0.02)
		else:
			sim.set_faces(axis, cells_a, cells_b, maxf(st, 0.02))
