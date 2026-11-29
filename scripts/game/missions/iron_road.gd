extends CampaignMission
## IRON ROAD. In the lead tank up the main road of a town: rocket teams in
## the side streets, their armour dug in at the far end, and a counter-push
## to hold off once it is broken.

func run() -> void:
	var mine: Tank = world.tank
	if is_instance_valid(mine):
		mine.name = "Hammer Three"
		var ours: Array = [mine]
		c.fail_when(func() -> bool: return standing(ours) == 0, "Hammer Three was knocked out.")
	var wing: Tank = friendly_vehicle("bradley", pt(-18, 118), 0.0, pt(-16, 20))
	wing.name = "Hammer Four"
	# rocket teams along the way, in the side streets and doorways
	var ambush: Array = enemies([[-22, 62, "law"], [24, 54, "law"], [-28, 30], [26, 22, "law"],
		[-12, 40, "smg"], [18, 70]])
	await wait(6.0)

	say("Lantern", "Hammer Three, Lantern. The main road is yours. Push north and break their armour at the far end.", HQ)
	say("Hammer Four", "Four's on your left. Watch the alleys — this town is full of rockets.")
	say("Sgt. Okonkwo", "Driver, move out. Gunner, coax on anything in a window.", ME)
	await talk()
	objective("Push up the main road", pt(0, 10))
	await until(func() -> bool: return dist_to(pt(0, 50)) < 40.0)
	say("Hammer Four", "RPG teams, both sides! Light 'em up!")
	objective("Clear the rocket teams", pt(0, 40))
	await cleared(ambush, 1)
	done()
	checkpoint()
	if is_instance_valid(wing) and wing.alive:
		wing.set_meta("cqb_goal", pt(-20, -40))

	# their armour, at the far end, now that the noise has told them we are here
	var armour: Array = [
		enemy_vehicle("t90", pt(-30, -104), PI),
		enemy_vehicle("bmp3", pt(28, -96), PI, pt(10, -30)),
		enemy_vehicle("t90", pt(6, -122), PI),
	]
	say("Lantern", "Hammer, drone has armour at the north end. Two T-90s and a BMP.", HQ)
	say("Sgt. Okonkwo", "Sabot up. Let's go hunting.", ME)
	objective("Destroy the enemy armour", pt(0, -100))
	var left := 3
	while standing(armour) > 0:
		if auto:
			await wait(1.0)
			_auto_kill(armour)
		if standing(armour) < left:
			left = standing(armour)
			if left > 0:
				say("Gunner", ["Target destroyed!", "Hit! He's burning!", "Got him!"][left % 3], ME)
		await c.tick
	done()
	say("Gunner", "That's the last of their tanks!", ME)
	checkpoint()

	# and what is left of them tries to take the road back
	await wait(3.0)
	say("Hammer Four", "Infantry and a BMP coming down from the north!")
	say("Lantern", "Hold the north end, Hammer. Infantry are right behind you.", HQ)
	objective("Hold the north end of the road", pt(0, -90))
	var push: Array = wave(8, pt(-10, -126), pt(0, -60), ["ak", "law", "ak", "smg", "law"])
	var bmp: Tank = enemy_vehicle("bmp3", pt(40, -128), PI, pt(0, -40))
	survive(70.0, "INFANTRY ARRIVE")
	await wait(70.0)
	await until(func() -> bool: return alive(push) <= 2 and standing([bmp]) == 0)
	done()
	say("Lantern", "Hammer Three, infantry are on your position. Road's open. Outstanding.", HQ)
	say("Sgt. Okonkwo", "Copy, Lantern. Hammer Three, holding.", ME)
	await talk()
	win()
