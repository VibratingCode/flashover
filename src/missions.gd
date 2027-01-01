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
static var burn_override := -1.0     # tests: how long the fire has had before you arrive, whatever the call says


static func all() -> Array:
	return [
		{id = "supper", name = "Supper's on Fire", tag = "Bungalow. Kitchen fire, one person inside.", goal = "both", plan = "bungalow", seed = 3, fire = [4.35, 0.8, 0.5], burn = 42, growth = 0.4, locked = false, open = [], wet = 0.2, rain = false, par = 240, collapse_at = 0.42, clutter = 0.06,
			people = [["the grandfather", "den", 0.42, 0.42, 0.6, false]],
			brief = "A pan fire has taken the kitchen. The caller got out. Her father was watching television in the den, on the far side of the hall, and isn't answering.",
			tips = ["Take the nozzle from the engine's pump panel.", "The nozzle turns through 64 settings. A narrow stream reaches and knocks fire down; a wide one cools gas and shields you, but won't carry.", "Short bursts into the hot gas above you, then put water on what is actually burning.", "Stay low, and bring him to the orange mat by the ambulance."]},
		{id = "night", name = "Night Light", tag = "Two storeys. Fire below, family asleep above.", goal = "both", plan = "two_storey", seed = 3, fire = [0.7, 0.5, 7.5], burn = 40, growth = 0.41, locked = true, open = [7], wet = 0.3, rain = false, par = 330, collapse_at = 0.5, clutter = 0.2,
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
		{id = "gas", name = "Gas Leak", tag = "Two storeys, rain. A fed fire and three people.", goal = "both", plan = "two_storey", seed = 12, fire = [8.76, 0.8, 2.85], burn = 44, growth = 0.47, locked = false, open = [3, 8], wet = 1.0, rain = true, par = 420, collapse_at = 0.46, clutter = 0.1, gas = true,
			people = [["the father", "back bedroom", 0.62, 0.58, 0.8, false], ["the baby's sister", "nursery", 0.42, 0.62, 2.0, true], ["the aunt", "laundry", 0.4, 0.55, 1.2, false]],
			brief = "The stove line has failed and is feeding the kitchen fire. Three people are inside: one in the laundry, two upstairs.",
			tips = ["Water won't hold a gas fire. Shut the valve on the right-hand outside wall of the house.", "The laundry is right next to the kitchen. Its closed door won't last.", "The engine carries 1,900 litres. Connect the hydrant if this runs long."]},
		{id = "empty", name = "Nobody Home", tag = "Bungalow, empty. Save the building.", goal = "fire", plan = "bungalow", seed = 11, fire = [2.7, 0.5, 8.3], burn = 55, growth = 0.46, locked = true, open = [], wet = 0.2, rain = false, par = 240, collapse_at = 0.44, clutter = 0.05,
			people = [],
			brief = "A living room fire in a rented bungalow. The tenants are away and the neighbour who called is accounted for. Nobody is inside. This one is about the house.",
			tips = ["No search to do. Get water on it early and keep it in one room.", "A straight stream reaches the seat of the fire through a doorway. Use it.", "Every room you keep out of the fire is money the family gets to keep."]},
		{id = "written", name = "Written Off", tag = "Two storeys, well alight. Get them out and leave.", goal = "rescue", plan = "two_storey", seed = 21, fire = [2.7, 0.6, 2.6], burn = 220, growth = 0.52, locked = false, open = [1, 9], wet = 0.0, rain = false, par = 240, collapse_at = 0.44, collapse_secs = 30.0, clutter = 0.4,
			people = [["the father", "living", 0.3, 0.6, 1.0, false], ["the daughter", "kids\' room", 0.5, 0.5, 2.4, true], ["the grandmother", "back bedroom", 0.6, 0.45, 0.4, false]],
			brief = "This one was going before anyone called it in. Command has written the building off: it is a rescue, nothing more. Three people are still inside. Get them out and get out yourself.",
			tips = ["Do not fight this fire. Water is for making a way in and a way out, not for saving the house.", "Send your partner to search while you take the other floor.", "When the evacuation tones go, you have thirty seconds. Carry who you have and leave the rest."]},
		{id = "wind", name = "Before the Wind", tag = "A clock, and the house next door.", goal = "fire", plan = "two_storey", seed = 17, fire = [10.1, 0.8, 4.1], burn = 70, growth = 0.5, locked = false, open = [], wet = 0.1, rain = false, par = 300, limit = 330.0, collapse_at = 0.5, clutter = 0.25,
			people = [],
			brief = "A garage fire with a wind behind it. Nobody is inside, but the house next door is four metres away and the embers are already on its roof. Command gives you five and a half minutes before the second engine is committed next door and this one is left to burn.",
			tips = ["You are on a clock. Knock the main body down first and worry about hot spots after.", "A wide fog across the gap keeps embers off the neighbour.", "Open the overhead door only when you have water ready."]},
		{id = "terrace", name = "Three Floors Up", goal = "both", tag = "A narrow terrace. Low ceilings, two flights, a child at the top.", plan = "terrace", seed = 5, fire = [2.2, 0.52, 4.8], burn = 42, growth = 0.37, locked = false, open = [3, 5, 9], wet = 0.25, rain = false, par = 390, collapse_at = 0.46, clutter = 0.3,
			people = [["the grandmother", "main bedroom", 0.66, 0.5, 1.4, false], ["the boy", "kids\' room", 0.62, 0.42, 0.2, true]],
			brief = "A fire in the middle room of a three-storey terrace. The staircase runs straight up the middle of the house, all the way to the top floor, and the hall is already filling. A grandmother is on the first floor and a boy sleeps at the top.",
			tips = ["Both bedroom doors upstairs are standing open. That is the whole problem.", "That stairwell is a chimney with two flights in it. Everything you let past the ground floor goes to the boy.", "Shut that middle room door behind you and the two floors above get minutes."]},
		{id = "cellar", name = "Down the Stairs", goal = "both", tag = "A cellar fire. The worst place to put one.", plan = "cellar", seed = 9, fire = [3.3, -2.1, 1.2], burn = 60, growth = 0.41, locked = false, open = [7, 8], wet = 0.2, rain = false, par = 360, collapse_at = 0.48, clutter = 0.45,
			people = [["the homeowner", "workshop", 0.6, 0.4, 2.2, false]],
			brief = "The furnace room is alight and the only way in is down a straight flight from the back hall. Heat and smoke come back up that stair at you the whole way. The homeowner went down to look and has not come back up.",
			tips = ["Fire below you is the hardest fight there is. Everything it makes comes up the stair you are standing on.", "Cool the ceiling ahead of you on the way down, or you will take the heat in the face.", "There is a small window high in the workshop wall, under a grate in the lawn. Break it and the heat is drawn that way: toward him. Leave it until he is out.", "The door from the front hall to the back hall is the cellar door. While it is shut, the house above has time."]},
		# ---- the calls a volunteer company is kept away from. era is the least a
		# department must be; needs is the kit it must own; tier weights the pay.
		{id = "spill", name = "Two Hundred Litres", goal = "both", tag = "Fuel across a garage floor. Water will not hold it.", plan = "two_storey", seed = 23, era = 1, needs = ["foam"], tier = 1.8,
			fire = [9.9, 0.3, 6.4], burn = 34, growth = 0.55, locked = false, open = [6], wet = 0.0, rain = false, par = 420, collapse_at = 0.5, clutter = 0.2,
			spill = [{room = "garage", at = [9.1, 4.3, 13.4, 9.2], drums = [[9.0, 8.7, 0, false], [9.0, 9.4, 0, false], [10.3, 8.9, 1, true]], cans = [[13.5, 8.7, 1], [13.5, 9.2, 1]]}],
			people = [["the mechanic", "laundry", 0.5, 0.45, 1.0, false], ["his daughter", "kids' room", 0.5, 0.5, 2.4, true]],
			brief = "A man was decanting fuel in his garage when a drum went over and found the water heater's pilot. Two hundred litres are burning across the floor under his car. He got as far as the laundry. His daughter is in the room over the garage.",
			tips = ["This is a liquid fire. Water goes through it and throws it about. Call for foam on the radio before you open the nozzle.", "Lay the foam on gently, from the edge, and let it flow across. Driving a stream into the pool breaks the blanket.", "A blanket is not out. Where it breaks, the fuel lights again from anything still burning. Finish the whole pool.", "The overhead door is up, which is why it has air. Work from the drive, across the pool, towards the back.", "The room above the garage has a child in it and a floor that is being cooked from below."]},
		{id = "roof", name = "Through the Roof", goal = "both", tag = "Top floor gone, fire through the roof. This is what the gun is for.", plan = "two_storey", seed = 29, era = 1, needs = ["deck"], tier = 2.2,
			fire = [1.6, 3.3, 7.4], fires = [[1.5, 3.3, 2.4], [13.2, 3.3, 8.5]], vented = [[1.6, 7.4], [1.8, 2.4], [12.6, 8.0]], vent_radius = 2.4,
			burn = 110, growth = 0.55, load = 3.0, vent_at = 0.7, locked = true, open = [7, 8, 11], wet = 0.0, rain = false, par = 540, collapse_at = 0.66, collapse_secs = 30.0, clutter = 0.15,
			people = [["the mother", "nursery", 0.42, 0.62, 2.0, false], ["her father", "laundry", 0.55, 0.5, 2.0, false]],
			brief = "Three bedrooms are burning and it is through the roof in three places. A woman is in the fourth, the nursery at the back, behind a closed door, and nobody is going up those stairs while the top floor is like this. Her father is in the laundry, on the ground floor, under all of it.",
			tips = ["Get the hydrant on first. The gun empties the tank in a minute and a half.", "Look where you want the water and call the deck gun on the radio. On a sound roof it only wets slates: put it through the holes the fire has made, or a window.", "The gun buys you the stairs. While it works the top floor, get her father out from underneath.", "From the street the gun cannot reach the back slope. The back bedroom is yours, with the hand line.", "Shut the gun down before you go up for her. Nobody goes under a master stream, and her door will not hold for ever."]},
		{id = "solvent", name = "Cellar Full of Solvent", goal = "both", tag = "Drums burning below ground. One way down.", plan = "cellar", seed = 31, era = 2, needs = ["cafs", "long"], tier = 3.0,
			fire = [1.2, -2.2, 6.6], fires = [[6.4, -2.2, 9.0]], burn = 14, growth = 0.42, doors = 2.2, locked = false, open = [1, 4, 8], wet = 0.0, rain = false, par = 600, collapse_at = 0.6, clutter = 0.35,
			spill = [{room = "workshop", at = [0.4, 5.5, 4.0, 9.5], drums = [[0.45, 9.5, 0, false], [1.15, 9.55, 0, false], [0.5, 5.6, 0, false], [2.2, 8.9, 2, true]], cans = []},
				{room = "cellar", at = [5.0, 8.2, 7.7, 9.8], drums = [[7.55, 9.55, 0, false], [6.85, 9.6, 0, false], [7.6, 8.8, 0, false], [6.2, 9.1, 1, true]], cans = []}],
			people = [["the furniture restorer", "laundry", 0.6, 0.6, 1.4, false], ["his apprentice", "furnace room", 0.5, 0.3, 0.3, false]],
			brief = "A man strips and refinishes furniture in his cellar, and keeps the solvent down there with him: eight drums, in the workshop and stacked at the end of the passage outside it, and both are alight. The back door is standing open and feeding it. The only way down is the stair, and everything those drums make comes up it. Two people are still down there, behind doors they shut.",
			tips = ["Compressed-air foam on the line before you start down. Nothing else will hold this.", "Two pools. The one at the end of the passage is between you and the laundry door: blanket it first, from the foot of the stair.", "The workshop is on your right as you come off the stair. Its doorway is throwing fire across the passage. Blanket that before you walk past it.", "A blanket breaks down. Look behind you: if a pool lights again it is between you and the only way out.", "The furnace room and laundry doors are shut and that is what is keeping those two alive. Open them last, and get out.", "The door from the front hall to the back hall is the cellar door. Everything is behind it. Be low, and have the line open, when you open it."]},
		{id = "row", name = "The Whole Row", goal = "both", tag = "A terrace alight on two floors, the row either side of it, and three people.", plan = "terrace", seed = 37, era = 2, needs = ["remote", "crew"], tier = 3.2,
			fire = [2.2, 2.8, 8.6], fires = [[2.2, 5.0, 4.8], [2.2, 5.0, 8.8]], vented = [[2.2, 4.8], [2.2, 8.8]], vent_radius = 2.0,
			burn = 80, growth = 0.52, load = 3.0, locked = true, open = [5, 9, 10], wet = 0.0, rain = false, par = 540, limit = 600.0, collapse_at = 0.62, collapse_secs = 30.0, clutter = 0.3,
			people = [["the night-shift nurse", "back bedroom", 0.5, 0.5, 1.2, false], ["the old man", "dining", 0.5, 0.5, 0.6, false], ["the girl", "den", 0.5, 0.45, 2.2, true]],
			brief = "The front bedroom went first, then the floor above it, and now it is through the roof and working along the row. There are people on all three floors. Command gives you ten minutes before the row is evacuated and this house is left to it.",
			tips = ["Hydrant, then the monitor onto the roof where it is through. It will hold the top of the house while you work.", "Send both your firefighters to search. You cannot carry three people yourself in ten minutes.", "The girl is on the top floor at the back, behind a closed door, with the fire in the front room of her floor.", "Move the monitor as the fire moves. It follows your word in a second or two."]},
		# ---- vehicles. A car is not a small house: it is tyres, struts, a tank, and now a battery.
		{id = "drive", where = "Car on a drive", job = "Put the car out before the house takes", name = "Car on the Drive", tag = "A hatchback alight against a garage door. Stop it taking the house.", goal = "fire", plan = "two_storey", seed = 41, grid = Vector3i(36, 28, 36),
			fire = [11.25, 0.7, 11.2], burn = 30, growth = 0.5, locked = true, open = [], wet = 0.0, rain = false, par = 210, collapse_at = 0.5, clutter = 0.1, outdoors = true, task = "THE CAR, THEN THE HOUSE",
			cars = [{at = [11.25, 12.6], yaw = 180.0, color = Color(0.5, 0.05, 0.04), hot = true}],
			people = [],
			brief = "A hatchback is alight on a drive, nose against the garage door. The family are out on the pavement and accounted for. Nobody is inside. Put the car out before the house takes the fire off it.",
			tips = ["Come at a burning car from a corner, never square on to the bonnet or the boot. Bumper rams and struts go off like shot.", "Knock it down from a distance with a straight stream, then close in and open the pattern.", "Wet the garage door and the wall above it. The car is lost already. The house is not."]},
		{id = "rtc", where = "Road collision", job = "Get the people clear, then put the cars out", name = "Two in the Road", tag = "A collision in the street. Two cars, fuel on the road, two people down.", goal = "both", plan = "bungalow", seed = 43, grid_at = Vector3(5.0, 0.0, 10.0), era = 1, needs = ["foam"], tier = 1.7,
			fire = [21.2, 0.7, 21.9], burn = 22, growth = 0.5, locked = false, open = [], wet = 0.0, rain = true, par = 300, collapse_at = 0.5, clutter = 0.05, outdoors = true, no_collapse = true,
			cars = [{at = [20.5, 20.5], yaw = 90.0, color = Color(0.74, 0.75, 0.77), hot = true}, {at = [20.9, 23.5], yaw = 170.0, color = Color(0.1, 0.17, 0.32), hot = true}],
			spill = [{room = "", at = [20.3, 21.5, 22.9, 23.9], drums = [], cans = []}],
			people = [["the driver", "@", 18.2, 18.4, 1.2, false], ["her passenger", "@", 23.8, 24.9, 0.7, false]], task = "PEOPLE, THEN THE CARS",
			brief = "Two cars have met in the road outside number fourteen and one of them is alight. Fuel is running. The driver got herself out and went down by the kerb. Her passenger is on the ground on the far side, a stride from the fire.",
			tips = ["The one on the far side is lying in what is about to burn. Get to them first, and go round the cars, not between them.", "Your partner can carry as well as you can. Look at the second casualty and call \"Take them out\".", "What is burning on the road is fuel. Call for foam before you open the nozzle, and lay it on from the edge.", "Tyres let go without warning. Stay off the wheels."]},
		{id = "ev", where = "Electric car in a garage", name = "On Charge", tag = "An electric car in runaway in the garage, and a family asleep over it.", goal = "both", plan = "two_storey", seed = 47, era = 1, needs = ["line"], tier = 2.0,
			fire = [11.6, 0.4, 6.9], burn = 9, growth = 0.5, locked = true, open = [], wet = 0.0, rain = false, par = 480, collapse_at = 0.5, clutter = 0.15,
			cars = [{room = "garage", at = [11.6, 6.9], yaw = 0.0, color = Color(0.8, 0.82, 0.84), hot = true, ev = true}],
			people = [["the father", "main bedroom", 0.5, 0.5, 1.2, false], ["his son", "kids\' room", 0.5, 0.5, 2.2, true]],
			brief = "An electric car has gone into thermal runaway on its charger, in the garage under the children's bedroom. You can knock the flames off it in a minute and it will be back in two: the heat is inside the battery, and it stays there until it is cold right through. Two people are asleep upstairs.",
			tips = ["Get the hydrant on. A battery takes thousands of litres, not hundreds.", "Water on the flames does nothing for the battery. Get low and put it under the car, at the floor pan, and hold it there.", "The helmet camera shows how hot the battery still is. It is not out until that reads nothing.", "The room over the garage is a child's bedroom. Send your partner up, or go yourself while the line holds the garage."]},
		# ---- public buildings. Long corridors, many rooms, and more people than one crew can carry.
		{id = "school", name = "After the Bell", tag = "A primary school, evening. The boiler room, and two people who stayed late.", goal = "both", plan = "school", seed = 51, era = 1, needs = ["crew"], tier = 2.2,
			fire = [22.3, 0.5, 1.2], fires = [[21.6, 0.5, 2.2]], burn = 42, growth = 0.5, locked = true, open = [14], wet = 0.0, rain = false, par = 480, collapse_at = 0.5, clutter = 0.0,
			people = [["the caretaker", "east corridor", 0.78, 0.5, 1.0, false], ["the teacher", "library", 0.3, 0.62, 2.0, false]],
			brief = "The boiler room at Millbrook Primary is alight and its door is standing open onto the east corridor. The caretaker went to look and has not come out. A teacher was marking in the library, upstairs at the other end of the building, and is not answering her phone. The school is locked for the night.",
			tips = ["The east fire exit opens straight onto the corridor the fire is in. Force it and you are ten steps from the caretaker.", "Shut the boiler room door if you can reach it. A corridor carries smoke the whole length of a building in a minute.", "The stair is in the entrance hall, in the middle. Send your partner up it for the teacher while you hold the corridor.", "Every classroom has a door. Shut the ones you pass: it is the difference between one room and a wing."]},
		{id = "lesson", name = "Third Period", tag = "A school in session. The science room upstairs, and a class that did not all get out.", goal = "both", plan = "school", seed = 53, era = 1, needs = ["crew", "ladder1"], tier = 2.6,
			fire = [21.5, 3.45, 8.3], fires = [[23.5, 3.6, 7.2], [21.5, 3.45, 10.1]], burn = 38, growth = 0.55, locked = false, open = [0, 18], wet = 0.0, rain = false, par = 540, collapse_at = 0.55, clutter = 0.0,
			people = [["the science teacher", "upper east corridor", 0.62, 0.5, 0.8, false], ["a boy", "art room", 0.25, 0.75, 0.4, true], ["a girl", "computer room", 0.55, 0.6, 2.1, true], ["the classroom assistant", "classroom 6", 0.5, 0.45, 1.4, false]],
			brief = "A bench fire in the science room on the upper floor got away from a teacher with an extinguisher. Most of the school is on the field being counted. Four are missing: the teacher, two children last seen running the wrong way along the upper corridor, and an assistant at the far end of the floor.",
			tips = ["The fire is at the top of the building and at one end. The stair is in the middle. Everything east of it upstairs is between you and the fire.", "The art room is next to the science room and has a window on the street. Look at it and call for the ladder.", "Two searchers go faster than one. Order your crew to search before you go up yourself.", "A child hides. Look under desks and behind doors, and use the camera if you have one."]},
		{id = "ward", name = "Night Shift", tag = "A cottage hospital at night. The kitchen, an oxygen store beside it, and patients who cannot walk.", goal = "both", plan = "hospital", seed = 57, era = 1, needs = ["crew"], tier = 2.8,
			fire = [18.15, 0.95, 0.5], fires = [[17.2, 1.75, 0.3]], burn = 44, growth = 0.5, locked = false, open = [11], wet = 0.0, rain = true, par = 600, collapse_at = 0.5, clutter = 0.0,
			tanks = [[13.55, 4.2, "oxygen"], [15.45, 3.7, "oxygen"], [15.45, 1.2, "oxygen"]],
			people = [["the night nurse", "corridor", 0.7, 0.45, 0.4, false], ["the man in bed two", "ward b", 0.171, 0.76, 1.57, false, 0.72], ["the woman in bed three", "ward b", 0.829, 0.32, -1.57, false, 0.72], ["the old soldier", "side room", 0.3, 0.72, 1.57, false, 0.72]],
			brief = "A pan was left on in the kitchen at St Anne's. The night nurse got most of ward B out in their beds before the corridor filled, and went back. Two patients are still in the ward, one is in the side room, and none of them can get up. The oxygen store is the next room along from the kitchen.",
			tips = ["They are in the beds, not on the floor. Look at the bed.", "Oxygen does not burn. It makes everything round it burn as if it were soaked in petrol. Keep that store cold, and keep its door shut.", "There is a fire exit at each end of the corridor. Ward B is at the east end: take them out that way, not through the smoke to the front.", "Three to carry and a nurse down in the corridor. You cannot do this alone: give your crew their orders first."]},
		{id = "evacuate", name = "Bed Nine", tag = "A hospital lost at the back. Six people in beds at the front. Get them out and get out.", goal = "rescue", plan = "hospital", seed = 59, era = 2, needs = ["crew", "medic1"], tier = 3.2,
			fire = [21.5, 0.8, 1.2], fires = [[24.2, 0.8, 1.5], [16.5, 0.6, 2.6], [18.15, 0.95, 0.5], [21.5, 2.3, 3.8]], vented = [[21.5, 2.0], [24.5, 2.0]], vent_radius = 2.2, vent_at = 0.6,
			burn = 130, growth = 0.55, load = 2.0, locked = false, open = [3, 11, 12, 13], wet = 0.0, rain = false, par = 420, collapse_at = 0.46, collapse_secs = 40.0, clutter = 0.0,
			tanks = [[13.55, 4.2, "oxygen"], [15.45, 3.7, "oxygen"]],
			people = [["the man in bed one", "ward a", 0.171, 0.26, 1.57, false, 0.72], ["the woman in bed two", "ward a", 0.171, 0.76, 1.57, false, 0.72], ["the man in bed four", "ward a", 0.829, 0.78, -1.57, false, 0.72],
				["the woman in bed six", "ward b", 0.171, 0.76, 1.57, false, 0.72], ["the boy in bed eight", "ward b", 0.829, 0.78, -1.57, true, 0.72], ["the old soldier", "side room", 0.3, 0.72, 1.57, false, 0.72]],
			brief = "The linen store went up like the stack of cloth it is, and it has the plant room, the kitchen and the roof over them. Command has written off the back of the building. Six patients are still in their beds at the front, in both wards and the side room, and the corridor between them and the fire is the only thing in the way.",
			tips = ["Do not fight this fire. Water is for the corridor: keep it between the fire and the wards.", "Give both your firefighters a ward. You take what is left.", "Shut every door on the back of the corridor that you pass. Each one is minutes.", "When the tones go you have forty seconds. Whoever you are carrying, keep carrying; leave the rest."]},
		{id = "arcade", name = "Closing Time", tag = "A shopping arcade. A clothes shop alight from wall to wall, and four people somewhere in the smoke.", goal = "both", plan = "arcade", seed = 61, era = 2, needs = ["crew", "deck"], tier = 3.0,
			fire = [4.6, 0.9, 10.5], fires = [[1.6, 0.9, 11.8]], burn = 36, growth = 0.58, locked = false, open = [0, 1], wet = 0.0, rain = false, par = 600, collapse_at = 0.5, clutter = 0.0,
			people = [["the shop assistant", "clothes shop", 0.87, 0.22, 0.6, false], ["the cook", "cafe kitchen", 0.5, 0.45, 1.2, false], ["a shopper", "toilets", 0.55, 0.62, 2.0, false], ["her son", "bookshop", 0.72, 0.5, 0.3, true]],
			brief = "A heater in the clothes shop at the Market Arcade caught a rail of coats at ten to six. The shop has an open front onto the concourse, and the smoke is already the length of it. The assistant tried to fight it. The café cook never came out of her kitchen. A woman and her son were separated in the crowd going for the doors.",
			tips = ["Clothes on rails are the fastest fire you will meet. The whole shop will be alight before you are off the engine.", "The shopfront windows are on the street. The deck gun through them knocks the fire down from outside while you go in by the doors.", "The concourse runs straight through to a back door. It is also a chimney lying on its side: stay low in it.", "The café kitchen has no door of its own to the concourse. You go through the café, and the café is next to the fire."]},
		{id = "stock", name = "Goods Inward", tag = "The arcade, three in the morning. A stock room full of cardboard, and a clock.", goal = "fire", plan = "arcade", seed = 63, era = 1, needs = ["deck"], tier = 2.4,
			fire = [4.6, 0.8, 0.5], fires = [[7.6, 0.8, 0.5]], burn = 60, growth = 0.5, load = 1.6, locked = true, open = [6], wet = 0.0, rain = true, par = 480, limit = 600.0, collapse_at = 0.5, clutter = 0.0,
			people = [],
			brief = "An alarm at the Market Arcade at three in the morning, and a glow in the high windows at the back. The stock room is alight, the door from it to the café kitchen was left open, and the building is locked and empty. Ten shops' worth of people work here. Command gives you ten minutes to show it can be held.",
			tips = ["Nobody is inside. Take the time to get the hydrant on and force the right door: the stock room has its own, at the back.", "Racked cardboard burns deep. Knock the flames down, then open the pattern and soak the stacks, or it comes back.", "The kitchen door is how it gets into the rest of the building. Get a line to it, or get it shut.", "Through the high windows at the back the deck gun reaches most of the room."]},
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
