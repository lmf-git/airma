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
## The stair core and lift shaft (`plan_core`), in the building's frame; empty
## for a building with no way up inside it.
var core: Dictionary = {}
## Whether the floors above can be walked: the stairs are standing.
var interior := false
## Every flight's sloping floor (`Obstacles.add_ramp`).
var _ramps: Array = []
## The lift, where there is one.
var lift: Lift = null
## Per storey: where a man can stand at a window, looking out --
## [[local spot, local outward normal], ...].
var windows: Array = []
## Per storey: its route grid, built the first time someone asks (`_grid`).
var _grids: Dictionary = {}
## The style the walls are drawn in (`Facade`).
var style := Color()
## The block's box as `TownSet` left it, to put it back that way (`restore`).
var _block_y := 0.0
var _block_h := 0.0
var _block_c := Vector3.ZERO
## The ground floor's level in the frame (`_ground_floor_y`).
var _gfy := 0.0
var _block_half := Vector2.ONE

## The ground floor, as `TownSet._hollow` built it.
func setup(t: TownSet, id: int, at: Vector3, xf: Transform3D, h2: Vector2, m: Material,
		ground_mesh: MeshInstance3D, parts: Array, core_plan := {}) -> void:
	core = core_plan
	town = t
	block_id = id
	block_at = at
	frame = xf
	half = h2
	mat = m
	storeys = [{"parts": parts, "mesh": ground_mesh, "h": TownSet.STOREY}]
	_block_y = Obstacles.centre_of(id).y
	_block_h = Obstacles.height_of(id)
	_block_c = Obstacles.centre_of(id)
	_block_half = Obstacles.half_of(id)
	_plan_base = _block_c.y
	_plan_n = maxi(1, roundi(_block_h / TownSet.STOREY))
	_plan_sh = _block_h / float(_plan_n)
	_built_top = _plan_base - frame.origin.y
	_gfy = _block_c.y - TownSet.STOREY - frame.origin.y
	Obstacles.set_shelled(id)

## Put the block's box back the way `TownSet` left it.
func restore() -> void:
	if block_id < 0 or Obstacles.gone(block_id):
		return
	_break_core()
	# the first floor's slab may have been cut down to a tile of itself
	Obstacles.reshape(block_id, _block_c, _block_half.x, _block_h, _block_half.y)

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

## The storeys above the ground floor, in place of the solid block. In a
## building with a stair core (`core`), the floors the stairs go up to were
## built to be gone into (`build_interior`); this builds what is over them,
## the first time a blast reaches past them, as walls with their windows and
## floors -- and, with no stair core, everything over the ground floor.
func ensure_upper() -> void:
	if upper or Obstacles.gone(block_id):
		return
	upper = true
	if windows.is_empty():
		windows.append([])
	var yaw: float = frame.basis.get_euler().y
	var from_j: int = storeys.size()
	# the block is now the first tile of the lowest floor left to build,
	# and nothing is drawn of it
	if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
		town.scenery.hide_block(block_at)
	for j in range(from_j, _plan_n + 1):
		_build_storey(j, false, yaw, j == from_j)

## Storey `j` (1 the first floor) of the `_plan_n` over the ground floor:
## `inside`, a floor to be gone into -- holes for the stairs, rooms, the
## stairwell, the next flight up -- or walls and floors only. With `block`
## the block's own box is the first tile of its floor.
func _build_storey(j: int, inside: bool, yaw: float, block: bool) -> void:
	var n: int = _plan_n
	var sh: float = _plan_sh
	var t := TownSet.WALL_T
	var y0: float = _plan_base - frame.origin.y + sh * float(j - 1)
	var fy: float = y0 + SLAB
	var parts: Array = []
	if inside:
		_holed_slab(parts, j, y0, yaw, block)
		# a rail across the stairwell where the flight up into it starts,
		# a storey down: no stepping off the landing into the hole
		var ln: int = (j - 1) % 2
		var foot_s: float = float(core["s_a"]) + LAND if ln == 0 else float(core["s_b"]) - LAND
		var rs0: float = foot_s if ln == 0 else foot_s - CORE_T
		var rb: Array = _core_box(rs0, rs0 + CORE_T, LANE * ln, LANE * (ln + 1), fy, fy + 1.0)
		parts.append([rb[0], rb[1], _box(rb[0], rb[1], yaw), true, "inner"])
	else:
		# in tiles, as the roof is: a shell that comes in at the roof goes
		# on down through the floors under it
		var first := true
		for r in tiles(y0 + SLAB * 0.5):
			if block and first:
				Obstacles.reshape(block_id, frame * ((r[1] as Vector3) - Vector3(0, SLAB * 0.5, 0)),
					(r[0] as Vector3).x * 0.5, SLAB, (r[0] as Vector3).z * 0.5)
				parts.append([r[0], r[1], block_id, true, "slab"])
				first = false
				continue
			parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "slab"])
	var wall_top: float = y0 + sh - (SLAB if j == n else 0.0)
	var panes: Array = []
	var spots: Array = []
	# where the walls inside meet the outside ones, so that no window is cut
	# with a partition standing in the middle of it
	var plan: Array = _room_plan(j) if inside else []
	var meets: Array = _wall_meets(plan) if inside else []
	for f in [[Vector3(1, 0, 0), Vector3(0, 0, half.y - t * 0.5), half.x, Vector3(0, 0, 1)],
			[Vector3(1, 0, 0), Vector3(0, 0, -half.y + t * 0.5), half.x, Vector3(0, 0, -1)],
			[Vector3(0, 0, 1), Vector3(half.x - t * 0.5, 0, 0), half.y - t, Vector3(1, 0, 0)],
			[Vector3(0, 0, 1), Vector3(-half.x + t * 0.5, 0, 0), half.y - t, Vector3(-1, 0, 0)]]:
		if core.is_empty():
			for b in bays(f[0], f[1], -float(f[2]), float(f[2]), fy, wall_top, t):
				parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
			continue
		_windowed_wall(parts, panes, spots, f[0], f[1], f[3], float(f[2]), fy, wall_top, yaw, meets)
	if inside:
		_core_walls(parts, j, fy, wall_top, yaw)
		_rooms(parts, plan, fy, wall_top, yaw)
		if j < _inside_n:
			_flight(parts, j, fy, fy + sh)
	if j == n:
		# in tiles, as the walls are in bays: a shell through the roof is a
		# hole in it, not the roof gone or the roof untouched
		for r in tiles(y0 + sh - SLAB * 0.5):
			parts.append([r[0], r[1], _box(r[0], r[1], yaw), true, "roof"])
	var mi := MeshInstance3D.new()
	mi.name = "Storey"
	add_child(mi)
	storeys.append({"parts": parts, "mesh": mi, "h": sh, "fy": fy})
	windows.append(spots if inside else [])
	_draw(storeys.size() - 1)
	if not panes.is_empty():
		_glaze(mi, panes)

