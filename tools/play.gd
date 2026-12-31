extends Game
# Scripted run of the real game: args mission=<n> do=<name>; saves screenshots to out=
var a := {mission="0", out="user://", do="look", tag="p"}
func _ready():
	for x in OS.get_cmdline_user_args():
		if "=" in x: a[x.get_slice("=",0)] = x.get_slice("=",1)
	await super()
	drive()
func snap(n):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out + "/" + a.tag + "_" + n + ".png"); print("SNAP ", n, " fps ", Engine.get_frames_per_second())
func frames(n): for i in n: await get_tree().process_frame
func secs(s): await get_tree().create_timer(s).timeout
func aim(p): 
	var d: Vector3 = (p - player.head.global_position).normalized(); player.yaw = atan2(-d.x, -d.z); player.pitch = asin(d.y)
func stat(t): print("%s t%.0f burn %d hot %d dmg %.3f flame %.1f | hp %.2f air %.2f heat %.2f T %d s %.2f | water %d saved %d lost %d state %s | goal %s inv %.2f col %.0f | %s" % [t, clock, sim.burn_cells, sim.hot_cells, sim.damage, sim.flame_total, player.hp, player.air, player.heat, player.here.t, player.here.s, water_left, saved, lost, state, goal, involved, collapse, victims.map(func(v): return "%s %.2f" % [v.state, v.hp])])
class Pad extends Node3D:
	var f := {}; var v := {}; var bt := {}
	func get_float(n): return f.get(str(n), 0.0)
	func get_vector2(n): return v.get(str(n), Vector2.ZERO)
	func is_button_pressed(n): return bt.get(str(n), false)
	func trigger_haptic_pulse(_a,_b,_c,_d,_e): pass
func fake():
	for i in 2:
		for arr in [player.ctl, player.aim]:
			var p := Pad.new(); player.origin.add_child(p); arr[i].queue_free(); arr[i] = p
	for i in 2: hand(i, Vector3(-0.25 + 0.5*i, 1.2, -0.3), Vector3.ZERO)
	player.head.position = Vector3(0, 1.68, 0); panel.hands = player.aim
func hand(i, p, e): for arr in [player.ctl, player.aim]: arr[i].transform = Transform3D(Basis.from_euler(e), p)
func reach(i, w: Vector3): 
	for arr in [player.ctl, player.aim]: arr[i].global_position = w
func body(p, yaw): 
	player.global_position = p; player.origin.rotation.y = yaw; player.origin.position = Vector3.ZERO
func tap_b(i): player.ctl[i].bt.by_button = true; await frames(3); player.ctl[i].bt.by_button = false; await secs(0.6)
func eye(): return snappedf(player.head.global_position.y - player.global_position.y, 0.01)
func crouch_test():
	body(Vector3(2.5, 0.05, 11.0), 0.0); await secs(0.3); print("VR eye standing ", eye())
	await tap_b(1); print("VR eye crouched ", eye(), " capsule ", snappedf(player.cap.height, 0.01)); await snap("vcrouch")
	hand(1, Vector3(0.25, 0.95, -0.35), Vector3.ZERO); await frames(2); print("VR low hand above ground ", snappedf(player.ctl[1].global_position.y - player.global_position.y, 0.01))
	player.ctl[0].v.primary = Vector2(0, 1); var p0 := player.global_position; await secs(1.0); print("VR crouch walk ", snappedf(p0.distance_to(player.global_position), 0.01), " eye ", eye()); player.ctl[0].v.primary = Vector2.ZERO
	player.ctl[1].v.primary = Vector2(1, 0); await secs(0.2); player.ctl[1].v.primary = Vector2.ZERO; print("VR eye after turn ", eye())
	player.head.position.y = 0.8; await secs(0.5); print("VR eye if also bending ", eye()); player.head.position.y = 1.68; await secs(0.5)
	pause(); await tap_b(1); _resume(); await frames(3); print("VR eye, button ignored in pause ", eye())
	await tap_b(0); print("VR eye stood up ", eye())
	player.head.position.y = 1.2; await tap_b(1); print("VR seated eye crouched ", eye()); await tap_b(1); print("VR seated eye up ", eye()); player.head.position.y = 1.68; await secs(0.3)
func squeeze(i): player.ctl[i].f.grip = 1.0; await frames(4); player.ctl[i].f.grip = 0.0; await frames(3)
func flick(y): player.ctl[1].v.primary = Vector2(0.2, y); await secs(0.12); player.ctl[1].v.primary = Vector2.ZERO; await secs(0.12)
func face(p: Vector3, from: Vector3): # stand somewhere and look at a point
	var dd := p - from; body(from, atan2(-dd.x, -dd.z)); player.head.rotation = Vector3(atan2(p.y - from.y - player.head.position.y, Vector2(dd.x, dd.z).length()), 0, 0); await secs(0.25)
func through(d: Door, from: Vector3) -> float: # walk across the threshold, return how far past it we got
	var n: Vector3 = d.global_basis.z; var s := -signf((from - d.global_position).dot(n)); body(from, atan2(-n.x * s, -n.z * s)); player.head.rotation = Vector3.ZERO; player.ctl[0].v.primary = Vector2(0, 1); await secs(1.5); player.ctl[0].v.primary = Vector2.ZERO
	return (player.global_position - d.global_position).dot(n) * s
func door_test(d: Door):
	var n: Vector3 = d.global_basis.z; var at := Vector3(d.global_position.x, 0.1, d.global_position.z)
	print("DOOR shut blocks: got to ", snappedf(await through(d, at + n * 0.8), 0.01))
	body(at + n * 0.75, atan2(n.x, n.z)); await secs(0.2); reach(1, d.global_position + n * 0.25 + Vector3(0, 1.4, 0)); await frames(2); await squeeze(1); await secs(0.7); print("DOOR one squeeze open ", snappedf(d.open, 0.01))
	print("DOOR open lets through: got to ", snappedf(await through(d, at + n * 0.8), 0.01))
	d.target = 0.4; await secs(0.6); var sw := d.swing; d.use(at - n); await frames(4); print("DOOR half open keeps its side ", sw == d.swing); await secs(0.6)
	reach(1, d.body.global_transform * Vector3(0.5, 1.2, 0.1)); await frames(2); await squeeze(1); await secs(0.7); print("DOOR one squeeze shut ", snappedf(d.open, 0.01))
	d.use(at + n); await secs(0.7); body(at, 0.0); d.use(at + n); await secs(0.8); print("DOOR shut on player: solid layer ", d.body.collision_layer); print("DOOR walk out of it: ", snappedf(await through(d, at + n * 0.02), 0.01)); await secs(0.2); print("DOOR solid again ", d.body.collision_layer)
	hand(1, Vector3(0.25,1.2,-0.3), Vector3.ZERO)
	var ok := 0; var tot := 0 # every hinged door, pointed at from 0.9 m on both sides
	for q in house.doors:
		if q.kind == "garage": continue
		q.locked = false; q.target = 0.0; q.open = 0.0; q._apply(false)
		for sd in [1.0, -1.0]:
			var m: Vector3 = q.global_basis.z * sd; body(q.global_position + m * 0.9 + Vector3(0, 0.05, 0), atan2(m.x, m.z)); player.velocity = Vector3.ZERO; await frames(6); await squeeze(1); var o1: bool = q.target > 0.5; await secs(0.55); player.carrying = null; q.use(q.global_position + m); await secs(0.55); tot += 1; ok += int(o1 and q.open < 0.01)
	print("DOOR all doors from both sides ", ok, "/", tot)
