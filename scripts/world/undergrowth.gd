class_name Undergrowth
extends Node3D
## The country close round you, thick: woods, copses, scrub and stones, in
## tiles that are laid out as you come to them and dropped once you have gone.
##
## The world's own scatter (`Scenery._scatter_nature`) is a hundred and fifty
## thousand candidates over two and a half thousand square kilometres, built
## once at the start and drawn to seven kilometres: about twenty trees to the
## square kilometre, which is a bare country from low level, and putting it up
## tenfold would have been millions of instances standing in memory for the
## whole session, nearly all of them out of sight. This lays out the near
## ground only -- two rings round the eye, trees to a few kilometres and scrub
## to one -- and the world's own scatter is left as the far layer beyond them.
##
## Each tile is laid out from its own seed, so a tile dropped and laid out
## again is the same wood; on a worker, so nothing is built on the frame; and
## handed to the renderer as one buffer per kind, so a tile is a handful of
## draw calls whatever is in it. The tiles are cut on the chart the world was
## built on, so a chart move does not reshuffle the country -- it only has the
## tiles laid out again where they now are.
##
## Nothing grows on a road, in the water, on an airfield, in the middle of a
## town, inside anything built, under a low bridge deck, or where a crater has
## taken the ground away -- and a crater dug later clears what was standing in
## it, and it is not laid out there again.

static var current: Undergrowth = null

## The two rings: tile size, how far out it is laid, candidates to the square
## kilometre at the thickest, and the kinds with their biome mixes.
const TIERS := [
	{"name": "wood", "tile": 768.0, "reach": 3000.0, "per_km2": 2400.0},
	{"name": "brush", "tile": 384.0, "reach": 950.0, "per_km2": 5200.0},
]
## How much of each biome's ground carries something, per ring, before the
## stands thin it.
const DENS := [
	{"forest": 0.80, "grass": 0.40, "steppe": 0.20, "marsh": 0.42,
		"rock": 0.22, "snow": 0.30, "sand": 0.06},
	{"forest": 0.55, "grass": 0.50, "steppe": 0.42, "marsh": 0.55,
		"rock": 0.36, "snow": 0.10, "sand": 0.16},
]
const SPECIES := [
	{"forest": ["tree", "tree", "tree", "pine", "pine", "bush"],
		"grass": ["tree", "tree", "bush", "bush", "rock"],
		"steppe": ["bush", "bush", "tree", "rock"],
		"marsh": ["bush", "tree", "tree"],
		"rock": ["rock", "pine", "pine", "rock"],
		"snow": ["pine", "pine", "rock"],
		"sand": ["rock", "bush"]},
	{"forest": ["bush", "bush", "rock"],
		"grass": ["bush", "bush", "bush", "rock"],
		"steppe": ["bush", "rock"],
		"marsh": ["bush"],
		"rock": ["rock", "rock", "bush"],
		"snow": ["rock"],
		"sand": ["rock", "bush"]},
]
## Scale range for each ring: the scrub is smaller than what stands in a wood.
const SCALE := [Vector2(0.7, 1.6), Vector2(0.35, 0.85)]
## How far past its reach a tile is kept, so one is not dropped and laid out
## again as the eye goes back and forth over the line.
const KEEP := 1.25
## How many tiles may be laid out at once, and how long a frame may spend
## handing finished ones to the renderer.
const MAX_TASKS := 6
const KINDS := ["tree", "pine", "rock", "bush"]
const BUILD_USEC := 2500

var _meshes: Dictionary = {}
var _tier_meshes: Array = []
## Where a tier's things start to fade, as a share of its reach.
const FADE_FROM := 0.72

## How far out a tier's tiles are laid: far enough past where its things
## have faded out that a tile is never laid where any of it shows.
static func lay_reach(ti: int) -> float:
	return float(TIERS[ti]["reach"]) * 1.2 + 100.0
## "tier:ix:iz" -> {nodes: [MultiMeshInstance3D], n: count, gen: int}
var _tiles: Dictionary = {}
## "tier:ix:iz" -> task id
var _tasks: Dictionary = {}
var _results: Dictionary = {}
var _mx := Mutex.new()
## Bumped on a chart move, so what was laid out in the old one is thrown away.
var _gen := 0
var _scan_t := 0.0
## Ground taken away (`bury`), on the boot chart: [x, z, r] each.
var _cleared := PackedFloat32Array()
## For the tests: instances standing, tiles, and how long tiles took to lay out.
var standing := 0
var lay_ms: Array = []
var enabled := true

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null
	for k in _tasks:
		WorkerThreadPool.wait_for_task_completion(int(_tasks[k]))
	_tasks.clear()

