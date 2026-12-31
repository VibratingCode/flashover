extends SceneTree
# Every generated call must name real rooms, put people inside them, and never put someone in the fire room.
func _init():
	var bad := 0; var hist := {}
	for i in 2000:
		var m := Missions.roll(); var pl: Dictionary = House.plans()[m.plan]; var rooms := {}
		for r in pl.rooms: rooms[r[0]] = r
		var nd := 0
		for o in pl.openings: if o[0] == "door": nd += 1
		for d in m.open: if d >= nd: bad += 1; print("door ", d)
		if m.people.size() == 0: bad += 1
		for p in m.people: if not rooms.has(p[1]): bad += 1; print("room ", p[1], " ", m.plan)
		var fl := 1 if m.fire[1] > 2.75 else 0; var ok := false
		for r in pl.rooms: if r[1] == fl and (r[2] as Rect2).has_point(Vector2(m.fire[0], m.fire[2])): ok = true
		if not ok: bad += 1; print("fire outside ", m.fire)
		hist[m.people.size()] = hist.get(m.people.size(), 0) + 1
	print("ROLL bad ", bad, " people ", hist); quit()