func quick_test():
	quick = true; hand(1, Vector3(0.22,1.25,-0.38), Vector3.ZERO); hand(0, Vector3(-0.3,1.0,-0.2), Vector3.ZERO); player.head.rotation = Vector3.ZERO
	body(Vector3(1.7, 0.05, 12.2), 0.12); player.nozzle.global_position = Vector3(1.9, 0.06, 11.8); await secs(0.2)
	var h0 := player._head_yaw(); var got := []
	for k in 4: await flick(1.0); got.append(player.held[1]); if k == 1: await snap("vq_axe")
	print("QUICK up ", got, " turned ", snappedf(player._head_yaw() - h0, 0.001)); got = []
	for k in 4: await flick(-1.0); got.append(player.held[1])
	print("QUICK down ", got)
	player.quick_set("nozzle"); player.ctl[1].f.trigger = 1.0; await secs(0.5); print("QUICK spray without grip ", player.flow); await snap("vq_hose"); player.ctl[1].f.trigger = 0.0; await secs(0.3)
	player.quick_set("tic"); await secs(0.3); print("QUICK hose slung ", player.slung); await snap("vq_tic")
	player.global_position.z -= 2.0; await secs(0.4); print("QUICK hose follows ", player.nozzle.global_position.distance_to(player.global_position) < 1.3); player.quick_set("")
	var d: Door = house.doors[0]; d.target = 0.0; d.open = 0.0; d.broken = false; d.locked = true; d.hits = 3; d._apply(false)
	await face(d.centre(), Vector3(d.global_position.x, 0.35, d.global_position.z + 1.1)); print("QUICK prompt ", player.prompt); await squeeze(0); print("QUICK locked gives ", player.held[1], " | ", player.prompt)
	player.ctl[1].f.trigger = 1.0; await secs(0.22); await snap("vq_chop"); await secs(1.8); player.ctl[1].f.trigger = 0.0; await secs(0.5); print("QUICK axe forced ", d.broken, " open ", snappedf(d.open, 0.01))
	gas_on = true; await face(house.gas_valve(), Vector3(house.gas_valve().x + 1.2, 0.1, house.gas_valve().z)); print("QUICK prompt ", player.prompt); await squeeze(1); await secs(1.9); print("QUICK gas on after one squeeze ", gas_on)
	var v: Victim = victims[0]; await face(v.chest(), v.global_position + Vector3(1.1, 0.05, 0)); print("QUICK prompt ", player.prompt); await squeeze(1); print("QUICK lifted ", player.carrying != null, " slung ", player.slung)
	await flick(1.0); print("QUICK while carrying ", player.held[1]); await flick(1.0); d = house.doors[4]; d.locked = false; d.target = 0.0; d.open = 0.0; d._apply(false); var n: Vector3 = d.global_basis.z
	await face(d.centre(), Vector3(d.global_position.x, 0.1, d.global_position.z) + n); await squeeze(1); print("QUICK door while carrying ", d.target, " still carrying ", player.carrying != null)
	player.head.rotation = Vector3(0.9, 0, 0); body(street.triage_pos + Vector3(-7, 0.1, 0), 0.0); await secs(0.2); await squeeze(1); print("QUICK set down ", player.carrying == null, " state ", v.state, " saved ", saved); v.global_position = house.room_point("den", 0.42, 0.42, 0.05)
	player.head.rotation = Vector3.ZERO; player.quick_set("axe"); state = "paused"; _picked("qhand"); state = "play"; panel.hide_panel(); print("QUICK hand swap ", player.held); _picked("qhand"); player.quick_swap(0); panel.hide_panel()
	quick = false; await secs(0.2); print("QUICK off releases ", player.held, " slung ", player.slung)
func btn(b, hold := 0.0): # a real button event, so menus and play both see it
	for p in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = p; e.pressure = float(p); Input.parse_input_event(e); await frames(3)
		if p and hold > 0.0: await secs(hold)
func key_hold(k, down):
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
	Input.parse_input_event(e); await frames(2)
func axis(x, v): var e := InputEventJoypadMotion.new(); e.axis = x; e.axis_value = v; Input.parse_input_event(e); await frames(2)
func sel() -> String: var f := get_viewport().gui_get_focus_owner(); return f.get_meta("id") if f and f.has_meta("id") else "-"
func pad_run():
	while state != "menu": await frames(1)
	await secs(1.0); print("PAD before any press ", pad, " ", sel())
	await btn(JOY_BUTTON_DPAD_DOWN); print("PAD first press selects ", sel()); await snap("menu"); var path := []
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT]: await btn(b); path.append(sel())
	print("PAD moves ", path)
	while sel() != "opts": await btn(JOY_BUTTON_DPAD_LEFT if sel() != "vol" else JOY_BUTTON_DPAD_LEFT)
	await btn(JOY_BUTTON_A); print("PAD options ", sel(), " back ", panel.back_id); var q0 := quality; await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); var was := sel(); await btn(JOY_BUTTON_A); print("PAD changed ", was, " ", q0, "->", quality, " still on ", sel()); await snap("opts"); await btn(JOY_BUTTON_A); await btn(JOY_BUTTON_A)
	big_text = true; _apply_options(); await btn(JOY_BUTTON_B); await secs(0.3); print("PAD B goes back ", state, " ", sel())
	pad = true; panel.help(false, true); await frames(3); await snap("help"); await btn(JOY_BUTTON_B)
	await axis(JOY_AXIS_LEFT_Y, -1.0); await axis(JOY_AXIS_LEFT_Y, 0.0); while sel() != "m0": await btn(JOY_BUTTON_DPAD_UP); if sel() == "m1": await btn(JOY_BUTTON_DPAD_LEFT)
	await btn(JOY_BUTTON_A)
	while sel() != "go": await frames(1)
	await snap("brief"); await btn(JOY_BUTTON_A); await secs(1.5); print("PAD started ", state)
	var p0 := player.global_position; await axis(JOY_AXIS_LEFT_Y, -1.0); await secs(1.0); await btn(JOY_BUTTON_LEFT_STICK); var p1 := player.global_position; await secs(1.0); print("PAD walk ", snappedf(p0.distance_to(p1), 0.01), " run ", snappedf(p1.distance_to(player.global_position), 0.01)); await axis(JOY_AXIS_LEFT_Y, 0.0)
	var y0 := player.yaw; await axis(JOY_AXIS_RIGHT_X, 1.0); await secs(0.5); await axis(JOY_AXIS_RIGHT_X, 0.08); var y1 := player.yaw; await secs(0.4); print("PAD look right ", snappedf(y1 - y0, 0.01), " drift in dead zone ", player.yaw - y1); await axis(JOY_AXIS_RIGHT_X, 0.0)
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await secs(0.7); print("PAD spray ", player.flow, " fog ", player.pattern); await axis(JOY_AXIS_TRIGGER_LEFT, 0.0); await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await secs(0.5)
	var got := []
	for k in 3: await btn(JOY_BUTTON_RIGHT_SHOULDER); await frames(3); got.append(player.held[1])
	await btn(JOY_BUTTON_LEFT_SHOULDER); got.append(player.tool); await btn(JOY_BUTTON_DPAD_RIGHT); got.append(player.tool); print("PAD tools ", got, " hose on belt ", player.slung)
	await btn(JOY_BUTTON_B); await secs(0.5); print("PAD crouch ", snappedf(player.head.position.y, 0.01)); await btn(JOY_BUTTON_B); await secs(0.5); print("PAD stand ", snappedf(player.head.position.y, 0.01))
	var d: Door = house.doors[0]; d.locked = true; d.target = 0.0
	player.global_position = Vector3(d.global_position.x, 0.4, d.global_position.z + 1.25); await secs(0.6); aim(d.centre()); await secs(0.2); print("PAD prompt ", player.prompt); await snap("door")
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await secs(2.0); await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await secs(0.5); print("PAD forced ", d.broken, " open ", d.open); print("PAD prompt ", player.prompt)
	await btn(JOY_BUTTON_DPAD_UP); print("PAD hose back in hand ", player.nozzle_owner, " ", player.prompt)
	var v: Victim = victims[0]; player.global_position = v.global_position + Vector3(0.9, 0.1, 0.0); await secs(0.4); aim(v.chest()); await secs(0.2); print("PAD prompt ", player.prompt); await btn(JOY_BUTTON_A); print("PAD lifted ", player.carrying != null)
	player.global_position = street.triage_pos + Vector3(-1.2, 0.1, 0); await secs(0.8); print("PAD rescued ", saved)
	player.global_position = street.hydrant_pos + Vector3(-1.2, 0.1, 0); await secs(0.4); aim(street.hydrant_pos + Vector3(0, 0.75, 0)); await secs(0.2); print("PAD prompt ", player.prompt); await btn(JOY_BUTTON_A, 3.4); print("PAD hydrant ", hydrant_on)
	await btn(JOY_BUTTON_START); print("PAD paused ", state, " on ", sel()); await snap("pause"); await btn(JOY_BUTTON_B); print("PAD B resumes ", state, " standing ", not player.pad_crouch)
	await btn(JOY_BUTTON_START); await btn(JOY_BUTTON_A); print("PAD A resumes ", state)
	finish("command"); await secs(1.2); print("PAD results on ", sel()); await snap("results"); get_tree().quit()
