class_name Crew
extends CharacterBody3D
## Your partner on the line and the pump operator. Orders go out by radio; they answer and get on with it.
## The partner walks the real house, searches rooms, finds people and drags them out.
##
## They are on foot in the same building you are, by the same rules (Walker):
## a body that walls, furniture and shut doors stop. A door that is shut they
## open; a door that is locked they have to force, as you do, and it takes
## them as many blows as it would take you.

## For the check that proves the rules are being kept: with this set they
## move the way they used to, as a point that nothing stops.
static var ghost := false

signal radio(text)

## What can be asked for on this call. The first six every crew understands;
## the rest appear when the engine carries what they need.
var menu: Array = []

## Every order has its own key, and the key never changes: the ones the
## engine cannot carry out yet are simply not on the card. The keys are the
## ones round W A S D, so the hand that walks you never has to move: the top
## row is the crew, Q and R are the pump (down and up, as they are on the
## nozzle), and the rest is what the engine carries. at is where the key sits
## on the card, laid out as it is on the keyboard.
const ORDERS := [
	{id = "with", label = "On me", short = "On me", say = "Stay on me.", key = KEY_1, cap = "1", pad = JOY_BUTTON_DPAD_UP, pcap = "up", at = Vector2i(0, 0)},
	{id = "search", label = "Search this floor", short = "Search floor", say = "Search this floor, left-hand pattern.", key = KEY_2, cap = "2", pad = JOY_BUTTON_DPAD_RIGHT, pcap = "right", at = Vector2i(1, 0)},
	{id = "carry", label = "Take this one out", short = "Take them out", say = "Take them out to the medics.", key = KEY_3, cap = "3", pad = JOY_BUTTON_DPAD_DOWN, pcap = "down", at = Vector2i(2, 0)},
	{id = "vent", label = "Vent that window", short = "Vent window", say = "Take the window out.", key = KEY_4, cap = "4", pad = JOY_BUTTON_DPAD_LEFT, pcap = "left", at = Vector2i(3, 0)},
	{id = "down", label = "Less pressure", short = "Pressure down", say = "Pump, back it off.", key = KEY_Q, cap = "Q", pad = JOY_BUTTON_X, pcap = "X", at = Vector2i(0, 1)},
	{id = "up", label = "More pressure", short = "Pressure up", say = "Pump, give me more pressure.", key = KEY_R, cap = "R", pad = JOY_BUTTON_B, pcap = "B", at = Vector2i(2, 1)},
]
const GUN_ON := {id = "gun", label = "Deck gun: where I'm looking", short = "Gun: my mark", say = "Pump, deck gun on my mark.", key = KEY_E, cap = "E", pad = JOY_BUTTON_Y, pcap = "Y", at = Vector2i(1, 1)}
const GUN_OFF := {id = "gun_off", label = "Deck gun: shut down", short = "Gun: shut down", say = "Shut the gun down.", key = KEY_X, cap = "X", pad = JOY_BUTTON_LEFT_SHOULDER, pcap = "LB", at = Vector2i(1, 2)}
const LADDER := {id = "ladder", label = "Ladder: that window", short = "Ladder: window", say = "Ladder to that window.", key = KEY_V, cap = "V", pad = JOY_BUTTON_RIGHT_SHOULDER, pcap = "RB", at = Vector2i(3, 2)}
const FOAM := {id = "foam", label = "Foam: on / off", short = "Foam on / off", say = "Pump, foam.", key = KEY_F, cap = "F", pad = JOY_BUTTON_A, pcap = "A", at = Vector2i(3, 1)}

var g: Node
var fig: Figure
var agent: NavigationAgent3D
var job := "with"
var open := false            # the order menu is up
var pick := 0
var carrying: Victim = null
var _after := ""           # an order given while carrying somebody out, kept for when they are down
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
var _leg := 0         # on a flight: 0 walking to the foot of it, 1 on the treads
var _leg_t := 0.0
var _told := {}            # the ones I have already said I cannot reach
var _beside_of: Victim = null
var _beside_at := Vector3.INF
var _beside_ms := 0
var _lad: Ladder = null    # the ladder I am fetching, carrying or footing
var _lad_old: Ladder = null
var _lad_from := Vector3.ZERO
var _lad_leg := 0
var _lad_t := 0.0
var _hug := Vector3.ZERO   # the way along whatever I have walked into
var _hug_t := 0.0
var _hug_side := 1.0
var _want: Victim = null   # the one I have been told to fetch
var _look := 0.0      # until the next look down the route for a corner that can be cut
var _asked := 0.0
var _force := 0.0     # time since the last blow at a locked door
var _forcing := false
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
	collision_layer = 1 << 5          # nobody is stopped by a crew member standing in a doorway
	collision_mask = 1                # and they are stopped by exactly what stops you
	floor_max_angle = deg_to_rad(Walker.SLOPE)
	floor_snap_length = Walker.SNAP
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = Walker.RADIUS
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	global_position = at
	fig.set_pose("idle")


