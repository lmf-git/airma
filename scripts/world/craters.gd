class_name Craters
extends Node3D
## Holes blown in the ground.
##
## The ground was a height field nothing could change: a bomb, a 105 or a
## mortar bomb went off on it and left it exactly as it was -- a road under a
## heap of rubble with its markings still bright, a house standing on air that
## was not there, the trees still growing out of where a crater should be.
##
## A crater is a bowl and a lip, kept in a list; `dip` is what all of them do to
## the ground at a point, and `Sim.height_at` adds it, so whatever stands,
## drives, lands or falls goes down into the hole. The terrain mesh is fifteen
## metres a cell at its finest and cannot draw a hole three metres across, so a
## crater is drawn as a patch of its own: a fine disc of the same ground
## material, with the terrain under it left out (`craters` in the ground
## shader). In it the ground is turned earth, and no road is painted there.
##
## What stood on the ground that went goes with it: the walls of a building
## over it, the clutter in the street and the trees, none of it put back
## (`dig`, and `TownSet._room` for what a town sets out afresh).

## Lip beyond the bowl, as a share of its radius.
const LIP := 0.35
## The deepest the ground goes under any one point, however many land there.
const DEEPEST := 90.0
## Kept, at most; past this, a new one only deepens the nearest.
const MAX := 700
## How many the terrain shader leaves holes for, nearest the eye first.
const SHADER_N := 48
## And out to how far.
const SHADER_REACH := 6000.0
## The hash the dip is looked up through, metres a cell.
const HASH := 16.0

## [at (now), boot (as dug, in the chart the world was built on), r, depth,
##  patch MeshInstance3D, the terrain detail it was drawn against]
static var list: Array = []
static var _hash: Dictionary = {}
## Bumped every time one is dug or deepened: for whatever caches the ground.
static var generation := 0
static var current: Craters = null
## How many have been dug, all told: for the tests.
static var dug := 0

const AT := 0
const BOOT := 1
const R := 2
const DEPTH := 3
const MI := 4
const LOD := 5

static func clear() -> void:
	for c in list:
		if is_instance_valid(c[MI]):
			(c[MI] as Node).queue_free()
	list.clear()
	_hash.clear()
	generation += 1
	if is_instance_valid(current):
		current._dirty = true

## What the craters do to the ground at (x, z): nought, or how far down (or,
## on a lip, up) it goes.
static func dip(x: float, z: float) -> float:
	if list.is_empty():
		return 0.0
	var cell: Variant = _hash.get(Vector2i(floori(x / HASH), floori(z / HASH)))
	if cell == null:
		return 0.0
	var dy := 0.0
	for i in (cell as PackedInt32Array):
		var c: Array = list[i]
		var at: Vector3 = c[AT]
		var r: float = c[R]
		var dx: float = x - at.x
		var dz: float = z - at.z
		var d2: float = dx * dx + dz * dz
		var out: float = r * (1.0 + LIP)
		if d2 >= out * out:
			continue
		var s: float = sqrt(d2) / r
		var depth: float = c[DEPTH]
		if s < 1.0:
			var b: float = 1.0 - s * s
			dy -= depth * b * b
		# (No lip thrown up round it: drawn proud of the ground, it stood off
		# the terrain round every crater as a ring. The thrown earth is in the
		# colour, out to the end of LIP, and nothing is raised.)
	return maxf(dy, -DEEPEST)

## What one crater (an entry of `list`, or a copy of one) does to the ground
## at (x, z) on its own.
static func _bowl(c: Array, x: float, z: float) -> float:
	var at: Vector3 = c[AT]
	var r: float = c[R]
	var d2: float = (x - at.x) * (x - at.x) + (z - at.z) * (z - at.z)
	if d2 >= r * r:
		return 0.0
	var b: float = 1.0 - d2 / (r * r)
	return -float(c[DEPTH]) * b * b

## Is (x, z) in a crater, within `pad` of its lip?
static func in_any(x: float, z: float, pad := 0.0) -> bool:
	if list.is_empty():
		return false
	var cell: Variant = _hash.get(Vector2i(floori(x / HASH), floori(z / HASH)))
	if cell == null and pad <= 0.0:
		return false
	for c in _near(x, z, pad):
		var at: Vector3 = c[AT]
		var reach: float = float(c[R]) * (1.0 + LIP) + pad
		if Vector2(x - at.x, z - at.z).length_squared() < reach * reach:
			return true
	return false