func seat(): # where is it burning? one view of the seat of the fire early, one later, and one from the doorway
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(0.8); player.hp = 1.0
	var f: Vector3 = house.origin + Vector3(mission.fire[0], 0.9, mission.fire[2]); var bestp := f; var bd := 0.0
	for r in house.rooms: for k in 25:
		var q := house.room_point(r.name, 0.1 + 0.2 * (k % 5), 0.1 + 0.2 * (k / 5), 0.1); var dd := Vector2(q.x - f.x, q.z - f.z).length()
		if absf(q.y - house.origin.y) < 0.6 and dd > bd and dd < 4.2 and clear(q + Vector3(0, 1.3, 0), f): bd = dd; bestp = q
	player.global_position = bestp; player.crouch = 0.4
	for t in [0.6, 9.0]:
		var e: float = clock + float(t)
		while clock < e: player.crouch = 0.4; player.hp = 1.0; player.heat = 0.0; aim(f); await frames(1)
		await snap("seat%d" % int(t)); print("SEAT ", mission.id, " at ", bestp, " fire ", f, " burn ", sim.burn_cells)
	get_tree().quit()
func cool(): # same view: fire, spray landing, and after
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(1.0)
	var r: Vector3 = house.room_point("living", 0.75, 0.75, 0.1); player.global_position = r; player.crouch = 1.0; player.hp = 1.0; await secs(0.5)
	var tgt: Vector3 = sim.clusters[0][0]; print("COOL target ", tgt, " me ", r); player.pattern_t = float(a.get("fog", "0"))
	for k in 6: aim(tgt); await secs(0.2)
	player.hp = 1.0; await snap("cool0"); print("COOL before ", sim.sample(tgt))
	player.auto_fire = true
	for i in 3: await secs(0.8); player.hp = 1.0; player.heat = 0.2; await snap("cool%d" % (i + 1)); print("COOL spray ", sim.sample(tgt), " hiss ", fx.hiss, " burn ", sim.burn_cells)
	player.auto_fire = false; await secs(2.5); await snap("cool4"); print("COOL after ", sim.sample(tgt)); get_tree().quit()
func drive_vr():
	fake()
	while state != "menu": await frames(1)
	await secs(1.2); hand(1, Vector3(0.25,1.3,-0.3), Vector3(0.05,-0.45,0)); await frames(3); await snap("vmenu")
	panel.help(); player.head.rotation.y = -0.5; await frames(6); await snap("vhelp"); panel.access(true, 1, false); await frames(6); await snap("vaccess"); panel.help(true); await frames(6); await snap("vqhelp"); panel.menu(Missions.all(), best, volume); player.head.rotation.y = 0.0; await frames(3)
	player.head.rotation.y = 2.6; await secs(1.9); var pf := (panel.global_position - player.head.global_position).normalized().dot(-player.head.global_basis.z); print("VR menu follows ", pf > 0.6); player.head.rotation.y = 0.0; await secs(1.9)
	# click the first card with the laser
	var tgt: Vector3 = panel.quad.global_transform * Vector3(-0.35, 0.22, 0); var o: Vector3 = player.aim[1].global_position
	for arr in [player.ctl, player.aim]: arr[1].global_basis = Basis.looking_at(tgt - o)
	await frames(3); player.aim[1].f.trigger = 1.0; await frames(4); player.aim[1].f.trigger = 0.0; await frames(4); print("VR click -> state ", state, " ", mission.name)
	while not (state == "brief" and panel.box.get_child(panel.box.get_child_count()-1).get_child(0).disabled == false): await frames(1)
	await snap("vbrief"); _go(); await secs(1.4)
	reach(1, player.nozzle.global_position + Vector3(0,0.1,0)); print("nozzle at ", player.nozzle.global_position, " me ", player.global_position); await frames(2); player.ctl[1].f.grip = 1.0; await frames(3); print("VR nozzle hand ", player.nozzle_owner)
	hand(1, Vector3(0.12,1.25,-0.35), Vector3(0.1,0,0)); hand(0, Vector3(0.05,1.33,-0.52), Vector3(0,0,-1.2)); player.head.rotation.x = -0.35; player.ctl[0].f.grip = 1.0; await frames(5); await snap("vhold")
	hand(0, Vector3(-0.12,1.32,-0.33), Vector3(0.5,0.9,0.0)); player.ctl[0].f.grip = 0.0; await frames(12); await snap("vwrist")
	player.ctl[1].f.trigger = 1.0; player.head.rotation.x = 0.0; await secs(1.0); print("flow ", player.flow); player.ctl[1].bt.ax_button = true; await frames(3); player.ctl[1].bt.ax_button = false; await secs(0.6); print("pattern ", player.pattern); await snap("vwater")
	player.ctl[1].f.trigger = 0.0; player.ctl[1].f.grip = 0.0; await frames(3); print("VR dropped ", player.nozzle_owner, " at ", player.nozzle.global_position)
	reach(1, player.axe.global_position + Vector3(0,-0.1,0)); await frames(2); player.ctl[1].f.grip = 1.0; await frames(3); print("VR axe ", player.held)
	reach(0, player.tic.global_position + Vector3(0,0.08,0)); await frames(2); player.ctl[0].f.grip = 1.0; await frames(3); print("VR tic ", player.held)
	hand(0, Vector3(-0.08,1.42,-0.38), Vector3.ZERO); hand(1, Vector3(0.25,1.3,-0.4), Vector3(0.2,0,0)); await secs(0.3); await snap("vtools")
	# door: swing the axe at a locked one, then pull an unlocked one by hand
	var d: Door = house.doors[0]; d.locked = true
	body(Vector3(d.global_position.x, 0.35, d.global_position.z + 0.95), 0.0); await secs(0.2)
	for i in 3:
		for k in 7: hand(1, Vector3(0.1, 1.55 - k*0.03, -0.05 - k*0.075), Vector3(0.9 - k*0.3,0,0)); await get_tree().process_frame
		await secs(0.4)
	print("VR forced ", d.broken, " open ", d.open)
	player.ctl[1].f.grip = 0.0; player.ctl[0].f.grip = 0.0; await frames(3)
	d = house.doors[4]; body(Vector3(d.global_position.x, 0.1, d.global_position.z) + (Vector3(0,0,-0.75) if d.axis == 2 else Vector3(-0.75,0,0)), PI); await secs(0.2)
	await door_test(d)
	await quick_test()
	await crouch_test()
	var v: Victim = victims[0]; body(v.global_position + Vector3(0.7,0.05,0), PI*0.5); player.head.position.y = 1.0; await secs(0.3); reach(1, v.chest()); await frames(2); player.ctl[1].f.grip = 1.0; await frames(3); print("VR carry ", player.carrying != null); player.ctl[1].f.grip = 0.0; player.head.position.y = 1.68; hand(1, Vector3(0.25,1.2,-0.3), Vector3.ZERO); await secs(0.3); await snap("vcarry")
	body(street.triage_pos + Vector3(-1.2,0.1,0), 0.0); await secs(0.5); print("VR saved ", saved)
	body(Vector3(house.gas_valve().x + 0.6, 0.1, house.gas_valve().z), PI*0.5); gas_on = true; await frames(2); reach(1, house.gas_valve()); player.ctl[1].f.grip = 1.0; await secs(2.2); print("VR gas on ", gas_on); player.ctl[1].f.grip = 0.0
	player.ctl[0].v.primary = Vector2(0, 1); var p0 := player.global_position; await secs(1.0); print("VR walked ", p0.distance_to(player.global_position)); player.ctl[0].v.primary = Vector2.ZERO
	var h0 := player._head_yaw(); player.ctl[1].v.primary = Vector2(1, 0); await secs(0.2); player.ctl[1].v.primary = Vector2.ZERO; print("VR turned ", rad_to_deg(player._head_yaw() - h0))
	player.head.position += Vector3(0.4, 0, 0); await secs(0.3); print("VR body follows ", (player.head.global_position - player.global_position) * Vector3(1,0,1))
	player.ctl[0].bt.menu_button = true; await frames(4); player.ctl[0].bt.menu_button = false; print("VR pause ", state); await snap("vpause")
	get_tree().quit()
