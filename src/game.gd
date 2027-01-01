class_name Game
extends Node3D
## Runs a call from dispatch to debrief.

const TANK := 1900.0            # what the old engine carries; a new pump carries more
var sim: FireSim
var sfx: Sfx
var player: Player
var panel: Panel3
var world: Node3D            # survives between calls
var level: Node3D            # rebuilt for every call
var house: House
var street: Street
var fx: Fx
var hose: HoseLine
var victims: Array = []
var tanks: Array = []
var wrecks: Array = []          # cars that are part of the fire
var rain: MultiMeshInstance3D
var env: Environment

var vr := false
var smooth_turn := false
var quick := false             # accessibility: swap tools on the stick, use things by looking
var quick_hand := 1
var quality := 2              # PC: 0 handheld, 1 balanced, 2 high
var edges := 1                # drawn edges on solid things: 0 off, 1 fine, 2 bold
var full := true              # PC: fill the screen
var big_text := false         # PC: larger gauges and captions, for small screens
var hud_right := false        # PC: put the instrument cluster in the other corner
var hud_style := 0            # PC: 0 helmet camera tags stamped on the picture, 1 the instrument cluster
var cam: Bodycam
var _mask: Mask
var show_fps := false
var look := 1.0               # stick look speed
var pad := false              # a gamepad was used last
var pad_id := 0
var _fps: Label
var volume := 0.5             # 0, 0.25, 0.5, 0.75 or 1
var free_walk := false
var auto := false             # test driver has the controls
var mission := {}
var _speed_t := 0.0
var _speed_n := 0
var _fast := 0
var perf := false             # prints frame timings and plays itself, for tests on the headset
var _hush := false
var _behind := 0.0            # how long the open menu has been out of view
var state := "boot"           # boot, menu, brief, play, paused, done
var clock := 0.0
var goal := "both"       ## what this call is: "both", "fire" or "rescue"
var hold_open := false   ## test walks only: the call cannot end under them
var limit := 0.0         ## a hard clock on the call, in seconds; 0 is none
var collapse := 0.0      ## seconds left to get out once the building is lost; 0 until then
var collapse_secs := 30.0
var _occl_t := 0.0
var _traffic: Control
var involved := 0.0      ## 0 to 1, how far gone the structure is
var water_left := TANK
var tank_size := TANK
var pump_max := 10.0
var hydrant_on := false
var pump_bar := 7.0            # what the operator is giving the line
var dept: Dictionary = Dept.fresh()  # the department you are building up
var crew2: Crew = null         # the second firefighter, once the station has one
var ladder: Ladder = null      # the ground ladder, once it is off the engine
var aerial: Ladder = null      # the turntable ladder, on an engine that has one
var monitor: Monitor = null    # the gun on the engine, once the station has one
var heard: Array = []          # everything said on the radio this call, newest last
var foam_cap := 0.0            # litres of finished foam the engine can make on one call
var foam_left := 0.0
var foam_on := false
var kit := Dept.stats(Dept.fresh())   # what the station's kit adds up to, by name: see Dept.RULE
const RADIO_OPEN_MS := 6000   # the order card puts itself away if nothing is said
var _radio_ms := 0
var _sent := ""
var _sent_ms := 0
var orders_rect := Rect2()    # where the order card was last drawn, for the fit check
var rit_left := 0             # times the crew will still come and get you on this call
var foam_rich := 1.0           # how much more a litre does as foam: compressed-air foam is the rich one
var _drone := 0.0              # seconds until the drone's next report
var _drone_said := ""
var relaxed := false           # steady nozzle, gentler air and heat, for an easier run
var crew: Crew
var dial: Dial
var gas_on := false
var fan_on := false
var saved := 0
var lost := 0
var best := {}
var _out := 0.0
var _peak := 0
var _burnt := 0
var _tick := 0.0
var _said := {}
var _radio: Array = []
var _cap_t := 0.0
var _flame_prev := 0.0
var _help_from := "menu"
var _esc := false

var hud: CanvasLayer
var gauges: Gauges
var cap_label: Label
var prompt_label: Label
var cross: Control
var wrist_view: SubViewport
var cap3: Label3D
var prompt3: Label3D
var _cap_pos := Vector3.ZERO
var _orders: Control


func _ready() -> void:
	randomize()
	get_tree().auto_accept_quit = false # the window's close button goes through leave()
	var args := Array(OS.get_cmdline_user_args())
	if OS.is_debug_build() and FileAccess.file_exists("user://args.txt"): # headset tests: see README.md
		args.append_array(Array(FileAccess.get_file_as_string("user://args.txt").strip_edges().split(" ", false)))
	perf = "perf" in args
	var ok := InputEventJoypadButton.new() # A chooses in menus
	ok.button_index = JOY_BUTTON_A
	ok.device = -1
	if not InputMap.action_has_event("ui_accept", ok): InputMap.action_add_event("ui_accept", ok)
	auto = "auto" in args
	var xr := XRServer.find_interface("OpenXR")
	if "fakevr" in args: vr = true # test run: headset code paths with scripted controllers
	elif xr and xr.is_initialized() and not ("flat" in args):
		vr = true
		var vp := get_viewport()
		vp.use_xr = true
		vp.vrs_mode = Viewport.VRS_XR
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.physics_ticks_per_second = 72
		xr.session_stopping.connect(func(): if state == "play": pause())
		# silent whenever the headset is off or another app is in front
		xr.session_focussed.connect(func(): _hush = false; Sfx.master(0.0 if perf else volume); _behind = 9.0)
		xr.pose_recentered.connect(func(): _behind = 9.0)
		xr.session_visible.connect(func(): _hush = true; Sfx.master(0.0))
		_hush = true
	else: Engine.physics_ticks_per_second = 120
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: # handhelds and thin laptops
		quality = 0
		big_text = true
	_load()
	for x in args: if x.begins_with("q="): quality = int(x.substr(2))
	for x in args: if x.begins_with("edges="): edges = clampi(int(x.substr(6)), 0, 2)
	for x in args: if x.begins_with("hud="): hud_style = clampi(int(x.substr(4)), 0, 1)
	Sfx.master(0.0 if _hush or perf else volume)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.82
	env.glow_hdr_scale = 1.4
	env.glow_intensity = 0.28
	env.glow_bloom = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sim = FireSim.new()
	add_child(sim)
	Looks.setup(sim)
	world = Node3D.new()
	add_child(world)
	sfx = Sfx.new()
	add_child(sfx)
	var sky := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 150
	sm.height = 300
	sky.mesh = sm
	sky.material_override = Looks.make("sky")
	world.add_child(sky)
	player = Player.new()
	add_child(player)
	player.setup(self, vr)
	player.fade = 1.0
	player.message.connect(func(t, s): say(t, s, false))
	player.died.connect(_down)
	panel = Panel3.new()
	add_child(panel)
	panel.g = self
	panel.setup(vr, player.aim)
	panel.picked.connect(_picked)
	_make_hud()
	if not vr: _apply_options()
	_boot()


func _boot() -> void:
	await get_tree().process_frame
	# the first call burns behind the menu
	mission = Missions.all()[1]
	await build(mission)
	_to_menu()
	if perf: _perf_run()


# ------------------------------------------------------------------ display

func _make_hud() -> void:
	gauges = Gauges.new()
	gauges.g = self
	gauges.size = Vector2(340, 396)
	if vr:
		wrist_view = SubViewport.new()
		wrist_view.size = Vector2i(340, 396)
		wrist_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(wrist_view)
		wrist_view.add_child(gauges)
		var q := QuadMesh.new()
		q.size = Vector2(0.121, 0.11)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = wrist_view.get_texture()
		mi.material_override = m
		mi.layers = 2
		player.hand[0].add_child(mi)
		# back of the left forearm, facing up and towards the wearer
		mi.transform = Transform3D(Basis.from_euler(Vector3(-0.95, 0.25, 0)), Vector3(-0.015, 0.045, 0.16))
		cap3 = _label3(0.00105, 34)
		prompt3 = _label3(0.0010, 32)
		prompt3.modulate = Color(0.9, 0.94, 0.3)
	else:
		hud = CanvasLayer.new()
		add_child(hud)
		cam = Bodycam.new()
		cam.g = self
		hud.add_child(cam)
		hud.add_child(gauges)
		gauges.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		gauges.offset_left = 26
		gauges.offset_right = 366
		gauges.offset_top = -422
		gauges.offset_bottom = -26
		# radio traffic gets a set behind it, so a message reads as a message
		var traffic := Control.new()
		traffic.set_anchors_preset(Control.PRESET_FULL_RECT)
		traffic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		traffic.draw.connect(_draw_traffic.bind(traffic))
		hud.add_child(traffic)
		_traffic = traffic
		cap_label = _label2(30, 0.07)
		cap_label.add_theme_constant_override("outline_size", 4)
		prompt_label = _label2(26, 0.62)
		prompt_label.add_theme_color_override("font_color", Color(0.9, 0.94, 0.3))
		cross = Control.new()
		cross.set_anchors_preset(Control.PRESET_CENTER)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.draw.connect(func(): cross.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 0.55)))
		hud.add_child(cross)
		dial = Dial.new()
		dial.g = self
		hud.add_child(dial)
		_mask = Mask.new()
		_mask.g = self
		hud.add_child(_mask)
		var orders := Control.new()
		orders.set_anchors_preset(Control.PRESET_FULL_RECT)
		orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
		orders.draw.connect(_draw_orders.bind(orders))
		hud.add_child(orders)
		_orders = orders
		hud.visible = false
		var top := CanvasLayer.new()
		top.layer = 9
		add_child(top)
		_fps = Label.new()
		_fps.position = Vector2(14, 8)
		_fps.add_theme_font_size_override("font_size", 22)
		_fps.add_theme_constant_override("outline_size", 6)
		_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		top.add_child(_fps)