static func _near(x: float, z: float, pad: float) -> Array:
	var out: Array = []
	var seen := {}
	var n: int = ceili(pad / HASH)
	var cx: int = floori(x / HASH)
	var cz: int = floori(z / HASH)
	for j in range(cz - n, cz + n + 1):
		for i in range(cx - n, cx + n + 1):
			var cell: Variant = _hash.get(Vector2i(i, j))
			if cell == null:
				continue
			for k in (cell as PackedInt32Array):
				if not seen.has(k):
					seen[k] = true
					out.append(list[k])
	return out

static func _file(i: int) -> void:
	var c: Array = list[i]
	var at: Vector3 = c[AT]
	var reach: float = float(c[R]) * (1.0 + LIP)
	for j in range(floori((at.z - reach) / HASH), floori((at.z + reach) / HASH) + 1):
		for k in range(floori((at.x - reach) / HASH), floori((at.x + reach) / HASH) + 1):
			var key := Vector2i(k, j)
			var arr: PackedInt32Array = _hash.get(key, PackedInt32Array())
			if not arr.has(i):
				arr.append(i)
			_hash[key] = arr

static func _refile() -> void:
	_hash.clear()
	for i in list.size():
		_file(i)

# ------------------------------------------------------------------ digging
## An explosion of `radius` (its fireball, as `Effects.explosion` has it) at
## `pos`: a crater, if it went off on the ground and was big enough to make
## one. Not on a roof, a bridge deck or a ship's deck, and not in the water.
static func blast(pos: Vector3, radius: float) -> void:
	if radius < 4.0:
		return
	var r: float = clampf(radius * 0.22, 0.8, 30.0)
	var g: float = Sim.height_at(pos.x, pos.z)
	if pos.y - g > r * 1.2:
		return                                # an air burst
	if not Sim.decks.is_empty() and Sim.deck_height(pos.x, pos.z) > -1e8:
		return
	if g < Sim.sea_at(pos.x, pos.z) + 0.3:
		return
	# something built between it and the ground: a roof, a deck, a floor
	if Obstacles.floor_under(pos.x, pos.z, pos.y + 0.3) > g + 0.6:
		return
	if Sim.roads.bridge_floor(pos.x, pos.z, pos.y + 0.3) > g + 1.0:
		return
	dig(Vector3(pos.x, g, pos.z), r, r * 0.32)

## A nuclear burst on the ground at `at`, killing out to `lethal`: a crater out
## of all proportion to a shell's. The tactical one is ninety metres across and
## a dozen deep; the strategic one is six hundred across and sixty deep.
static func nuke(at: Vector3, lethal: float) -> void:
	var big: bool = lethal > 300.0
	var r: float = lethal * (0.2 if big else 0.55)
	var g: float = Sim.height_at(at.x, at.z)
	if g < Sim.sea_at(at.x, at.z) + 0.3:
		return
	# a warhead fused to go off over its mark still digs, unless it was
	# high enough to be a true air burst
	if at.y - g > lethal * 0.6:
		return
	dig(Vector3(at.x, g, at.z), r, r * (0.2 if big else 0.28))

## A crater `r` across the bowl and `depth` deep at `at` (on the ground).
static func dig(at: Vector3, r: float, depth: float) -> void:
	# one into another makes the one deeper and wider, not two
	var best := -1
	var bd := INF
	for c_i in _near_idx(at.x, at.z, r * 2.0):
		var c: Array = list[c_i]
		var d: float = Vector2(at.x - (c[AT] as Vector3).x, at.z - (c[AT] as Vector3).z).length()
		if d < maxf(r, float(c[R])) * 0.5 and d < bd:
			bd = d
			best = c_i
	if best < 0 and list.size() >= MAX:
		# full: the nearest takes it, wherever it is
		for i in list.size():
			var d2: float = Vector2(at.x - (list[i][AT] as Vector3).x,
				at.z - (list[i][AT] as Vector3).z).length()
			if d2 < bd:
				bd = d2
				best = i
		if best < 0:
			return
	# what the ground was before, so whatever was lying on it can be let down
	# by as much as it has gone down (`_settle`)
	var was: Array = (list[best] as Array).duplicate() if best >= 0 else []
	if best >= 0:
		var c: Array = list[best]
		if r > float(c[R]) * 2.0:
			# a far bigger one swallows it: its own middle, its own size
			if is_instance_valid(c[MI]):
				(c[MI] as Node).queue_free()
			c[MI] = null
			c[LOD] = -1
			c[AT] = at
			c[BOOT] = Sim.world_to_boot(at)
			c[R] = r
			c[DEPTH] = maxf(depth, float(c[DEPTH]))
			_refile()
		else:
			c[R] = minf(maxf(float(c[R]), r) + r * 0.15, maxf(30.0, maxf(float(c[R]), r)))
			c[DEPTH] = minf(float(c[DEPTH]) + depth * 0.5, float(c[R]) * 0.55)
			_file(best)
	else:
		list.append([at, Sim.world_to_boot(at), r, depth, null, -1])
		_file(list.size() - 1)
		best = list.size() - 1
	dug += 1
	generation += 1
	var c2: Array = list[best]
	var reach: float = float(c2[R]) * (1.0 + LIP)
	if is_instance_valid(current):
		current._redraw_near(Vector3(at.x, 0.0, at.z), reach)
		current._dirty = true
	_undermine(c2[AT], float(c2[R]), reach)
	var now: Array = (list[best] as Array).duplicate()
	var reach2: float = maxf(reach, float(was[R]) * (1.0 + LIP) if not was.is_empty() else 0.0)
	_settle(now[AT], reach2, func(x: float, z: float) -> float:
		return _bowl(now, x, z) - (_bowl(was, x, z) if not was.is_empty() else 0.0))