func drive():
	if a.has("clut"): Missions.clutter_override = float(a.clut)
	if vr: await drive_vr(); return
	if a.do == "loud": await loud(); return
	if a.do == "draft": await draft(); return
	if a.do == "pad": await pad_run(); return
	if a.do == "seat": await seat(); return
	if a.do == "nozzle": await nozzle(); return
	if a.do == "hud": await hud_shots(); return
	if a.do == "press": await press(); return
	if a.do == "goals": await goals(); return
	if a.do == "people": await people_test(); return
	if a.do == "look": await look_plan(); return
	if a.do == "stair": await stair_test(); return
	if a.do == "audio": await audio_test(); return
	if a.do == "dept": await dept_test(); return
	if a.do == "inside": await caught_inside(); return
	if a.do == "spot": await spot(); return
	if a.do == "crew": await crew_test(); return
	if a.do == "cool": await cool(); return
	if a.do == "dark": await dark(); return
	if a.do == "bot": await bot(); return
	while state != "menu": await frames(1)
	await secs(1.2); await snap("menu")
	panel.help(); await frames(3); await snap("help")
	await start(int(a.mission)); await frames(3); await snap("brief"); stat("ready")
	_go(); await secs(1.6); await snap("start"); stat("go")
	var d: Door = house.doors[0]
	player.global_position = Vector3(d.global_position.x, 0.4, d.global_position.z + 1.25); await secs(0.5); aim(d.centre()); await secs(0.3); await snap("door"); print("prompt ", player.prompt)
	if d.locked:
		player._desk_use(); player._desk_tool("axe"); 
		for i in 3: player._axe_ray(); await secs(0.35)
		await snap("forced"); player.nozzle.global_position = player.global_position; player._desk_tool("nozzle")
	else: player._desk_use()
	await secs(1.0); stat("open"); print("nozzle ", player.nozzle_owner, " door ", d.open)
	player.global_position = d.global_position + Vector3(0, 0.1, -0.9); player.crouch = 1.0; await secs(0.4)
	aim(house.origin + Vector3(mission.fire[0], 1.2, mission.fire[2])); await secs(0.5); await snap("inside"); stat("inside")
	player._desk_tool("tic"); await secs(0.6); await snap("tic")
	player.nozzle.global_position = player.global_position; player._desk_tool("nozzle")
	player.auto_fire = true; player.pattern_t = 1.0
	for i in 5: 
		await secs(4.0); stat("spray")
		if sim.clusters.size() > 0: aim(sim.clusters[0][0] + Vector3(0,0.6,0))
		if i == 0: await snap("spray")
	await snap("after"); player.auto_fire = false
	var v: Victim = victims[0]; var g := v.global_position
	player.global_position = g + Vector3(0.9, 0.1, 0.0); await secs(0.4); aim(v.chest()); await secs(0.2); await snap("victim"); print("prompt ", player.prompt)
	player._desk_use(); await secs(0.4); stat("lift"); await snap("lift")
	player.global_position = street.triage_pos + Vector3(-2.6, 0.1, -0.4); aim(street.triage_pos); await secs(0.4); await snap("mat")
	player.global_position = street.triage_pos + Vector3(-1.2, 0.1, 0); await secs(0.8); stat("mat"); await snap("rescued")
	for s in ["hydrant", "air", "gas", "fan"]: station_done(s)
	await secs(0.5); player.global_position = Vector3(5.0, 0.1, 13.2); aim(street.hydrant_pos + Vector3(-1.5,0,1.0)); await secs(0.4); await snap("hydrant")
	pause(); await frames(3); await snap("pause"); _resume(); await frames(3)
	finish("command"); await secs(1.2); await snap("results"); stat("end")
	get_tree().quit()

func clear(p: Vector3, q: Vector3) -> bool:
	var r := PhysicsRayQueryParameters3D.create(p, q, 1); var h := get_world_3d().direct_space_state.intersect_ray(r)
	return h.is_empty() or h.position.distance_to(q) < 0.9
