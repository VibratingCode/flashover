class_name House
extends Node3D
## Builds a house from a compact floor plan: geometry, collision, simulation cells, doors, windows and furniture.

const FH := 2.75 # the usual storey height, 11 cells
var fh := FH     # this house's, so a narrow terrace can have lower ceilings
var fc := 11     # and how many simulation cells that is
const T := 0.08  # wall lining thickness
const W := 0.12  # exterior skin
const LAMP := Color(1.0, 0.74, 0.46)

var sim: FireSim
var sfx: Node
var plan: Dictionary
var origin := Vector3.ZERO
var rooms: Array = []
var doors: Array[Door] = []
var windows: Array[HouseWindow] = []
var lamps: Array = [] # [position, room index, health]
var body: StaticBody3D
var batches := {}
var size := Vector2.ZERO
var floors := 1
var below := 0   # storeys under the street, dug out of the earth
var door_life := 1.0   # an old house with plank doors holds a fire back longer than a new one with hollow ones
var power_on := true
var ceil_heat := PackedFloat32Array()
var vents := 0
var flights: Array = []   # [foot, head] of each flight, for the crew's route upstairs
var _tick := 0.0
var hold_ceiling := false # no burn-through while the fire is being aged before arrival
var clutter := 0.0        # 0 is a tidy, open house; 1 is hoarded to the ceiling
## Burning liquid on this call: {room, at = [x0, z0, x1, z1], drums = [[x, z, turns, lying]], cans = [[x, z, turns]]},
## all in house metres. It is laid before the clutter so nothing is stacked in it.
var spills: Array = []
var cars: Array = []           # each: {at = [x, z], yaw = degrees, color = Color, room = "" for outdoors, hot = bool}
var car_xf: Array = []         # where each ended up, for whatever watches them burn
var site := false              # a public building: flat roof, a forecourt, strip lights


static var _plans := {}


## Every building there is a call to: the houses below, and the public
## buildings in sites.gd.
static func plans() -> Dictionary:
	if _plans.is_empty():
		_plans = _homes()
		_plans.merge(Sites.plans())
	return _plans


static func _homes() -> Dictionary:
	return {
		"two_storey": {
			size = Vector2(14, 10), floors = 2, siding = Color(0.56, 0.6, 0.6), skin = 2, trim = Color(0.86, 0.85, 0.81), roof = Color(0.2, 0.2, 0.22), door = Color(0.38, 0.08, 0.06),
			rooms = [
				["living", 0, Rect2(0, 5, 5.5, 5), Color(0.66, 0.6, 0.5), "wood"],
				["hall", 0, Rect2(5.5, 3.5, 3, 6.5), Color(0.72, 0.69, 0.62), "wood"],
				["dining", 0, Rect2(0, 0, 5.5, 5), Color(0.42, 0.49, 0.47), "wood"],
				["kitchen", 0, Rect2(5.5, 0, 4.5, 3.5), Color(0.72, 0.7, 0.64), "tile"],
				["laundry", 0, Rect2(10, 0, 4, 3.5), Color(0.66, 0.7, 0.72), "tile"],
				["garage", 0, Rect2(8.5, 3.5, 5.5, 6.5), Color(0.62, 0.61, 0.58), "concrete"],
				["main bedroom", 1, Rect2(0, 5, 5.5, 5), Color(0.5, 0.55, 0.6), "carpet"],
				["landing", 1, Rect2(5.5, 3.5, 3, 6.5), Color(0.72, 0.69, 0.62), "carpet"],
				["back bedroom", 1, Rect2(0, 0, 5.5, 5), Color(0.62, 0.55, 0.46), "carpet"],
				["bathroom", 1, Rect2(5.5, 0, 3, 3.5), Color(0.6, 0.7, 0.7), "tile"],
				["nursery", 1, Rect2(8.5, 0, 5.5, 4.5), Color(0.72, 0.62, 0.5), "carpet"],
				["kids' room", 1, Rect2(8.5, 4.5, 5.5, 5.5), Color(0.46, 0.56, 0.66), "carpet"],
			],
			# type, floor, axis, plane, centre, width, sill, height, extra
			openings = [
				["door", 0, 2, 10, 6.5, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 0, 9.0, 1.0, 0, 2.0, "exterior"],
				["arch", 0, 0, 5.5, 8.0, 2.0, 0, 2.25, ""], ["arch", 0, 2, 5, 2.75, 2.0, 0, 2.25, ""],
				["door", 0, 0, 5.5, 1.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 3.5, 6.5, 1.0, 0, 2.0, "interior"],
				["door", 0, 0, 10, 2.0, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 3.5, 12.5, 1.0, 0, 2.0, "interior"],
				["door", 0, 2, 10, 11.25, 3.5, 0, 2.25, "garage"],
				["window", 0, 2, 10, 2.75, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 0, 7.5, 1.5, 0.75, 1.25, ""],
				["window", 0, 0, 0, 2.5, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 0, 2.75, 2.0, 0.75, 1.25, ""],
				["window", 0, 2, 0, 7.0, 1.5, 1.0, 1.0, ""], ["window", 0, 0, 14, 1.5, 1.0, 1.0, 1.0, ""], ["window", 0, 0, 14, 7.0, 1.0, 1.0, 1.0, ""],
				["door", 1, 0, 5.5, 6.5, 1.0, 0, 2.0, "interior"], ["door", 1, 0, 5.5, 4.25, 1.0, 0, 2.0, "interior"],
				["door", 1, 2, 3.5, 6.5, 1.0, 0, 2.0, "interior"], ["door", 1, 0, 8.5, 3.9, 0.9, 0, 2.0, "interior"], ["door", 1, 0, 8.5, 5.0, 0.9, 0, 2.0, "interior"],
				["window", 1, 2, 10, 2.75, 2.0, 0.75, 1.25, ""], ["window", 1, 0, 0, 7.5, 1.5, 0.75, 1.25, ""],
				["window", 1, 0, 0, 2.5, 1.5, 0.75, 1.25, ""], ["window", 1, 2, 0, 2.75, 1.5, 0.75, 1.25, ""],
				["window", 1, 2, 0, 7.0, 1.0, 1.25, 0.75, ""], ["window", 1, 2, 0, 11.25, 1.5, 0.75, 1.25, ""], ["window", 1, 0, 14, 2.25, 1.0, 0.75, 1.25, ""],
				["window", 1, 0, 14, 7.25, 1.5, 0.75, 1.25, ""], ["window", 1, 2, 10, 11.25, 2.0, 0.75, 1.25, ""], ["window", 1, 2, 10, 6.5, 1.0, 0.75, 1.25, ""],
			],
			stairs = Rect2(7.5, 5.5, 1.0, 3.75),
		},
		# A storey height must be a whole number of 0.25 m cells, or the floors leak;
		# and every wall stands on a 0.5 m line, because that is where the fire's own
		# walls are. A plan drawn off that grid burns through walls you can see.
		#
		# The terrace is a real one: two rooms deep and a kitchen behind, a hall down
		# one side with the stair against the party wall, the bathroom over the front
		# door, and no windows in the sides because there are houses on them.
		"terrace": {
			size = Vector2(7, 11), floors = 3, fh = 2.25, siding = Color(0.44, 0.3, 0.26), skin = 3, trim = Color(0.9, 0.89, 0.85), roof = Color(0.22, 0.2, 0.2), door = Color(0.08, 0.2, 0.3), attached = true,
			rooms = [
				["living", 0, Rect2(0, 6.5, 4.5, 4.5), Color(0.64, 0.57, 0.47), "wood"],
				["hall", 0, Rect2(4.5, 2, 2.5, 9), Color(0.7, 0.68, 0.62), "wood"],
				["dining", 0, Rect2(0, 3, 4.5, 3.5), Color(0.44, 0.47, 0.44), "wood"],
				["kitchen", 0, Rect2(0, 0, 4.5, 3), Color(0.7, 0.7, 0.64), "tile"],
				["cloakroom", 0, Rect2(4.5, 0, 2.5, 2), Color(0.6, 0.66, 0.66), "tile"],
				["main bedroom", 1, Rect2(0, 6.5, 4.5, 4.5), Color(0.5, 0.54, 0.6), "carpet"],
				["landing", 1, Rect2(4.5, 0, 2.5, 8.5), Color(0.7, 0.68, 0.62), "carpet"],
				["back bedroom", 1, Rect2(0, 3, 4.5, 3.5), Color(0.6, 0.54, 0.46), "carpet"],
				["box room", 1, Rect2(0, 0, 4.5, 3), Color(0.62, 0.6, 0.52), "carpet"],
				["bathroom", 1, Rect2(4.5, 8.5, 2.5, 2.5), Color(0.58, 0.68, 0.68), "tile"],
				["kids' room", 2, Rect2(0, 6.5, 4.5, 4.5), Color(0.46, 0.56, 0.66), "carpet"],
				["top landing", 2, Rect2(4.5, 0, 2.5, 8.5), Color(0.7, 0.68, 0.62), "carpet"],
				["nursery", 2, Rect2(0, 3, 4.5, 3.5), Color(0.72, 0.62, 0.5), "carpet"],
				["den", 2, Rect2(0, 0, 4.5, 3), Color(0.38, 0.44, 0.4), "wood"],
				["store", 2, Rect2(4.5, 8.5, 2.5, 2.5), Color(0.6, 0.58, 0.54), "wood"],
			],
			openings = [
				["door", 0, 2, 11, 5.25, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 0, 3.7, 0.9, 0, 2.0, "exterior"],
				["door", 0, 0, 4.5, 9.5, 0.9, 0, 2.0, "interior"], ["door", 0, 0, 4.5, 5.0, 0.9, 0, 2.0, "interior"],
				["door", 0, 2, 2, 5.25, 0.9, 0, 2.0, "interior"],
				["arch", 0, 2, 6.5, 2.25, 1.8, 0, 2.0, ""], ["arch", 0, 2, 3, 1.5, 1.2, 0, 2.0, ""],
				["window", 0, 2, 11, 2.25, 1.8, 0.75, 1.2, ""], ["window", 0, 2, 0, 1.5, 1.4, 0.95, 1.0, ""],
				["window", 0, 2, 0, 5.75, 0.6, 1.4, 0.5, ""],
				["door", 1, 0, 4.5, 7.3, 0.9, 0, 2.0, "interior"], ["door", 1, 0, 4.5, 5.0, 0.9, 0, 2.0, "interior"],
				["door", 1, 0, 4.5, 1.5, 0.9, 0, 2.0, "interior"], ["door", 1, 2, 8.5, 5.25, 0.9, 0, 2.0, "interior"],
				["window", 1, 2, 11, 2.25, 1.6, 0.8, 1.1, ""], ["window", 1, 2, 11, 5.75, 0.8, 1.2, 0.7, ""],
				["window", 1, 2, 0, 2.25, 1.4, 0.9, 0.9, ""], ["window", 1, 2, 0, 5.75, 0.9, 0.9, 0.9, ""],
				["door", 2, 0, 4.5, 7.3, 0.9, 0, 2.0, "interior"], ["door", 2, 0, 4.5, 5.0, 0.9, 0, 2.0, "interior"],
				["door", 2, 0, 4.5, 1.5, 0.9, 0, 2.0, "interior"], ["door", 2, 2, 8.5, 5.25, 0.9, 0, 2.0, "interior"],
				["window", 2, 2, 11, 2.25, 1.4, 0.8, 1.0, ""], ["window", 2, 2, 11, 5.75, 0.8, 1.2, 0.7, ""],
				["window", 2, 2, 0, 2.25, 1.2, 0.9, 0.9, ""], ["window", 2, 2, 0, 5.75, 0.8, 1.0, 0.8, ""],
			],
			stairs = Rect2(6.0, 4.0, 1.0, 3.5),
		},
		# A small house with a cellar under all of it. Living room and a bedroom
		# either side of the front hall; behind them the kitchen, and a back hall
		# where the cellar stair goes down along the wall. Below: the furnace, a
		# workshop, the laundry, the coal store, and the long room the stair lands in.
		"cellar": {
			size = Vector2(12, 10), floors = 1, below = 1, fh = 2.5, siding = Color(0.58, 0.56, 0.5), skin = 1, trim = Color(0.86, 0.84, 0.78), roof = Color(0.26, 0.24, 0.22), door = Color(0.14, 0.26, 0.2),
			rooms = [
				["furnace room", -1, Rect2(0, 0, 4.5, 5), Color(0.4, 0.38, 0.36), "concrete"],
				["workshop", -1, Rect2(0, 5, 4.5, 5), Color(0.42, 0.4, 0.38), "concrete"],
				["cellar", -1, Rect2(4.5, 0, 3.5, 10), Color(0.44, 0.42, 0.4), "concrete"],
				["coal store", -1, Rect2(8, 0, 4, 5), Color(0.34, 0.33, 0.32), "concrete"],
				["laundry", -1, Rect2(8, 5, 4, 5), Color(0.5, 0.5, 0.48), "concrete"],
				["living", 0, Rect2(0, 5, 5.5, 5), Color(0.66, 0.6, 0.5), "wood"],
				["hall", 0, Rect2(5.5, 5, 2, 5), Color(0.72, 0.7, 0.64), "wood"],
				["bedroom", 0, Rect2(7.5, 5, 4.5, 5), Color(0.52, 0.56, 0.6), "carpet"],
				["kitchen", 0, Rect2(0, 0, 4.5, 5), Color(0.7, 0.7, 0.63), "tile"],
				["back hall", 0, Rect2(4.5, 0, 3.5, 5), Color(0.7, 0.68, 0.62), "wood"],
				["bathroom", 0, Rect2(8, 0, 4, 2.5), Color(0.58, 0.68, 0.68), "tile"],
				["study", 0, Rect2(8, 2.5, 4, 2.5), Color(0.4, 0.45, 0.42), "wood"],
			],
			openings = [
				["door", 0, 2, 10, 6.5, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 0, 3.7, 0.9, 0, 2.0, "exterior"],
				["door", 0, 2, 5, 6.25, 0.9, 0, 2.0, "interior"], ["door", 0, 0, 7.5, 6.5, 0.9, 0, 2.0, "interior"],
				["door", 0, 0, 4.5, 3.0, 0.9, 0, 2.0, "interior"], ["door", 0, 0, 8, 0.75, 0.9, 0, 2.0, "interior"],
				["door", 0, 2, 5, 10.5, 0.9, 0, 2.0, "interior"],
				["arch", 0, 0, 5.5, 7.5, 1.4, 0, 2.1, ""], ["arch", 0, 2, 5, 2.25, 1.6, 0, 2.1, ""],
				["window", 0, 2, 10, 2.75, 2.0, 0.8, 1.2, ""], ["window", 0, 2, 10, 9.75, 1.8, 0.8, 1.2, ""],
				["window", 0, 0, 0, 7.5, 1.4, 0.8, 1.2, ""], ["window", 0, 0, 12, 7.5, 1.2, 0.8, 1.2, ""],
				["window", 0, 2, 0, 1.6, 1.4, 0.95, 1.05, ""], ["window", 0, 0, 0, 3.2, 1.0, 0.95, 1.05, ""],
				["window", 0, 2, 0, 6.0, 1.0, 1.0, 1.0, ""], ["window", 0, 2, 0, 10.5, 0.8, 1.2, 0.7, ""],
				["window", 0, 0, 12, 3.75, 1.0, 0.8, 1.2, ""],
				["door", -1, 0, 4.5, 2.5, 0.9, 0, 2.0, "interior"], ["door", -1, 0, 4.5, 7.5, 0.9, 0, 2.0, "interior"],
				["door", -1, 0, 8, 7.5, 0.9, 0, 2.0, "interior"], ["door", -1, 2, 5, 10.0, 0.9, 0, 2.0, "interior"],
				["window", -1, 0, 0, 7.5, 0.8, 1.7, 0.4, ""],
			],
			stairs = Rect2(7.0, 1.5, 1.0, 3.5),
		},
		"bungalow": {
			size = Vector2(14, 9), floors = 1, siding = Color(0.5, 0.24, 0.17), skin = 3, trim = Color(0.84, 0.82, 0.76), roof = Color(0.24, 0.2, 0.18), door = Color(0.1, 0.22, 0.24),
			rooms = [
				["living", 0, Rect2(0, 4, 6, 5), Color(0.68, 0.61, 0.5), "wood"],
				["kitchen", 0, Rect2(0, 0, 6, 4), Color(0.7, 0.71, 0.63), "tile"],
				["hall", 0, Rect2(6, 4, 8, 1.5), Color(0.72, 0.7, 0.64), "wood"],
				["bathroom", 0, Rect2(6, 0, 2.5, 4), Color(0.58, 0.68, 0.68), "tile"],
				["back bedroom", 0, Rect2(8.5, 0, 5.5, 4), Color(0.6, 0.54, 0.46), "carpet"],
				["den", 0, Rect2(6, 5.5, 3.5, 3.5), Color(0.38, 0.44, 0.4), "wood"],
				["front bedroom", 0, Rect2(9.5, 5.5, 4.5, 3.5), Color(0.52, 0.57, 0.63), "carpet"],
			],
			openings = [
				["door", 0, 2, 9, 5.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 0, 0, 1.0, 1.0, 0, 2.0, "exterior"],
				["arch", 0, 2, 4, 2.5, 2.0, 0, 2.25, ""], ["arch", 0, 0, 6, 4.75, 1.2, 0, 2.25, ""],
				["door", 0, 2, 4, 7.25, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 4, 10.5, 1.0, 0, 2.0, "interior"],
				["door", 0, 2, 5.5, 7.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 5.5, 11.5, 1.0, 0, 2.0, "interior"],
				["window", 0, 2, 9, 2.25, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 0, 6.75, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 0, 3.0, 1.5, 1.0, 1.0, ""],
				["window", 0, 2, 0, 7.25, 0.75, 1.25, 0.75, ""], ["window", 0, 2, 0, 11.25, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 14, 2.0, 1.5, 0.75, 1.25, ""],
				["window", 0, 2, 9, 7.75, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 9, 11.75, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 14, 7.0, 1.0, 0.75, 1.25, ""],
			],
			stairs = Rect2(),
		},
	}


