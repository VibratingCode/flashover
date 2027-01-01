class_name HoseLine
extends MultiMeshInstance3D
## The charged line lies where the crew walked and shortens again when they back out.

const SEG := 0.32
const MAX_LEN := 60.0     # a 200 ft preconnect: the top back room of a three-storey house and some to spare
var max_len := MAX_LEN    # what this engine's bed carries
var trail: PackedVector3Array = []
var start := Vector3.ZERO
var length := 0.0
var bends := 0                  # sharp corners, each costing a little pressure
var world: World3D
var _last := Vector3.INF
var _tip := Vector3.ZERO
var _was: PackedVector3Array = []   # the run before it was pulled, to haul across from
var _haul := 1.0


func setup(from: Vector3) -> void:
	start = from
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var b := MeshBatch.new()
	b.ext = 0.7
	b.use(Color(0.5, 0.43, 0.24), 6, 0.9).tube(Vector3(0, -0.5, 0), Vector3(0, 0.5, 0), 0.027, 0.027, 8, false)
	b.ball(Vector3(0, 0.5, 0), Vector3(0.0268, 0.0268, 0.0268), 8, 4)
	mm.mesh = b.mesh()
	mm.instance_count = 190
	mm.visible_instance_count = 0
	multimesh = mm
	material_override = Looks.make("surface")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 14, 80))
	reset()


func reset() -> void:
	trail = PackedVector3Array([start, Vector3(start.x, 0.04, start.z - 0.35)])
	_last = Vector3.INF
	_haul = 1.0
	_draw(trail[1])


func _process(dt: float) -> void:
	if _haul < 1.0:
		_haul = minf(1.0, _haul + dt / 0.7)
		_draw(_tip)


func _len(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()): l += pts[i].distance_to(pts[i - 1])
	return l


## The same run as `k` points an equal distance apart.
func _even(pts: PackedVector3Array, k: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var total := _len(pts)
	if total < 0.01 or pts.size() < 2:
		for i in k: out.append(pts[0])
		return out
	var seg := 1
	var done := 0.0
	for i in k:
		var want := total * i / float(k - 1)
		while seg < pts.size() - 1 and done + pts[seg].distance_to(pts[seg - 1]) < want:
			done += pts[seg].distance_to(pts[seg - 1])
			seg += 1
		var l := pts[seg].distance_to(pts[seg - 1])
		out.append(pts[seg - 1].lerp(pts[seg], clampf((want - done) / maxf(l, 0.0001), 0.0, 1.0)))
	return out


## Is there floor under the whole of a straight run? A line cannot hang across a stairwell.
func _laid(a: Vector3, b: Vector3) -> bool:
	if not _clear(a, b): return false
	var n := maxi(1, int(a.distance_to(b) / 0.9))
	var space := world.direct_space_state
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.5, 0), 1)).is_empty(): return false
	return true


## The run it already has, with the slack taken out: every corner it does not
## need is dropped, but it still goes through the same doors.
func _tighten(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0], pts[1]])
	var i := 1
	while i < pts.size() - 1:
		var j := mini(pts.size() - 1, i + 80)
		while j > i + 1:
			var level := true
			for k in range(i, j + 1):
				if absf(pts[k].y - pts[i].y) > 0.3:
					level = false
					break
			if level and _laid(pts[i], pts[j]): break
			j -= 1
		out.append(pts[j])
		i = j
	return out


## One storey's worth of route, added to `out`. False when there is no way, or a shut door is across it.
func _leg(out: PackedVector3Array, from: Vector3, to: Vector3, layer: int) -> bool:
	var path := NavigationServer3D.map_get_path(world.navigation_map, from, to, true, 1 << layer)
	if path.size() < 2 or Vector2(path[path.size() - 1].x - to.x, path[path.size() - 1].z - to.z).length() > 0.8: return false
	var space := world.direct_space_state
	var prev := out[out.size() - 1]
	for i in range(1, path.size()):
		var p := path[i]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p - Vector3(0, 0.6, 0), 1))
		var q := Vector3(p.x, (hit.position.y if not hit.is_empty() else p.y) + 0.045, p.z)
		if i == path.size() - 1: q = Vector3(to.x, q.y, to.z)
		if q.distance_to(prev) < 0.12: continue
		if absf(q.y - prev.y) < 0.3 and not _clear(prev, q): return false
		out.append(q)
		prev = q
	return true