func bot():
	var cold := 0.0
	Engine.time_scale = 2.0
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.0); player.hp = 1.0
	for d in house.doors: if d.kind != "garage" and d.position.y < 1.0: d.locked = false; d.set_open(1.0, Vector3(0,0,20))
	player.auto_fire = true
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var last := 0.0; var shots := 0
	while state == "play" and clock < float(a.get("max", "220")):
		if player.heat > 0.85: print('bot retreats at ', int(clock)); player.global_position = Vector3(0,0.1,11); await secs(9.0)
		if gas_on and clock > 20.0: station_done("gas")
		if water_left < 200 and not hydrant_on: station_done("hydrant")
		var tgt := Vector3.ZERO; var best_d := 1e9
		if sim.clusters.size() > 0: tgt = sim.clusters[rng.randi() % mini(3, sim.clusters.size())][0]
		else: # sweep: hottest block
			var hb := 0.0
			for r in house.rooms: for k in 6:
				var q := house.room_point(r.name, rng.randf(), rng.randf(), rng.randf_range(0.4, 2.3)); var tt: float = sim.sample(q).ts
				if tt > hb: hb = tt; tgt = q
		for k in 60:
			var r: Dictionary = house.rooms[rng.randi() % house.rooms.size()]
			var q := house.room_point(r.name, rng.randf_range(0.15,0.85), rng.randf_range(0.15,0.85), 0.05); var dd := q.distance_to(tgt)
			if dd > 1.6 and dd < 4.5 and clear(q + Vector3(0,0.9,0), tgt) and dd < best_d: best_d = dd; player.global_position = q
		player.crouch = 1.0; player.pattern_t = float(a.get("pat", "-1")) if a.has("pat") else (1.0 if rng.randf() < 0.5 else 0.0)
		for k in 3: aim(tgt + Vector3(rng.randf_range(-0.7,0.7), rng.randf_range(-0.2,0.8), rng.randf_range(-0.7,0.7))); await secs(0.5)
		if clock - last > 12.0: last = clock; stat("bot"); 
		if clock > 25.0 and shots == 0: shots = 1; await snap("bot25")
		cold = 0.0 if sim.burn_cells > 0 else cold + 1.5
		if clock > 30.0 and cold > 12.0: print("BOT fire out at ", clock - cold); break
	stat("bot end"); print("windows broken ", _broken(), " vents ", house.vents, " used ", _used); await secs(2.5); await snap("botend"); get_tree().quit()

var pk := -99.0; var pk_t := {}
func _process(dt):
	super(dt)
	var v := maxf(AudioServer.get_bus_peak_volume_left_db(0,0), AudioServer.get_bus_peak_volume_right_db(0,0)); pk = maxf(pk, v)
	if a.do == "loud" and house and state == "play":
		var s := int(clock); pk_t[s] = maxf(pk_t.get(s, -99.0), v)
func loud():
	while state != "menu": await frames(1)
	await secs(1.0); print("LOUD menu peak dB ", pk)
	await start(2); _go(); await secs(6.0); print("LOUD arrival ", pk_t)
	pk = -99.0; for i in 6: sfx.play_at("boom", player.head.global_position + Vector3(0,0,-1), 4.0); sfx.play_at("glass", player.head.global_position, 4.0)
	await secs(1.5); print("LOUD six blasts at arm's length ", pk); get_tree().quit()

func draft():
	while state != "menu": await frames(1)
	await start(3); _go(); await secs(2.0); stat("sealed"); var d: Door = house.doors[3]; print("DRAFT behind door ", sim.sample(d.global_position + Vector3(0,1.6,-1.0)), " vents ", house.vents, " broken ", _broken())
	player.global_position = d.global_position + Vector3(-1.4, 0.1, 0.7); player.crouch = 1.0; await secs(1.0); aim(d.centre()); await secs(0.8); await snap("d0"); print("DRAFT caption ", cap_label.text, _radio)
	d.use(player.global_position); var top := 0.0; var t0 := clock
	for i in 11:
		await secs(1.0); top = maxf(top, sim.flame_total)
		if i in [1,3,6]: await snap("d%d" % i)
		print("DRAFT +%.1f flame %.1f peak %.1f burn %d T %d heat %.2f hp %.2f %s" % [clock-t0, sim.flame_total, top, sim.burn_cells, player.here.t, player.heat, player.hp, cap_label.text])
	get_tree().quit()
func dark():
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(1.3); var i := 0
	for r in ["living", "hall"]:
		player.global_position = house.room_point(r, 0.5, 0.5, 0.1); player.auto_fire = true; await secs(2.5 if r == "hall" else 5.0); await snap("std_" + r); stat(r)
		player.crouch = 1.0; await secs(1.0); player.crouch = 1.0
	get_tree().quit()
func nozzle(): # the 64 clicks, the hydraulics, and what the water takes out of the fire
	while state != "menu": await frames(1)
	await start(0); _go(); await secs(1.0)
	var r: Vector3 = house.room_point("living", 0.75, 0.75, 0.1); player.global_position = r; player.crouch = 1.0; player.hp = 1.0
	print("HYD line %.1f m bends %d" % [hose.length, hose.bends])
	for c in [0, 16, 32, 48, 63]:
		player.pattern_t = float(c) / 63.0; player.auto_fire = true
		await secs(0.7); player.hp = 1.0; player.air_l = Player.BOTTLE
		print("CLICK %2d of 64  half %4.1f deg  %4.0f L/min  %4.1f bar  push %3.0f N  drop %4.1f mm  reach %4.1f m" % [Stream.click(player.pattern_t), rad_to_deg(Stream.half(player.pattern_t)), player.lpm, player.bar, player.push, Stream.droplet(player.pattern_t, player.bar), Stream.speed(player.pattern_t, player.bar) * 0.6])
	player.auto_fire = false
	for pat in [0.0, 0.45, 1.0]:
		await start(0); _go(); await secs(1.2)
		var tgt: Vector3 = sim.clusters[0][0] if sim.clusters.size() > 0 else r
		var bd := 0.0
		for rm in house.rooms: for k in 25:
			var q := house.room_point(rm.name, 0.15 + 0.17 * (k % 5), 0.15 + 0.17 * (k / 5), 0.1)
			var dd := q.distance_to(tgt)
			if dd > bd and dd < 4.0 and clear(q + Vector3(0, 1.0, 0), tgt): bd = dd; player.global_position = q
		player.crouch = 1.0; player.hp = 1.0
		for k in 8: aim(tgt); await secs(0.2)
		var w0 := water_left; var c0 := sim.burn_cells
		print("WATER click %2d from %.1f m: cells %d gas %4.0f" % [Stream.click(pat), bd, c0, sim.sample(tgt).t])
		player.pattern_t = pat; player.auto_fire = true
		for i in 12:
			await secs(0.5); player.hp = 1.0; player.air_l = Player.BOTTLE; aim(tgt)
			if i % 3 == 2:
				var s2: Dictionary = sim.sample(tgt)
				print("   t+%.0fs cells %4d gas %4.0f burn %.2f steam %.2f CO %.3f used %3.0f L" % [(i + 1) * 0.5, sim.burn_cells, s2.t, s2.burn, s2.w, s2.co, w0 - water_left])
		player.auto_fire = false
		await secs(2.0)
		print("   after: cells %d  room %4.0f C  heat on me %.2f" % [sim.burn_cells, sim.sample(tgt).t, player.heat])
	get_tree().quit()