static func _near_idx(x: float, z: float, pad: float) -> Array:
	var out: Array = []
	var seen := {}
	var n: int = ceili(pad / HASH)
	var cx: int = floori(x / HASH)
	var cz: int = floori(z / HASH)
	for j in range(cz - n, cz + n + 1):
		for i in range(cx - n, cx + n + 1):
			var cell: Variant = _hash.get(Vector2i(i, j))
			if cell == null:
				continue
			for k in (cell as PackedInt32Array):
				if not seen.has(k):
					seen[k] = true
					out.append(k)
	return out

## What stood on the ground that has gone: walls over it, the clutter and the
## trees in it, the furniture in the street.
static func _undermine(at: Vector3, r: float, reach: float) -> void:
	var _pu := Sim.prof_at()
	# the town's own first: its props go as props, not as heaps of rubble
	for t in TownSet.live:
		if is_instance_valid(t):
			(t as TownSet).undermine(at, r, reach)
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() > 6 and is_instance_valid(h[6]):
				(h[6] as BuildingShell).undermine(at, r)
	var down: PackedInt32Array = Obstacles.undermine(at, r)
	if Scenery.current != null and is_instance_valid(Scenery.current):
		var sc: Scenery = Scenery.current
		sc.bury(at, reach)
		sc.undermine_bridges(at, r, Effects.credit if is_instance_valid(Effects.credit) else null)
		if not down.is_empty():
			var fell_r := reach
			for id in down:
				fell_r = maxf(fell_r, Vector2(Obstacles.centre_of(id).x - at.x,
					Obstacles.centre_of(id).z - at.z).length() + 1.0)
			sc._fell(at, fell_r, true)
	Sim.prof_end(&"craters.undermine", _pu)

## The ground within `reach` of `at` has gone down by `drop.call(x, z)`
## (negative) wherever it went down: whatever was lying on it comes down with
## it, or, deep in the bowl, went with the earth. A nuke flattens a town and
## then digs: its heaps, its squashed blocks, the solid heaps in the obstacle
## field, the blood on the road and the bodies on their patches of floor were
## all left in the air over the hole.
const GONE_WITH_IT := 1.0

