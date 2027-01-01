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


## The parts of the station a thing belongs to, in the order the shop shows them.
const CATS := [
	["charter", "Charters"],
	["air", "Breathing apparatus"],
	["gear", "Protective gear"],
	["water", "Pump and water"],
	["line", "The attack line"],
	["tools", "Tools"],
	["reach", "Ladders and the gun"],
	["crew", "The crew"],
	["rescue", "Rescue and medical"],
	["house", "The station"],
]


## Everything kit can change, with what an unequipped company has and how two
## pieces of kit that touch the same thing combine: the better of the two
## (max, min), one on top of the other (mul, add), or simply having it (or).
const RULE := {
	air = [1800.0, "max"],        # litres in the set
	work = [1.0, "mul"],          # how much air the same work takes
	heat = [1.0, "mul"],          # how fast heat gets through the coat
	burn = [1.0, "mul"],          # how badly a burn takes hold
	leak = [1.0, "mul"],          # how much smoke gets past the mask
	carry = [0.72, "add"],        # your pace with somebody over your shoulder
	door = [3.0, "min"],          # blows to force a locked door
	hose = [60.0, "max"],         # metres on the bed
	kick = [1.0, "mul"],          # how hard the nozzle pushes back
	flow = [1.0, "mul"],          # water through the same line at the same pressure
	big_line = [0.0, "or"],
	pump = [10.0, "max"],         # bar the pump can give
	hyd_bar = [0.0, "add"],       # bar more once the hydrant is feeding it
	tank = [1900.0, "max"],       # litres on board
	hyd_secs = [3.0, "min"],      # seconds to get the hydrant open
	bottle_secs = [2.5, "min"],   # seconds to change a cylinder
	foam = [0.0, "max"],          # litres of finished foam a call
	foam_rich = [1.0, "max"],
	gun = [0.0, "max"],           # 1 deck gun, 2 remote monitor
	gun_flow = [1.0, "mul"],
	crew = [1.0, "max"],          # firefighters with you
	crew_pace = [1.0, "mul"],     # how fast they move and search
	tic = [0.0, "max"],           # 1 a camera, 2 a good one
	lamp = [1.0, "max"],          # the helmet lamp
	fan = [1.0, "max"],           # the fan at the door
	drone = [0.0, "or"],
	meter = [0.0, "or"],          # a gas detector on your coat
	telemetry = [0.0, "or"],      # the crew's state on your display
	rehab = [0.0, "or"],          # somewhere to cool off at the engine
	rit = [0.0, "max"],           # times a call the crew will pull you out
	medic = [1.0, "mul"],         # how fast somebody you are carrying gets worse
	revive = [0.0, "max"],        # seconds after they stop breathing that the medics can still bring them back
	ladder = [0.0, "max"],        # 1 ground ladders, 2 the aerial as well
	pay = [1.0, "mul"],
	pay_flat = [0.0, "add"],
	xp = [1.0, "mul"],
	keep = [0.0, "add"],          # how much more of the building counts as saved
	warn = [0.0, "add"],          # seconds more to get out when it is coming down
	clock = [0.0, "add"],         # seconds more on a call with a clock
}


