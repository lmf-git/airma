class_name Race
extends Node3D
## A race: you and three others in the cars out of the towns' streets, along a
## stretch of the trunk road near the field, through a ring at every checkpoint
## to the finish. Against the clock and against them.
##
## The course is the road itself (`RoadNet.trunk_lines`), so it climbs and
## bends the way the country does; where there is no road long enough it is a
## ring of checkpoints round open ground. The others are driven from here,
## along the same line you see -- the armour's AI points at a goal and stops
## two hundred metres short of it, which is a tank crew's idea of a race.

const STATION := 10.0           # the course, sampled this far apart
const CP_EVERY := 220.0          # a ring this far apart along it
const COURSE_LEN := 3200.0       # as long as the road near the field allows
const COURSE_MIN := 900.0
const RING_R := 7.0              # a ring's radius: what counts as through it
const RIVALS := 3
const COUNTDOWN := 3.0
const RIVAL_KINDS := ["car_saloon", "car_hatch", "car_estate", "car_suv", "car_taxi"]

## The best time over this course, this session.
static var best := INF

var world: World
var course := PackedVector3Array()     # stations, in order, on the road
var checkpoints := PackedInt32Array()  # which station each ring stands at
var rings: Array[MeshInstance3D] = []
## Everyone in it: {tank, cp (next ring), done (finish time or INF), name,
## and for the others: at (station they steer from), skill, stuck}
var racers: Array = []
var me: Tank = null
var t := 0.0                    # race clock; negative counts down to the start
var finished := false
var _hud: CanvasLayer
var _line: Label
var _big: Label
var _big_t := 0.0

func begin(w: World, mine: Tank) -> void:
	world = w
	me = mine
	name = "Race"
	_lay_course()
	_plan_speeds()
	_build_rings()
	_build_hud()
	if is_instance_valid(me):
		racers.append({"tank": me, "cp": 0, "done": INF, "name": "you"})
	for i in RIVALS:
		var kind: String = RIVAL_KINDS[(i * 2 + 1) % RIVAL_KINDS.size()]
		var tk := Tank.new()
		tk.paint = Color.from_hsv(randf(), randf_range(0.45, 0.85), randf_range(0.45, 0.9))
		tk.setup(0, kind)
		tk.name = "Rival%d" % (i + 1)
		world.add_child(tk)
		# the other cars are the race, not targets: no boxes round them
		tk.add_to_group("no_lock")
		racers.append({"tank": tk, "cp": 0, "done": INF, "name": "car %d" % (i + 2), "at": 0,
			"skill": randf_range(0.80, 0.93), "stuck": 0.0})
	_grid()
	_line_the_route()
	Sim.report("RACE — %d checkpoints, %.1f km. Through every ring to the finish. BACKSPACE puts you back on the road."
		% [checkpoints.size(), _course_len() / 1000.0], Sim.Ev.INFO)

func shut() -> void:
	for r in racers:
		var tk: Tank = r["tank"]
		if is_instance_valid(tk) and tk != me:
			tk.queue_free()
	racers.clear()
	for n in _props:
		if is_instance_valid(n):
			# out of every group now, not at the end of the frame: a race
			# started straight after this one placed its own beside these and
			# was shoved out onto the road to keep clear of them
			for g in (n as Node).get_groups():
				(n as Node).remove_from_group(g)
			(n as Node).queue_free()
	_props.clear()
	if is_instance_valid(_hud):
		_hud.queue_free()

func _exit_tree() -> void:
	shut()

