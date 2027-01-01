class_name Sites
extends RefCounted
## Public buildings: a school, a cottage hospital, a shopping arcade. Bigger
## than any house and laid out the way such places are: a corridor with rooms
## off it, exits at the ends, plant at the back.
##
## The same rules as the houses: every wall on a 0.5 m line, every storey a
## whole number of cells. Each is too big for the usual fire grid, so each
## says how big a grid it needs and where its corner goes. The front wall of
## all three stands on z = 5 in the street, so the corner is worked out from
## the size: two metres of air either side, two and a half behind and in front.


static func has(which: String) -> bool:
	return which in ["school", "hospital", "arcade"]


static func _grid(size: Vector2, cells_y := 28) -> Dictionary:
	var n := Vector3i(int(ceil((size.x + 4.0) * 2.0 / 4.0)) * 4, cells_y, int(ceil((size.y + 5.0) * 2.0 / 4.0)) * 4)
	return {grid = n, grid_at = Vector3(-size.x * 0.5 - 2.0, 0.0, 5.0 - size.y - 2.5)}


static func plans() -> Dictionary:
	var out := {}
	# ------------------------------------------------------------------ the school
	# Two storeys. The entrance hall is in the middle with the stair in it; a
	# corridor runs each way from it on both floors, classrooms to the front,
	# everything else to the back. Fire exits at both ends of the ground floor.
	var cream := Color(0.78, 0.74, 0.6)
	var corr := Color(0.66, 0.7, 0.66)
	var school := {
		size = Vector2(24, 12), floors = 2, site = true, sign = "MILLBROOK PRIMARY SCHOOL", sign_color = Color(0.07, 0.2, 0.16),
		siding = Color(0.5, 0.27, 0.2), skin = 3, trim = Color(0.86, 0.85, 0.8), roof = Color(0.16, 0.16, 0.17), door = Color(0.08, 0.26, 0.2),
		plant = [[6.0, 2.0], [18.0, 2.0]],
		rooms = [
			["hall", 0, Rect2(10, 4, 4, 8), Color(0.74, 0.72, 0.64), "tile"],
			["west corridor", 0, Rect2(0, 4, 10, 2), corr, "tile"],
			["east corridor", 0, Rect2(14, 4, 10, 2), corr, "tile"],
			["classroom 1", 0, Rect2(0, 6, 5, 6), cream, "carpet"],
			["classroom 2", 0, Rect2(5, 6, 5, 6), Color(0.62, 0.7, 0.74), "carpet"],
			["classroom 3", 0, Rect2(14, 6, 5, 6), Color(0.74, 0.68, 0.56), "carpet"],
			["classroom 4", 0, Rect2(19, 6, 5, 6), Color(0.66, 0.72, 0.62), "carpet"],
			["kitchen", 0, Rect2(0, 0, 4, 4), Color(0.74, 0.75, 0.72), "tile"],
			["dining hall", 0, Rect2(4, 0, 6, 4), Color(0.72, 0.66, 0.52), "wood"],
			["office", 0, Rect2(10, 0, 4, 4), Color(0.6, 0.64, 0.68), "carpet"],
			["staff room", 0, Rect2(14, 0, 4, 4), Color(0.64, 0.58, 0.5), "carpet"],
			["toilets", 0, Rect2(18, 0, 3, 4), Color(0.6, 0.7, 0.72), "tile"],
			["boiler room", 0, Rect2(21, 0, 3, 4), Color(0.56, 0.56, 0.54), "concrete"],
			["landing", 1, Rect2(10, 4, 4, 8), Color(0.74, 0.72, 0.64), "carpet"],
			["upper west corridor", 1, Rect2(0, 4, 10, 2), corr, "carpet"],
			["upper east corridor", 1, Rect2(14, 4, 10, 2), corr, "carpet"],
			["classroom 5", 1, Rect2(0, 6, 5, 6), Color(0.7, 0.66, 0.74), "carpet"],
			["classroom 6", 1, Rect2(5, 6, 5, 6), cream, "carpet"],
			["art room", 1, Rect2(14, 6, 5, 6), Color(0.8, 0.78, 0.72), "wood"],
			["science room", 1, Rect2(19, 6, 5, 6), Color(0.68, 0.74, 0.76), "tile"],
			["library", 1, Rect2(0, 0, 10, 4), Color(0.58, 0.5, 0.4), "carpet"],
			["music room", 1, Rect2(10, 0, 4, 4), Color(0.6, 0.5, 0.5), "carpet"],
			["computer room", 1, Rect2(14, 0, 5, 4), Color(0.62, 0.66, 0.72), "carpet"],
			["store", 1, Rect2(19, 0, 5, 4), Color(0.6, 0.6, 0.57), "wood"],
		],
		# type, floor, axis, plane, centre, width, sill, height, extra
		openings = [
			["door", 0, 2, 12, 11.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 12, 12.5, 1.0, 0, 2.0, "exterior"],
			["door", 0, 0, 0, 5.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 0, 24, 5.0, 1.0, 0, 2.0, "exterior"],
			["door", 0, 2, 0, 1.0, 1.0, 0, 2.0, "exterior"],
			["arch", 0, 0, 10, 5.0, 1.5, 0, 2.25, ""], ["arch", 0, 0, 14, 5.0, 1.5, 0, 2.25, ""],
			["door", 0, 2, 6, 2.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 6, 7.5, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 6, 16.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 6, 21.5, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 4, 2.0, 1.0, 0, 2.0, "interior"], ["arch", 0, 2, 4, 7.0, 2.0, 0, 2.25, ""],
			["door", 0, 0, 4, 2.0, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 4, 12.0, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 4, 16.0, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 4, 19.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 4, 22.5, 1.0, 0, 2.0, "interior"],
			["window", 0, 2, 12, 2.5, 2.5, 0.75, 1.25, ""], ["window", 0, 2, 12, 7.5, 2.5, 0.75, 1.25, ""],
			["window", 0, 2, 12, 16.5, 2.5, 0.75, 1.25, ""], ["window", 0, 2, 12, 21.5, 2.5, 0.75, 1.25, ""],
			["window", 0, 0, 0, 9.0, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 24, 9.0, 2.0, 0.75, 1.25, ""],
			["window", 0, 2, 0, 2.5, 1.0, 1.0, 1.0, ""], ["window", 0, 2, 0, 5.5, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 0, 8.5, 1.5, 0.75, 1.25, ""],
			["window", 0, 2, 0, 12.0, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 0, 16.0, 1.5, 0.75, 1.25, ""],
			["window", 0, 2, 0, 20.5, 0.75, 1.25, 0.75, ""], ["window", 0, 0, 24, 2.0, 1.0, 1.25, 0.75, ""],
			["arch", 1, 0, 10, 5.0, 1.5, 0, 2.25, ""], ["arch", 1, 0, 14, 5.0, 1.5, 0, 2.25, ""],
			["door", 1, 2, 6, 2.5, 1.0, 0, 2.0, "interior"], ["door", 1, 2, 6, 7.5, 1.0, 0, 2.0, "interior"],
			["door", 1, 2, 6, 16.5, 1.0, 0, 2.0, "interior"], ["door", 1, 2, 6, 21.5, 1.0, 0, 2.0, "interior"],
			["door", 1, 2, 4, 3.0, 1.0, 0, 2.0, "interior"], ["door", 1, 2, 4, 8.0, 1.0, 0, 2.0, "interior"],
			["door", 1, 2, 4, 12.0, 1.0, 0, 2.0, "interior"], ["door", 1, 2, 4, 16.0, 1.0, 0, 2.0, "interior"],
			["door", 1, 2, 4, 21.5, 1.0, 0, 2.0, "interior"],
			["window", 1, 2, 12, 2.5, 2.5, 0.75, 1.25, ""], ["window", 1, 2, 12, 7.5, 2.5, 0.75, 1.25, ""],
			["window", 1, 2, 12, 11.5, 2.0, 0.75, 1.25, ""],
			["window", 1, 2, 12, 16.5, 2.5, 0.75, 1.25, ""], ["window", 1, 2, 12, 21.5, 2.5, 0.75, 1.25, ""],
			["window", 1, 0, 0, 9.0, 2.0, 0.75, 1.25, ""], ["window", 1, 0, 24, 9.0, 2.0, 0.75, 1.25, ""],
			["window", 1, 0, 0, 5.0, 1.0, 0.75, 1.25, ""], ["window", 1, 0, 24, 5.0, 1.0, 0.75, 1.25, ""],
			["window", 1, 2, 0, 2.5, 2.0, 0.75, 1.25, ""], ["window", 1, 2, 0, 7.5, 2.0, 0.75, 1.25, ""],
			["window", 1, 2, 0, 12.0, 1.5, 0.75, 1.25, ""], ["window", 1, 2, 0, 16.5, 2.0, 0.75, 1.25, ""],
		],
		stairs = Rect2(13.0, 6.5, 1.0, 3.75),
	}
	school.merge(_grid(school.size))
	out["school"] = school
	# ---------------------------------------------------------------- the hospital
	# One storey. A corridor the whole length of it: the wards, a side room,
	# reception and the nurses to the front; the day room, treatment, sluice,
	# oxygen, kitchen, linen and plant to the back. The people in the beds
	# cannot get up.
	var pale := Color(0.72, 0.78, 0.74)
	var hospital := {
		size = Vector2(26, 12), floors = 1, site = true, sign = "ST ANNE'S COTTAGE HOSPITAL", sign_color = Color(0.06, 0.2, 0.34),
		siding = Color(0.62, 0.55, 0.44), skin = 3, trim = Color(0.9, 0.9, 0.87), roof = Color(0.17, 0.17, 0.18), door = Color(0.1, 0.24, 0.36),
		plant = [[14.5, 2.5], [24.5, 2.5]],
		rooms = [
			["hall", 0, Rect2(11, 7, 4, 5), Color(0.76, 0.76, 0.7), "tile"],
			["corridor", 0, Rect2(0, 5, 26, 2), Color(0.74, 0.77, 0.74), "tile"],
			["ward a", 0, Rect2(0, 7, 7, 5), pale, "tile"],
			["side room", 0, Rect2(7, 7, 4, 5), Color(0.74, 0.74, 0.66), "tile"],
			["nurses' station", 0, Rect2(15, 7, 4, 5), Color(0.7, 0.72, 0.76), "tile"],
			["ward b", 0, Rect2(19, 7, 7, 5), Color(0.74, 0.76, 0.8), "tile"],
			["day room", 0, Rect2(0, 0, 6, 5), Color(0.74, 0.68, 0.56), "carpet"],
			["treatment room", 0, Rect2(6, 0, 4, 5), Color(0.78, 0.8, 0.8), "tile"],
			["sluice", 0, Rect2(10, 0, 3, 5), Color(0.66, 0.72, 0.74), "tile"],
			["oxygen store", 0, Rect2(13, 0, 3, 5), Color(0.6, 0.6, 0.58), "concrete"],
			["kitchen", 0, Rect2(16, 0, 4, 5), Color(0.76, 0.76, 0.72), "tile"],
			["linen store", 0, Rect2(20, 0, 3, 5), Color(0.7, 0.68, 0.64), "wood"],
			["plant room", 0, Rect2(23, 0, 3, 5), Color(0.56, 0.56, 0.54), "concrete"],
		],
		openings = [
			["door", 0, 2, 12, 12.25, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 12, 13.75, 1.0, 0, 2.0, "exterior"],
			["door", 0, 0, 0, 6.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 0, 26, 6.0, 1.0, 0, 2.0, "exterior"],
			["door", 0, 0, 26, 2.5, 1.0, 0, 2.0, "exterior"],
			["arch", 0, 2, 7, 13.0, 2.0, 0, 2.25, ""], ["arch", 0, 2, 7, 17.0, 2.0, 0, 2.25, ""], ["arch", 0, 2, 5, 3.0, 2.0, 0, 2.25, ""],
			["door", 0, 2, 7, 3.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 7, 9.0, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 7, 22.5, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 5, 8.0, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 5, 11.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 5, 14.5, 1.0, 0, 2.0, "interior"],
			["door", 0, 2, 5, 18.0, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 5, 21.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 5, 24.5, 1.0, 0, 2.0, "interior"],
			["window", 0, 2, 12, 1.75, 2.0, 0.75, 1.25, ""], ["window", 0, 2, 12, 5.25, 2.0, 0.75, 1.25, ""],
			["window", 0, 2, 12, 9.0, 1.5, 0.75, 1.25, ""], ["window", 0, 2, 12, 17.0, 1.5, 0.75, 1.25, ""],
			["window", 0, 2, 12, 20.75, 2.0, 0.75, 1.25, ""], ["window", 0, 2, 12, 24.25, 2.0, 0.75, 1.25, ""],
			["window", 0, 0, 0, 9.5, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 26, 9.5, 2.0, 0.75, 1.25, ""],
			["window", 0, 0, 0, 2.5, 2.0, 0.75, 1.25, ""],
			["window", 0, 2, 0, 1.5, 2.0, 0.75, 1.25, ""], ["window", 0, 2, 0, 4.5, 2.0, 0.75, 1.25, ""],
			["window", 0, 2, 0, 8.0, 1.5, 1.0, 1.0, ""], ["window", 0, 2, 0, 11.5, 0.75, 1.25, 0.75, ""],
			["window", 0, 2, 0, 14.5, 0.75, 1.5, 0.5, ""], ["window", 0, 2, 0, 19.25, 1.0, 1.0, 1.0, ""],
		],
		stairs = Rect2(),
	}
	hospital.merge(_grid(hospital.size))
	out["hospital"] = hospital
	# ------------------------------------------------------------------ the arcade
	# One storey. A concourse straight through from the street to the yard
	# behind, open-fronted shops either side of it, stock and plant at the
	# back. Every unit is full of what it sells.
	var white := Color(0.8, 0.8, 0.77)
	var arcade := {
		size = Vector2(28, 14), floors = 1, site = true, sign = "MARKET ARCADE", sign_color = Color(0.3, 0.07, 0.06),
		siding = Color(0.58, 0.56, 0.52), skin = 3, trim = Color(0.2, 0.21, 0.23), roof = Color(0.15, 0.15, 0.16), door = Color(0.14, 0.15, 0.17),
		plant = [[19.0, 1.5], [25.0, 1.5], [6.0, 1.5]],
		fascias = [[0, 12, 11.0, 3.4, 1.0, "HOLLIS & DAUGHTER", Color(0.12, 0.13, 0.16)], [0, 12, 5.5, 2.9, 1.0, "THE KETTLE", Color(0.32, 0.16, 0.08)],
			[0, 16, 11.0, 3.4, -1.0, "VOLT ELECTRICAL", Color(0.06, 0.16, 0.36)], [0, 16, 5.5, 2.9, -1.0, "PAGE ONE BOOKS", Color(0.1, 0.24, 0.16)]],
		rooms = [
			["hall", 0, Rect2(12, 0, 4, 14), Color(0.8, 0.79, 0.75), "tile"],
			["clothes shop", 0, Rect2(0, 8, 12, 6), white, "carpet"],
			["cafe", 0, Rect2(4, 3, 8, 5), Color(0.7, 0.58, 0.42), "wood"],
			["cafe kitchen", 0, Rect2(0, 3, 4, 5), Color(0.76, 0.77, 0.74), "tile"],
			["stock room", 0, Rect2(0, 0, 12, 3), Color(0.58, 0.58, 0.56), "concrete"],
			["electrical shop", 0, Rect2(16, 8, 12, 6), Color(0.72, 0.75, 0.8), "carpet"],
			["bookshop", 0, Rect2(16, 3, 8, 5), Color(0.5, 0.42, 0.34), "wood"],
			["office", 0, Rect2(24, 3, 4, 5), Color(0.64, 0.66, 0.66), "carpet"],
			["toilets", 0, Rect2(16, 0, 6, 3), Color(0.6, 0.7, 0.72), "tile"],
			["plant room", 0, Rect2(22, 0, 6, 3), Color(0.56, 0.56, 0.54), "concrete"],
		],
		openings = [
			["door", 0, 2, 14, 13.25, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 14, 14.75, 1.0, 0, 2.0, "exterior"],
			["door", 0, 2, 0, 14.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 0, 6.0, 1.0, 0, 2.0, "exterior"], ["door", 0, 2, 0, 25.0, 1.0, 0, 2.0, "exterior"],
			["arch", 0, 0, 12, 11.0, 3.0, 0, 2.25, ""], ["arch", 0, 0, 12, 5.5, 2.5, 0, 2.25, ""],
			["arch", 0, 0, 16, 11.0, 3.0, 0, 2.25, ""], ["arch", 0, 0, 16, 5.5, 2.5, 0, 2.25, ""],
			["door", 0, 0, 4, 5.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 3, 2.0, 1.0, 0, 2.0, "interior"],
			["door", 0, 0, 12, 1.5, 1.0, 0, 2.0, "interior"], ["door", 0, 0, 16, 1.5, 1.0, 0, 2.0, "interior"],
			["door", 0, 0, 24, 5.5, 1.0, 0, 2.0, "interior"], ["door", 0, 2, 3, 26.0, 1.0, 0, 2.0, "interior"],
			["window", 0, 2, 14, 2.0, 2.5, 0.5, 1.75, ""], ["window", 0, 2, 14, 5.5, 2.5, 0.5, 1.75, ""], ["window", 0, 2, 14, 9.25, 2.5, 0.5, 1.75, ""],
			["window", 0, 2, 14, 18.75, 2.5, 0.5, 1.75, ""], ["window", 0, 2, 14, 22.5, 2.5, 0.5, 1.75, ""], ["window", 0, 2, 14, 26.0, 2.5, 0.5, 1.75, ""],
			["window", 0, 0, 0, 11.0, 2.0, 0.75, 1.25, ""], ["window", 0, 0, 28, 11.0, 2.0, 0.75, 1.25, ""],
			["window", 0, 0, 0, 5.5, 1.0, 1.25, 0.75, ""], ["window", 0, 0, 28, 5.5, 1.5, 0.75, 1.25, ""],
			["window", 0, 2, 0, 3.25, 1.0, 1.5, 0.75, ""], ["window", 0, 2, 0, 9.0, 1.0, 1.5, 0.75, ""],
		],
		stairs = Rect2(),
	}
	arcade.merge(_grid(arcade.size))
	out["arcade"] = arcade
	return out


