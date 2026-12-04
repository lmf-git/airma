class_name BuildingShell
extends Node3D
## A town block that can be knocked about a piece at a time.
##
## A block was one box in the obstacle field and one instance in a multimesh:
## its ground floor was opened up into rooms (`TownSet._hollow`) and the rest
## of it was solid, and a blast either brought the whole of it down or did
## nothing at all. A rocket into the fourth floor of a building left it as it
## was; so did every rocket into its front.
##
## So the walls are bays, a few metres wide, each its own box. The ground
## floor is built that way from the start; the storeys above it are built the
## first time a blast reaches the building (`ensure_upper`), and the block's
## own instance is put away. A blast takes out the bays it reaches -- a hole
## you can see into, shoot through and climb in at -- and a storey that has
## lost most of its walls comes down, and everything above it drops onto
## what is under it. The last storey down is the block down: its heap, as a
## bomb would leave it. A bomb still brings down the whole building at once.

## How wide a bay of wall is, at most.
const BAY := 3.0
## A floor (and a roof).
const SLAB := 0.3
## Share of a storey's outside wall that has to be gone for it to come down.
const GIVE := 0.6

var town: TownSet
## The block, in the field: after `ensure_upper` it is the slab of the first
## floor, which is what a bomb or the mortar wears down and takes away.
var block_id := -1
## Where the block stood when it was registered, for `Scenery`.
var block_at := Vector3.ZERO
var mat: Material
## The building's frame: at its foot (the lowest ground under it), turned with it.
var frame := Transform3D()
var half := Vector2.ONE
## [{"parts": [[size, middle, box id, alive, kind], ...], "mesh": MeshInstance3D,
##   "h": how tall}], from the ground up. Storey 0 is the ground floor. A part's
## kind is "wall" (outside, what holds the storey up), "inner" (a partition),
## "slab" (its floor) or "roof"; middles are in the building's frame.
var storeys: Array = []
var upper := false
## The block's box as `TownSet` left it, to put it back that way (`restore`).
var _block_y := 0.0
var _block_h := 0.0

## The ground floor, as `TownSet._hollow` built it.
func setup(t: TownSet, id: int, at: Vector3, xf: Transform3D, h2: Vector2, m: Material,
		ground_mesh: MeshInstance3D, parts: Array) -> void:
	town = t
	block_id = id
	block_at = at
	frame = xf
	half = h2
	mat = m
	storeys = [{"parts": parts, "mesh": ground_mesh, "h": TownSet.STOREY}]
	_block_y = Obstacles.centre_of(id).y
	_block_h = Obstacles.height_of(id)
	Obstacles.set_shelled(id)

## Put the block's box back the way `TownSet` left it.
func restore() -> void:
	if block_id < 0 or Obstacles.gone(block_id):
		return
	Obstacles.move_y(block_id, _block_y - Obstacles.centre_of(block_id).y)
	Obstacles.set_height(block_id, _block_h)

## A wall `from` to `to` along `along` (in the building's frame), out at `off`,
## from `y0` to `y1`, as bays: [size, middle] each.
static func bays(along: Vector3, off: Vector3, from: float, to: float, y0: float, y1: float,
		thick: float) -> Array:
	var out: Array = []
	if to - from < 0.15 or y1 - y0 < 0.1:
		return out
	var n: int = maxi(1, ceili((to - from) / BAY))
	var w: float = (to - from) / float(n)
	var is_x: bool = absf(along.x) > 0.5
	for k in n:
		var a: float = from + w * float(k)
		var size := Vector3(w, y1 - y0, thick) if is_x else Vector3(thick, y1 - y0, w)
		out.append([size, off + along * (a + w * 0.5) + Vector3(0, (y0 + y1) * 0.5, 0)])
	return out

## How wide a tile of roof or floor is, at most.
const TILE := 4.0

