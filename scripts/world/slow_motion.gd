class_name SlowMotion
extends RefCounted
## Slow motion, for a single player: the `time_slow` key (') puts the whole
## world at a quarter speed and takes it back, at any time; and with it on, a
## round ridden on the weapon camera (Y) is slowed further, by how fast it is
## going. A bullet from his own firearm ridden on the weapon camera is always
## slowed, to the firing range's speed (`BULLET`), and drawn as the bullet.
##
## Not with anybody else in the match. Every machine runs its own clock in
## step with the others, and one of them going at a quarter speed is simply
## somewhere else from then on: there is no slowing a shared world down for
## one player.
##
## The firing range keeps its own bullet camera and its own speeds; while it
## is slowing a ride this leaves the clock to it.
##
## The world is heard slowed with it, down to `SOUND_MIN` (`Sfx.slow`); the
## interface is not.

var world: World

## The key's switch: everything at `SLOW`.
var on := false
## The whole world, slowed.
const SLOW := 0.25
## A round being ridden, slowed further: to about this many metres a second on
## the screen, and no slower than `RIDE_MIN`.
const RIDE_SPEED := 120.0
const RIDE_MIN := 0.04
## How quickly the clock eases between speeds: per second of the screen, not
## of the game, or it would take four times as long to come back as to go.
const EASE := 5.0
## Sound follows the clock down only this far: a twentieth of its pitch is a
## rumble below hearing, and a third is still plainly a gunshot, slowed.
const SOUND_MIN := 0.3
## A bullet of his own, ridden: the firing range's speed, key or no key -- at
## a quarter, or at anything a missile could be watched at, a rifle round is
## across the town before the camera has settled on it.
const BULLET := 0.05
## The ride on now is a bullet of his. Kept through the moment the camera
## holds on the strike after the round itself is gone, as the range does, or
## the impact plays at full speed.
var _bullet := false

func _init(w: World) -> void:
	world = w

## Multiplayer, or about to be: no slow motion.
func shared() -> bool:
	return world.net != null and world.net.active

## The key was pressed.
func toggle() -> void:
	if shared():
		Sim.report("no slow motion in multiplayer: everybody shares one clock", Sim.Ev.BAD)
		return
	on = not on
	Sim.report("slow motion %s" % ("on — x%s, and slower still on the weapon camera (Y)" % str(SLOW)
		if on else "off"), Sim.Ev.INFO)

## What the clock should run at now.
func wanted() -> float:
	if shared() or not world.running:
		_bullet = false
		return 1.0
	var cam: ChaseCamera = world.cam if is_instance_valid(world.cam) else null
	var riding: bool = cam != null and cam.riding()
	if not riding:
		_bullet = false
	elif is_instance_valid(cam.weapon_cam):
		_bullet = cam.weapon_cam is Tracer and (cam.weapon_cam as Tracer).small
	if _bullet:
		return BULLET
	if not on:
		return 1.0
	if not riding or not is_instance_valid(cam.weapon_cam):
		return SLOW
	var r: Node3D = cam.weapon_cam
	var v := Vector3.ZERO
	if "vel" in r:
		v = r.get("vel")
	elif "linear_velocity" in r:
		v = r.get("linear_velocity")
	var spd: float = v.length()
	if spd <= RIDE_SPEED / SLOW:
		return SLOW
	return clampf(RIDE_SPEED / spd, RIDE_MIN, SLOW)

## Once a frame: ease the clock toward what it should be.
func tick(delta: float) -> void:
	if Sim.tapped(&"time_slow"):
		toggle()
	if shared() and on:
		on = false
		Sim.report("slow motion off: this is a shared match now", Sim.Ev.INFO)
	_ease(delta)
	# heard as slowly as it runs, whichever clock slowed it -- the range's
	# bullet camera too -- but not into silence
	Sfx.set_slow(clampf(Engine.time_scale, SOUND_MIN, 1.0), world.get_tree())

func _ease(delta: float) -> void:
	# the range's own ride: its clock, not this one
	if is_instance_valid(world.firing_range) and bool(world.firing_range.get("_slowed")):
		return
	var want: float = wanted()
	var now: float = Engine.time_scale
	if is_equal_approx(now, want):
		return
	# into a bullet ride at once: eased, the round is most of the way to
	# whatever it hits before the clock has come down
	if now <= 0.0 or (_bullet and want < now):
		Engine.time_scale = want
		return
	# eased in log space, in real time: a step from x1 to x0.05 and back
	# takes the same moment either way
	var real: float = delta / now
	var k: float = 1.0 - exp(-real * EASE)
	var l: float = lerpf(log(now), log(want), k)
	var nt: float = exp(l)
	if absf(nt - want) < 0.002 * want:
		nt = want
	Engine.time_scale = nt

## Back to the real clock, for the next match.
func reset() -> void:
	on = false
	Engine.time_scale = 1.0
	Sfx.set_slow(1.0, world.get_tree())
