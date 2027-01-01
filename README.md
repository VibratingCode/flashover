# Flashover (beta)

First-person house firefighting. Get them out, then put it out.

The fire is simulated, not scripted. Heat, smoke, oxygen, carbon monoxide and air movement run on the graphics card, so a closed door holds a fire back, a starved room flashes when you open it, and water cools what it lands on.

The hose is simulated too. The nozzle turns through **64 settings** between a straight stream and a wide fog, and the hydraulics behind it are real: pump pressure minus friction loss down the line gives the pressure at the tip, which sets the flow, the droplet size, the reach and the kick you have to hold. Fine droplets boil in hot gas and take the heat with them; a straight stream mostly does not.

![A sofa burning in the living room](docs/living-room.jpg)

| Straight stream | Fog |
|---|---|
| ![Straight stream hitting a burning sofa](docs/straight-stream.jpg) | ![Fog pattern cooling the room](docs/fog.jpg) |

## Play (Windows)
Download `Flashover-windows.zip` from [Releases](../../releases), unzip it and run `Flashover.exe`. Windows may warn you because the file isn't signed: choose *More info*, then *Run anyway*.

It needs a graphics card or chip with Vulkan. A gamepad is picked up as soon as you touch it.

| | Gamepad | Keyboard and mouse |
|---|---|---|
| Move, hurry | Left stick, click it | WASD, Shift |
| Look and aim | Right stick | Mouse |
| Spray or swing the axe | RT | Left button |
| Nozzle, one click at a time | D-pad up / down (hold to sweep) | Q / R, or wheel |
| Squeeze open to fog | Hold LT (springs back) | — |
| Snap: straight ↔ last fog | X | Right button |
| Radio the crew and the pump | Click right stick, then one button | Space, then one key (1 2 3 4, Q R, E X F) |
| Tools | LB / RB, or D-pad | 1, 2, 3 |
| Doors, people, hydrant, gas | A | E |
| Crouch | B | C or Ctrl |
| Helmet lamp | Y | F |
| Put the line down | View | G |
| Haul the slack in (shortest way back to you) | — | H |
| Ladder: have it pitched, then climb | Radio card, then A at its foot | Space then V, then E at its foot; W / S to climb |
| Take a picture | — | F12 (with Shift, without the gauges) |
| Pause | Menu | Esc |

**Tips:** stay low. Smoke and heat build down from the ceiling as a layer and spill under door heads, up stairwells and out of windows, so the air near the floor is cooler and clearer, and an opening above you is where it is all going. Cool the ceiling before you go in. The thermal camera shows which doors are hot.

### The nozzle
Click 1 is a straight stream: it throws about 13 m, punches through to the seat of the fire and knocks a burning object out fast, but it does little to the hot gas overhead and gives you no cover. Click 64 is a wide fog: only about 7 m of reach, but it turns the water to steam in the hot layer, drops a room's temperature fast and puts a curtain between you and the radiant heat. The middle of the dial is where most interior work is done. On a big, well-fed fire a straight stream alone will lose; fog wins it.

### The crew
Your partner and the pump operator are on the radio. They find their own way through the house, open doors, search room by room and carry people out, and they will raise or drop the pump pressure for you — which you will see at the tip and feel in the kick.

### The call
Not every call is the same job. Some are a fire in an empty house and the building is all you have to save. Some are a write-off before you arrive and you are there for the people only. Most are both, in that order. One or two are on the clock.

If you do not get on top of it, the building keeps going. Watch the thin bar at the bottom of the gauges: when it fills, the whole place is alight, the evacuation tones go, and you have thirty seconds to be outside — carrying someone or not. How long that takes is set per call.

The worst calls are not house fires you can walk into with one line. Fuel burning across a garage floor, which water only spreads and foam shuts. A top floor gone and fire through the roof, which is what the gun on the engine is for. Solvent drums alight in a cellar with one way down. A terrace burning on two floors with the row either side of it. Dispatch will not send a department that does not carry what the job needs.

### Not only houses
A car alight on a drive with its nose against the garage door: tyres go one at a time, then the struts on the bonnet and the boot, and the house is the thing you are really there to save. Two cars met in the road, fuel running under both and people lying where they got to: that is a foam job, and the people come first. An electric car on charge in a garage: water over the top does nothing for the battery, which keeps venting and relighting whatever you have just put out until you get the line low under the sill and keep it there.