## How many floors over the ground floor are built to be gone into, at most:
## in a tower, the first few, and the block over them as it was. Every floor
## is two hundred boxes in the obstacle field, every one of which a man
## walking past, and every round fired past, is tested against.
const INSIDE_FLOORS := 4

## The storeys over the ground floor, worked out once from the block as
## `TownSet` raised it: how many, how high, and where the first starts.
var _plan_n := 0
var _plan_sh := TownSet.STOREY
var _plan_base := 0.0
## How many of them are built to be gone into (`build_interior`).
var _inside_n := 0
## How high, in the building's frame, the storeys built so far reach.
var _built_top := TownSet.STOREY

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
		if String(p[4]) == "stair":
			# drawn step by step, where it has been carried to
			var shift: float = (p[1] as Vector3).y - float((p[5] as Dictionary)["y"])
			for b in (p[5] as Dictionary)["steps"]:
				MeshKit.box(st, b[0], (b[1] as Vector3) + Vector3(0, shift, 0))
			any = true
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
	if lp.y + r > _built_top - 0.2:
		ensure_upper()
	var world: Node = get_tree().current_scene
	# whoever brought it down is who killed anyone under it
	if is_instance_valid(Effects.credit):
		_crusher = Effects.credit
	var gone := 0
	var stairs_hit := false
	for k in storeys.size():
		var s: Dictionary = storeys[k]
		var changed := false
		for p in s["parts"]:
			if bool(p[3]) and String(p[4]) == "stair" and _dist(lp, p[0], p[1]) < r * 0.7:
				stairs_hit = true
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
			if k > 0:
				_unglaze(k, lp, r + 3.0)
	if stairs_hit:
		_break_core()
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
	# and nothing goes up or down inside it any more
	_break_core()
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
	if true:
		# the storey's glass goes with its walls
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
	_break_core()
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


# ================================================================ the inside
## How the stairs and the lift go in a building `half` across (its frame):
## the stairs against one long wall, at one end of it, in two lanes that the
## flights take turn about (a dog-leg stair), and a lift shaft against the
## other long wall, in buildings tall enough to want one. Empty where there
## is no room for a stair. Distances along the wall are `s`; `d` is how far in
## from the inside face of that wall.
const LANE := 1.3            # one flight's width
const LAND := 1.2            # the landing at either end
const RUN := 5.4             # a flight's run
const PLAT := 0.45           # the level step at its head, onto the floor
const CORE_T := 0.14         # the stairwell's own walls
const SHAFT := 2.2           # the lift shaft, square
const LIFT_DOOR := 1.2
const DOOR_GAP := 1.1        # a doorway inside

static func plan_core(h2: Vector2, storeys_n: int, rng: RandomNumberGenerator) -> Dictionary:
	var along_x: bool = h2.x >= h2.y
	var run: float = h2.x if along_x else h2.y
	var depth: float = (h2.y if along_x else h2.x) * 2.0 - TownSet.WALL_T * 2.0
	var length: float = 2.0 * LAND + RUN + PLAT
	if run * 2.0 - TownSet.WALL_T * 2.0 < length + 0.6 or depth < 2.0 * LANE + 3.5:
		return {}
	var s_a: float = -run + TownSet.WALL_T + 0.05
	var out := {"along_x": along_x, "sgn": 1.0 if rng.randf() < 0.5 else -1.0,
		"s_a": s_a, "s_b": s_a + length, "depth": depth, "run": run}
	if storeys_n >= 3 and depth >= 2.0 * LANE + SHAFT + 5.0 and rng.randf() < 0.6 \
			and run - TownSet.WALL_T > 3.8:
		out["shaft"] = {"s0": 1.0, "s1": 1.0 + SHAFT}
	return out

## A point in the building's frame, `s` along the stair wall and `d` in from
## it -- or, with `far`, in from the wall across from it -- at height `y`.
func core_point(sv: float, d: float, y: float, far := false) -> Vector3:
	var sg: float = float(core["sgn"]) * (-1.0 if far else 1.0)
	if bool(core["along_x"]):
		return Vector3(sv, y, sg * (half.y - TownSet.WALL_T - d))
	return Vector3(sg * (half.x - TownSet.WALL_T - d), y, sv)

## A box in the building's frame from s0..s1 along and d0..d1 in, y0..y1 up.
func _core_box(s0: float, s1: float, d0: float, d1: float, y0: float, y1: float,
		far := false) -> Array:
	var a: Vector3 = core_point(s0, d0, y0, far)
	var b: Vector3 = core_point(s1, d1, y1, far)
	var size: Vector3 = (b - a).abs()
	return [size, (a + b) * 0.5 + Vector3(0, 0, 0)]

## Ranges along the stair wall and the wall across from it that must have
## no door and no window in them: [face sign, s0, s1] each.
func core_spans() -> Array:
	if core.is_empty():
		return []
	var out: Array = [[float(core["sgn"]), float(core["s_a"]) - 0.4, float(core["s_b"]) + 0.4]]
	if core.has("shaft"):
		out.append([-float(core["sgn"]), float(core["shaft"]["s0"]) - 0.5,
			float(core["shaft"]["s1"]) + 0.5])
	return out

