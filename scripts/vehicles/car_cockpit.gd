class_name CarCockpit
extends Node3D
## The driver's end of a car that is driven: a steering wheel that turns with
## the front wheels, a gear lever that goes through an H, and -- seen from his
## own seat -- his arms, hands on the wheel at ten to two, the inside one going
## over to the lever when the gearbox changes.
##
## The street car's mesh bakes its wheel in, which cannot turn; a car built to
## be driven leaves it out (`StreetCars.car(..., false)`) and this puts one in.

## The wheel's turn at full lock, either way: a little over a third of a turn,
## so the hands stay on it at ten to two however hard it is turned. It was the
## road wheels' angle times fourteen -- a turn and a quarter to full lock,
## covered in the third of a second the front wheels take, so the wheel and
## the hands on it whipped round instead of being turned.
const FULL_LOCK := 1.9
const HANDS := 9.0                # how quickly the wheel follows, per second
const RING_R := 0.18
const SHIFT_T := 0.55             # hand over, lever across, hand back

var tank: Tank
var _steer: Node3D                # turned about its own z, which faces the driver
var _tilt: Basis
var _lever: Node3D
var _lever_tilt := Vector2.ZERO   # fore-aft, across
var _arms: Array = []             # [upper, fore, hand] per side, out then in
var _shoulders: Array = []
var _drv := -1.0                  # which side the driver sits: -1 left
var _gear_seen := 0
var _shift := SHIFT_T
var _from_tilt := Vector2.ZERO
var _ang := 0.0                   # the wheel's turn as drawn

static func make(tk: Tank, at: Array, drv: float, shift: Vector3, sxw: float, shirt: Color,
		skin: Color) -> CarCockpit:
	var c := CarCockpit.new()
	c.name = "Cockpit"
	c.tank = tk
	c._drv = drv
	var wc: Vector3 = at[0]
	var wn: Vector3 = at[1]
	var zf: float = at[2]
	var lever_at: Vector3 = at[3]
	c._steer = Node3D.new()
	c._steer.position = wc + shift
	c._tilt = Basis(Vector3.RIGHT, -atan2(wn.y, wn.z))
	c._steer.basis = c._tilt
	c.add_child(c._steer)
	var st := MeshKit.begin()
	st.set_color(Color(0.05, 0.05, 0.05))
	StreetCars._ring(st, Vector3.ZERO, RING_R, Vector3.BACK)
	# a boss in the middle, so it reads as turning when the spoke is hidden
	MeshKit.box(st, Vector3(0.09, 0.09, 0.05), Vector3.ZERO)
	MeshKit.box(st, Vector3(0.03, RING_R - 0.02, 0.02), Vector3(0, -(RING_R - 0.02) * 0.5, 0))
	c._steer.add_child(MeshKit.mi(MeshKit.finish(st, StreetCars.cabin_material()), "Wheel"))
	# the lever: a stick and a knob, pivoted at the console
	c._lever = Node3D.new()
	c._lever.position = lever_at + shift
	c.add_child(c._lever)
	var ls := MeshKit.begin()
	ls.set_color(Color(0.10, 0.10, 0.10))
	MeshKit.box(ls, Vector3(0.10, 0.03, 0.12), Vector3(0, 0.0, 0))
	ls.set_color(Color(0.55, 0.55, 0.56))
	MeshKit.box(ls, Vector3(0.016, 0.20, 0.016), Vector3(0, 0.10, 0))
	ls.set_color(Color(0.06, 0.06, 0.06))
	MeshKit.box(ls, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.21, 0))
	c._lever.add_child(MeshKit.mi(MeshKit.finish(ls, StreetCars.cabin_material()), "Lever"))
	# the arms, out to the wheel from his shoulders
	var seat := Vector3(drv * sxw, wc.y + 0.30, zf + 0.10) + shift
	var sleeve := MeshKit.mat(shirt, 0.85, 0.0)
	var glove := MeshKit.mat(skin, 0.75, 0.0)
	for s in [drv, -drv]:
		c._shoulders.append(seat + Vector3(s * 0.20, 0.0, 0.0))
		var parts: Array = []
		for k in 2:
			var seg := Node3D.new()
			var sm := MeshKit.begin()
			var r: float = 0.050 if k == 0 else 0.040
			MeshKit.box(sm, Vector3(r * 2.0, r * 2.0, 1.0), Vector3(0, 0, -0.5))
			seg.add_child(MeshKit.mi(MeshKit.finish(sm, sleeve if k == 0 else glove), "Arm"))
			c.add_child(seg)
			parts.append(seg)
		var hand := Node3D.new()
		var hm := MeshKit.begin()
		MeshKit.box(hm, Vector3(0.085, 0.10, 0.06), Vector3.ZERO)
		hand.add_child(MeshKit.mi(MeshKit.finish(hm, glove), "Hand"))
		c.add_child(hand)
		parts.append(hand)
		c._arms.append(parts)
	for n in c.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c._lever_tilt = _gate(0)
	c._from_tilt = c._lever_tilt
	return c

