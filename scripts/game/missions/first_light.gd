extends CampaignMission
## FIRST LIGHT. On foot into a town before dawn: pickets on the edge, the
## market full of them, an AA gun at the far end keeping our helicopters on
## the ground, and the counterattack that comes for it once it is gone.

func run() -> void:
	var mates: Array = squad(["Sgt. Marsh", "Pvt. Duarte", "Pvt. Kowalski"], pt(0, 112))
	# the man leading the story is all but unkillable, the way it goes
	(mates[0] as Soldier).health = 6000.0
	var lead: Array = [mates[0]]
	c.fail_when(func() -> bool: return alive(lead) == 0, "Sgt. Marsh was killed.")
	# the gun is there from the start, hosing the sky over the north end
	var aa: Tank = enemy_vehicle("shilka", pt(0, -100), PI)
	var aa_guard: Array = enemies([[-14, -90], [14, -94, "smg"], [0, -116], [-26, -104, "dmr"]])
	var pickets: Array = enemies([[-10, 30], [12, 22, "smg"], [24, 36]])
	await wait(6.0)

	say("Sgt. Marsh", "Lantern, Viper Two-One. We're at the south edge of town.")
	say("Lantern", "Copy, Two-One. That triple-A in the north end has grounded every bird we own. It goes before sunrise.", HQ)
	say("Sgt. Marsh", "Reyes, you've got point. Main street, nice and quiet.")
	await talk()
	objective("Move up the main street", pt(0, 60))
	await until(func() -> bool: return dist_to(pt(0, 60)) < 16.0 or alive(pickets) < 3)
	if alive(pickets) > 0:
		say("Pvt. Duarte", "Sentries, up ahead!")
		objective("Take out the sentries", pt(0, 30))
		await cleared(pickets)
	say("Sgt. Marsh", "Street's clear. Keep moving, market's just ahead.")
	await reach(pt(0, 18), 14.0)
	done()
	checkpoint()

	# the market: they are in it, and they know we are coming now
	var market: Array = enemies([[-18, 6], [16, 0, "shotgun"], [0, -12], [-26, -8, "smg"],
		[24, -16], [6, -24, "dmr"], [-8, -30]])
	say("Pvt. Kowalski", "Movement in the market — lots of it!")
	say("Sgt. Marsh", "Contact front! Clear that market!")
	objective("Clear the market", pt(0, -8))
	await cleared(market, 1)
	done()
	say("Sgt. Marsh", "Market's ours. Good work.")
	checkpoint()
	await wait(2.0)

	# the gun
	say("Lantern", "Two-One, the gun's still up. Our birds are holding south of town.", HQ)
	say("Sgt. Marsh", "Reyes — get a charge on that Shilka, or put a rocket in its side. We'll cover you.")
	objective("Destroy the AA gun", aa.global_position)
	move_squad(pt(0, -62))
	plant(aa.global_position, aa, 3.0, 5.0, aa.hull_radius() + 2.2)
	await destroyed([aa])
	c.hud.prompt = ""
	c.hud.progress = -1.0
	done()
	say("Lantern", "Good kill on the triple-A, Two-One! Birds are spinning up.", HQ)
	if alive(aa_guard) > 0:
		say("Sgt. Marsh", "Finish the gun crew!")
		objective("Clear the gun position", pt(0, -100))
		await cleared(aa_guard, 1)
		done()
	checkpoint()

	# and they come back for it
	await wait(2.0)
	say("Pvt. Duarte", "Trucks on the north road. They're coming back!")
	say("Sgt. Marsh", "Back to the market and dig in! Hold till the birds get here!")
	objective("Hold the market until the helicopters arrive", pt(0, -6))
	move_squad(pt(0, -6))
	survive(100.0, "HELICOPTERS IN")
	wave(5, pt(-30, -122), pt(0, -6))
	await wait(30.0)
	say("Pvt. Kowalski", "More of them, west side!")
	wave(6, pt(-110, -40), pt(0, -6))
	await wait(30.0)
	say("Lantern", "Two-One, Stallion flight is a minute out.", HQ)
	wave(7, pt(60, -122), pt(0, -6))
	await wait(40.0)
	done()
	_helicopters()
	say("Stallion 1", "Viper Two-One, Stallion is on station. Popping smoke on the south LZ — go!", HQ)
	say("Sgt. Marsh", "That's our ride! Everybody back to the south end!")
	move_squad(pt(0, 110))
	objective("Get to the LZ", pt(0, 110))
	await reach(pt(0, 110), 14.0)
	done()
	say("Sgt. Marsh", "Lantern, Two-One. Town's open. We're coming home.")
	await talk()
	win()

## A pair of ours come in over the town as the hold ends.
func _helicopters() -> void:
	for i in 2:
		var h := AIHeli.new()
		h.setup(World.NATO_HELIS[i % World.NATO_HELIS.size()])
		h.team = 0
		h.name = "Stallion %d" % (i + 1)
		var m := centre()
		h.home = m + Vector3(-60.0 + i * 120.0, 0.0, 0.0)
		world.add_child(h)
		var at := m + Vector3(-80.0 + i * 160.0, 0.0, 1400.0)
		h.global_transform = Transform3D(Basis(), Vector3(at.x, Sim.height_at(at.x, at.z) + 200.0, at.z))
		world._reset_interp.call_deferred(h)
