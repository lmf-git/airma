class_name Lift
extends Node3D
## A lift in a town building: a car in a shaft, a door on every floor.
##
## The car's floor is a floor in the obstacle field (`Obstacles.add_ramp`,
## level), moved as the car moves, so whoever stands in it goes up and down
## with it the way they go up a flight of stairs. Each floor's door is a box
## across the shaft's doorway, put down out of the way when it is open: no
## walking into the shaft unless the car is there.
##
## Worked from the shaft (`BuildingShell.plan_core`): called from any floor by
## standing at its door, ridden from inside -- one floor at a time, up to the
## top and then back down, as a lift with one button would.

static var all: Array = []

const SPEED := 1.6              # metres a second
const DOOR_T := 0.08
const OPEN_FOR := 4.0           # how long the doors stand open at a floor
const DOOR_TIME := 1.1          # seconds for the doors to run open or shut
const LEAF_GAP := 0.01          # between the two leaves where they meet

var shell: BuildingShell
var shaft: Dictionary
## Each floor's level, in the building's frame: where the car stops.
var tops: Array = []
var at_y := 0.0
var floor_i := 0
var target := 0
## Which way the next call from inside takes it: up, until it is at the top.
var going_up := true
var _ramp := -1
var _doors: Array = []          # [box id, open, box out of the way]
var _door_mesh: Array = []
## Each floor's two leaves, [left, right], and how far open they are, 0 to 1.
## They part from the middle and run into the wall either side; the doorway is
## only clear to walk through once they are most of the way back.
var _leaves: Array = []
var _door_t := PackedFloat32Array()
var _leaf_w := 0.6
var _leaf_x := true
var _car: MeshInstance3D
var _open_t := 0.0
var _broken := false

func setup(s: BuildingShell, sh: Dictionary, floors: Array) -> void:
	shell = s
	shaft = sh
	tops = floors
	at_y = float(tops[0])
	var c: Vector3 = _centre(at_y)
	# the car's floor right across the shaft and a little under the floor
	# outside its doors: a gap between them is a slot to step down into, and
	# then the edge of the landing is a wall
	var fw: float = BuildingShell.SHAFT * 0.5 + 0.08
	_ramp = Obstacles.add_ramp(c, s.frame.basis.get_euler().y, fw, fw, c.y, c.y)
	var hw: float = BuildingShell.SHAFT * 0.5 - BuildingShell.CORE_T
	var yaw: float = s.frame.basis.get_euler().y
	var door_c: Array = s._core_box(float(sh["s0"]), float(sh["s1"]), BuildingShell.SHAFT - DOOR_T,
		BuildingShell.SHAFT + DOOR_T, 0.0, TownSet.DOOR_H, true)
	var dmat: Material = MeshKit.mat(Color(0.62, 0.64, 0.66), 0.35, 0.8)
	for k in tops.size():
		var y: float = float(tops[k])
		var size: Vector3 = door_c[0]
		var mid_l: Vector3 = (door_c[1] as Vector3) + Vector3(0, y, 0)
		# the doorway only, not the wall either side of it
		if bool(shell.core["along_x"]):
			size.x = BuildingShell.LIFT_DOOR
		else:
			size.z = BuildingShell.LIFT_DOOR
		var id: int = Obstacles.add_box(s.frame * (mid_l - Vector3(0, size.y * 0.5, 0)),
			size.x * 0.5, size.y, size.z * 0.5, yaw)
		s.town._boxes.append(id)
		_doors.append([id, false, false])
		# two leaves meeting in the middle, a thin dark line between them
		_leaf_x = bool(shell.core["along_x"])
		_leaf_w = BuildingShell.LIFT_DOOR * 0.5
		var leaf_size: Vector3 = size
		if _leaf_x:
			leaf_size.x = _leaf_w - LEAF_GAP
		else:
			leaf_size.z = _leaf_w - LEAF_GAP
		var st := MeshKit.begin()
		MeshKit.box(st, leaf_size, Vector3.ZERO)
		var leaf_mesh: ArrayMesh = MeshKit.finish(st, dmat)
		var dm := Node3D.new()
		dm.name = "LiftDoor%d" % k
		add_child(dm)
		dm.global_transform = Transform3D(s.frame.basis, s.frame * mid_l)
		var pair: Array = []
		for _i in 2:
			var lm := MeshKit.mi(leaf_mesh, "Leaf")
			dm.add_child(lm)
			pair.append(lm)
		_leaves.append(pair)
		_door_mesh.append(dm)
		_door_t.append(0.0)
		_lay_leaves(k)
	# the car: a floor, a ceiling and a back wall, lit
	var cs := MeshKit.begin()
	var w: float = hw * 2.0
	MeshKit.box(cs, Vector3(w, 0.06, w), Vector3(0, -0.03, 0))
	MeshKit.box(cs, Vector3(w, 0.06, w), Vector3(0, 2.4, 0))
	_car = MeshKit.mi(MeshKit.finish(cs, MeshKit.mat(Color(0.5, 0.48, 0.44), 0.4, 0.6)), "Car")
	add_child(_car)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 2.5
	lamp.light_energy = 0.6
	lamp.position = Vector3(0, 2.2, 0)
	_car.add_child(lamp)
	_place_car()
	all.append(self)
	_open(0, true)
	_open_t = OPEN_FOR

