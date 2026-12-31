class_name Missions
extends RefCounted
## The calls. Positions are in house-local metres. fire = [x, height, z].

static func all() -> Array:
	return [
		{id = "supper", name = "Supper's on Fire", tag = "Bungalow. Kitchen fire, one person inside.", plan = "bungalow", seed = 3, fire = [4.35, 0.8, 0.5], burn = 42, growth = 0.36, locked = false, open = [], wet = 0.2, rain = false, par = 240,
			people = [["the grandfather", "den", 0.42, 0.42, 0.6, false]],
			brief = "A pan fire has taken the kitchen. The caller got out. Her father was watching television in the den, on the far side of the hall, and isn't answering.",
			tips = ["Take the nozzle from the engine's pump panel.", "The nozzle turns through 64 settings. A narrow stream reaches and knocks fire down; a wide one cools gas and shields you, but won't carry.", "Short bursts into the hot gas above you, then put water on what is actually burning.", "Stay low, and bring him to the orange mat by the ambulance."]},
		{id = "night", name = "Night Light", tag = "Two storeys. Fire below, family asleep above.", plan = "two_storey", seed = 3, fire = [0.7, 0.5, 7.5], burn = 40, growth = 0.38, locked = true, open = [7], wet = 0.3, rain = false, par = 330,
			people = [["the mother", "main bedroom", 0.65, 0.35, 1.9, false], ["the boy", "kids' room", 0.5, 0.72, 0.3, true]],
			brief = "Neighbours report flames in the front room. A mother and her son are upstairs. The front door is locked, and the stairs are pulling smoke up like a chimney.",
			tips = ["Force the door with the axe: three good hits.", "Send your partner upstairs to search while you hold the stairs.", "A closed door buys a person minutes. Shut doors behind you.", "The thermal camera sees people through smoke."]},
		{id = "shop", name = "Shop Class", tag = "Garage fire with propane cylinders.", plan = "two_storey", seed = 8, fire = [10.1, 0.8, 4.1], burn = 34, growth = 0.34, locked = false, open = [], wet = 0.1, rain = false, par = 300, tanks = [[9.35, 8.7], [13.45, 8.6]],
			people = [["the apprentice", "laundry", 0.45, 0.55, 0.9, false]],
			brief = "A workbench fire in an attached garage. The owner's nephew ran back for the dog and is somewhere past the garage. Two propane cylinders are stored inside by the overhead door.",
			tips = ["A cylinder that screams is about to burst. Cool it first, from a distance.", "The laundry connects to the kitchen and to the garage.", "Opening the overhead door feeds the fire air. Have water ready."]},
		{id = "tight", name = "Closed Up Tight", tag = "Bungalow. A starved fire behind a closed door.", plan = "bungalow", seed = 6, fire = [12.6, 0.5, 2.0], burn = 130, growth = 0.6, locked = true, open = [], wet = 0.4, rain = false, par = 300, sealed = "back bedroom",
			people = [["the lodger", "front bedroom", 0.76, 0.55, 2.4, false]],
			brief = "Smoke is pushing from the eaves but no flame is showing. The back bedroom windows are boarded and the fire has used up its air. A lodger rents the front bedroom across the hall.",
			tips = ["That room is waiting for oxygen. If you open its door, it will come to you.", "Check every door for heat with the thermal camera.", "Open it from the side, low, with fog flowing. Or get the lodger out first."]},
		{id = "gas", name = "Gas Leak", tag = "Two storeys, rain. A fed fire and three people.", plan = "two_storey", seed = 12, fire = [8.76, 0.8, 2.85], burn = 44, growth = 0.42, locked = false, open = [3, 8], wet = 1.0, rain = true, par = 420, gas = true,
			people = [["the father", "back bedroom", 0.62, 0.58, 0.8, false], ["the baby's sister", "nursery", 0.42, 0.62, 2.0, true], ["the aunt", "laundry", 0.4, 0.55, 1.2, false]],
			brief = "The stove line has failed and is feeding the kitchen fire. Three people are inside: one in the laundry, two upstairs.",
			tips = ["Water won't hold a gas fire. Shut the valve on the right-hand outside wall of the house.", "The laundry is right next to the kitchen. Its closed door won't last.", "The engine carries 1,900 litres. Connect the hydrant if this runs long."]},
		{id = "random", name = "Next Call", tag = "Random house, fire, weather and people.", random = true},
	]


static func roll() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.randomize()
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
	for s in spots:
		if s[0] == f[1] or people.size() >= (r.randi_range(1, 3) if two else r.randi_range(1, 2)): continue
		var kid := r.randf() < 0.3
		people.append(["a child" if kid else who[r.randi() % 4], s[0], s[1], s[2], r.randf() * TAU, kid])
	var rain := r.randf() < 0.3
	return {id = "random", name = "Next Call", plan = "two_storey" if two else "bungalow", seed = r.randi() % 1000, fire = f[2], burn = r.randi_range(34, 52), growth = r.randf_range(0.34, 0.5), locked = r.randf() < 0.5, open = [r.randi_range(7, 11)] if two else [r.randi_range(2, 5)], wet = 1.0 if rain else r.randf() * 0.5, rain = rain, par = 300 + 40 * people.size(), people = people,
		gas = f[1] == "kitchen" and r.randf() < 0.35,
		brief = "%s %s home, fire reported in %s. %s unaccounted for. No word on where." % ["Rain tonight." if rain else "Dry night.", "Two-storey" if two else "Single-storey", f[0], ["Nobody", "One person", "Two people", "Three people"][people.size()]],
		tips = ["Walk around the outside first. Look for glow and pushing smoke.", "Search with the thermal camera, room by room.", "Close doors behind you."]}