## A roof or a floor, `y` its middle in the building's frame, as tiles: [size, middle] each.
func tiles(y: float) -> Array:
	var out: Array = []
	var nx: int = maxi(1, ceili(half.x * 2.0 / TILE))
	var nz: int = maxi(1, ceili(half.y * 2.0 / TILE))
	var w := Vector2(half.x * 2.0 / float(nx), half.y * 2.0 / float(nz))
	for i in nx:
		for j in nz:
			out.append([Vector3(w.x, SLAB, w.y), Vector3(-half.x + w.x * (float(i) + 0.5), y,
				-half.y + w.y * (float(j) + 0.5))])
	return out

## The storeys above the ground floor, in place of the solid block.
func ensure_upper() -> void:
	if upper or Obstacles.gone(block_id):
		return
	upper = true
	var base: float = Obstacles.centre_of(block_id).y
	var top: float = Obstacles.top_of(block_id)
	var n: int = maxi(1, roundi((top - base) / TownSet.STOREY))
	var sh: float = (top - base) / float(n)
	# the block is now the first floor's slab, and nothing is drawn of it
	Obstacles.set_height(block_id, SLAB)
	if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
		town.scenery.hide_block(block_at)
	var yaw: float = frame.basis.get_euler().y
	var t := TownSet.WALL_T
	for k in n:
		var y0: float = base - frame.origin.y + sh * float(k)
		var parts: Array = []
		if k == 0:
			parts.append([Vector3(half.x * 2.0, SLAB, half.y * 2.0), Vector3(0, y0 + SLAB * 0.5, 0),
				block_id, true, "slab"])
		else:
			# in tiles, as the roof is: a shell that comes in at the roof
			# goes on down through the floors under it
			for r in tiles(y0 + SLAB * 0.5):
				parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "slab"])
		var wall_top: float = y0 + sh - (SLAB if k == n - 1 else 0.0)
		for f in [[Vector3(1, 0, 0), Vector3(0, 0, half.y - t * 0.5), half.x],
				[Vector3(1, 0, 0), Vector3(0, 0, -half.y + t * 0.5), half.x],
				[Vector3(0, 0, 1), Vector3(half.x - t * 0.5, 0, 0), half.y - t],
				[Vector3(0, 0, 1), Vector3(-half.x + t * 0.5, 0, 0), half.y - t]]:
			for b in bays(f[0], f[1], -float(f[2]), float(f[2]), y0 + SLAB, wall_top, t):
				parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		if k == n - 1:
			# in tiles, as the walls are in bays: a shell through the roof
			# is a hole in it, not the roof gone or the roof untouched
			for r in tiles(y0 + sh - SLAB * 0.5):
				parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "roof"])
		var mi := MeshInstance3D.new()
		mi.name = "Storey"
		add_child(mi)
		storeys.append({"parts": parts, "mesh": mi, "h": sh})
		_draw(storeys.size() - 1)

func _box(size: Vector3, mid: Vector3, yaw: float) -> int:
	var id: int = Obstacles.add_box(frame * (mid - Vector3(0, size.y * 0.5, 0)), size.x * 0.5,
		size.y, size.z * 0.5, yaw)
	town._boxes.append(id)
	return id

## Draw one storey from what is left of it.
func _draw(k: int) -> void:
	var s: Dictionary = storeys[k]
	var mi: MeshInstance3D = s["mesh"]
	if not is_instance_valid(mi):
		return
	var st := MeshKit.begin()
	var any := false
	for p in s["parts"]:
		if not bool(p[3]):
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		# what stands on the ground goes a little way into it
		var deep: float = TownSet.DEEP if mid.y - size.y * 0.5 <= 0.05 else 0.0
		MeshKit.box(st, size + Vector3(0, deep, 0), mid - Vector3(0, deep * 0.5, 0))
		any = true
	mi.mesh = MeshKit.finish(st, mat) if any else null
	if k > 0:
		mi.global_transform = frame