## PC picture and text settings.
func _apply_options() -> void:
	RenderingServer.global_shader_parameter_set("smoke_steps", [7.0, 12.0, 36.0][quality])
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.75, 1.0, 1.0][quality]
	vp.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	RenderingServer.global_shader_parameter_set("fx_level", float(quality))
	env.glow_enabled = quality > 0 # light bleeding off flames, lamps and beacons
	if fx: fx.detail(quality)
	if player and player.edge:
		player.edge.visible = edges > 0
		player.edge_mat.set_shader_parameter("strength", [0.0, 0.5, 1.0][edges])
	if not auto:
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != full: DisplayServer.window_set_mode(want)
	if hud:
		# the cluster swaps corners, and everything that sat clear of it follows
		gauges.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if hud_right else Control.PRESET_BOTTOM_LEFT)
		gauges.offset_left = -366 if hud_right else 26
		gauges.offset_right = -26 if hud_right else 366
		gauges.offset_top = -422
		gauges.offset_bottom = -26
		gauges.pivot_offset = Vector2(gauges.size.x if hud_right else 0.0, gauges.size.y)
		if _mask: _mask.right = not hud_right
		cam.visible = hud_style == 0
		cam.right = hud_right
		cam.big = big_text
		gauges.visible = hud_style == 1
	gauges.scale = Vector2.ONE * (1.3 if big_text else 1.0)
	cap_label.add_theme_font_size_override("font_size", 38 if big_text else 30)
	prompt_label.add_theme_font_size_override("font_size", 34 if big_text else 26)
	_fps.visible = show_fps


func _options() -> void:
	_save()
	_apply_options()
	panel.options(quality, full, big_text, look, show_fps, relaxed, hud_right, edges, hud_style)


## Name of a control, for whichever device was used last.
func key(keyboard: String, gamepad: String) -> String:
	return gamepad if pad else keyboard


func _label3(px: float, fs: int) -> Label3D:
	var l := Label3D.new()
	l.pixel_size = px
	l.font_size = fs
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.no_depth_test = true
	l.render_priority = 105
	l.outline_render_priority = 104
	l.width = 900
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.layers = 2
	l.shaded = false
	l.top_level = true
	add_child(l)
	return l


func _label2(fs: int, y: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.anchor_left = 0.22
	l.anchor_right = 0.78
	l.anchor_top = y
	l.anchor_bottom = y
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(l)
	return l


## A warning that can't wait: drops chatter and speaks now.
func urgent(t: String, secs := 4.5) -> void:
	heard.append(t)
	_radio.clear()
	_show_cap(t)
	_cap_t = secs
	sfx.play_radio("radio_on", -13.0)


## Radio traffic (queued) or a quick note (shown at once).
func say(t: String, secs := 4.5, radio := true) -> void:
	t = t.left(1).to_upper() + t.substr(1)
	heard.append(t)
	if heard.size() > 60: heard.pop_front()
	if radio: _radio.append([t, secs])
	else:
		_show_cap(t)
		_cap_t = secs


## The answer to something you just asked for: it goes to the front of the
## traffic, ahead of anything the officer was going to tell you anyway.
func answer(t: String, secs := 3.5) -> void:
	t = t.left(1).to_upper() + t.substr(1)
	heard.append(t)
	if heard.size() > 60: heard.pop_front()
	_radio.push_front([t, secs])
	_cap_t = minf(_cap_t, 0.6)


func once(key: String, t: String, secs := 4.5, now := false) -> bool:
	if _said.has(key): return false
	_said[key] = true
	if now: urgent(t, secs)
	else: say(t, secs)
	return true


func _show_cap(t: String) -> void:
	if vr: cap3.text = t
	else: cap_label.text = t


func _captions(dt: float) -> void:
	if _toast and _toast.visible:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
		if _toast_t <= 0.0: _toast.visible = false
	if _traffic: _traffic.queue_redraw()
	_cap_t -= dt
	if _cap_t <= 0.0:
		if _radio.size() > 0 and state == "play":
			var r: Array = _radio.pop_front()
			_show_cap(r[0])
			_cap_t = r[1]
		else: _show_cap("")
	var pr: String = player.prompt if state == "play" else ""
	if vr:
		prompt3.text = pr
		var hd := player.head.global_transform
		var f := -hd.basis.z
		f.y = clampf(f.y, -0.5, 0.35)
		var want := hd.origin + f.normalized() * 1.35 + Vector3(0, -0.34, 0)
		_cap_pos = want if _cap_pos.distance_to(want) > 2.5 else _cap_pos.lerp(want, minf(1.0, dt * 5.0))
		var bs := Basis.looking_at(_cap_pos - hd.origin, Vector3.UP)
		cap3.global_transform = Transform3D(bs, _cap_pos)
		prompt3.global_transform = Transform3D(bs, _cap_pos + Vector3(0, 0.13, 0))
	else: prompt_label.text = pr


## What this call is, in two or three words.
func goal_word() -> String:
	if mission.has("task"): return mission.task
	match goal:
		"fire": return "SAVE THE HOUSE"
		"rescue": return "GET THEM OUT"
		_: return "PEOPLE AND HOUSE"


## Does the station own this yet?
func owns(id: String) -> bool:
	return id in dept.owned


## Put the station's kit on the engine and on your back.
func _issue() -> void:
	kit = Dept.stats(dept)
	Stream.fit(kit.big_line > 0.0, kit.flow)
	tank_size = kit.tank
	pump_max = kit.pump
	player.bottle = kit.air
	player.has_tic = kit.tic > 0.0
	player.fit_tic(kit.tic > 1.5)
	if not player.has_tic and player.tool == "tic": player.tool = "nozzle"
	foam_cap = kit.foam
	foam_rich = kit.foam_rich
	foam_left = foam_cap
	foam_on = false
	player.kick = kit.kick
	player.kit_burn = kit.burn
	player.kit_leak = kit.leak
	player.carry_k = minf(kit.carry, 0.95)
	player.lamp_k = kit.lamp
	hose.max_len = kit.hose
	Victim.care = kit.medic
	Victim.revive = kit.revive
	rit_left = int(kit.rit)
	for d: Door in house.doors: d.hits = minf(d.hits, kit.door)
	_drone = 6.0
	_drone_said = ""
	player.air_l = player.bottle
	player.air = 1.0
	player.kit_heat = kit.heat
	player.kit_work = kit.work


func fire_word() -> String:
	if sim.burn_cells > 260: return "fully involved"
	if sim.burn_cells > 40: return "working"
	if sim.burn_cells > 2: return "contained"
	return "smouldering" if sim.hot_cells > 40 else "out"


# ------------------------------------------------------------------ building a call

func build(m: Dictionary) -> void:
	state = "boot"
	sim.running = false
	player.active = false
	player.carrying = null
	for v in victims: if is_instance_valid(v): v.free()
	victims.clear()
	tanks.clear()
	if level: level.free()
	level = Node3D.new()
	world.add_child(level)
	await get_tree().process_frame
	sim.sky = Color(0.03, 0.038, 0.06) if not m.rain else Color(0.022, 0.027, 0.04)
	RenderingServer.global_shader_parameter_set("sky_light", Vector3(sim.sky.r, sim.sky.g, sim.sky.b))
	sim.wind = Vector2(randf_range(-0.7, 0.7), randf_range(-0.3, 0.5))
	house = House.new()
	house.sim = sim
	house.sfx = sfx
	level.add_child(house)
	var pl: Dictionary = House.plans()[m.plan]
	var deep: float = int(pl.get("below", 0)) * float(pl.get("fh", House.FH))
	sim.resize(m.get("grid", pl.get("grid", FireSim.BASE_N)), m.get("grid_at", pl.get("grid_at", FireSim.ORIGIN)))
	sim.set_dig(deep)
	RenderingServer.global_shader_parameter_set("sim_o", sim.org)
	RenderingServer.global_shader_parameter_set("sim_s", FireSim.SIZE)
	house.clutter = Missions.clutter_override if Missions.clutter_override >= 0.0 else float(m.get("clutter", 0.0))
	house.spills = m.get("spill", [])
	house.cars = m.get("cars", [])
	house.door_life = float(m.get("doors", 1.0))
	house.build(m.plan, m.seed)
	house.set_power(true)
	await get_tree().process_frame
	street = Street.new()
	level.add_child(street)
	var pit := Rect2()
	if house.below > 0: pit = Rect2(house.origin.x, house.origin.z, house.size.x, house.size.y).grow(0.05)
	street.home = house
	street.build(m.wet, m.seed + 1, house.size * 0.5, pit)
	fx = Fx.new()
	level.add_child(fx)
	fx.setup(sim)
	if not vr: fx.detail(quality)
	hose = HoseLine.new()
	hose.world = get_world_3d()
	level.add_child(hose)
	hose.setup(Vector3(street.pump_pos.x + 0.35, 0.55, street.pump_pos.z + 0.1))
	player.hose = hose
	pump_bar = 7.0
	# One navigation mesh per storey, each on its own layer. A single mesh for the whole
	# house puts the hall and the landing on top of each other, and every route query then
	# snaps to whichever is nearer in a straight line, which is often the wrong floor.
	var t0 := Time.get_ticks_msec()
	var src := NavigationMeshSourceGeometryData3D.new()
	var probe := NavigationMesh.new()
	probe.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	probe.geometry_collision_mask = 1
	for d in house.doors: d.body.collision_layer &= ~1 # doorways are ways through: the crew opens the door itself
	NavigationServer3D.parse_source_geometry_data(probe, src, level)
	for d in house.doors: d.body.collision_layer |= 1
	var polys := 0
	for s in range(-house.below, house.floors):
		var nm := NavigationMesh.new()
		nm.agent_height = 1.52 # a whole number of cell_height voxels, or the bake warns
		nm.agent_radius = 0.2
		nm.agent_max_climb = 0.32
		nm.agent_max_slope = 50.0
		nm.cell_size = 0.1    # two cells of erosion: a 0.9 m doorway keeps half a metre of mesh
		nm.cell_height = 0.08
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.filter_baking_aabb = AABB(Vector3(-40.0, s * house.fh - 0.45, -40.0), Vector3(80.0, house.fh - 0.05, 80.0))
		NavigationServer3D.bake_from_source_geometry_data(nm, src)
		var nav := NavigationRegion3D.new()
		nav.navigation_layers = 1 << (s + house.below)
		nav.navigation_mesh = nm
		level.add_child(nav)
		polys += nm.get_polygon_count()
		if auto: print("  storey %d band %.2f..%.2f polys %d" % [s, nm.filter_baking_aabb.position.y, nm.filter_baking_aabb.end.y, nm.get_polygon_count()])
	if auto: print("NAV baked in %d ms, %d storeys, %d polys" % [Time.get_ticks_msec() - t0, house.floors + house.below, polys])
	monitor = null
	if kit.gun > 0.0:
		monitor = Monitor.new()
		level.add_child(monitor)
		monitor.global_transform = street.truck_xf * Transform3D(Basis(), Vector3(1.15, 2.13, 0))
		monitor.setup(self, kit.gun > 1.5)
		monitor.lpm *= kit.gun_flow
	ladder = null
	aerial = null
	if kit.ladder > 1.5:
		aerial = Ladder.new()
		level.add_child(aerial)
		aerial.bed_on(self, street.truck_xf * Transform3D(Basis(), Vector3(-3.45, 2.42, 0)))
	crew = Crew.new()
	level.add_child(crew)
	crew.setup(self, street.pump_pos + Vector3(0.4, -1.05, 1.4))
	if kit.crew > 1.5:
		crew2 = Crew.new()
		level.add_child(crew2)
		crew2.setup(self, street.pump_pos + Vector3(1.5, -1.05, 1.9))
		crew2.radio.connect(func(t): say(t, 3.2))
		crew2.mate = true
		crew2.other = crew
		crew.other = crew2
	else:
		crew2 = null
		crew.other = null
	crew.radio.connect(func(t): say(t, 3.2))
	foam_cap = kit.foam
	crew.build_menu()
	if crew2: crew2.menu = crew.menu
	if m.rain: _make_rain()
	if m.locked:
		for d in house.doors:
			if d.kind == "exterior": d.locked = true
	for i in m.open:
		var d: Door = house.doors[i]
		d.open = 1.0
		d.target = 1.0
		d._apply(true)
	if m.has("sealed"):
		var idx := -1
		for i in house.rooms.size(): if house.rooms[i].name == m.sealed: idx = i
		for w in house.windows: if house.room_at(w.inside_point()) == idx: w.limit = 1e9
	for t in m.get("tanks", []):
		var k := PropaneTank.new()
		level.add_child(k)
		k.oxygen = t.size() > 2 and str(t[2]) == "oxygen"
		k.setup(sim, sfx, house.origin + Vector3(t[0], 0.03, t[1]))
		k.burst.connect(_burst)
		tanks.append(k)
	Victim.indoors = Rect2(house.origin.x, house.origin.z, house.size.x, house.size.y).grow(0.1)
	wrecks.clear()
	for i in house.car_xf.size():
		var c: Dictionary = m.cars[i]
		if not (c.get("hot", false) or c.get("ev", false)): continue
		var w := Wreck.new()
		level.add_child(w)
		w.setup(sim, sfx, house.car_xf[i], bool(c.get("ev", false)))
		w.bang.connect(_wreck_bang)
		wrecks.append(w)
	for p in m.people:
		var v := Victim.new()
		level.add_child(v)
		# "@" is out of doors: the two numbers are then a place on the plan, not a share of a room
		var at: Vector3 = house.origin + Vector3(p[2], 0.03, p[3]) if p[1] == "@" else house.room_point(p[1], p[2], p[3], 0.02)
		if p.size() > 6: at.y += float(p[6])     # in a bed, not on the floor
		v.setup(sim, sfx, at, p[4], p[5], m.seed + victims.size() * 7 + 2, p[0])
		v.label = p[0]
		v.room = "road" if p[1] == "@" else p[1]
		v.state_changed.connect(_victim_changed)
		victims.append(v)
	clock = 0.0
	_issue()
	water_left = tank_size
	hydrant_on = false
	fan_on = false
	gas_on = m.get("gas", false)
	saved = 0
	lost = 0
	_out = 0.0
	_peak = 0
	_burnt = 0
	_used = 0.0
	_said.clear()
	_radio.clear()
	_flame_prev = 0.0
	player.spawn(Vector3(1.7, 0.05, 12.2), 0.12)
	await get_tree().process_frame
	# let the fire grow before anyone arrives
	sim.growth = 1.0
	sim.load = float(m.get("load", 1.0))
	var seats: Array = [house.origin + Vector3(m.fire[0], m.fire[1], m.fire[2])]
	for f in m.get("fires", []): seats.append(house.origin + Vector3(f[0], f[1], f[2]))
	var steps := int((Missions.burn_override if Missions.burn_override >= 0.0 else float(m.burn)) * 24)
	var done := 0
	var per := 5
	var vented := false
	house.hold_ceiling = true
	while done < steps:
		if done < 96:
			for at in seats: sim.deposit(at, per * FireSim.DT, 0.8, 0.0, 0.0, 300.0)
		if gas_on: _feed(per * FireSim.DT)
		if m.has("vented") and not vented and done >= int(steps * float(m.get("vent_at", 0.25))):
			# it came through the ceiling long before anyone rang: the roof has had time to burn
			vented = true
			var pts: Array = []
			for f in m.vented: pts.append(house.origin + Vector3(f[0], 0, f[1]))
			house.open_roof(pts, float(m.get("vent_radius", 2.2)))
		sim.advance(per)
		done += per
		await get_tree().process_frame
	sim.growth = m.growth
	house.hold_ceiling = false
	_peak = sim.hot_cells


func _make_rain() -> void:
	rain = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 900
	for i in 900:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), 1))
	rain.multimesh = mm
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/rain.gdshader")
	mt.set_shader_parameter("box", Vector4(house.origin.x - 0.4, house.origin.z - 0.4, house.origin.x + house.size.x + 0.4, house.origin.z + house.size.y + 0.4))
	mt.set_shader_parameter("roof_y", house.floors * house.fh + 0.8)
	rain.material_override = mt
	rain.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	rain.layers = 2
	level.add_child(rain)


