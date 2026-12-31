class_name Jet
extends RefCounted
## One tick of water in the air, from any nozzle: the hand line, or the gun
## on the engine. The stream is thrown as a handful of parcels that fall and
## slow as water does, boil away in hot gas on the way, and wet whatever they
## finally hit. Both nozzles use this, so a litre from either does the same
## work on the fire.


## Throws `lpm` litres a minute from `from` along `aim` for `secs` seconds.
## `reach` scales how wide a patch each parcel wets: a master stream lands as
## a torrent, not a splash. `rich` is how much more a litre does as foam.
## Returns where the middle of it landed, or Vector3.INF if it hit nothing.
static func throw(g: Node, space: PhysicsDirectSpaceState3D, from: Vector3, aim: Vector3, lpm: float, bar: float,
		pattern: float, secs: float, exclude: Array, foam := false, reach := 1.0, rich := 1.0) -> Vector3:
	var z := aim.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).normalized()
	var y := x.cross(z)
	var n := 1 + int(pattern * 5.0) + (3 if reach > 1.2 else 0)
	var tn := tan(Stream.half(pattern)) * (1.0 if reach <= 1.2 else 1.6)
	var sp := Stream.speed(pattern, bar)
	var dr := Stream.drag(pattern) / (1.0 if reach <= 1.2 else 2.2)   # a thick stream holds together far longer
	var turn := randf() * TAU
	var landed := Vector3.INF
	var steps := 24 if reach <= 1.2 else 52
	var house: House = g.house
	for k in n:
		var a := turn + TAU * k / n
		var r := tn * sqrt((k + randf()) / n)
		var v := (z + (x * cos(a) + y * sin(a)) * r).normalized() * sp
		var q := from
		var kg := lpm / 60.0 / n    # kilograms a second in this parcel
		var through := false   # it has found a hole in the roof and gone in
		var over := from       # just inside that hole
		for i in steps:
			var st := clampf(0.9 / maxf(v.length(), 0.1), 0.02, 0.09)
			var nx := q + v * st
			v.y -= 9.8 * st
			v /= 1.0 + dr * v.length() * st
			# The roof covering has no body of its own; the house knows where it is.
			if not through and nx.y < house.roof_y(nx) and q.y >= house.roof_y(q):
				if house.roof_state(nx) == 2:
					through = true
					over = nx + Vector3(v.x, 0, v.z).normalized() * 0.8
				else:
					# A sound roof sheds it. The covering gets wet, the rooms do not.
					if k == 0 or landed == Vector3.INF: landed = nx
					g.sim.deposit(nx + Vector3(0, 0.35, 0), secs, clampf(nx.y - house.fh * house.floors + 0.45, 0.5, 1.1), kg * 0.5 * rich, 0.0, 0.0, 0.0, foam)
					break
			elif through and q.y > house.fh * house.floors and (house.roof_y(nx) == -INF or nx.y >= house.roof_y(nx)):
				# the same rule path() draws: it strikes what is left of the roof from
				# underneath and comes down as rain just inside the hole it came by
				if house.roof_y(nx) != -INF and house.roof_state(nx) == 2: through = false
				else:
					q = _inside(house, over, q.y)
					v = Vector3(v.x * 0.03, -2.5, v.z * 0.03)
					continue
			var rq := PhysicsRayQueryParameters3D.create(q, nx, 1 | 4)
			rq.exclude = exclude
			var hit := space.intersect_ray(rq)
			if hit and through and hit.normal.y > 0.7 and house.roof_state(hit.position) == 2 and hit.position.y > house.fh * house.floors - 0.2:
				# through the hole in the ceiling and on into the room below
				q = hit.position - Vector3(0, 0.3, 0)
				continue
			if hit:
				var o = hit.collider.get_meta("owner_node") if hit.collider.has_meta("owner_node") else null
				if reach > 1.2 and o is HouseWindow and not o.broken:
					o.shatter()     # two tonnes of water a minute does not stop for glass
					q = nx
					continue
				if k == 0 or landed == Vector3.INF: landed = hit.position
				var there: Dictionary = g.sim.sample(hit.position + hit.normal * 0.1)
				g.fx.sizzle(hit.position + hit.normal * 0.1, clampf((maxf(there.t, there.ts) - 110.0) / 260.0, 0.0, 1.0) * clampf(kg * n / 7.9, 0.0, 1.2))
				# half of what lands runs off; the splash throws up droplets of its own
				g.sim.deposit(hit.position + hit.normal * 0.08, secs, lerpf(0.85, 1.5, pattern) * reach, kg * 0.93 * rich, lerpf(2.2, 1.0, pattern) * kg * n / 7.9, 0.0, 0.0, foam)
				break
			q = nx
			var gas: Dictionary = g.sim.sample(q)
			var out: float = minf(kg, kg * Stream.boil(pattern, bar, gas.t) * st * 2.0)
			if gas.t > 70.0 and i % 2 == 0:
				var wide: float = clampf(q.distance_to(from) * tn * 0.8 + 0.3, 0.45, 2.4)
				var cap_kj: float = 353.0 / (gas.t + 273.0) * 1.1 * 1.675 * wide * wide * wide # heat held per degree
				var rate: float = minf(out * Stream.LATENT / (cap_kj * maxf(gas.t - 60.0, 20.0)), 12.0)
				g.sim.deposit(q, secs, wide, 0.0, rate)
				kg -= rate * cap_kj * (gas.t - 60.0) / Stream.LATENT
			if q.y < -3.0 or kg < 0.01: break
	return landed


