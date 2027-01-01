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
func key_tap(k): await key_hold(k, true); await frames(3); await key_hold(k, false); await frames(4)
func axis(x, v): var e := InputEventJoypadMotion.new(); e.axis = x; e.axis_value = v; Input.parse_input_event(e); await frames(2)
func sel() -> String: var f := get_viewport().gui_get_focus_owner(); return f.get_meta("id") if f and f.has_meta("id") else "-"
func pad_run():
	while state != "menu": await frames(1)
	await secs(1.0); print("PAD before any press ", pad, " ", sel())
	await btn(JOY_BUTTON_DPAD_DOWN); print("PAD first press selects ", sel()); await snap("menu"); var path := []
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT]: await btn(b); path.append(sel())
	print("PAD moves ", path)
	var guard := 0
	while not (sel() in ["dept", "opts", "vol", "help", "quit"]) and guard < 40: await btn(JOY_BUTTON_DPAD_DOWN); guard += 1
	while sel() != "opts" and guard < 60: await btn(JOY_BUTTON_DPAD_RIGHT if sel() == "dept" else JOY_BUTTON_DPAD_LEFT); guard += 1
	print("PAD reached the bottom row and options in ", guard, " presses: ", sel())
	await btn(JOY_BUTTON_A); print("PAD options ", sel(), " back ", panel.back_id); var q0 := quality; await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); await btn(JOY_BUTTON_DPAD_UP); var was := sel(); await btn(JOY_BUTTON_A); print("PAD changed ", was, " ", q0, "->", quality, " still on ", sel()); await snap("opts"); await btn(JOY_BUTTON_A); await btn(JOY_BUTTON_A)
	big_text = true; _apply_options(); await btn(JOY_BUTTON_B); await secs(0.3); print("PAD B goes back ", state, " ", sel())
	pad = true; panel.help(false, true); await frames(3); await snap("help"); await btn(JOY_BUTTON_B)
	await axis(JOY_AXIS_LEFT_Y, -1.0); await axis(JOY_AXIS_LEFT_Y, 0.0)
	guard = 0
	while sel() != "m0" and guard < 40: await btn(JOY_BUTTON_DPAD_UP); guard += 1
	print("PAD back up the list to the first call: ", sel(), " pane shows ", panel._shown_key)
	await btn(JOY_BUTTON_DPAD_RIGHT); print("PAD right goes to the pane: ", sel()); await btn(JOY_BUTTON_DPAD_LEFT); print("PAD left comes back: ", sel())
	while sel() != "m0" and guard < 60: await btn(JOY_BUTTON_DPAD_UP); guard += 1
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
	finish("command"); await secs(1.2); print("PAD results on ", sel()); await snap("results"); leave()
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
	leave()
func cool(): # same view: fire, spray landing, and after
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(1.0)
	var r: Vector3 = house.room_point("living", 0.75, 0.75, 0.1); player.global_position = r; player.crouch = 1.0; player.hp = 1.0; await secs(0.5)
	var tgt: Vector3 = sim.clusters[0][0]; print("COOL target ", tgt, " me ", r); player.pattern_t = float(a.get("fog", "0"))
	for k in 6: aim(tgt); await secs(0.2)
	player.hp = 1.0; await snap("cool0"); print("COOL before ", sim.sample(tgt))
	player.auto_fire = true
	for i in 3: await secs(0.8); player.hp = 1.0; player.heat = 0.2; await snap("cool%d" % (i + 1)); print("COOL spray ", sim.sample(tgt), " hiss ", fx.hiss, " burn ", sim.burn_cells)
	player.auto_fire = false; await secs(2.5); await snap("cool4"); print("COOL after ", sim.sample(tgt)); leave()
func drive_vr():
	fake()
	while state != "menu": await frames(1)
	await secs(1.2); hand(1, Vector3(0.25,1.3,-0.3), Vector3(0.05,-0.45,0)); await frames(3); await snap("vmenu")
	panel.help(); player.head.rotation.y = -0.5; await frames(6); await snap("vhelp"); panel.access(true, 1, false); await frames(6); await snap("vaccess"); panel.help(true); await frames(6); await snap("vqhelp"); panel.menu(Missions.all(), best, volume); player.head.rotation.y = 0.0; await frames(3)
	player.head.rotation.y = 2.6; await secs(1.9); var pf := (panel.global_position - player.head.global_position).normalized().dot(-player.head.global_basis.z); print("VR menu follows ", pf > 0.6); player.head.rotation.y = 0.0; await secs(1.9)
	# click the first card with the laser
	var tgt: Vector3 = panel.quad.global_transform * Vector3(-0.281 * panel.quad.mesh.size.x, 0.336 * panel.quad.mesh.size.y, 0); var o: Vector3 = player.aim[1].global_position
	for arr in [player.ctl, player.aim]: arr[1].global_basis = Basis.looking_at(tgt - o)
	await frames(3); player.aim[1].f.trigger = 1.0; await frames(4); player.aim[1].f.trigger = 0.0; await frames(4); print("VR click -> state ", state, " ", mission.name)
	while not (state == "brief" and panel.find("go") != null and not panel.find("go").disabled): await frames(1)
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
	leave()
func drive():
	if a.has("clut"): Missions.clutter_override = float(a.clut)
	if vr: await drive_vr(); return
	if a.do == "loud": await loud(); return
	if a.do == "draft": await draft(); return
	if a.do == "pad": await pad_run(); return
	if a.do == "seat": await seat(); return
	if a.do == "nozzle": await nozzle(); return
	if a.do == "drop": await drop_test(); return
	if a.do == "hud": await hud_shots(); return
	if a.do == "press": await press(); return
	if a.do == "goals": await goals(); return
	if a.do == "people": await people_test(); return
	if a.do == "cast": await cast_test(); return
	if a.do == "shop": await shop_test(); return
	if a.do == "orders": await orders_test(); return
	if a.do == "walls": await walls_test(); return
	if a.do == "ladder": await ladder_test(); return
	if a.do == "wreck": await wreck_test(); return
	if a.do == "site": await site_test(); return
	if a.do == "grip": await grip_test(); return
	if a.do == "held": await held_test(); return
	if a.do == "carlook":
		await start(int(a.get("mission", 0))); _go(); await secs(0.5)
		sim.running = false
		var mb := MeshBatch.new()
		mb.ext = 1.0
		var cols := [Color(0.5, 0.05, 0.04), Color(0.12, 0.19, 0.3), Color(0.75, 0.76, 0.78)]
		for i in 3:
			mb.at(Transform3D(Basis(Vector3.UP, 0.5 + i * 1.3), Vector3(-5.0 + i * 5.0, 0.02, 9.5)))
			mb.model("car", cols[i])
		level.add_child(mb.instance(Looks.surf))
		player.global_position = Vector3(-7.5, 0.1, 12.5); await frames(3); aim(Vector3(-5.0, 0.7, 9.5)); await frames(8); await snap("car_a")
		player.global_position = Vector3(-1.5, 0.1, 12.8); await frames(3); aim(Vector3(0.0, 0.6, 9.5)); await frames(8); await snap("car_b")
		player.global_position = Vector3(7.5, 0.1, 6.6); await frames(3); aim(Vector3(5.0, 0.6, 9.5)); await frames(8); await snap("car_c")
		leave()
		return
	if a.do == "look": await look_plan(); return
	if a.do == "stair": await stair_test(); return
	if a.do == "fit": await fit_test(); return
	if a.do == "route": await route_test(); return
	if a.do == "nav": await nav_test(); return
	if a.do == "audit": await audit_test(); return
	if a.do == "tour": await tour_test(); return
	if a.do == "audio": await audio_test(); return
	if a.do == "dept": await dept_test(); return
	if a.do == "heavy": await heavy_test(); return
	if a.do == "probe": await probe_test(); return
	if a.do == "layer": await layer_test(); return
	if a.do == "perf": await perf_test(); return
	if a.do == "pull": await pull_test(); return
	if a.do == "doors": await doors_test(); return
	if a.do == "shot": await shot_test(); return
	if a.do == "tap": await tap_test(); return
	if a.do == "well": await well_test(); return
	if a.do == "gunwatch": await gunwatch_test(); return
	if a.do == "menus": await menus_test(); return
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
	leave()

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
	stat("bot end"); print("windows broken ", _broken(), " vents ", house.vents, " used ", _used); await secs(2.5); await snap("botend"); leave()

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
	await secs(1.5); print("LOUD six blasts at arm's length ", pk); leave()

func draft():
	while state != "menu": await frames(1)
	await start(3); _go(); await secs(2.0); stat("sealed"); var d: Door = house.doors[3]; print("DRAFT behind door ", sim.sample(d.global_position + Vector3(0,1.6,-1.0)), " vents ", house.vents, " broken ", _broken())
	player.global_position = d.global_position + Vector3(-1.4, 0.1, 0.7); player.crouch = 1.0; await secs(1.0); aim(d.centre()); await secs(0.8); await snap("d0"); print("DRAFT caption ", cap_label.text, _radio)
	d.use(player.global_position); var top := 0.0; var t0 := clock
	for i in 11:
		await secs(1.0); top = maxf(top, sim.flame_total)
		if i in [1,3,6]: await snap("d%d" % i)
		print("DRAFT +%.1f flame %.1f peak %.1f burn %d T %d heat %.2f hp %.2f %s" % [clock-t0, sim.flame_total, top, sim.burn_cells, player.here.t, player.heat, player.hp, cap_label.text])
	leave()
func dark():
	while state != "menu": await frames(1)
	await start(1); _go(); await secs(1.3); var i := 0
	for r in ["living", "hall"]:
		player.global_position = house.room_point(r, 0.5, 0.5, 0.1); player.auto_fire = true; await secs(2.5 if r == "hall" else 5.0); await snap("std_" + r); stat(r)
		player.crouch = 1.0; await secs(1.0); player.crouch = 1.0
	leave()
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
	leave()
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
	leave()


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


