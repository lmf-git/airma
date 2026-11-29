extends CampaignMission
## NIGHT WATCH. On the guns of an AC-130 over a town at dusk, covering a
## recon team on foot as it works its way out. Our men carry strobes (the
## blue diamonds); everybody else is fair game. Hit ours and you are sent
## home.

var _ff := 0
var _team: Array = []

func run() -> void:
	_team = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski", "Pvt. Ibarra"], pt(0, 96))
	for s in _team:
		# the gunship is all they have: tougher than a man in the street fight
		(s as Soldier).health = 450.0
		(s as Soldier).died.connect(_on_friend_down)
	c.fail_when(func() -> bool: return alive(_team) == 0, "The recon team was wiped out.")
	c.fail_when(func() -> bool: return _ff >= 2,
		"You fired on friendly forces. Wraith 2-1 has been ordered off station.")
	# the town wakes up round them
	enemies([[-20, 60], [22, 52, "smg"], [-30, 20], [30, 14], [0, 30, "dmr"]], false)
	enemies([[-36, -10], [-48, -30, "law"], [-28, -44], [-60, 4]])
	await wait(6.5)

	# on the guns
	if not world.street_fight.cqb_gunship(centre(), "ac130"):
		fail("The gunship could not get on station.")
		return
	world.cqb_gun_t = 1e9
	c.fail_when(func() -> bool: return not is_instance_valid(world.called_gunship) \
		or not world.called_gunship.is_alive(), "Wraith 2-1 left station.")
	fight.push[0] = pt(0, 96)
	say("Wraith FCO", "TV, FCO. We're in orbit. Friendlies are the strobes in the south end of town.", HQ)
	say("Sgt. Marsh", "Wraith, Viper Two-One. We're compromised and moving north to the extraction. Watch our backs.")
	say("Wraith FCO", "Copy, Two-One. TV, you are cleared to engage anything that isn't flashing.", HQ)
	await talk()

	# leg one: up the main street
	await _leg(pt(0, 40), "Cover the team up the main street")
	say("Wraith FCO", "Good hits. Team's moving again.", HQ)
	checkpoint()
	# leg two: west, round the block, and they come out of the buildings
	var west: Array = wave(7, pt(-90, -20), pt(-38, -10), ["ak", "ak", "smg", "law"])
	say("Sgt. Marsh", "Wraith, we've got a lot of movement to the west!")
	say("Wraith FCO", "We see 'em. TV, hit the group in the street west of the strobes.", HQ)
	await _leg(pt(-38, -14), "Protect the team as they move west")
	await until(func() -> bool: return alive(west) <= 2)
	checkpoint()
	# leg three: a truckload of them, and something with armour
	var bmp: Tank = enemy_vehicle("bmp3", pt(40, -110), PI, pt(-20, -60))
	say("Wraith FCO", "Vehicle moving south toward the team. That's a BMP. TV, kill it with the 105.", HQ)
	objective("Destroy the BMP", bmp.global_position)
	while standing([bmp]) > 0:
		if auto:
			await wait(1.0)
			_auto_kill([bmp])
		marker(bmp.global_position)
		await c.tick
	done()
	say("Wraith FCO", "Good kill, good kill.", HQ)
	wave(8, pt(60, -126), pt(-30, -70))
	await _leg(pt(-30, -72), "Cover the team to the north end")
	# the extraction
	say("Sgt. Marsh", "We're at the LZ. Bird's two minutes out. Keep 'em off us, Wraith!")
	objective("Protect the LZ until the helicopter lands", pt(-20, -100))
	fight.push[0] = pt(-20, -100)
	survive(90.0, "EXTRACTION")
	wave(6, pt(-100, -120), pt(-20, -100))
	await wait(30.0)
	wave(6, pt(80, -110), pt(-20, -100))
	await wait(30.0)
	wave(7, pt(10, -60), pt(-20, -100))
	await wait(30.0)
	done()
	say("Sgt. Marsh", "Bird's down, we're getting on. Wraith — thanks for the cover.")
	say("Wraith FCO", "Anytime, Two-One. Crew, nice work. Let's go home.", HQ)
	await talk()
	win()

## Send the team to `to`, and wait until whoever is left of them is there.
func _leg(to: Vector3, text: String) -> void:
	objective(text, to)
	fight.push[0] = to
	if auto:
		await wait(1.0)
		_auto_kill(fight.enemies_of(0).filter(func(m: Variant) -> bool: return m is Soldier))
		for s in _team:
			if is_instance_valid(s):
				(s as Node3D).global_position = to
	while true:
		marker(to)
		var there := true
		for s in _team:
			if is_instance_valid(s) and (s as Soldier).is_alive() \
					and (s as Node3D).global_position.distance_to(to) > 18.0:
				there = false
		if there:
			break
		await c.tick
	done()

func _on_friend_down(who: Variant, killer: Variant, _head: Variant) -> void:
	var by_us: bool = killer != null and is_instance_valid(killer) \
		and killer == world.called_gunship
	if by_us:
		_ff += 1
		if _ff < 2:
			say("Wraith FCO", "Cease fire! Cease fire! That was a friendly!", ENEMY)
	elif is_instance_valid(who):
		# whoever is still up says it
		for s in _team:
			if is_instance_valid(s) and s != who and (s as Soldier).is_alive():
				say(String((s as Soldier).callsign), "Man down! %s is down!" % String((who as Soldier).callsign))
				break
