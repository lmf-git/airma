class_name Tank
extends RigidBody3D
## Main battle tank. Each road wheel is an independent spring/damper contact
## against the terrain field with its own longitudinal and lateral friction, so
## the hull pitches over crests, rolls in turns and the tracks actually drive it
## rather than the body being slid around.

## See `TankLaunchers`.
var launchers := TankLaunchers.new(self)

signal died(who)
signal dismount_requested()

const WHEELS_PER_SIDE := 7
const TRACK_HALF := 1.72          # half track width, wheel centreline
const WHEEL_R := 0.42
const TEL_WHEEL_R := 0.72         # a lorry tyre, not a road wheel
const REST := 0.55                # suspension travel at rest
const MAX_SPEED := 18.0           # governed, about 65 km/h
const POWER := 1_100_000.0        # 1500 hp at the sprockets
const DRIVE_MAX := 240000.0       # traction limit, roughly 0.4 g on 62 tonnes
const BRAKE := 420000.0
const ROLL_RESIST := 0.035


var kind := "m1a2"
## A civilian car's paint, and whose streets it is from (number plates):
## set before `setup` builds it, from the parked car it was got out of.
## Clear for the kind's own colour.
var paint := Color(0, 0, 0, 0)
var cockpit: CarCockpit = null
var _grip_avg := 1.0                    # the surface under the wheels, lately   # a driven car's wheel, lever and arms
var faction_look := ""
var team := 0
var health := 260.0
var alive := true
var occupied := false

# driver inputs
var in_throttle := 0.0            # -1 reverse .. +1 forward
var in_steer := 0.0               # -1 left .. +1 right
var in_brake := false
var turret_yaw := 0.0             # desired, world relative
var turret_pitch := 0.0

var speed := 0.0
var _turret: Node3D
var _wrecked := false
## The burnt-out hull in the obstacle field, -1 while it is running. A wreck
## used to be nothing to anything: rounds and the hit list skip what is not
## alive, and that was the only way anything ever met a vehicle, so men walked
## through the hull and rifle fire went through it as through smoke.
var _wreck_box := -1
var _wreck_at := Vector3.INF

func _place_wreck_box() -> void:
	if _wreck_box >= 0:
		Obstacles.remove(_wreck_box)
		_wreck_box = -1
	var size := Vector3(3.4, 2.0, 7.0)
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			size = ((c as CollisionShape3D).shape as BoxShape3D).size
			break
	var b: Basis = global_transform.basis
	var yaw: float = atan2(-b.z.x, -b.z.z)
	_wreck_at = global_position
	# the hull, from the ground up; the turret has gone
	_wreck_box = Obstacles.add_box(global_position - b.y * size.y * 0.5, size.x * 0.5,
		size.y, size.z * 0.5, yaw)

## Kept where the hull is: a wreck can still slide off a slope or be shoved.
func _keep_wreck_box() -> void:
	if _wreck_box < 0:
		return
	if global_position.distance_to(_wreck_at) > 0.8:
		_place_wreck_box()

func _exit_tree() -> void:
	if _wreck_box >= 0:
		Obstacles.remove(_wreck_box)
		_wreck_box = -1
var _burn := 0.0
var _fire: GPUParticles3D
var _wreck_smoke: GPUParticles3D
var _mantlet: Node3D
var _muzzle: Node3D
var _model := TankModel.new(self)
## Something left the vehicle. The weapon camera rides whatever comes out of
## this; only aircraft and ships had it, so a launcher's round had nothing to
## follow and the view stayed on the lorry.
signal store_released(node)

var _road_wheels: Array = []

# ---------------------------------------------------------------- running gear
# Set from the vehicle's class in setup(). These were constants tuned for a
# tracked hull, which is why a launcher on lorry tyres arrived on the ground and
# bounced: it was sprung for sixty-two tonnes and damped at a fifth of critical.
var _travel := REST               # suspension travel, metres
var _damp := 0.75                 # damping ratio of the whole hull on its springs
var _skid := true                 # tracks steer by braking one side
## Lateral bite. NOT how hard a track holds — how hard it resists being dragged
## sideways, which is the thing a skid-steered vehicle has to overcome to turn
## at all. A tracked vehicle yaws by shearing both contact patches across the
## ground, and the classic condition for it is that the thrust difference
## between the tracks beats mu*W*L/(4*B).
##
## For an M1A2 -- 62 tonnes, 4.6 m of track on the ground, 3.44 m gauge -- that
## is 488 kN at the 2.4 this used to be, against the 240 kN the drivetrain can
## actually produce. The vehicle was over-constrained by a factor of two: it
## could not turn, and no amount of stick was ever going to make it. Measured,
## a tank at road speed swept five to nine degrees in five seconds of full lock.
##
## Real track-on-ground lateral resistance is 0.5 to 0.7. At 0.85 the same tank
## needs 173 kN, which it has, and it will still sit on a forty degree side
## slope without sliding.
var _mu_lat := 0.85
var _mu_roll := 1.5
var _yaw_damp := 2.4              # resistance to the hull spinning up on its own
var _max_steer := 0.0             # steered road wheels, radians
var _wheelbase := 4.0             # front axle to rear, for how much lock the speed allows
var _steer := 0.0                 # where they are now
var _drive_max := DRIVE_MAX
var _brake_max := BRAKE
var _wheel_r := WHEEL_R           # the radius the visual spin is worked out from
var _wheel_spin := 0.0
var rounds_left := 1              # rounds on the rails, refilled on resupply
## A gun vehicle's missiles, counted separately: `rounds_left` belongs to the
## cannon and is refilled every time the breech clears, which is exactly what a
## magazine must not do.
var sam_left := 0
var bounds := AABB()              # local model extents, for hull_distance()
var sel_weapon := 0               # 0 main gun, 1 coax
var laying := false               # laid on? false once the piece is on target
var _gun_cd := 0.0
var cam: Camera3D
var gunner := false
var aim_yaw := 0.0
var aim_pitch := 0.0
var _cam_yaw := 0.0
var last_solution := {}
var _aim_cache := Vector3.ZERO
var _aim_cache_key := Vector3.ZERO
var _aim_cache_map := Vector3.INF
var _aim_cache_t := 0
## A point picked off the map overrides the barrel line.
var map_target := Vector3.INF
## Indirect pieces are laid by bearing and range. Trying to place a crosshair on
## distant ground with a barrel that only depresses a few degrees is hopeless:
## a tenth of a degree is a kilometre of range.
var arty_range := 4000.0
var _coax_cd := 0.0


## The running gear again, as flat arrays.
##
## `_road_wheels` is how the body was built -- a dictionary a wheel, with the
## node and the geometry in it. The suspension walks the whole set 120 times a
## second on every vehicle in the sector, and a dictionary lookup on a string
## key is not what that loop should be spending itself on: eight of them a wheel
## is sixty thousand a frame with a garrison on the move. Everything the loop
## needs is laid out here once instead, indexed alongside.
var _w_node: Array[Node3D] = []      # the wheel to move
var _w_lp := PackedVector3Array()    # wheel centre in body space, at rest
var _w_wp := PackedVector3Array()    # and in the world, this step
var _w_r := PackedFloat64Array()     # wheel radius
var _w_side := PackedFloat32Array()  # -1 for the left track, +1 for the right
var _w_steer := PackedByteArray()    # does this one turn with the wheel
var _w_comp := PackedFloat32Array()  # travel used, which is what the visuals ride

## Lay that out. Cheap, and done from whichever of the two loops notices first:
## the builders append to `_road_wheels` from four different places and there is
## no one moment afterwards that belongs to all of them.
func _plan_wheels() -> void:
	var n := _road_wheels.size()
	_w_node.resize(n)
	_w_lp.resize(n)
	_w_wp.resize(n)
	_w_r.resize(n)
	_w_side.resize(n)
	_w_steer.resize(n)
	_w_comp.resize(n)
	for i in n:
		var w: Dictionary = _road_wheels[i]
		var side := float(w["side"])
		_w_node[i] = w["node"]
		_w_side[i] = side
		_w_lp[i] = Vector3(float(w.get("lat", side * TRACK_HALF)),
			float(w["rest_y"]), float(w["z"]))
		_w_r[i] = float(w.get("r", WHEEL_R))
		_w_steer[i] = 1 if bool(w.get("steer", false)) else 0
		_w_comp[i] = 0.0

## The player's own: as many rounds on it as were chosen in the hangar
## (`Loadout`), rather than what it comes with.
func apply_loadout() -> void:
	var vr: Array = Loadout.vehicle_rounds(kind)
	if vr.is_empty():
		return
	if String(vr[0]) == "rounds":
		rounds_left = Loadout.vehicle(kind)
	else:
		sam_left = Loadout.vehicle(kind)

func setup(t := 0, k := "m1a2") -> void:
	team = t
	kind = k if VehicleSpec.KINDS.has(k) else "m1a2"
	var kd: Dictionary = VehicleSpec.KINDS[kind]
	_cls = String(kd.get("class", "mbt"))
	_indirect = _cls == "spg" or _cls == "mlrs" or _cls == "tel"
	_air_def = _cls == "sam" or _cls == "spaag"
	_top = float(kd.get("top", 18.0))
	_power = float(kd.get("power", 1_000_000.0))
	health = float(kd["hp"])
	# a launcher carries canisters, not a salvo of rockets
	rounds_left = int(kd.get("rounds", kd.get("salvo", 1)))
	sam_left = int(kd.get("sam_rounds", 0))
	# A launcher is a lorry with a canister on it, not a main battle tank. At a
	# tank's 62 tonnes the suspension had to be wound up to hold it, and every
	# bump then threw it.
	match vclass():
		"tel":
			mass = 34000.0
			inertia = Vector3(90000.0, 110000.0, 34000.0)
			# Long travel on soft coils, but damped like a lorry rather than
			# left to oscillate: this is the vehicle that arrived on the ground
			# and pogoed for five seconds.
			_travel = 0.34
			_damp = 0.95
			_skid = false
			_mu_lat = 1.15
			_mu_roll = 1.05
			_yaw_damp = 0.45
			_max_steer = deg_to_rad(32.0)
			_drive_max = 130000.0
			_brake_max = 220000.0
			_wheel_r = TEL_WHEEL_R
		"asat":
			mass = 42000.0
			inertia = Vector3(120000.0, 145000.0, 42000.0)
			_travel = 0.34
			_damp = 0.95
			_skid = false
			_mu_lat = 1.15
			_mu_roll = 1.05
			_yaw_damp = 0.45
			_max_steer = deg_to_rad(30.0)
			_drive_max = 120000.0
			_brake_max = 220000.0
			_wheel_r = TEL_WHEEL_R
		"sam":
			# A battery is the same lorry a launcher is, carrying rounds
			# instead of a canister.
			mass = 30000.0
			inertia = Vector3(80000.0, 96000.0, 30000.0)
			_travel = 0.34
			_damp = 0.95
			_skid = false
			_mu_lat = 1.15
			_mu_roll = 1.05
			_yaw_damp = 0.45
			_max_steer = deg_to_rad(32.0)
			_drive_max = 120000.0
			_brake_max = 200000.0
			_wheel_r = TEL_WHEEL_R
		"ifv", "spaag":
			# Tracked, but half a tank: it accelerates and turns far better and
			# it will not survive being shot at by one.
			mass = 30000.0
			inertia = Vector3(58000.0, 68000.0, 29000.0)
			_travel = 0.46
			_damp = 0.80
			_mu_lat = 0.85
			_yaw_damp = 1.6
			_drive_max = 150000.0
			_brake_max = 260000.0
		"lav":
			var ch: Dictionary = VehicleSpec.KINDS[kind].get("chassis", {})
			mass = float(VehicleSpec.KINDS[kind].get("mass", 5400.0))
			# A box of its own size, a little heavier in the middle than a
			# solid one. It was a fixed 0.62 of the mass about the vertical,
			# which for a four and a half metre car is a third of what it is:
			# the least difference between the grip at the front and at the
			# back, or a knock from another car, spun it up three times as
			# fast as it should, and it pitched over every bump the same way.
			var ln: float = float(ch.get("len", 4.6))
			var wd: float = float(ch.get("wide", 1.8))
			var ht: float = float(ch.get("tall", 1.5))
			inertia = Vector3(ln * ln + ht * ht, ln * ln + wd * wd, wd * wd + ht * ht) * mass / 12.0 * 0.9
			_travel = 0.30
			_damp = 0.80
			_skid = false
			_mu_lat = 1.30
			_mu_roll = 1.25
			_yaw_damp = 0.25
			_max_steer = deg_to_rad(34.0)
			_wheelbase = float(ch.get("wb", 3.3))
			_drive_max = mass * 6.4
			_brake_max = mass * 9.0
			_wheel_r = float(ch.get("r", 0.47))
			_set_gearbox()
		_:
			# Tracked: a main battle tank, a howitzer or a rocket launcher — and
			# they are not all the same size. Every one of them was 62 tonnes,
			# which is an Abrams; an M109 is 28 and an M270 is 25. Carrying an
			# MBT's weight on half an MBT's power is why the artillery could not
			# skid-steer even once the lateral resistance was right: the thrust
			# difference needed scales with the weight, and they did not have
			# it. Inertia follows the mass rather than staying fixed too.
			mass = float(VehicleSpec.KINDS[kind].get("mass", 62000.0))
			var f: float = mass / 62000.0
			inertia = Vector3(120000.0, 140000.0, 60000.0) * f
			_mu_lat = 0.85
	can_sleep = false
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	collision_layer = 0
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# A launcher is nearly twice the length of a tank and sits higher on its
	# wheels; giving it a tank's box had it resting on a hull that was not
	# where its body is.
	match vclass():
		"tel":
			box.size = Vector3(3.2, 2.6, 13.4)
		"asat":
			box.size = Vector3(3.4, 2.8, 15.2)
		"sam":
			box.size = Vector3(3.1, 2.5, 11.4)
		"ifv", "spaag":
			box.size = Vector3(3.3, 1.9, 6.6)
		"lav":
			var cb: Dictionary = VehicleSpec.KINDS[kind].get("chassis", {})
			box.size = Vector3(float(cb.get("wide", 2.2)), float(cb.get("tall", 1.4)),
				float(cb.get("len", 4.9)))
		_:
			box.size = Vector3(3.7, 2.0, 7.9)
	shape.shape = box
	add_child(shape)
	_model.build()
	_cache_bounds()
	add_to_group("hittable")
	add_to_group("vehicles")
	# An air defence vehicle carries its own search set — the battery has the
	# panel modelled on the back of it — so it contributes to what its side can
	# see, the same way an early warning aircraft does.
	if float(VehicleSpec.KINDS[kind].get("radar", 0.0)) > 0.0:
		add_to_group("air_radar")
	add_to_group("boardable")
	cam = Camera3D.new()
	cam.far = 45000.0
	cam.near = 0.15
	cam.fov = 70.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)


# --------------------------------------------------------------------------
## Where the crew has been sent: a sector to take, or the other side's end of the
## field. INF holds them where they are, which is what a garrison does.
##
## Nothing drove. A crewed AI vehicle traversed and fired from wherever it had
## been put down and never moved again, so the ground war was a scatter of
## turrets with a gap between them that nobody ever crossed.
var ai_goal := Vector3.INF
## Time spent wanting to move and not moving, and the back-off it triggers.
var _stuck_t := 0.0
var _unstick_t := 0.0
var _unstick_steer := 1.0
## Time spent turning on the spot, and the push straight ahead that ends it.
var _pivot_t := 0.0
var _push_t := 0.0

## Which way to go from here, looked for four times a second.
##
## A driver pointed his hull at where he had been told to go and drove. All he
## knew about the country was one look forty-five metres off the nose, a
## hundred and twenty times a second: water there and he stopped, for good, on
## the shore of whatever was between him and his sector; a bank there and he
## turned on the spot until it was not, then turned back to it. A column sent
## round a lake arrived at the lake.
##
## So he looks about him instead -- straight at the goal first, then a little
## either side of it, then further round -- and takes the first way that is
## dry and not a cliff. Having gone round something to one side he keeps to
## that side for a while, which is what gets him round it rather than back and
## forth in front of it. It is a dozen questions to the height field every
## quarter of a second at the very worst and four when the way is clear, where
## the single look cost three every tick.
const NAV_FAN := [25.0, 50.0, 80.0, 115.0, 150.0]
var _nav_t := 0.0
var _nav_way := Vector3.FORWARD
var _nav_shut := false
var _nav_nose_shut := false
var _nav_side := 0.0
var _nav_hold := 0.0