func bat(k: String) -> MeshBatch:
	if not batches.has(k):
		batches[k] = MeshBatch.new()
		batches[k].ext = 1.0 if k in ["skin", "roof", "yard"] else 0.0
	batches[k].at(Transform3D.IDENTITY)
	return batches[k]


func build(which: String, sd: int) -> void:
	plan = plans()[which]
	size = plan.size
	floors = plan.floors
	below = int(plan.get("below", 0))
	fh = float(plan.get("fh", FH))
	fc = int(round(fh * 4.0))
	origin = Vector3(-size.x * 0.5, 0, -5.0 if size.y > 9.5 else -4.5)
	site = plan.get("site", false)
	if site: origin.z = 5.0 - size.y      # a public building keeps its front on the same line; the depth goes back
	body = StaticBody3D.new()
	add_child(body)
	sim.begin_layout()
	var g0 := sim.cell(origin + Vector3(0.01, 0.01, 0.01))
	var gs := Vector3i(int(size.x * 4), fc * floors, int(size.y * 4))
	if below > 0: # cut the cellar out of the earth before anything else writes to it
		var dug := Vector3i(g0.x, g0.y - fc * below, g0.z)
		sim.hollow(dug, dug + Vector3i(gs.x, fc * below, gs.z))
		g0.y -= fc * below
		gs.y += fc * below
	sim.set_indoor(g0, g0 + gs)
	# shell, storey planes, then partitions between rooms
	for x in [0, gs.x]: sim.set_faces(0, g0 + Vector3i(x, 0, 0), g0 + Vector3i(x, gs.y, gs.z), 0.0)
	for z in [0, gs.z]: sim.set_faces(2, g0 + Vector3i(0, 0, z), g0 + Vector3i(gs.x, gs.y, z), 0.0)
	for f in range(1, floors + below + 1): sim.set_faces(1, g0 + Vector3i(0, fc * f, 0), g0 + Vector3i(gs.x, fc * f, gs.z), 0.0)
	for r in plan.rooms:
		var rc: Rect2 = r[2]
		rooms.append({name = r[0], floor = r[1], rect = rc, color = r[3], flooring = r[4]})
		var a := g0 + Vector3i(int(rc.position.x * 4), fc * (int(r[1]) + below), int(rc.position.y * 4))
		var b := a + Vector3i(int(rc.size.x * 4), 11, int(rc.size.y * 4))
		sim.set_faces(0, a, b, 0.0)
		sim.set_faces(0, Vector3i(b.x, a.y, a.z), b, 0.0)
		sim.set_faces(2, a, b, 0.0)
		sim.set_faces(2, Vector3i(a.x, a.y, b.z), b, 0.0)
	if plan.stairs.size.x > 0.0:
		var st: Rect2 = plan.stairs
		for f in range(1, floors + below):
			var a := g0 + Vector3i(int(st.position.x * 4), fc * f, int(st.position.y * 4))
			sim.set_faces(1, a, a + Vector3i(int(st.size.x * 4), 0, int(st.size.y * 4)), 1.0)
	_linings(g0, gs)
	for r in rooms: _room(r)
	for o in plan.openings: _opening(o, g0)
	for f in plan.get("fascias", []): _fascia(f)
	if plan.stairs.size.x > 0.0:
		for f in range(-below, floors - 1): _stairs(plan.stairs, f)
	_exterior()
	_roof(g0, gs)
	_furnish(which, sd)
	for sp in spills: _spill(sp, sd)
	for c in cars: _car(c, sd)
	if clutter > 0.01: _clutter(sd)
	for k in batches:
		if batches[k].empty(): continue
		var mi: MeshInstance3D = batches[k].instance(Looks.roof if k == "roof" else Looks.surf)
		mi.name = "Mesh_" + (k as String).validate_node_name()
		add_child(mi)
	batches.clear()
	ceil_heat.resize(int(size.x) * int(size.y))
	ceil_heat.fill(0.0)
	for l in lamps: sim.set_lamp(l[0], LAMP)
	sim.commit_layout()
	_tick = sim.clock


func _linings(g0: Vector3i, gs: Vector3i) -> void:
	var o := Vector3i(g0.x / 2, g0.y, g0.z / 2)
	var nx := gs.x / 2
	var nz := gs.z / 2
	for y in gs.y:
		var fy := y % fc
		for z in range(-1, nz + 1):
			for x in range(-1, nx + 1):
				var c := o + Vector3i(x, y, z)
				var inside := x >= 0 and z >= 0 and x < nx and z < nz
				if inside and fy == fc - 1: sim.put_fuel(c, 0.26, 410.0, 0.3, 0.5)
				elif inside and fy == 0: sim.put_fuel(c, 0.3, 380.0, 0.32, 0.5)
				elif not (sim.face_open(0, c) and sim.face_open(0, c + Vector3i(1, 0, 0)) and sim.face_open(2, c) and sim.face_open(2, c + Vector3i(0, 0, 1))):
					if inside: sim.put_fuel(c, 0.28, 400.0, 0.3, 0.5)
					elif plan.skin == 2: sim.put_fuel(c, 0.24, 430.0, 0.42, 0.5)


## How high the roof covering is over a point, or -INF away from the house.
func roof_y(p: Vector3) -> float:
	if site:
		if p.x < origin.x - W or p.x > origin.x + size.x + W or p.z < origin.z - W or p.z > origin.z + size.y + W: return -INF
		return fh * floors + 0.16
	if p.x < origin.x - 0.35 or p.x > origin.x + size.x + 0.35 or p.z < origin.z - 0.6 or p.z > origin.z + size.y + 0.6: return -INF
	return fh * floors - 0.02 + size.y * 0.26 - absf(p.z - (origin.z + size.y * 0.5)) * 0.52


## Where a line of sight first meets the roof covering, or Vector3.INF. The
## covering has no body of its own, so anything that needs to point at the
## roof asks here.
func roof_hit(from: Vector3, dir: Vector3, far: float) -> Vector3:
	var d := 0.0
	var was := from.y - roof_y(from)
	while d < far:
		d += 0.2
		var p := from + dir * d
		var h := p.y - roof_y(p)
		if h < 0.0 and (was >= 0.0 or was == INF) and p.y > fh * floors - 0.6: return p
		was = h
	return Vector3.INF


## What is over the top storey at this point: 0 nothing (it is not over the
## house), 1 a sound roof and ceiling, 2 a hole the fire has made.
func roof_state(p: Vector3) -> int:
	if roof_y(p) == -INF: return 0
	# the eaves overhang the walls: out there it is the bay just inside that counts
	var x := clampi(int(floorf(p.x - origin.x)), 0, int(size.x) - 1)
	var z := clampi(int(floorf(p.z - origin.z)), 0, int(size.y) - 1)
	return 2 if ceil_heat[z * int(size.x) + x] < 0.0 else 1


## The fire has already come through over these points when you arrive.
func open_roof(points: Array, radius: float) -> void:
	var g0 := sim.cell(origin + Vector3(0.01, 0.01, 0.01))
	for z in int(size.y):
		for x in int(size.x):
			var i := z * int(size.x) + x
			if ceil_heat[i] < 0.0: continue
			var here := origin + Vector3(x + 0.5, 0, z + 0.5)
			for p in points:
				if Vector2(p.x - here.x, p.z - here.z).length() > radius: continue
				ceil_heat[i] = -1.0
				vents += 1
				var c := g0 + Vector3i(x * 4, fc * floors, z * 4)   # g0 here is at street level
				sim.set_faces(1, c, c + Vector3i(4, 0, 4), 0.85)
				break