func crew_test():
	while state != "menu": await frames(1)
	await start(int(a.get("mission", 1))); _go(); await secs(1.2)
	print("CREW at ", snappedf(crew.global_position.distance_to(player.global_position), 0.1), " job ", crew.job)
	player.global_position = house.room_point("hall", 0.5, 0.5, 0.1); await secs(4.0)
	print("CREW follows: ", snappedf(crew.global_position.distance_to(player.global_position), 0.1), " m away")
	var up: Vector3 = house.room_point(str(a.get("to", "main bedroom")), 0.5, 0.5, 0.1)
	player.global_position = up
	for w in 14:
		await secs(1.0)
		print("  follow %2d at %s next %s job %s path %d flight %s storey %d" % [w, str(crew.global_position.snapped(Vector3(0.1, 0.1, 0.1))), str(crew._path[crew._pi].snapped(Vector3(0.1, 0.1, 0.1)) if crew._pi < crew._path.size() else Vector3.ZERO), crew.job, crew._path.size(), "-" if crew._fl.is_empty() else str(crew._fl[1].snapped(Vector3(0.1, 0.1, 0.1))), crew._storey(crew.global_position.y)])
		if crew.global_position.distance_to(up) < 4.0: break
	var mp: RID = crew.agent.get_navigation_map()
	for fl in house.flights:
		var lay: int = 1 << (crew._storey(fl[0].y) + house.below)
		var p2: PackedVector3Array = NavigationServer3D.map_get_path(mp, fl[0], up, true, lay)
		print("FLIGHT foot %s head %s  layer %d  path to target %d points, ends %s" % [str(fl[0].snapped(Vector3(0.1, 0.1, 0.1))), str(fl[1].snapped(Vector3(0.1, 0.1, 0.1))), lay, p2.size(), str(p2[p2.size() - 1].snapped(Vector3(0.1, 0.1, 0.1))) if p2.size() > 0 else "-"])
	print("TARGET ", str(up.snapped(Vector3(0.1, 0.1, 0.1))))
	var near: Vector3 = NavigationServer3D.map_get_closest_point(mp, up)
	print("NAV flights ", house.flights.size(), "  target ", str(up.round()), " closest navmesh ", str(near.round()), " gap %.1f" % near.distance_to(up))
	print("NAV path up: ", NavigationServer3D.map_get_path(mp, crew.global_position, up, true).size(), " points, link count ", NavigationServer3D.map_get_links(mp).size())
	print("CREW upstairs with me: ", snappedf(crew.global_position.y, 0.1), " after following")
	crew.order("search")
	for b in 10:
		await secs(3.0)
		var rn: String = house.rooms[crew._room].name if crew._room >= 0 else "-"
		var vd := 99.0
		for v in victims: if v.state == "down": vd = minf(vd, v.global_position.distance_to(crew.global_position))
		print("  crew %-8s room %-14s at %s  nearest down %.1f m  saved %d  reach %s path %d" % [crew.job, rn, str(crew.global_position.round()), vd, saved, str(crew.agent.is_target_reachable()), crew.agent.get_current_navigation_path().size()])
		if saved > 0 and crew.job == "with": break
	crew.order("up"); print("CREW pump ", pump_bar, " -> tip ", snappedf(player.bar, 0.1))
	crew.order("down"); crew.order("down"); print("CREW pump ", pump_bar)
	crew.order("with"); await secs(2.0); print("CREW back ", crew.job)
	print("BODY work %.0f L/min air %.0f L (%.0f min) skin %.1f effort %.2f" % [player.work, player.air_l, player.air_l / maxf(player.work, 8.0), player.skin, player.effort])
	get_tree().quit()


## Pictures of the new nozzle dial, the radio list and the gauges.
func hud_shots() -> void:
	while state != "menu": await frames(1)
	await start(0); _go(); await secs(1.2)
	var p := player
	p.global_position = house.room_point("living", 0.5, 0.6, 0.1)
	p.crouch = 1.0
	await secs(1.0)
	p.turn_nozzle(1); p.turn_nozzle(1)
	await secs(0.5)
	print("HUD dial click ", Stream.click(p.pattern_t), " visible ", dial.visible, " alpha %.2f" % dial.modulate.a)
	await snap("hud_dial")
	for i in 22: p.turn_nozzle(1)
	await secs(0.4)
	print("HUD dial after sweep click ", Stream.click(p.pattern_t))
	await snap("hud_fog")
	_radio_menu(true)
	await secs(0.5)
	print("HUD radio open ", crew.open, " pick ", crew.pick)
	await snap("hud_radio")
	crew.pick = 1
	await secs(0.4)
	await snap("hud_radio2")
	_radio_menu(false)
	p.auto_fire = true
	await secs(2.0)
	print("HUD line %d/64  %.1f bar  %d L/min  push %d N  air %d L (%d min)" % [Stream.click(p.pattern_t), p.bar, p.lpm, p.push, p.air_l, p.air_l / maxf(p.work, 18.0)])
	await snap("hud_gauges")


## A glamour set: every scene twice, with the HUD and without.
func press() -> void:
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(2.2)
	var p := player
	# outside at night, the house already going
	p.global_position = street.truck_xf.origin + Vector3(3.4, 0.0, -2.4)
	aim(house.origin + Vector3(0.6, 2.2, 0))
	await secs(2.5)
	await pair("street")
	# at the front door
	p.global_position = house.origin + Vector3(0.0, 0.0, 7.2)
	aim(house.origin + Vector3(0.0, 1.6, 2.0))
	await secs(1.5)
	await pair("door")
	# the living room alight, from the near corner of the hall
	var hp: Vector3 = house.room_point("hall", 0.62, 0.72, 0.1)
	p.global_position = hp
	p.crouch = 1.0
	await secs(1.2)
	var seat: Vector3 = sim.clusters[0][0] if sim.clusters.size() > 0 else hp
	for k in 10: aim(seat); await secs(0.15)
	await secs(2.0)
	await pair("burning")
	# straight stream into the seat of it
	p.pattern_t = 0.0
	p.auto_fire = true
	await secs(2.2)
	await pair("stream")
	# and wide open to fog
	for i in 40: p.turn_nozzle(1)
	await secs(1.8)
	await pair("fog")
	await secs(3.0)
	await pair("steam")
	p.auto_fire = false
	# the thermal camera
	p.tool = "tic"
	await secs(1.5)
	await pair("thermal")
	p.tool = "nozzle"
	# somebody on the floor
	var who: Victim = null
	for v in victims:
		if v.state == "down": who = v; break
	if who:
		p.global_position = who.global_position + Vector3(1.4, 0, 1.4)
		p.crouch = 1.0
		aim(who.global_position + Vector3(0, 0.3, 0))
		await secs(1.5)
		await pair("found")
		p.crouch = 0.0
		p.carrying = who
		who.pick_up(p)
		await secs(1.0)
		aim(p.head.global_position + Vector3(0, -0.2, 0) - p.head.global_basis.z * 3.0)
		await secs(1.2)
		await pair("carry")
		p.carrying = null
		who.put_down(level, who.global_position, 0.0, false)
	# the partner bringing someone out
	p.global_position = house.room_point("main bedroom", 0.5, 0.5, 0.1)
	for w in 16:
		await secs(1.0)
		if crew.global_position.distance_to(p.global_position) < 4.5: break
	crew.order("search")
	for b in 45:
		await secs(1.0)
		if crew.carrying != null: break
	if crew.carrying != null:
		await secs(2.0)
		p.global_position = crew.global_position + crew.global_basis.z * 2.8 + Vector3(0, 0.0, 0)
		p.crouch = 0.0
		aim(crew.global_position + Vector3(0, 1.1, 0))
		await secs(1.2)
		await pair("rescue")
	print("PRESS done, crew carried ", crew.carrying != null)


## One scene, saved twice: clean, then with the gauges.
func pair(n: String) -> void:
	hud.visible = false
	await secs(0.25)
	await snap(n)
	hud.visible = true
	await secs(0.25)
	await snap(n + "_hud")


## What is that white shape at the bottom right?
func spot() -> void:
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(2.0)
	var p := player
	hud.visible = false
	p.global_position = house.room_point("hall", 0.5, 0.5, 0.1)
	p.crouch = 1.0
	await secs(1.0)
	var eye: Vector3 = p.head.global_position
	for nm in ["right", "down", "downright"]:
		var d := Vector3(1, 0, 0)
		if nm == "down": d = Vector3(0, -1, 0.2)
		if nm == "downright": d = Vector3(0.8, -0.7, 0.2)
		aim(eye + d.normalized() * 3.0)
		await secs(0.6)
		await snap("spot_" + nm)
	# what is actually there?
	var space := get_world_3d().direct_space_state
	for ang in [-35, -20, 0, 20, 35]:
		var dir := Vector3(0.8, -0.6, 0.2).normalized().rotated(Vector3.UP, deg_to_rad(ang))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 4.0)
		var r := space.intersect_ray(q)
		if r: print("SPOT %4d deg hits %s at %.2f m" % [ang, str(r.collider.name), eye.distance_to(r.position)])
	print("SPOT lamp ", p.lamp_on if "lamp_on" in p else "?", " tool ", p.tool_name if "tool_name" in p else "?")