static func _settle(at: Vector3, reach: float, drop: Callable) -> void:
	var _ps := Sim.prof_at()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var near := func(n: Node3D) -> bool:
		var p: Vector3 = n.global_position
		return Vector2(p.x - at.x, p.z - at.z).length() < reach
	# the obstacle field: heaps deep in the bowl go; the rest down with it
	Obstacles.sink(at, reach, drop, GONE_WITH_IT)
	# the drawn heaps of what came down
	for n in tree.get_nodes_in_group("rubble"):
		if n is Scenery.Rubble and near.call(n):
			var p1: Vector3 = (n as Node3D).global_position
			var d1: float = drop.call(p1.x, p1.z)
			if d1 < -GONE_WITH_IT:
				(n as Node).queue_free()
			elif d1 < -0.02:
				(n as Node3D).global_position.y += d1
	# blood, and holes in the ground
	for n in tree.get_nodes_in_group("pools"):
		if near.call(n):
			var p2: Vector3 = (n as Node3D).global_position
			if drop.call(p2.x, p2.z) < -0.02:
				(n as Node).queue_free()
	for n in tree.get_nodes_in_group("bullet_hole"):
		if n is Node3D and near.call(n):
			var p3: Vector3 = (n as Node3D).global_position
			var d3: float = drop.call(p3.x, p3.z)
			if d3 < -0.02 and p3.y - (Sim.height_at(p3.x, p3.z) - d3) < 0.4:
				(n as Node).queue_free()
	# the pieces lying about: they fall again, onto what is there now
	for n in tree.get_nodes_in_group("wreckage"):
		if n is Node3D and near.call(n) and n.has_method("wake"):
			n.call("wake")
	# what was set down on the ground: dropped weapons, crates, barrels
	for grp in ["pickups", "barrels"]:
		for n in tree.get_nodes_in_group(grp):
			if n is Node3D and near.call(n):
				var p4: Vector3 = (n as Node3D).global_position
				var d4: float = drop.call(p4.x, p4.z)
				if d4 < -0.02 and p4.y - (Sim.height_at(p4.x, p4.z) - d4) < 1.5:
					(n as Node3D).global_position.y += d4
	# the bodies, on their own patches of floor
	for n in tree.get_nodes_in_group("ragdolls"):
		if n is Ragdoll and near.call(n):
			(n as Ragdoll).ground_dropped(drop)
	# the blocks a town set squashed flat where they stood
	for t in TownSet.live:
		if is_instance_valid(t):
			(t as TownSet).settle_flat(at, reach, drop, GONE_WITH_IT)
	Sim.prof_end(&"craters.settle", _ps)

# ------------------------------------------------------------- chart moves
## The chart has moved: every crater is where it was dug on the planet, at the
## numbers the chart there is now gives it, and drawn again there.
static func recharted() -> void:
	for c in list:
		var b: Vector3 = c[BOOT]
		var w: Vector3 = Sim.boot_to_world(b)
		c[AT] = Vector3(w.x, Sim.height_at(w.x, w.z) - dip(w.x, w.z), w.z)
		c[LOD] = -1
		if is_instance_valid(c[MI]):
			(c[MI] as Node).queue_free()
		c[MI] = null
	_refile()
	generation += 1
	if is_instance_valid(current):
		current._dirty = true

# ------------------------------------------------------------------ drawing
var terrain: Terrain = null
var _dirty := true
var _look_t := 0.0
var _last_eye := Vector3(1e12, 0.0, 1e12)
## the craters the shader is cutting holes for, by index
var _cut: Array = []

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _process(delta: float) -> void:
	if list.is_empty():
		if not _cut.is_empty():
			_cut = []
			_push_uniforms()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	_look_t -= delta
	if _dirty or _look_t <= 0.0 or eye.distance_squared_to(_last_eye) > 2500.0:
		_look_t = 0.3
		_dirty = false
		_last_eye = eye
		var _pc := Sim.prof_at()
		_choose(eye)
		_push_uniforms()
		Sim.prof_end(&"craters.draw", _pc)

## The nearest, for the shader; and each of them drawn against the detail the
## terrain is at there now, which moves as the eye does.
## How long a pass may spend drawing patches before it leaves the rest for the
## next one.
const BUILD_USEC := 3000

func _choose(eye: Vector3) -> void:
	var order: Array = []
	for i in list.size():
		var at: Vector3 = list[i][AT]
		# to its edge, not its middle: a nuke's crater is six hundred metres
		# across, and ranked by its middle it lost its place to every shell
		# hole nearer the eye and was neither drawn nor cut
		var d: float = maxf(Vector2(at.x - eye.x, at.z - eye.z).length()
			- float(list[i][R]) * (1.0 + LIP), 0.0)
		# and seen from further the bigger it is: a nuke is watched from a
		# camera kilometres off, and at six it was not drawn at all
		if d < SHADER_REACH + float(list[i][R]) * 150.0:
			# by how big it looks from here, not how near it is: forty-eight
			# shell holes round the eye pushed a nuke's crater out of the set
			# from two hundred metres away. Inside more than one, the biggest.
			var size: float = float(list[i][R]) * (1.0 + LIP)
			order.append([maxf(d, 1.0) / size if d > 0.0 else -size, i])
	order.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	_cut = []
	# those whose drawing is out of date: the ones not drawn at all first, the
	# biggest of those first, then the rest nearest first -- a nuke's crater
	# waited behind every shell hole nearer the eye
	var due: Array = []
	for o in order:
		if _cut.size() >= SHADER_N:
			break
		var i: int = o[1]
		_cut.append(i)
		var c: Array = list[i]
		var lod: int = _lod_at(c[AT], eye)
		if lod != int(c[LOD]) or not is_instance_valid(c[MI]):
			var fresh: bool = not is_instance_valid(c[MI])
			due.append([0 if fresh else 1, -float(c[R]) if fresh else float(o[0]), i, lod])
	due.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and float(a[1]) < float(b[1])))
	var t0: int = Time.get_ticks_usec()
	for k in due.size():
		if k > 0 and Time.get_ticks_usec() - t0 > BUILD_USEC:
			_dirty = true
			break
		_build(int(due[k][2]), int(due[k][3]), eye)
	# patches the shader is not cutting a hole for are under the ground there:
	# hidden, as they would be anyway
	var cutting := {}
	for i in _cut:
		cutting[i] = true
	for i in list.size():
		var mi: Variant = list[i][MI]
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visible = cutting.has(i)