func _feed(secs: float) -> void:
	var p: Vector3 = house.origin + Vector3(mission.fire[0], 0.95, mission.fire[2])
	sim.deposit(p, secs, 0.7, 0.0, 0.0, 420.0, 0.16)


# ------------------------------------------------------------------ flow

func _picked(id: String) -> void:
	sfx.play_ui("click", -8.0)
	if id.begins_with("buy_"):
		_buy(id.substr(4))
		return
	if id.begins_with("m") and id.substr(1).is_valid_int():
		var want: Dictionary = Missions.all()[int(id.substr(1))]
		if not Dept.missing(dept, want).is_empty() and not auto:
			sfx.play_ui("tick", -10.0)   # dispatch will not send you; the pane says why
			return
		start(int(id.substr(1)))
	match id:
		"menu":
			if state in ["paused", "done"]: _drop_level()
			_to_menu()
		"help":
			_help_from = state
			panel.help(quick, pad)
		"back":
			if _help_from == "paused": panel.pause(volume, _pause_info())
			else: _to_menu()
		"turn":
			smooth_turn = not smooth_turn
			_access()
		"quick":
			quick = not quick
			_access()
		"qhand":
			quick_hand = 1 - quick_hand
			if quick and state == "paused": player.quick_swap(1 - quick_hand)
			_access()
		"access":
			_help_from = state
			_access()
		"dept":
			_help_from = state
			panel.station(dept, "$" + _dollars(int(dept.money)))
		"opts":
			_help_from = state
			_options()
		"o_quality":
			quality = (quality + 1) % 3
			_options()
		"o_edges":
			edges = (edges + 1) % 3
			_options()
		"o_full":
			full = not full
			_options()
		"o_text":
			big_text = not big_text
			_options()
		"o_side":
			hud_right = not hud_right
			_options()
		"o_hud":
			hud_style = 1 - hud_style
			_options()
		"o_look":
			look = {0.7: 1.0, 1.0: 1.4}.get(look, 0.7)
			_options()
		"o_fps":
			show_fps = not show_fps
			_options()
		"o_real":
			relaxed = not relaxed
			_options()
		"vol":
			volume = fmod(volume + 0.25, 1.25)
			Sfx.master(volume)
			_save()
			if state == "paused": panel.pause(volume, _pause_info())
			else: panel.menu(Missions.all(), best, volume)
		"quit": leave()
		"go": _go()
		"resume": _resume()
		"end": finish("command")
		"again": _start(mission)
		"next":
			var all := Missions.all()
			var i := 0
			for k in all.size(): if all[k].id == mission.id: i = k
			start(mini(i + 1, all.size() - 1))


func _access() -> void:
	_save()
	panel.access(quick, quick_hand, smooth_turn)


func start(i: int) -> void:
	var m: Dictionary = Missions.all()[i]
	await _start(Missions.roll() if m.get("random", false) else m)


func _start(m: Dictionary) -> void:
	mission = m
	Figure.gear = Dept.era_of(dept)       # the crew turn out in what the department can afford
	goal = m.get("goal", "both")
	kit = Dept.stats(dept)
	limit = float(m.get("limit", 0.0))
	if limit > 0.0: limit += kit.clock      # a company that is on the road sooner has longer at the fire
	collapse = 0.0
	collapse_secs = float(m.get("collapse_secs", 30.0)) + kit.warn
	involved = 0.0
	_clear_t = 0.0
	heard.clear()
	state = "brief"
	panel.brief(m, false)
	await _fade(1.0, 0.35)
	if vr: panel.place(player.head)
	await build(m)
	state = "brief"
	if vr: panel.place(player.head)
	panel.brief(m, true)