## Each kind of call ends the way it should.
func goals() -> void:
	while state != "menu": await frames(1)
	# nobody inside: the call is the building
	await start(5); _go(); await secs(1.0)
	print("GOAL empty: goal %s people %d word %s" % [goal, victims.size(), goal_word()])
	# the clock runs out
	await start(7); _go(); await secs(1.0)
	print("GOAL wind: limit %.0f s" % limit)
	clock = limit - 2.0
	await secs(4.0)
	print("GOAL wind after the clock: state %s head %s" % [state, _last_head])
	# the building goes, and you are outside
	await start(6); _go(); await secs(1.5)
	print("GOAL written: goal %s people %d collapse_at %.2f" % [goal, victims.size(), float(mission.collapse_at)])
	player.global_position = Vector3(2.0, 0.05, 13.0)
	player.inside = false
	await secs(0.4)
	collapse = 1.5
	await secs(3.5)
	print("GOAL written, out in time: state %s head %s" % [state, _last_head])


## Caught in it when the building comes down.
func caught_inside() -> void:
	while state != "menu": await frames(1)
	await start(6); _go(); await secs(1.5)
	player.global_position = house.room_point("living", 0.5, 0.5, 0.1)
	player.inside = true
	await secs(0.5)
	collapse = 1.5
	await secs(3.5)
	print("GOAL written, still inside: state %s head %s" % [state, _last_head])


## What the budget buys, and that it reaches the fire.
func dept_test() -> void:
	while state != "menu": await frames(1)
	dept = Dept.fresh()
	await start(0); _go(); await secs(1.2)
	print("DEPT start: rank %s money %d" % [Dept.rank_name(int(dept.xp)), int(dept.money)])
	print("  old kit: bottle %d L  tank %d L  pump max %.0f bar  K %.0f  loss %.7f  heat x%.2f  work x%.2f  mate %s" % [player.bottle, tank_size, pump_max, Stream.k, Stream.loss, player.kit_heat, player.kit_work, crew2 != null])
	player.pattern_t = 0.0
	player.auto_fire = true
	await secs(1.2)
	print("  old line: %.1f bar at the tip, %d L/min, %.0f N of kick" % [player.bar, player.lpm, player.push])
	player.auto_fire = false
	# a well-funded station
	dept.money = 90000
	dept.xp = 12000
	for u in Dept.kit(): _buy(u.id)
	print("DEPT after buying all: money %d owned %s" % [int(dept.money), str(dept.owned)])
	state = "menu"
	await start(0); _go(); await secs(1.2)
	print("  new kit: bottle %d L  tank %d L  pump max %.0f bar  K %.0f  loss %.7f  heat x%.2f  work x%.2f  mate %s" % [player.bottle, tank_size, pump_max, Stream.k, Stream.loss, player.kit_heat, player.kit_work, crew2 != null])
	player.pattern_t = 0.0
	player.auto_fire = true
	await secs(1.2)
	print("  new line: %.1f bar at the tip, %d L/min, %.0f N of kick" % [player.bar, player.lpm, player.push])
	pump_bar = pump_max
	await secs(1.0)
	print("  at %.0f bar on the pump: %.1f bar at the tip, %d L/min" % [pump_bar, player.bar, player.lpm])
	player.auto_fire = false
	for g0 in ["both", "fire", "rescue"]:
		var r: Dictionary = Dept.reward(g0, 1.0, 0.8, 2, "clear", 0.7)
		var bad: Dictionary = Dept.reward(g0, 0.0, 0.1, 2, "lost", 0.2)
		print("  pay %-7s good $%d / %d xp   poor $%d / %d xp" % [g0, int(r.pay), int(r.xp), int(bad.pay), int(bad.xp)])


## Where the people are, and what the air is doing to them.
func people_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(0.5)
	for i in house.doors.size():
		var d: Door = house.doors[i]
		print("DOOR %2d %-9s at %s open %.2f" % [i, d.kind, str(d.global_position.round()), d.open])
	for pt in [["hall", Vector3(1.8, 1.8, 0.0)], ["landing 1", Vector3(1.8, 4.0, 0.0)], ["landing 2", Vector3(1.8, 6.2, 0.0)], ["dining", Vector3(-1.5, 1.8, -0.4)]]:
		var sp: Dictionary = sim.sample(pt[1])
		print("AIR %-10s T %4.0f smoke %.2f" % [pt[0], sp.t, sp.s])
	for v in victims:
		var s0: Dictionary = sim.sample(v.chest())
		print("WHO %-18s room %-14s at %s  T %.0f  smoke %.2f  O2 %.2f  CO %.3f" % [v.label, v.room, str(v.global_position.round()), s0.t, s0.s, s0.o, s0.co])
	for k in int(a.get("laps", 8)):
		await secs(float(a.get("every", 5.0)))
		var line := "t%3.0f burn %4d " % [clock, sim.burn_cells]
		for v in victims:
			var s1: Dictionary = sim.sample(v.chest())
			line += "| %s hp %.2f T %3.0f s %.2f CO %.3f " % [v.label.substr(4, 8), v.hp, s1.t, s1.s, s1.co]
		print(line)


## A look around a new plan, floor by floor, to check the geometry holds up.
func look_plan() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.5)
	player.global_position = street.truck_xf.origin + Vector3(3.0, 0.0, -2.0)
	aim(house.origin + Vector3(house.size.x * 0.5, house.fh, house.size.y * 0.4))
	await secs(1.2)
	await snap("out")
	for r in rooms_to_see():
		var q: Vector3 = house.room_point(r, 0.5, 0.5, 0.0)
		player.global_position = q + Vector3(0, 0.02, 0)
		aim(q + Vector3(1.6, 1.3, 0.6))
		await secs(0.8)
		await snap(r.replace(" ", "_").replace("'", ""))


func rooms_to_see() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for r in house.rooms:
		var k: String = "%d" % r.floor
		if not seen.has(k): seen[k] = 0
		if seen[k] < 2:
			seen[k] += 1
			out.append(r.name)
	return out


## Walks the real controller up every flight in the house and says whether it
## arrived. A flight you cannot climb is not a stair.
var _rms := {}

## The loudness of a stream's own samples, so the meter measures the real thing
## and not just the fader position.
func rms_of(st: AudioStream) -> float:
	var key: String = st.resource_path
	if _rms.has(key): return _rms[key]
	var w := st as AudioStreamWAV
	var d: PackedByteArray = w.data
	var n: int = d.size() / 2
	var acc := 0.0
	var i := 0
	while i < n:
		var v: int = d.decode_s16(i * 2)
		acc += float(v) * float(v)
		i += 7                                  # every seventh sample is plenty
	var r: float = sqrt(acc / maxf(1.0, float(n) / 7.0)) / 32768.0
	_rms[key] = r
	return r


func g_origin() -> Vector3: return house.origin