## A blast at `at`, `r` across: every bay of wall it reaches goes, and any
## storey left with too little wall comes down. Returns how many bays went.
func blast(at: Vector3, r: float) -> int:
	if Obstacles.gone(block_id):
		return 0
	var lp: Vector3 = frame.affine_inverse() * at
	# not near it at all
	if absf(lp.x) > half.x + r or absf(lp.z) > half.y + r:
		return 0
	# reaching above the ground floor: the storeys over it are built now
	if lp.y + r > TownSet.STOREY - 0.2:
		ensure_upper()
	var world: Node = get_tree().current_scene
	# whoever brought it down is who killed anyone under it
	if is_instance_valid(Effects.credit):
		_crusher = Effects.credit
	var gone := 0
	for k in storeys.size():
		var s: Dictionary = storeys[k]
		var changed := false
		for p in s["parts"]:
			if not bool(p[3]) or not (String(p[4]) in ["wall", "inner", "roof", "slab"]) \
					or int(p[2]) == block_id:
				continue
			if _dist(lp, p[0], p[1]) > r:
				continue
			p[3] = false
			changed = true
			gone += 1
			if int(p[2]) >= 0:
				Obstacles.remove(int(p[2]))
			_rubble(world, p[0], p[1], lp)
		if changed:
			_draw(k)
	if gone > 0:
		Effects.dust(world, at, clampf(r, 1.5, 4.0))
		Effects.wake_debris(frame, half, lp.y - r)
		Sfx.play_at(world, "thump", at, -2.0, randf_range(0.8, 1.1), 400.0)
		_settle()
	return gone

## The ground has gone from under part of it: a crater `r` across at `at`.
## Every bay of the ground floor standing over the hole goes -- walls and
## partitions -- and with them whatever of the building they held up, as
## `_settle` finds it. A hole under the middle and none of the walls holds
## nothing up and takes nothing down.
func undermine(at: Vector3, r: float) -> int:
	if Obstacles.gone(block_id) or storeys.is_empty():
		return 0
	var lp: Vector3 = frame.affine_inverse() * at
	if absf(lp.x) > half.x + r or absf(lp.z) > half.y + r:
		return 0
	var world: Node = get_tree().current_scene
	var gone := 0
	var s: Dictionary = storeys[0]
	for p in s["parts"]:
		if not bool(p[3]) or not (String(p[4]) in ["wall", "inner"]):
			continue
		var mid: Vector3 = p[1]
		var size: Vector3 = p[0]
		# across the ground only: how far the hole is from the foot of the bay
		var d: Vector2 = (Vector2(lp.x, lp.z) - Vector2(mid.x, mid.z)).abs() \
			- Vector2(size.x, size.z) * 0.5
		if Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() > r * 0.85:
			continue
		p[3] = false
		gone += 1
		if int(p[2]) >= 0:
			Obstacles.remove(int(p[2]))
		if randf() < 0.5:
			_rubble(world, size, mid, Vector3(lp.x, mid.y, lp.z))
	if gone > 0:
		# what is over the ground floor is what it is holding up: it has to
		# be there to be held up, or to come down
		ensure_upper()
		# A face that has lost most of its footing cannot stand on the rest:
		# that side goes, and the building with it.
		if _worst_face() >= FACE_GIVE:
			for p in s["parts"]:
				if bool(p[3]) and String(p[4]) in ["wall", "inner"]:
					p[3] = false
					if int(p[2]) >= 0:
						Obstacles.remove(int(p[2]))
		_draw(0)
		Effects.wake_debris(frame, half, -1.0)
		_settle()
	return gone

## Share of one face's ground floor wall gone that brings a building down.
const FACE_GIVE := 0.6

## The most of any one face of the ground floor that has gone, 0 to 1.
func _worst_face() -> float:
	var all := {}
	var lost := {}
	for p in (storeys[0] as Dictionary)["parts"]:
		if String(p[4]) != "wall":
			continue
		var mid: Vector3 = p[1]
		var size: Vector3 = p[0]
		var face := ""
		if absf(mid.z) > half.y - 1.0:
			face = "z+" if mid.z > 0.0 else "z-"
		elif absf(mid.x) > half.x - 1.0:
			face = "x+" if mid.x > 0.0 else "x-"
		else:
			continue
		var a: float = maxf(size.x, size.z) * size.y
		all[face] = float(all.get(face, 0.0)) + a
		if not bool(p[3]):
			lost[face] = float(lost.get(face, 0.0)) + a
	var worst := 0.0
	for f in all:
		if float(all[f]) > 0.0:
			worst = maxf(worst, float(lost.get(f, 0.0)) / float(all[f]))
	return worst

