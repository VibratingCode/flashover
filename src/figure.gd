class_name Figure
extends Node3D
## A person: a modelled, weighted body on a small skeleton. Origin at the feet, facing +Z.
## The joints in `parts` are what the poses and the walk turn; the skeleton copies them.

const BONES := ["hip", "head", "armL", "foreL", "armR", "foreR", "legL", "shinL", "legR", "shinR"]
## What the crew wear in each era: helmet, shell, cylinder.
const GEAR := [
	[Color(0.035, 0.035, 0.04), Color(0.075, 0.075, 0.085), Color(0.5, 0.5, 0.52)],
	[Color(0.62, 0.05, 0.03), Color(0.62, 0.47, 0.24), Color(0.75, 0.62, 0.12)],
	[Color(0.78, 0.66, 0.08), Color(0.2, 0.17, 0.1), Color(0.08, 0.08, 0.09)]]
static var gear := 1               # which of those the department is in
static var _cache := {}            # model name -> [mesh, bone parents, bone places]

var parts := {}
var mat: ShaderMaterial
var phase := randf() * TAU
var mode := "idle"   # idle, walk, wave, pump, lie, carried, kneel, sit, cross
var scale_k := 1.0
var model := ""
var skel: Skeleton3D
var body: MeshInstance3D
var _hip_y := 0.92


static func make(kind: String, sd := 0, child := false, who := "") -> Figure:
	var f := Figure.new()
	f.scale_k = 0.68 if child else 1.0
	f._build(kind, sd, child, who)
	f.scale = Vector3.ONE * f.scale_k
	return f


## Which body somebody gets, from what the call sheet says about them.
static func cast(who: String, child: bool, sd: int) -> String:
	var w := who.to_lower()
	if child:
		for k: String in ["girl", "sister", "daughter"]:
			if w.contains(k): return "girl"
		for k: String in ["boy", "son", "brother"]:
			if w.contains(k): return "boy"
		return "girl" if sd % 2 == 0 else "boy"
	for k: String in ["grandmother", "old woman", "elderly woman"]:
		if w.contains(k): return "oldwoman"
	for k: String in ["grandfather", "old man", "elderly", "her father"]:
		if w.contains(k): return "oldman"
	for k: String in ["mechanic", "apprentice", "restorer", "homeowner"]:
		if w.contains(k): return "worker"
	for k: String in ["nurse", "teenager"]:
		if w.contains(k): return "casual"
	for k: String in ["mother", "aunt", "woman", "daughter", "wife"]:
		if w.contains(k): return "woman"
	for k: String in ["father", "man", "lodger", "husband"]:
		if w.contains(k): return "man"
	return ["man", "woman", "worker", "casual"][sd % 4]


static func _load(name: String) -> Array:
	if _cache.has(name): return _cache[name]
	var f := FileAccess.open("res://models/%s.skin3" % name, FileAccess.READ)
	var nv := f.get_32()
	var ni := f.get_32()
	var nb := f.get_32()
	var par := PackedInt32Array()
	var at := PackedVector3Array()
	for i in nb:
		var q := f.get_32()
		par.append(-1 if q > 0x7fffffff else q)
		at.append(Vector3(f.get_float(), f.get_float(), f.get_float()))
	var raw := f.get_32()
	var z := f.get_32()
	var d := f.get_buffer(z).decompress(raw, FileAccess.COMPRESSION_DEFLATE)
	var o := 0
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = d.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
	a[Mesh.ARRAY_NORMAL] = d.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
	a[Mesh.ARRAY_COLOR] = d.slice(o, o + nv * 16).to_color_array(); o += nv * 16
	a[Mesh.ARRAY_TEX_UV] = d.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8
	a[Mesh.ARRAY_TEX_UV2] = d.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8
	a[Mesh.ARRAY_CUSTOM0] = d.slice(o, o + nv * 16).to_float32_array(); o += nv * 16
	a[Mesh.ARRAY_BONES] = d.slice(o, o + nv * 16).to_int32_array(); o += nv * 16
	a[Mesh.ARRAY_WEIGHTS] = d.slice(o, o + nv * 16).to_float32_array(); o += nv * 16
	a[Mesh.ARRAY_INDEX] = d.slice(o, o + ni * 4).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_cache[name] = [m, par, at]
	return _cache[name]


