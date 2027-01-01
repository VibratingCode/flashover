class_name Panel3
extends Node3D
## The menus: one dispatch console.
##
## Every screen is the same piece of furniture. A bar across the top says who
## you are: the department, your rank, the budget. Under it, a list on the
## left and, on the right, everything about whatever is picked in the list.
## Along the bottom, what the buttons in your hand do. It is drawn once, at
## 1600 by 900, and shown centred on a monitor or a handheld, or on a panel
## floating in front of you in the headset, so it cannot run off a screen.
##
## A mouse click on a call or a piece of kit picks it; a second click, or the
## button in the pane, commits. On a gamepad or the keyboard the highlight
## picks as it moves, and one press commits. Settings change on one press
## either way, because nothing about them is worth confirming.

signal picked(id)
const SZ := Vector2i(1600, 900)
const LIME := Color(0.86, 0.9, 0.15)
const AMBER := Color(1.0, 0.72, 0.25)
const RED := Color(1.0, 0.4, 0.27)
const INK := Color(0.94, 0.95, 0.96)
const SOFT := Color(0.74, 0.78, 0.8)
const DIM := Color(0.47, 0.51, 0.54)
const SLATE := Color(0.032, 0.038, 0.046)
const RULE := Color(0.15, 0.175, 0.195)
var vr := false
var g: Node                     # the game, for the department and what the engine carries
var view: SubViewport
var quad: MeshInstance3D
var laser: MeshInstance3D
var dot: MeshInstance3D
var layer: CanvasLayer
var root: PanelContainer
var box: VBoxContainer          # the screen being shown; rebuilt every time
var list: VBoxContainer         # its left-hand list, when it has one
var detail: VBoxContainer       # and the pane that describes what is picked
var hands := []
var use_hand := 1
var _down := false
var shown := false
var pad := false:               # a gamepad is steering: keep something selected
	set(v):
		pad = v
		_foot()
var back_id := ""              # what the gamepad's B, or Escape, does on this screen
var _last := ""
var _bar_row: HBoxContainer
var _body: MarginContainer
var _hint: Label
var _scroll: ScrollContainer
var _screen := ""
var _rows := {}                 # key -> its Button
var _shows := {}                # key -> what fills the pane for it
var _shown_key := ""
var _sel := {}                  # screen -> the key last picked there
var _scroll_at := {}            # screen -> how far its list was scrolled
var _skip := ""                 # a click that only picked a row must not also commit it
var f_bold: FontVariation
var f_caps: FontVariation


func setup(is_vr: bool, aims: Array) -> void:
	vr = is_vr
	hands = aims
	f_bold = FontVariation.new()
	f_bold.base_font = ThemeDB.fallback_font
	f_bold.variation_embolden = 0.85
	f_caps = FontVariation.new()
	f_caps.base_font = ThemeDB.fallback_font
	f_caps.variation_embolden = 0.55
	f_caps.spacing_glyph = 2
	root = PanelContainer.new()
	root.custom_minimum_size = SZ
	root.size = SZ
	root.theme = _theme()
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 0)
	root.add_child(frame)
	var bar := PanelContainer.new()
	bar.custom_minimum_size.y = 66
	bar.add_theme_stylebox_override("panel", _sb(Color(0.018, 0.022, 0.028), RULE, [0, 0, 0, 1], 0, [30, 0, 30, 0]))
	frame.add_child(bar)
	_bar_row = HBoxContainer.new()
	_bar_row.add_theme_constant_override("separation", 16)
	bar.add_child(_bar_row)
	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for m in [["margin_left", 34], ["margin_right", 34], ["margin_top", 22], ["margin_bottom", 20]]: _body.add_theme_constant_override(m[0], m[1])
	frame.add_child(_body)
	var foot := PanelContainer.new()
	foot.custom_minimum_size.y = 40
	foot.add_theme_stylebox_override("panel", _sb(Color(0.018, 0.022, 0.028), RULE, [0, 1, 0, 0], 0, [30, 0, 30, 0]))
	frame.add_child(foot)
	var fr := HBoxContainer.new()
	foot.add_child(fr)
	_hint = label(fr, "", 16, DIM)
	_hint.add_theme_font_override("font", f_caps)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ver := label(fr, "FLASHOVER  %s" % str(ProjectSettings.get_setting("application/config/version", "")).to_upper(), 15, Color(0.32, 0.35, 0.38))
	ver.add_theme_font_override("font", f_caps)
	if vr:
		view = SubViewport.new()
		view.size = SZ
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		view.add_child(root)
		quad = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(SZ) * 0.00125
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
		# the street stays alive behind the console, turned down so the console reads
		var scrim := ColorRect.new()
		scrim.color = Color(0.006, 0.008, 0.012, 0.4)
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(scrim)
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


## A flat box: fill, border colour, border widths and padding as [left, top, right, bottom].
func _sb(bg: Color, bc := Color.TRANSPARENT, bw := [0, 0, 0, 0], radius := 0, padding := [14, 10, 14, 10]) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bc
	s.border_width_left = bw[0]
	s.border_width_top = bw[1]
	s.border_width_right = bw[2]
	s.border_width_bottom = bw[3]
	s.set_corner_radius_all(radius)
	s.content_margin_left = padding[0]
	s.content_margin_top = padding[1]
	s.content_margin_right = padding[2]
	s.content_margin_bottom = padding[3]
	s.anti_aliasing = radius > 0
	return s