func _lod_at(at: Vector3, eye: Vector3) -> int:
	if Sim.native == null or not Terrain.in_root(at.x, at.z):
		return 0
	return int(Sim.native.terrain_depth_at(at.x, at.z, eye))

## Redraw every patch within `reach` of `at`: a crater dug into the side of
## another changes the ground under both.
func _redraw_near(at: Vector3, reach: float) -> void:
	for c in list:
		var p: Vector3 = c[AT]
		if Vector2(p.x - at.x, p.z - at.z).length() < reach + float(c[R]) * (1.0 + LIP):
			c[LOD] = -2

## The ground as the terrain draws it at (x, z), at a terrain detail `depth`,
## for a batch of points -- without the craters.
func _drawn(pts: PackedVector2Array, depth: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if depth > 0 and Sim.native != null:
		var cell: float = Terrain.ROOT_SPAN / (pow(2.0, float(depth)) * float(Terrain.CELLS))
		out = Sim.native.surfaces_at(pts, cell)
	if out.size() != pts.size():
		out.resize(pts.size())
		for k in pts.size():
			out[k] = Sim.height_at(pts[k].x, pts[k].y) - dip(pts[k].x, pts[k].y)
	return out

## Draw crater `i`: a disc of rings out to the end of its lip, on the ground as
## the terrain draws it, with every crater's dip in it.
func _build(i: int, depth: int, _eye: Vector3) -> void:
	var c: Array = list[i]
	if is_instance_valid(c[MI]):
		(c[MI] as Node).queue_free()
	c[MI] = null
	c[LOD] = depth
	if terrain == null or terrain._mat == null:
		return
	var at: Vector3 = c[AT]
	var r: float = c[R]
	var out: float = r * (1.0 + LIP)
	# finer for a shell hole, coarser for a nuke's, which is hundreds of
	# metres across and would be a hundred thousand vertices at two metres
	var step: float = clampf(r / 7.0, 0.35, maxf(2.0, r / 40.0))
	var nr: int = maxi(4, ceili(out / step))
	var ns: int = clampi(ceili(TAU * out / step), 12, 192)
	var pts := PackedVector2Array()
	pts.append(Vector2(at.x, at.z))
	for k in range(1, nr + 1):
		var rr: float = out * float(k) / float(nr)
		for j in ns:
			var a: float = TAU * float(j) / float(ns)
			pts.append(Vector2(at.x + cos(a) * rr, at.z + sin(a) * rr))
	var base: PackedFloat32Array = _drawn(pts, depth)
	# The terrain morphs each chunk toward its parent level with distance
	# (UV2: the parent's height less this level's, and the chunk's span). The
	# patch has to do the same, or as the ground round it morphed the patch
	# stayed put and stood proud of it.
	var parent: PackedFloat32Array = _drawn(pts, depth - 1) if depth > 1 else base
	var span: float = Terrain.span_at(depth) if depth > 0 else 0.0
	var uv2 := PackedVector2Array()
	uv2.resize(pts.size())
	for k in pts.size():
		uv2[k] = Vector2(parent[k] - base[k] if parent.size() == base.size() else 0.0, span)
	var verts := PackedVector3Array()
	verts.resize(pts.size())
	var cols := PackedColorArray()
	cols.resize(pts.size())
	# the shader drops the flat world's curve itself (`curve_radius`)
	var flat: bool = not Sim.globe
	for k in pts.size():
		var p: Vector2 = pts[k]
		var sunk: float = dip(p.x, p.y)
		var y: float = base[k] + sunk
		if flat:
			y += Sim.planet_drop(p.x, p.y)
		verts[k] = Vector3(p.x - at.x, y, p.y - at.z)
		# how much of it is turned earth: all of the bowl, the lip thinning
		var s: float = Vector2(p.x - at.x, p.y - at.z).length() / r
		# red: how much of it is turned earth; green: how near the middle,
		# where it went off and the earth is blackened
		# ...and anywhere the ground has been dug, by this crater or any other
		# that overlaps it: from its own middle alone, the edge of one patch
		# lying across the next crater's bowl painted the road back into it
		var turned: float = maxf(1.0 - smoothstep(0.85, 1.0 + LIP * 0.9, s),
			smoothstep(0.08, 0.5, -sunk))
		cols[k] = Color(turned, 1.0 - s, 0.0, 1.0)
	var idx := PackedInt32Array()
	for j in ns:
		idx.append_array([0, 1 + (j + 1) % ns, 1 + j])
	for k in range(1, nr):
		var a0: int = 1 + (k - 1) * ns
		var b0: int = 1 + k * ns
		for j in ns:
			var j1: int = (j + 1) % ns
			idx.append_array([a0 + j, a0 + j1, b0 + j1, a0 + j, b0 + j1, b0 + j])
	# a skirt down from the outermost ring, so where the terrain's own detail
	# changes under it the join shows as ground, not as a crack
	var rim0: int = 1 + (nr - 1) * ns
	var sk0: int = verts.size()
	var surf_idx: int = idx.size()
	for j in ns:
		var v: Vector3 = verts[rim0 + j]
		verts.append(v - Vector3(0, 1.2, 0))
		cols.append(Color(0.0, 0.0, 0.0, 1.0))
		uv2.append(uv2[rim0 + j])
	for j in ns:
		var j1: int = (j + 1) % ns
		idx.append_array([rim0 + j, sk0 + j1, rim0 + j1, rim0 + j, sk0 + j, sk0 + j1])
	# normals from the faces, which is all a hole needs
	var nrm := PackedVector3Array()
	nrm.resize(verts.size())
	# (the surface's faces only: with the skirt's in them the rim's normals
	# tipped sideways and the edge was shaded as a dark ring)
	for t in range(0, surf_idx, 3):
		var a1: Vector3 = verts[idx[t]]
		var b1: Vector3 = verts[idx[t + 1]]
		var c1: Vector3 = verts[idx[t + 2]]
		var fn: Vector3 = (c1 - a1).cross(b1 - a1)
		if fn.y < 0.0:
			fn = -fn
		for q in 3:
			nrm[idx[t + q]] += fn
	var tng := PackedFloat32Array()
	tng.resize(verts.size() * 4)
	for k in verts.size():
		var n: Vector3 = nrm[k].normalized() if nrm[k].length() > 1e-6 else Vector3.UP
		if k >= sk0:
			n = nrm[rim0 + (k - sk0)].normalized() if nrm[rim0 + (k - sk0)].length() > 1e-6 else Vector3.UP
		nrm[k] = n
		tng[k * 4] = n.x
		tng[k * 4 + 1] = n.y
		tng[k * 4 + 2] = n.z
		tng[k * 4 + 3] = 1.0
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tng
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Crater"
	mi.mesh = am
	mi.material_override = terrain._mat
	mi.set_instance_shader_parameter("crater_patch", 1.0)
	add_child(mi)
	mi.global_position = Vector3(at.x, 0.0, at.z)
	c[MI] = mi

## The holes the terrain leaves for the patches: each crater's disc, a hair
## inside the patch's edge so the two overlap and nothing shows between.
func _push_uniforms() -> void:
	if terrain == null or terrain._mat == null:
		return
	var arr: Array = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in _cut:
		var c: Array = list[i]
		var at: Vector3 = c[AT]
		var cut: float = float(c[R]) * (1.0 + LIP) - 0.08
		arr.append(Vector4(at.x, at.z, cut * cut, 0.0))
		lo = Vector2(minf(lo.x, at.x - cut), minf(lo.y, at.z - cut))
		hi = Vector2(maxf(hi.x, at.x + cut), maxf(hi.y, at.z + cut))
	while arr.size() < SHADER_N:
		arr.append(Vector4.ZERO)
	var m: ShaderMaterial = terrain._mat
	m.set_shader_parameter("craters", arr)
	m.set_shader_parameter("crater_n", _cut.size())
	m.set_shader_parameter("crater_box", Vector4(lo.x, lo.y, hi.x, hi.y) if not _cut.is_empty()
		else Vector4.ZERO)
