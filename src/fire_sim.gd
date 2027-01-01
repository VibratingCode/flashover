class_name FireSim
extends Node
## GPU fire dynamics on a compact grid (0.5 x 0.25 x 0.5 m cells) sized for a standalone headset.
## Each step is split over three frames, so 24 steps a second cost a thin slice of a 72 Hz frame.

## How many cells. A house fits the first size; a school or a shopping arcade
## asks for more with resize(). Static, so that idx() can stay a plain function.
const BASE_N := Vector3i(36, 28, 28)
static var N := BASE_N
const HS := Vector3(0.5, 0.25, 0.5)
const H := 0.25 # authoring unit for floor plans; two units per cell across, one per cell up
const ORIGIN := Vector3(-9.0, 0.0, -7.0)
static var SIZE := Vector3(18.0, 7.0, 14.0)
static var BN := Vector3i(18, 14, 14)
const BSIZE := Vector3(1.0, 0.5, 1.0)
const DT := 1.0 / 24.0
const PASSES := ["react", "force", "rhs", "pressure", "project", "advect", "light", "output"]

var rd: RenderingDevice
var shaders := {}
var pipes := {}
var tex := {}
var sets := {}
var dep_buf: RID
var fan_buf: RID
var hdr_buf: RID
var blk_buf: RID
var sampler: RID
var ready_ok := false
var running := false
var speed := 1.0
var growth := 1.0 # how quickly fire spreads
var load := 1.0   # how much there is to burn: 3 means everything lasts three times as long
var pressure_iters := 24

var faces := PackedByteArray()
var mats := PackedByteArray()
var emit_map := PackedByteArray()
var emit_dirty := false
var sky := Color(0.05, 0.065, 0.1)
var _stage := 0
var faces_dirty := false

var vol_tex := Texture3DRD.new()
var flow_tex := Texture3DRD.new()   # the air's velocity, so drawn smoke can travel the way the gas does
var surf_tex := Texture3DRD.new()
var light_tex := Texture3DRD.new()
var face_tex := Texture3DRD.new()
var mat_tex := Texture3DRD.new()
var list_tex := Texture2DRD.new()
var plume_tex := Texture2DRD.new()

var wind := Vector2(0.4, 0.15)
var fans: Array = [] # each: [Vector3 pos, Vector3 dir, float radius, float speed]
var jet: Array = []  # air dragged along by the hose stream, same layout
var _deps := PackedFloat32Array()
var _ndep := 0
var _nfan := 0
var _acc := 0.0
var _time := 0.0
var clock: float: # simulated seconds, so pre-burn ages windows and ceilings too
	get: return _time
var _out_acc := 0.0
var _pending := false
var _epoch := 0
var org := ORIGIN  # the grid's corner; drops below the street when a house has a basement
var base := ORIGIN # the corner before anything is dug
var _old: Array = [] # [frames left, rids]: what the last size used, freed once nothing can still be reading it
var dug := 0       # how many cells of that drop are earth rather than sky

var blocks := PackedInt32Array()
# totals, refreshed by readback
var burn_cells := 0
var burn_total := 0.0
var flame_total := 0.0
var megawatts: float: # heat release, scaled so one burning sofa is about three
	get: return burn_total * 0.045 + flame_total * 0.06
var hot_cells := 0
var damage := 0.0
var gas_max := 0.0
var plume_count := 0
var clusters: Array = [] # [Vector3 centre, float strength]
var stamp := 0
signal updated
signal watered(p: Vector3, kg: float)   # water (or foam) landing somewhere, for whatever keeps its own count of it


func _ready() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		push_error("Fire simulation needs the Forward+ renderer (Vulkan or D3D12).")
		return
	N = BASE_N
	_size()
	_make()
	ready_ok = true


func _size() -> void:
	SIZE = Vector3(N) * HS
	BN = N / 2
	blocks.resize(BN.x * BN.y * BN.z * 8)
	blocks.fill(0)
	faces.resize(N.x * N.y * N.z * 4)
	mats.resize(N.x * N.y * N.z * 4)
	emit_map.resize(N.x * N.y * N.z * 4)