func _go() -> void:
	panel.hide_panel()
	player.spawn(Vector3(1.7, 0.05, 12.2), 0.12)
	state = "play"
	player.active = true
	sim.running = true
	_mouse(true)
	if hud: hud.visible = true
	if wrist_view: wrist_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	say("Engine Four on scene. You have the attack line.", 4.0)
	if victims.size() > 0: say(("%s down in the road. Get them clear first." if mission.get("outdoors", false) else "%s still inside. Search and rescue comes first.") % ("One person" if victims.size() == 1 else "%s people" % ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"][victims.size()]), 4.5)
	_fade(0.0, 1.2)


func _to_menu() -> void:
	state = "menu"
	sim.running = false
	player.active = false
	_mouse(false)
	if hud: hud.visible = false
	sfx.silence()
	panel.menu(Missions.all(), best, volume)
	if vr: panel.place(player.head, 1.75, -0.55)
	sim.running = true # the street scene stays alive behind the menu
	_fade(0.0, 0.8)


func _drop_level() -> void:
	player.active = false
	if player.carrying: player._lower()
	player.spawn(Vector3(1.7, 0.05, 12.2), 0.12)


## Where the call stands, for the pause screen.
func _pause_info() -> Dictionary:
	if mission.is_empty() or house == null: return {}
	var t := int(clock)
	var left := int(maxf(0.0, limit - clock))
	return {name = mission.name,
		job = {"fire": "Save the building", "rescue": "Get everyone out"}.get(goal, "Get them out, then put it out"),
		clock = ("%d:%02d left of %d:%02d" % [left / 60, left % 60, int(limit) / 60, int(limit) % 60]) if limit > 0.0 else "%d:%02d on scene" % [t / 60, t % 60],
		people = "%d of %d" % [saved, victims.size()] if victims.size() > 0 else "nobody reported inside",
		fire = fire_word(), involved = involved, heard = heard}


func pause() -> void:
	if state != "play": return
	state = "paused"
	sim.running = false
	player.active = false
	player.flow = 0.0
	fx.set_water(Vector3(0, -20, 0), Vector3.DOWN, 0.0, 0.0)
	sfx.silence()
	_mouse(false)
	if hud: hud.visible = false
	panel.pause(volume, _pause_info())
	if vr: panel.place(player.head, 1.7)


func _resume() -> void:
	panel.hide_panel()
	if hud: hud.visible = true
	state = "play"
	sim.running = true
	player.active = true
	_mouse(true)


func _mouse(cap: bool) -> void:
	if not vr and not auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if cap else (Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE)


func _fade(to: float, secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(player, "fade", to, secs)
	await tw.finished


func _down(why: String) -> void:
	if state != "play": return
	if player.carrying: player._lower()
	if rit_left > 0:
		# The crew whose only job is this come in and drag you out. You are
		# alive, on the street, hurt, and whoever you were carrying is where you fell.
		rit_left -= 1
		player.pulled_out(street.triage_pos + Vector3(1.6, 0.0, 1.2))
		player.fade = 1.0
		_fade(0.0, 2.2)
		sfx.play_radio("ack", -12.0)
		urgent("Mayday answered. They pulled you out. " + ("That was the last time they can." if rit_left == 0 else "They can do that once more."), 6.0)
		return
	finish("down", why)


func finish(how: String, why := "") -> void:
	if hold_open: return
	if not (state in ["play", "paused"]): return
	state = "done"
	player.active = false
	player.flow = 0.0
	fx.set_water(Vector3(0, -20, 0), Vector3.DOWN, 0.0, 0.0)
	sfx.silence()
	_mouse(false)
	if hud: hud.visible = false
	if wrist_view: wrist_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var n := victims.size()
	var ppl := 0.0
	for v in victims: if v.state == "safe": ppl += 0.75 + 0.25 * clampf(v.hp * 1.4, 0.0, 1.0)
	# what the call was worth depends on what the call was
	var w: Array = {"both": [50.0, 35.0, 15.0], "fire": [0.0, 70.0, 30.0], "rescue": [80.0, 0.0, 20.0]}.get(goal, [50.0, 35.0, 15.0])
	var a: float = w[0] * (ppl / n if n > 0 else 1.0)
	var keep := clampf(1.0 - sim.damage / 0.45, 0.0, 1.0)
	if keep > 0.0 and how != "lost": keep = minf(1.0, keep + kit.keep)   # what the covers and the salvage crew kept dry
	var b: float = w[1] * keep
	var pace0: float = limit if limit > 0.0 else float(mission.par)
	var quick_pace: float = clampf(2.0 - clock / maxf(pace0, 30.0), 0.0, 1.0)
	var c: float = w[2] * quick_pace
	if not (how in ["clear", "lost"]): c = 0.0
	if how == "down": b *= 0.4
	if how == "lost": b = 0.0
	var total := a + b + c
	var ok := false
	match goal:
		"fire": ok = how == "clear"
		"rescue": ok = how in ["clear", "lost"] and saved == n
		_: ok = how == "clear" and saved == n
	var text := ""
	match how:
		"down": text = why + " The rapid intervention team pulled you out."
		"command": text = "You handed command to the second engine."
		"lost": text = "The building came down. " + ("Everyone was out." if saved == n and n > 0 else ("Nobody was inside." if n == 0 else "Not everyone was."))
		"time": text = "Command called it. The second engine took over the fire. " + ("Everyone was out by then." if saved == n and n > 0 else "")
		_:
			if goal == "rescue": text = "Everyone is accounted for. " + ("All of them out and breathing." if saved == n else "Not all of them made it.")
			else: text = "Fire's out. " + ("Everyone is out and breathing." if saved == n and n > 0 else ("The building was clear." if n == 0 else "Not everyone made it."))
	var got := Dept.reward(goal, (ppl / n if n > 0 else 1.0), keep, n, how, quick_pace, float(mission.get("tier", 1.0)))
	got.pay = int(round((float(got.pay) * kit.pay + kit.pay_flat) / 10.0) * 10)
	got.xp = int(round(float(got.xp) * kit.xp))
	var was_rank := Dept.rank_of(int(dept.xp))
	dept.money = int(dept.money) + int(got.pay)
	dept.xp = int(dept.xp) + int(got.xp)
	dept.earned = int(dept.earned) + int(got.pay)
	dept.shifts = int(dept.shifts) + 1
	var rose := Dept.rank_of(int(dept.xp)) > was_rank
	if total > float(best.get(mission.id, 0)): best[mission.id] = total
	_save()
	sfx.play_ui("good" if ok else "bad", -7.0)
	await _fade(0.75, 0.8)
	var rows := []
	if n > 0: rows.append(["People", "%d of %d rescued" % [saved, n], "+%d" % int(a)])
	rows.append(["Property", "lost" if how == "lost" else "%d%% saved" % int(keep * 100), "+%d" % int(b)])
	rows.append(["Time", "%d:%02d" % [int(clock) / 60, int(clock) % 60], "+%d" % int(c)])
	rows.append(["Water used", "%d litres" % int(_used), ""])
	rows.append(["Doors and glass", "%d broken" % _broken(), ""])
	rows.append(["Station budget", "$%s" % _dollars(int(dept.money)), "+$%s" % _dollars(int(got.pay))])
	rows.append(["Experience", "%s%s" % [Dept.rank_name(int(dept.xp)), "  - promoted" if rose else ""], "+%d" % int(got.xp)])
	_last_head = "CALL COMPLETE" if ok else ("FIREFIGHTER DOWN" if how == "down" else ("BUILDING LOST" if how == "lost" else "CALL CLOSED"))
	panel.results({head = "CALL COMPLETE" if ok else ("FIREFIGHTER DOWN" if how == "down" else ("BUILDING LOST" if how == "lost" else "CALL CLOSED")), ok = ok, title = mission.name, score = total, text = text,
		rows = rows,
		buttons = [["Run it again", "again", not ok], ["Next call", "next", ok], ["Station", "menu", false]]})
	if vr: panel.place(player.head)


var _used := 0.0
var _last_head := ""
var _clear_t := 0.0


## How far gone the building is, and the thirty seconds you get once it is lost.
func _structure(step: float) -> void:
	var at: float = float(mission.get("collapse_at", 0.55))
	involved = 0.0 if mission.get("no_collapse", false) else clampf(sim.damage / maxf(at, 0.05), 0.0, 1.0)
	if collapse > 0.0:
		collapse -= step
		if collapse <= 6.0: once("c6", "Get out. Now.", 2.0, true)
		if collapse <= 0.0:
			for v in victims:
				if v.state in ["down", "carried"] and not player.carrying == v: v.hp = 0.0
			sfx.play_at("collapse", house.origin + Vector3(house.size.x * 0.5, 1.5, house.size.y * 0.5), 4.0)
			sfx.deafen(1.0)
			if player.inside: finish("down", "The building came down on top of you.")
			else: finish("lost")
		return
	if involved >= 1.0 and sim.burn_cells > 110:
		collapse = collapse_secs
		sfx.play_at("evac", street.truck_xf.origin + Vector3(0, 2.4, 0), 3.0)
		say("Command to all crews: the building is fully involved. Evacuation tones. You have %d seconds." % int(collapse_secs), 7.0)
	elif involved > 0.72:
		once("losing", "We're losing this building. Think about what you still have to get out.", 5.0)

## 12400 reads as 12,400.
func _dollars(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out


## Spend the budget. Nothing here is refundable, and nothing here is cosmetic.
func _buy(what: String) -> void:
	for u in Dept.kit():
		if u.id != what: continue
		if u.id in dept.owned or int(dept.money) < int(u.cost) or Dept.rank_of(int(dept.xp)) < int(u.rank): return
		if int(u.era) > Dept.era_of(dept): return
		dept.money = int(dept.money) - int(u.cost)
		dept.owned.append(u.id)
		sfx.play_ui("good", -7.0)
		_save()
		panel.station(dept, "$" + _dollars(int(dept.money)))
		return


func _broken() -> int:
	var n := 0
	for d in house.doors: if d.broken: n += 1
	for w in house.windows: if w.broken: n += 1
	return n


func _load() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		best = d.get("best", {})
		var kept = d.get("dept", null)
		if kept is Dictionary:
			dept = Dept.fresh()
			dept.v = 1    # a save from before the eras says so by saying nothing
			for k in dept.keys(): if kept.has(k): dept[k] = kept[k]
			dept.owned = Array(dept.owned)
			dept = Dept.migrate(dept)
		smooth_turn = d.get("smooth", false)
		quick = d.get("quick", false)
		quality = clampi(int(d.get("quality", quality)), 0, 2)
		edges = clampi(int(d.get("edges", edges)), 0, 2)
		full = d.get("full", true)
		big_text = d.get("big_text", big_text)
		hud_right = d.get("hud_right", hud_right)
		hud_style = clampi(int(d.get("hud_style", hud_style)), 0, 1)
		relaxed = d.get("relaxed", false)
		show_fps = d.get("fps", false)
		look = clampf(float(d.get("look", 1.0)), 0.7, 1.4)
		quick_hand = clampi(int(d.get("quick_hand", 1)), 0, 1)
		volume = clampf(float(d.get("volume", 0.5)), 0.0, 1.0)


func _save() -> void:
	if auto: return
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({best = best, dept = dept, smooth = smooth_turn, volume = volume, quick = quick, quick_hand = quick_hand, quality = quality, edges = edges, full = full, big_text = big_text, hud_right = hud_right, hud_style = hud_style, fps = show_fps, look = look, relaxed = relaxed}))


# ------------------------------------------------------------------ events

func on_rescued(v: Victim) -> void:
	if v.hp > 0.0:
		saved += 1
		sfx.play_radio("ack", -15.0)
		var left := _inside()
		if v.revived:
			lost = maxi(0, lost - 1)
			say("Medics have %s. They have a pulse back." % v.label, 4.5)
		else: say(("Medics have %s." % v.label) + (" %d still %s." % [left, "down" if mission.get("outdoors", false) else "inside"] if left > 0 else " That's everyone. Now put this fire out."), 4.5)
	else: say("Medics have %s. We were too late." % v.label, 4.5)


func _inside() -> int:
	var n := 0
	for v in victims: if v.state in ["down", "carried"] and v.hp > 0.0: n += 1
	return n


func _victim_changed(v: Victim) -> void:
	if v.hp <= 0.0 and not _said.has(v):
		_said[v] = true
		lost += 1
		if v.state != "dead_safe": say("We've lost contact with someone inside.", 4.0)


func _wreck_bang(p: Vector3, what: String) -> void:
	var d: float = player.global_position.distance_to(p)
	match what:
		"tyre":
			if d < 2.2: player.blast(p, 0.16)
			once("tyre", "That was a tyre. Stay off the wheels and the ends of a burning car: tyres, struts and bumpers all let go.", 5.0)
		"strut":
			if d < 2.6 and absf((player.global_position - p).normalized().dot(Vector3(0, 0, 1))) > 0.0: player.blast(p, 0.1)
			once("strut", "Struts are going. Work it from the corners, never square on to the bonnet or the boot.", 5.0)
		"battery":
			urgent("The battery has gone. Electric vehicle, thermal runaway: it will keep coming back. Water on the underside and keep it there.", 6.0)
		"cold":
			say("Battery is cold. No more cells going off.", 4.0)


## An electric car's battery that has not been cooled right through: the fire is not out while one is.
func battery_live() -> bool:
	for w: Wreck in wrecks: if w.live(): return true
	return false


func _burst(p: Vector3) -> void:
	player.blast(p, 1.0)
	urgent("Cylinder's gone! Report your condition.", 3.5)
	if mission.get("plan", "") == "hospital": once("o2", "That was oxygen. Everything near it will burn harder now. Cool the rest of that store.", 5.0)
	for w in house.windows: if not w.broken and w.centre().distance_to(p) < 6.0: w.shatter()
	for d in house.doors: if d.kind != "garage" and d.global_position.distance_to(p) < 4.0 and d.open < 0.1:
		d.locked = false
		d.broken = true
		d.target = 1.0


## Is this water going out as foam? Draws the concentrate down if so.
func foaming(litres: float) -> bool:
	if not foam_on or foam_left <= 0.0: return false
	foam_left = maxf(0.0, foam_left - litres)
	if foam_left <= 0.0:
		foam_on = false
		say("Foam's gone. You are back on plain water.", 3.5)
	return true


## "Foam" on the radio: the pump operator opens or shuts the proportioner.
func foam_order() -> void:
	if foam_cap <= 0.0: return
	if foam_left <= 0.0:
		answer("Concentrate tank is dry. Water is all I have for you.", 3.5)
		return
	foam_on = not foam_on
	answer(("Foam on. %d litres of it." % int(foam_left)) if foam_on else "Foam off. Plain water.", 3.2)
	sfx.play_at("valve", street.pump_pos, 0.0)


## "Deck gun" on the radio. The operator lays it on what you are looking at.
## He will not open it into a dry tank, and he tells you if he cannot reach.
## The ladders that are up and fit to climb.
func ladders() -> Array:
	var out := []
	for l: Ladder in [ladder, aerial]:
		if l != null and is_instance_valid(l) and l.footed: out.append(l)
	return out


## The window you are looking at, glass in or out, near or far.
func aimed_window() -> HouseWindow:
	var h: Vector3 = player.head.global_position
	var f: Vector3 = -player.head.global_basis.z
	var best: HouseWindow = null
	var bd := 0.05
	for w: HouseWindow in house.windows:
		var d: Vector3 = w.centre() - h
		if d.length() > 45.0: continue
		var off := 1.0 - d.normalized().dot(f)
		if off < bd:
			bd = off
			best = w
	return best


## "Ladder to that window": the aerial if it can get there, else the ladder off the side of the engine.
func ladder_order() -> void:
	var w := aimed_window()
	if w == null:
		answer("Say again which window. Look straight at it and call it.", 3.5)
		return
	var why := ""
	if aerial != null:
		var pa := Ladder.plan(self, w, aerial.foot)
		if pa.ok:
			if player.ladder == aerial:
				answer("Not while you are on it.", 2.5)
				return
			if aerial.window == w and (aerial.footed or aerial.busy):
				answer("Aerial is already on that one.", 2.5)
				return
			say("Pump, aerial to that window.", 2.5)
			answer("Aerial coming round. Stand clear of the turntable.", 3.5)
			aerial.send(w, pa)
			sfx.play_at("valve", aerial.foot, -6.0)
			return
		why = pa.why
	var pg := Ladder.plan(self, w)
	if not pg.ok:
		answer(why if why != "" and "too high" in str(pg.why) else pg.why, 4.5)
		return
	if ladder != null and is_instance_valid(ladder):
		if player.ladder == ladder:
			answer("Not while you are on it.", 2.5)
			return
		if ladder.window == w:
			answer("Ladder is already on that one.", 2.5)
			return
	# whoever has their hands free takes it: the second firefighter for choice
	var who: Crew = null
	for c: Crew in [crew2, crew]:
		if c != null and c.carrying == null and c.job not in ["out", "back", "fetch"]:
			who = c
			break
	if who == null:
		answer("Nobody free to throw a ladder. Wait one.", 3.0)
		return
	var old: Ladder = ladder if ladder != null and is_instance_valid(ladder) else null
	var l := Ladder.new()
	level.add_child(l)
	l.pitch_to(self, w, pg)
	ladder = l
	who.take_ladder(l, old)
	say("Ladder to that window.", 2.5)
	answer("Ladder coming. %d metres, to the %s." % [int(round(l.foot.distance_to(l.tip))), _side_name(w)], 3.5)


func _side_name(w: HouseWindow) -> String:
	if w.axis == 2: return "front" if w.outward > 0.0 else "back"
	return "right-hand side" if w.outward > 0.0 else "left-hand side"


func ladder_ready(l: Ladder) -> void:
	sfx.play_at("click", l.foot + Vector3.UP, 0.0)
	var glass := "" if l.open() else " The glass is still in: take it with the axe from the top."
	if l.aerial: answer("Aerial is on the window. Up the steps at the side of the engine." + glass, 5.0)
	else: answer("Ladder is up and footed." + glass, 4.5)


func gun_order(on: bool) -> void:
	if monitor == null: return
	if not on:
		if monitor.on: answer("Gun's shut down.", 2.5)
		else: answer("Gun is not flowing.", 2.5)
		monitor.shut()
		return
	if not hydrant_on and water_left < 900.0:
		answer("Not on what is left in the tank. Get me the hydrant and you can have the gun.", 4.5)
		return
	var head: Node3D = player.head
	var a: Vector3 = head.global_position
	var f: Vector3 = -head.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(a, a + f * 60.0, 1 | 4)
	q.exclude = [player.get_rid()]
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit.position if hit else a + f * 18.0
	var on_roof := false
	var rh := house.roof_hit(a, f, 60.0)
	if rh != Vector3.INF and (not hit or a.distance_to(rh) < a.distance_to(at)):
		at = rh
		on_roof = true
	elif hit and at.y > house.fh * house.floors - 0.4 and house.roof_y(at) != -INF:
		# Looking up from the street you catch the eaves, not the slope behind
		# them. He knows you mean the roof: a pace or so up it from the edge.
		var up := Vector3(f.x, 0, f.z).normalized() * 1.4
		at = Vector3(at.x + up.x, 0, at.z + up.z)
		at.y = maxf(house.roof_y(at), house.fh * house.floors)
		on_roof = true
	var ok := monitor.aim_at(at)
	if not ok:
		answer("I can't land it there from here. Give me something I can see from the street.", 4.5)
		return
	monitor.open(foam_on)
	var where := "the roof" if on_roof else ("the %s" % house.rooms[house.room_at(at)].name if house.room_at(at) >= 0 else "that")
	answer("Gun coming round onto %s. %s" % [where, "Stand clear of it." if not hydrant_on else "You have all the water you want."], 4.0)
	if not hydrant_on: once("gun_tank", "That gun is drinking the tank. A minute and a half and it is empty.", 4.0)
	if player.inside and house.room_at(at) >= 0: once("gun_in", "You are inside and so is that stream. It will push the fire about. Watch yourself.", 5.0, true)


## The drone's eye: which rooms are alight, and anybody it can see from above
## through a window. It reports when the picture changes, not on a timer.
func _drone_report(dt: float) -> void:
	if kit.drone <= 0.0 or state != "play": return
	_drone -= dt
	if _drone > 0.0: return
	_drone = 9.0
	var hot: Array = []
	for i in house.rooms.size():
		var r: Dictionary = house.rooms[i]
		var s: Dictionary = sim.sample(house.room_point(r.name, 0.5, 0.5, 1.2))
		if s.t > 260.0 or s.burn > 0.12: hot.append(str(r.name))
	var seen: Array = []
	for v in victims:
		if v.state != "down": continue
		for w in house.windows:
			if w.inside_point().distance_to(v.global_position) < 3.2 and house.room_at(w.inside_point()) == house.room_at(v.global_position):
				if not (v.room in seen): seen.append(v.room)
				break
	var text := ""
	if hot.size() > 0: text = "Fire showing in the %s." % " and the ".join(hot.slice(0, 3))
	if seen.size() > 0: text += (" " if text != "" else "") + "I can see somebody down in the %s." % " and the ".join(seen)
	if text == "" or text == _drone_said: return
	_drone_said = text
	say("Drone. " + text, 5.0)


func use_water(l: float) -> void:
	_used += l
	if hydrant_on: return
	water_left = maxf(0.0, water_left - l)
	if water_left < TANK * 0.35: once("w35", "Tank's at a third. Somebody get that hydrant.")
	if water_left <= 0.0: once("w0", "Tank's empty. You have no water until the hydrant is on.")


func stations() -> Array:
	var a := []
	if not hydrant_on: a.append({id = "hydrant", text = "Open the hydrant", pos = street.hydrant_pos + Vector3(0, 0.75, 0), secs = kit.hyd_secs})
	if player.air < 0.97: a.append({id = "air", text = "Change air bottle", pos = street.tool_pos, secs = kit.bottle_secs})
	if gas_on: a.append({id = "gas", text = "Shut the gas valve", pos = house.gas_valve(), secs = 1.6})
	a.append({id = "fan", text = "Stop the fan" if fan_on else "Start the fan", pos = _fan_pos() + Vector3(0, 0.75, 0), secs = 1.2})
	return a


func _fan_pos() -> Vector3:
	var d: Door = house.doors[0]
	return Vector3(d.global_position.x + 1.25, 0.0, d.global_position.z + 2.15)


func station_done(id: String) -> void:
	match id:
		"hydrant":
			hydrant_on = true
			sfx.play_at("valve", street.hydrant_pos + Vector3.UP, 4.0)
			_supply_line()
			say("Hydrant's on. You have all the water you want." + (" Big supply line's charged: the pump has more to give." if kit.hyd_bar > 0.0 else ""), 3.5)
		"air":
			player.air_l = player.bottle
			player.air = 1.0
			player.effort = maxf(0.0, player.effort - 0.45)
			sfx.play_at("click", street.tool_pos, 4.0)
			say("Fresh bottle on. Thirty minutes rated, half that working.", 3.5)
		"gas":
			gas_on = false
			sfx.play_at("valve", house.gas_valve(), 2.0)
			say("Gas is off. The kitchen will go down now if you hit it.", 4.0)
		"fan":
			fan_on = not fan_on
			sfx.play_at("click", _fan_pos(), 4.0)
			sim.fans.clear()
			if fan_on:
				var d: Door = house.doors[0]
				sim.fans.append([Vector3(d.global_position.x, 0.9, d.global_position.z + 1.0), Vector3(0, 0, -1), 0.9, 7.0 * kit.fan])
				if sim.burn_cells > 40: once("fan", "That fan is feeding the fire. Knock it down before you push air.")


func _supply_line() -> void:
	var b := MeshBatch.new()
	b.ext = 1.0
	b.use(Color(0.55, 0.42, 0.08), 6, 0.8)
	var a := street.hydrant_pos + Vector3(-0.25, 0.5, 0.15)
	var z := street.truck_xf * Vector3(-4.3, 0.55, 0.0) if street.truck_xf.origin.x > a.x else Vector3(1.25, 0.55, street.truck_xf.origin.z)
	var pts := [a, a + Vector3(-0.5, -0.25, 0.4), Vector3(a.x - 1.1, 0.07, a.z + 1.0), Vector3(lerpf(a.x, z.x, 0.45), 0.07, z.z - 0.35), Vector3(z.x + 1.2, 0.07, z.z + 0.15), z + Vector3(0.35, -0.2, 0), z]
	var prev: Vector3 = pts[0]
	for i in pts.size() - 1:
		for k in range(1, 9):
			var q: Vector3 = pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], k / 8.0)
			q.y = maxf(q.y, 0.06)
			b.tube(prev, q, 0.055, 0.055, 10, false)
			prev = q
	level.add_child(b.instance(Looks.surf))


# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	_captions(dt)
	if panel == null or house == null or street == null or fx == null: return
	if vr:
		var mb: bool = player.ctl[0].is_button_pressed("menu_button")
		if mb and not _esc:
			if state == "play": pause()
			elif state == "paused": _resume()
		_esc = mb
		if panel.shown:
			var to := (panel.global_position - player.head.global_position) * Vector3(1, 0, 1)
			var seen := to.normalized().dot((-player.head.global_basis.z * Vector3(1, 0, 1)).normalized()) > 0.35 and to.length() < 3.0
			_behind = _behind + dt if not seen or _behind > 5.0 else 0.0
			if _behind > 1.5:
				_behind = 0.0
				if state == "menu": player.spawn(Vector3(1.7, 0.05, 12.2), 0.12)
				panel.place(player.head, 1.75, -0.55 if state == "menu" else 0.0)
	if not vr:
		gauges.queue_redraw()
		if crew and crew.open and Time.get_ticks_msec() - _radio_ms > RADIO_OPEN_MS: _radio_menu(false)
		if _orders: _orders.queue_redraw()
		if show_fps: _fps.text = "%d fps" % Engine.get_frames_per_second()
	if not vr and quality == 0: _hold_speed(dt)
	if state == "play": _play(dt)
	if state in ["play", "menu"]: _sound(dt)


## Handheld: trade a little sharpness for a steady frame rate, in small steps and never while loading.
func _hold_speed(dt: float) -> void:
	if state != "play" or dt > 0.25:
		_speed_t = 0.0
		_speed_n = 0
		return
	_speed_t += dt
	_speed_n += 1
	if _speed_t < 1.5: return
	var fps := _speed_n / _speed_t
	_speed_t = 0.0
	_speed_n = 0
	var vp := get_viewport()
	var was := vp.scaling_3d_scale
	_fast = _fast + 1 if fps > 78.0 else 0
	if fps < 52.0: vp.scaling_3d_scale = maxf(0.5, was - 0.1)
	elif _fast >= 5 and was < 0.75:
		vp.scaling_3d_scale = minf(0.75, was + 0.05)
		_fast = 0


## Follow whichever device is in use, so prompts and menus match it.
## F12 keeps the picture as you see it. With Shift, the same without the
## gauges and the radio. Pictures go to Pictures\Flashover; nothing is written
## during a scripted run unless the run names a folder.
var shot_dir := ""
var last_shot := ""
var _shooting := false
var _toast: Label
var _toast_t := 0.0


func screenshot(clean := false) -> void:
	if _shooting or vr: return
	var dir := shot_dir
	if dir == "":
		if auto: return
		dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Flashover")
	_shooting = true
	if _toast: _toast.visible = false
	var had: bool = hud != null and hud.visible
	if clean and had: hud.visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if clean and had and state in ["play", "paused"]: hud.visible = true
	DirAccess.make_dir_recursive_absolute(dir)
	var t := Time.get_datetime_dict_from_system()
	var stem := "Flashover %04d-%02d-%02d %02d.%02d.%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	var path := dir.path_join(stem + ".png")
	var n := 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s (%d).png" % [stem, n])
		n += 1
	last_shot = path
	if _shot_task >= 0: WorkerThreadPool.wait_for_task_completion(_shot_task)
	_shot_task = WorkerThreadPool.add_task(func() -> void: img.save_png(path))   # off the frame: a big picture takes a while to pack
	if sfx: sfx.play_ui("click", -14.0)
	if _toast == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_toast = Label.new()
		_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_toast.position -= Vector2(28, 24)
		_toast.add_theme_font_size_override("font_size", 20)
		_toast.add_theme_color_override("font_color", Color(0.92, 0.94, 0.95))
		_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_toast.add_theme_constant_override("outline_size", 5)
		if cap_label and cap_label.has_theme_font_override("font"): _toast.add_theme_font_override("font", cap_label.get_theme_font("font"))
		layer.add_child(_toast)
	_toast.text = "Saved to %s" % ("Pictures\\Flashover" if shot_dir == "" else path.get_file())
	_toast.visible = true
	_toast_t = 2.6
	_shooting = false


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F12:
		screenshot(e.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	if vr or panel == null: return
	var now := pad
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.4:
		now = true
		pad_id = e.device
	elif e is InputEventKey or e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 3.0: now = false
	if now != pad:
		pad = now
		panel.pad = pad
		if state != "play": _mouse(false)
	if _radio_input(e):
		get_viewport().set_input_as_handled()
		return
	if pad and panel.shown and panel.needs_focus():
		panel.focus_first()
		get_viewport().set_input_as_handled() # the first press only wakes the menu up


func _unhandled_input(e: InputEvent) -> void:
	if vr: return
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_START:
			if state == "play": pause()
			elif state == "paused": _resume()
		elif e.button_index == JOY_BUTTON_B and panel.shown and panel.back_id != "": _picked(panel.back_id)
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11:
		full = not full
		_save()
		_apply_options()
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		if state == "play": pause()
		elif panel.shown and panel.back_id != "": _picked(panel.back_id)   # Escape is "back" on every screen that has one
		elif state == "paused": _resume()


## The radio. Space is under your thumb: tap it and the order card comes up,
## then tap the order's key, which is one of the keys round W A S D. Two taps,
## and neither hand has moved. Holding Space while you choose works as well,
## and so does Tab, which is where the radio used to be. On a pad it is a click
## of the right stick and then one button. Returns true when it used the event.
func _radio_input(e: InputEvent) -> bool:
	if state != "play" or crew == null or vr: return false
	var ms := Time.get_ticks_msec()
	if e is InputEventKey and not e.echo and e.physical_keycode in [KEY_SPACE, KEY_TAB]:
		if e.pressed:
			_radio_menu(not crew.open)
			_radio_ms = ms
		elif crew.open and ms - _radio_ms > 420: _radio_menu(false)   # held while choosing, then let go
		return true
	if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_RIGHT_STICK:
		if e.pressed:
			_radio_menu(not crew.open)
			_radio_ms = ms
		return true
	if not crew.open: return false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			_radio_menu(false)
			return true
		for i in crew.menu.size():
			if int(crew.menu[i].key) == e.physical_keycode:
				crew.pick = i
				_order_pick()
				return true
		# a key that is some other order on a better-equipped engine does nothing, rather than its everyday job
		return e.physical_keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_Q, KEY_E, KEY_R, KEY_F, KEY_Z, KEY_X, KEY_C, KEY_V]
	if e is InputEventJoypadButton:
		if not e.pressed: return true
		for i in crew.menu.size():
			if int(crew.menu[i].pad) == e.button_index:
				crew.pick = i
				_order_pick()
				return true
		return e.button_index != JOY_BUTTON_START
	return false


func _radio_menu(on: bool) -> void:
	if on == crew.open: return
	crew.open = on
	player.radio_open = on
	_radio_ms = Time.get_ticks_msec()
	if on: sfx.play_ui("tick", -18.0)


func _order_pick() -> void:
	var order: String = crew.menu[crew.pick].id
	crew.order(order)
	# the pump, the gun and the foam are one person's job: only crew work is for both
	if crew2 and order in ["with", "search", "carry", "vent"]: crew2.order(order)
	_sent = order
	_sent_ms = Time.get_ticks_msec()
	# the pump goes up a bar at a time, so its card stays for the next tap; anything else is said once
	if order in ["up", "down"]: _radio_ms = Time.get_ticks_msec() - (RADIO_OPEN_MS - 2200)
	else: _radio_menu(false)


## One key of the order card: the key itself, or the button, as the thing you press.
func _draw_cap(c: Control, f: Font, at: Vector2, o: Dictionary, lit: bool) -> void:
	var lime := Color(0.86, 0.9, 0.15)
	var s := 38.0
	var r := Rect2(at, Vector2(s, s))
	var face := lime if lit else Color(0.13, 0.15, 0.17)
	var ink := Color(0.04, 0.05, 0.05) if lit else Color(0.93, 0.95, 0.9)
	if not pad:
		c.draw_rect(Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.55))
		c.draw_rect(r, face)
		c.draw_rect(r, lime if lit else Color(0.42, 0.46, 0.4), false, 1.5)
		c.draw_string(f, at + Vector2(0, 27), str(o.cap), HORIZONTAL_ALIGNMENT_CENTER, s, 22, ink)
		return
	var mid := at + Vector2(s, s) * 0.5
	var g := str(o.pcap)
	if g in ["up", "right", "down", "left"]:
		c.draw_rect(r, face)
		c.draw_rect(r, lime if lit else Color(0.42, 0.46, 0.4), false, 1.5)
		var d: Vector2 = {"up": Vector2(0, -1), "right": Vector2(1, 0), "down": Vector2(0, 1), "left": Vector2(-1, 0)}[g]
		var n := Vector2(-d.y, d.x)
		c.draw_colored_polygon(PackedVector2Array([mid + d * 10.0, mid - d * 6.0 + n * 9.0, mid - d * 6.0 - n * 9.0]), ink)
	elif g.length() == 1:
		c.draw_circle(mid, s * 0.5, face)
		c.draw_arc(mid, s * 0.5, 0.0, TAU, 32, lime if lit else Color(0.42, 0.46, 0.4), 1.5, true)
		c.draw_string(f, at + Vector2(0, 27), g, HORIZONTAL_ALIGNMENT_CENTER, s, 21, ink)
	else:
		var q := Rect2(at + Vector2(-4, 7), Vector2(s + 8, s - 14))
		c.draw_rect(q, face)
		c.draw_rect(q, lime if lit else Color(0.42, 0.46, 0.4), false, 1.5)
		c.draw_string(f, at + Vector2(-4, 26), g, HORIZONTAL_ALIGNMENT_CENTER, s + 8, 17, ink)