# ---------------------------------------------------------------- the course
## A run of trunk road near the field, chosen to go over a bridge and
## through a town where there is one of each within reach, sampled every
## `STATION` metres; the longest run from the nearest point of road where
## there is not.
func _lay_course() -> void:
	var from: Vector3 = me.global_position if is_instance_valid(me) else Vector3.ZERO
	var pts := PackedVector3Array()
	if Sim.roads != null:
		pts = _pick_run(Vector2(from.x, from.z))
	if _poly_len3(pts) < COURSE_MIN:
		# no road long enough: a ring round open ground beside the field
		pts = PackedVector3Array()
		var c := Vector2(from.x - 700.0, from.z)
		for k in 25:
			var a: float = TAU * float(k) / 24.0
			var q: Vector2 = c + Vector2(cos(a), sin(a)) * 550.0
			pts.append(Vector3(q.x, Sim.height_at(q.x, q.y), q.y))
	# stations along it, evenly; on a deck, on the deck
	course = PackedVector3Array()
	var total: float = _poly_len3(pts)
	var s := 0.0
	while s <= total:
		var p: Vector3 = _at_len3(pts, s)
		# The road's own surveyed height, on the sphere, wherever it is off
		# the ground: up on a deck or down in a tunnel. Asked of the ground
		# with a reference a couple of metres over the field, the deck was
		# not found and the ring on a bridge stood in the valley under it,
		# where nobody driving over could go through it.
		var road_y: float = p.y - (Sim.planet_drop(p.x, p.z) if Sim.roads != null else 0.0)
		var gy: float = _ground(p.x, p.z, road_y)
		course.append(Vector3(p.x, road_y if absf(road_y - gy) > 1.5 else gy, p.z))
		s += STATION
	checkpoints = PackedInt32Array()
	var every: int = int(CP_EVERY / STATION)
	var k2: int = every
	while k2 < course.size() - int(every * 0.5):
		checkpoints.append(k2)
		k2 += every
	checkpoints.append(course.size() - 1)

const SEARCH_R := 14000.0        # how far from the field the start may be
const RUN_MAX := 6500.0
const RUN_MIN := 2400.0
var has_bridge := false
var has_town := false

## The best run of trunk road: [x, profile height, z] points.
func _pick_run(home: Vector2) -> PackedVector3Array:
	var lines: Array = Sim.roads.road_lines()
	var profs: Array = Sim.roads.road_prof
	# where the decks are, on a forty metre grid
	var decks := {}
	for br in Sim.roads.road_bridges:
		for q in (br["pts"] as PackedVector2Array):
			decks[Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))] = true
	var pads: Array = Sim.roads.town_pads
	var best_score := -INF
	var pick := PackedVector3Array()
	for li in lines.size():
		var pl: PackedVector2Array = lines[li]
		if pl.size() < 2:
			continue
		var prof: PackedFloat32Array = profs[li] if li < profs.size() else PackedFloat32Array()
		# what each station is: on a deck, in a town; only lines near home
		var near := false
		for i in range(0, pl.size(), 8):
			if pl[i].distance_to(home) < SEARCH_R:
				near = true
				break
		if not near:
			continue
		var deck := PackedByteArray()
		var town := PackedByteArray()
		deck.resize(pl.size())
		town.resize(pl.size())
		for i in pl.size():
			deck[i] = 1 if decks.has(Vector2i(floori(pl[i].x / 40.0), floori(pl[i].y / 40.0))) else 0
			for pd in pads:
				var c: Vector2 = pd["c"]
				if pl[i].distance_squared_to(c) < pow(float(pd["r"]) * 0.8, 2.0):
					town[i] = 1
					break
		var stride: int = maxi(1, int(pl.size() / 60.0))
		for i0 in range(0, pl.size(), stride):
			var d0: float = pl[i0].distance_to(home)
			if d0 > SEARCH_R:
				continue
			for step in [1, -1]:
				var run := 0.0
				var i: int = i0
				var got_b := -1.0
				var got_t := -1.0
				var stop: float = RUN_MAX
				while i + step >= 0 and i + step < pl.size() and run < stop:
					run += pl[i].distance_to(pl[i + step])
					i += step
					if deck[i] == 1 and got_b < 0.0:
						got_b = run
					if town[i] == 1 and got_t < 0.0:
						got_t = run
					if got_b >= 0.0 and got_t >= 0.0:
						# both in: a little past, and no shorter than a race
						stop = minf(stop, maxf(RUN_MIN, maxf(got_b, got_t) + 500.0))
				if run < COURSE_MIN:
					continue
				var score: float = (2.0 if got_b >= 0.0 else 0.0) + (2.0 if got_t >= 0.0 else 0.0) \
					+ minf(run, RUN_MIN) / RUN_MIN - d0 / SEARCH_R
				# not starting on the deck or in the middle of the town
				if deck[i0] == 1 or town[i0] == 1:
					score -= 1.0
				if score > best_score:
					best_score = score
					has_bridge = got_b >= 0.0
					has_town = got_t >= 0.0
					pick = PackedVector3Array()
					var j: int = i0
					while true:
						var y: float = prof[j] if j < prof.size() else Sim.height_at(pl[j].x, pl[j].y)
						pick.append(Vector3(pl[j].x, y, pl[j].y))
						if j == i:
							break
						j += step
	print("[race] course: %.0f m%s%s" % [_poly_len3(pick), ", over a bridge" if has_bridge else "",
		", through a town" if has_town else ""])
	return pick

