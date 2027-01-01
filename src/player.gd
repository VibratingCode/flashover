class_name Player
extends CharacterBody3D
## The firefighter. One body for headset and desktop: only where the head and hands come from differs.

signal message(text, secs)
signal died(why)
const STAND := 1.68
const DROP_REACH := 0.55

var g: Node            # Game: sim, sfx, house, street, fx, victims...
var vr := false
var origin: Node3D
var head: Camera3D
var hand := [null, null]        # 0 left, 1 right: grip position with aim direction
var ctl := [null, null]         # tracked controllers (headset only)
var aim := [null, null]
var grip := [0.0, 0.0]
var trig := [0.0, 0.0]
var held := ["", ""]            # nozzle, axe, tic, door, valve, or empty
var hands_mesh := [null, null]
var hold_mesh: MeshInstance3D   # desktop only: the left hand, cupped under the nozzle barrel
const HOLD_TURN := -0.25        # how far round the barrel it sits, so the forearm comes in from the left
const HOLD_TWIST := 0.12        # and how far it turns either way with the pattern sleeve
var active := false

# survival
var hp := 1.0
var air := 1.0
var heat := 0.0
var inside := false
var radio_open := false
var work := 0.5                 # how hard you are breathing, litres a minute
var effort := 0.0               # 0 rested, 1 spent
var skin := 37.0                # under the gear, degrees
var burns := 0.0
var cohb := 0.004               # a little carbon monoxide to start with, as anyone has
const BOTTLE := 1800.0          # litres of free air in a 6.8 litre, 300 bar cylinder
var bottle := BOTTLE            # what the station actually issues
var kit_heat := 1.0             # how fast heat gets through the coat
var kit_burn := 1.0             # how fast a burn takes hold once the skin is hot enough
var kit_leak := 1.0             # how much smoke the mask lets past
var carry_k := 0.72             # your pace with somebody over your shoulder
var lamp_k := 1.0               # how bright the helmet lamp is
var kit_work := 1.0             # how hard the set is to carry
var resting := false            # cooling off at the engine
var has_tic := true             # a volunteer company starts without a thermal camera
var kick := 1.0                 # how hard the line pushes back; a line of foam and air is half water
var air_l := BOTTLE
var ladder: Ladder = null       # the ladder I am on
var ladder_t := 0.0             # how far up it, in metres
var _thru_t := -1.0             # stepping through the window at the top: seconds in, -1 when not
var _thru: Array = []           # from, over the sill, to
var _thru_on := false           # ends on the ladder (true) or in the room (false)
var carrying: Victim = null
var here := {t = 20.0, s = 0.0, burn = 0.0, ts = 20.0, l = 0.0, o = 1.0, g = 0.0, w = 0.0}

# water
var pattern := 0.0              # 0 straight, 1 fog
var pattern_t := 0.0
var flow := 0.0
var wet_at := Vector3.ZERO      # where the stream is landing, for the mix
var bar := 0.0                  # pressure at the tip
var lpm := 0.0                  # litres a minute
var push := 0.0                 # nozzle reaction, newtons
var _wide := 1.0                # where the quick switch opens to
var _base := -1.0               # setting to go back to when LT is let go
var _sweep := 0.0
var _held_t := 0.0
var _ax := [0.0, 0.0]           # headset: how long the pattern button has been down
var _ax_dir := 1.0
var _wheel_ms := 0
var nozzle: Node3D
var nozzle_owner := -1          # hand index, -1 on the ground
var hose: HoseLine
var _back_ms := 0

# tools
var axe: Node3D
var tic: Node3D
var tic_view: SubViewport
var tic_cam: Camera3D
var tic_mat: ShaderMaterial
var _axe_prev := Vector3.ZERO
var _axe_cool := 0.0
var lamp := true

# quick tools (accessibility): the stick swaps tools, looking and squeezing uses things
const QUICK := ["", "nozzle", "axe", "tic"]
const QUICK_NAMES := ["Hands", "Hose", "Axe", "Camera"]
var slung := false              # the nozzle rides on the belt while another tool is out
var _flick := true
var _auto := ""                 # station being worked without holding the grip
var _strip: Node3D
var _strip_t := 0.0

# desktop
var yaw := 0.0
var pitch := 0.0
var crouch := 0.0
var tool := "nozzle"
var _swing := 0.0
var mouse_look := true
var pad_crouch := false
var pad_run := false

const LOW_EYE := 0.75           # eye height after the crouch button
var drop := 0.0                 # headset: how far the button has lowered the player
var drop_to := 0.0

var _snap := true
var _step := 0.0
var _tick := 0.0
var _hold := 0.0
var hold_target := ""
var shape: CollisionShape3D
var cap: CapsuleShape3D
var rim: MeshInstance3D
var rim_mat: ShaderMaterial
var edge: MeshInstance3D
var edge_mat: ShaderMaterial
var fade := 0.0
var _shake := 0.0
var prompt := ""
var _bob := 0.0
var _arc_t := 0.0
## Stepping onto a kerb, a threshold or a fallen board: the same rule the crew walk by.
func _step_up(want: Vector3, from: Vector3, dt: float) -> void:
	Walker.step_up(self, want, from, dt)


var _prev_btn := {}
var auto_fire := false # set by the scripted test run


func setup(game: Node, use_vr: bool) -> void:
	g = game
	vr = use_vr
	Door.walker = self
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(Walker.SLOPE)
	floor_snap_length = Walker.SNAP
	cap = CapsuleShape3D.new()
	cap.radius = Walker.RADIUS
	cap.height = 1.6
	shape = CollisionShape3D.new()
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	if vr:
		origin = XROrigin3D.new()
		head = XRCamera3D.new()
		add_child(origin)
		origin.add_child(head)
		for i in 2:
			for k in 2:
				var c := XRController3D.new()
				c.tracker = "left_hand" if i == 0 else "right_hand"
				c.pose = "grip" if k == 0 else "aim"
				origin.add_child(c)
				if k == 0: ctl[i] = c
				else: aim[i] = c
			hand[i] = Node3D.new()
			origin.add_child(hand[i])
	else:
		origin = Node3D.new()
		head = Camera3D.new()
		add_child(origin)
		origin.add_child(head)
		head.position.y = STAND
		head.fov = 82
		for i in 2:
			hand[i] = Node3D.new()
			origin.add_child(hand[i])
	head.near = 0.04
	head.far = 320
	head.cull_mask = 1 | 2
	head.current = true
	_make_hands()
	_make_nozzle()
	_make_axe()
	_make_tic()
	_make_rim()
	if vr: _make_strip()


# ------------------------------------------------------------------ models

func _mat(ext := 0.0) -> ShaderMaterial:
	var m := Looks.body(0.0, ext)
	return m


func _make_hands() -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var b := MeshBatch.new()
		b.at(Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3.ZERO)).model("hand")
		var mi := b.instance(_mat())
		hand[i].add_child(mi)
		hands_mesh[i] = mi


func _make_nozzle() -> void:
	nozzle = Node3D.new()
	var b := MeshBatch.new()
	b.model("nozzle") # pistol grip at the origin, barrel along -Z, hose behind
	nozzle.add_child(b.instance(_mat()))
	# The support hand, on the desktop: a left glove modelled cupped under the
	# barrel on the pattern sleeve, where the other hand goes on a real branch.
	# It belongs to the nozzle, so it stays on it whatever the nozzle does.
	var hb := MeshBatch.new()
	hb.model("hand_hold")
	hold_mesh = hb.instance(_mat())
	hold_mesh.position = Vector3(0, 0.07, -0.118)
	hold_mesh.visible = false
	nozzle.add_child(hold_mesh)
	g.world.add_child(nozzle)


func _make_axe() -> void:
	axe = Node3D.new()
	var b := MeshBatch.new()
	b.model("axe")
	axe.add_child(b.instance(_mat()))
	add_child(axe)