func _ready() -> void:
	# one set of meshes for each tier, fading out over the last of its reach
	for ti in TIERS.size():
		var reach: float = TIERS[ti]["reach"]
		var kit := {"tree": SceneryMeshes.tree_mesh(), "pine": SceneryMeshes.pine_mesh(),
			"rock": SceneryMeshes.rock_mesh(), "bush": SceneryMeshes.bush_mesh()}
		for kind in kit:
			MeshKit.fade_out(kit[kind], reach * FADE_FROM, reach)
		_tier_meshes.append(kit)
	_meshes = _tier_meshes[0]

func tile_count() -> int:
	return _tiles.size()

func busy() -> bool:
	return not _tasks.is_empty() or not _pending.is_empty()

func _process(delta: float) -> void:
	_collect()
	if not enabled:
		return
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	_scan_t = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_scan(cam.global_position)

## Which tiles there should be round `eye` (in the chart there is now), and
## the work to get there: what is out of reach dropped, what is missing asked
## for, nearest first.
func _scan(eye: Vector3) -> void:
	var eb: Vector3 = Sim.world_to_boot(eye)
	var agl: float = maxf(eye.y - Sim.height_at(eye.x, eye.z), 0.0)
	var want: Array = []
	var keep := {}
	for ti in TIERS.size():
		var tier: Dictionary = TIERS[ti]
		var size: float = tier["tile"]
		# laid out further than anything in it shows (`FADE_FROM`): what is
		# laid comes in already faded, however fast the eye is moving
		var reach: float = lay_reach(ti)
		# seen from high up the near ring is not near at all
		if agl > reach:
			continue
		var flat_reach: float = sqrt(maxf(reach * reach * KEEP * KEEP - agl * agl, 0.0))
		var n: int = ceili(flat_reach / size) + 1
		var ci: int = floori(eb.x / size)
		var cj: int = floori(eb.z / size)
		for j in range(cj - n, cj + n + 1):
			for i in range(ci - n, ci + n + 1):
				var mid := Vector2((i + 0.5) * size, (j + 0.5) * size)
				# from the nearest point of the tile, not its middle
				var dx: float = maxf(absf(mid.x - eb.x) - size * 0.5, 0.0)
				var dz: float = maxf(absf(mid.y - eb.z) - size * 0.5, 0.0)
				var d: float = sqrt(dx * dx + dz * dz + agl * agl)
				var key := "%d:%d:%d" % [ti, i, j]
				if d < reach * KEEP:
					keep[key] = true
				if d < reach and not _tiles.has(key) and not _tasks.has(key) \
						and not _pending_keys.has(key):
					want.append([d, ti, i, j, key])
	for key in _tiles.keys():
		if not keep.has(key):
			_drop(key)
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w in want:
		if _tasks.size() >= MAX_TASKS:
			break
		_ask(int(w[1]), int(w[2]), int(w[3]), String(w[4]))

func _ask(ti: int, i: int, j: int, key: String) -> void:
	var gen := _gen
	var cleared := _cleared.duplicate()
	_tasks[key] = WorkerThreadPool.add_task(_lay.bind(ti, i, j, key, gen, cleared),
		false, "undergrowth")

func _drop(key: String) -> void:
	var t: Dictionary = _tiles[key]
	for mmi in t["nodes"]:
		if is_instance_valid(mmi):
			(mmi as Node).queue_free()
	standing -= int(t["n"])
	_tiles.erase(key)

## How long handing each tile over took on this thread, for the tests (usec).
var place_us: Array = []

## Tiles back from the workers and being handed over, a slice a frame:
## [key, result, cursor, [b0, b1, b2, b3], kept, limits].
var _pending: Array = []
var _pending_keys: Dictionary = {}