static func _poly_len3(pl: PackedVector3Array) -> float:
	var n := 0.0
	for i in range(pl.size() - 1):
		n += Vector2(pl[i].x, pl[i].z).distance_to(Vector2(pl[i + 1].x, pl[i + 1].z))
	return n

static func _at_len3(pl: PackedVector3Array, s: float) -> Vector3:
	for i in range(pl.size() - 1):
		var seg: float = Vector2(pl[i].x, pl[i].z).distance_to(Vector2(pl[i + 1].x, pl[i + 1].z))
		if s <= seg or i == pl.size() - 2:
			return pl[i].lerp(pl[i + 1], clampf(s / maxf(seg, 0.001), 0.0, 1.0))
		s -= seg
	return pl[pl.size() - 1] if pl.size() > 0 else Vector3.ZERO

## What a car drives on here: the ground, or a deck where the road's own
## profile (`road_y`) says it is up on one.
## How fast each station can be taken: round a bend at what the steering lets
## a car hold (`Tank` limits a car's lock to 0.85 of the grip, so 0.78 of it
## here), and then back from every bend at what the brakes can take off.
var _vplan := PackedFloat32Array()
const PLAN_LAT := 0.78 * 1.3 * 9.81
const PLAN_BRAKE := 5.5

func _plan_speeds() -> void:
	var n: int = course.size()
	_vplan.resize(n)
	for i in n:
		var a: Vector3 = course[maxi(i - 3, 0)]
		var b: Vector3 = course[i]
		var c: Vector3 = course[mini(i + 3, n - 1)]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var bc := Vector2(c.x - b.x, c.z - b.z)
		var turn: float = absf(ab.angle_to(bc)) if ab.length() > 0.5 and bc.length() > 0.5 else 0.0
		# radius from the turn over the chord either side of it
		var rad: float = (ab.length() + bc.length()) * 0.5 / maxf(turn, 0.0005)
		_vplan[i] = minf(sqrt(PLAN_LAT * rad), 80.0)
	for i in range(n - 2, -1, -1):
		_vplan[i] = minf(_vplan[i], sqrt(_vplan[i + 1] * _vplan[i + 1] + 2.0 * PLAN_BRAKE * STATION))

func _ground(x: float, z: float, road_y := -INF) -> float:
	var y: float = Sim.height_at(x, z)
	if Sim.roads != null:
		y = Sim.roads.drive_height(x, z, maxf(y, road_y) + 2.0)
	return y

func _course_len() -> float:
	return STATION * float(maxi(course.size() - 1, 0))

## Which way the course runs at station `i`.
func _dir_at(i: int) -> Vector3:
	var a: Vector3 = course[clampi(i - 1, 0, course.size() - 1)]
	var b: Vector3 = course[clampi(i + 1, 0, course.size() - 1)]
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD

func _build_rings() -> void:
	for i in checkpoints.size():
		var tm := TorusMesh.new()
		tm.inner_radius = RING_R - 0.45
		tm.outer_radius = RING_R + 0.45
		tm.rings = 48
		tm.ring_segments = 10
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = m
		add_child(mi)
		var p: Vector3 = course[checkpoints[i]]
		var dir: Vector3 = _dir_at(checkpoints[i])
		# stood up across the road, facing along it
		mi.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5),
			p + Vector3(0, RING_R - 0.6, 0))
		rings.append(mi)
	_paint_rings()

