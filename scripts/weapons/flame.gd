class_name Flame
extends GPUParticles3D
## A flamethrower's jet: each pull of the trigger (`Firearm.fire` with a
## "flame" weapon) is a puff of burning fuel thrown out along the line,
## rising as it goes, and on the machine that fired it a cone of fire in
## front of the nozzle that burns whoever is in it -- not through walls --
## and sets the ground alight where the jet comes down. The ground fire is
## the white phosphorus streak's fire (`NapalmStrike`), lit at one spot for
## a few seconds.

## How far the jet reaches, how wide it opens, and what it does a second.
const REACH := 15.0
const SPREAD := deg_to_rad(8.0)
const DPS := 85.0
## The ground fire it leaves: how long it burns, how often one is lit, and
## how many may burn at once over the whole world.
const PATCH_BURN := 7.0
const PATCH_EVERY := 0.45
const PATCH_MAX := 10

static var _pm: ParticleProcessMaterial = null
static var _draw: Mesh = null
static var _patches := 0
static var _last_patch := {}
static var _last_sound := {}

## One puff, from `muzzle` along `dir`. `hurt` is false for a copy of
## somebody else's (`NetLink.net_foot_shot`): it is only seen.
static func spray(world: Node, shooter: Node, team: int, muzzle: Vector3, dir: Vector3,
		dt: float, hurt: bool) -> void:
	if world == null or not world.is_inside_tree():
		return
	var j := Flame.new()
	j._setup()
	world.add_child(j)
	j.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98
		else Vector3.RIGHT), muzzle)
	j.emitting = true
	j.finished.connect(j.queue_free)
	# the roar of it, a few times a second rather than every puff
	var key: int = shooter.get_instance_id() if is_instance_valid(shooter) else 0
	var now: float = Time.get_ticks_msec() * 0.001
	if now - float(_last_sound.get(key, -9.0)) > 0.28:
		_last_sound[key] = now
		Sfx.play_at(world, "launch", muzzle, -9.0, randf_range(0.55, 0.7), 140.0)
	if not hurt:
		return
	# as far as it gets before a wall or the ground
	var reach: float = REACH * minf(Obstacles.segment(muzzle, muzzle + dir * REACH), 1.0)
	var tip: Vector3 = muzzle + dir * reach
	var gy: float = Sim.height_at(tip.x, tip.z)
	if tip.y < gy:
		# along the line to where it goes into the ground
		var k: float = (muzzle.y - gy) / maxf(muzzle.y - tip.y, 0.001)
		reach *= clampf(k, 0.0, 1.0)
		tip = muzzle + dir * reach
	var by: Node = shooter if is_instance_valid(shooter) else null
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	var done: Dictionary = {}
	for grp in ["infantry", "hittable"]:
		for n in world.get_tree().get_nodes_in_group(grp):
			if done.has(n) or not is_instance_valid(n) or n == shooter or not (n is Node3D) \
					or not n.has_method("take_hit"):
				continue
			done[n] = true
			if n.has_method("is_alive") and not n.is_alive():
				continue
			if team >= 0 and ("team" in n) and int(n.get("team")) == team:
				continue
			var at: Vector3 = (n as Node3D).global_position
			if grp == "infantry":
				at += Vector3(0.0, 1.0, 0.0)
			var along: float = (at - muzzle).dot(dir)
			if along < 0.0 or along > reach + 0.6:
				continue
			var off: float = (at - (muzzle + dir * along)).length()
			if off > 0.5 + along * tan(SPREAD):
				continue
			# a vehicle or a drum takes the heat, not the full burn
			var k2: float = 1.0 if grp == "infantry" else 0.25
			n.take_hit(DPS * dt * k2, by)
			if n.has_method("blind"):
				n.blind(0.4)
	KillFeed.cause = was_cause
	# and the ground where it comes down catches
	var t_last: float = float(_last_patch.get(key, -9.0))
	if now - t_last > PATCH_EVERY and _patches < PATCH_MAX and reach > 2.0:
		_last_patch[key] = now
		var spot := Vector3(tip.x, Sim.height_at(tip.x, tip.z), tip.z)
		var fire := NapalmStrike.new()
		fire.from = spot
		fire.to = spot
		fire.delay = 0.0
		fire.burn = PATCH_BURN
		fire.quiet = true
		fire.owner_node = by
		fire.tree_exited.connect(func() -> void: _patches -= 1)
		_patches += 1
		world.add_child(fire)

func _setup() -> void:
	if _pm == null:
		var t: GPUParticles3D = Effects.ember_particles(Color(1.0, 0.55, 0.15), 2.6, 40)
		var pm: ParticleProcessMaterial = (t.process_material as ParticleProcessMaterial).duplicate()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		pm.direction = Vector3(0, 0, -1)
		pm.spread = 7.0
		pm.initial_velocity_min = 20.0
		pm.initial_velocity_max = 24.0
		# burning fuel rises as it slows
		pm.gravity = Vector3(0, 2.5, 0)
		pm.damping_min = 3.0
		pm.damping_max = 5.0
		# the ground fire's flames are metres across; a jet is a stream
		pm.scale_min = 0.06
		pm.scale_max = 0.22
		_pm = pm
		_draw = t.draw_pass_1
		t.free()
	process_material = _pm
	draw_pass_1 = _draw
	amount = 10
	lifetime = 0.8
	one_shot = true
	explosiveness = 0.8
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
