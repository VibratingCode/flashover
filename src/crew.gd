class_name Crew
extends Node3D
## Your partner on the line and the pump operator. Orders go out by radio; they answer and get on with it.
## The partner walks the real house, searches rooms, finds people and drags them out.

signal radio(text)

## What can be asked for on this call. The first six every crew understands;
## the rest appear when the engine carries what they need.
var menu: Array = []

const ORDERS := [
	{id = "with", label = "On me", say = "Stay on me."},
	{id = "search", label = "Search this floor", say = "Search this floor, left-hand pattern."},
	{id = "carry", label = "Take this one out", say = "Take them out to the medics."},
	{id = "vent", label = "Vent that window", say = "Take the window out."},
	{id = "up", label = "More pressure", say = "Pump, give me more pressure."},
	{id = "down", label = "Less pressure", say = "Pump, back it off."},
]

var g: Node
var fig: Figure
var agent: NavigationAgent3D
var job := "with"
var open := false            # the order menu is up
var pick := 0
var carrying: Victim = null
var _target := Vector3.ZERO
var _room := -1
var _done: Array = []
var _say := 0.0
var _t := 0.0
var _hp := 1.0
var _step := 0.0
var _stuck := 0.0
var _stuck_at := Vector3.ZERO
var _sent := Vector3(9e9, 0, 0)
var _fl: Array = []   # the flight being walked, committed to until its far end is reached
var _path: PackedVector3Array = PackedVector3Array()
var _pi := 0
var mate := false  ## the second firefighter searches the other floor
var other: Crew = null  ## so the two of them do not search the same room


func setup(game: Node, at: Vector3) -> void:
	g = game
	agent = NavigationAgent3D.new()
	agent.radius = 0.26
	agent.height = 1.5
	agent.path_desired_distance = 0.45
	agent.target_desired_distance = 0.5
	agent.path_max_distance = 1.2
	add_child(agent)
	fig = Figure.make("fire", 21)
	add_child(fig)
	global_position = at
	fig.set_pose("idle")


## The orders for this engine: the standing six, then the gun and the foam.
func build_menu() -> void:
	menu = ORDERS.duplicate()
	if g.monitor:
		menu.append({id = "gun", label = "Deck gun: where I'm looking", say = "Pump, deck gun on my mark."})
		menu.append({id = "gun_off", label = "Deck gun: shut down", say = "Shut the gun down."})
	if g.foam_cap > 0.0:
		menu.append({id = "foam", label = "Foam: on / off", say = "Pump, foam."})


func order(id: String) -> void:
	for o in menu:
		if o.id != id: continue
		if not (id in ["foam", "gun", "gun_off"]): radio.emit(o.say)
		match id:
			"gun": g.gun_order(true)
			"gun_off": g.gun_order(false)
			"foam": g.foam_order()
			"up", "down":
				g.pump_bar = clampf(g.pump_bar + (1.0 if id == "up" else -1.0), 4.0, g.pump_max)
				_say = 1.2
				radio.emit("Pump answering %d bar." % int(g.pump_bar))
			"carry":
				var v := _nearest_down()
				if v == null: radio.emit("No one down near me.")
				else:
					carrying = v
					v.pick_up(self)
					job = "out"
			"vent":
				var w := _looked_window()
				if w == null: radio.emit("Say again which window.")
				else:
					_target = w.centre()
					_room = -1
					job = "vent"
					set_meta("win", w)
			"with", "search":
				job = id
				_done.clear()
		return


func _nearest_down() -> Victim:
	var best: Victim = null
	var bd := 6.0
	for v in g.victims:
		if v.state != "down": continue
		var d: float = v.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = v
	return best


## The window the player is looking at, from inside or out.
func _looked_window() -> Object:
	var h: Vector3 = g.player.head.global_position
	var f: Vector3 = -g.player.head.global_basis.z
	var best: Object = null
	var bd := 0.75
	for w in g.house.windows:
		if w.broken: continue
		var d: Vector3 = w.centre() - h
		var l := d.length()
		if l > 11.0: continue
		var off := 1.0 - d.normalized().dot(f)
		if off < bd:
			bd = off
			best = w
	return best