## The next ring bright, the one after faint, the finish green, the rest gone.
func _paint_rings() -> void:
	var nxt: int = 0
	for r in racers:
		if r["tank"] == me:
			nxt = int(r["cp"])
	for i in rings.size():
		var m: StandardMaterial3D = rings[i].material_override
		var last: bool = i == rings.size() - 1
		rings[i].visible = i == nxt or i == nxt + 1 or (last and i >= nxt)
		var c: Color = Color(0.25, 1.0, 0.35) if last else Color(1.0, 0.82, 0.15)
		m.albedo_color = Color(c.r, c.g, c.b, 0.9 if i == nxt else 0.3)

# ----------------------------------------------------------------- the start
## Everyone on the line: two abreast, the others ahead, you at the back.
func _grid() -> void:
	var slots := [Vector2(-2.6, 0.0), Vector2(2.6, 0.0), Vector2(-2.6, -10.0), Vector2(2.6, -10.0)]
	var order: Array = []
	for r in racers:
		if r["tank"] != me:
			order.append(r)
	for r in racers:
		if r["tank"] == me:
			order.append(r)
	var dir: Vector3 = _dir_at(1)
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	var start: Vector3 = course[mini(2, course.size() - 1)]
	var yaw: float = atan2(-dir.x, -dir.z)
	for i in order.size():
		var r: Dictionary = order[i]
		var tk: Tank = r["tank"]
		if not is_instance_valid(tk):
			continue
		var sl: Vector2 = slots[mini(i, slots.size() - 1)]
		var at: Vector3 = start + right * sl.x + dir * sl.y
		_put(tk, at, yaw)
		r["cp"] = 0
		r["done"] = INF
		r["at"] = 2
		r["stuck"] = 0.0
		r["lost"] = 0.0
		# held on the line until the lights
		tk.freeze = true
	t = -COUNTDOWN
	finished = false
	_paint_rings()

func _put(tk: Tank, at: Vector3, yaw: float) -> void:
	tk.global_transform = Tank.ground_pose(at, yaw, tk.rest_height())
	tk.linear_velocity = Vector3.ZERO
	tk.angular_velocity = Vector3.ZERO
	tk.in_throttle = 0.0
	tk.in_steer = 0.0
	tk.reset_physics_interpolation()

## Back on the road at the last ring passed, pointing along it.
func _reset(r: Dictionary) -> void:
	var tk: Tank = r["tank"]
	if not is_instance_valid(tk) or not tk.alive:
		return
	var cp: int = int(r["cp"])
	var st: int = 2 if cp == 0 else checkpoints[cp - 1]
	var dir: Vector3 = _dir_at(st)
	_put(tk, course[st], atan2(-dir.x, -dir.z))
	r["at"] = st
	r["stuck"] = 0.0
	r["lost"] = 0.0

# ---------------------------------------------------------------- the race
func _physics_process(delta: float) -> void:
	# On the physics tick, which the engine draws between: moved in the frame
	# instead, an aircraft at two hundred metres a second was set somewhere
	# the interpolation then dragged back towards the last tick's place, and
	# it stuttered along its track.
	_fly(delta)
	if racers.is_empty() or course.size() < 2:
		return
	var was: float = t
	t += delta
	if was < 0.0:
		var n: int = int(ceil(-t))
		if int(ceil(-was)) != n and n > 0:
			_shout(str(n))
		if t >= 0.0:
			_shout("GO")
			for r in racers:
				if is_instance_valid(r["tank"]):
					(r["tank"] as Tank).freeze = false
		else:
			return
	for r in racers:
		var tk: Tank = r["tank"]
		if not is_instance_valid(tk):
			continue
		if float(r["done"]) == INF:
			_through(r)
		if tk != me or autopilot:
			_drive(r, delta)
	_update_hud()

