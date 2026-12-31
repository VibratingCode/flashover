class_name HoseLine
extends MultiMeshInstance3D
## The charged line lies where the crew walked and shortens again when they back out.

const SEG := 0.32
const MAX_LEN := 60.0     # a 200 ft preconnect: the top back room of a three-storey house and some to spare
var trail: PackedVector3Array = []
var start := Vector3.ZERO
var length := 0.0
var bends := 0                  # sharp corners, each costing a little pressure
var world: World3D
var _last := Vector3.INF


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
	_draw(trail[1])


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.35, 0), b + Vector3(0, 0.35, 0), 1)
	return world.direct_space_state.intersect_ray(q).is_empty()


## Follow the feet of whoever holds the nozzle. Returns false when there is no hose left to give.
func follow(feet: Vector3) -> bool:
	var p := feet + Vector3(0, 0.045, 0)
	if p.distance_squared_to(_last) < 0.004: return length < MAX_LEN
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
	if trail[trail.size() - 1].distance_to(p) > 0.55 and length < MAX_LEN: trail.append(p)
	_draw(p)
	return length < MAX_LEN


func _draw(tip: Vector3) -> void:
	var pts := trail.duplicate()
	pts.append(tip)
	length = 0.0
	bends = 0
	for i in range(1, pts.size()):
		length += pts[i].distance_to(pts[i - 1])
		if i < pts.size() - 1 and (pts[i] - pts[i - 1]).normalized().dot((pts[i + 1] - pts[i]).normalized()) < 0.35: bends += 1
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