## Everybody who can turn up on a call, lined up on the street in daylight and
## put through every pose, so the models and their joints can be looked at.
## The crew keep the rules you keep. Every physics tick, each crew member's
## trunk is tested against the building: in a wall, in furniture or in a shut
## door is a fault, and so is being on the far side of a locked door that
## nobody has forced. They also have to get the work done. Run with ghost=1
## to see this check fail: that moves them the old way, as points.
var _trace_s := -1
var _deep: Crew = null
var _deep_n := 0
var _wall_bad := 0
var _wall_through := 0
var _wall_seen := {}
var _wall_side := {}
func _wall_tick() -> void:
	if state != "play" or house == null: return
	if _deep != null and _deep_n > 0:
		_deep_n -= 1
		var c: Crew = _deep
		var nx: Vector3 = c._path[c._pi] if c._pi < c._path.size() else c._target
		print("    tick %s pi %d/%d next %s vel %s floor %s fl %s job %s tgt %s" % [str(c.global_position.snapped(Vector3(0.01, 0.01, 0.01))), c._pi, c._path.size(), str(nx.snapped(Vector3(0.01, 0.01, 0.01))), str(c.velocity.snapped(Vector3(0.1, 0.1, 0.1))), c.is_on_floor(), not c._fl.is_empty(), c.job, str(c._target.snapped(Vector3(0.1, 0.1, 0.1)))])
	var space := get_viewport().get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.13
	cap.height = 0.9
	for c: Crew in [crew, crew2]:
		if c == null: continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), c.global_position + Vector3(0, 1.0, 0))
		q.collision_mask = 1
		var hit := space.intersect_shape(q, 2)
		if not hit.is_empty():
			_wall_bad += 1
			var n := str(hit[0].collider.name)
			if not _wall_seen.has(n):
				_wall_seen[n] = true
				print("WALLS %s is inside %s at %s, doing %s%s" % ["crew" if c == crew else "crew2", n, str(c.global_position.snapped(Vector3(0.1, 0.1, 0.1))), c.job, " (on the stairs)" if not c._fl.is_empty() else ""])
		for d: Door in house.doors:
			var rel: Vector3 = d.global_transform.affine_inverse() * (c.global_position + Vector3(0, 1.0, 0))
			var key := [c, d]
			var side := signf(rel.z)
			if d.locked and not d.broken and _wall_side.has(key) and _wall_side[key] != side and side != 0.0 and absf(rel.x) < 1.2 and absf(rel.y) < 2.2:
				_wall_through += 1
				print("WALLS %s went through the locked %s door at %s" % ["crew" if c == crew else "crew2", d.kind, str(d.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
			if side != 0.0: _wall_side[key] = side


func walls_test() -> void:
	while state != "menu": await frames(1)
	Crew.ghost = a.has("ghost")
	dept.owned = ["tic", "era_career", "crew"]
	var which: int = int(a.get("mission", 1))
	await start(which); _go(); await secs(0.5)
	sim.running = not a.has("cold")          # cold=1: the house without the fire, so the walk is the only thing tested
	var locked := 0
	for d: Door in house.doors: if d.locked: locked += 1
	print("WALLS call %d %s: %d doors, %d locked, %d people, crew %s" % [which, mission.id, house.doors.size(), locked, victims.size(), "two" if crew2 else "one"])
	get_tree().physics_frame.connect(_wall_tick)
	player.hp = 1.0
	var lead := func(vs: int) -> void:
		# people on another storey: lead the crew there, as you would, by going there yourself
		var here: int = crew._storey(player.global_position.y)
		if vs == here: return
		var fi: int = (vs - 1 if vs > here else vs) + house.below
		var at: Vector3 = house.flights[fi][1 if vs > here else 0]
		player.global_position = at + Vector3(0, 0.1, 0)
		crew.order("with")
		if crew2: crew2.order("with")
		var w := 0.0
		while w < 45.0:
			await secs(1.0)
			w += 1.0
			player.hp = 1.0; player.burns = 0.0; player.cohb = 0.0; player.skin = 37.0
			if a.has("trace") and int(w) % 4 == 0:
				for c: Crew in [crew, crew2]:
					if c == null: continue
					var hits := []
					for i in c.get_slide_collision_count():
						var o: Object = c.get_slide_collision(i).get_collider()
						var own = o.get_meta("owner_node", null) if o else null
						hits.append("%s%s n%s at %s" % [o.name if o else "?", (" (door " + str(own.get("kind")) + (" locked" if own.get("locked") else "") + ")") if own is Door else "", str(c.get_slide_collision(i).get_normal().snapped(Vector3(0.01, 0.01, 0.01))), str(c.get_slide_collision(i).get_position().snapped(Vector3(0.01, 0.01, 0.01)))])
					var nx: Vector3 = c._path[c._pi] if c._pi < c._path.size() else c._target
					if int(w) == 12:
						for d: Door in house.doors: if d.reach(c.global_position + Vector3(0, 1, 0)) < 2.0: print("    door %s at %s open %.2f locked %s broken %s layer %d reach %.2f" % [d.kind, str(d.global_position.snapped(Vector3(0.01, 0.01, 0.01))), d.open, d.locked, d.broken, d.body.collision_layer, d.reach(c.global_position + Vector3(0, 1, 0))])
					print("  LEAD w%02d %s %s at %s next %s pi %d/%d fl %s leg %d against %s" % [int(w), "A" if c == crew else "B", c.job, str(c.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(nx.snapped(Vector3(0.01, 0.01, 0.01))), c._pi, c._path.size(), str(c._fl), c._leg, hits])
			if crew._storey(crew.global_position.y) == vs and (crew2 == null or crew2._storey(crew2.global_position.y) == vs): break
		print("WALLS led the crew to storey %d in %d s: crew at %s%s" % [vs, int(w), str(crew.global_position.snapped(Vector3(0.1, 0.1, 0.1))), (", " + str(crew2.global_position.snapped(Vector3(0.1, 0.1, 0.1)))) if crew2 else ""])
	var next_storey := func() -> int:
		for v: Victim in victims: if v.state == "down": return crew._storey(v.global_position.y)
		return crew._storey(player.global_position.y)
	if not house.flights.is_empty(): await lead.call(next_storey.call())
	crew.order("search")
	if crew2: crew2.order("search")
	var t := 0.0
	var top := float(a.get("max", "150"))
	var rooms := {}
	var back := {}
	var led := 0.0
	while t < top and state == "play":
		await secs(1.0)
		t += 1.0
		player.hp = 1.0; player.burns = 0.0; player.cohb = 0.0; player.skin = 37.0
		for c: Crew in [crew, crew2]:
			if c == null: continue
			if c._room >= 0:
				if a.has("paths") and not rooms.has(c._room): print("  PATH to %s (%s): %s" % [house.rooms[c._room].name, str(c._target.snapped(Vector3(0.1, 0.1, 0.1))), str(Array(c._path).map(func(q): return str(Vector2(q.x, q.z).snapped(Vector2(0.1, 0.1)))))])
				rooms[c._room] = true
			# on a floor that is searched they come back to you. If somebody is still
			# down on this storey, send them round again; if not, wait for the other
			# one and take them both to the storey where somebody is.
			if c.job == "with" and t - led > 6.0:
				back[c] = true
				if next_storey.call() == crew._storey(player.global_position.y) and int(t) % 9 == 0: c.order("search"); back.erase(c)
		var idle: bool = back.has(crew) and (crew2 == null or back.has(crew2))
		if idle and not house.flights.is_empty() and next_storey.call() != crew._storey(player.global_position.y):
			await lead.call(next_storey.call())
			crew.order("search")
			if crew2: crew2.order("search")
			back.clear()
			led = t
		if a.has("cold"):
			crew._hp = 1.0
			if crew2: crew2._hp = 1.0
		if a.has("trace") and int(t) % 2 == 0 and int(t) != _trace_s:
			_trace_s = int(t)
			for c: Crew in [crew, crew2]:
				if c == null: continue
				var rn: String = house.rooms[c._room].name if c._room >= 0 else "-"
				print("  t%02d %s %-6s room %-12s at %s -> %s  path %d/%d floor %s stuck %.1f" % [int(t), "A" if c == crew else "B", c.job, rn, str(c.global_position.snapped(Vector3(0.1, 0.1, 0.1))), str(c._target.snapped(Vector3(0.1, 0.1, 0.1))), c._pi, c._path.size(), c.is_on_floor(), c._stuck])
		if a.has("trace"):
			for c: Crew in [crew, crew2]:
				if c == null or c._stuck < 1.0: continue
				if a.has("deep") and _deep == null and c.velocity.length() > 0.3:
					_deep = c
					_deep_n = 36
				var hits := []
				for i in c.get_slide_collision_count():
					var k := c.get_slide_collision(i)
					var o: Object = k.get_collider()
					var own = o.get_meta("owner_node", null) if o else null
					hits.append("%s%s n%s at %s" % [o.name if o else "?", (" (" + str(own.get_class()) + " " + str(own.get("kind")) + ")") if own else "", str(k.get_normal().snapped(Vector3(0.1, 0.1, 0.1))), str(k.get_position().snapped(Vector3(0.01, 0.01, 0.01)))])
				var nx: Vector3 = c._path[c._pi] if c._pi < c._path.size() else c._target
				print("  STUCK %s at %s  next %s  vel %s  against %s" % ["A" if c == crew else "B", str(c.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(nx.snapped(Vector3(0.01, 0.01, 0.01))), str(c.velocity.snapped(Vector3(0.1, 0.1, 0.1))), hits])
		if victims.size() > 0 and saved + lost >= victims.size(): break
	var forced := 0
	for d: Door in house.doors: if d.broken: forced += 1
	print("WALLS after %d s: %d ticks inside something, %d times through a locked door, %d doors forced, %d of %d rooms visited, %d of %d people out" % [int(t), _wall_bad, _wall_through, forced, rooms.size(), house.rooms.size(), saved, victims.size()])
	for v: Victim in victims:
		if v.state == "safe": continue
		var at: Vector3 = v.global_position
		var near := []
		for c: Crew in [crew, crew2]:
			if c == null: continue
			near.append("%s %s %.1f m away at %s, told %s, sees %s, beside %s" % ["A" if c == crew else "B", c.job, c.global_position.distance_to(at), str(c.global_position.snapped(Vector3(0.1, 0.1, 0.1))), c._told.has(v), c._sees(v), str(c._beside(v).snapped(Vector3(0.1, 0.1, 0.1)))])
		print("WALLS still in: %s, %s, in the %s at %s, hp %.2f; %s" % [v.label, v.state, v.room, str(at.snapped(Vector3(0.1, 0.1, 0.1))), v.hp, near])
	var bad := 0
	if _wall_bad > 0 or _wall_through > 0: bad += 1
	if rooms.size() < 2: bad += 1; print("WALLS they hardly searched anything")
	if a.has("cold") and victims.size() > 0 and saved < victims.size(): bad += 1; print("WALLS with no fire in the way they still did not get everybody out")
	print("WALLS: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


## Ladders. The ground ladder is ordered to an upper window with the real keys,
## carried round and raised; it is climbed with W, the glass is taken from the
## top, the room is entered, and somebody is carried back down it. Windows you
## can reach from the ground are refused. With kit=aerial, the turntable ladder.
func ladder_test() -> void:
	while state != "menu": await frames(1)
	var bad := 0
	var which := int(a.get("mission", 1))
	var want_aerial: bool = a.get("kit", "") == "aerial"
	dept.owned = ["crew", "ladder1"] + (["aerial"] if want_aerial else [])
	if a.has("none"): dept.owned = ["crew"]
	await start(which); _go(); await secs(0.5)
	sim.running = false
	var has_order := false
	for o: Dictionary in crew.menu: if o.id == "ladder": has_order = true
	if a.has("none"):
		print("LADDER with no ladders bought: order on the card %s, aerial %s" % [has_order, aerial != null])
		if has_order or aerial != null: bad += 1
		print("LADDER: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
		leave(0 if bad == 0 else 1)
		return
	if not has_order: bad += 1; print("LADDER no ladder order on the card")
	if want_aerial != (aerial != null): bad += 1; print("LADDER aerial on the engine: ", aerial != null)
	# --- which windows can take one
	var ups: Array = []
	var lows: Array = []
	var ok_n := 0
	var whys := {}
	for w: HouseWindow in house.windows:
		if w.centre().y < 2.4:
			lows.append(w)
			continue
		var pl := Ladder.plan(self, w)
		if pl.ok:
			ok_n += 1
			ups.append(w)
		else: whys[pl.why] = int(whys.get(pl.why, 0)) + 1
	print("LADDER call %d %s: %d upper windows, a ground ladder can go to %d; refused: %s" % [which, mission.id, house.windows.size() - lows.size(), ok_n, str(whys)])
	if ups.is_empty():
		print("LADDER: 1 WRONG (nowhere to put one)")
		leave(1)
		return
	# the front ones first: they face the street
	ups.sort_custom(func(x, y): return (x.outward if x.axis == 2 else 0.0) > (y.outward if y.axis == 2 else 0.0))
	var stand := func(w: HouseWindow, far: float) -> void:
		var out := Vector3.ZERO
		out[w.axis] = w.outward
		var at: Vector3 = w.global_position + out * far
		player.global_position = Vector3(at.x, 0.15, at.z)
		await frames(3)
		aim(w.centre())
		await frames(3)
	var keep := func() -> void:
		player.hp = 1.0; player.burns = 0.0; player.cohb = 0.0; player.skin = 37.0; player.air_l = player.bottle
	# --- a window you can reach from the ground is refused
	if not lows.is_empty() and not want_aerial:
		await stand.call(lows[0], 5.0)
		if aimed_window() != lows[0]: print("LADDER (looking at a ground-floor window picked another one)")
		await _tap(KEY_SPACE); await _tap(KEY_V)
		await frames(4)
		var said: String = str(heard[heard.size() - 1]) if not heard.is_empty() else ""
		print("LADDER to a ground-floor window: \"%s\"" % said)
		if ladder != null: bad += 1; print("LADDER a ladder was sent to a ground-floor window")
	# --- order one with the keys
	var w: HouseWindow = ups[0]
	await stand.call(w, 9.0)
	if aimed_window() != w: bad += 1; print("LADDER looking at the window does not pick it")
	var t0 := clock
	await _tap(KEY_SPACE); await _tap(KEY_V)
	await frames(4)
	var lad: Ladder = aerial if want_aerial and aerial != null and aerial.busy else ladder
	if lad == null:
		print("LADDER nothing was sent: \"%s\"" % (str(heard[heard.size() - 1]) if not heard.is_empty() else ""))
		print("LADDER: 1 WRONG")
		leave(1)
		return
	print("LADDER ordered to a window %.1f m up, %s: \"%s\"" % [w.global_position.y, "aerial" if lad.aerial else "ground ladder", str(heard[heard.size() - 1])])
	var side := Vector3(lad._out.z, 0, -lad._out.x) if not lad.aerial else Vector3.RIGHT
	var view: Vector3 = (lad.foot + lad._out * 6.5 + side * 4.5) if not lad.aerial else (lad.foot + Vector3(7.0, 0, -5.0))
	var shots := {}
	var waited := 0.0
	while waited < 110.0 and not lad.footed:
		await secs(0.5)
		waited += 0.5
		keep.call()
		player.global_position = Vector3(view.x, 0.15, view.z)
		aim(lad.foot.lerp(lad.tip, 0.45) if lad.visible else crew.global_position + Vector3.UP)
		var ph: String = lad._phase
		if not shots.has(ph) and lad.visible and ph != "":
			shots[ph] = true
			await secs(0.45 if ph in ["raise", "extend", "lift", "swing", "out"] else 0.1)
			await snap("lad_" + ph)
	if not lad.footed:
		print("LADDER it never got there: phase %s after %d s, crew %s / %s" % [lad._phase, int(waited), crew.job, crew2.job if crew2 else "-"])
		print("LADDER: 1 WRONG")
		leave(1)
		return
	await frames(3)
	await snap("lad_ready")
	# --- is it where it should be
	var sill: Vector3 = w.global_position
	var ang := rad_to_deg(asin(lad.axis().y))
	var end_local := Vector3(0, lad._sect, 0)
	var top_part: Node3D = lad._parts[lad._parts.size() - 1]
	var mesh_tip: Vector3 = top_part.to_global(end_local)
	var tip_off: float = mesh_tip.distance_to(lad.tip)
	print("LADDER up in %d s: %.1f m long at %.0f degrees, tip %.2f m from the sill, the drawn tip %.2f m from where it is climbed to, foot at height %.2f" % [int(clock - t0), lad.foot.distance_to(lad.tip), ang, lad.tip.distance_to(sill), tip_off, lad.foot.y])
	if lad.tip.distance_to(sill) > 0.45: bad += 1; print("LADDER the tip is not on the sill")
	if tip_off > 0.5: bad += 1; print("LADDER what is drawn is not what is climbed")
	if not lad.aerial and absf(ang - Ladder.PITCH) > 3.0: bad += 1; print("LADDER wrong angle")
	var space := get_viewport().get_world_3d().direct_space_state
	var thru := space.intersect_ray(PhysicsRayQueryParameters3D.create(lad.where(0.3) + Vector3(0, 0.5, 0), lad.head + Vector3(0, 0.5, 0), 1))
	if thru: bad += 1; print("LADDER the climb goes through something at ", thru.position)
	# --- get on it
	player.global_position = lad.mount + Vector3(0, 0.1, 0)
	await frames(4)
	aim(lad.where(1.4) + Vector3(0, 0.3, 0))
	await frames(6)
	var pr: String = player.prompt
	await _tap(KEY_E)
	await frames(2)
	if player.ladder != lad: bad += 1; print("LADDER E at the foot did not put you on it (prompt was \"%s\")" % pr)
	else: print("LADDER at the foot: \"%s\", and on it" % pr)
	# --- up
	var span: float = lad.span()
	var c0 := clock
	_key(KEY_W, true)
	waited = 0.0
	var mid := false
	while waited < span / 0.5 + 6.0 and player.ladder_t < span - 0.01:
		await frames(2)
		waited = clock - c0
		keep.call()
		if not mid and player.ladder_t > span * 0.5:
			mid = true
			aim(lad.tip)
			await snap("lad_climb")
	var up_s := clock - c0
	aim(w.centre())
	await frames(20)
	print("LADDER climbed %.1f m in %.1f s, %.1f m above the ground; at the top: \"%s\"" % [span, up_s, player.global_position.y - lad.mount.y, player.prompt])
	if player.ladder_t < span - 0.01: bad += 1; print("LADDER W did not get to the top")
	if absf(up_s - span / 0.95) > 2.5: bad += 1; print("LADDER the climb took the wrong time")
	await snap("lad_top")
	# --- the glass is in: W must not go through it
	if not w.broken:
		await secs(0.8)
		if player.ladder != lad or player._thru_t >= 0.0: bad += 1; print("LADDER went through a window with the glass in")
		if not ("glass" in player.prompt.to_lower()): bad += 1; print("LADDER no word about the glass: \"%s\"" % player.prompt)
		_key(KEY_W, false)
		await frames(2)
		aim(w.centre())
		await frames(3)
		player._axe_ray()
		await frames(4)
		print("LADDER axe from the top: glass %s" % ("out" if w.broken else "still in"))
		if not w.broken: bad += 1; print("LADDER cannot reach the glass from the top")
	# --- through
	_key(KEY_W, true)
	waited = 0.0
	while waited < 5.0 and (player.ladder != null or player._thru_t >= 0.0):
		await frames(2)
		waited += 2.0 / 60.0
	_key(KEY_W, false)
	await frames(30)
	var room: int = house.room_at(player.global_position + Vector3(0, 0.3, 0))
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.2
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.transform = Transform3D(Basis(), player.global_position + Vector3(0, 0.75, 0))
	sq.collision_mask = 1
	sq.exclude = [player.get_rid()]
	var inside_n: int = space.intersect_shape(sq, 4).size()
	print("LADDER through the window: off the ladder %s, in the %s, %.2f m from where it lands you, on the floor %s, inside something %s" % [player.ladder == null, house.rooms[room].name if room >= 0 else "(no room)", player.global_position.distance_to(lad.into), player.is_on_floor(), inside_n > 0])
	if player.ladder != null or room < 0 or inside_n > 0: bad += 1; print("LADDER did not end up standing in the room")
	aim(player.global_position + Vector3(-lad._out.x, 1.2, -lad._out.z) if not lad.aerial else w.centre() + (w.centre() - lad.foot).normalized() * 3.0)
	await frames(4)
	await snap("lad_inside")
	# --- back out with somebody
	var v: Victim = null
	for x: Victim in victims: if x.state == "down": v = x; break
	if v != null: player._lift(v)
	player.global_position = lad.into
	await frames(4)
	aim(w.centre())
	await frames(6)
	pr = player.prompt
	await _tap(KEY_E)
	await frames(2)
	if player.ladder != lad: bad += 1; print("LADDER E at the window did not put you on it (prompt was \"%s\")" % pr)
	waited = 0.0
	while waited < 4.0 and player._thru_t >= 0.0:
		await frames(2)
		waited += 2.0 / 60.0
	var at_top: float = player.ladder_t
	c0 = clock
	_key(KEY_S, true)
	while clock - c0 < span / 0.25 + 8.0 and player.ladder != null:
		await frames(2)
		keep.call()
		player.effort = 0.0
	_key(KEY_S, false)
	var down_s := clock - c0
	await frames(20)
	print("LADDER at the window: \"%s\"; came out at %.1f of %.1f m; down in %.1f s carrying %s; off the ladder %s, %.2f m from its foot, on the floor %s" % [pr, at_top, span, down_s, v.label if v else "nobody", player.ladder == null, player.global_position.distance_to(lad.mount), player.is_on_floor()])
	if player.ladder != null: bad += 1; print("LADDER S did not bring you down and off")
	if v != null and player.carrying != v: bad += 1; print("LADDER the casualty did not come down with you")
	if v != null and down_s < up_s * 1.4: bad += 1; print("LADDER carrying somebody down was no slower than climbing up alone")
	if v != null:
		player.global_position = street.triage_pos + Vector3(0, 0.1, 0)
		await secs(1.0)
		if player.carrying: player._lower()
		await secs(1.5)
		print("LADDER handed over: saved %d" % saved)
		if saved < 1: bad += 1; print("LADDER the one carried down was not counted")
	# --- move it: the old one comes down, and there is only ever one
	if not lad.aerial and ups.size() > 1:
		var w2: HouseWindow = ups[1]
		await stand.call(w2, 9.0)
		await _tap(KEY_SPACE); await _tap(KEY_V)
		await frames(4)
		var l2: Ladder = ladder
		waited = 0.0
		while waited < 110.0 and (l2 == null or not l2.footed):
			await secs(0.5)
			waited += 0.5
			keep.call()
		var n := 0
		for c in level.get_children(): if c is Ladder and not c.is_queued_for_deletion(): n += 1
		print("LADDER moved to another window in %d s: up %s, the first one gone %s, ladders standing %d" % [int(waited), l2 != null and l2.footed, not is_instance_valid(lad), n])
		if l2 == null or l2 == lad or not l2.footed or is_instance_valid(lad) or n != 1: bad += 1; print("LADDER moving it went wrong")
		await stand.call(w2, 9.0)
		await snap("lad_moved")
	print("LADDER: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


## Vehicle calls. Left alone, the car burns as a car does: tyres go, struts go,
## and on the electric one the battery goes into runaway. Then water: an
## ordinary car goes out and stays out; a battery comes back until the water
## has been held on the pack itself for long enough.
func wreck_test() -> void:
	while state != "menu": await frames(1)
	var bad := 0
	var which := int(a.get("mission", 14))
	dept.owned = ["crew", "line", "era_career", "foam"]
	await start(which); _go(); await secs(0.5)
	var bangs := {}
	for w: Wreck in wrecks: w.bang.connect(func(_p, what): bangs[what] = int(bangs.get(what, 0)) + 1)
	print("WRECK call %d %s: %d cars in the fire, %d electric, grid %s at %s, people %d" % [which, mission.id, wrecks.size(), wrecks.filter(func(w): return w.ev).size(), str(FireSim.N), str(sim.org), victims.size()])
	if wrecks.is_empty(): bad += 1; print("WRECK no cars in the fire")
	var car: Wreck = wrecks[0]
	var c: Vector3 = car.global_position
	var from: Vector3 = c + Vector3(5.5, 0.0, 6.0)
	if mission.id == "ev": from = Vector3(c.x + 0.5, 0.0, 12.0)
	var keep := func() -> void:
		player.hp = 1.0; player.burns = 0.0; player.cohb = 0.0; player.skin = 37.0; player.air_l = player.bottle
		for v: Victim in victims: v.hp = 1.0
	var look := func() -> void:
		player.global_position = Vector3(from.x, 0.15, from.z)
		aim(c + Vector3(0, 0.8, 0))
	look.call(); await frames(6); await snap("wreck_0")
	# --- left alone
	var peak := 0
	var hot_car := 0.0
	var t := 0.0
	var free: float = float(a.get("free", "60"))
	while t < free:
		await secs(1.0)
		t += 1.0
		keep.call(); look.call()
		peak = maxi(peak, sim.burn_cells)
		for dy: float in [0.3, 0.9, 1.5]:
			var sm: Dictionary = sim.sample(c + Vector3(0, dy, 0))
			hot_car = maxf(hot_car, maxf(float(sm.t), float(sm.ts)))
		if int(t) % 15 == 0:
			print("WRECK t%02d burning cells %d, %.1f MW, car %d C, bangs %s, battery %s, house %d%% involved" % [int(t), sim.burn_cells, sim.megawatts, int(sim.sample(c + Vector3(0, 0.9, 0)).t), str(bangs), ("%.2f" % car.store) if car.ev else "-", int(involved * 100.0)])
		if int(t) == 20: await snap("wreck_20")
	await snap("wreck_free")
	if peak < 6: bad += 1; print("WRECK the car hardly burned")
	if hot_car < 300.0: bad += 1; print("WRECK the car never got hot")
	if int(bangs.get("tyre", 0)) < 1: bad += 1; print("WRECK no tyre let go")
	if car.ev and not car.lit: bad += 1; print("WRECK the battery never went into runaway")
	# --- the real line, from a corner of the car, the way the call says to work it
	player.auto_fire = true
	player.pattern_t = 0.3
	var stand := c + Vector3(3.0, 0.0, 3.6)
	if mission.id == "ev": stand = house.origin + Vector3(9.7, 0.0, 9.3)   # inside the garage door, off the car's near corner
	var hose := func(at: Vector3, secs_n: float, stop: Callable) -> float:
		var w := 0.0
		while w < secs_n and state == "play" and not stop.call():
			if water_left < 300.0 and not hydrant_on: station_done("hydrant")
			player.global_position = Vector3(stand.x, stand.y + 0.15, stand.z)
			var tgt: Vector3 = at
			# work whatever is still burning, as you would: the seat of each patch in turn
			if at == Vector3.INF:
				tgt = c + Vector3(0, 0.5, 0)
				if sim.clusters.size() > 0: tgt = sim.clusters[randi() % mini(3, sim.clusters.size())][0]
				# and walk round to where you can see it: nobody puts a car out from one spot
				if not car.ev:
					var best := -1.0
					for k in 12:
						var ang := TAU * k / 12.0 + randf() * 0.2
						for dist: float in [3.2, 4.4]:
							var q := Vector3(tgt.x + cos(ang) * dist, 0.0, tgt.z + sin(ang) * dist)
							if not clear(q + Vector3(0, 1.0, 0), tgt + Vector3(0, 0.15, 0)): continue
							if not clear(q + Vector3(0, 1.0, 0), q + Vector3(0, 0.1, 0)): continue
							var score := randf() + (1.0 if dist < 4.0 else 0.0)
							if score > best: best = score; stand = q
			aim(tgt + Vector3(randf_range(-0.5, 0.5), randf_range(-0.15, 0.3), randf_range(-0.5, 0.5)))
			await secs(0.5)
			w += 0.5
			keep.call()
		return w
	var never := func() -> bool: return false
	if car.ev:
		await hose.call(c + Vector3(0, 1.35, 0), 25.0, never)
		print("WRECK 25 s of the line on the roof and bonnet: burning cells %d (peak %d), battery %.2f" % [sim.burn_cells, peak, car.store])
		if car.store < 0.85: bad += 1; print("WRECK water over the top cooled the battery: it should not")
		player.auto_fire = false
		for k in 14:
			player.global_position = Vector3(c.x, 0.15, 13.0)
			await secs(1.0)
			keep.call()
		print("WRECK 14 s later with the line shut: burning cells %d, battery %.2f, fire out %s" % [sim.burn_cells, car.store, not battery_live()])
		if sim.burn_cells <= 2 and sim.hot_cells < 20: bad += 1; print("WRECK the battery did not bring the fire back")
		player.auto_fire = true
		player.crouch = 1.0
		var took: float = await hose.call(car.global_transform * Vector3(-0.9, 0.12, 0.4), 150.0, func() -> bool: return not car.live())
		print("WRECK line held low on the floor pan: cold after %.0f s, battery %.2f" % [took, car.store])
		if car.live(): bad += 1; print("WRECK the battery cannot be cooled")
		if took < 25.0: bad += 1; print("WRECK the battery cooled too easily")
	var foamy: bool = mission.has("spill")
	if foamy: foam_on = true
	var took2: float = await hose.call(Vector3.INF, 200.0, func() -> bool: return sim.burn_cells <= 2 and sim.hot_cells < 12)
	print("WRECK the line on what is left%s: %.0f s, burning cells %d, hot cells %d, state %s, water left %d L" % [" (foam)" if foamy else "", took2, sim.burn_cells, sim.hot_cells, state, int(water_left)])
	if sim.burn_cells > 2 and state == "play":
		bad += 1
		print("WRECK a hose line does not put this out")
		for cl in sim.clusters: print("WRECK   still burning at ", (cl[0] as Vector3).snapped(Vector3.ONE * 0.1), " from the first car ", ((cl[0] as Vector3) - c).snapped(Vector3.ONE * 0.1), " ", cl.slice(1))
	print("WRECK foam left %d of %d L, hydrant %s" % [int(foam_left), int(foam_cap), str(hydrant_on)])
	await snap("wreck_wet")
	print("WRECK: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


func g_edges_on() -> bool:
	return edges > 0


## A building with no fire in it: the plan of every storey from above, the
## outside from the street and from behind, and every room from a corner.
func site_test() -> void:
	Missions.burn_override = 0.0
	while state != "menu": await frames(1)
	dept.owned = ["crew", "line", "era_career", "era_regional", "foam", "deck", "ladder1", "medic1"]
	await start(int(a.mission)); _go(); await secs(3.0)
	var h: House = house
	print("SITE %s: plan %s %.0f x %.0f m, %d storeys, %d rooms, %d doors, %d windows, grid %s at %s, %d lamps" % [mission.id, mission.plan, h.size.x, h.size.y, h.floors, h.rooms.size(), h.doors.size(), h.windows.size(), str(FireSim.N), str(sim.org), h.lamps.size()])
	# outside
	for v in [["front", Vector3(-9.0, 0.15, 19.5), Vector3(0, 2.5, 5.0)], ["door", Vector3(h.origin.x + float(h.plan.openings[0][4]) + 2.5, 0.15, 11.5), Vector3(h.origin.x + float(h.plan.openings[0][4]), 2.0, 5.0)],
			["corner", Vector3(14.9, 0.15, 10.0), Vector3(2.0, 2.0, 0.0)], ["back", Vector3(8.0, 0.15, -13.8), Vector3(0.0, 2.0, h.origin.z)]]:
		player.global_position = v[1]
		aim(v[2])
		await secs(0.5)
		await snap("out_" + v[0])
	# the plan of each storey, from just under its ceiling
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(h.size.y + 1.5, (h.size.x + 1.5) * 9.0 / 16.0)
	cam.near = 0.05
	cam.far = 3.2
	cam.rotation = Vector3(-PI * 0.5, 0, 0)
	cam.cull_mask = player.head.cull_mask
	player.rim.visible = false
	if player.edge: player.edge.visible = false
	hud.visible = false
	fx.visible = false
	for f in h.floors:
		cam.global_position = h.origin + Vector3(h.size.x * 0.5, f * h.fh + 2.45, h.size.y * 0.5)
		player.global_position = h.origin + Vector3(h.size.x * 0.5, f * h.fh + 0.1, h.size.y * 0.5)
		cam.make_current()
		await secs(0.5)
		await snap("plan_%d" % f)
	cam.current = false
	player.rim.visible = true
	if player.edge: player.edge.visible = g_edges_on()
	hud.visible = true
	fx.visible = true
	player.head.make_current()
	cam.queue_free()
	if a.has("rooms"):
		for r in h.rooms:
			for k in 2:
				var from: Vector3 = h.room_point(r.name, 0.14 if k == 0 else 0.86, 0.16 if k == 0 else 0.84, 0.05)
				player.global_position = from
				aim(h.room_point(r.name, 0.6 if k == 0 else 0.4, 0.6 if k == 0 else 0.4, 1.1))
				await secs(0.35)
				await snap("%s_%d" % [str(r.name).replace(" ", "_").replace("'", ""), k])
	# views=x,z,tx,ty,tz;... : stand at plan x,z and look at plan tx,ty,tz
	var vi := 0
	for v in str(a.get("views", "")).split(";", false):
		var n := v.split_floats(",")
		if n.size() < 5: continue
		player.global_position = h.origin + Vector3(n[0], 0.05, n[1])
		aim(h.origin + Vector3(n[2], n[3], n[4]))
		if a.has("clean") and hud: hud.visible = false
		await secs(0.4)
		await snap("view_%d" % vi)
		vi += 1
	leave()


## The left hand on the nozzle. It has to be on the barrel, not in it and not
## off it, whatever the nozzle is doing, and the sleeve has to leave the
## picture at an edge, not end in mid-air.
func grip_test() -> void:
	while state != "menu": await frames(1)
	var bad := 0
	Missions.burn_override = 0
	await start(int(a.get("mission", 0))); _go(); await secs(1.0)
	var hm: MeshInstance3D = player.hold_mesh
	if hm == null or hm.mesh == null or hm.mesh.get_surface_count() == 0:
		print("GRIP there is no left hand on the nozzle at all"); print("GRIP: 1 WRONG"); leave(1); return
	# the barrel as the nozzle model has it: the widest it is, every 4 mm along it
	var prof := {}
	var nm: MeshInstance3D = null
	for c in player.nozzle.get_children(): if c is MeshInstance3D and c != hm: nm = c
	for v: Vector3 in nm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var k := int(floor(v.z / 0.004))
		prof[k] = maxf(prof.get(k, 0.0), Vector2(v.x, v.y - 0.07).length())
	var deep := 0.0
	var near := 1.0
	var far := Vector3.ZERO
	var where := Vector3.ZERO
	var hv: PackedVector3Array = hm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# lift=0.02 moves the hand for this measurement only: it is how this check is shown to be able to fail
	for twist in [Player.HOLD_TURN + Player.HOLD_TWIST, Player.HOLD_TURN, Player.HOLD_TURN - Player.HOLD_TWIST]:
		var xf := Transform3D(Basis(Vector3.BACK, twist), hm.position + Vector3(0, float(a.get("lift", "0")), 0))
		for v: Vector3 in hv:
			var p: Vector3 = xf * v
			if (p - hm.position).length() > (far - hm.position).length(): far = p
			if p.z > -0.066 or p.z < -0.2: continue          # behind the glove is the wrist and the sleeve
			var k := int(floor(p.z / 0.004))
			if not prof.has(k): continue
			var gap: float = Vector2(p.x, p.y - 0.07).length() - float(prof[k])
			near = minf(near, absf(gap))
			if -gap > deep: deep = -gap; where = p
	print("GRIP glove on the barrel: deepest into it %.1f mm (at %s), closest to its surface %.1f mm, %d vertices" % [deep * 1000.0, str(where.snappedf(0.001)), near * 1000.0, hv.size()])
	if deep > 0.006: bad += 1; print("GRIP the glove is inside the nozzle")
	if near > 0.003: bad += 1; print("GRIP the glove is not touching the nozzle")
	var vp := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var shown := func(tag: String) -> void:
		await frames(3)
		if not hm.is_visible_in_tree(): bad += 1; print("GRIP %s: the hand is not drawn" % tag)
		var e: Vector3 = player.nozzle.global_transform * far
		var on: bool = not player.head.is_position_behind(e) and vp.has_point(player.head.unproject_position(e))
		var hp: Vector3 = hm.global_position
		var at: Vector2 = player.head.unproject_position(hp)
		print("GRIP %-14s hand at %s of the picture, sleeve end %s" % [tag, str((at / vp.size).snappedf(0.01)), "IN VIEW" if on else "off the picture"])
		if on: bad += 1
		if not vp.has_point(at): bad += 1; print("GRIP %s: the hand itself is off the picture" % tag)
		await snap("grip_" + tag)
	player.pattern_t = 0.0
	aim(player.head.global_position + Vector3(0.3, -0.05, -1.0)); await shown.call("level")
	aim(player.head.global_position + Vector3(0.3, -0.7, -1.0)); await shown.call("down")
	aim(player.head.global_position + Vector3(0.3, 0.7, -1.0)); await shown.call("up")
	aim(player.head.global_position + Vector3(0.3, -0.05, -1.0))
	player.auto_fire = true
	await secs(1.2); await shown.call("stream")
	player.pattern_t = 0.5; await secs(0.8); await shown.call("half")
	player.pattern_t = 1.0; await secs(0.8); await shown.call("fog")
	player.auto_fire = false
	# gone with the nozzle: on the belt with the axe out, and on the ground
	player.tool = "axe"; await frames(6)
	if hm.is_visible_in_tree(): bad += 1; print("GRIP the hand is still drawn with the axe out")
	await snap("grip_axe")
	player.tool = "nozzle"; await frames(6)
	player._desk_drop(); await frames(8)
	print("GRIP line down: hand drawn %s" % str(hm.is_visible_in_tree()))
	if hm.is_visible_in_tree(): bad += 1; print("GRIP the hand is still drawn on a nozzle lying on the ground")
	print("GRIP: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


## Somebody over a crew member's shoulder has to reach the medics whatever is
## said on the radio meanwhile. order=with|search|carry|vent|none is what is
## said once they have been picked up.
func held_test() -> void:
	while state != "menu": await frames(1)
	var bad := 0
	Missions.burn_override = 0
	await start(int(a.get("mission", 1))); _go(); await secs(1.0)
	var said: String = a.get("order", "with")
	var all: Array = [crew]
	if crew2: all.append(crew2)
	var keep := func() -> void:
		player.hp = 1.0; player.air_l = player.bottle
		for v: Victim in victims: v.hp = 1.0
	# this is about the carry, not the way in: every door is unlocked, and they are sent to search
	for d: Door in house.doors: d.locked = false
	for c: Crew in all: c.order("search")
	var who: Crew = null
	var t := 0.0
	while who == null and t < 150.0:
		await secs(0.5); t += 0.5; keep.call()
		for c: Crew in all: if c.carrying != null: who = c
	if who == null:
		print("HELD nobody was picked up in %d s (jobs %s)" % [int(t), str(all.map(func(c: Crew) -> String: return c.job))]); print("HELD: 1 WRONG"); leave(1); return
	var got: Victim = who.carrying
	print("HELD %s picked up after %d s; now saying \"%s\"" % [got.label, int(t), said])
	# a second one to point at, so "take them out" and "vent" have something to act on
	if said == "carry":
		for v: Victim in victims: if v.state == "down": who.global_position = v.global_position + Vector3(1.0, 0.0, 0.0); break
	if said == "vent" and house.windows.size() > 0: aim(house.windows[0].centre())
	await secs(0.6)
	if said != "none":
		for c: Crew in all: c.order(said)
	t = 0.0
	while got.state == "carried" and t < 150.0:
		await secs(0.5); t += 0.5; keep.call()
		if int(t * 2.0) % 40 == 0: print("HELD t%03d %s is %s; carrier job %s, %0.1f m from the medics" % [int(t), got.label, got.state, who.job, who.global_position.distance_to(street.triage_pos)])
	print("HELD after \"%s\": %s is %s after %d s; carrier job %s" % [said, got.label, got.state, int(t), who.job])
	if got.state != "safe": bad += 1; print("HELD they never reached the medics")
	await secs(20.0)
	# and nobody is left hanging on anyone who is not carrying them
	for v: Victim in victims:
		var on: Node = v.get_parent()
		if on is Crew and (on as Crew).carrying != v: bad += 1; print("HELD %s is stuck on a crew member who is not carrying them (state %s)" % [v.label, v.state])
		if v.state == "carried" and not (on is Crew or on == player): bad += 1; print("HELD %s is marked carried and nobody has them" % v.label)
	print("HELD: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


func _key(code: int, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: int) -> void:
	_key(code, true)
	await frames(2)
	_key(code, false)
	await frames(2)


## The radio, by pressing the real keys: Space then one key, with nothing else
## happening on that key, and the card clear of the readings.
func orders_test() -> void:
	while state != "menu": await frames(1)
	var own: Array = []
	for u: Dictionary in Dept.kit(): own.append(u.id)
	dept.owned = own
	await start(1); _go(); await secs(1.0)
	var bad := 0
	var p := player
	# every order has a key of its own and a button of its own
	var keys := {}
	var pads := {}
	var cells := {}
	for o: Dictionary in crew.menu:
		for need in ["key", "cap", "pad", "pcap", "at", "short"]:
			if not o.has(need): bad += 1; print("ORDERS ", o.id, " has no ", need)
		if keys.has(o.key) or pads.has(o.pad) or cells.has(o.at): bad += 1; print("ORDERS ", o.id, " shares a key, a button or a place")
		keys[o.key] = true; pads[o.pad] = true; cells[o.at] = true
	print("ORDERS %d on the card: %s" % [crew.menu.size(), crew.menu.map(func(o): return "%s=%s" % [o.cap, o.id])])
	for style in 2:
		hud_style = style
		_apply_options()
		await _tap(KEY_SPACE)
		await frames(4)
		var r := orders_rect
		var blk: Rect2 = cam.block if style == 0 else gauges.get_global_rect()
		var vp := get_viewport().get_visible_rect().size
		var on_screen := r.position.x >= 0 and r.position.y >= 0 and r.end.x <= vp.x and r.end.y <= vp.y and r.size.x > 300
		print("ORDERS card %s  readings %s  open %s" % [r, blk, crew.open])
		if not crew.open or not on_screen or r.intersects(blk): bad += 1; print("ORDERS the card is off the screen or over the readings")
		await snap("orders_%d" % style)
		await _tap(KEY_SPACE)
		if crew.open: bad += 1; print("ORDERS a second tap did not put the card away")
	hud_style = 0
	_apply_options()
	# Space, 2: search. The 2 must not also draw the axe.
	var tool0: String = p.tool
	await _tap(KEY_SPACE)
	await _tap(KEY_2)
	print("ORDERS space 2: job %s, card open %s, tool %s (was %s)" % [crew.job, crew.open, p.tool, tool0])
	if crew.job != "search" or crew.open or p.tool != tool0: bad += 1; print("ORDERS space 2 did not send a search, or did something else as well")
	await _tap(KEY_SPACE)
	await _tap(KEY_1)
	if crew.job != "with": bad += 1; print("ORDERS space 1 did not call them back: ", crew.job)
	# the pump: the card stays for the next tap
	var b0: float = pump_bar
	await _tap(KEY_SPACE)
	await _tap(KEY_R)
	await _tap(KEY_R)
	await _tap(KEY_R)
	print("ORDERS space R R R: pump %.0f -> %.0f, card open %s, pattern %d" % [b0, pump_bar, crew.open, Stream.click(p.pattern_t)])
	if not is_equal_approx(pump_bar, b0 + 3.0) or not crew.open: bad += 1; print("ORDERS three taps of R did not raise the pump three bar")
	await _tap(KEY_Q)
	if not is_equal_approx(pump_bar, b0 + 2.0): bad += 1; print("ORDERS Q did not back the pump off")
	await secs(2.6)
	if crew.open: bad += 1; print("ORDERS the card did not put itself away")
	# held: Space down, F, Space up
	var foam0: bool = foam_on
	var lamp0: bool = p.lamp
	_key(KEY_SPACE, true)
	await secs(0.6)
	await _tap(KEY_F)
	_key(KEY_SPACE, false)
	await frames(3)
	print("ORDERS hold space, F: foam %s -> %s, lamp %s -> %s, card open %s" % [foam0, foam_on, lamp0, p.lamp, crew.open])
	if foam_on == foam0 or p.lamp != lamp0 or crew.open: bad += 1; print("ORDERS holding Space and pressing F did not switch the foam, or switched the lamp")
	# with the card away the keys are their everyday selves
	await _tap(KEY_F)
	if p.lamp == lamp0: bad += 1; print("ORDERS F no longer works the lamp")
	await _tap(KEY_F)
	# Escape puts the card away and does not pause
	await _tap(KEY_TAB)
	if not crew.open: bad += 1; print("ORDERS Tab no longer opens the radio")
	await _tap(KEY_ESCAPE)
	print("ORDERS escape: card open %s, state %s" % [crew.open, state])
	if crew.open or state != "play": bad += 1; print("ORDERS Escape did not just put the card away")
	# a pad
	pad = true
	_radio_menu(true)
	await frames(4)
	await snap("orders_pad")
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_DPAD_RIGHT
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	print("ORDERS pad d-right: job %s, tool %s" % [crew.job, p.tool])
	if crew.job != "search" or p.tool != tool0: bad += 1; print("ORDERS the pad did not send a search, or drew the axe")
	print("ORDERS: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


## Every number the kit is supposed to change, read off a running call.
func _kit_probe() -> Dictionary:
	var st := {}
	for q: Dictionary in stations(): st[q.id] = q.secs
	var locked := 3.0
	for d: Door in house.doors: if d.locked: locked = d.hits
	return {tank = tank_size, pump = pump_max, air = player.bottle, heat = player.kit_heat, work = player.kit_work, burn = player.kit_burn,
		leak = player.kit_leak, carry = player.carry_k, lamp = player.lamp_k, hose = hose.max_len, kick = player.kick, flow_k = Stream.k,
		tic = player.has_tic, tic_px = player.tic_view.size.x, foam = foam_cap, foam_rich = foam_rich, gun = monitor != null,
		gun_lpm = monitor.lpm if monitor else 0.0, crew2 = crew2 != null, rit = rit_left, care = Victim.care, revive = Victim.revive,
		clock = limit, warn = collapse_secs, hyd_secs = st.get("hydrant", 0.0), door = locked, pace = kit.crew_pace, fan = kit.fan,
		drone = kit.drone, meter = kit.meter, telemetry = kit.telemetry, rehab = kit.rehab, hyd_bar = kit.hyd_bar, pay = kit.pay,
		pay_flat = kit.pay_flat, xp = kit.xp, keep = kit.keep, ladder = kit.ladder}


## The shop: the list is sound, every item changes something, and a fully
## equipped department is different from a new one in every way it claims.
func shop_test() -> void:
	while state != "menu": await frames(1)
	var bad := 0
	var all := Dept.kit()
	var cats := {}
	for c: Array in Dept.CATS: cats[c[0]] = 0
	var ids := {}
	var touched := {}
	var base := Dept.stats(Dept.fresh())
	for u: Dictionary in all:
		if ids.has(u.id): bad += 1; print("SHOP duplicate id ", u.id)
		ids[u.id] = true
		if not cats.has(u.get("cat", "")): bad += 1; print("SHOP no category for ", u.id)
		else: cats[u.cat] += 1
		if u.has("charter"): continue
		if not u.has("fx") or u.fx.is_empty(): bad += 1; print("SHOP ", u.id, " does nothing"); continue
		for k: String in u.fx:
			touched[k] = true
			if not Dept.RULE.has(k): bad += 1; print("SHOP ", u.id, " changes ", k, ", which is nothing")
		var one := Dept.fresh()
		one.owned = [u.id]
		var st := Dept.stats(one)
		var moved := 0
		for k: String in st: if not is_equal_approx(st[k], base[k]): moved += 1
		if moved == 0: bad += 1; print("SHOP ", u.id, " changes no number on its own")
	for k: String in Dept.RULE:
		if not touched.has(k): bad += 1; print("SHOP nothing in the shop changes ", k)
	var per_era := [0, 0, 0]
	var cost := [0, 0, 0]
	for u: Dictionary in all:
		per_era[int(u.era)] += 1
		cost[int(u.era)] += int(u.cost)
	print("SHOP %d things to buy; volunteer %d ($%d), career %d ($%d), regional %d ($%d); by category %s" % [all.size(), per_era[0], cost[0], per_era[1], cost[1], per_era[2], cost[2], cats])
	if all.size() < 60: bad += 1; print("SHOP too few")
	# --- on a call: nothing owned, then everything
	dept.owned = []
	await start(1); _go(); await secs(1.0)
	var a0 := _kit_probe()
	_to_menu()
	while state != "menu": await frames(1)
	await secs(0.5)
	var own: Array = []
	for u: Dictionary in all: own.append(u.id)
	dept.owned = own
	await start(1); _go(); await secs(1.0)
	var a1 := _kit_probe()
	var same := []
	var timed := -1
	var calls := Missions.all()
	for i in calls.size(): if float(calls[i].get("limit", 0.0)) > 0.0 and timed < 0: timed = i
	a0.clock = 0.0
	a1.clock = 1.0      # checked on a timed call, further down
	for k: String in a0:
		if k == "ladder": continue
		if str(a0[k]) == str(a1[k]): same.append(k)
	print("SHOP new company      ", a0)
	print("SHOP everything bought ", a1)
	if not same.is_empty(): bad += 1; print("SHOP owning everything did not change: ", same)
	# --- the ones that only show when something happens
	# oxygen: somebody on a shoulder takes in less
	# the medics: somebody who stopped breathing a moment ago comes back
	var v: Victim = victims[0]
	v.hp = 0.0
	v._stopped = Time.get_ticks_msec() * 0.001 - 20.0
	v.put_down(world, street.triage_pos, 0.0, true)
	if not v.revived or v.state != "safe": bad += 1; print("SHOP the medics did not bring back somebody 20 s gone: ", v.state)
	if victims.size() > 1:
		var w: Victim = victims[1]
		w.hp = 0.0
		w._stopped = Time.get_ticks_msec() * 0.001 - 400.0
		w.put_down(world, street.triage_pos, 0.0, true)
		if w.revived or w.state != "dead_safe": bad += 1; print("SHOP the medics brought back somebody 400 s gone")
	# rehab at the engine
	player.global_position = street.tool_pos + Vector3(0.6, 0, 0.6)
	player.global_position.y = 0.05
	player.skin = 47.0
	player.effort = 0.8
	await secs(2.5)
	print("SHOP rehab: resting %s, skin %.1f C, effort %.2f" % [player.resting, player.skin, player.effort])
	if not player.resting or player.skin > 39.5 or player.effort > 0.6: bad += 1; print("SHOP rehab did not cool you")
	await snap("shop_rehab")
	# the mayday
	var before := rit_left
	player.burns = 3.0
	await secs(0.6)
	var at: float = player.global_position.distance_to(street.triage_pos)
	print("SHOP mayday: state %s, hp %.2f, %d left of %d, %.1f m from the medics" % [state, player.hp, rit_left, before, at])
	if state != "play" or player.hp <= 0.0 or rit_left != before - 1 or at > 4.0: bad += 1; print("SHOP the crew did not pull you out")
	await secs(1.5)
	await snap("shop_mayday")
	cam.queue_redraw()
	player.burns = 3.0
	await secs(0.6)
	player.burns = 3.0
	await secs(1.2)
	print("SHOP after three maydays: state %s, %d left" % [state, rit_left])
	if state == "play": bad += 1; print("SHOP the crew came a third time")
	# --- a call with a clock on it gets longer
	_to_menu()
	while state != "menu": await frames(1)
	await secs(0.5)
	await start(timed); _go(); await secs(0.5)
	print("SHOP clock on call %d: %.0f s, written as %.0f s" % [timed, limit, float(calls[timed].limit)])
	if limit < float(calls[timed].limit) + 100.0: bad += 1; print("SHOP the clock did not get longer")
	# --- the station page, with a list this long
	_to_menu()
	while state != "menu": await frames(1)
	await secs(0.6)
	dept.owned = ["tic", "bottle", "lamp", "halligan", "drag", "breakfast"]
	dept.money = 5200
	dept.xp = 900
	panel.station(dept, "")
	await frames(6)
	await snap("shop_station")
	panel._show("kit_o2")
	await frames(6)
	await snap("shop_item")
	panel._scroll.scroll_vertical = 100000
	await frames(6)
	await snap("shop_end")
	print("SHOP station page: %d rows, list %d px tall in a %d px window" % [panel._rows.size(), int(panel.list.size.y), int(panel._scroll.size.y)])
	if panel._rows.size() != all.size(): bad += 1; print("SHOP the page does not list everything")
	print("SHOP: ", "ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	leave(0 if bad == 0 else 1)


func cast_test() -> void:
	while state != "menu": await frames(1)
	await start(5); _go(); await secs(1.0)
	var line: Array = [["fire", "", false], ["medic", "", false], ["civ", "the father", false], ["civ", "the mother", false], ["civ", "the grandfather", false],
			["civ", "the grandmother", false], ["civ", "the boy", true], ["civ", "the girl", true], ["civ", "the mechanic", false], ["out", "", false], ["out", "", false]]
	var o: Vector3 = street.truck_xf.origin + Vector3(-6.0, -street.truck_xf.origin.y, 6.5)
	var figs: Array = []
	var lamp := OmniLight3D.new()
	lamp.light_energy = 3.0; lamp.omni_range = 14.0; lamp.shadow_enabled = true
	level.add_child(lamp)
	lamp.global_position = o + Vector3(5.0, 3.4, 3.2)
	var bad := 0
	for i in line.size():
		Figure.gear = i % 3 if line[i][0] == "fire" else 1
		var f := Figure.make(line[i][0], 3 + i * 5, line[i][2], line[i][1])
		level.add_child(f)
		f.global_position = o + Vector3(i * 0.95, 0, 0)
		f.mat.set_shader_parameter("ext_k", 1.0)
		figs.append(f)
		var aabb: AABB = f.body.mesh.get_aabb()
		var tall: float = aabb.end.y * f.scale_k
		var ok: bool = f.skel.get_bone_count() == 10 and tall > (1.1 if line[i][2] else 1.6) and tall < 2.05 and absf(aabb.position.y) < 0.03
		if not ok: bad += 1
		print("CAST %-6s %-16s -> %-11s  %.2f m tall  %d verts%s" % [line[i][0], line[i][1], f.model, tall, f.body.mesh.surface_get_array_len(0), "" if ok else "   WRONG"])
	var mid: Vector3 = o + Vector3((line.size() - 1) * 0.475, 0, 0)
	for pose: String in ["idle", "walk", "wave", "kneel", "sit", "lie", "carried", "cross", "pump"]:
		for f: Figure in figs: f.set_pose(pose)
		await secs(0.45)
		# a joint that is turned must move the body: the hand goes where the pose puts it
		var f0: Figure = figs[2]
		var hand: Vector3 = f0.skel.global_transform * f0.skel.get_bone_global_pose(3).origin
		print("POSE %-8s hand of the third at %s" % [pose, str((hand - f0.global_position).snapped(Vector3.ONE * 0.01))])
		player.global_position = mid + Vector3(0, 0, 6.2)
		aim(mid + Vector3(0, 0.9, 0))
		await secs(0.25)
		await snap("cast_" + pose)
	for f: Figure in figs: f.set_pose("idle")
	await secs(0.3)
	for i: int in [0, 2, 3, 4, 6, 8]:
		var f: Figure = figs[i]
		player.global_position = f.global_position + Vector3(0.25, -0.1 if f.scale_k < 1.0 else 0.0, 1.9)
		aim(f.global_position + Vector3(0, 1.25 * f.scale_k, 0))
		await secs(0.35)
		await snap("cast_near%d" % i)
	print("CAST: %s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad))
	leave()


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
	leave()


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
	leave()


## Does the menu fit, and does the cluster sit where it was asked to?
func fit_test() -> void:
	while state != "menu": await frames(1)
	await secs(1.2)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var root: Control = panel.root as Control
	var r: Rect2 = root.get_global_rect()
	print("FIT viewport %.0fx%.0f  console %.0fx%.0f at %.0f,%.0f  %s" % [vp.x, vp.y, r.size.x, r.size.y, r.position.x, r.position.y,
			"FITS" if r.position.x >= -1 and r.position.y >= -1 and r.end.x <= vp.x + 1 and r.end.y <= vp.y + 1 and r.size.y <= Panel3.SZ.y + 1 else "OVERFLOWS"])
	# every call must be reachable: in the list, and the list inside the console
	var bad := 0
	var sc: Rect2 = panel._scroll.get_global_rect()
	if sc.position.y < r.position.y - 1.0 or sc.end.y > r.end.y + 1.0: bad += 1
	var seen := 0
	for c in _cards(panel.list):
		panel._scroll.ensure_control_visible(c)
		await frames(1)
		var q: Rect2 = c.get_global_rect()
		if q.position.y >= sc.position.y - 1.0 and q.end.y <= sc.end.y + 1.0: seen += 1
	print("FIT cards %d, %d outside the panel" % [_cards(panel.list).size(), _cards(panel.list).size() - seen + bad])
	await snap("menu_%d" % int(vp.y))
	# and the cluster on each side
	await start(0); _go(); await secs(1.5)
	player.global_position = house.room_point("hall", 0.5, 0.5, 0.1)
	for side in [false, true]:
		for big in [false, true]:
			hud_right = side
			big_text = big
			_apply_options()
			await secs(0.6)
			# the whole case has to be on the screen, at either text size
			var xf: Transform2D = gauges.get_global_transform()
			var lo: Vector2 = xf * Vector2.ZERO
			var hi: Vector2 = xf * gauges.size
			var inside: bool = minf(lo.x, hi.x) >= 0.0 and minf(lo.y, hi.y) >= 0.0 and maxf(lo.x, hi.x) <= vp.x and maxf(lo.y, hi.y) <= vp.y
			print("FIT cluster %s %s text  x %.0f..%.0f of %.0f  y %.0f..%.0f of %.0f   mask on %s%s" % [
					"right" if side else "left", "large" if big else "normal", minf(lo.x, hi.x), maxf(lo.x, hi.x), vp.x,
					minf(lo.y, hi.y), maxf(lo.y, hi.y), vp.y, "left" if side else "right", "" if inside else "   DO NOT FIT"])
			await snap("side_%s%s" % ["right" if side else "left", "_big" if big else ""])
	# the helmet camera tags, at their longest: foam on, the gun up, people to count, the line in hand
	hud_style = 0
	foam_cap = 400.0; foam_left = 380.0; foam_on = true
	for side in [false, true]:
		for big in [false, true]:
			hud_right = side
			big_text = big
			_apply_options()
			await secs(0.6)
			var b: Rect2 = cam.block
			# on the screen, clear of the stamp along the top, and not across the middle where you are looking
			var ok: bool = b.position.x >= 0.0 and b.end.x <= vp.x and b.position.y >= (190.0 if big else 150.0) and b.end.y <= vp.y and b.size.x <= vp.x * 0.4 and cam.visible and not gauges.visible
			print("FIT tags %s %s text  %d rows  x %.0f..%.0f of %.0f  y %.0f..%.0f of %.0f%s" % ["right" if side else "left", "large" if big else "normal", cam.tags().size(),
					b.position.x, b.end.x, vp.x, b.position.y, b.end.y, vp.y, "" if ok else "   DO NOT FIT"])
			await snap("cam_%s%s" % ["right" if side else "left", "_big" if big else ""])
	foam_on = false
	big_text = false
	leave()


func _cards(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Button and c.has_meta("id") and str(c.get_meta("id")).begins_with("m"): out.append(c)
		out.append_array(_cards(c))
	return out


## The honest stair test. Nothing is teleported and nothing is dropped: the
## real controller walks from where a call starts, line in hand, through the
## front door, to a room on every storey and back down again.
var _route_fail := 0

func _why_stuck(goal: Vector3) -> void:
	var p: Vector3 = player.global_position
	print("    at (%.2f, %.2f, %.2f) wanting (%.2f, %.2f, %.2f)  floor %s  prompt '%s'  hose %.1f of %.1f m  state %s active %s W %s" % [
			p.x, p.y, p.z, goal.x, goal.y, goal.z, player.is_on_floor(), player.prompt,
			player.hose.length if player.hose else 0.0, HoseLine.MAX_LEN, state, player.active, Input.is_physical_key_pressed(KEY_W)])
	for c in player.get_slide_collision_count():
		var cc := player.get_slide_collision(c)
		print("    touching %s n(%.2f,%.2f,%.2f) at y %.2f" % [cc.get_collider().name, cc.get_normal().x, cc.get_normal().y, cc.get_normal().z, cc.get_position().y])
	var ahead: Vector3 = Vector3(goal.x - p.x, 0.0, goal.z - p.z).normalized()
	for hgt in [0.1, 0.5, 1.0, 1.5]:
		var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, hgt, 0), p + Vector3(0, hgt, 0) + ahead * 1.2, 1)
		rq.exclude = [player.get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(rq)
		if h:
			var desc := ""
			var sh: Node = h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape))
			if sh is CollisionShape3D and sh.shape is BoxShape3D:
				desc = " box c(%.2f,%.2f,%.2f) s(%.2f,%.2f,%.2f)" % [sh.global_position.x, sh.global_position.y, sh.global_position.z, sh.shape.size.x, sh.shape.size.y, sh.shape.size.z]
			print("    ray +%.1f hits %s at (%.2f, %.2f, %.2f) n(%.1f,%.1f,%.1f)%s" % [hgt, h.collider.name, h.position.x, h.position.y, h.position.z, h.normal.x, h.normal.y, h.normal.z, desc])


func walk_to(goal: Vector3, what: String, tol := 0.45) -> bool:
	var best := INF
	var stuck := 0
	await key_hold(KEY_W, true)
	for k in 2400:
		await get_tree().physics_frame
		# a window losing focus lets go of every key, and another window opening is enough
		if k % 20 == 19 and not Input.is_physical_key_pressed(KEY_W): await key_hold(KEY_W, true)
		var p: Vector3 = player.global_position
		var flat := Vector2(goal.x - p.x, goal.z - p.z).length()
		if flat < tol and absf(goal.y - p.y) < 0.7:
			return true
		player.yaw = atan2(-(goal.x - p.x), -(goal.z - p.z))
		player.pitch = 0.0
		var d: float = (goal - p).length()
		if d < best - 0.01:
			best = d
			stuck = 0
		else: stuck += 1
		if stuck > 150: break
	await key_hold(KEY_W, false)
	_route_fail += 1
	print("ROUTE STUCK %s, %.2f m short" % [what, best])
	_why_stuck(goal)
	await snap("stuck%d" % _route_fail)
	return false


func nav_to(goal: Vector3, what: String) -> bool:
	var lay: int = 1 << (int(floor((player.global_position.y - house.origin.y + 0.35) / house.fh)) + house.below)
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, player.global_position, goal, true, lay)
	for i in range(1, path.size()):
		var w: Vector3 = path[i]
		if not await walk_to(Vector3(w.x, player.global_position.y if i < path.size() - 1 else goal.y, w.z), "%s (corner %d of %d)" % [what, i, path.size() - 1], 0.3): return false
	return await walk_to(goal, what, 0.6)


func _room_on(f: int) -> Vector3:
	# the room on that storey furthest from the stair: the walk worth testing
	var from: Vector3 = house.flights[0][1]
	var bestd := -1.0
	var out := Vector3.ZERO
	for r in house.rooms:
		if int(r.floor) != f: continue
		var rc: Rect2 = r.rect
		var c: Vector3 = house.origin + Vector3(rc.get_center().x, f * house.fh + 0.05, rc.get_center().y)
		var d := Vector2(c.x - from.x, c.z - from.z).length()
		if d > bestd:
			bestd = d
			out = c
	return out


func route_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.5)
	print("ROUTE %s  floors %d below %d fh %.2f flights %d  nozzle in hand %s" % [mission.name, house.floors, house.below, house.fh, house.flights.size(), player.nozzle_owner >= 0])
	var keep := func() -> void:
		player.hp = 1.0; player.air = 1.0; player.burns = 0.0; player.cohb = 0.0; player.heat = 0.0
	sim.set_process(false)   # the fire is not what is on trial here
	hold_open = true
	# through the front door, as you would: walk up, open it, walk in
	var front: Door = null
	for d in house.doors:
		if d.kind == "exterior" and (front == null or d.global_position.z > front.global_position.z): front = d
	for d in house.doors:
		d.locked = false
		d.set_open(1.0, player.global_position)
	await secs(1.2)
	var dc: Vector3 = front.global_position
	var good: bool = await walk_to(Vector3(dc.x, 0.05, dc.z + 1.6), "to the front step", 0.5)
	if good: good = await walk_to(Vector3(dc.x, 0.05, dc.z - 1.1), "through the front door", 0.4)
	var fl: Array = house.flights
	# up, storey by storey, to a far room on each
	if good:
		for s in range(1, house.floors):
			keep.call()
			var f: Array = fl[s - 1 + house.below]
			if not await nav_to(f[0], "to the foot of flight %d" % s): good = false; break
			await key_hold(KEY_W, false)
			aim(f[1] + Vector3(0, 1.0, 0)); await secs(0.3); await snap("up%d" % s)
			if not await walk_to(f[1], "UP flight %d" % s, 0.5): good = false; break
			await key_hold(KEY_W, false)
			aim(f[0] + Vector3(0, 0.6, 0)); await secs(0.3); await snap("down%d" % s)
			if not await nav_to(_room_on(s), "across storey %d" % s): good = false; break
			print("ROUTE reached storey %d, hose out %.1f m" % [s, player.hose.length])
	# and back down to the ground
	if good:
		for s in range(house.floors - 1, 0, -1):
			keep.call()
			var f: Array = fl[s - 1 + house.below]
			if not await nav_to(f[1], "back to the head of flight %d" % s): good = false; break
			if not await walk_to(f[0], "DOWN flight %d" % s, 0.5): good = false; break
		if good: print("ROUTE back on the ground floor")
	# the cellar: down first, which is the direction that matters
	if good and house.below > 0:
		keep.call()
		var f: Array = fl[0]
		if await nav_to(f[1], "to the head of the cellar stair"):
			await key_hold(KEY_W, false)
			aim(f[0] + Vector3(0, 0.6, 0)); await secs(0.3); await snap("cellar_down")
			if await walk_to(f[0], "DOWN the cellar stair", 0.5):
				if await nav_to(_room_on(-1), "across the cellar"):
					print("ROUTE reached the cellar, hose out %.1f m" % player.hose.length)
					if await nav_to(f[0], "back to the foot of the cellar stair"):
						if await walk_to(f[1], "UP the cellar stair", 0.5): print("ROUTE back up from the cellar")
	await key_hold(KEY_W, false)
	# Then every room in the house, without the line: can you get into all of it?
	player.nozzle_owner = -1
	player.slung = false
	var seen := 0
	var shut: Array = []
	for st in range(-house.below, house.floors):
		# get onto that storey by its stair, from wherever the last one left us
		var me: int = int(floor((player.global_position.y - house.origin.y + 0.35) / house.fh))
		while me != st and _route_fail < 6:
			var i: int = (me if st > me else me - 1) + house.below
			var ends: Array = [fl[i][0], fl[i][1]] if st > me else [fl[i][1], fl[i][0]]
			if not await nav_to(ends[0], "tour: to the stair"): break
			if not await walk_to(ends[1], "tour: along the stair", 0.5): break
			me = int(floor((player.global_position.y - house.origin.y + 0.35) / house.fh))
		if me != st: break
		for r in house.rooms:
			if int(r.floor) != st: continue
			keep.call()
			var rc: Rect2 = r.rect
			var c: Vector3 = house.origin + Vector3(rc.get_center().x, st * house.fh + 0.05, rc.get_center().y)
			var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, player.global_position, c, true, 1 << (st + house.below))
			var endp: Vector3 = path[path.size() - 1] if path.size() > 0 else player.global_position
			var inside_it: bool = rc.grow(0.05).has_point(Vector2(endp.x - house.origin.x, endp.z - house.origin.z))
			var okr := inside_it
			if okr:
				for i in range(1, path.size()):
					if not await walk_to(Vector3(path[i].x, player.global_position.y, path[i].z), "tour: into %s" % r.name, 0.3):
						okr = false
						break
			if okr: seen += 1
			else: shut.append("%s (storey %d)%s" % [r.name, st, "" if inside_it else " - no route on the mesh"])
	await key_hold(KEY_W, false)
	print("ROUTE rooms entered %d of %d%s" % [seen, house.rooms.size(), "" if shut.is_empty() else "  CANNOT ENTER: " + ", ".join(shut)])
	print("ROUTE %s: %s" % [mission.name, "ALL WALKED" if _route_fail == 0 and shut.is_empty() else "%d FAILURES" % (_route_fail + shut.size())])
	leave()


## Which rooms the mesh joins up, and what is standing in each doorway.
func nav_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.0)
	sim.set_process(false)
	var map := get_world_3d().navigation_map
	print("NAV %s plan rooms %d" % [mission.name, house.rooms.size()])
	for st in range(-house.below, house.floors):
		var lay: int = 1 << (st + house.below)
		var here: Array = house.rooms.filter(func(r): return int(r.floor) == st)
		# every room against the first on its storey: one mesh, or islands?
		var c0: Vector3 = house.origin + Vector3(here[0].rect.get_center().x, st * house.fh + 0.1, here[0].rect.get_center().y)
		for r in here:
			var rc: Rect2 = r.rect
			var c: Vector3 = house.origin + Vector3(rc.get_center().x, st * house.fh + 0.1, rc.get_center().y)
			var path := NavigationServer3D.map_get_path(map, c0, c, true, lay)
			var e: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3.INF
			var s0: Vector3 = path[0] if path.size() > 0 else Vector3.INF
			print("  storey %d  %-14s from %s: starts %.2f m off, ends %.2f m from its middle  %s" % [st, r.name, here[0].name,
					Vector2(s0.x - c0.x, s0.z - c0.z).length(), Vector2(e.x - c.x, e.z - c.z).length(),
					"joined" if rc.grow(0.05).has_point(Vector2(e.x - house.origin.x, e.z - house.origin.z)) else "CUT OFF"])
	# what is in each doorway
	var space := get_world_3d().direct_space_state
	for o in house.plan.openings:
		if o[0] == "window": continue
		var axis: int = o[2]
		var y: float = float(o[1]) * house.fh
		var mid: Vector3 = house.origin + (Vector3(o[3], y + 1.0, o[4]) if axis == 0 else Vector3(o[4], y + 1.0, o[3]))
		var bx := BoxShape3D.new()
		bx.size = (Vector3(0.9, 1.7, float(o[5]) - 0.12) if axis == 0 else Vector3(float(o[5]) - 0.12, 1.7, 0.9))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = bx
		q.transform = Transform3D(Basis.IDENTITY, mid)
		q.collision_mask = 1
		var hits := space.intersect_shape(q, 8)
		var what := ""
		for h in hits:
			if h.collider.has_meta("owner_node"): continue     # the door itself
			var sh: Node = h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape))
			if sh is CollisionShape3D and sh.shape is BoxShape3D:
				what += "  box c(%.2f,%.2f,%.2f) s(%.2f,%.2f,%.2f)" % [sh.global_position.x - house.origin.x, sh.global_position.y, sh.global_position.z - house.origin.z, sh.shape.size.x, sh.shape.size.y, sh.shape.size.z]
			else: what += "  " + str(h.collider.name)
		# can a body actually get through, and does the mesh think so?
		var n: Vector3 = Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
		var feet: Vector3 = Vector3(mid.x, y + 0.06, mid.z)
		var thru := "?"
		if o[8] != "exterior":
			for d in house.doors: d.body.collision_layer = 4
			var xf := Transform3D(Basis.IDENTITY, feet - n * 0.9)
			var kc := KinematicCollision3D.new()
			thru = "body passes"
			if player.test_move(xf, n * 1.8, kc):
				thru = "BODY STOPS after %.2f m on %s" % [kc.get_travel().length(), kc.get_collider().name]
				var sh2: Node = kc.get_collider().shape_owner_get_owner(kc.get_collider().shape_find_owner(kc.get_collider_shape_index()))
				if sh2 is CollisionShape3D and sh2.shape is BoxShape3D:
					thru += " box c(%.2f,%.2f,%.2f) s(%.2f,%.2f,%.2f)" % [sh2.global_position.x - house.origin.x, sh2.global_position.y, sh2.global_position.z - house.origin.z, sh2.shape.size.x, sh2.shape.size.y, sh2.shape.size.z]
		var near: Vector3 = NavigationServer3D.map_get_closest_point(map, feet)
		print("  %s storey %d axis %d plane %.1f at %.2f w %.1f: %s | %s | mesh %.2f m away" % [o[0], o[1], axis, o[3], o[4], o[5], "clear" if what == "" else "BLOCKED BY" + what, thru, Vector2(near.x - feet.x, near.z - feet.z).length()])
	leave()


## Is everything in the house where a house would have it? Plan data and
## furniture against each other: openings that share a wall, things standing in
## doorways, through walls, in each other, in the stairwell, across windows.
func audit_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.0)
	sim.set_process(false)
	var h: House = house
	var bad := 0
	print("AUDIT %s (%s)" % [mission.name, mission.plan])
	# 1. openings that overlap on the same wall
	var ops: Array = h.plan.openings
	for i in ops.size():
		for j in range(i + 1, ops.size()):
			var p: Array = ops[i]
			var q: Array = ops[j]
			if p[1] != q[1] or p[2] != q[2] or absf(float(p[3]) - float(q[3])) > 0.01: continue
			var gap: float = absf(float(p[4]) - float(q[4])) - (float(p[5]) + float(q[5])) * 0.5
			if gap < 0.2:
				bad += 1
				print("  OPENINGS %s at %.2f (w %.1f) and %s at %.2f (w %.1f) on storey %d axis %d plane %.1f: %s" % [p[0], p[4], p[5], q[0], q[4], q[5], p[1], p[2], p[3], "OVERLAP by %.2f" % -gap if gap < 0.0 else "only %.2f apart" % gap])
	# gather the furniture: one box per collider, in house coordinates
	var boxes: Array = []
	for c in h.body.get_children():
		if not (c is CollisionShape3D and c.has_meta("pid") and c.shape is BoxShape3D): continue
		var half: Vector3 = c.shape.size * 0.5
		var bx: Basis = c.global_transform.basis
		var ext := Vector3(absf(bx.x.x) * half.x + absf(bx.z.x) * half.z, half.y, absf(bx.x.z) * half.x + absf(bx.z.z) * half.z)
		var ctr: Vector3 = c.global_position - h.origin
		# what stands out of doors (a car on the drive, two in the road) is not furniture
		if not Rect2(Vector2.ZERO, h.size).has_point(Vector2(ctr.x, ctr.z)): continue
		boxes.append({pid = int(c.get_meta("pid")), name = str(c.get_meta("prop", "?")), lo = ctr - ext, hi = ctr + ext})
	var tell := func(b: Dictionary) -> String:
		return "%s x %.2f..%.2f z %.2f..%.2f y %.2f..%.2f" % [b.name, b.lo.x, b.hi.x, b.lo.z, b.hi.z, b.lo.y, b.hi.y]
	# 2. doorways: 0.75 m clear on both sides, the full width of the opening
	for o in ops:
		if o[0] == "window": continue
		var y: float = float(o[1]) * h.fh
		var lo: Vector3
		var hi: Vector3
		var w: float = float(o[5]) * 0.5 - 0.02
		if o[2] == 0:
			lo = Vector3(float(o[3]) - 0.75, y + 0.05, float(o[4]) - w); hi = Vector3(float(o[3]) + 0.75, y + 1.9, float(o[4]) + w)
		else:
			lo = Vector3(float(o[4]) - w, y + 0.05, float(o[3]) - 0.75); hi = Vector3(float(o[4]) + w, y + 1.9, float(o[3]) + 0.75)
		for b in boxes:
			if b.lo.x < hi.x and b.hi.x > lo.x and b.lo.z < hi.z and b.hi.z > lo.z and b.lo.y < hi.y and b.hi.y > lo.y:
				bad += 1
				print("  DOORWAY %s storey %d axis %d plane %.1f at %.2f: %s is in it" % [o[0], o[1], o[2], o[3], o[4], tell.call(b)])
	# 3. through a wall: every box inside the room its middle is in
	for b in boxes:
		var mid: Vector3 = (b.lo + b.hi) * 0.5
		var f: int = int(floor((b.lo.y + 0.3) / h.fh))
		var found := false
		for r in h.rooms:
			if int(r.floor) != f: continue
			var rc: Rect2 = r.rect
			if not rc.has_point(Vector2(mid.x, mid.z)): continue
			found = true
			var over: float = maxf(maxf(rc.position.x - b.lo.x, b.hi.x - rc.end.x), maxf(rc.position.y - b.lo.z, b.hi.z - rc.end.y)) + 0.07
			if over > 0.03:
				bad += 1
				print("  WALL %s in %s pokes %.2f m into the wall" % [tell.call(b), r.name, over])
		if not found:
			bad += 1
			print("  NOWHERE %s is in no room" % tell.call(b))
	# 4. in each other
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var p: Dictionary = boxes[i]
			var q: Dictionary = boxes[j]
			if p.pid == q.pid: continue
			var ox: float = minf(p.hi.x, q.hi.x) - maxf(p.lo.x, q.lo.x)
			var oy: float = minf(p.hi.y, q.hi.y) - maxf(p.lo.y, q.lo.y)
			var oz: float = minf(p.hi.z, q.hi.z) - maxf(p.lo.z, q.lo.z)
			if ox > 0.04 and oy > 0.04 and oz > 0.04:
				bad += 1
				print("  CLASH %s  and  %s  overlap %.2f x %.2f" % [tell.call(p), tell.call(q), ox, oz])
	# 5. the stairwell and its two ends
	if h.plan.stairs.size.x > 0.0:
		var well: Rect2 = (h.plan.stairs as Rect2).grow_individual(0.0, 1.0, 0.0, 1.0)
		for b in boxes:
			if b.lo.x < well.end.x and b.hi.x > well.position.x and b.lo.z < well.end.y and b.hi.z > well.position.y:
				bad += 1
				print("  STAIR %s is in the stairwell or at its foot or head" % tell.call(b))
	# 6. tall things across windows
	for o in ops:
		if o[0] != "window": continue
		var y: float = float(o[1]) * h.fh
		var sill: float = y + float(o[6])
		var w: float = float(o[5]) * 0.5
		var lo: Vector3
		var hi: Vector3
		if o[2] == 0:
			lo = Vector3(float(o[3]) - 0.7, sill + 0.25, float(o[4]) - w); hi = Vector3(float(o[3]) + 0.7, sill + float(o[7]), float(o[4]) + w)
		else:
			lo = Vector3(float(o[4]) - w, sill + 0.25, float(o[3]) - 0.7); hi = Vector3(float(o[4]) + w, sill + float(o[7]), float(o[3]) + 0.7)
		for b in boxes:
			if b.name == "curtains": continue
			if b.lo.x < hi.x - 0.1 and b.hi.x > lo.x + 0.1 and b.lo.z < hi.z - 0.1 and b.hi.z > lo.z + 0.1 and b.hi.y > lo.y and b.lo.y < hi.y:
				bad += 1
				print("  WINDOW storey %d axis %d plane %.1f at %.2f: %s stands across it" % [o[1], o[2], o[3], o[4], tell.call(b)])
	# 7. the mesh: every room joined to the front door
	var map := get_world_3d().navigation_map
	for st in range(-h.below, h.floors):
		var here: Array = h.rooms.filter(func(r): return int(r.floor) == st)
		var from: Vector3 = h.origin + Vector3(here[0].rect.get_center().x, st * h.fh + 0.1, here[0].rect.get_center().y)
		if st == 0:
			for d in h.doors:
				if d.kind == "exterior" and d.global_position.z > from.z: from = d.global_position + Vector3(0, 0.1, -0.9)
		elif not h.flights.is_empty():
			var fl: Array = h.flights[clampi(st - 1 + h.below, 0, h.flights.size() - 1)]
			from = fl[1] if st > 0 else fl[0]
		for r in here:
			var rc: Rect2 = r.rect
			var c: Vector3 = h.origin + Vector3(rc.get_center().x, st * h.fh + 0.1, rc.get_center().y)
			var path := NavigationServer3D.map_get_path(map, from, c, true, 1 << (st + h.below))
			var e: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3.INF
			if not rc.grow(0.05).has_point(Vector2(e.x - h.origin.x, e.z - h.origin.z)):
				bad += 1
				print("  MESH %s (storey %d) is cut off from the way in" % [r.name, st])
	# 9. the shell: from the street, the first thing in the way of your eye must be
	# the outside of the house. A missing or inside-out piece of wall or gable
	# is something you can see through, whatever the collision says.
	var tris: Array = []            # [a, b, c, two_sided]
	for node in h.get_children():
		if not (node is MeshInstance3D and node.name in ["Mesh_skin", "Mesh_roof"]): continue
		var arr: Array = node.mesh.surface_get_arrays(0)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var gx: Transform3D = node.global_transform
		for t in range(0, ii.size(), 3): tris.append([gx * vv[ii[t]], gx * vv[ii[t + 1]], gx * vv[ii[t + 2]], node.name == "Mesh_roof"])
	var top: float = h.fh * h.floors
	var rh: float = h.size.y * 0.5 * 0.52
	var rays: Array = []            # [from, dir, how far in the surface may be, what]
	for sx in ([] if h.site else [-1.0, 1.0]): # the gable ends, and the side walls below them (a flat roof has none)
		var x: float = h.origin.x + (h.size.x if sx > 0.0 else 0.0) + sx * 4.0
		for kz in 7:
			var fz: float = (kz + 0.5) / 7.0
			var z: float = h.origin.z + h.size.y * fz
			var peak: float = rh * (1.0 - absf(fz - 0.5) * 2.0)
			for ky in 3:
				var y: float = top + peak * (0.15 + 0.3 * ky)
				rays.append([Vector3(x, y, z), Vector3(-sx, 0, 0), 4.6, "%s gable, %.1f m along and %.1f m up" % ["east" if sx > 0.0 else "west", h.size.y * fz, y]])
	for side in 4: # every wall, between its openings
		var axis := 0 if side < 2 else 2
		var plane: float = [0.0, h.size.x, 0.0, h.size.y][side]
		var out := -1.0 if side % 2 == 0 else 1.0
		var ln: float = h.size.y if axis == 0 else h.size.x
		for f in h.floors:
			for k in int(ln / 0.5):
				var u := 0.25 + k * 0.5
				var clear := true
				for o in ops:
					if int(o[1]) == f and int(o[2]) == axis and absf(float(o[3]) - plane) < 0.01 and absf(float(o[4]) - u) < float(o[5]) * 0.5 + 0.2: clear = false
				if not clear: continue
				for y in [f * h.fh + 0.5, f * h.fh + 1.4]:
					var from: Vector3 = h.origin + (Vector3(plane + out * 4.0, y, u) if axis == 0 else Vector3(u, y, plane + out * 4.0))
					rays.append([from, Vector3(-out, 0, 0) if axis == 0 else Vector3(0, 0, -out), 4.4, "%s wall storey %d, %.1f m along" % [["west", "east", "back", "front"][side], f, u]])
	for kx in 6: # and the roof, from above
		for kz in 6:
			var from: Vector3 = h.origin + Vector3(h.size.x * (kx + 0.5) / 6.0, top + rh + 4.0, h.size.y * (kz + 0.5) / 6.0)
			rays.append([from, Vector3(0, -1, 0), rh + 4.4, "roof from above at %.1f, %.1f" % [from.x - h.origin.x, from.z - h.origin.z]])
	var holes := 0
	for r in rays:
		var from: Vector3 = r[0]
		var dir: Vector3 = r[1]
		var best := 1e9
		var front := false
		for t in tris:
			var ta: Vector3 = t[0]
			var tb: Vector3 = t[1]
			var tc: Vector3 = t[2]
			# cheap rejection on the two axes the ray does not travel along
			if dir.x == 0.0 and (minf(ta.x, minf(tb.x, tc.x)) > from.x or maxf(ta.x, maxf(tb.x, tc.x)) < from.x): continue
			if dir.y == 0.0 and (minf(ta.y, minf(tb.y, tc.y)) > from.y or maxf(ta.y, maxf(tb.y, tc.y)) < from.y): continue
			if dir.z == 0.0 and (minf(ta.z, minf(tb.z, tc.z)) > from.z or maxf(ta.z, maxf(tb.z, tc.z)) < from.z): continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, ta, tb, tc)
			if hit == null: continue
			var d: float = (hit as Vector3).distance_to(from)
			var faces: bool = t[3] or (tc - ta).cross(tb - ta).dot(dir) < 0.0
			if d < best - 0.004 or (absf(d - best) <= 0.004 and faces and not front):
				best = d
				front = faces
		var why := ""
		if best > 1e8: why = "there is nothing there at all"
		elif not front: why = "the first surface is inside out, so it is not drawn and you see through it"
		elif best > r[2]: why = "the first surface is %.2f m further in than the wall should be" % (best - 4.0)
		if why != "":
			holes += 1
			if holes <= 8: print("  SHELL %s: %s" % [r[3], why])
	if holes > 8: print("  SHELL ... and %d more" % (holes - 8))
	bad += holes
	print("AUDIT shell: %d sight lines, %d see-through" % [rays.size(), holes])
	# The fire's own map of the house must agree with the house you walk through:
	# every door, window and arch cut where it stands, and the top ceiling where it is.
	var off := 0
	for d in h.doors:
		var cy: int = sim.cell(d.global_position + Vector3(0, 0.4, 0)).y
		var cq: Vector3i = sim.cell(d.global_position + Vector3(0, 0.4, 0))
		if cy < d.cells_a.y or cy >= d.cells_b.y or absi(cq[d.axis] - d.cells_a[d.axis]) > 1:
			off += 1; print("  SIM door at %s is cut at the wrong place in the fire's map" % str((d.global_position - h.origin).snappedf(0.1)))
	for w in h.windows:
		var wq: Vector3i = sim.cell(w.global_position + Vector3(0, w.height * 0.4, 0))
		if wq.y < w.cells_a.y or wq.y >= w.cells_b.y or absi(wq[w.axis] - w.cells_a[w.axis]) > 1:
			off += 1; print("  SIM window at %s is cut at the wrong place in the fire's map" % str((w.global_position - h.origin).snappedf(0.1)))
	for o in ops:
		if str(o[0]) != "arch": continue
		var axis: int = int(o[2])
		var at: Vector3 = h.origin + (Vector3(float(o[3]) + 0.05, int(o[1]) * h.fh + 1.0, float(o[4])) if axis == 0 else Vector3(float(o[4]), int(o[1]) * h.fh + 1.0, float(o[3]) + 0.05))
		var q: Vector3i = sim.cell(at)
		# a call whose fire is in the road keeps its grid there: the house is outside it
		var rel: Vector3 = at - sim.org
		if rel.x < 0.0 or rel.z < 0.0 or rel.x > FireSim.SIZE.x or rel.z > FireSim.SIZE.z: continue
		if not sim.face_open(axis, Vector3i(q.x / 2, q.y, q.z / 2)):
			off += 1; print("  SIM arch at %.1f, %.1f on storey %d is a wall in the fire's map" % [float(o[3]), float(o[4]), int(o[1])])
	var sealed := 0
	var vented_now := 0
	for kx in int(h.size.x):
		for kz in int(h.size.y):
			var q: Vector3i = sim.cell(h.origin + Vector3(kx + 0.5, h.floors * h.fh + 0.05, kz + 0.5))
			if sim.face_open(1, Vector3i(q.x / 2, q.y, q.z / 2)): vented_now += 1
			else: sealed += 1
	if vented_now != h.vents:
		off += 1; print("  SIM the top ceiling has %d bays open in the fire's map; the house says %d" % [vented_now, h.vents])
	print("AUDIT fire map: %d doors, %d windows, top ceiling %d sound and %d open: %d wrong" % [h.doors.size(), h.windows.size(), sealed, vented_now, off])
	bad += off
	print("AUDIT %s: %s" % [mission.name, "CLEAN" if bad == 0 else "%d PROBLEMS" % bad])
	var dump := {plan = str(mission.plan), size = [h.size.x, h.size.y], fh = h.fh, floors = h.floors, below = h.below,
			stairs = [h.plan.stairs.position.x, h.plan.stairs.position.y, h.plan.stairs.size.x, h.plan.stairs.size.y],
			rooms = h.rooms.map(func(r): return [r.name, r.floor, r.rect.position.x, r.rect.position.y, r.rect.size.x, r.rect.size.y, r.flooring]),
			openings = ops,
			boxes = boxes.map(func(b): return [b.name, b.pid, b.lo.x, b.lo.y, b.lo.z, b.hi.x, b.hi.y, b.hi.z])}
	var f := FileAccess.open(a.out + "/plan_%s.json" % a.tag, FileAccess.WRITE)
	f.store_string(JSON.stringify(dump))
	f.close()
	leave()


## A look at every room and every side of the house, before the fire: lights
## on, nothing burning. What the place looks like, not how it plays.
func tour_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.0)
	sim.set_process(false)
	hud.visible = false
	player.nozzle_owner = -1
	player.slung = false
	for d in house.doors: d.locked = false; d.set_open(1.0, Vector3(0, 0, 30))
	player.set_physics_process(false)
	await secs(0.8)
	var mid: Vector3 = house.origin + Vector3(house.size.x * 0.5, 0.0, house.size.y * 0.5)
	var k := 0
	var views := [Vector3(-2, 1.7, 14), Vector3(9, 1.7, 11), Vector3(-12, 2.2, 6), Vector3(11, 1.7, -9), Vector3(-9, 1.7, -10), Vector3(0, 9.5, 15)]
	if house.plan.get("attached", false): views = [Vector3(-2, 1.7, 14), Vector3(11, 1.7, 12), Vector3(-22, 2.2, 10), Vector3(3, 1.7, -11), Vector3(-21, 1.7, -9), Vector3(0, 12, 20)]
	for v in views:
		player.global_position = Vector3(v.x, 0.05, v.z)
		player.head.position.y = v.y
		aim(mid + Vector3(0, house.fh * house.floors * 0.45, 0)); await secs(0.35)
		await snap("x%d" % k)
		k += 1
	player.head.position.y = 1.62
	for r in house.rooms:
		var rc: Rect2 = r.rect
		var y: float = float(r.floor) * house.fh + 0.05
		# from two opposite corners, looking across the room
		for c in [[0.16, 0.84], [0.84, 0.16]]:
			var at: Vector3 = house.origin + Vector3(rc.position.x + rc.size.x * c[0], y, rc.position.y + rc.size.y * c[1])
			var to: Vector3 = house.origin + Vector3(rc.position.x + rc.size.x * (1.0 - c[0]), y + 1.1, rc.position.y + rc.size.y * (1.0 - c[1]))
			player.global_position = at
			aim(to); await secs(0.3)
			await snap("r%02d_%s_%d" % [house.rooms.find(r), str(r.name).replace(" ", "").replace("'", ""), 0 if c[0] < 0.5 else 1])
	leave()


## Putting the line down and picking it up again, on keys and on a pad.
func drop_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.get("mission", 0))); _go(); await secs(1.2)
	sim.set_process(false)
	hold_open = true
	var bad := 0
	var said: Array = []
	player.message.connect(func(t, _s): said.append(t))
	var check := func(what: String, ok: bool, more := "") -> void:
		print("DROP %-52s %s %s" % [what, "ok" if ok else "FAILED", more])
		if not ok: bad += 1
	check.call("starts with the nozzle in hand", player.nozzle_owner >= 0 and player.tool == "nozzle")
	await key_tap(KEY_G)
	var np: Vector3 = player.nozzle.global_position
	check.call("G puts it down", player.nozzle_owner < 0 and not player.slung, "at %.2f m, %.2f up" % [Vector2(np.x - player.global_position.x, np.z - player.global_position.z).length(), np.y - player.global_position.y])
	check.call("it lies on the ground in front of you", absf(np.y - player.global_position.y - 0.06) < 0.05 and np.distance_to(player.global_position) < 0.6)
	check.call("it says so", said.size() > 0 and str(said[-1]).begins_with("Line down"), str(said[-1]) if said.size() > 0 else "")
	check.call("hands are empty", player.held[1] == "")
	var len0: float = player.hose.length
	# walk off without it: the hose stays put
	player.yaw += PI
	await key_hold(KEY_W, true); await secs(1.6); await key_hold(KEY_W, false); await secs(0.2)
	var away: float = player.global_position.distance_to(np)
	check.call("walk away and the hose stays where it is", absf(player.hose.length - len0) < 0.05 and away > 1.8, "%.1f m away, hose %.1f -> %.1f m" % [away, len0, player.hose.length])
	check.call("the nozzle has not moved", player.nozzle.global_position.distance_to(np) < 0.01)
	await key_tap(KEY_G)
	check.call("G again says it is already down", str(said[-1]).contains("already down") or str(said[-1]).contains("metres away"), str(said[-1]))
	# come back, look at it, pick it up with E
	player.yaw += PI
	await key_hold(KEY_W, true)
	for k in 400:
		await get_tree().physics_frame
		if player.global_position.distance_to(np) < 1.2: break
	await key_hold(KEY_W, false); await secs(0.3)
	check.call("near it the prompt offers it", player.prompt.contains("Pick up nozzle"), player.prompt)
	await key_tap(KEY_E)
	check.call("E picks it up", player.nozzle_owner >= 0 and player.tool == "nozzle")
	# on the belt with the axe out, then dropped: the axe stays in the hand
	await key_tap(KEY_2)
	check.call("axe out, line slung", player.slung and player.tool == "axe")
	await key_tap(KEY_G)
	check.call("G drops the slung line, keeps the axe", not player.slung and player.nozzle_owner < 0 and player.tool == "axe")
	await key_tap(KEY_1)
	check.call("1 takes it back from beside you", player.nozzle_owner >= 0 and player.tool == "nozzle")
	# on a pad
	await btn(JOY_BUTTON_BACK)
	check.call("View button on a pad puts it down", player.nozzle_owner < 0 and not player.slung)
	await btn(JOY_BUTTON_DPAD_UP)
	check.call("D-pad up takes it back", player.nozzle_owner >= 0)
	# facing a wall, nose to it: it must not go through
	var front: Door = null
	for d in house.doors:
		if d.kind == "exterior" and (front == null or d.global_position.z > front.global_position.z): front = d
	player.global_position = Vector3(front.global_position.x + 2.2, 0.05, house.origin.z + house.size.y + 0.42)
	player.yaw = 0.0
	player.pitch = 0.0
	await secs(0.4)
	await key_tap(KEY_G)
	np = player.nozzle.global_position
	check.call("dropped nose to a wall, it stays this side of it", np.z > house.origin.z + house.size.y + 0.1, "nozzle z %.2f, wall face %.2f" % [np.z, house.origin.z + house.size.y + 0.12])
	# and you cannot spray what you are not holding
	await secs(0.2)
	player.auto_fire = true
	await secs(0.5)
	check.call("no water without it in your hands", player.flow < 0.01, "flow %.2f" % player.flow)
	player.auto_fire = false
	print("DROP: %s" % ("ALL GOOD" if bad == 0 else "%d FAILED" % bad))
	leave()


## Water from a fixed tip onto a point for a while, as foam or not: the same
## routine the hand line and the gun use.
func hose_on(target: Vector3, t: float, foam: bool, lpm := 380.0) -> void:
	var from := target + Vector3(0.6, 1.5, 0.9)
	var left := t
	while left > 0.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		left -= dt
		Jet.throw(self, get_viewport().get_world_3d().direct_space_state, from, target - from, lpm, 5.0, 0.35, dt, [player.get_rid()], foam, 1.0, foam_rich if foam else 1.0)


func burn_at(pts: Array) -> float:
	var sum := 0.0
	for p in pts: sum += sim.sample(p).burn
	return sum


func heard_since(n: int, what: String) -> bool:
	for i in range(n, heard.size()):
		if str(heard[i]).to_lower().contains(what.to_lower()): return true
	return false


## The eras, the foam, the gun and the roof: that each does what its briefing says.
func heavy_test() -> void:
	while state != "menu": await frames(1)
	var bad := [0]
	var check := func(what: String, ok: bool, more := "") -> void:
		print("HEAVY %-62s %s %s" % [what, "ok" if ok else "FAILED", more])
		if not ok: bad[0] += 1
	var all := Missions.all()
	var idx := {}
	for i in all.size(): idx[all[i].id] = i
	# ------------------------------------------------------------ the eras
	dept = Dept.fresh()
	check.call("a new company is a volunteer company", Dept.era_of(dept) == 0 and not owns("tic"))
	var open_calls := 0
	for m in all: if Dept.missing(dept, m).is_empty(): open_calls += 1
	check.call("it can go to every house fire, the car on the drive, and the next call", open_calls == 12, "%d calls open" % open_calls)
	for id in ["spill", "roof", "solvent", "row"]:
		check.call("it is not sent to '%s'" % all[idx[id]].name, not Dept.missing(dept, all[idx[id]]).is_empty(), str(Dept.missing(dept, all[idx[id]])))
	dept.money = 400000
	dept.xp = 30000
	_buy("deck")
	check.call("career kit cannot be bought before the charter", not owns("deck"))
	for id in ["tic", "bottle", "gear", "era_career", "foam", "deck", "pump"]: _buy(id)
	check.call("the charter makes it a career department", Dept.era_of(dept) == 1 and owns("deck") and owns("foam"))
	check.call("now it is sent to the spill and the roof", Dept.missing(dept, all[idx.spill]).is_empty() and Dept.missing(dept, all[idx.roof]).is_empty())
	check.call("but not to the regional calls", not Dept.missing(dept, all[idx.solvent]).is_empty() and not Dept.missing(dept, all[idx.row]).is_empty(), str(Dept.missing(dept, all[idx.row])))
	var old := {xp = 700, money = 50, shifts = 4, owned = ["bottle", "line"], earned = 900}
	var d2 := Dept.fresh()
	d2.v = 1
	for k in d2.keys(): if old.has(k): d2[k] = old[k]
	d2 = Dept.migrate(d2)
	check.call("an old save keeps its camera and its standing", "tic" in d2.owned and "era_career" in d2.owned and int(d2.xp) == 700, str(d2.owned))
	var r1: Dictionary = Dept.reward("both", 1.0, 0.8, 2, "clear", 0.7)
	var r3: Dictionary = Dept.reward("both", 1.0, 0.8, 2, "clear", 0.7, 3.0)
	check.call("a heavy call pays like one", int(r3.pay) > int(r1.pay) * 2.5, "$%d against $%d" % [int(r3.pay), int(r1.pay)])

	# ------------------------------------------------------------ foam on burning liquid
	await start(idx.spill); _go(); await secs(1.0)
	hold_open = true
	player.global_position = Vector3(1.7, 0.05, 14.0)
	check.call("the spill call has no gun order it cannot use, and has foam", crew.menu.any(func(o): return o.id == "foam") and foam_left == 4000.0, "%d orders" % crew.menu.size())
	var o := house.origin
	var pool: Array = [o + Vector3(9.7, 0.12, 5.6), o + Vector3(9.9, 0.12, 6.6)]
	var rest: Array = [o + Vector3(13.0, 0.12, 4.8), o + Vector3(10.2, 0.12, 4.7), o + Vector3(9.8, 0.12, 8.0)]
	await secs(8.0)
	var b0 := burn_at(pool)
	check.call("the pool is burning when you arrive", b0 > 0.15 and burn_at(rest) > 0.1, "burn %.2f here, %.2f across the rest; %d cells in all" % [b0, burn_at(rest), sim.burn_cells])
	var c0 := burn_at(rest)
	for p in pool: await hose_on(p, 6.0, false)
	var b1 := burn_at(pool)
	var drift := burn_at(rest) / maxf(c0, 0.01)   # what the untouched part of the pool did meanwhile
	check.call("twelve seconds of water does not put it out", b1 > b0 * 0.6 * minf(drift, 1.0), "burn %.2f -> %.2f; untouched pool x%.2f; oxygen %.2f" % [b0, b1, drift, sim.sample(pool[0] + Vector3.UP).o])
	var n0 := heard.size()
	crew.order("foam")
	check.call("'foam' on the radio opens the proportioner", foam_on and heard_since(n0, "foam on"))
	var f0 := foam_left
	check.call("foam is drawn down as it is used", foaming(25.0) and absf(f0 - foam_left - 25.0) < 0.01)
	for p in pool: await hose_on(p, 6.0, true)
	await secs(2.0)
	var b2 := burn_at(pool)
	check.call("twelve seconds of foam does", b2 < b0 * 0.12, "burn %.2f -> %.2f" % [b1, b2])
	await secs(12.0)
	var b3 := burn_at(pool)
	check.call("the blanket holds with the rest of the pool still alight", b3 < b0 * 0.2 and burn_at(rest) > 0.1, "burn %.2f here, %.2f across the rest" % [b3, burn_at(rest)])
	player.global_position = o + Vector3(11.3, 0.05, 13.5)
	aim(o + Vector3(10.0, 0.4, 6.5))
	await secs(0.6)
	await snap("foam")
	foam_left = 10.0
	foaming(20.0)
	check.call("when the concentrate is gone you are told, and it is water again", not foam_on and heard_since(n0, "foam's gone"))

	# ------------------------------------------------------------ the gun and the roof
	state = "menu"
	await start(idx.roof); _go(); await secs(1.0)
	hold_open = true
	o = house.origin
	var top: float = house.fh * house.floors
	check.call("the engine has a gun on it, and the radio has the orders", monitor != null and crew.menu.any(func(q): return q.id == "gun"))
	check.call("the fire is through the roof on arrival", house.vents >= 6, "%d ceiling bays open, %d cells burning" % [house.vents, sim.burn_cells])
	player.global_position = Vector3(1.7, 0.05, 13.5)
	var sound := o + Vector3(7.0, 0, 8.0)
	sound.y = house.roof_y(sound)
	check.call("over the landing the roof is still sound", house.roof_state(sound) == 1)
	water_left = 500.0
	aim(sound)
	await frames(3)
	n0 = heard.size()
	gun_order(true)
	check.call("he will not open the gun into a nearly dry tank", not monitor.on and heard_since(n0, "hydrant"))
	hydrant_on = true
	n0 = heard.size()
	gun_order(true)
	var under := [o + Vector3(7.0, top - 0.6, 4.0), o + Vector3(7.0, top - 1.4, 5.0)]
	var t0 := 0.0
	while not (monitor.ready() and monitor.flow > 0.95) and t0 < 20.0:
		await secs(0.25)
		t0 += 0.25
	check.call("on the hydrant, he brings it round", monitor.on and monitor.ready(), "%.1f s to lay it" % t0)
	await secs(4.0)
	print("  gun: target %s yaw %.3f want %.3f pitch %.3f want %.3f tip %s bore %s" % [str(monitor.target.snappedf(0.01)), monitor._yaw, monitor._want_yaw, monitor._pitch, monitor._want_pitch, str(monitor.tip().snappedf(0.01)), str(monitor.bore().snappedf(0.01))])
	check.call("it lands where you were looking", monitor.landing != Vector3.INF and Vector2(monitor.landing.x - sound.x, monitor.landing.z - sound.z).length() < 2.6, "landing %s, asked for %s" % [str(monitor.landing.snappedf(0.1)), str(sound.snappedf(0.1))])
	check.call("on a sound roof it stops at the slates", monitor.landing.y > top, "landing %.1f m up, eaves at %.1f" % [monitor.landing.y, top])
	check.call("and he says so", heard_since(n0, "roof's still on"))
	await snap("gun_roof")
	# through the hole over the main bedroom
	var hole := o + Vector3(1.6, 0, 7.4)
	hole.y = house.roof_y(hole)
	var room: Array = []
	for dx in [-1.2, 0.0, 1.2]: for dz in [-1.2, 0.0, 1.2]: room.append(o + Vector3(1.9 + dx, house.fh + 0.9, 7.4 + dz))
	check.call("over the main bedroom it has burnt through", house.roof_state(hole) == 2)
	var g0 := burn_at(room)
	aim(hole)
	await frames(3)
	n0 = heard.size()
	gun_order(true)
	t0 = 0.0
	while not (monitor.ready() and monitor.flow > 0.95) and t0 < 20.0:
		await secs(0.25)
		t0 += 0.25
	var low := 99.0
	for k in 16:
		await secs(0.25)
		if monitor.landing != Vector3.INF: low = minf(low, monitor.landing.y)
	check.call("through a hole the stream goes on into the room", low < top - 0.5, "landing as low as %.1f m, ceiling at %.1f" % [low, top])
	print("  gun: saw %s watch %.1f told %s target %s heard %s" % [str(monitor._saw), monitor._watch, str(monitor._told), str(monitor.target.snappedf(0.1)), str(heard.slice(n0))])
	check.call("and he says that too", heard_since(n0, "going in through the roof"))
	await snap("gun_hole")
	await secs(16.0)
	var g1 := burn_at(room)
	check.call("twenty seconds of it knocks the room down", g1 < g0 * 0.35, "burn %.2f -> %.2f" % [g0, g1])
	# a window
	var win: HouseWindow = null
	for w in house.windows:
		if w.axis == 2 and w.outward > 0.0 and w.centre().y < house.fh and not w.broken: win = w
	if win:
		player.global_position = Vector3(win.centre().x, 0.05, 13.5)
		aim(win.centre())
		await frames(3)
		gun_order(true)
		t0 = 0.0
		while not win.broken and t0 < 20.0:
			await secs(0.25)
			t0 += 0.25
		check.call("a window does not stop it", win.broken, "%.1f s" % t0)
		await secs(1.5)
		await snap("gun_window")
	n0 = heard.size()
	crew.order("gun_off")
	await secs(1.5)
	check.call("'shut down' shuts it down", not monitor.on and monitor.flow < 0.05 and heard_since(n0, "shut"))
	print("HEAVY: ALL GOOD" if bad[0] == 0 else "HEAVY: %d FAILED" % bad[0])


## Every menu screen, as a picture, and that nothing on any of them is cut off.
func menus_test() -> void:
	while state != "menu": await frames(1)
	await secs(1.0)
	var bad := [0]
	var fits := func(what: String) -> void:
		await frames(4)
		var r: Rect2 = panel.root.get_global_rect()
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var out := 0
		var cut := 0
		for b in panel._all_buttons(panel.box, []):
			if not b.is_visible_in_tree(): continue
			var q: Rect2 = b.get_global_rect()
			var in_scroll := false
			var p: Node = b.get_parent()
			while p and p != panel.box:
				if p is ScrollContainer: in_scroll = true
				p = p.get_parent()
			if not in_scroll and (q.position.x < r.position.x - 1 or q.position.y < r.position.y - 1 or q.end.x > r.end.x + 1 or q.end.y > r.end.y + 1): out += 1
		var grew: bool = panel.root.size.x > Panel3.SZ.x + 1 or panel.root.size.y > Panel3.SZ.y + 1
		var off: bool = r.position.x < -1 or r.position.y < -1 or r.end.x > vp.x + 1 or r.end.y > vp.y + 1
		print("MENUS %-22s console %dx%d in %dx%d  %s  %d buttons outside" % [what, panel.root.size.x, panel.root.size.y, vp.x, vp.y, "GREW" if grew else ("OFF SCREEN" if off else "fits"), out])
		if grew or off or out > 0: bad[0] += 1
		await snap("ui_" + what)
	var all := Missions.all()
	await fits.call("board")
	panel._show("call11")
	await fits.call("board_locked")
	panel._show("call%d" % (all.size() - 1))
	await fits.call("board_random")
	for id in ["drive", "rtc", "ev", "school", "lesson", "ward", "evacuate", "arcade", "stock"]:
		for k in all.size():
			if all[k].id == id:
				panel._show("call%d" % k)
				await fits.call("board_" + id)
	panel.station(dept, "")
	await fits.call("station")
	panel._show("kit_era_career")
	await fits.call("station_charter")
	dept.money = 60000
	dept.xp = 7000
	for id in ["tic", "bottle", "gear", "era_career", "foam", "deck"]: _buy(id)
	panel._show("kit_crew")
	await fits.call("station_career")
	panel.menu(all, {supper = 8240, night = 6120, spill = 9030}, volume)
	panel._show("call10")
	await fits.call("board_career")
	panel.options(quality, full, big_text, look, show_fps, relaxed, hud_right)
	await fits.call("options")
	panel.access(true, 1, false)
	await fits.call("access")
	panel.help(false, false)
	await fits.call("keys")
	panel.help(false, true)
	await fits.call("pad")
	panel.brief(all[11], true)
	await fits.call("brief_roof")
	for id in ["rtc", "evacuate", "lesson"]:
		for k in all.size():
			if all[k].id == id:
				panel.brief(all[k], true)
				await fits.call("brief_" + id)
	panel.brief(all[1], false)
	await fits.call("brief_enroute")
	await start(1); _go(); await secs(4.0)
	say("Engine Four, the stairs are pulling smoke.", 3.0)
	pause()
	await fits.call("pause")
	panel._show("p_end")
	await fits.call("pause_end")
	_resume()
	finish("command")
	await secs(2.0)
	await fits.call("results")
	print("MENUS: ALL FIT" if bad[0] == 0 else "MENUS: %d SCREENS WRONG" % bad[0])
	leave(0 if bad[0] == 0 else 1)


var gun_k := 0
## Room by room: how hot, how much is burning, how much air, as a call goes on unattended.
func probe_test() -> void:
	while state != "menu": await frames(1)
	var m0: Dictionary = Missions.all()[int(a.mission)].duplicate(true)
	if a.has("full"):   # a department that owns everything
		dept = Dept.fresh()
		for u in Dept.kit(): dept.owned.append(u.id)
	if a.has("nospill"): m0.erase("spill")
	if a.has("noclutter"): m0.clutter = 0.0
	if a.has("one"): m0.erase("fires")
	if a.has("burn"): m0.burn = int(a.burn)
	if a.has("ventat"): m0.vent_at = float(a.ventat)
	if a.has("load"): m0.load = float(a.load)
	if a.has("vr"): m0.vent_radius = float(a.vr)
	if a.has("growth"): m0.growth = float(a.growth)
	if a.has("open"): m0.open = Array(str(a.open).split("_")).map(func(x): return int(x))
	await _start(m0); _go(); await secs(0.3)
	hold_open = true
	if a.has("vent"):
		for w in house.windows: if w.global_position.y < -0.1: w.shatter(); print("  broke the cellar window at %s" % str((w.global_position - house.origin).snappedf(0.1)))
	for i in house.doors.size(): if house.doors[i].open > 0.5: print("  door %d open at %s" % [i, str((house.doors[i].global_position - house.origin).snappedf(0.1))])
	for k in int(a.get("laps", 6)):
		var line := "t%3.0f burn %4d inv %.2f |" % [clock, sim.burn_cells, involved]
		for r in house.rooms:
			var hot := 0.0
			var burn := 0.0
			var o2 := 0.0
			for u in [0.25, 0.75]: for w in [0.25, 0.75]:
				var sp: Dictionary = sim.sample(house.room_point(r.name, u, w, 1.2))
				hot = maxf(hot, sp.t)
				o2 += sp.o * 0.25
				burn += sim.sample(house.room_point(r.name, u, w, 0.2)).burn + sp.burn
			line += " %s %d/%.1f/%.2f" % [str(r.name).substr(0, 9), hot, burn, o2]
		print(line)
		var who := "    "
		for v in victims: who += "%s hp %.2f  " % [v.label, v.hp]
		for i in house.doors.size():
			var dd: Door = house.doors[i]
			if dd.cooked > 1.0: who += " d%d %s%.0f/%.0f" % [i, "GONE " if dd.broken else "", dd.cooked, dd.life]
		print(who)
		# a crew that knows its job: hydrant, then the gun onto each hole in turn, as ordered from the street
		if a.has("gun") and monitor != null and clock >= float(a.gun) and m0.has("vented"):
			hydrant_on = true
			player.global_position = Vector3(1.7, 0.05, 13.5)
			var f: Array = m0.vented[gun_k % m0.vented.size()]
			gun_k += 1
			var hole: Vector3 = house.origin + Vector3(f[0], 0, f[1])
			hole.y = house.roof_y(hole)
			aim(hole)
			await frames(3)
			gun_order(true)
			print("    gun ordered onto %s: roof there is %d, %s" % [str((hole - house.origin).snappedf(0.1)), house.roof_state(hole), str(heard.slice(-1))])
		if a.has("map"):
			var lvl := float(a.map)
			for hgt in [0.3, 1.2, 2.1]:
				print("   map at floor %+.1f, %.1f m up (rows are z 0.5..9.5, columns x 0.5..11.5)" % [lvl, hgt])
				for zi in 10:
					var row := "   "
					for xi in 12:
						row += "%4d" % int(sim.sample(house.origin + Vector3(xi + 0.5, lvl + hgt, zi + 0.5)).t)
					print(row)
		await secs(float(a.get("every", 15.0)))



## The gun held on one hole in the roof: what it does to the room under it, second by second.
func gunwatch_test() -> void:
	while state != "menu": await frames(1)
	dept = Dept.fresh()
	for u in Dept.kit(): dept.owned.append(u.id)
	var m0: Dictionary = Missions.all()[int(a.mission)].duplicate(true)
	if a.has("load"): m0.load = float(a.load)
	await _start(m0); _go(); await secs(0.3)
	hold_open = true
	hydrant_on = true
	player.global_position = Vector3(1.7, 0.05, 13.5)
	var f: Array = m0.vented[int(a.get("hole", 0))]
	var hole: Vector3 = house.origin + Vector3(f[0], 0, f[1])
	hole.y = house.roof_y(hole)
	var room: Array = []
	for dx in [-1.2, 0.0, 1.2]: for dz in [-1.2, 0.0, 1.2]: room.append(house.origin + Vector3(f[0] + dx, house.fh * (house.floors - 1) + 0.9, f[1] + dz))
	var low: Array = []
	for p in room: low.append(Vector3(p.x, house.fh * (house.floors - 1) + 0.2, p.z))
	print("GUN before: room burn %.2f floor burn %.2f" % [burn_at(room), burn_at(low)])
	await secs(float(a.get("wait", 4.0)))
	aim(hole)
	await frames(3)
	gun_order(true)
	for k in int(a.get("laps", 12)):
		await secs(5.0)
		var s0: Dictionary = sim.sample(room[4])
		var s1: Dictionary = sim.sample(low[4])
		print("GUN t%3.0f on %s flow %.2f landing %s went_in %s | room burn %.2f floor burn %.2f | mid T %d wet %.2f, floor T %d ts %d wet %.2f fuel-burn %.2f | inv %.2f" % [clock, str(monitor.on), monitor.flow,
				str((monitor.landing - house.origin).snappedf(0.1)) if monitor.landing != Vector3.INF else "none", str(Jet.went_in), burn_at(room), burn_at(low), s0.t, s0.w, s1.t, s1.ts, s1.w, s1.burn, involved])


## The cellar window from outside and from inside, before the fire.
func well_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(0.6)
	sim.set_process(false)
	for w in house.windows:
		if w.global_position.y > -0.1: continue
		var nrm := Vector3(w.outward, 0, 0) if w.axis == 0 else Vector3(0, 0, w.outward)
		var side := nrm.cross(Vector3.UP)
		player.global_position = Vector3(w.global_position.x, 0.05, w.global_position.z) + nrm * 2.2 + side * 1.2
		aim(Vector3(w.global_position.x, 0.0, w.global_position.z) + nrm * 0.4)
		player.lamp = true
		await secs(0.5); await snap("well_out")
		player.global_position = w.global_position - nrm * 2.4 + Vector3(0, -w.global_position.y - house.fh + 0.05, 0)
		aim(w.global_position + Vector3(0, 0.2, 0))
		await secs(0.5); await snap("well_in")


## A tap on a movement key must nudge, never jump: no physics tick may move the
## body further than walking speed allows, on the street or on a floor indoors.
func tap_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.get("mission", 0))); _go(); await secs(0.8)
	var bad := 0
	var spots := [["street", player.global_position], ["hall", house.room_point("hall", 0.5, 0.5, 0.05)]]
	for spot in spots:
		for k in [[KEY_W, "W"], [KEY_A, "A"], [KEY_S, "S"], [KEY_D, "D"]]:
			var tps := float(Engine.physics_ticks_per_second)
			for hold: int in [1, int(tps * 0.05), int(tps * 1.5)]:
				player.global_position = spot[1]
				player.velocity = Vector3.ZERO
				for i in 20: await get_tree().physics_frame
				var from: Vector3 = player.global_position
				var last := from
				var worst := 0.0
				var e := InputEventKey.new(); e.physical_keycode = k[0]; e.keycode = k[0]; e.pressed = true
				Input.parse_input_event(e)
				for i in hold + 45:
					if i == hold:
						var u := InputEventKey.new(); u.physical_keycode = k[0]; u.keycode = k[0]; u.pressed = false
						Input.parse_input_event(u)
					await get_tree().physics_frame
					var p: Vector3 = player.global_position
					worst = maxf(worst, Vector2(p.x - last.x, p.z - last.z).length())
					last = p
				var went := Vector2(last.x - from.x, last.z - from.z).length()
				var cap := 1.55 / tps * 1.08
				var most: float = 1.55 * (hold / tps) + 0.16
				var ok: bool = worst <= cap and went <= most and (hold < tps or went > (2.0 if spot[0] == "street" else 0.3))
				if not ok: bad += 1
				print("TAP %-6s %s held %3d ticks: went %.3f m, biggest single step %.1f mm (walking allows %.1f)  %s" % [spot[0], k[1], hold, went, worst * 1000.0, cap * 1000.0, "ok" if ok else "FAIL"])
	print("TAP: %s" % ("ALL GOOD" if bad == 0 else "%d FAILURES" % bad))
	leave()