## Through the next ring, if it is.
func _through(r: Dictionary) -> void:
	var tk: Tank = r["tank"]
	var cp: int = int(r["cp"])
	if cp >= checkpoints.size():
		return
	var p: Vector3 = course[checkpoints[cp]]
	var q: Vector3 = tk.global_position
	# one of the others gone wide round somebody and missed the ring by a
	# car's width is let have it once it is plainly past: it is following the
	# course, and a rival stuck on a ring it can never turn back for is not
	# a race
	var past: bool = tk != me and int(r.get("at", 0)) >= checkpoints[cp] + 3
	if not past and (Vector2(q.x - p.x, q.z - p.z).length() > RING_R + 2.0 or absf(q.y - p.y) > RING_R * 2.0):
		return
	cp += 1
	r["cp"] = cp
	if cp >= checkpoints.size():
		r["done"] = t
		if tk == me:
			_finish(r)
		else:
			Sim.report("%s finishes, %s" % [String(r["name"]), _clock(t)], Sim.Ev.INFO)
		return
	if tk == me:
		_paint_rings()
		Sim.report("checkpoint %d/%d  %s  %s" % [cp, checkpoints.size(), _clock(t), _place_text(r)], Sim.Ev.GOOD)

func _finish(r: Dictionary) -> void:
	finished = true
	var place: int = _place_of(r)
	var rec := ""
	if t < best:
		best = t
		rec = "  — best time"
	_shout("%s" % _ordinal(place))
	Sim.report("FINISHED %s in %s%s. BACKSPACE to race again." % [_ordinal(place), _clock(t), rec],
		Sim.Ev.GOOD if place == 1 else Sim.Ev.INFO)
	_paint_rings()

## A rival at the wheel: along the line, as fast as the bend ahead allows.
func _drive(r: Dictionary, delta: float) -> void:
	var tk: Tank = r["tank"]
	if not tk.alive or tk.crew_dead:
		return
	if float(r["done"]) != INF:
		# over the line: off the gas and stop
		tk.in_throttle = 0.0
		tk.in_steer = 0.0
		tk.in_brake = true
		return
	var pos: Vector3 = tk.global_position
	var at: int = int(r["at"])
	# the station it is level with: the nearest of the next few hundred
	# metres, never back. Moved on only once it came within so many metres
	# of one, a car whose grid slot was further than that from the first
	# station steered for a point behind it and went round in circles.
	var near_d := INF
	var near_i: int = at
	for k in range(at, mini(at + 30, course.size())):
		var dk: float = Vector2(course[k].x - pos.x, course[k].z - pos.z).length_squared()
		if dk < near_d:
			near_d = dk
			near_i = k
	at = near_i
	# making progress along the course, or not
	if at > int(r["at"]):
		r["lost"] = 0.0
	r["at"] = at
	var v: float = tk.linear_velocity.length()
	var look: int = clampi(at + int(clampf(v * 0.9, 12.0, 40.0) / STATION), 0, course.size() - 1)
	var tgt: Vector3 = course[look]
	var fwd: Vector3 = -tk.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = tk.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	# Round anybody slower in front, not into the back of them. A car with
	# another close ahead and in its path picks the side with the more room
	# and moves over into it, held there until it is past; one that cannot
	# get by in time lifts. Driving at the centreline only, the pack ran nose
	# to tail and pushed each other along.
	var road_d: Vector3 = course[mini(at + 2, course.size() - 1)] - course[at]
	road_d.y = 0.0
	road_d = road_d.normalized() if road_d.length() > 0.01 else fwd
	var road_r := Vector3(-road_d.z, 0.0, road_d.x)
	var lane: float = float(r.get("lane", 0.0))
	var want_lane := 0.0
	var block := INF
	for o in racers:
		var ot: Tank = o["tank"]
		if o == r or not is_instance_valid(ot):
			continue
		var rel: Vector3 = ot.global_position - pos
		rel.y = 0.0
		var ahead: float = rel.dot(road_d)
		var side: float = rel.dot(road_r) - lane
		if ahead < -3.0 or ahead > 28.0 or absf(side) > 3.2:
			continue
		var closing: float = v - ot.linear_velocity.dot(road_d)
		if ahead > 6.0 and closing < 1.0:
			continue
		# over to whichever side of them has more road
		var off: float = ot.global_position.dot(road_r) - course[at].dot(road_r)
		want_lane = -3.6 if off > 0.0 else 3.6
		if ahead > 0.0:
			block = minf(block, ahead)
	if want_lane != 0.0:
		r["lane_t"] = 2.5
	elif float(r.get("lane_t", 0.0)) > 0.0:
		r["lane_t"] = float(r["lane_t"]) - delta
		want_lane = lane
	lane = move_toward(lane, want_lane, 2.5 * delta)
	r["lane"] = lane
	tgt += road_r * lane
	var to := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z)
	var err: float = atan2(to.dot(right), to.dot(fwd))
	tk.in_steer = clampf(err * 2.4, -1.0, 1.0)
	# As fast as the road allows from here on: the speed planned for the
	# station just ahead (`_plan_speeds`, which has already braked for every
	# bend in time), and less if it is pointing well off its line. It looked
	# at the bend sixty metres ahead and nothing further, which from a hundred
	# and forty kilometres an hour is not enough road to stop in: it went into
	# the hard bends too fast, wide off the tarmac, and round on the grass.
	var top: float = float(VehicleSpec.KINDS[tk.kind].get("top", 40.0))
	var nxt: int = mini(at + 2, course.size() - 1)
	var plan: float = float(_vplan[nxt]) if nxt < _vplan.size() else top
	var want: float = minf(top * float(r["skill"]), plan * lerpf(0.92, 1.0, float(r["skill"])))
	want *= clampf(1.0 - maxf(absf(err) - 0.35, 0.0), 0.35, 1.0)
	if block < 12.0:
		# still right behind them: wait for the gap to open
		want = minf(want, maxf(v - 3.0, 4.0))
	tk.in_throttle = clampf(want / top, 0.0, 1.0)
	tk.in_brake = v > want + 2.0
	# stuck against something: back on the road
	if t > 2.0 and v < 1.5:
		r["stuck"] = float(r["stuck"]) + delta
		if float(r["stuck"]) > 3.0:
			_reset(r)
	else:
		r["stuck"] = 0.0
	# or lost: moving, but no further along the line for eight seconds --
	# off the road and going round in a field, or the wrong way after a knock
	r["lost"] = float(r.get("lost", 0.0)) + delta
	if float(r["lost"]) > 8.0:
		_reset(r)
		r["lost"] = 0.0