func _make_tic() -> void:
	tic = Node3D.new()
	var b := MeshBatch.new()
	b.use(Color(0.72, 0.55, 0.04), 0, 0.5).box(Vector3(0, 0.12, 0), Vector3(0.135, 0.12, 0.09), 0.02)
	b.use(Color(0.03, 0.03, 0.03), 0, 0.6).box(Vector3(0, 0.12, 0.04), Vector3(0.145, 0.13, 0.03), 0.015)
	b.box(Vector3(0, -0.005, 0.0), Vector3(0.034, 0.15, 0.042), 0.014)
	b.use(Color(0.1, 0.1, 0.11), 0, 0.1).tube(Vector3(0, 0.125, -0.045), Vector3(0, 0.125, -0.066), 0.028, 0.026, 18)
	tic.add_child(b.instance(_mat()))
	tic_view = SubViewport.new()
	tic_view.size = Vector2i(256, 192)
	tic_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tic_view.msaa_3d = Viewport.MSAA_DISABLED
	tic_view.positional_shadow_atlas_size = 0
	tic.add_child(tic_view)
	tic_cam = Camera3D.new()
	tic_cam.cull_mask = 1 | (1 << 19)
	tic_cam.fov = 48
	tic_cam.near = 0.1
	tic_cam.far = 60
	tic_cam.environment = Environment.new() # no bloom on the thermal screen
	tic_view.add_child(tic_cam)
	var q := QuadMesh.new()
	q.size = Vector2(0.116, 0.087)
	var scr := MeshInstance3D.new()
	scr.mesh = q
	scr.position = Vector3(0, 0.122, 0.0565)
	tic_mat = ShaderMaterial.new()
	tic_mat.shader = load("res://shaders/tic.gdshader")
	tic_mat.set_shader_parameter("view", tic_view.get_texture())
	scr.material_override = tic_mat
	scr.layers = 2
	tic.add_child(scr)
	add_child(tic)


## Mask edge, plus heat, injury and fade tint.
func _make_rim() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	rim = MeshInstance3D.new()
	rim.mesh = q
	rim_mat = ShaderMaterial.new()
	rim_mat.shader = load("res://shaders/mask.gdshader")
	rim_mat.render_priority = 100
	rim.material_override = rim_mat
	rim.layers = 2
	rim.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
	head.add_child(rim)
	if vr: return
	# drawn edges on everything solid; first of the see-through things, so glass, flame and steam go over it
	edge = MeshInstance3D.new()
	edge.mesh = q
	edge_mat = Looks.make("edges")
	edge_mat.render_priority = -100
	edge.material_override = edge_mat
	edge.custom_aabb = rim.custom_aabb
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(edge)
	edge.visible = g.edges > 0
	edge_mat.set_shader_parameter("strength", [0.0, 0.5, 1.0][g.edges])


# ------------------------------------------------------------------ level start

func spawn(p: Vector3, face: float) -> void:
	velocity = Vector3.ZERO
	global_position = p
	yaw = face
	pitch = 0.0
	crouch = 0.0
	pad_crouch = false
	drop = 0.0
	drop_to = 0.0
	burns = 0.0; cohb = 0.0; effort = 0.0 # hp is read from these each frame: a new call starts clean
	hp = 1.0; air = 1.0; heat = 0.0
	if carrying: carrying = null
	ladder = null
	_thru_t = -1.0
	for i in 2:
		held[i] = ""
	nozzle_owner = -1
	slung = false
	_auto = ""
	_swing = 0.0
	pattern = 0.0
	tool = "nozzle"
	if vr:
		rotation.y = 0.0
		var hy := head.transform.basis.get_euler().y
		origin.rotation.y = face - hy
		var off := origin.basis * Vector3(head.position.x, 0, head.position.z)
		origin.position = -off
	else:
		rotation.y = 0
		head.position = Vector3(0, STAND, 0)
	if hose:
		hose.reset()
		nozzle.global_transform = Transform3D(Basis(Vector3.UP, face + 0.5), Vector3(hose.start.x, 0.1, hose.start.z - 0.5))
	if not vr: _take_nozzle(1)


# ------------------------------------------------------------------ frame

func _pressed(name: String, now: bool) -> bool:
	var was: bool = _prev_btn.get(name, false)
	_prev_btn[name] = now
	return now and not was


func _process(dt: float) -> void:
	if vr:
		for i in 2:
			grip[i] = ctl[i].get_float("grip")
			trig[i] = ctl[i].get_float("trigger")
			hand[i].transform = Transform3D(aim[i].transform.basis, ctl[i].transform.origin)
			if _pressed("b%d" % i, ctl[i].is_button_pressed("by_button")) and active: toggle_crouch()
		# never sink the eyes into the floor if they also bend down for real
		drop = move_toward(drop, minf(drop_to, maxf(0.0, head.position.y - 0.4)), dt * 2.6)
	else: _desk_hands(dt)
	_shake = maxf(0.0, _shake - dt * 1.6)
	if active: _tools(dt)
	if _strip:
		_strip_t -= dt
		_strip.visible = _strip_t > 0.0 and active
	var show: bool = active or g.state == "paused"
	nozzle.visible = show
	if not show:
		axe.visible = false
		tic.visible = false
		if not vr: for h in hands_mesh: h.visible = false
	RenderingServer.global_shader_parameter_set("lamp_pos", head.global_position + head.global_basis * Vector3(0.09, 0.1, -0.04))
	RenderingServer.global_shader_parameter_set("lamp_dir", -(head.global_basis * Basis(Vector3.RIGHT, -0.06)).z)
	RenderingServer.global_shader_parameter_set("lamp_on", lamp_k if lamp else 0.0)
	rim_mat.set_shader_parameter("hurt", clampf(1.0 - hp, 0.0, 1.0))
	rim_mat.set_shader_parameter("heat", clampf(heat, 0.0, 1.0))
	rim_mat.set_shader_parameter("fade", fade)
	rim_mat.set_shader_parameter("mask", 1.0 if inside or here.s > 0.05 else 0.0)
	rim_mat.set_shader_parameter("beat", 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))