## F12 and Shift+F12, pressed as keys: two pictures on disk, the second
## without the gauges, and the gauges back afterwards.
func shot_test() -> void:
	while state != "menu": await frames(1)
	var dir: String = str(a.out) + "/f12"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + f)
	shot_dir = dir
	var bad := 0
	var got := []
	for where in ["menu", "play"]:
		if where == "play":
			await start(0); _go(); await secs(1.5)
		for shift in [false, true]:
			var e := InputEventKey.new(); e.physical_keycode = KEY_F12; e.keycode = KEY_F12; e.pressed = true; e.shift_pressed = shift
			Input.parse_input_event(e)
			await secs(1.3)
			var img := Image.load_from_file(last_shot)
			var ok: bool = img != null and img.get_size() == DisplayServer.window_get_size()
			got.append(img)
			if not ok: bad += 1
			print("SHOT %-5s %-9s %s  %s  hud back %s  %s" % [where, "no gauges" if shift else "as seen", last_shot.get_file(), str(img.get_size()) if img else "no file", str(hud.visible) if hud else "-", "ok" if ok else "FAIL"])
	# the gauges and the radio strip must be in one play picture and not the other
	var a0: Image = got[2]; var a1: Image = got[3]
	var diff := 0
	for y in range(0, a0.get_height(), 6):
		for x in range(0, a0.get_width(), 6):
			var c0 := a0.get_pixel(x, y); var c1 := a1.get_pixel(x, y)
			if absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b) > 0.25: diff += 1
	var hud_ok: bool = diff > 400 and hud.visible
	if not hud_ok: bad += 1
	print("SHOT with and without gauges differ in %d samples, gauges visible again %s  %s" % [diff, str(hud.visible), "ok" if hud_ok else "FAIL"])
	print("SHOT files on disk: %d" % DirAccess.get_files_at(dir).size())
	if DirAccess.get_files_at(dir).size() != 4: bad += 1
	print("SHOT: %s" % ("ALL GOOD" if bad == 0 else "%d FAILURES" % bad))
	leave()


