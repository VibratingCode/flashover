class_name Bodycam
extends Control
## The helmet-camera overlay: the same readings as the instrument cluster,
## burned into the picture the way a body camera stamps its own.
##
## There is no panel. Every reading is a bracketed tag in the camera's own
## lettering, sitting on the footage: [AIR: 212 BAR  18 MIN] [PSI: 68]
## [FOAM: ON]. A tag that needs you turns amber, one that will kill you turns
## red and blinks, and a reading the camera cannot take (the line is on the
## ground) shows as dashes. The corners carry what a recording carries: a
## record light, the unit, a running clock.

var g: Node
var right := false                 # which lower corner the tags sit in
var big := false
var _f: Font
var _air := 1.0
var _wob := 0.0
var block := Rect2()               # where the tags were last drawn, for the check that they fit

const INK := Color(0.93, 0.97, 0.93)
const DIM := Color(0.72, 0.78, 0.74, 0.85)
const AMBER := Color(1.0, 0.72, 0.16)
const RED := Color(1.0, 0.27, 0.18)
const GREEN := Color(0.45, 0.95, 0.55)
const CYAN := Color(0.55, 0.9, 1.0)


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Lucida Console", "DejaVu Sans Mono", "Menlo", "monospace"])
	f.font_weight = 600
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_f = f
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	if g == null or g.player == null or not visible: return
	_air = lerpf(_air, float(g.player.air), minf(1.0, dt * 3.2))
	_wob += dt
	queue_redraw()


func _blink(hz := 1.6, duty := 0.55) -> bool:
	return fmod(Time.get_ticks_msec() * 0.001 * hz, 1.0) < duty


