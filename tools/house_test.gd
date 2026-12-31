extends Node3D
# Fire growth in a real house. args: plan= room= heat= secs= open=doorindex@time,... vent=0/1
var a := {plan="two_storey", room="living", heat="300", secs="240", open="", dep="4", u="0.12", w="0.5"}
func _ready():
	for x in OS.get_cmdline_user_args():
		if "=" in x: a[x.get_slice("=",0)] = x.get_slice("=",1)
	var sim := FireSim.new(); add_child(sim); Looks.setup(sim); sim.sky = Color(0.03,0.038,0.06)
	var h := House.new(); h.sim = sim; add_child(h); h.build(a.plan, 3)
	var p := h.room_point(a.room, float(a.u), float(a.w), 0.5)
	for d in h.doors.size(): print("door ", d, " ", h.doors[d].kind, " ", h.doors[d].position)
	print("ignite ", p)
	for s in int(a.secs):
		if s < int(a.dep): sim.deposit(p, 1.0, 0.8, 0, 0, float(a.heat))
		if a.open != "" and int(a.open.get_slice("@",1)) == s: h.doors[int(a.open.get_slice("@",0))].use(Vector3(0,0,20))
		for k in 6:
			sim.advance(4)
			await get_tree().process_frame
		if s % 15 == 14:
			var o := "t%d burn %d flame %.1f hot %d dmg %.3f gas %.2f |" % [s+1, sim.burn_cells, sim.flame_total, sim.hot_cells, sim.damage, sim.gas_max]
			for r in h.rooms:
				var c := h.room_point(r.name, 0.5, 0.5)
				var hi := sim.sample(c + Vector3(0,2.2,0)); var lo := sim.sample(c + Vector3(0,0.8,0))
				o += " %s %d/%d s%.1f/%.1f o%.2f" % [r.name.left(6), hi.t, lo.t, hi.s, lo.s, lo.o]
			print(o)
	get_tree().quit()