## Dry and drivable for forty-five metres that way?
func _way_clear(from: Vector3, ground: float, dir: Vector3) -> bool:
	var near: Vector3 = from + dir * 22.0
	var far: Vector3 = from + dir * 45.0
	# Along a deck, the deck: the valley under a bridge is not a drop. Looked
	# for as far up as the road could have climbed by then -- asked at the
	# hull's own height, a deck twenty metres up a six per cent approach is a
	# metre too high to count, and the drop under it turned him back every time.
	var h1: float = Sim.roads.drive_height(near.x, near.z, ground + 0.6 + 22.0 * 0.12)
	if h1 < Sim.sea_at(near.x, near.z) + 1.0 or absf(h1 - ground) > 10.0:
		return false
	var h2: float = Sim.roads.drive_height(far.x, far.z, h1 + 0.6 + 23.0 * 0.12)
	return h2 >= Sim.sea_at(far.x, far.z) + 1.0 and absf(h2 - ground) <= 18.0

# ------------------------------------------------------------- long routes
## The way to the goal across the map, from `Nav`: the roads, round the lakes,
## over the bridges that are still up. Without it a tank sent ten kilometres
## drove straight at the goal and found the river when it got there. The
## street fight steers its own (`cqb_goal`), street by street.
var nav_routes := true
var _route := PackedVector3Array()
var _route_i := 0
var _route_goal := Vector3.INF
var _route_req := -1
var _route_age := 0.0
## Routes this tank has been given, for the tests.
var routes_got := 0
const ROUTE_NEXT := 28.0
const ROUTE_STRAY := 80.0
const ROUTE_REDO := 45.0

## Which way to head for `straight` (the way to the goal): along the route
## to the next point on it, when there is one.
func _route_dir(straight: Vector3, delta: float) -> Vector3:
	if not nav_routes or has_meta("cqb_goal") or Nav.current == null:
		return straight
	_route_age += delta * 4.0          # asked about every quarter second
	var here := global_position
	var stale: bool = _route_goal == Vector3.INF \
		or Vector2(_route_goal.x - ai_goal.x, _route_goal.z - ai_goal.z).length() > 60.0 \
		or _route_age > ROUTE_REDO
	if not _route.is_empty() and _route_i < _route.size():
		# off it: pushed, or round something it was not told about
		var prev: Vector3 = _route[_route_i - 1] if _route_i > 0 else _route_goal
		var seg := Sim.roads.seg_dist(Vector2(here.x, here.z),
			Vector2(prev.x, prev.z) if _route_i > 0 else Vector2(here.x, here.z),
			Vector2(_route[_route_i].x, _route[_route_i].z))
		if seg > ROUTE_STRAY:
			stale = true
	if stale and _route_req < 0:
		_ask_route()
	if _route.is_empty():
		return straight
	while _route_i < _route.size() - 1 and Vector2(_route[_route_i].x - here.x,
			_route[_route_i].z - here.z).length() < ROUTE_NEXT:
		_route_i += 1
	var to := _route[_route_i] - here
	to.y = 0.0
	if to.length() < 1.0:
		return straight
	return to.normalized()

func _ask_route() -> void:
	var goal := ai_goal
	_route_req = Nav.current.route(Nav.WHEELS, global_position, goal,
		func(pts: PackedVector3Array, _ok: bool) -> void:
			_route_req = -1
			if not is_instance_valid(self):
				return
			_route = pts
			_route_i = 0
			_route_goal = goal
			_route_age = 0.0
			routes_got += 1)

func _pick_way(to_goal: Vector3) -> void:
	var from: Vector3 = global_position
	var ground: float = Sim.roads.drive_height(from.x, from.z, from.y)
	var nose := -global_transform.basis.z
	nose.y = 0.0
	_nav_nose_shut = nose.length_squared() > 0.01 \
		and not _way_clear(from, ground, nose.normalized())
	_nav_shut = false
	# Straight at it, unless he is in the middle of going round something:
	# then the straight way has to be open a good deal further before he
	# believes it, or he turns back into the bay he has just driven out of.
	if _way_clear(from, ground, to_goal):
		var beyond: Vector3 = from + to_goal * 110.0
		if _nav_hold <= 0.0 or Sim.roads.drive_height(beyond.x, beyond.z, ground + 0.6 + 110.0 * 0.12) \
				>= Sim.sea_at(beyond.x, beyond.z) + 1.0:
			_nav_way = to_goal
			if _nav_hold <= 0.0:
				_nav_side = 0.0
			return
	for deg in NAV_FAN:
		for sgn in ([_nav_side] if _nav_side != 0.0 else [1.0, -1.0]):
			var way: Vector3 = to_goal.rotated(Vector3.UP, deg_to_rad(float(deg)) * float(sgn))
			if _way_clear(from, ground, way):
				_nav_way = way
				_nav_side = float(sgn)
				_nav_hold = 8.0
				return
	if _nav_side != 0.0:
		# nothing on the side he was working: next look, either
		_nav_side = 0.0
		_nav_hold = 0.0
	_nav_shut = true

## Drive for the goal, and stop to fight when there is something in reach: a
## vehicle firing on the move hits nothing, and one that drives past what it is
## shooting at is not fighting it.
func _ai_drive(delta: float) -> void:
	in_throttle = 0.0
	in_steer = 0.0
	in_brake = false
	# Backing off something it has driven into: a building, a bank, another
	# hull. Reverse on the other lock, then try again.
	if _unstick_t > 0.0:
		_unstick_t -= delta
		in_throttle = -0.6
		in_steer = -_unstick_steer
		return
	if _push_t > 0.0:
		_push_t -= delta
		in_throttle = 0.6
		return
	if ai_goal == Vector3.INF or is_indirect() or is_air_defence() \
			or vclass() == "tel" or vclass() == "asat":
		return
	if is_instance_valid(_ai_target) and not (_ai_target is Aircraft):
		in_brake = absf(speed) > 1.0
		return
	var to := ai_goal - global_position
	to.y = 0.0
	var d := to.length()
	if d < 180.0:
		in_brake = absf(speed) > 1.0
		return
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var right := global_transform.basis.x
	right.y = 0.0
	if fwd.length() < 0.1 or right.length() < 0.1:
		return
	fwd = fwd.normalized()
	# The way to go, which is not always straight at it: see `_pick_way`.
	_nav_t -= delta
	_nav_hold = maxf(_nav_hold - delta, 0.0)
	if _nav_t <= 0.0:
		_nav_t = 0.22 + randf() * 0.06
		_pick_way(_route_dir(to / d, delta))
	if _nav_shut:
		# water or a drop on every side he looked: stop, and let the back-off
		# below take him out the way he came
		in_brake = absf(speed) > 1.0
		_stuck_t += delta
		if _stuck_t > 4.0:
			_stuck_t = 0.0
			_unstick_t = 2.5
			_unstick_steer = 1.0 if randf() < 0.5 else -1.0
		return
	var dirn: Vector3 = _nav_way
	var side: float = dirn.dot(right.normalized())
	var ahead: float = dirn.dot(fwd)
	# Measured, not guessed: on full lock with the throttle open a hull all but
	# stops -- the inside track brakes against the outside one and the side
	# grip holds the lot -- and turns a few degrees in five seconds. Pivoting
	# with the throttle shut turns an Abrams 156 degrees in the same time. So a
	# goal well off the nose is turned to on the spot, and one near it is
	# driven at with a little lock and the power on.
	var off_nose: float = atan2(side, ahead)
	var pivot: bool = absf(off_nose) > deg_to_rad(35.0)
	if pivot:
		in_throttle = 0.0
		in_steer = 1.0 if side >= 0.0 else -1.0
	else:
		in_throttle = 0.75
		in_steer = clampf(off_nose * 1.6, -0.45, 0.45)
	# Wanting to go and going nowhere for four seconds is stuck. A pivot is
	# not going anywhere by design, so it does not count.
	if not pivot and absf(speed) < 0.8:
		_stuck_t += delta
		if _stuck_t > 4.0:
			_stuck_t = 0.0
			_unstick_t = 2.5
			# and a fresh way from wherever it ends up
			_route_age = ROUTE_REDO
			_unstick_steer = 1.0 if in_steer >= 0.0 else -1.0
	else:
		_stuck_t = 0.0
	# Not into the sea, and not off anything a vehicle cannot drive down, even
	# while the nose is still coming round onto the way that was picked: what
	# is straight in front of the hull is looked at as well, with the same
	# eyes and no oftener.
	if _nav_nose_shut and not pivot:
		# turned away on the spot: power on full lock is the one combination
		# that neither drives nor turns
		in_throttle = 0.0
		in_steer = 1.0 if side >= 0.0 else -1.0
	# Turning on the spot for ever is stuck too -- a hull on a shoulder where
	# every heading looks like a drop. After a while it drives straight off it.
	if in_throttle == 0.0 and absf(in_steer) > 0.5:
		_pivot_t += delta
		if _pivot_t > 8.0:
			_pivot_t = 0.0
			_push_t = 3.0
	else:
		_pivot_t = 0.0

# --------------------------------------------------------------------------
## Garrison crew: find something hostile, traverse onto it and shoot. Direct
## fire vehicles lead the target; the artillery pieces arc onto it.
func _ai_think(delta: float) -> void:
	# On a range where nothing shoots back, the enemy's long guns and
	# launchers do not either. Holding fire at aircraft was not enough: a
	# Khorramshahr in its own country seventeen kilometres from the field
	# found the vehicles on the apron, and when its bus opened over them the
	# warheads took whatever was parked there -- the aeroplanes included.
	if Sim.no_air_threat and team != 0 and is_indirect():
		_ai_target = null
		return
	_ai_scan -= delta
	if _ai_scan <= 0.0:
		# Not all on the same tick. Every crew made at once looked round at
		# once, every 1.2 seconds to the tick, and a garrison's worth of scans
		# landed in one frame.
		_ai_scan = 1.1 + randf() * 0.2
		var had: Variant = _ai_target
		_ai_target = null
		var best := 1e9
		var reach: float = 22000.0 if _indirect \
			else float(VehicleSpec.KINDS[kind].get("reach", 2600.0))
		if _air_def:
			# a gun-and-missile vehicle looks as far as its own radar, not thirty
			# kilometres: it had nothing that reached past eight
			reach = float(VehicleSpec.KINDS[kind].get("reach",
				VehicleSpec.KINDS[kind].get("radar", 30000.0)))
		# From the picture `Sim` keeps for the tick: where everything is and
		# whose, as plain arrays. This walked both groups and asked each thing
		# in them seven questions before it looked at how far away it was; now
		# its own side and anything out of reach cost a compare each, and only
		# what could actually be shot at is asked anything.
		#
		# Men on foot too, for anything with a gun to lay on them. They are
		# not in "hittable" -- that is the radar picture -- so a tank crew
		# drove through a squad of riflemen as if the street were empty.
		Sim.hit_scan()
		var here: Vector3 = global_position
		for pass_i in (1 if (_indirect or _air_def) else 2):
			var pos: PackedVector3Array = Sim.hit_pos if pass_i == 0 else Sim.man_pos
			var whose: PackedInt32Array = Sim.hit_team if pass_i == 0 else Sim.man_team
			var nodes: Array = Sim.hit_nodes if pass_i == 0 else Sim.man_nodes
			for i in pos.size():
				if whose[i] == team:
					continue
				var d: float = here.distance_to(pos[i])
				if d >= reach:
					continue
				var n: Variant = nodes[i]
				if not is_instance_valid(n) or n == self:
					continue
				# what it is to this crew, as well as how near: see `threat_to_armour`
				var score: float = d / Tank.threat_to_armour(n)
				if score >= best:
					continue
				if n.has_method("is_alive") and not n.is_alive():
					continue
				var flying: bool = n is Aircraft
				# an artillery piece does not shoot at aircraft, and on a range
				# with no air threat nothing does
				if flying and (_indirect or Sim.no_air_threat):
					continue
				# ...and a battery shoots at nothing else. Everything about it —
				# the rails, the radar, the round — is for what is overhead.
				if _air_def and not flying:
					continue
				# A tank cannot reach an aeroplane at altitude; air defence exists
				# precisely to, so the ceiling does not apply to it.
				if flying and not _air_def \
						and pos[i].y - Sim.height_at(pos[i].x, pos[i].z) > 900.0:
					continue
				# ...nor one the gun cannot be laid on, or the turret not follow
				if flying and not _air_def \
						and not can_engage_air(pos[i], (n as Aircraft).linear_velocity):
					continue
				# A gun crew cannot shoot what a building is standing in front
				# of. Asked last, and only of something already in reach: it is
				# the one expensive question here, and asked of every contact
				# on the map it was asked about targets in other countries.
				if not _indirect and not _air_def and not flying \
						and d < 4000.0 and Obstacles.segment(here + Vector3(0, 2.2, 0),
							pos[i] + Vector3(0, 1.5, 0)) < 1.0:
					continue
				best = score
				_ai_target = n
		if not is_instance_valid(had) or had != _ai_target:
			_ai_err = Vector3(randfn(0.0, 1.0), randfn(0.0, 0.6), randfn(0.0, 1.0))
	if _ai_target == null or not is_instance_valid(_ai_target):
		return
	# an air defence vehicle's radar on what it is laying on
	if _air_def and _ai_target is Aircraft:
		(_ai_target as Aircraft).spike(self)
	var tp: Vector3 = _ai_target.global_position
	if _indirect:
		if "linear_velocity" in _ai_target:
			var tof0: float = global_position.distance_to(tp) / 1500.0
			tp += (_ai_target.linear_velocity as Vector3) * tof0
		aim_yaw = atan2(tp.x - global_position.x, -(tp.z - global_position.z))
		map_target = Vector3(tp.x, Sim.height_at(tp.x, tp.z), tp.z)
		if lay_yaw_error() < 0.05 and _gun_cd <= 0.0:
			fire_main(get_tree().current_scene)
		return
	if _cls == "sam":
		# A battery sends its round once the rails are up and pointed at the
		# right quarter of the sky; the round does the rest.
		aim_at(tp)
		aim_yaw = turret_yaw
		aim_pitch = turret_pitch
		if lay_yaw_error() < 0.25 and _erect > 0.9 and _gun_cd <= 0.0:
			fire_main(get_tree().current_scene)
		return
	# A gun has to be laid, and laid on where the round will come down rather
	# than on where the target is.
	#
	# The crew pointed the barrel straight at the target, led by a round that
	# did 1500 m/s whatever was in the breech, and fired once the turret was
	# within three degrees. The rounds do between 560 and 1660, they fall, and
	# three degrees is a hundred metres at two kilometres: at any range worth
	# the name a garrison hit nothing but the ground in front of what it was
	# shooting at. So: this gun's own muzzle velocity, the time the round
	# actually takes with the air on it, the target carried on for that long,
	# the fall over that time put back as elevation, the whole thing worked out
	# in the hull's own frame so a vehicle on a slope lays where it means to --
	# and the trigger held until the barrel is on it.
	var flying_t: bool = _ai_target is Aircraft
	var tv := Vector3.ZERO
	if "linear_velocity" in _ai_target:
		tv = _ai_target.linear_velocity
	elif "vel" in _ai_target:
		tv = _ai_target.vel
	if not flying_t:
		tp.y += 1.0                       # the middle of it, not where it stands
	var from: Vector3 = _mantlet.global_position
	var v0: float = maxf(float(VehicleSpec.KINDS[kind].get("muzzle", 1500.0)), 100.0)
	var drag: float = shell_drag()
	var mark: Vector3 = tp
	var tof := 0.0
	for it in 2:
		var d2: float = from.distance_to(mark)
		tof = d2 / v0 * (1.0 + 0.5 * drag * d2)
		mark = tp + tv * tof
	var rng: float = from.distance_to(mark)
	# no crew is perfect: about a mil and a quarter, a new error for each target
	mark += _ai_err * (rng * 0.00125)
	mark.y += 0.5 * Ballistics.G0 * tof * tof
	var want: Vector3 = (mark - from).normalized()
	var local: Vector3 = global_transform.basis.orthonormalized().inverse() * want
	turret_yaw = -(rotation.y + atan2(-local.x, -local.z))
	turret_pitch = asin(clampf(local.y, -1.0, 1.0))
	aim_yaw = turret_yaw
	aim_pitch = turret_pitch
	var off: float = (-_muzzle.global_transform.basis.z).angle_to(want)
	# as close as the target is wide, and never finer than the drive can hold;
	# something crossing the sky is hosed rather than sniped
	var fine: float = 0.05 if flying_t else clampf(2.0 / maxf(rng, 1.0), 0.004, 0.05)
	if off < fine and _gun_cd <= 0.0:
		fire_main(get_tree().current_scene)
		_ai_err = Vector3(randfn(0.0, 1.0), randfn(0.0, 0.6), randfn(0.0, 1.0))
	if has_coax() and off < maxf(fine, 0.03) \
			and global_position.distance_to(_ai_target.global_position) < 1400.0:
		fire_coax(get_tree().current_scene)

