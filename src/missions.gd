class_name Missions
extends RefCounted
## The calls. Positions are in house-local metres. fire = [x, height, z].
##
## goal says what the call is:
##   "both"   get them out, then put it out.
##   "fire"   nobody inside. Save the building.
##   "rescue" the house is a loss. Get everyone out and leave it.
## limit, in seconds, is a hard clock: the building will not stand longer than that.

## Test hook: -1 leaves every call's own clutter alone.
static var clutter_override := -1.0


static func all() -> Array:
	return [
		{id = "supper", name = "Supper's on Fire", tag = "Bungalow. Kitchen fire, one person inside.", goal = "both", plan = "bungalow", seed = 3, fire = [4.35, 0.8, 0.5], burn = 42, growth = 0.36, locked = false, open = [], wet = 0.2, rain = false, par = 240, collapse_at = 0.42, clutter = 0.06,
			people = [["the grandfather", "den", 0.42, 0.42, 0.6, false]],
			brief = "A pan fire has taken the kitchen. The caller got out. Her father was watching television in the den, on the far side of the hall, and isn't answering.",
			tips = ["Take the nozzle from the engine's pump panel.", "The nozzle turns through 64 settings. A narrow stream reaches and knocks fire down; a wide one cools gas and shields you, but won't carry.", "Short bursts into the hot gas above you, then put water on what is actually burning.", "Stay low, and bring him to the orange mat by the ambulance."]},
		{id = "night", name = "Night Light", tag = "Two storeys. Fire below, family asleep above.", goal = "both", plan = "two_storey", seed = 3, fire = [0.7, 0.5, 7.5], burn = 40, growth = 0.38, locked = true, open = [7], wet = 0.3, rain = false, par = 330, collapse_at = 0.5, clutter = 0.2,
			people = [["the mother", "main bedroom", 0.65, 0.35, 1.9, false], ["the boy", "kids' room", 0.5, 0.72, 0.3, true]],
			brief = "Neighbours report flames in the front room. A mother and her son are upstairs. The front door is locked, and the stairs are pulling smoke up like a chimney.",
			tips = ["Force the door with the axe: three good hits.", "Send your partner upstairs to search while you hold the stairs.", "A closed door buys a person minutes. Shut doors behind you.", "The thermal camera sees people through smoke."]},
		{id = "shop", name = "Shop Class", tag = "Garage fire with propane cylinders.", goal = "both", plan = "two_storey", seed = 8, fire = [10.1, 0.8, 4.1], burn = 34, growth = 0.34, locked = false, open = [], wet = 0.1, rain = false, par = 300, collapse_at = 0.5, clutter = 0.3, tanks = [[9.35, 8.7], [13.45, 8.6]],
			people = [["the apprentice", "laundry", 0.45, 0.55, 0.9, false]],
			brief = "A workbench fire in an attached garage. The owner's nephew ran back for the dog and is somewhere past the garage. Two propane cylinders are stored inside by the overhead door.",
			tips = ["A cylinder that screams is about to burst. Cool it first, from a distance.", "The laundry connects to the kitchen and to the garage.", "Opening the overhead door feeds the fire air. Have water ready."]},
		{id = "tight", name = "Closed Up Tight", tag = "Hoarded bungalow. A starved fire behind a closed door.", goal = "both", plan = "bungalow", seed = 6, fire = [12.6, 0.5, 2.0], burn = 130, growth = 0.6, locked = true, open = [], wet = 0.4, rain = false, par = 300, collapse_at = 0.42, clutter = 0.75, sealed = "back bedroom",
			people = [["the lodger", "front bedroom", 0.76, 0.55, 2.4, false]],
			brief = "Smoke is pushing from the eaves but no flame is showing. The back bedroom windows are boarded and the fire has used up its air. The owner has filled the place: bagged clothes, newspaper to the hip, plastic tubs in every doorway. A lodger rents the front bedroom across the hall.",
			tips = ["That room is waiting for oxygen. If you open its door, it will come to you.", "Everything stacked in here is fuel, and it is in your way. Expect to crawl.", "Check every door for heat with the thermal camera.", "Open it from the side, low, with fog flowing. Or get the lodger out first."]},
		{id = "gas", name = "Gas Leak", tag = "Two storeys, rain. A fed fire and three people.", goal = "both", plan = "two_storey", seed = 12, fire = [8.76, 0.8, 2.85], burn = 44, growth = 0.42, locked = false, open = [3, 8], wet = 1.0, rain = true, par = 420, collapse_at = 0.46, clutter = 0.1, gas = true,
			people = [["the father", "back bedroom", 0.62, 0.58, 0.8, false], ["the baby's sister", "nursery", 0.42, 0.62, 2.0, true], ["the aunt", "laundry", 0.4, 0.55, 1.2, false]],
			brief = "The stove line has failed and is feeding the kitchen fire. Three people are inside: one in the laundry, two upstairs.",
			tips = ["Water won't hold a gas fire. Shut the valve on the right-hand outside wall of the house.", "The laundry is right next to the kitchen. Its closed door won't last.", "The engine carries 1,900 litres. Connect the hydrant if this runs long."]},
		{id = "empty", name = "Nobody Home", tag = "Bungalow, empty. Save the building.", goal = "fire", plan = "bungalow", seed = 11, fire = [2.7, 0.5, 8.3], burn = 55, growth = 0.4, locked = true, open = [], wet = 0.2, rain = false, par = 240, collapse_at = 0.44, clutter = 0.05,
			people = [],
			brief = "A living room fire in a rented bungalow. The tenants are away and the neighbour who called is accounted for. Nobody is inside. This one is about the house.",
			tips = ["No search to do. Get water on it early and keep it in one room.", "A straight stream reaches the seat of the fire through a doorway. Use it.", "Every room you keep out of the fire is money the family gets to keep."]},
		{id = "written", name = "Written Off", tag = "Two storeys, well alight. Get them out and leave.", goal = "rescue", plan = "two_storey", seed = 21, fire = [2.7, 0.6, 2.6], burn = 220, growth = 0.72, locked = false, open = [1, 9], wet = 0.0, rain = false, par = 240, collapse_at = 0.44, collapse_secs = 30.0, clutter = 0.4,
			people = [["the father", "living", 0.3, 0.6, 1.0, false], ["the daughter", "kids\' room", 0.5, 0.5, 2.4, true], ["the grandmother", "back bedroom", 0.6, 0.45, 0.4, false]],
			brief = "This one was going before anyone called it in. Command has written the building off: it is a rescue, nothing more. Three people are still inside. Get them out and get out yourself.",
			tips = ["Do not fight this fire. Water is for making a way in and a way out, not for saving the house.", "Send your partner to search while you take the other floor.", "When the evacuation tones go, you have thirty seconds. Carry who you have and leave the rest."]},
		{id = "wind", name = "Before the Wind", tag = "A clock, and the house next door.", goal = "fire", plan = "two_storey", seed = 17, fire = [10.1, 0.8, 4.1], burn = 70, growth = 0.5, locked = false, open = [], wet = 0.1, rain = false, par = 300, limit = 330.0, collapse_at = 0.5, clutter = 0.25,
			people = [],
			brief = "A garage fire with a wind behind it. Nobody is inside, but the house next door is four metres away and the embers are already on its roof. Command gives you five and a half minutes before the second engine is committed next door and this one is left to burn.",
			tips = ["You are on a clock. Knock the main body down first and worry about hot spots after.", "A wide fog across the gap keeps embers off the neighbour.", "Open the overhead door only when you have water ready."]},
		{id = "terrace", name = "Three Floors Up", goal = "both", tag = "A narrow terrace. Low ceilings, two flights, a child at the top.", plan = "terrace", seed = 5, fire = [2.2, 0.52, 4.8], burn = 50, growth = 0.38, locked = false, open = [3, 4, 7], wet = 0.25, rain = false, par = 390, collapse_at = 0.46, clutter = 0.3,
			people = [["the grandmother", "main bedroom", 0.5, 0.5, 1.4, false], ["the boy", "kids\' room", 0.45, 0.6, 0.2, true]],
			brief = "A fire in the middle room of a three-storey terrace. The staircase runs straight up the middle of the house, all the way to the top floor, and the hall is already filling. A grandmother is on the first floor and a boy sleeps at the top.",
			tips = ["Both bedroom doors upstairs are standing open. That is the whole problem.", "That stairwell is a chimney with two flights in it. Everything you let past the ground floor goes to the boy.", "Shut that middle room door behind you and the two floors above get minutes."]},
		{id = "cellar", name = "Down the Stairs", goal = "both", tag = "A cellar fire. The worst place to put one.", plan = "cellar", seed = 9, fire = [3.6, -2.1, 0.7], burn = 30, growth = 0.46, locked = false, open = [3, 4], wet = 0.2, rain = false, par = 360, collapse_at = 0.48, clutter = 0.45,
			people = [["the homeowner", "workshop", 0.6, 0.4, 2.2, false]],
			brief = "The furnace room is alight and the only way in is down a straight flight from the hall. Heat and smoke come back up that stair at you the whole way. The homeowner went down to look and has not come back up.",
			tips = ["Fire below you is the hardest fight there is. Everything it makes comes up the stair you are standing on.", "Cool the ceiling ahead of you on the way down, or you will take the heat in the face.", "There is a small window at the back of the workshop. Venting it changes where the heat goes."]},
		{id = "random", name = "Next Call", tag = "Random house, fire, weather and people.", random = true},
	]


