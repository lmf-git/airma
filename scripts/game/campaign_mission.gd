class_name CampaignMission
extends RefCounted
## What a campaign mission's script is written with. A mission extends this
## and fills in `run()`, which reads top to bottom like the mission does:
##
##     say("Marsh", "On me. Market's two blocks up.")
##     objective("Move up to the market", pt(0, 20))
##     await reach(pt(0, 20), 12.0)
##     var guards := enemies([[0, -10], [8, -14, "shotgun"]])
##     await cleared(guards)
##     done()
##
## Everything that waits is awaited, a frame at a time off `Campaign.tick`,
## so when the mission ends (won, failed, left) the script simply stops where
## it was.
##
## Positions in a town are given as `pt(across, along)`: metres from the
## middle of the arena, `along` positive towards our end of it (where we come
## in) and negative towards theirs. The arena is 264 m across.

## For a harness run (`--campaignauto`): waits are cut short, the player is
## put where he is sent, and what he is told to kill dies. It walks the whole
## script, every line of it, in a minute or two.
static var auto := false

var c: Campaign
var world: World
var fight: CqbMatch

## Speakers, and the colour each one's name is drawn in.
const ALLY := Color(0.55, 0.85, 1.0)
const HQ := Color(1.0, 0.82, 0.45)
const ENEMY := Color(1.0, 0.45, 0.4)
const ME := Color(0.7, 1.0, 0.7)

func run() -> void:
	pass

# ----------------------------------------------------------------- waiting
func wait(secs: float) -> void:
	var left := secs if not auto else minf(secs, 1.0)
	while left > 0.0:
		left -= await c.tick

## Until `cond` is true.
func until(cond: Callable) -> void:
	var t := 0.0
	while not cond.call():
		if auto:
			t += await c.tick
			if t > 3.0:
				print("[campaign] auto: gave up waiting on a condition")
				return
			continue
		await c.tick

# ----------------------------------------------------------------- talking
## A line of radio, shown as a subtitle. Queued: it does not wait.
func say(who: String, line: String, col := ALLY) -> void:
	if c.over:
		return
	c.hud.say(who, line, col)

## Until every queued line has been shown.
func talk() -> void:
	if auto:
		return
	while c.hud.talking():
		await c.tick

# -------------------------------------------------------------- objectives
func objective(text: String, at := Vector3.INF) -> void:
	c.hud.set_objective(text, at)

func marker(at: Vector3) -> void:
	c.hud.marker = at

func done() -> void:
	c.hud.objective_done()

func checkpoint() -> void:
	c.mark_checkpoint()

func win() -> void:
	c.win()

func fail(reason: String) -> void:
	c.fail(reason)

# ------------------------------------------------------------------ places
func centre() -> Vector3:
	var m: Vector2 = fight.centre if is_instance_valid(fight) else Vector2.ZERO
	return Vector3(m.x, Sim.height_at(m.x, m.y), m.y)

## A point a man can stand on, `across` and `along` from the middle of town.
func pt(across: float, along: float) -> Vector3:
	var m := centre()
	var at := Vector3(m.x + across, 0.0, m.z + along)
	if is_instance_valid(fight):
		var f: Vector3 = fight.free_near(at)
		if f != Vector3.INF:
			return f
	return Vector3(at.x, Sim.height_at(at.x, at.z), at.z)

## Inside a building near there, if one is standing; `pt` otherwise.
func inside(across: float, along: float) -> Vector3:
	var p := pt(across, along)
	if is_instance_valid(fight):
		var i: Vector3 = fight.indoor_spot(p)
		if i != Vector3.INF and i.distance_to(p) < 45.0:
			return i
	return p

func me() -> Node3D:
	return c.me()

func dist_to(at: Vector3) -> float:
	var m := me()
	if m == null:
		return INF
	return Vector2(m.global_position.x - at.x, m.global_position.z - at.z).length()