## How high the gun will go.
func max_elevation() -> float:
	match vclass():
		"mbt":
			return deg_to_rad(20.0)
		"lav":
			return deg_to_rad(58.0)       # a ring mount will point at aircraft
		"spaag":
			return deg_to_rad(85.0)       # very nearly straight up
		"ifv":
			return deg_to_rad(55.0)       # an autocannon can reach a helicopter
		"sam":
			return deg_to_rad(80.0)       # a launch rail, not a sight
	return deg_to_rad(70.0)

## The turret's own slew rate, radians a second (see `_tick_tank_p`).
const TRAVERSE := 0.9

## Can this crew actually engage that aircraft: low enough for the gun to
## elevate to, and crossing slowly enough for the turret to stay on it. A tank
## locked onto a helicopter thirty degrees up that its gun could not reach, or
## a fast jet the turret could never catch, and sat with its barrel at the
## stops shooting nothing -- while the slow helicopter it could have hit was
## never chosen, because something else was nearer.
func can_engage_air(at: Vector3, vel: Vector3) -> bool:
	var from: Vector3 = global_position + global_transform.basis.y * 2.2
	var to: Vector3 = at - from
	var d: float = to.length()
	if d < 1.0:
		return false
	var up: Vector3 = global_transform.basis.y.normalized()
	var el: float = asin(clampf(to.dot(up) / d, -1.0, 1.0))
	if el > max_elevation() - deg_to_rad(2.0):
		return false
	# how fast the line of sight is swinging: the part of its velocity across it
	var across: Vector3 = vel - to * (vel.dot(to) / (d * d))
	return across.length() / d < TRAVERSE * 0.6

## How far the turret ring still is from the bearing it was given, in radians.
func lay_yaw_error() -> float:
	return absf(wrapf(-turret_yaw - (rotation.y + _turret.rotation.y), -PI, PI))

## An unmanned ASAT battery. It watches the sky, stands its tube up when
## something hostile is overhead, and sends its one round.
func _asat_think(delta: float) -> void:
	_ai_scan -= delta
	if _ai_scan > 0.0:
		return
	_ai_scan = 2.0
	if rounds_left <= 0 or _gun_cd > 0.0:
		return
	var sat := launchers.nearest_satellite()
	if not is_instance_valid(sat):
		return
	var lay: float = absf(wrapf(-turret_yaw - (rotation.y + _turret.rotation.y),
		-PI, PI))
	if _erect > 0.97 and lay < 0.06:
		fire_main(get_tree().current_scene)

func mount(on: bool) -> void:
	occupied = on
	if on:
		cam.current = true
		aim_yaw = -(rotation.y + _turret.rotation.y)
		_cam_yaw = rotation.y
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func display_name() -> String:
	return String(VehicleSpec.KINDS[kind]["name"])

func _unhandled_input(e: InputEvent) -> void:
	if Sim.menu_open:
		return
	if not occupied or not alive:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim_mouse(Sim.mouse_rel(e as InputEventMouseMotion))

## Lay the piece with the mouse. Split out of the input handler so the guard
## below can be exercised without a captured pointer.
func aim_mouse(rel: Vector2) -> void:
	# With the commander's sight up the mouse slews the sight, not the turret.
	# Left unguarded, looking around the sight walked the fall of shot out and
	# threw away the fire mission the sight had just handed over.
	if sight_active:
		return
	# Plus. `aim_yaw` is a bearing -- the laid direction is sin(yaw) east of
	# north -- so it grows to the right, while the mouse also reads positive to
	# the right. Subtracting one from the other swung the turret the opposite
	# way to the hand moving it.
	aim_yaw += rel.x * 0.0026
	if is_indirect():
		# pushing away walks the fall of shot out, pulling back brings it in
		arty_range = clampf(arty_range - rel.y * 18.0, 300.0, 32000.0)
		map_target = Vector3.INF
	else:
		var el_max := deg_to_rad(20.0)
		match vclass():
			"lav":
				el_max = deg_to_rad(58.0)
			"spaag":
				el_max = deg_to_rad(85.0)
			"ifv":
				el_max = deg_to_rad(55.0)
			"sam":
				el_max = deg_to_rad(80.0)
		aim_pitch = clampf(aim_pitch - rel.y * 0.0022, deg_to_rad(-9.0), el_max)

func _drive_input(delta: float) -> void:
	in_throttle = Sim.strength(&"pitch_down") - Sim.strength(&"pitch_up")
	in_steer = Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	in_brake = Sim.held(&"brakes")
	turret_yaw = aim_yaw
	if vclass() == "sam":
		# The rails do not aim, they lean: the crew picks the quarter and the
		# round finds the aeroplane. Elevation is a launch angle.
		turret_pitch = deg_to_rad(62.0)
	elif is_indirect():
		# lay the barrel at the live firing solution so what you see is what the
		# gun will actually do
		var aim := ground_aim()
		var sol := fire_solution(aim, float(VehicleSpec.KINDS[kind]["muzzle"])) if aim != Vector3.INF else {}
		turret_pitch = float(sol["elev"]) if not sol.is_empty() else deg_to_rad(40.0)
		if map_target != Vector3.INF:
			turret_yaw = atan2(map_target.x - global_position.x,
				-(map_target.z - global_position.z))
			# off the straight bearing by what the planet's turn does to it
			if not sol.is_empty() and sol.has("yaw"):
				turret_yaw = float(sol["yaw"])
			# and the readout follows the piece. aim_yaw is what the HUD prints
			# as BEARING and what the wheel steers; leaving it on the mouse
			# heading while the tubes swung to the map target is why the
			# displayed bearing disagreed with where the launcher was facing.
			aim_yaw = turret_yaw
	else:
		turret_pitch = aim_pitch
	if Sim.tapped(&"camera"):
		gunner = not gunner
	# Weapon select works the way it does in the air: cycle, or pick directly.
	# The trigger is then just a trigger, whichever weapon is up.
	if Sim.tapped(&"cycle_weapon"):
		cycle_weapon()
	for wi in weapons().size():
		if Sim.tapped(StringName("weapon_%d" % (wi + 1))):
			set_weapon(wi)
	# ALT/META + right click is the sensor page chord. The trigger is also on
	# right click, so without this the act of opening the sensors fired the gun.
	var chord := Sim.held(&"freelook") or Sim.ui_modal
	var held := Sim.held(&"fire") and not chord
	var tapped := Sim.tapped(&"fire") and not chord
	var w_now := current_weapon()
	if w_now == "coax" or w_now == "mg":
		if held:
			fire_coax(get_tree().current_scene)
	elif w_now == "aa" or w_now == "cannon":
		# An automatic cannon fires for as long as the trigger is down. These
		# were falling through to the main gun rule below and firing one round
		# per press: a Shilka that puts out sixteen hundred rounds a minute gave
		# you a single shell and stopped.
		if held:
			fire_main(get_tree().current_scene)
	else:
		# a launcher walks its pod out while the trigger is held; everything
		# else is one round per press. Designating on the map lays the piece and
		# nothing more -- the round goes when the crew is told.
		if tapped or (is_ripple() and held):
			fire_main(get_tree().current_scene)
	# V still works as a dedicated coax key whatever is selected -- on a
	# vehicle that carries one. It was every vehicle bar the patrol car, so a
	# missile launcher, a SAM battery and a rocket truck all hosed tracer out
	# of their launch rails from a machine gun nobody had fitted.
	if Sim.held(&"gun") and current_weapon() != "coax" and has_coax():
		fire_coax(get_tree().current_scene)
	if Sim.tapped(&"interact"):
		if may_get_out():
			dismount_requested.emit()
		else:
			Sim.report("slow down to get out", Sim.Ev.INFO)
	# camera — unless the weapon camera has the screen, in which case putting
	# the view back on the vehicle every physics frame is what stopped a round
	# out of the tubes from ever being followed. Same fault the ships had.
	if not cam.current:
		return
	if hold != null and not gunner:
		_hold_camera(delta)
		return
	if gunner and is_civil():
		# from the driver's seat, looking where the mouse puts his head:
		# round from the way the car points, and up and down a little
		var look: float = wrapf(-aim_yaw - global_rotation.y, -PI, PI)
		look = clampf(look, -deg_to_rad(140.0), deg_to_rad(140.0))
		cam.global_position = global_transform * eye_local
		cam.global_transform.basis = global_transform.basis.orthonormalized() \
			* Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, clampf(aim_pitch, -0.5, 0.5))
		cam.fov = lerpf(cam.fov, 75.0, clampf(delta * 6.0, 0, 1))
	elif gunner:
		var sight: Vector3 = _mantlet.global_transform * Vector3(0.55, 0.55, -0.4)
		cam.global_position = sight
		cam.global_transform.basis = _mantlet.global_transform.basis
		cam.fov = lerpf(cam.fov, 24.0, clampf(delta * 6.0, 0, 1))
	else:
		_cam_yaw = lerp_angle(_cam_yaw, aim_yaw, clampf(delta * 3.0, 0, 1))
		# Sit the camera BEHIND the bearing the turret is laid on. Built with a
		# positive sine the rig ended up looking along the mirror image of it:
		# tubes on 010, camera on 349. The gun then appeared to swing the
		# opposite way to the cursor.
		var back := Vector3(-sin(_cam_yaw), 0, cos(_cam_yaw))
		var want := global_position + Vector3(0, 4.2, 0) + back * 11.0
		want.y = maxf(want.y, Sim.height_at(want.x, want.z) + 2.2)
		cam.global_position = cam.global_position.lerp(want, clampf(delta * 8.0, 0, 1)) \
			if cam.global_position.length() > 0.1 else want
		cam.look_at(global_position + Vector3(0, 1.8, 0), Vector3.UP)
		cam.fov = lerpf(cam.fov, 70.0, clampf(delta * 6.0, 0, 1))

var scripted := false          # test harness drives the sticks directly
var ai := false                # garrison crews traverse and shoot on their own
var _ai_target: Node3D = null
var _ai_scan := randf() * 1.2
## How far off this crew's lay is on this target, in mils near enough.
var _ai_err := Vector3.ZERO

## Standing still, held there, and not being simulated.
##
## There is no world collision mesh: a hull is held up by its wheels asking the
## height field where the ground is, 120 times a second, for ever. That is right
## for a vehicle that is moving and a waste for one that is not -- and most of
## them are not: a garrison sits in its sector, a wreck sits where it burned,
## and each was a wheel-by-wheel suspension solve every tick to arrive back at
## the position it started the tick in. A hull that has been at rest on its
## springs for a few seconds with nothing asked of it is frozen where it stands,
## and let go again the moment anything is: a driver, a command to move, a hit,
## its own gun going off, or the ground under it turning out not to be where it
## was.
const PARK_AFTER := 3.0
var _rest_t := 0.0
var _parked := false
var _park_ground := 0.0
var _park_look := 0.0

func _park() -> void:
	if _parked or freeze:
		return
	_parked = true
	_park_ground = Sim.height_at(global_position.x, global_position.z)
	_park_look = 1.0
	freeze = true

## Back onto its springs. Safe to call whether or not it was parked.
func unpark() -> void:
	_rest_t = 0.0
	if not _parked:
		return
	_parked = false
	freeze = false

func _may_park() -> bool:
	if occupied or scripted or (alive and not ai):
		return false
	# a vehicle somebody else simulates is put where it is told to be
	if Sim.net != null and Sim.net.active and not Sim.net.is_host:
		return false
	return true

func _physics_process(delta: float) -> void:
	var _pt := Sim.prof_at()
	if _wrecked:
		_keep_wreck_box()
	if hold != null:
		# riding in an aircraft: driven in its frame, not on its springs
		_tick_tank_p(delta)
		_tick_in_hold(delta)
		Sim.prof_end(&"tank.tick", _pt)
		return
	_try_hold()
	_tick_tank_p(delta)
	if _parked:
		if not freeze:
			# somebody else let it go
			_parked = false
			_rest_t = 0.0
		elif in_throttle != 0.0 or in_steer != 0.0 or not _may_park():
			unpark()
		else:
			_park_look -= delta
			if _park_look <= 0.0:
				_park_look = 1.0
				if absf(Sim.height_at(global_position.x, global_position.z)
						- _park_ground) > 0.05:
					unpark()
	elif _rest_t > PARK_AFTER and _may_park():
		_park()
	Sim.prof_end(&"tank.tick", _pt)