## Text with the dark edge an on-screen display has, so it reads over fire and over smoke alike.
func _text(p: Vector2, s: String, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(_f, p, s, align, w, sz, maxi(4, sz / 5), Color(0, 0, 0, 0.72))
	draw_string(_f, p, s, align, w, sz, col)


## What the tags say, in the order they stack from the bottom up. Each is
## [text, colour]. Public so a check can read exactly what is on screen.
func tags() -> Array:
	var p: Player = g.player
	var out := []
	var red := RED if _blink() else Color(0.6, 0.14, 0.1)
	# --- the job
	var inv: float = clampf(float(g.involved), 0.0, 1.0)
	out.append(["[STRUCTURE: %d%% LOST]" % int(inv * 100.0), red if inv > 0.72 else (AMBER if inv > 0.45 else DIM)])
	out.append(["[FIRE: %s]" % str(g.fire_word()).to_upper(), DIM])
	var total: int = g.victims.size()
	if total > 0:
		out.append(["[RESCUED: %d/%d]" % [g.saved, total], GREEN if g.saved >= total else INK])
	for w: Wreck in g.wrecks:
		if w.live(): out.append(["[BATTERY: %d%% HOT]" % int(ceil(w.store * 100.0)), red if w.store > 0.5 else AMBER])
	# --- the ladders
	if p.ladder != null and is_instance_valid(p.ladder):
		out.append(["[%s: %.1f M UP]" % ["AERIAL" if p.ladder.aerial else "LADDER", maxf(p.global_position.y - p.ladder.mount.y, 0.0)], AMBER])
	elif g.aerial != null and g.aerial.busy: out.append(["[AERIAL: MOVING]", AMBER if _blink() else DIM])
	elif g.aerial != null and g.aerial.footed: out.append(["[AERIAL: ON WINDOW]", GREEN])
	if g.ladder != null and is_instance_valid(g.ladder) and (p.ladder == null or p.ladder.aerial):
		out.append(["[LADDER: %s]" % ("FOOTED" if g.ladder.footed else "COMING"), GREEN if g.ladder.footed else DIM])
	# --- the line
	if p.hose:
		var hv: float = p.hose.length / maxf(p.hose.max_len, 1.0)
		out.append(["[HOSE: %d/%d M]" % [int(round(p.hose.length)), int(p.hose.max_len)], red if hv > 0.965 else (AMBER if hv > 0.85 else INK)])
	if g.hydrant_on:
		out.append(["[WATER: HYDRANT]", CYAN])
	else:
		var wv: float = g.water_left / maxf(float(g.tank_size), 1.0)
		out.append(["[TANK: %d L]" % int(g.water_left), red if wv < 0.1 else (AMBER if wv < 0.25 else INK)])
	if g.foam_cap > 0.0:
		if g.foam_on: out.append(["[FOAM: ON  %d L]" % int(g.foam_left), Color(0.96, 0.98, 0.92) if g.foam_left > g.foam_cap * 0.2 else AMBER])
		else: out.append(["[FOAM: OFF]", DIM])
	if g.monitor != null and "on" in g.monitor:
		out.append(["[DECK GUN: %s]" % ("ON" if g.monitor.on else "OFF"), CYAN if g.monitor.on else DIM])
	if p.nozzle_owner >= 0:
		var flowing: bool = p.lpm > 1.0
		out.append(["[PATTERN: %02d/64]" % Stream.click(p.pattern_t), INK])
		out.append(["[PSI: %s]  [GPM: %s]" % [("%d" % int(round(p.bar * 14.5038))) if flowing else "---", ("%d" % int(round(p.lpm / 3.78541))) if flowing else "---"], CYAN if flowing else DIM])
	else:
		out.append(["[PSI: ----]  [LINE: DOWN]", DIM])
	# --- the crew, for a department whose sets report in
	if float(g.kit.telemetry) > 0.0:
		var names := {"with": "ON YOU", "search": "SEARCHING", "fetch": "TO CASUALTY", "out": "CARRYING OUT", "back": "RETURNING", "vent": "VENTING", "rest": "RESTING", "ladder": "LADDER"}
		var k := 2
		for c: Crew in [g.crew, g.crew2]:
			if c == null: continue
			out.append(["[E4-%02d: %s]" % [k, names.get(c.job, str(c.job).to_upper())], CYAN if c.job in ["out", "fetch"] else (AMBER if c.job == "rest" else DIM)])
			k += 1
	# --- you
	if float(g.kit.meter) > 0.0:
		var lel: int = int(clampf(float(p.here.g) / 0.16, 0.0, 9.99) * 100.0)
		out.append(["[GAS: %d%% LEL]" % lel, red if lel >= 100 else (AMBER if lel >= 50 else DIM)])
	if p.resting: out.append(["[REHAB: COOLING]", CYAN])
	out.append(["[BODY: %d%%]" % int(p.hp * 100.0), red if p.hp <= 0.25 else (AMBER if p.hp <= 0.5 else INK)])
	out.append(["[TEMP: %d C]" % int(p.here.t), red if p.heat > 0.8 else (AMBER if p.heat > 0.45 else INK)])
	var mins: float = p.air_l / maxf(p.work, 18.0)
	var low: bool = p.air < 0.25
	out.append(["[AIR: %d BAR  %s]" % [int(round(_air * 300.0)), ("%d MIN" % int(mins)) if mins < 199.0 else "OK"], red if low else (AMBER if p.air < 0.5 else INK)])
	return out


func _draw() -> void:
	if g == null or g.player == null: return
	var box := get_viewport_rect().size
	var w := box.x
	var h := box.y
	var sz := 26 if big else 20
	var m := 30.0
	# --- the frame a viewfinder draws in its corners
	var k := 34.0
	var fc := Color(1, 1, 1, 0.34)
	for c: Vector2 in [Vector2(m, m), Vector2(w - m, m), Vector2(m, h - m), Vector2(w - m, h - m)]:
		var sx := 1.0 if c.x < w * 0.5 else -1.0
		var sy := 1.0 if c.y < h * 0.5 else -1.0
		draw_line(c, c + Vector2(k * sx, 0), fc, 2.0)
		draw_line(c, c + Vector2(0, k * sy), fc, 2.0)

	# --- top left: recording, and whose camera this is
	var x0 := m + 16.0
	var y0 := m + 12.0 + sz
	if _blink(0.9, 0.6): draw_circle(Vector2(x0 + sz * 0.36, y0 - sz * 0.34), sz * 0.3, RED)
	_text(Vector2(x0 + sz * 1.0, y0), "REC", sz, INK)
	_text(Vector2(x0 + sz * 3.4, y0), "HELMET CAM  E4-01", sz - 3, DIM)
	_text(Vector2(x0, y0 + sz * 1.25), str(g.goal_word()).to_upper(), sz - 3, Color(0.9, 0.94, 0.3))

	# --- top right: the clock, or the thing that matters more than the clock
	var t := int(g.clock)
	var xr := w - m - 16.0
	if g.collapse > 0.0:
		var on := _blink(2.2, 0.5)
		_text(Vector2(0, y0), "[EVACUATE  0:%02d]" % int(ceil(g.collapse)), sz + 8, RED if on else Color(1.0, 0.75, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, xr)
		_text(Vector2(0, y0 + sz * 1.4), "STRUCTURE FAILING", sz - 2, RED if on else Color(0.6, 0.2, 0.15), HORIZONTAL_ALIGNMENT_RIGHT, xr)
	elif g.limit > 0.0:
		var left := int(maxf(0.0, g.limit - g.clock))
		var late := left < 60
		_text(Vector2(0, y0), "[CLOCK  %d:%02d]" % [left / 60, left % 60], sz + 4, (RED if _blink() else AMBER) if late else INK, HORIZONTAL_ALIGNMENT_RIGHT, xr)
		_text(Vector2(0, y0 + sz * 1.25), "T+%02d:%02d" % [t / 60, t % 60], sz - 3, DIM, HORIZONTAL_ALIGNMENT_RIGHT, xr)
	else:
		_text(Vector2(0, y0), "T+%02d:%02d" % [t / 60, t % 60], sz, INK, HORIZONTAL_ALIGNMENT_RIGHT, xr)

	# --- the tags, stacked up from the lower corner
	var rows := tags()
	var lh := sz * 1.32
	var y := h - m - 14.0
	var wide := 0.0
	for r: Array in rows:
		if right: _text(Vector2(0, y), str(r[0]), sz, r[1], HORIZONTAL_ALIGNMENT_RIGHT, w - m - 16.0)
		else: _text(Vector2(m + 16.0, y), str(r[0]), sz, r[1])
		wide = maxf(wide, _f.get_string_size(str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
		y -= lh
	block = Rect2((w - m - 16.0 - wide) if right else (m + 16.0), y + lh - sz, wide, h - m - 14.0 - (y + lh - sz))
