class_name MeshBatch
extends RefCounted
## Accumulates primitives into a single surface. Every vertex carries its own look (tint, pattern, roughness, metal, glow).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var ix := PackedInt32Array()
var xf := Transform3D.IDENTITY
var look := Color.WHITE
var ext := 0.0 # 1 for things lit by the street and sky
var _uv := Vector2.ZERO
var _uv2 := Vector2(0, 0.6)


func at(t: Transform3D) -> MeshBatch:
	xf = t
	return self


func use(col: Color, pattern := 0, rough := 0.6, metal := 0.0, glow := 0.0) -> MeshBatch:
	look = Color(col.r, col.g, col.b, ext)
	_uv = Vector2(metal, glow)
	_uv2 = Vector2(pattern, rough)
	return self


func _vert(p: Vector3, nn: Vector3) -> void:
	v.append(xf * p)
	n.append((xf.basis * nn).normalized())
	c.append(look)
	uv.append(_uv)
	uv2.append(_uv2)


## Bevelled box from centre and size.
func box(ctr: Vector3, s: Vector3, bevel := 0.012) -> MeshBatch:
	var h := s * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
	var o := v.size()
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			for k in 4:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[a1] = (1.0 if k == 1 or k == 2 else -1.0) * (h[a1] - b)
				p[a2] = (1.0 if k >= 2 else -1.0) * (h[a2] - b)
				_vert(ctr + p, nn)
			var f := o + (ax * 2 + (1 if sg > 0 else 0)) * 4
			if sg > 0: ix.append_array([f, f + 2, f + 1, f, f + 3, f + 2])
			else: ix.append_array([f, f + 1, f + 2, f, f + 2, f + 3])
	if b <= 0.0005: return self
	# edges and corners join the inset faces, which gives a soft shaded bevel
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s1 in [-1, 1]:
			for s2 in [-1, 1]:
				# edge along ax between face (a1,s1) and face (a2,s2)
				var p0 := _corner(o, a1, s1, ax, -1, a2, s2)
				var p1 := _corner(o, a1, s1, ax, 1, a2, s2)
				var q0 := _corner(o, a2, s2, ax, -1, a1, s1)
				var q1 := _corner(o, a2, s2, ax, 1, a1, s1)
				if s1 * s2 > 0: ix.append_array([p0, p1, q1, p0, q1, q0])
				else: ix.append_array([p0, q1, p1, p0, q0, q1])
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var a := _corner(o, 0, sx, 1, sy, 2, sz)
				var b1 := _corner(o, 1, sy, 0, sx, 2, sz)
				var d := _corner(o, 2, sz, 0, sx, 1, sy)
				if sx * sy * sz > 0: ix.append_array([a, d, b1])
				else: ix.append_array([a, b1, d])
	return self


func _corner(o: int, ax: int, s: int, u: int, su: int, w: int, sw: int) -> int:
	var a1 := (ax + 1) % 3
	var s1 := su if u == a1 else sw
	var s2 := sw if u == a1 else su
	var k := 0
	if s1 > 0 and s2 < 0: k = 1
	elif s1 > 0 and s2 > 0: k = 2
	elif s1 < 0 and s2 > 0: k = 3
	return o + (ax * 2 + (1 if s > 0 else 0)) * 4 + k


## Box from min/max corners.
func slab(a: Vector3, b: Vector3, bevel := 0.0) -> MeshBatch:
	return box((a + b) * 0.5, (b - a).abs(), bevel)


## Cylinder or cone along local Y.
func cyl(ctr: Vector3, r: float, h: float, seg := 16, top := -1.0, caps := true) -> MeshBatch:
	return tube(ctr - Vector3(0, h * 0.5, 0), ctr + Vector3(0, h * 0.5, 0), r, r if top < 0.0 else top, seg, caps)


func tube(a: Vector3, b: Vector3, ra: float, rb: float, seg := 10, caps := true) -> MeshBatch:
	var d := (b - a)
	var len := d.length()
	if len < 0.00001: return self
	d /= len
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var o := v.size()
	var sl := (ra - rb) / len
	for i in seg + 1:
		var t := TAU * i / seg
		var r := u * cos(t) + w * sin(t)
		_vert(a + r * ra, r + d * sl)
		_vert(b + r * rb, r + d * sl)
	for i in seg:
		var k := o + i * 2
		ix.append_array([k, k + 1, k + 3, k, k + 3, k + 2])
	if caps:
		for e in 2:
			var ctr := a if e == 0 else b
			var rr := ra if e == 0 else rb
			if rr < 0.0005: continue
			var nn := -d if e == 0 else d
			var m := v.size()
			_vert(ctr, nn)
			for i in seg + 1:
				var t := TAU * i / seg
				_vert(ctr + (u * cos(t) + w * sin(t)) * rr, nn)
			for i in seg:
				if e == 0: ix.append_array([m, m + 1 + i, m + 2 + i])
				else: ix.append_array([m, m + 2 + i, m + 1 + i])
	return self


func ball(ctr: Vector3, r: Vector3, seg := 14, rings := 8) -> MeshBatch:
	var o := v.size()
	for j in rings + 1:
		var ph := PI * j / rings
		for i in seg + 1:
			var th := TAU * i / seg
			var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			_vert(ctr + d * r, d / r)
	for j in rings:
		for i in seg:
			var k := o + j * (seg + 1) + i
			ix.append_array([k, k + seg + 2, k + 1, k, k + seg + 1, k + seg + 2])
	return self


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> MeshBatch:
	var nn := (d - a).cross(b - a).normalized()
	var o := v.size()
	for p in [a, b, d, e]: _vert(p, nn)
	ix.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	return self


func tri(a: Vector3, b: Vector3, d: Vector3) -> MeshBatch:
	var nn := (d - a).cross(b - a).normalized()
	var o := v.size()
	for p in [a, b, d]: _vert(p, nn)
	ix.append_array([o, o + 1, o + 2])
	return self


static var _models := {}

## Adds a mesh made in Blender (tools/blender/models.py). Parts marked for it take the tint.
func model(name: String, tint := Color.WHITE) -> MeshBatch:
	if not _models.has(name):
		var f := FileAccess.open("res://models/%s.mesh3" % name, FileAccess.READ)
		var nv := f.get_32()
		var ni := f.get_32()
		_models[name] = [f.get_buffer(nv * 52).to_float32_array(), f.get_buffer(ni * 4).to_int32_array()]
	var d: PackedFloat32Array = _models[name][0]
	var t: PackedInt32Array = _models[name][1]
	var o := v.size()
	var nb := xf.basis.inverse().transposed()
	for i in range(0, d.size(), 13):
		v.append(xf * Vector3(d[i], d[i + 1], d[i + 2]))
		n.append((nb * Vector3(d[i + 3], d[i + 4], d[i + 5])).normalized())
		var k := d[i + 9]
		c.append(Color(d[i + 6] * lerpf(1.0, tint.r, k), d[i + 7] * lerpf(1.0, tint.g, k), d[i + 8] * lerpf(1.0, tint.b, k), ext))
		uv.append(Vector2(d[i + 10], 0))
		uv2.append(Vector2(d[i + 11], d[i + 12]))
	var flip := xf.basis.determinant() < 0.0
	for i in range(0, t.size(), 3): ix.append_array([o + t[i], o + t[i + (2 if flip else 1)], o + t[i + (1 if flip else 2)]])
	return self


func empty() -> bool:
	return ix.is_empty()


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if ix.is_empty(): return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func instance(mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.material_override = mat
	if not shadows: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