func _theme() -> Theme:
	var t := Theme.new()
	var p := _sb(Color(SLATE, 0.9), LIME, [0, 4, 0, 0], 0, [0, 0, 0, 0])
	t.set_stylebox("panel", "PanelContainer", p)
	t.set_stylebox("normal", "Button", _sb(Color(0.075, 0.09, 0.105), RULE, [1, 1, 1, 1], 3, [20, 12, 20, 12]))
	t.set_stylebox("hover", "Button", _sb(Color(0.12, 0.14, 0.16), Color(LIME, 0.7), [1, 1, 1, 1], 3, [20, 12, 20, 12]))
	t.set_stylebox("pressed", "Button", _sb(LIME.darkened(0.3), LIME, [1, 1, 1, 1], 3, [20, 12, 20, 12]))
	t.set_stylebox("disabled", "Button", _sb(Color(0.05, 0.058, 0.066), Color(RULE, 0.6), [1, 1, 1, 1], 3, [20, 12, 20, 12]))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new() if vr else _sb(Color(1, 1, 1, 0.05), LIME, [2, 2, 2, 2], 3, [20, 12, 20, 12]))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.4, 0.43, 0.46))
	t.set_font_size("font_size", "Button", 23)
	t.set_font_size("font_size", "Label", 23)
	t.set_color("font_color", "Label", SOFT)
	# a thin scroll bar that says where you are in a list and otherwise keeps out of it
	t.set_stylebox("scroll", "VScrollBar", _sb(Color(1, 1, 1, 0.03), Color.TRANSPARENT, [0, 0, 0, 0], 3, [3, 0, 3, 0]))
	for n in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(n, "VScrollBar", _sb(Color(LIME, 0.5 if n == "grabber" else 0.85), Color.TRANSPARENT, [0, 0, 0, 0], 3, [3, 0, 3, 0]))
	t.set_stylebox("background", "ProgressBar", _sb(Color(1, 1, 1, 0.08), Color.TRANSPARENT, [0, 0, 0, 0], 2, [0, 0, 0, 0]))
	t.set_stylebox("fill", "ProgressBar", _sb(LIME, Color.TRANSPARENT, [0, 0, 0, 0], 2, [0, 0, 0, 0]))
	return t


# ------------------------------------------------------------------ the parts

func label(parent: Node, s: String, sz := 23, c := SOFT, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A heading: the same face, heavier.
func head(parent: Node, s: String, sz := 44, c := Color.WHITE) -> Label:
	var l := label(parent, s, sz, c)
	l.add_theme_font_override("font", f_bold)
	return l


## A small label in spaced capitals: what a thing is, not what it says.
func caps(parent: Node, s: String, c := DIM, sz := 15) -> Label:
	var l := label(parent, s.to_upper(), sz, c)
	l.add_theme_font_override("font", f_caps)
	return l


func button(parent: Node, s: String, id: String, main := false) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE if vr else Control.FOCUS_ALL
	b.set_meta("id", id)
	b.set_meta("main", main)
	b.custom_minimum_size = Vector2(0, 56)
	if main:
		b.add_theme_font_override("font", f_bold)
		b.add_theme_stylebox_override("normal", _sb(LIME, LIME, [1, 1, 1, 1], 3, [22, 12, 22, 12]))
		b.add_theme_stylebox_override("hover", _sb(LIME.lightened(0.35), Color.WHITE, [1, 1, 1, 1], 3, [22, 12, 22, 12]))
		if not vr: b.add_theme_stylebox_override("focus", _sb(Color(1, 1, 1, 0.25), Color.WHITE, [3, 3, 3, 3], 3, [22, 12, 22, 12]))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, Color(0.05, 0.06, 0.02))
	b.pressed.connect(func(): _last = id; picked.emit(id))
	parent.add_child(b)
	return b


func _buttons(n: Node, out: Array) -> Array:
	if n is Button and not n.disabled and n.is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out


## The button with this id on the screen being shown, or null.
func find(id: String) -> Button:
	if box == null: return null
	for b in _all_buttons(box, []):
		if b.get_meta("id", "") == id: return b
	return null


func _all_buttons(n: Node, out: Array) -> Array:
	if n is Button: out.append(n)
	for c in n.get_children(): _all_buttons(c, out)
	return out


func needs_focus() -> bool:
	var f := root.get_viewport().gui_get_focus_owner()
	return f == null or not f.is_visible_in_tree()


## Select the button last used, else what is picked in the list, else the main one, else the first.
func focus_first() -> void:
	if box == null: return
	var all := _buttons(box, [])
	if all.is_empty(): return
	var pick: Button = null
	for b in all:
		if b.get_meta("id") == _last:
			pick = b
			break
	if pick == null and _rows.has(_shown_key) and not _rows[_shown_key].disabled: pick = _rows[_shown_key]
	if pick == null:
		for b in all: if b.get_meta("main"): pick = b
	if pick == null: pick = all[0]
	pick.grab_focus()


func _begin(title: String, screen: String) -> void:
	if _scroll and is_instance_valid(_scroll): _scroll_at[_screen] = _scroll.scroll_vertical
	if screen != _screen: _scroll_at.erase(screen)
	back_id = ""
	_screen = screen
	_rows.clear()
	_shows.clear()
	_shown_key = ""
	_skip = ""
	list = null
	detail = null
	_scroll = null
	if box:
		_body.remove_child(box)
		box.queue_free()
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_body.add_child(box)
	_bar(title)


## Who you are, across the top of every screen.
func _bar(title: String) -> void:
	for c in _bar_row.get_children():
		_bar_row.remove_child(c)
		c.queue_free()
	head(_bar_row, "FLASHOVER", 29).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caps(_bar_row, "beta", LIME, 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vrule(_bar_row)
	caps(_bar_row, title, SOFT, 17).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_row.add_child(gap)
	if g == null: return
	var d: Dictionary = g.dept
	var xp := int(d.xp)
	_chip(_bar_row, Dept.ERAS[Dept.era_of(d)].name, LIME)
	var rk := VBoxContainer.new()
	rk.add_theme_constant_override("separation", 5)
	rk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rk.custom_minimum_size.x = 190
	_bar_row.add_child(rk)
	label(rk, Dept.rank_name(xp), 19, INK)
	var nxt: Array = Dept.to_next(xp)
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(190, 4)
	pb.max_value = 1.0
	var r := Dept.rank_of(xp)
	var lo := float(Dept.RANKS[r][0])
	pb.value = 1.0 if int(nxt[0]) <= 0 else clampf((xp - lo) / maxf(xp + float(nxt[0]) - lo, 1.0), 0.0, 1.0)
	rk.add_child(pb)
	_vrule(_bar_row)
	head(_bar_row, "$" + _money(int(d.money)), 27, LIME).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _vrule(parent: Node) -> void:
	var v := ColorRect.new()
	v.color = RULE
	v.custom_minimum_size = Vector2(1, 30)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)