func _hurt(dt: float) -> void:
	var s: Dictionary = g.sim.sample(global_position + Vector3(0, 1.1, 0))
	if s.t > 180.0 or s.burn > 0.05:
		_hp -= dt * clampf((s.t - 150.0) / 500.0, 0.0, 1.0) * 0.25
		if _hp < 0.55 and job not in ["out", "back"]:
			radio.emit("It's too hot in here. I'm backing out.")
			job = "back"
	else: _hp = minf(1.0, _hp + dt * 0.03)


func _process(dt: float) -> void:
	if g == null or g.state != "play" or g.house == null: return
	_t += dt
	_hurt(dt)
	var me := global_position
	match job:
		"with":
			# stand off to one side, never a storey below: the gap is taken flat
			var gap: Vector3 = g.player.global_position - me
			var flat := Vector3(gap.x, 0.0, gap.z)
			var back: float = 1.4 if gap.length() < 7.0 else 0.6
			_target = g.player.global_position - (flat.normalized() * back if flat.length() > 0.3 else Vector3.ZERO)
		"search":
			# anyone in the room being searched is walked to, then carried out
			var mark: Victim = null
			for v in g.victims:
				if v.state != "down": continue
				if v.global_position.distance_to(me) < 1.3:
					carrying = v
					v.pick_up(self)
					job = "out"
					radio.emit("I've got %s in the %s. Taking them out." % [v.label, v.room])
					mark = null
					break
				if _room >= 0 and v.room == g.house.rooms[_room].name and absf(v.global_position.y - me.y) < 1.6: mark = v
			if carrying == null:
				if mark: _target = mark.global_position
				elif _room < 0 or me.distance_to(_target) < 1.0 or _t > 20.0: _next_room()
		"vent":
			if me.distance_to(_target) < 1.9:
				var w = get_meta("win", null)
				if w and not w.broken:
					w.shatter()
					radio.emit("Window's out.")
				job = "with"
		"out", "back":
			_target = g.street.triage_pos if job == "out" else g.street.pump_pos + Vector3(0, -1.05, 1.2)
			if me.distance_to(_target) < 2.2:
				if carrying:
					carrying.put_down(g.world, g.street.triage_pos + Vector3(randf_range(-1.2, 1.2), 0.05, randf_range(-0.5, 0.5)), randf() * TAU, true)
					g.on_rescued(carrying)
					carrying = null
					radio.emit("They're with the medics. Coming back to you.")
				job = "with" if _hp > 0.7 else "rest"
		"rest":
			_target = g.street.pump_pos + Vector3(0, -1.05, 1.2)
			if _hp > 0.92:
				job = "with"
				radio.emit("Caught my breath. Back on you.")
	_walk(dt)
	if carrying: carrying.hang(global_position, rotation.y, 1.5)


## Follows the baked path through the building, opening doors on the way.
## Which storey a height is on, counting the cellar as -1.
func _storey(y: float) -> int:
	var h: House = g.house
	return int(floor((y - h.origin.y + 0.35) / h.fh))


## The flight I need next to get from my storey to the target's: [near end, far end].
## A baked link is not reliable enough to carry a firefighter up two flights, so the
## route between storeys is walked explicitly, one flight at a time.
func _flight() -> Array:
	var h: House = g.house
	if h.flights.is_empty(): return []
	var me := _storey(global_position.y)
	var want := _storey(_target.y)
	if me == want: return []
	var i := (me if want > me else me - 1) + h.below
	if i < 0 or i >= h.flights.size(): return []
	var fl: Array = h.flights[i]
	return [fl[0], fl[1]] if want > me else [fl[1], fl[0]]


