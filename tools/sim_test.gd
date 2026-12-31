extends Node
# Tuning harness: one furnished room (5x4x2.75 m) with a doorway to a second room; prints the fire timeline.
var sim: FireSim
var room := Vector3(-4, 1.4, -3)
var fr := 0
var t := 0.0
var last := -1
var mode := "open"
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="): mode = a.substr(5)
	sim = FireSim.new(); add_child(sim)
	sim.begin_layout()
	var hy := 11
	# room A cells x24..44 z20..36, room B x44..64
	var ax := 8; var bx := 28; var cx := 48; var z0 := 12; var z1 := 28
	sim.set_indoor(Vector3i(ax,0,z0), Vector3i(cx,hy,z1))
	for px in [ax,bx,cx]: sim.set_faces(0, Vector3i(px,0,z0), Vector3i(px,hy,z1), 0.0)
	for pz in [z0,z1]: sim.set_faces(2, Vector3i(ax,0,pz), Vector3i(cx,hy,pz), 0.0)
	sim.set_faces(1, Vector3i(ax,hy,z0), Vector3i(cx,hy,z1), 0.0)
	sim.set_faces(0, Vector3i(bx,0,18), Vector3i(bx,8,22), 0.02 if mode=="sealed" else 1.0)
	if mode != "sealed": sim.set_faces(0, Vector3i(cx,0,18), Vector3i(cx,8,22), 1.0)
	for z in range(z0/2,z1/2):
		for y in range(0,hy):
			for x in range(ax/2,cx/2):
				if y==0 or y==hy-1 or z==z0/2 or z==z1/2-1 or x==ax/2 or x==cx/2-1 or x==bx/2 or x==bx/2-1:
					sim.put_fuel(Vector3i(x,y,z), 0.3, 390.0, 0.30, 0.5)
	var o := FireSim.ORIGIN + Vector3(ax*0.25,0,z0*0.25)
	sim.fuel_box(o+Vector3(0.25,0,0.5), o+Vector3(1.25,0.8,2.75), 0.8, 300, 1.0)   # sofa
	sim.fuel_box(o+Vector3(2,0,1.5), o+Vector3(3,0.45,2.25), 0.6, 330, 0.7)
	sim.fuel_box(o+Vector3(3.5,0,3.25), o+Vector3(4.5,1.9,3.75), 0.9, 320, 0.8)
	sim.fuel_box(o+Vector3(6.5,0,0.5), o+Vector3(8.5,0.8,1.5), 0.8, 300, 1.0)
	sim.commit_layout()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d):
	fr += 1
	if t < 3.0: sim.deposit(FireSim.ORIGIN + Vector3(2.6,0.6,4.6), 5*FireSim.DT, 0.6, 0, 0, 420)
	var hosing := mode=="hose" and t > 110.0 and t < 145.0
	if hosing:
		for k in 3: sim.deposit(FireSim.ORIGIN + Vector3(randf_range(2,7), randf_range(0,2.7), randf_range(3,7)), 5*FireSim.DT, 0.8, 1.6, 1.0)
	if mode=="sealed" and t > 130.0 and t < 130.5: sim.set_faces(0, Vector3i(28,0,18), Vector3i(28,8,22), 1.0); sim.set_faces(0, Vector3i(48,0,18), Vector3i(48,8,22), 1.0)
	var t0 := Time.get_ticks_usec()
	sim.advance(5); t += 5*FireSim.DT
	if int(t/15.0) != last and sim.stamp > 0:
		last = int(t/15.0)
		var hi := sim.sample(Vector3(-4.5,2.3,-2)); var lo := sim.sample(Vector3(-4.5,0.6,-2)); var b := sim.sample(Vector3(0.5,2.3,-2)); var bl := sim.sample(Vector3(0.5,0.6,-2))
		print("t=%4d A %4.0f/%4.0f O2 %.2f/%.2f S %.2f/%.2f G %.2f | B %4.0f/%4.0f S %.2f/%.2f | n%5d %6.1f fl %5.1f hot %5d dmg %.2f L %.2f" % [t,hi.t,lo.t,hi.o,lo.o,hi.s,lo.s,hi.g,b.t,bl.t,b.s,bl.s,sim.burn_cells,sim.burn_total,sim.flame_total,sim.hot_cells,sim.damage,lo.l])
	if t > 180.0: 
		print("frames %d  wall %.1fs" % [fr, Time.get_ticks_msec()/1000.0]); get_tree().quit()
