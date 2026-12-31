class_name Dept
extends RefCounted
## The department you are building up.
##
## You start with an old engine, one spare pair of hands and a 1,800 litre
## cylinder, which is enough to get people out of a house and not much more.
## Every call earns the station budget, and everything you buy with it changes
## how the fire behaves or how long you can stay in front of it. Nothing here
## is cosmetic.


## The ranks, and the experience each one takes.
const RANKS := [
	[0, "Probationer"],
	[600, "Firefighter"],
	[1800, "Senior Firefighter"],
	[3600, "Leading Firefighter"],
	[6400, "Sub Officer"],
	[10000, "Station Officer"],
]


## Everything the budget can buy. rank gates it; cost is in dollars.
static func kit() -> Array:
	return [
		{id = "bottle", name = "2,400 litre cylinders", cost = 2600, rank = 0,
			what = "Six hundred litres more air in every set.",
			why = "About a third longer in front of the fire before you have to leave."},
		{id = "gear", name = "Modern turnout gear", cost = 4200, rank = 1,
			what = "Current-standard coats, trousers and hoods.",
			why = "Heat gets through them far more slowly, so you can hold a position that used to burn you out."},
		{id = "light", name = "Carbon-fibre sets", cost = 5400, rank = 1,
			what = "Composite cylinders instead of steel.",
			why = "Eight kilos off your back: you breathe less for the same work, and you move quicker with somebody over your shoulder."},
		{id = "line", name = "65 mm attack line", cost = 6800, rank = 2,
			what = "A bigger hose and a bigger nozzle.",
			why = "Far more water for the same pump pressure, and less lost to friction down the line. It is heavier to drag."},
		{id = "pump", name = "New pump and tank", cost = 9000, rank = 3,
			what = "Fourteen bar at the pump, and three thousand litres on board.",
			why = "More pressure at the tip, longer reach, and water for a long fight before you need the hydrant."},
		{id = "crew", name = "A second firefighter", cost = 12000, rank = 4,
			what = "Another pair of hands on the crew.",
			why = "Two of them can search while you hold the fire. On a house with people on two floors, it is the difference."},
	]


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
	return {xp = 0, money = 1800, shifts = 0, owned = [], earned = 0}


## What the council pays for a call, and what you learn from it.
## people and keep are both 0 to 1; goal says what was being asked of you.
static func reward(goal: String, people: float, keep: float, n: int, how: String, pace: float) -> Dictionary:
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
	if how == "down":
		pay *= 0.35
		xp *= 0.5
	elif how == "lost":
		pay *= 0.7
	return {pay = int(round(pay / 10.0) * 10), xp = int(xp)}