static func roll() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var shape: String = ["both", "both", "both", "fire", "rescue"][r.randi() % 5]
	var two := r.randf() < 0.6
	var fires := [["the living room", "living", [0.7, 0.5, 7.5]], ["the kitchen", "kitchen", [8.76, 0.8, 2.85]], ["the dining room", "dining", [2.7, 0.6, 2.6]], ["the garage", "garage", [10.1, 0.8, 4.1]], ["the main bedroom", "main bedroom", [1.2, 3.3, 7.5]], ["the back bedroom", "back bedroom", [1.3, 3.3, 2.5]]] if two else [
		["the kitchen", "kitchen", [4.35, 0.8, 0.5]], ["the living room", "living", [2.7, 0.5, 8.3]], ["the back bedroom", "back bedroom", [12.6, 0.5, 2.0]], ["the den", "den", [6.4, 0.7, 7.6]]]
	var spots := [["main bedroom", 0.65, 0.35], ["kids' room", 0.5, 0.72], ["nursery", 0.42, 0.62], ["back bedroom", 0.62, 0.58], ["laundry", 0.45, 0.55], ["bathroom", 0.45, 0.62], ["kitchen", 0.45, 0.48]] if two else [
		["den", 0.42, 0.42], ["front bedroom", 0.76, 0.55], ["back bedroom", 0.35, 0.5], ["bathroom", 0.5, 0.7], ["living", 0.82, 0.66]]
	var f: Array = fires[r.randi() % fires.size()]
	var people := []
	var who := ["a woman", "a man", "an elderly man", "a teenager"]
	for i in spots.size():
		var j := r.randi_range(i, spots.size() - 1)
		var t = spots[i]; spots[i] = spots[j]; spots[j] = t
	var want: int = 0 if shape == "fire" else (r.randi_range(2, 3) if shape == "rescue" else (r.randi_range(1, 3) if two else r.randi_range(1, 2)))
	for s in spots:
		if s[0] == f[1] or people.size() >= want: continue
		var kid := r.randf() < 0.3
		people.append(["a child" if kid else who[r.randi() % 4], s[0], s[1], s[2], r.randf() * TAU, kid])
	var rain := r.randf() < 0.3
	return {id = "random", name = "Next Call", goal = shape, collapse_at = (0.44 if shape == "rescue" else (0.5 if two else 0.42)), clutter = [0.0, 0.1, 0.2, 0.35, 0.6, 0.9][r.randi() % 6], plan = "two_storey" if two else "bungalow", seed = r.randi() % 1000, fire = f[2], burn = (r.randi_range(170, 240) if shape == "rescue" else r.randi_range(34, 52)), growth = (r.randf_range(0.6, 0.75) if shape == "rescue" else r.randf_range(0.34, 0.5)), locked = r.randf() < 0.5, open = [r.randi_range(7, 11)] if two else [r.randi_range(2, 5)], wet = 1.0 if rain else r.randf() * 0.5, rain = rain, par = 300 + 40 * people.size(), people = people,
		gas = f[1] == "kitchen" and r.randf() < 0.35,
		brief = "%s %s home, fire reported in %s. %s unaccounted for. No word on where.%s" % ["Rain tonight." if rain else "Dry night.", "Two-storey" if two else "Single-storey", f[0], ["Nobody", "One person", "Two people", "Three people"][people.size()], " It was well alight before anyone called it in: command has written the building off." if shape == "rescue" else ""],
		tips = ["Walk around the outside first. Look for glow and pushing smoke.", "Search with the thermal camera, room by room.", "Close doors behind you."]}
