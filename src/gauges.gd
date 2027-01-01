class_name Gauges
extends Control
## The instrument cluster: wrist display in the headset, corner display on a
## monitor, drawn from the same state.
##
## It is laid out the way a set of instruments is, not the way a debug readout
## is. Cylinder contents get a real round gauge with a needle, because that is
## the one number you glance at and must read in a quarter of a second. Heat,
## water and your own body are bars beside it. Everything else is a line of
## text, and the building's own condition runs along the foot as a seam that
## fills up as the fire takes it.

var g: Node
var _f: Font
var _fb: Font
var _needle := 0.0                   # the needle has weight; it does not snap
var _flick := 0.0

const INK := Color(0.60, 0.66, 0.70)
const PAPER := Color(0.94, 0.96, 0.96)
const AMBER := Color(1.0, 0.66, 0.10)
const GREEN := Color(0.35, 0.85, 0.45)
const BLUE := Color(0.25, 0.75, 1.0)
const DEAD := Color(0.13, 0.15, 0.17)


func _ready() -> void:
	_f = ThemeDB.fallback_font
	_fb = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	_needle = lerpf(_needle, float(g.player.air), minf(1.0, dt * 3.2))
	_flick = lerpf(_flick, randf(), minf(1.0, dt * 9.0))
	queue_redraw()


func _blink(hz := 1.43, duty := 0.57) -> bool:
	return fmod(Time.get_ticks_msec() * 0.001 * hz, 1.0) < duty


