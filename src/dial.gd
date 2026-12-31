class_name Dial
extends Control
## The spray cone, shown for a moment whenever the nozzle is turned.

var g: Node
var _t := 0.0
var _was := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	var c := Stream.click(g.player.pattern_t)
	if c != _was:
		if _was >= 0 and g.state == "play": _t = 1.6
		_was = c
	if _t <= 0.0: return
	_t -= dt
	queue_redraw()


func _draw() -> void:
	if _t <= 0.0 or g.state != "play": return
	var a := clampf(_t * 2.5, 0.0, 1.0)
	var box := get_viewport_rect().size
	var o := Vector2(box.x * 0.5, box.y * 0.72)
	var h := Stream.half(g.player.pattern_t)
	var r := 120.0
	var pts := PackedVector2Array([o])
	for i in 17: pts.append(o + Vector2(0, -r).rotated(lerpf(-h, h, i / 16.0)))
	draw_colored_polygon(pts, Color(0.35, 0.8, 1.0, 0.28 * a))
	for i in Stream.STEPS:
		var on := i < _was
		var x := o.x + (i - 31.5) * 5.0
		draw_line(Vector2(x, o.y + 16), Vector2(x, o.y + (30 if i % 8 == 0 else 25)), Color(0.86, 0.9, 0.15, a) if on else Color(1, 1, 1, 0.3 * a), 2.5)
	var f := ThemeDB.fallback_font
	var s := "%d / 64    %d°" % [_was, roundi(rad_to_deg(h * 2.0))]
	draw_string_outline(f, Vector2(0, o.y + 58), s, HORIZONTAL_ALIGNMENT_CENTER, box.x, 24, 8, Color(0, 0, 0, 0.85 * a))
	draw_string(f, Vector2(0, o.y + 58), s, HORIZONTAL_ALIGNMENT_CENTER, box.x, 24, Color(1, 1, 1, a))