## Until the player is within `r` metres of `at` (on the ground plane).
func reach(at: Vector3, r: float) -> void:
	marker(at)
	if auto:
		_auto_put(at)
	while dist_to(at) > r:
		await c.tick

# ------------------------------------------------------------------ people
## Men of our side, at `at`, following the player (or `fight.push[0]`).
func squad(names: Array, at: Vector3) -> Array:
	var out: Array = []
	for i in names.size():
		var kit := "carbine"
		if i == 1:
			kit = "lmg" if Firearm.index_of("lmg") >= 0 else "carbine"
		elif i == 2:
			kit = "law"
		elif i == 3:
			kit = "shotgun"
		var s: Soldier = fight.spawn_man(0, at + Vector3((i % 3 - 1) * 2.5, 0, 2.0 + i), kit, String(names[i]))
		# the named men are hard to kill: the story needs them
		s.health = 260.0
		out.append(s)
	return out

## Their men, one per entry: [across, along, kit?, hold?]. `hold` true keeps
## him on that spot (a sentry, a man at a window) until he has a fight.
func enemies(list: Array, hold := true) -> Array:
	var out: Array = []
	for e in list:
		var a: Array = e
		var at := pt(float(a[0]), float(a[1]))
		var kit: String = String(a[2]) if a.size() > 2 else ""
		var keep: bool = bool(a[3]) if a.size() > 3 else hold
		var s: Soldier = fight.spawn_man(1, at, kit, "", at if keep else Vector3.INF)
		s.died.connect(_on_enemy_died)
		out.append(s)
	return out

## A wave: `n` men coming in round `at`, sent at `to`.
func wave(n: int, at: Vector3, to: Vector3, kits: Array = ["ak", "ak", "smg", "shotgun", "ak", "law"]) -> Array:
	var out: Array = []
	for i in n:
		var off := Vector3(randf_range(-12.0, 12.0), 0.0, randf_range(-8.0, 8.0))
		var s: Soldier = fight.spawn_man(1, at + off, String(kits[i % kits.size()]))
		s.died.connect(_on_enemy_died)
		out.append(s)
	fight.push[1] = to
	return out

func _on_enemy_died(_who: Variant, killer: Variant, _head: Variant) -> void:
	if killer != null and is_instance_valid(killer) and (killer == fight.player or killer == world.player \
			or killer == world.tank or killer == world.called_gunship):
		c.kills += 1

func alive(group: Array) -> int:
	var n := 0
	for s in group:
		if is_instance_valid(s) and s.has_method("is_alive") and s.is_alive():
			n += 1
	return n

## Until no more than `leave` of them are still alive.
func cleared(group: Array, leave := 0) -> void:
	if auto:
		await wait(1.0)
		_auto_kill(group)
	while alive(group) > leave:
		await c.tick

## Send our side somewhere (INF: back on the player's heels).
func move_squad(to: Vector3) -> void:
	fight.push[0] = to

# ---------------------------------------------------------------- vehicles
## One of their vehicles, `kind`, at `at` facing `yaw`. `goal` sets it driving
## there by the streets; without one it sits and fights where it is.
func enemy_vehicle(kind: String, at: Vector3, yaw := 0.0, goal := Vector3.INF) -> Tank:
	var t: Tank = world._spawn_tank(at, yaw, 1, kind)
	t.ai = true
	t.name = "Hostile %s" % kind
	if goal != Vector3.INF:
		t.set_meta("cqb_goal", goal)
	world.cqb_parked_at.append(at)
	t.died.connect(func(_w: Node) -> void: c.kills += 1)
	return t

func friendly_vehicle(kind: String, at: Vector3, yaw := 0.0, goal := Vector3.INF) -> Tank:
	var t: Tank = world._spawn_tank(at, yaw, 0, kind)
	t.ai = true
	t.name = "Friendly %s" % kind
	if goal != Vector3.INF:
		t.set_meta("cqb_goal", goal)
	world.cqb_parked_at.append(at)
	return t