## Hand finished tiles to the renderer, within the frame's budget: a tile's
## candidates are checked against the field a slice at a time, so no one
## frame pays for a whole tile.
func _collect() -> void:
	var t0 := Time.get_ticks_usec()
	if not _tasks.is_empty():
		for key in _tasks.keys():
			var id: int = _tasks[key]
			if not WorkerThreadPool.is_task_completed(id):
				continue
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(key)
			_mx.lock()
			var r: Variant = _results.get(key)
			_results.erase(key)
			_mx.unlock()
			if r == null or int((r as Dictionary)["gen"]) != _gen:
				continue
			_pending_keys[key] = true
			_pending.append([key, r, 0, [PackedFloat32Array(), PackedFloat32Array(),
				PackedFloat32Array(), PackedFloat32Array()], PackedVector2Array(),
				_limits_near(r)])
	while not _pending.is_empty() and Time.get_ticks_usec() - t0 < BUILD_USEC:
		var job: Array = _pending[0]
		if int((job[1] as Dictionary)["gen"]) != _gen:
			_pending.pop_front()
			_pending_keys.erase(job[0])
			continue
		var tp := Time.get_ticks_usec()
		var done: bool = _sift(job, t0)
		place_us.append(Time.get_ticks_usec() - tp)
		if place_us.size() > 400:
			place_us = place_us.slice(200)
		if done:
			_pending.pop_front()
			_pending_keys.erase(job[0])
			var key: String = job[0]
			if _tiles.has(key):
				_drop(key)
			_place(key, job)

## What near a tile could rule a tree out, worked out once for the tile: the
## airfields, the bridge decks, the ground cleared since. Out in the country
## that is nothing at all, and the tree is asked only about the buildings.
func _limits_near(r: Dictionary) -> Dictionary:
	var lo: Vector2 = r["lo"]
	var hi: Vector2 = r["hi"]
	var box := Rect2(lo, hi - lo)
	var fields: Array = []
	for fd in Sim.fields:
		if box.grow(Sim.RUNWAY_LEN).has_point(fd["at"]):
			fields.append(fd)
	var bridges: bool = not Sim.roads._street_corr.is_empty() \
		and Sim.roads._approach_box.grow(60.0).intersects(box)
	if not bridges and not Sim.roads.road_bridges.is_empty():
		Sim.roads.index_bridges()
		for d in Sim.roads._deck_idx:
			var dl: Vector2 = d["lo"]
			var dh: Vector2 = d["hi"]
			if Rect2(dl, dh - dl).grow(120.0).intersects(box):
				bridges = true
				break
	var cleared := PackedFloat32Array()
	var cl: PackedFloat32Array = r["cleared"]
	var blo: Vector2 = r["blo"]
	var bhi: Vector2 = r["bhi"]
	for c in range(0, cl.size(), 3):
		if Rect2(blo, bhi - blo).grow(cl[c + 2]).has_point(Vector2(cl[c], cl[c + 1])):
			cleared.append_array([cl[c], cl[c + 1], cl[c + 2]])
	var dug: bool = false
	for cr in Craters.list:
		var at: Vector3 = cr[Craters.AT]
		if box.grow(float(cr[Craters.R]) * 1.5).has_point(Vector2(at.x, at.z)):
			dug = true
			break
	return {"fields": fields, "bridges": bridges, "cleared": cleared, "dug": dug}

## Check the next slice of a tile's candidates. True when it is through them.
func _sift(job: Array, t0: int) -> bool:
	var r: Dictionary = job[1]
	var cand: PackedFloat32Array = r["cand"]
	var lim: Dictionary = job[5]
	var bufs: Array = job[3]
	# out of the job while they are filled: a packed array read out of a
	# container is a copy, and appending to that stored nothing
	var b0: PackedFloat32Array = bufs[0]
	var b1: PackedFloat32Array = bufs[1]
	var b2: PackedFloat32Array = bufs[2]
	var b3: PackedFloat32Array = bufs[3]
	var kept: PackedVector2Array = job[4]
	job[3] = []
	job[4] = PackedVector2Array()
	var c: int = job[2]
	while c < cand.size():
		if c % 576 == 0 and Time.get_ticks_usec() - t0 > BUILD_USEC:
			break
		var ki: int = int(cand[c])
		var x: float = cand[c + 1]
		var y: float = cand[c + 2]
		var z: float = cand[c + 3]
		var sc: float = cand[c + 4]
		var sy: float = cand[c + 5]
		if not _off_limits(x, z, y, ki, sc, sy, Vector2(cand[c + 7], cand[c + 8]), lim):
			var bs := Basis(Vector3.UP, cand[c + 6]).scaled(Vector3(sc, sy, sc))
			var row: PackedFloat32Array = [
				bs.x.x, bs.y.x, bs.z.x, x,
				bs.x.y, bs.y.y, bs.z.y, y - 0.4,
				bs.x.z, bs.y.z, bs.z.z, z]
			match ki:
				0:
					b0.append_array(row)
				1:
					b1.append_array(row)
				2:
					b2.append_array(row)
				_:
					b3.append_array(row)
			kept.append(Vector2(x, z))
		c += 9
	job[2] = c
	job[3] = [b0, b1, b2, b3]
	job[4] = kept
	return c >= cand.size()