func _rule(parent: Node, c := RULE) -> void:
	var v := ColorRect.new()
	v.color = c
	v.custom_minimum_size = Vector2(0, 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)


## A word in a box: a status, a class of thing.
func _chip(parent: Node, s: String, c: Color, filled := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(c, 0.9) if filled else Color(c, 0.08), Color(c, 0.8), [1, 1, 1, 1], 2, [10, 4, 10, 4]))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	caps(p, s, Color(0.05, 0.06, 0.02) if filled else c, 14)
	return p


## What the buttons in your hand do here, along the bottom.
func _foot() -> void:
	if _hint == null: return
	var parts: Array = []
	if vr: parts = ["TRIGGER  choose"]
	elif pad: parts = ["A  choose", "D-PAD  move"]
	else: parts = ["CLICK or ENTER  choose", "ARROWS  move"]
	if back_id != "" and not vr: parts.append(("B  " if pad else "ESC  ") + ("carry on" if back_id == "resume" else "back"))
	if _screen in ["menu", "station"] and not pad and not vr: parts[0] = "CLICK  pick      CLICK AGAIN or ENTER  choose"
	_hint.text = "      ".join(parts).to_upper()


func _row(sep := 14, parent: Node = null) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", sep)
	(parent if parent else box).add_child(r)
	return r


func _space(parent: Node = null) -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else box).add_child(c)


## The list on the left and the pane on the right.
func _split(left_w := 640.0) -> void:
	var h := _row(26)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.x = left_w
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true          # so the pad and the arrow keys bring a row into view
	h.add_child(_scroll)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	var pane := PanelContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.07, 0.9), RULE, [1, 1, 1, 1], 4, [30, 24, 30, 24]))
	h.add_child(pane)
	# The pane scrolls rather than grows: a long briefing must never push the
	# console off the bottom of the screen.
	var ps := ScrollContainer.new()
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.add_child(ps)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 12)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ps.add_child(detail)


## A heading inside the list.
func _section(s: String, note := "") -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 16 if list.get_child_count() > 0 else 0)
	m.add_theme_constant_override("margin_bottom", 6)
	m.add_theme_constant_override("margin_left", 4)
	m.add_theme_constant_override("margin_right", 14)
	list.add_child(m)
	var r := HBoxContainer.new()
	m.add_child(r)
	caps(r, s, LIME, 15).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if note != "": caps(r, note, DIM, 13)
	_rule(list, Color(LIME, 0.35))


## One row of the list. key names it; go is what it sends when chosen, or ""
## to hand the highlight to the pane's own button. show fills the pane for it.
func _item(key: String, go: String, title: String, sub: String, tag: String, tag_col: Color, show: Callable, o := {}) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE if vr else Control.FOCUS_ALL
	b.set_meta("id", go if go != "" else key)
	b.set_meta("key", key)
	b.set_meta("main", false)
	b.custom_minimum_size = Vector2(0, 60 if sub != "" else 50)
	b.clip_contents = true
	list.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 16
	h.offset_right = -18
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	b.add_child(h)
	var dim: bool = o.get("dim", false)
	if o.has("num"):
		var n := caps(h, o.num, Color(DIM, 0.8), 15)
		n.custom_minimum_size.x = 30
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := label(v, title, 22, Color(0.62, 0.66, 0.69) if dim else INK)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if sub != "":
		var s := label(v, sub, 15, Color(DIM, 0.75) if dim else DIM)
		s.clip_text = true
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if tag != "":
		var tg := caps(h, tag, tag_col, 15)
		tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rows[key] = b
	_shows[key] = show
	_paint(b, false)
	var two: bool = o.get("two_step", false)
	b.focus_entered.connect(_row_focus.bind(key, two))
	b.pressed.connect(_row_press.bind(key, go, two))
	return b


func _paint(b: Button, picked_now: bool) -> void:
	var pd := [0, 0, 0, 0]
	b.add_theme_stylebox_override("normal", _sb(Color(0.1, 0.12, 0.14, 0.95) if picked_now else Color(1, 1, 1, 0.0), LIME if picked_now else RULE, [4, 0, 0, 0] if picked_now else [0, 0, 0, 1], 0, pd))
	b.add_theme_stylebox_override("hover", _sb(Color(0.13, 0.155, 0.175) if picked_now else Color(1, 1, 1, 0.05), LIME if picked_now else RULE, [4, 0, 0, 0] if picked_now else [0, 0, 0, 1], 0, pd))
	b.add_theme_stylebox_override("pressed", _sb(Color(LIME, 0.25), LIME, [4, 0, 0, 0], 0, pd))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new() if vr else _sb(Color(1, 1, 1, 0.04), LIME, [4, 1, 1, 1], 0, pd))


func _row_focus(key: String, two: bool) -> void:
	if _shown_key == key: return
	_show(key)
	# The highlight got here by a click: that click has picked the row, and
	# must not also be the one that commits it.
	if two and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _skip = key