func _physics_process(dt: float) -> void:
	if g == null: return
	if _back_ms > 0 and Time.get_ticks_msec() - _back_ms >= 380:
		_back_ms = 0
		pull_line()
	var move := Vector2.ZERO
	var run := false
	if vr:
		_room_scale()
		if active or g.free_walk:
			move = ctl[0].get_vector2("primary")
			move.y = -move.y
			if move.length() < 0.15: move = Vector2.ZERO
			run = ctl[0].is_button_pressed("primary_click")
			var st: Vector2 = ctl[1].get_vector2("primary")
			var tx := st.x
			if g.quick:
				if absf(st.y) > absf(st.x): tx = 0.0
				if absf(st.y) < 0.4: _flick = true
				elif active and _flick and absf(st.y) > 0.7 and absf(st.y) > absf(st.x) * 1.3:
					_flick = false
					quick_step(1 if st.y > 0.0 else -1)
			if g.smooth_turn: _turn(-tx * dt * 1.9 if absf(tx) > 0.2 else 0.0)
			elif absf(tx) > 0.7 and _snap:
				_turn(-signf(tx) * PI / 6.0)
				_snap = false
			elif absf(tx) < 0.4: _snap = true
	elif active or g.free_walk:
		move = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		var ls := _stick(JOY_AXIS_LEFT_X, 0.18)
		if ls.length() > 0.0: move = ls
		move = move.limit_length(1)
		if ls.length() < 0.4: pad_run = false
		run = Input.is_physical_key_pressed(KEY_SHIFT) or pad_run
		var want := 1.0 if _thru_t >= 0.0 or pad_crouch or Input.is_physical_key_pressed(KEY_CTRL) or (Input.is_physical_key_pressed(KEY_C) and not radio_open) else 0.0
		if ladder != null and _thru_t < 0.0: want = 0.0
		crouch = move_toward(crouch, want, dt * 3.4)
		head.position.y = lerpf(STAND, 0.72, crouch) + sin(_bob * 2.0) * 0.012
	var hh := clampf(head.position.y + origin.position.y + 0.1, 0.55, 2.0)
	cap.height = maxf(hh, 0.5)
	shape.position.y = cap.height * 0.5
	var b := Basis(Vector3.UP, _head_yaw())
	var dir := b * Vector3(move.x, 0, move.y)
	var sp := 1.55
	if hh < 1.15: sp = 1.05
	elif run and not carrying: sp = 2.9
	if carrying: sp *= carry_k
	if nozzle_owner >= 0: sp *= 1.0 - 0.36 * clampf(push / 284.0, 0.0, 1.2)
	sp *= 1.0 - 0.3 * effort
	if hp < 0.35: sp *= 0.8
	var v := dir * sp
	if hose and (nozzle_owner >= 0 or slung) and hose.length >= hose.max_len - 0.2:
		var back := hose.tip() - global_position
		back.y = 0
		if v.dot(back) < 0.0 and back.length() > 0.4:
			v = Vector3.ZERO
			prompt = "Line is stretched to its full length"
	if ladder != null or _thru_t >= 0.0: _climb(move, dt)
	else:
		velocity.x = lerpf(velocity.x, v.x, minf(1.0, dt * 11.0))
		velocity.z = lerpf(velocity.z, v.z, minf(1.0, dt * 11.0))
		velocity.y = velocity.y - 9.8 * dt if not is_on_floor() else -0.2
		var grounded := is_on_floor()
		var before := global_position
		move_and_slide()
		if grounded: _step_up(v, before, dt)
	if global_position.y < -5.0: global_position = Vector3(0, 0.2, 9)
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 0.4:
		_step += hs * dt
		_bob += hs * dt * 3.6
		if _step > (0.72 if hh > 1.2 else 0.5):
			_step = 0.0
			var soft := false
			if inside:
				var ri: int = g.house.room_at(global_position)
				soft = ri >= 0 and str(g.house.rooms[ri].flooring) == "carpet"
			g.sfx.play_at("step_soft" if soft else "step", global_position, -9.0 if hh > 1.2 else -14.0)
			if randf() < 0.45: g.sfx.play_at("gear", global_position + Vector3.UP, -22.0, 0.14)
	if not active: return
	if hose:
		if nozzle_owner >= 0 or slung: hose.follow(global_position)
	_arc_t += dt
	if _arc_t >= FireSim.DT:
		if flow > 0.04 and nozzle_owner >= 0: _spray(_arc_t)
		_arc_t = 0.0
	_tick += dt
	if _tick >= 0.1:
		_vitals(_tick)
		_tick = 0.0


func _head_yaw() -> float:
	var f := -head.global_basis.z
	if absf(f.y) > 0.92: f = head.global_basis.y * signf(-f.y)
	return atan2(-f.x, -f.z)


## Crouch without bending: lowers the whole rig, hands included, so the floor is in reach.
func toggle_crouch() -> void:
	drop_to = 0.0 if drop_to > 0.0 else maxf(0.0, head.position.y - LOW_EYE)
	g.sfx.play_ui("click", -14.0)


func _turn(a: float) -> void:
	if a == 0.0: return
	var p := head.global_position
	origin.rotate_y(a)
	var q := head.global_position
	origin.global_position += Vector3(p.x - q.x, 0, p.z - q.z)


## Walking in the real room moves the body; the rig slides back so the two stay together.
func _room_scale() -> void:
	origin.position.y = -drop
	var off := head.global_position - global_position
	off.y = 0
	if off.length() < 0.005: return
	var before := global_position
	move_and_collide(off, false, 0.01)
	var done := global_position - before
	done.y = 0
	global_position.y = before.y
	origin.global_position -= done
	var left := (head.global_position - global_position) * Vector3(1, 0, 1)
	if left.length() > 0.35: origin.global_position -= left * 0.5 # leaned into a wall
	origin.position.y = -drop


# ------------------------------------------------------------------ desktop input

func _unhandled_input(e: InputEvent) -> void:
	if vr: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0021
		pitch = clampf(pitch - e.relative.y * 0.0021, -1.45, 1.45)
	if not active: return
	if e is InputEventJoypadButton:
		if e.button_index == JOY_BUTTON_BACK: # a tap puts the line down; held, it hauls the slack in
			if e.pressed: _back_ms = Time.get_ticks_msec()
			elif _back_ms > 0:
				_back_ms = 0
				_desk_drop()
		elif e.pressed: _pad_button(e.button_index)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_RIGHT] and tool == "nozzle":
			if e.button_index == MOUSE_BUTTON_RIGHT: _snap_pattern()
			else: # one click a notch, more when the wheel is spun
				var ms := Time.get_ticks_msec()
				var fast := 4 if ms - _wheel_ms < 45 else (2 if ms - _wheel_ms < 90 else 1)
				_wheel_ms = ms
				turn_nozzle(fast if e.button_index == MOUSE_BUTTON_WHEEL_UP else -fast)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: _desk_tool("nozzle")
			KEY_2: _desk_tool("axe")
			KEY_3: _desk_tool("tic")
			KEY_F: lamp = not lamp
			KEY_E: _desk_use()
			KEY_G: _desk_drop()
			KEY_H: pull_line()
			KEY_R: if tool == "nozzle": turn_nozzle(1)
			KEY_Q: if tool == "nozzle": turn_nozzle(-1)


func _pad_button(b: int) -> void:
	match b:
		JOY_BUTTON_A: _desk_use()
		JOY_BUTTON_B: pad_crouch = not pad_crouch
		JOY_BUTTON_X: if tool == "nozzle": _snap_pattern()
		JOY_BUTTON_Y: lamp = not lamp
		JOY_BUTTON_BACK: _desk_drop()
		JOY_BUTTON_LEFT_STICK: pad_run = true
		JOY_BUTTON_RIGHT_SHOULDER: _cycle(1)
		JOY_BUTTON_LEFT_SHOULDER: _cycle(-1)
		JOY_BUTTON_DPAD_UP:
			if tool == "nozzle" and nozzle_owner >= 0: turn_nozzle(1)
			else: _desk_tool("nozzle")
		JOY_BUTTON_DPAD_DOWN: if tool == "nozzle": turn_nozzle(-1)
		JOY_BUTTON_DPAD_RIGHT: _desk_tool("axe")
		JOY_BUTTON_DPAD_LEFT: _desk_tool("tic")


func _cycle(d: int) -> void:
	if carrying: return
	var all := ["nozzle", "axe", "tic"] if has_tic else ["nozzle", "axe"]
	var i := posmod(maxi(all.find(tool), 0) + d, all.size())
	if all[i] == "nozzle" and not _line_near(): i = posmod(i + d, all.size())
	_desk_tool(all[i])


## A stick with its dead zone taken out and rescaled.
func _stick(x_axis: int, dead: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(g.pad_id, x_axis), Input.get_joy_axis(g.pad_id, x_axis + 1))
	var l := v.length()
	return v / l * minf(1.0, (l - dead) / (0.97 - dead)) if l > dead else Vector2.ZERO


## Trigger or mouse button, 0 to 1.
func _fire() -> float:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: return 1.0
	var t := Input.get_joy_axis(g.pad_id, JOY_AXIS_TRIGGER_RIGHT)
	return clampf((t - 0.12) / 0.6, 0.0, 1.0)