## The order card. It is laid out as the keys are under your hand, it sits
## beside your readings and never on them, and an order keeps its place on it
## for good: what the engine cannot do yet is a gap, not a reshuffle.
func _draw_orders(c: Control) -> void:
	orders_rect = Rect2()
	if crew == null: return
	var ms := Time.get_ticks_msec()
	if not crew.open: return
	var f := ThemeDB.fallback_font
	var lime := Color(0.86, 0.9, 0.15)
	var col_w := 226.0
	var row_h := 52.0
	var rows := 2
	for o: Dictionary in crew.menu: rows = maxi(rows, int(o.at.y) + 1)
	var w := col_w * 4.0 + 64.0
	var h: float = rows * row_h + 58.0
	# the free width beside the readings
	var x0 := 24.0
	var x1 := c.size.x - 24.0
	var blk := cam.block if hud_style == 0 and cam else (gauges.get_global_rect() if gauges else Rect2())
	if blk.size.x > 1.0:
		if blk.get_center().x > c.size.x * 0.5: x1 = blk.position.x - 20.0
		else: x0 = blk.end.x + 20.0
	var k := minf(1.0, (x1 - x0) / w)
	var o0 := Vector2(x0 + (x1 - x0 - w * k) * 0.5, c.size.y * 0.615)
	orders_rect = Rect2(o0, Vector2(w, h) * k)
	c.draw_set_transform(o0, 0.0, Vector2(k, k))
	var box := Rect2(Vector2.ZERO, Vector2(w, h))
	c.draw_rect(box, Color(0.02, 0.025, 0.03, 0.88))
	c.draw_rect(box, Color(0.22, 0.24, 0.2), false, 1.0)
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(w, 3)), lime)
	c.draw_string(f, Vector2(18, 28), "RADIO", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, lime)
	c.draw_string(f, Vector2(0, 28), ("press one button" if pad else "press one key") + "   ·   " + ("click the stick again to put it away" if pad else "Space puts it away"),
			HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0, 15, Color(0.5, 0.54, 0.56))
	for o: Dictionary in crew.menu:
		var at := Vector2(20.0 + o.at.x * col_w + o.at.y * 14.0, 46.0 + o.at.y * row_h)
		var lit: bool = _sent == str(o.id) and ms - _sent_ms < 320
		_draw_cap(c, f, at, o, lit)
		c.draw_string(f, at + Vector2(52, 27), str(o.short), HORIZONTAL_ALIGNMENT_LEFT, col_w - 62.0, 21, Color.WHITE if lit else Color(0.82, 0.85, 0.86))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The panel behind a line of radio traffic: a tag, a rule, and a meter that
