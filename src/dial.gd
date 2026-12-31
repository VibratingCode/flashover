class_name Dial
extends Control
## The nozzle, drawn where you are looking.
##
## Sixty-four clicks between a straight stream and a wide fog is far too fine
## to feel through a thumb, so the dial has to show it: a ring of ticks around
## the crosshair with the current click marked, and inside it the cone the
## nozzle is actually throwing at that setting. It comes up the moment you turn
## the dial and fades once you have stopped, but it stays faintly in place
## while the line is open, because the pattern is the thing you are managing.

var g: Node
var _t := 0.0                        # how long the full dial stays up
var _was := -1
var _half := 0.0
var _f: Font

const A0 := -2.45                    # the ring runs from lower-left...
const A1 := 2.45                     # ...to lower-right, open at the bottom


func _ready() -> void:
	_f = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	var c: int = Stream.click(g.player.pattern_t)
	if c != _was:
		if _was >= 0 and g.state == "play": _t = 1.8
		_was = c
	_half = lerpf(_half, Stream.half(g.player.pattern_t), minf(1.0, dt * 9.0))
	_t = maxf(0.0, _t - dt)
	queue_redraw()


func _draw() -> void:
	if g == null or g.player == null or g.state != "play": return
	var p: Player = g.player
	if p.nozzle_owner < 0: return
	# full while you are turning it, a ghost while the line is open
	var a: float = maxf(clampf(_t * 2.2, 0.0, 1.0), 0.3 * clampf(p.flow * 2.0, 0.0, 1.0))
	if a <= 0.01: return
	var box := get_viewport_rect().size
	var o := Vector2(box.x * 0.5, box.y * 0.5)
	var r := 96.0

	# the cone it is throwing, from the crosshair out
	var pts := PackedVector2Array([o])
	for i in 19: pts.append(o + Vector2(0, -r * 0.82).rotated(lerpf(-_half, _half, i / 18.0)))
	draw_colored_polygon(pts, Color(0.4, 0.84, 1.0, 0.24 * a))
	draw_line(o, o + Vector2(0, -r * 0.84).rotated(-_half), Color(0.55, 0.88, 1.0, 0.5 * a), 1.0, true)
	draw_line(o, o + Vector2(0, -r * 0.84).rotated(_half), Color(0.55, 0.88, 1.0, 0.5 * a), 1.0, true)

	# the ring of clicks, filled up to where the dial is set
	var frac: float = float(_was) / float(Stream.STEPS - 1)
	draw_arc(o, r, A0 - PI * 0.5, A1 - PI * 0.5, 64, Color(1, 1, 1, 0.22 * a), 2.0, true)
	draw_arc(o, r, A0 - PI * 0.5, lerpf(A0, A1, frac) - PI * 0.5, 48, Color(0.86, 0.9, 0.15, 0.75 * a), 3.0, true)
	for i in range(0, Stream.STEPS, 8):
		var ang := lerpf(A0, A1, float(i) / float(Stream.STEPS - 1)) - PI * 0.5
		var d := Vector2(cos(ang), sin(ang))
		draw_line(o + d * (r - 5.0), o + d * (r + 6.0), Color(1, 1, 1, 0.35 * a), 1.5, true)
	# where it is set now
	var ma := lerpf(A0, A1, frac) - PI * 0.5
	var md := Vector2(cos(ma), sin(ma))
	draw_line(o + md * (r - 9.0), o + md * (r + 10.0), Color(1.0, 0.95, 0.4, a), 3.0, true)

	# and what that means, under it
	if _t > 0.0:
		var s := "%d / 64     %d°" % [_was, roundi(rad_to_deg(_half * 2.0))]
		var word := "straight stream" if _was < 6 else ("narrow" if _was < 24 else ("wide" if _was < 50 else "fog"))
		var b := clampf(_t * 2.2, 0.0, 1.0)
		draw_string_outline(_f, Vector2(0, o.y + r + 30.0), s, HORIZONTAL_ALIGNMENT_CENTER, box.x, 23, 8, Color(0, 0, 0, 0.85 * b))
		draw_string(_f, Vector2(0, o.y + r + 30.0), s, HORIZONTAL_ALIGNMENT_CENTER, box.x, 23, Color(1, 1, 1, b))
		draw_string_outline(_f, Vector2(0, o.y + r + 52.0), word, HORIZONTAL_ALIGNMENT_CENTER, box.x, 17, 7, Color(0, 0, 0, 0.8 * b))
		draw_string(_f, Vector2(0, o.y + r + 52.0), word, HORIZONTAL_ALIGNMENT_CENTER, box.x, 17, Color(0.7, 0.88, 1.0, b))