func _desk_tool(t: String) -> void:
	if t == "tic" and not has_tic:
		message.emit("The company has no thermal camera. The station can buy one; until then, listen for coughing.", 3.5)
		return
	if carrying and t != "tic":
		message.emit("Both hands are on the casualty. Press %s to set them down." % g.key("E", "A"), 2.5)
		return
	if t != "nozzle" and nozzle_owner >= 0: # the hose hangs on the belt while another tool is out
		held[nozzle_owner] = ""
		nozzle_owner = -1
		slung = true
	if t == "nozzle":
		if not _line_near():
			message.emit("Your hose is %d metres away, where you left it." % int(nozzle.global_position.distance_to(global_position)), 3.0)
			return
		slung = false
		_take_nozzle(1)
	tool = t


func _desk_hands(dt: float) -> void:
	if active:
		var rs := _stick(JOY_AXIS_RIGHT_X, 0.14)
		rs *= rs.length() * g.look * dt # gentle near the centre for aiming
		yaw -= rs.x * 3.4
		pitch = clampf(pitch - rs.y * 2.3, -1.45, 1.45)
		if tool == "nozzle":
			# LT opens the cone as far as it is squeezed, and lets it spring back
			var lt := clampf((Input.get_joy_axis(g.pad_id, JOY_AXIS_TRIGGER_LEFT) - 0.06) / 0.86, 0.0, 1.0)
			if lt > 0.0:
				if _base < 0.0: _base = pattern_t
				pattern_t = Stream.snap(lerpf(_base, 1.0, lt))
			elif _base >= 0.0:
				pattern_t = _base
				_base = -1.0
			# held keys and D-pad sweep through the clicks
			var up := Input.is_physical_key_pressed(KEY_R) or Input.is_joy_button_pressed(g.pad_id, JOY_BUTTON_DPAD_UP)
			var dn := Input.is_physical_key_pressed(KEY_Q) or Input.is_joy_button_pressed(g.pad_id, JOY_BUTTON_DPAD_DOWN)
			_held_t = _held_t + dt if up != dn and not (g.crew and g.crew.open) else 0.0
			if _held_t > 0.28: _sweep_nozzle(dt * (30.0 if up else -30.0))
	head.rotation = Vector3(pitch, yaw, 0)
	if _shake > 0.0: head.rotation += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake * 0.05
	var hb := head.transform.basis
	var hp0 := head.position
	var kick := (sin(Time.get_ticks_msec() * 0.05) * 0.003 + 0.02) * flow
	var bobv := Vector3(cos(_bob) * 0.008, absf(sin(_bob)) * 0.01, 0)
	trig[1] = 1.0 if auto_fire else (_fire() if active and tool == "nozzle" else 0.0)
	if tool == "axe":
		if active and _fire() > 0.3 and _swing <= 0.0: _swing = 1.0
		if _swing > 0.0:
			var was := _swing
			_swing -= dt * 2.1
			if was > 0.55 and _swing <= 0.55: _axe_ray()
		var s := sin(clampf(1.0 - _swing, 0.0, 1.0) * PI) if _swing > 0.0 else 0.0
		hand[1].transform = Transform3D(hb * Basis.from_euler(Vector3(0.35 - s * 1.55, 0.35 * (1.0 - s), -0.25)), hp0 + hb * (Vector3(0.24 - s * 0.16, -0.42 + s * 0.12, -0.42 - s * 0.16) + bobv))
		hand[0].transform = Transform3D(hb, hp0 + hb * Vector3(-0.3, -0.75, -0.2))
	elif tool == "tic":
		hand[1].transform = Transform3D(hb, hp0 + hb * (Vector3(0.05, -0.27, -0.33) + bobv))
		hand[0].transform = Transform3D(hb, hp0 + hb * Vector3(-0.3, -0.8, -0.2))
	else:
		var aim := hb * Basis.from_euler(Vector3(0.035 + kick, 0.05, 0))
		hand[1].transform = Transform3D(aim, hp0 + hb * (Vector3(0.17, -0.27, -0.38 + kick) + bobv))
		hand[0].transform = Transform3D(hb * Basis.from_euler(Vector3(0, -0.25, -1.45)), hp0 + hb * (Vector3(0.10, -0.245, -0.56 + kick) + bobv))
	held[1] = tool if not carrying or tool == "tic" else ""
	if tool == "nozzle" and nozzle_owner < 0: held[1] = ""
	# On the desktop the left hand is the one modelled on the barrel (hold_mesh);
	# the free-floating one is for the headset, where it follows a real hand.
	hands_mesh[0].visible = false
	hold_mesh.visible = held[1] == "nozzle" and nozzle.visible
	# it is on the pattern sleeve, so it turns with it
	hold_mesh.rotation.z = lerpf(hold_mesh.rotation.z, HOLD_TURN + (0.5 - pattern_t) * 2.0 * HOLD_TWIST, minf(1.0, dt * 10.0))
	hands_mesh[1].visible = held[1] != ""


# ------------------------------------------------------------------ ladders

## The ladder in front of you that you could get onto: {obj, top}. From the
## ground you have to be at its foot and looking at it; from inside, at the
## window it stands under, with the glass out.
func _ladder_near() -> Dictionary:
	if vr or ladder != null or _thru_t >= 0.0: return {}
	var a := head.global_position
	var f := -head.global_basis.z
	for l: Ladder in g.ladders():
		var to: Vector3 = l.where(1.4) + Vector3(0, 0.3, 0) - a
		if global_position.distance_to(l.mount) < 1.5 and to.normalized().dot(f) > 0.55: return {obj = l, top = false}
		if l.open() and l.window != null and Vector2(global_position.x - l.into.x, global_position.z - l.into.z).length() < 1.25 and absf(global_position.y - l.into.y) < 0.8:
			var tw: Vector3 = l.window.centre() - a
			if tw.normalized().dot(f) > 0.5: return {obj = l, top = true}
	return {}


func _mount(l: Ladder, top: bool) -> void:
	if nozzle_owner >= 0 and hose and hose.length >= hose.max_len - 0.5:
		message.emit("The line will not reach up there. Put it down or haul some slack.", 3.5)
		return
	ladder = l
	velocity = Vector3.ZERO
	if top:
		ladder_t = l.span()
		_thru = [global_position, _sill(l), l.where(ladder_t)]
		_thru_t = 0.0
		_thru_on = true
	else:
		ladder_t = 0.0
		global_position = l.where(0.0)
		g.sfx.play_at("step", global_position, -8.0)
	g.once("ladder", "W climbs, S comes down. At the top, go through the window, or break the glass first.", 6.0)


func _sill(l: Ladder) -> Vector3:
	return l.window.global_position + Vector3(0, 0.06, 0) if l.window else l.head


func _dismount() -> void:
	var l := ladder
	ladder = null
	_thru_t = -1.0
	velocity = Vector3.ZERO
	if l != null and is_instance_valid(l): global_position = l.mount + Vector3(0, 0.05, 0)