## moves while someone is speaking. The words themselves are a Label on top.
func _draw_traffic(c: Control) -> void:
	if cap_label == null or cap_label.text == "" or state != "play": return
	var r := cap_label.get_global_rect()
	var pad := Vector2(26, 12)
	var box := Rect2(r.position - pad, r.size + pad * 2.0)
	box.position.y -= 20.0
	box.size.y += 20.0
	c.draw_rect(box, Color(0.02, 0.025, 0.03, 0.74))
	c.draw_rect(Rect2(box.position, Vector2(3, box.size.y)), Color(0.86, 0.9, 0.15, 0.9))
	var f := ThemeDB.fallback_font
	c.draw_string(f, box.position + Vector2(14, 18), "RADIO", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.86, 0.9, 0.15, 0.85))
	# a level meter, so you can see the set is live rather than only read it
	var t := Time.get_ticks_msec() * 0.001
	for i in 9:
		var lvl: float = absf(sin(t * (5.0 + i * 0.7) + i)) * absf(sin(t * 1.7 + i * 0.5))
		var hgt: float = 2.0 + lvl * 9.0
		c.draw_rect(Rect2(box.end.x - 24.0 - i * 7.0, box.position.y + 16.0 - hgt, 4.0, hgt),
				Color(0.5, 0.86, 1.0, 0.25 + 0.5 * lvl))
	c.draw_line(box.position + Vector2(0, box.size.y), box.end, Color(0.2, 0.22, 0.24, 0.8), 1.0)