func _place(key: String, job: Array) -> void:
	var nodes: Array = []
	var n := 0
	var ti: int = int(key.get_slice(":", 0))
	var reach: float = lay_reach(ti)
	var bufs: Array = job[3]
	for k2 in KINDS.size():
		var buf: PackedFloat32Array = bufs[k2]
		var count: int = int(buf.size() / 12.0)
		if count == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (_tier_meshes[ti] as Dictionary)[KINDS[k2]] if ti < _tier_meshes.size() \
			else _meshes[KINDS[k2]]
		mm.instance_count = count
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# the things in it fade out by themselves (`MeshKit.fade_out`); the
		# tile itself only stops being drawn once all of it has
		mmi.visibility_range_end = reach * KEEP
		add_child(mmi)
		nodes.append(mmi)
		n += count
	_tiles[key] = {"nodes": nodes, "n": n, "pts": job[4]}
	standing += n
	lay_ms.append(float((job[1] as Dictionary)["ms"]))
	if lay_ms.size() > 400:
		lay_ms = lay_ms.slice(200)

# ------------------------------------------------------------- the layout
## One tile, on a worker: every candidate from the tile's own seed, the
## fields asked for the lot in batches, and what passes written straight into
## the buffers the renderer takes.
func _lay(ti: int, i: int, j: int, key: String, gen: int, cleared: PackedFloat32Array) -> void:
	var t0 := Time.get_ticks_usec()
	var tier: Dictionary = TIERS[ti]
	var size: float = tier["tile"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(i, j, ti * 7919 + 20261204))
	var n: int = int(float(tier["per_km2"]) * size * size * 1e-6)
	var boot := PackedVector2Array()
	var pts := PackedVector2Array()
	boot.resize(n)
	pts.resize(n)
	var moved: bool = Sim.off_boot_chart()
	for k in n:
		var b := Vector2((i + rng.randf()) * size, (j + rng.randf()) * size)
		boot[k] = b
		if moved:
			var w: Vector3 = Sim.boot_to_world(Vector3(b.x, 0.0, b.y))
			pts[k] = Vector2(w.x, w.z)
		else:
			pts[k] = b
	var ys: PackedFloat32Array = Sim.native.surfaces_at(pts, Terrain.BASE_CELL)
	var slopes: PackedFloat32Array = Sim.native.slopes_at(pts)
	var roads: PackedFloat32Array = Sim.roads.road_distances(pts)
	var dens_of: Dictionary = DENS[ti]
	var species: Dictionary = SPECIES[ti]
	var sc_range: Vector2 = SCALE[ti]
	var cand := PackedFloat32Array()
	var sites: Array = Scenery.current.sites if Scenery.current != null else []
	for k in n:
		var b: Vector2 = boot[k]
		var p: Vector2 = pts[k]
		var x: float = p.x
		var z: float = p.y
		# the home field, as the world's own scatter keeps it clear
		if absf(b.x) < 330.0 and absf(b.y) < 2150.0:
			continue
		# the carriageway and its kerbs, before the crown is known
		if roads[k] < 13.0:
			continue
		var slope: float = slopes[k]
		if slope < 0.55:
			continue
		var y: float = ys[k]
		if y < Sim.sea_at(x, z) + 1.5:
			continue
		# the biome as the world's scatter reads it: on the boot chart, at the
		# height there
		var yb: float = y - Sim.sea_shell(x, z) + Sim.sea_shell(b.x, b.y) if moved else y
		var biome := Sim.biomes.kind(b.x, b.y, yb, slope)
		var clump: float = (Scenery._scat_clump.get_noise_2d(b.x, b.y) + 1.0) * 0.5
		var stand: float = smoothstep(0.30, 0.72, clump)
		# the wood ring gathers into stands; the scrub only leans toward them
		var dens: float = float(dens_of.get(biome, 0.2)) * (stand * 1.6 if ti == 0 else 0.45 + 0.75 * stand)
		# thinned into the edge of a town and none in the middle of one
		var town := 1.0
		for s in sites:
			var dd: float = b.distance_to(s["c"] as Vector2)
			var site_r: float = float(s["r"])
			if dd < site_r * 1.4:
				town = minf(town, smoothstep(site_r * 0.85, site_r * 1.4, dd))
		dens *= town
		if rng.randf() > dens:
			continue
		var opts: Array = species.get(biome, ["bush"])
		var kind: String = opts[rng.randi() % opts.size()]
		var sc: float = rng.randf_range(sc_range.x, sc_range.y)
		var sy: float = sc * rng.randf_range(0.8, 1.35)
		var yaw: float = rng.randf() * TAU
		# and the crown clear of it too
		if roads[k] < 13.0 + float(Scenery.SCAT_CROWN.get(kind, 2.0)) * sc * 0.8:
			continue
		cand.append_array([float(KINDS.find(kind)), x, y, z, sc, sy, yaw, b.x, b.y])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p2 in pts:
		lo = lo.min(p2)
		hi = hi.max(p2)
	var out := {"cand": cand, "gen": gen, "cleared": cleared, "lo": lo, "hi": hi,
		"blo": Vector2(i * size, j * size), "bhi": Vector2((i + 1) * size, (j + 1) * size),
		"ms": float(Time.get_ticks_usec() - t0) * 0.001}
	_mx.lock()
	_results[key] = out
	_mx.unlock()

