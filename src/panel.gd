class_name Panel3
extends Node3D
## Menu screens. One Control tree, shown on a floating panel in the headset or centred on a monitor.

signal picked(id)
const SZ := Vector2i(1180, 800)
const LIME := Color(0.86, 0.9, 0.15)
var vr := false
var view: SubViewport
var quad: MeshInstance3D
var laser: MeshInstance3D
var dot: MeshInstance3D
var layer: CanvasLayer
var root: PanelContainer
var box: VBoxContainer
var hands := []
var use_hand := 1
var _down := false
var shown := false
var pad := false                # a gamepad is steering: keep something selected
var back_id := ""              # what the gamepad's B does on this screen
var _last := ""


func setup(is_vr: bool, aims: Array) -> void:
	vr = is_vr
	hands = aims
	root = PanelContainer.new()
	root.custom_minimum_size = SZ
	root.size = SZ
	root.theme = _theme()
	if vr:
		view = SubViewport.new()
		view.size = SZ
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		view.add_child(root)
		quad = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(SZ) * 0.00135
		quad.mesh = q
		var m := _mat(110)
		m.albedo_texture = view.get_texture()
		quad.material_override = m
		add_child(quad)
		laser = MeshInstance3D.new()
		var c := BoxMesh.new()
		c.size = Vector3(0.003, 0.003, 1)
		laser.mesh = c
		var lm := _mat(111)
		lm.albedo_color = Color(0.86, 0.9, 0.15, 0.55)
		laser.material_override = lm
		laser.top_level = true
		add_child(laser)
		dot = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.008
		s.height = 0.016
		s.radial_segments = 12
		s.rings = 6
		dot.mesh = s
		dot.material_override = _mat(112)
		dot.top_level = true
		add_child(dot)
		for n in [quad, laser, dot]: n.layers = 2
	else:
		layer = CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		var c := CenterContainer.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(c)
		c.add_child(root)
	hide_panel()


func _mat(prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = prio
	return m


func _flat(c: Color, r := 6, bord := 0, bc := Color.WHITE, pad := 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_border_width_all(bord)
	s.border_color = bc
	s.set_content_margin_all(pad)
	return s


func _theme() -> Theme:
	var t := Theme.new()
	var p := _flat(Color(0.035, 0.042, 0.05, 0.97), 10, 0, Color.WHITE, 38)
	p.border_width_top = 8
	p.border_color = LIME
	t.set_stylebox("panel", "PanelContainer", p)
	t.set_stylebox("normal", "Button", _flat(Color(0.1, 0.12, 0.14)))
	t.set_stylebox("hover", "Button", _flat(Color(0.17, 0.2, 0.22), 6, 2, LIME))
	t.set_stylebox("pressed", "Button", _flat(LIME.darkened(0.25)))
	var fo := _flat(Color(1, 1, 1, 0.07), 6, 4, Color.WHITE)
	fo.set_expand_margin_all(4)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new() if vr else fo)
	t.set_color("font_color", "Button", Color(0.94, 0.95, 0.95))
	t.set_font_size("font_size", "Button", 27)
	t.set_font_size("font_size", "Label", 25)
	t.set_color("font_color", "Label", Color(0.8, 0.83, 0.85))
	return t


func label(parent: Node, s: String, sz := 25, c := Color(0.8, 0.83, 0.85), wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func button(parent: Node, s: String, id: String, main := false) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE if vr else Control.FOCUS_ALL
	b.set_meta("id", id)
	b.set_meta("main", main)
	b.custom_minimum_size = Vector2(0, 66)
	if main:
		b.add_theme_stylebox_override("normal", _flat(LIME))
		b.add_theme_stylebox_override("hover", _flat(LIME.lightened(0.35)))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, Color(0.05, 0.06, 0.02))
	b.pressed.connect(func(): _last = id; picked.emit(id))
	parent.add_child(b)
	return b


func _buttons(n: Node, out: Array) -> Array:
	if n is Button and not n.disabled: out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out


func needs_focus() -> bool:
	var f := root.get_viewport().gui_get_focus_owner()
	return f == null or not f.is_visible_in_tree()


## Select the button last used, else the main one, else the first.
func focus_first() -> void:
	var all := _buttons(box, [])
	if all.is_empty(): return
	var pick: Button = all[0]
	for b in all: if b.get_meta("main"): pick = b
	for b in all: if b.get_meta("id") == _last: pick = b
	pick.grab_focus()


func _begin() -> void:
	back_id = ""
	if box:
		root.remove_child(box)
		box.queue_free()
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	root.add_child(box)


func _row(sep := 14) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", sep)
	box.add_child(r)
	return r


func _space() -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(c)


func menu(missions: Array, best: Dictionary, vol: float) -> void:
	_begin()
	var r := _row()
	label(r, "FLASHOVER", 58, Color.WHITE)
	label(r, "BETA", 22, LIME).size_flags_vertical = Control.SIZE_SHRINK_END
	var l := label(r, "First engine on scene. Get them out, then put it out.", 23)
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for i in missions.size():
		var m: Dictionary = missions[i]
		var b := button(grid, "", "m%d" % i)
		b.custom_minimum_size = Vector2(545, 136)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 4)
		b.add_child(v)
		label(v, m.name, 30, Color.WHITE)
		label(v, m.tag, 21, Color(0.66, 0.7, 0.73), true)
		var s: float = best.get(m.id, 0)
		if s > 0: label(v, "Best  %d" % int(s), 20, LIME)
	_space()
	r = _row()
	button(r, "The station", "dept").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(r, "Accessibility" if vr else "Options", "access" if vr else "opts").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(r, _vol(vol), "vol").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(r, "Controls", "help").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(r, "Quit", "quit").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_panel()