func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and not vr and not auto: pause()
	if w == NOTIFICATION_WM_CLOSE_REQUEST: leave()


var _leaving := false
var _shot_task := -1

## Leave the program. The fire sim reads its results back from the graphics
## card a few frames after it asks for them; going while one of those is still
## on its way brought the released game down on its way out. So stop the fire,
## let what is in flight land, and only then go. Every way out comes through
## here: the Quit button, the window's own close button, and the checks.
func leave(code := 0) -> void:
	if _leaving: return
	_leaving = true
	if _shot_task >= 0: WorkerThreadPool.wait_for_task_completion(_shot_task) # a picture still being written
	if sim:
		sim.running = false
		var n := 0
		while n < 40 and (sim._pending or n < 8):
			await get_tree().process_frame
			n += 1
	get_tree().quit(code)


func _play(dt: float) -> void:
	clock += dt
	if gas_on and sim.running: _feed(dt)
	_tick += dt
	if _tick < 0.25: return
	var step := _tick
	_tick = 0.0
	if vr: gauges.queue_redraw()
	_peak = maxi(_peak, sim.hot_cells)
	_burnt = maxi(_burnt, sim.burn_cells)
	# explosions of gas flame are felt
	if sim.flame_total > 45.0 and _flame_prev < 18.0:
		var c: Vector3 = sim.clusters[0][0] if sim.clusters.size() > 0 else house.origin + Vector3(7, 1, 5)
		sfx.play_at("flashover", c, 0.0)
		sfx.deafen(0.45)
		player.blast(c, 0.35)
		once("bd", "Backdraft! Get low and get water on it.", 3.5, true)
	_flame_prev = sim.flame_total
	_coach()
	_drone_report(step)
	fx.foam = foam_on and foam_left > 0.0
	if crew and crew.job == "with" and sim.megawatts > 7.0: once("mw", "This is more than two lines can hold. Think about where you stop it.", 4.0)
	var out := sim.burn_cells <= 2 and sim.hot_cells < maxi(30, _peak / 14) and not gas_on and not battery_live()
	_out = _out + step if out else 0.0
	_structure(step)
	match goal:
		"rescue":
			# the house is a loss: the call ends when everyone is accounted for and you are clear of it
			if _inside() == 0:
				once("allout", "Everyone's accounted for. Back out and let it go.", 5.0)
				if not player.inside: _clear_t += step
				else: _clear_t = 0.0
				if _clear_t > 2.5: finish("clear")
		"fire":
			if out and _out > 4.0: finish("clear")
		_:
			if out and _out > 1.0 and _inside() > 0: once("fo", "Fire's out. Finish the search.")
			if _out > 4.0 and _inside() == 0: finish("clear")
	if limit > 0.0 and collapse <= 0.0:
		var left := limit - clock
		if left < 60.0: once("t60", "One minute left on this one. Command wants you out on time.", 4.0)
		if left <= 0.0: finish("time")