static func plan_spans(plan: Dictionary) -> Array:
	if plan.is_empty():
		return []
	var out: Array = [[float(plan["sgn"]), float(plan["s_a"]) - 0.4, float(plan["s_b"]) + 0.4]]
	if plan.has("shaft"):
		out.append([-float(plan["sgn"]), float(plan["shaft"]["s0"]) - 0.5,
			float(plan["shaft"]["s1"]) + 0.5])
	return out

## The ground floor's part of the core, once `TownSet` has built its walls:
## the first flight, the stairwell's wall with its way in, the space under
## the second lane shut off, and the lift shaft. Then everything above.
func build_interior() -> void:
	if core.is_empty() or storeys.is_empty():
		return
	var parts: Array = (storeys[0] as Dictionary)["parts"]
	var yaw: float = frame.basis.get_euler().y
	var gy: float = _ground_floor_y()
	var ceil_y: float = _plan_base - frame.origin.y
	var y_top: float = ceil_y + SLAB
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	# the second lane, and the far landing, are under the first floor's
	# landing: a cupboard, not a way round under the stairs
	var c1: Array = _core_box(s_a + LAND, s_b, LANE, 2.0 * LANE, gy - 0.1, gy + 2.3)
	parts.append([c1[0], c1[1], _box(c1[0], c1[1], yaw), true, "inner"])
	var c2: Array = _core_box(s_b - LAND, s_b, 0.0, LANE, gy - 0.1, gy + 2.3)
	parts.append([c2[0], c2[1], _box(c2[0], c2[1], yaw), true, "inner"])
	# the stairwell's wall, with the way in at the near landing
	_wall_with_gaps(parts, 2.0 * LANE + CORE_T * 0.5, s_a, s_b,
		[[s_a + LAND * 0.5, DOOR_GAP * 0.5]], gy, ceil_y, yaw, false)
	# from the street where the stairs start: the ground under a building
	# is not all at the height of its highest corner
	var fw: Vector3 = frame * core_point(s_a + LAND, LANE * 0.5, 0.0)
	var foot_y: float = clampf(Sim.height_at(fw.x, fw.z) - frame.origin.y, 0.0, gy)
	_flight(parts, 0, foot_y, y_top)
	if core.has("shaft"):
		_shaft_walls(parts, gy, ceil_y, yaw)
	_draw(0)
	# the floors over it that the stairs go up to
	_inside_n = mini(_plan_n, INSIDE_FLOORS)
	windows.append([])
	var all_in: bool = _inside_n >= _plan_n
	var from_y: float = _plan_base + _plan_sh * float(_inside_n)
	if not all_in:
		# a tower: what is over the last of them is the block, as it was,
		# from there up -- in the field as one box, and taken up there before
		# the floors under it are built, which ask the field what is outside
		# each window (`_walled`) and found the block itself
		Obstacles.reshape(block_id, Vector3(_block_c.x, from_y, _block_c.z), _block_half.x,
			_block_h - (from_y - _plan_base), _block_half.y)
	for j in range(1, _inside_n + 1):
		# in a building no taller than that, the block is the first tile of
		# the first floor, as it is when the floors are built by a blast
		_build_storey(j, true, yaw, all_in and j == 1)
	_built_top = _plan_base - frame.origin.y + _plan_sh * float(_inside_n)
	if all_in:
		upper = true
		if is_instance_valid(town.scenery) and town.scenery.has_method("hide_block"):
			town.scenery.hide_block(block_at)
	else:
		# and drawn from there up
		if is_instance_valid(town.scenery) and town.scenery.has_method("raise_block"):
			town.scenery.raise_block(block_at, from_y - block_at.y)
	interior = true
	if core.has("shaft"):
		# the street level in the shaft, not the floor's highest ground
		var sm: float = (float(core["shaft"]["s0"]) + float(core["shaft"]["s1"])) * 0.5
		var sw: Vector3 = frame * core_point(sm, SHAFT * 0.5, 0.0, true)
		var tops: Array = [minf(Sim.height_at(sw.x, sw.z) - frame.origin.y, gy)]
		for j2 in range(1, _inside_n + 1):
			tops.append(float(storeys[j2]["fy"]))
		lift = Lift.new()
		lift.name = "Lift"
		add_child(lift)
		lift.setup(self, core["shaft"], tops)

## The ground floor's level in the frame: the highest ground under it, which
## is where `TownSet` stood its walls from.
func _ground_floor_y() -> float:
	return _gfy

## Floor `j`'s slab, with the holes in it: over the lane the flight from the
## floor below comes up in, and the lift shaft.
func _holed_slab(parts: Array, j: int, y0: float, yaw: float, first: bool) -> void:
	var holes: Array = []
	var lane: int = (j - 1) % 2
	var h1: Array = _core_box(float(core["s_a"]) + LAND, float(core["s_b"]) - LAND,
		LANE * lane, LANE * (lane + 1), y0, y0 + SLAB)
	holes.append(_rect_of(h1))
	if core.has("shaft"):
		var sh2: Array = _core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]), 0.0,
			SHAFT, y0, y0 + SLAB, true)
		holes.append(_rect_of(sh2))
	var rects: Array = _minus(Rect2(-half.x, -half.y, half.x * 2.0, half.y * 2.0), holes)
	var used_block := false
	for rc in rects:
		var r: Rect2 = rc
		for tile in _tile_rect(r):
			var tr2: Rect2 = tile
			var size := Vector3(tr2.size.x, SLAB, tr2.size.y)
			var mid := Vector3(tr2.get_center().x, y0 + SLAB * 0.5, tr2.get_center().y)
			if first and not used_block:
				# the block itself is the first of the first floor's tiles
				Obstacles.reshape(block_id, frame * (mid - Vector3(0, SLAB * 0.5, 0)),
					size.x * 0.5, SLAB, size.z * 0.5)
				parts.append([size, mid, block_id, true, "slab"])
				used_block = true
			else:
				parts.append([size, mid, _box(size, mid, yaw), true, "slab"])

static func _rect_of(b: Array) -> Rect2:
	var size: Vector3 = b[0]
	var mid: Vector3 = b[1]
	return Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z)