func room_at(p: Vector3) -> int:
	var q := p - origin
	var f := clampi(int(floor((q.y + 0.3) / fh)), -below, floors - 1)
	for i in rooms.size():
		if rooms[i].floor == f and (rooms[i].rect as Rect2).has_point(Vector2(q.x, q.z)): return i
	return -1


func room_named(n: String) -> Dictionary:
	for r in rooms: if r.name == n: return r
	return {}


func room_point(n: String, u := 0.5, w := 0.5, y := 0.0) -> Vector3:
	var r := room_named(n)
	if r.is_empty(): return origin + Vector3(size.x * 0.5, y, size.y * 0.5)   # no such room in this house: its middle
	var rc: Rect2 = r.rect
	return origin + Vector3(rc.position.x + rc.size.x * u, r.floor * fh + y, rc.position.y + rc.size.y * w)


const FLOOR_TOP := 0.02        # the finished floor stands this far above its storey line

func _solid(a: Vector3, b: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = (b - a).abs()
	s.shape = bx
	s.position = (a + b) * 0.5
	body.add_child(s)


## Openings lying on a wall line, as [from, to, sill, top], sorted.
func _cuts(fl: int, axis: int, plane: float, a: float, b: float) -> Array:
	var out := []
	for o in plan.openings:
		if o[1] == fl and o[2] == axis and absf(o[3] - plane) < 0.01 and o[4] > a and o[4] < b:
			out.append([o[4] - o[5] * 0.5, o[4] + o[5] * 0.5, o[6], o[6] + o[7]])
	out.sort_custom(func(p, q): return p[0] < q[0])
	return out


## One slab of wall with its openings removed. lo..hi is the slab depth across the wall plane.
func _wall(m: MeshBatch, axis: int, lo: float, hi: float, a: float, b: float, y0: float, y1: float, cuts: Array, collide: bool, base := 0.0) -> void:
	var piece := func(u0: float, u1: float, v0: float, v1: float) -> void:
		if u1 - u0 < 0.005 or v1 - v0 < 0.005: return
		var p := Vector3(lo, v0, u0) if axis == 0 else Vector3(u0, v0, lo)
		var q := Vector3(hi, v1, u1) if axis == 0 else Vector3(u1, v1, hi)
		m.slab(origin + p, origin + q)
		if collide: _solid(origin + p, origin + q)
	var x := a
	for c in cuts:
		piece.call(x, c[0], y0, y1)
		piece.call(c[0], c[1], y0, base + c[2])
		piece.call(c[0], c[1], base + c[3], y1)
		x = c[1]
	piece.call(x, b, y0, y1)


func _room(r: Dictionary) -> void:
	var m := bat("room_" + r.name)
	var rc: Rect2 = r.rect
	var y0: float = r.floor * fh
	var y1 := y0 + fh - 0.12
	var a := rc.position
	var b := rc.end
	var tile: bool = r.flooring == "tile"
	for side in 4:
		var axis := 0 if side < 2 else 2
		var plane: float = [a.x, b.x, a.y, b.y][side]
		var dir := 1.0 if side % 2 == 0 else -1.0
		var u0: float = a.y if axis == 0 else a.x
		var u1: float = b.y if axis == 0 else b.x
		var cuts := _cuts(r.floor, axis, plane, u0, u1)
		m.use(r.color, 9, 0.82)
		_wall(m, axis, minf(plane, plane + dir * T), maxf(plane, plane + dir * T), u0, u1, y0, y1, cuts, true, y0)
		# skirting and cornice
		var bc := cuts.filter(func(c): return c[2] < 0.1)
		m.use(plan.trim, 0, 0.45)
		if r.flooring != "concrete":
			var p2 := plane + dir * (T + 0.018)
			var c2 := bc.map(func(c): return [c[0] - 0.07, c[1] + 0.07, 0.0, 0.2])
			_wall(m, axis, minf(plane, p2), maxf(plane, p2), u0, u1, y0, y0 + 0.13, c2, false, y0)
			_wall(m, axis, minf(plane, p2), maxf(plane, p2), u0, u1, y1 - 0.07, y1, [], false, y0)
	var fl: Array = {wood = [Color(0.36, 0.23, 0.13), 1, 0.36], tile = [Color(0.62, 0.6, 0.55), 5, 0.22], carpet = [Color(0.42, 0.39, 0.35), 8, 1.0], concrete = [Color(0.44, 0.43, 0.41), 10, 0.9]}[r.flooring]
	var hole := Rect2()
	if floors + below > 1 and (plan.stairs as Rect2).intersects(rc) and plan.stairs.size.x > 0.0: hole = plan.stairs
	var gap := hole if r.floor > -below else Rect2()
	var ch := hole if r.floor < floors - 1 else Rect2()
	m.use(fl[0], fl[1], fl[2])
	for q in _minus(rc, gap):
		m.slab(origin + Vector3(q.position.x, y0 - 0.1, q.position.y), origin + Vector3(q.end.x, y0 + 0.02, q.end.y))
		_solid(origin + Vector3(q.position.x, y0 - 0.12, q.position.y), origin + Vector3(q.end.x, y0 + FLOOR_TOP, q.end.y))
	m.use(Color(0.8, 0.79, 0.75), 9, 0.9)
	for q in _minus(rc, ch):
		m.slab(origin + Vector3(q.position.x, y1, q.position.y), origin + Vector3(q.end.x, y1 + 0.03, q.end.y))
		if r.floor == floors - 1: _solid(origin + Vector3(q.position.x, y1, q.position.y), origin + Vector3(q.end.x, y1 + 0.1, q.end.y))
	# ceiling light
	var c := origin + Vector3(rc.get_center().x, y1, rc.get_center().y)
	if hole.size.x > 0.0: c.x -= 0.5
	if r.name == "garage": c.z += 1.6
	if site:
		# a public building is lit by rows of strip fittings, one every four metres or so
		var nx := maxi(1, int(round(rc.size.x / 4.2)))
		var nz := maxi(1, int(round(rc.size.y / 4.2)))
		var dim: float = {"boiler room": 0.5, "plant room": 0.5, "store": 0.6, "linen store": 0.6, "oxygen store": 0.6, "stock room": 0.7, "sluice": 0.7, "toilets": 0.8}.get(r.name, 1.0)
		var along_x := rc.size.x >= rc.size.y
		for iz in nz:
			for ix in nx:
				var at := origin + Vector3(rc.position.x + rc.size.x * (ix + 0.5) / nx, y1, rc.position.y + rc.size.y * (iz + 0.5) / nz)
				if hole.size.x > 0.0 and hole.grow(0.3).has_point(Vector2(at.x - origin.x, at.z - origin.z)): at.x -= 1.2
				var sz := Vector3(1.24, 0.05, 0.16) if along_x else Vector3(0.16, 0.05, 1.24)
				m.use(Color(0.78, 0.78, 0.76), 0, 0.4, 0.3).box(at - Vector3(0, 0.025, 0), sz + Vector3(0.06, 0.0, 0.06), 0.008)
				m.use(Color(0.92, 0.95, 1.0), 21, 0.5, 0.0, 2.6).box(at - Vector3(0, 0.055, 0), sz * Vector3(0.96, 0.4, 0.75), 0.008)
				lamps.append([at - Vector3(0, 0.2, 0), rooms.find(r), dim])
		return
	m.use(Color(0.5, 0.5, 0.5), 0, 0.3, 0.9).cyl(c - Vector3(0, 0.015, 0), 0.17, 0.03, 24)
	m.use(Color(1.0, 0.86, 0.66), 21, 0.6, 0.0, 2.4).cyl(c - Vector3(0, 0.05, 0), 0.14, 0.05, 24, 0.15)
	# every room has a ceiling light; the small and the rough ones get a dimmer bulb
	var bulb: float = {"bathroom": 0.8, "cloakroom": 0.6, "box room": 0.7, "store": 0.5, "nursery": 0.7, "laundry": 0.75,
			"furnace room": 0.55, "workshop": 0.8, "coal store": 0.35, "cellar": 0.55, "back hall": 0.8, "study": 0.8}.get(r.name, 1.0)
	lamps.append([c - Vector3(0, 0.2, 0), rooms.find(r), bulb])


func _minus(r: Rect2, h: Rect2) -> Array:
	if h.size.x <= 0.0 or not r.intersects(h): return [r]
	var i := r.intersection(h)
	var out := []
	if i.position.x > r.position.x: out.append(Rect2(r.position, Vector2(i.position.x - r.position.x, r.size.y)))
	if i.end.x < r.end.x: out.append(Rect2(i.end.x, r.position.y, r.end.x - i.end.x, r.size.y))
	if i.position.y > r.position.y: out.append(Rect2(i.position.x, r.position.y, i.size.x, i.position.y - r.position.y))
	if i.end.y < r.end.y: out.append(Rect2(i.position.x, i.end.y, i.size.x, r.end.y - i.end.y))
	return out


func _opening(o: Array, g0: Vector3i) -> void:
	var axis: int = o[2]
	var plane: float = o[3]
	var y0: float = o[1] * fh + o[6]
	var w: float = o[5]
	var h: float = o[7]
	var lo := Vector3i.ZERO
	var hi := Vector3i.ZERO
	var other := 2 if axis == 0 else 0
	lo[axis] = int(round(plane * 4)); hi[axis] = lo[axis] + 1
	lo[other] = int(round((o[4] - w * 0.5) * 4)); hi[other] = int(round((o[4] + w * 0.5) * 4))
	lo.y = int(round(y0 * 4)); hi.y = int(round((y0 + h) * 4))
	# g0 is the bottom of the dug-out house; openings are measured from the street
	var up := Vector3i(0, fc * below, 0)
	lo += g0 + up; hi += g0 + up
	var outer := plane < 0.01 or absf(plane - (size.x if axis == 0 else size.y)) < 0.01
	var outward := -1.0 if plane < 0.01 else 1.0
	var pos := origin + (Vector3(plane, y0, o[4]) if axis == 0 else Vector3(o[4], y0, plane))
	# casing and reveal, both sides
	var m := bat("trim")
	m.at(Transform3D(Basis(Vector3.UP, PI * 0.5 if axis == 0 else 0.0), pos))
	m.ext = 0.35 if outer else 0.0
	m.use(plan.trim, 0, 0.42)
	var d0 := -T
	var d1 := T
	if outer:
		if (outward > 0.0) == (axis == 2 or axis == 0): d1 = W
		if outward < 0.0: d0 = -W; d1 = T
	for s in [-1, 1]: m.slab(Vector3(s * w * 0.5 - 0.02, 0, d0), Vector3(s * w * 0.5 + 0.02, h, d1), 0.0)
	m.slab(Vector3(-w * 0.5, h - 0.02, d0), Vector3(w * 0.5, h + 0.02, d1), 0.0)
	for f in [d0 - 0.018, d1]:
		m.ext = 1.0 if outer and ((f > 0.0) == (outward > 0.0)) else 0.0
		m.use(plan.trim, 0, 0.42)
		for s in [-1, 1]: m.slab(Vector3(s * (w * 0.5 + 0.035) - 0.045, 0.0 if o[0] != "window" else -0.08, f), Vector3(s * (w * 0.5 + 0.035) + 0.045, h + 0.08, f + 0.018), 0.004)
		m.slab(Vector3(-w * 0.5 - 0.1, h, f), Vector3(w * 0.5 + 0.1, h + 0.1, f + 0.018), 0.004)
	m.ext = 0.35 if outer else 0.0
	m.use(plan.trim, 0, 0.42)
	if o[0] == "window":
		m.slab(Vector3(-w * 0.5 - 0.1, -0.05, d0 - 0.06), Vector3(w * 0.5 + 0.1, 0.0, d1 + 0.06), 0.006)
		for s in [-1, 1]: m.slab(Vector3(s * (w * 0.5 - 0.03) - 0.025, 0, -0.03), Vector3(s * (w * 0.5 - 0.03) + 0.025, h, 0.03), 0.004)
		for y in [0.025, h - 0.03]: m.slab(Vector3(-w * 0.5, y - 0.025, -0.03), Vector3(w * 0.5, y + 0.025, 0.03), 0.004)
		m.slab(Vector3(-w * 0.5, h * 0.5 - 0.02, -0.028), Vector3(w * 0.5, h * 0.5 + 0.02, 0.028), 0.004)
		if w > 1.2: m.slab(Vector3(-0.02, 0, -0.028), Vector3(0.02, h, 0.028), 0.004)
		var n := HouseWindow.new()
		n.sim = sim; n.sfx = sfx; n.axis = axis; n.outward = outward; n.width = w; n.height = h; n.cells_a = lo; n.cells_b = hi
		n.position = pos
		add_child(n)
		n.build()
		windows.append(n)
		sim.set_faces(axis, lo, hi, 0.01)
		if int(o[1]) < 0 and outer:
			# Below the grass a window looks into a well: a shaft lined with
			# steel, with a grate over it at lawn level. The fire needs to know
			# the shaft is there, or venting the window would do nothing.
			sim.open_well(axis, lo, hi, outward)
			var k := bat("trim")
			var mid := origin + (Vector3(plane + outward * (W + 0.36), 0.0, o[4]) if axis == 0 else Vector3(o[4], 0.0, plane + outward * (W + 0.36)))
			k.at(Transform3D(Basis(Vector3.UP, PI * 0.5 if axis == 0 else 0.0), mid))
			k.ext = 1.0
			k.use(Color(0.2, 0.21, 0.22), 0, 0.45, 0.6)
			var hw := w * 0.5 + 0.18
			for s in [-1, 1]:
				k.slab(Vector3(s * hw - 0.03, 0.0, -0.36), Vector3(s * hw + 0.03, 0.05, 0.36), 0.004)
				k.slab(Vector3(-hw, 0.0, s * 0.33 - 0.03), Vector3(hw, 0.05, s * 0.33 + 0.03), 0.004)
			var bars := int(hw * 2.0 / 0.085)
			for i in range(1, bars): k.slab(Vector3(-hw + i * hw * 2.0 / bars - 0.012, 0.012, -0.33), Vector3(-hw + i * hw * 2.0 / bars + 0.012, 0.04, 0.33), 0.0)
			k.use(Color(0.015, 0.015, 0.018), 0, 0.95)
			k.slab(Vector3(-hw + 0.02, 0.004, -0.32), Vector3(hw - 0.02, 0.012, 0.32), 0.0)
			k.ext = 0.0
	elif o[0] == "door":
		var d := Door.new()
		d.sim = sim; d.sfx = sfx; d.axis = axis; d.width = w; d.height = h; d.kind = o[8]; d.cells_a = lo; d.cells_b = hi
		d.position = pos
		add_child(d)
		d.build(Looks.surf, plan.door if o[8] == "exterior" else (Color(0.74, 0.74, 0.71) if o[8] == "garage" else Color(0.8, 0.79, 0.75)))
		d.life *= door_life
		# The door between a garage and the house is a fire door, as the building
		# code has it: solid, self-closing, and good for far longer than the rest.
		if o[8] == "interior":
			for r in rooms:
				if r.name != "garage" or r.floor != int(o[1]): continue
				var q: Rect2 = r.rect
				var on_wall := (absf(plane - q.position.x) < 0.01 or absf(plane - q.end.x) < 0.01) if axis == 0 else (absf(plane - q.position.y) < 0.01 or absf(plane - q.end.y) < 0.01)
				var along := (float(o[4]) > q.position.y and float(o[4]) < q.end.y) if axis == 0 else (float(o[4]) > q.position.x and float(o[4]) < q.end.x)
				if on_wall and along: d.life *= 2.2
		doors.append(d)
	else:
		sim.set_faces(axis, lo, hi, 1.0)


## One flight, from storey `base` to the one above.
##
## Every flight runs the same way. Alternating them looks more like a real
## switchback, but stacked over one 1.1 m footprint with no half-landing the
## upper flight's underside closes onto the lower flight's treads and meets
## them at the join: no headroom at all. Running them the same way keeps a
## constant storey of clearance, and you walk round the well on the landing.
func _stairs(st: Rect2, base := 0) -> void:
	var b0 := base * fh
	var up := true                      # climbs towards -z
	var m := bat("room_hall")
	var n := 14
	var rise := fh / n
	var run := st.size.y / n
	var x0 := origin.x + st.position.x + T
	var x1 := origin.x + st.end.x - T
	var foot_z := st.end.y if up else st.position.y
	var step_z := -run if up else run
	for i in n:
		var z := origin.z + foot_z + step_z * i + (0.0 if up else run)
		var y := b0 + rise * (i + 1)
		m.use(Color(0.36, 0.22, 0.12), 7, 0.4).slab(Vector3(x0, y - 0.035, z - run - 0.005), Vector3(x1, y, z + 0.025), 0.006)
		# The riser stands at the near edge of its own tread, from the tread below
		# up to this one. (They used to be drawn a whole step back and a whole step
		# down: open gaps from in front, white boards hanging in the air from behind.)
		m.use(plan.trim, 0, 0.45).slab(Vector3(x0 + 0.02, y - rise, z - 0.03), Vector3(x1 - 0.02, y - 0.03, z), 0.0)
		m.use(Color(0.4, 0.1, 0.07), 8, 1.0).slab(Vector3(x0 + 0.18, y - 0.01, z - run), Vector3(x1 - 0.18, y + 0.008, z + 0.028), 0.0)
		m.use(plan.trim, 0, 0.45)
		for k in 2: m.cyl(Vector3(x0 + 0.03, y + 0.42, z - run * (0.25 + 0.5 * k)), 0.012, 0.84, 6)
		sim.fuel_box(Vector3(x0, maxf(b0, y - 0.3), z - run), Vector3(x1, y, z), 0.5, 330, 0.7)
	var a := Vector3(x0 + 0.03, b0 + rise + 0.86, origin.z + foot_z - step_z * 0.3)
	var b := Vector3(x0 + 0.03, b0 + fh + 0.86, origin.z + foot_z + st.size.y * (-1.0 if up else 1.0) + step_z * 0.3)
	m.use(Color(0.3, 0.18, 0.1), 7, 0.3).tube(a, b, 0.032, 0.032, 10)
	m.box(Vector3(x0 + 0.03, b0 + 0.62, origin.z + foot_z - step_z * 0.12), Vector3(0.09, 1.24, 0.09), 0.012)
	# closed stringer under the flight
	m.use(plan.trim, 0, 0.5)
	for i in n:
		var z := origin.z + foot_z + step_z * i + (0.0 if up else run)
		m.slab(Vector3(x0 - 0.01, b0, minf(z - run, z)), Vector3(x0 + 0.02, b0 + rise * (i + 1) - 0.02, maxf(z - run, z)), 0.0)
	# The underside. A flight over another flight shows its belly to everyone
	# climbing the one below, so it gets a plastered soffit; the lowest flight has
	# its end boxed in instead, as the cupboard under the stairs.
	var z_foot := origin.z + foot_z
	var z_head := origin.z + foot_z + st.size.y * (-1.0 if up else 1.0)
	var drop := 0.24
	var lowest := base <= -below
	var y_cut := b0 if lowest else b0 - 0.1          # where the soffit meets the floor it starts from
	var u_cut := clampf((y_cut - (b0 - drop)) / fh, 0.0, 1.0)
	var sa := Vector3(0, y_cut, lerpf(z_foot, z_head, u_cut))
	var sb := Vector3(0, b0 + fh - drop, z_head)
	m.use(plan.trim, 0, 0.6)
	m.quad(Vector3(x0, sa.y, sa.z), Vector3(x1, sa.y, sa.z), Vector3(x1, sb.y, sb.z), Vector3(x0, sb.y, sb.z))
	m.quad(Vector3(x0, sb.y, sb.z), Vector3(x1, sb.y, sb.z), Vector3(x1, sa.y, sa.z), Vector3(x0, sa.y, sa.z))
	if lowest:
		m.slab(Vector3(x0 - 0.01, b0, minf(z_head, z_head + step_z * 0.1)), Vector3(x1, b0 + fh - 0.1, maxf(z_head, z_head + step_z * 0.1)), 0.0)
		_solid(Vector3(x0 - 0.01, b0, minf(z_head, z_head + step_z * 0.1)), Vector3(x1, b0 + fh - 0.1, maxf(z_head, z_head + step_z * 0.1)))
		# its door, in the side, under the high end
		var dz := z_head - step_z * 2.6
		m.use(plan.trim.darkened(0.06), 0, 0.5).slab(Vector3(x0 - 0.022, b0 + 0.1, dz - 0.36), Vector3(x0 - 0.008, b0 + 1.36, dz + 0.36), 0.004)
		m.use(plan.trim, 0, 0.5).slab(Vector3(x0 - 0.03, b0 + 0.2, dz - 0.27), Vector3(x0 - 0.02, b0 + 1.26, dz + 0.27), 0.006)
		m.use(Color(0.6, 0.55, 0.4), 0, 0.3, 0.9).ball(Vector3(x0 - 0.05, b0 + 0.8, dz + 0.29), Vector3(0.022, 0.022, 0.022), 8, 6)
	# Between a ceiling and the floor above there is no wall lining, and where
	# the well cuts through that band you were looking at the back of the brick.
	m.use(plan.trim, 0, 0.6).slab(Vector3(x1 - 0.004, b0 + fh - 0.42, origin.z + st.position.y), Vector3(origin.x + st.end.x + 0.01, b0 + fh + 0.03, origin.z + st.end.y), 0.0)
	# ramp collision, side guard, landing rail
	# The ramp you actually walk on. Its top face runs exactly from the floor at
	# the foot to the landing at the head, and a little further down at the foot
	# so the leading edge is under the floor rather than standing proud of it.
	# How much further depends on what is under there: the lowest flight has
	# ground to bury 0.9 m in, but an upper one has only the thickness of a
	# floor, and anything longer comes out of the ceiling below at head height.
	var head_z := origin.z + foot_z + st.size.y * (-1.0 if up else 1.0)
	var ang := atan2(fh, st.size.y)
	var sg := 1.0 if up else -1.0
	var up_n := Vector3(0.0, cos(ang), sin(ang) * sg)            # the ramp's own up
	var down := Vector3(0.0, -sin(ang), cos(ang) * sg)           # along it, towards the foot
	var s := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	var bury := 0.9 if base <= -below else 0.14
	bx.size = Vector3(st.size.x, 0.2, sqrt(st.size.y * st.size.y + fh * fh) + bury)
	s.shape = bx
	s.rotation.x = ang * sg
	# FLOOR_TOP: a floor's walking surface is its finish, 2 cm above the storey
	# line, and the ramp has to meet that, not the line. Two centimetres short
	# and the edge of the hole in the floor is a kerb at the top of every flight;
	# a body coming up a slope meets a kerb at too steep an angle to ride over.
	s.position = Vector3((x0 + x1) * 0.5, b0 + fh * 0.5 + FLOOR_TOP + 0.006, origin.z + st.get_center().y) + down * (bury * 0.5) - up_n * 0.1
	body.add_child(s)
	# The ramp arrives flush with the landing, so the only thing wanted at the
	# head is a strip of floor outside the well, in case the hole's own edge
	# falls short. Outside: step_z points up the flight, so the strip runs from
	# the head onward. (It used to run the other way, back over the ramp, and
	# that 10 cm of overhang stopped everyone one step from the top.)
	_solid(Vector3(x0 - 0.02, b0 + fh - 0.1, minf(head_z, head_z + step_z * 2.0)),
			Vector3(x1 + 0.02, b0 + fh + FLOOR_TOP, maxf(head_z, head_z + step_z * 2.0)))
	_solid(Vector3(x0 - 0.05, b0, origin.z + minf(st.position.y, st.end.y)), Vector3(x0 + 0.03, b0 + fh - 0.3, origin.z + minf(st.position.y, st.end.y) + st.size.y * 0.7))
	flights.append([Vector3((x0 + x1) * 0.5, b0 + 0.06, origin.z + foot_z - step_z * 2.2),
			Vector3((x0 + x1) * 0.5, b0 + fh + 0.06, head_z + step_z * 2.2)])
	var rail := bat("room_landing")
	var rx := origin.x + st.position.x
	for i in 28:
		rail.use(plan.trim, 0, 0.45).cyl(Vector3(rx - 0.03, b0 + fh + 0.45, origin.z + st.position.y + st.size.y * (i + 0.5) / 28.0), 0.012, 0.86, 6)
	rail.use(Color(0.3, 0.18, 0.1), 7, 0.3).tube(Vector3(rx - 0.03, b0 + fh + 0.9, origin.z + st.position.y), Vector3(rx - 0.03, b0 + fh + 0.9, origin.z + st.end.y), 0.032, 0.032, 10)
	rail.box(Vector3(rx - 0.03, b0 + fh + 0.5, origin.z + st.position.y), Vector3(0.09, 1.0, 0.09), 0.012)
	# The balustrade across the head of the well, but only where the stair ends
	# here. Where another flight rises from this landing its foot is at this
	# very edge, and a rail across it walls the next storey off.
	var topmost := base + 1 >= floors - 1
	if topmost:
		rail.tube(Vector3(rx, b0 + fh + 0.9, origin.z + st.end.y), Vector3(origin.x + st.end.x, b0 + fh + 0.9, origin.z + st.end.y), 0.032, 0.032, 10)
		for i in 7: rail.use(plan.trim, 0, 0.45).cyl(Vector3(rx + st.size.x * (i + 0.5) / 7.0, b0 + fh + 0.45, origin.z + st.end.y), 0.012, 0.86, 6)
	_solid(Vector3(rx - 0.07, b0 + fh, origin.z + st.position.y), Vector3(rx + 0.01, b0 + fh + 0.95, origin.z + st.end.y))
	if topmost:
		_solid(Vector3(rx, b0 + fh, origin.z + st.end.y - 0.04), Vector3(origin.x + st.end.x, b0 + fh + 0.95, origin.z + st.end.y + 0.04))


func _exterior() -> void:
	var m := bat("skin")
	var top := fh * floors + 0.02
	for side in 4:
		var axis := 0 if side < 2 else 2
		var plane: float = [0.0, size.x, 0.0, size.y][side]
		var dir := -1.0 if side % 2 == 0 else 1.0
		var ln: float = size.y if axis == 0 else size.x
		for f in floors:
			var cuts := _cuts(f, axis, plane, 0.0, ln)
			m.use(plan.siding, plan.skin, 0.75)
			_wall(m, axis, minf(plane, plane + dir * W), maxf(plane, plane + dir * W), -W * 0.99, ln + W * 0.99, f * fh if f > 0 else 0.0, minf(top, (f + 1) * fh), cuts, false, f * fh)
		m.use(Color(0.4, 0.39, 0.37), 10, 0.95)
		var fc := _cuts(0, axis, plane, 0.0, ln).filter(func(c): return c[2] < 0.1).map(func(c): return [c[0], c[1], 0.0, 0.0])
		_wall(m, axis, minf(plane, plane + dir * (W + 0.03)), maxf(plane, plane + dir * (W + 0.03)), -W, ln + W, 0.0, 0.22, fc.map(func(c): return [c[0], c[1], 0.0, 0.3]), false, 0.0)
	# corner boards, band course
	m.use(plan.trim, 0, 0.5)
	for x in [-W - 0.01, size.x + W + 0.01]:
		for z in [-W - 0.01, size.y + W + 0.01]:
			if not site: m.box(origin + Vector3(x, top * 0.5 + 0.1, z), Vector3(0.12, top - 0.2, 0.12), 0.006)
	if floors > 1:
		for z in [-W - 0.015, size.y + W + 0.015]: m.box(origin + Vector3(size.x * 0.5, fh, z), Vector3(size.x + 0.3, 0.2, 0.04), 0.006)
		for x in [-W - 0.015, size.x + W + 0.015]: m.box(origin + Vector3(x, fh, size.y * 0.5), Vector3(0.04, 0.2, size.y + 0.3), 0.006)
	# front porch
	var fd: Array = plan.openings[0]
	var px: float = origin.x + fd[4]
	var pz := origin.z + size.y + W
	if site:
		var way := entrance()
		_entrance(m, origin.x + way.x, pz, way.y)
		m.use(Color(0.45, 0.46, 0.47), 0, 0.4, 0.6)
		m.box(origin + Vector3(size.x + W + 0.1, 1.4, 0.7), Vector3(0.16, 0.5, 0.34), 0.012)
		m.tube(origin + Vector3(size.x + W + 0.08, 0.0, 1.15), origin + Vector3(size.x + W + 0.08, 0.62, 1.15), 0.02, 0.02)
		m.use(Color(0.55, 0.45, 0.12), 0, 0.5, 0.3).box(origin + Vector3(size.x + W + 0.12, 0.72, 1.15), Vector3(0.18, 0.24, 0.26), 0.02)
		return
	m.use(Color(0.5, 0.49, 0.46), 10, 0.9).slab(Vector3(px - 1.3, 0, pz - 0.02), Vector3(px + 1.3, 0.05, pz + 1.7), 0.01)
	_solid(Vector3(px - 1.3, -0.05, pz - 0.02), Vector3(px + 1.3, 0.05, pz + 1.7))
	m.use(plan.trim, 0, 0.5)
	for s in [-1, 1]:
		m.box(Vector3(px + s * 1.15, 1.25, pz + 1.5), Vector3(0.14, 2.4, 0.14), 0.012)
		m.box(Vector3(px + s * 1.15, 0.12, pz + 1.5), Vector3(0.2, 0.16, 0.2), 0.012)
		_solid(Vector3(px + s * 1.15 - 0.07, 0, pz + 1.43), Vector3(px + s * 1.15 + 0.07, 2.4, pz + 1.57))
	m.box(Vector3(px, 2.5, pz + 0.82), Vector3(2.7, 0.16, 1.7), 0.01)
	m.use(plan.roof, 4, 0.95)
	m.quad(Vector3(px - 1.5, 2.58, pz + 1.85), Vector3(px - 1.5, 2.95 if floors < 2 else 3.05, pz), Vector3(px + 1.5, 2.95 if floors < 2 else 3.05, pz), Vector3(px + 1.5, 2.58, pz + 1.85))
	m.use(Color(1.0, 0.85, 0.6), 21, 0.5, 0.0, 3.0).ball(Vector3(px + 0.8, 1.9, pz + 0.1), Vector3(0.07, 0.1, 0.07))
	m.use(Color(0.35, 0.25, 0.16), 8, 1.0).slab(Vector3(px - 0.42, 0.05, pz + 0.15), Vector3(px + 0.42, 0.07, pz + 0.7), 0.0)
	# gutters, downpipes, utility meters
	m.use(plan.trim, 0, 0.4)
	for z in [-0.62, size.y + 0.62]:
		m.box(origin + Vector3(size.x * 0.5, top - 0.02, z), Vector3(size.x + 1.0, 0.12, 0.12), 0.02)
	for x in [-0.02, size.x + 0.02]:
		m.tube(origin + Vector3(x, 0.1, size.y + W + 0.1), origin + Vector3(x, top - 0.1, size.y + W + 0.1), 0.04, 0.04, 10)
	m.use(Color(0.45, 0.46, 0.47), 0, 0.4, 0.6)
	m.box(origin + Vector3(size.x + W + 0.1, 1.4, 0.7), Vector3(0.16, 0.5, 0.34), 0.012)
	m.tube(origin + Vector3(size.x + W + 0.08, 0.0, 1.15), origin + Vector3(size.x + W + 0.08, 0.62, 1.15), 0.02, 0.02)
	m.use(Color(0.55, 0.45, 0.12), 0, 0.5, 0.3).box(origin + Vector3(size.x + W + 0.12, 0.72, 1.15), Vector3(0.18, 0.24, 0.26), 0.02)


## A shop's name on a board over its open front: [axis, plane, centre, width,
## which side of the wall it is read from (+1 or -1), the name, the colour].
func _fascia(f: Array) -> void:
	var axis: int = f[0]
	var side: float = f[4]
	var w: float = f[3]
	var off: float = float(f[1]) + side * (T + 0.03)
	var at := origin + (Vector3(off, 2.45, f[2]) if axis == 0 else Vector3(f[2], 2.45, off))
	var m := bat("room_hall")
	m.at(Transform3D.IDENTITY)
	m.use(f[6], 0, 0.45).box(at, Vector3(0.05, 0.32, w) if axis == 0 else Vector3(w, 0.32, 0.05), 0.008)
	var l := Label3D.new()
	l.text = f[5]
	l.font_size = 96
	var wide: float = ThemeDB.fallback_font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	l.pixel_size = minf(0.0021, (w - 0.4) / maxf(wide, 1.0))
	l.outline_size = 0
	l.modulate = Color(0.92, 0.9, 0.84)
	l.shaded = false
	l.double_sided = false
	l.position = at + (Vector3(side * 0.03, 0, 0) if axis == 0 else Vector3(0, 0, side * 0.03))
	l.rotation.y = (PI * 0.5 * side) if axis == 0 else (0.0 if side > 0.0 else PI)
	add_child(l)


## Where the front entrance is along the front wall, and how wide: x is the
## middle of it, y its width. A pair of doors side by side is one entrance.
func entrance() -> Vector2:
	var a: Array = plan.openings[0]
	var lo: float = float(a[4]) - float(a[5]) * 0.5
	var hi: float = float(a[4]) + float(a[5]) * 0.5
	if plan.openings.size() > 1:
		var b: Array = plan.openings[1]
		if b[0] == "door" and b[2] == a[2] and is_equal_approx(float(b[3]), float(a[3])) and absf(float(b[4]) - float(a[4])) < 2.5:
			lo = minf(lo, float(b[4]) - float(b[5]) * 0.5)
			hi = maxf(hi, float(b[4]) + float(b[5]) * 0.5)
	return Vector2((lo + hi) * 0.5, hi - lo)


## The way into a public building: a flat canopy on steel posts over a paved
## threshold, the name of the place over the doors, a lamp under it.
func _entrance(m: MeshBatch, px: float, pz: float, dw: float) -> void:
	var hw := maxf(1.9, dw * 0.5 + 1.2)
	m.use(Color(0.55, 0.54, 0.5), 10, 0.9).slab(Vector3(px - hw, 0, pz - 0.02), Vector3(px + hw, 0.04, pz + 2.1), 0.01)
	_solid(Vector3(px - hw, -0.05, pz - 0.02), Vector3(px + hw, 0.04, pz + 2.1))
	m.use(Color(0.2, 0.22, 0.24), 0, 0.4, 0.7)
	for s in [-1, 1]:
		m.cyl(Vector3(px + s * (hw - 0.15), 1.3, pz + 1.9), 0.05, 2.6, 12)
		_solid(Vector3(px + s * (hw - 0.15) - 0.05, 0, pz + 1.85), Vector3(px + s * (hw - 0.15) + 0.05, 2.6, pz + 1.95))
	m.use(plan.trim, 0, 0.5).box(Vector3(px, 2.68, pz + 1.02), Vector3(hw * 2.0 + 0.2, 0.16, 2.1), 0.012)
	m.use(Color(0.12, 0.13, 0.14), 0, 0.5, 0.4).box(Vector3(px, 2.78, pz + 1.02), Vector3(hw * 2.0 + 0.24, 0.04, 2.14), 0.006)
	m.use(Color(1.0, 0.92, 0.8), 21, 0.5, 0.0, 3.0).box(Vector3(px, 2.58, pz + 1.0), Vector3(0.9, 0.03, 0.14), 0.004)
	var name_of: String = plan.get("sign", "")
	if name_of != "":
		var board: Color = plan.get("sign_color", Color(0.08, 0.16, 0.3))
		m.use(board, 0, 0.45).box(Vector3(px, 3.12, pz + 2.02), Vector3(hw * 2.0 + 0.2, 0.62, 0.06), 0.01)
		var l := Label3D.new()
		l.text = name_of
		l.outline_modulate = Color(0, 0, 0, 0)
		l.font_size = 96
		var wide: float = ThemeDB.fallback_font.get_string_size(name_of, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
		l.pixel_size = minf(0.0034, (hw * 2.0 - 0.3) / maxf(wide, 1.0))
		l.outline_size = 0
		l.modulate = Color(0.9, 0.89, 0.84)
		l.shaded = false
		l.double_sided = false
		l.position = Vector3(px, 3.12, pz + 2.056)
		add_child(l)


func gas_valve() -> Vector3:
	return origin + Vector3(size.x + W + 0.25, 0.7, 1.15)


## A flat roof: felt on a timber deck behind a brick parapet, with the
## building's plant standing on it. The felt and the deck burn.
func _flat_roof(g0: Vector3i, gs: Vector3i) -> void:
	var m := bat("roof")
	var y := fh * floors
	var a := origin + Vector3(-W, y + 0.16, -W)
	var b := origin + Vector3(size.x + W, y + 0.16, size.y + W)
	m.use(plan.roof, 4, 0.95)
	# laid in bays so that a hole burnt through one does not take the light off the rest
	var bays := int(ceil(size.x / 4.0))
	for i in bays:
		var x0 := lerpf(a.x, b.x, float(i) / bays)
		var x1 := lerpf(a.x, b.x, float(i + 1) / bays)
		m.quad(Vector3(x0, a.y, b.z), Vector3(x0, a.y, a.z), Vector3(x1, a.y, a.z), Vector3(x1, a.y, b.z))
	var k := bat("skin")
	var top := y + 0.62
	for side in 4:
		var lo := Vector3(a.x, y - 0.02, a.z)
		var hi := Vector3(b.x, top, b.z)
		match side:
			0: hi.x = a.x + 0.24
			1: lo.x = b.x - 0.24
			2: hi.z = a.z + 0.24
			3: lo.z = b.z - 0.24
		k.use(plan.siding, plan.skin, 0.75).slab(lo, hi, 0.0)
		k.use(plan.trim, 0, 0.5).slab(Vector3(lo.x - 0.03, top, lo.z - 0.03), Vector3(hi.x + 0.03, top + 0.06, hi.z + 0.03), 0.008)
		_solid(lo, hi + Vector3(0, 0.06, 0))
	# plant: two condensers and a row of vent cowls, on frames over the walls below
	var spots: Array = plan.get("plant", [])
	for sp in spots:
		var c := origin + Vector3(sp[0], y + 0.16, sp[1])
		k.use(Color(0.2, 0.21, 0.22), 0, 0.5, 0.6)
		for sx in [-1, 1]: k.box(c + Vector3(sx * 0.5, 0.1, 0), Vector3(0.08, 0.2, 0.9), 0.006)
		k.use(Color(0.66, 0.67, 0.66), 0, 0.5, 0.5).box(c + Vector3(0, 0.62, 0), Vector3(1.2, 0.84, 0.8), 0.03)
		k.use(Color(0.08, 0.08, 0.09), 0, 0.6, 0.3).cyl(c + Vector3(0, 1.05, 0), 0.3, 0.03, 20)
		for i in 7: k.use(Color(0.3, 0.31, 0.32), 0, 0.5, 0.6).box(c + Vector3(-0.61, 0.32 + i * 0.09, 0), Vector3(0.012, 0.05, 0.7), 0.0)
		_solid(c + Vector3(-0.6, 0, -0.45), c + Vector3(0.6, 1.05, 0.45))
	for z in range(-1, gs.z / 2 + 1):
		var cy := int((y + 0.1) / 0.25) + sim.dug
		for x in range(-1, gs.x / 2 + 1): sim.put_fuel(Vector3i(g0.x / 2 + x, cy, g0.z / 2 + z), 0.4, 360.0, 0.65, 1.0)
	_solid(Vector3(origin.x, y - 0.05, origin.z), Vector3(origin.x + size.x, y + 0.15, origin.z + size.y))


func _roof(g0: Vector3i, gs: Vector3i) -> void:
	if site:
		_flat_roof(g0, gs)
		return
	var m := bat("roof")
	var y := fh * floors - 0.02
	var ov := 0.6
	var ridge := size.y * 0.5
	var rh := size.y * 0.5 * 0.52
	var x0 := origin.x - 0.35
	var x1 := origin.x + size.x + 0.35
	var drop := ov * 0.52
	var c := origin + Vector3(0, 0, ridge)
	m.use(plan.roof, 4, 0.95)
	# split each slope into strips so burn-through reads cleanly
	m.quad(Vector3(x0, y - drop, origin.z + size.y + ov), Vector3(x0, y + rh, c.z), Vector3(x1, y + rh, c.z), Vector3(x1, y - drop, origin.z + size.y + ov))
	m.quad(Vector3(x1, y - drop, origin.z - ov), Vector3(x1, y + rh, c.z), Vector3(x0, y + rh, c.z), Vector3(x0, y - drop, origin.z - ov))
	m.use(plan.roof.lightened(0.05), 4, 0.95).tube(Vector3(x0, y + rh, c.z), Vector3(x1, y + rh, c.z), 0.07, 0.07, 8)
	var k := bat("skin")
	k.use(plan.trim, 0, 0.5)
	for x in [x0, x1]:
		for s in [-1, 1]:
			k.tube(Vector3(x, y - drop - 0.06, c.z + s * (ridge + ov)), Vector3(x, y + rh - 0.06, c.z), 0.06, 0.06, 4)
	for s in [-1, 1]: k.box(Vector3(origin.x + size.x * 0.5, y - drop * 0.6, c.z + s * (ridge + 0.3)), Vector3(size.x + 0.6, 0.02, 0.7), 0.0)
	k.use(plan.siding, plan.skin, 0.8)
	for e in [[origin.x - W + 0.01, -1], [origin.x + size.x + W - 0.01, 1]]:
		var a := Vector3(e[0], y, origin.z - 0.1)
		var b := Vector3(e[0], y, origin.z + size.y + 0.1)
		var t := Vector3(e[0], y + rh, c.z)
		# Both faces. The outer one was wound the wrong way round, so from the
		# street it was culled and you looked through the end of the house at the
		# underside of the far slope; the inner one is for when the roof has burnt
		# open and you can see into the loft.
		k.tri(a, t, b)
		k.tri(b, t, a)
	k.use(Color(0.12, 0.12, 0.12), 0, 0.8)
	for e in [origin.x - W, origin.x + size.x + W]:
		for i in 5: k.box(Vector3(e, y + rh * 0.42 + i * 0.09, c.z), Vector3(0.05, 0.05, 0.6), 0.004)
	# chimney
	k.use(Color(0.45, 0.22, 0.16), 3, 0.9).slab(Vector3(origin.x + 1.2, y + rh * 0.3, c.z - 1.5), Vector3(origin.x + 1.95, y + rh + 0.8, c.z - 0.9), 0.01)
	k.use(Color(0.4, 0.39, 0.37), 10, 0.9).slab(Vector3(origin.x + 1.12, y + rh + 0.8, c.z - 1.58), Vector3(origin.x + 2.03, y + rh + 0.9, c.z - 0.82), 0.01)
	# roof covering takes part in the fire once the ceiling below has gone
	for z in range(-1, gs.z / 2 + 1):
		var cy := int((y + rh - absf((z + 0.5) * 0.5 - ridge) * 0.52) / 0.25) + sim.dug
		for x in range(-1, gs.x / 2 + 1):
			for dy in [0, -1]: sim.put_fuel(Vector3i(g0.x / 2 + x, cy + dy, g0.z / 2 + z), 0.35, 370.0, 0.6, 1.0)
	_solid(Vector3(origin.x, y - 0.05, origin.z), Vector3(origin.x + size.x, y + 0.15, origin.z + size.y))


## Fuel on the floor, and what it came out of. The pool is drawn as a run of
## overlapping puddles, never a rectangle, and every cell under it is liquid
## fuel: it lights from a spark, burns for minutes, and water will not hold it.
func _car(c: Dictionary, sd: int) -> void:
	var rn: String = c.get("room", "")
	var y: float = room_named(rn).floor * fh if rn != "" else 0.0
	var p := Props.new()
	p.sim = sim
	p.body = body
	p.pid = 60000 + car_xf.size()
	p.rng.seed = sd * 13 + car_xf.size()
	p.b = bat("room_" + rn if rn != "" else "yard")
	p.t = Transform3D(Basis(Vector3.UP, deg_to_rad(float(c.get("yaw", 0.0)))), origin + Vector3(c.at[0], y + 0.02, c.at[1]))
	p.pid += 1
	p.b.at(p.t)
	p.car(c.get("color", Color(0.16, 0.2, 0.26)), bool(c.get("hot", false)))
	car_xf.append(p.t)


func _spill(sp: Dictionary, sd: int) -> void:
	var rn: String = sp.get("room", "")
	var out: bool = rn == ""
	var r: Dictionary = room_named(rn) if not out else {floor = 0}
	var y: float = r.floor * fh
	var p := Props.new()
	p.sim = sim
	p.body = body
	p.pid = 50000
	p.rng.seed = sd * 31 + 5
	p.b = bat("yard" if out else "room_" + rn)
	for d in sp.get("drums", []):
		p.place(origin + Vector3(d[0], y + 0.02, d[1]), int(d[2]))
		p.drum([Color(0.1, 0.16, 0.3), Color(0.5, 0.06, 0.04), Color(0.1, 0.1, 0.1), Color(0.12, 0.28, 0.16)][p.rng.randi() % 4], bool(d[3]))
	for d in sp.get("cans", []):
		p.place(origin + Vector3(d[0], y + 0.02, d[1]), int(d[2]))
		p.jerrycan()
	var a: Array = sp.at
	var lo := Vector2(a[0], a[1])
	var hi := Vector2(a[2], a[3])
	var m := bat("yard" if out else "room_" + rn)
	m.at(Transform3D.IDENTITY)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 17 + 3
	var n := int(clampf((hi.x - lo.x) * (hi.y - lo.y) * 1.6, 6, 26))
	for i in n:
		var c := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		var rad := minf(rng.randf_range(0.35, 0.8), minf(minf(c.x - lo.x, hi.x - c.x), minf(c.y - lo.y, hi.y - c.y)) + 0.3)
		if rad < 0.2: continue
		# wet, near black, with the faint colours fuel has on concrete
		m.use(Color(0.035, 0.03, 0.04).lerp(Color(0.06, 0.045, 0.09), rng.randf()), 0, 0.04, 0.35)
		m.cyl(origin + Vector3(c.x, y + 0.023 + i * 0.0006, c.y), rad, 0.004, 22)
		sim.fuel_box(origin + Vector3(c.x - rad * 0.8, y, c.y - rad * 0.8), origin + Vector3(c.x + rad * 0.8, y + 0.25, c.y + rad * 0.8), 0.95, 70.0, 1.0, 0.25)


func _furnish(which: String, sd: int) -> void:
	var p := Props.new()
	p.sim = sim
	p.body = body
	p.rng.seed = sd
	var go := func(room: String, x: float, z: float, turns: int) -> void:
		var r := room_named(room)
		p.b = bat("room_" + room)
		p.place(origin + Vector3(x, r.floor * fh + 0.02, z), turns)
	# turns: 0 faces +z, 1 faces -x, 2 faces -z, 3 faces +x
	if which == "two_storey":
		go.call("living", 0.6, 7.5, 3); p.sofa(2.1)
		go.call("living", 2.6, 9.4, 2); p.sofa(1.0)
		go.call("living", 1.95, 7.5, 1); p.rug(2.6, 1.9, Color(0.4, 0.14, 0.1)); p.coffee_table()
		go.call("living", 5.18, 6.0, 1); p.tv()
		go.call("living", 0.75, 5.28, 0); p.bookcase(1.1)
		go.call("living", 4.9, 9.42, 0); p.plant()
		go.call("living", 2.75, 9.92, 2); p.curtains(2.0, 1.25, 0.75)
		go.call("living", 4.6, 5.09, 0); p.picture()
		go.call("hall", 5.75, 5.6, 3); p.nightstand(true)
		go.call("hall", 5.59, 4.6, 3); p.picture()
		go.call("dining", 2.7, 2.6, 0); p.rug(2.8, 2.2, Color(0.2, 0.26, 0.32)); p.dining(4)
		go.call("dining", 5.2, 3.7, 1); p.bookcase(1.2, 1.6)
		go.call("dining", 0.5, 4.42, 0); p.plant()
		go.call("dining", 2.75, 0.09, 0); p.curtains(2.0, 1.25, 0.75)
		go.call("kitchen", 7.0, 0.42, 0); p.counter(1.9, true)
		go.call("kitchen", 9.55, 2.92, 2); p.counter(0.8); p.wall_cabinet(0.8)
		go.call("kitchen", 8.76, 3.05, 2); p.stove(); p.hood()
		go.call("kitchen", 7.95, 3.03, 2); p.fridge()
		go.call("laundry", 11.0, 0.45, 0); p.washer()
		go.call("laundry", 13.4, 0.42, 0); p.counter(1.0, true)
		go.call("laundry", 13.6, 2.6, 1); p.boxes()
		if not cars.any(func(c): return c.get("room", "") == "garage"):
			go.call("garage", 11.6, 6.9, 0); p.car(Color(0.12, 0.19, 0.3))
		go.call("garage", 10.1, 3.95, 0); p.workbench()
		go.call("garage", 8.95, 7.4, 3); p.bookcase(1.6, 1.8)
		go.call("garage", 13.6, 5.2, 1); p.boxes()
		go.call("main bedroom", 1.25, 7.5, 3); p.bed(1.7, Color(0.24, 0.32, 0.42))
		go.call("main bedroom", 0.4, 6.3, 3); p.nightstand()
		go.call("main bedroom", 0.4, 8.75, 3); p.nightstand()
		go.call("main bedroom", 2.2, 5.42, 0); p.wardrobe(1.8)
		go.call("main bedroom", 5.12, 8.6, 1); p.dresser(1.2)
		go.call("main bedroom", 2.6, 7.5, 0); p.rug(2.2, 2.6, Color(0.5, 0.46, 0.4))
		go.call("main bedroom", 2.75, 9.92, 2); p.curtains(2.0, 1.25, 0.75)
		go.call("landing", 6.05, 9.45, 3); p.plant()
		go.call("landing", 5.59, 8.2, 3); p.picture()
		go.call("back bedroom", 1.3, 2.5, 3); p.bed(1.4, Color(0.42, 0.24, 0.18))
		go.call("back bedroom", 0.4, 1.35, 3); p.nightstand()
		go.call("back bedroom", 4.6, 0.5, 0); p.desk()
		go.call("back bedroom", 1.6, 4.6, 2); p.wardrobe(1.4)
		go.call("back bedroom", 2.75, 0.09, 0); p.curtains(1.5, 1.25, 0.75)
		go.call("bathroom", 7.45, 0.55, 0); p.bath()
		go.call("bathroom", 5.95, 1.2, 3); p.toilet()
		go.call("bathroom", 8.1, 2.4, 1); p.basin()
		go.call("nursery", 11.2, 0.55, 0); p.crib()
		go.call("nursery", 13.5, 3.5, 1); p.dresser(1.0)
		go.call("nursery", 10.6, 4.0, 2); p.toys()
		go.call("nursery", 11.2, 2.4, 0); p.rug(2.4, 1.8, Color(0.55, 0.5, 0.36))
		go.call("nursery", 11.25, 0.09, 0); p.curtains(1.5, 1.25, 0.75)
		go.call("kids' room", 9.2, 8.85, 2); p.bed(1.0, Color(0.2, 0.42, 0.44))
		go.call("kids' room", 13.35, 8.85, 2); p.bed(1.0, Color(0.6, 0.34, 0.14))
		go.call("kids' room", 12.3, 4.95, 0); p.bookcase(1.2, 1.3)
		go.call("kids' room", 11.2, 6.4, 0); p.rug(2.2, 1.8, Color(0.25, 0.36, 0.5)); p.toys()
		go.call("kids' room", 13.72, 5.6, 1); p.dresser(1.0)
		go.call("kids' room", 11.25, 9.92, 2); p.curtains(2.0, 1.25, 0.75)
	elif Sites.has(which):
		Sites.furnish(self, which, p, go)
	elif which == "terrace":
		# ground: front room, back room knocked through to it, kitchen behind
		go.call("living", 0.55, 8.8, 3); p.sofa(1.8)
		go.call("living", 1.9, 8.8, 1); p.rug(2.2, 1.7, Color(0.36, 0.16, 0.12)); p.coffee_table()
		go.call("living", 4.18, 7.7, 1); p.tv()
		go.call("living", 0.62, 10.75, 2); p.bookcase(1.0)
		go.call("living", 3.6, 10.47, 2); p.sofa(1.0)
		go.call("living", 0.35, 6.85, 0); p.plant()
		go.call("living", 2.25, 10.9, 2); p.curtains(1.8, 1.2, 0.75)
		go.call("living", 0.1, 7.6, 3); p.picture()
		go.call("dining", 2.2, 4.8, 0); p.rug(2.4, 1.9, Color(0.22, 0.26, 0.3)); p.dining(4)
		go.call("dining", 0.33, 4.8, 3); p.dresser(1.2)
		go.call("dining", 4.25, 3.75, 1); p.bookcase(0.9, 1.5)
		go.call("dining", 0.1, 3.6, 3); p.picture()
		go.call("kitchen", 1.27, 0.41, 0); p.counter(2.3, true)
		go.call("kitchen", 2.82, 0.41, 0); p.stove(); p.hood()
		go.call("kitchen", 0.46, 1.6, 3); p.fridge()
		go.call("kitchen", 2.95, 2.59, 2); p.counter(1.4); p.wall_cabinet(1.4)
		go.call("cloakroom", 6.4, 0.4, 0); p.toilet()
		go.call("cloakroom", 6.59, 1.4, 1); p.basin()
		go.call("hall", 6.71, 9.6, 1); p.nightstand(true)
		go.call("hall", 4.6, 7.6, 3); p.picture()
		go.call("hall", 4.6, 3.4, 3); p.picture()
		# first floor
		go.call("main bedroom", 1.15, 9.2, 3); p.bed(1.55, Color(0.3, 0.34, 0.44))
		go.call("main bedroom", 0.29, 8.05, 3); p.nightstand()
		go.call("main bedroom", 0.29, 10.35, 3); p.nightstand()
		go.call("main bedroom", 1.2, 6.88, 0); p.wardrobe(1.3)
		go.call("main bedroom", 4.17, 9.6, 1); p.dresser(1.0)
		go.call("main bedroom", 3.0, 9.2, 0); p.rug(1.4, 2.2, Color(0.5, 0.46, 0.4))
		go.call("main bedroom", 2.25, 10.9, 2); p.curtains(1.6, 1.1, 0.8)
		go.call("back bedroom", 1.3, 4.15, 0); p.bed(1.3, Color(0.42, 0.3, 0.26))
		go.call("back bedroom", 0.33, 5.8, 3); p.dresser(0.9)
		go.call("back bedroom", 3.1, 6.09, 2); p.desk()
		go.call("box room", 1.15, 0.75, 3); p.bed(1.0, Color(0.34, 0.36, 0.3))
		go.call("box room", 1.0, 2.65, 2); p.boxes()
		go.call("box room", 2.6, 2.75, 2); p.bookcase(0.9, 1.4)
		go.call("bathroom", 5.75, 10.52, 2); p.bath()
		go.call("bathroom", 6.57, 9.3, 1); p.toilet()
		go.call("landing", 6.75, 1.5, 1); p.bookcase(0.9, 1.4)
		go.call("landing", 4.85, 0.4, 0); p.plant()
		go.call("landing", 4.6, 3.2, 3); p.picture()
		# top floor
		go.call("kids' room", 1.15, 9.6, 3); p.bed(1.0, Color(0.26, 0.4, 0.5))
		go.call("kids' room", 3.0, 8.2, 0); p.rug(2.0, 1.6, Color(0.25, 0.36, 0.5)); p.toys()
		go.call("kids' room", 1.2, 6.83, 0); p.dresser(0.9)
		go.call("kids' room", 3.6, 10.59, 2); p.desk()
		go.call("kids' room", 4.25, 9.6, 1); p.bookcase(1.0, 1.3)
		go.call("kids' room", 2.25, 10.9, 2); p.curtains(1.4, 1.0, 0.8)
		go.call("nursery", 1.4, 3.46, 0); p.crib()
		go.call("nursery", 0.33, 5.6, 3); p.dresser(1.0)
		go.call("nursery", 2.6, 5.95, 2); p.sofa(1.0)
		go.call("nursery", 2.6, 4.6, 0); p.rug(1.9, 1.5, Color(0.55, 0.5, 0.36)); p.toys()
		go.call("den", 1.4, 0.41, 0); p.desk()
		go.call("den", 1.6, 2.75, 2); p.bookcase(1.5)
		go.call("den", 0.55, 1.6, 3); p.sofa(1.0)
		go.call("top landing", 6.65, 1.5, 1); p.boxes()
		go.call("store", 6.75, 9.9, 1); p.bookcase(1.2, 1.8)
		go.call("store", 4.82, 10.2, 3); p.tubs(3)
	elif which == "cellar":
		go.call("living", 0.55, 6.9, 3); p.sofa(2.0)
		go.call("living", 2.4, 6.9, 1); p.rug(2.4, 1.8, Color(0.38, 0.18, 0.14)); p.coffee_table()
		go.call("living", 5.18, 5.95, 1); p.tv()
		go.call("living", 1.2, 9.45, 2); p.sofa(1.0)
		go.call("living", 4.5, 9.75, 2); p.bookcase(1.1)
		go.call("living", 0.35, 9.6, 0); p.plant()
		go.call("living", 2.75, 9.9, 2); p.curtains(2.0, 1.2, 0.8)
		go.call("hall", 7.21, 8.6, 1); p.nightstand(true)
		go.call("hall", 5.6, 9.0, 3); p.picture()
		go.call("bedroom", 10.85, 7.6, 1); p.bed(1.6, Color(0.3, 0.36, 0.44))
		go.call("bedroom", 11.71, 6.45, 1); p.nightstand()
		go.call("bedroom", 11.71, 8.75, 1); p.nightstand()
		go.call("bedroom", 7.88, 8.6, 3); p.wardrobe(1.4)
		go.call("bedroom", 9.75, 9.67, 2); p.dresser(1.1)
		go.call("bedroom", 9.2, 7.6, 0); p.rug(1.4, 2.2, Color(0.46, 0.42, 0.38))
		go.call("bedroom", 9.75, 9.9, 2); p.curtains(1.8, 1.2, 0.8)
		go.call("kitchen", 1.25, 0.41, 0); p.counter(2.2, true)
		go.call("kitchen", 2.75, 0.41, 0); p.stove(); p.hood()
		go.call("kitchen", 0.46, 1.5, 3); p.fridge()
		go.call("kitchen", 2.2, 2.9, 0); p.dining(4)
		go.call("kitchen", 4.09, 1.65, 1); p.counter(1.0); p.wall_cabinet(1.0)
		go.call("back hall", 4.83, 1.2, 3); p.dresser(0.9)
		go.call("back hall", 4.6, 4.2, 3); p.picture()
		go.call("bathroom", 11.52, 1.25, 1); p.bath()
		go.call("bathroom", 9.6, 0.4, 0); p.toilet()
		go.call("bathroom", 10.2, 2.09, 2); p.basin()
		go.call("study", 9.2, 2.91, 0); p.desk()
		go.call("study", 8.25, 4.0, 3); p.bookcase(1.4)
		go.call("study", 11.45, 3.45, 1); p.sofa(1.0)
		# below
		go.call("furnace room", 3.5, 0.5, 0); p.furnace()
		go.call("furnace room", 2.3, 0.42, 0); p.water_heater()
		go.call("furnace room", 0.35, 1.2, 3); p.boxes()
		go.call("furnace room", 0.4, 3.9, 3); p.tubs(3)
		go.call("workshop", 0.4, 7.5, 3); p.workbench()
		go.call("workshop", 1.7, 5.25, 0); p.bookcase(1.4, 1.8)
		go.call("workshop", 2.4, 9.55, 2); p.stacks(1.1)
		go.call("cellar", 4.85, 5.6, 3); p.boxes()
		go.call("cellar", 5.2, 9.6, 2); p.tubs(3)
		go.call("cellar", 4.75, 0.9, 3); p.bookcase(1.2, 1.8)
		go.call("laundry", 8.8, 5.4, 0); p.washer()
		go.call("laundry", 11.68, 8.2, 1); p.tubs(3)
		go.call("laundry", 10.4, 9.59, 2); p.counter(1.2, true)
		go.call("coal store", 9.0, 0.37, 0); p.boxes()
		go.call("coal store", 11.2, 1.4, 0); p.heap(1.1, 0.9)
		go.call("coal store", 11.6, 3.6, 1); p.stacks(1.2)
	else:
		go.call("living", 2.7, 8.42, 2); p.sofa(2.1)
		go.call("living", 0.62, 6.7, 3); p.sofa(1.0)
		go.call("living", 2.7, 6.9, 0); p.rug(2.6, 1.9, Color(0.22, 0.3, 0.3)); p.coffee_table()
		go.call("living", 4.35, 4.35, 0); p.tv()
		go.call("living", 0.75, 4.28, 0); p.bookcase(1.1)
		go.call("living", 5.42, 6.4, 1); p.plant()
		go.call("living", 2.25, 8.92, 2); p.curtains(2.0, 1.25, 0.75)
		go.call("kitchen", 3.0, 0.42, 0); p.counter(1.9, true)
		go.call("kitchen", 4.35, 0.42, 0); p.stove(); p.hood()
		go.call("kitchen", 5.35, 0.42, 0); p.counter(1.1); p.wall_cabinet(1.1)
		go.call("kitchen", 1.6, 0.45, 0); p.fridge()
		go.call("kitchen", 4.5, 2.6, 0); p.dining(4)
		go.call("kitchen", 0.42, 3.4, 3); p.bookcase(0.8, 1.6)
		go.call("bathroom", 7.25, 0.55, 0); p.bath()
		go.call("bathroom", 6.45, 2.0, 3); p.toilet()
		go.call("bathroom", 8.1, 2.4, 1); p.basin()
		go.call("back bedroom", 12.6, 2.0, 1); p.bed(1.6, Color(0.36, 0.2, 0.16))
		go.call("back bedroom", 13.6, 0.7, 1); p.nightstand()
		go.call("back bedroom", 13.6, 3.3, 1); p.nightstand()
		go.call("back bedroom", 8.92, 1.2, 3); p.dresser(1.2)
		go.call("back bedroom", 12.6, 3.62, 2); p.wardrobe(1.3)
		go.call("back bedroom", 11.25, 0.09, 0); p.curtains(2.0, 1.25, 0.75)
		go.call("den", 8.9, 7.6, 1); p.desk()
		go.call("den", 6.28, 7.6, 3); p.bookcase(1.6)
		go.call("den", 8.8, 6.1, 0); p.sofa(1.0)
		go.call("den", 7.7, 7.1, 0); p.rug(1.8, 1.6, Color(0.4, 0.2, 0.12))
		go.call("den", 7.75, 8.92, 2); p.curtains(1.5, 1.25, 0.75)
		go.call("front bedroom", 11.4, 7.85, 2); p.bed(1.5, Color(0.26, 0.34, 0.42))
		go.call("front bedroom", 10.25, 8.55, 2); p.nightstand()
		go.call("front bedroom", 13.67, 6.15, 1); p.dresser(1.0)
		go.call("front bedroom", 9.92, 6.5, 3); p.wardrobe(1.3)
		go.call("front bedroom", 11.75, 8.92, 2); p.curtains(2.0, 1.25, 0.75)


func set_power(on: bool) -> void:
	power_on = on
	Looks.surf.set_shader_parameter("power", 1.0 if on else 0.0)
	for l in lamps: sim.set_lamp(l[0], LAMP * l[2] if on else Color.BLACK)


func _process(_dt: float) -> void:
	var step := sim.clock - _tick
	if step < 0.5: return
	_tick = sim.clock
	if power_on:
		for l in lamps:
			if l[2] > 0.0 and sim.sample(l[0]).t > 170.0:
				l[2] = maxf(0.0, l[2] - step * 0.12)
				sim.set_lamp(l[0], LAMP * l[2] * (0.4 + 0.6 * randf()))
	# ceiling burn-through opens the top storey to the roof
	var g0 := sim.cell(origin + Vector3(0.01, 0.01, 0.01))
	if hold_ceiling: return
	var top := fh * floors
	for z in int(size.y):
		for x in int(size.x):
			var i := z * int(size.x) + x
			if ceil_heat[i] < 0.0: continue
			var s := sim.sample(origin + Vector3(x + 0.5, top - 0.3, z + 0.5))
			if s.ts > 480.0 or s.t > 560.0: ceil_heat[i] += step
			if ceil_heat[i] > 75.0 + float((x * 7 + z * 13) % 40):
				ceil_heat[i] = -1.0
				vents += 1
				var c := g0 + Vector3i(x * 4, fc * floors, z * 4)   # g0 here is at street level
				sim.set_faces(1, c, c + Vector3i(4, 0, 4), 0.85)

## Everything the family never threw away. It is fuel, and it is in your way.
##
## Piles go along the walls first, the way they really accumulate. Each one is
## tried against the room before it is put down: it has to sit inside the
## walls, clear of every doorway and of the stair, off the furniture and off
## the last pile, and not stand in front of a window it would cover. A pile
## that fails any of that is not placed, so a hoarded room is slow, never shut.
func _clutter(sd: int) -> void:
	var p := Props.new()
	p.sim = sim
	p.body = body
	p.pid = 100000
	p.rng.seed = sd * 7919 + 13
	# what is already standing, as boxes in house coordinates: [lo, hi]
	var taken: Array = []
	for c in body.get_children():
		if not (c is CollisionShape3D and c.has_meta("pid") and c.shape is BoxShape3D): continue
		var half: Vector3 = c.shape.size * 0.5
		var bx: Basis = c.transform.basis
		var ext := Vector3(absf(bx.x.x) * half.x + absf(bx.z.x) * half.z, half.y, absf(bx.x.z) * half.x + absf(bx.z.z) * half.z)
		taken.append([c.position - origin - ext, c.position - origin + ext])
	# where nothing may stand: a body's depth either side of every way through
	var keep: Array = []
	for o in plan.openings:
		var y: float = float(o[1]) * fh
		var w: float = float(o[5]) * 0.5 + 0.05
		var tall: bool = o[0] != "window"
		var deep := 0.95 if tall else 0.6
		var lo := Vector3(float(o[3]) - deep, y + (0.0 if tall else float(o[6]) + 0.25), float(o[4]) - w)
		var hi := Vector3(float(o[3]) + deep, y + (2.0 if tall else float(o[6]) + float(o[7])), float(o[4]) + w)
		if o[2] == 2:
			lo = Vector3(float(o[4]) - w, lo.y, float(o[3]) - deep)
			hi = Vector3(float(o[4]) + w, hi.y, float(o[3]) + deep)
		keep.append([lo, hi])
	if plan.stairs.size.x > 0.0: # nobody blocks their own stairs, at either end or alongside
		var st: Rect2 = (plan.stairs as Rect2).grow_individual(1.6, 1.4, 0.1, 1.4)
		keep.append([Vector3(st.position.x, -below * fh, st.position.y), Vector3(st.end.x, floors * fh, st.end.y)])
	var hits := func(lo: Vector3, hi: Vector3, set: Array, grow: float) -> bool:
		for b in set:
			if lo.x < b[1].x + grow and hi.x > b[0].x - grow and lo.z < b[1].z + grow and hi.z > b[0].z - grow and lo.y < b[1].y and hi.y > b[0].y: return true
		return false
	for r in rooms:
		var rc: Rect2 = r.rect
		var area: float = rc.size.x * rc.size.y
		if r.name in ["hall", "landing", "top landing", "back hall"]: area *= 0.4   # you still have to get down the hall
		# Things pile up where things are kept. A tidy family's boxes are in the
		# garage and the cellar, not beside the television; it takes a hoarder
		# to fill the rooms people live in, and the bathroom goes last of all.
		var kept: bool = r.name in ["garage", "store", "box room", "cellar", "coal store", "laundry", "furnace room", "workshop", "den", "study"]
		var share := 1.0 if kept else clampf((clutter - 0.34) / 0.36, 0.0, 1.0)
		if r.name in ["bathroom", "cloakroom"]: share = clampf((clutter - 0.6) / 0.3, 0.0, 0.5)
		var want := int(round(area * clutter * 0.3 * share))
		var put := 0
		var tries := 0
		var y0: float = r.floor * fh
		# The room as a grid of places a body's centre can be, a tenth of a metre
		# apart. Every way in and out has to stay joined to every other across it.
		var g0 := rc.position + Vector2(T + WAY, T + WAY)
		var gw := maxi(1, int((rc.size.x - 2.0 * (T + WAY)) / 0.1) + 1)
		var gh := maxi(1, int((rc.size.y - 2.0 * (T + WAY)) / 0.1) + 1)
		var grid := PackedByteArray()
		grid.resize(gw * gh)
		for bx in taken:
			if bx[0].y < y0 + 1.7 and bx[1].y > y0 + 0.08: _block(grid, gw, gh, g0, bx[0], bx[1])
		if plan.stairs.size.x > 0.0:
			var well: Rect2 = plan.stairs
			_block(grid, gw, gh, g0, Vector3(well.position.x, 0, well.position.y) - Vector3(WAY, 0, WAY) * 0.5, Vector3(well.end.x, 0, well.end.y) - Vector3(WAY, 0, WAY) * 0.5)
		var ways := PackedInt32Array()
		for o in plan.openings:
			if o[0] == "window" or int(o[1]) != r.floor: continue
			var at := Vector2(float(o[3]), float(o[4])) if o[2] == 0 else Vector2(float(o[4]), float(o[3]))
			if not rc.grow(0.05).has_point(at): continue
			ways.append(_cell(grid, gw, gh, g0, at))
		for f in flights:
			for e in f:
				var at := Vector2(e.x - origin.x, e.z - origin.z)
				if absf(e.y - y0) < 0.4 and rc.has_point(at): ways.append(_cell(grid, gw, gh, g0, at))
		var need := _joined(grid, gw, gh, ways)
		while put < want and tries < want * 24 + 40:
			tries += 1
			# what it is, and so how big, before where
			var kind := p.rng.randi() % 3
			var turns := p.rng.randi() % 4
			var a := p.rng.randf_range(0.7, 1.1)
			var b := p.rng.randf_range(0.6, 1.2)
			var n := 2 + p.rng.randi() % 3
			var hx := 0.26
			var hz := 0.22
			var top := b
			match kind:
				0:
					hx = a * 0.55; hz = a * 0.45; top = minf(p.rng.randf_range(0.6, 1.1), 0.85)
				2:
					hx = 0.3; top = 0.34 * n
			if turns % 2 == 1:
				var sw := hx
				hx = hz
				hz = sw
			var q: Vector2
			if p.rng.randf() < (0.75 if clutter > 0.55 else 1.0): # against a wall, its back to it
				match p.rng.randi() % 4:
					0: q = Vector2(rc.position.x + rc.size.x * p.rng.randf(), rc.position.y + T + hz + 0.03)
					1: q = Vector2(rc.position.x + rc.size.x * p.rng.randf(), rc.end.y - T - hz - 0.03)
					2: q = Vector2(rc.position.x + T + hx + 0.03, rc.position.y + rc.size.y * p.rng.randf())
					_: q = Vector2(rc.end.x - T - hx - 0.03, rc.position.y + rc.size.y * p.rng.randf())
			else:
				q = Vector2(rc.position.x + rc.size.x * p.rng.randf_range(0.2, 0.8), rc.position.y + rc.size.y * p.rng.randf_range(0.2, 0.8))
			var lo := Vector3(q.x - hx, y0 + 0.02, q.y - hz)
			var hi := Vector3(q.x + hx, y0 + 0.02 + top, q.y + hz)
			if lo.x < rc.position.x + T + 0.02 or hi.x > rc.end.x - T - 0.02 or lo.z < rc.position.y + T + 0.02 or hi.z > rc.end.y - T - 0.02: continue
			if hits.call(lo, hi, keep, 0.0) or hits.call(lo, hi, taken, 0.12): continue
			var was := grid.duplicate()
			_block(grid, gw, gh, g0, lo, hi)
			if _joined(grid, gw, gh, ways) != need: # it would shut somebody in: not there
				grid = was
				continue
			taken.append([lo, hi])
			put += 1
			p.b = bat("room_" + r.name)
			p.place(origin + Vector3(q.x, y0 + 0.02, q.y), turns)
			match kind:
				0: p.heap(a, top)
				1: p.stacks(b)
				_: p.tubs(n)


## Half the width a firefighter in kit needs to get through, with a little over.
const WAY := 0.36


## Marks the cells a body's centre cannot be because of a box from lo to hi.
func _block(grid: PackedByteArray, gw: int, gh: int, g0: Vector2, lo: Vector3, hi: Vector3) -> void:
	var x0 := maxi(0, int(ceil((lo.x - WAY - g0.x) / 0.1)))
	var x1 := mini(gw - 1, int(floor((hi.x + WAY - g0.x) / 0.1)))
	var z0 := maxi(0, int(ceil((lo.z - WAY - g0.y) / 0.1)))
	var z1 := mini(gh - 1, int(floor((hi.z + WAY - g0.y) / 0.1)))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1): grid[z * gw + x] = 1


## The free cell nearest a point, or -1 when there is none within arm's reach.
func _cell(grid: PackedByteArray, gw: int, gh: int, g0: Vector2, at: Vector2) -> int:
	var cx := clampi(int(round((at.x - g0.x) / 0.1)), 0, gw - 1)
	var cz := clampi(int(round((at.y - g0.y) / 0.1)), 0, gh - 1)
	for ring in 6:
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring: continue
				var x := cx + dx
				var z := cz + dz
				if x >= 0 and z >= 0 and x < gw and z < gh and grid[z * gw + x] == 0: return z * gw + x
	return -1


## Which of the ways in and out can be walked to from the first one: one bit each.
func _joined(grid: PackedByteArray, gw: int, gh: int, ways: PackedInt32Array) -> int:
	var first := -1
	for w in ways:
		if w >= 0 and grid[w] == 0:
			first = w
			break
	if first < 0: return 0
	var seen := grid.duplicate()
	var todo := PackedInt32Array([first])
	seen[first] = 2
	while not todo.is_empty():
		var c := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		var x := c % gw
		if x > 0 and seen[c - 1] == 0:
			seen[c - 1] = 2; todo.append(c - 1)
		if x < gw - 1 and seen[c + 1] == 0:
			seen[c + 1] = 2; todo.append(c + 1)
		if c >= gw and seen[c - gw] == 0:
			seen[c - gw] = 2; todo.append(c - gw)
		if c + gw < seen.size() and seen[c + gw] == 0:
			seen[c + gw] = 2; todo.append(c + gw)
	var out := 0
	for i in ways.size():
		if ways[i] >= 0 and seen[ways[i]] == 2: out |= 1 << i
	return out