## On the ladder: up and down it a rung at a time, and through the window at the top.
func _climb(move: Vector2, dt: float) -> void:
	velocity = Vector3.ZERO
	if _thru_t >= 0.0:
		# bent double over the sill: crouch first, then across
		_thru_t += dt
		var k := clampf((_thru_t - 0.3) / 0.9, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var a: Vector3 = _thru[0]
		var m: Vector3 = _thru[1]
		var b: Vector3 = _thru[2]
		global_position = a.lerp(m, k * 2.0) if k < 0.5 else m.lerp(b, k * 2.0 - 1.0)
		if k >= 1.0:
			_thru_t = -1.0
			if not _thru_on:
				ladder = null
				g.sfx.play_at("step_soft", global_position, -6.0)
		return
	if not is_instance_valid(ladder) or not ladder.footed:
		_dismount()
		return
	var up := -move.y
	var sp := 0.5 if carrying else 0.95
	sp *= 1.0 - 0.3 * effort
	var top: float = ladder.span()
	var was := ladder_t
	ladder_t = clampf(ladder_t + up * sp * dt, 0.0, top)
	global_position = ladder.where(ladder_t)
	if int(ladder_t / 0.3) != int(was / 0.3):
		g.sfx.play_at("step", global_position, -13.0, 0.1)
		if randf() < 0.3: g.sfx.play_at("gear", global_position + Vector3.UP, -22.0, 0.14)
	# a climb is work, more so with somebody over your shoulder
	if absf(up) > 0.3: effort = minf(1.0, effort + dt * (0.03 if carrying else 0.012) * (1.0 if up > 0.0 else 0.5))
	if ladder_t <= 0.001 and up < -0.5: _dismount()
	elif ladder_t >= top - 0.001 and up > 0.5 and ladder.open():
		_thru = [global_position, _sill(ladder), ladder.into]
		_thru_t = 0.0
		_thru_on = false


func _axe_ray() -> void:
	var a := head.global_position
	var q := PhysicsRayQueryParameters3D.create(a, a - head.global_basis.z * 1.7, 1 | 4)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r: _hit(r.collider, r.position)
	else: g.sfx.play_at("whoosh", a, -18.0)


## What the desktop player is looking at.
func _look_target() -> Dictionary:
	var a := head.global_position
	var f := -head.global_basis.z
	for v in g.victims:
		if v.state == "down" and not carrying:
			var d: Vector3 = v.chest() - a
			if d.length() < 2.1 and d.normalized().dot(f) > 0.72 and Crew.can_reach(g, self, a, v): return {kind = "victim", obj = v}
	var q := PhysicsRayQueryParameters3D.create(a, a + f * 1.9, 1 | 4)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r and r.collider.has_meta("owner_node"):
		var o = r.collider.get_meta("owner_node")
		if o is Door: return {kind = "door", obj = o}
	for s in g.stations():
		var d: Vector3 = s.pos - a
		if d.length() < 2.4 and d.normalized().dot(f) > 0.8: return {kind = "station", obj = s}
	if nozzle_owner < 0 and not slung and nozzle.global_position.distance_to(global_position) < 1.8 and not carrying: return {kind = "nozzle"}
	return {}


func _desk_use() -> void:
	if _thru_t >= 0.0: return
	if ladder != null:
		if ladder_t < 0.8: _dismount()
		else: message.emit("Climb down first.", 2.0)
		return
	var ln := _ladder_near()
	if not ln.is_empty():
		_mount(ln.obj, ln.top)
		return
	if carrying:
		_lower()
		return
	var t := _look_target()
	match t.get("kind", ""):
		"victim": _lift(t.obj)
		"door":
			var m: String = t.obj.use(global_position)
			if m: message.emit(m, 2.5)
		"nozzle":
			slung = false
			_take_nozzle(1)
			tool = "nozzle"


## Put the line down, on purpose. With the nozzle in your hand or on your belt
## the hose comes with you and stops you at its full length; on the floor it
## stays where it is, shut, and you are free to search past the end of it or
## to carry somebody. It is still there when you come back for it.
## Haul the slack out of the line, so it runs the shortest way back to the pump.
func pull_line() -> void:
	if not active or hose == null or carrying: return
	var was := hose.length
	var got := hose.pull(g.house)
	if got <= 0.0:
		message.emit("The line is already as short as it will go: %d of %d metres out." % [int(round(hose.length)), int(hose.max_len)], 2.5)
		return
	effort = minf(1.0, effort + 0.08 + got * 0.012)
	g.sfx.play_at("hose_drag", global_position + Vector3(0, 0.3, 0), -5.0, 0.08)
	message.emit("Line hauled in: %d metres taken up, %d of %d out." % [int(round(got)), int(round(hose.length)), int(hose.max_len)], 3.0)


func _desk_drop() -> void:
	if not active or vr: return
	if carrying: return
	if nozzle_owner < 0 and not slung:
		message.emit("The line is already down." if nozzle.global_position.distance_to(global_position) < 6.0 else "Your hose is %d metres away, where you left it." % int(nozzle.global_position.distance_to(global_position)), 2.0)
		return
	_drop_nozzle()
	_base = -1.0
	g.sfx.play_at("wood_hit", nozzle.global_position, -17.0, 0.1)
	g.sfx.play_at("gear", global_position + Vector3.UP * 0.9, -15.0, 0.1)
	message.emit("Line down. %s picks it up again." % g.key("E or 1", "A or D-pad up"), 2.6)


# ------------------------------------------------------------------ hands and tools

func _take_nozzle(i: int) -> void:
	nozzle_owner = i
	held[i] = "nozzle"


func _drop_nozzle() -> void:
	if nozzle_owner < 0 and not slung: return
	if nozzle_owner >= 0: held[nozzle_owner] = ""
	slung = false
	nozzle_owner = -1
	flow = 0.0
	var f := Basis(Vector3.UP, _head_yaw())
	var at := global_position + f * Vector3(0.15, 0.06, -0.35)
	# not through the wall you happen to be facing: if anything is in the way, at your feet
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), at + Vector3(0, 0.24, 0) + f * Vector3(0, 0, -0.15), 1)
	q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): at = global_position + f * Vector3(0.12, 0.06, 0.05)
	nozzle.global_transform = Transform3D(f * Basis(Vector3.BACK, 1.45), at)


func _lift(v: Victim) -> void:
	if nozzle_owner >= 0 or slung: _drop_nozzle()
	if vr and g.quick and held[g.quick_hand] == "axe": held[g.quick_hand] = ""
	carrying = v
	v.pick_up(self)
	tool = "tic"
	message.emit("You have %s. Get them to the orange mat by the ambulance." % v.label, 4.0)
	_buzz(0, 0.6, 0.15); _buzz(1, 0.6, 0.15)


func _lower() -> void:
	var v := carrying
	carrying = null
	var f := Basis(Vector3.UP, _head_yaw())
	var p := global_position + f * Vector3(0, 0, -0.7)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), p + Vector3(0, 0.5, 0), 1)
	if get_world_3d().direct_space_state.intersect_ray(q): p = global_position
	v.put_down(g.world, p, _head_yaw(), false)


func _buzz(i: int, amp: float, secs: float) -> void:
	if vr: ctl[i].trigger_haptic_pulse("haptic", 0.0, amp, secs, 0.0)
	elif g.pad and i == 1 and not g.auto: Input.start_joy_vibration(g.pad_id, amp * 0.5, amp * 0.35, maxf(secs, 0.06))


func _hit(col: Object, at: Vector3) -> void:
	_axe_cool = 0.32
	var o = col.get_meta("owner_node") if col and col.has_meta("owner_node") else null
	if o is Door:
		var opened: bool = o.strike(global_position)
		if opened: message.emit("Door forced.", 2.0)
	elif o is HouseWindow: o.strike(global_position)
	else: g.sfx.play_at("wood_hit", at, -7.0)
	_shake = 0.25
	for i in 2: if held[i] == "axe": _buzz(i, 1.0, 0.12)