## `r` less every rectangle in `holes`, as rectangles.
static func _minus(r: Rect2, holes: Array) -> Array:
	var out: Array = [r]
	for hv in holes:
		var h: Rect2 = hv
		var next: Array = []
		for pv in out:
			var p: Rect2 = pv
			if not p.intersects(h):
				next.append(p)
				continue
			var i: Rect2 = p.intersection(h)
			# above, below, then left and right in the band between
			if i.position.y > p.position.y + 0.01:
				next.append(Rect2(p.position.x, p.position.y, p.size.x, i.position.y - p.position.y))
			if i.end.y < p.end.y - 0.01:
				next.append(Rect2(p.position.x, i.end.y, p.size.x, p.end.y - i.end.y))
			if i.position.x > p.position.x + 0.01:
				next.append(Rect2(p.position.x, i.position.y, i.position.x - p.position.x, i.size.y))
			if i.end.x < p.end.x - 0.01:
				next.append(Rect2(i.end.x, i.position.y, p.end.x - i.end.x, i.size.y))
		out = next
	return out

## A rectangle cut into tiles no bigger than `TILE`.
static func _tile_rect(r: Rect2) -> Array:
	var nx: int = maxi(1, ceili(r.size.x / TILE))
	var nz: int = maxi(1, ceili(r.size.y / TILE))
	var w := Vector2(r.size.x / float(nx), r.size.y / float(nz))
	var out: Array = []
	for i in nx:
		for j in nz:
			out.append(Rect2(r.position + Vector2(w.x * i, w.y * j), w))
	return out

## An outside wall with windows in it, a storey high: piers, the wall under
## each window and over it. `out` is the face's outward normal.
const SILL := 0.9
const HEAD := 2.2
const WIN_HALF := 0.6

func _windowed_wall(parts: Array, panes: Array, spots: Array, along: Vector3, off: Vector3,
		out: Vector3, run: float, fy: float, top: float, yaw: float, meets := []) -> void:
	var t := TownSet.WALL_T
	var face_sgn: float = out.z if bool(core["along_x"]) else out.x
	var along_core: bool = (absf(along.x) > 0.5) == bool(core["along_x"])
	var keep_out: Array = []
	if along_core:
		for sp in core_spans():
			if absf(float(sp[0]) - face_sgn) < 0.1:
				keep_out.append([float(sp[1]), float(sp[2])])
	# and where a wall inside comes up against this one
	var out_sgn: float = out.x + out.z
	for mt in meets:
		if bool(mt[0]) == along_core and absf(float(mt[1]) - out_sgn) < 0.1:
			keep_out.append([float(mt[2]) - CORE_T * 0.5 - 0.15, float(mt[2]) + CORE_T * 0.5 + 0.15])
	var pitch: float = Facade.window_pitch(style)
	var nb: int = int((run * 2.0 - 2.0) / pitch)
	var cuts: Array = []
	for k in nb:
		var u: float = -run + (run * 2.0 - float(nb - 1) * pitch) * 0.5 + float(k) * pitch
		if absf(u) > run - 1.0:
			continue
		var clear := true
		for ko in keep_out:
			if u + WIN_HALF > float(ko[0]) and u - WIN_HALF < float(ko[1]):
				clear = false
		# and not in a wall another building stands against: terraced
		# blocks overlap, and their windows looked into the next one's walls
		if clear and _walled(off + along * u + Vector3(0, fy + (SILL + HEAD) * 0.5, 0), out):
			clear = false
		if clear:
			cuts.append(u)
	var from: float = -run
	for u in cuts:
		var lo: float = float(u) - WIN_HALF
		for b in bays(along, off, from, lo, fy, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + WIN_HALF * 2.0, fy, fy + SILL, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		for b in bays(along, off, lo, lo + WIN_HALF * 2.0, fy + HEAD, top, t):
			parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])
		from = lo + WIN_HALF * 2.0
		var mid: Vector3 = off + along * float(u) + Vector3(0, fy + (SILL + HEAD) * 0.5, 0)
		panes.append([mid, along])
		# where a man stands to look out of it
		spots.append([off + along * float(u) - out * 0.75 + Vector3(0, fy, 0), out])
	for b in bays(along, off, from, run, fy, top, t):
		parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "wall"])

## Is there anything solid across the line through a window's middle `c`
## (the frame), from a metre inside it to a metre and a half out? Nothing of
## the building's own is there while its walls are going up -- the window's
## own hole is in the way of nothing -- so it is somebody else's.
func _walled(c: Vector3, out: Vector3) -> bool:
	return Obstacles.segment(frame * (c - out * 1.0), frame * (c + out * 1.5)) < 1.0

## The glass in a storey's windows: one mesh, gone with the storey or the
## first blast that reaches it.
##
## Each pane its own, in `TownSet.panes` with the ground floor's: they were
## one mesh for the storey that no round was ever asked about, so a window
## on the ground floor could be shot out and none above it could. (And it was
## hung half a pane low, across the sill.)
static var _pane_meshes := {}

func _glaze(mi: MeshInstance3D, panes: Array) -> void:
	for pv in panes:
		var mid: Vector3 = pv[0]
		var along: Vector3 = pv[1]
		var is_x: bool = absf(along.x) > 0.5
		if not _pane_meshes.has(is_x):
			var bm := BoxMesh.new()
			bm.size = Vector3(WIN_HALF * 2.0, HEAD - SILL, 0.02) if is_x \
				else Vector3(0.02, HEAD - SILL, WIN_HALF * 2.0)
			_pane_meshes[is_x] = bm
		var g := MeshInstance3D.new()
		g.name = "Pane"
		g.mesh = _pane_meshes[is_x]
		g.material_override = TownSet.glass_material()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(g)
		# the storey's mesh stands at the building's frame
		g.transform = Transform3D(Basis(), mid)
		var n_l := Vector3(0, 0, 1) if is_x else Vector3(1, 0, 0)
		TownSet.panes.append([g, frame * mid, (frame.basis * n_l).normalized(),
			(frame.basis * along).normalized(), WIN_HALF, (HEAD - SILL) * 0.5])

