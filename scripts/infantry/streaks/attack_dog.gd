class_name AttackDog
extends Node3D
## The ATTACK DOGS streak: military working dogs let loose on the other side.
## Fast, low and hard to hit, they run the same routes the riflemen plan on --
## along the streets and in through the doors of the buildings that have them
## -- to the nearest man of the other side, and bring him down. Which is how
## you get somebody out of a room the aircraft cannot see into.

var team := 0
var arena: Node = null
var owner_node: Node = null
## Which of the pack this is: they spread over different men.
var slot := 0

const RUN := 9.0
const BITE_REACH := 1.4
const BITE := 45.0
const BITE_CD := 0.8
const SEEK := 140.0
const LIFE := 60.0
const HEALTH := 60.0

var health := HEALTH
var alive := true
var _life := LIFE
var _target: Node3D = null
var _path := PackedVector2Array()
var _path_i := 0
var _repath := 0.0
var _bite_cd := 0.0
var _gait := 0.0
var _legs: Array = []
var _yaw := 0.0

## Which man each dog has, so the pack does not all go for one.
static var claimed: Dictionary = {}

func _ready() -> void:
	add_to_group("sentries")       # fights for its side: see `CqbMatch.targets_of`
	_build()

# ------------------------------------------------------------------ the dog
## A German shepherd: deep in the chest and tucked up at the loin, the back
## falling away to the hips, a long wedge of a head with tall ears, a low
## brush of a tail, black saddle over coat, and in a working dog's harness.
## Each leg is three bones on three joints -- shoulder, elbow and wrist in
## front, hip, stifle and hock behind -- bending the ways a dog's do, and
## moved in a trot or, flat out, a gallop.
const TAN := Color(0.60, 0.40, 0.20)
const SADDLE := Color(0.07, 0.06, 0.05)
const MASK := Color(0.11, 0.08, 0.06)
const HARNESS := Color(0.20, 0.22, 0.16)

var _rig: Node3D                # the whole body, bobbing and pitching on the legs
var _head: Node3D
var _jaw: Node3D
var _tail: Node3D
var _bite_show := 0.0
## {j: [three joints], front: bool, phase: float, rest: [three angles]}
var _leg_rig: Array = []