func _tools(dt: float) -> void:
	prompt = ""
	pattern = move_toward(pattern, pattern_t, dt * 3.5)
	if vr: _vr_hands(dt)
	else: _desk_prompt(dt)
	_axe_cool -= dt
	var hyd := Stream.solve(g.pump_bar + (float(g.kit.hyd_bar) if g.hydrant_on else 0.0) if g.water_left > 0.0 else 0.0, nozzle.global_position.y - 0.6, hose.bends if hose else 0, maxf(flow, 0.02))
	bar = hyd.x
	lpm = hyd.y if flow > 0.04 else 0.0
	push = Stream.reaction(lpm, bar, pattern) * kick
	# nozzle in hand
	if nozzle_owner >= 0:
		var i := nozzle_owner
		var t: Transform3D = hand[i].global_transform
		if vr:
			var o := 1 - i
			var front := t * Vector3(0, 0.07, -0.16)
			if held[o] == "" and grip[o] > 0.5 and hand[o].global_position.distance_to(front) < 0.22:
				var z: Vector3 = -(hand[o].global_position - (t * Vector3(0, 0.07, 0.08))).normalized()
				var x := t.basis.y.cross(z).normalized()
				t.basis = Basis(x, z.cross(x), z)
			elif flow > 0.4 and not g.quick: # one-handed, the reaction pushes the tip around
				var k := flow * 0.07
				t.basis = t.basis * Basis.from_euler(Vector3(k + sin(Time.get_ticks_msec() * 0.007) * k * 0.5, sin(Time.get_ticks_msec() * 0.0043) * k, 0))
		if not vr and not g.relaxed and push > 20.0: # it wants to climb and wander; kneeling steadies it
			var sw := push / 284.0 * lerpf(1.0, 0.4, crouch)
			var tm := Time.get_ticks_msec() * 0.001
			t.basis = t.basis * Basis.from_euler(Vector3(sw * (0.008 + 0.007 * sin(tm * 5.3) * sin(tm * 2.1)), sw * 0.010 * sin(tm * 3.1) * sin(tm * 1.7 + 1.0), 0))
		nozzle.global_transform = t
		var want: float = trig[i] if g.water_left > 0.0 else 0.0
		flow = move_toward(flow, want, dt * 5.0)
		if flow > 0.05: _buzz(i, 0.12 + 0.25 * flow, 0.03)
	else: flow = move_toward(flow, 0.0, dt * 6.0)
	if slung and vr and not g.quick: _drop_nozzle()
	var tipv := nozzle.global_transform * Vector3(0, 0.07, -0.25)
	g.fx.set_water(tipv, -nozzle.global_basis.z, flow, pattern, maxf(bar, 0.5))
	g.sim.jet = [tipv, -nozzle.global_basis.z, 0.3 + 0.35 * pattern, Stream.draught(pattern) * flow * sqrt(bar / 7.0)] if flow > 0.1 else []
	# axe: follows the hand, or hangs on the belt
	var yb := Basis(Vector3.UP, _head_yaw())
	var belt := Vector3(head.global_position.x, lerpf(global_position.y, head.global_position.y, 0.56), head.global_position.z)
	var ia := held.find("axe")
	if slung: nozzle.global_transform = Transform3D(yb * Basis(Vector3.RIGHT, -PI * 0.5), belt + yb * Vector3(-0.05, 0.05, 0.2))
	var chop := 0.0
	if vr and g.quick and ia >= 0: # trigger swings at whatever you look at
		if trig[ia] > 0.5 and _swing <= 0.0: _swing = 1.0
		if _swing > 0.0:
			var was := _swing
			_swing -= dt * 2.1
			chop = sin(clampf(1.0 - _swing, 0.0, 1.0) * PI) * 1.1
			if was > 0.55 and _swing <= 0.55: _axe_ray()
			if _swing <= 0.0: _axe_cool = maxf(_axe_cool, 0.2)
	if ia >= 0: axe.global_transform = hand[ia].global_transform * Transform3D(Basis(Vector3.RIGHT, -0.5 - chop) if vr else Basis.IDENTITY, Vector3.ZERO)
	else: axe.global_transform = Transform3D(yb * Basis(Vector3.RIGHT, PI), belt + yb * Vector3(0.25, 0.08, 0.06))
	axe.visible = vr or ia >= 0
	if vr and ia >= 0:
		var tipa := axe.global_transform * Vector3(0, 0.6, -0.1)
		var sp := (tipa - _axe_prev) / maxf(dt, 0.001)
		if sp.length() > 2.2 and _axe_cool <= 0.0 and chop == 0.0:
			var q := PhysicsRayQueryParameters3D.create(_axe_prev, tipa + sp.normalized() * 0.07, 1 | 4)
			q.exclude = [get_rid()]
			var r := get_world_3d().direct_space_state.intersect_ray(q)
			if r: _hit(r.collider, r.position)
		_axe_prev = tipa
	# thermal camera
	var it := held.find("tic")
	if it >= 0: tic.global_transform = hand[it].global_transform
	else: tic.global_transform = Transform3D(yb * Basis(Vector3.RIGHT, 0.5), belt + yb * Vector3(-0.22, 0.12, -0.05))
	tic.visible = (vr or it >= 0) and has_tic
	tic_mat.set_shader_parameter("on", 1.0 if it >= 0 else 0.0)
	if it >= 0:
		tic_cam.global_transform = tic.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.125, -0.07))
		if Engine.get_process_frames() % 4 == 0: tic_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if carrying: carrying.hang(Vector3(head.global_position.x, global_position.y, head.global_position.z), _head_yaw(), head.global_position.y - global_position.y)
	# hand over at the mat
	if carrying and Vector2(global_position.x - g.street.triage_pos.x, global_position.z - g.street.triage_pos.z).length() < 1.9:
		var v := carrying
		carrying = null
		v.put_down(g.world, g.street.triage_pos + Vector3(randf_range(-1.0, 1.0), 0.05, randf_range(-0.4, 0.4)), randf() * TAU, true)
		g.on_rescued(v)


func _vr_hands(dt: float) -> void:
	for i in 2:
		var p: Vector3 = hand[i].global_position
		var down := _pressed("grip%d" % i, grip[i] > 0.6)
		var c = ctl[i]
		if _pressed("a%d" % i, c.is_button_pressed("ax_button")):
			if held[i] != "nozzle": lamp = not lamp
		if held[i] == "nozzle": # tap switches, hold turns it click by click, the other way each time
			if c.is_button_pressed("ax_button"):
				_ax[i] += dt
				if _ax[i] > 0.3: _sweep_nozzle(dt * 26.0 * _ax_dir)
			elif _ax[i] > 0.0:
				if _ax[i] <= 0.3: _snap_pattern()
				else: _ax_dir = -_ax_dir
				_ax[i] = 0.0
				if pattern_t <= 0.0: _ax_dir = 1.0
				elif pattern_t >= 1.0: _ax_dir = -1.0
		if grip[i] < 0.35 and held[i] != "" and not (g.quick and i == g.quick_hand):
			if held[i] == "nozzle": _drop_vr(i)
			held[i] = ""
			hands_mesh[i].visible = true
		if g.quick and down:
			var steadying: bool = nozzle_owner == 1 - i and p.distance_to(nozzle.global_transform * Vector3(0, 0.07, -0.16)) < 0.22
			if not steadying and _quick_use(): continue
		if not down or held[i] != "": continue
		# closest thing worth grabbing
		var yb := Basis(Vector3.UP, _head_yaw())
		if nozzle_owner != i and not slung and p.distance_to(nozzle.global_position + Vector3(0, 0.05, 0)) < (0.2 if nozzle_owner >= 0 else 0.5) and not carrying:
			if nozzle_owner >= 0 and p.distance_to(nozzle.global_transform * Vector3(0, 0.07, -0.16)) < 0.2: continue # steadying hand
			if nozzle_owner >= 0: held[nozzle_owner] = ""
			_take_nozzle(i)
			_buzz(i, 0.5, 0.08)
			continue
		if held.find("axe") < 0 and p.distance_to(axe.global_position + Vector3(0, -0.1, 0)) < 0.28:
			held[i] = "axe"
			_axe_prev = p
			_buzz(i, 0.5, 0.08)
			continue
		if has_tic and held.find("tic") < 0 and p.distance_to(tic.global_position + Vector3(0, 0.08, 0)) < 0.26:
			held[i] = "tic"
			_buzz(i, 0.5, 0.08)
			continue
		if carrying:
			if p.distance_to(head.global_position + yb * Vector3(-0.25, -0.2, 0.0)) < 0.45: _lower()
			else: _use_door(_door_at(i), i)
			continue
		var got := false
		for v in g.victims:
			if v.state == "down" and (p.distance_to(v.chest()) < DROP_REACH or p.distance_to(v.global_position + Vector3(0, 0.2, 0.5)) < DROP_REACH):
				_lift(v)
				got = true
				break
		if got: continue
		_use_door(_door_at(i), i)
	if g.quick:
		var t := _look_target()
		prompt = _quick_prompt(t)
		if _auto != "":
			if t.get("kind", "") == "station" and t.obj.id == _auto:
				_work(t.obj, dt)
				if _hold < 0.0: _auto = ""
				return
			_auto = ""
	# hold-to-work stations with either hand
	var near := {}
	for s in g.stations():
		for i in 2:
			if hand[i].global_position.distance_to(s.pos) < 0.5:
				near = s
				if grip[i] > 0.6 and held[i] == "": _work(s, dt); return
	if near and not g.quick: prompt = "Hold grip: " + near.text
	_hold = 0.0
	hold_target = ""