## The orders for this engine: the standing six, then the gun and the foam.
func build_menu() -> void:
	menu = ORDERS.duplicate()
	if g.monitor:
		menu.append(GUN_ON)
		menu.append(GUN_OFF)
	if g.foam_cap > 0.0: menu.append(FOAM)
	if g.kit.ladder > 0.5: menu.append(LADDER)


func order(id: String) -> void:
	for o in menu:
		if o.id != id: continue
		# Somebody over the shoulder comes first, whatever is said: they go out to
		# the medics, and the order is picked up again once they are down.
		if carrying != null and id in ["with", "search", "carry", "vent"]:
			if id in ["with", "search"]: _after = id
			radio.emit("I've got %s over my shoulder. Out to the medics first%s." % [carrying.label, ", then I'll search" if id == "search" else ""])
			return
		if not (id in ["foam", "gun", "gun_off", "ladder"]): radio.emit(o.say)
		match id:
			"ladder": g.ladder_order()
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
					_want = v          # they have to walk to them and get hold of them, like anybody
					job = "fetch"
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


## How near you have to be to get hold of somebody: an arm's length and a lean, as it is for you.
const REACH := 1.7

## Nothing solid between me and them: nobody is lifted through a wall or a shut door.
## Taken from head height, so what is piled on the floor between us does not count.
func _sees(v: Victim) -> bool:
	return Crew.can_reach(g, self, global_position + Vector3(0, 1.45, 0), v)


## The rule for getting hold of somebody, the same for you and for the crew:
## in the same room, what is piled between you does not matter, you lean over
## it. From another room there has to be a clear way through: an open doorway,
## not a wall and not a shut door.
static func can_reach(game: Node, who: CollisionObject3D, eye: Vector3, v: Victim) -> bool:
	var ra: int = game.house.room_at(Vector3(eye.x, who.global_position.y + 0.3, eye.z))
	if ra >= 0 and ra == game.house.room_at(v.global_position + Vector3(0, 0.3, 0)): return true
	var to: Vector3 = v.chest() + Vector3(0, 0.2, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, to, 1)
	q.exclude = [who.get_rid()]
	var r := who.get_world_3d().direct_space_state.intersect_ray(q)
	# the bed or the sofa they are lying on is not something in the way
	return r.is_empty() or (r.position as Vector3).distance_to(to) < 0.55


## Where to stand to get hold of them: the nearest place to them, in their
## room, that the route really reaches. Somebody lying behind a bed or under a
## pile is not on any route, and the nearest end of one may be outside the wall.
## INF when there is nowhere within reach.
func _beside(v: Victim) -> Vector3:
	var now := Time.get_ticks_msec()
	if _beside_of == v and now - _beside_ms < 2500: return _beside_at
	_beside_of = v
	_beside_ms = now
	_beside_at = Vector3.INF
	var lay: int = 1 << (_storey(global_position.y) + int(g.house.below))
	var vp := v.global_position
	var ri: int = g.house.room_at(vp + Vector3(0, 0.3, 0))
	var bd := REACH - 0.25
	var tries: Array = [Vector2.ZERO]
	for r: float in [0.6, 1.2]:
		for k in 8: tries.append(Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * r)
	for off: Vector2 in tries:
		var p := vp + Vector3(off.x, 0.0, off.y)
		var path := NavigationServer3D.map_get_path(agent.get_navigation_map(), global_position, p, true, lay)
		if path.is_empty(): continue
		var end: Vector3 = path[path.size() - 1]
		if ri >= 0 and g.house.room_at(end + Vector3(0, 0.3, 0)) != ri: continue
		var d := Vector2(end.x - vp.x, end.z - vp.z).length()
		if d < bd:
			bd = d
			_beside_at = end
			if d < 0.5: break
	return _beside_at