## Every door leaf against its frame: the gap each side and at the head, and
## what is left under it. Then close-ups of one door of each kind.
func doors_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.get("mission", 0))); _go(); await secs(0.6)
	sim.set_process(false)
	var bad := 0
	var seen := {}
	for d in house.doors:
		d.target = 0.0; d.open = 0.0; d._apply(false)
	await frames(3)
	for i in house.doors.size():
		var d: Door = house.doors[i]
		var box := AABB()
		var first := true
		for c in d.body.get_children():
			if not (c is MeshInstance3D): continue
			var xf: Transform3D = d.global_transform.affine_inverse() * c.global_transform
			var bb: AABB = xf * c.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		# the leaf itself, without the handles that stand proud of it
		var lo_x := box.position.x; var hi_x := box.end.x
		var base: float = house.origin.y + floorf((d.global_position.y - house.origin.y + 0.3) / house.fh) * house.fh - d.global_position.y
		var left := lo_x - (-d.width * 0.5 + 0.02)
		var right := (d.width * 0.5 - 0.02) - hi_x
		var head := (base + d.height - 0.02) - box.end.y
		var under := box.position.y - base
		var lim := 0.0065 if d.kind != "garage" else 0.012
		if d.broken and d.target > 0.5:
			print("DOOR %2d %-8s burnt through before you arrived, stands open" % [i, d.kind])
			continue
		var ok: bool = left >= 0.0 and left <= lim and right >= 0.0 and right <= lim and head >= 0.0 and head <= lim and under >= 0.0 and under <= 0.016
		if not ok: bad += 1
		print("DOOR %2d %-8s %.2f x %.2f  gaps mm: hinge %5.1f  latch %5.1f  head %5.1f  under %5.1f   %s" % [i, d.kind, d.width, d.height, left * 1000.0, right * 1000.0, head * 1000.0, under * 1000.0, "ok" if ok else "FAIL"])
		if seen.has(d.kind) or not a.has("pics"): continue
		seen[d.kind] = true
		var nrm: Vector3 = d.global_transform.basis.z
		var side: Vector3 = d.global_transform.basis.x
		player.lamp = true
		for sgn in [1.0, -1.0]:
			var tagn := "%s_%s" % [d.kind, "a" if sgn > 0.0 else "b"]
			player.global_position = d.global_position + nrm * sgn * (1.9 if d.kind != "garage" else 3.4) + Vector3(0, 0.05 - d.global_position.y + (house.origin.y + floorf((d.global_position.y - house.origin.y + 0.3) / house.fh) * house.fh), 0)
			aim(d.global_position + Vector3(0, 1.15, 0)); await secs(0.4); await snap("door_" + tagn)
			if d.kind == "garage": continue
			player.global_position = d.global_position + nrm * sgn * 0.75 + side * (d.width * 0.5 - 0.25) + Vector3(0, 0.05, 0)
			aim(d.global_position + side * (d.width * 0.5 - 0.02) + Vector3(0, d.height - 0.05, 0)); await secs(0.4); await snap("door_" + tagn + "_head")
			player.crouch = 1.0
			player.global_position = d.global_position + nrm * sgn * 0.8 - side * (d.width * 0.5 - 0.3) + Vector3(0, 0.05, 0)
			aim(d.global_position - side * (d.width * 0.5 - 0.05) + Vector3(0, 0.1, 0)); await secs(0.7); await snap("door_" + tagn + "_foot")
			player.crouch = 0.0
		if d.kind != "garage":
			d.swing = 1.0; d.target = 1.0
			player.global_position = d.global_position - nrm * 1.5 + side * 0.5 + Vector3(0, 0.05, 0)
			aim(d.global_position - side * (d.width * 0.5) + Vector3(0, 1.3, 0)); await secs(1.2); await snap("door_%s_open" % d.kind)
			d.target = 0.0; await secs(1.0)
	print("DOORS: %s" % ("ALL FIT" if bad == 0 else "%d DO NOT FIT" % bad))
	leave()