## Distance from `p` to a box of `size` about `mid`, all in the building's frame.
static func _dist(p: Vector3, size: Vector3, mid: Vector3) -> float:
	var d: Vector3 = (p - mid).abs() - size * 0.5
	return Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length()

## A bay of wall blown out: lumps of it, away from the blast.
func _rubble(world: Node, size: Vector3, mid: Vector3, from: Vector3) -> void:
	var away: Vector3 = (mid - from)
	away.y = 0.0
	away = frame.basis * (away.normalized() if away.length() > 0.1 else Vector3(mid.x, 0, mid.z).normalized())
	var n: int = clampi(int(size.x * size.y * size.z / 0.6) + 2, 2, 5)
	for i in n:
		var sz := Vector3(randf_range(0.25, 0.7), randf_range(0.2, 0.5), randf_range(0.25, 0.6))
		var at: Vector3 = frame * (mid + Vector3(randf_range(-0.4, 0.4) * size.x,
			randf_range(-0.4, 0.4) * size.y, randf_range(-0.4, 0.4) * size.z))
		town._piece(world, mat, sz, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at),
			away * randf_range(1.0, 4.0) + Vector3(0, randf_range(0.5, 3.0), 0), 6.0)

## How much more wall a storey needs for each storey standing on it. The
## ground floor of a nine storey block held the whole of it up on two fifths
## of its walls, as a garden shed would; it carries eight floors.
const LOAD := 0.045
## The most of its wall a storey can need: even under twenty floors a ground
## floor with most of its walls standing holds.
const NEED_MAX := 0.85

## Is a collapse working its way down? One storey at a time, each when what
## fell onto it has landed.
var _settling := false

## What storey `k` needs left of its walls to hold up what is over it.
func _need(k: int) -> float:
	return minf(1.0 - GIVE + LOAD * float(storeys.size() - 1 - k), NEED_MAX)

## Any storey without enough wall left to hold up what is over it comes down,
## the lowest first, and then -- when what it held up has landed -- anything
## that landing has left too weak, and so on down: a building that loses a
## floor low down pancakes, as they do.
func _settle() -> void:
	if _settling:
		return
	for k in storeys.size():
		if Obstacles.gone(block_id):
			return
		if _left(k) >= _need(k):
			continue
		var t: float = _fall(k)
		if Obstacles.gone(block_id) or not is_inside_tree():
			return
		_settling = true
		get_tree().create_timer(maxf(t, 0.2), false).timeout.connect(func() -> void:
			_settling = false
			if is_instance_valid(self) and is_inside_tree():
				_settle())
		return

## How much of a storey's outside wall is still there, 0 to 1.
func _left(k: int) -> float:
	var all := 0.0
	var up := 0.0
	for p in (storeys[k] as Dictionary)["parts"]:
		if String(p[4]) != "wall":
			continue
		var a: float = (p[0] as Vector3).x * (p[0] as Vector3).y + (p[0] as Vector3).z * (p[0] as Vector3).y
		all += a
		if bool(p[3]):
			up += a
	return up / all if all > 0.0 else 1.0

## The most bays of a storey that come down that throw lumps.
const FALL_LUMPS := 12

## Storey `k` comes down: its walls go, and every storey above drops by its
## height onto its floor (the ground, for the ground floor). Returns how long
## the drop takes to land, for what comes next to wait on.
func _fall(k: int) -> float:
	var _pf := Sim.prof_at()
	var t: float = _fall_now(k)
	Sim.prof_end(&"town.fall", _pf)
	return t

