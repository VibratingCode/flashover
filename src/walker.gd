class_name Walker
extends RefCounted
## The rules for anybody on foot in the building, you and the crew alike:
## a capsule that slides along what it meets, stands on what will bear it,
## and steps onto anything low enough to step onto. Nothing else.

const STEP := 0.32        # the highest thing that is a step and not a wall
const RADIUS := 0.24
const SLOPE := 52.0       # degrees; steeper than this is not a floor
const SNAP := 0.35


## A body that slides can walk a slope but not climb a kerb, and a house is
## full of kerbs: a threshold, a hearth, the edge of a landing, a board that
## has come down. So when a move on the ground gets nowhere, see whether the
## thing in the way is low enough to step onto, and if it is, step onto it.
static func step_up(b: CharacterBody3D, want: Vector3, from: Vector3, dt: float) -> void:
	var sp := want.length()
	if sp < 0.15: return
	var went := Vector3(b.global_position.x - from.x, 0.0, b.global_position.z - from.z).dot(want / sp)
	if went > sp * dt * 0.35: return                               # getting there: leave it alone
	var probe := want / sp * maxf(sp * dt, 0.03) * 2.5
	var xf := b.global_transform
	# Only when something is in the way at foot level. Setting off from a
	# standstill is slow too, and without this the first paces of every walk
	# were taken as "stuck" and thrown forward: a tap on a key was a lurch.
	if not b.test_move(xf, probe): return
	if b.test_move(xf, Vector3(0.0, STEP, 0.0)): return            # no room overhead
	xf.origin.y += STEP
	if b.test_move(xf, probe): return                              # shut up there too: a wall
	xf.origin += probe
	var land := KinematicCollision3D.new()
	if not b.test_move(xf, Vector3(0.0, -STEP - 0.05, 0.0), land): return   # nothing to stand on
	if land.get_normal().angle_to(Vector3.UP) > b.floor_max_angle: return
	var to: Vector3 = xf.origin + land.get_travel()
	if to.y - b.global_position.y < 0.02: return                   # level or a drop: not a step
	b.global_position = to + Vector3(0.0, 0.003, 0.0)