## How smoke lies in each room: soot at five heights, floor to ceiling, as the
## fire grows from nothing. A layer reads as clear low and thick high, with the
## clear part shrinking; a stirred room reads the same at every height.
func layer_test() -> void:
	while state != "menu": await frames(1)
	var m0: Dictionary = Missions.all()[int(a.mission)].duplicate(true)
	m0.burn = int(a.get("burn", 4))
	if a.has("open"): m0.open = Array(str(a.open).split("_")).map(func(x): return int(x))
	await _start(m0); _go(); await secs(0.3)
	hold_open = true
	hud.visible = false
	player.lamp = true
	var seat: Vector3 = house.origin + Vector3(m0.fire[0], m0.fire[1] if m0.fire.size() > 2 else 0.5, m0.fire[m0.fire.size() - 1])
	var views := []
	for v in str(a.get("views", "hall")).split("_"): views.append(v)
	for k in int(a.get("laps", 6)):
		print("LAYER t %3.0f s  burning cells %d" % [clock, sim.burn_cells])
		for r in house.rooms:
			var line := "  %-12s" % str(r.name).substr(0, 12)
			var top := 0.0
			var low := 0.0
			var temps := ""
			for lv in 5:
				var sp: Dictionary = sim.sample(house.room_point(r.name, 0.5, 0.5, 0.25 + lv * 0.5))
				line += " %5.2f" % sp.s
				temps += " %3.0f" % sp.t
				if lv == 4: top = sp.s; line += "  C:" + temps
				if lv == 1: low = sp.s
			if top > 0.02: print(line + ("   layered" if low < top * 0.35 else "   stirred"))
		if a.has("map"):
			for yy in [2.25, 1.25, 0.25]:
				print("  plan at %.2f m (soot x100, rows are z from the back wall forward)" % yy)
				for zz in int(house.size.y):
					var row := "   "
					for xx in int(house.size.x):
						var sp2: Dictionary = sim.sample(house.origin + Vector3(xx + 0.5, yy, zz + 0.5))
						row += "%3d" % int(minf(sp2.s * 100.0, 99.0))
					print(row)
		for v in views:
			if v == "out":
				player.global_position = Vector3(house.origin.x + house.size.x * 0.5, 0.05, house.origin.z + house.size.y + 9.0)
				aim(house.origin + Vector3(house.size.x * 0.5, 1.6, house.size.y))
			else:
				player.global_position = house.room_point(v, float(a.get("u", 0.5)), float(a.get("w", 0.5)), 0.05)
				player.crouch = float(a.get("crouch", 0.0))
				var at: Vector3 = house.room_point(str(a.look), 0.5, 0.5, 0.0) if a.has("look") else seat
				aim(Vector3(at.x, player.global_position.y + float(a.get("lookh", 1.5)), at.z))
			await secs(0.5); await snap("layer_%s_%d" % [v, k])
		await secs(float(a.get("every", 20)))
	leave()