func _tick_tank_p(delta: float) -> void:
	if _wrecked:
		# It burns hard for half a minute, then sits there smoking. Leaving the
		# flames on for the rest of the match makes a battlefield look like a
		# stage set; leaving the smoke on is what a burnt-out hull actually does.
		_burn += delta
		if is_instance_valid(_fire) and _burn > 34.0:
			_fire.emitting = false
		if is_instance_valid(_wreck_smoke) and _burn > 30.0:
			_wreck_smoke.amount_ratio = clampf(1.0 - (_burn - 30.0) / 90.0, 0.25, 1.0)
	if ai and alive and not occupied:
		if vclass() == "asat":
			_asat_think(delta)
		else:
			_ai_think(delta)
			_ai_drive(delta)
	_show_crew()
	if occupied and alive and not scripted and not crew_dead:
		_drive_input(delta)
	elif occupied and alive:
		turret_yaw = aim_yaw
		turret_pitch = aim_pitch
	_gun_cd = maxf(_gun_cd - delta, 0.0)
	_coax_cd = maxf(_coax_cd - delta, 0.0)
	# A gun reloads from the bustle for as long as the crew is alive, so its
	# "rounds on the rails" go back to one the moment the breech is clear. A
	# launcher does not: it carries the canisters it was loaded with, and when
	# they have gone it has to go back for more. Without this exception an
	# Oreshnik with one round on the vehicle had an unlimited supply of them.
	if _gun_cd <= 0.0 and int(VehicleSpec.KINDS[kind].get("salvo", 1)) <= 1 \
			and vclass() != "tel" and vclass() != "sam" and vclass() != "asat":
		rounds_left = 1
	if not alive:
		return
	# turret slew, rate limited like a real drive
	# A node rotated about +Y by theta points its -Z axis at bearing -theta, so
	# the yaw command has to be negated to drive the barrel to a world bearing.
	# Without this the turret laid on the mirror image of the target: the fall
	# of shot was right because the solution supplies its own vector, but the
	# tubes visibly pointed twenty degrees the other way.
	if vclass() == "tel" or vclass() == "sam" or vclass() == "asat":
		# A launcher does not lay. The round is guided and turns onto the
		# bearing itself once it is off the rail, so the vehicle has nothing to
		# aim -- it raises the canister to near vertical, fires, and puts it
		# back down. Slewing the erector round to a compass bearing like a gun
		# turret was both wrong and the reason it looked like a tank.
		# A cruise launcher's canister points wherever the lorry is parked; a
		# battery's rails sit on a ring and follow the contact, which is what
		# makes it read as tracking you.
		if vclass() == "sam" or vclass() == "asat":
			# An ASAT lays on its target the way a battery does. Fired straight
			# up at something that is a hundred kilometres away and forty of
			# them off to one side, the round spends its whole burn turning and
			# arrives nowhere near: it has to leave the tube already pointed at
			# where the satellite is going to be.
			if vclass() == "asat":
				var sat := launchers.nearest_satellite()
				if is_instance_valid(sat):
					turret_yaw = launchers.asat_bearing(sat)
			var yerr := wrapf(-turret_yaw - (rotation.y + _turret.rotation.y), -PI, PI)
			_turret.rotation.y += clampf(yerr, -1.1 * delta, 1.1 * delta)
		else:
			_turret.rotation.y = 0.0
		var want_up: float = 1.0 if launchers.erect_wanted() else 0.0
		_erect = move_toward(_erect, want_up,
			delta * (SAM_ERECT_RATE if vclass() == "sam" else ERECT_RATE))
		# A battery launches at a steep angle, not vertically: the round has to
		# lean at the contact to have somewhere to go.
		var top_angle: float = ERECT_ANGLE
		if vclass() == "sam":
			top_angle = deg_to_rad(62.0)
		elif vclass() == "asat":
			top_angle = launchers.asat_elevation()
		_mantlet.rotation.x = _erect * top_angle
	else:
		var yaw_err := wrapf(-turret_yaw - (rotation.y + _turret.rotation.y), -PI, PI)
		_turret.rotation.y += clampf(yaw_err, -TRAVERSE * delta, TRAVERSE * delta)
		var max_el: float = max_elevation()
		_mantlet.rotation.x = lerp_angle(_mantlet.rotation.x,
			clampf(turret_pitch, deg_to_rad(-9.0), max_el), clampf(delta * 2.2, 0, 1))
	# The steered axle follows the wheel, not the stick: a road wheel takes about
	# a third of a second to come off lock.
	if _max_steer > 0.0:
		# Only as much lock as the tyres can hold at this speed. The key is all
		# or nothing, and all of it was thirty-four degrees at any speed: at
		# seventy kilometres an hour that asks the front tyres for ten times
		# what they have, they let go, the back follows, and a scout car held
		# into a bend went round a hundred and forty degrees in a second and a
		# half and finished it backwards. A driver feeds the wheel in; this is
		# that. Cornering at six tenths of the grip there is, v^2/R against it,
		# with R from the wheelbase -- full lock still, below a fast walk.
		#
		# And on the grip there is under it, not the grip on tarmac: on grass
		# it asked the front tyres for twice what they had, all four let go
		# together and it drifted out wider and wider. A car takes 0.85 of it
		# -- held to 0.6 on the road it needed fourteen metres to turn round
		# at thirty-five kilometres an hour; the heavy wheeled kit, top-heavy,
		# keeps the margin.
		var lock_k: float = 0.85 if is_civil() else 0.6
		var lock: float = minf(_max_steer,
			atan(_wheelbase * lock_k * _mu_lat * _grip_avg * 9.81 / maxf(speed * speed, 1.0)))
		_steer = move_toward(_steer, -clampf(in_steer, -1.0, 1.0) * lock,
			_max_steer * 3.0 * delta)
	_wheel_spin += speed / maxf(_wheel_r, 0.05) * delta
	if _w_node.size() != _road_wheels.size():
		_plan_wheels()
	var lift := clampf(delta * 14.0, 0, 1)
	var spin := Basis(Vector3(1, 0, 0), _wheel_spin) \
		* Basis(Vector3(0, 0, 1), PI * 0.5)
	var turn := Basis(Vector3(0, 1, 0), _steer) if absf(_steer) > 0.0001 \
		else Basis()
	for i in _w_node.size():
		var n := _w_node[i]
		n.position.y = lerpf(n.position.y, _w_lp[i].y + _w_comp[i], lift)
		n.transform.basis = (turn * spin) if _w_steer[i] != 0 else spin
	if cockpit != null:
		cockpit.update(delta, _steer / maxf(_max_steer, 0.01), occupied and gunner and is_civil())

## Hull half-width, for the obstacle test. A launcher on six axles is longer
## than a tank but no wider, and this only has to keep it out of a wall.
const HULL_R := 1.9

## Which side a vehicle belongs to. Team 0 is the NATO bloc and team 1 is
## everyone else, so a garrison can be equipped out of the right shed instead of
## every sector on the map fielding the same two tanks.
static func team_of(k: String) -> int:
	var f := String(VehicleSpec.KINDS.get(k, {}).get("faction", "usa"))
	var bloc := String(JetSpec.FACTIONS.get(f, {}).get("bloc", "nato"))
	return 0 if bloc == "nato" else 1

## Every vehicle of one class that a side fields, in declaration order.
static func kinds_of(cls: String, side := -1) -> PackedStringArray:
	var out := PackedStringArray()
	for k in VehicleSpec.KINDS:
		if String(VehicleSpec.KINDS[k].get("class", "mbt")) != cls:
			continue
		# a car out of the street is nobody's garrison
		if bool(VehicleSpec.KINDS[k].get("civil", false)):
			continue
		if side >= 0 and team_of(String(k)) != side:
			continue
		out.append(String(k))
	return out

## One of them, chosen from a seed so that a networked garrison comes out the
## same on both ends rather than each machine rolling its own.
static func pick_kind(cls: String, side: int, seed_v := 0) -> String:
	var list := kinds_of(cls, side)
	if list.is_empty():
		list = kinds_of(cls)
	if list.is_empty():
		return "m1a2"
	return list[absi(seed_v) % list.size()]

## Where a vehicle goes when it is put on the ground: standing on its own
## suspension, and lying along the slope rather than level with the horizon.
## Everything used to be dropped a flat 1.1 m onto a level basis, so on any
## ground that was not flat one side of the running gear was buried and the
## other was in the air -- and the hull spent the next few seconds sorting
## that out in front of you.
static func ground_pose(at: Vector3, yaw: float, lift: float) -> Transform3D:
	var up := Sim.normal_at(at.x, at.z)
	if up.dot(Vector3.UP) < 0.2:
		up = Vector3.UP
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	fwd = (fwd - up * fwd.dot(up))
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var right := fwd.cross(up).normalized()
	var frame := Basis(right, up, -fwd)
	return Transform3D(frame,
		Vector3(at.x, Sim.height_at(at.x, at.z) + lift, at.z))

## Where down the hull's length the obstacle circles go, in body space: from
## the rearmost road wheel to the foremost, plus a little for the bow and the
## stern, no more than a circle's width apart.
var _hull_z := PackedFloat32Array()
var _hull_for := -1

func _hull_samples() -> void:
	if _hull_for == _w_lp.size() and not _hull_z.is_empty():
		return
	_hull_for = _w_lp.size()
	var lo := -2.6
	var hi := 2.6
	if not _w_lp.is_empty():
		lo = 1e9
		hi = -1e9
		for w in _w_lp:
			lo = minf(lo, w.z)
			hi = maxf(hi, w.z)
		lo -= 0.7
		hi += 0.7
	var r: float = hull_radius()
	# the end circles sit a radius in from the ends, so they reach the ends
	var a: float = lo + r * 0.8
	var b: float = hi - r * 0.8
	_hull_z = PackedFloat32Array()
	if b <= a:
		_hull_z.append((lo + hi) * 0.5)
		return
	var n: int = maxi(int(ceil((b - a) / r)), 1)
	for i in n + 1:
		_hull_z.append(lerpf(a, b, float(i) / float(n)))

## What it goes straight over rather than stopping at: a garden wall, a board
## fence, a hedge, a sign. A building or a container stops it. A free-standing
## wall four metres long and waist-to-head high had a tank stopped dead in the
## street.
func _flattens(id: int) -> bool:
	# a car stops on another car, and on the hedge and the stall: a tonne
	# and a half does not drive over them the way thirty do
	if is_civil():
		return false
	if Obstacles.is_light(id):
		return true
	var h: Vector2 = Obstacles.half_of(id)
	var tall: float = Obstacles.top_of(id) - Obstacles.centre_of(id).y
	return minf(h.x, h.y) < 0.45 and tall < 3.2 or h.x * h.y < 1.0 and tall < 3.2

# ------------------------------------------------------------------ gearbox
## A car and a 4x4 go through their gears. The drive was a speed held by
## a governor: full force to forty kilometres an hour, then the power curve
## smoothly, never a change -- and lifting off the throttle was the brakes,
## nine metres a second a second, since a speed of nought was what had been
## asked for. Now: a torque curve, five ratios, a shift that takes a moment
## with nothing driving, the clutch slipped off the line, and lifting off is
## the engine holding it back.
const GEARS := [3.40, 2.05, 1.42, 1.08, 0.86]
const SHIFT_UP := 0.30           # seconds with the clutch out, going up
const SHIFT_DOWN := 0.18
var _geared := false
var gear := 0                    # 0 is first; -1 reverse
var rpm := 0.0
var _red := 6500.0               # the limiter
var _final := 4.0                # final drive, set so top gear tops out at `_top`
var _t_max := 200.0              # peak torque, N m
var _shift_t := 0.0
var _gear_f := 0.0               # what the gearbox puts down this step, N, whole vehicle

func _set_gearbox() -> void:
	_geared = true
	# petrol revs; a diesel 4x4 does not
	_red = 6500.0 if is_civil() else 4200.0
	var w_red: float = _red * TAU / 60.0
	_final = w_red * _wheel_r / (float(GEARS[GEARS.size() - 1]) * _top * 1.06)
	var at: float = _red * 0.85
	_t_max = _power / (_torque_shape(at) * at * TAU / 60.0)

## The torque curve, as a share of its peak: up to the peak at two thirds of
## the limiter, falling off past it.
func _torque_shape(r: float) -> float:
	var pk: float = _red * 0.62
	return clampf(1.0 - pow((r - pk) / (_red * 0.75), 2.0), 0.35, 1.0)

## The gear for this step, and the force it puts down: `_gear_f`.
func _gearbox(dt: float) -> void:
	var thr: float = in_throttle
	# into reverse from a stand, and out of it the same way
	if thr < -0.05 and speed < 1.0 and gear >= 0:
		gear = -1
		_shift_t = SHIFT_DOWN
	elif thr > 0.05 and gear < 0 and speed > -1.0:
		gear = 0
		_shift_t = SHIFT_DOWN
	var ratio: float = float(GEARS[maxi(gear, 0)]) * _final
	var shaft: float = absf(speed) / maxf(_wheel_r, 0.05) * ratio * 60.0 / TAU
	_shift_t = maxf(_shift_t - dt, 0.0)
	if gear >= 0 and _shift_t <= 0.0:
		if thr > 0.05 and shaft > _red * 0.93 and gear < GEARS.size() - 1:
			gear += 1
			_shift_t = SHIFT_UP
		elif shaft < _red * 0.40 and gear > 0:
			gear -= 1
			_shift_t = SHIFT_DOWN
		ratio = float(GEARS[maxi(gear, 0)]) * _final
		shaft = absf(speed) / maxf(_wheel_r, 0.05) * ratio * 60.0 / TAU
	# off the line the clutch slips, and the engine sits up its curve
	var eng: float = maxf(shaft, _red * (0.45 if gear <= 0 and absf(thr) > 0.05 else 0.13))
	rpm = lerpf(rpm, minf(eng, _red), clampf(dt * 12.0, 0.0, 1.0))
	if _shift_t > 0.0 or shaft >= _red or absf(thr) < 0.05:
		_gear_f = 0.0
		return
	_gear_f = _t_max * _torque_shape(eng) * ratio / maxf(_wheel_r, 0.05) * 0.88 * absf(thr)

# --------------------------------------------------------------- parapets
## Kept between a bridge's parapets: the corners of the hull, and any that
## has gone out past the inside face of one put back in, with what it was
## doing into the wall taken off -- a glancing blow scrapes along, a square
## one stops it.
const PARAPET_IN := 8.5 - 0.35     # `Scenery.DECK_HALF` less `PARAPET_THICK`

func _parapets(state: PhysicsDirectBodyState3D, xf: Transform3D) -> void:
	if Sim.roads == null or Sim.roads.road_bridges.is_empty():
		return
	var b: AABB = bounds
	var worst := 0.0
	var out := Vector3.ZERO
	var at := Vector3.ZERO
	for corner in [Vector3(b.position.x, 0.5, b.position.z), Vector3(b.end.x, 0.5, b.position.z),
			Vector3(b.position.x, 0.5, b.end.z), Vector3(b.end.x, 0.5, b.end.z)]:
		var p: Vector3 = xf * (corner as Vector3)
		var ds: Vector3 = Sim.roads.deck_side(p.x, p.z, xf.origin.y)
		if ds == Vector3.INF:
			continue
		var past: float = ds.z - PARAPET_IN
		if past > worst:
			worst = past
			out = Vector3(ds.x, 0.0, ds.y)
			at = p
	if worst <= 0.0:
		return
	state.transform.origin -= out * minf(worst, 0.5)
	var into: float = state.linear_velocity.dot(out)
	if into > 0.0:
		state.linear_velocity -= out * into
		# turned along the wall by the corner that hit it, but not spun
		state.angular_velocity *= Vector3(1.0, 0.5, 1.0)
		if into > 3.0:
			Sfx.play_at(get_tree().current_scene, "impact_hard", at, -6.0, 0.6, 120.0)
			if into > 8.0 and is_civil():
				take_hit((into - 8.0) * 3.0, self)

# ------------------------------------------------------------- the underside
## The ground is only looked up under the wheels, so on a car -- small wheels,
## a metre of body hanging out past each axle -- the nose went into the far
## side of a dip, the tail into a crest, and a landing that used up all the
## travel let the whole body sink: there was nothing under it but the springs.
## Points along its floor now, and whichever of them is in the ground lifts
## it out and stops it going further in there, the way the floor pan meeting
## the road would.
var _floor_pts := PackedVector3Array()
var _floor_wp := PackedVector3Array()
var _floor_r := PackedFloat64Array()

func _body_floor(state: PhysicsDirectBodyState3D, xf: Transform3D, bottomed: float) -> void:
	if _floor_pts.is_empty():
		var b: AABB = bounds
		var low: float = _wheel_r * 0.55
		for zz in [b.position.z + 0.15, b.position.z * 0.5, 0.0, b.end.z * 0.5, b.end.z - 0.15]:
			for xx in [b.position.x + 0.2, b.end.x - 0.2]:
				_floor_pts.append(Vector3(xx, low, zz))
		_floor_wp.resize(_floor_pts.size())
		_floor_r.resize(_floor_pts.size())
		_floor_r.fill(0.0)
	for i in _floor_pts.size():
		_floor_wp[i] = xf * _floor_pts[i]
	var gnd := Sim.wheel_ground(_floor_wp, _floor_r)
	var decks: bool = not Sim.roads.road_bridges.is_empty()
	var deepest: float = bottomed
	var hits := 0
	var up: Vector3 = xf.basis.y
	for i in _floor_pts.size():
		var p: Vector3 = _floor_wp[i]
		var g: float = gnd[i * 5]
		if decks:
			g = maxf(g, Sim.roads.bridge_floor(p.x, p.z, p.y + 0.4))
		var d: float = g - p.y
		if d <= 0.0:
			continue
		hits += 1
		deepest = maxf(deepest, d)
		# what that corner is doing into the ground, taken away: a knock on
		# the nose there pitches it up, not just the whole car
		var arm: Vector3 = p - xf.origin
		var pv: Vector3 = state.linear_velocity + state.angular_velocity.cross(arm)
		if pv.y < 0.0:
			state.apply_impulse(Vector3(0.0, -pv.y * mass * 0.35, 0.0), arm)
	if hits > 0 or bottomed > 0.0:
		# out along its own up, and not further than this in one step
		state.transform.origin += up * minf(deepest, 0.25)
		if state.linear_velocity.y < 0.0 and bottomed > 0.0:
			state.linear_velocity.y *= 0.4
		if hits > 0 and absf(speed) > 6.0:
			_scrape_t -= state.step
			if _scrape_t <= 0.0:
				_scrape_t = 0.35
				Sfx.play_at(get_tree().current_scene, "impact_hard", xf.origin, -12.0, 0.7, 60.0)