func _exit_tree() -> void:
	all.erase(self)
	if _ramp >= 0:
		Obstacles.remove_ramp(_ramp)
		_ramp = -1

func _centre(y: float) -> Vector3:
	var mid: float = (float(shaft["s0"]) + float(shaft["s1"])) * 0.5
	return shell.frame * shell.core_point(mid, BuildingShell.SHAFT * 0.5, y, true)

func _place_car() -> void:
	if is_instance_valid(_car):
		_car.global_transform = Transform3D(shell.frame.basis, _centre(at_y))

## Doors at floor `k` open (or shut).
func _open(k: int, yes: bool) -> void:
	if k < 0 or k >= _doors.size():
		return
	var d: Array = _doors[k]
	if bool(d[1]) == yes:
		return
	d[1] = yes
	if not yes:
		# shutting: the doorway is closed at once -- nobody slips through
		# the closing gap -- and the leaves run in to meet over it
		_clear_box(k, false)
	if is_inside_tree():
		Sfx.play_at(get_tree().current_scene, "click", _centre(float(tops[k])), -8.0, 0.7, 30.0)

## The doorway's box down out of it (clear) or back across it.
func _clear_box(k: int, clear: bool) -> void:
	var d: Array = _doors[k]
	if bool(d[2]) == clear:
		return
	d[2] = clear
	if not Obstacles.gone(int(d[0])):
		# down out of the doorway, under the floor, or back up into it
		Obstacles.move_y(int(d[0]), -(TownSet.DOOR_H + 0.4) if clear else (TownSet.DOOR_H + 0.4))

## Each leaf where floor `k`'s doors are: closed they meet in the middle;
## open each has run its own width into the wall beside the doorway.
func _lay_leaves(k: int) -> void:
	var o: float = smoothstep(0.0, 1.0, _door_t[k])
	var pair: Array = _leaves[k]
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var at: float = side * _leaf_w * (0.5 + o * 0.98)
		var lm: Node3D = pair[i]
		if is_instance_valid(lm):
			lm.position = Vector3(at, 0, 0) if _leaf_x else Vector3(0, 0, at)

## The doors running towards open or shut.
func _run_doors(delta: float) -> void:
	for k in _doors.size():
		var want: float = 1.0 if bool(_doors[k][1]) else 0.0
		if _door_t[k] == want:
			continue
		_door_t[k] = move_toward(_door_t[k], want, delta / DOOR_TIME)
		_lay_leaves(k)
		if want > 0.5 and _door_t[k] > 0.8:
			_clear_box(k, true)

## The doors at the floor the car is leaving all the way shut.
func _shut_here() -> bool:
	return floor_i >= _door_t.size() or _door_t[floor_i] <= 0.0

## Send it to floor `k`.
func call_to(k: int) -> void:
	if _broken or k < 0 or k >= tops.size():
		return
	target = k
	if k != floor_i or absf(at_y - float(tops[k])) > 0.02:
		_open(floor_i, false)
	else:
		_open(k, true)
		_open_t = OPEN_FOR