## Frame time in a smoky room with nothing else going on: no vsync, no readbacks
## from the fire sim, no pictures until the timing is done. Prints the average
## and the slowest tenth of frames for each view, at whatever resolution,
## quality and outline setting the run was started with.
func perf_test() -> void:
	while state != "menu": await frames(1)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var m0: Dictionary = Missions.all()[int(a.mission)].duplicate(true)
	m0.burn = int(a.get("burn", 45))
	await _start(m0); _go(); await secs(0.3)
	hold_open = true
	player.lamp = true
	await secs(float(a.get("warm", 40)))
	var seat: Vector3 = house.origin + Vector3(m0.fire[0], m0.fire[1] if m0.fire.size() > 2 else 0.5, m0.fire[m0.fire.size() - 1])
	for v: String in str(a.get("views", "living_hall")).split("_"):
		player.global_position = house.room_point(v, 0.5, 0.6, 0.05)
		aim(Vector3(seat.x, player.global_position.y + 1.5, seat.z))
		await secs(1.0)
		var s0: float = sim._time
		var ts: Array[float] = []
		var last := Time.get_ticks_usec()
		var until := last + 4000000
		while last < until:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			ts.append((now - last) / 1000.0)
			last = now
		ts.sort()
		var sum := 0.0
		for t: float in ts: sum += t
		var avg: float = sum / ts.size()
		var slow: float = ts[int(ts.size() * 0.9)]
		print("PERF %-8s %dx%d q=%d edges=%d: %.0f fps average (%.1f ms), slowest tenth %.1f ms" % [v, get_window().size.x, get_window().size.y, quality, edges, 1000.0 / avg, avg, slow])
		var vr0 := get_viewport().get_viewport_rid()
		print("     script %.1f ms, physics %.1f ms, draw on the processor %.1f ms, draw on the graphics card %.1f ms, fire sim advanced %.1f s in 4 s" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vr0), RenderingServer.viewport_get_measured_render_time_gpu(vr0), sim._time - s0])
		if a.has("pics"): await snap("perf_" + v)
	leave()