A primary school on two floors with a corridor of classrooms each side, a cottage hospital where the people you are looking for are in bed and cannot help you — and where the oxygen store is two doors from the kitchen — and a shopping arcade with open shopfronts onto one long concourse, so that smoke from any one shop is in all of them. These are bigger than any house, the search takes longer than your air likes, and they are where the second firefighter, the ladder and the gun earn their keep.

### Ladders
A career department carries a ground ladder and a regional service brings the turntable. Ask for it on the radio and your partner pitches it to the window you are looking at; climb it, clear the glass and go in — or carry someone out that way when the stairs are gone.

### The line
The attack line is a real length of hose laid where you have walked, and it runs out. The gauges show how much is off the bed, such as 45 of 60 metres. If you have wandered through three rooms and come up short, haul the slack in and it takes the shortest way back to you.

### The houses
Bungalows, two-storey houses, a narrow three-storey terrace with low ceilings and two flights of stairs, and a house with a cellar, where the fire is below you and everything it makes comes up the only way out. Some are tidy; some are packed with bagged clothes, newspaper stacked to the hip and plastic tubs in every doorway, which is both more fuel and less room to work.

### The station
You start as a volunteer company: a second-hand engine, steel cylinders, coats older than you are, and no thermal camera. It is enough to get people out of a house and not much more. Every call pays, and pays better for saving people and saving the building, and earns experience that promotes you. Between calls, *The station* spends it.

The department goes through three eras, and each one is bought as a charter. A **career department** has a modern engine: carbon-fibre sets, a 65 mm attack line, foam on board, a stronger pump, a deck gun on the roof and a second firefighter. A **regional service** fields the far end of the job: long-duration sets, compressed-air foam, a remote monitor and a thermal drone over the roof. Nothing on the list is cosmetic, and each charter opens calls the smaller department is kept away from.

### Your body
Air goes out of the set at the rate you are working: about 24 L/min standing still, over 120 L/min running with someone over your shoulder in the heat. A 1800 L cylinder is 15–25 minutes of real work, not an hour. Heat gets through the kit over time and burns build up; crouching and a fog curtain hold it off. Anyone you find is dying on a real clock too — carbon monoxide, hypoxia and burns, each adding up.

## ROG Ally and other handhelds
Choose *Options > Graphics: handheld*. It is picked for you on computers without a separate graphics card. It uses thinner smoke and lowers the drawing resolution when needed to keep the game smooth. *Text: large* makes gauges and captions easier to read on a small screen.

## This is a beta
- It has not been tried on a real ROG Ally yet. If you do, turn on *Options > Frame rate* and say what you see.
- A Quest 3 version exists in this code, but this release is for Windows only.
- Your station carries over between sessions; deleting the save resets it.
- Please report bugs in [Issues](../../issues), with your graphics chip and which call you were on.

## Build it yourself
Open the folder in Godot 4.7.2 and press play. The headset version also needs the *Godot OpenXR Vendors* add-on and Godot's Android build template, which are not included here.

- `sim/` compute shaders for fire, smoke, air and water. `src/fire_sim.gd` drives them.
- `src/house.gd` floor plans, `src/props.gd` furniture, `src/street.gd` outside, `src/missions.gd` the calls.
- `src/player.gd` body, hands and tools. `src/game.gd` a call from dispatch to debrief.
- `tools/blender/` makes the models, and the flame and steam animations, in Blender. `tools/make_*.py` makes the textures, sounds and icon.

Tests (add `--audio-driver Dummy` to keep them silent):
- `tools/sim_test.tscn -- mode=open|sealed|hose` fire behaviour.
- `tools/play.tscn -- auto flat do=pad|bot|seat|cool|nozzle|crew|hud|tap|doors|layer|probe|perf mission=0` scripted play. `auto fakevr` runs the headset controls without a headset.
- `-- perf auto flat q=0` prints frame timings (`q` is 0 handheld, 1 balanced, 2 high).

Made with [Godot Engine](https://godotengine.org/license) and Blender.