func _drop_vr(i: int) -> void:
	nozzle_owner = -1
	flow = 0.0
	var p: Vector3 = hand[i].global_position
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 3, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = r.position.y if r else global_position.y
	nozzle.global_transform = Transform3D(Basis(Vector3.UP, _head_yaw()) * Basis(Vector3.BACK, 1.45), Vector3(p.x, y + 0.06, p.z))


## The door a hand is touching or pointing at from close by.
func _door_at(i: int) -> Door:
	var p: Vector3 = hand[i].global_position
	var best: Door = null
	var bd := 0.32
	for d in g.house.doors:
		var r: float = d.reach(p)
		if d.kind != "garage": r = minf(r, p.distance_to(d.body.global_transform * Vector3(d.width - 0.16, 0.98, 0)) - 0.25)
		elif absf(p.y - d.global_position.y - lerpf(0.3, d.height, d.open)) < 0.6 and Vector2(p.x - d.global_position.x, p.z - d.global_position.z).length() < d.width * 0.5 + 0.2 and absf((p - d.global_position).dot(d.global_basis.z)) < 0.5: r = 0.2
		if r < bd:
			bd = r
			best = d
	if best: return best
	var q := PhysicsRayQueryParameters3D.create(p, p - hand[i].global_basis.z * 1.1, 1 | 4)
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h and h.collider.has_meta("owner_node"): return h.collider.get_meta("owner_node") as Door
	return null


## One squeeze opens or shuts it all the way.
func _use_door(d: Door, i: int) -> void:
	if d == null: return
	var m := d.use(global_position)
	if m: message.emit(m, 2.5)
	_buzz(i, 0.4, 0.06)


# ------------------------------------------------------------------ quick tools

func _make_strip() -> void:
	_strip = Node3D.new()
	head.add_child(_strip)
	_strip.position = Vector3(0, 0.09, -0.9)
	_strip.visible = false
	for k in 4:
		var l := Label3D.new()
		l.text = QUICK_NAMES[k]
		l.pixel_size = 0.0008
		l.font_size = 40
		l.outline_size = 12
		l.outline_modulate = Color(0, 0, 0, 0.9)
		l.no_depth_test = true
		l.render_priority = 107
		l.outline_render_priority = 106
		l.layers = 2
		l.position.x = (k - 1.5) * 0.15
		_strip.add_child(l)


func _line_near() -> bool:
	var d := nozzle.global_position - global_position
	return slung or nozzle_owner >= 0 or d.length() < 4.0 and absf(d.y) < 1.3


func quick_step(dir: int) -> void:
	var i := maxi(QUICK.find(held[g.quick_hand]), 0)
	var far := false
	for k in 4:
		i = posmod(i + dir, 4)
		if carrying and QUICK[i] in ["nozzle", "axe"]: continue
		if QUICK[i] == "tic" and not has_tic: continue
		if QUICK[i] == "nozzle" and not _line_near():
			far = true
			continue
		break
	quick_set(QUICK[i])
	if far: message.emit("Your hose is %d metres away, where you left it." % int(nozzle.global_position.distance_to(global_position)), 3.0)


func quick_set(t: String) -> void:
	var h: int = g.quick_hand
	if held[h] == "nozzle" and t != "nozzle":
		slung = true
		nozzle_owner = -1
	if t != "" and held[1 - h] == t: held[1 - h] = ""
	held[h] = t
	_swing = 0.0
	if t == "nozzle":
		slung = false
		nozzle_owner = h
	_axe_prev = hand[h].global_position
	_axe_cool = 0.25
	_buzz(h, 0.4, 0.05)
	g.sfx.play_ui("click", -14.0)
	_strip_t = 1.6
	for k in 4:
		var on: bool = QUICK[k] == t
		var l: Label3D = _strip.get_child(k)
		l.modulate = Color(0.9, 0.94, 0.3) if on else Color(0.75, 0.78, 0.8, 0.75)
		l.scale = Vector3.ONE * (1.25 if on else 0.9)


## The tool hand was changed in the menu: bring the tool across.
func quick_swap(was: int) -> void:
	var t: String = held[was]
	if t == "": return
	held[was] = ""
	quick_set(t)


## Squeeze either grip to use what you are looking at.
func _quick_use() -> bool:
	var t := _look_target()
	match t.get("kind", ""):
		"door":
			if t.obj.locked and not t.obj.broken and not carrying:
				t.obj.use(global_position)
				if held[g.quick_hand] != "axe": quick_set("axe")
				message.emit("Locked. Look at it and hold the trigger to swing the axe.", 3.0)
			else: _use_door(t.obj, g.quick_hand)
			return true
		"victim":
			_lift(t.obj)
			return true
		"station":
			_auto = "" if _auto == t.obj.id else t.obj.id
			return true
		"nozzle":
			quick_set("nozzle")
			return true
	if carrying:
		_lower()
		return true
	return false


func _quick_prompt(t: Dictionary) -> String:
	match t.get("kind", ""):
		"door":
			if t.obj.locked and not t.obj.broken: return "Trigger: swing the axe" if held[g.quick_hand] == "axe" else "Locked. Grip: get the axe"
			return ("Grip: close door" if t.obj.target > 0.5 else "Grip: open door") + ("  (door is hot)" if t.obj.open < 0.1 and t.obj.heat(global_position) > 140.0 else "")
		"victim": return "Grip: lift %s" % t.obj.label
		"station": return "Grip: " + t.obj.text.left(1).to_lower() + t.obj.text.substr(1)
		"nozzle": return "Grip: pick up the hose"
	return "Grip: set down" if carrying else ""


func _work(s: Dictionary, dt: float) -> void:
	if hold_target != s.id: _hold = 0.0
	hold_target = s.id
	_hold += dt
	prompt = "%s  %d%%" % [s.text, int(clampf(_hold / s.secs, 0, 1) * 100)]
	if vr and Engine.get_process_frames() % 6 == 0: _buzz(0, 0.2, 0.03); _buzz(1, 0.2, 0.03)
	if _hold >= s.secs:
		_hold = -1.0
		g.station_done(s.id)


func _desk_prompt(dt: float) -> void:
	var e: String = g.key("E", "A") + "  "
	if ladder != null or _thru_t >= 0.0:
		_hold = 0.0
		hold_target = ""
		if _thru_t >= 0.0 or not is_instance_valid(ladder): return
		if ladder_t >= ladder.span() - 0.05:
			prompt = (g.key("W", "stick up") + "  Through the window") if ladder.open() else "The glass is in. Break it with the axe (%s)" % g.key("2", "RB")
		elif ladder_t < 0.8: prompt = e + "Step off"
		return
	var ln := _ladder_near()
	if not ln.is_empty():
		prompt = e + ("Out onto the ladder" if ln.top else "Climb the ladder")
		_hold = 0.0
		hold_target = ""
		return
	var t := _look_target()
	if carrying: prompt = e + "Set down"
	match t.get("kind", ""):
		"victim": prompt = e + "Lift %s" % t.obj.label
		"door":
			var h: float = t.obj.heat(global_position)
			var note := "  (door is hot)" if h > 140.0 and t.obj.open < 0.1 else ""
			prompt = ("Locked. Force it with the axe (%s)" % g.key("2", "RB") if t.obj.locked else (e + "Close door" if t.obj.target > 0.5 else e + "Open door")) + note
		"nozzle": prompt = e + "Pick up nozzle"
		"station":
			prompt = "Hold " + e + t.obj.text
			if Input.is_physical_key_pressed(KEY_E) or Input.is_joy_button_pressed(g.pad_id, JOY_BUTTON_A):
				_work(t.obj, dt)
				return
	_hold = 0.0
	hold_target = ""


