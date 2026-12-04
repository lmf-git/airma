class_name Nav
extends Node
## Routes across the whole map, for men, vehicles and aircraft: the script's
## side of the planner in the extension (`native/src/nav.rs`).
##
## The street fight had route grids for its own two hundred and sixty metres
## and nothing anywhere else: a tank sent across country drove straight at its
## goal and found the river when it got to it, a man walked into the first wall
## between him and where he was sent, and an aeroplane flew at a point a set
## height over the ground *there*, through whatever hill stood in between.
##
## A route is asked for and comes back a frame or two later, found on the
## worker pool; nothing here ever holds up a frame. The planner keeps its own
## picture of the obstacle field and the bridge decks, and this keeps it up to
## date: everything when the world is built or the chart moves, and only where
## something changed after that.

static var current: Nav = null

## Who is going.
const FOOT := 0
const WHEELS := 1

var _next_id := 1
## id -> Callable(points: PackedVector3Array, reached: bool)
var _waiting: Dictionary = {}
var _edit_seen := -1
var _box_gen := -1
var _cut_gen := -1
var _deck_src: Array = []
var _sync_t := 0.0
## How long each route took to find, for the tests: [kind, ms].
var timings: Array = []

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _ready() -> void:
	process_priority = -5

func _ready_native() -> bool:
	return Sim.native != null and Sim.native.has_method("nav_ground")

## Find a ground route from `from` to `to` for `who` (FOOT or WHEELS); `done`
## is called with the points (on the ground, the first a step from `from`) and
## whether it reaches `to`. Returns the request's number, for `cancel`.
func route(who: int, from: Vector3, to: Vector3, done: Callable) -> int:
	if not _ready_native():
		done.call_deferred(PackedVector3Array([to]), false)
		return -1
	_sync(true)
	var id := _next_id
	_next_id += 1
	_waiting[id] = [done, "foot" if who == FOOT else "wheels"]
	Sim.native.nav_ground(id, who, from, to)
	return id

## An air route from `from` to `to`: round the threat circles (x, z, radius
## each, in `threats`), at `agl` over the highest ground near the track, and
## climbing no steeper than `climb` to keep it. The points come with heights.
func air(from: Vector3, to: Vector3, agl: float, climb: float,
		threats: PackedFloat32Array, done: Callable) -> int:
	if not _ready_native():
		done.call_deferred(PackedVector3Array([to]), false)
		return -1
	var id := _next_id
	_next_id += 1
	_waiting[id] = [done, "air"]
	Sim.native.nav_air(id, from, to, agl, climb, threats)
	return id

## Forget a request: its answer, when it comes, goes nowhere.
func cancel(id: int) -> void:
	_waiting.erase(id)

func _process(delta: float) -> void:
	if not _ready_native():
		return
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 1.0
		_sync(false)
	var got: Array = Sim.native.nav_take()
	for e in got:
		var id: int = e[0]
		var w: Variant = _waiting.get(id)
		if w == null:
			continue
		_waiting.erase(id)
		timings.append([String((w as Array)[1]), float(e[3])])
		if timings.size() > 200:
			timings = timings.slice(100)
		var cb: Callable = (w as Array)[0]
		if cb.is_valid():
			cb.call(e[1] as PackedVector3Array, bool(e[2]))

## Bring the planner's picture up to date: the obstacle field where it has
## changed, and the bridge decks when one has come down.
func _sync(_urgent: bool) -> void:
	var all: bool = _box_gen != Obstacles.generation or _edit_seen < Obstacles.edit_base
	if all or Obstacles.edit_count() != _edit_seen:
		var rects := PackedFloat32Array()
		if not all:
			for k in range(_edit_seen - Obstacles.edit_base, Obstacles.edits.size()):
				var r: Rect2 = Obstacles.edits[k]
				rects.append_array([r.position.x, r.position.y, r.end.x, r.end.y])
		Sim.native.nav_set_boxes(Obstacles._ent, Obstacles._dead, rects, all)
		_box_gen = Obstacles.generation
		_edit_seen = Obstacles.edit_count()
	if _cut_gen != Sim.roads.cut_gen or not is_same(_deck_src, Sim.roads.road_bridges):
		_cut_gen = Sim.roads.cut_gen
		_deck_src = Sim.roads.road_bridges
		var lines: Array = []
		var cuts: Array = []
		for bi in Sim.roads.road_bridges.size():
			var pts: PackedVector2Array = (Sim.roads.road_bridges[bi] as Dictionary).get(
				"pts", PackedVector2Array())
			lines.append(pts)
			var cb := PackedByteArray()
			cb.resize(maxi(pts.size() - 1, 0))
			for s in cb.size():
				cb[s] = 1 if Sim.roads.is_cut(bi, s) else 0
			cuts.append(cb)
		Sim.native.nav_set_decks(lines, cuts)

## The chart has moved: every tile the planner built is in the old numbers.
func recharted() -> void:
	if not _ready_native():
		return
	Sim.native.nav_reset()
	_box_gen = -1
	_deck_src = []
	_sync(true)

## The threat circles an aircraft of `team` should keep out of: every hostile
## surface-to-air site and air-defence vehicle there is, at its reach.
static func threats_for(team: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return out
	for n in tree.get_nodes_in_group("ground_targets"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if ("team" in n) and int(n.team) == team:
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		# a site's own reach: what `GroundTarget` engages at
		var reach := 0.0
		match String(n.get("kind")):
			"sam":
				reach = 9000.0
			"manpads":
				reach = 3000.0
		if reach <= 0.0:
			continue
		var p: Vector3 = (n as Node3D).global_position
		out.append_array([p.x, p.z, reach])
	for v in tree.get_nodes_in_group("vehicles"):
		if not is_instance_valid(v) or not (v is Tank):
			continue
		var t := v as Tank
		if t.team == team or not t.is_air_defence() or not t.is_alive():
			continue
		var spec: Dictionary = VehicleSpec.KINDS.get(t.kind, {})
		var p2: Vector3 = t.global_position
		out.append_array([p2.x, p2.z, minf(float(spec.get("reach", spec.get("radar", 8000.0))), 15000.0)])
	return out