## Where everyone is, first to last: furthest through the rings, and nearest
## the next one between those level.
func _order() -> Array:
	var out: Array = racers.duplicate()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if float(x["done"]) != float(y["done"]):
			return float(x["done"]) < float(y["done"])
		if int(x["cp"]) != int(y["cp"]):
			return int(x["cp"]) > int(y["cp"])
		return _to_next(x) < _to_next(y))
	return out

func _to_next(r: Dictionary) -> float:
	var tk: Tank = r["tank"]
	var cp: int = mini(int(r["cp"]), checkpoints.size() - 1)
	if not is_instance_valid(tk) or checkpoints.is_empty():
		return INF
	return tk.global_position.distance_to(course[checkpoints[cp]])

func _place_of(r: Dictionary) -> int:
	return _order().find(r) + 1

func _place_text(r: Dictionary) -> String:
	return "P%d/%d" % [_place_of(r), racers.size()]

static func _ordinal(n: int) -> String:
	match n:
		1:
			return "1st"
		2:
			return "2nd"
		3:
			return "3rd"
	return "%dth" % n

static func _clock(s: float) -> String:
	s = maxf(s, 0.0)
	return "%d:%05.2f" % [int(s / 60.0), fmod(s, 60.0)]

# ------------------------------------------------------------------ the keys
func _unhandled_input(e: InputEvent) -> void:
	if Sim.menu_open or not (e is InputEventKey) or not (e as InputEventKey).pressed \
			or (e as InputEventKey).echo:
		return
	if (e as InputEventKey).keycode != KEY_BACKSPACE:
		return
	if finished:
		_grid()
		return
	for r in racers:
		if r["tank"] == me and t >= 0.0:
			_reset(r)
			Sim.report("back on the road at the last checkpoint", Sim.Ev.INFO)