func _fall_now(k: int) -> float:
	# what is over it has to be there to come down
	ensure_upper()
	var world: Node = get_tree().current_scene
	var s: Dictionary = storeys[k]
	var h: float = s["h"]
	var keep: Array = []
	# lumps from some of its walls, not all: the dust is most of a storey
	# coming down, and every lump is something falling, each tick, until it lands
	var lumps := 0
	for p in s["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) in ["wall", "inner"]:
			p[3] = false
			if int(p[2]) >= 0:
				Obstacles.remove(int(p[2]))
			if lumps < FALL_LUMPS and randf() < 0.5:
				lumps += 1
				_rubble(world, p[0], p[1], Vector3(0, (p[1] as Vector3).y, 0))
		elif String(p[4]) == "roof":
			# with nothing under it the roof comes down too
			p[3] = false
			if int(p[2]) >= 0:
				Obstacles.remove(int(p[2]))
		else:
			keep.append(p)
	if k == 0:
		# the ground floor's glass goes with its walls
		var gm: MeshInstance3D = s["mesh"]
		if is_instance_valid(gm):
			for ch in gm.get_children():
				if ch.name.begins_with("Pane"):
					ch.queue_free()
	var drop_t: float = sqrt(2.0 * h / 9.81)
	var above_n: int = storeys.size() - 1 - k
	# anyone in the storey is under what comes down onto it
	var lo: float = _floor_y(k)
	_after(drop_t * 0.8, func() -> void: _crush(lo, lo + h))
	if k + 1 >= storeys.size():
		# The top storey, or the only one. What it had for a floor is the
		# roof of the storey under it now.
		if k == 0:
			s["parts"] = keep
			_draw(0)
			_dust(world, k, h, 1.0)
			_down()
			return drop_t
		var under: Dictionary = storeys[k - 1]
		for p in keep:
			p[4] = "roof"
			p[1] = (p[1] as Vector3) - Vector3(0, h, 0)
			if bool(p[3]) and int(p[2]) >= 0:
				Obstacles.move_y(int(p[2]), -h)
			(under["parts"] as Array).append(p)
		var mi: MeshInstance3D = s["mesh"]
		storeys.remove_at(k)
		if is_instance_valid(mi):
			mi.queue_free()
		_land(k - 1, 1)
		_draw(k - 1)
		_drop(k - 1, h, drop_t)
		_after(drop_t, func() -> void: _dust(world, k - 1, h, 0.5))
		Effects.wake_debris(frame, half, _floor_y(k - 1) - 0.5)
		return drop_t
	# What it held up drops onto what is under it. This storey keeps its floor
	# (its slab; the ground, for the ground floor); the storey above loses its
	# slab, which lands on that -- except the first floor's, which is the
	# block itself, and lies on the ground as the floor of what is left.
	var above: Dictionary = storeys[k + 1]
	for j in range(k + 1, storeys.size()):
		for p in (storeys[j] as Dictionary)["parts"]:
			p[1] = (p[1] as Vector3) - Vector3(0, h, 0)
			if bool(p[3]) and int(p[2]) >= 0:
				Obstacles.move_y(int(p[2]), -h)
	for p in above["parts"]:
		if not bool(p[3]):
			continue
		if String(p[4]) == "slab" and int(p[2]) != block_id:
			p[3] = false
			if int(p[2]) >= 0:
				Obstacles.remove(int(p[2]))
			continue
		keep.append(p)
	s["parts"] = keep
	s["h"] = above["h"]
	var gone_mi: MeshInstance3D = above["mesh"]
	storeys.remove_at(k + 1)
	if is_instance_valid(gone_mi):
		gone_mi.queue_free()
	_land(k, above_n)
	for j in range(k, storeys.size()):
		_draw(j)
		_drop(j, h, drop_t)
	# the dust as it lands, not as it lets go
	_after(drop_t, func() -> void: _dust(world, k, h, minf(0.4 + 0.12 * above_n, 1.0)))
	# and anything lying on a floor that has just come down a storey
	Effects.wake_debris(frame, half, _floor_y(k) - 0.5)
	return drop_t

## Who set the last blast off against it: a collapse is theirs.
var _crusher: Node = null

## Everyone standing in the building between `lo` and `hi` (its frame) when
## what was over them lands: men on foot and the player alike. A storey coming
## down onto the men in it left them standing in the rubble.
func _crush(lo: float, hi: float) -> void:
	if not is_inside_tree():
		return
	var inv: Transform3D = frame.affine_inverse()
	var who: Array = get_tree().get_nodes_in_group("infantry")
	for n in get_tree().get_nodes_in_group("hittable"):
		if n is Walker and not who.has(n):
			who.append(n)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for n in who:
		if not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var lp: Vector3 = inv * (n as Node3D).global_position
		if absf(lp.x) > half.x + 0.2 or absf(lp.z) > half.y + 0.2 \
				or lp.y < lo - 0.6 or lp.y > hi - 0.3:
			continue
		n.take_hit(1000.0, _crusher if is_instance_valid(_crusher) else null)
	KillFeed.cause = was_cause

## `n` storeys have come down onto storey `k`: the more that fell, the more of
## its walls the landing knocks out. The same bays on every machine in a
## match: chosen by where they are in the list, not at random.
func _land(k: int, n: int) -> void:
	var frac: float = clampf(0.22 + 0.09 * float(n), 0.22, 0.85)
	var i := 0
	for p in (storeys[k] as Dictionary)["parts"]:
		if not (String(p[4]) in ["wall", "inner"]) or not bool(p[3]):
			continue
		i += 1
		if fmod(float(i) * 0.618034, 1.0) < frac:
			p[3] = false
			if int(p[2]) >= 0:
				Obstacles.remove(int(p[2]))

## Storey `k`'s drawing falls the last `h` into place over `t` seconds, as a
## thing dropped does: it was there one frame and a storey lower the next.
func _drop(k: int, h: float, t: float) -> void:
	var mi: MeshInstance3D = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mi) or mi.mesh == null:
		return
	var rest: Transform3D = mi.global_transform
	var up: Vector3 = frame.basis.y.normalized() * h
	mi.global_transform = Transform3D(rest.basis, rest.origin + up)
	var tw := mi.create_tween()
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(mi):
			mi.global_transform = Transform3D(rest.basis, rest.origin + up * (1.0 - f * f)),
		0.0, 1.0, t)