## What goes where. Each line is a room, a place on the plan, which way the
## piece faces (0 +z, 1 -x, 2 -z, 3 +x), what it is, and what that takes.
static func furnish(_h: House, which: String, p: Props, go: Callable) -> void:
	for it: Array in _list(which):
		go.call(it[0], it[1], it[2], it[3])
		p.callv(it[4], it.slice(5))


static func _classroom(name: String, x: float, board_east := true) -> Array:
	var a: Array = []
	# twelve places in three columns, facing the board
	for col in 3:
		for row in 4:
			var dx := 1.0 + col * 1.05 if board_east else 4.0 - col * 1.05
			a.append([name, x + dx, 7.6 + row * 1.1, 3 if board_east else 1, "pupil_desk"])
	a.append([name, x + (4.91 if board_east else 0.09), 9.0, 1 if board_east else 3, "whiteboard", 2.4])
	a.append([name, x + (4.0 if board_east else 1.0), 11.1, 3 if board_east else 1, "desk"])
	a.append([name, x + 4.25, 6.25, 0, "bookcase", 1.0, 1.3])
	a.append([name, x + 0.95, 6.33, 0, "lockers", 1.5])
	return a


static func _ward(name: String, x: float) -> Array:
	return [
		[name, x + 1.2, 8.3, 3, "hospital_bed"], [name, x + 1.2, 10.8, 3, "hospital_bed", Color(0.72, 0.6, 0.6)],
		[name, x + 5.8, 8.6, 1, "hospital_bed", Color(0.6, 0.7, 0.55)], [name, x + 5.8, 10.9, 1, "hospital_bed"],
		[name, x + 1.25, 9.5, 0, "bed_screen", 2.2], [name, x + 5.75, 9.85, 0, "bed_screen", 2.2, Color(0.56, 0.6, 0.72)],
		[name, x + 3.5, 11.6, 2, "trolley"],
	]