## Does every straight piece of the line lie on open floor? Flights are let off:
## the line climbs those along the nosings.
func _line_sound() -> int:
	var bad := 0
	var t: PackedVector3Array = player.hose.trail.duplicate()
	t.append(player.global_position + Vector3(0, 0.045, 0))
	var space := get_world_3d().direct_space_state
	for i in range(2, t.size()):
		if absf(t[i].y - t[i - 1].y) > 0.25: continue
		var q := PhysicsRayQueryParameters3D.create(t[i - 1] + Vector3(0, 0.35, 0), t[i] + Vector3(0, 0.35, 0), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			bad += 1
			print("  PULL piece %d of %d goes through %s at %s" % [i, t.size() - 1, hit.collider.name, hit.position])
	return bad


## Hauling the slack in. Walk a long way round through the house, pull, and the
## line must be shorter, must not cross a wall or a shut door, must not be
## shorter than a straight line allows, and must still follow you afterwards.
func pull_test() -> void:
	while state != "menu": await frames(1)
	await start(int(a.mission)); _go(); await secs(1.5)
	sim.set_process(false)
	hold_open = true
	var keep := func() -> void:
		player.hp = 1.0; player.air = 1.0; player.burns = 0.0; player.cohb = 0.0; player.heat = 0.0
	var fails := 0
	var front: Door = null
	for d in house.doors:
		if d.kind == "exterior" and (front == null or d.global_position.z > front.global_position.z): front = d
	for d in house.doors:
		d.locked = false
		d.set_open(1.0, player.global_position)
	await secs(1.2)
	var hose: HoseLine = player.hose
	print("PULL %s  line %.1f m out of %d at the engine" % [mission.name, hose.length, int(hose.max_len)])
	# hauling with nothing to haul says so and changes nothing
	var l0: float = hose.length
	await key_tap(KEY_H); await secs(0.2)
	if absf(hose.length - l0) > 0.3:
		fails += 1
		print("  PULL at the engine changed the line from %.1f to %.1f m" % [l0, hose.length])
	var dc: Vector3 = front.global_position
	var good: bool = await walk_to(Vector3(dc.x, 0.05, dc.z + 1.6), "to the front step", 0.5)
	if good: good = await walk_to(Vector3(dc.x, 0.05, dc.z - 1.1), "through the front door", 0.4)
	# the long way round: every room on the ground floor, furthest first
	var here := 0
	var order: Array = []
	for r in house.rooms:
		if int(r.floor) == 0: order.append(r)
	order.sort_custom(func(x, y): return x.rect.get_center().distance_to(Vector2(dc.x - house.origin.x, dc.z - house.origin.z)) > y.rect.get_center().distance_to(Vector2(dc.x - house.origin.x, dc.z - house.origin.z)))
	for r in order.slice(0, int(a.get("rooms", 3))):
		keep.call()
		if not good: break
		# the middle of a room is often a table: go to the nearest floor you can stand on
		var mid: Vector3 = house.room_point(r.name, 0.5, 0.5, 0.05)
		var lay: int = 1 << house.below
		var way := NavigationServer3D.map_get_path(get_world_3d().navigation_map, player.global_position, mid, true, lay)
		if way.size() > 1: mid = Vector3(way[way.size() - 1].x, 0.05, way[way.size() - 1].z)
		good = await nav_to(mid, "into the " + str(r.name))
	# and upstairs, when there is one, to the far room at the top
	if good and house.floors > 1 and not a.has("flat"):
		for sN in range(1, house.floors):
			keep.call()
			var f: Array = house.flights[sN - 1 + house.below]
			if not await nav_to(f[0], "to the foot of flight %d" % sN): good = false; break
			if not await walk_to(f[1], "up flight %d" % sN, 0.5): good = false; break
		if good: good = await nav_to(_room_on(house.floors - 1), "to the far room at the top")
	await key_hold(KEY_W, false)
	await secs(0.3)
	if not good:
		print("PULL: could not walk the house, nothing tested")
		leave(); return
	var before: float = hose.length
	var crow: float = hose.start.distance_to(player.global_position)
	var cross0 := _line_sound()
	hud.visible = true
	aim(hose.trail[maxi(hose.trail.size() - 8, 0)] + Vector3(0, 0.2, 0)); await secs(0.3); await snap("pull_before")
	await key_tap(KEY_H)
	await secs(0.35); await snap("pull_during")
	await secs(0.9)
	var after: float = hose.length
	aim(hose.trail[maxi(hose.trail.size() - 3, 0)] + Vector3(0, 0.2, 0)); await secs(0.3); await snap("pull_after")
	var cross1 := _line_sound()
	print("  walked the long way: %.1f m out, %.1f m as the crow flies, %d pieces through something before the pull" % [before, crow, cross0])
	print("  hauled in: %.1f m out, %.1f m taken up, %d pieces through something" % [after, before - after, cross1])
	if after > before - 1.0:
		fails += 1
		print("  PULL took up less than a metre after a long way round")
	if after < crow - 0.5:
		fails += 1
		print("  PULL left the line shorter than a straight line to the engine")
	if cross1 > 0: fails += 1
	# a second haul has nothing left to take
	await key_tap(KEY_H); await secs(1.0)
	if hose.length < after - 0.5:
		fails += 1
		print("  PULL a second haul took up another %.1f m" % (after - hose.length))
	# it still pays out behind you
	var p0: Vector3 = player.global_position
	player.yaw += PI
	await key_hold(KEY_W, true); await secs(0.9); await key_hold(KEY_W, false); await secs(0.2)
	var moved: float = p0.distance_to(player.global_position)
	print("  walked on %.1f m: line %.1f m out, %d pieces through something" % [moved, hose.length, _line_sound()])
	if moved > 0.5 and absf(hose.length - after) < 0.1:
		fails += 1
		print("  PULL the line stopped following")
	if _line_sound() > 0: fails += 1
	# the gamepad: held, View hauls; tapped, it puts the line down
	var had: bool = player.nozzle_owner >= 0 or player.slung
	await btn(JOY_BUTTON_BACK, 0.6); await secs(0.3)
	if had and not (player.nozzle_owner >= 0 or player.slung):
		fails += 1
		print("  PULL holding View put the line down instead of hauling")
	await btn(JOY_BUTTON_BACK); await secs(0.5)
	if had and (player.nozzle_owner >= 0 or player.slung):
		fails += 1
		print("  PULL a tap on View did not put the line down")
	print("PULL: ALL GOOD" if fails == 0 else "PULL: %d WRONG" % fails)
	leave()