var _scrape_t := 0.0

## Other vehicles, aircraft standing on the ground and men on foot. Nothing
## here collides through the physics engine, so a car went through a tank, a
## parked jet and a man alike. The hull is its row of circles (`_hull_z`);
## another vehicle is its own row, an aircraft its box (`hull_distance`), a
## man a post. Asked only of what is being driven or is moving: a garrison
## parked in a town asks nothing.
const BUMP_E := 0.25           # how much of the closing speed comes back off a vehicle
func _bump_others(state: PhysicsDirectBodyState3D, r_hull: float) -> void:
	if not alive or not (occupied or absf(speed) > 1.0):
		return
	Sim.hit_scan()
	var xf: Transform3D = state.transform
	var me: Vector3 = xf.origin
	var span: float = absf(_hull_z[0]) + r_hull if not _hull_z.is_empty() else 4.0
	for i in Sim.hit_nodes.size():
		var n: Variant = Sim.hit_nodes[i]
		if n == self or not is_instance_valid(n):
			continue
		var far: float = span + float(Sim.hit_rad[i]) + 2.0
		if Sim.hit_pos[i].distance_squared_to(me) > far * far:
			continue
		if n is Tank:
			_bump_tank(state, n as Tank, r_hull)
		elif n is Aircraft:
			_bump_aircraft(state, n as Aircraft, r_hull)
		elif n is Walker:
			_bump_man(state, n as Node3D, r_hull)
	for j in Sim.man_nodes.size():
		var m: Variant = Sim.man_nodes[j]
		if is_instance_valid(m) and not (m is Walker) \
				and Sim.man_pos[j].distance_squared_to(me) < (span + 1.0) * (span + 1.0):
			_bump_man(state, m as Node3D, r_hull)

## Out of `push` (from the other towards here), and the closing speed along it
## taken off -- shared with `other` by mass, if it can move.
func _bump_apart(state: PhysicsDirectBodyState3D, push: Vector3, other: RigidBody3D, share: float) -> void:
	var nrm: Vector3 = Vector3(push.x, 0.0, push.z)
	if nrm.length_squared() < 1e-8:
		return
	var depth: float = nrm.length()
	nrm /= depth
	state.transform.origin += nrm * depth * share
	var v_other: Vector3 = other.linear_velocity if other != null else Vector3.ZERO
	var closing: float = (state.linear_velocity - v_other).dot(nrm)
	if closing >= 0.0:
		return
	var inv_me: float = 1.0 / maxf(mass, 1.0)
	var inv_o: float = 0.0 if other == null else 1.0 / maxf(other.mass, 1.0)
	var j: float = -(1.0 + BUMP_E) * closing / (inv_me + inv_o)
	state.linear_velocity += nrm * j * inv_me
	state.angular_velocity *= Vector3(1.0, 0.7, 1.0)
	if other != null:
		other.apply_central_impulse(-nrm * j)
	# a knock worth hearing, and worth a dent if it was hard
	var hit: float = -closing
	if hit > 3.0:
		Sfx.play_at(get_tree().current_scene, "thump", state.transform.origin, -6.0 + minf(hit, 12.0),
			randf_range(0.8, 1.1), 200.0)
		if hit > 8.0:
			take_hit((hit - 8.0) * 3.0 * (1.0 if is_civil() else 0.2), self)

func _bump_tank(state: PhysicsDirectBodyState3D, t: Tank, r_hull: float) -> void:
	if not t.alive and t._wreck_box >= 0:
		return                 # a burnt out hull is its own box already
	if t.hold != null:
		return
	t._hull_samples()
	var r2: float = t.hull_radius()
	var xf: Transform3D = state.transform
	var oxf: Transform3D = t.global_transform
	var best := Vector3.ZERO
	for lz in _hull_z:
		var sp: Vector3 = xf * Vector3(0.0, 0.0, lz)
		for oz in t._hull_z:
			var op: Vector3 = oxf * Vector3(0.0, 0.0, oz)
			var d := Vector2(sp.x - op.x, sp.z - op.z)
			if absf(sp.y - op.y) > 3.0:
				continue
			var gap: float = d.length()
			if gap < r_hull + r2 and gap > 1e-4:
				var p: Vector3 = Vector3(d.x, 0.0, d.y) / gap * (r_hull + r2 - gap)
				if p.length_squared() > best.length_squared():
					best = p
	if best == Vector3.ZERO:
		return
	if t._parked or t.freeze:
		t.unpark()
	# each out by its share of the overlap, the lighter the more
	var share: float = t.mass / (t.mass + mass)
	_bump_apart(state, best, t, share)
	t.global_position -= best * (1.0 - share)

func _bump_aircraft(state: PhysicsDirectBodyState3D, a: Aircraft, r_hull: float) -> void:
	# a transport with its ramp down is driven into, not off (`_try_hold`)
	if a.get("ramp_open") == true or not a.has_method("hull_distance"):
		return
	var xf: Transform3D = state.transform
	for lz in _hull_z:
		var sp: Vector3 = xf * Vector3(0.0, 0.0, lz) + xf.basis.y * 0.6
		var d: float = a.hull_distance(sp)
		if d >= r_hull:
			continue
		# out the way it came in: back along its own travel if it has any,
		# away from the aircraft's middle if not
		var away := Vector3(sp.x - a.global_position.x, 0.0, sp.z - a.global_position.z)
		var v := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
		if v.length() > 0.5:
			away = -v
		_bump_apart(state, away.normalized() * (r_hull - d), null, 1.0)
		return

func _bump_man(state: PhysicsDirectBodyState3D, m: Node3D, r_hull: float) -> void:
	if m.has_method("is_alive") and not m.is_alive():
		return
	if m.get("dead") == true:
		return
	var xf: Transform3D = state.transform
	var mp: Vector3 = m.global_position
	for lz in _hull_z:
		var sp: Vector3 = xf * Vector3(0.0, 0.0, lz)
		if mp.y < sp.y - 1.0 or mp.y > sp.y + 2.4:
			continue
		var d := Vector2(mp.x - sp.x, mp.z - sp.z)
		var reach: float = r_hull + 0.3
		if d.length() >= reach:
			continue
		var out: Vector2 = d.normalized() if d.length() > 1e-3 else Vector2(xf.basis.x.x, xf.basis.x.z)
		# he is shoved clear; hit at more than a jog, he is hurt by it
		var hit: float = absf(state.linear_velocity.dot(Vector3(-out.x, 0.0, -out.y)))
		m.global_position += Vector3(out.x, 0.0, out.y) * (reach - d.length())
		if "vel" in m:
			if hit > 8.0:
				# hit hard he goes the way the car was going, at nearly its
				# speed, and up off his feet: what he falls with (`Ragdoll`)
				m.set("vel", state.linear_velocity * 0.9 + Vector3(out.x, 0.0, out.y) * 2.0
					+ Vector3.UP * minf(hit * 0.2, 6.0))
			else:
				m.set("vel", (m.get("vel") as Vector3) + Vector3(out.x, 0.3, out.y) * hit * 0.6)
		if hit > 4.0 and m.has_method("take_hit") and not m.has_meta("bumped"):
			m.set_meta("bumped", true)
			get_tree().create_timer(0.6).timeout.connect(func() -> void:
				if is_instance_valid(m):
					m.remove_meta("bumped"))
			KillFeed.cause = "roadkill"
			m.take_hit((hit - 3.0) * 14.0, self)
			KillFeed.cause = ""
		return

func hull_radius() -> float:
	if is_civil():
		return 0.9
	return 1.15 if vclass() == "lav" else HULL_R

## How far the body origin sits above the ground with the vehicle stood on its
## own suspension. Every spawn used a flat 1.1 m, which for a launcher -- whose
## wheel centres are a tyre radius above its origin -- meant dropping it a metre
## onto its springs the instant it appeared. That drop is where the bouncing
## came from; put it down where it belongs and there is nothing to bounce.
func rest_height() -> float:
	if _road_wheels.is_empty():
		return 1.1
	var lift := 0.0
	for w in _road_wheels:
		lift = maxf(lift, float(w["r"]) - float(w["rest_y"]))
	# Static deflection: the N springs together hold mass*g at 2*k*x, and
	# k = mass*g*2.6/travel, so the hull settles travel/5.2 into its travel.
	return lift - _travel / 5.2

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if hold != null:
		return
	var _pt := Sim.prof_at()
	_forces_tank(state)
	Sim.prof_end(&"tank.forces", _pt)

func _forces_tank(state: PhysicsDirectBodyState3D) -> void:
	# A knocked out tank keeps its suspension. Skipping the whole physics step
	# because the crew is dead leaves nothing holding the hull up and the hulk
	# sinks through the terrain for ever: there is no world collision mesh, the
	# ground only exists because these wheels look it up.
	if not alive:
		in_throttle = 0.0      # nothing is driving a wreck; let it roll to a stop
		in_steer = 0.0
		in_brake = true
	var xf := state.transform
	var fwd := -xf.basis.z
	speed = state.linear_velocity.dot(fwd)
	if _geared:
		_gearbox(state.step)

	# Buildings. There is no world collision mesh -- the ground exists only
	# because the wheels look it up -- so a wall has to be pushed out of the
	# same way. Shove the hull clear along the shortest axis out of the
	# footprint and kill the part of the velocity that was driving into it,
	# which stops a tank climbing a tower block one frame at a time.
	# What gives way first. Thirty tonnes at a walking pace goes through a
	# garden wall, over a parked car and through a lamp post without noticing;
	# only what is built to stay -- a building, a container -- stops it.
	#
	# The hull is a row of circles down its length, not one round its middle:
	# a single circle of its half-width let the front three metres of a tank
	# into a wall before anything was touched, and a launcher twice that.
	_hull_samples()
	var r_hull: float = hull_radius()
	if absf(speed) > 1.2 and alive and not is_civil():
		var broke := 0
		for lz in _hull_z:
			var sp: Vector3 = xf * Vector3(0.0, 0.0, lz)
			broke += TownSet.crush(sp, r_hull, state.linear_velocity)
			if Scenery.current != null and is_instance_valid(Scenery.current):
				broke += Scenery.current.knock(sp, r_hull * 0.8, state.linear_velocity)
		if broke > 0:
			state.linear_velocity *= 0.93
	# Out through the nearest face, all of the way in one step. Taken back a
	# third of a metre a tick from the building's middle, a tank at road speed
	# was going in faster than it was being taken out, and a long wall sent it
	# sideways along itself rather than back off it.
	var moved := Vector3.ZERO
	var normal := Vector3.ZERO
	for _pass in 3:
		var worst := Vector3.ZERO
		for lz in _hull_z:
			var sp: Vector3 = xf * Vector3(0.0, 0.0, lz) + moved
			# up off the ground a little: a kerb is not a wall
			sp += xf.basis.y * 0.6
			var id: int = Obstacles.hit(sp, r_hull)
			if id >= 0 and (_flattens(id) or id == _wreck_box):
				id = -1
			if id >= 0:
				var push: Vector3 = Obstacles.push_out(id, sp, r_hull)
				if push.length_squared() > worst.length_squared():
					worst = push
			# hangars, fuel tanks and missile sites, which are kept apart
			var push_t: Vector3 = GroundTarget.push_out_any(sp, r_hull)
			if push_t.length_squared() > worst.length_squared():
				worst = push_t
		if worst == Vector3.ZERO:
			break
		moved += worst
		normal += worst.normalized()
	if moved != Vector3.ZERO:
		state.transform.origin += moved
		normal = normal.normalized()
		var into: float = state.linear_velocity.dot(normal)
		if into < 0.0:
			state.linear_velocity -= normal * into
		# and it does not spin itself further into the wall
		state.angular_velocity *= Vector3(1.0, 0.6, 1.0)
	_bump_others(state, r_hull)
	_parapets(state, xf)

	var contacts := 0
	var bottomed := 0.0
	var grip_sum := 0.0
	var grip_n := 0
	var k: float = mass * 9.81 * 2.6 / _travel
	# Damped as a hull on springs, not per imaginary wheel. The old figure was
	# 1.05*sqrt(k*m/N), which works out at about a fifth of critical on fourteen
	# wheels: the vehicle met the ground and then oscillated for several
	# seconds. The whole hull sees 2k and 2c (each of the N wheels carries 2/N
	# of the load), so the ratio that matters is c / sqrt(2*k*m) -- solve that
	# for c and the launcher settles onto its springs instead of pogoing off
	# them.
	var c: float = _damp * sqrt(2.0 * k * mass)
	# Shared out over the wheels this vehicle has, not over the seven-a-side
	# running gear of a tank. A launcher on six axles a side was having its
	# weight held up by fourteen imaginary wheels, four of which were not there.
	if _w_lp.size() != _road_wheels.size():
		_plan_wheels()
	var nw := _w_lp.size()
	var per: float = 2.0 / maxf(float(nw), 1.0)
	# A track's steer, eased off as the hull comes up to the rate its tracks
	# can turn it at (see the limit at the end): the differential pushed on
	# past it, and the excess went into a slide.
	var steer_k := 1.0
	if _skid:
		var lim0: float = _yaw_limit()
		var wy0: float = state.angular_velocity.y
		if signf(wy0) == -signf(in_steer) and absf(wy0) > lim0 * 0.7:
			steer_k = clampf(1.0 - (absf(wy0) - lim0 * 0.7) / (lim0 * 0.3), 0.0, 1.0)
	# Where the running gear is this step, and then the ground under all of it
	# in one ask. Separately that was a height, a normal and a surface per wheel
	# -- six crossings of the extension boundary apiece, eighty-four for a tank,
	# forty-five thousand a frame for a sector's garrison at 120 Hz.
	for i in nw:
		_w_wp[i] = xf * _w_lp[i]
	var gnd := Sim.wheel_ground(_w_wp, _w_r)
	# and a bridge deck under any wheel that is up at its level: the field
	# does not know about decks, so without this a tank that reached the
	# abutment drove off into the air and down to the valley floor
	if not Sim.roads.road_bridges.is_empty():
		for wi in _w_wp.size():
			var wq: Vector3 = _w_wp[wi]
			var deck: float = Sim.roads.bridge_floor(wq.x, wq.z, wq.y)
			if deck > gnd[wi * 5]:
				gnd[wi * 5] = deck
				gnd[wi * 5 + 1] = 0.0
				gnd[wi * 5 + 2] = 1.0
				gnd[wi * 5 + 3] = 0.0
				gnd[wi * 5 + 4] = 1.0
	for i in nw:
		var wp: Vector3 = _w_wp[i]
		var ground: float = gnd[i * 5]
		# and its own radius: a lorry tyre is not a road wheel, and testing a
		# 0.72 m wheel as though it were 0.42 m buried a third of every tyre in
		# the ground and dropped the chassis with it.
		var wr: float = _w_r[i]
		var comp: float = (ground + wr) - wp.y
		_w_comp[i] = clampf(comp, -_travel, _travel * 0.6)
		# through all of its travel: the bump stop, which is solid
		if comp > _travel:
			bottomed = maxf(bottomed, comp - _travel)
		if comp <= 0.0:
			continue
		contacts += 1
		comp = minf(comp, _travel)
		var n := Vector3(gnd[i * 5 + 1], gnd[i * 5 + 2], gnd[i * 5 + 3])
		var arm := wp - xf.origin
		var pv := state.linear_velocity + state.angular_velocity.cross(arm)
		var fn: float = maxf(k * comp - c * pv.dot(n), 0.0) * per
		fn = minf(fn, mass * 9.81 * 1.6)
		var f := n * fn
		var roll_dir := (fwd - n * fwd.dot(n)).normalized()
		# A wheeled vehicle points its front axle where it is going; only tracks
		# steer by dragging one side. Turning a lorry with a skid-steer command
		# is what made the launchers slew about like armour.
		if not _skid and _w_steer[i] != 0 and absf(_steer) > 0.0001:
			roll_dir = roll_dir.rotated(n, _steer)
		var lat_dir := n.cross(roll_dir).normalized()
		var grip: float = gnd[i * 5 + 4]
		grip_sum += grip
		grip_n += 1
		var mu_lat: float = _mu_lat * grip
		# A tyre gives up far less sideways than a track does before it bites:
		# stiff for anything on wheels, so what slip there is settles at once
		# instead of building into a slide.
		f += lat_dir * clampf(-pv.dot(lat_dir) * mass * 3.5,
			-mu_lat * fn, mu_lat * fn)
		var side_cmd: float = in_throttle
		if _skid:
			# Right is the LEFT track running on. This added the command to
			# the side it was asked for, which speeds up the right track for a
			# right turn and puts the nose to the left: every tracked vehicle
			# steered backwards, and the AI -- which gives the same command --
			# found its heading by going the long way round to it.
			side_cmd -= in_steer * _w_side[i] * 0.85 * steer_k
		side_cmd = clampf(side_cmd, -1.0, 1.0)
		var v_roll := pv.dot(roll_dir)
		# power limited tractive effort: strong off the mark, tailing off with
		# road speed the way a real drivetrain does
		var want: float = side_cmd * _top * lerpf(0.65, 1.0, clampf((grip - 0.45) / 0.55, 0.0, 1.0))
		var avail: float = minf(_drive_max, _power / maxf(absf(v_roll), 3.0)) * per
		var raw: float = (want - v_roll) * mass * 0.30
		# Braking is not limited by engine power. A skid steer turns by holding
		# the inside track back, and holding it back is a brake — it does not
		# ask the engine for anything. Clamping that side to the power-limited
		# tractive effort is why the heavy, under-powered pieces could not turn
		# at road speed however much lateral slip they were allowed: a 2S19 had
		# 55 kN of authority against the 117 kN the turn needed, and half of
		# what it needed was braking it was not being allowed to use.
		var cap: float = avail
		if raw * v_roll < 0.0:
			cap = maxf(avail, _brake_max * per)
		var drive: float = clampf(raw, -cap, cap)
		if _geared:
			# the gearbox's force, shared over the wheels (a whole vehicle's,
			# so a wheel's share is one in N, not the 2/N of the load)
			var share: float = 1.0 / maxf(float(nw), 1.0)
			var cap_v: float = _top * lerpf(0.65, 1.0, clampf((grip - 0.45) / 0.55, 0.0, 1.0))
			if absf(side_cmd) < 0.05:
				# off the throttle: the engine holding it back, not the brakes
				drive = -signf(v_roll) * minf(absf(v_roll) * mass * 0.4, mass * 0.7) * share
			elif side_cmd * v_roll < 0.0 and absf(v_roll) > 1.0:
				# the other way while it is still rolling: that is the brake pedal
				drive = clampf(-v_roll * mass * 2.0, -_brake_max * share, _brake_max * share)
			else:
				drive = (-1.0 if gear < 0 else 1.0) * _gear_f * share \
					* clampf((cap_v * (0.4 if gear < 0 else 1.0) - absf(v_roll)) / 2.0, 0.0, 1.0)
		drive -= signf(v_roll) * ROLL_RESIST * fn
		if in_brake:
			# nobody in it: the handbrake on, all of it
			var bk: float = _brake_max * per * (0.5 if occupied or ai else 1.0)
			drive = clampf(-v_roll * mass * 2.0, -bk, bk)
		var mu_roll: float = _mu_roll * grip
		drive = clampf(drive, -mu_roll * fn, mu_roll * fn)
		f += roll_dir * drive
		state.apply_force(f, arm)

	if grip_n > 0:
		_grip_avg = lerpf(_grip_avg, grip_sum / float(grip_n), clampf(state.step * 8.0, 0.0, 1.0))
	if _geared:
		_body_floor(state, xf, bottomed)

	# At rest: on the ground, nothing asked of it, and not going anywhere.
	if contacts > 0 and in_throttle == 0.0 and in_steer == 0.0 \
			and state.linear_velocity.length_squared() < 0.0025 \
			and state.angular_velocity.length_squared() < 0.0004:
		_rest_t += state.step
	else:
		_rest_t = 0.0
	if contacts == 0:
		return
	# resist the hull trying to spin up on its own. A wheeled vehicle gets very
	# little of this: what turns it is the front axle, and damping the yaw as
	# hard as a tank's simply cancelled the steering.
	state.apply_torque(-Vector3(0, state.angular_velocity.y, 0) * mass * _yaw_damp)
	# A tracked hull turns no faster than its tracks can hold it to. Left to
	# the differential, an Abrams at road speed spun up to a hundred degrees a
	# second: then the grip at either end went on resisting the spin and none
	# was left for the slide, and it went on sideways at seventy degrees to
	# where it pointed for two seconds after the sticks were let go. Held to a
	# neutral steer's rate standing, and to what its grip will turn at speed.
	if _skid:
		var lim: float = _yaw_limit()
		var wy: float = state.angular_velocity.y
		if absf(wy) > lim:
			state.apply_torque(Vector3(0, -(wy - signf(wy) * lim) * inertia.y * 30.0, 0))

