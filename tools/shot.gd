extends Node3D
# Visual check: builds a level, pre-burns it, and saves views. args: plan=, room=, burn=, out=, views=name;...
var sim: FireSim; var house: House; var street: Street; var fx: Fx; var cam: Camera3D
var a := {plan="two_storey", room="living", burn="50", out="user://", views="street,front,room,crawl"}
func _ready():
	for x in OS.get_cmdline_user_args():
		if "=" in x: a[x.get_slice("=",0)] = x.get_slice("=",1)
	var t0 := Time.get_ticks_msec()
	sim = FireSim.new(); add_child(sim); Looks.setup(sim)
	var sky := Color(0.03,0.038,0.06); sim.sky = sky
	house = House.new(); house.sim = sim; add_child(house); house.build(a.plan, 3)
	street = Street.new(); add_child(street); street.build(0.6, 4, house.size*0.5)
	fx = Fx.new(); add_child(fx); fx.setup(sim)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; add_child(env)
	var sk := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 150; sm.height = 300; sk.mesh = sm; sk.material_override = Looks.make("sky"); add_child(sk)
	cam = Camera3D.new(); cam.near = 0.05; cam.far = 300; cam.fov = 80; add_child(cam); cam.current = true; cam.cull_mask = 1
	print("build ms ", Time.get_ticks_msec()-t0)
	var p := house.room_point(a.room, 0.3, 0.5, 0.5)
	for i in int(a.burn):
		if i < 4: sim.deposit(p, 1.0, 0.7, 0, 0, 300)
		sim.advance(24)
		if i % 10 == 9: await get_tree().process_frame
	sim.running = true
	print("draws etc after burn: burn ", sim.burn_cells, " dmg ", sim.damage)
	var V := {
		street=[Vector3(3,1.7,13.5), Vector3(-1,2.8,2)], front=[Vector3(-3.5,1.65,8.6), Vector3(-3,1.7,4)], wide=[Vector3(14,3.2,19), Vector3(-2,2.5,4)], truck=[Vector3(4.5,1.7,11.2), Vector3(-2,1.6,15.4)],
		room=[house.room_point(a.room,0.85,0.85,1.6), house.room_point(a.room,0.1,0.25,0.9)], crawl=[house.room_point(a.room,0.85,0.8,0.7), house.room_point(a.room,0.1,0.3,0.8)],
		hall=[house.origin+Vector3(6.4,1.6,9.4), house.origin+Vector3(7.2,1.5,3.5)], kitchen=[house.origin+Vector3(9.4,1.6,0.6) , house.origin+Vector3(6,1.0,3.0)], top=[house.origin+Vector3(6.2,4.4,9.2), house.origin+Vector3(6.6,4.0,3.5)], garage=[house.origin+Vector3(9.2,1.6,9.6), house.origin+Vector3(12.5,0.9,4.5)]}
	RenderingServer.global_shader_parameter_set("lamp_on", 1.0)
	for v in a.views.split(","):
		cam.look_at_from_position(V[v][0], V[v][1])
		RenderingServer.global_shader_parameter_set("lamp_pos", V[v][0] + Vector3(0.1,0.12,0)); RenderingServer.global_shader_parameter_set("lamp_dir", -cam.global_basis.z)
		for i in 50: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.out + "/" + a.get("tag","s") + "_" + v + ".png")
		print(v, " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " fps ", Engine.get_frames_per_second())
	get_tree().quit()