func _row_press(key: String, go: String, two: bool) -> void:
	if _skip == key:
		_skip = ""
		return
	if two and vr and _shown_key != key:
		_show(key)
		return
	if _shown_key != key: _show(key)
	if go == "":
		if detail and not vr:
			for b in _buttons(detail, []):
				b.grab_focus()
				break
		return
	_last = go
	picked.emit(go)


## Fill the pane for one row, and mark the row as the one picked.
func _show(key: String) -> void:
	if not _shows.has(key) or detail == null: return
	if _rows.has(_shown_key): _paint(_rows[_shown_key], false)
	_shown_key = key
	_sel[_screen] = key
	_paint(_rows[key], true)
	for c in detail.get_children():
		detail.remove_child(c)
		c.queue_free()
	_shows[key].call()
	# Right from a row goes to what its pane offers, and left from there comes
	# back to that row, whatever else happens to be nearer on the screen.
	var row: Button = _rows[key]
	var first: Button = null
	for b in _all_buttons(detail, []):
		if b.disabled: continue
		if first == null: first = b
		b.focus_neighbor_left = b.get_path_to(row)
	for k in _rows: _rows[k].focus_neighbor_right = _rows[k].get_path_to(first if first else _rows[k])


## Put the screen up: pick what was picked last time, and be where the list was.
func _finish() -> void:
	if not _rows.is_empty():
		var k: String = _sel.get(_screen, "")
		if not _rows.has(k): k = _rows.keys()[0]
		_show(k)
		_settle(_scroll, _scroll_at.get(_screen, -1), _rows[k])
	_foot()
	show_panel()


## Once the list has been laid out, put it where it was; a list seen for the
## first time starts at its top unless what is picked is further down.
func _settle(sc: ScrollContainer, at: int, row: Button) -> void:
	sc.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(sc) or not is_instance_valid(row): return
	if at >= 0: sc.scroll_vertical = at
	elif row.position.y + row.size.y > sc.size.y: sc.ensure_control_visible(row)
	else: sc.scroll_vertical = 0


## Two columns of facts: a small label and what it is.
func _facts(parent: Node, rows: Array) -> void:
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 18)
	gr.add_theme_constant_override("v_separation", 9)
	parent.add_child(gr)
	for r in rows:
		var k := caps(gr, r[0], DIM, 14)
		k.custom_minimum_size.x = 104
		var v := label(gr, r[1], 20, r[2] if r.size() > 2 else INK)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.clip_text = true
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


## A boxed note: why not, or watch out.
func _note(parent: Node, title: String, lines: Array, c := AMBER) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(c, 0.08), c, [4, 0, 0, 0], 0, [18, 12, 18, 12]))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	caps(v, title, c, 15)
	for s in lines: label(v, s, 20, INK, true)


func _money(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out


func _vol(v: float) -> String:
	return "off" if v <= 0.0 else "%d%%" % int(v * 100)


# ------------------------------------------------------------------ the call board

const PLANS := {"bungalow": "Bungalow", "two_storey": "Two storeys", "terrace": "Terrace, three floors", "cellar": "House over a cellar",
	"school": "Primary school, two floors", "hospital": "Cottage hospital", "arcade": "Shopping arcade"}
const COUNT := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]


## What kind of place a call is, in a few words.
static func place_of(m: Dictionary) -> String:
	return m.get("where", PLANS.get(m.get("plan", ""), "House fire"))
const JOBS := {"both": "Get them out, then put it out", "fire": "Nobody inside. Save the building", "rescue": "A loss. Get everyone out"}
const JOBS_SHORT := {"both": "Rescue and fire", "fire": "Fire only", "rescue": "Rescue only"}