## A wall across the building `d` in from the stair wall, from `s0` to `s1`,
## with doorways in it ([where, half width] each), a storey high.
func _wall_with_gaps(parts: Array, d: float, s0: float, s1: float, gaps: Array, fy: float,
		top: float, yaw: float, far: bool) -> void:
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var from: float = s0
	for g in gaps:
		var lo: float = float(g[0]) - float(g[1])
		var hi: float = float(g[0]) + float(g[1])
		if lo > from + 0.05:
			var b1: Array = _core_box(from, lo, d - CORE_T * 0.5, d + CORE_T * 0.5, fy, top, far)
			parts.append([b1[0], b1[1], _box(b1[0], b1[1], yaw), true, "inner"])
		# over the doorway
		if top - (fy + TownSet.DOOR_H) > 0.1:
			var b2: Array = _core_box(lo, hi, d - CORE_T * 0.5, d + CORE_T * 0.5,
				fy + TownSet.DOOR_H, top, far)
			parts.append([b2[0], b2[1], _box(b2[0], b2[1], yaw), true, "inner"])
		from = hi
	if s1 > from + 0.05:
		var b3: Array = _core_box(from, s1, d - CORE_T * 0.5, d + CORE_T * 0.5, fy, top, far)
		parts.append([b3[0], b3[1], _box(b3[0], b3[1], yaw), true, "inner"])

## A wall running in from the stair wall (across the building) at `s`, from
## `d0` to `d1` in, with doorways at depths in `gaps`.
func _cross_wall(parts: Array, sv: float, d0: float, d1: float, gaps: Array, fy: float,
		top: float, yaw: float) -> void:
	gaps.sort_custom(func(a: float, b: float) -> bool: return a < b)
	var from: float = d0
	for g in gaps:
		var lo: float = float(g) - DOOR_GAP * 0.5
		var hi: float = float(g) + DOOR_GAP * 0.5
		if lo > from + 0.05:
			var b1: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, from, lo, fy, top)
			parts.append([b1[0], b1[1], _box(b1[0], b1[1], yaw), true, "inner"])
		if top - (fy + TownSet.DOOR_H) > 0.1:
			var b2: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, lo, hi,
				fy + TownSet.DOOR_H, top)
			parts.append([b2[0], b2[1], _box(b2[0], b2[1], yaw), true, "inner"])
		from = hi
	if d1 > from + 0.05:
		var b3: Array = _core_box(sv - CORE_T * 0.5, sv + CORE_T * 0.5, from, d1, fy, top)
		parts.append([b3[0], b3[1], _box(b3[0], b3[1], yaw), true, "inner"])

## The stairwell on floor `j`: its wall with a way in at both landings, and
## the wall between the two lanes along the flights.
func _core_walls(parts: Array, _j: int, fy: float, top: float, yaw: float) -> void:
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	_wall_with_gaps(parts, 2.0 * LANE + CORE_T * 0.5, s_a, s_b,
		[[s_a + LAND * 0.5, DOOR_GAP * 0.5], [s_b - LAND * 0.5, DOOR_GAP * 0.5]], fy, top, yaw, false)
	var mid: Array = _core_box(s_a + LAND, s_b - LAND, LANE - CORE_T * 0.5, LANE + CORE_T * 0.5,
		fy, top)
	parts.append([mid[0], mid[1], _box(mid[0], mid[1], yaw), true, "inner"])
	if core.has("shaft"):
		_shaft_walls(parts, fy, top, yaw)

## The lift shaft's walls on a floor from `fy` to `top`: its two sides and
## its front, with the doorway the lift's door fills.
func _shaft_walls(parts: Array, fy: float, top: float, yaw: float) -> void:
	var s0: float = core["shaft"]["s0"]
	var s1: float = core["shaft"]["s1"]
	for sv in [s0, s1]:
		var b: Array = _core_box(float(sv) - CORE_T * 0.5, float(sv) + CORE_T * 0.5, 0.0, SHAFT,
			fy, top, true)
		parts.append([b[0], b[1], _box(b[0], b[1], yaw), true, "inner"])
	var mids: float = (s0 + s1) * 0.5
	_wall_with_gaps(parts, SHAFT, s0, s1, [[mids, LIFT_DOOR * 0.5]], fy, top, yaw, true)

## The rooms on floor `j`: open, cut in two across the middle, or a corridor
## down the length with rooms off it -- whichever the floor is given, chosen
## the same way on every machine.
func _room_plan(j: int) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(block_at.x), roundi(block_at.z), j))
	var run: float = core["run"]
	var depth: float = core["depth"]
	var d_in: float = 2.0 * LANE + CORE_T          # the stairwell's wall
	var s_lo: float = -run + TownSet.WALL_T
	var s_hi: float = run - TownSet.WALL_T
	var roll: float = rng.randf()
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	if roll < 0.2:
		return out
	# a corridor in front of the lift's doors would be a wall in front of them
	var lift_room: bool = not core.has("shaft") \
		or depth - SHAFT - ((d_in + depth) * 0.5 + 0.9) > 2.5
	if roll < 0.5 or depth - d_in < 8.0 or run < 7.0 or not lift_room:
		# halves: one wall across, beyond the stairwell, with a door in it
		var sv: float = clampf(s_b + (s_hi - s_b) * 0.5, s_b + 1.5, s_hi - 2.0)
		if core.has("shaft") and absf(sv - (float(core["shaft"]["s0"]) + SHAFT * 0.5)) < SHAFT:
			sv = float(core["shaft"]["s1"]) + 1.5
		if sv > s_hi - 1.5:
			return out
		out.append(["cross", sv, 0.0, depth, [rng.randf_range(1.5, depth - 1.5)]])
		return out
	# a corridor down the middle of what the stairwell leaves
	var dc: float = (d_in + depth) * 0.5
	var c_half := 0.9
	var near_doors: Array = []
	var far_doors: Array = []
	# rooms either side, five or six metres long
	var cuts: Array = []
	var sv2: float = s_lo + rng.randf_range(4.5, 6.0)
	while sv2 < s_hi - 3.5:
		cuts.append(sv2)
		sv2 += rng.randf_range(4.5, 6.5)
	var bounds: Array = [s_lo] + cuts + [s_hi]
	for i in bounds.size() - 1:
		var a: float = bounds[i]
		var b: float = bounds[i + 1]
		var m: float = (a + b) * 0.5
		near_doors.append([m, DOOR_GAP * 0.5])
		var fm: float = m
		if core.has("shaft"):
			var sh0: float = core["shaft"]["s0"]
			var sh1: float = core["shaft"]["s1"]
			if fm + DOOR_GAP > sh0 - 0.2 and fm - DOOR_GAP < sh1 + 0.2:
				fm = sh1 + DOOR_GAP if sh1 + DOOR_GAP < b - 0.6 else sh0 - DOOR_GAP
		far_doors.append([fm, DOOR_GAP * 0.5])
	out.append(["along", dc - c_half, s_lo, s_hi, near_doors])
	out.append(["along", dc + c_half, s_lo, s_hi, far_doors])
	for cv in cuts:
		var c: float = cv
		# not through the stairwell's ways in, nor the lift
		if c < s_a - 0.3 or c > s_b + 0.3:
			out.append(["cross", c, d_in, dc - c_half, []])
		var far_ok := true
		if core.has("shaft"):
			far_ok = c < float(core["shaft"]["s0"]) - 0.4 or c > float(core["shaft"]["s1"]) + 0.4
		if far_ok:
			out.append(["cross", c, dc + c_half, depth, []])
	return out