## The fastest a tracked hull turns: a neutral steer's rate standing, and at
## speed what half its sideways grip will hold it to.
func _yaw_limit() -> float:
	return minf(deg_to_rad(32.0), _mu_lat * 0.5 * 9.81 / maxf(absf(speed), 0.1))


## How far this vehicle's search radar reaches, for the side's picture.
func radar_range() -> float:
	return float(VehicleSpec.KINDS[kind].get("radar", 0.0))

## Settled once in `setup`. It was read out of the table every time it was
## asked -- a dictionary lookup, a default and a string made from it -- and a
## vehicle asks it a dozen times a tick: the driver, the gunner, the turret
## drive and the hit test each want to know what kind of thing they are in.
var _cls := "mbt"
var _indirect := false
var _air_def := false
var _top := 18.0
var _power := 1.0

func vclass() -> String:
	return _cls

## How much `n` matters to a crew in armour, as a multiple of its nearness. It
## was the nearest thing in reach, whatever it was: a gun turned on a rifleman
## across the street while the tank behind him laid on it. First what kills
## armour -- other armour, a man with a tube, a helicopter -- then what kills
## aircraft, then the rest. What the crew cannot hurt is never asked about.
static func threat_to_armour(n: Variant) -> float:
	if n is Tank:
		var c: String = (n as Tank).vclass()
		if c in ["mbt", "ifv"]:
			return 3.0
		if c in ["spaag", "sam"]:
			return 2.0
		return 1.3 if c == "lav" else 1.0
	if n is Helicopter:
		return 3.0
	if n is Aircraft:
		return 2.0
	if n is Soldier:
		var l: String = (n as Soldier).launcher
		if l == "law":
			return 3.0
		if l != "":
			return 2.0
	return 1.0

## The same for a crew in the air: what can bring it down first -- the air
## defence, a man with a missile, an aircraft that fights other aircraft --
## then what kills armour, then the rest.
static func threat_to_aircraft(n: Variant) -> float:
	if n is Tank:
		var c: String = (n as Tank).vclass()
		if c in ["spaag", "sam"]:
			return 3.0
		if c in ["mbt", "ifv"]:
			return 2.0
		return 1.0
	if n is Aircraft:
		return 3.0
	if n is Soldier:
		var l: String = (n as Soldier).launcher
		if l == "stinger":
			return 3.0
		if l == "law":
			return 2.0
	return 1.0

## A multiple launcher ripples its pod; a howitzer loads one round at a time.
## What this vehicle can shoot with, in selection order.
## A car out of the street: no gun, no armour, nothing to lay.
func is_civil() -> bool:
	return bool(VehicleSpec.KINDS.get(kind, {}).get("civil", false))

## Slow enough to get out of. At road speed he was put down by where it had
## been and it went on up the street without him.
func may_get_out() -> bool:
	return absf(speed) < 3.0 or not alive or crew_dead

## Whether there is a commander's sight to look through (O): not in a car.
func has_sight() -> bool:
	return not is_civil()

## Where the driver's eyes are, in the body's frame: a car's P view is from
## there rather than down a gun sight it does not have (`TankModel`).
var eye_local := Vector3.ZERO

func weapons() -> PackedStringArray:
	if is_civil():
		return PackedStringArray(["none"])
	# A patrol vehicle has one weapon and it is the thing on the roof.
	if vclass() == "lav":
		return PackedStringArray(["mg"])
	if vclass() == "asat":
		return PackedStringArray(["asat"])
	if vclass() == "sam":
		return PackedStringArray(["sam"])
	if vclass() == "spaag":
		# Gun AND missile, the way a Pantsir or an M-SHORAD actually is: the
		# cannon for what is close and the rounds for what is not.
		return PackedStringArray(["aa", "sam"])
	if vclass() == "ifv":
		return PackedStringArray(["cannon", "coax"])
	# A launcher carries rounds, not a barrel. Both fell through to "main" and
	# were labelled MAIN GUN on the bridge readout and the commander's sight --
	# a gun on a vehicle that has none.
	if vclass() == "tel":
		return PackedStringArray(["missile"])
	if vclass() == "mlrs":
		return PackedStringArray(["rockets"])
	var w := PackedStringArray(["main"])
	if vclass() == "mbt":
		w.append("coax")
	return w

## A machine gun alongside the main armament: the coaxial on a tank or a
## fighting vehicle. Not the patrol car's roof gun, which is its main weapon and
## is already on the trigger.
func has_coax() -> bool:
	return weapons().has("coax")

func current_weapon() -> String:
	var w := weapons()
	return w[clampi(sel_weapon, 0, w.size() - 1)]

func weapon_label() -> String:
	match current_weapon():
		"mg":
			return "HEAVY MG"
		"asat":
			return "ASAT  %d IN THE TUBE" % rounds_left
		"sam":
			# A battery's rounds are its magazine; a gun vehicle's missiles are
			# counted apart from its cannon.
			if vclass() == "spaag":
				return "SHORT RANGE SAM  %d LEFT" % sam_left
			return "SAM  %d ON THE RAILS" % rounds_left
		"aa":
			return "AA CANNON"
		"cannon":
			return "AUTOCANNON"
		"coax":
			return "COAXIAL"
		"missile":
			return "%s  %d ON THE ERECTOR" % [
				String(VehicleSpec.KINDS[kind].get("missile", "missile")).to_upper(), rounds_left]
		"rockets":
			return "ROCKETS  %d IN THE POD" % rounds_left
		"none":
			return "UNARMED"
		_:
			return "MAIN GUN"

func set_weapon(i: int) -> void:
	var w := weapons()
	if i < 0 or i >= w.size() or i == sel_weapon:
		return
	sel_weapon = i
	Sim.report(weapon_label(), Sim.Ev.INFO)

func cycle_weapon() -> void:
	set_weapon((sel_weapon + 1) % weapons().size())

func is_ripple() -> bool:
	return int(VehicleSpec.KINDS[kind].get("salvo", 1)) > 1

## Pieces that are laid by bearing and range rather than pointed at what they
## are shooting. A light vehicle's machine gun is neither of those: it is aimed
## down the barrel, and treating it as artillery gave a Humvee a fire mission
## page and a forty degree quadrant elevation.
func is_indirect() -> bool:
	return _indirect

## Vehicles whose whole job is shooting at aircraft. They elevate much higher
## than a tank, they lead a fast crossing target, and their AI looks up rather
## than along.
func is_air_defence() -> bool:
	return _air_def

## March the barrel line onto the ground: where the crosshair is pointing. The
## march samples the height field a hundred times, so the answer is cached for a
## few frames rather than recomputed for the HUD and the gun separately.
func ground_aim() -> Vector3:
	# The march down the height field is expensive, so the answer is cached for
	# a few frames -- but the cache has to know what it was computed FROM.
	# Keyed on time alone, designating a target on the map and pressing fire in
	# the same breath laid the tubes on the new bearing and sent the rounds to
	# the old one, kilometres away.
	var key := Vector3(aim_yaw, arty_range, aim_pitch)
	var now := Time.get_ticks_msec()
	if now - _aim_cache_t < 100 and _aim_cache != Vector3.ZERO \
			and key.is_equal_approx(_aim_cache_key) \
			and map_target.is_equal_approx(_aim_cache_map):
		return _aim_cache
	_aim_cache_t = now
	_aim_cache_key = key
	_aim_cache_map = map_target
	_aim_cache = _ground_aim_now()
	return _aim_cache

func _ground_aim_now() -> Vector3:
	if map_target != Vector3.INF:
		return map_target
	var origin: Vector3 = _turret.global_position
	if is_indirect():
		# bearing and range: the wheel or the stick sets how far out to drop them
		var flat := Vector3(sin(aim_yaw), 0.0, -cos(aim_yaw)).normalized()
		var p := origin + flat * arty_range
		return Vector3(p.x, Sim.height_at(p.x, p.z), p.z)
	var dir := Vector3(sin(aim_yaw), tan(clampf(-aim_pitch, -1.2, -0.02)), -cos(aim_yaw)).normalized()
	var t := 15.0
	while t < 26000.0:
		var q := origin + dir * t
		if q.y <= Sim.height_at(q.x, q.z):
			return Vector3(q.x, Sim.height_at(q.x, q.z), q.z)
		t += maxf(t * 0.05, 12.0)
	return Vector3.INF

## Firing solution onto a ground point. Real artillery does not use the lofted
## root of the ballistic equation - that gives near vertical mortar arcs - it
## picks a propelling charge so the piece sits at a sensible quadrant elevation.
## So: hold about 40 degrees and solve for the velocity, and only flatten out at
## full charge when the target is beyond that.
const ARTY_QE := 40.0

## What the air takes off this piece's round per metre: see `Ballistics`. A
## rocket is boosted for much of its flight, so it loses less than a shell.
##
## Lighter than a real 155 mm round's, on purpose: at a real one's the guns
## would lose a third of the reach the game gives them. This still costs a
## shell a few kilometres at full range, and still has to be aimed for.
func shell_drag() -> float:
	return 0.000005 if is_ripple() else 0.00001

## The last solution, and what it was for. The HUD, the laying, the lay check
## and the trigger all ask for it every frame, and against the full flight
## model a solution is a few dozen flights of the round.
var _sol: Dictionary = {}
var _sol_for := Vector4.INF
var _sol_from := Vector3.INF
var _sol_t := 0

func fire_solution(target: Vector3, v_max: float) -> Dictionary:
	var origin: Vector3 = _muzzle.global_position
	var key := Vector4(roundf(target.x), roundf(target.y), roundf(target.z), v_max)
	if key == _sol_for and origin.distance_to(_sol_from) < 1.5 \
			and Time.get_ticks_msec() - _sol_t < 500:
		return _sol
	_sol = _solve(origin, target, v_max)
	_sol_for = key
	_sol_from = origin
	_sol_t = Time.get_ticks_msec()
	return _sol

## The vacuum answer first -- the quadrant elevation on a reduced charge if it
## reaches, full charge on the low angle if not -- and then the same corrected
## against the round's real flight: the air, the planet's curve and its turn.
## The correction comes back as a bearing as well as an elevation, because over
## twenty kilometres the turn alone puts a round a long way to one side.
func _solve(origin: Vector3, target: Vector3, v_max: float) -> Dictionary:
	var d := Vector2(target.x - origin.x, target.z - origin.z).length()
	var dy := target.y - origin.y
	var g := 9.81
	if d < 60.0:
		return {}
	var k := shell_drag()
	var el := deg_to_rad(ARTY_QE)
	var denom := 2.0 * (d * tan(el) - dy)
	if denom > 0.0:
		var need := d / cos(el) * sqrt(g / denom)
		if need <= v_max:
			var r: Dictionary = Ballistics.solve_charge(origin, target, el, need, v_max, k)
			if not r.is_empty():
				return {"elev": el, "speed": float(r["speed"]), "yaw": float(r["yaw"]),
					"tof": float(r["tof"]), "range": d, "charge": float(r["speed"]) / v_max}
	# beyond the 40 degree arc: full charge on the low angle solution
	var root := v_max * v_max * v_max * v_max - g * (g * d * d + 2.0 * dy * v_max * v_max)
	if root < 0.0:
		return {}
	var low := atan((v_max * v_max - sqrt(root)) / (g * d))
	var flat := Vector2(target.x - origin.x, target.z - origin.z) / d
	var guess := Vector3(flat.x * cos(low), sin(low), flat.y * cos(low))
	var s: Dictionary = Ballistics.solve(origin, target, v_max, k, guess)
	if s.is_empty():
		return {}
	var dirv: Vector3 = s["dir"]
	return {"elev": asin(clampf(dirv.y, -1.0, 1.0)), "speed": v_max,
		"yaw": atan2(dirv.x, -dirv.z), "tof": float(s["tof"]), "range": d, "charge": 1.0}

