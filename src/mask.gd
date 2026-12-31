class_name Mask
extends Control
## What the set shows you inside the mask.
##
## A real SCBA puts four lights in the corner of your vision: all four lit is
## a full cylinder, and they go out a quarter at a time. The last one flashes.
## You never read a number off it — you catch it out of the corner of your eye
## and you know. That is the whole point of it, so it sits low and to the side
## and stays out of the way until it has something to say.
##
## It also carries the two things worth seeing before you read them anywhere
## else: that the line in your hands is flowing, and that your bottle is done.

var g: Node
var _f: Font
var right := true            # which corner the lights live in; the cluster takes the other
var _warn := 0.0


func _ready() -> void:
	_f = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	if g == null or g.player == null: return
	_warn = maxf(0.0, _warn - dt)
	queue_redraw()


func _draw() -> void:
	if g == null or g.player == null or g.state != "play": return
	var p: Player = g.player
	if not (p.inside or p.here.s > 0.05 or p.air < 0.55): return
	var box := get_viewport_rect().size
	var fast := fmod(Time.get_ticks_msec() * 0.001 * 3.0, 1.0) < 0.5
	var slow := fmod(Time.get_ticks_msec() * 0.001 * 1.4, 1.0) < 0.55

	# four lights, in the corner the cluster is not using
	var o := Vector2(box.x - 118.0 if right else 40.0, box.y - 52.0)
	var quarters: float = clampf(p.air, 0.0, 1.0) * 4.0
	for i in 4:
		var c := o + Vector2(i * 26.0, 0)
		var lit: float = clampf(quarters - float(i), 0.0, 1.0)
		var hue := Color(0.3, 0.9, 0.4)
		if i == 0: hue = Color(1.0, 0.2, 0.12)
		elif i == 1: hue = Color(1.0, 0.68, 0.1)
		var on := lit > 0.25
		if i == 0 and quarters <= 1.0: on = fast          # the last one flashes
		draw_circle(c, 9.0, Color(0.05, 0.06, 0.07, 0.8))
		draw_circle(c, 7.0, hue * (1.0 if on else 0.12) if on else Color(0.12, 0.13, 0.14))
		if on: draw_arc(c, 10.5, 0.0, TAU, 20, Color(hue.r, hue.g, hue.b, 0.3), 3.0, true)
		draw_arc(c, 9.0, 0.0, TAU, 20, Color(0.3, 0.33, 0.35, 0.9), 1.0, true)

	var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var ax := 24.0 if right else 32.0
	var aw := box.x - 24.0 if right else -1.0
	if p.air <= 0.0:
		draw_string(_f, Vector2(0.0 if right else ax, box.y - 72.0), "CYLINDER EMPTY", al, aw, 20,
				Color(1.0, 0.25, 0.15) if fast else Color(0.55, 0.15, 0.1))
	elif p.air < 0.25:
		draw_string(_f, Vector2(0.0 if right else ax, box.y - 72.0), "LOW AIR  —  %d min" % int(p.air_l / maxf(p.work, 18.0)),
				al, aw, 18, Color(1.0, 0.5, 0.2) if slow else Color(0.7, 0.4, 0.2))

	# the line, where your hands are: lit while it is flowing
	if p.nozzle_owner >= 0 and p.flow > 0.02:
		var lo := Vector2(box.x * 0.5, box.y - 40.0)
		var n := clampf(p.flow, 0.0, 1.0)
		draw_rect(Rect2(lo.x - 60.0, lo.y, 120.0, 4.0), Color(0.1, 0.12, 0.14, 0.7))
		draw_rect(Rect2(lo.x - 60.0, lo.y, 120.0 * n, 4.0), Color(0.3, 0.78, 1.0, 0.85))