## The rooms on a floor, as `_room_plan` laid them out.
func _rooms(parts: Array, plan: Array, fy: float, top: float, yaw: float) -> void:
	for w in plan:
		if String(w[0]) == "cross":
			_cross_wall(parts, float(w[1]), float(w[2]), float(w[3]), (w[4] as Array).duplicate(), fy, top, yaw)
		else:
			_wall_with_gaps(parts, float(w[1]), float(w[2]), float(w[3]), (w[4] as Array).duplicate(),
				fy, top, yaw, false)

## Where the walls inside a floor (its rooms, and the stairwell's) come up
## against its outside walls: [on a face along the stair wall, that face's
## outward sign in the frame, where along the face] each.
func _wall_meets(plan: Array) -> Array:
	var out: Array = []
	var sg: float = core["sgn"]
	var depth: float = core["depth"]
	var run: float = core["run"]
	var half_d: float = half.y if bool(core["along_x"]) else half.x
	var walls: Array = plan.duplicate()
	# the stairwell's wall runs from the end of the building
	walls.append(["along", 2.0 * LANE + CORE_T * 0.5, float(core["s_a"]), float(core["s_b"]), []])
	for w in walls:
		if String(w[0]) == "cross":
			# across the building at s: it meets the stair wall's face at d 0,
			# and the one across from it at the full depth
			if float(w[2]) <= 0.05:
				out.append([true, sg, float(w[1])])
			if float(w[3]) >= depth - 0.05:
				out.append([true, -sg, float(w[1])])
		else:
			# along it at d: it meets the ends, where s runs out
			var u: float = sg * (half_d - TownSet.WALL_T - float(w[1]))
			if float(w[2]) <= -run + TownSet.WALL_T + 0.1:
				out.append([false, -1.0, u])
			if float(w[3]) >= run - TownSet.WALL_T - 0.1:
				out.append([false, 1.0, u])
	return out

## Flight `j`, from floor `j` (at `y0`) to the one over it (at `y1`): in lane
## `j` % 2, up from the near landing for even `j` and back from the far one
## for odd. A sloping floor (`Obstacles.add_ramp`) to walk, drawn as steps.
func _flight(parts: Array, j: int, y0: float, y1: float) -> void:
	var lane: int = j % 2
	var up: bool = lane == 0
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	var foot: float = s_a + LAND if up else s_b - LAND
	var dir: float = 1.0 if up else -1.0
	var d_mid: float = LANE * (float(lane) + 0.5)
	var w: float = LANE - CORE_T
	# the slope, then the level step at the head
	var slope_mid: Vector3 = core_point(foot + dir * RUN * 0.5, d_mid, 0.0)
	var plat_mid: Vector3 = core_point(foot + dir * (RUN + PLAT * 0.5), d_mid, 0.0)
	# the ramp's own z runs the way the building's s does, near end at -s
	var along_yaw: float = frame.basis.get_euler().y + (PI * 0.5 if bool(core["along_x"]) else 0.0)
	# (Basis(UP, a) takes z to (sin a, 0, cos a): a quarter turn, to +x)
	var r_y0: float = y0 if dir > 0.0 else y1
	var r_y1: float = y1 if dir > 0.0 else y0
	var wy: float = frame.origin.y
	var r1: int = Obstacles.add_ramp(frame * slope_mid, along_yaw, w * 0.5, RUN * 0.5,
		r_y0 + wy, r_y1 + wy)
	var r2: int = Obstacles.add_ramp(frame * plat_mid, along_yaw, w * 0.5, PLAT * 0.5 + 0.05,
		y1 + wy, y1 + wy)
	_ramps.append_array([r1, r2])
	# drawn as solid steps, each from the floor up to its tread
	var steps: Array = []
	var n: int = maxi(6, roundi((y1 - y0) / 0.19))
	for i in n:
		var s0: float = foot + dir * RUN * float(i) / float(n)
		var s1: float = foot + dir * RUN * float(i + 1) / float(n)
		var tread: float = y0 + (y1 - y0) * float(i + 1) / float(n)
		var b: Array = _core_box(minf(s0, s1), maxf(s0, s1), LANE * lane + CORE_T * 0.5,
			LANE * (lane + 1) - CORE_T * 0.5, y0, tread)
		steps.append(b)
	var bp: Array = _core_box(minf(foot + dir * RUN, foot + dir * (RUN + PLAT)),
		maxf(foot + dir * RUN, foot + dir * (RUN + PLAT)), LANE * lane + CORE_T * 0.5,
		LANE * (lane + 1) - CORE_T * 0.5, y1 - 0.25, y1)
	steps.append(bp)
	# shut in under its top end, from the floor it leaves: no walking in
	# under a flight from its far end and standing inside the steps
	if j > 0:
		# begun where the flight is well over its top: whoever is walking up
		# it is a body's width over the box by then, not brushing its edge
		var clear_h := 1.7
		var s_from: float = foot + dir * RUN * clampf((clear_h + 0.6) / maxf(y1 - y0, 0.1), 0.0, 1.0)
		var ub: Array = _core_box(minf(s_from, foot + dir * (RUN + PLAT)),
			maxf(s_from, foot + dir * (RUN + PLAT)), LANE * lane + CORE_T * 0.5,
			LANE * (lane + 1) - CORE_T * 0.5, y0, y0 + clear_h)
		parts.append([ub[0], ub[1], _box(ub[0], ub[1], frame.basis.get_euler().y), true, "inner"])
	var size: Vector3 = (_core_box(minf(foot, foot + dir * (RUN + PLAT)),
		maxf(foot, foot + dir * (RUN + PLAT)), LANE * lane, LANE * (lane + 1), y0, y1))[0]
	var mid: Vector3 = (_core_box(minf(foot, foot + dir * (RUN + PLAT)),
		maxf(foot, foot + dir * (RUN + PLAT)), LANE * lane, LANE * (lane + 1), y0, y1))[1]
	parts.append([size, mid, -1, true, "stair", {"steps": steps, "ramps": [r1, r2], "j": j,
		"y": mid.y}])