func _walk(dt: float) -> void:
	var goal := _target
	if not _fl.is_empty(): # once on a flight, finish it: half way up is nowhere
		var up: Vector3 = _fl[1] - global_position
		if up.length() < 0.5:
			global_position = _fl[1]
			_fl = []
		else:
			global_position += up.normalized() * (1.5 if carrying == null else 1.1) * dt
			rotation.y = lerp_angle(rotation.y, atan2(up.x, up.z), minf(1.0, dt * 6.0))
			if fig.mode != "walk": fig.set_pose("walk")
			_stuck = 0.0
			_stuck_at = global_position
			return
	var fl := _flight()
	if not fl.is_empty():
		if global_position.distance_to(fl[0]) < 1.1:
			_fl = fl
			return
		goal = fl[0]
	# The route is asked for directly rather than through the agent: an agent snaps its
	# target to the nearest patch of mesh, which in a house is often the floor below.
	if goal.distance_to(_sent) > 0.6: # asking for a new route every frame never lets one finish
		_sent = goal
		_path = NavigationServer3D.map_get_path(agent.get_navigation_map(), global_position, goal, true, 1 << (_storey(global_position.y) + g.house.below))
		_pi = 0
	var far := global_position.distance_to(goal)
	if far < 0.6:
		if fig.mode != "idle": fig.set_pose("idle" if carrying == null else "pump")
		return
	while _pi < _path.size() and Vector2(_path[_pi].x - global_position.x, _path[_pi].z - global_position.z).length() < 0.5 and absf(_path[_pi].y - global_position.y) < 1.2:
		_pi += 1
	var next: Vector3 = _path[_pi] if _pi < _path.size() else goal
	# the baked mesh covers the building; on open ground there is nothing to path around
	var to := next - global_position
	to.y = 0.0
	if to.length() < 0.25:
		to = goal - global_position
		to.y = 0.0
		if to.length() < 0.05: return
		var space0 := get_world_3d().direct_space_state
		var d0 := to.normalized()
		for side in [0.0, 0.6, -0.6, 1.3, -1.3, 2.2, -2.2]:
			var t2 := d0.rotated(Vector3.UP, side)
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 0.9, 0) + t2 * 0.9, 1)
			if space0.intersect_ray(q).is_empty():
				to = t2
				break
	var dir := to.normalized()
	var sp: float = (1.55 if job != "with" else clampf(far - 0.5, 0.0, 1.6) * 1.9) * (0.75 if carrying else 1.0)
	sp = maxf(sp, 0.5) if not fl.is_empty() else sp
	_door_ahead(dir)
	var step := dir * sp * dt
	global_position += step
	# stay on the floor, looking only just below the feet so an upper storey can never catch it
	var space := get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.45, 0), global_position - Vector3(0, 0.6, 0), 1)
	var r := space.intersect_ray(down)
	if r: global_position.y = lerpf(global_position.y, r.position.y, minf(1.0, dt * 12.0))
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 6.0))
	if fig.mode != "walk": fig.set_pose("walk")
	_step += sp * dt
	if _step > 0.8:
		_step = 0.0
		g.sfx.play_at("step", global_position, -16.0)
	# nothing gained in a while: try somewhere else
	if global_position.distance_to(_stuck_at) > 0.9:
		_stuck_at = global_position
		_stuck = 0.0
	else:
		_stuck += dt
		if _stuck > 4.0:
			_stuck = 0.0
			if job == "search": _next_room()
			elif job != "with": job = "with"


## Opens a shut door right in front, the way a crew member would.
func _door_ahead(dir: Vector3) -> void:
	for d in g.house.doors:
		if d.open > 0.4 or d.locked: continue
		var to: Vector3 = d.centre() - global_position
		if to.length() > 1.5 or to.normalized().dot(dir) < 0.3: continue
		d.set_open(1.0, global_position)
		if randf() < 0.2: radio.emit("Opening up.")
		return


## Next unsearched room on the floor you are on.
func _next_room() -> void:
	_t = 0.0
	var best := -1
	var bd := 1e9
	for i in g.house.rooms.size():
		if i in _done: continue
		if other != null and other.job == "search" and other._room == i: continue
		var r: Dictionary = g.house.rooms[i]
		var p: Vector3 = g.house.room_point(r.name, 0.5, 0.5, 0.1)
		if absf(p.y - global_position.y) > 1.6: continue
		var d: float = p.distance_to(global_position)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		radio.emit("This floor is searched. Nothing else up here." if global_position.y > 1.5 else "Ground floor is searched.")
		job = "with"
		_done.clear()
		return
	_done.append(best)
	_room = best
	_target = g.house.room_point(g.house.rooms[best].name, 0.5, 0.5, 0.1)
	radio.emit("Searching the %s." % g.house.rooms[best].name)