## A label on the left, a reading on the right, nothing in between.
func _row(y: float, name: String, note: String, col := PAPER, sz := 21) -> void:
	draw_string(_f, Vector2(16, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	draw_string(_f, Vector2(0, y), note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, sz, col)


## A reading with a bar under it. The bar is solid, not segmented: a segmented
## bar reads as a number you have to count, and this one you read by length.
func _bar(x: float, y: float, w: float, name: String, v: float, col: Color, note: String) -> void:
	draw_string(_f, Vector2(x, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
	draw_string(_f, Vector2(0, y), note, HORIZONTAL_ALIGNMENT_RIGHT, x + w, 20, PAPER)
	var t := Rect2(x, y + 7, w, 9)
	draw_rect(t, DEAD)
	if v > 0.001: draw_rect(Rect2(x, y + 7, w * clampf(v, 0.0, 1.0), 9), col)
	draw_rect(t, Color(0, 0, 0, 0.5), false, 1.0)


## The cylinder gauge. 300 bar over 270 degrees, with the last quarter red,
## and the minutes you have left at this rate in the middle.
func _cylinder(c: Vector2, r: float, v: float, mins: float, low: bool) -> void:
	var a0 := deg_to_rad(150.0)
	var a1 := deg_to_rad(390.0)
	draw_circle(c, r + 7.0, Color(0.07, 0.08, 0.09))
	draw_arc(c, r + 7.0, 0.0, TAU, 48, Color(0.20, 0.23, 0.25), 2.0, true)
	# the zones, read before the number is
	draw_arc(c, r - 4.0, a0, lerpf(a0, a1, 0.25), 20, Color(0.45, 0.09, 0.06), 9.0, true)
	draw_arc(c, r - 4.0, lerpf(a0, a1, 0.25), lerpf(a0, a1, 0.5), 20, Color(0.45, 0.30, 0.04), 9.0, true)
	draw_arc(c, r - 4.0, lerpf(a0, a1, 0.5), a1, 36, Color(0.07, 0.24, 0.34), 9.0, true)
	var col := BLUE if v > 0.5 else (AMBER if v > 0.25 else Color(1.0, 0.22, 0.14))
	if v > 0.004: draw_arc(c, r - 4.0, a0, lerpf(a0, a1, clampf(v, 0.0, 1.0)), 40, col, 9.0, true)
	# a tick every 50 bar, longer every 100
	for i in 7:
		var a := lerpf(a0, a1, i / 6.0)
		var d := Vector2(cos(a), sin(a))
		var long := i % 2 == 0
		draw_line(c + d * (r - 11.0), c + d * (r - (20.0 if long else 16.0)), Color(0.55, 0.6, 0.63), 2.0 if long else 1.0, true)
	# needle
	var na := lerpf(a0, a1, clampf(v, 0.0, 1.0))
	var nd := Vector2(cos(na), sin(na))
	var side := Vector2(-nd.y, nd.x)
	draw_colored_polygon(PackedVector2Array([c + side * 3.4, c - side * 3.4, c + nd * (r - 9.0)]),
			Color(1.0, 0.3, 0.2) if low and _blink() else PAPER)
	draw_circle(c, 5.0, Color(0.16, 0.18, 0.2))
	draw_arc(c, 5.0, 0.0, TAU, 14, Color(0.45, 0.5, 0.52), 1.5, true)
	# what it means, in the two units that matter
	var bar := int(round(v * 300.0))
	var col2 := 16.0
	var colw := 116.0
	draw_string(_fb, Vector2(col2, c.y + r + 32.0), "%d" % bar, HORIZONTAL_ALIGNMENT_CENTER, colw, 26, col)
	draw_string(_f, Vector2(col2, c.y + r + 32.0), "bar", HORIZONTAL_ALIGNMENT_RIGHT, colw - 6.0, 14, INK)
	var mt := "%d min left" % int(mins) if mins < 199.0 else "plenty left"
	draw_string(_f, Vector2(col2 - 8.0, c.y + r + 52.0), mt, HORIZONTAL_ALIGNMENT_CENTER, colw + 16.0, 15,
			Color(1.0, 0.3, 0.2) if low else INK)


## The spray pattern, as the shape it actually throws.
func _cone(c: Vector2, half: float, a: float) -> void:
	var r := 17.0
	var pts := PackedVector2Array([c])
	for i in 11: pts.append(c + Vector2(r, 0).rotated(lerpf(-half, half, i / 10.0)))
	draw_colored_polygon(pts, Color(0.4, 0.84, 1.0, 0.6 * a))
	draw_line(c, c + Vector2(r + 2.0, 0).rotated(-half), Color(0.6, 0.9, 1.0, a), 1.0, true)
	draw_line(c, c + Vector2(r + 2.0, 0).rotated(half), Color(0.6, 0.9, 1.0, a), 1.0, true)


func _draw() -> void:
	if g == null or g.player == null: return
	var p: Player = g.player
	var w := size.x

	# the case
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.03, 0.035, 0.94))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.18, 0.2), false, 1.0)
	draw_rect(Rect2(0, 0, w, 3), Color(0.86, 0.9, 0.15))

	# ---------------------------------------------------------------- header
	var t := int(g.clock)
	if g.collapse > 0.0:
		# the building is going: nothing else on this display matters as much
		var on := _blink(2.2, 0.5)
		draw_rect(Rect2(0, 0, w, 3), Color(1.0, 0.2, 0.12) if on else Color(0.4, 0.05, 0.03))
		draw_rect(Rect2(0, 3, w, 30), Color(0.32, 0.03, 0.02) if on else Color(0.14, 0.02, 0.02))
		draw_string(_fb, Vector2(16, 26), "GET OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
				Color(1.0, 0.3, 0.2) if on else Color(0.8, 0.5, 0.45))
		draw_string(_fb, Vector2(0, 26), "0:%02d" % int(ceil(g.collapse)), HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 26,
				Color(1.0, 0.35, 0.25) if on else PAPER)
	elif g.limit > 0.0:
		var left := int(maxf(0.0, g.limit - g.clock))
		var late := left < 60
		draw_string(_f, Vector2(16, 25), "ON THE CLOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AMBER if late else Color(0.86, 0.9, 0.15))
		draw_string(_fb, Vector2(0, 26), "%d:%02d" % [left / 60, left % 60], HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 25,
				Color(1.0, 0.4, 0.2) if (late and _blink(1.6)) else PAPER)
	else:
		draw_string(_f, Vector2(16, 25), str(g.goal_word()).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.86, 0.9, 0.15))
		draw_string(_fb, Vector2(0, 26), "%d:%02d" % [t / 60, t % 60], HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 25, PAPER)
	draw_line(Vector2(0, 36), Vector2(w, 36), Color(0.16, 0.18, 0.2), 1.0)

	# ---------------------------------------------------------- the cylinder
	var mins: float = p.air_l / maxf(p.work, 18.0)
	var low: bool = p.air < 0.25
	draw_string(_f, Vector2(16, 58), "CYLINDER", HORIZONTAL_ALIGNMENT_CENTER, 116.0, 15, INK)
	_cylinder(Vector2(74, 112), 42.0, _needle, mins, low)

	# -------------------------------------------------- heat, water and body
	var bx := 152.0
	var bw := w - bx - 16.0
	var red := Color(1.0, 0.22, 0.14) if _blink() else Color(0.5, 0.09, 0.06)
	var heat: float = minf(p.heat, 1.0)
	_bar(bx, 62, bw, "HEAT", heat, red if p.heat > 0.8 else (AMBER if p.heat > 0.45 else GREEN), "%d °C" % int(p.here.t))
	var cap: float = float(g.tank_size) if "tank_size" in g else float(g.TANK)
	var wv: float = 1.0 if g.hydrant_on else clampf(g.water_left / maxf(cap, 1.0), 0.0, 1.0)
	if g.foam_on:
		# the line is carrying foam: what matters now is how much concentrate is left
		_bar(bx, 110, bw, "FOAM", clampf(g.foam_left / maxf(g.foam_cap, 1.0), 0.0, 1.0), Color(0.92, 0.94, 0.9), "%d L" % int(g.foam_left))
	else:
		_bar(bx, 110, bw, "WATER", wv, BLUE if (g.hydrant_on or wv > 0.25) else red,
				"hydrant" if g.hydrant_on else "%d L" % int(g.water_left))
	_bar(bx, 158, bw, "BODY", p.hp, GREEN if p.hp > 0.5 else (AMBER if p.hp > 0.25 else red), "%d%%" % int(p.hp * 100))

	# ---------------------------------------------------------------- the line
	var ly := 230.0
	draw_line(Vector2(16, ly - 16), Vector2(w - 16, ly - 16), Color(0.14, 0.16, 0.18), 1.0)
	if p.nozzle_owner >= 0:
		_cone(Vector2(30, ly + 4), Stream.half(p.pattern_t), 1.0)
		draw_string(_f, Vector2(56, ly), "%d/64" % Stream.click(p.pattern_t), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.8, 0.9, 1.0))
		draw_string(_f, Vector2(0, ly), "%d bar   %d L/min" % [int(p.bar), int(p.lpm)], HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 19, PAPER)
	else:
		draw_string(_f, Vector2(16, ly), "LINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
		draw_string(_f, Vector2(0, ly), "not in hand", HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 18, Color(0.45, 0.48, 0.5))

	# How much of the bed is on the ground. The line stops you dead at its full
	# length, so this is the reading that says whether the back bedroom is in reach.
	if p.hose:
		var hy := ly + 32.0
		var out_m: float = p.hose.length
		var cap_m: float = p.hose.max_len
		var hv := clampf(out_m / maxf(cap_m, 1.0), 0.0, 1.0)
		var hc := red if hv > 0.965 else (AMBER if hv > 0.85 else PAPER)
		draw_string(_f, Vector2(16, hy), "HOSE OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		draw_string(_f, Vector2(0, hy), "%d / %d m" % [int(round(out_m)), int(cap_m)], HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 19, hc)
		draw_rect(Rect2(16, hy + 7, w - 32.0, 5), DEAD)
		draw_rect(Rect2(16, hy + 7, (w - 32.0) * hv, 5), Color(0.74, 0.64, 0.36) if hv <= 0.85 else hc)
		draw_rect(Rect2(16, hy + 7, w - 32.0, 5), Color(0, 0, 0, 0.5), false, 1.0)

	# -------------------------------------------------------- the job itself
	var total: int = g.victims.size()
	var got: int = g.saved
	_row(312, "RESCUED", ("%d of %d" % [got, total]) if total > 0 else "none reported",
			GREEN if (total > 0 and got >= total) else PAPER, 21)
	if total > 1:
		# one pip a person, filled as they come out; pointless when there is only one
		for i in mini(total, 8):
			draw_circle(Vector2(132.0 + i * 16.0, 306), 4.5, GREEN if i < got else Color(0.22, 0.24, 0.26))
	_row(344, "FIRE", str(g.fire_word()), PAPER, 21)

	# ------------------------------------------------- how much is left of it
	var inv: float = clampf(float(g.involved), 0.0, 1.0)
	var warn: bool = inv > 0.72 and g.collapse <= 0.0
	draw_string(_f, Vector2(16, 376), "BUILDING", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	if warn:
		draw_string(_f, Vector2(0, 376), "it is going to go", HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 15,
				Color(1.0, 0.4, 0.2) if _blink(1.0) else Color(0.6, 0.3, 0.2))
	var sx := 16.0
	var sw := w - 32.0
	draw_rect(Rect2(sx, 382, sw, 7), DEAD)
	if inv > 0.004:
		draw_rect(Rect2(sx, 382, sw * inv, 7), Color(1.0, 0.45, 0.12).lerp(Color(1.0, 0.12, 0.08), inv))
	draw_rect(Rect2(sx, 382, sw, 7), Color(0, 0, 0, 0.5), false, 1.0)