## The next floor, from inside: up one, or down one once it is at the top.
func next_floor() -> int:
	if floor_i >= tops.size() - 1:
		going_up = false
	elif floor_i <= 0:
		going_up = true
	return floor_i + (1 if going_up else -1)

func moving() -> bool:
	return absf(at_y - float(tops[target])) > 0.02

func _physics_process(delta: float) -> void:
	if _broken or tops.is_empty():
		return
	_run_doors(delta)
	var want: float = float(tops[target])
	if absf(at_y - want) > 0.005:
		# not until the doors it is leaving have closed behind it
		if not _shut_here():
			return
		at_y = move_toward(at_y, want, SPEED * delta)
		# set, not moved by the step: a thousand small steps in single
		# precision left the car's floor centimetres under the landing's
		var cy: float = _centre(at_y).y
		Obstacles.set_ramp_y(_ramp, cy, cy)
		_place_car()
		if absf(at_y - want) <= 0.005:
			floor_i = target
			_open(floor_i, true)
			_open_t = OPEN_FOR
	elif _open_t > 0.0:
		_open_t -= delta
		# shut once no one is standing in the doorway
		if _open_t <= 0.0 and not _someone_in_door():
			_open(floor_i, false)
		elif _open_t <= 0.0:
			_open_t = 0.5

func _someone_in_door() -> bool:
	var c: Vector3 = _centre(float(tops[floor_i]))
	for n in get_tree().get_nodes_in_group("infantry") + get_tree().get_nodes_in_group("hittable"):
		if n is Node3D and (n as Node3D).global_position.distance_to(c) < BuildingShell.SHAFT * 0.9 \
				and absf((n as Node3D).global_position.y - c.y) < 1.5:
			return true
	return false

## Whether `p` is standing in the car.
func carries(p: Vector3) -> bool:
	if _broken:
		return false
	var cw: Vector3 = _centre(at_y)
	var lp: Vector3 = shell.frame.affine_inverse() * p
	var c: Vector3 = shell.frame.affine_inverse() * cw
	var hw: float = BuildingShell.SHAFT * 0.5 - BuildingShell.CORE_T
	return absf(lp.x - c.x) < hw and absf(lp.z - c.z) < hw and absf(p.y - cw.y) < 0.9

## Which floor's door `p` is standing at, outside the shaft: -1 for none.
func door_at(p: Vector3) -> int:
	if _broken:
		return -1
	var mid: float = (float(shaft["s0"]) + float(shaft["s1"])) * 0.5
	for k in tops.size():
		var d: Vector3 = shell.frame * shell.core_point(mid, BuildingShell.SHAFT + 0.8, float(tops[k]), true)
		if Vector2(p.x - d.x, p.z - d.z).length() < 1.3 and absf(p.y - d.y) < 1.2:
			return k
	return -1

## The building has lost its stairs and its lift with them: it stops where it is,
## doors shut, and no one can call it.
func break_down() -> void:
	if _broken:
		return
	_broken = true
	# the doors and the car go with the building: nothing left standing in
	# the air where they were
	for d in _doors:
		Obstacles.remove(int(d[0]))
	for dm in _door_mesh:
		if is_instance_valid(dm):
			(dm as Node).queue_free()
	if is_instance_valid(_car):
		_car.queue_free()
	if _ramp >= 0:
		Obstacles.remove_ramp(_ramp)
		_ramp = -1

## A lift `p` can work, and what U would do there: [lift, floor to send it
## to, words] or empty.
static func near(p: Vector3) -> Array:
	for l in all:
		var lf: Lift = l
		if not is_instance_valid(lf) or lf._broken:
			continue
		if lf._centre(lf.at_y).distance_to(p) > 40.0 and lf.door_at(p) < 0:
			continue
		if lf.carries(p) and not lf.moving():
			var k: int = lf.next_floor()
			var words: String = "the street" if k == 0 else "floor %d" % k
			return [lf, k, "U   lift: %s %s" % ["up to" if k > lf.floor_i else "down to", words]]
		var dk: int = lf.door_at(p)
		if dk >= 0 and not (lf.floor_i == dk and not lf.moving() and bool(lf._doors[dk][1])):
			return [lf, dk, "U   call the lift"]
	return []