## What a department's kit adds up to: every entry of RULE, by name.
static func stats(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in RULE: out[k] = float(RULE[k][0])
	for u: Dictionary in kit():
		if not (u.id in d.owned) or not u.has("fx"): continue
		var fx: Dictionary = u.fx
		for k: String in fx:
			var v := float(fx[k])
			match str(RULE[k][1]):
				"max": out[k] = maxf(out[k], v)
				"min": out[k] = minf(out[k], v)
				"mul": out[k] *= v
				"add": out[k] += v
				"or": out[k] = 1.0 if v > 0.0 else out[k]
	return out


## Everything the budget can buy. era and rank gate it; cost is in dollars.
## A charter is a purchase like any other, and the dearest thing on the list.
## fx is what it does, in the terms of RULE: nothing here is for show.
static func kit() -> Array:
	return [
		# ================================================= volunteer company
		{id = "era_career", era = 0, cat = "charter", charter = 1, name = "Charter: Career Department", cost = 16000, rank = 3,
			what = "The town takes the company onto the payroll and buys it a proper engine.",
			why = "Opens the career equipment list, and dispatch starts sending you to the fires a volunteer company is kept away from."},
		{id = "demand", era = 0, cat = "air", name = "Second-stage demand valves", cost = 900, rank = 0, fx = {work = 0.94},
			what = "Regulators that give you air when you draw it and none when you do not.",
			why = "The same work takes about six percent less air."},
		{id = "cradle", era = 0, cat = "air", name = "Quick-change cylinder brackets", cost = 700, rank = 0, fx = {bottle_secs = 1.0},
			what = "Spare bottles racked on the engine with a quarter-turn coupling.",
			why = "Changing your cylinder at the engine takes a second instead of nearly three."},
		{id = "seal", era = 0, cat = "air", name = "Fit-tested masks", cost = 1200, rank = 1, fx = {leak = 0.6},
			what = "A facepiece sized and tested to each firefighter.",
			why = "Under hard work a mask lets a little smoke past. This cuts it by forty percent, so a long job poisons you far more slowly."},
		{id = "bottle", era = 0, cat = "air", name = "2,400 litre cylinders", cost = 2600, rank = 0, fx = {air = 2400.0},
			what = "Six hundred litres more air in every set.",
			why = "About a third longer in front of the fire before you have to leave."},
		{id = "lamp", era = 0, cat = "gear", name = "LED helmet lamps", cost = 600, rank = 0, fx = {lamp = 1.6},
			what = "A proper lamp on the helmet in place of the old bulb.",
			why = "Sixty percent more light where you are looking. In smoke it is the difference between a shape and a doorway."},
		{id = "hood", era = 0, cat = "gear", name = "Particulate hoods", cost = 1100, rank = 0, fx = {heat = 0.93, leak = 0.9},
			what = "Hoods that seal the gap between collar, mask and helmet.",
			why = "A little less heat reaches your neck and ears, and a little less smoke finds the seal."},
		{id = "gloves", era = 0, cat = "gear", name = "Structural gloves and boots", cost = 1400, rank = 1, fx = {burn = 0.85},
			what = "Lined leather in place of rubber and canvas.",
			why = "When your skin does get hot enough to burn, it burns fifteen percent more slowly."},
		{id = "gear", era = 0, cat = "gear", name = "Modern turnout gear", cost = 4200, rank = 1, fx = {heat = 0.62},
			what = "Current-standard coats, trousers and hoods in place of the old rubber ones.",
			why = "Heat gets through them far more slowly, so you can hold a position that used to burn you out."},
		{id = "storz", era = 0, cat = "water", name = "Quick-connect hydrant couplings", cost = 800, rank = 0, fx = {hyd_secs = 1.2},
			what = "Quarter-turn fittings on the supply hose and a hydrant wrench that fits.",
			why = "The hydrant is open in about a second, not three. You are back on the line that much sooner."},
		{id = "baffle", era = 0, cat = "water", name = "A bigger tank, baffled", cost = 1900, rank = 1, fx = {tank = 2400.0},
			what = "Five hundred litres more water on the old engine, and baffles so it can still take a corner.",
			why = "A quarter more water before you need the hydrant at all."},
		{id = "governor", era = 0, cat = "water", name = "Pump pressure governor", cost = 2400, rank = 2, fx = {pump = 11.5},
			what = "The pump holds the pressure the operator sets, and can be set higher.",
			why = "Eleven and a half bar at the pump in place of ten: more at the tip, and a longer throw."},
		{id = "pails", era = 0, cat = "water", name = "Class A foam, by the pail", cost = 2300, rank = 2, fx = {foam = 900.0},
			what = "Wetting agent poured into the tank by hand when you call for it.",
			why = "About nine hundred litres of foam solution a call. It soaks into furniture and clings where plain water runs off. Not enough for a burning liquid."},
		{id = "grip", era = 0, cat = "line", name = "Pistol-grip nozzles", cost = 900, rank = 0, fx = {kick = 0.85},
			what = "A grip under the bale, so the reaction goes into your arm and not your wrist.",
			why = "The open nozzle pushes back fifteen percent less. You can walk with it, and it wanders less."},
		{id = "bed75", era = 0, cat = "line", name = "A longer hose bed", cost = 1500, rank = 1, fx = {hose = 75.0},
			what = "Another length on the preconnect: seventy-five metres in place of sixty.",
			why = "Reaches the back room of the top floor with line to spare. The gauges show how much is out."},
		{id = "auto", era = 0, cat = "line", name = "Automatic nozzle", cost = 2100, rank = 2, fx = {flow = 1.1},
			what = "A nozzle that opens its own waterway to suit what the pump is sending.",
			why = "Ten percent more water from the same line at the same pressure, at every pattern."},
		{id = "halligan", era = 0, cat = "tools", name = "Halligan bar", cost = 650, rank = 0, fx = {door = 2.0},
			what = "The bar that goes with the axe: a fork, an adze and a pick.",
			why = "A locked door gives in two blows in place of three."},
		{id = "tic", era = 0, cat = "tools", name = "Thermal camera", cost = 2200, rank = 0, fx = {tic = 1.0},
			what = "One hand-held imaging camera for the crew.",
			why = "Until you have it you search by touch and by ear: listen for coughing. With it you see people and fire through smoke."},
		{id = "meter", era = 0, cat = "tools", name = "Gas detector", cost = 1300, rank = 1, fx = {meter = 1.0},
			what = "A four-gas meter clipped to your coat.",
			why = "Your display shows how much unburnt gas is in the air around you, and the meter calls it out when a room is ripe to light up in your face."},
		{id = "fan2", era = 0, cat = "tools", name = "A bigger fan", cost = 1700, rank = 1, fx = {fan = 1.5},
			what = "A petrol-driven positive-pressure fan in place of the electric one.",
			why = "Half as much air again through the front door: the smoke clears faster once the fire is knocked down. It feeds a fire that is not."},
		{id = "drill", era = 0, cat = "crew", name = "Weekly drill nights", cost = 1000, rank = 0, fx = {crew_pace = 1.12, xp = 1.05},
			what = "The company trains every Tuesday whether it wants to or not.",
			why = "Your partner moves and searches twelve percent faster, and every call teaches the company a little more."},
		{id = "pagers", era = 0, cat = "crew", name = "Pagers for the whole company", cost = 1600, rank = 1, fx = {clock = 30.0},
			what = "Everybody hears the call, not only whoever is near the siren.",
			why = "The company is on the road sooner: half a minute more on any call with a clock on it."},
		{id = "drag", era = 0, cat = "rescue", name = "Rescue webbing", cost = 700, rank = 0, fx = {carry = 0.08},
			what = "A loop of webbing in your pocket and the drill to use it.",
			why = "You move noticeably faster with somebody over your shoulder."},
		{id = "o2", era = 0, cat = "rescue", name = "Oxygen and a rescue mask", cost = 1800, rank = 1, fx = {medic = 0.5},
			what = "A small cylinder and a mask for the person you are carrying.",
			why = "Somebody on your shoulder takes in half the smoke on the way out. The long carry down from the top floor stops being the thing that kills them."},
		{id = "rit", era = 0, cat = "rescue", name = "Rapid intervention drill", cost = 2800, rank = 2, fx = {rit = 1.0},
			what = "Your partner trains to come and get you.",
			why = "Once a call, if you go down, you are dragged out to the street instead of the call ending there. You come round hurt and short of air."},
		{id = "breakfast", era = 0, cat = "house", name = "Pancake breakfast", cost = 500, rank = 0, fx = {pay_flat = 150.0},
			what = "The company's fundraiser, every month, in the engine bay.",
			why = "A hundred and fifty dollars on top of whatever each call pays."},
		{id = "covers", era = 0, cat = "house", name = "Salvage covers", cost = 1300, rank = 1, fx = {keep = 0.05},
			what = "Tarpaulins thrown over what the fire has not reached.",
			why = "More of the house counts as saved when the council adds it up, and the council pays by what is saved."},
		{id = "grant", era = 0, cat = "house", name = "County equipment grant", cost = 1500, rank = 1, fx = {pay = 1.08},
			what = "Somebody who knows how to fill in the forms.",
			why = "Eight percent more budget from every call."},
		# ================================================= career department
		{id = "era_regional", era = 1, cat = "charter", charter = 2, name = "Charter: Regional Fire and Rescue", cost = 48000, rank = 6,
			what = "The department merges into a regional service with a budget to match.",
			why = "Opens the regional equipment list and the calls nobody else in the county can take."},
		{id = "light", era = 1, cat = "air", name = "Carbon-fibre sets", cost = 5400, rank = 3, fx = {work = 0.86, carry = 0.05},
			what = "Composite cylinders instead of steel.",
			why = "Eight kilos off your back: you breathe less for the same work, and you move quicker with somebody over your shoulder."},
		{id = "telemetry", era = 1, cat = "air", name = "Set telemetry", cost = 4200, rank = 3, fx = {telemetry = 1.0},
			what = "Every set reports to the engine, and to your display.",
			why = "You can see what each of your firefighters is doing and where, without asking on the radio."},
		{id = "pbi", era = 1, cat = "gear", name = "PBI outer shells", cost = 6500, rank = 4, fx = {heat = 0.85, burn = 0.85},
			what = "The gold fabric: it does not char until far past where the old shells gave up.",
			why = "Another fifteen percent off the heat that reaches you, on top of whatever coat you have, and burns take hold more slowly."},
		{id = "cool", era = 1, cat = "gear", name = "Rehab on the engine", cost = 2600, rank = 3, fx = {rehab = 1.0},
			what = "Iced water, a misting fan and a seat on the tailboard.",
			why = "A few seconds at the engine brings your temperature down and gets your breath back, so the second entry starts fresh."},
		{id = "pump", era = 1, cat = "water", name = "New pump and tank", cost = 9000, rank = 4, fx = {pump = 14.0, tank = 3000.0},
			what = "Fourteen bar at the pump, and three thousand litres on board.",
			why = "More pressure at the tip, longer reach, and water for a long fight before you need the hydrant."},
		{id = "ldh", era = 1, cat = "water", name = "Large-diameter supply hose", cost = 5200, rank = 3, fx = {hyd_bar = 1.5},
			what = "A 125 mm supply line from the hydrant in place of the old 65.",
			why = "Once the hydrant is open the pump has a bar and a half more to give you."},
		{id = "foam", era = 1, cat = "water", name = "Foam proportioner", cost = 7500, rank = 3, fx = {foam = 4000.0},
			what = "A concentrate tank on the engine, metered into your line on a word to the pump.",
			why = "Foam clings where water runs off, and it is the only thing that shuts a burning liquid. Four thousand litres of it a call."},
		{id = "line", era = 1, cat = "line", name = "65 mm attack line", cost = 6800, rank = 3, fx = {big_line = 1.0},
			what = "A bigger hose and a bigger nozzle.",
			why = "Far more water for the same pump pressure, and less lost to friction down the line. It is heavier to drag."},
		{id = "bed90", era = 1, cat = "line", name = "Triple-layer hose load", cost = 4800, rank = 3, fx = {hose = 90.0},
			what = "Ninety metres packed so it pays off your shoulder as you walk.",
			why = "Half as much line again as the bed you started with."},
		{id = "lowp", era = 1, cat = "line", name = "Low-pressure fog nozzles", cost = 3900, rank = 3, fx = {kick = 0.85, flow = 1.05},
			what = "Nozzles built to make a good pattern at five bar in place of seven.",
			why = "Less reaction in your hands and a little more water, together."},
		{id = "rabbit", era = 1, cat = "tools", name = "Hydraulic door opener", cost = 3400, rank = 3, fx = {door = 1.0},
			what = "A hand-pumped ram that spreads a door from its frame.",
			why = "Any locked door opens on the first blow."},
		{id = "tic2", era = 1, cat = "tools", name = "High-resolution thermal camera", cost = 5800, rank = 4, fx = {tic = 2.0},
			what = "Four times the pixels and a wider lens.",
			why = "A sharper picture and a wider view: you can tell a person from a hot radiator across a room, and see the whole room from the door."},
		{id = "deck", era = 1, cat = "reach", name = "Deck gun", cost = 11000, rank = 4, fx = {gun = 1.0},
			what = "A monitor bolted to the top of the engine: 1,900 litres a minute, thrown thirty metres.",
			why = "Four hand lines' worth of water on a roof or through a window, on your word. It empties the tank in a minute and a half, so it wants the hydrant."},
		{id = "tips", era = 1, cat = "reach", name = "Stacked tips for the gun", cost = 4200, rank = 4, fx = {gun_flow = 1.25},
			what = "A set of smooth-bore tips, the biggest fifty millimetres across.",
			why = "A quarter more water from the gun on the engine, whichever gun it is."},
		{id = "ladder1", era = 1, cat = "reach", name = "Ground ladders", cost = 4800, rank = 3, fx = {ladder = 1.0},
			what = "A ten-metre extension ladder and a roof ladder on the engine.",
			why = "Your crew pitch it to a window on your word. You can climb it, go in above the fire, and bring somebody down it without going near the stairs."},
		{id = "crew", era = 1, cat = "crew", name = "A second firefighter", cost = 12000, rank = 4, fx = {crew = 2.0},
			what = "Another pair of hands on the crew.",
			why = "Two of them can search while you hold the fire. On a house with people on two floors, it is the difference."},
		{id = "crewtic", era = 1, cat = "crew", name = "A camera for the crew", cost = 4600, rank = 3, fx = {crew_pace = 1.2},
			what = "A second thermal camera, carried by whoever you send to search.",
			why = "They search a fifth faster, because they are no longer doing it by feel."},
		{id = "officer", era = 1, cat = "crew", name = "Company officer course", cost = 5000, rank = 4, fx = {xp = 1.1, pay = 1.05},
			what = "You, on a course, for six weeks.",
			why = "Every call is worth ten percent more experience and a little more budget."},
		{id = "medic1", era = 1, cat = "rescue", name = "A paramedic on the engine", cost = 7000, rank = 4, fx = {medic = 0.6, revive = 45.0},
			what = "One of the crew is a paramedic, with the drugs and the monitor.",
			why = "Somebody who stopped breathing less than three quarters of a minute before you reach the ambulance can still be brought back."},
		{id = "rit2", era = 1, cat = "rescue", name = "Rapid intervention pack", cost = 5600, rank = 4, fx = {rit = 2.0},
			what = "A spare set, a drag sheet and a crew that does nothing else.",
			why = "They will come and get you twice in one call."},
		{id = "ins", era = 1, cat = "house", name = "Insurers' salvage contract", cost = 4400, rank = 3, fx = {keep = 0.06, pay = 1.06},
			what = "The insurers pay the department for what it saves.",
			why = "More of the building counts as saved, and every call pays six percent more."},
		{id = "mutual", era = 1, cat = "house", name = "Mutual aid agreement", cost = 6000, rank = 4, fx = {clock = 45.0, warn = 8.0},
			what = "The next town's engine starts rolling when yours does.",
			why = "Three quarters of a minute more on any call with a clock, and eight seconds more to get out when a building starts to come down."},
		# ================================================= regional fire and rescue
		{id = "long", era = 2, cat = "air", name = "Long-duration sets", cost = 9000, rank = 6, fx = {air = 3600.0},
			what = "Twin 1,800 litre cylinders: 3,600 litres on your back.",
			why = "Twice the air of the set you started with. Long enough to finish a job in one entry."},
		{id = "reg2", era = 2, cat = "air", name = "Second-generation regulators", cost = 7000, rank = 6, fx = {work = 0.92, leak = 0.5},
			what = "A regulator that keeps the mask at pressure however hard you pull on it.",
			why = "Eight percent less air for the same work, and half the smoke past the seal."},
		{id = "silver", era = 2, cat = "gear", name = "Aluminised proximity gear", cost = 15000, rank = 6, fx = {heat = 0.72},
			what = "Reflective outer layers, as worn at a fuel fire.",
			why = "Throws most of the radiant heat straight back. You can stand in front of a fire that would drive anyone else out of the room."},
		{id = "pump2", era = 2, cat = "water", name = "Two-stage pump", cost = 14000, rank = 6, fx = {pump = 17.0, tank = 4000.0},
			what = "Seventeen bar, and a four thousand litre tank behind it.",
			why = "The reach to put a hand line through a second-floor window from the lawn."},
		{id = "tender", era = 2, cat = "water", name = "A water tender on every call", cost = 12000, rank = 6, fx = {tank = 9000.0},
			what = "A second vehicle that carries nothing but water.",
			why = "Nine thousand litres before anybody has to find a hydrant."},
		{id = "cafs", era = 2, cat = "water", name = "Compressed-air foam", cost = 16000, rank = 6, fx = {foam = 8000.0, foam_rich = 1.8, kick = 0.55},
			what = "Air injected at the pump, so the line carries finished foam instead of water.",
			why = "Each litre does several times the work and sticks to ceilings. A line full of it is half the weight and kicks half as hard. Eight thousand litres a call."},
		{id = "bed120", era = 2, cat = "line", name = "High-rise hose packs", cost = 9000, rank = 6, fx = {hose = 120.0},
			what = "A hundred and twenty metres, in packs the crew carry in and couple up.",
			why = "Twice the line you started with. There is no room in any building on the board it will not reach."},
		{id = "remote", era = 2, cat = "reach", name = "Remote monitor", cost = 21000, rank = 7, fx = {gun = 2.0},
			what = "A 3,800 litre a minute gun, steered by the pump operator from a screen.",
			why = "Twice the water of the deck gun, and it follows your word in a second or two instead of ten."},
		{id = "aerial", era = 2, cat = "reach", name = "Aerial ladder", cost = 26000, rank = 7, fx = {ladder = 2.0},
			what = "A thirty-metre turntable ladder on its own vehicle.",
			why = "Raised to the roof or a top-floor window on your word. A way in and a way out that does not go through the fire."},
		{id = "drone", era = 2, cat = "tools", name = "Thermal drone", cost = 14000, rank = 6, fx = {drone = 1.0},
			what = "A camera over the roof before you are off the engine.",
			why = "Tells you on the radio which rooms are burning and where it can see somebody, and keeps telling you as it changes."},
		{id = "academy", era = 2, cat = "crew", name = "Regional training academy", cost = 13000, rank = 6, fx = {xp = 1.2, crew_pace = 1.1},
			what = "A burn building, a smoke maze and instructors who do nothing else.",
			why = "A fifth more experience from every call, and a crew that moves like one."},
		{id = "medic2", era = 2, cat = "rescue", name = "Advanced life support unit", cost = 16000, rank = 6, fx = {medic = 0.6, revive = 90.0},
			what = "A doctor-led ambulance attached to every working fire.",
			why = "A minute and a half after somebody stops breathing they can still be brought back."},
		{id = "sensor", era = 2, cat = "house", name = "Collapse sensors", cost = 11000, rank = 6, fx = {warn = 15.0},
			what = "Lasers on the walls and a safety officer watching them.",
			why = "Fifteen seconds more warning when a building is about to come down."},
		{id = "comms", era = 2, cat = "house", name = "Incident command unit", cost = 18000, rank = 7, fx = {pay = 1.12, clock = 60.0},
			what = "A command vehicle with a board, a radio room and somebody to run them.",
			why = "Twelve percent more budget from every call, and a minute more on any call with a clock."},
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