func aim_at(point: Vector3) -> void:
	var to := point - _turret.global_position
	turret_yaw = atan2(to.x, -to.z)
	var flat := Vector2(to.x, to.z).length()
	turret_pitch = atan2(to.y, maxf(flat, 0.1))

func fire_main(world: Node) -> bool:
	if is_civil():
		return false
	var kd: Dictionary = VehicleSpec.KINDS[kind]
	if vclass() == "lav":
		# There is no breech to reload: pulling the trigger runs the roof gun.
		return fire_coax(world)
	if _gun_cd > 0.0 or not alive:
		return false
	# Before the cannon, not after it. The gun rule below takes every spaag and
	# returns, so with this underneath it selecting the missiles changed the
	# readout and nothing else: the trigger still fired the cannon.
	if vclass() == "spaag" and current_weapon() == "sam":
		return launchers.fire_shorad(world, kd)
	# An autocannon and an anti-aircraft gun are the same thing as far as this
	# is concerned: a fast shell, a small burst, and a fuse that goes off near
	# whatever it passes. Neither is a main gun and neither is artillery.
	if vclass() == "ifv" or vclass() == "spaag":
		_gun_cd = float(kd["reload"])
		var adir := -_muzzle.global_transform.basis.z
		var spread: float = 0.004 if vclass() == "ifv" else 0.006
		adir = (adir + Vector3(randf_range(-spread, spread),
			randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		Effects.tracer(world, _muzzle.global_position - adir * 1.5,
			adir * float(kd["muzzle"]) + linear_velocity, self,
			float(kd["gun"]), team, float(kd.get("blast", 3.0)) * 0.4)
		Effects.muzzle_flash(world, _muzzle.global_position - adir * 1.2, adir, 1.7)
		shots_main += 1
		# Its own clip, not "gun": the gun clip is a looping buzzsaw meant to be
		# started and stopped, and firing it as a one-shot sixteen times a
		# second stacks up loops that never end. A shell leaving an autocannon
		# is a discrete thump, and a heavier one than the coaxial beside it.
		Sfx.play_at(world, "autocannon", _muzzle.global_position, -3.0,
			randf_range(0.94, 1.06), 2400.0)
		return true
	if vclass() == "sam":
		return launchers.fire_sam(world, kd)
	if vclass() == "asat":
		return launchers.fire_asat(world, kd)
	if vclass() == "tel":
		if rounds_left <= 0:
			return false
		return launchers.fire_tel(world, kd)
	if is_indirect():
		# Wait until the launcher is actually laid. The solution is worked out
		# the instant you designate, but the traverse takes 0.9 rad/s and the
		# elevation longer, so firing straight away sent rockets off the correct
		# bearing while the tubes were still pointing somewhere else entirely.
		# tight, because at six kilometres a degree of quadrant elevation is
		# nearly forty metres of range and the tubes are now the launch axis
		var off := lay_error()
		if off > 0.006:
			laying = true
			return false
		laying = false
		if rounds_left <= 0:
			if int(kd.get("salvo", 1)) <= 1:
				# a gun, not a rack: the loader is already working and pulling
				# the trigger again must not send him back to the start
				return false
			# pod empty: the crew reloads the whole rack before anything else
			_gun_cd = float(kd["reload"])
			rounds_left = int(kd.get("salvo", 1))
			return false
		var pod: int = int(kd.get("salvo", 1))
		_gun_cd = float(kd.get("ripple", 0.55)) if pod > 1 else float(kd["reload"])
		_fire_indirect(world, kd)
		return true
	_gun_cd = float(kd["reload"])
	_lob(world, -_muzzle.global_transform.basis.z * float(kd["muzzle"]),
		float(kd["gun"]), float(kd["blast"]), 3.4)
	unpark()                    # a frozen hull would not rock to its own gun
	apply_central_impulse(_muzzle.global_transform.basis.z * 34000.0)
	return true

## How far the piece still is from the bearing and elevation it needs, in
## radians: the worst of the two axes. Zero means it is laid and may fire.
## How far up the canister goes, 0 stowed to 1 vertical, and how fast. Four
## seconds to erect is about what a real one takes.
const ERECT_ANGLE := deg_to_rad(86.0)
const ERECT_RATE := 0.25
## A battery raises its rails in a few seconds — it is answering an aeroplane,
## not preparing a strategic launch.
const SAM_ERECT_RATE := 0.55
var _erect := 0.0
## A unit locked from the map, rather than a patch of ground. A hypersonic given
## a coordinate arrives where the target *was*; given the target it arrives
## where it is.
var map_lock: Node = null
## Extra aiming points for a round that carries more than one warhead.
##
## A MIRV bus is independently targetable -- that is what the letters stand for
## -- and until now every warhead it carried was thrown at one footprint round a
## single mark. Shift and right click on the map adds a point to this list, and
## the bus hands one to each warhead as it opens. Empty means the old behaviour:
## spread the load over the footprint at the primary mark.
var mirv_marks: Array = []

## How far the piece still is from the bearing and elevation it needs, in
## radians: the worst of the two axes. Zero means it is laid and may fire.
func lay_error() -> float:
	# A launcher has nothing to lay. The round turns onto the bearing itself
	# once it is off the rail, so the erector never slews -- and asking it how
	# far its turret is from the target bearing therefore never returned zero,
	# and the launcher sat there "laying" for ever. What it is actually waiting
	# for is the canister to finish coming up.
	if vclass() == "tel":
		return (1.0 - _erect) * PI
	var aim := ground_aim()
	if aim == Vector3.INF:
		return PI
	var sol := fire_solution(aim, float(VehicleSpec.KINDS[kind]["muzzle"]))
	if sol.is_empty():
		return PI
	var want_yaw: float = float(sol["yaw"]) if sol.has("yaw") \
		else atan2(aim.x - global_position.x, -(aim.z - global_position.z))
	var yaw_off := absf(wrapf(-want_yaw - (rotation.y + _turret.rotation.y), -PI, PI))
	var max_el: float = deg_to_rad(70.0) if vclass() != "mbt" else deg_to_rad(20.0)
	var want_el: float = clampf(float(sol["elev"]), deg_to_rad(-9.0), max_el)
	return maxf(yaw_off, absf(want_el - _mantlet.rotation.x))

## Howitzers and rocket launchers arc onto wherever the barrel is pointing.
func _fire_indirect(world: Node, kd: Dictionary) -> bool:
	var aim := ground_aim()
	if aim == Vector3.INF:
		return false
	var sol := fire_solution(aim, float(kd["muzzle"]))
	if sol.is_empty():
		return false
	# Straight out of the tubes. The lay check has already established that the
	# barrels are pointing at the solution, so using their actual axis is both
	# the correct direction and the one the player is looking at -- a round that
	# leaves on a computed bearing while the tubes point somewhere else is the
	# thing that looks wrong however good the fall of shot is.
	var origin: Vector3 = _muzzle.global_position
	var el: float = sol["elev"]
	var tube := (-_muzzle.global_transform.basis.z).normalized()
	var flat := Vector2(aim.x - origin.x, aim.z - origin.z)
	var dir := Vector3(flat.x, 0, flat.y).normalized()
	if sol.has("yaw"):
		dir = Vector3(sin(float(sol["yaw"])), 0.0, -cos(float(sol["yaw"])))
	if Sim.debug_weapons:
		# the tubes and the ballistics must agree, or the round leaves in a
		# direction the player can see is wrong however good the impact is
		print("[lay] el sol %.2f tube %.2f | bearing sol %.2f tube %.2f" % [
			rad_to_deg(el), rad_to_deg(asin(clampf(tube.y, -1.0, 1.0))),
			rad_to_deg(atan2(dir.x, -dir.z)), rad_to_deg(atan2(tube.x, -tube.z))])
	var launch := (dir * cos(el) + Vector3.UP * sin(el)) * float(sol["speed"])
	var salvo: int = int(kd.get("salvo", 1))

	last_solution = {"range": sol["range"], "elev": rad_to_deg(el),
		"salvo": rounds_left, "tof": sol["tof"], "charge": sol["charge"]}
	# One round per trigger press. Holding the trigger walks the rest of the pod
	# out at the ripple rate, so a fire mission is yours to place rather than an
	# all or nothing dump of everything on the rails.
	var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4),
		randf_range(-1.0, 1.0)) * (4.0 if salvo > 1 else 0.35)
	# an indirect round climbs away over its own battery, so it needs room
	_lob(world, launch + spread, float(kd["gun"]), float(kd["blast"]),
		2.2 if salvo > 1 else 4.2, aim, 90.0, salvo > 1)
	rounds_left = maxi(rounds_left - 1, 0)
	return true

func _lob(world: Node, vel: Vector3, dmg: float, blast: float, flash: float,
		aim := Vector3.INF, arm := 12.0, as_rocket := false) -> void:
	var shell := GunShell.new()
	shell.arm_dist = arm
	shell.rocket = as_rocket
	shell.drag = shell_drag()
	if aim != Vector3.INF:
		shell.set_meta("aim", aim)
		shell.set_meta("origin", global_position)
	shell.vel = vel + linear_velocity
	shell.damage = dmg
	shell.blast = blast
	shell.shooter = self
	shell.team = team
	world.add_child(shell)
	shell.global_position = _muzzle.global_position
	Effects.muzzle_flash(world, _muzzle.global_position, vel.normalized(), flash)
	Effects.dust(world, _muzzle.global_position, 4.5)
	Sfx.play_at(world, "boom", _muzzle.global_position, -2.0, 0.7, 4000.0)
	# The weapon camera can ride this too. Only launchers announced their rounds,
	# so a rocket battery -- the one thing whose whole point is watching where
	# the salvo lands -- was the one thing you could not follow.
	store_released.emit(shell)

## Rounds fired, main gun and machine gun, counted so a client in a session
## can draw each one: see `ghost_fire`.
var shots_main := 0
var shots_coax := 0

## A picture of a vehicle simulated on another machine: moved by the network
## on the physics tick, not driven, not falling, and not boardable.
func make_picture() -> void:
	ai = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	gravity_scale = 0.0
	remove_from_group("boardable")

## A picture of a vehicle the host is driving fired: the same round from the
## same muzzle -- flash, report, streak, burst -- hurting nothing. Whatever it
## hit was hit on the host, and that comes over on its own. Without this a
## client was shot at by armour that never visibly fired, and its men died to
## shells nobody could see coming.
func ghost_fire(world: Node, main: bool) -> void:
	if not alive or _muzzle == null or not is_inside_tree():
		return
	var kd: Dictionary = VehicleSpec.KINDS[kind]
	var dir := -_muzzle.global_transform.basis.z
	if not main or vclass() == "lav":
		var port: Vector3 = _muzzle.global_position - dir * 1.5
		match vclass():
			"ifv":
				port = _mantlet.global_transform * Vector3(0.15, 0.0, -0.66)
			"mbt":
				port = _mantlet.global_transform * Vector3(0.36, 0.0, -0.84)
		var r := Effects.mg_round(world, port, dir * float(kd.get("muzzle", 900.0)), null, 0.0, team)
		if r != null:
			r.harmless = true
		Effects.muzzle_flash(world, port + dir * 0.2, dir, 0.35)
		Sfx.play_at(world, "mg", port, -8.0,
			randf_range(0.78, 0.84) if vclass() == "lav" else randf_range(0.96, 1.06), 700.0)
		return
	if vclass() == "ifv" or vclass() == "spaag":
		var t := Effects.tracer(world, _muzzle.global_position - dir * 1.5,
			dir * float(kd["muzzle"]), null, 0.0, team, float(kd.get("blast", 3.0)) * 0.4)
		if t != null:
			t.harmless = true
		Effects.muzzle_flash(world, _muzzle.global_position - dir * 1.2, dir, 1.7)
		Sfx.play_at(world, "autocannon", _muzzle.global_position, -3.0,
			randf_range(0.94, 1.06), 2400.0)
		return
	# A main gun's shell, a rocket and a missile are not counted here: each is
	# sent as it leaves, with where it is going (`NetLaunches.share`).

func fire_coax(world: Node) -> bool:
	if _coax_cd > 0.0 or not alive or is_civil():
		return false
	var kd: Dictionary = VehicleSpec.KINDS[kind]
	# A .50 on a ring mount is slower and hits harder than a tank's coax.
	_coax_cd = float(kd.get("mg_rate", 0.09))
	var spread: float = 0.006 if vclass() != "lav" else 0.009
	var dir := -_muzzle.global_transform.basis.z
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread),
		randf_range(-spread, spread))).normalized()
	# From its own port. It left the main gun's muzzle with the main gun's
	# streak and the main gun's report, so on a fighting vehicle there was no
	# telling which of the two was firing.
	var port: Vector3 = _muzzle.global_position - dir * 1.5
	match vclass():
		"ifv":
			port = _mantlet.global_transform * Vector3(0.15, 0.0, -0.66)
		"mbt":
			port = _mantlet.global_transform * Vector3(0.36, 0.0, -0.84)
	Effects.mg_round(world, port,
		dir * float(kd.get("muzzle", 900.0)) + linear_velocity,
		self, float(kd.get("mg_damage", 26.0)), team)
	shots_coax += 1
	Effects.muzzle_flash(world, port + dir * 0.2, dir, 0.35)
	# The roof gun on a patrol car is a .50: the same rattle, lower and slower.
	Sfx.play_at(world, "mg", port, -8.0,
		randf_range(0.78, 0.84) if vclass() == "lav" else randf_range(0.96, 1.06), 700.0)
	return true

func hit_radius() -> float:
	return 1.8 if vclass() == "lav" else 3.4

func is_alive() -> bool:
	return alive and not crew_dead

# ------------------------------------------------------------- in a hold
## A light vehicle driven up a transport's open ramp goes into its hold the
## way a man walking up it does (`Walker.enter_frame`): it stops being a
## body on springs on the ground -- there is no ground in there for its
## wheels to find, and the ramp was never anything to them -- and becomes a
## part of the aircraft, driven in the hold's own frame, up the ramp and
## along the floor, carried wherever the aircraft goes, until it is driven
## back out down the ramp.
var hold: Node3D = null
var hold_owner: Node = null
var _h_speed := 0.0
var _h_yaw := 0.0
## Where it is on the hold floor, in the hold's frame. Kept here and written
## to the node, never read back from it: a body's world position from the
## physics server overwrote it when the aircraft moved under it.
var _h_pos := Vector3.ZERO
## How fast it is driven in there, and how quickly it gets up to it.
const HOLD_TOP := 5.0
const HOLD_ACCEL := 3.5

## Whether it is small enough to go up a ramp at all: a patrol vehicle or a
## quad bike, not a tank.
func fits_hold() -> bool:
	return vclass() == "lav"

func _size() -> Vector3:
	var ch: Dictionary = VehicleSpec.KINDS[kind].get("chassis", {})
	return Vector3(float(ch.get("wide", 2.2)), float(ch.get("tall", 1.4)), float(ch.get("len", 4.9)))