func brief(m: Dictionary, ready_now: bool) -> void:
	_begin()
	label(box, "DISPATCH", 22, LIME)
	label(box, m.name, 52, Color.WHITE)
	label(box, m.brief, 28, Color(0.86, 0.88, 0.9), true)
	label(box, "Your job", 24, LIME)
	var job: String = {
		"fire": "Nobody is inside. Save the building.",
		"rescue": "The building is a loss. Get everyone out, then get out yourself.",
	}.get(m.get("goal", "both"), "Get everyone out, then put it out.")
	if float(m.get("limit", 0.0)) > 0.0:
		job += "  You have %d minutes %02d seconds." % [int(m.limit) / 60, int(m.limit) % 60]
	label(box, job, 27, Color(1.0, 0.82, 0.3), true)
	label(box, "Before you go in", 24, LIME)
	for s in m.tips: label(box, s, 25, Color(0.76, 0.8, 0.82), true)
	_space()
	var r := _row()
	var b := button(r, "Step off the engine" if ready_now else "En route...", "go", ready_now)
	b.disabled = not ready_now
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ready_now:
		button(r, "Back", "menu").custom_minimum_size.x = 220
		back_id = "menu"
	show_panel()


## What the department owns, and what the budget could buy next.
func station(d: Dictionary, money_text: String) -> void:
	_begin()
	var head := _row()
	label(head, "The station", 48, Color.WHITE)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	label(head, money_text, 34, LIME).size_flags_vertical = Control.SIZE_SHRINK_END
	var xp := int(d.xp)
	var rank: String = Dept.rank_name(xp)
	var nxt: Array = Dept.to_next(xp)
	label(box, "%s  ·  %d %s  ·  %s" % [rank, int(d.shifts), "shift" if int(d.shifts) == 1 else "shifts", ("%d more experience to the next rank" % int(nxt[0])) if int(nxt[0]) > 0 else "nothing left to make"], 24, Color(0.72, 0.76, 0.78))
	_space()
	for u in Dept.kit():
		var owned: bool = u.id in d.owned
		var locked: bool = Dept.rank_of(xp) < int(u.rank)
		var poor: bool = int(d.money) < int(u.cost)
		var row := _row(16)
		var b := button(row, "", "buy_" + u.id, owned)
		b.custom_minimum_size = Vector2(1100, 118)
		b.disabled = owned or locked or poor
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 3)
		b.add_child(v)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		label(top, u.name, 29, Color.WHITE if not b.disabled else Color(0.62, 0.66, 0.68))
		var g2 := Control.new()
		g2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(g2)
		var tag := "Owned" if owned else ("Rank: %s" % Dept.RANKS[int(u.rank)][1] if locked else "$%s" % _money(int(u.cost)))
		label(top, tag, 26, LIME if owned else (Color(0.9, 0.5, 0.3) if locked or poor else Color(0.86, 0.9, 0.15)))
		label(v, u.what, 22, Color(0.74, 0.78, 0.8), true)
		label(v, u.why, 22, Color(0.56, 0.6, 0.63), true)
	_space()
	button(box, "Back to station", "menu")
	back_id = "menu"
	show_panel()