func stair_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.5)
	player.hp = 1.0
	for d in house.doors: d.locked = false; d.set_open(1.0, Vector3(0, 0, 20))
	Engine.time_scale = 3.0
	print("STAIR plan %s floors %d below %d fh %.2f flights %d" % [house.plan.get("name", a.mission), house.floors, house.below, house.fh, house.flights.size()])
	var ok := 0
	for i in house.flights.size():
		var f: Array = house.flights[i]
		var foot: Vector3 = f[0]
		var head: Vector3 = f[1]
		player.nozzle_owner = -1
		player.slung = false
		player.global_position = foot + Vector3(0, 0.25, 0)
		player.velocity = Vector3.ZERO
		await secs(0.8)
		var y0 := player.global_position.y
		aim(Vector3(head.x, foot.y + 1.2, head.z))
		await key_hold(KEY_W, true)
		var best := y0
		var stuck := 0.0
		var why := "ran out of time"
		for k in 400:
			await frames(4)
			if k in [4, 20, 120]:
				var touch := ""
				for c in player.get_slide_collision_count():
					var cc := player.get_slide_collision(c)
					touch += " n(%.2f,%.2f,%.2f)" % [cc.get_normal().x, cc.get_normal().y, cc.get_normal().z]
				print("  f%d k%d y %.2f z %.2f spd %.2f floor %s fn %.2f hh %.2f%s" % [i, k, player.global_position.y, player.global_position.z, player.velocity.length(), player.is_on_floor(), player.get_floor_normal().y, player.head.position.y, touch])
			var y: float = player.global_position.y
			if y > best + 0.02: best = y; stuck = 0.0
			else: stuck += 1.0
			if stuck > 90.0: why = "no progress"; break
			if player.global_position.distance_to(head) < 0.8: why = "arrived"; break
		await key_hold(KEY_W, false)
		var p: Vector3 = player.global_position
		if p.distance_to(head) > 1.8:
			var ahead: Vector3 = (Vector3(head.x, p.y, head.z) - p).normalized()
			for hgt in [0.1, 0.5, 1.0, 1.5]:
				var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, hgt, 0), p + Vector3(0, hgt, 0) + ahead * 1.2, 1)
				rq.exclude = [player.get_rid()]
				var h := get_world_3d().direct_space_state.intersect_ray(rq)
				if h:
					var desc := ""
					var sh: Node = h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape))
					if sh is CollisionShape3D and sh.shape is BoxShape3D:
						desc = " box c(%.2f,%.2f,%.2f) s(%.2f,%.2f,%.2f)" % [sh.global_position.x, sh.global_position.y, sh.global_position.z, sh.shape.size.x, sh.shape.size.y, sh.shape.size.z]
					print("    blocked at +%.1f by %s at z %.2f y %.2f n(%.0f,%.0f,%.0f)%s" % [hgt, h.collider.name, h.position.z, h.position.y, h.normal.x, h.normal.y, h.normal.z, desc])
					print("    house origin %.2f,%.2f,%.2f  player x %.2f" % [g_origin().x, g_origin().y, g_origin().z, p.x])
		var climbed: float = p.y - y0
		var want: float = head.y - foot.y
		var got: bool = climbed > want - 0.3 and p.distance_to(head) < 1.8
		if got: ok += 1
		print("STAIR %d foot %.2f -> head %.2f  climbed %.2f of %.2f  ended (%.2f, %.2f, %.2f) %s (%s)" % [i, foot.y, head.y, climbed, want, p.x, p.y, p.z, "OK" if got else "STUCK", why])
		await snap("flight%d" % i)
		# and what you can see from the head of it
		player.global_position = head + Vector3(0, 0.25, 0)
		await secs(0.6)
		var under := PhysicsRayQueryParameters3D.create(head + Vector3(0, 0.3, 0), head - Vector3(0, 2.5, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(under)
		print("STAIR %d landing %s" % [i, ("floor at %.2f" % hit.position.y) if hit else "NOTHING UNDER IT"])
		aim(head + Vector3(0.1, 1.0, 0.1))
		await secs(0.4)
		await snap("head%d" % i)
	print("STAIR %d of %d climbable" % [ok, house.flights.size()])
	get_tree().quit()


## Watches the mix while the fire runs: which voices are up, what the room is
## doing, and that nothing is left screaming into the limiter.
func audio_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.0)
	player.hp = 1.0
	var names := ["World", "Close", "Radio", "Ui"]
	for n in names:
		var i := AudioServer.get_bus_index(n)
		var fx: Array = []
		for k in AudioServer.get_bus_effect_count(i): fx.append(AudioServer.get_bus_effect(i, k).get_class().replace("AudioEffect", ""))
		print("BUS %-6s idx %d send %s  %s" % [n, i, AudioServer.get_bus_send(i), ", ".join(fx)])
	print("BUS Master effects %d  limiter ceiling %.1f" % [AudioServer.get_bus_effect_count(0), (AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter).ceiling_db])
	print("SOUNDS bank %d  takes %s" % [sfx.bank.size(), sfx.takes.keys()])
	for d in house.doors: if d.kind != "garage" and d.position.y < 1.0: d.locked = false; d.set_open(1.0, Vector3(0, 0, 20))
	player.auto_fire = true
	Engine.time_scale = 3.0
	var seen := {}
	var worst := -99.0
	for t in 10:
		var tgt := player.global_position
		if sim.clusters.size() > 0: tgt = sim.clusters[0][0]
		if t == 4: player.global_position = tgt + Vector3(1.6, 0.0, 1.6)
		aim(tgt)
		await secs(2.0)
		var live: Array = []
		var power := 0.0
		var ear: Vector3 = player.head.global_position
		for src in [sfx.loops, sfx.fire_bed]:
			for k in src:
				var pl = src[k]
				if not pl.playing: continue
				if pl.volume_db > -42.0: live.append("%s%.0f" % [k, pl.volume_db]); seen[k] = true
				var g: float = db_to_linear(pl.volume_db + AudioServer.get_bus_volume_db(AudioServer.get_bus_index(pl.bus))) * rms_of(pl.stream)
				if pl is AudioStreamPlayer3D: g *= minf(1.0, pl.unit_size / maxf(0.6, ear.distance_to(pl.global_position)))
				power += g * g
		for pl in sfx.fire_far:
			if not pl.playing: continue
			var g: float = db_to_linear(pl.volume_db + AudioServer.get_bus_volume_db(AudioServer.get_bus_index(pl.bus))) * rms_of(pl.stream) * minf(1.0, pl.unit_size / maxf(0.6, ear.distance_to(pl.global_position)))
			power += g * g
		var bus: float = linear_to_db(maxf(sqrt(power), 1e-6))
		worst = maxf(worst, bus)
		var vb: AudioEffectReverb = sfx._verb
		print("MIX t%3.0f in %s room %.2f/%.2f/%.2f occl %.2f  bed %.1f dBFS rms | %s" % [
				clock, player.inside, vb.room_size, vb.damping, vb.wet, sfx._occl, bus, " ".join(live)])
	# the loud events, and what they do to the mix
	sfx.deafen(1.0)
	await secs(0.2)
	print("BLAST ring %.2f world %.1f dB cutoff %.0f Hz" % [sfx._ring, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("World")), sfx._muffle.cutoff_hz])
	await secs(3.0)
	print("AFTER ring %.2f world %.1f dB cutoff %.0f Hz" % [sfx._ring, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("World")), sfx._muffle.cutoff_hz])
	print("LOUDEST steady bed %.1f dBFS rms (want under -16; the limiter sits at -9 peak)" % worst)
	print("HEARD %d of %d voices: %s" % [seen.size(), sfx.loops.size() + sfx.fire_bed.size(), seen.keys()])
	get_tree().quit()
