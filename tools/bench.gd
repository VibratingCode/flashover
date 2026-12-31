extends Node3D
# Headset benchmark: fire grows while the view steps through key places; prints frame and GPU time.
var sim: FireSim; var house: House; var street: Street; var fx: Fx; var cam: XRCamera3D; var org: XROrigin3D
var t := 0.0; var last := 0; var fr := 0; var burned := 0; var spots := []; var worst := 0.0
func _ready():
	var xr := XRServer.find_interface("OpenXR")
	var ok := xr != null and (xr.is_initialized() or xr.initialize())
	print("BENCH xr ", ok)
	if ok:
		get_viewport().use_xr = true; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().vrs_mode = Viewport.VRS_XR
	var t0 := Time.get_ticks_msec()
	sim = FireSim.new(); add_child(sim); Looks.setup(sim); sim.sky = Color(0.03,0.038,0.06)
	house = House.new(); house.sim = sim; add_child(house); house.build("two_storey", 3)
	print("BENCH house ms ", Time.get_ticks_msec()-t0)
	street = Street.new(); add_child(street); street.build(0.6, 4, house.size*0.5)
	fx = Fx.new(); add_child(fx); fx.setup(sim)
	print("BENCH world ms ", Time.get_ticks_msec()-t0)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; add_child(env)
	var sk := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 150; sm.height = 300; sk.mesh = sm; sk.material_override = Looks.make("sky"); add_child(sk)
	org = XROrigin3D.new(); add_child(org); cam = XRCamera3D.new(); org.add_child(cam); cam.near = 0.05; cam.far = 300; cam.cull_mask = 1; cam.current = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	spots = [["street", Vector3(3,0,13.5)], ["living", house.room_point("living",0.8,0.8)], ["hall", house.room_point("hall",0.3,0.8)], ["dining", house.room_point("dining",0.7,0.5)]]
	sim.running = true
func _process(dt):
	if burned < 24*70:
		if burned < 96: sim.deposit(house.room_point("living",0.12,0.5,0.5), 4*FireSim.DT, 0.8, 0, 0, 400)
		sim.advance(4); burned += 4
		return
	t += dt; fr += 1; worst = maxf(worst, dt)
	if Engine.get_process_frames() % 1 == 0:
		RenderingServer.global_shader_parameter_set("lamp_pos", cam.global_position); RenderingServer.global_shader_parameter_set("lamp_dir", -cam.global_basis.z); RenderingServer.global_shader_parameter_set("lamp_on", 1.0)
	var s := int(t / 6.0) % spots.size()
	org.position = spots[s][1]
	fx.set_water(cam.global_position - cam.global_basis.z*0.5, -cam.global_basis.z, 1.0 if s == 3 else 0.0, 0.5)
	if int(t) != last:
		last = int(t); var v := get_viewport().get_viewport_rid()
		print("BENCH %s fps %d worst %.1f cpu %.2f gpu %.2f draws %d prims %d burn %d flame %.1f soot %.2f res %s" % [spots[s][0], fr, worst*1000, RenderingServer.viewport_get_measured_render_time_cpu(v), RenderingServer.viewport_get_measured_render_time_gpu(v), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), sim.burn_cells, sim.flame_total, sim.sample(cam.global_position).s, str(get_viewport().get_visible_rect().size) + str(XRServer.primary_interface.get_render_target_size() if XRServer.primary_interface else 0)])
		fr = 0; worst = 0.0