func menu(missions: Array, best: Dictionary, vol: float) -> void:
	_begin("Call board", "menu")
	_split(640.0)
	var d: Dictionary = g.dept if g else Dept.fresh()
	var group := -1
	# the board reads in the order a company grows into the calls, whatever order they were written in
	var order: Array = range(missions.size())
	var grp_of := func(k: int) -> int: return 3 if missions[k].get("random", false) else int(missions[k].get("era", 0))
	order.sort_custom(func(p: int, q: int) -> bool: return grp_of.call(p) * 1000 + p < grp_of.call(q) * 1000 + q)
	for at in order.size():
		var i: int = order[at]
		var m: Dictionary = missions[i]
		var grp: int = grp_of.call(i)
		if grp != group:
			group = grp
			_section(["Volunteer company", "Career department", "Regional fire and rescue", "Any house, any night"][grp],
					"" if grp == 0 or grp == 3 or Dept.era_of(d) >= grp else "charter needed")
		var why: Array = Dept.missing(d, m)
		var s := float(best.get(m.id, 0))
		var line: String = "Different every time" if m.get("random", false) else "%s  ·  %s" % [place_of(m), JOBS_SHORT.get(m.get("goal", "both"), "")]
		_item("call%d" % i, "m%d" % i, m.name, line, "locked" if not why.is_empty() else ("best %d" % int(s) if s > 0 else ""),
				AMBER if not why.is_empty() else LIME, _call_detail.bind(i, m, s, why, at + 1), {num = "%02d" % (at + 1), two_step = true, dim = not why.is_empty()})
	var r := _row(12)
	for q in [["The station", "dept"], ["Accessibility" if vr else "Options", "access" if vr else "opts"], ["Sound  " + _vol(vol), "vol"], ["Controls", "help"], ["Quit", "quit"]]:
		var b := button(r, q[0], q[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 52
	_finish()


func _call_detail(i: int, m: Dictionary, best: float, why: Array, num := -1) -> void:
	if num < 0: num = i + 1
	if m.get("random", false):
		caps(detail, "Call %02d" % num)
		head(detail, m.name, 46)
		label(detail, m.tag, 24, SOFT, true)
		_rule(detail)
		label(detail, "Dispatch rolls the house, where the fire started, how long it burned before anyone rang, the weather, and who is inside. You find out what you have when you pull up. No two are the same.", 22, SOFT, true)
		_space(detail)
		button(detail, "Respond", "m%d" % i, true)
		return
	var goal: String = m.get("goal", "both")
	caps(detail, "Call %02d  ·  %s" % [num, place_of(m)])
	head(detail, m.name, 46)
	label(detail, m.tag, 24, SOFT, true)
	_rule(detail)
	var n: int = m.people.size()
	var lim := float(m.get("limit", 0.0))
	var tier := float(m.get("tier", 1.0))
	var jr := _row(18, detail)
	caps(jr, "Your job", DIM, 14).custom_minimum_size.x = 104
	label(jr, m.get("job", JOBS.get(goal, "")) + ".", 22, AMBER)
	_facts(detail, [
		["In the road" if m.get("outdoors", false) else "Inside", "Nobody reported" if n == 0 else ("One person" if n == 1 else "%s people" % COUNT[mini(n, 9)])],
		["Clock", "None" if lim <= 0.0 else "%d min %02d" % [int(lim) / 60, int(lim) % 60], INK if lim <= 0.0 else AMBER],
		["Traffic", "Stopped both ways"] if m.get("outdoors", false) and m.has("where") and m.where == "Road collision" else ["Front door", "Locked" if m.get("locked", false) else "Open"],
		["Night", "Rain" if m.get("rain", false) else "Dry"],
		["Pays", "Standard" if tier <= 1.0 else "%.1f times a house fire" % tier, INK if tier <= 1.0 else LIME],
		["Best", "%d" % int(best) if best > 0 else "Not yet run", LIME if best > 0 else DIM],
	])
	_rule(detail)
	label(detail, m.brief, 21, SOFT, true)
	_space(detail)
	if not why.is_empty():
		_note(detail, "Not your call yet", [".  ".join(why) + ".", "Dispatch sends this one to a department that can work it. The station is where you become one."])
	else:
		button(detail, "Respond", "m%d" % i, true)


# ------------------------------------------------------------------ the briefing

func brief(m: Dictionary, ready_now: bool) -> void:
	_begin("Dispatch", "brief")
	var h := _row(30)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	caps(left, "Engine four, respond  ·  %s" % place_of(m), LIME, 16)
	head(left, m.name, 56)
	label(left, m.brief, 26, INK, true)
	_rule(left)
	caps(left, "Your job", DIM)
	var job: String = {
		"fire": "Nobody is inside. Save the building.",
		"rescue": "The building is a loss. Get everyone out, then get out yourself.",
	}.get(m.get("goal", "both"), "Get everyone out, then put it out.")
	if m.has("job"): job = str(m.job) + "."
	if float(m.get("limit", 0.0)) > 0.0:
		job += "  You have %d minutes %02d seconds." % [int(m.limit) / 60, int(m.limit) % 60]
	label(left, job, 27, AMBER, true)
	if m.has("people"):
		var n: int = m.people.size()
		_rule(left)
		_facts(left, [
			["In the road" if m.get("outdoors", false) else "Inside", "Nobody reported" if n == 0 else ("One person" if n == 1 else "%s people" % COUNT[mini(n, 9)])],
			["Traffic", "Stopped both ways"] if m.get("outdoors", false) and m.has("where") and m.where == "Road collision" else ["Front door", "Locked" if m.get("locked", false) else "Open"],
			["Night", "Rain" if m.get("rain", false) else "Dry"],
			["Pays", "Standard" if float(m.get("tier", 1.0)) <= 1.0 else "%.1f times a house fire" % float(m.tier)],
		])
	_space(left)
	var pane := PanelContainer.new()
	pane.custom_minimum_size.x = 680
	pane.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.07, 0.9), RULE, [1, 1, 1, 1], 4, [28, 20, 28, 20]))
	h.add_child(pane)
	var ps := ScrollContainer.new()
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.add_child(ps)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ps.add_child(v)
	caps(v, "Before you go in", LIME)
	var k := 0
	var tips: Array = []
	var blind: bool = g != null and not g.owns("tic")
	for s in m.tips:
		# advice about a camera the company does not own is no advice
		if blind and str(s).to_lower().contains("thermal camera"): continue
		tips.append(s)
	if blind and m.has("people") and m.people.size() > 0: tips.append("You have no thermal camera. Search low, along the walls, and listen: people cough.")
	for s in tips:
		k += 1
		var tr := _row(14, v)
		var num := head(tr, "%d" % k, 20, LIME)
		num.custom_minimum_size.x = 20
		num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		label(tr, s, 20, SOFT, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if g:
		_rule(v)
		caps(v, "On the engine", LIME)
		var rows: Array = []
		for e in _engine():
			rows.append([e[0], e[1], e[2]])
		var gr := GridContainer.new()
		gr.columns = 2
		gr.add_theme_constant_override("h_separation", 18)
		gr.add_theme_constant_override("v_separation", 6)
		v.add_child(gr)
		for e in rows:
			caps(gr, e[0], DIM, 14).custom_minimum_size.x = 96
			label(gr, e[1], 19, e[2], true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r := _row()
	var b := button(r, "Step off the engine" if ready_now else "En route...", "go", ready_now)
	b.disabled = not ready_now
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 64
	if ready_now:
		var bk := button(r, "Back", "menu")
		bk.custom_minimum_size = Vector2(220, 64)
		back_id = "menu"
	_finish()


## What you are turning out with, in the words of the pump operator.
func _engine() -> Array:
	var out: Array = []
	var k: Dictionary = g.kit
	out.append(["Crew", "You and two firefighters" if k.crew > 1.5 else "You and one firefighter", INK])
	out.append(["Water", "%s litres on board, %d bar at the pump" % [_money(int(k.tank)), int(k.pump)], INK])
	out.append(["Line", "%d metres of %s" % [int(k.hose), "65 mm" if k.big_line > 0.0 else "45 mm"], INK])
	out.append(["Air", "%s litre set" % _money(int(k.air)), INK])
	out.append(["Camera", ("High-resolution thermal camera, on 3" if k.tic > 1.5 else "Thermal camera, on 3") if k.tic > 0.0 else "None. Search by touch, and listen.", INK if k.tic > 0.0 else AMBER])
	if k.gun > 1.5: out.append(["Monitor", "%s litres a minute, laid from the radio" % _money(int(3800.0 * k.gun_flow)), INK])
	elif k.gun > 0.0: out.append(["Deck gun", "%s litres a minute, laid from the radio" % _money(int(1900.0 * k.gun_flow)), INK])
	if k.foam > 0.0: out.append(["Foam", "%s%s litres, on the radio" % ["Compressed-air foam, " if k.foam_rich > 1.0 else "", _money(int(k.foam))], INK])
	if k.ladder > 1.5: out.append(["Ladders", "Aerial and ground ladders, raised on the radio", INK])
	elif k.ladder > 0.0: out.append(["Ladders", "Ground ladders, pitched on the radio", INK])
	if k.rit > 0.0: out.append(["Mayday", "The crew will come for you %s" % ("twice" if k.rit > 1.5 else "once"), INK])
	if k.drone > 0.0: out.append(["Drone", "Overhead, reporting as it changes", INK])
	return out


# ------------------------------------------------------------------ the station

func station(d: Dictionary, _money_text: String) -> void:
	_begin("The station", "station")
	var era := Dept.era_of(d)
	var xp := int(d.xp)
	# the ladder: where the department is, and what is still ahead of it
	var top := _row(10)
	for e in 3:
		_chip(top, Dept.ERAS[e].name, LIME if e <= era else DIM, e == era)
		if e < 2: caps(top, ">", LIME if e < era else DIM, 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var nxt: Array = Dept.to_next(xp)
	caps(top, "%d %s  ·  %s" % [int(d.shifts), "call" if int(d.shifts) == 1 else "calls", ("%s experience to %s" % [_money(int(nxt[0])), Dept.RANKS[Dept.rank_of(xp) + 1][1]]) if int(nxt[0]) > 0 else "top rank"], SOFT, 15).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_split(640.0)
	# By what it is for, and inside that by what the department can reach:
	# this era's list first, then what is already on the engine, then what a
	# charter would open.
	var all := Dept.kit()
	for c: Array in Dept.CATS:
		var mine: Array = all.filter(func(u): return str(u.get("cat", "")) == c[0])
		if mine.is_empty(): continue
		var have := 0
		for u: Dictionary in mine: if u.id in d.owned: have += 1
		_section(c[1], "%d of %d" % [have, mine.size()])
		mine.sort_custom(func(a, b):
			var la := int(a.era) > era
			var lb := int(b.era) > era
			if la != lb: return lb
			if int(a.era) != int(b.era): return int(a.era) < int(b.era)
			return int(a.cost) < int(b.cost))
		for u: Dictionary in mine:
			var owned: bool = u.id in d.owned
			var why := _cannot(u, d)
			var later := int(u.era) > era
			var tag: String = "owned" if owned else (Dept.ERAS[int(u.era)].short if later else "$" + _money(int(u.cost)))
			_item("kit_" + u.id, "", u.name, u.what, tag, LIME if owned else (DIM if later else (INK if why.is_empty() else AMBER)), _kit_detail.bind(u, d), {dim = later})
	var r := _row()
	button(r, "Back to the call board", "menu").custom_minimum_size.x = 640
	back_id = "menu"
	_finish()


## Why this cannot be bought right now: [] when it can.
func _cannot(u: Dictionary, d: Dictionary) -> Array:
	var out: Array = []
	if u.id in d.owned: return out
	if int(u.era) > Dept.era_of(d): out.append("Needs the %s charter." % Dept.ERAS[int(u.era)].name)
	if Dept.rank_of(int(d.xp)) < int(u.rank): out.append("Needs the rank of %s." % Dept.RANKS[int(u.rank)][1])
	if int(d.money) < int(u.cost): out.append("$%s short." % _money(int(u.cost) - int(d.money)))
	return out


func _kit_detail(u: Dictionary, d: Dictionary) -> void:
	var owned: bool = u.id in d.owned
	var why := _cannot(u, d)
	var cat := "Equipment"
	for c: Array in Dept.CATS: if c[0] == str(u.get("cat", "")): cat = c[1]
	caps(detail, ("Charter" if u.has("charter") else cat) + "  ·  " + Dept.ERAS[int(u.era)].name)
	head(detail, u.name, 40)
	var pr := _row(14, detail)
	head(pr, "$" + _money(int(u.cost)), 30, LIME if owned or why.is_empty() else AMBER)
	if owned: _chip(pr, "owned", LIME, true)
	elif int(u.rank) > 0: _chip(pr, "rank: " + Dept.RANKS[int(u.rank)][1], LIME if Dept.rank_of(int(d.xp)) >= int(u.rank) else AMBER)
	_rule(detail)
	caps(detail, "What it is")
	label(detail, u.what, 22, INK, true)
	caps(detail, "What it changes")
	label(detail, u.why, 21, SOFT, true)
	if u.has("charter"):
		caps(detail, "What you become")
		label(detail, Dept.ERAS[int(u.charter)].what, 21, SOFT, true)
	_space(detail)
	if owned:
		_note(detail, "On the engine", ["Bought and in service. It goes out with you on every call."], LIME)
	elif not why.is_empty():
		_note(detail, "Not yet", why)
		var nb := button(detail, "Cannot buy this yet", "buy_" + u.id)
		nb.disabled = true
	else:
		button(detail, "Buy for $%s" % _money(int(u.cost)), "buy_" + u.id, true)


# ------------------------------------------------------------------ settings

## rows: [id, name, [choices], index of the one in force, what it is for]
func _settings(title: String, screen: String, rows: Array, footnote := "") -> void:
	_begin(title, screen)
	_split(640.0)
	_section(title)
	for r in rows:
		_item("set_" + r[1], r[1], r[0], "", str(r[2][r[3]]), LIME, _setting_detail.bind(r, footnote))
	var rr := _row()
	button(rr, "Back", "back").custom_minimum_size.x = 640
	back_id = "back"
	_finish()


func _setting_detail(r: Array, footnote: String) -> void:
	caps(detail, "Setting")
	head(detail, r[0], 42)
	var ch := _row(8, detail)
	for i in r[2].size(): _chip(ch, str(r[2][i]), LIME if i == r[3] else DIM, i == r[3])
	_rule(detail)
	label(detail, r[4], 24, INK, true)
	_space(detail)
	if footnote != "": label(detail, footnote, 20, DIM, true)
	caps(detail, "Choose it again to change it", DIM, 14)


func access(quick: bool, hand: int, smooth: bool) -> void:
	_settings("Accessibility", "access", [
		["Quick tools", "quick", ["off", "on"], int(quick), "Flick the right stick up or down to swap tools. No reaching, no holding the grip, and the trigger swings the axe. Look at a door, person or valve and squeeze once to use it."],
		["Tool hand", "qhand", ["left", "right"], hand, "Which hand quick tools appear in."],
		["Turning", "turn", ["snap", "smooth"], int(smooth), "Snap turns in steps, which is easier on the stomach."],
	], "B or Y crouches and stands you up, so you can play the whole game sitting down.")


func options(quality: int, full: bool, big: bool, look: float, fps: bool, relaxed := false, hud_right := false, edges := 1, hud_style := 0) -> void:
	_settings("Options", "options", [
		["Graphics", "o_quality", ["handheld", "balanced", "high"], quality, "Handheld draws fewer pixels and thinner smoke, for the ROG Ally and laptops without a graphics card."],
		["Outlines", "o_edges", ["off", "fine", "bold"], edges, "A drawn edge on frames, steps, furniture and tools, so shapes read at a glance and in the dark. Smoke hides it as it hides the thing."],
		["Screen", "o_full", ["window", "full"], int(full), "Full screen or a window. F11 switches too."],
		["Text", "o_text", ["normal", "large"], int(big), "The size of the gauges, the radio captions and the prompts while you are on a call."],
		["Display", "o_hud", ["helmet cam", "instruments"], hud_style, "Helmet cam stamps your readings on the picture as tags, the way a body camera does. Instruments is the gauge cluster with the cylinder dial."],
		["Display side", "o_side", ["left", "right"], int(hud_right), "Which corner the readings sit in. The mask lights and the radio list take the other."],
		["Stick look", "o_look", ["slow", "normal", "fast"], 0 if look < 0.9 else (2 if look > 1.2 else 1), "How fast the right stick turns you."],
		["Frame rate", "o_fps", ["hidden", "shown"], int(fps), "A counter in the top left corner."],
		["Realism", "o_real", ["full", "relaxed"], int(relaxed), "Full gives you real nozzle reaction, air use and heat. Relaxed steadies the nozzle and is kinder to you."],
	])


func help(quick := false, gamepad := false) -> void:
	_begin("Controls", "help")
	caps(box, "Headset controllers" if vr else ("Gamepad" if gamepad else "Keyboard and mouse"), LIME, 16)
	var rows := [["Left stick", "Walk. Click the stick to hurry."], ["Right stick", "Turn"], ["B or Y", "Crouch, press again to stand. Or crouch for real: the air is cooler down low."], ["Grip", "Grab the nozzle, the axe (right hip), the thermal camera (left hip), a door or a person. One squeeze opens or shuts a door."],
		["Trigger", "Open the nozzle. Hold the barrel with the other hand to steady it."], ["A or X", "Nozzle: tap to snap straight, hold to turn the spray click by click. Empty hand: helmet lamp."], ["Swing the axe", "Force locked doors, take out windows."], ["Menu button", "Pause"]] if vr else [
		["W A S D, Shift", "Walk, hurry"], ["Ctrl or C", "Crawl. Cleaner, cooler air is near the floor."], ["Left mouse", "Open the nozzle, or swing the axe"], ["Mouse wheel, Q R", "Open or close the spray, 64 settings"], ["Right mouse", "Snap: straight stream, or back to your fog setting"], ["1  2  3", "Nozzle, axe, thermal camera"], ["G", "Put the line down. It stays where you leave it; E or 1 picks it up."], ["H", "Haul the slack in: the line takes the shortest way back to the pump. The gauges show how much hose is out."], ["Space, then one key", "Radio. Tap Space for the order card, then the order's key. They are all round W A S D and never change: 1 2 3 4 for the crew, Q and R for pump pressure, E X F for the gun and the foam, V for a ladder to the window you are looking at. Tab opens it too."], ["E", "Doors, lift or set down a person, on and off a ladder (W and S climb it). Hold for hydrant, air, gas, fan."], ["F", "Helmet lamp"], ["F12", "Take a picture. With Shift, without the gauges. They are kept in Pictures, in a Flashover folder."], ["Esc", "Pause"]]
	if gamepad and not vr:
		rows = [["Left stick", "Walk. Click it to hurry."], ["Right stick", "Look and aim"], ["RT", "Open the nozzle, or swing the axe. Hold to keep swinging."], ["LT", "Opens the spray as far as you squeeze it, and springs back."],
			["D-pad up/down", "Open or close the spray one click, 64 settings. Hold to sweep."],
			["X", "Snap: straight stream, or back to your fog setting."],
			["LB  RB", "Swap tools. D-pad left/right: axe, thermal camera."],
			["Click right stick, then one button", "Radio. The order card comes up; each order is one button and never changes: the D-pad for the crew, X and B for pump pressure, Y A LB for the gun and the foam, RB for a ladder to the window you are looking at."], ["A", "Doors, lift or set down a person, on and off a ladder. Hold for hydrant, air, gas, fan."], ["B", "Crouch and stand up. Cleaner, cooler air is near the floor."], ["Y", "Helmet lamp"], ["View", "Tap to put the line down; A or D-pad up picks it up. Hold to haul the slack in, so the line takes the shortest way back to the pump."], ["Menu", "Pause"]]
	if vr and quick:
		rows[1] = ["Right stick", "Left or right turns. Flick up or down to swap tools: hose, axe, camera, hands."]
		rows[3] = ["Grip", "Use what you are looking at: doors, people, valves. Squeeze once, no holding."]
		rows[4] = ["Trigger", "Spray, or swing the axe at what you are looking at. Hold to keep swinging."]
		rows.remove_at(6)
	var cols := _row(34)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var half := int(ceil(rows.size() / 2.0))
	for side in 2:
		var gr := GridContainer.new()
		gr.columns = 2
		gr.add_theme_constant_override("h_separation", 20)
		gr.add_theme_constant_override("v_separation", 9)
		gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(gr)
		for i in range(side * half, mini(rows.size(), (side + 1) * half)):
			var kc := PanelContainer.new()
			kc.custom_minimum_size = Vector2(196, 44)
			kc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			kc.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.095, 0.11), Color(LIME, 0.45), [1, 1, 1, 3], 4, [12, 6, 12, 6]))
			gr.add_child(kc)
			var kl := label(kc, rows[i][0], 19, LIME)
			kl.add_theme_font_override("font", f_bold)
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var l := label(gr, rows[i][1], 20, INK, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := _row()
	button(r, "Back", "back").custom_minimum_size.x = 640
	back_id = "back"
	_finish()


# ------------------------------------------------------------------ paused, and afterwards

## info, when the game gives it: {name, job, clock, saved, people, fire, involved, heard}
func pause(vol: float, info := {}) -> void:
	_begin("Paused", "pause")
	_split(520.0)
	_section("The call is held")
	for r in [["Carry on", "resume", "", "Back to it. Nothing has moved while you were away."],
			["Sound", "vol", _vol(vol), "How loud the whole game is. Choose it again to step it up; it comes back round to off."],
			["Controls", "help", "", "What every button does, for the device in your hands."],
			["Accessibility" if vr else "Options", "access" if vr else "opts", "", "Graphics, text size, which corner the instruments sit in, realism."],
			["Hand over command", "end", "", "Finish the call now and take the result as it stands. Whoever is still inside is left to the next crew."],
			["Back to the station", "menu", "", "Leave this call. Nothing from it is kept."]]:
		_item("p_" + r[1], r[1], r[0], "", r[2], LIME, _pause_detail.bind(info, r[0], r[3]))
	back_id = "resume"
	_sel["pause"] = _sel.get("pause", "p_resume")
	_finish()


func _pause_detail(info: Dictionary, what: String, says: String) -> void:
	if info.is_empty():
		head(detail, what, 40)
		label(detail, says, 23, SOFT, true)
		return
	caps(detail, "The call")
	head(detail, str(info.name), 40)
	_facts(detail, [
		["Your job", str(info.job), AMBER],
		["Clock", str(info.clock)],
		["Rescued", str(info.people), LIME],
		["Fire", str(info.fire)],
	])
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 6)
	pb.max_value = 1.0
	pb.value = float(info.involved)
	pb.add_theme_stylebox_override("fill", _sb(Color(1.0, 0.45, 0.12).lerp(RED, float(info.involved)), Color.TRANSPARENT, [0, 0, 0, 0], 2, [0, 0, 0, 0]))
	detail.add_child(pb)
	caps(detail, "How much of the building the fire has", DIM, 13)
	_rule(detail)
	caps(detail, "Radio, most recent last")
	var heard: Array = info.heard
	if heard.is_empty(): label(detail, "Nothing yet.", 20, DIM)
	for i in range(maxi(0, heard.size() - 6), heard.size()):
		label(detail, str(heard[i]), 19, SOFT if i < heard.size() - 1 else INK, true)
	_space(detail)
	_note(detail, what, [says], LIME if what == "Carry on" else (AMBER if what in ["Hand over command", "Back to the station"] else DIM))