## Where flight `j` starts (on its landing, floor `j`) and where it comes out
## (the landing over, floor `j` + 1), and the way between, in the world.
func flight_points(j: int) -> PackedVector3Array:
	var lane: int = j % 2
	var up: bool = lane == 0
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	var foot: float = s_a + LAND if up else s_b - LAND
	var dir: float = 1.0 if up else -1.0
	var d_mid: float = LANE * (float(lane) + 0.5)
	var y0: float = floor_y(j)
	var y1: float = floor_y(j + 1)
	var out := PackedVector3Array()
	out.append(frame * core_point(foot - dir * LAND * 0.5, d_mid, y0))
	out.append(frame * core_point(foot + dir * 0.3, d_mid, y0 + 0.2))
	out.append(frame * core_point(foot + dir * (RUN - 0.3), d_mid, y1 - 0.2))
	out.append(frame * core_point(foot + dir * (RUN + PLAT + LAND * 0.5), d_mid, y1))
	return out

## Floor `j`'s level in the building's frame.
func floor_y(j: int) -> float:
	if j <= 0:
		return _ground_floor_y()
	if j < storeys.size() and (storeys[j] as Dictionary).has("fy"):
		return float(storeys[j]["fy"])
	return _ground_floor_y() + TownSet.STOREY * float(j)

## Which floor `p` (world) is on, inside this building: -1 outside it.
func level_at(p: Vector3) -> int:
	var lp: Vector3 = frame.affine_inverse() * p
	if absf(lp.x) > half.x - 0.1 or absf(lp.z) > half.y - 0.1:
		return -1
	if not interior:
		return 0
	var best := 0
	for j in range(1, mini(storeys.size(), _inside_n + 1)):
		if lp.y + 0.6 >= floor_y(j):
			best = j
	return best