## Driving onto the foot of an open ramp, toward the hold: aboard.
func _try_hold() -> void:
	if not fits_hold() or not alive or not (occupied or scripted):
		return
	var sz: Vector3 = _size()
	var fwd: Vector3 = -global_transform.basis.z
	for n in get_tree().get_nodes_in_group("holds"):
		if not is_instance_valid(n) or not n.get("ramp_open") or float(n.get("ramp_anim")) < 0.95:
			continue
		if (n as Node3D).global_position.distance_squared_to(global_position) > 900.0:
			continue
		var h: Node3D = n.hold_node()
		if h == null:
			continue
		var half: Vector3 = h.get_meta("half", Vector3(2.0, 2.2, 6.0))
		var run: float = float(h.get_meta("ramp_len", half.z * 0.62))
		var inv := h.global_transform.affine_inverse()
		var lp: Vector3 = inv * global_position
		var lv: Vector3 = h.global_transform.basis.inverse() * linear_velocity
		# its middle within half its length of the foot of the ramp, moving in
		if lp.z > half.z + run + sz.z * 0.5 or lp.z < half.z + run - sz.z * 0.5 or lv.z > -0.3:
			continue
		var tilt: float = Walker._ramp_tilt(h, float(n.get("ramp_anim")))
		var foot_y: float = -run * tan(tilt)
		if absf(lp.y - foot_y) > 0.9:
			continue
		# The drawn deck follows the tail's taper to a strip at its end; a
		# vehicle goes up it if it fits where the ramp meets the floor.
		if absf(lp.x) + sz.x * 0.5 > _ramp_room(h, half):
			continue
		var lf: Vector3 = h.global_transform.basis.inverse() * fwd
		_enter_hold(h, n, lf, lv)
		return

func _enter_hold(h: Node3D, owner_n: Node, lf: Vector3, lv: Vector3) -> void:
	unpark()
	_h_yaw = atan2(-lf.x, -lf.z)
	_h_speed = lv.dot(Vector3(-sin(_h_yaw), 0.0, -cos(_h_yaw)))
	# Static, not kinematic: a kinematic body is moved by the physics server,
	# which put it back where it had been in the world every step while the
	# aircraft carried it somewhere else.
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	reparent(h, true)
	hold = h
	hold_owner = owner_n
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_h_pos = Vector3(position.x, 0.0, position.z)
	_place_in_hold(_h_pos)
	if occupied:
		Sim.report("in the hold — drive back down the ramp to get out", Sim.Ev.INFO)

## Whether, standing at `p` heading `yaw` in the hold's frame, any part of
## its footprint is inside one of the crates bolted to the floor.
func _hits_cargo(p: Vector3, yaw: float) -> bool:
	if hold == null:
		return false
	var crates: Array = hold.get_meta("crates", [])
	if crates.is_empty():
		return false
	var sz: Vector3 = _size()
	var b := Basis(Vector3.UP, yaw)
	for ix in [-1.0, 0.0, 1.0]:
		for iz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if ix == 0.0 and absf(iz) < 0.6:
				continue
			var q: Vector3 = p + b * Vector3(float(ix) * sz.x * 0.5, 0.0, float(iz) * sz.z * 0.5)
			for c in crates:
				var at: Vector3 = c[0]
				var cs: Vector3 = c[1]
				if absf(q.x - at.x) < cs.x * 0.5 + 0.05 and absf(q.z - at.z) < cs.z * 0.5 + 0.05:
					return true
	return false

## How far either side of the middle a vehicle can be on the ramp: the
## width where it meets the floor of the hold.
func _ramp_room(h: Node3D, half: Vector3) -> float:
	return Walker._ramp_half(h, 0.0, half.x * 0.85) + 0.3

## The floor of the hold under `z` in its frame: flat inside, then down the
## ramp to its foot, and level beyond that.
func _hold_floor(z: float, half: Vector3) -> float:
	if z <= half.z:
		return 0.0
	var run: float = float(hold.get_meta("ramp_len", half.z * 0.62))
	var tilt: float = Walker._ramp_tilt(hold, float(hold_owner.get("ramp_anim"))) \
		if is_instance_valid(hold_owner) else 0.0
	return -minf(z - half.z, run) * tan(tilt)

## On the floor at `p` (hold frame), heading `_h_yaw`, pitched to the slope
## between its axles.
func _place_in_hold(p: Vector3) -> void:
	var half: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	var fwd := Vector3(-sin(_h_yaw), 0.0, -cos(_h_yaw))
	var hb: float = _wheelbase * 0.5
	var hf: float = _hold_floor(p.z + fwd.z * hb, half)
	var hr: float = _hold_floor(p.z - fwd.z * hb, half)
	var pitch: float = atan2(hf - hr, _wheelbase)
	transform = Transform3D(Basis(Vector3.UP, _h_yaw) * Basis(Vector3.RIGHT, pitch),
		Vector3(p.x, (hf + hr) * 0.5, p.z))

func _tick_in_hold(delta: float) -> void:
	if not is_instance_valid(hold) or not is_instance_valid(hold_owner):
		_leave_hold()
		return
	var half: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	var run: float = float(hold.get_meta("ramp_len", half.z * 0.62))
	var ramp_open: bool = bool(hold_owner.get("ramp_open"))
	var sz: Vector3 = _size()
	var thr: float = in_throttle if (alive and not crew_dead) else 0.0
	if in_brake or thr == 0.0:
		_h_speed = move_toward(_h_speed, 0.0, (9.0 if in_brake else 2.5) * delta)
	if thr != 0.0:
		_h_speed = move_toward(_h_speed, thr * HOLD_TOP, HOLD_ACCEL * delta)
	_h_yaw -= _h_speed * tan(in_steer * _max_steer) / maxf(_wheelbase, 0.5) * delta
	var yaw_was: float = _h_yaw
	var fwd := Vector3(-sin(_h_yaw), 0.0, -cos(_h_yaw))
	var p: Vector3 = _h_pos + fwd * _h_speed * delta
	p.y = 0.0
	# the cargo strapped down in there: it stops where it touches
	if _hits_cargo(p, _h_yaw):
		p = _h_pos
		_h_yaw = yaw_was
		_h_speed = 0.0
	# the walls of the hold, and the narrower ramp
	var lim: float = half.x - sz.x * 0.5 - 0.08
	if p.z > half.z:
		lim = minf(lim, _ramp_room(hold, half) - sz.x * 0.5)
	p.x = clampf(p.x, -maxf(lim, 0.0), maxf(lim, 0.0))
	# the front bulkhead, and the ramp door if it has been shut on it
	var z_min: float = -half.z + sz.z * 0.5
	var z_max: float = (half.z + run + sz.z) if ramp_open else (half.z - sz.z * 0.5)
	if p.z < z_min or p.z > z_max:
		p.z = clampf(p.z, z_min, z_max)
		_h_speed = 0.0
	_h_pos = p
	_place_in_hold(p)
	speed = _h_speed
	# off the foot of the ramp and moving away: back on the ground
	if ramp_open and p.z > half.z + run + sz.z * 0.5 + 0.3 and _h_speed * fwd.z > 0.0:
		_leave_hold()

## Back into the world, on its springs, with the aircraft's speed and its own.
func _leave_hold() -> void:
	if hold == null:
		return
	var carry := Vector3.ZERO
	if is_instance_valid(hold_owner) and "linear_velocity" in hold_owner:
		carry = hold_owner.get("linear_velocity")
	var fwd: Vector3 = -global_transform.basis.z
	reparent(get_tree().current_scene, true)
	# upright, facing the way it was
	var yaw_w: float = atan2(-fwd.x, -fwd.z)
	global_transform = Transform3D(Basis(Vector3.UP, yaw_w), global_position + Vector3(0, 0.05, 0))
	hold = null
	hold_owner = null
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	freeze = false
	linear_velocity = carry + Vector3(fwd.x, 0.0, fwd.z).normalized() * _h_speed
	angular_velocity = Vector3.ZERO
	_rest_t = 0.0

## Inside, the camera stays inside: behind and above it, held within the
## walls. Eleven metres back, as outside, put it through the fuselage.
func _hold_camera(delta: float) -> void:
	var half: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	var back := Vector3(sin(_h_yaw), 0.0, cos(_h_yaw))
	var lp: Vector3 = _h_pos + back * 3.6 + Vector3(0, 1.9, 0)
	lp.x = clampf(lp.x, -half.x + 0.3, half.x - 0.3)
	lp.y = minf(lp.y, half.y - 0.3)
	lp.z = clampf(lp.z, -half.z + 0.3, half.z + float(hold.get_meta("ramp_len", half.z * 0.62)))
	var want: Vector3 = hold.global_transform * lp
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 8.0, 0, 1))
	cam.look_at(hold.global_transform * (_h_pos + Vector3(0, 0.8, 0)), hold.global_transform.basis.y)
	cam.fov = lerpf(cam.fov, 72.0, clampf(delta * 6.0, 0, 1))

# ------------------------------------------------------------------ crew
## Whoever is driving it, seen through its windows: {node, alive}. Built by
## `TankModel` for a closed cab; shown while anybody is in it.
var crew: Array = []
var crew_dead := false

func crew_cross(from: Vector3, to: Vector3) -> Vector2:
	if crew.is_empty() or not (ai or occupied):
		return Vector2(-1.0, -1.0)
	return FlightDeck.crew_cross(self, crew, from, to)

## The driver shot through the glass. The vehicle is out of the fight with
## nobody to drive it -- a kill -- but it is not a wreck, and it rolls to a
## stop where it is. Whoever does not simulate it tells whoever does.
func hit_crew(idx: int, at: Vector3, by: Node = null) -> void:
	if idx < 0 or idx >= crew.size() or not bool(crew[idx]["alive"]) or not is_alive():
		return
	if Sim.net != null and Sim.net.active and not Sim.net.is_host \
			and (has_meta("net_id") or has_meta("zone_asset") or has_meta("net_unit")):
		take_hit(health + 50.0, by)
		return
	crew[idx]["alive"] = false
	FlightDeck.slump(crew[idx]["node"] as Node3D)
	Effects.blood(get_tree().current_scene, at)
	# the man beside the driver is just a man hit; the driver is the vehicle
	if idx != 0:
		return
	if by != null and is_instance_valid(by):
		last_by = by
	last_cause = KillFeed.weapon_of(by)
	crew_dead = true
	ai = false
	in_throttle = 0.0
	in_steer = 0.0
	in_brake = false
	remove_from_group("boardable")
	died.emit(self)

## Show the driver while there is one.
func _show_crew() -> void:
	var shown: bool = (ai or occupied) and alive
	for i in crew.size():
		var n: Node3D = crew[i]["node"] as Node3D
		# not the driver's own body round the camera, seen from his seat
		var want: bool = shown and not (i == 0 and occupied and gunner and is_civil())
		if is_instance_valid(n) and n.visible != want:
			n.visible = want

## See Aircraft.hull_distance: the walk-up scan has to compare like with like.
##
## Measured relative to the hull, not to whatever node each mesh happens to hang
## from. Taking the mesh's own transform alone threw away every offset above it,
## and the turret is a metre and a fifth up: an Abrams reported a roof at 1.50 m,
## which is below its own turret ring. Everything that asks how big this vehicle
## is -- the walk-up scan most of all -- was answered a metre and a half short.
## This cannot use global_transform the way an aircraft does, because setup()
## runs before the vehicle is in the tree.
func _cache_bounds() -> void:
	bounds = MeshKit.local_bounds(self)

func hull_distance(p: Vector3) -> float:
	return MeshKit.box_distance(bounds, global_transform.affine_inverse() * p)

## Who hit it last and with what, for the kill feed.
var last_by: Node = null
var last_cause := ""

func take_hit(amount: float, from: Node = null) -> void:
	if not alive:
		return
	if from != null and is_instance_valid(from):
		last_by = from
	last_cause = KillFeed.weapon_of(from)
	# Whoever simulates this vehicle decides whether it just died. A ghost of a
	# remote player's tank, or a garrison the host owns, reports the hit instead
	# of applying it, and learns the outcome from replicated state.
	if Sim.net != null and Sim.net.active and not Sim.net.is_host \
			and (has_meta("net_id") or has_meta("zone_asset")):
		Sim.net.report_ground_damage(self, amount)
		return
	if Sim.net != null and Sim.net.active and not Sim.net.is_host and has_meta("net_unit"):
		Sim.net.units.report_hit(self, amount, last_cause)
		return
	apply_damage(amount)

## The damage itself, with no question of who is allowed to deal it.
func apply_damage(amount: float) -> void:
	if not alive:
		return
	unpark()
	health -= amount
	if health <= 0.0:
		alive = false
		Effects.explosion(get_tree().current_scene, global_position + Vector3(0, 1.5, 0), 18.0)
		remove_from_group("boardable")
		_wreck()
		died.emit(self)

## What is left after the ammunition goes up. The turret comes off — that is
## what a hull full of propellant actually does, and it is the one silhouette
## everybody recognises — the paint burns off what is left, and the hull sits
## there on fire for a while before settling down to smoke.
func _wreck() -> void:
	if _wrecked:
		return
	_wrecked = true
	_place_wreck_box()
	_burn = 0.0
	var parent := get_parent()
	if is_instance_valid(_turret) and parent != null:
		# Off the hull and onto a piece of debris, so it flies, lands and stays
		# where it fell rather than continuing to track the gun.
		var thrown := Effects.Debris.new()
		thrown.name = "%s turret" % name
		thrown.rest_offset = 0.8
		thrown.life = 1e9                # a blown turret is scenery from now on
		var keep := _turret.global_transform
		for c in _turret.get_children():
			if c is MeshInstance3D or c == _mantlet:
				_turret.remove_child(c)
				thrown.add_child(c)
		parent.add_child(thrown)
		thrown.global_transform = keep
		# up, over the side, and spinning
		thrown.vel = Vector3(randf_range(-3.0, 3.0), randf_range(7.0, 12.0),
			randf_range(-3.0, 3.0))
		thrown.spin = Vector3(randf_range(-2.5, 2.5), randf_range(-3.5, 3.5),
			randf_range(-2.5, 2.5))
		_turret.visible = false
	# scorch whatever is left standing
	for n in _all_meshes(self):
		var mi := n as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat is StandardMaterial3D:
			var burnt := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			burnt.albedo_color = burnt.albedo_color.darkened(0.72)
			burnt.metallic = 0.0
			burnt.roughness = 0.95
			mi.material_override = burnt
	_fire = Effects.ember_particles(Color(1.0, 0.5, 0.12), 1.6, 26)
	_fire.emitting = true
	_fire.position = Vector3(0, 1.6, 0.4)
	add_child(_fire)
	var smoke := Effects.trail_particles(Color(0.14, 0.14, 0.15), 4.5, 40)
	smoke.emitting = true
	smoke.position = Vector3(0, 2.0, 0.2)
	add_child(smoke)
	_wreck_smoke = smoke
	# a handful of pieces thrown clear
	for i in 5:
		if parent == null:
			break
		var d := Effects.Debris.new()
		var sz := Vector3(randf_range(0.3, 0.9), randf_range(0.2, 0.5),
			randf_range(0.3, 1.0))
		d.rest_offset = sz.y * 0.5
		var db := MeshKit.begin()
		MeshKit.box(db, sz, Vector3.ZERO)
		d.add_child(MeshKit.mi(MeshKit.finish(db,
			MeshKit.mat(Color(0.13, 0.13, 0.14), 0.9, 0.15)), "Chunk"))
		parent.add_child(d)
		d.global_position = global_position + Vector3(0, 1.8, 0)
		d.vel = Vector3(randf_range(-9.0, 9.0), randf_range(5.0, 14.0),
			randf_range(-9.0, 9.0))
		d.spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))

## Every MeshInstance3D under a node, so the whole vehicle can be scorched.
func _all_meshes(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_all_meshes(c))
	return out

## Set by the world while the commander's sight page is up on this vehicle.
var sight_active := false

## Where the commander's sight sits. The sensor mounts here rather than at the
## eighteen metres a ship's masthead assumes.
func sight_height() -> float:
	return 1.95 if vclass() == "lav" else 2.65

func crew_position() -> Vector3:
	if vclass() == "lav":
		return global_transform * Vector3(-0.42, 1.65, -0.30)
	return global_transform * Vector3(-0.55, 2.35, 1.0)

## See `TankLaunchers.mark_at`.
static func mark_at(mk: Variant) -> Vector3:
	return TankLaunchers.mark_at(mk)

## See `TankLaunchers.mark_unit`.
static func mark_unit(mk: Variant) -> Node3D:
	return TankLaunchers.mark_unit(mk)

## See `TankLaunchers.warhead_marks`.
func warhead_marks() -> Array:
	return launchers.warhead_marks()

## See `TankLaunchers.warheads`.
func warheads() -> int:
	return launchers.warheads()