## Where the lever stands in each gear: an H, first up on the left, reverse
## down on the right. (fore-aft, across) in radians.
static func _gate(g: int) -> Vector2:
	if g < 0:
		return Vector2(0.28, 0.30)
	return Vector2(-0.28 if g % 2 == 0 else 0.28, (float(int(g / 2.0)) - 1.0) * 0.30)

## Each frame: the wheel to where the front wheels are (`lock`, -1 to 1 of
## full lock), the lever and the hands.
func update(delta: float, lock: float, arms_shown: bool) -> void:
	_ang = lerpf(_ang, clampf(lock, -1.0, 1.0) * FULL_LOCK, 1.0 - exp(-HANDS * delta))
	var ang: float = _ang
	_steer.basis = _tilt * Basis(Vector3.BACK, ang)
	if tank.gear != _gear_seen:
		_gear_seen = tank.gear
		_shift = 0.0
		_from_tilt = _lever_tilt
	_shift = minf(_shift + delta, SHIFT_T)
	# hand over (0-0.15), lever across (0.15-0.40), hand back
	var reach: float = clampf(_shift / 0.15, 0.0, 1.0) if _shift < 0.40 \
		else clampf(1.0 - (_shift - 0.40) / 0.15, 0.0, 1.0)
	var move: float = smoothstep(0.15, 0.40, _shift)
	_lever_tilt = _from_tilt.lerp(_gate(_gear_seen), move)
	_lever.basis = Basis(Vector3.RIGHT, _lever_tilt.x) * Basis(Vector3.BACK, -_lever_tilt.y)
	for parts in _arms:
		for n in parts:
			(n as Node3D).visible = arms_shown
	if not arms_shown:
		return
	var hold: float = ang
	var knob: Vector3 = _lever.transform * Vector3(0, 0.21, 0)
	for i in _arms.size():
		var outer: bool = i == 0
		var s: float = _drv if outer else -_drv
		# ten to two: the outboard hand on the side the driver sits
		var a0: float = PI - deg_to_rad(30.0) if s < 0.0 else deg_to_rad(30.0)
		var on_rim := Vector3(cos(a0 + hold), sin(a0 + hold), 0.0) * RING_R
		var grip: Vector3 = _steer.transform * on_rim
		if not outer:
			grip = grip.lerp(knob + Vector3(0, 0.03, 0), reach)
		var sh: Vector3 = _shoulders[i]
		var mid: Vector3 = (sh + grip) * 0.5 + Vector3(s * 0.08, -0.10, 0.02)
		_lay(_arms[i][0], sh, mid)
		_lay(_arms[i][1], mid, grip)
		(_arms[i][2] as Node3D).transform = Transform3D(_steer.basis, grip) \
			if outer or reach < 0.5 else Transform3D(Basis(), grip)

## A unit-long segment along -z laid from `a` to `b`.
static func _lay(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.01)
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.BACK
	n.transform = Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(1, 1, l)), a)