## A point in the roof space over `over`, no higher than `y`, and inside the walls.
static func _inside(house: House, over: Vector3, y: float) -> Vector3:
	var cx := clampf(over.x, house.origin.x + 0.4, house.origin.x + house.size.x - 0.4)
	var cz := clampf(over.z, house.origin.z + 0.4, house.origin.z + house.size.y - 0.4)
	return Vector3(cx, minf(y, house.roof_y(Vector3(cx, 0, cz)) - 0.1), cz)


## Set by path(): whether the last stream traced found a hole in the roof and went in.
static var went_in := false


## The path the middle of a stream takes, for drawing it and for laying a gun:
## points from the tip until it hits something, runs out, or `secs` is up.
static func path(space: PhysicsDirectSpaceState3D, from: Vector3, aim: Vector3, bar: float, thick: bool, exclude: Array, collide := true, house: House = null) -> PackedVector3Array:
	var pts := PackedVector3Array([from])
	var v := aim.normalized() * Stream.speed(0.0, bar)
	var dr := Stream.drag(0.0) / (2.2 if thick else 1.0)
	var q := from
	var through := false
	var over := from   # just inside the hole it went in by
	went_in = false
	for i in 60:
		var st := clampf(0.9 / maxf(v.length(), 0.1), 0.02, 0.09)
		var nx := q + v * st
		v.y -= 9.8 * st
		v /= 1.0 + dr * v.length() * st
		if collide:
			if house and not through and nx.y < house.roof_y(nx) and q.y >= house.roof_y(q):
				if house.roof_state(nx) == 2:
					through = true
					went_in = true
					over = nx + Vector3(v.x, 0, v.z).normalized() * 0.8
				else:
					pts.append(nx)
					return pts
			elif house and through and q.y > house.fh * house.floors and (house.roof_y(nx) == -INF or nx.y >= house.roof_y(nx)):
				# Inside the roof space and still travelling: it strikes the underside
				# of what roof is left, or the gable, breaks up and comes down as
				# rain on whatever is beneath. That is how a master stream through
				# a hole does its work.
				if house.roof_y(nx) != -INF and house.roof_state(nx) == 2:
					through = false   # out again through another hole
				else:
					pts.append(q)
					# It broke up on the timbers as it came in. What is left of it
					# comes down just past the hole it came through, which is
					# where the operator was told to put it.
					q = _inside(house, over, q.y)
					pts.append(q)
					v = Vector3(v.x * 0.03, -2.5, v.z * 0.03)
					continue
			var rq := PhysicsRayQueryParameters3D.create(q, nx, 1 | 4)
			rq.exclude = exclude
			var hit := space.intersect_ray(rq)
			if hit and through and hit.normal.y > 0.7 and house.roof_state(hit.position) == 2 and hit.position.y > house.fh * house.floors - 0.2:
				pts.append(hit.position)
				q = hit.position - Vector3(0, 0.3, 0)
				pts.append(q)
				went_in = true
				continue
			if hit:
				pts.append(hit.position)
				return pts
		q = nx
		pts.append(q)
		if q.y < -3.0: break
	return pts