func _after(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(func() -> void:
		if is_instance_valid(self):
			f.call())

## The dust of storey `k` coming down, `h` high.
func _dust(world: Node, k: int, h: float, strength: float) -> void:
	if not is_instance_valid(world):
		return
	var lo: float = _floor_y(k) if k < storeys.size() else 0.0
	CollapseDust.burst(world, frame, half, lo, lo + h * 1.4, strength)
	Sfx.play_at(world, "thump", frame * Vector3(0, lo, 0), 4.0, 0.55, 1200.0)

## Where storey `k`'s floor is, in the building's frame.
func _floor_y(k: int) -> float:
	var lo := INF
	for p in (storeys[k] as Dictionary)["parts"]:
		lo = minf(lo, (p[1] as Vector3).y - (p[0] as Vector3).y * 0.5)
	return 0.0 if lo == INF else lo

## Nothing left standing: the block comes down to its heap, as a bomb leaves it.
func _down() -> void:
	if Obstacles.gone(block_id):
		return
	CollapseDust.burst(get_tree().current_scene, frame, half, 0.0, _block_h * 0.6, 1.0)
	Effects.wake_debris(frame, half, -1.0)
	# its box as tall as the building was, so its heap is that building's
	restore()
	var c: Vector3 = Obstacles.centre_of(block_id)
	for s in storeys:
		for p in (s as Dictionary)["parts"]:
			if int(p[2]) >= 0 and int(p[2]) != block_id:
				Obstacles.remove(int(p[2]))
	if Scenery.current != null and is_instance_valid(Scenery.current):
		Scenery.current.damage_area(Vector3(c.x, c.y, c.z), 0.5)

## Every box that is still standing: for whoever takes it all away.
func boxes() -> Array:
	var out: Array = []
	for s in storeys:
		for p in (s as Dictionary)["parts"]:
			if bool(p[3]) and int(p[2]) >= 0 and int(p[2]) != block_id:
				out.append(int(p[2]))
	return out