## Somewhere in this room I can actually walk to, or INF when there is no way in.
## The middle of a hoarded room is often under a pile; the route there would
## end against the outside of the wall, and nobody searches a room from there.
func _way_into(i: int) -> Vector3:
	var name: String = g.house.rooms[i].name
	var lay: int = 1 << (_storey(global_position.y) + int(g.house.below))
	for uv: Vector2 in [Vector2(0.5, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5), Vector2(0.5, 0.3), Vector2(0.5, 0.7), Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
		var p: Vector3 = g.house.room_point(name, uv.x, uv.y, 0.1)
		var path := NavigationServer3D.map_get_path(agent.get_navigation_map(), global_position, p, true, lay)
		if path.is_empty(): continue
		var end: Vector3 = path[path.size() - 1]
		if Vector2(end.x - p.x, end.z - p.z).length() < 0.45: return p
	return Vector3.INF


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


func _physics_process(dt: float) -> void:
	if g == null or g.state != "play" or g.house == null: return
	_t += dt
	_hurt(dt)
	var me := global_position
	# Nothing takes a firefighter off a carry: whatever set the job, somebody
	# over the shoulder is taken out to the medics before anything else.
	if carrying != null:
		if not is_instance_valid(carrying) or carrying.state != "carried" or carrying.get_parent() != self: carrying = null
		elif job not in ["out", "back"]: job = "out"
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
				if v.global_position.distance_to(me) < REACH and _sees(v):
					carrying = v
					v.pick_up(self)
					job = "out"
					radio.emit("I've got %s in the %s. Taking them out." % [v.label, v.room])
					mark = null
					break
				if _room >= 0 and v.room == g.house.rooms[_room].name and absf(v.global_position.y - me.y) < 1.6: mark = v
			if carrying == null:
				if mark:
					var at := _beside(mark)
					if at == Vector3.INF:
						if not _told.has(mark):
							_told[mark] = true
							radio.emit("There's somebody in the %s and I can't get to them. I need you in here." % mark.room)
						_next_room()
					else: _target = at
				elif _room < 0 or me.distance_to(_target) < 1.0 or _t > 20.0: _next_room()
		"fetch":
			if _want == null or not is_instance_valid(_want) or _want.state != "down": job = "with"
			else:
				var at := _beside(_want)
				_target = at if at != Vector3.INF else _want.global_position
				if me.distance_to(_want.global_position) < REACH and _sees(_want):
					carrying = _want
					_want.pick_up(self)
					_want = null
					job = "out"
		"vent":
			if me.distance_to(_target) < 1.9:
				var w = get_meta("win", null)
				if w and not w.broken:
					w.shatter()
					radio.emit("Window's out.")
				job = "with"
		"out", "back":
			_target = g.street.triage_pos if job == "out" else _rest_spot()
			if me.distance_to(_target) < 2.2:
				if carrying:
					carrying.put_down(g.world, g.street.triage_pos + Vector3(randf_range(-1.2, 1.2), 0.05, randf_range(-0.5, 0.5)), randf() * TAU, true)
					g.on_rescued(carrying)
					carrying = null
					radio.emit("They're with the medics. %s" % ("Going back in to search." if _after == "search" and _hp > 0.7 else "Coming back to you."))
				job = "with" if _hp > 0.7 else "rest"
				if _after == "search" and job == "with":
					job = "search"
					_done.clear()
					_room = -1
				_after = ""
		"ladder":
			# fetch it (off the engine, or from where it stands now), carry it round, foot it while it goes up
			if _lad == null or not is_instance_valid(_lad):
				job = "with"
			elif _lad_leg == 0:
				_target = _lad_from
				_lad_t += dt
				if Vector2(me.x - _target.x, me.z - _target.z).length() < 1.5 or _lad_t > 40.0:
					if _lad_old != null and is_instance_valid(_lad_old): _lad_old.strike()
					_lad_old = null
					_lad.shoulder(self)
					_lad_leg = 1
					_lad_t = 0.0
					g.sfx.play_at("gear", me + Vector3.UP, -8.0)
			else:
				_target = _lad.side_spot()
				_lad_t += dt
				if _lad.footed:
					job = "with"
					_lad = null
				elif _lad._phase == "carry" and _lad_t > 60.0:
					radio.emit("I can't get the ladder round to that window. Pick another.")
					_lad.strike()
					g.ladder = null
					_lad = null
					job = "with"
		"rest":
			_target = _rest_spot()
			if _hp > 0.92:
				job = "with"
				radio.emit("Caught my breath. Back on you.")
	_walk(dt)
	if carrying: carrying.hang(global_position, rotation.y, 1.5)


## Take the ground ladder to where it is wanted. `old` is the one standing somewhere else, if any.
func take_ladder(l: Ladder, old: Ladder) -> void:
	if _lad != null and is_instance_valid(_lad) and _lad != old: _lad.strike()
	_lad = l
	_lad_old = old
	_lad_from = old.side_spot() if old != null and is_instance_valid(old) else g.street.tool_pos * Vector3(1, 0, 1) + Vector3(0, 0, -0.9)
	_lad_leg = 0
	_lad_t = 0.0
	_room = -1
	job = "ladder"


## Where I stand at the engine: beside the pump panel, on the side the house is, each of us in our own place.
func _rest_spot() -> Vector3:
	var second: bool = other != null and get_instance_id() > other.get_instance_id()
	return g.street.pump_pos + Vector3(1.5 if second else 0.75, -1.05, -1.0)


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
		# first to the foot of it, then up the treads: on their feet the whole way, a tread at a time
		var to_end: Vector3 = _fl[_leg] - global_position
		var flat := Vector3(to_end.x, 0.0, to_end.z)
		var pace := 1.5 if carrying == null else 1.1
		_leg_t += dt
		if _leg == 0:
			if flat.length() < 0.12 or _leg_t > 2.5:
				_leg = 1
				_leg_t = 0.0
			else: _go(flat.normalized(), pace, dt)
		elif flat.length() < 0.25 and absf(to_end.y) < 0.5: _fl = []
		elif _leg_t > 14.0: _fl = []                         # not getting up it: think again
		else: _go(flat.normalized(), pace, dt)
		if flat.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), minf(1.0, dt * 6.0))
		if fig.mode != "walk": fig.set_pose("walk")
		_stuck = 0.0
		_stuck_at = global_position
		return
	var fl := _flight()
	if not fl.is_empty():
		if global_position.distance_to(fl[0]) < 1.1:
			_fl = fl
			_leg = 0
			_leg_t = 0.0
			return
		goal = fl[0]
	# The route is asked for directly rather than through the agent: an agent snaps its
	# target to the nearest patch of mesh, which in a house is often the floor below.
	if goal.distance_to(_sent) > 0.6: # asking for a new route every frame never lets one finish
		_sent = goal
		_path = NavigationServer3D.map_get_path(agent.get_navigation_map(), global_position, goal, true, 1 << (_storey(global_position.y) + g.house.below))
		_pi = 0
		_ease()
	var far := global_position.distance_to(goal)
	if far < 0.6:
		if fig.mode != "idle": fig.set_pose("idle" if carrying == null else "pump")
		return
	# A corner of the route is turned when you have reached it, or when the
	# one after it can be walked to in a straight line with a body this wide.
	# Turning early because the corner is merely close is how you walk into a door frame.
	while _pi < _path.size() and Vector2(_path[_pi].x - global_position.x, _path[_pi].z - global_position.z).length() < 0.12 and absf(_path[_pi].y - global_position.y) < 1.2:
		_pi += 1
	_look -= dt
	if _look <= 0.0 and not ghost:
		_look = 0.06
		for k in range(mini(_pi + 3, _path.size() - 1), _pi, -1):
			if _fits_to(_path[k]):
				_pi = k
				break
	var next: Vector3 = _path[_pi] if _pi < _path.size() else goal
	# the baked mesh covers the building; on open ground there is nothing to path around
	var to := next - global_position
	to.y = 0.0
	if _pi >= _path.size() and to.length() < 0.25: return          # there
	if _path.is_empty():
		# no route at all (open ground the mesh does not cover): make for it, feeling round what is in the way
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
	var sp: float = (1.55 if job != "with" else clampf(far - 0.5, 0.0, 1.6) * 1.9) * (0.75 if carrying else 1.0) * float(g.kit.crew_pace)
	sp = maxf(sp, 0.5) if not fl.is_empty() else sp
	if _door_ahead(dir, dt):
		# a locked door: stood at it, putting the bar to it
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 6.0))
		if fig.mode != "idle": fig.set_pose("idle")
		_stuck = 0.0
		return
	_go(dir, sp, dt)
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
		_asked = 0.0
	else:
		_stuck += dt
		# held up for a second: ask for the route again from where I actually am
		if _stuck - _asked > 1.0:
			_asked = _stuck
			_sent = Vector3(9e9, 0, 0)
		# wedged a hand's width from a corner that cannot quite be stood on: call it turned
		elif _stuck > 0.5 and _pi < _path.size() - 1 and Vector2(_path[_pi].x - global_position.x, _path[_pi].z - global_position.z).length() < 0.45 and _fits_to(_path[_pi + 1]):
			_pi += 1
		if _stuck > 4.0:
			_stuck = 0.0
			if carrying: _sent = Vector3(9e9, 0, 0)      # somebody over the shoulder: keep going, by another line
			elif job == "search": _next_room()
			elif job != "with": job = "with"