func _money(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out


func access(quick: bool, hand: int, smooth: bool) -> void:
	_begin()
	label(box, "Accessibility", 48, Color.WHITE)
	for r in [["Quick tools: " + ("on" if quick else "off"), "quick", "Flick the right stick up or down to swap tools. No reaching, no holding the grip, and the trigger swings the axe. Look at a door, person or valve and squeeze once to use it."],
		["Tool hand: " + ("right" if hand == 1 else "left"), "qhand", "Which hand quick tools appear in."],
		["Turning: " + ("smooth" if smooth else "snap"), "turn", "Snap turns in steps, which is easier on the stomach."]]:
		var row := _row(28)
		var b := button(row, r[0], r[1], r[1] == "quick" and quick)
		b.custom_minimum_size = Vector2(330, 84)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var l := label(row, r[2], 25, Color(0.86, 0.88, 0.9), true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label(box, "B or Y crouches and stands you up, so you can play the whole game sitting down.", 25, Color(0.66, 0.7, 0.73), true)
	_space()
	button(box, "Back", "back")
	back_id = "back"
	show_panel()


func options(quality: int, full: bool, big: bool, look: float, fps: bool, relaxed := false) -> void:
	_begin()
	label(box, "Options", 48, Color.WHITE)
	for r in [["Graphics: " + ["handheld", "balanced", "high"][quality], "o_quality", "Handheld draws fewer pixels and thinner smoke, for the ROG Ally and laptops without a graphics card."],
		["Screen: " + ("full" if full else "window"), "o_full", "F11 switches too."],
		["Text: " + ("large" if big else "normal"), "o_text", "Gauges, radio captions and prompts."],
		["Stick look: " + ("slow" if look < 0.9 else ("fast" if look > 1.2 else "normal")), "o_look", "How fast the right stick turns you."],
		["Frame rate: " + ("shown" if fps else "hidden"), "o_fps", "A counter in the top left corner."],
		["Realism: " + ("relaxed" if relaxed else "full"), "o_real", "Full gives you real nozzle reaction, air use and heat. Relaxed steadies the nozzle and is kinder to you."]]:
		var row := _row(28)
		var b := button(row, r[0], r[1])
		b.custom_minimum_size = Vector2(330, 74)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var l := label(row, r[2], 25, Color(0.86, 0.88, 0.9), true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_space()
	button(box, "Back", "back")
	back_id = "back"
	show_panel()


func help(quick := false, gamepad := false) -> void:
	_begin()
	label(box, "Controls", 48, Color.WHITE)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 11)
	box.add_child(g)
	var rows := [["Left stick", "Walk. Click the stick to hurry."], ["Right stick", "Turn"], ["B or Y", "Crouch, press again to stand. Or crouch for real: the air is cooler down low."], ["Grip", "Grab the nozzle, the axe (right hip), the thermal camera (left hip), a door or a person. One squeeze opens or shuts a door."],
		["Trigger", "Open the nozzle. Hold the barrel with the other hand to steady it."], ["A or X", "Nozzle: tap to snap straight, hold to turn the spray click by click. Empty hand: helmet lamp."], ["Swing the axe", "Force locked doors, take out windows."], ["Menu button", "Pause"]] if vr else [
		["W A S D, Shift", "Walk, hurry"], ["Ctrl or C", "Crawl. Cleaner, cooler air is near the floor."], ["Left mouse", "Open the nozzle, or swing the axe"], ["Mouse wheel, Q R", "Open or close the spray, 64 settings"], ["Right mouse", "Snap: straight stream, or back to your fog setting"], ["1  2  3", "Nozzle, axe, thermal camera"], ["Tab", "Radio orders to your partner and the pump"], ["E", "Doors, lift or set down a person. Hold for hydrant, air, gas, fan."], ["F", "Helmet lamp"], ["Esc", "Pause"]]
	if gamepad and not vr:
		rows = [["Left stick", "Walk. Click it to hurry."], ["Right stick", "Look and aim"], ["RT", "Open the nozzle, or swing the axe. Hold to keep swinging."], ["LT", "Opens the spray as far as you squeeze it, and springs back."],
			["D-pad up/down", "Open or close the spray one click, 64 settings. Hold to sweep."],
			["X", "Snap: straight stream, or back to your fog setting."],
			["LB  RB", "Swap tools. D-pad left/right: axe, thermal camera."],
			["Click right stick", "Radio orders to your partner and the pump."], ["A", "Doors, lift or set down a person. Hold for hydrant, air, gas, fan."], ["B", "Crouch and stand up. Cleaner, cooler air is near the floor."], ["Y", "Helmet lamp"], ["Menu", "Pause"]]
	if vr and quick:
		rows[1] = ["Right stick", "Left or right turns. Flick up or down to swap tools: hose, axe, camera, hands."]
		rows[3] = ["Grip", "Use what you are looking at: doors, people, valves. Squeeze once, no holding."]
		rows[4] = ["Trigger", "Spray, or swing the axe at what you are looking at. Hold to keep swinging."]
		rows.remove_at(6)
	for r in rows:
		label(g, r[0], 25, LIME)
		var l := label(g, r[1], 25, Color(0.86, 0.88, 0.9), true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_space()
	button(box, "Back", "back")
	back_id = "back"
	show_panel()


func _vol(v: float) -> String:
	return "Sound: off" if v <= 0.0 else "Sound: %d%%" % int(v * 100)


func pause(vol: float) -> void:
	_begin()
	label(box, "Paused", 52, Color.WHITE)
	_space()
	button(box, "Carry on", "resume", true)
	button(box, _vol(vol), "vol")
	button(box, "Controls", "help")
	button(box, "Accessibility" if vr else "Options", "access" if vr else "opts")
	back_id = "resume"
	button(box, "Hand over command and finish the call", "end")
	button(box, "Back to station", "menu")
	show_panel()


func results(r: Dictionary) -> void:
	_begin()
	label(box, r.head, 22, LIME if r.ok else Color(1.0, 0.4, 0.25))
	var row := _row(30)
	label(row, r.title, 50, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(row, str(int(r.score)), 74, LIME if r.ok else Color(1.0, 0.4, 0.25))
	label(box, r.text, 26, Color(0.86, 0.88, 0.9), true)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 12)
	box.add_child(g)
	for q in r.rows:
		label(g, q[0], 26, Color(0.66, 0.7, 0.73)).custom_minimum_size.x = 260
		label(g, q[1], 26, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(g, q[2], 26, LIME)
	_space()
	row = _row()
	for b in r.buttons: button(row, b[0], b[1], b[2]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_panel()


func show_panel() -> void:
	shown = true
	visible = true
	if vr: view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		layer.visible = true
		if pad: focus_first.call_deferred()


func hide_panel() -> void:
	shown = false
	visible = false
	if vr: view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else: layer.visible = false


func place(head: Node3D, dist := 1.75, turn := 0.0) -> void:
	if not vr: return
	var f := -head.global_basis.z
	f.y = 0
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	f = f.rotated(Vector3.UP, turn)
	global_position = head.global_position + f * dist - Vector3(0, 0.12, 0)
	look_at(global_position + f, Vector3.UP)


func _process(_dt: float) -> void:
	if not vr or not shown: return
	for i in 2:
		if hands[i].get_float("trigger") > 0.5 and i != use_hand and not _down: use_hand = i
	var h = hands[use_hand]
	var o: Vector3 = h.global_position
	var d: Vector3 = -h.global_basis.z
	var n := quad.global_basis.z
	var k := d.dot(n)
	var end := o + d * 1.2
	var hit := false
	var pos := Vector2.ZERO
	if k < -0.01:
		var t := (quad.global_position - o).dot(n) / k
		if t > 0.0 and t < 8.0:
			var l := quad.global_transform.affine_inverse() * (o + d * t)
			var q: Vector2 = (quad.mesh as QuadMesh).size
			if absf(l.x) < q.x * 0.5 and absf(l.y) < q.y * 0.5:
				hit = true
				end = o + d * t
				pos = Vector2(l.x / q.x + 0.5, 0.5 - l.y / q.y) * Vector2(SZ)
	var mid := (o + end) * 0.5
	laser.global_transform = Transform3D(Basis.looking_at(end - o, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, o.distance_to(end))), mid)
	dot.visible = hit
	dot.global_position = end
	if hit:
		var mm := InputEventMouseMotion.new()
		mm.position = pos
		mm.global_position = pos
		view.push_input(mm, true)
	var press: bool = h.get_float("trigger") > 0.6 or h.is_button_pressed("ax_button")
	if press != _down:
		_down = press
		if hit or not press:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = press
			mb.position = pos
			mb.global_position = pos
			view.push_input(mb, true)