func _build(kind: String, sd: int, child: bool, who: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd * 7919 + 13
	mat = Looks.body(34.0)
	mat.set_shader_parameter("skinned", true)
	var skin: Color = [Color(0.78, 0.56, 0.43), Color(0.45, 0.28, 0.19), Color(0.66, 0.45, 0.32), Color(0.3, 0.18, 0.12)][r.randi() % 4]
	var hair: Color = [Color(0.08, 0.05, 0.03), Color(0.25, 0.14, 0.07), Color(0.45, 0.33, 0.18), Color(0.06, 0.05, 0.05)][r.randi() % 4]
	var hue := r.randf()
	var top := Color.from_hsv(hue, 0.35, 0.45)
	var leg := Color.from_hsv(0.6 + r.randf() * 0.1, 0.35, 0.22)
	var tints := [top, leg, skin, hair]
	match kind:
		"fire":
			model = "firefighter"
			var g: Array = GEAR[clampi(gear, 0, 2)]
			tints = [g[0], g[1], g[2], Color.WHITE]
		"medic":
			model = "medic"
			tints = [Color(0.1, 0.17, 0.12), Color(0.07, 0.11, 0.09), skin, hair]
		"out":
			model = ["neighbour", "casual"][sd % 2]
			tints = [Color.from_hsv(hue, 0.3, 0.5), Color(0.12, 0.15, 0.24), skin, hair]
		_:
			model = cast(who, child, sd)
			if model in ["oldman", "oldwoman"]:
				hair = [Color(0.72, 0.72, 0.72), Color(0.5, 0.5, 0.5), Color(0.82, 0.8, 0.76)][r.randi() % 3]
				top = Color.from_hsv(hue, 0.18, 0.5)
				leg = Color.from_hsv(0.08 + r.randf() * 0.06, 0.35, 0.3)
			elif model == "worker":
				top = [Color(0.12, 0.17, 0.3), Color(0.2, 0.24, 0.16), Color(0.3, 0.22, 0.14)][r.randi() % 3]
				leg = top
			elif model in ["man", "woman", "boy", "girl"]:      # night clothes: the bottoms go with the top
				top = Color.from_hsv(hue, 0.3, 0.6 if child else 0.5)
				leg = Color.from_hsv(hue, 0.34, 0.36)
			tints = [top, leg, skin, hair]
	for i in 4: mat.set_shader_parameter("tint%d" % (i + 1), Vector3(tints[i].r, tints[i].g, tints[i].b))
	var d := _load(model)
	var par: PackedInt32Array = d[1]
	var at: PackedVector3Array = d[2]
	skel = Skeleton3D.new()
	add_child(skel)
	for i in BONES.size():
		var local := at[i] - (at[par[i]] if par[i] >= 0 else Vector3.ZERO)
		skel.add_bone(BONES[i])
		if par[i] >= 0: skel.set_bone_parent(i, par[i])
		skel.set_bone_rest(i, Transform3D(Basis(), local))
		var j := Node3D.new()
		j.name = BONES[i]
		j.position = local
		(parts[BONES[par[i]]] as Node3D if par[i] >= 0 else self).add_child(j)
		parts[BONES[i]] = j
	skel.reset_bone_poses()
	_hip_y = at[0].y
	body = MeshInstance3D.new()
	body.mesh = d[0]
	body.material_override = mat
	body.extra_cull_margin = 1.0
	skel.add_child(body)
	body.skin = skel.create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	set_pose(mode)


## The skeleton takes up whatever the joints have been turned to.
func _sync() -> void:
	for i in BONES.size():
		var j: Node3D = parts[BONES[i]]
		skel.set_bone_pose_position(i, j.position)
		skel.set_bone_pose_rotation(i, j.quaternion)


func set_pose(m: String) -> void:
	mode = m
	for k: String in parts: (parts[k] as Node3D).rotation = Vector3.ZERO
	parts.hip.position = Vector3(0, 0.92, 0)
	parts.armL.rotation.z = -0.12
	parts.armR.rotation.z = 0.12
	match m:
		"lie":
			parts.hip.position = Vector3(0, 0.15, 0.1)
			parts.hip.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			parts.head.rotation = Vector3(0.0, 0.5, 0.0)
			parts.armL.rotation = Vector3(0.0, 0, -1.15)
			parts.foreL.rotation = Vector3(-0.0, 0, 0.9)
			parts.armR.rotation = Vector3(0, 0, 0.5)
			parts.legL.rotation = Vector3(0, 0, -0.2)
			parts.legR.rotation = Vector3(-0.35, 0, 0.12)
			parts.shinR.rotation.x = 0.6
		"carried": # folded over a shoulder
			parts.hip.position = Vector3(0, 0, 0)
			parts.hip.rotation = Vector3(1.25, 0, 0)
			parts.head.rotation.x = 0.5
			parts.armL.rotation = Vector3(-1.1, 0, -0.1)
			parts.armR.rotation = Vector3(-1.2, 0, 0.1)
			parts.legL.rotation.x = -1.35
			parts.legR.rotation.x = -1.25
			parts.shinL.rotation.x = 0.4
			parts.shinR.rotation.x = 0.3
		"sit":
			parts.hip.position = Vector3(0, 0.15, 0)
			parts.hip.rotation.x = -0.1
			parts.legL.rotation = Vector3(-1.5, 0, -0.1)
			parts.legR.rotation = Vector3(-1.45, 0, 0.12)
			parts.shinL.rotation.x = 0.5
			parts.shinR.rotation.x = 0.4
			parts.armL.rotation = Vector3(-0.7, 0, 0.1)
			parts.armR.rotation = Vector3(-0.6, 0, -0.1)
			parts.foreL.rotation.x = -0.6
			parts.foreR.rotation.x = -0.7
		"pump":
			parts.armL.rotation = Vector3(-1.1, 0, 0.1)
			parts.armR.rotation = Vector3(-1.3, 0, -0.05)
			parts.foreL.rotation.x = -0.6
			parts.foreR.rotation.x = -0.3
		"cross":
			parts.armL.rotation = Vector3(-0.55, 0, 0.35)
			parts.armR.rotation = Vector3(-0.55, 0, -0.35)
			parts.foreL.rotation = Vector3(-1.4, 0.6, 0)
			parts.foreR.rotation = Vector3(-1.4, -0.6, 0)
		"kneel":
			parts.hip.position = Vector3(0, 0.5, 0)
			parts.legL.rotation.x = -1.45
			parts.shinL.rotation.x = 1.5
			parts.legR.rotation.x = 0.1
			parts.shinR.rotation.x = 1.5
			parts.hip.rotation.x = 0.35
			parts.armL.rotation.x = -1.0
			parts.armR.rotation.x = -1.1
	_sync()


func _process(dt: float) -> void:
	if mode == "carried": return
	phase += dt
	var br := sin(phase * 1.6)
	if mode == "lie":
		parts.head.rotation.x = 0.05 * br
		_sync()
		return
	parts.head.rotation.y = 0.35 * sin(phase * 0.37) + 0.1 * sin(phase * 1.1)
	parts.hip.rotation.z = 0.015 * sin(phase * 0.7)
	match mode:
		"wave":
			parts.armR.rotation = Vector3(-0.2, 0, 2.6 + 0.25 * sin(phase * 5.0))
			parts.foreR.rotation.z = 0.4 * sin(phase * 5.0 + 0.6)
			parts.armL.rotation.z = -0.2
		"pump":
			parts.foreR.rotation.x = -0.35 + 0.12 * sin(phase * 0.9)
		"kneel":
			parts.armL.rotation.x = -1.0 + 0.1 * br
		"walk":
			var s := sin(phase * 7.0)
			var c := cos(phase * 7.0)
			parts.legL.rotation.x = 0.55 * s
			parts.legR.rotation.x = -0.55 * s
			parts.shinL.rotation.x = maxf(0.0, -0.7 * c)
			parts.shinR.rotation.x = maxf(0.0, 0.7 * c)
			parts.armL.rotation = Vector3(-0.45 * s, 0, -0.12)
			parts.armR.rotation = Vector3(0.45 * s, 0, 0.12)
			parts.foreL.rotation.x = -0.5 - 0.2 * s
			parts.foreR.rotation.x = -0.5 + 0.2 * s
			parts.hip.position.y = 0.92 - 0.012 * absf(c)
	_sync()