func _build() -> void:
	var coat := MeshKit.mat(TAN, 0.95, 0.0)
	var saddle := MeshKit.mat(SADDLE, 0.95, 0.0)
	var mask := MeshKit.mat(MASK, 0.9, 0.0)
	var harness := MeshKit.mat(HARNESS, 0.85, 0.05)
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	# the trunk, chest to rump: [z, half width, half depth, centre height]
	var trunk := [[-0.42, 0.085, 0.11, 0.60], [-0.33, 0.125, 0.165, 0.56], [-0.15, 0.13, 0.16, 0.555],
		[0.05, 0.105, 0.105, 0.59], [0.24, 0.12, 0.115, 0.565], [0.38, 0.10, 0.10, 0.555],
		[0.43, 0.06, 0.06, 0.57]]
	var body := MeshKit.begin()
	MeshKit.loft(body, _rings(trunk, 1.0, 0.0, TAU), Vector3(0, 0.57, 0))
	_rig.add_child(MeshKit.mi(MeshKit.finish(body, coat), "Body"))
	# the saddle: over the back from the withers to the croup, down the sides
	var sad := MeshKit.begin()
	MeshKit.loft(sad, _rings(trunk.slice(1, 6), 1.04, deg_to_rad(15.0), deg_to_rad(165.0)),
		Vector3(0, 0.50, 0), false, false)
	_rig.add_child(MeshKit.mi(MeshKit.finish(sad, saddle), "Saddle"))
	# the harness round the chest, a handle on top
	var hs := MeshKit.begin()
	MeshKit.loft(hs, _rings([[-0.30, 0.13, 0.17, 0.56], [-0.08, 0.135, 0.165, 0.56]], 1.08, 0.0, TAU),
		Vector3(0, 0.56, -0.2))
	FlightDeck._tube(hs, Vector3(0, 0.74, -0.26), Vector3(0, 0.79, -0.19), 0.012, 0.012, 5)
	FlightDeck._tube(hs, Vector3(0, 0.79, -0.19), Vector3(0, 0.74, -0.12), 0.012, 0.012, 5)
	_rig.add_child(MeshKit.mi(MeshKit.finish(hs, harness), "Harness"))
	# the neck, up and forward, with a ruff of the saddle along its top
	var nk := MeshKit.begin()
	FlightDeck._tube(nk, Vector3(0, 0.62, -0.36), Vector3(0, 0.76, -0.58), 0.10, 0.07, 8)
	_rig.add_child(MeshKit.mi(MeshKit.finish(nk, coat), "Neck"))
	var ruff := MeshKit.begin()
	FlightDeck._tube(ruff, Vector3(0, 0.69, -0.34), Vector3(0, 0.81, -0.55), 0.07, 0.05, 6)
	_rig.add_child(MeshKit.mi(MeshKit.finish(ruff, saddle), "Ruff"))
	# the head: skull, a long tapering muzzle dark to the eyes, the jaw on a
	# hinge of its own, and the ears standing up
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.79, -0.61)
	_rig.add_child(_head)
	_head.add_child(FlightDeck._sphere(0.085, Vector3(0, 0.02, -0.02), coat, Vector3(0.95, 0.85, 1.15)))
	var mz := MeshKit.begin()
	FlightDeck._tube(mz, Vector3(0, 0.0, -0.08), Vector3(0, -0.025, -0.25), 0.055, 0.028, 8)
	MeshKit.box(mz, Vector3(0.04, 0.03, 0.03), Vector3(0, -0.012, -0.26))
	_head.add_child(MeshKit.mi(MeshKit.finish(mz, mask), "Muzzle"))
	var cap := MeshKit.begin()
	FlightDeck._tube(cap, Vector3(0, 0.07, 0.03), Vector3(0, 0.055, -0.08), 0.05, 0.035, 6)
	_head.add_child(MeshKit.mi(MeshKit.finish(cap, saddle), "Cap"))
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.04, -0.07)
	_head.add_child(_jaw)
	var jw := MeshKit.begin()
	FlightDeck._tube(jw, Vector3.ZERO, Vector3(0, -0.02, -0.16), 0.032, 0.018, 6)
	_jaw.add_child(MeshKit.mi(MeshKit.finish(jw, mask), "Jaw"))
	var ears := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		FlightDeck._tube(ears, Vector3(sx * 0.045, 0.06, 0.0), Vector3(sx * 0.07, 0.19, 0.02), 0.04, 0.003, 4)
	_head.add_child(MeshKit.mi(MeshKit.finish(ears, saddle), "Ears"))
	# the tail: a low brush, black over the top
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.62, 0.41)
	_rig.add_child(_tail)
	var tl := MeshKit.begin()
	FlightDeck._tube(tl, Vector3.ZERO, Vector3(0, -0.10, 0.16), 0.04, 0.055, 6)
	FlightDeck._tube(tl, Vector3(0, -0.10, 0.16), Vector3(0, -0.26, 0.24), 0.055, 0.025, 6)
	_tail.add_child(MeshKit.mi(MeshKit.finish(tl, saddle), "Tail"))
	# the legs. Front: down and back from the shoulder, the forearm straight
	# under it, a short pastern. Hind: the thigh forward, the second thigh
	# back to the hock, and the long cannon down from it.
	var legs := [
		[Vector3(0.085, 0.58, -0.30), true, [0.22, 0.22, 0.10], [-0.30, 0.42, -0.12], [0.075, 0.05, 0.04]],
		[Vector3(-0.085, 0.58, -0.30), true, [0.22, 0.22, 0.10], [-0.30, 0.42, -0.12], [0.075, 0.05, 0.04]],
		[Vector3(0.09, 0.60, 0.28), false, [0.23, 0.23, 0.15], [0.45, -0.95, 0.50], [0.09, 0.055, 0.04]],
		[Vector3(-0.09, 0.60, 0.28), false, [0.23, 0.23, 0.15], [0.45, -0.95, 0.50], [0.09, 0.055, 0.04]],
	]
	for i in legs.size():
		var spec: Array = legs[i]
		var joints: Array = []
		var parent: Node3D = _rig
		var at: Vector3 = spec[0]
		var lens: Array = spec[2]
		var radii: Array = spec[4]
		for k in 3:
			var j := Node3D.new()
			j.position = at
			parent.add_child(j)
			var ls := MeshKit.begin()
			var r0: float = radii[k]
			var r1: float = radii[mini(k + 1, 2)] * (0.9 if k == 2 else 1.0)
			FlightDeck._tube(ls, Vector3.ZERO, Vector3(0, -float(lens[k]), 0), r0, r1, 6)
			if k == 2:
				# the paw, out in front of the foot
				MeshKit.box(ls, Vector3(0.065, 0.04, 0.09), Vector3(0, -float(lens[k]) - 0.005, -0.025))
			# the upper hind leg is the saddle's, the rest coat
			var m: Material = saddle if (k == 0 and not bool(spec[1])) else coat
			j.add_child(MeshKit.mi(MeshKit.finish(ls, m), "Leg"))
			joints.append(j)
			parent = j
			at = Vector3(0, -float(lens[k]), 0)
		_leg_rig.append({"j": joints, "front": spec[1], "rest": spec[3], "side": i % 2})
		_legs.append(joints[0])
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Rings round the trunk at each station, over the arc `a0` to `a1` (all the
## way round, or the top of it for the saddle), `grow` times as big.
static func _rings(stations: Array, grow: float, a0: float, a1: float) -> Array:
	var out: Array = []
	var seg := 12
	for st in stations:
		var r := PackedVector3Array()
		var whole: bool = a1 - a0 > TAU - 0.01
		var n: int = seg if whole else int(seg * 0.5) + 1
		for i in n:
			var a: float = a0 + (a1 - a0) * float(i) / float(seg if whole else n - 1)
			r.append(Vector3(cos(a) * float(st[1]) * grow, float(st[3]) + sin(a) * float(st[2]) * grow, float(st[0])))
		out.append(r)
	return out

func is_alive() -> bool:
	return alive

func hit_radius() -> float:
	return 0.5

func take_hit(amount: float, _from: Node = null) -> void:
	if not alive:
		return
	health -= amount
	if health <= 0.0:
		alive = false
		_let_go()
		Effects.blood(get_tree().current_scene, global_position + Vector3(0, 0.5, 0))
		# down on its side, legs out and slack
		rotation.z = PI * 0.5
		position.y += 0.12
		for lg in _leg_rig:
			var j: Array = lg["j"]
			(j[0] as Node3D).rotation.x = 0.35 if bool(lg["front"]) else -0.2
			(j[1] as Node3D).rotation.x = 0.1
			(j[2] as Node3D).rotation.x = 0.0
		_jaw.rotation.x = 0.2
		get_tree().create_timer(8.0).timeout.connect(queue_free)

func _let_go() -> void:
	if is_instance_valid(_target):
		claimed.erase(_target.get_instance_id())

func _physics_process(delta: float) -> void:
	if not alive:
		return
	_life -= delta
	if _life <= 0.0:
		_let_go()
		queue_free()
		return
	_bite_cd = maxf(_bite_cd - delta, 0.0)
	_repath -= delta
	if not is_instance_valid(_target) or not _target.is_alive():
		_let_go()
		_target = _pick()
		_repath = 0.0
		if _target != null:
			claimed[_target.get_instance_id()] = true
	var here: Vector3 = global_position
	var goal: Vector3 = here
	if is_instance_valid(_target):
		var at: Vector3 = _target.global_position
		if here.distance_to(at) < BITE_REACH:
			if _bite_cd <= 0.0:
				_bite_cd = BITE_CD
				_target.take_hit(BITE, owner_node if is_instance_valid(owner_node) else self)
				if _target.has_method("suppress"):
					_target.suppress(0.8, here)
				Sfx.play_at(get_tree().current_scene, "hit_body", here, -6.0, 1.4, 60.0)
				_bite_show = 0.35
			_face(at)
			_animate(delta, 0.0)
			return
		if _repath <= 0.0 and arena != null and is_instance_valid(arena):
			_repath = 1.0
			_path = arena.path(here, at)
			_path_i = 0
		# along the route, or straight in over the last few metres
		goal = at
		while _path_i < _path.size():
			var p: Vector2 = _path[_path_i]
			if Vector2(here.x, here.z).distance_to(p) < 1.2:
				_path_i += 1
				continue
			if here.distance_to(at) > 6.0:
				goal = Vector3(p.x, here.y, p.y)
			break
	var flat := Vector3(goal.x - here.x, 0.0, goal.z - here.z)
	var speed := 0.0
	if flat.length() > 0.2:
		var step: Vector3 = flat.normalized() * minf(RUN * delta, flat.length())
		var nxt: Vector3 = here + step
		# round what it would run into, the way a man slides along a wall
		if Obstacles.blocks(nxt + Vector3(0, 0.3, 0), 0.25) >= 0:
			var try_x := Vector3(nxt.x, here.y, here.z)
			var try_z := Vector3(here.x, here.y, nxt.z)
			if Obstacles.blocks(try_x + Vector3(0, 0.3, 0), 0.25) < 0:
				nxt = try_x
			elif Obstacles.blocks(try_z + Vector3(0, 0.3, 0), 0.25) < 0:
				nxt = try_z
			else:
				nxt = here
		nxt.y = Sim.height_at(nxt.x, nxt.z)
		speed = here.distance_to(nxt) / maxf(delta, 0.0001)
		global_position = nxt
		_face(here + flat)
	_animate(delta, speed)

func _face(at: Vector3) -> void:
	var to := at - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 0.3)
		rotation.y = _yaw