# ------------------------------------------------------------------- the HUD
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_line = Label.new()
	_line.add_theme_font_size_override("font_size", 20)
	_line.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_line.add_theme_constant_override("outline_size", 6)
	_line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.position.y = 14.0
	_hud.add_child(_line)
	_big = Label.new()
	_big.add_theme_font_size_override("font_size", 96)
	_big.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	_big.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_big.add_theme_constant_override("outline_size", 12)
	_big.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_big)

func _shout(s: String) -> void:
	if _big == null:
		return
	_big.text = s
	_big.visible = true
	_big_t = 1.2

func _process(delta: float) -> void:
	if _big != null and _big_t > 0.0:
		_big_t -= delta
		if _big_t <= 0.0:
			_big.visible = false

func _update_hud() -> void:
	if _line == null:
		return
	var mine: Dictionary = {}
	for r in racers:
		if r["tank"] == me:
			mine = r
	if mine.is_empty():
		return
	var shown: float = float(mine["done"]) if float(mine["done"]) != INF else t
	var bt: String = "   BEST %s" % _clock(best) if best != INF else ""
	_line.text = "%s   CHECKPOINT %d/%d   %s%s" % [_clock(shown), mini(int(mine["cp"]), checkpoints.size()),
		checkpoints.size(), _place_text(mine), bt]

# ------------------------------------------------------------- the spectators
## Armour drawn up along the verges, and aircraft coming over the course
## ahead of you. Nothing in it is armed or crewed: they are the crowd.
const VERGE := 15.0              # from the centreline: clear of the carriageway and its verge
const ARMOUR := ["m1a2", "bradley", "stryker", "leopard2", "challenger2", "t90", "bmp3", "type99",
	"humvee", "m109", "patriot"]
const FLYERS := ["f22", "f35", "f16", "f15", "a10", "typhoon", "rafale", "fa18", "c130", "ah64",
	"tiger", "ah64", "bell206"]
var _props: Array = []           # everything put out for the race, freed with it
var _flypast_in := 6.0
var _flyers: Array = []          # {node, vel, life, rotors}
var flown := 0                   # how many have come over, for the test
## Yours driven the way the others are (`--raceself`), for the test.
var autopilot := false

## A vehicle every hundred and fifty metres or so either side, turned to face
## the road -- not in the towns, where the verge is a house front, and not on
## or beside a deck, where the verge is a drop.
func _line_the_route() -> void:
	var kinds: Array = []
	for k in ARMOUR:
		if VehicleSpec.KINDS.has(k):
			kinds.append(k)
	if kinds.is_empty():
		for k in VehicleSpec.KINDS:
			var kd: Dictionary = VehicleSpec.KINDS[k]
			if not bool(kd.get("civil", false)) and String(kd.get("class", "")) in ["mbt", "ifv", "lav"]:
				kinds.append(k)
	if kinds.is_empty():
		return
	var pads: Array = Sim.roads.town_pads if Sim.roads != null else []
	var side := 1.0
	var placed := 0
	var i: int = 14
	while i < course.size() - 6 and placed < 16:
		var p: Vector3 = course[i]
		var dir: Vector3 = _dir_at(i)
		var rt := Vector3(-dir.z, 0.0, dir.x)
		var q: Vector3 = p + rt * side * VERGE
		var ok: bool = absf(p.y - Sim.height_at(p.x, p.z)) < 1.5
		for pd in pads:
			var c: Vector2 = pd["c"]
			if Vector2(q.x, q.z).distance_to(c) < float(pd["r"]) + 30.0:
				ok = false
				break
		var gy: float = Sim.height_at(q.x, q.z)
		# clear of this road and of any other -- a junction, the far
		# carriageway, a street
		if ok and Sim.roads.road_distance(q.x, q.z) < VERGE - 1.0:
			ok = false
		if ok and absf(gy - p.y) < 3.0 and Sim.normal_at(q.x, q.z).y > 0.94 \
				and Obstacles.blocks(Vector3(q.x, gy + 1.0, q.z), 5.0) < 0:
			var kind: String = kinds[placed % kinds.size()]
			# drawn up along the verge, facing down the course, turned in a
			# little: nose-in, a fourteen metre launcher reached the kerb
			var face: Vector3 = (dir - rt * side * 0.18).normalized()
			var yaw: float = atan2(-face.x, -face.z)
			# put exactly here: `World._spawn_tank` moves one off anything
			# already standing nearby, which put them in the road
			var tk := Tank.new()
			tk.setup(0, kind)
			tk.name = "Spectator%d" % placed
			world.add_child(tk)
			tk.global_transform = Tank.ground_pose(Vector3(q.x, gy, q.z), yaw, tk.rest_height())
			tk.remove_from_group("boardable")
			# scenery, not contacts: still solid and still shootable, but off
			# every page and every sight that boxes targets (as a fuel drum is)
			tk.add_to_group("no_lock")
			_props.append(tk)
			placed += 1
			side = -side
		i += 15 if ok else 3
	print("[race] %d vehicles along the route" % placed)