## The route is drawn for something a little narrower than a firefighter, so
## its corners sit closer to a door frame than shoulders can pass. Move each
## corner off whatever is beside it, by as much as it is too close.
func _ease() -> void:
	if ghost or _path.size() < 2: return
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [get_rid()]
	for d: Door in g.house.doors: skip.append(d.body.get_rid())
	var need := Walker.RADIUS + 0.1
	for i in range(1, _path.size() - 1):
		var p: Vector3 = _path[i] + Vector3(0, 0.45, 0)
		var push := Vector3.ZERO
		for k in 8:
			var dir := Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0))
			var q := PhysicsRayQueryParameters3D.create(p, p + dir * need, 1)
			q.exclude = skip
			var r := space.intersect_ray(q)
			if r: push -= dir * (need - p.distance_to(r.position))
		if push.length() > 0.001: _path[i] += push.limit_length(0.22)


## Could I walk straight to there from here: is the way clear for a body, not for a point?
func _fits_to(p: Vector3) -> bool:
	var d := Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)
	if d.length() > 5.0 or absf(p.y - global_position.y) > 0.5: return false
	return not test_move(global_transform.translated(Vector3(0, 0.06, 0)), d)


## One pace, by the rules: slide along what is in the way, stay on the floor,
## step onto what is low enough. This is the only way a crew member moves
## across a floor.
func _go(dir: Vector3, sp: float, dt: float) -> void:
	if ghost:
		global_position += dir * sp * dt
		var down := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.45, 0), global_position - Vector3(0, 0.6, 0), 1)
		var r := get_world_3d().direct_space_state.intersect_ray(down)
		if r: global_position.y = lerpf(global_position.y, r.position.y, minf(1.0, dt * 12.0))
		return
	if _hug_t > 0.0:
		_hug_t -= dt
		dir = _hug
	var before := global_position
	var want := dir * sp
	velocity = Vector3(want.x, (velocity.y - 9.8 * dt) if not is_on_floor() else -0.5, want.z)
	move_and_slide()
	if is_on_floor(): Walker.step_up(self, want, before, dt)
	# Held up by something upright (a door jamb, the corner of a bed): go along
	# it for a pace, as you would, and then make for the route again. Leaning
	# on it gets nobody anywhere.
	if _hug_t <= 0.0 and sp > 0.3:
		var made := Vector3(global_position.x - before.x, 0.0, global_position.z - before.z).dot(dir)
		if made < sp * dt * 0.4:
			for i in get_slide_collision_count():
				var n := get_slide_collision(i).get_normal()
				if absf(n.y) > 0.5: continue
				n = Vector3(n.x, 0.0, n.z).normalized()
				var along := dir - n * dir.dot(n)
				if along.length() < 0.2:
					along = Vector3(-n.z, 0.0, n.x) * _hug_side     # square on to it: try one way, then the other
					_hug_side = -_hug_side
				_hug = along.normalized()
				_hug_t = 0.3
				break