## A fixed installation (sam, radar, fuel, hangar), theirs.
func site(kind: String, at: Vector3) -> GroundTarget:
	var g := GroundTarget.new()
	g.team = 1
	g.setup(kind)
	world.add_child(g)
	g.global_position = Vector3(at.x, Sim.height_at(at.x, at.z), at.z)
	g.name = "%s site" % kind
	return g

func standing(things: Array) -> int:
	var n := 0
	for t in things:
		if is_instance_valid(t) and t.is_alive():
			n += 1
	return n

## Until every one of them has been destroyed.
func destroyed(things: Array) -> void:
	if auto:
		await wait(1.0)
		_auto_kill(things)
	while standing(things) > 0:
		await c.tick

func _auto_put(at: Vector3) -> void:
	var m := me()
	if m == null:
		return
	print("[campaign] auto: to %s (%.0f m)" % [str(at.snapped(Vector3.ONE)), dist_to(at)])
	if m is Aircraft:
		m.global_position = Vector3(at.x, m.global_position.y, at.z)
		world._reset_interp(m)
	elif m is Tank:
		m.global_transform = Tank.ground_pose(at, (m as Tank).rotation.y, (m as Tank).rest_height())
	else:
		m.global_position = at

func _auto_kill(things: Array) -> void:
	var n := 0
	for t in things:
		if not is_instance_valid(t) or not t.is_alive():
			continue
		n += 1
		if t.has_method("apply_damage"):
			t.apply_damage(1e6)
		else:
			t.take_hit(1e6, me())
	print("[campaign] auto: killed %d" % n)

# ------------------------------------------------------------------ doing
## Hold the interact key beside `at` for `secs` to plant a charge, then a
## fuse, then it goes. `target` (a vehicle or a site) goes with it.
func plant(at: Vector3, target: Node3D, secs := 3.0, fuse := 5.0, reach_m := 3.2) -> void:
	marker(at)
	var held := 0.0 if not auto else secs
	var key := Sim.keys.label(&"interact")
	while held < secs:
		# rocketed instead, or the mission is over
		if not is_instance_valid(target) or not target.is_alive() or c.over:
			c.hud.prompt = ""
			c.hud.progress = -1.0
			return
		var near: bool = dist_to(at) < reach_m and world.on_foot
		if near:
			c.hud.prompt = "Hold %s to plant the charge" % key
			if Sim.held(&"interact"):
				held += await c.tick
				c.hud.progress = held / secs
				continue
		else:
			c.hud.prompt = ""
		held = maxf(held - 0.05, 0.0)
		c.hud.progress = held / secs if held > 0.0 else -1.0
		await c.tick
	c.hud.prompt = ""
	c.hud.progress = -1.0
	say("Cpl. Reyes", "Charge set! Get clear!", ME)
	var left := fuse
	while left > 0.0:
		c.hud.countdown = "DETONATION  %d" % ceili(left)
		left -= await c.tick
	c.hud.countdown = ""
	Effects.explosion(world.get_tree().current_scene, at + Vector3(0, 1.5, 0), 24.0)
	if is_instance_valid(target) and target.has_method("apply_damage"):
		target.apply_damage(1e6)
	# anything standing next to it as well
	var men: Array = fight.soldiers if is_instance_valid(fight) else []
	for s in men:
		if is_instance_valid(s) and (s as Node3D).global_position.distance_to(at) < 7.0:
			(s as Soldier).take_hit(500.0, null)
	var m := me()
	if m == world.walker and is_instance_valid(world.walker) \
			and world.walker.global_position.distance_to(at) < 7.0:
		world.walker.take_hit(500.0, null)

## Hold out for `secs`, the time left on the screen as `label`.
func survive(secs: float, label: String) -> void:
	var left := secs if not auto else minf(secs, 1.0)
	while left > 0.0:
		c.hud.countdown = "%s  %s" % [label, Campaign.clock(left)]
		left -= await c.tick
	c.hud.countdown = ""