## Now and then something comes over: a pair of fast jets low along the road
## in front, a transport across it, a helicopter crossing at treetop height.
## Always ahead of wherever you are, so you see it coming.
func _fly(delta: float) -> void:
	for f in _flyers.duplicate():
		var n: Node3D = f["node"]
		f["life"] = float(f["life"]) - delta
		if not is_instance_valid(n) or float(f["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_flyers.erase(f)
			continue
		n.global_position += (f["vel"] as Vector3) * delta
		for ro in (f["rotors"] as Array):
			var hub: Node3D = ro["node"]
			if is_instance_valid(hub):
				hub.rotate_object_local(Vector3.UP, float(ro["rate"]) * delta)
	if t < -1.0 or not is_instance_valid(me) or course.size() < 10:
		return
	_flypast_in -= delta
	if _flypast_in > 0.0:
		return
	_flypast_in = randf_range(14.0, 26.0)
	# the station you are at, and one some way on from it
	var mine := 0
	var near_d := INF
	for k in course.size():
		var dk: float = course[k].distance_squared_to(me.global_position)
		if dk < near_d:
			near_d = dk
			mine = k
	var ahead: int = mini(mine + randi_range(35, 70), course.size() - 1)
	var over: Vector3 = course[ahead]
	var dir: Vector3 = _dir_at(ahead)
	var id: String = FLYERS[randi() % FLYERS.size()]
	var rotary: bool = JetSpec.is_rotary(id)
	var heavy: bool = id in ["c130", "c17", "a320", "kc135"]
	var speed: float = 55.0 if rotary else (110.0 if heavy else 210.0)
	var alt: float = 45.0 if rotary else (160.0 if heavy else randf_range(70.0, 120.0))
	# fast jets come down the road towards you; the rest cross it
	var track: Vector3 = -dir if not (rotary or heavy) else Vector3(-dir.z, 0.0, dir.x) * (1.0 if randf() < 0.5 else -1.0)
	var span: float = speed * 14.0
	var pair: int = 2 if not (rotary or heavy) and randf() < 0.7 else 1
	flown += pair
	print("[race] flypast: %d %s, %.0f m up, over station %d (you at %d)" % [pair, id, alt, ahead, mine])
	for k in pair:
		var built: Dictionary = JetFactory.build(JetSpec.get_spec(id))
		var root: Node3D = built["root"]
		var holder := Node3D.new()
		holder.name = "Flypast"
		holder.add_child(root)
		add_child(holder)
		var wing := Vector3(-track.z, 0.0, track.x) * (18.0 * k)
		var start: Vector3 = over - track * span * 0.5 + wing - track * (25.0 * k) \
			+ Vector3(0, alt + 6.0 * k, 0)
		holder.global_transform = Transform3D(Basis.looking_at(track, Vector3.UP), start)
		holder.reset_physics_interpolation()
		var snd := AudioStreamPlayer3D.new()
		snd.stream = Sfx.get_clip("rotor" if rotary else "roar")
		snd.unit_size = 60.0 if rotary else 140.0
		snd.max_distance = 3000.0
		snd.volume_db = -4.0
		holder.add_child(snd)
		snd.play()
		_flyers.append({"node": holder, "vel": track * speed, "life": span / speed,
			"rotors": built.get("rotors", [])})
		_props.append(holder)