## The way from `p0` on floor `k0` to `p1` on floor `k1`, inside this
## building, by its stairs; `ground` answers for the ground floor's legs
## (the street fight's own grid). Empty if there is no way.
func route(k0: int, p0: Vector3, k1: int, p1: Vector3, ground: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not interior:
		return out
	var k: int = k0
	var p: Vector3 = p0
	var first := true
	var guard := 0
	while k != k1 and guard < 20:
		guard += 1
		var fp: PackedVector3Array
		if k < k1:
			fp = flight_points(k)
		else:
			fp = flight_points(k - 1)
			fp.reverse()
		if first:
			# into the stairwell by its door: the route grid's cells are
			# a metre across, the landings hardly more, and a point on a
			# landing taken to the nearest free cell was as often as not
			# the far side of the stairwell's wall
			var dp: PackedVector3Array = door_points(k, fp[0])
			out.append_array(_leg(k, p, dp[1], ground))
			out.append(dp[0])
			first = false
		# and from one flight onto the next across the landing they share
		out.append_array(fp)
		p = fp[fp.size() - 1]
		k += 1 if k < k1 else -1
	if first:
		out.append_array(_leg(k, p, p1, ground))
		return out
	var dp2: PackedVector3Array = door_points(k, p)
	out.append(dp2[0])
	out.append(dp2[1])
	out.append_array(_leg(k, dp2[1], p1, ground))
	return out

## The way through the stairwell's wall on floor `k` from the landing at
## `at` (the world): a step inside it and a step outside, the world.
func door_points(k: int, at: Vector3) -> PackedVector3Array:
	var lp: Vector3 = frame.affine_inverse() * at
	var s_here: float = lp.x if bool(core["along_x"]) else lp.z
	var s_a: float = core["s_a"]
	var s_b: float = core["s_b"]
	# the ground floor's only way in is at the near landing
	var near: bool = k == 0 or absf(s_here - (s_a + LAND * 0.5)) < absf(s_here - (s_b - LAND * 0.5))
	var gs: float = s_a + LAND * 0.5 if near else s_b - LAND * 0.5
	var y: float = floor_y(k)
	var out := PackedVector3Array()
	out.append(frame * core_point(gs, 2.0 * LANE - 0.55, y))
	out.append(frame * core_point(gs, 2.0 * LANE + CORE_T + 1.2, y))
	return out

func _leg(k: int, a: Vector3, b: Vector3, ground: Callable) -> PackedVector3Array:
	if k == 0:
		return ground.call(a, b)
	var g: AStarGrid2D = _grid(k)
	if g == null:
		return PackedVector3Array()
	var ca: Vector2i = _grid_cell(a, g)
	var cb: Vector2i = _grid_cell(b, g)
	ca = _grid_free(g, ca)
	cb = _grid_free(g, cb)
	if ca.x < 0 or cb.x < 0:
		return PackedVector3Array()
	var cells: PackedVector2Array = g.get_point_path(ca, cb, true)
	var out := PackedVector3Array()
	var y: float = floor_y(k)
	for c in cells:
		out.append(frame * Vector3(-half.x + (c.x + 0.5) * GRID, y, -half.y + (c.y + 0.5) * GRID))
	out.append(b)
	return out

## A floor's route grid, half a metre to a cell, in the building's frame:
## solid wherever a man would walk into a wall -- every wall and partition
## standing on the floor, drawn into it grown by a man's width -- and over
## the stairwell's lanes, which are the stairs and not the floor. Drawn from
## the storey's own parts, not asked of the obstacle field cell by cell.
const GRID := 0.5
const GRID_BODY := 0.42
func _grid(k: int) -> AStarGrid2D:
	if _grids.has(k):
		return _grids[k]
	if k <= 0 or k >= storeys.size():
		return null
	var g := AStarGrid2D.new()
	var nx: int = ceili(half.x * 2.0 / GRID)
	var nz: int = ceili(half.y * 2.0 / GRID)
	g.region = Rect2i(0, 0, nx, nz)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var fy: float = floor_y(k)
	var solid: Array = []
	solid.append(_rect_of(_core_box(float(core["s_a"]) + LAND, float(core["s_b"]) - LAND,
		0.0, 2.0 * LANE, 0.0, 1.0)).grow(0.15))
	if core.has("shaft"):
		solid.append(_rect_of(_core_box(float(core["shaft"]["s0"]), float(core["shaft"]["s1"]),
			0.0, SHAFT, 0.0, 1.0, true)).grow(0.1))
	for p in (storeys[k] as Dictionary)["parts"]:
		if not bool(p[3]) or not (String(p[4]) in ["wall", "inner"]):
			continue
		var size: Vector3 = p[0]
		var mid: Vector3 = p[1]
		var lo: float = mid.y - size.y * 0.5
		var hi: float = mid.y + size.y * 0.5
		if lo > fy + 1.8 or hi < fy + 0.05:
			continue
		solid.append(Rect2(mid.x - size.x * 0.5, mid.z - size.z * 0.5, size.x, size.z).grow(GRID_BODY))
	# the outside walls' inner faces, all round
	var inner := Rect2(-half.x + TownSet.WALL_T + GRID_BODY, -half.y + TownSet.WALL_T + GRID_BODY,
		(half.x - TownSet.WALL_T - GRID_BODY) * 2.0, (half.y - TownSet.WALL_T - GRID_BODY) * 2.0)
	for i in nx:
		for j in nz:
			var q := Vector2(-half.x + (i + 0.5) * GRID, -half.y + (j + 0.5) * GRID)
			var is_solid: bool = not inner.has_point(q)
			if not is_solid:
				for rv in solid:
					if (rv as Rect2).has_point(q):
						is_solid = true
						break
			g.set_point_solid(Vector2i(i, j), is_solid)
	_grids[k] = g
	return g

func _grid_cell(p: Vector3, g: AStarGrid2D) -> Vector2i:
	var lp: Vector3 = frame.affine_inverse() * p
	return Vector2i(clampi(int(floor((lp.x + half.x) / GRID)), 0, g.region.size.x - 1),
		clampi(int(floor((lp.z + half.y) / GRID)), 0, g.region.size.y - 1))

func _grid_free(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	if not g.is_point_solid(c):
		return c
	# the nearest free cell, not the first found
	for r in range(1, 4):
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var q := c + Vector2i(di, dj)
				if g.region.has_point(q) and not g.is_point_solid(q) and di * di + dj * dj < bd:
					bd = di * di + dj * dj
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## Somewhere to stand at a window on an upper floor, looking out: [world
## spot, outward normal] or empty.
func window_spot(rng: RandomNumberGenerator) -> Array:
	if not interior or storeys.size() < 2:
		return []
	for _tries in 6:
		var k: int = rng.randi_range(1, mini(_inside_n, storeys.size() - 1))
		if k >= windows.size() or (windows[k] as Array).is_empty():
			continue
		var w: Array = (windows[k] as Array)[rng.randi() % (windows[k] as Array).size()]
		var spot: Vector3 = frame * (w[0] as Vector3)
		# still a floor there, with nothing standing in it
		if Obstacles.blocks(spot + Vector3(0, 0.15, 0), 0.3) >= 0:
			continue
		if Obstacles.floor_under(spot.x, spot.z, spot.y + 0.3) < spot.y - 0.5:
			continue
		return [spot, frame.basis * (w[1] as Vector3)]
	return []

## The stairs are gone, and with them every way up: whatever comes down.
func _break_core() -> void:
	if not interior and _ramps.is_empty():
		return
	interior = false
	for r in _ramps:
		Obstacles.remove_ramp(int(r))
	_ramps.clear()
	_grids.clear()
	for k in storeys.size():
		var changed := false
		for p in (storeys[k] as Dictionary)["parts"]:
			if String(p[4]) == "stair" and bool(p[3]):
				p[3] = false
				changed = true
		if changed:
			_draw(k)
	if is_instance_valid(lift):
		lift.break_down()

## The glass of storey `k`'s windows near a blast (its frame) goes. All of a
## storey's panes are one mesh: they go together.
func _unglaze(k: int, lp: Vector3, r: float) -> void:
	var mi: MeshInstance3D = (storeys[k] as Dictionary)["mesh"]
	if not is_instance_valid(mi):
		return
	var lo: float = _floor_y(k)
	if lp.y < lo - r or lp.y > lo + float((storeys[k] as Dictionary)["h"]) + r:
		return
	for ch in mi.get_children():
		if ch.name.begins_with("Pane"):
			if is_inside_tree():
				Sfx.play_at(get_tree().current_scene, "glass", frame * lp, -4.0, 1.0, 90.0)
			ch.queue_free()