## The shortest way a line could be laid from the pump to where the nozzle is,
## walking the house the way the crew does: a storey at a time, by the stairs.
func _route(tip: Vector3, house: House) -> PackedVector3Array:
	var none := PackedVector3Array()
	var out := PackedVector3Array([trail[0], trail[1]])
	var at := trail[1]
	var s := 0
	var want := int(floor((tip.y - house.origin.y + 0.3) / house.fh))
	for guard in 6:
		if s == want: break
		var up := want > s
		var i := (s if up else s - 1) + house.below
		if i < 0 or i >= house.flights.size(): return none
		var fl: Array = house.flights[i]
		var foot: Vector3 = fl[0]
		var head: Vector3 = fl[1]
		if not _leg(out, at, foot if up else head, s + house.below): return none
		# along the nosings: the flight is 14 treads, and each end stands 2.2 treads clear of it
		var run := Vector3(head.x - foot.x, 0.0, head.z - foot.z) / 18.4
		var lo := Vector3(foot.x, foot.y - 0.06 + house.fh / 14.0 + 0.045, foot.z) + run * 2.2
		var hi := Vector3(foot.x, head.y - 0.06 + 0.045, foot.z) + run * 15.2
		var far := head if up else foot
		for p: Vector3 in ([lo, hi] if up else [hi, lo]): out.append(p)
		at = Vector3(far.x, far.y - 0.06 + 0.045, far.z)
		out.append(at)
		s += 1 if up else -1
	if s != want or not _leg(out, at, tip, s + house.below): return none
	return out


## Haul the slack out: lay the line the shortest way to the nozzle. Gives back
## how many metres came in, or 0 when it is already as short as it will go.
func pull(house: House) -> float:
	var old := trail.duplicate()
	old.append(_tip)
	var was := _len(old)
	var best := _tighten(old)
	var way := _route(_tip, house)
	if way.size() > 2 and _len(way) < _len(best) - 0.05: best = way
	if _len(best) > was - 0.5: return 0.0
	_was = _even(old, 72)
	_haul = 0.0
	best.remove_at(best.size() - 1)
	trail = best
	_last = Vector3.INF
	_draw(_tip)
	return was - length


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.35, 0), b + Vector3(0, 0.35, 0), 1)
	return world.direct_space_state.intersect_ray(q).is_empty()


## Follow the feet of whoever holds the nozzle. Returns false when there is no hose left to give.
func follow(feet: Vector3) -> bool:
	var p := feet + Vector3(0, 0.045, 0)
	if p.distance_squared_to(_last) < 0.004: return length < max_len
	_last = p
	# pull slack: drop points that can be skipped in a straight, unobstructed line
	while trail.size() > 2:
		var back := trail[trail.size() - 2]
		if absf(back.y - p.y) < 0.35 and back.distance_to(p) < 1.1 and _clear(back, p): trail.remove_at(trail.size() - 1)
		else: break
	for i in range(1, trail.size() - 2):
		if trail[i].distance_to(p) < 0.55 and absf(trail[i].y - p.y) < 0.3:
			trail.resize(i + 1)
			break
	if trail[trail.size() - 1].distance_to(p) > 0.55 and length < max_len: trail.append(p)
	_draw(p)
	return length < max_len


func _draw(tip: Vector3) -> void:
	_tip = tip
	var pts := trail.duplicate()
	pts.append(tip)
	length = 0.0
	bends = 0
	for i in range(1, pts.size()):
		length += pts[i].distance_to(pts[i - 1])
		if i < pts.size() - 1 and (pts[i] - pts[i - 1]).normalized().dot((pts[i + 1] - pts[i]).normalized()) < 0.35: bends += 1
	if _haul < 1.0: # being hauled in: it slides across the floor from where it lay to where it will lie
		var to := _even(pts, _was.size())
		var e := _haul * _haul * (3.0 - 2.0 * _haul)
		pts = PackedVector3Array()
		for i in to.size(): pts.append(_was[i].lerp(to[i], e))
	var n := 0
	var prev := pts[0]
	var cap := multimesh.instance_count
	for i in range(pts.size() - 1):
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		var k := maxi(1, int(ceil(p1.distance_to(p2) / SEG)))
		for j in range(1, k + 1):
			var q := p1.cubic_interpolate(p2, p0, p3, float(j) / k)
			q.y = maxf(q.y, minf(p1.y, p2.y))
			var d := q - prev
			var l := d.length()
			if l > 0.01 and n < cap:
				var y := d / l
				var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
				multimesh.set_instance_transform(n, Transform3D(Basis(x, y * (l + 0.012), x.cross(y)), (prev + q) * 0.5))
				n += 1
			prev = q
	multimesh.visible_instance_count = n


func tip() -> Vector3:
	return trail[trail.size() - 1]