## A grid of another size, or in another place. `n` in cells: multiples of
## four, because the work is dealt out in fours. Everything in it starts cold
## and empty; lay the building out again afterwards.
func resize(n: Vector3i, corner: Vector3) -> void:
	base = corner
	org = base - Vector3(0.0, dug * HS.y, 0.0)
	n = Vector3i(maxi(n.x / 4, 2), maxi(n.y / 4, 2), maxi(n.z / 4, 2)) * 4
	if n == N or rd == null: return
	_epoch += 1
	var gone: Array = []
	for k in sets: gone.append(sets[k][1])
	for k in tex: gone.append(tex[k])
	gone.append(blk_buf)
	_old.append([90, gone])
	sets.clear()
	tex.clear()
	N = n
	_size()
	_make_grid()


func _tex3(fmt: int, linear := false) -> RID:
	var f := RDTextureFormat.new()
	f.format = fmt
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = N.x
	f.height = N.y
	f.depth = N.z
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t


func _tex2() -> RID:
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.width = 64
	f.height = 64
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t


func _make() -> void:
	dep_buf = rd.storage_buffer_create(128 * 32)
	fan_buf = rd.storage_buffer_create(8 * 32)
	hdr_buf = rd.storage_buffer_create(32 * 4)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	sampler = rd.sampler_create(ss)
	for p in PASSES:
		var file: RDShaderFile = load("res://sim/%s.glsl" % p)
		shaders[p] = rd.shader_create_from_spirv(file.get_spirv())
		pipes[p] = rd.compute_pipeline_create(shaders[p])
	_make_grid()


## Everything whose size is the grid's.
func _make_grid() -> void:
	var f32 := RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	var f16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	var r32 := RenderingDevice.DATA_FORMAT_R32_SFLOAT
	var r8 := RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	for k in ["A0", "A1", "B0", "B1"]: tex[k] = _tex3(f32)
	for k in ["W0", "W1", "V0", "V1", "VOL", "SURF", "HIST"]: tex[k] = _tex3(f16)
	for k in ["P0", "P1", "DIV", "RHS"]: tex[k] = _tex3(r32)
	for k in ["L0", "L1"]: tex[k] = _tex3(f16)
	for k in ["M", "FACE", "EMIT"]: tex[k] = _tex3(r8)
	tex["LIST"] = _tex2()
	tex["PLUME"] = _tex2()
	blk_buf = rd.storage_buffer_create(blocks.size() * 4)
	_bind("react", "react", ["A0", "A1", "B0", "B1", "W0", "W1", "L0", "M", "FACE", "DIV", dep_buf])
	_bind("force", "force", ["@V0", "V1", "A1", "FACE", fan_buf])
	_bind("rhs", "rhs", ["V1", "DIV", "RHS", "FACE"])
	_bind("p01", "pressure", ["P0", "P1", "RHS", "FACE"])
	_bind("p10", "pressure", ["P1", "P0", "RHS", "FACE"])
	_bind("project", "project", ["V1", "V0", "P0", "FACE"])
	_bind("advect", "advect", ["A1", "A0", "W1", "W0", "V0", "FACE", "B1", "B0"])
	_bind("l01", "light", ["L0", "L1", "A0", "B0", "W0", "FACE", "EMIT", "M"])
	_bind("l10", "light", ["L1", "L0", "A0", "B0", "W0", "FACE", "EMIT", "M"])
	_bind("output", "output", ["A0", "B0", "W0", "L0", "M", "FACE", "VOL", "SURF", "HIST", "LIST", "PLUME", hdr_buf, blk_buf])
	vol_tex.texture_rd_rid = tex["VOL"]
	flow_tex.texture_rd_rid = tex["V0"]
	surf_tex.texture_rd_rid = tex["SURF"]
	light_tex.texture_rd_rid = tex["L0"]
	face_tex.texture_rd_rid = tex["FACE"]
	mat_tex.texture_rd_rid = tex["M"]
	list_tex.texture_rd_rid = tex["LIST"]
	plume_tex.texture_rd_rid = tex["PLUME"]


func _bind(key: String, shader: String, items: Array) -> void:
	var us: Array[RDUniform] = []
	for i in items.size():
		var u := RDUniform.new()
		u.binding = i
		var it = items[i]
		if it is RID:
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
			u.add_id(it)
		elif (it as String).begins_with("@"):
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u.add_id(sampler)
			u.add_id(tex[(it as String).substr(1)])
		else:
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			u.add_id(tex[it])
		us.append(u)
	sets[key] = [shader, rd.uniform_set_create(us, shaders[shader], 0)]


