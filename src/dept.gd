class_name Dept
extends RefCounted
## The department you are building up, through three eras.
##
## You start as a volunteer company: a second-hand engine, steel cylinders,
## coats older than you are, and no thermal camera, because the town never
## voted the money. It is enough to get people out of a house and not much
## more. Every call earns budget and experience. Kit changes how the fire
## behaves or how long you can stay in front of it; a charter changes what
## the department is, and with it which calls dispatch will send you to.
## Nothing here is cosmetic.


## The ranks, and the experience each one takes.
const RANKS := [
	[0, "Probationer"],
	[600, "Firefighter"],
	[1800, "Senior Firefighter"],
	[3600, "Leading Firefighter"],
	[6400, "Sub Officer"],
	[10000, "Station Officer"],
	[15000, "Assistant Chief"],
	[22000, "Chief"],
]


## What the department is. Each one after the first is bought as a charter.
const ERAS := [
	{id = "volunteer", name = "Volunteer Company", short = "VOLUNTEER", charter = "",
		what = "A second-hand engine, steel cylinders and whoever turns out when the siren goes."},
	{id = "career", name = "Career Department", short = "CAREER", charter = "era_career",
		what = "Full-time crews, a modern engine with a gun on the roof, foam on board. The kit of a fire service today."},
	{id = "regional", name = "Regional Fire and Rescue", short = "REGIONAL", charter = "era_regional",
		what = "Compressed-air foam, a monitor you aim from inside the building, a thermal drone overhead. The far end of what the job can field."},
]


## Everything the budget can buy. era and rank gate it; cost is in dollars.
## A charter is a purchase like any other, and the dearest thing on the list.
static func kit() -> Array:
	return [
		# ---- volunteer company
		{id = "tic", era = 0, name = "Thermal camera", cost = 2200, rank = 0,
			what = "One hand-held imaging camera for the crew.",
			why = "Until you have it you search by touch and by ear: listen for coughing. With it you see people and fire through smoke."},
		{id = "bottle", era = 0, name = "2,400 litre cylinders", cost = 2600, rank = 0,
			what = "Six hundred litres more air in every set.",
			why = "About a third longer in front of the fire before you have to leave."},
		{id = "gear", era = 0, name = "Modern turnout gear", cost = 4200, rank = 1,
			what = "Current-standard coats, trousers and hoods in place of the old rubber ones.",
			why = "Heat gets through them far more slowly, so you can hold a position that used to burn you out."},
		{id = "era_career", era = 0, charter = 1, name = "Charter: Career Department", cost = 16000, rank = 3,
			what = "The town takes the company onto the payroll and buys it a proper engine.",
			why = "Opens the career equipment list, and dispatch starts sending you to the fires a volunteer company is kept away from."},
		# ---- career department
		{id = "light", era = 1, name = "Carbon-fibre sets", cost = 5400, rank = 3,
			what = "Composite cylinders instead of steel.",
			why = "Eight kilos off your back: you breathe less for the same work, and you move quicker with somebody over your shoulder."},
		{id = "line", era = 1, name = "65 mm attack line", cost = 6800, rank = 3,
			what = "A bigger hose and a bigger nozzle.",
			why = "Far more water for the same pump pressure, and less lost to friction down the line. It is heavier to drag."},
		{id = "foam", era = 1, name = "Foam proportioner", cost = 7500, rank = 3,
			what = "A concentrate tank on the engine, metered into your line on a word to the pump.",
			why = "Foam clings where water runs off, and it is the only thing that shuts a burning liquid. Four thousand litres of it a call."},
		{id = "pump", era = 1, name = "New pump and tank", cost = 9000, rank = 4,
			what = "Fourteen bar at the pump, and three thousand litres on board.",
			why = "More pressure at the tip, longer reach, and water for a long fight before you need the hydrant."},
		{id = "deck", era = 1, name = "Deck gun", cost = 11000, rank = 4,
			what = "A monitor bolted to the top of the engine: 1,900 litres a minute, thrown thirty metres.",
			why = "Four hand lines' worth of water on a roof or through a window, on your word. It empties the tank in a minute and a half, so it wants the hydrant."},
		{id = "crew", era = 1, name = "A second firefighter", cost = 12000, rank = 4,
			what = "Another pair of hands on the crew.",
			why = "Two of them can search while you hold the fire. On a house with people on two floors, it is the difference."},
		{id = "era_regional", era = 1, charter = 2, name = "Charter: Regional Fire and Rescue", cost = 48000, rank = 6,
			what = "The department merges into a regional service with a budget to match.",
			why = "Opens the regional equipment list and the calls nobody else in the county can take."},
		# ---- regional fire and rescue
		{id = "long", era = 2, name = "Long-duration sets", cost = 9000, rank = 6,
			what = "Twin 1,800 litre cylinders: 3,600 litres on your back.",
			why = "Twice the air of the set you started with. Long enough to finish a job in one entry."},
		{id = "cafs", era = 2, name = "Compressed-air foam", cost = 16000, rank = 6,
			what = "Air injected at the pump, so the line carries finished foam instead of water.",
			why = "Each litre does several times the work and sticks to ceilings. A line full of it is half the weight and kicks half as hard. Eight thousand litres a call."},
		{id = "remote", era = 2, name = "Remote monitor", cost = 21000, rank = 7,
			what = "A 3,800 litre a minute gun, steered by the pump operator from a screen.",
			why = "Twice the water of the deck gun, and it follows your word in a second or two instead of ten."},
		{id = "drone", era = 2, name = "Thermal drone", cost = 14000, rank = 6,
			what = "A camera over the roof before you are off the engine.",
			why = "Tells you on the radio which rooms are burning and where it can see somebody, and keeps telling you as it changes."},
	]