# ------------------------------------------------------------------ water

func turn_nozzle(d: int) -> void:
	var was := pattern_t
	pattern_t = Stream.snap(pattern_t + float(d) / (Stream.STEPS - 1))
	if pattern_t == was: return
	if pattern_t > 0.0: _wide = pattern_t
	g.sfx.play_ui("click", -20.0)
	_buzz(maxi(nozzle_owner, 0) if vr else 1, 0.25, 0.02)


func _sweep_nozzle(clicks: float) -> void:
	_sweep += clicks
	var n := int(_sweep)
	if n == 0: return
	_sweep -= n
	turn_nozzle(n)


## Straight stream, or back to the last fog setting.
func _snap_pattern() -> void:
	if pattern_t > 0.0:
		_wide = pattern_t
		pattern_t = 0.0
	else: pattern_t = _wide if _wide > 0.15 else 1.0
	g.sfx.play_ui("click", -14.0)


## Parcels of water flown through the real room. Droplets boil at a rate set by their size and the gas around them,
## and take exactly that heat out of it. What is left wets whatever it hits.
func _spray(secs: float) -> void:
	g.use_water(lpm / 60.0 * secs)
	if g.water_left <= 0.0 or lpm < 5.0: return
	var foaming: bool = g.foaming(lpm / 60.0 * secs)
	var landed := Jet.throw(g, get_world_3d().direct_space_state, nozzle.global_transform * Vector3(0, 0.07, -0.25), -nozzle.global_basis.z,
			lpm, bar, pattern, secs, [get_rid()], foaming, 1.0, g.foam_rich if foaming else 1.0)
	if landed != Vector3.INF: wet_at = landed

func _vitals(dt: float) -> void:
	var hd := head.global_position
	here = g.sim.sample(hd)
	var feet: Dictionary = g.sim.sample(global_position + Vector3(0, 0.4, 0))
	inside = g.house.room_at(global_position + Vector3(0, 0.3, 0)) >= 0
	var on_air: bool = inside or here.s > 0.04
	var easy: bool = g.relaxed
	# how hard the body is working, in litres of air a minute: standing, walking, hauling, hose in hand
	var speed := Vector2(velocity.x, velocity.z).length()
	var want := (24.0 + speed * 20.0 + (40.0 if carrying else 0.0) + (12.0 if flow > 0.3 else 0.0) + (16.0 if crouch > 0.5 and speed > 0.3 else 0.0) + effort * 35.0 + heat * 30.0) * kit_work
	work = lerpf(work, want, minf(1.0, dt * 0.5))
	if on_air:
		air_l = maxf(0.0, air_l - work / 60.0 * dt * (0.75 if easy else 1.0))
		air = air_l / bottle
	# heat: the gear holds it off for a while, then your skin climbs and burns
	var tt: float = lerpf(maxf(here.t, feet.t), (here.t + feet.t) * 0.5, 0.4)
	var rad: float = minf(here.l, 3.0) * 7.0 + minf(here.burn * 4.0, 2.0) * 6.0        # kW/m2 of radiant heat
	var kw: float = (tt - skin) * 0.021 + rad * 0.68
	if flow > 0.3 and pattern > 0.35: kw *= 1.0 - 0.3 * pattern                        # a fog curtain in front of you
	if crouch > 0.5 or (vr and drop > 0.3): kw *= 0.78
	skin += (kw * kit_heat * (0.55 if easy else 1.0) - (skin - 36.8) * 0.75) * dt * 0.42
	skin = clampf(skin, 36.0, 90.0)
	heat = clampf((skin - 37.0) / 7.0, 0.0, 1.4)                                       # 44 C is where skin starts to hurt
	if skin > 44.0: burns += pow(skin - 43.0, 2.0) * 0.0023 * dt * kit_burn
	if float(g.kit.meter) > 0.0 and here.g > 0.13 and here.t > 150.0:
		g.once("meter", "Your meter's going off. That room is full of unburnt gas: cool it before you give it air.", 5.0)
	# rehab: iced water and a seat on the tailboard, for a department that has them
	resting = float(g.kit.rehab) > 0.0 and not inside and here.s < 0.02 and global_position.distance_to(g.street.tool_pos) < 3.2
	if resting:
		skin -= (skin - 36.8) * 1.6 * dt
		effort = maxf(0.0, effort - 0.14 * dt)
	# effort builds while you work hard or cook, and clears when you stop
	effort = clampf(effort + (work - 26.0) * 0.0013 * dt + maxf(skin - 39.0, 0.0) * 0.004 * dt - (0.03 if work < 20.0 else 0.0) * dt, 0.0, 1.0)
	# the mask is good, but a bad seal under exertion lets a little in, and none once the bottle is dry
	var leak: float = (0.015 * kit_leak if air_l > 0.0 else 1.0) * (1.0 + effort)
	cohb += 3.317e-7 * pow(here.co * 10000.0 * leak, 1.036) * work * (dt / 60.0)
	if not inside and here.s < 0.02 and here.t < 45.0:
		cohb = maxf(0.0, cohb - 0.0022 * dt)   # back on the step, on oxygen, it washes out
	var hurt := burns + clampf(cohb / 0.4, 0.0, 1.0)
	if on_air and air_l <= 0.0: hurt += clampf(here.s, 0.1, 1.0) * dt * 0.09 + 0.02 * dt
	hp = clampf(1.0 - hurt, 0.0, 1.0)
	if hp < 0.75 and vr and randf() < 0.25: _buzz(randi() % 2, 0.5, 0.05)
	if hp <= 0.0:
		hp = 0.0
		died.emit("Your air ran out." if air_l <= 0.0 and burns < 0.5 else ("The smoke got past your mask." if cohb > 0.3 else "The heat brought you down."))


## The rapid intervention crew got to you. You come round on the street:
## burnt, poisoned, with a fresh cylinder, and the line still where you dropped it.
func pulled_out(to: Vector3) -> void:
	_drop_nozzle()
	ladder = null
	_thru_t = -1.0
	global_position = to
	velocity = Vector3.ZERO
	burns = minf(burns, 0.5)
	cohb = minf(cohb, 0.06)
	skin = 37.5
	effort = 0.5
	air_l = maxf(air_l, bottle * 0.5)
	air = air_l / bottle
	hp = clampf(1.0 - burns - clampf(cohb / 0.4, 0.0, 1.0), 0.05, 1.0)


## The good camera has four times the pixels and a wider lens.
func fit_tic(good: bool) -> void:
	tic_view.size = Vector2i(512, 384) if good else Vector2i(256, 192)
	tic_cam.fov = 62.0 if good else 48.0


func blast(from: Vector3, power: float) -> void:
	var d := head.global_position.distance_to(from)
	var k := clampf(1.0 - d / 9.0, 0.0, 1.0) * power
	if g.house.room_at(from) != g.house.room_at(global_position): k *= 0.45
	burns += k * 0.75
	skin += k * 14.0
	hp = clampf(hp - k * 0.75, 0.0, 1.0)
	_shake = maxf(_shake, 1.5 * clampf(1.0 - d / 30.0, 0.0, 1.0))
	_buzz(0, 1.0, 0.4); _buzz(1, 1.0, 0.4)
	if hp <= 0.0: died.emit("You were caught in the blast.")