## Somewhere nothing may stand: an airfield, under a low deck, inside
## anything built, in a crater or ground cleared since. `lim` is what is near
## the tile (`_limits_near`).
func _off_limits(x: float, z: float, y: float, ki: int, sc: float, sy: float,
		b: Vector2, lim: Dictionary) -> bool:
	for fd in (lim["fields"] as Array):
		var l: Vector2 = Sim.field_local(fd, x, z)
		if absf(l.x) < 330.0 and absf(l.y) < Sim.RUNWAY_LEN * 0.5 + 300.0:
			return true
	if lim["dug"] and Craters.dip(x, z) < -0.5:
		return true
	var cleared: PackedFloat32Array = lim["cleared"]
	for c in range(0, cleared.size(), 3):
		if Vector2(b.x - cleared[c], b.y - cleared[c + 1]).length() < cleared[c + 2]:
			return true
	if lim["bridges"]:
		var kind: String = KINDS[ki]
		if Sim.roads.bridge_headroom(x, z, float(Scenery.SCAT_CROWN.get(kind, 2.0)) * sc, y) \
				< float(Scenery.SCAT_TALL.get(kind, 3.0)) * sy + 1.0:
			return true
	if Obstacles.blocks(Vector3(x, y + 0.5, z), 0.4 + sc * 0.6) >= 0:
		return true
	return false

# ------------------------------------------------------------ what changes
## The ground has gone from under `at` (in the chart there is now), out to
## `reach`: what stands there is taken away, and nothing is laid there again.
func bury(at: Vector3, reach: float) -> void:
	var b: Vector3 = Sim.world_to_boot(at)
	_cleared.append_array([b.x, b.z, reach])
	# the tiles it touches laid out again without it: quicker than finding
	# the instances, and the same answer a tile laid out later would give
	for key in _tiles.keys():
		var pts: PackedVector2Array = _tiles[key]["pts"]
		for p in pts:
			if Vector2(p.x - at.x, p.y - at.z).length() < reach:
				var parts: PackedStringArray = String(key).split(":")
				if not _tasks.has(key):
					_ask(int(parts[0]), int(parts[1]), int(parts[2]), key)
				break

## The chart has moved: everything laid out is in the old numbers.
func recharted() -> void:
	_gen += 1
	for key in _tiles.keys():
		_drop(key)
	standing = 0
	_pending.clear()
	_pending_keys.clear()
	_scan_t = 0.0