## Which era a department is in: 0 volunteer, 1 career, 2 regional.
static func era_of(d: Dictionary) -> int:
	if "era_regional" in d.owned: return 2
	if "era_career" in d.owned: return 1
	return 0


## The kit a department can see: its own era's list and the ones behind it.
static func kit_for(d: Dictionary) -> Array:
	var e := era_of(d)
	return kit().filter(func(u): return int(u.era) <= e)


## What a call needs that this department does not have: [] when it can go.
## Each entry is a sentence for the dispatcher to say.
static func missing(d: Dictionary, m: Dictionary) -> Array:
	var out := []
	var e := int(m.get("era", 0))
	if era_of(d) < e: out.append("%s only" % ERAS[e].name)
	for id in m.get("needs", []):
		if id in d.owned: continue
		for u in kit():
			if u.id == id: out.append("Needs: %s" % str(u.name).to_lower())
	return out


static func rank_of(xp: int) -> int:
	var k := 0
	for i in RANKS.size():
		if xp >= int(RANKS[i][0]): k = i
	return k


static func rank_name(xp: int) -> String:
	return str(RANKS[rank_of(xp)][1])


## Experience still to go before the next rank, and how far through this one you are.
static func to_next(xp: int) -> Array:
	var k := rank_of(xp)
	if k >= RANKS.size() - 1: return [0, 1.0]
	var lo := int(RANKS[k][0])
	var hi := int(RANKS[k + 1][0])
	return [hi - xp, float(xp - lo) / float(hi - lo)]


## A fresh department: an old engine and nothing spare.
static func fresh() -> Dictionary:
	return {xp = 0, money = 1800, shifts = 0, owned = [], earned = 0, v = 2}


## Bring an older save up to date. Departments from before the eras had a
## thermal camera from the first day, and nobody is going to take it back.
static func migrate(d: Dictionary) -> Dictionary:
	if int(d.get("v", 1)) < 2:
		d.owned = Array(d.get("owned", []))
		if int(d.get("shifts", 0)) > 0 and not ("tic" in d.owned): d.owned.append("tic")
		# kit that is now career equipment means the department already was one
		for id in ["light", "line", "pump", "crew"]:
			if id in d.owned and not ("era_career" in d.owned): d.owned.append("era_career")
		d.v = 2
	return d


## What the council pays for a call, and what you learn from it.
## people and keep are both 0 to 1; goal says what was being asked of you.
## tier is the call's weight: 1 for a house fire, more for the ones that want the whole department.
static func reward(goal: String, people: float, keep: float, n: int, how: String, pace: float, tier := 1.0) -> Dictionary:
	var pay := 450.0
	var xp := 40.0
	match goal:
		"fire":
			pay += 2600.0 * keep
			xp += 150.0 * keep
		"rescue":
			pay += 2200.0 * people
			xp += 190.0 * people
		_:
			pay += 1700.0 * people + 1500.0 * keep
			xp += 120.0 * people + 110.0 * keep
	if n > 0 and people >= 1.0:
		pay += 700.0
		xp += 80.0
	pay *= lerpf(0.8, 1.25, clampf(pace, 0.0, 1.0))
	pay *= tier
	xp *= tier
	if how == "down":
		pay *= 0.35
		xp *= 0.5
	elif how == "lost":
		pay *= 0.7
	return {pay = int(round(pay / 10.0) * 10), xp = int(xp)}
