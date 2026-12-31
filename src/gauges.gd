class_name Gauges
extends Control
## Wrist display in the headset, corner display on a monitor. Drawn from the same state.

var g: Node
var _f: Font


func _ready() -> void:
	_f = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _bar(y: float, name: String, v: float, col: Color, note: String) -> void:
	var w := size.x
	draw_string(_f, Vector2(16, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.62, 0.67, 0.7))
	draw_string(_f, Vector2(0, y), note, HORIZONTAL_ALIGNMENT_RIGHT, w - 16, 21, Color(0.95, 0.96, 0.95))
	var n := 20
	var bw := (w - 32.0) / n
	for i in n:
		var on := float(i) + 0.5 < v * n
		draw_rect(Rect2(16 + i * bw, y + 8, bw - 3, 12), col if on else Color(0.14, 0.16, 0.18))


func _draw() -> void:
	if g == null or g.player == null: return
	var p: Player = g.player
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.03, 0.035, 0.94))
	draw_rect(Rect2(0, 0, size.x, 4), Color(0.86, 0.9, 0.15))
	var t := int(g.clock)
	var blink := fmod(Time.get_ticks_msec() * 0.001, 0.7) < 0.4
	if g.collapse > 0.0:
		# the building is going: nothing else on this display matters as much
		var cs := int(ceil(g.collapse))
		draw_rect(Rect2(0, 0, size.x, 4), Color(1.0, 0.2, 0.12) if blink else Color(0.4, 0.05, 0.03))
		draw_string(_f, Vector2(16, 34), "GET OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1.0, 0.25, 0.15) if blink else Color(0.8, 0.5, 0.4))
		draw_string(_f, Vector2(0, 34), "0:%02d" % cs, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 26, Color(1.0, 0.3, 0.2) if blink else Color.WHITE)
	elif g.limit > 0.0:
		var left := int(maxf(0.0, g.limit - g.clock))
		var late := left < 60
		draw_string(_f, Vector2(16, 34), "ON THE CLOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1.0, 0.66, 0.1) if late else Color(0.86, 0.9, 0.15))
		draw_string(_f, Vector2(0, 34), "%d:%02d" % [left / 60, left % 60], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 24, Color(1.0, 0.4, 0.2) if (late and blink) else Color.WHITE)
	else:
		draw_string(_f, Vector2(16, 34), g.goal_word(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.86, 0.9, 0.15))
		draw_string(_f, Vector2(0, 34), "%d:%02d" % [t / 60, t % 60], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 24, Color.WHITE)
	var amber := Color(1.0, 0.66, 0.1)
	var red := Color(1.0, 0.2, 0.12) if blink else Color(0.45, 0.08, 0.05)
	var mins: float = p.air_l / maxf(p.work, 18.0)
	_bar(66, "AIR", p.air, red if p.air < 0.25 else (amber if p.air < 0.5 else Color(0.25, 0.75, 1.0)), "%d bar  %d min" % [int(p.air * 300), int(mins)])
	_bar(112, "HEAT", minf(p.heat, 1.0), red if p.heat > 0.8 else (amber if p.heat > 0.45 else Color(0.35, 0.85, 0.45)), "%d °C" % int(p.here.t))
	var wv: float = 1.0 if g.hydrant_on else g.water_left / g.TANK
	_bar(158, "WATER", wv, Color(0.25, 0.75, 1.0) if wv > 0.25 else red, "hydrant" if g.hydrant_on else "%d L" % int(g.water_left))
	_bar(204, "BODY", p.hp, Color(0.35, 0.85, 0.45) if p.hp > 0.5 else red, "%d%%" % int(p.hp * 100))
	if p.nozzle_owner >= 0:
		draw_string(_f, Vector2(16, 250), "LINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.62, 0.67, 0.7))
		draw_string(_f, Vector2(0, 250), "%d/64  %d bar  %d L/min" % [Stream.click(p.pattern_t), int(p.bar), int(p.lpm)], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 20, Color(0.8, 0.9, 1.0))
	draw_string(_f, Vector2(16, 282), "RESCUED", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.62, 0.67, 0.7))
	draw_string(_f, Vector2(0, 282), "%d of %d" % [g.saved, g.victims.size()], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 22, Color.WHITE)
	if g.involved > 0.12:
		var lw: float = (size.x - 32.0) * g.involved
		draw_rect(Rect2(16, 338, size.x - 32.0, 3), Color(0.14, 0.16, 0.18))
		draw_rect(Rect2(16, 338, lw, 3), Color(1.0, 0.35, 0.15).lerp(Color(1.0, 0.1, 0.08), float(g.involved)))
	draw_string(_f, Vector2(16, 312), "FIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.62, 0.67, 0.7))
	draw_string(_f, Vector2(0, 312), g.fire_word(), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 22, Color.WHITE)
