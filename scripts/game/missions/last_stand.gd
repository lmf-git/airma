extends CampaignMission
## LAST STAND. The city's square, the last of their army coming for it from
## three sides, a convoy that needs time to get out, and then the fight back
## south to the extraction.

func run() -> void:
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski", "Pvt. Ibarra", "Pvt. Lund"], pt(0, 14))
	# the man leading the story is all but unkillable, the way it goes
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	move_squad(pt(0, 0))
	# start in the square, not at the end of town
	if is_instance_valid(world.walker):
		world.walker.global_position = pt(4, 8)
		world.walker.yaw = 0.0
	checkpoint()
	await wait(6.0)

	say("Lantern", "All Viper units, the convoy is moving out through the south end. They need ten minutes. Buy them five.", HQ)
	say("Sgt. Marsh", "You heard her. This square is the only road south. Nobody gets past us.")
	say("Sgt. Marsh", "Reyes, Kowalski — take the north side. Duarte, Ibarra, east. Lund, with me.")
	await talk()
	objective("Hold the square", pt(0, 0))
	survive(150.0, "CONVOY CLEAR IN")

	# they come in waves, each from somewhere else
	wave(6, pt(0, -126), pt(0, -6))
	say("Pvt. Kowalski", "Here they come — north road!")
	await wait(35.0)
	wave(6, pt(126, -20), pt(6, 0), ["ak", "smg", "law"])
	say("Pvt. Duarte", "East side! East side!")
	await wait(30.0)
	checkpoint()
	var bmp: Tank = enemy_vehicle("bmp3", pt(-60, -126), PI, pt(0, -10))
	wave(7, pt(-126, -30), pt(-6, 0))
	say("Sgt. Marsh", "BMP coming in from the northwest! Somebody get a rocket on it!")
	await wait(20.0)
	say("Lantern", "Viper, Lantern. I've got a gunship I can send you. Marking your square.", HQ)
	fight.streaks.call_in("heli")
	await wait(25.0)
	wave(8, pt(40, -126), pt(0, 0), ["ak", "law", "ak", "shotgun", "smg"])
	say("Sgt. Marsh", "Last push! Hold!")
	await wait(40.0)
	done()
	checkpoint()

	say("Lantern", "Convoy's through! All Viper units, fall back to the south extraction!", HQ)
	say("Sgt. Marsh", "That's it, we're leaving! South end, move, move!")
	if standing([bmp]) > 0:
		say("Pvt. Duarte", "That BMP is still up!")
	# they have got round behind us: the way out is not empty
	var cut_off: Array = enemies([[-20, 70], [16, 64, "shotgun"], [0, 86, "law"], [28, 92], [-30, 100, "smg"]])
	move_squad(pt(0, 70))
	objective("Fight your way to the extraction", pt(0, 112))
	await until(func() -> bool: return dist_to(pt(0, 70)) < 25.0 or alive(cut_off) <= 2)
	say("Pvt. Ibarra", "They're in the street ahead! They flanked us!")
	move_squad(pt(0, 112))
	await reach(pt(0, 112), 14.0)
	done()
	say("Stallion 1", "Viper, Stallion. We have you. Get aboard!", HQ)
	say("Sgt. Marsh", "Lantern, Viper Two-One. The city held. We're coming home.")
	await talk()
	win()
