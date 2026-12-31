# Flashover (beta)

First-person house firefighting. Get them out, then put it out.

The fire is simulated, not scripted. Heat, smoke, oxygen and air movement run on the graphics card, so a closed door holds a fire back, a starved room flashes when you open it, and water cools what it lands on.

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
| Fog or straight stream | Hold LT, or X | Right button |
| Tools | LB / RB, or D-pad | 1, 2, 3 |
| Doors, people, hydrant, gas | A | E |
| Crouch | B | C or Ctrl |
| Helmet lamp | Y | F |
| Pause | Menu | Esc |

**Tips:** stay low, because the air near the floor is cooler and clearer. Cool the ceiling before you go in. The thermal camera shows which doors are hot.

## ROG Ally and other handhelds
Choose *Options > Graphics: handheld*. It is picked for you on computers without a separate graphics card. It uses thinner smoke and lowers the drawing resolution when needed to keep the game smooth. *Text: large* makes gauges and captions easier to read on a small screen.

## This is a beta
- It has not been tried on a real ROG Ally yet. If you do, turn on *Options > Frame rate* and say what you see.
- A Quest 3 version exists in this code, but this release is for Windows only.
- Please report bugs in [Issues](../../issues), with your graphics chip and which call you were on.

## Build it yourself
Open the folder in Godot 4.7.2 and press play. The headset version also needs the *Godot OpenXR Vendors* add-on and Godot's Android build template, which are not included here.

- `sim/` compute shaders for fire, smoke, air and water. `src/fire_sim.gd` drives them.
- `src/house.gd` floor plans, `src/props.gd` furniture, `src/street.gd` outside, `src/missions.gd` the calls.
- `src/player.gd` body, hands and tools. `src/game.gd` a call from dispatch to debrief.
- `tools/blender/` makes the models, and the flame and steam animations, in Blender. `tools/make_*.py` makes the textures, sounds and icon.

Tests (add `--audio-driver Dummy` to keep them silent):
- `tools/sim_test.tscn -- mode=open|sealed|hose` fire behaviour.
- `tools/play.tscn -- auto flat do=pad|bot|seat|cool mission=0` scripted play. `auto fakevr` runs the headset controls without a headset.
- `-- perf auto flat q=0` prints frame timings (`q` is 0 handheld, 1 balanced, 2 high).

Made with [Godot Engine](https://godotengine.org/license) and Blender.