## The door right in front. A shut one is opened, the way anybody opens a
## door. A locked one stops them, and they force it: true while they are at it.
func _door_ahead(dir: Vector3, dt: float) -> bool:
	for d in g.house.doors:
		if d.open > 0.4 or d.broken: continue
		# how far my chest is from the door itself, wherever along it I am: a garage door is a wide thing
		var chest := global_position + Vector3(0, 1.0, 0)
		var gap: float = d.reach(chest)
		if gap > 1.4: continue
		var n: Vector3 = d.body.global_transform.basis.z
		var side := signf((chest - d.body.global_position).dot(n))
		if dir.dot(n) * side > -0.3: continue      # walking along it or away from it, not at it
		if not d.locked:
			d.set_open(1.0, global_position)
			if randf() < 0.2: radio.emit("Opening up.")
			return false
		if gap > 0.7: return false                 # walk up to it first
		if _force <= 0.0 and not _forcing:
			_forcing = true
			radio.emit("It's locked. Forcing it.")
		_force += dt
		if _force > 0.85:
			_force = 0.0
			if d.strike(global_position):
				_forcing = false
				radio.emit("Door's open.")
		return true
	_forcing = false
	return false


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
	var way := _way_into(best)
	if way == Vector3.INF:
		radio.emit("Can't get into the %s from here. It's blocked solid." % g.house.rooms[best].name)
		_next_room()
		return
	_room = best
	_target = way
	radio.emit("Searching the %s." % g.house.rooms[best].name)
