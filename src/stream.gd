class_name Stream
extends RefCounted
## Hose and nozzle hydraulics for a 45 mm attack line with a combination nozzle (475 L/min at 7 bar).
## `p` is the pattern: 0 straight stream, 1 widest fog, in 64 clicks.

const STEPS := 64
const K := 179.5                # L/min per sqrt(bar) at the nozzle, 45 mm line
const LOSS := 1.4626e-5         # friction in the whole line, bar per (L/min)^2: 3.3 bar at full flow

## The line the station owns. The 65 mm upgrade flows far more for the same
## pressure, because a wider hose loses much less to friction.
static var k := K
static var loss := LOSS

static func fit(big: bool, more := 1.0) -> void:
	k = (258.0 if big else K) * more
	loss = 6.15e-6 if big else LOSS
const LATENT := 2500.0          # kJ to warm and boil a kilogram of water


static func snap(p: float) -> float:
	return roundf(clampf(p, 0.0, 1.0) * (STEPS - 1)) / (STEPS - 1)


static func click(p: float) -> int:
	return roundi(p * (STEPS - 1)) + 1


## Half the cone angle. The narrow end gets finer clicks, where a degree matters most.
static func half(p: float) -> float:
	return deg_to_rad(lerpf(0.6, 50.0, pow(p, 1.35)))


## Pressure at the tip in bar, flow in L/min, for a bale opened by `open`.
static func solve(pump: float, climb: float, bends: int, open := 1.0) -> Vector2:
	var head := maxf(0.0, pump - climb * 0.098)
	var kq := k * open
	var bar := head / (1.0 + loss * (1.0 + 0.05 * bends) * kq * kq)
	return Vector2(bar, kq * sqrt(bar))


## Speed of the water once the stream has settled, m/s. The jet leaves at sqrt(2p/rho); fog loses more to the teeth.
static func speed(p: float, bar: float) -> float:
	return sqrt(200.0 * maxf(bar, 0.05)) * lerpf(0.72, 0.42, p)


## Mean droplet diameter in mm: coarse in a straight stream, fine in fog, finer with pressure.
static func droplet(p: float, bar: float) -> float:
	return lerpf(3.0, 0.45, pow(p, 0.6)) * pow(7.0 / maxf(bar, 0.5), 0.33)


## Air drag as 1 / distance to slow by e.
static func drag(p: float) -> float:
	return lerpf(1.0 / 60.0, 1.0 / 2.2, pow(p, 1.5))


## Push on whoever holds it, in newtons.
static func reaction(flow: float, bar: float, p: float) -> float:
	return 0.2256 * flow * sqrt(maxf(bar, 0.0)) * cos(half(p))


## Air dragged along by the spray, m/s. A narrow fog moves the most; that is what clears a room through a window.
static func draught(p: float) -> float:
	return 0.4 + 2.8 * exp(-pow((p - 0.35) / 0.25, 2.0)) + 0.8 * p


## Share of a droplet boiled away per second in gas at `t` degrees.
static func boil(p: float, bar: float, t: float) -> float:
	if t < 70.0: return 0.0
	var d := droplet(p, bar)
	return 1.5 * (t - 60.0) / 540.0 / (d * d)