func _coach() -> void:
	var p := player
	if clock > 9.0 and p.nozzle_owner < 0 and not p.slung and not p.inside and vr: once("noz", "Your line is on the ground by the pump panel. " + ("Flick the right stick up to take it." if quick else "Squeeze the grip to pick it up."), 5.0)
	if p.inside: once("in", "Command, interior crew making entry." if mission.id != "supper" else "You're in. Stay low and keep a wall in reach.", 3.5)
	if p.air < 0.5: once("a50", "You're at half your air. Start thinking about the way out.")
	if p.air < 0.25: once("a25", "Low air. Leave now and change bottles at the engine.", 4.5, true)
	if p.here.t > 300.0 and p.here.burn < 0.05: once("ht", "It's flashing over in there. Get down and cool the ceiling.", 4.0, true)
	if p.heat > 0.75: once("hh", "You're cooking. Back out or get water above you.", 3.5, true)
	if sim.hot_cells > 900 and clock > 20.0: once("big", "Fire's running the building. Keep your exit behind you.")
	if sim.burn_cells < 15 and _burnt > 60 and _used > 60.0: once("kd", "Good knock. Wet down the hot spots before it comes back.")
	for d in house.doors:
		if d.open < 0.05 and d.kind != "garage" and not _said.has(d) and p.global_position.distance_to(d.global_position) < 2.4:
			var n := Vector3(1, 0, 0) if d.axis == 0 else Vector3(0, 0, 1)
			var side := signf((p.global_position - d.global_position).dot(n))
			var s: Dictionary = sim.sample(d.centre() - n * side * 0.8 + Vector3(0, 0.4, 0))
			if s.g > 0.16 and s.o < 0.4 and s.t > 200.0:
				_said[d] = true
				urgent("Smoke's being sucked back under that door. It wants air. Stand to the side.", 5.0)
			elif s.t > 260.0:
				_said[d] = true
				urgent("That door's hot. There's fire right behind it.", 3.5)


func _sound(dt: float) -> void:
	var p := player
	var vis := state == "play"
	var hot: float = clampf((p.here.t - 40.0) / 500.0, 0.0, 1.0)
	var big: float = clampf(float(sim.burn_cells) / 900.0, 0.0, 1.0)
	var moving: float = clampf(house.vents * 0.25 + big * 0.5, 0.0, 1.0)
	sfx.fires(sim.clusters, dt * 4.0, hot, big, moving)
	_listen(dt)

	# the line: a straight stream and a fog are not the same sound
	var flow: float = p.flow * 0.3 if vis else 0.0
	sfx.level("water_jet", flow * (1.0 - p.pattern * 0.85), dt)
	sfx.level("water_fog", flow * (0.2 + p.pattern * 0.9), dt)
	var land: Vector3 = p.wet_at if p.wet_at != Vector3.ZERO else p.global_position
	sfx.loops["water_hit"].global_position = land
	sfx.level("water_hit", flow * 0.6, dt)
	sfx.loops["steam"].global_position = land
	sfx.level("steam", clampf(p.here.w * 0.5, 0.0, 0.38) + fx.hiss * 0.2 if vis else 0.0, dt)

	# your own body
	sfx.breathe(clampf((p.work - 24.0) / 70.0, 0.0, 1.0),
			clampf(p.work / 110.0, 0.14, 0.45) if vis and (p.inside or p.here.s > 0.05) else 0.0, dt)
	var strain: float = clampf(maxf(1.0 - p.hp, hot * 0.8) * 1.4 - 0.3, 0.0, 1.0)
	sfx.level("heart", strain * 0.3 if vis else 0.0, dt)
	sfx.level("low_air", 0.22 if vis and p.air < 0.25 else 0.0, dt)
	sfx.level("pass_pre", 0.18 if vis and p.air < 0.33 and p.air >= 0.14 else 0.0, dt)
	sfx.level("pass_full", 0.2 if vis and p.air < 0.14 else 0.0, dt)

	# the street
	var wet: bool = mission.get("rain", false)
	sfx.level("rain", (0.0 if p.inside else 0.2) if wet else 0.0, dt)
	sfx.level("rain_in", (0.11 if p.inside else 0.0) if wet else 0.0, dt)
	sfx.level("wind", 0.06 if vis and not p.inside else 0.025, dt)
	sfx.level("siren", clampf(1.0 - clock / 4.0, 0.0, 1.0) * 0.10 if vis else 0.0, dt)
	sfx.loops["engine"].global_position = street.truck_xf.origin + Vector3(1, 1, 0)
	sfx.level("engine", 0.16, dt)
	sfx.loops["pump"].global_position = street.pump_pos + Vector3.UP
	sfx.level("pump", clampf(0.06 + p.flow * 0.2, 0.0, 0.3) * clampf(pump_bar / 8.0, 0.4, 1.3), dt)
	var hall: Vector3 = house.room_point("hall", 0.4, 0.5, minf(2.3, house.fh - 0.2))
	sfx.loops["smoke_alarm"].global_position = hall
	sfx.level("smoke_alarm", 0.1 if sim.sample(hall).t < 150.0 else 0.0, dt)


## Tell the mix where the listener is: the room's own sound, and whether the
## fire is behind something. The same fire through a shut door is a different
## sound from the one in front of you.
func _listen(dt: float) -> void:
	var p := player
	if not p.inside:
		sfx.space("outside")
		sfx.occlude(0.0)
		return
	var i := house.room_at(p.head.global_position)
	if i >= 0:
		var r: Dictionary = house.rooms[i]
		var rc: Rect2 = r.rect
		sfx.space(str(r.flooring), sqrt(rc.size.x * rc.size.y) / 4.0)
	else:
		sfx.space("wood")
	_occl_t -= dt
	if _occl_t > 0.0: return
	_occl_t = 0.18
	var blocked := 0.0
	if sim.clusters.size() > 0:
		var from: Vector3 = p.head.global_position
		var to: Vector3 = sim.clusters[0][0]
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			blocked = 0.55 # a shut door is less of a wall than a wall is
			for d in house.doors:
				if d.centre().distance_to(hit.position) < 1.2:
					blocked = lerpf(0.75, 0.0, d.open)
					break
	sfx.occlude(blocked)


## Headset benchmark: visits the menu, then the worst spots of two calls.
func _perf_run() -> void:
	var v := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	var v2 := get_viewport()
	var stops := [[-1, "menu", ""], [1, "street", ""], [1, "living", "living"], [1, "hall", "hall"], [4, "rain", ""], [4, "kitchen", "kitchen"], [4, "landing", "landing"]]
	var cur := -1
	var t0 := Time.get_ticks_msec()
	for s in stops:
		if s[0] >= 0 and s[0] != cur:
			cur = s[0]
			t0 = Time.get_ticks_msec()
			await start(cur)
			print("PERF load %s ms %d" % [mission.name, Time.get_ticks_msec() - t0])
			_go()
		if s[2] != "": player.global_position = house.room_point(s[2], 0.5, 0.5, 0.1)
		player.auto_fire = s[2] != ""
		for k in 5:
			var n := 0
			var worst := 0
			var cpu := 0.0
			var gpu := 0.0
			var a := Time.get_ticks_usec()
			var last := a
			while Time.get_ticks_usec() - a < 1000000:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				worst = maxi(worst, now - last)
				last = now
				n += 1
				player.hp = 1.0
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(v)
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
			print("PERF %s fps %d worst %.1f cpu %.2f gpu %.2f script %.2f phys %.2f scale %.2f draws %d burn %d state %s" % [s[1], n, worst / 1000.0, cpu / n, gpu / n, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, v2.scaling_3d_scale, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), sim.burn_cells, state])
	print("PERF done")
	if not vr: leave()