static func _list(which: String) -> Array:
	var a: Array = []
	match which:
		"school":
			a.append_array(_classroom("classroom 1", 0.0))
			a.append_array(_classroom("classroom 2", 5.0))
			a.append_array(_classroom("classroom 3", 14.0))
			a.append_array(_classroom("classroom 4", 19.0))
			a.append_array(_classroom("classroom 5", 0.0))
			a.append_array(_classroom("classroom 6", 5.0))
			a.append_array([
				["hall", 10.32, 8.6, 3, "lockers", 2.4, Color(0.5, 0.16, 0.12)], ["hall", 10.09, 6.6, 3, "picture"], ["hall", 10.09, 10.6, 3, "picture"],
				["west corridor", 5.0, 5.68, 2, "lockers", 1.8], ["west corridor", 9.0, 4.09, 0, "picture"],
				["east corridor", 19.0, 5.68, 2, "lockers", 1.8], ["east corridor", 14.9, 5.91, 2, "picture"],
				["kitchen", 0.42, 2.6, 3, "counter", 2.0, true], ["kitchen", 2.5, 0.42, 0, "stove"], ["kitchen", 3.5, 0.5, 0, "fridge"],
				["kitchen", 3.58, 3.1, 1, "counter", 1.0],
				["dining hall", 6.3, 1.5, 0, "dining", 4], ["dining hall", 8.6, 1.5, 0, "dining", 4], ["dining hall", 9.6, 3.55, 1, "trolley"],
				["office", 11.0, 0.45, 0, "desk"], ["office", 13.55, 2.2, 1, "desk"], ["office", 10.32, 2.4, 3, "shelving", 1.6, 1.9, "files"], ["office", 13.6, 0.4, 0, "plant"],
				["staff room", 14.55, 1.8, 3, "sofa", 2.0], ["staff room", 15.75, 1.8, 1, "coffee_table"], ["staff room", 17.0, 0.42, 0, "counter", 1.6, true],
				["staff room", 17.8, 2.6, 1, "bookcase", 1.0],
				["toilets", 19.2, 0.55, 0, "cubicles", 2], ["toilets", 20.6, 2.6, 1, "basin"],
				["boiler room", 21.75, 0.8, 0, "furnace"], ["boiler room", 23.4, 0.6, 0, "water_heater"], ["boiler room", 23.45, 2.6, 1, "boxes"],
				# what should never be kept in a boiler room, and always is
				["boiler room", 22.5, 0.95, 0, "stacks", 1.4], ["boiler room", 21.5, 2.3, 3, "boxes"], ["boiler room", 21.45, 3.35, 3, "stacks", 1.0],
				["landing", 10.36, 9.0, 3, "seats", 3], ["landing", 10.09, 6.8, 3, "picture"],
				["upper west corridor", 5.0, 5.68, 2, "lockers", 1.8, Color(0.5, 0.4, 0.14)],
				["upper east corridor", 19.0, 5.68, 2, "lockers", 1.8, Color(0.5, 0.4, 0.14)],
				["art room", 15.3, 8.0, 0, "dining", 4], ["art room", 17.6, 8.0, 0, "dining", 4], ["art room", 15.3, 10.4, 0, "dining", 4], ["art room", 17.6, 10.4, 0, "dining", 4],
				["art room", 18.68, 6.9, 1, "shelving", 1.2, 1.9, "boxes"],
				["science room", 21.5, 8.2, 0, "counter", 2.0, true], ["science room", 21.5, 10.2, 0, "counter", 2.0, true],
				["science room", 23.68, 7.1, 1, "shelving", 1.6, 1.9, "goods"], ["science room", 19.09, 9.2, 3, "whiteboard", 2.4], ["science room", 19.7, 6.7, 3, "desk"],
				["library", 0.25, 2.0, 3, "bookcase", 3.0], ["library", 9.75, 2.0, 1, "bookcase", 3.0],
				["library", 4.84, 1.6, 1, "bookcase", 2.4], ["library", 5.16, 1.6, 3, "bookcase", 2.4],
				["library", 2.5, 1.3, 0, "dining", 4], ["library", 7.5, 1.3, 0, "dining", 4], ["library", 5.5, 3.72, 2, "bookcase", 1.6, 1.3],
				["music room", 12.0, 0.45, 0, "seats", 4, Color(0.4, 0.14, 0.12)], ["music room", 13.7, 2.2, 1, "tv"], ["music room", 10.25, 2.4, 3, "bookcase", 1.2],
				["computer room", 14.95, 0.45, 0, "desk"], ["computer room", 16.45, 0.45, 0, "desk"], ["computer room", 17.95, 0.45, 0, "desk"],
				["computer room", 18.55, 2.7, 1, "desk"], ["computer room", 14.45, 2.5, 3, "desk"],
				["store", 20.3, 0.35, 0, "shelving", 2.2, 1.9, "boxes"], ["store", 22.8, 0.35, 0, "shelving", 2.2, 1.9, "files"],
				["store", 23.7, 2.5, 1, "shelving", 1.8, 1.9, "boxes"], ["store", 19.6, 2.4, 3, "boxes"], ["store", 19.6, 1.4, 3, "stacks", 1.2],
			])
		"hospital":
			a.append_array(_ward("ward a", 0.0))
			a.append_array(_ward("ward b", 19.0))
			a.append_array([
				["hall", 11.5, 9.5, 3, "reception", 2.0], ["hall", 14.66, 9.6, 1, "seats", 3], ["hall", 14.55, 11.45, 0, "plant"], ["hall", 11.09, 11.2, 3, "picture"],
				["side room", 8.2, 10.6, 3, "hospital_bed", Color(0.7, 0.66, 0.5)], ["side room", 10.62, 10.4, 1, "wardrobe", 1.4], ["side room", 10.6, 8.3, 1, "seats", 1],
				["nurses' station", 17.0, 8.5, 2, "reception", 2.4, Color(0.24, 0.4, 0.42)], ["nurses' station", 18.68, 10.6, 1, "shelving", 2.0, 1.9, "files"],
				["nurses' station", 15.45, 10.7, 3, "desk"], ["nurses' station", 16.6, 11.6, 2, "trolley"],
				["corridor", 10.0, 5.3, 0, "trolley"], ["corridor", 24.0, 6.62, 2, "seats", 2], ["corridor", 6.0, 6.91, 2, "picture"], ["corridor", 20.0, 6.91, 2, "picture"],
				["corridor", 16.0, 5.09, 0, "picture"],
				["day room", 0.55, 2.4, 3, "sofa", 2.0], ["day room", 1.75, 2.4, 1, "coffee_table"], ["day room", 5.7, 2.4, 1, "tv"],
				["day room", 3.5, 1.25, 0, "dining", 4], ["day room", 0.9, 4.62, 2, "seats", 2], ["day room", 5.0, 4.78, 2, "bookcase", 1.0],
				["treatment room", 7.0, 1.25, 0, "hospital_bed", Color(0.8, 0.82, 0.84)], ["treatment room", 9.58, 2.2, 1, "counter", 1.6, true],
				["treatment room", 6.32, 3.5, 3, "shelving", 1.2, 1.9, "goods"], ["treatment room", 8.7, 0.5, 0, "trolley"],
				["sluice", 11.5, 0.42, 0, "counter", 1.6, true], ["sluice", 10.45, 2.2, 3, "washer"], ["sluice", 12.72, 2.5, 1, "shelving", 1.2, 1.9, "linen"],
				["oxygen store", 14.5, 0.3, 0, "cylinder_rack", 5], ["oxygen store", 13.3, 2.5, 3, "cylinder_rack", 4], ["oxygen store", 15.55, 2.2, 1, "boxes"],
				["kitchen", 17.0, 0.42, 0, "counter", 1.5], ["kitchen", 17.0, 0.42, 0, "wall_cabinet", 1.5], ["kitchen", 18.15, 0.42, 0, "stove"], ["kitchen", 18.15, 0.42, 0, "hood"],
				["kitchen", 19.3, 0.42, 0, "counter", 1.0, true], ["kitchen", 16.45, 3.95, 3, "fridge"],
				["kitchen", 16.42, 2.5, 3, "counter", 1.6], ["kitchen", 19.55, 3.0, 1, "trolley"],
				["linen store", 20.3, 2.2, 3, "shelving", 2.6, 1.9, "linen"], ["linen store", 22.7, 2.2, 1, "shelving", 2.6, 1.9, "linen"],
				["linen store", 21.5, 0.35, 0, "shelving", 1.6, 1.9, "linen"],
				["plant room", 23.75, 0.8, 0, "furnace"], ["plant room", 25.3, 0.6, 0, "water_heater"], ["plant room", 23.5, 3.2, 3, "boxes"],
			])
		"arcade":
			a.append_array([
				["hall", 14.0, 4.0, 1, "bench", 1.8], ["hall", 14.0, 9.5, 1, "bench", 1.8], ["hall", 14.0, 6.75, 0, "planter"], ["hall", 14.0, 12.0, 0, "planter"],
				["hall", 12.5, 2.9, 3, "vending"], ["hall", 15.91, 7.6, 1, "picture"], ["hall", 12.09, 7.6, 3, "picture"],
				# clothes: rails down the room, tables at the front, the till by the way out
				["clothes shop", 1.6, 9.2, 0, "rack", 2.0], ["clothes shop", 1.6, 10.5, 0, "rack", 2.0], ["clothes shop", 1.6, 11.7, 0, "rack", 2.0],
				["clothes shop", 4.6, 9.2, 0, "rack", 2.0], ["clothes shop", 4.6, 10.5, 0, "rack", 2.0], ["clothes shop", 4.6, 11.7, 0, "rack", 2.0],
				["clothes shop", 7.6, 9.5, 0, "display_table", 1.6, 0.8], ["clothes shop", 7.6, 11.2, 0, "display_table", 1.6, 0.8],
				["clothes shop", 1.5, 8.33, 0, "shelving", 2.4, 1.9, "goods"], ["clothes shop", 4.5, 8.33, 0, "shelving", 2.4, 1.9, "goods"], ["clothes shop", 7.5, 8.33, 0, "shelving", 2.4, 1.9, "goods"],
				["clothes shop", 10.4, 8.5, 0, "reception", 1.8, Color(0.16, 0.16, 0.18)],
				["clothes shop", 2.0, 12.9, 2, "display_table", 1.8, 0.7], ["clothes shop", 5.5, 12.9, 2, "display_table", 1.8, 0.7], ["clothes shop", 9.25, 12.9, 2, "display_table", 1.8, 0.7],
				# café
				["cafe", 5.4, 4.3, 0, "cafe_table"], ["cafe", 5.4, 6.6, 0, "cafe_table"], ["cafe", 7.4, 4.3, 0, "cafe_table"], ["cafe", 7.4, 6.6, 0, "cafe_table"],
				["cafe", 9.4, 6.9, 0, "cafe_table"],
				["cafe", 9.6, 3.42, 0, "counter", 2.2], ["cafe", 7.5, 3.42, 0, "fridge"], ["cafe", 4.09, 7.2, 3, "picture"],
				["cafe kitchen", 0.42, 5.5, 3, "counter", 2.4, true], ["cafe kitchen", 1.2, 7.58, 2, "stove"], ["cafe kitchen", 2.1, 7.58, 2, "stove"],
				["cafe kitchen", 3.3, 7.5, 2, "fridge"], ["cafe kitchen", 3.4, 3.42, 0, "counter", 1.0],
				# stock
				["stock room", 1.4, 0.35, 0, "shelving", 2.4, 1.9, "boxes"], ["stock room", 4.6, 0.35, 0, "shelving", 1.4, 1.9, "boxes"],
				["stock room", 7.5, 0.35, 0, "shelving", 1.6, 1.9, "boxes"], ["stock room", 10.6, 0.35, 0, "shelving", 1.6, 1.9, "goods"],
				["stock room", 0.5, 2.0, 3, "stacks", 1.4], ["stock room", 4.6, 2.5, 2, "boxes"], ["stock room", 8.4, 2.5, 2, "boxes"], ["stock room", 10.0, 2.4, 2, "stacks", 1.0],
				# electrical
				["electrical shop", 17.6, 13.0, 2, "tv_wall", 2.2], ["electrical shop", 26.4, 8.3, 0, "tv_wall", 2.4], ["electrical shop", 23.6, 8.3, 0, "tv_wall", 2.4],
				["electrical shop", 20.0, 10.0, 0, "shelving", 2.4, 1.5, "goods", 0.6], ["electrical shop", 20.0, 11.9, 0, "shelving", 2.4, 1.5, "goods", 0.6],
				["electrical shop", 23.4, 10.0, 0, "shelving", 2.4, 1.5, "goods", 0.6], ["electrical shop", 23.4, 11.9, 0, "shelving", 2.4, 1.5, "goods", 0.6],
				["electrical shop", 26.6, 11.0, 1, "shelving", 2.4, 1.9, "goods"], ["electrical shop", 20.5, 8.5, 0, "reception", 1.8, Color(0.1, 0.2, 0.4)],
				# books
				["bookshop", 17.5, 3.25, 0, "bookcase", 2.0], ["bookshop", 19.8, 3.25, 0, "bookcase", 2.0], ["bookshop", 22.2, 3.25, 0, "bookcase", 2.0],
				["bookshop", 18.2, 7.75, 2, "bookcase", 2.0], ["bookshop", 20.6, 7.75, 2, "bookcase", 2.0],
				["bookshop", 19.84, 5.5, 1, "bookcase", 2.2, 1.6], ["bookshop", 20.16, 5.5, 3, "bookcase", 2.2, 1.6],
				["bookshop", 22.2, 5.5, 0, "display_table", 1.2, 0.8], ["bookshop", 23.0, 7.5, 2, "reception", 1.6, Color(0.3, 0.2, 0.12)],
				["office", 27.55, 4.6, 1, "desk"], ["office", 24.32, 6.9, 3, "shelving", 1.6, 1.9, "files"], ["office", 26.0, 7.72, 2, "bookcase", 1.2], ["office", 27.5, 7.4, 0, "plant"],
				["toilets", 18.2, 0.55, 0, "cubicles", 2], ["toilets", 20.4, 0.55, 0, "cubicles", 2], ["toilets", 21.6, 2.4, 1, "basin"],
				["plant room", 22.8, 0.8, 0, "furnace"], ["plant room", 24.0, 0.6, 0, "water_heater"], ["plant room", 27.4, 1.2, 1, "boxes"], ["plant room", 27.3, 2.4, 1, "stacks", 1.0],
			])
	return a
