extends CampaignMission
## HAMMERFALL. A jet over the valley north of the field: the SAM belt and its
## radar first, then the armour parked at the depot, then the fighters sent
## up to stop you, then home.

const SAMS := [Vector3(-900, 0, -8300), Vector3(1400, 0, -9400)]
const RADAR := Vector3(200, 0, -8900)
const DEPOT := Vector3(-1500, 0, -6600)
const FIELD := Vector3(0, 0, 1500)

func run() -> void:
	var jet: Array = [world.player]
	c.fail_when(func() -> bool: return standing(jet) == 0, "Hog 1 was shot down.")
	var air_defence: Array = []
	for p in SAMS:
		air_defence.append(site("sam", p))
	air_defence.append(site("radar", RADAR))
	await wait(6.0)

	say("Magpie", "Hog 1, Magpie. Picture is two SAM sites and a search radar, bullseye north fifteen. You're cleared hot.", HQ)
	say("Capt. Lindqvist", "Hog 1 copies. Two SAMs and a radar. Going low.", ME)
	say("Magpie", "Stay under their radar until you're close. Flares are your friend.", HQ)
	await talk()

	objective("Destroy the SAM sites and the radar (%d left)" % standing(air_defence), SAMS[0])
	var left: int = standing(air_defence)
	while standing(air_defence) > 0:
		if auto:
			await wait(1.0)
			_auto_kill([air_defence[0]] if standing([air_defence[0]]) > 0 else air_defence)
		# the marker is always on the nearest one still standing
		var near := Vector3.INF
		for g in air_defence:
			if is_instance_valid(g) and g.is_alive() and (near == Vector3.INF \
					or dist_to(g.global_position) < dist_to(near)):
				near = g.global_position
		marker(near)
		if standing(air_defence) < left:
			left = standing(air_defence)
			if left > 0:
				objective("Destroy the SAM sites and the radar (%d left)" % left, near)
				say("Magpie", "Good hit. %d to go." % left, HQ)
		await c.tick
	done()
	say("Magpie", "SAM belt is down. Nice work, Hog.", HQ)
	checkpoint()

	# the armour at the depot, which is what all that was protecting
	var column: Array = []
	var kinds := ["t90", "t90", "bmp3", "bmp3", "shilka"]
	for i in kinds.size():
		var at := DEPOT + Vector3((i - 2) * 38.0, 0.0, (i % 2) * 30.0)
		column.append(enemy_vehicle(String(kinds[i]), at, PI))
	say("Magpie", "Hog, ground units report armour massing at the depot, west of your position. Break it up.", HQ)
	say("Capt. Lindqvist", "Tally the depot. There's a Shilka in there — I'll take that one first.", ME)
	objective("Destroy the armour at the depot", DEPOT)
	var tanks_left: int = column.size()
	while standing(column) > 0:
		if auto:
			await wait(1.0)
			_auto_kill(column)
		if standing(column) < tanks_left:
			tanks_left = standing(column)
			if tanks_left > 0:
				objective("Destroy the armour at the depot (%d left)" % tanks_left, DEPOT)
		await c.tick
	done()
	checkpoint()

	# and now they send fighters
	say("Magpie", "Hog 1, Magpie, POP-UP group north, two contacts, hot. They're coming for you.", HQ)
	say("Capt. Lindqvist", "Of course they are.", ME)
	var bandits: Array = _bandits(2)
	objective("Shoot down the fighters")
	while standing(bandits) > 0:
		if auto:
			await wait(1.0)
			_auto_kill(bandits)
		var near := Vector3.INF
		for b in bandits:
			if is_instance_valid(b) and b.is_alive():
				near = b.global_position
		marker(near)
		await c.tick
	done()
	say("Magpie", "Splash both. Hog 1, you're clear to RTB. Drinks are on the squadron.", HQ)
	checkpoint()
	objective("Return to base", FIELD + Vector3(0, 0, 0))
	await reach(FIELD, 3500.0)
	done()
	say("Capt. Lindqvist", "Hog 1, feet wet... well, feet home. Mission complete.", ME)
	await talk()
	win()

func _bandits(n: int) -> Array:
	var out: Array = []
	var m := me()
	var from: Vector3 = m.global_position if m != null else Vector3.ZERO
	for i in n:
		var b := AIPlane.new()
		b.setup(World.OPFOR_JETS[i % World.OPFOR_JETS.size()])
		b.team = 1
		b.name = "Bandit %d" % (i + 1)
		b.home = Vector3(from.x, 0.0, from.z - 6000.0)
		b.patrol_r = 3000.0
		world.add_child(b)
		var at := Vector3(from.x - 1500.0 + i * 3000.0, 4200.0 + i * 300.0, from.z - 16000.0)
		b.global_transform = Transform3D(Basis(), at)
		b.rotation.y = PI
		b.linear_velocity = -b.global_transform.basis.z * 240.0
		world._reset_interp.call_deferred(b)
		out.append(b)
	return out