func _exit_tree() -> void:
	running = false
	if true: return # the engine reclaims these at shutdown; freeing them here races pending readbacks
	if rd == null: return
	for t in [vol_tex, flow_tex, surf_tex, light_tex, face_tex, mat_tex, list_tex, plume_tex]:
		t.texture_rd_rid = RID()
	for k in sets: rd.free_rid(sets[k][1])
	for k in tex: rd.free_rid(tex[k])
	for k in pipes: rd.free_rid(pipes[k])
	for k in shaders: rd.free_rid(shaders[k])
	for b in [dep_buf, fan_buf, hdr_buf, blk_buf, sampler]: rd.free_rid(b)


# ------------------------------------------------------------------ grid authoring

static func idx(c: Vector3i) -> int:
	return (c.x + c.y * N.x + c.z * N.x * N.y) * 4


## Authoring coordinates: quarter-metre units from the grid origin.
func cell(p: Vector3) -> Vector3i:
	return Vector3i(((p - org) / H).floor())


static func has(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < N.x and c.y < N.y and c.z < N.z


## Dig the grid down below the street, so a house can have a basement.
## `d` metres, in whole cells. Everything below grade starts as packed earth.
func set_dig(d: float) -> void:
	dug = int(round(d * 4.0))
	org = base - Vector3(0.0, dug * HS.y, 0.0)


## Clear authoring data: everything open and outdoors, solid ground.
## Below grade there is no sky and no air: the house hollows out what it needs.
func begin_layout() -> void:
	faces.fill(255)
	mats.fill(0)
	emit_map.fill(0)
	for z in N.z:
		for x in N.x:
			faces[idx(Vector3i(x, 0, z)) + 1] = 0
			for y in dug:
				var i := idx(Vector3i(x, y, z))
				faces[i] = 0
				faces[i + 1] = 0
				faces[i + 2] = 0
				faces[i + 3] = 0
	for z in N.z:
		for x in N.x:
			if dug > 0: faces[idx(Vector3i(x, dug, z)) + 1] = 0


## Cut a void back out of the earth, for the inside of a basement.
## Faces on the box's own boundary stay shut: the walls are the house's job.
func hollow(a: Vector3i, b: Vector3i) -> void:
	for z in range(maxi(a.z / 2, 0), mini(b.z / 2, N.z)):
		for y in range(maxi(a.y, 0), mini(b.y, N.y)):
			for x in range(maxi(a.x / 2, 0), mini(b.x / 2, N.x)):
				var i := idx(Vector3i(x, y, z))
				faces[i] = 255 if x > a.x / 2 else 0
				faces[i + 1] = 255 if y > a.y else 0
				faces[i + 2] = 255 if z > a.z / 2 else 0
				faces[i + 3] = 0
	for z in range(maxi(a.z / 2, 0), mini(b.z / 2, N.z)):
		for x in range(maxi(a.x / 2, 0), mini(b.x / 2, N.x)):
			if b.y < N.y: faces[idx(Vector3i(x, b.y, z)) + 1] = 0
	for y in range(maxi(a.y, 0), mini(b.y, N.y)):
		for z in range(maxi(a.z / 2, 0), mini(b.z / 2, N.z)):
			if b.x / 2 < N.x: faces[idx(Vector3i(b.x / 2, y, z))] = 0
		for x in range(maxi(a.x / 2, 0), mini(b.x / 2, N.x)):
			if b.z / 2 < N.z: faces[idx(Vector3i(x, y, b.z / 2)) + 2] = 0


## A window well: a shaft in the earth outside a cellar window, from the
## window's sill up to the open air, so a window below ground has somewhere
## to vent to. `a` and `b` are the window's own cells, as set_faces takes them.
func open_well(axis: int, a: Vector3i, b: Vector3i, outward: float) -> void:
	var other := 2 if axis == 0 else 0
	var out_at := a[axis] / 2 - (1 if outward < 0.0 else 0)
	for k in range(a[other] / 2, (b[other] + 1) / 2):
		for y in range(a.y, dug + 1):
			var c := Vector3i.ZERO
			c[axis] = out_at
			c[other] = k
			c.y = y
			if not has(c): continue
			var i := idx(c)
			if y > a.y: faces[i + 1] = 255   # open to the cell under it, all the way up to the grass
			faces[i + 3] = 255
	faces_dirty = true


func set_indoor(a: Vector3i, b: Vector3i) -> void:
	for z in range(maxi(a.z / 2, 0), mini(b.z / 2, N.z)):
		for y in range(maxi(a.y, 0), mini(b.y, N.y)):
			for x in range(maxi(a.x / 2, 0), mini(b.x / 2, N.x)):
				faces[idx(Vector3i(x, y, z)) + 3] = 0


## Open or close a rectangle of cell faces normal to `axis`, given in authoring units.
## Partly covered faces are blended, so a 0.75 m window opens three quarters of what a 1 m one does.
func set_faces(axis: int, a: Vector3i, b: Vector3i, open: float) -> void:
	var v := clampf(open, 0.0, 1.0) * 255.0
	var lo := Vector3i(a.x / 2, a.y, a.z / 2)
	var hi := Vector3i((b.x + 1) / 2, b.y, (b.z + 1) / 2)
	hi[axis] = lo[axis] + 1
	for z in range(maxi(lo.z, 0), mini(hi.z, N.z)):
		var fz := 1.0 if axis == 2 else (mini(b.z, z * 2 + 2) - maxi(a.z, z * 2)) * 0.5
		for y in range(maxi(lo.y, 0), mini(hi.y, N.y)):
			for x in range(maxi(lo.x, 0), mini(hi.x, N.x)):
				var fx := 1.0 if axis == 0 else (mini(b.x, x * 2 + 2) - maxi(a.x, x * 2)) * 0.5
				var i := idx(Vector3i(x, y, z)) + axis
				faces[i] = int(lerpf(faces[i], v, fx * fz))
	faces_dirty = true


## Openness of a face of a grid cell.
func face_open(axis: int, c: Vector3i) -> bool:
	return has(c) and faces[idx(c) + axis] > 60


func put_fuel(c: Vector3i, capacity: float, ignite: float, strength: float, kind: float) -> void:
	if not has(c): return
	var i := idx(c)
	var cap := int(clampf(capacity, 0.0, 1.0) * 255.0)
	if cap < mats[i]: return
	mats[i] = cap
	mats[i + 1] = int(clampf(ignite / 1000.0, 0.0, 1.0) * 255.0)
	mats[i + 2] = int(clampf(strength, 0.0, 1.0) * 255.0)
	mats[i + 3] = int(kind * 255.0)


func fuel_box(p0: Vector3, p1: Vector3, capacity: float, ignite: float, strength: float, kind := 1.0) -> void:
	var q0 := (p0 - org) / HS
	var q1 := (p1 - org) / HS
	for z in range(int(q0.z), int(ceilf(q1.z))):
		for y in range(int(maxf(q0.y, 0.0)), int(ceilf(q1.y))):
			for x in range(int(q0.x), int(ceilf(q1.x))):
				var fr := (minf(q1.x, x + 1) - maxf(q0.x, x)) * (minf(q1.y, y + 1) - maxf(q0.y, y)) * (minf(q1.z, z + 1) - maxf(q0.z, z))
				if fr > 0.12: put_fuel(Vector3i(x, y, z), capacity * clampf(0.35 + fr, 0.0, 1.0), ignite, strength * clampf(0.45 + fr, 0.0, 1.0), kind)


## Lamp emission at a world point; black switches it off.
func set_lamp(p: Vector3, c: Color) -> void:
	var g := Vector3i(((p - org) / HS).floor())
	if not has(g): return
	var i := idx(g)
	emit_map[i] = int(clampf(c.r, 0, 1) * 255.0)
	emit_map[i + 1] = int(clampf(c.g, 0, 1) * 255.0)
	emit_map[i + 2] = int(clampf(c.b, 0, 1) * 255.0)
	emit_dirty = true


## Upload the layout and return the whole building to a calm, cold state.
func commit_layout() -> void:
	_epoch += 1
	for k in ["P0", "P1", "V0", "V1", "W0", "W1", "L0", "L1", "HIST", "DIV", "RHS", "VOL", "SURF", "LIST", "PLUME"]:
		rd.texture_clear(tex[k], Color(0, 0, 0, 0), 0, 1, 0, 1)
	for k in ["A0", "A1"]: rd.texture_clear(tex[k], Color(20, 0, 1, 0), 0, 1, 0, 1)
	for k in ["B0", "B1"]: rd.texture_clear(tex[k], Color(1, 20, 0, 0), 0, 1, 0, 1)
	rd.texture_update(tex["M"], 0, mats)
	rd.texture_update(tex["FACE"], 0, faces)
	rd.texture_update(tex["EMIT"], 0, emit_map)
	emit_dirty = false
	_stage = 0
	faces_dirty = false
	_deps.clear()
	_ndep = 0
	fans.clear()
	jet = []
	_acc = 0.0
	stamp = 0
	_pending = false
	blocks.fill(0)
	burn_cells = 0; burn_total = 0.0; flame_total = 0.0; hot_cells = 0; damage = 0.0; gas_max = 0.0; plume_count = 0
	clusters.clear()


# ------------------------------------------------------------------ interaction

## Water, gas cooling, heat or blast applied at a point. Values are rates; `secs` is how long this call stands for.
func deposit(p: Vector3, secs: float, radius: float, water: float, cool := 0.0, heat := 0.0, blast := 0.0, foam := false) -> void:
	if water > 0.0: watered.emit(p, water * secs)
	if _ndep >= 128: return
	var q := p - org
	var k := secs / DT
	# a negative radius tells the reaction pass that what landed was foam
	_deps.append_array([q.x, q.y, q.z, maxf(radius, 0.4) * (-1.0 if foam else 1.0), water * k, cool * k, heat * k, blast * k])
	_ndep += 1


func sample(p: Vector3) -> Dictionary:
	# one row of blocks straddles the floor between storeys: read the air on the asker's side of it
	if p.y >= 2.5 and p.y < 3.0: p.y = 3.1 if p.y >= 2.74 else 2.4
	var c := Vector3i(((p - org) / BSIZE).floor())
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= BN.x or c.y >= BN.y or c.z >= BN.z or stamp == 0:
		return {t = 20.0, s = 0.0, burn = 0.0, ts = 20.0, l = 0.0, o = 1.0, g = 0.0, w = 0.0, co = 0.0}
	var i := (c.x + c.y * BN.x + c.z * BN.x * BN.y) * 8
	return {t = blocks[i] / 8.0, s = blocks[i + 1] / 8000.0, burn = blocks[i + 2] / 1000.0, ts = float(blocks[i + 3]),
		l = blocks[i + 4] / 8000.0, o = blocks[i + 5] / 8000.0, g = blocks[i + 6] / 8000.0, w = (blocks[i + 7] & 0xFFFF) / 8000.0, co = ((blocks[i + 7] >> 16) & 0xFFFF) / 8000.0}


func _process(delta: float) -> void:
	if not _old.is_empty():
		_old[0][0] -= 1
		if _old[0][0] <= 0:
			for r: RID in _old[0][1]: rd.free_rid(r)
			_old.pop_front()
	if _scan >= 0: _scan_some()
	if not ready_ok or not running: return
	_acc = minf(_acc + delta * speed, DT * 1.5 * maxf(1.0, speed))
	while _acc >= DT / 3.0:
		_acc -= DT / 3.0
		_run_stage()


## Run whole steps at once (pre-burn before the crew arrives, and tests).
func advance(steps: int) -> void:
	while _stage != 0: _run_stage()
	for s in steps * 3: _run_stage()


func _upload() -> void:
	if faces_dirty:
		rd.texture_update(tex["FACE"], 0, faces)
		faces_dirty = false
	if emit_dirty:
		rd.texture_update(tex["EMIT"], 0, emit_map)
		emit_dirty = false
	if _ndep > 0:
		var bytes := _deps.to_byte_array()
		rd.buffer_update(dep_buf, 0, bytes.size(), bytes)
	var blow := fans.slice(0, 7) + ([jet] if jet.size() > 0 else [])
	_nfan = blow.size()
	if _nfan > 0:
		var fb := PackedFloat32Array()
		for f in blow:
			var q: Vector3 = f[0] - org
			fb.append_array([q.x, q.y, q.z, f[2], f[1].x, f[1].y, f[1].z, f[3]])
		var bb := fb.to_byte_array()
		rd.buffer_update(fan_buf, 0, bb.size(), bb)


func _run_stage() -> void:
	if _stage == 0:
		_time += DT
		_upload()
	var pc := _pc(growth)
	var third := pressure_iters / 6
	if _stage == 2:
		rd.buffer_clear(hdr_buf, 0, 128)
		rd.buffer_clear(blk_buf, 0, blocks.size() * 4)
	var cl := rd.compute_list_begin()
	if _stage == 0:
		_run(cl, "react", pc)
		_run(cl, "force", pc)
		_run(cl, "rhs", pc)
		_deps.clear()
		_ndep = 0
	for i in third:
		_run(cl, "p01", pc)
		_run(cl, "p10", pc)
	if _stage == 2:
		_run(cl, "project", pc)
		_run(cl, "advect", pc)
	_run(cl, "l01", pc)
	_run(cl, "l10", pc)
	if _stage == 2: _run(cl, "output", pc)
	rd.compute_list_end()
	if _stage == 2:
		_out_acc += DT
		if not _pending and _out_acc >= 0.11:
			_out_acc = 0.0
			_pending = true
			var ep := _epoch
			rd.buffer_get_data_async(hdr_buf, func(d: PackedByteArray): _got_hdr(d, ep), 0, 128)
			rd.buffer_get_data_async(blk_buf, func(d: PackedByteArray): _got_blk(d, ep), 0, blocks.size() * 4)
	_stage = (_stage + 1) % 3


func _pc(pad: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(64)
	b.encode_s32(48, N.x)
	b.encode_s32(52, N.y)
	b.encode_s32(56, N.z)
	b.encode_float(0, DT)
	b.encode_float(4, _time)
	b.encode_s32(8, _ndep)
	b.encode_s32(12, _nfan)
	b.encode_float(16, wind.x)
	b.encode_float(20, wind.y)
	b.encode_float(24, randf())
	b.encode_float(28, pad)
	b.encode_float(32, sky.r)
	b.encode_float(36, sky.g)
	b.encode_float(40, sky.b)
	b.encode_float(44, 1.0 / maxf(load, 0.1))
	return b


func _run(cl: int, key: String, pc: PackedByteArray) -> void:
	var s: Array = sets[key]
	rd.compute_list_bind_compute_pipeline(cl, pipes[s[0]])
	rd.compute_list_bind_uniform_set(cl, s[1], 0)
	rd.compute_list_set_push_constant(cl, pc, pc.size())
	rd.compute_list_dispatch(cl, N.x / 4, N.y / 4, N.z / 4)
	rd.compute_list_add_barrier(cl)


func _got_hdr(d: PackedByteArray, ep: int) -> void:
	if ep != _epoch: return
	var v := d.to_int32_array()
	burn_cells = v[0]
	plume_count = v[1]
	burn_total = v[2] / 100.0
	hot_cells = v[3]
	damage = float(v[4]) / maxf(1.0, float(v[5]))
	gas_max = v[6] / 1000.0
	flame_total = v[7] / 100.0


func _got_blk(d: PackedByteArray, ep: int) -> void:
	_pending = false
	if ep != _epoch: return
	blocks = d.to_int32_array()
	stamp += 1
	_cluster()
	updated.emit()


## Bucket burning blocks into 3 m regions and keep the strongest. Spread over several frames.
var _scan := -1
var _acc_c := {}


func _cluster() -> void:
	if _scan < 0:
		_scan = 0
		_acc_c.clear()


func _scan_some() -> void:
	var total := BN.x * BN.y * BN.z
	var end := mini(_scan + 600, total)
	for n in range(_scan, end):
		var b := blocks[n * 8 + 2]
		if b > 60:
			var x := n % BN.x
			var y := (n / BN.x) % BN.y
			var z := n / (BN.x * BN.y)
			var k := (x / 3) + (y / 6) * 16 + (z / 3) * 128
			var w := b / 1000.0
			var e: Vector4 = _acc_c.get(k, Vector4.ZERO)
			_acc_c[k] = e + Vector4((x + 0.5) * w, (y * 0.5 + 0.25) * w, (z + 0.5) * w, w)
	_scan = end
	if end < total: return
	_scan = -1
	clusters.clear()
	for k in _acc_c:
		var e: Vector4 = _acc_c[k]
		clusters.append([org + Vector3(e.x, e.y, e.z) / e.w, e.w])
	clusters.sort_custom(func(a, b): return a[1] > b[1])