func _animate(delta: float, speed: float) -> void:
	var run: float = clampf(speed / RUN, 0.0, 1.0)
	_gait += delta * (2.0 + speed * 1.05)
	# A trot, diagonal pairs together, up to a lope; past that a gallop, the
	# fronts and then the hinds, each pair a little apart.
	var gallop: float = smoothstep(0.45, 0.75, run)
	var amp: float = lerpf(0.30, 0.62, gallop) * minf(run * 2.5, 1.0)
	for i in _leg_rig.size():
		var lg: Dictionary = _leg_rig[i]
		var front: bool = lg["front"]
		var side: int = lg["side"]
		var trot: float = (0.0 if (front == (side == 0)) else PI)
		var gal: float = (0.0 if front else PI) + (0.55 if side == 1 else 0.0)
		var ph: float = _gait + lerpf(trot, gal, gallop)
		var swing: float = sin(ph)
		# lifted while it comes forward, folded at the joints that fold
		var lift: float = maxf(cos(ph), 0.0) * minf(run * 3.0, 1.0)
		var rest: Array = lg["rest"]
		var j: Array = lg["j"]
		if front:
			(j[0] as Node3D).rotation.x = float(rest[0]) + swing * amp
			(j[1] as Node3D).rotation.x = float(rest[1]) + lift * 0.55
			(j[2] as Node3D).rotation.x = float(rest[2]) - lift * 1.25
		else:
			(j[0] as Node3D).rotation.x = float(rest[0]) + swing * amp
			(j[1] as Node3D).rotation.x = float(rest[1]) - lift * 0.70
			(j[2] as Node3D).rotation.x = float(rest[2]) + lift * 0.60
	# the back flexing in the gallop, the body riding up and down on the legs
	_rig.position.y = absf(sin(_gait)) * 0.025 * run
	_rig.rotation.x = sin(_gait * 1.0 + 0.6) * 0.07 * gallop
	# carried forward and a little down, lower still flat out
	_head.rotation.x = -0.12 - _rig.rotation.x * 0.8 + sin(_gait * 2.0) * 0.04 * run - 0.15 * gallop
	# the tail out behind at a run, swinging when it is not
	_tail.rotation.x = lerpf(0.0, -0.75, run)
	_tail.rotation.z = sin(_gait * (0.6 if run < 0.1 else 0.5)) * lerpf(0.35, 0.12, run)
	# jaws open on the bite
	_bite_show = maxf(_bite_show - delta, 0.0)
	_jaw.rotation.x = 0.55 * sin(clampf(_bite_show / 0.35, 0.0, 1.0) * PI)

## The nearest of theirs within reach that no other dog has.
func _pick() -> Node3D:
	if arena == null or not is_instance_valid(arena):
		return null
	var best: Node3D = null
	var best_d := SEEK
	var spare: Node3D = null
	for n in arena.enemies_of(team):
		if not is_instance_valid(n) or not n.is_alive():
			continue
		var d: float = global_position.distance_to(n.global_position)
		if d > SEEK:
			continue
		if claimed.has(n.get_instance_id()):
			if spare == null:
				spare = n
			continue
		if d < best_d:
			best_d = d
			best = n
	return best if best != null else spare