func results(r: Dictionary) -> void:
	_begin(r.head, "results")
	var c: Color = LIME if r.ok else RED
	var top := _row(30)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	caps(tv, r.head, c, 17)
	head(tv, r.title, 54)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", -6)
	top.add_child(sv)
	var sc := head(sv, str(int(r.score)), 84, c)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caps(sv, "points", DIM, 14).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label(box, r.text, 25, INK, true)
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.07, 0.9), RULE, [1, 1, 1, 1], 4, [28, 14, 28, 14]))
	box.add_child(pane)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pane.add_child(v)
	var k := 0
	for q in r.rows:
		if k > 0: _rule(v)
		k += 1
		var row := _row(20, v)
		row.custom_minimum_size.y = 44
		var a := caps(row, q[0], DIM, 15)
		a.custom_minimum_size.x = 250
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b := label(row, q[1], 23, LIME if str(q[1]).contains("promoted") else INK)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var e := head(row, q[2], 23, LIME)
		e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_space()
	var br := _row()
	for b in r.buttons:
		var bb := button(br, b[0], b[1], b[2])
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.custom_minimum_size.y = 62
	_finish()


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


func place(head_node: Node3D, dist := 1.75, turn := 0.0) -> void:
	if not vr: return
	var f := -head_node.global_basis.z
	f.y = 0
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	f = f.rotated(Vector3.UP, turn)
	global_position = head_node.global_position + f * dist - Vector3(0, 0.12, 0)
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
