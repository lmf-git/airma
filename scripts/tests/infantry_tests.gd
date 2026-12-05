class_name InfantryTests
extends TestSuite
## On foot: the street fight, small arms, the firing range and walking.
##
## Command-line tests, split out of `world.gd`: see `TestHarness`.

## Claims the command-line flags this group owns; false if `a` is not one.
func parse_arg(a: String) -> bool:
	if a == "--obstest":
		_obs_test = true
	elif a == "--gibtest":
		_gib_test = true
	elif a == "--roundtest":
		_round_test = true
	elif a == "--pronetest":
		_prone_test = true
	elif a == "--yawtest":
		_yaw_test = true
	elif a == "--zoomtest":
		_zoom_test = true
	elif a == "--armstest":
		_arms_test = true
	elif a == "--steadytest":
		_steady_test = true
	elif a == "--holdfire":
		_holdfire = true
	elif a == "--zerotest":
		_zero_test = true
	elif a == "--ladderfall":
		_ladder_fall = true
	elif a == "--ruintest":
		_wreck_test = true
	elif a == "--mortartest":
		_mortar_test = true
	elif a == "--rigtest":
		_rig_test = true
	elif a == "--facadetest":
		_facade_test = true
	elif a == "--cratertest":
		_cr_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--cratershot="):
		_cr_test = true
		_rig_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a == "--nointeriors":
		TownSet.interiors_on = false
	elif a == "--floorsbench":
		_fl_test = true
		_fl_bench_only = true
		world.street_fight.skip_deploy = true
	elif a == "--floorstest":
		_fl_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--floorshot="):
		_fl_test = true
		_fl_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--flinchtest":
		_fh_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--flinchshot="):
		_fh_test = true
		_fl_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a == "--knifetest":
		_kn_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--knifeshot="):
		_kn_test = true
		_fl_shot = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a == "--gundeath":
		_gd_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ragshot":
		_rs_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ragstress":
		_rag_stress = true
	elif a.begins_with("--ragpop"):
		_rag_pop = true
		Ragdoll.no_unstick = a == "--ragpop=base"
	elif a == "--binotest":
		_bino_test = true
		world.street_fight.skip_deploy = true
	elif a == "--deployhold":
		_dh_test = true
		world.street_fight.skip_deploy = true
	elif a == "--ridedeath":
		_ride_death = true
		world.street_fight.skip_deploy = true
	elif a == "--glasstest":
		_glass_test = true
		world.street_fight.skip_deploy = true
	elif a == "--racetest":
		_race_test = true
	elif a == "--railtest":
		_race_test = true
		_rail_test = true
	elif a == "--raceself":
		_race_test = true
		_race_self = true
	elif a == "--runovertest":
		_drive_test = true
		_runover = true
	elif a == "--turntest":
		_turn_test = true
	elif a == "--drivetest":
		_drive_test = true
		world.street_fight.skip_deploy = true
	elif a == "--carstest":
		_car_test = true
		world.street_fight.skip_deploy = true
	elif a.begins_with("--propshot="):
		_car_test = true
		_prop_all = true
		_fl_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--carshot="):
		_car_test = true
		_fl_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--shelltest":
		_st_test = true
		world.street_fight.skip_deploy = true
	elif a == "--collapseprof":
		_cp_test = true
		world.street_fight.skip_deploy = true
	elif a == "--holetest":
		_hole_test = true
	elif a == "--dolltest":
		_doll_test = true
	elif a == "--hitboxtest":
		_hitbox_test = true
	elif a.begins_with("--dollshot="):
		_doll_test = true
		_rig_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--holeshot="):
		_hole_test = true
		_rig_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--facadeshot="):
		_facade_test = true
		_rig_shot = a.substr(13)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--rigshot="):
		# windowed: also photograph the scaffold and the crane before and after
		_rig_test = true
		_rig_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--resttest":
		_rest_test = true
	elif a == "--slowtest":
		_slow_test = true
	elif a == "--grenadeshot":
		_gshot_test = true
	elif a.begins_with("--restshot="):
		# windowed: also photograph him from the side at each box, into DIR
		_rest_test = true
		_rest_shot = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--stalltest="):
		_stall_id = a.substr(12)
		world.street_fight.skip_deploy = true
	elif a.begins_with("--gunshots="):
		# windowed, --preset=cqb:foot: call the AC-130 and photograph the
		# gunner's screen at set times after it, into DIR
		_gunshot_dir = a.substr(11)
		world.street_fight.skip_deploy = true
	elif a == "--balltest":
		_ball_test = true
	elif a == "--boundstest":
		_bounds_test = true
	elif a == "--steertest":
		# with --preset=ground:veh:KIND --cqbtest: which way does right turn it
		_steer_test = true
		world.street_fight._cqb_test = true
	elif a == "--cqbtest":
		# with --preset=cqb: watch a street fight run and say what happened
		world.street_fight._cqb_test = true
	elif a.begins_with("--cqbfix="):
		_cqb_fix = a.substr(9)
	elif a == "--aimtest":
		_aim_test = true
	elif a.begins_with("--dotshot="):
		_dot_shot = a.substr(10)
		world.street_fight.skip_deploy = true
	elif a == "--sighttest":
		_sight_test = true
	else:
		return false
	return true


#region --obstest
## The obstacle grid against every box, one by one, round a real town.
var _obs_test := false

func tick_obs() -> void:
	if _obs_test and is_instance_valid(world.cqb):
		_obs_test = false
		_run_obs_test()

## The obstacle grid answers from the cells a query touches; this asks the same
## questions of every box in the field, one at a time, and compares. Points,
## padded points, feet, floors, roofs, rifle-round steps and sight lines across
## the town, plus a few long lines out of it.
func _run_obs_test() -> void:
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad: Array = []
	var n_ent: int = Obstacles._dead.size()
	var inside := func(id: int, p: Vector3, r: float, feet: bool) -> bool:
		var b: int = id * Obstacles.STRIDE
		var e: PackedFloat32Array = Obstacles._ent
		var dy: float = p.y - e[b + 1]
		if feet:
			if dy < -1.85 or dy >= e[b + 4] - 0.02:
				return false
		elif dy < -r or dy > e[b + 4] + r:
			return false
		var dx: float = p.x - e[b]
		var dz: float = p.z - e[b + 2]
		var lx: float = dx * e[b + 6] + dz * e[b + 7]
		var lz: float = -dx * e[b + 7] + dz * e[b + 6]
		return absf(lx) <= e[b + 3] + r and absf(lz) <= e[b + 5] + r
	var seg_ref := func(a: Vector3, z: Vector3) -> float:
		var best := 1.0
		var d: Vector3 = z - a
		var e: PackedFloat32Array = Obstacles._ent
		for id in n_ent:
			# rounds and sight stop on soft entries too
			if Obstacles._dead[id] == Obstacles.GONE:
				continue
			var b: int = id * Obstacles.STRIDE
			var cs: float = e[b + 6]
			var sn: float = e[b + 7]
			var ox: float = a.x - e[b]
			var oz: float = a.z - e[b + 2]
			var p3 := Vector3(ox * cs + oz * sn, a.y - e[b + 1], -ox * sn + oz * cs)
			var v3 := Vector3(d.x * cs + d.z * sn, d.y, -d.x * sn + d.z * cs)
			var lo := Vector3(-e[b + 3], 0.0, -e[b + 5])
			var hi := Vector3(e[b + 3], e[b + 4], e[b + 5])
			var t0 := 0.0
			var t1 := best
			var miss := false
			for ax in 3:
				if absf(v3[ax]) < 1e-7:
					if p3[ax] < lo[ax] or p3[ax] > hi[ax]:
						miss = true
						break
				else:
					var ta: float = (lo[ax] - p3[ax]) / v3[ax]
					var tb: float = (hi[ax] - p3[ax]) / v3[ax]
					t0 = maxf(t0, minf(ta, tb))
					t1 = minf(t1, maxf(ta, tb))
					if t0 > t1:
						miss = true
						break
			if not miss:
				best = t0
		return best
	var counts := {"hit": 0, "blocks": 0, "floor": 0, "top": 0, "step": 0, "sight": 0, "long": 0}
	var t_new := 0
	for i in 3000:
		var p := Vector3(c.x + rng.randf_range(-150, 150), 0.0, c.z + rng.randf_range(-150, 150))
		p.y = Sim.height_at(p.x, p.z) + rng.randf_range(-0.5, 14.0)
		var r: float = [0.0, 0.36, 1.0, 4.2, 9.0][i % 5]
		var want_hit := false
		var want_feet := false
		var want_top := -1e9
		var want_floor := -1e9
		for id in n_ent:
			if Obstacles._dead[id] != 0:
				continue
			if not want_hit and inside.call(id, p, r, false):
				want_hit = true
			if not want_feet and inside.call(id, p, r, true):
				want_feet = true
			var b: int = id * Obstacles.STRIDE
			var e: PackedFloat32Array = Obstacles._ent
			if inside.call(id, Vector3(p.x, e[b + 1] + 0.01, p.z), 0.0, false):
				var top: float = e[b + 1] + e[b + 4]
				want_top = maxf(want_top, top)
				if top <= p.y + 0.55:
					want_floor = maxf(want_floor, top)
		var t0 := Time.get_ticks_usec()
		var got_hit: bool = Obstacles.hit(p, r) >= 0
		var got_feet: bool = Obstacles.blocks(p, r) >= 0
		var got_top: float = Obstacles.top_at(p.x, p.z)
		var got_floor: float = Obstacles.floor_under(p.x, p.z, p.y)
		t_new += Time.get_ticks_usec() - t0
		counts["hit"] += int(got_hit)
		counts["blocks"] += int(got_feet)
		counts["top"] += int(got_top > -1e8)
		counts["floor"] += int(got_floor > -1e8)
		if got_hit != want_hit:
			bad.append("hit(%s, %.2f): grid %s, every box %s" % [str(p), r, got_hit, want_hit])
		if got_feet != want_feet:
			bad.append("blocks(%s, %.2f): grid %s, every box %s" % [str(p), r, got_feet, want_feet])
		if absf(got_top - want_top) > 1e-3:
			bad.append("top_at(%s): grid %.3f, every box %.3f" % [str(p), got_top, want_top])
		if absf(got_floor - want_floor) > 1e-3:
			bad.append("floor_under(%s): grid %.3f, every box %.3f" % [str(p), got_floor, want_floor])
		# a rifle round's step, a sight line across town, and a long line out
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
		var q: Vector3 = Vector3(c.x + rng.randf_range(-150, 150), 0.0, c.z + rng.randf_range(-150, 150))
		q.y = Sim.height_at(q.x, q.z) + rng.randf_range(0.5, 10.0)
		var lines: Array = [["step", p, p + dir * 7.5], ["sight", p, q],
			["long", p, p + dir * 2500.0]]
		for ln in lines:
			var a: Vector3 = ln[1]
			var z: Vector3 = ln[2]
			var t1 := Time.get_ticks_usec()
			var got: float = Obstacles.segment(a, z)
			t_new += Time.get_ticks_usec() - t1
			var want: float = seg_ref.call(a, z)
			if want < 1.0:
				counts[ln[0]] += 1
			if absf(got - want) > 1e-4:
				bad.append("segment %s %s -> %s: grid %.5f, every box %.5f" % [ln[0], str(a), str(z), got, want])
	var n_soft := 0
	for id in n_ent:
		if Obstacles._dead[id] == Obstacles.SOFT:
			n_soft += 1
	print("[obs] %d boxes in the field, %d of them soft; 3000 points and 9000 lines round %s" % [
		n_ent, n_soft, str(c.round())])
	print("[obs] found: %s" % str(counts))
	print("[obs] the grid took %.1f ms for all of it" % (float(t_new) * 0.001))
	for b in bad.slice(0, 12):
		print("[obs] MISMATCH %s" % b)
	print("[obs] %d mismatches" % bad.size())
	print("[obs] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --gibtest
## Forty men down at once, every way there is to go down.
var _gib_test := false

func tick_gib() -> void:
	if _gib_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_gib_test = false
		_run_gib_test()

## What dying costs. Forty men killed in one frame in front of the player --
## shells, heads, limbs and plain falls, ten of each -- and then what is lying
## about: how long the frame took, how many separate meshes and materials the
## pieces brought with them, and what the physics step cost while it settled.
func _run_gib_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 30:
		await world.get_tree().physics_frame
	var front: Vector3 = world.walker.global_position + Vector3(0, 0, -14)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var t0 := Time.get_ticks_usec()
	for i in 40:
		var kind: int = i % 4
		var amount: float = [300.0, 30.0, 55.0, 20.0][kind]
		var at := front + Vector3(float(i % 8) * 1.6 - 5.6, 0.0, float(i / 8.0) * 1.6)
		at.y = Sim.height_at(at.x, at.z)
		Ragdoll.fall(world, Transform3D(Basis(), at), Vector3.ZERO,
			Color(0.27, 0.31, 0.22), Color(0.24, 0.27, 0.20), amount, kind == 1, false,
			Vector3(0, 0, -1))
	var spent: float = float(Time.get_ticks_usec() - t0) * 0.001
	var made: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - before
	var meshes := {}
	var mats := {}
	var pieces := 0
	for n in world.get_children():
		if n is Ragdoll or n is Effects.Debris:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				pieces += 1
				if m.mesh != null:
					meshes[m.mesh.get_rid()] = true
					var sm: Material = m.material_override if m.material_override != null \
						else m.mesh.surface_get_material(0)
					if sm != null:
						mats[sm.get_rid()] = true
	var nf := 0
	var wall := 0.0
	var worst := 0.0
	var pairs := 0
	var last := Time.get_ticks_usec()
	for i in 240:
		await world.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft: float = float(now - last) * 0.001
		last = now
		wall += ft
		worst = maxf(worst, ft)
		pairs = maxi(pairs, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
		nf += 1
	var still := 0
	var moving := 0
	var bodies := 0
	var sunk := 0
	for n in world.get_children():
		if n is Ragdoll:
			for limb in (n as Ragdoll).bodies.values():
				if not is_instance_valid(limb):
					continue
				bodies += 1
				var lp: Vector3 = (limb as Node3D).global_position
				# through the floor, not pressed into it: a pile of forty
				# leaves a limb or two half buried for a moment, which the
				# floor pushes back out
				if lp.y < Sim.height_at(lp.x, lp.z) - 2.0:
					sunk += 1
					if sunk <= 6:
						var o: Vector3 = (n as Ragdoll).global_position
						print("[gib]   sunk %s: y %.2f, ground there %.2f, ground under the body %.2f, %.1f m from it" % [
							String((limb as Node).name), lp.y, Sim.height_at(lp.x, lp.z),
							Sim.height_at(o.x, o.z), Vector2(lp.x - o.x, lp.z - o.z).length()])
		if n is Effects.Debris:
			if (n as Node).is_physics_processing():
				moving += 1
			else:
				still += 1
	print("[gib] 40 deaths in one frame: %.1f ms, %d nodes made" % [spent, made])
	print("[gib] %d drawn pieces using %d distinct meshes and %d distinct materials" % [
		pieces, meshes.size(), mats.size()])
	print("[gib] the next %d frames: %.2f ms a frame on average, worst %.1f ms; up to %d collision pairs" % [
		nf, wall / float(nf), worst, pairs])
	print("[gib] debris after 2 s: %d still being ticked, %d asleep" % [moving, still])
	print("[gib] %d limbs lying about, %d of them under the ground" % [bodies, sunk])
	print("[gib] RESULT: %s" % ("ok" if sunk == 0 and bodies > 0 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --roundtest
## Rounds against a wall and a parked car, and the weapon camera on his own.
var _round_test := false

func tick_round() -> void:
	if _round_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker) and is_instance_valid(world.cam):
		_round_test = false
		_run_round_test()

## Two things that were wrong together. A shell or a machine-gun round went
## straight through a house, and every round went through a car; and the
## weapon camera rode stores but never a round from a gun or from a man's
## shoulder. A building and a soft prop near the town are each shot at, end
## on, with a rifle round and a cannon round, and where each stops is checked
## against the face; then the player fires his rifle and a rocket with the
## camera armed, and each is checked for being ridden and for handing the
## screen back.
func _run_round_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 20:
		await world.get_tree().physics_frame
	var bad: Array = []
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var e: PackedFloat32Array = Obstacles._ent
	var picks := {}
	for id in Obstacles._dead.size():
		var b: int = id * Obstacles.STRIDE
		if Vector2(e[b] - c.x, e[b + 2] - c.z).length() > 400.0:
			continue
		var st: int = Obstacles._dead[id]
		if st == Obstacles.LIVE and e[b + 4] > 4.0 and minf(e[b + 3], e[b + 5]) > 2.0 \
				and not picks.has("building"):
			picks["building"] = id
		if st == Obstacles.SOFT and e[b + 4] > 0.8 and minf(e[b + 3], e[b + 5]) > 0.25 \
				and not picks.has("prop"):
			picks["prop"] = id
	for what in ["building", "prop"]:
		if not picks.has(what):
			bad.append("no %s near the town to shoot at" % what)
			continue
		var id: int = picks[what]
		var b: int = id * Obstacles.STRIDE
		var mid := Vector3(e[b], e[b + 1] + minf(e[b + 4] * 0.5, 1.2), e[b + 2])
		var dir := Vector3(e[b + 6], 0.0, e[b + 7])        # the box's own x axis
		# from open ground: back out from the face until nothing is standing there
		var back_off := 12.0
		while back_off < 60.0 and Obstacles.hit(mid - dir * (e[b + 3] + back_off), 0.3) >= 0:
			back_off += 1.0
		var from: Vector3 = mid - dir * (e[b + 3] + back_off)
		var far: Vector3 = mid + dir * (e[b + 3] + 30.0)
		var t_wall: float = Obstacles.segment(from, far)
		var face: Vector3 = from.lerp(far, t_wall)
		for kind in ["rifle", "cannon"]:
			var r: Node3D = Effects.bullet(world, from, dir * 880.0, null, 10.0, 7) \
				if kind == "rifle" else Effects.tracer(world, from, dir * 1000.0, null, 10.0, 7)
			var last: Vector3 = from
			for f in 90:
				if not is_instance_valid(r):
					break
				last = r.global_position
				await world.get_tree().physics_frame
			var went: float = from.distance_to(last)
			var to_face: float = from.distance_to(face)
			var stopped: bool = not is_instance_valid(r)
			print("[round] %s round at a %s (%.1f m tall): wall %.1f m out, the round got %.1f m%s" % [
				kind, what, e[b + 4], to_face, went, "" if stopped else " and was still going"])
			if t_wall >= 1.0:
				bad.append("the line at the %s does not meet it" % what)
			elif not stopped or went > to_face + 0.5:
				bad.append("a %s round went through the %s" % [kind, what])
	# The weapon camera, on foot.
	world.weapon_cam_on = true
	var eye: Vector3 = world.walker.cam.global_position
	var look: Vector3 = -world.walker.cam.global_transform.basis.z
	# somebody else's round is not his to ride
	if not world.cqb.soldiers.is_empty() and is_instance_valid(world.cqb.soldiers[0]):
		Effects.bullet(world, eye + Vector3(0, 0, 3), look * 880.0, world.cqb.soldiers[0], 1.0, 1)
		if world.cam.riding():
			bad.append("the camera rode a round somebody else fired")
	for kind in ["rifle", "rocket"]:
		if kind == "rifle":
			Firearm.fire(world, world.walker, world.walker.side, Firearm.spec("carbine"), eye, look, 0.0)
		else:
			Firearm.rocket(world, world.walker, world.walker.side, Firearm.spec("law"), eye, look)
		var on: Variant = world.cam.weapon_cam
		var took: bool = on != null and is_instance_valid(on) and world.cam.current \
			and not world.walker.cam.current
		# a second round straight after is not taken off the first
		Firearm.fire(world, world.walker, world.walker.side, Firearm.spec("carbine"), eye, look, 0.0)
		var kept: bool = world.cam.weapon_cam == on
		var waited := 0
		while world.cam.riding() and waited < 900:
			await world.get_tree().physics_frame
			waited += 1
		await world.get_tree().process_frame
		await world.get_tree().process_frame
		var back: bool = world.walker.cam.current
		print("[round] %s with the weapon camera armed: ridden %s, kept over the next round %s, screen back to his eyes %s after %.1f s" % [
			kind, str(took), str(kept), str(back), float(waited) / 120.0])
		if not took:
			bad.append("his %s was not ridden" % kind)
		if not kept:
			bad.append("the ride on his %s was cut by the next round" % kind)
		if not back:
			bad.append("the screen did not come back to him after the %s" % kind)
	world.weapon_cam_on = false
	for b2 in bad:
		print("[round] %s" % b2)
	print("[round] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --pronetest
## Lying down and shooting: where the rounds start and where they go.
var _prone_test := false

func tick_prone() -> void:
	if _prone_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_prone_test = false
		_run_prone_test()

## Lying in the road and shooting. For each of a few lines of sight, from the
## hip and down the sights, the round is followed from the muzzle to wherever
## it stops, and compared with where the line of sight meets the world: how
## far along, how far off it, and how close to the road it ran on the way.
func _run_prone_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	w.stance = 2
	for i in 120:
		await world.get_tree().physics_frame
	# down the longest open line from where he lies
	var best_yaw := 0.0
	var best_reach := 0.0
	for k in 24:
		var yv: float = TAU * float(k) / 24.0
		var dirv := Vector3(-sin(yv), 0.0, -cos(yv))
		var e0: Vector3 = w.global_position + Vector3(0, 0.46, 0)
		var r0: float = Firearm.sight_range(e0, dirv, 300.0)
		if r0 > best_reach:
			best_reach = r0
			best_yaw = yv
	w.yaw = best_yaw
	print("[prone] lying facing %.0f deg, %.0f m of open line" % [rad_to_deg(best_yaw), best_reach])
	# every round as it leaves, where it leaves from
	var spawned: Array = []
	var was_watch: Callable = Effects.round_watch
	Effects.round_watch = func(shot: Node3D, shooter: Node) -> void:
		if shooter == w:
			spawned.append([shot, shot.global_position])
	var bad: Array = []
	for view in ["first", "third"]:
		w.third = view == "third"
		for ads in [false, true]:
			w.hold_ads = ads
			for p in [-0.10, -0.04, 0.0, 0.04]:
				w.pitch = p
				w._recoil = 0.0
				w._bloom = 0.0
				for i in 90:
					await world.get_tree().physics_frame
				var eye: Vector3 = w.cam.global_position
				var look: Vector3 = -w.cam.global_transform.basis.z
				var muzzle: Vector3 = w.body.muzzle_pos()
				var gm: float = Sim.height_at(muzzle.x, muzzle.z)
				# where the crosshair is: the first thing the line of sight meets
				var reach: float = Firearm.sight_range(eye, look, 600.0)
				var mark: Vector3 = eye + look * reach
				spawned.clear()
				Input.action_press(&"foot_fire")
				await world.get_tree().physics_frame
				Input.action_release(&"foot_fire")
				var tag := "%s %s pitch %+.2f" % [view, "ADS" if ads else "hip", p]
				if spawned.is_empty():
					for i in 4:
						await world.get_tree().physics_frame
				if spawned.is_empty():
					bad.append("%s: no round came out" % tag)
					continue
				var shot: Variant = spawned[0][0]
				var start: Vector3 = spawned[0][1]
				# read as it leaves: it says where it stopped on the tick it frees itself
				var ends: Array = []
				if is_instance_valid(shot):
					var rnd := shot as Tracer
					rnd.tree_exiting.connect(func() -> void: ends.append(rnd.ended_at))
				for f in 300:
					if not is_instance_valid(shot) or not ends.is_empty():
						break
					await world.get_tree().physics_frame
				var end: Vector3 = ends[0] if not ends.is_empty() else Vector3.INF
				if end == Vector3.INF:
					bad.append("%s: round never said where it stopped" % tag)
					continue
				var miss: float = end.distance_to(mark) if reach < 599.0 else -1.0
				# how far off the line from the eye to the mark the round ended
				var along: float = (end - eye).dot(look)
				var off: float = ((end - eye) - look * along).length()
				print("[prone] %s: muzzle %.2f m off the road, round from %.2f m off the muzzle; crosshair on the world at %.1f m, round ended %.1f m along, %.2f m off the line%s" % [
					tag, muzzle.y - gm, start.distance_to(muzzle), reach, along, off,
					(", %.2f m from the mark" % miss) if miss >= 0.0 else ""])
				# from the muzzle, or -- when the muzzle could not see the mark --
				# from the line of sight itself
				var on_line: float = ((start - eye) - look * (start - eye).dot(look)).length()
				if start.distance_to(muzzle) > 0.3 and on_line > 0.05:
					bad.append("%s: the round started %.2f m from the muzzle and %.2f m off the line of sight" % [
						tag, start.distance_to(muzzle), on_line])
				# From the hip it scatters by design, and along a line skimming the
				# road a fraction of a degree is a long way: only an aimed round
				# is held to landing on the mark.
				if not ads:
					pass
				elif reach < 599.0 and absf(along - reach) > maxf(1.5, reach * 0.06):
					bad.append("%s: crosshair on the world at %.1f m, the round stopped at %.1f m" % [tag, reach, along])
				elif reach >= 599.0 and along < 300.0:
					bad.append("%s: nothing under the crosshair, the round stopped at %.1f m" % [tag, along])
				if ads and reach < 599.0 and off > 0.25 + along * 0.004:
					bad.append("%s: down the sights, the round ended %.2f m off the line" % [tag, off])
	# A sill in front of him: 0.62 m of wall four metres out, over the muzzle
	# lying down and under the view over his shoulder. Aimed over it, the
	# round has to go over it too.
	w.third = true
	w.hold_ads = true
	w.pitch = -0.02
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var sill_at: Vector3 = w.global_position + fwd * 4.0
	var sill: int = Obstacles.add_box(Vector3(sill_at.x, Sim.height_at(sill_at.x, sill_at.z), sill_at.z),
		3.0, 0.62, 0.15, w.yaw)
	for i in 90:
		await world.get_tree().physics_frame
	var eye2: Vector3 = w.cam.global_position
	var look2: Vector3 = -w.cam.global_transform.basis.z
	var reach2: float = Firearm.sight_range(eye2, look2, 600.0)
	var muz2: Vector3 = w.body.muzzle_pos()
	spawned.clear()
	var ends2: Array = []
	Input.action_press(&"foot_fire")
	await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	for i in 4:
		if not spawned.is_empty():
			break
		await world.get_tree().physics_frame
	if spawned.is_empty():
		bad.append("over the sill: no round came out")
	else:
		var r2 := spawned[0][0] as Tracer
		var from2: Vector3 = spawned[0][1]
		if is_instance_valid(r2):
			r2.tree_exiting.connect(func() -> void: ends2.append(r2.ended_at))
		for f in 300:
			if not ends2.is_empty() or not is_instance_valid(r2):
				break
			await world.get_tree().physics_frame
		var end2: Vector3 = ends2[0] if not ends2.is_empty() else Vector3.INF
		var along2: float = (end2 - eye2).dot(look2)
		print("[prone] over a 0.62 m sill 4 m out, third person: muzzle %.2f m up, round left %.2f m from the muzzle; crosshair on the world at %.1f m, round ended %.1f m along" % [
			muz2.y - Sim.height_at(muz2.x, muz2.z), from2.distance_to(muz2), reach2, along2])
		if along2 < 6.0:
			bad.append("over the sill: the round went into it at %.1f m" % along2)
		elif reach2 < 599.0 and absf(along2 - reach2) > maxf(1.5, reach2 * 0.06):
			bad.append("over the sill: crosshair at %.1f m, round stopped at %.1f m" % [reach2, along2])
	Obstacles.remove(sill)
	Effects.round_watch = was_watch
	w.third = false
	for b in bad:
		print("[prone] %s" % b)
	print("[prone] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --yawtest
## Whether a turned building's obstacle box is turned the way its mesh is.
var _yaw_test := false

func tick_yaw() -> void:
	if _yaw_test and is_instance_valid(world.cqb) and is_instance_valid(world.cqb.dressing):
		_yaw_test = false
		_run_yaw_test()

## Every prop the town put down at an angle, against the box it filed for
## itself: points well inside the drawn mesh, near its corners, should be
## inside the obstacle box. A box turned the other way from its mesh puts the
## corners outside, and the wall is somewhere it is not drawn.
func _run_yaw_test() -> void:
	var ts: Node = world.cqb.dressing
	var tried := 0
	var inside := 0
	var props := 0
	for mi in ts.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var yaw: float = m.global_rotation.y
		var turn: float = absf(fmod(absf(yaw), PI * 0.5))
		if turn < 0.15 or turn > PI * 0.5 - 0.15:
			continue
		var ab: AABB = m.mesh.get_aabb()
		if ab.size.x < 1.2 or ab.size.z < 1.2 or ab.size.y < 0.6:
			continue
		props += 1
		# the corners of the footprint, pulled in a fifth, half way up
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				var lp := ab.get_center() + Vector3(cx * ab.size.x * 0.4, 0.0, cz * ab.size.z * 0.4)
				var wp: Vector3 = m.global_transform * lp
				tried += 1
				if Obstacles.hit(wp, 0.0) >= 0:
					inside += 1
		if props >= 60:
			break
	print("[yaw] %d props set at an angle; %d of %d points well inside their meshes are inside an obstacle box" % [
		props, inside, tried])
	print("[yaw] RESULT: %s" % ("ok" if tried > 0 and inside >= int(tried * 0.9) else "FAILED"))
	world.get_tree().quit()
#endregion


#region --zoomtest
## The map from the street out to the planet and back, and the corner map.
var _zoom_test := false

func tick_zoom() -> void:
	if _zoom_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker) and is_instance_valid(world.map):
		_zoom_test = false
		_run_zoom_test()

## In a street fight the map opens on the street; the wheel takes it out to the
## whole planet and back in again, keeping the same place in the middle of the
## screen across each handover; and the corner map has the buildings round him.
func _run_zoom_test() -> void:
	for i in 30:
		await world.get_tree().process_frame
	var bad: Array = []
	world.map.toggle()
	await world.get_tree().process_frame
	var vp: Vector2 = world.map.get_viewport_rect().size
	var me := Vector2(world.walker.global_position.x, world.walker.global_position.z)
	print("[map] opened: globe %s, zoom %.0f, %.0f m from him" % [str(world.map.globe), world.map.zoom,
		world.map.centre.distance_to(me)])
	if world.map.globe or world.map.zoom < 1000.0 or world.map.centre.distance_to(me) > 30.0:
		bad.append("a street fight's map did not open on the street on him")
	var wheel := func(up: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.position = vp * 0.5
		world.map._gui_input(e)
	# out to the planet
	var before: Vector2 = world.map.centre
	var n := 0
	while not world.map.globe and n < 200:
		wheel.call(false)
		n += 1
	if not world.map.globe:
		bad.append("zooming out never reached the planet (zoom %.2f)" % world.map.zoom)
	else:
		var mid: Vector2 = world.map._globe_point(vp * 0.5)
		print("[map] out to the planet after %d notches; the middle of the globe is %.1f km from where the chart was" % [
			n, mid.distance_to(before) * 0.001])
		if mid.distance_to(before) > 2000.0:
			bad.append("the globe opened %.0f km away from where the chart was" % (mid.distance_to(before) * 0.001))
	var m2 := 0
	while world.map.globe_zoom > 0.7 and m2 < 200:
		wheel.call(false)
		m2 += 1
	print("[map] all the way out: globe zoom %.2f, the planet %s on screen" % [world.map.globe_zoom,
		"wholly" if world.map.globe_zoom <= 1.0 else "partly"])
	if world.map.globe_zoom > 1.0:
		bad.append("could not zoom out to see the whole planet")
	# and back in to the street
	var g_mid: Vector2 = world.map._globe_point(vp * 0.5)
	var k := 0
	while world.map.globe and k < 400:
		wheel.call(true)
		k += 1
	if world.map.globe:
		bad.append("zooming back in never reached the street map")
	else:
		print("[map] back to the chart after %d notches, %.1f km from the globe's middle" % [
			k, world.map.centre.distance_to(g_mid) * 0.001])
		if world.map.centre.distance_to(g_mid) > 2000.0:
			bad.append("the chart came back %.0f km from where the globe was looking" % (
				world.map.centre.distance_to(g_mid) * 0.001))
		var j := 0
		while world.map.zoom < 2400.0 and j < 200:
			wheel.call(true)
			j += 1
		print("[map] street level again (zoom %.0f) after %d more" % [world.map.zoom, j])
	world.map.toggle()
	# the corner map
	for i in 10:
		world.hud.queue_redraw()
		await world.get_tree().process_frame
	var cm: Variant = world.hud.get("_cqb_map")
	if cm == null or not is_instance_valid(cm):
		bad.append("no corner map")
	else:
		var tris: int = 0
		var mesh: Variant = cm.get("_mesh")
		if mesh != null:
			tris = int((mesh as ArrayMesh).surface_get_array_len(0) / 3.0)
		print("[map] corner map: %d footprint triangles round him, %.0f m across" % [tris,
			float(cm.get("SPAN"))])
		if tris == 0:
			bad.append("the corner map has no buildings on it")
	for b in bad:
		print("[map] %s" % b)
	print("[map] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --armstest
## Every class, every weapon in it fired at a mark, and every sight.
var _arms_test := false

func tick_arms() -> void:
	if _arms_test and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_arms_test = false
		_run_arms_test()

## Every class deployed, and both its weapons taken up and fired at a mark on
## the road down the longest open line: where each round comes down against
## where it was laid. Then each sight's magnification, and the deploy screen
## with every class on it.
func _run_arms_test() -> void:
	world.cqb.set_process(false)
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
			(sd as Node3D).global_position += Vector3(0, -500, 0)
	var w: Walker = world.walker
	w.stance = 0
	w.hold_ads = true
	for i in 30:
		await world.get_tree().physics_frame
	# A heading down which the road itself is the mark, 45 and 90 m out: the
	# line from the eye to each meets nothing on the way, so what is under the
	# crosshair is the road and not the top edge of something in front of it.
	var best_yaw := 0.0
	var found := false
	var e0: Vector3 = w.global_position + Vector3(0, 1.6, 0)
	for k in 72:
		var yv: float = TAU * float(k) / 72.0
		var fl := Vector3(-sin(yv), 0.0, -cos(yv))
		var ok := true
		for dd in [45.0, 90.0]:
			var sp: Vector3 = e0 + fl * dd
			sp.y = Sim.height_at(sp.x, sp.z)
			var dl: Vector3 = (sp - e0).normalized()
			if absf(Firearm.sight_range(e0, dl, 200.0) - e0.distance_to(sp)) > 0.6:
				ok = false
		if ok:
			best_yaw = yv
			found = true
			break
	w.yaw = best_yaw
	print("[arms] facing %.0f deg, %s" % [rad_to_deg(best_yaw),
		"road clear to 90 m" if found else "NO clear heading found"])
	var spawned: Array = []
	var was_watch: Callable = Effects.round_watch
	Effects.round_watch = func(shot: Node3D, shooter: Node) -> void:
		if shooter == w:
			spawned.append(shot)
	var bad: Array = []
	var tried := {}
	for ci in Firearm.CLASSES.size():
		var c: Dictionary = (Firearm.CLASSES[ci] as Dictionary).duplicate()
		w.apply_class(c)
		for si in 2:
			var idx: int = int(w.slots[si])
			var id := String(Firearm.KIT[idx]["id"])
			if tried.has(id):
				continue
			tried[id] = true
			w._take_up(idx, false)
			w.ammo = int(w.gun_spec()["mag"])
			var g: Dictionary = w.gun_spec()
			var launcher := String(g.get("launcher", ""))
			if launcher == "sam":
				continue                # needs an aircraft to lock; flown elsewhere
			# a mark on the road: 45 m out, or 90 for the launcher
			var want: float = 90.0 if launcher == "gl" else 45.0
			var eye: Vector3 = w.cam.global_position
			var flat := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
			var spot: Vector3 = eye + flat * want
			spot.y = Sim.height_at(spot.x, spot.z)
			w.pitch = atan2(spot.y - eye.y, want)
			w._recoil = 0.0
			w._bloom = 0.0
			w._shot_cd = 0.0
			for i in 90:
				await world.get_tree().physics_frame
			eye = w.cam.global_position
			var look: Vector3 = -w.cam.global_transform.basis.z
			var mark: Vector3 = eye + look * Firearm.sight_range(eye, look, 600.0)
			# sighted in at the mark's range, as a shooter would dial it
			w.zero_override = eye.distance_to(mark)
			spawned.clear()
			Input.action_press(&"foot_fire")
			await world.get_tree().physics_frame
			await world.get_tree().physics_frame
			Input.action_release(&"foot_fire")
			for i in 4:
				if not spawned.is_empty():
					break
				await world.get_tree().physics_frame
			if spawned.is_empty():
				bad.append("%s (%s): nothing came out" % [id, String(c["name"])])
				continue
			# every pellet of a shotgun's load, and where the load centred
			var ends: Array = []
			for sh in spawned:
				var shot: Node = sh
				shot.tree_exiting.connect(func() -> void: ends.append(shot.get("ended_at")))
			for f in 900:
				if ends.size() >= spawned.size():
					break
				await world.get_tree().physics_frame
			var end: Variant = null
			var n_end := 0
			var sum := Vector3.ZERO
			for e in ends:
				if e != null and e != Vector3.INF:
					sum += e as Vector3
					n_end += 1
			if n_end > 0:
				end = sum / float(n_end)
			if end == null:
				bad.append("%s: never said where it came down" % id)
				continue
			var miss: float = (end as Vector3).distance_to(mark)
			var rel: Vector3 = (end as Vector3) - eye
			var along: float = rel.dot(look)
			print("[arms] %-22s %s: laid on %.1f m, came down %.2f m from the mark (%.1f m along the line, %.2f m off it; ads %.2f, spread %.4f)" % [
				String(g["name"]), String(c["name"]), eye.distance_to(mark), miss, along,
				(rel - look * along).length(), w._ads, w.spread_now])
			# a 40 mm round is a lob; a rifle round from the shoulder is not
			# Judged off the line of sight, not along it: onto a flat road
			# forty-five metres out the line meets the ground at two degrees,
			# and there the ordinary spread of a burst is metres along it. A
			# lob is judged on the mark itself.
			var off: float = (rel - look * along).length()
			var allow: float = 0.15 + along * w.spread_now * 2.5
			if launcher == "gl":
				if miss > 2.5:
					bad.append("%s: %.1f m off the mark" % [id, miss])
			elif off > allow:
				bad.append("%s: %.2f m off the line of sight at %.0f m (allowed %.2f)" % [id, off, along, allow])
	Effects.round_watch = was_watch
	# the sights, on the carbine
	for sg in Firearm.SIGHTS:
		var fg: Dictionary = Firearm.fitted("carbine", {"sight": sg})
		print("[arms] carbine with %-6s %.1fx  (%s)" % [sg, 74.0 / float(fg["fov"]),
			String(fg.get("reticle", "dot" if fg.get("dot", false) else "irons"))])
	var f2x: Dictionary = Firearm.fitted("carbine", {"sight": "2x"})
	var facog: Dictionary = Firearm.fitted("carbine", {"sight": "acog"})
	if not (f2x.get("scope", false) and facog.get("scope", false) \
			and absf(74.0 / float(f2x["fov"]) - 2.0) < 0.3 and absf(74.0 / float(facog["fov"]) - 4.0) < 0.4):
		bad.append("the 2x and the ACOG are not 2x and 4x")
	# the deploy screen, with every class
	var dm := DeployMenu.new()
	world.add_child(dm)
	dm.open("any", true, "usa")
	for ci2 in CqbMatch.kit_classes().size():
		dm._pick(ci2)
	if dm._sight.item_count != Firearm.SIGHTS.size():
		bad.append("the deploy screen offers %d sights of %d" % [dm._sight.item_count, Firearm.SIGHTS.size()])
	dm.queue_free()
	for b in bad:
		print("[arms] %s" % b)
	print("[arms] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --steadytest
## How far the sights wander: a sniper rifle on its scope standing, holding a
## breath, lying down (rested) -- and fire select: a burst is three rounds a
## pull. --preset=range:f16 --steadytest
var _steady_test := false

func tick_steady() -> void:
	if _steady_test and is_instance_valid(world.walker):
		_steady_test = false
		_run_steady_test()

func _wander(w: Walker, secs: float) -> float:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in int(Engine.physics_ticks_per_second * secs):
		await world.get_tree().physics_frame
		lo = Vector2(minf(lo.x, w.sway.x), minf(lo.y, w.sway.y))
		hi = Vector2(maxf(hi.x, w.sway.x), maxf(hi.y, w.sway.y))
	return (hi - lo).length() * 1000.0     # mils, peak to peak

func _run_steady_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var bad: Array = []
	var sn: int = Firearm.index_of("sniper")
	w.slots[0] = sn
	w._rounds[sn] = 5
	w._take_up(sn)
	w.hold_ads = true
	for i in 90:
		await world.get_tree().physics_frame
	var stand: float = await _wander(w, 4.0)
	Input.action_press(&"throttle_up")
	for i in 20:
		await world.get_tree().physics_frame
	var held: float = await _wander(w, 2.5)
	Input.action_release(&"throttle_up")
	for i in Engine.physics_ticks_per_second * 6:
		await world.get_tree().physics_frame
	w.stance = 2                  # lying down, the way the Z key puts him
	for i in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var lying: float = await _wander(w, 4.0)
	print("[steady] sniper on the scope, wander peak to peak: standing %.1f mil, holding breath %.1f, prone and rested (%s) %.1f" % [
		stand, held, "rested" if w.mounted else "NOT rested", lying])
	if not (held < stand * 0.4 and lying < stand * 0.4 and w.mounted):
		bad.append("steadying or resting does not steady it")
	w.stance = 0
	w.hold_ads = false
	# fire select on the carbine
	var cb: int = Firearm.index_of("carbine")
	w.slots[0] = cb
	w._rounds[cb] = 30
	w._spare[cb] = 90
	w._take_up(cb)
	for i in 60:
		await world.get_tree().physics_frame
	w.fire_mode[cb] = "burst"
	var a0: int = w.ammo
	Input.action_press(&"foot_fire")
	await world.get_tree().physics_frame
	await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var burst: int = a0 - w.ammo
	w.fire_mode[cb] = "semi"
	a0 = w.ammo
	Input.action_press(&"foot_fire")
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	Input.action_release(&"foot_fire")
	var semi: int = a0 - w.ammo
	print("[steady] carbine: modes %s; a pull on BURST fired %d, a held trigger on SEMI fired %d" % [
		str(Walker.modes_of(w.gun_spec())), burst, semi])
	if burst != 3 or semi != 1:
		bad.append("fire select is wrong")
	print("[steady] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --holdfire
## Shooting in and out of an aircraft's hold, in flight. From inside: at the
## side wall and the shut ramp the round hits the aircraft; out over the open
## ramp it goes, carrying the aircraft's speed; up at the tail from the ramp
## it hits the aircraft. From outside: at the side of the fuselage it hits the
## aircraft and not the man behind it; up the open ramp it hits him.
## --preset=free:c130 --holdfire
var _holdfire := false

func tick_holdfire() -> void:
	if _holdfire and world.running and is_instance_valid(world.player):
		_holdfire = false
		_run_holdfire()

func _tracers() -> Array:
	var out: Array = []
	for n in world.get_children():
		if n is Tracer:
			out.append(n)
	return out

## One round from `from` along `dir` (world space), with the aircraft's speed;
## what it hit after a second: [aircraft health lost, man health lost, metres
## the round got from where it started before it ended].
func _hf_round(p: Aircraft, w: Walker, from: Vector3, dir: Vector3, carried: bool) -> Array:
	# fired by him from inside, so it does not start in his own head; from
	# outside, by nobody in particular on the other side
	var hp_a: float = p.health
	var hp_m: float = w.health
	var g: Dictionary = Firearm.spec("carbine")
	var before: Array = _tracers()
	# from inside the hold itself, not merely from the open air behind it
	var lf: Vector3 = p.hold_node().global_transform.affine_inverse() * from
	var hh: Vector3 = p.hold_node().get_meta("half")
	var inside: bool = carried and absf(lf.z) <= hh.z and absf(lf.x) <= hh.x
	Firearm.fire(world, w if inside else null, 1, g, from, dir, 0.0, 1.0, false,
		p.linear_velocity if carried else Vector3.ZERO)
	var mine: Tracer = null
	for t in _tracers():
		if not before.has(t):
			mine = t
	var far := 0.0
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(mine):
			# against the aircraft: how far from it the round has got
			far = maxf(far, mine.global_position.distance_to(p.global_position))
	var lost_a: float = hp_a - p.health
	var lost_m: float = hp_m - w.health
	p.health = hp_a
	w.health = 100.0
	return [lost_a, lost_m, far]

func _run_holdfire() -> void:
	for i in 60:
		await world.get_tree().physics_frame
	var p: Aircraft = world.player
	var at := Vector3(0.0, Sim.height_at(0.0, -6000.0) + 1500.0, -6000.0)
	p.global_transform = Transform3D(Basis.IDENTITY, at)
	p.linear_velocity = Vector3(0, 0, -105.0)
	p.gear_down = false
	p.throttle = 0.7
	p.power = 0.7
	p.active = true
	p.set_autopilot("hold")
	for i in 120:
		await world.get_tree().physics_frame
	var hold: Node3D = p.hold_node()
	world.crew.spawn_walker(hold.global_position)
	var w: Walker = world.walker
	w.global_transform = hold.global_transform
	w.enter_frame(hold, p)
	w.activate()
	w.position = Vector3(0.0, 0.0, 0.0)
	w.side = 0
	for i in 10:
		await world.get_tree().physics_frame
	var bad: Array = []
	var hb: Basis = hold.global_transform.basis.orthonormalized()
	var eye: Vector3 = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	var half: Vector3 = hold.get_meta("half")
	# from inside, at the side wall
	p.ramp_open = false
	hb = hold.global_transform.basis.orthonormalized()
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	var r1: Array = await _hf_round(p, w, eye, hb * Vector3(1, 0, 0), true)
	print("[holdfire] inside, at the side wall: aircraft -%.0f, the round got %.0f m from it" % [r1[0], r1[2]])
	if float(r1[0]) <= 0.0 or float(r1[2]) > 30.0:
		bad.append("the side wall did not stop it and take the hit")
	# from inside, aft at the shut ramp
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var r2: Array = await _hf_round(p, w, eye, hb * Vector3(0, -0.05, 1).normalized(), true)
	print("[holdfire] inside, aft at the shut ramp: aircraft -%.0f, %.0f m" % [r2[0], r2[2]])
	if float(r2[0]) <= 0.0 or float(r2[2]) > 30.0:
		bad.append("the shut ramp did not stop it and take the hit")
	# out over the open ramp
	p.ramp_open = true
	for i in 30:
		await world.get_tree().physics_frame
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var r3: Array = await _hf_round(p, w, eye, hb * Vector3(0, -0.04, 1).normalized(), true)
	print("[holdfire] inside, out over the open ramp: aircraft -%.0f, %.0f m clear of it" % [r3[0], r3[2]])
	if float(r3[0]) > 0.0 or float(r3[2]) < 100.0:
		bad.append("it did not get out over the open ramp")
	# from the ramp, up at the tail
	eye = hold.global_transform * Vector3(0.0, 1.5, 0.0)
	hb = hold.global_transform.basis.orthonormalized()
	var on_ramp: Vector3 = hold.global_transform * Vector3(0.0, 1.0, half.z + 1.0)
	var tail: Vector3 = p.global_transform * Vector3(0.0, p.bounds.end.y - 1.0, p.bounds.end.z - 2.0)
	var r4: Array = await _hf_round(p, w, on_ramp, (tail - on_ramp).normalized(), true)
	print("[holdfire] from the ramp up at the tail: aircraft -%.0f" % r4[0])
	if float(r4[0]) <= 0.0:
		bad.append("a round into its own tail did not hit it")
	# from outside, at the side of the fuselage, the man behind it
	# (where he is now: the aeroplane has flown on a hundred metres since)
	var side_out: Vector3 = hold.global_transform * Vector3(half.x + 25.0, 1.2, 0.0)
	var man: Vector3 = w.global_position + Vector3(0, 1.1, 0)
	var r5: Array = await _hf_round(p, w, side_out, (man - side_out).normalized(), false)
	print("[holdfire] outside, through the side at the man: aircraft -%.0f, man -%.0f" % [r5[0], r5[1]])
	if float(r5[0]) <= 0.0 or float(r5[1]) > 0.0:
		bad.append("a round from outside went through the hull into him")
	# from behind, up the open ramp at him
	var behind: Vector3 = hold.global_transform * Vector3(0.0, 1.1, half.z + 25.0)
	man = w.global_position + Vector3(0, 1.1, 0)
	print("[holdfire]   (he is %s)" % ("alive" if w.is_alive() else "dead"))
	# from someone keeping station behind it -- a shooter standing still on
	# the ground has to lead an aeroplane doing a hundred metres a second, and
	# this is not a test of that
	var r6: Array = await _hf_round(p, w, behind, (man - behind).normalized(), true)
	print("[holdfire] outside, up the open ramp at the man: aircraft -%.0f, man -%.0f" % [r6[0], r6[1]])
	if float(r6[1]) <= 0.0:
		bad.append("a round up the open ramp did not reach him")
	print("[holdfire] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --zerotest
## Sighted in, not ranged: a carbine zeroed at 100 m fired along its sight line
## at each board, from a muzzle under the eye. Where each round strikes against
## the point of aim -- on it at the zero, a little high short of it, low past
## it -- and then the same at 300 m with elevation dialled on.
## --preset=range:f16 --zerotest
var _zero_test := false

func tick_zero() -> void:
	if _zero_test and is_instance_valid(world.walker) and is_instance_valid(world.firing_range):
		_zero_test = false
		_run_zero_test()

func _fire_and_read(w: Walker, g: Dictionary, from: Vector3, d: Vector3, aim_at: Vector3) -> float:
	var n0: int = world.firing_range.rounds.size()
	Firearm.fire(world, w, 0, g, from, d, 0.0)
	for f in 1200:
		await world.get_tree().physics_frame
		if world.firing_range.rounds.size() > n0 \
				and not bool((world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["live"]):
			break
	var lr: Dictionary = world.firing_range.rounds[world.firing_range.rounds.size() - 1]
	var lp: Vector3 = lr["pos"]
	# its height against the point of aim, where it struck the board
	return (lp - aim_at).dot(Vector3.UP)

func _run_zero_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var g: Dictionary = Firearm.spec("carbine")
	var ki: int = Firearm.index_of("carbine")
	w.zero_override = -1.0
	w.elev_mil[ki] = 0.0
	w.wind_mil[ki] = 0.0
	var eye: Vector3 = w.global_position + Vector3(0, 1.5, 0)
	# the muzzle a sight height under the eye and a little ahead
	var bad: Array = []
	var at_zero := INF
	var at_300 := INF
	for t in world.firing_range.targets:
		var rt: FiringRange.RangeTarget = t
		if rt.distance > 310.0:
			continue
		var aim_at: Vector3 = rt.global_position + Vector3(0, rt.cy, 0)
		var look: Vector3 = (aim_at - eye).normalized()
		var from: Vector3 = eye + look * 0.6 + Vector3(0, -float(g["sight"]), 0)
		var d: Vector3 = w.zeroed_aim(g, ki, from, eye + look * 0.6, look)
		var off: float = await _fire_and_read(w, g, from, d, aim_at)
		print("[zero] carbine zeroed at %d m, board at %3d m: struck %+.3f m off the point of aim" % [
			int(w.zero_of(g)), int(rt.distance), off])
		if absf(rt.distance - 100.0) < 5.0:
			at_zero = off
		if absf(rt.distance - 300.0) < 10.0:
			at_300 = off
	if absf(at_zero) > 0.05:
		bad.append("not on at the zero (%+.3f)" % at_zero)
	if at_300 > -0.2:
		bad.append("no drop at 300 m (%+.3f)" % at_300)
	# dial the drop out at 300 m: the mils it fell, rounded to clicks
	for t2 in world.firing_range.targets:
		var rt2: FiringRange.RangeTarget = t2
		if absf(rt2.distance - 300.0) > 10.0:
			continue
		var clicks: float = roundf(-at_300 / rt2.distance * 1000.0 / w.click_of(g))
		w.elev_mil[ki] = clicks * w.click_of(g)
		var aim2: Vector3 = rt2.global_position + Vector3(0, rt2.cy, 0)
		var look2: Vector3 = (aim2 - eye).normalized()
		var from2: Vector3 = eye + look2 * 0.6 + Vector3(0, -float(g["sight"]), 0)
		var off2: float = await _fire_and_read(w, g, from2,
			w.zeroed_aim(g, ki, from2, eye + look2 * 0.6, look2), aim2)
		print("[zero] at 300 m with %+.1f mil dialled: struck %+.3f m" % [w.elev_mil[ki], off2])
		var right0: Vector3 = look2.cross(Vector3.UP).normalized()
		var lp2: Vector3 = (world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["pos"]
		# as an angle, in mils: a round moved off the board flies on past it
		var side0: float = (lp2 - from2).dot(right0) / maxf((lp2 - from2).dot(look2), 1.0) * 1000.0
		if absf(off2) > 0.06:
			bad.append("elevation did not bring it on (%+.3f)" % off2)
		# and windage: two mils right is sixty centimetres at three hundred
		w.wind_mil[ki] = 2.0
		var n0: int = world.firing_range.rounds.size()
		Firearm.fire(world, w, 0, g, from2, w.zeroed_aim(g, ki, from2, eye + look2 * 0.6, look2), 0.0)
		for f in 1200:
			await world.get_tree().physics_frame
			if world.firing_range.rounds.size() > n0 \
					and not bool((world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["live"]):
				break
		var lp3: Vector3 = (world.firing_range.rounds[world.firing_range.rounds.size() - 1] as Dictionary)["pos"]
		var right: Vector3 = look2.cross(Vector3.UP).normalized()
		var side: float = (lp3 - from2).dot(right) / maxf((lp3 - from2).dot(look2), 1.0) * 1000.0 - side0
		print("[zero] at 300 m: drift with nothing dialled %+.2f mil (the wind); 2.0 mil right moves it %+.2f mil more" % [side0, side])
		if absf(side - 2.0) > 0.15:
			bad.append("windage off (%+.3f)" % side)
		w.elev_mil[ki] = 0.0
		w.wind_mil[ki] = 0.0
		break
	print("[zero] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --ruintest
## What is drawn and what is solid after things are blown up, in a street
## fight: a bomb into a block, onto the props in a street, and a tank knocked
## out. Each should be a heap you can see and that stops a round, with nothing
## left standing whole that rounds go through. --preset=ground:foot --ruintest
var _wreck_test := false

func tick_wreck_test() -> void:
	if not _wreck_test or not is_instance_valid(world.cqb):
		return
	_wreck_test = false
	_run_wreck_test()

func _run_wreck_test() -> void:
	var ts: TownSet = world.cqb.dressing
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	var bad: Array = []
	# the nearest proper block to the middle of town
	var block := -1
	var bd := 1e9
	for id in Obstacles.ids_in(Vector2(c.x - 120, c.z - 120), Vector2(c.x + 120, c.z + 120)):
		if Obstacles.gone(id) or not Obstacles._squash.has(id):
			continue
		var h: Vector2 = Obstacles.half_of(id)
		if minf(h.x, h.y) < 6.0:
			continue
		var d: float = Vector2(Obstacles.centre_of(id).x - c.x, Obstacles.centre_of(id).z - c.z).length()
		if d < bd:
			bd = d
			block = id
	# and the props standing near it, before
	var bc: Vector3 = Obstacles.centre_of(block)
	var props_near := 0
	for id2 in ts._box_mesh.keys():
		if Obstacles.centre_of(int(id2)).distance_to(bc) < 30.0:
			props_near += 1
	var top_before: float = Obstacles.top_of(block)
	world.scenery.damage_area(Vector3(bc.x, Sim.height_at(bc.x, bc.z) + 2.0, bc.z), 30.0)
	for i in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var heap: int = Obstacles.rubble_of(block)
	var g: float = Sim.height_at(bc.x, bc.z)
	var heap_top: float = Obstacles.top_of(heap) - g if heap >= 0 else -1.0
	var h2: Vector2 = Obstacles.half_of(block)
	var low_a: Vector3 = bc + Vector3(-h2.x - 20.0, 0.0, 0.0)
	var low_b: Vector3 = bc + Vector3(h2.x + 20.0, 0.0, 0.0)
	var low_y: float = g + minf(heap_top * 0.5, 0.6)
	var stops_low: bool = Obstacles.segment(Vector3(low_a.x, low_y, low_a.z), Vector3(low_b.x, low_y, low_b.z)) < 1.0
	print("[ruin] block %.0f m tall: gone %s, heap %.1f m (drawn at %.1f), stops a round at %.1f m: %s" % [
		top_before - g, str(Obstacles.gone(block)), heap_top, (top_before - g) * Scenery.BLOCK_HEAP - 0.4,
		low_y - g, str(stops_low)])
	if not Obstacles.gone(block) or heap < 0 or not stops_low:
		bad.append("the block left no solid heap")
	# props: every one whose box came out is drawn down, and has a heap
	var standing_ghosts := 0
	var downed := 0
	# a prop whose box went and whose mesh did not is the bug
	for mi in ts.get_children():
		if mi is MeshInstance3D and String(mi.name).begins_with("Prop") and not mi.has_meta("flat") \
				and (mi as Node3D).global_position.distance_to(bc) < 30.0 - 2.0:
			if Obstacles.blocks((mi as Node3D).global_position + Vector3(0, 0.3, 0), 0.3) < 0 \
					and Obstacles.hit((mi as Node3D).global_position + Vector3(0, 0.8, 0), 0.3) < 0:
				standing_ghosts += 1
		if mi is MeshInstance3D and mi.has_meta("flat"):
			downed += 1
	print("[ruin] %d props near it before; %d drawn down after, %d still drawn standing with nothing solid there" % [
		props_near, downed, standing_ghosts])
	if standing_ghosts > 0:
		bad.append("props left standing with no collider")
	# a tank knocked out: its hull stops a round and a man
	var t: Tank = null
	for v in world.get_tree().get_nodes_in_group("vehicles"):
		if v is Tank and (v as Tank).alive:
			t = v
			break
	if t != null:
		t.apply_damage(1.0e6)
		for i2 in 10:
			await world.get_tree().physics_frame
		var tp: Vector3 = t.global_position
		var side: Vector3 = t.global_transform.basis.x
		var through: float = Obstacles.segment(tp + side * 8.0, tp - side * 8.0)
		var man: int = Obstacles.blocks(Vector3(tp.x, Sim.height_at(tp.x, tp.z), tp.z), 0.3)
		print("[ruin] %s knocked out: a round across the hull stops %s, a man in it is blocked %s" % [
			t.display_name(), str(through < 1.0), str(man >= 0)])
		if through >= 1.0 or man < 0:
			bad.append("the wreck is not solid")
	print("[ruin] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --grenadeshot
## Grenades hung in the air in front of him and shot at: a round through one
## sets it off there and then, long before its fuse; a round a metre wide of it
## does not; a stun grenade goes the same way; and a picture of somebody else's
## waits to be told. --preset=cqb:foot --grenadeshot
var _gshot_test := false

func tick_grenade_shot() -> void:
	if not _gshot_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_gshot_test = false
	_run_grenade_shot()

func _run_grenade_shot() -> void:
	var bad: Array = []
	for i in 30:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var muzzle: Vector3 = w.global_position + Vector3(0, 1.5, 0)
	# [what, how far off the line the round goes, a picture of someone else's]
	for case in [["frag", 0.0, false], ["frag", 1.0, false], ["flash", 0.05, false],
			["frag", 0.0, true]]:
		var f := Firearm.Frag.new()
		f.flash = case[0] == "flash"
		f.fuse = 6.0
		f.team = 1
		f.harmless = bool(case[2])
		world.add_child(f)
		var at: Vector3 = muzzle + fwd * 12.0 + Vector3(0, 0.5, 0)
		f.global_position = at
		# (a lambda copies a local, so the moment goes in a dictionary)
		var gone := {"at": -1}
		var fired_f: int = Engine.get_physics_frames()
		f.tree_exiting.connect(func() -> void: gone["at"] = Engine.get_physics_frames() - fired_f)
		var aim: Vector3 = (at + side * float(case[1]) - muzzle).normalized()
		Effects.bullet(world, muzzle, aim * 900.0, w, 30.0, 0, 1.0, 1.4, 0.0011)
		for k in int(Engine.physics_ticks_per_second * 0.5):
			await world.get_tree().physics_frame
		var went: bool = not is_instance_valid(f)
		print("[gshot] %-5s round %.2f m off it%s: %s" % [case[0], float(case[1]),
			" (a picture)" if case[2] else "", ("went off %.3f s after the shot, its fuse not near" % (float(gone["at"]) / Engine.physics_ticks_per_second)) if went else "still flying"])
		var should: bool = float(case[1]) < Firearm.Frag.SHOT_R and not bool(case[2])
		if should and not went:
			bad.append("%s shot through did not go off" % case[0])
		if not should and went:
			bad.append("%s %.2f m off went off%s" % [case[0], float(case[1]), " (a picture)" if case[2] else ""])
		if is_instance_valid(f):
			f.queue_free()
		for k in 10:
			await world.get_tree().physics_frame
	print("[gshot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --slowtest
## Slow motion: the key's switch takes the clock to a quarter and back, a
## ridden round slows it further, and a shared match turns it off.
## --preset=cqb:foot --slowtest
var _slow_test := false

func tick_slow_test() -> void:
	if not _slow_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_slow_test = false
	_run_slow_test()

func _settle(secs: float) -> void:
	var until: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await world.get_tree().process_frame

func _run_slow_test() -> void:
	var bad: Array = []
	await _settle(1.0)
	var sm: SlowMotion = world.slowmo
	print("[slow] start x%.3f" % Engine.time_scale)
	# a long sound already playing when it slows, and a tone that must not
	Sfx.play_at(world, "roar", world.walker.global_position, -30.0, 0.9)
	var held: AudioStreamPlayer3D = null
	for n in world.get_tree().get_nodes_in_group(Sfx.SLOWED):
		if n is AudioStreamPlayer3D:
			held = n
	Sfx.play_ui(world, "pip", -40.0)
	sm.toggle()
	await _settle(1.5)
	print("[slow] on: x%.3f, sound x%.2f" % [Engine.time_scale, Sfx.slow])
	if absf(Engine.time_scale - SlowMotion.SLOW) > 0.01:
		bad.append("on, the clock is x%.3f not x%s" % [Engine.time_scale, str(SlowMotion.SLOW)])
	if absf(Sfx.slow - SlowMotion.SOUND_MIN) > 0.01:
		bad.append("on, sound x%.2f not x%s" % [Sfx.slow, str(SlowMotion.SOUND_MIN)])
	if is_instance_valid(held):
		print("[slow] a sound already playing: pitch %.2f (was 0.90)" % held.pitch_scale)
		if absf(held.pitch_scale - 0.9 * SlowMotion.SOUND_MIN) > 0.01:
			bad.append("a sound already playing was not slowed (pitch %.2f)" % held.pitch_scale)
	for n in world.get_children():
		if n is AudioStreamPlayer and (n as AudioStreamPlayer).bus == &"Interface" \
				and absf((n as AudioStreamPlayer).pitch_scale - 1.0) > 0.001:
			bad.append("an interface sound was slowed")
	# a rifle round in flight, ridden
	var rb := RigidBody3D.new()
	rb.gravity_scale = 0.0
	world.add_child(rb)
	rb.global_position = world.walker.global_position + Vector3(0, 30, 0)
	rb.linear_velocity = Vector3(900.0, 0.0, 0.0)
	world.cam.weapon_cam = rb
	await _settle(1.5)
	var want: float = SlowMotion.RIDE_SPEED / 900.0
	print("[slow] riding a round at 900 m/s: x%.3f (want x%.3f)" % [Engine.time_scale, want])
	if absf(Engine.time_scale - want) > 0.01:
		bad.append("riding, x%.3f not x%.3f" % [Engine.time_scale, want])
	world.cam.weapon_cam = null
	rb.queue_free()
	await _settle(3.0)
	print("[slow] ride over: x%.3f" % Engine.time_scale)
	if absf(Engine.time_scale - SlowMotion.SLOW) > 0.01:
		bad.append("after the ride, x%.3f" % Engine.time_scale)
	sm.toggle()
	await _settle(1.5)
	print("[slow] off: x%.3f, sound x%.2f" % [Engine.time_scale, Sfx.slow])
	if absf(Engine.time_scale - 1.0) > 0.01:
		bad.append("off, x%.3f" % Engine.time_scale)
	if absf(Sfx.slow - 1.0) > 0.01:
		bad.append("off, sound x%.2f" % Sfx.slow)
	# His own rifle on the weapon camera, slow-motion key off: ridden as the
	# range rides one -- the bullet drawn, the clock at the range's speed.
	world.street_fight._on_cqb_deploy("foot")
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	await _settle(1.0)
	world.weapon_cam_on = true
	world.walker.pitch = 0.02
	Input.action_press(&"foot_fire")
	var rode: Node3D = null
	var until: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and rode == null:
		await world.get_tree().process_frame
		if is_instance_valid(world.cam.weapon_cam):
			rode = world.cam.weapon_cam
	Input.action_release(&"foot_fire")
	if rode == null:
		bad.append("firing the rifle with the weapon camera armed rode nothing")
	else:
		await world.get_tree().process_frame
		var rt: Tracer = rode as Tracer if rode is Tracer else null
		var drawn: bool = rt != null and rt._round != null and rt._round.visible
		print("[slow] rifle round ridden: %s, calibre %s, drawn as a bullet %s, clock x%.3f" % [
			rode.get_class() if rt == null else "Tracer", str(rt != null and not rt.cal.is_empty()),
			str(drawn), Engine.time_scale])
		if rt == null or rt.cal.is_empty():
			bad.append("the ridden round has no calibre")
		if not drawn:
			bad.append("the ridden round is not drawn as a bullet")
		if absf(Engine.time_scale - SlowMotion.BULLET) > 0.005:
			bad.append("riding a bullet the clock is x%.3f, not x%s" % [Engine.time_scale, str(SlowMotion.BULLET)])
	world.weapon_cam_on = false
	world.cam.weapon_cam = null
	await _settle(4.0)
	print("[slow] after the bullet: x%.3f" % Engine.time_scale)
	if absf(Engine.time_scale - 1.0) > 0.01:
		bad.append("after the bullet ride, x%.3f" % Engine.time_scale)
	# a shared match: refused, and switched off if it was on
	sm.toggle()
	await _settle(0.5)
	if world.net != null:
		var was: bool = world.net.active
		world.net.active = true
		await _settle(1.5)
		print("[slow] shared match: x%.3f, on %s" % [Engine.time_scale, str(sm.on)])
		if sm.on or absf(Engine.time_scale - 1.0) > 0.01:
			bad.append("a shared match left it slowed")
		sm.toggle()
		if sm.on:
			bad.append("switched on in a shared match")
		world.net.active = was
	else:
		print("[slow] (no NetLink here: shared-match check skipped)")
		sm.reset()
	print("[slow] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --resttest
## Kneeling on the sights behind a box of each height in turn: how far he came
## up or down for it, where the fore-end ended up against its top, whether he
## counts as rested, and whether the muzzle was lifted off it. --preset=cqb:foot --resttest
var _rest_test := false
var _rest_shot := ""

func tick_rest_test() -> void:
	if not _rest_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rest_test = false
	_run_rest_test()

func _run_rest_test() -> void:
	var w: Walker = world.walker
	for i in 20:
		await world.get_tree().physics_frame
	world.street_fight._on_cqb_deploy("foot")
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var foot: Vector3 = w.global_position
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	for h in [0.80, 0.98, 1.05, 1.15, 1.30, 1.45, 1.60, 1.75]:
		var c: Vector3 = foot + fwd * 0.75
		var id: int = Obstacles.add_box(Vector3(c.x, foot.y, c.z), 0.6, h, 0.25, w.yaw)
		w.stance = 1
		w.hold_ads = true
		w.pitch = 0.0
		for k in Engine.physics_ticks_per_second * 3:
			w.global_position = foot
			w.vel = Vector3.ZERO
			await world.get_tree().physics_frame
		if _rest_shot != "":
			# from his left, square on to the box, at his height
			var side := Vector3(-fwd.z, 0.0, fwd.x)
			var cam3 := Camera3D.new()
			world.add_child(cam3)
			var mid: Vector3 = foot + fwd * 0.35 + Vector3(0.0, 0.9, 0.0)
			cam3.global_position = mid - side * 2.6
			cam3.look_at(mid, Vector3.UP)
			cam3.current = true
			for k in 4:
				await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(_rest_shot)
			world.get_viewport().get_texture().get_image().save_png(
				"%s/rest_%03d.png" % [_rest_shot, int(h * 100.0)])
			cam3.queue_free()
		var eye: Vector3 = w.body.eye_pos()
		var fore: float = eye.y - 0.16 - (foot.y + h)
		var bore: float = eye.y - float(w.gun_spec().get("sight", 0.08)) - (foot.y + h)
		print("[rest] box %.2f m: came %+.2f m, eye %.2f over floor, fore-end %+.2f / bore %+.2f over its top, rested %s, muzzle lifted %s" % [
			h, w._rest_h, eye.y - foot.y, fore, bore, str(w.mounted), str(w._block > 0.5)])
		var reachable: bool = h + Walker.REST_OVER - Walker.CROUCH_EYE <= Walker.REST_UP + 0.001 \
			and h + Walker.REST_OVER - Walker.CROUCH_EYE >= -Walker.REST_DOWN
		if reachable and absf(fore - 0.01) > 0.04:
			bad.append("box %.2f: fore-end %+.2f off its top" % [h, fore])
		if reachable and not w.mounted:
			bad.append("box %.2f: not rested" % h)
		if bore < 0.0 and w._block < 0.5:
			bad.append("box %.2f: the bore is behind it and the muzzle was not lifted" % h)
		Obstacles.remove(id)
		w.hold_ads = false
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
	print("[rest] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --rigtest
## Scaffolding and the crane brought down by rockets, into pieces that lie
## flat. A rocket-sized blast at a scaffold pole; then rockets at the crane's
## mast until it falls (it should take three, not one).
## --preset=cqb:foot --rigtest
var _rig_test := false
var _rig_shot := ""

## A photograph of `at` from `eye`, into the --rigshot directory.
func _rig_photo(eye: Vector3, at: Vector3, name: String) -> void:
	if _rig_shot == "":
		return
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_transform = Transform3D(Basis(), eye).looking_at(at, Vector3.UP)
	cam.fov = 60.0
	cam.current = true
	for k in 6:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_rig_shot)
	world.get_viewport().get_texture().get_image().save_png(_rig_shot.path_join(name + ".png"))
	cam.queue_free()

func tick_rig_test() -> void:
	if not _rig_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rig_test = false
	_run_rig_test()

func _rocket_at(at: Vector3) -> void:
	Effects.explosion(world, at, 4.6, false)
	Effects.he_impact(world, at, 4.6 * 0.56)

func _run_rig_test() -> void:
	var bad: Array = []
	var t: TownSet = null
	for tt in TownSet.live:
		if is_instance_valid(tt) and not (tt as TownSet).scaffolds.is_empty() \
				and not (tt as TownSet).crane.is_empty():
			t = tt
			break
	if t == null:
		print("[rig] RESULT: SKIPPED -- no town here with both a scaffold and a crane")
		world.get_tree().quit()
		return
	var sc: Array = t.scaffolds[0]
	var sc_n: int = t.scaffolds.size()
	var pole: Vector3 = Obstacles.centre_of(t._boxes[int(sc[8])])
	var sc_eye: Vector3 = (sc[0] as Vector3) + (sc[3] as Vector3) * 16.0 + Vector3(0, 6.0, 0) \
		+ (sc[1] as Vector3) * 6.0
	await _rig_photo(sc_eye, (sc[0] as Vector3) + Vector3(0, 4.0, 0), "scaffold_before")
	_rocket_at(Vector3(pole.x, (sc[0] as Vector3).y + 3.0, pole.z))
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	print("[rig] scaffold after one rocket: %s" % ("DOWN" if t.scaffolds.size() < sc_n else "standing"))
	if t.scaffolds.size() >= sc_n:
		bad.append("a rocket at a scaffold pole left it standing")
	var mast_id: int = int((t.crane["boxes"] as Array)[0])
	var mc: Vector3 = Obstacles.centre_of(mast_id)
	var foot: float = Sim.height_at(mc.x, mc.z)
	var along: Vector3 = t.crane["along"]
	var side := Vector3(-along.z, 0.0, along.x)
	var cr_eye: Vector3 = Vector3(mc.x, foot, mc.z) - side * 45.0 + along * 10.0 + Vector3(0, 22.0, 0)
	var cr_at: Vector3 = Vector3(mc.x, foot + 8.0, mc.z) + along * 14.0
	await _rig_photo(cr_eye, cr_at + Vector3(0, 6.0, 0), "crane_before")
	var rockets := 0
	while not t.crane.is_empty() and rockets < 8:
		_rocket_at(Vector3(mc.x + 1.3, foot + 8.0, mc.z))
		rockets += 1
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
	print("[rig] crane: %s after %d rockets" % ["DOWN" if t.crane.is_empty() else "standing", rockets])
	if not t.crane.is_empty():
		bad.append("eight rockets at the mast and the crane stands")
	elif rockets < 2:
		bad.append("one rocket brought the crane down")
	if not Obstacles.gone(mast_id):
		bad.append("the mast is still in the field")
	for k in Engine.physics_ticks_per_second * 8:
		await world.get_tree().physics_frame
	await _rig_photo(cr_eye, cr_at, "crane_after")
	await _rig_photo(sc_eye, (sc[0] as Vector3) + Vector3(0, 1.0, 0), "scaffold_after")
	var pieces := 0
	var resting := 0
	var upright := 0
	var high := 0
	for c in world.get_children():
		if not (c is Effects.Debris) or (c as Effects.Debris).lie == Vector3.ZERO:
			continue
		var d: Effects.Debris = c
		pieces += 1
		if not d.at_rest():
			continue
		resting += 1
		var b: Basis = d.global_transform.basis.orthonormalized()
		var li := 0
		for i in 3:
			if d.lie[i] > d.lie[li]:
				li = i
		if d.lie[li] > 0.8 and absf(b[li].y) > 0.2:
			upright += 1
		var p: Vector3 = d.global_position
		var fl: float = maxf(Sim.height_at(p.x, p.z), Obstacles.floor_under(p.x, p.z, p.y + 0.3))
		if p.y - fl > 1.0:
			high += 1
	print("[rig] %d pieces, %d at rest, %d long ones not lying flat, %d resting in the air" % [
		pieces, resting, upright, high])
	if pieces < 30:
		bad.append("only %d pieces came off" % pieces)
	if upright > 0:
		bad.append("%d long pieces standing up" % upright)
	if resting < pieces * 0.8:
		bad.append("most pieces still moving after eight seconds")
	print("[rig] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --facadetest
## A town block knocked about by rockets: a hole in its front, a storey
## brought down, then the rest, and what is left solid matching its heap.
## --preset=cqb:foot --cqbtown=1 --facadetest (or --facadeshot=DIR, windowed)
var _facade_test := false

func tick_facade_test() -> void:
	if not _facade_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_facade_test = false
	_run_facade_test()

## How many of a building's parts are standing.
func _fc_standing(sh: BuildingShell) -> int:
	var n := 0
	for st in sh.storeys:
		for part in (st as Dictionary)["parts"]:
			if bool(part[3]):
				n += 1
	return n

func _run_facade_test() -> void:
	var bad: Array = []
	var shell: BuildingShell = null
	var w: Vector3 = world.walker.global_position
	var best := INF
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			var tall: float = Obstacles.top_of(sh.block_id) - sh.frame.origin.y
			var d: float = (h[3] as Vector3).distance_to(w)
			if tall > 13.0 and d < best:
				best = d
				shell = sh
	if shell == null:
		print("[facade] RESULT: SKIPPED -- no opened building four storeys tall")
		world.get_tree().quit()
		return
	var fr: Transform3D = shell.frame
	var hv: Vector2 = shell.half
	var all_boxes: Array = []
	var top0: float = Obstacles.top_of(shell.block_id)
	var tall0: float = top0 - fr.origin.y
	print("[facade] block %d: %.0f m tall, %.0f x %.0f" % [shell.block_id, tall0, shell.half.x * 2.0,
		shell.half.y * 2.0])
	var out_n: Vector3 = fr.basis * Vector3(0, 0, 1)
	var face_y: float = TownSet.STOREY * 2.5
	var at: Vector3 = fr * Vector3(0, face_y, shell.half.y + 0.3)
	var eye: Vector3 = fr * Vector3(0, face_y + 2.0, shell.half.y + 26.0)
	await _rig_photo(eye, at, "facade_before")
	var from: Vector3 = at + out_n * 10.0
	var into: Vector3 = fr * Vector3(0, face_y, 0)
	var before: float = Obstacles.segment(from, into)
	var standing0: int = _fc_standing(shell)
	_rocket_at(at)
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var after: float = Obstacles.segment(from, into)
	var standing1: int = _fc_standing(shell)
	print("[facade] one rocket at the front, storey 3: storeys %d, a round in stops at %.2f of the way, was %.2f; %d parts of the building standing, was %d" % [
		shell.storeys.size(), after, before, standing1, standing0])
	# built ahead of any blast in a building with stairs, by the blast in one
	# without
	if not shell.upper and not shell.interior:
		bad.append("the storeys over the ground floor were never built")
	# a round in may go through a window either way: what went is the wall
	if standing1 >= standing0 and after <= before + 0.05:
		bad.append("no hole in the front where the rocket went in")
	await _rig_photo(eye, at, "facade_hole")
	# round the second storey until it comes down: every storey over it built
	# first, as the first rocket into the top of a tower would build them
	shell.ensure_upper()
	var n0: int = shell.storeys.size()
	var rockets := 0
	var y2: float = TownSet.STOREY * 1.5
	var ring: Array = []
	for f in [[Vector3(0, 0, 1), shell.half.x, shell.half.y], [Vector3(0, 0, -1), shell.half.x, shell.half.y],
			[Vector3(1, 0, 0), shell.half.y, shell.half.x], [Vector3(-1, 0, 0), shell.half.y, shell.half.x]]:
		var nrm: Vector3 = f[0]
		var along := Vector3(nrm.z, 0, nrm.x)
		var u: float = -float(f[1]) + 2.0
		while u < float(f[1]) - 1.0:
			ring.append(nrm * (float(f[2]) + 0.3) + along * u + Vector3(0, y2, 0))
			u += 5.0
	for p in ring:
		if shell.storeys.size() < n0 or Obstacles.gone(shell.block_id):
			break
		_rocket_at(fr * (p as Vector3))
		rockets += 1
		for k in 10:
			await world.get_tree().physics_frame
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var top1: float = Obstacles.top_of(shell.block_id) if Obstacles.gone(shell.block_id) else _shell_top(shell)
	print("[facade] %d rockets round storey 2: storeys %d -> %d, roof %.1f m -> %.1f m" % [rockets, n0,
		shell.storeys.size(), tall0, top1 - fr.origin.y])
	if shell.storeys.size() >= n0:
		bad.append("storey 2 stood with its walls shot away")
	elif (tall0 - (top1 - fr.origin.y)) < TownSet.STOREY - 1.0:
		# a storey at least: what lands on the one under it may take that too
		bad.append("the roof did not come down by a storey")
	await _rig_photo(eye + out_n * 10.0, fr * Vector3(0, tall0 * 0.4, 0), "facade_storey")
	# and the ground floor, until it is all down
	var id: int = shell.block_id
	all_boxes = shell.boxes()
	var guard := 0
	while not Obstacles.gone(id) and guard < 90:
		var p2: Vector3 = ring[guard % ring.size()]
		_rocket_at(fr * Vector3(p2.x, 1.4, p2.z))
		guard += 1
		for k in 10:
			await world.get_tree().physics_frame
		# a collapse on its way down is not shot at: it is counted as the
		# rockets it took to start it
		var wait := 0
		while is_instance_valid(shell) and shell._settling and wait < 1200:
			await world.get_tree().physics_frame
			wait += 1
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
	print("[facade] %d rockets at the ground floor: block %s, heap %d" % [guard,
		"DOWN" if Obstacles.gone(id) else "standing", Obstacles.rubble_of(id)])
	if not Obstacles.gone(id):
		bad.append("ninety rockets and it still stands")
	# what is solid of the heap is under what is drawn: a round across its
	# edge at chest height goes over the low part
	var g: float = Sim.height_at(fr.origin.x, fr.origin.z)
	var edge_a: Vector3 = fr * Vector3(-hv.x - 5.0, 0, hv.y * 0.85)
	var edge_b: Vector3 = fr * Vector3(hv.x + 5.0, 0, hv.y * 0.85)
	edge_a.y = g + 1.4
	edge_b.y = g + 1.4
	var edge_hit: float = Obstacles.segment(edge_a, edge_b)
	if edge_hit < 1.0:
		var sid: int = Obstacles.seg_id
		print("[facade] stopped by box %d: rubble %s, top %.1f m over the ground, centre %s" % [sid,
			str(Obstacles.is_rubble(sid)), Obstacles.top_of(sid) - g, str(Obstacles.centre_of(sid))])
	var left := 0
	for bid in all_boxes:
		if not Obstacles.gone(int(bid)):
			left += 1
	print("[facade] a round across the edge of the heap at 1.4 m: %s; shell boxes left standing %d" % [
		"stopped" if edge_hit < 1.0 else "goes over", left])
	if edge_hit < 1.0:
		bad.append("the heap's edge stops a round over the top of the rubble")
	# nothing left lying in the air where a floor was
	var floating := 0
	var lying := 0
	for n in world.get_tree().get_nodes_in_group("wreckage"):
		if not (n is Effects.Debris) or not (n as Effects.Debris).at_rest():
			continue
		var q: Vector3 = (n as Node3D).global_position
		if (fr.affine_inverse() * q).abs().x > hv.x + 3.0 or (fr.affine_inverse() * q).abs().z > hv.y + 3.0:
			continue
		lying += 1
		var under: float = maxf(Sim.height_at(q.x, q.z), Obstacles.floor_under(q.x, q.z, q.y + 0.3))
		if q.y - under > 1.0:
			floating += 1
			if floating <= 4:
				print("[facade]   in the air: %s in the frame, %.1f over the ground, floor under %.1f, %s" % [
					str((fr.affine_inverse() * q).snapped(Vector3.ONE * 0.1)), q.y - Sim.height_at(q.x, q.z),
					Obstacles.floor_under(q.x, q.z, q.y + 0.3) - fr.origin.y,
					"rest y %.1f" % ((n as Effects.Debris).get("_floor_y") - fr.origin.y) if (n as Object).get("_floor_y") != null else ""])
	print("[facade] %d pieces lying on the site, %d of them more than a metre over what is under them" % [lying, floating])
	if floating > 0:
		bad.append("debris left in the air")
	if left > 0:
		bad.append("%d boxes of the shell left standing with nothing drawn" % left)
	await _rig_photo(eye + out_n * 6.0, fr * Vector3(0, 1.0, 0), "facade_heap")
	print("[facade] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

#region --cratertest
## Holes in the ground and what they take with them: a 105 in the street
## leaves a crater you stand in, drawn, with no road painted in it; one under
## the side of a block brings its walls down; the clutter and the trees in one
## go and do not come back; a building with no walls of its own to lose comes
## down whole. --preset=cqb:foot --cqbtown=1 --cratertest (--cratershot=DIR)
var _cr_test := false

func tick_crater_test() -> void:
	if not _cr_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_cr_test = false
	_run_crater_test()

func _run_crater_test() -> void:
	var bad: Array = []
	var ts: TownSet = world.cqb.dressing
	var c := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	# 1. a 105 in the open street near the middle
	var spot := Vector3.INF
	for k in 200:
		var p := c + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		p.y = Sim.height_at(p.x, p.z)
		if Obstacles.blocks(p + Vector3(0, 0.5, 0), 8.0) < 0 and not Craters.in_any(p.x, p.z, 10.0) \
				and Sim.roads.bridge_floor(p.x, p.z, p.y + 3.0) < p.y:
			spot = p
			break
	if spot == Vector3.INF:
		print("[crater] RESULT: SKIPPED -- no open ground in the town")
		world.get_tree().quit()
		return
	var g0: float = Sim.height_at(spot.x, spot.z)
	var d0: float = Terrain.drawn_ground(spot.x, spot.z, spot + Vector3(0, 30, 0))
	var n0: int = Craters.dug
	await _rig_photo(spot + Vector3(14, 9, 14), spot, "crater_before")
	Effects.explosion(world, spot + Vector3(0, 0.6, 0), 22.0)
	for k in 30:
		await world.get_tree().process_frame
	var g1: float = Sim.height_at(spot.x, spot.z)
	var d1: float = Terrain.drawn_ground(spot.x, spot.z, spot + Vector3(0, 30, 0))
	var patch: bool = false
	for cr in Craters.list:
		if is_instance_valid(cr[Craters.MI]) and (cr[Craters.MI] as MeshInstance3D).visible:
			patch = true
	var cut: int = int(world.terrain._mat.get_shader_parameter("crater_n"))
	print("[crater] 105 in the street: %d dug, ground %.2f -> %.2f m, drawn %.2f -> %.2f m, patch %s, terrain holes %d" % [
		Craters.dug - n0, g0, g1, d0, d1, str(patch), cut])
	if Craters.dug == n0:
		bad.append("no crater dug")
	if g0 - g1 < 0.8:
		bad.append("the ground went down only %.2f m" % (g0 - g1))
	if d0 - d1 < 0.8:
		bad.append("the drawn ground went down only %.2f m" % (d0 - d1))
	if not patch or cut < 1:
		bad.append("the crater is not drawn")
	await _rig_photo(spot + Vector3(14, 9, 14), spot, "crater_105")
	await _rig_photo(spot + Vector3(0.5, 40, 0.5), spot, "crater_105_top")
	# 2. under the side of a block
	var shell: BuildingShell = null
	for h in ts._hollowed:
		if (h as Array).size() > 6 and is_instance_valid(h[6]) \
				and Obstacles.top_of((h[6] as BuildingShell).block_id) - (h[6] as BuildingShell).frame.origin.y > 9.0:
			shell = h[6]
			break
	if shell != null:
		var fr: Transform3D = shell.frame
		var side: Vector3 = fr * Vector3(0, 0, shell.half.y + 1.0)
		side.y = Sim.height_at(side.x, side.z)
		shell.ensure_upper()
		var n_st: int = shell.storeys.size()
		var id: int = shell.block_id
		Craters.dig(side, maxf(shell.half.x * 0.9, 6.0), 3.0)
		for k in Engine.physics_ticks_per_second * 14:
			await world.get_tree().physics_frame
		var after: String = "DOWN" if Obstacles.gone(id) else "%d storeys" % (shell.storeys.size() if is_instance_valid(shell) else 0)
		print("[crater] a crater under the front of a %d storey block: %s" % [n_st, after])
		if not Obstacles.gone(id) and is_instance_valid(shell) and shell.storeys.size() >= n_st:
			bad.append("a block with the ground gone from under its front stood")
		await _rig_photo(side + fr.basis.z * 30.0 + Vector3(0, 12, 0), side + Vector3(0, 4, 0), "crater_block")
	# 3. the clutter: a prop, dug under, gone, and not set out again
	var prop: MeshInstance3D = null
	for id2 in ts._box_mesh.keys():
		var m: Variant = (ts._box_mesh[id2] as Array)[0]
		if is_instance_valid(m) and not Craters.in_any((m as Node3D).global_position.x, (m as Node3D).global_position.z, 4.0):
			prop = m
			break
	if prop != null:
		var pp: Vector3 = prop.global_position
		var ids: Array = []
		for id3 in ts._box_mesh.keys():
			if (ts._box_mesh[id3] as Array)[0] == prop:
				ids.append(id3)
		Craters.dig(Vector3(pp.x, Sim.height_at(pp.x, pp.z), pp.z), 3.0, 1.0)
		await world.get_tree().process_frame
		var boxes_left := 0
		for id4 in ids:
			if not Obstacles.gone(int(id4)):
				boxes_left += 1
		var again: bool = ts._room(pp.x, pp.z, 1.5)
		print("[crater] a prop dug under: drawn %s, boxes left %d, room for another there %s" % [
			str(is_instance_valid(prop) and not prop.is_queued_for_deletion()), boxes_left, str(again)])
		if is_instance_valid(prop) and not prop.is_queued_for_deletion():
			bad.append("the prop in a crater is still drawn")
		if boxes_left > 0:
			bad.append("the prop in a crater is still solid")
		if again:
			bad.append("a town set up again would put something in the crater")
	# 4. the trees: the nearest standing one to the town, dug under
	var tree_at := Vector3.INF
	var tree_mmi: MultiMeshInstance3D = null
	var tree_i := -1
	var bt: Vector3 = Sim.world_to_boot(c)
	var tbest := INF
	for ch in world.scenery.get_children():
		if not world.scenery._nature_xf.has(ch) or not (String(ch.name).begins_with("tree_") or String(ch.name).begins_with("pine_")):
			continue
		var xs0: Array = world.scenery._nature_xf[ch]
		for i in xs0.size():
			var o: Vector3 = (xs0[i] as Transform3D).origin
			var dd: float = Vector2(o.x - bt.x, o.z - bt.z).length()
			if dd < tbest and (xs0[i] as Transform3D).basis.get_scale().x > 0.01:
				tbest = dd
				tree_mmi = ch
				tree_i = i
				tree_at = o
	if tree_mmi != null:
		var w: Vector3 = Sim.boot_to_world(tree_at)
		Craters.dig(Vector3(w.x, Sim.height_at(w.x, w.z), w.z), 2.5, 0.8)
		var sc: float = ((world.scenery._nature_xf[tree_mmi] as Array)[tree_i] as Transform3D).basis.get_scale().x
		print("[crater] a tree %.0f m from town dug under: scale now %.3f" % [tbest, sc])
		if sc > 0.01:
			bad.append("the tree in a crater still stands")
	# 5. a building with no walls of its own: dug under its middle
	var whole := -1
	for id5 in Obstacles.ids_in(Vector2(c.x - 1500, c.z - 1500), Vector2(c.x + 1500, c.z + 1500)):
		if Obstacles._squash.has(id5) and not Obstacles._shelled.has(id5) and not Obstacles.is_rubble(id5) \
				and minf(Obstacles.half_of(id5).x, Obstacles.half_of(id5).y) > 3.0 \
				and Obstacles.centre_of(id5).y < Sim.height_at(Obstacles.centre_of(id5).x, Obstacles.centre_of(id5).z) + 1.0:
			whole = id5
			break
	if whole >= 0:
		var wc: Vector3 = Obstacles.centre_of(whole)
		Craters.dig(Vector3(wc.x, Sim.height_at(wc.x, wc.z), wc.z), maxf(Obstacles.half_of(whole).x, 4.0), 2.0)
		print("[crater] a building (%.0f x %.0f) dug under: %s, heap %d" % [Obstacles.half_of(whole).x * 2.0,
			Obstacles.half_of(whole).y * 2.0, "DOWN" if Obstacles.gone(whole) else "standing", Obstacles.rubble_of(whole)])
		if not Obstacles.gone(whole):
			bad.append("a building over a crater still stands")
	else:
		print("[crater] no building without walls of its own near the town")
	# 6. a barrage: what a gunship's forty does to the frame, a crater a round
	Sim.profiling = true
	var t_dig := 0
	var worst_dig := 0
	var frames: Array = []
	var last: int = Time.get_ticks_usec()
	for k in 100:
		var p2 := c + Vector3(randf_range(-110, 110), 0, randf_range(-110, 110))
		p2.y = Sim.height_at(p2.x, p2.z) + 0.3
		var t0: int = Time.get_ticks_usec()
		Effects.explosion(world, p2, 9.0, false, true, 2.25)
		var dt: int = Time.get_ticks_usec() - t0
		t_dig += dt
		worst_dig = maxi(worst_dig, dt)
		Sim.prof_reset()
		await world.get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		frames.append(now - last)
		if now - last > 40000:
			var parts := PackedStringArray()
			for r in Sim.prof_report().slice(0, 5):
				parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
			print("[crater]   slow frame %.1f ms (explosion %.1f ms): %s" % [(now - last) / 1000.0, dt / 1000.0, ", ".join(parts)])
		last = now
	for k in 60:
		Sim.prof_reset()
		await world.get_tree().process_frame
		var now2: int = Time.get_ticks_usec()
		if now2 - last > 40000:
			var parts2 := PackedStringArray()
			for r in Sim.prof_report().slice(0, 5):
				parts2.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
			print("[crater]   slow frame after %.1f ms: %s" % [(now2 - last) / 1000.0, ", ".join(parts2)])
		frames.append(now2 - last)
		last = now2
	frames.sort()
	print("[crater] 100 forty-mm bursts: %d craters now, explosion %.2f ms mean, %.1f ms worst; frames median %.1f ms, worst %.1f ms" % [
		Craters.list.size(), t_dig / 100000.0, worst_dig / 1000.0, frames[frames.size() >> 1] / 1000.0, frames[-1] / 1000.0])
	var t1: int = Time.get_ticks_usec()
	for k in 20000:
		Sim.height_at(c.x + randf_range(-100, 100), c.z + randf_range(-100, 100))
	print("[crater] height_at with craters about: %.2f us a call" % ((Time.get_ticks_usec() - t1) / 20000.0))
	# 7. a tactical nuke on the ground, then a strategic one well away
	for nk in [[Killstreaks.TAC_LETHAL, Vector3(260, 0, 140)], [Killstreaks.STRAT_LETHAL, Vector3(-2600, 0, -1800)]]:
		var lethal: float = nk[0]
		var np: Vector3 = c + (nk[1] as Vector3)
		if lethal < 300.0:
			# on the biggest block standing near there, so there is a town to
			# flatten under it
			var big := 0.0
			for id in Obstacles._ids_in(Vector2(np.x - 150, np.z - 150), Vector2(np.x + 150, np.z + 150)):
				if Obstacles._dead[id] != Obstacles.LIVE:
					continue
				var bb: int = id * Obstacles.STRIDE
				var area: float = Obstacles._ent[bb + 3] * Obstacles._ent[bb + 5]
				if area > big and Obstacles._ent[bb + 4] > 8.0:
					big = area
					np = Obstacles.centre_of(id)
		np.y = Sim.height_at(np.x, np.z)
		var ng0: float = np.y
		var tn: int = Time.get_ticks_usec()
		if lethal < 300.0:
			# blood on the road there first, to see where it ends up
			for k in 6:
				Effects.blood_pool(world, np + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), 1.0)
			# the way a player calls it: the killstreak, which goes off a
			# moment later
			world.cqb.streaks.add_nuke(0.05, np, lethal, false)
			for k in 20:
				await world.get_tree().process_frame
				if Craters.dug > 0 and Craters.in_any(np.x, np.z):
					break
		else:
			Effects.nuke(world, np, lethal)
		# weapons let go by men standing over it as it went off, at their hands
		for gx in range(-3, 4):
			for gz in range(-3, 4):
				var dp := np + Vector3(gx * 12.0, 0.0, gz * 12.0)
				dp.y = Sim.height_at(dp.x, dp.z) + 1.2
				Firearm.drop(world, "carbine", 30, dp)
		var nms: float = (Time.get_ticks_usec() - tn) / 1000.0
		var worst_f := 0
		var lastn: int = Time.get_ticks_usec()
		for k in 30:
			await world.get_tree().process_frame
			var nowk: int = Time.get_ticks_usec()
			worst_f = maxi(worst_f, nowk - lastn)
			lastn = nowk
		var held := 0
		for cc in Craters.list:
			if (cc[Craters.AT] as Vector3).distance_to(np) < 50.0:
				held = maxi(held, int(float(cc[Craters.R])))
		# how long before it is drawn, up to five seconds
		var t_draw: int = Time.get_ticks_msec()
		var drawn_ms := -1
		while Time.get_ticks_msec() - t_draw < 5000:
			for cc4 in Craters.list:
				if (cc4[Craters.AT] as Vector3).distance_to(np) < 50.0 and is_instance_valid(cc4[Craters.MI]) \
						and (cc4[Craters.MI] as MeshInstance3D).visible:
					drawn_ms = Time.get_ticks_msec() - t_draw
			if drawn_ms >= 0:
				break
			await world.get_tree().process_frame
		print("[crater]   drawn %s" % ("after %d ms more" % drawn_ms if drawn_ms >= 0 else "NOT within 5 s"))
		if drawn_ms < 0:
			var cur2: Craters = Craters.current
			var cam2 := world.get_viewport().get_camera_3d()
			for ci2 in Craters.list.size():
				var e2: Array = Craters.list[ci2]
				if (e2[Craters.AT] as Vector3).distance_to(np) < 50.0:
					print("[crater]   debug: #%d of %d, r %.0f lod %d mi %s vis %s cut %s (%d cut); eye %s cam %s; process %s" % [
						ci2, Craters.list.size(), float(e2[Craters.R]), int(e2[Craters.LOD]), str(is_instance_valid(e2[Craters.MI])),
						str((e2[Craters.MI] as MeshInstance3D).visible) if is_instance_valid(e2[Craters.MI]) else "-",
						str(cur2._cut.has(ci2)), cur2._cut.size(), str(cur2._last_eye.round()),
						str(cam2.global_position.round()) if cam2 != null else "none", str(cur2.is_processing())])
		var verts := 0
		var shown := false
		for cc2 in Craters.list:
			if (cc2[Craters.AT] as Vector3).distance_to(np) < 50.0 and is_instance_valid(cc2[Craters.MI]):
				verts = ((cc2[Craters.MI] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
				shown = (cc2[Craters.MI] as MeshInstance3D).visible
		if not shown:
			bad.append("nuke crater (lethal %.0f) not drawn" % lethal)
		# 8 s on, the heaps all laid: nothing left hanging over the hole, and
		# no heap laid down inside it
		for k in Engine.physics_ticks_per_second * 8:
			await world.get_tree().physics_frame
		var reach_n: float = float(held) * 1.35
		var air_boxes := 0
		for id in Obstacles._ids_in(Vector2(np.x - reach_n, np.z - reach_n), Vector2(np.x + reach_n, np.z + reach_n)):
			if Obstacles._dead[id] != Obstacles.LIVE:
				continue
			var cb: Vector3 = Obstacles.centre_of(id)
			var base: float = Obstacles._ent[id * Obstacles.STRIDE + 1]
			var gy: float = Sim.height_at(cb.x, cb.z)
			if Vector2(cb.x - np.x, cb.z - np.z).length() < reach_n and base > gy + 1.0 \
					and base < gy - Craters.dip(cb.x, cb.z) + 1.5:
				air_boxes += 1
		var air_heaps := 0
		for n in world.get_tree().get_nodes_in_group("rubble"):
			if n is Scenery.Rubble:
				var rp: Vector3 = (n as Node3D).global_position
				if Vector2(rp.x - np.x, rp.z - np.z).length() < reach_n and (rp.y > Sim.height_at(rp.x, rp.z) + 1.0
						or Craters.dip(rp.x, rp.z) < -Craters.GONE_WITH_IT):
					air_heaps += 1
		var air_flat := 0
		for t in TownSet.live:
			if is_instance_valid(t):
				for ch in (t as Node).get_children():
					if ch is MeshInstance3D and ch.has_meta("flat"):
						var fp: Vector3 = (ch as Node3D).global_position
						if Vector2(fp.x - np.x, fp.z - np.z).length() < reach_n and fp.y > Sim.height_at(fp.x, fp.z) + 1.0:
							air_flat += 1
		var air_pools := 0
		for n2 in world.get_tree().get_nodes_in_group("pools"):
			var pp: Vector3 = (n2 as Node3D).global_position
			if Vector2(pp.x - np.x, pp.z - np.z).length() < reach_n and pp.y > Sim.height_at(pp.x, pp.z) + 0.3:
				air_pools += 1
		var air_drops := 0
		var drops_n := 0
		for n3 in world.get_tree().get_nodes_in_group("pickups"):
			if n3 is Firearm.Drop and (n3 as Node3D).global_position.distance_to(np) < 60.0:
				drops_n += 1
				var dq: Vector3 = (n3 as Node3D).global_position
				if dq.y - Firearm.floor_for(dq) > 0.3:
					air_drops += 1
		# a solid heap in the bowl with no heap drawn on it: a wall you cannot see
		var unseen := 0
		var drawn_heaps: Array = world.get_tree().get_nodes_in_group("rubble")
		for id2 in Obstacles._ids_in(Vector2(np.x - reach_n, np.z - reach_n), Vector2(np.x + reach_n, np.z + reach_n)):
			if Obstacles._dead[id2] != 0 or not Obstacles.is_rubble(id2):
				continue
			var hc: Vector3 = Obstacles.centre_of(id2)
			var seen := false
			for hn in drawn_heaps:
				if is_instance_valid(hn) and hn is Node3D and Vector2((hn as Node3D).global_position.x - hc.x,
						(hn as Node3D).global_position.z - hc.z).length() < 4.0:
					seen = true
					break
			if not seen and Craters.dip(hc.x, hc.z) < -Craters.GONE_WITH_IT:
				unseen += 1
		print("[crater]   left in the air over it: %d boxes, %d heaps, %d squashed blocks, %d pools, %d of %d dropped weapons; %d solid heaps with nothing drawn" % [
			air_boxes, air_heaps, air_flat, air_pools, air_drops, drops_n, unseen])
		if unseen > 0:
			bad.append("invisible heaps in a nuke crater")
		if air_boxes + air_heaps + air_flat + air_pools + air_drops > 0:
			bad.append("things left floating over a nuke crater")
			var cur: Craters = Craters.current
			for ci in Craters.list.size():
				var cc3: Array = Craters.list[ci]
				if (cc3[Craters.AT] as Vector3).distance_to(np) < 400.0 and float(cc3[Craters.R]) > 20.0:
					print("[crater]   debug: #%d at %s r %.0f lod %d mi %s cut %s; eye %s; current %s" % [ci,
						str((cc3[Craters.AT] as Vector3).round()), float(cc3[Craters.R]), int(cc3[Craters.LOD]),
						str(is_instance_valid(cc3[Craters.MI])), str(cur._cut.has(ci)) if cur != null else "-",
						str(world.get_viewport().get_camera_3d().global_position.round()) if world.get_viewport().get_camera_3d() != null else "none",
						str(cur != null)])
		print("[crater] nuke (lethal %.0f m): crater %d m across the bowl, ground %.1f -> %.1f m; %.1f ms to dig, worst frame after %.1f ms, patch %d vertices" % [
			lethal, held, ng0, Sim.height_at(np.x, np.z), nms, worst_f / 1000.0, verts])
		if held < lethal * 0.15 or ng0 - Sim.height_at(np.x, np.z) < 8.0:
			bad.append("nuke crater too small")
		if lethal < 300.0:
			await _rig_photo(np + Vector3(90, 45, 90), np, "crater_nuke_tac")
		else:
			await _rig_photo(np + Vector3(600, 300, 600), np, "crater_nuke_strat")
	print("[crater] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --shelltest
## The gunship's guns against a town block, from above as it fires: each
## round bursts on the roof, not in the street under it; a 40 mm holes the
## roof and leaves the building standing; it takes a few 105s, not one, to
## bring a block down. --preset=cqb:foot --cqbtown=1 --shelltest
var _st_test := false

func tick_shell_test() -> void:
	if not _st_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_st_test = false
	_run_shell_test()

func _st_shells(sh: BuildingShell, gun: Dictionary, lp: Vector3) -> Vector3:
	var aim: Vector3 = sh.frame * lp
	var from: Vector3 = aim + Vector3(600.0, 900.0, 300.0)
	var s := GunShell.new()
	s.vel = (aim - from).normalized() * float(gun["muzzle"])
	s.drag = 0.0
	s.damage = float(gun["damage"])
	s.blast = float(gun["blast"])
	s.frag = float(gun["frag"])
	s.life = 10.0
	world.add_child(s)
	s.global_position = aim - s.vel.normalized() * 60.0
	Sim.last_burst = Vector3.INF
	# this round's burst, not the last of anybody's: shells go off all over
	# the map, and one a hundred kilometres away in the next frames was read
	# as this one's
	var mine := Vector3.INF
	while is_instance_valid(s):
		await world.get_tree().physics_frame
		if Sim.last_burst != Vector3.INF and Sim.last_burst.distance_to(aim) < 400.0:
			mine = Sim.last_burst
	if Sim.last_burst != Vector3.INF and Sim.last_burst.distance_to(aim) < 400.0:
		mine = Sim.last_burst
	for k in 10:
		await world.get_tree().physics_frame
	return mine

func _st_roof(sh: BuildingShell) -> Array:
	var n := 0
	var up := 0
	for s in sh.storeys:
		for p in (s as Dictionary)["parts"]:
			if String(p[4]) == "roof":
				n += 1
				if bool(p[3]):
					up += 1
	return [up, n]

func _run_shell_test() -> void:
	var bad: Array = []
	var guns: Dictionary = {}
	for g in (JetSpec.get_spec("ac130")["guns"] as Array):
		guns[String(g["id"])] = g
	var tall: Array = []
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			if Obstacles.top_of(sh.block_id) - sh.frame.origin.y > 13.0:
				tall.append(sh)
	if tall.size() < 2:
		print("[shell] RESULT: SKIPPED -- not two opened buildings four storeys tall")
		world.get_tree().quit()
		return
	# the 40 mm, ten rounds onto one roof
	var a: BuildingShell = tall[0]
	var roof_y: float = Obstacles.top_of(a.block_id) - a.frame.origin.y
	var first: Vector3 = await _st_shells(a, guns["g40"], Vector3(1.0, roof_y, -1.0))
	var burst_y: float = (a.frame.affine_inverse() * first).y if first != Vector3.INF else -999.0
	print("[shell] 40 mm onto a roof %.1f m up: burst at %.1f m (building frame)" % [roof_y, burst_y])
	if absf(burst_y - roof_y) > 1.5:
		bad.append("a 40 mm round burst %.1f m from the roof it hit" % (burst_y - roof_y))
	for i in 9:
		await _st_shells(a, guns["g40"], Vector3(randf_range(-0.5, 0.5) * a.half.x, roof_y,
			randf_range(-0.5, 0.5) * a.half.y))
	var rf: Array = _st_roof(a)
	print("[shell] ten 40 mm rounds: block %s, roof tiles %d of %d left, storeys %d" % [
		"DOWN" if Obstacles.gone(a.block_id) else "standing", rf[0], rf[1], a.storeys.size()])
	if Obstacles.gone(a.block_id):
		bad.append("ten 40 mm rounds on the roof brought the whole block down")
	if rf[1] > 0 and int(rf[0]) >= int(rf[1]):
		bad.append("ten 40 mm rounds left the roof whole")
	# the 105, until the block is down
	var b: BuildingShell = tall[1]
	var id: int = b.block_id
	var hits := 0
	while not Obstacles.gone(id) and hits < 30 and is_instance_valid(b):
		# at the foot of the wall that faces the gunship
		var top: float = 1.5
		var toward: Vector3 = b.frame.basis.inverse() * Vector3(600.0, 0.0, 300.0)
		var face: Vector3 = Vector3(signf(toward.x) * (b.half.x + 0.3), top, randf_range(-0.7, 0.7) * b.half.y) \
			if absf(toward.x) / b.half.y > absf(toward.z) / b.half.x \
			else Vector3(randf_range(-0.7, 0.7) * b.half.x, top, signf(toward.z) * (b.half.y + 0.3))
		var bp: Vector3 = await _st_shells(b, guns["g105"], face)
		var gone_n := 0
		for st in b.storeys:
			for p in (st as Dictionary)["parts"]:
				if not bool(p[3]):
					gone_n += 1
		print("[shell]   105 #%d aimed at %s, burst at %s m; parts gone %d" % [hits + 1, str(face.round()),
			str((b.frame.affine_inverse() * bp).round()) if bp != Vector3.INF else "nowhere", gone_n])
		hits += 1
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
		while is_instance_valid(b) and b._settling:
			await world.get_tree().physics_frame
		if hits <= 6 or hits % 5 == 0:
			print("[shell] %d 105: block %s, storeys %d" % [hits, "DOWN" if Obstacles.gone(id) else "standing",
				b.storeys.size() if is_instance_valid(b) else 0])
	print("[shell] 105s to bring a %.0f m block down: %s" % [Obstacles.top_of(id) - b.frame.origin.y if is_instance_valid(b) else 0.0,
		str(hits) if Obstacles.gone(id) else "more than %d" % hits])
	if Obstacles.gone(id) and hits <= 1:
		bad.append("one 105 brought the whole block down")
	print("[shell] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region --collapseprof
## What a building coming down costs the frame: a tall block shot round its
## second storey and then its ground floor until it is down, every frame timed
## and the slowest named by `Sim.prof_*`. A man stands inside storey 2 and one
## inside the ground floor: each should die as what is over him lands.
## --preset=cqb:foot --cqbtown=1 --collapseprof
var _cp_test := false
var _cp_on := false
var _cp_last := 0
var _cp_frames: Array = []
var _cp_shots: Array = []
var _cp_dead: Dictionary = {}

func tick_collapse_prof() -> void:
	if _cp_on:
		var now: int = Time.get_ticks_usec()
		var tags: Array = Sim.prof_report().slice(0, 8)
		_cp_frames.append([now - _cp_last, tags])
		_cp_last = now
		Sim.prof_reset()
	if not _cp_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_cp_test = false
	_run_collapse_prof()

func _cp_rocket(at: Vector3) -> void:
	var t0: int = Time.get_ticks_usec()
	_rocket_at(at)
	_cp_shots.append(Time.get_ticks_usec() - t0)

func _cp_man(sh: BuildingShell, lp: Vector3) -> Soldier:
	world.cqb._spawn(1, 20 + _cp_dead.size() + _cp_shots.size())
	for s in [world.cqb.soldiers[-1]]:
		if is_instance_valid(s):
			var m: Soldier = s
			m.set_meta("cp", true)
			m.died.connect(func(_w, _k, _h) -> void: _cp_dead[m.get_instance_id()] = true)
			m.global_position = sh.frame * lp
			m.set_process(false)
			m.set_physics_process(false)
			return m
	return null

func _run_collapse_prof() -> void:
	var bad: Array = []
	var shell: BuildingShell = null
	var w: Vector3 = world.walker.global_position
	var best := INF
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			var tall: float = Obstacles.top_of(sh.block_id) - sh.frame.origin.y
			var d: float = (h[3] as Vector3).distance_to(w)
			if tall > 13.0 and d < best:
				best = d
				shell = sh
	if shell == null:
		print("[cprof] RESULT: SKIPPED -- no opened building four storeys tall")
		world.get_tree().quit()
		return
	var fr: Transform3D = shell.frame
	print("[cprof] block %d: %.0f m tall, %d storeys over the ground floor once built" % [shell.block_id,
		Obstacles.top_of(shell.block_id) - fr.origin.y, roundi((Obstacles.top_of(shell.block_id) - Obstacles.centre_of(shell.block_id).y) / TownSet.STOREY)])
	Sim.profiling = true
	Sim.prof_reset()
	for k in 30:
		await world.get_tree().process_frame
	_cp_on = true
	_cp_last = Time.get_ticks_usec()
	var y2: float = TownSet.STOREY * 1.5
	var ring: Array = []
	for f in [[Vector3(0, 0, 1), shell.half.x, shell.half.y], [Vector3(0, 0, -1), shell.half.x, shell.half.y],
			[Vector3(1, 0, 0), shell.half.y, shell.half.x], [Vector3(-1, 0, 0), shell.half.y, shell.half.x]]:
		var nrm: Vector3 = f[0]
		var along := Vector3(nrm.z, 0, nrm.x)
		var u: float = -float(f[1]) + 2.0
		while u < float(f[1]) - 1.0:
			ring.append(nrm * (float(f[2]) + 0.3) + along * u + Vector3(0, y2, 0))
			u += 5.0
	# the first rocket builds the storeys; then the men go in
	_cp_rocket(fr * (ring[0] as Vector3))
	for k in 10:
		await world.get_tree().physics_frame
	var low_man: Soldier = _cp_man(shell, Vector3(-1.0, 0.05, -0.5))
	var low_id: int = low_man.get_instance_id() if low_man != null else 0
	var n0: int = shell.storeys.size()
	for p in ring:
		if shell.storeys.size() < n0 or Obstacles.gone(shell.block_id):
			break
		_cp_rocket(fr * (p as Vector3))
		for k in 10:
			await world.get_tree().physics_frame
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	print("[cprof] a storey down (%d -> %d storeys); the man on the ground floor %s" % [n0,
		shell.storeys.size(), "none placed" if low_id == 0 else ("DEAD" if _cp_dead.has(low_id) else "alive")])
	if low_id == 0:
		bad.append("nobody to stand in it")
	elif not _cp_dead.has(low_id):
		bad.append("the man on the ground floor lived when it came down")
	# and one on what is the ground floor now, for the last of it
	var last_man: Soldier = _cp_man(shell, Vector3(1.0, shell._floor_y(0) + 0.05, 0.5)) \
		if not Obstacles.gone(shell.block_id) else null
	var last_id: int = last_man.get_instance_id() if last_man != null else 0
	var id: int = shell.block_id
	var guard := 0
	while not Obstacles.gone(id) and guard < 90:
		var p2: Vector3 = ring[guard % ring.size()]
		_cp_rocket(fr * Vector3(p2.x, 1.4, p2.z))
		guard += 1
		for k in 10:
			await world.get_tree().physics_frame
		var wait := 0
		while is_instance_valid(shell) and shell._settling and wait < 1200:
			await world.get_tree().physics_frame
			wait += 1
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
	_cp_on = false
	print("[cprof] block %s after %d rockets at the ground floor; the man in it %s; %d pieces about" % [
		"DOWN" if Obstacles.gone(id) else "standing", guard,
		"none placed" if last_id == 0 else ("DEAD" if _cp_dead.has(last_id) else "alive"),
		world.get_tree().get_node_count_in_group("wreckage")])
	if last_id != 0 and not _cp_dead.has(last_id):
		bad.append("the man on the last ground floor lived")
	var times: Array = []
	for f in _cp_frames:
		times.append(int(f[0]))
	times.sort()
	var shots: Array = _cp_shots.duplicate()
	shots.sort()
	print("[cprof] %d frames, median %.1f ms, 99th %.1f ms, worst %.1f ms; %d rockets, median %.1f ms, worst %.1f ms each" % [
		times.size(), times[times.size() >> 1] / 1000.0, times[int(times.size() * 0.99)] / 1000.0,
		times[-1] / 1000.0, shots.size(), shots[shots.size() >> 1] / 1000.0, shots[-1] / 1000.0])
	var idx: Array = range(_cp_frames.size())
	idx.sort_custom(func(a, b): return int(_cp_frames[a][0]) > int(_cp_frames[b][0]))
	for k in idx.slice(0, 10):
		var parts := PackedStringArray()
		for r in _cp_frames[k][1]:
			parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
		print("[cprof]   %.1f ms: %s" % [int(_cp_frames[k][0]) / 1000.0, ", ".join(parts)])
	print("[cprof] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

func _shell_top(sh: BuildingShell) -> float:
	var top := -INF
	for s in sh.storeys:
		for p in (s as Dictionary)["parts"]:
			if bool(p[3]):
				top = maxf(top, (sh.frame * (p[1] as Vector3)).y + (p[0] as Vector3).y * 0.5)
	return top
#endregion

#region --holetest
## Rounds into a wall and into the ground: a hole where each one landed, lying
## on the surface, and nothing drawn that swells and glows like a burst.
## --preset=cqb:foot --holetest (or --holeshot=DIR, windowed)
var _hole_test := false

func tick_hole_test() -> void:
	if not _hole_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_hole_test = false
	_run_hole_test()

func _run_hole_test() -> void:
	var bad: Array = []
	var w: Walker = world.walker
	var at: Vector3 = w.global_position
	# the nearest wall a man could stand and shoot at
	var wall := -1
	var best := INF
	for id in Obstacles.ids_in(Vector2(at.x - 80, at.z - 80), Vector2(at.x + 80, at.z + 80)):
		if Obstacles.gone(id) or Obstacles.top_of(id) - Obstacles.centre_of(id).y < 3.0:
			continue
		var h: Vector2 = Obstacles.half_of(id)
		if minf(h.x, h.y) < 4.0:
			continue
		var c: Vector3 = Obstacles.centre_of(id)
		var d: float = Vector2(c.x - at.x, c.z - at.z).length()
		if d < best:
			best = d
			wall = id
	if wall < 0:
		print("[holes] RESULT: SKIPPED -- no wall near")
		world.get_tree().quit()
		return
	var c2: Vector3 = Obstacles.centre_of(wall)
	var eye0 := Vector3(at.x, at.y + 1.6, at.z)
	var tgt0 := Vector3(c2.x, at.y + 1.6, c2.z)
	var t0: float = Obstacles.segment(eye0, tgt0)
	var face: Vector3 = eye0.lerp(tgt0, t0)
	var n: Vector3 = Obstacles.normal_at(Obstacles.seg_id, face)
	var g: float = Sim.height_at(face.x, face.z)
	var aim_at := Vector3(face.x, g + 1.6, face.z)
	var from: Vector3 = aim_at + n * 12.0
	var booms_before: int = _count_booms(aim_at)
	var g_kit: Dictionary = Firearm.spec("carbine")
	for i in 10:
		var tgt: Vector3 = aim_at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), 0)
		Firearm.fire(world, null, 1 - w.side, g_kit, from, (tgt - from).normalized(), 0.0)
		await world.get_tree().physics_frame
	# and into the ground in front of it
	for i in 5:
		var tgt2: Vector3 = from - n * 4.0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		tgt2.y = Sim.height_at(tgt2.x, tgt2.z)
		Firearm.fire(world, null, 1 - w.side, g_kit, from + Vector3(0, 1.5, 0),
			(tgt2 - from - Vector3(0, 1.5, 0)).normalized(), 0.0)
		await world.get_tree().physics_frame
	var booms_mid: int = _count_booms(aim_at)
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	var holes: Array = world.get_tree().get_nodes_in_group("bullet_hole")
	var on_wall := 0
	var on_ground := 0
	for hn in holes:
		var d: Decal = hn
		var p: Vector3 = d.global_position
		if absf(p.y - Sim.height_at(p.x, p.z)) < 0.1:
			on_ground += 1
		elif absf((p - face).dot(n)) < 0.1:
			on_wall += 1
	print("[holes] %d holes: %d on the wall, %d on the ground; bursts drawn while firing %d" % [
		holes.size(), on_wall, on_ground, booms_mid - booms_before])
	if on_wall < 8:
		bad.append("only %d holes on the wall from 10 rounds" % on_wall)
	if on_ground < 4:
		bad.append("only %d holes in the ground from 5 rounds" % on_ground)
	if booms_mid - booms_before > 0:
		bad.append("rounds landing drew %d bursts" % (booms_mid - booms_before))
	await _rig_photo(aim_at + n * 3.0 + Vector3(0, 0.4, 0), aim_at, "holes_wall")
	await _rig_photo(from - n * 2.0 + Vector3(0, 1.6, 0), from - n * 4.0, "holes_ground")
	print("[holes] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Bursts drawn within a few metres of `near` (the AI squads fight on through
## the test, and their grenades are not the rounds being looked at).
func _count_booms(near: Vector3) -> int:
	var k := 0
	for c in world.get_children():
		if c is Effects.Boom and (c as Node3D).global_position.distance_to(near) < 5.0:
			k += 1
	return k
#endregion

#region --mortartest
## The mortar worked as it is meant to be: set up on the ground, laid on a
## block a few hundred metres off, and rounds put onto it until it comes down.
## --preset=cqb:foot --mortartest
var _mortar_test := false

func tick_mortar_test() -> void:
	if not _mortar_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_mortar_test = false
	_run_mortar_test()

func _run_mortar_test() -> void:
	var w: Walker = world.walker
	var bad: Array = []
	# a block a fair way from him, big enough to want several rounds
	var at: Vector3 = w.global_position
	var block := -1
	for id in Obstacles.ids_in(Vector2(at.x - 400, at.z - 400), Vector2(at.x + 400, at.z + 400)):
		if Obstacles.gone(id) or not Obstacles._squash.has(id):
			continue
		var h: Vector2 = Obstacles.half_of(id)
		var c: Vector3 = Obstacles.centre_of(id)
		var flat: float = Vector2(c.x - at.x, c.z - at.z).length()
		if minf(h.x, h.y) >= 6.0 and flat > 120.0 and flat < 380.0:
			block = id
			break
	if block < 0:
		print("[mortar] RESULT: FAILED -- no block in range to shell")
		world.get_tree().quit()
		return
	var tube := MortarTube.new()
	tube.spec = Firearm.spec("mortar")
	world.add_child(tube)
	tube.global_position = at
	while not tube.work(0.1):
		pass
	var bc: Vector3 = Obstacles.centre_of(block)
	var why: String = tube.cannot_reach(bc)
	if why != "":
		bad.append("could not lay on a block in range: " + why)
	tube.lay_on(bc)
	print("[mortar] block %d, %.0f m off, takes %.1f hits" % [block,
		Vector2(bc.x - at.x, bc.z - at.z).length(), Obstacles.toughness(block)])
	# too close is refused
	if tube.cannot_reach(at + Vector3(20, 0, 0)) == "":
		bad.append("a mission twenty metres off was accepted")
	var fired := 0
	for i in 12:
		var mr: MortarRound = tube.fire(w, world.cqb)
		# dead on, so the count says what the wear does, not the spread
		mr.to = MortarRound.lands_at(bc.x, bc.z)
		mr.flight = 1.0
		world.add_child(mr)
		fired += 1
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
		if Obstacles.gone(block):
			break
		print("[mortar] round %d: block worn %.0f%%" % [fired, Obstacles.wear_of(block) * 100.0])
	var down: bool = Obstacles.gone(block)
	print("[mortar] %d rounds: block %s, heap %d" % [fired, "DOWN" if down else "standing",
		Obstacles.rubble_of(block)])
	if not down:
		bad.append("twelve rounds on it and the block still stands")
	elif fired < 2:
		bad.append("one 60 mm round flattened a whole block")
	tube.queue_free()
	print("[mortar] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion


#region --stalltest=
## Call a strike onto a spot down the street and time every frame after it:
## the worst frames, and what the profiler saw in them. Windowed, because a
## stall from lights or shaders is the renderer's. --preset=cqb:foot
## --stalltest=wp|tacnuke|stratnuke|carpet|strike
var _stall_id := ""
var _stall_t := -1.0
var _stall_last := 0
var _stall_frames: Array = []        # [usec, time since the call]
var _stall_tags: Array = []

func tick_stall_test() -> void:
	if _stall_id == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	var now: int = Time.get_ticks_usec()
	if _stall_t < 0.0:
		_stall_t = 0.0
		var w: Walker = world.walker
		var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
		var far: float = 450.0 if _stall_id.ends_with("nuke") else 120.0
		var spot: Vector3 = w.global_position + fwd * far
		var ks = world.cqb.streaks
		ks.bank[_stall_id] = 1
		if _stall_id == "wp":
			# a full-length strip, as the streak lays it at its longest
			ks.wp_from = spot - fwd.cross(Vector3.UP) * 50.0
			ks.picked("wp", spot + fwd.cross(Vector3.UP) * 50.0)
		else:
			ks.picked(_stall_id, spot)
		Sim.profiling = true
		Sim.prof_reset()
		_stall_last = now
		print("[stall] %s called %d m out" % [_stall_id, int(far)])
		return
	var dt: int = now - _stall_last
	_stall_last = now
	_stall_t += float(dt) / 1e6
	_stall_frames.append([dt, _stall_t])
	_stall_tags.append(Sim.prof_report().slice(0, 3))
	Sim.prof_reset()
	var span: float = 45.0 if _stall_id.ends_with("nuke") else 30.0
	if _stall_t < span:
		return
	var idx: Array = range(_stall_frames.size())
	idx.sort_custom(func(a, b): return int(_stall_frames[a][0]) > int(_stall_frames[b][0]))
	var times: Array = []
	for f in _stall_frames:
		times.append(int(f[0]))
	times.sort()
	print("[stall] %d frames, median %.1f ms, 99th %.1f ms" % [times.size(),
		times[times.size() >> 1] / 1000.0, times[int(times.size() * 0.99)] / 1000.0])
	for k in idx.slice(0, 6):
		var parts := PackedStringArray()
		for r in _stall_tags[k]:
			parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
		print("[stall]   %.0f ms at %.1f s: %s" % [int(_stall_frames[k][0]) / 1000.0,
			float(_stall_frames[k][1]), ", ".join(parts)])
	_stall_id = ""
	world.get_tree().quit()
#endregion


#region --gunshots=
## Photographs of the gunner's screen the moment the AC-130 is called and on:
## --preset=cqb:foot --gunshots=DIR (windowed).
var _gunshot_dir := ""
## counts up to the call from six seconds out, so the fight is settled first
var _gunshot_t := -7.0
var _gunshot_i := 0
var _gunshot_us := 0
const GUNSHOT_AT := [0.0, 0.05, 0.15, 0.3, 0.6, 1.0, 2.0, 4.0, 8.0]

func tick_gun_shots() -> void:
	if _gunshot_dir == "" or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	if _gunshot_t < -1.0:
		_gunshot_t += world.get_process_delta_time()
		return
	if _gunshot_t < 0.0:
		_gunshot_t = 0.0
		DirAccess.make_dir_recursive_absolute(_gunshot_dir)
		world.cqb.streaks.bank["gunship"] = 1
		# at the end of the frame, after every _process -- the worst of the
		# orders a key press can land in
		world.cqb.streaks.call_in.call_deferred("gunship")
		Sim.profiling = true
		Sim.prof_reset()
		_gunshot_us = Time.get_ticks_usec()
		# what each of the first frames actually drew from
		var nframes := [0]
		var cb := func() -> void:
			nframes[0] += 1
			if nframes[0] > 6:
				return
			var pc: Camera3D = world.pod._cam
			var p: Vector3 = pc.global_position
			print("[gunshots] drawn frame %d: pod cam %s, %.0f m over the ground, its up %.2f, looking %s; ship drawn at %s" % [
				nframes[0], str(p.round()), p.y - Sim.height_at(p.x, p.z), pc.global_basis.y.y,
				str((-pc.global_basis.z).snapped(Vector3.ONE * 0.01)),
				str(world.called_gunship.get_global_transform_interpolated().origin.round()) if is_instance_valid(world.called_gunship) else "-"])
		RenderingServer.frame_post_draw.connect(cb)
		print("[gunshots] called (deferred)")
		return
	_gunshot_t += world.get_process_delta_time()
	var now: int = Time.get_ticks_usec()
	var parts := PackedStringArray()
	for r in Sim.prof_report().slice(0, 3):
		parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
	Sim.prof_reset()
	if now - _gunshot_us > 30000:
		print("[gunshots]   %.0f ms frame at %.2f s: %s" % [(now - _gunshot_us) / 1000.0, _gunshot_t, ", ".join(parts)])
	_gunshot_us = now
	if _gunshot_i >= GUNSHOT_AT.size():
		_gunshot_dir = ""
		world.get_tree().quit()
		return
	if _gunshot_t < float(GUNSHOT_AT[_gunshot_i]):
		return
	var img: Image = world.get_viewport().get_texture().get_image()
	var path := "%s/gun_%02d_%.2fs.png" % [_gunshot_dir, _gunshot_i, _gunshot_t]
	img.save_png(path)
	var pod: SensorPod = world.pod
	print("[gunshots] %.2f s: pod active=%s full=%s mode=%d zoom=%d cam at %s looking at %s, ship at %s" % [
		_gunshot_t, str(pod.active), str(pod.fullscreen), pod.mode, pod.zoom_step,
		str(pod._cam.global_position.round()), str(pod.aim_point().round()),
		str(world.called_gunship.global_position.round()) if is_instance_valid(world.called_gunship) else "none"])
	_gunshot_i += 1
#endregion


#region --ladderfall
## Shell the buildings that have scaffolding and ladders on them, and see what
## is left standing against nothing: --preset=cqb:foot --ladderfall
var _ladder_fall := false

func tick_ladder_fall() -> void:
	if not _ladder_fall or not is_instance_valid(world.cqb):
		return
	_ladder_fall = false
	_run_ladder_fall()

func _run_ladder_fall() -> void:
	var ts: TownSet = world.cqb.dressing
	if not is_instance_valid(ts):
		print("[ladderfall] RESULT: FAILED -- no town set")
		world.get_tree().quit()
		return
	var sc_before: int = ts.scaffolds.size()
	var ld_before: int = ts.ladders.size()
	# every building with something on it, from the scaffolds and the ladders
	var targets: Array = []
	for sc in ts.scaffolds:
		targets.append(Obstacles.centre_of(int(sc[5])))
	for l in ts.ladders:
		if not Obstacles.gone(int(l[2])) and Obstacles.top_of(int(l[2])) - (l[0] as Vector3).y > 6.0:
			targets.append(Obstacles.centre_of(int(l[2])))
	var climbable_before := 0
	for l2 in ts.ladders:
		if not TownSet.ladder_at((l2[0] as Vector3) + (l2[1] as Vector3) * 0.5 + Vector3(0, 0.5, 0)).is_empty():
			climbable_before += 1
	for c in targets:
		world.scenery.damage_area(c, 14.0)
	for i in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var standing_meshes := 0
	for l3 in ts.ladders:
		if l3.size() > 4 and is_instance_valid(l3[4]) and not (l3[4] as Node).has_meta("flat"):
			standing_meshes += 1
	var climbable_after := 0
	for l4 in ts.ladders:
		if not TownSet.ladder_at((l4[0] as Vector3) + (l4[1] as Vector3) * 0.5 + Vector3(0, 0.5, 0)).is_empty():
			climbable_after += 1
	print("[ladderfall] %d buildings shelled: scaffolds %d -> %d, ladders %d -> %d (climbable %d -> %d, %d upright meshes left)" % [
		targets.size(), sc_before, ts.scaffolds.size(), ld_before, ts.ladders.size(),
		climbable_before, climbable_after, standing_meshes])
	var bad := ts.scaffolds.size() > 0 and sc_before > 0
	for l5 in ts.ladders:
		if Obstacles.gone(int(l5[2])):
			bad = true
	print("[ladderfall] RESULT: %s" % ("FAILED -- dressing left against nothing" if bad else "ok"))
	world.get_tree().quit()
#endregion


#region --balltest
## The flight model itself: what the air takes, what the turn does, and
## whether the solver puts a round on its mark.
var _ball_test := false

func tick_ball() -> void:
	if _ball_test and world.running:
		_ball_test = false
		_run_ball_test()

## The flight model on its own, away from any weapon: speed kept against
## range, the solver against marks out to six hundred metres, the turn of the
## planet over an artillery shot, gravity with height, and the plain-gravity
## stretch at the muzzle.
func _run_ball_test() -> void:
	var bad: Array = []
	var o: Vector3 = Vector3(0.0, Sim.height_at(0.0, 0.0) + 2.0, 0.0)
	# speed kept: a carbine round and a sniper's, flown flat at 120 Hz
	for pair in [["carbine", 880.0, 0.0011], ["sniper", 870.0, 0.0005]]:
		var p: Vector3 = o
		var v := Vector3(0, 0, -float(pair[1]))
		var flown := 0.0
		var at300 := 0.0
		var at600 := 0.0
		while flown < 600.0:
			v = Ballistics.step(p, v, float(pair[2]), 1.0 / 120.0, flown)
			p += v / 120.0
			flown += v.length() / 120.0
			if at300 == 0.0 and flown >= 300.0:
				at300 = v.length()
		at600 = v.length()
		print("[ball] %-8s %.0f m/s at the muzzle, %.0f at 300 m (%.0f%%), %.0f at 600 m" % [
			pair[0], float(pair[1]), at300, at300 / float(pair[1]) * 100.0, at600])
	# the solver: lay on marks and fly the answer at 120 Hz, as a round flies
	for case in [[100.0, 880.0, 0.0011], [300.0, 880.0, 0.0011], [600.0, 870.0, 0.0005],
			[150.0, 76.0, 0.0006], [300.0, 76.0, 0.0006]]:
		var rng: float = case[0]
		var spd: float = case[1]
		var kk: float = case[2]
		var mark := Vector3(rng * 0.6, o.y - 3.0, -rng * 0.8)
		var guess: Vector3 = Firearm.lob(o, mark, spd, 9.81)
		var sol: Dictionary = Ballistics.solve(o, mark, spd, kk, guess)
		if sol.is_empty():
			bad.append("no solution at %.0f m for %.0f m/s" % [rng, spd])
			continue
		var p2: Vector3 = o
		var v2: Vector3 = (sol["dir"] as Vector3) * spd
		var flown2 := 0.0
		var best := INF
		for t in 120 * 30:
			v2 = Ballistics.step(p2, v2, kk, 1.0 / 120.0, flown2)
			var p3: Vector3 = p2 + v2 / 120.0
			flown2 += v2.length() / 120.0
			best = minf(best, Geometry3D.get_closest_point_to_segment(mark, p2, p3).distance_to(mark))
			p2 = p3
			if p2.y < mark.y - 50.0:
				break
		var vac: float = asin(clampf(guess.y, -1.0, 1.0))
		var real: float = asin(clampf((sol["dir"] as Vector3).y, -1.0, 1.0))
		print("[ball] %4.0f m at %3.0f m/s: laid %.3f deg (vacuum %.3f), passes %.2f m from the mark" % [
			rng, spd, rad_to_deg(real), rad_to_deg(vac), best])
		# a 40 mm round bursts over three metres; a rifle round has to be on it
		if best > (0.6 if spd < 200.0 else 0.2):
			bad.append("the solution at %.0f m for %.0f m/s misses by %.2f m" % [rng, spd, best])
	# the planet's turn over a long artillery arc
	var mk2 := Vector3(0.0, o.y, -18000.0)
	var v0 := Vector3(0.0, sin(deg_to_rad(40.0)), -cos(deg_to_rad(40.0))) * 560.0
	var spun: Array = Ballistics.fly(o, v0, 0.00001, mk2, 200.0)
	print("[ball] the planet's turn: %s rad/s, %.1f%% of it about the local vertical" % [
		str(Ballistics.spin().length()), Ballistics.spin().normalized().y * 100.0])
	if not spun.is_empty():
		var at: Vector3 = spun[0]
		print("[ball] a 40 degree shell at 560 m/s, crossing 18 km down range after %.1f s, is %.0f m to one side and %.0f m off the height" % [
			float(spun[1]), at.x - o.x, at.y - o.y])
	# gravity with height
	var g0: float = Ballistics.accel(Vector3(0, 0, 0), Vector3.ZERO, 0.0, Vector3.ZERO).length()
	var g10k: float = Ballistics.accel(Vector3(0, 10000, 0), Vector3.ZERO, 0.0, Vector3.ZERO).length()
	print("[ball] gravity at the surface %.3f, ten kilometres up %.3f" % [g0, g10k])
	if absf(g0 - 9.81) > 0.01 or g10k >= g0:
		bad.append("gravity is not 9.81 at the surface and less above it")
	# the muzzle stretch is plain gravity
	var vn: Vector3 = Ballistics.step(o, Vector3(0, 0, -880), 0.0011, 1.0 / 120.0, 10.0)
	if absf(vn.z + 880.0) > 1e-3 or absf(vn.y + 9.81 / 120.0) > 1e-4:
		bad.append("the first thirty metres are not plain gravity")
	for b in bad:
		print("[ball] %s" % b)
	print("[ball] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --boundstest
## The edges of a street fight, and the country hidden beyond them.
var _bounds_test := false

func tick_bounds() -> void:
	if _bounds_test and world.running and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		_bounds_test = false
		_run_bounds_test()

# ---------------------------------------------------------------- shell
## What a street fight hides of the country, what it does to a man who walks
## out of it, and that the country comes back for the next mission.
func _run_bounds_test() -> void:
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd):
			(sd as Node).set_process(false)
	for i in 30:
		await world.get_tree().physics_frame
	var bad: Array = []
	var hidden: int = world.street_fight._hidden_far.size()
	var insts := 0
	for gi in world.street_fight._hidden_far:
		if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			insts += (gi as MultiMeshInstance3D).multimesh.instance_count
	var shown := 0
	for n in world.scenery.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).visible:
			shown += 1
	print("[bounds] street fight: %d scenery batches hidden (%d instances), %d still drawn" % [
		hidden, insts, shown])
	if hidden == 0:
		bad.append("nothing beyond the fight was hidden")
	# out, and back in before the time is up
	var home: Vector3 = world.walker.global_position
	var out := Vector3(world._bounds_c.x + StreetFight.BOUNDS_CQB + 60.0, 0.0, world._bounds_c.z)
	out.y = Sim.height_at(out.x, out.z)
	world.walker.global_position = out
	for i in 120 * 3:
		await world.get_tree().physics_frame
	var warned: float = world.hud.oob_left
	world.walker.global_position = home
	for i in 30:
		await world.get_tree().physics_frame
	var cleared: bool = world.hud.oob_left < 0.0
	print("[bounds] three seconds out: %.1f s left on the warning; back in, warning gone %s" % [
		warned, str(cleared)])
	if warned < 0.0 or warned > 8.0 or not cleared:
		bad.append("the warning did not count down and clear")
	# out, and staying out
	world.walker.global_position = out
	var dead := false
	for i in 120 * 12:
		await world.get_tree().physics_frame
		if not is_instance_valid(world.walker) or world.walker.dead:
			dead = true
			break
		world.walker.global_position = out
	print("[bounds] staying out: %s" % ("killed" if dead else "still standing after twelve seconds"))
	if not dead:
		bad.append("staying out of bounds did not end him")
	# the next mission has its country back: everything the fight hid
	var was_hidden: Array = world.street_fight._hidden_far.duplicate()
	world._start("f16", "free")
	await world.get_tree().physics_frame
	var back := 0
	for n in was_hidden:
		if is_instance_valid(n) and not (n as GeometryInstance3D).visible:
			back += 1
	print("[bounds] next mission: %d scenery batches still hidden" % back)
	if back > 0 or world._bounds_c != Vector3.INF:
		bad.append("the country did not come back")
	for b in bad:
		print("[bounds] %s" % b)
	print("[bounds] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED"))
	world.get_tree().quit()
#endregion


#region --steertest --cqbtest
var _cqb_sup := 0
var _cqb_los_said := false
var _steer_test := false
var _steer_t0 := -1.0
var _steer_h0 := 0.0
var _cqb_moved_said := false
var _cqb_dummy: Tank = null
var _cqb_dummy_hp := 0.0
var _cqb_t := 0.0
var _cqb_said := 0

func tick_cqb(delta: float) -> void:
	if world.street_fight._cqb_test and is_instance_valid(world.cqb):
		_tick_cqb_test(delta)

## Does the street fight actually happen? Run with --preset=cqb --cqbtest.
##
## Nothing here drives the player: it stands him where he spawned and watches
## the two squads. What it wants to know is whether the set was built, whether
## the men can find their way through it, whether they find each other, and
## whether the rig is holding the weapon and standing on the ground while they
## do. Each of those has a way of failing silently -- a squad that cannot route
## stands at its start line for ever and the match simply never begins.
func _tick_cqb_test(delta: float) -> void:
	_cqb_t += delta
	if _steer_test and is_instance_valid(world.tank):
		# Which way does "right" turn it? Hold the key and watch the nose.
		if _steer_t0 < 0.0 and _cqb_t > 4.0:
			_steer_t0 = _cqb_t
			var f0: Vector3 = -world.tank.global_transform.basis.z
			_steer_h0 = atan2(f0.x, -f0.z)
			Input.action_press(&"roll_right")
			Input.action_press(&"pitch_down")
		elif _steer_t0 >= 0.0 and _cqb_t > _steer_t0 + 1.5:
			var f1: Vector3 = -world.tank.global_transform.basis.z
			var turned: float = rad_to_deg(wrapf(atan2(f1.x, -f1.z) - _steer_h0, -PI, PI))
			Input.action_release(&"roll_right")
			Input.action_release(&"pitch_down")
			print("[steer] %s, forward and RIGHT held for 4 s: nose went %+.0f degrees (%s), %.1f m/s" % [
				world.tank.display_name(), turned, "to the right" if turned > 0.0 else "TO THE LEFT",
				world.tank.linear_velocity.length()])
			world.get_tree().quit()
		return
	if not is_instance_valid(world.walker):
		# in a vehicle or an aeroplane: nothing of his to measure, so just
		# watch the fight
		if _cqb_t > 38.0 and not _cqb_moved_said:
			_cqb_moved_said = true
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank and (n as Tank).ai and n.has_meta("cqb_from"):
					var tk := n as Tank
					print("[cqb] %s: %.0f m from where it started, %.1f m/s, alive=%s, in a building=%s" % [
						tk.name, tk.global_position.distance_to(tk.get_meta("cqb_from")),
						tk.linear_velocity.length(), str(tk.alive),
						str(Obstacles.hit(tk.global_position, 1.0) >= 0)])
		if not _cqb_los_said and _cqb_t > 0.3:
			_cqb_los_said = true
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank:
					n.set_meta("cqb_from", (n as Tank).global_position)
			var sees := 0
			var pairs := 0
			for a in world.get_tree().get_nodes_in_group("hittable"):
				for b in world.get_tree().get_nodes_in_group("hittable"):
					if a is Tank and b is Tank and (a as Tank).team == 0 and (b as Tank).team == 1:
						pairs += 1
						if Obstacles.segment((a as Tank).global_position + Vector3(0, 2.2, 0),
								(b as Tank).global_position + Vector3(0, 2.2, 0)) >= 1.0:
							sees += 1
			print("[cqb] vehicles at the start: %d of %d opposing pairs can see each other" % [sees, pairs])
		if _cqb_t > float(_cqb_said + 1) * 20.0:
			_cqb_said += 1
			var sv: Dictionary = world.mode.hud_state()
			var tanks := 0
			var planes := 0
			for n in world.get_tree().get_nodes_in_group("hittable"):
				if n is Tank and (n as Tank).alive:
					tanks += 1
				elif n is Aircraft and (n as Aircraft).alive and n != world.player:
					planes += 1
			print("[cqb] t=%3.0f  kills us %d them %d   %d men, %d vehicles and %d aircraft up; in a %s" % [
				_cqb_t, int((sv["kills"] as Dictionary).get(0, 0)), int((sv["kills"] as Dictionary).get(1, 0)),
				world.cqb.soldiers.size(), tanks, planes,
				world.tank.display_name() if is_instance_valid(world.tank) else (String(world.player.spec["name"])
				if is_instance_valid(world.player) else "nothing: shot down")])
		if _cqb_t > 62.0:
			world.get_tree().quit()
		return
	if _cqb_said == 0 and _cqb_t > 0.5:
		_cqb_said = 1
		print("[cqb] %s, %s: %d cranes (top at %s), %d scaffolds" % [String(world.cqb.stats.get("faction", "?")),
			String(world.cqb.stats.get("biome", "?")), int(world.cqb.stats.get("cranes", 0)),
			str(world.cqb.crane_at.round()), int(world.cqb.stats.get("scaffolds", 0))])
		print("[cqb] arena at %s: %d props, %d ruins, %d of %d grid points walkable, %d obstacle boxes of our own" % [
			str(world.cqb.centre), int(world.cqb.stats["props"]), int(world.cqb.stats["ruins"]),
			int(world.cqb.stats["free_cells"]), world.cqb._n * world.cqb._n, world.cqb.dressing._boxes.size()])
		var a: Vector3 = world.cqb.spawn_point(0)
		var b: Vector3 = world.cqb.spawn_point(1)
		# The buildings that were opened up: can a man on the start line walk
		# into each of them?
		var ts_in: TownSet = world.cqb.dressing
		var walk_in := 0
		var a_piece: int = world.cqb._comp[world.cqb._cell(a).y * world.cqb._n + world.cqb._cell(a).x]
		for hb in ts_in._hollowed:
			var mid_c: Vector2i = world.cqb._cell(hb[3] + Vector3(1.6, 0, 1.6))
			if not world.cqb._nav.is_point_solid(mid_c) \
					and world.cqb._comp[mid_c.y * world.cqb._n + mid_c.x] == a_piece:
				walk_in += 1
		print("[cqb] buildings: %d of %d with a ground floor to go into (%d on too much of a slope), %d doors cut, %d of them reachable on foot from the start line" % [
			int(ts_in.stats.get("interiors", 0)), int(ts_in.stats.get("blocks", 0)),
			int(ts_in.stats.get("too_steep", 0)), int(ts_in.stats.get("doors", 0)), walk_in])
		var route: PackedVector2Array = world.cqb.path(a, b)
		var walked := 0.0
		for i in range(1, route.size()):
			walked += route[i].distance_to(route[i - 1])
		print("[cqb] start line to start line: %.0f m apart, route of %d points and %.0f m" % [
			a.distance_to(b), route.size(), walked])
		print("[cqb] %d soldiers up; player at %s with %s, %d rounds" % [
			world.cqb.soldiers.size(), str(world.walker.global_position.round()),
			String(world.walker.gun_spec()["name"]), world.walker.ammo])
		# the rig, swept through the whole of its travel with every weapon
		var body: Pilot = world.walker.body
		for g in Firearm.KIT:
			body.equip(g)
			var worst_r := 0.0
			var worst_l := 0.0
			var worst_f := 0.0
			for step in 60:
				body.in_pitch = deg_to_rad(lerpf(-75.0, 75.0, float(step % 20) / 19.0))
				body.in_ads = 1.0 if step >= 20 else 0.0
				body.in_crouch = step >= 40
				body.in_lean = 0.0 if step < 50 else 1.0
				body.in_move = Vector2.ZERO
				body.in_air = 0
				body.in_ready = 1.0
				body.in_reload = -1.0
				for settle in 30:
					body.animate(0.05)
				var e: Dictionary = body.rig_error()
				worst_r = maxf(worst_r, float(e["hand_r"]))
				worst_l = maxf(worst_l, float(e["hand_l"]))
				worst_f = maxf(worst_f, maxf(absf(float(e["foot_l"])), absf(float(e["foot_r"]))))
			print("[cqb] rig %-14s worst hand off grip: right %.3f m, left %.3f m; worst foot off floor %.3f m" % [
				String(g["name"]), worst_r, worst_l, worst_f])
		body.equip(world.walker.gun_spec())
		world.walker.take_hit(0.0)
		# Getting over and onto things. Stand him square in front of one of
		# each and ask; then run the move to its end and see where he is.
		for want in [["barrier", "vault"], ["sandbags", "vault"], ["container", "climb"],
				["crates", "climb"], ["car", "climb"]]:
			var found := false
			for pr in world.cqb.props:
				if String(pr[0]) != String(want[0]) or found:
					continue
				var at: Vector3 = pr[1]
				var across := Basis(Vector3.UP, float(pr[2])) * Vector3(0, 0, 1)
				if String(want[0]) in ["container", "car"]:
					across = Basis(Vector3.UP, float(pr[2])) * Vector3(1, 0, 0)
				var thick: float = {"barrier": 0.31, "sandbags": 0.40, "crates": 0.65,
					"car": 0.93, "container": 1.22}[String(want[0])]
				var stand: Vector3 = at + across * (thick + 0.75)
				stand.y = Sim.height_at(stand.x, stand.z)
				if Obstacles.blocks(stand, Walker.BODY_R) >= 0:
					continue
				found = true
				world.walker.global_position = stand
				world.walker.on_floor = true
				var began: bool = world.walker.climb._begin_traverse(-across, false)
				var kind: String = world.walker._trav
				var span: float = world.walker.climb._trav_span
				var steps := 0
				while world.walker._trav != "" and steps < 600:
					world.walker.climb._traverse(1.0 / 120.0)
					steps += 1
				print("[cqb] %-9s (top %.2f m): %s%s, %.2f s, ends %.2f m above where he started and %.2f m on" % [
					String(want[0]), Obstacles.top_at(at.x, at.z) - stand.y,
					kind if began else "REFUSED", "" if kind == String(want[1]) or not began
					else " (expected %s)" % String(want[1]), span,
					world.walker.global_position.y - stand.y,
					Vector2(world.walker.global_position.x - stand.x, world.walker.global_position.z - stand.z).length()])
			if not found:
				print("[cqb] no %s to try" % String(want[0]))
		# Up the crane, the way anybody would: jump at the mast, climb, and
		# walk out along the jib.
		if world.cqb.crane_at != Vector3.INF:
			var mast := Vector3(world.cqb.crane_at.x, 0.0, world.cqb.crane_at.z)
			var from_side := mast + Vector3(0, 0, 1.9)
			from_side.y = Sim.height_at(from_side.x, from_side.z)
			world.walker.global_position = from_side
			world.walker.on_floor = true
			var took: bool = world.walker.climb._begin_traverse(Vector3(0, 0, -1), false)
			var ticks := 0
			world.walker.test_climb = 1.0
			while (world.walker._wall >= 0 or world.walker._trav != "") and ticks < 6000:
				if world.walker._wall >= 0:
					world.walker.climb._on_wall(1.0 / 120.0)
				else:
					world.walker.climb._traverse(1.0 / 120.0)
				ticks += 1
			world.walker.test_climb = 0.0
			var up_y: float = world.walker.global_position.y
			# along the jib, a pace at a time, the way the ground code would
			var jib_ok := 0
			for stepn in 20:
				var q := world.walker.global_position + (Vector3(1, 0, 0) if stepn >= 0 else Vector3.ZERO)
				if absf(Obstacles.floor_under(q.x, q.z, up_y) - up_y) < 0.2:
					jib_ok += 1
			var q2 := world.walker.global_position + Vector3(0, 0, 1)
			var jz := 0
			for stepn in 20:
				if absf(Obstacles.floor_under(q2.x, q2.z + stepn, up_y) - up_y) < 0.2:
					jz += 1
			print("[cqb] crane: took hold=%s, %.1f s to the top, now %.1f m up (mast is %.1f); jib underfoot for %d m; and standing under the jib the floor is %.1f m up" % [
				str(took), ticks / 120.0, up_y - from_side.y, world.cqb.crane_at.y - from_side.y,
				maxi(jib_ok, jz), Obstacles.floor_under(mast.x + 8.0, mast.z, from_side.y) - from_side.y
				if Obstacles.floor_under(mast.x + 8.0, mast.z, from_side.y) > -1e8 else 0.0])
			world.walker.third = false
			world.walker._wall = -1
		# A ladder: step onto it, go up it, and check the hands and feet are
		# on the face the whole way.
		print("[cqb] %d ladders" % world.cqb.ladders.size())
		if not world.cqb.ladders.is_empty():
			var lad: Array = world.cqb.ladders[world.cqb.ladders.size() - 1]
			var lfoot: Vector3 = lad[0]
			var ln2: Vector3 = lad[1]
			world.walker.global_position = lfoot + ln2 * 0.7
			world.walker.global_position.y = Sim.height_at(world.walker.global_position.x, world.walker.global_position.z)
			world.walker.on_floor = true
			var seen_l: Array = TownSet.ladder_at(world.walker.global_position)
			var y0: float = world.walker.global_position.y
			if not seen_l.is_empty():
				world.walker.climb._take_ladder(seen_l)
			var on_it: bool = world.walker.climb._ladder
			world.walker.test_climb = 1.0
			var worst_h := 0.0
			var worst_f := 0.0
			var lt := 0
			while (world.walker._wall >= 0 or world.walker._trav != "") and lt < 6000:
				if world.walker._wall >= 0:
					world.walker.climb._on_wall(1.0 / 120.0)
					if lt > 60 and world.walker._wall >= 0:
						var le: Dictionary = world.walker.body.rig_error()
						worst_h = maxf(worst_h, maxf(float(le["hand_l"]), float(le["hand_r"])))
						worst_f = maxf(worst_f, maxf(float(le["foot_l"]), float(le["foot_r"])))
				else:
					world.walker.climb._traverse(1.0 / 120.0)
				lt += 1
			world.walker.test_climb = 0.0
			print("[cqb] ladder: found=%s, on it=%s, %.1f s, ends %.1f m up of %.1f; worst hand %.0f mm and worst foot %.0f mm off the face" % [
				str(not seen_l.is_empty()), str(on_it), lt / 120.0, world.walker.global_position.y - y0,
				float(lad[3]) - y0, worst_h * 1000.0, worst_f * 1000.0])
			world.walker.third = false
			world.walker._wall = -1
			world.walker.body.in_action = ""
		# How steady the sights are on the move: walk with them up and measure
		# how far the eye and the weapon wander from each other and in space.
		body.equip(world.walker.gun_spec())
		for case in [["standing, walking", false, false], ["crouched, walking", true, false],
				["prone, crawling", false, true]]:
			body.in_crouch = case[1]
			body.in_prone = case[2]
			body.in_ads = 1.0
			body.in_pitch = 0.0
			body.in_lean = 0.0
			body.in_action = ""
			body.in_move = Vector2(0.6, 2.2) if not case[2] else Vector2(0.0, 0.9)
			for settle in 480:
				body.animate(1.0 / 120.0)
			var e0: Vector3 = world.walker.to_local(body.eye_pos())
			var w0: Vector3 = body.weapon_mount.position - e0
			var eye_w := 0.0
			var gun_w := 0.0
			var hand_w := 0.0
			for tick in 360:
				body.animate(1.0 / 120.0)
				var e1: Vector3 = world.walker.to_local(body.eye_pos())
				eye_w = maxf(eye_w, e1.distance_to(e0))
				gun_w = maxf(gun_w, (body.weapon_mount.position - e1).distance_to(w0))
				var re: Dictionary = body.rig_error()
				hand_w = maxf(hand_w, maxf(float(re["hand_r"]), float(re["hand_l"])))
			print("[cqb] sights up, %-18s eye moves %.1f mm, weapon moves %.1f mm against the eye, worst hand off grip %.1f mm; eye height %.2f m" % [
				String(case[0]) + ":", eye_w * 1000.0, gun_w * 1000.0, hand_w * 1000.0, e0.y])
		body.in_crouch = false
		body.in_prone = false
		body.in_move = Vector2.ZERO
		# The tube and the missile. A tank put down in front of him for the
		# rocket; for the missile, whatever of theirs is flying.
		world.walker.global_position = world.cqb.spawn_point(0, 0)
		var here: Vector3 = world.walker.global_position
		var dummy := world._spawn_tank(here + Vector3(0, 0, -45.0), 0.0, 1, "bmp3")
		dummy.ai = false
		var hp0: float = dummy.health
		var fwd0 := (dummy.global_position + Vector3(0, 1.2, 0) - (here + Vector3(0, 1.6, 0))).normalized()
		Firearm.rocket(world, world.walker, 0, Firearm.spec("law"), here + Vector3(0, 1.6, 0), fwd0)
		_cqb_dummy = dummy
		_cqb_dummy_hp = hp0
		world.walker.apply_class(CqbMatch.kit_classes()[1])
		print("[cqb] anti-armour class: slots %s, holding %s (%d + %d), second %s" % [str(world.walker.slots),
			String(world.walker.gun_spec()["name"]), world.walker.ammo, world.walker.spare,
			String(world.walker.spec_of(int(world.walker.slots[1]))["name"])])
		var mk4: Dictionary = Firearm.fitted("carbine", {"sight": "scope", "grip": true, "mag": true})
		# Each weapon of a class fitted on its own: a scope and a can on the
		# rifle, and neither on the submachine gun beside it.
		var own: Dictionary = (CqbMatch.kit_classes()[0] as Dictionary).duplicate(true)
		own["primary"] = "carbine"
		own["second"] = "smg"
		own["fit"] = {"carbine": {"sight": "scope", "quiet": true, "grip": false, "mag": false},
			"smg": {"sight": "dot", "quiet": false, "grip": true, "mag": true}}
		world.walker.apply_class(own)
		var own_a: Dictionary = world.walker.spec_of(Firearm.index_of("carbine"))
		var own_b: Dictionary = world.walker.spec_of(Firearm.index_of("smg"))
		print("[cqb] gunsmith, each on its own: carbine fov %.0f quiet=%s magazine %d; smg fov %.0f quiet=%s magazine %d -> %s" % [
			float(own_a["fov"]), str(own_a["quiet"]), int(own_a["mag"]),
			float(own_b["fov"]), str(own_b["quiet"]), int(own_b["mag"]),
			"ok" if (bool(own_a["quiet"]) and not bool(own_b["quiet"]) and int(own_a["mag"]) == 30
				and int(own_b["mag"]) == 60 and float(own_a["fov"]) < 25.0 and float(own_b["fov"]) > 40.0)
			else "FAILED"])
		# ...and the bench itself, worked the way a hand works it: fit the
		# second weapon, look at the first, swap the first for another.
		var bench_ui := DeployMenu.new()
		world.add_child(bench_ui)
		var pick_was: int = CqbMatch.class_pick
		bench_ui.open("none", true, "usa")
		bench_ui._pick(3)
		var bc: Dictionary = CqbMatch.kit_classes()[3]
		var bc_was: Dictionary = bc.duplicate(true)
		bench_ui._to_bench(1)
		bench_ui._sight.select(1)
		bench_ui._sight.item_selected.emit(1)
		bench_ui._grip.button_pressed = true
		bench_ui._to_bench(0)
		var fit_1: Dictionary = Firearm.setup_for(bc, String(bc["primary"]))
		var fit_2: Dictionary = Firearm.setup_for(bc, String(bc["second"]))
		bench_ui._primary.select(DeployMenu.LONG.find("fifty"))
		bench_ui._primary.item_selected.emit(DeployMenu.LONG.find("fifty"))
		print("[cqb] bench: %s keeps sight %s grip=%s; %s now sight %s grip=%s; swapped the first for %s, and the bench shows weapon %d -> %s" % [
			String(bc_was["primary"]), String(fit_1["sight"]), str(fit_1["grip"]),
			String(bc["second"]), String(fit_2["sight"]), str(fit_2["grip"]),
			String(bc["primary"]), bench_ui._bench,
			"ok" if (String(fit_1["sight"]) == String(bc_was["sight"]) and not bool(fit_1["grip"])
				and String(fit_2["sight"]) == "dot" and bool(fit_2["grip"])
				and String(bc["primary"]) == "fifty" and bench_ui._bench == 0) else "FAILED"])
		print("[cqb] bench reads:\n%s" % bench_ui._stats.text)
		bc.clear()
		bc.merge(bc_was)
		CqbMatch.class_pick = pick_was
		bench_ui.queue_free()
		# What goes through what: a wall of each thickness put up in clear air,
		# and a round of each kind fired square at it.
		var pen_bad := PackedStringArray()
		var sky: Vector3 = world.walker.global_position + Vector3(0, 400.0, 0)
		for pcase in [["pistol", 0.30, false], ["carbine", 0.14, true], ["carbine", 0.40, false],
				["dmr", 0.40, true], ["sniper", 1.0, false], ["fifty", 1.0, true], ["fifty", 3.0, false]]:
			var slab: int = Obstacles.add_box(sky + Vector3(0, -2.0, -20.0), 3.0, 4.0, float(pcase[1]) * 0.5)
			var pg: Dictionary = Firearm.spec(String(pcase[0]))
			var rd: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -float(pg["muzzle"])), null,
				float(pg["dmg"]), 0, 1.0, 1.4, Firearm.drag_of(pg), Firearm.pen_of(pg))
			var went := false
			for tick in 40:
				if rd.is_queued_for_deletion():
					break
				rd._fly(1.0 / 240.0)
				if rd.global_position.z < sky.z - 24.0:
					went = true
					break
			if not rd.is_queued_for_deletion():
				rd.queue_free()
			Obstacles.remove(slab)
			if went != bool(pcase[2]):
				pen_bad.append("%s against %.2f m: through=%s" % [String(pcase[0]), float(pcase[1]), str(went)])
		print("[cqb] penetration, seven cases of round against wall: %s" % (
			"ok" if pen_bad.is_empty() else "FAILED " + "; ".join(pen_bad)))
		# And through men: two of theirs stood one behind the other, and a
		# round sent down the line of them.
		var line_up: Array = []
		for sd in world.cqb.soldiers:
			if is_instance_valid(sd) and sd.alive and sd.team == 1 and line_up.size() < 2:
				line_up.append(sd)
		if line_up.size() == 2:
			var was_at: Array = [line_up[0].global_position, line_up[1].global_position]
			var was_hp: Array = [line_up[0].health, line_up[1].health]
			var men_out := PackedStringArray()
			for mcase in [["pistol", 1], ["carbine", 2], ["fifty", 2]]:
				for mi2 in 2:
					line_up[mi2].global_position = sky + Vector3(0, -1.2, -10.0 - 4.0 * mi2)
					line_up[mi2].health = 100.0
				Sim._hit_tick = -1
				var mg: Dictionary = Firearm.spec(String(mcase[0]))
				var mr: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -300.0), null, 1.0, 0,
					1.0, 1.4, 0.0, Firearm.pen_of(mg))
				for tick2 in 30:
					if mr.is_queued_for_deletion():
						break
					mr._fly(1.0 / 240.0)
				if not mr.is_queued_for_deletion():
					mr.queue_free()
				var struck_n := 0
				for mi3 in 2:
					if line_up[mi3].health < 100.0:
						struck_n += 1
				men_out.append("%s %d%s" % [String(mcase[0]), struck_n,
					"" if struck_n == int(mcase[1]) else " (FAILED, wanted %d)" % int(mcase[1])])
			for mi4 in 2:
				line_up[mi4].global_position = was_at[mi4]
				line_up[mi4].health = was_hp[mi4]
			Sim._hit_tick = -1
			print("[cqb] one round down a line of two men, how many it hit: %s" % ", ".join(men_out))
		# Being shot at and missed: a burst a metre past one of theirs, and
		# one past him.
		if line_up.size() == 2:
			var pin_at: Vector3 = line_up[0].global_position
			line_up[0].global_position = sky + Vector3(1.0, -0.9, -12.0)
			line_up[0]._pinned = 0.0
			var me_at: Vector3 = world.walker.global_position
			world.walker.suppression = 0.0
			for side_n in 2:
				if side_n == 1:
					line_up[0].global_position = pin_at
					world.walker.global_position = sky + Vector3(1.0, -0.9, -12.0)
				Sim._hit_tick = -1
				for shot in 6:
					var sr: Tracer = Effects.bullet(world, sky, Vector3(0, 0, -600.0), null, 26.0,
						side_n, 1.0, 1.4, 0.0, 0.3)
					for tick3 in 12:
						if sr.is_queued_for_deletion():
							break
						sr._fly(1.0 / 240.0)
					if not sr.is_queued_for_deletion():
						sr.queue_free()
			print("[cqb] six rifle rounds a metre wide: their man pinned %.2f (takes cover past %.2f), ours suppressed %.2f, nobody hit=%s" % [
				line_up[0]._pinned, Soldier.PINNED, world.walker.suppression,
				str(line_up[0].health >= 100.0)])
			world.walker.global_position = me_at
			world.walker.suppression = 0.0
			line_up[0].global_position = pin_at
			line_up[0]._pinned = 0.0
			Sim._hit_tick = -1
		# A stun grenade at his feet.
		var bang := Firearm.Frag.new()
		bang.flash = true
		world.add_child(bang)
		bang.global_position = world.walker.global_position + Vector3(0, 0.2, -1.5)
		bang._dazzle()
		print("[cqb] flashbang at his feet: blind for %.1f s, %d to throw" % [world.walker.flash_left(), world.walker.flashes])
		world.walker._flash_until = 0.0
		print("[cqb] gunsmith: carbine with scope, grip and long magazine: fov %.0f, magazine %d, kick %.4f (stock %.4f)" % [
			float(mk4["fov"]), int(mk4["mag"]), float(mk4["kick"]), float(Firearm.spec("carbine")["kick"])])
		world.walker.apply_class(CqbMatch.kit_classes()[0])
		# Lying down and shooting level: how high the muzzle is, and whether a
		# round fired along the sight line clears the ground for 80 metres.
		world.walker.global_position = world.cqb.spawn_point(0, 0)
		body.equip(world.walker.gun_spec())
		body.in_prone = true
		body.in_crouch = true
		body.in_air = 0
		body.in_ads = 1.0
		body.in_pitch = 0.0
		body.in_move = Vector2.ZERO
		body.in_action = ""
		for settle2 in 240:
			body.animate(1.0 / 120.0)
		var mz: Vector3 = body.muzzle_pos()
		var ey: Vector3 = body.eye_pos()
		var fwdp := Vector3(-sin(world.walker.yaw), 0, -cos(world.walker.yaw))
		var clear_m := 0.0
		for stepp in 80:
			var q3: Vector3 = mz + fwdp * float(stepp)
			if q3.y < Sim.height_at(q3.x, q3.z):
				break
			clear_m = float(stepp)
		print("[cqb] prone: eye %.2f m and muzzle %.2f m above the ground; a level round clears the ground for %.0f m" % [
			ey.y - Sim.height_at(ey.x, ey.z), mz.y - Sim.height_at(mz.x, mz.z), clear_m])
		body.in_prone = false
		body.in_crouch = false
		# What is left of a man, each way of killing him.
		var before_nodes: int = world.get_child_count()
		for case in [["blast", 300.0, false, false], ["head shot", 60.0, true, false],
				["heavy round, low", 64.0, false, true], ["heavy round, high", 64.0, false, false],
				["rifle round", 26.0, false, false]]:
			var n0: int = world.get_child_count()
			Ragdoll.fall(world, Transform3D(Basis(Vector3.UP, 1.1), world.walker.global_position + Vector3(6, 0, 0)),
				Vector3.ZERO, Pilot.SUIT, Pilot.HELMET, float(case[1]), bool(case[2]), bool(case[3]),
				Vector3(0, 0, -1))
			var doll: Ragdoll = null
			for ch in world.get_children():
				if ch is Ragdoll and ch.get_index() >= n0:
					doll = ch
			print("[cqb] killed by %-18s -> %s, %d pieces thrown" % [String(case[0]) + ":",
				("a body missing %s" % str(doll.lost) if not doll.lost.is_empty() else "a whole body")
				if doll != null else "nothing left to fall", world.get_child_count() - n0 - (1 if doll != null else 0)])
		print("[cqb] %d things on the ground after five deaths" % (world.get_child_count() - before_nodes))
		# and a weapon off the road
		var home: Vector3 = world.cqb.spawn_point(0, 0)
		world.walker.global_position = home
		Firearm.drop(world, "shotgun", 4, home + Vector3(0.8, 0, -0.8))
		var before: String = String(world.walker.gun_spec()["id"])
		world.walker._near_drop = null
		for n in world.get_tree().get_nodes_in_group("pickups"):
			world.walker._grab_item = n
		world.walker._grab_t = 0.0
		for i in 120:
			world.walker._reach_for(1.0 / 120.0)
		print("[cqb] pick-up: was holding %s, now %s with %d + %d; slots %s; %d weapon(s) left on the road" % [
			before, String(world.walker.gun_spec()["id"]), world.walker.ammo, world.walker.spare,
			str(world.walker.slots), world.get_tree().get_nodes_in_group("pickups").size()])
	if _cqb_t > float(_cqb_said) * 10.0 and _cqb_said >= 1:
		_cqb_said += 1
		var st: Dictionary = world.mode.hud_state()
		var moved := 0
		var fighting := 0
		var far := 0.0
		for s in world.cqb.soldiers:
			if not is_instance_valid(s):
				continue
			var sd := s as Soldier
			if sd.vel.length() > 0.5:
				moved += 1
			if sd.state == Soldier.FIGHT:
				fighting += 1
			far = maxf(far, absf(sd.global_position.z - world.cqb.centre.y))
		print("[cqb] t=%3.0f  kills us %d them %d   %d up, %d moving, %d in contact; player health %.0f, deaths %d" % [
			_cqb_t, int((st["kills"] as Dictionary).get(0, 0)),
			int((st["kills"] as Dictionary).get(1, 0)), world.cqb.soldiers.size(), moved,
			fighting, world.walker.health if is_instance_valid(world.walker) else -1.0, world.cqb.deaths])
	if _cqb_dummy != null and _cqb_t > 3.0:
		print("[cqb] rocket at a BMP-3 at 45 m: health %.0f -> %.0f, alive=%s" % [_cqb_dummy_hp,
			_cqb_dummy.health if is_instance_valid(_cqb_dummy) else -1.0,
			str(_cqb_dummy.alive) if is_instance_valid(_cqb_dummy) else "gone"])
		if is_instance_valid(_cqb_dummy):
			_cqb_dummy.queue_free()
		_cqb_dummy = null
	# the support, called the way a streak calls it
	if _cqb_said >= 2 and _cqb_sup == 0 and _cqb_t > 12.0:
		_cqb_sup = 1
		var mk := Vector3(world.cqb.centre.x, Sim.height_at(world.cqb.centre.x, world.cqb.centre.y - 60.0), world.cqb.centre.y - 60.0)
		var reds: int = world.cqb.enemies_of(0).size()
		for i in 7:
			world.cqb.streaks.bombs.append([0.1 + i * 0.1, mk + Vector3(0, 0, -20.0 + i * 12.0)])
		print("[cqb] airstrike laid on %s with %d hostiles up" % [str(mk.round()), reds])
		print("[cqb] fire mission accepted: %s" % str(world.street_fight.cqb_fire_mission(mk + Vector3(40, 0, -30))))
	if _cqb_sup == 1 and _cqb_t > 14.0:
		_cqb_sup = 2
		print("[cqb] after the stick: player kills %d, streak %d, banked %s" % [world.cqb.kills,
			world.cqb.streaks.streak, str(world.cqb.streaks.bank)])
		print("[cqb] gunship called: %s" % str(world.street_fight.cqb_gunship(Vector3(world.cqb.centre.x, world.walker.global_position.y, world.cqb.centre.y))))
	if _cqb_sup == 2 and _cqb_t > 24.0:
		_cqb_sup = 3
		if is_instance_valid(world.called_gunship):
			var g3 := world.called_gunship
			print("[cqb] gunship after 10 s: %.0f m up, %.0f m/s, %.0f m from the town, gunning=%s, pod %s on %s, walker hidden=%s" % [
				g3.global_position.y - world.walker.global_position.y, g3.linear_velocity.length(),
				Vector2(g3.global_position.x - world.cqb.centre.x, g3.global_position.z - world.cqb.centre.y).length(),
				str(world.gunning), str(world.pod.active), str(world.pod.aim_point().round()),
				str(not world.crew.station_walker.visible if is_instance_valid(world.crew.station_walker) else false)])
			world.cqb_gun_t = 0.5
		else:
			print("[cqb] gunship is not there")
	if _cqb_sup == 3 and _cqb_t > 26.0:
		_cqb_sup = 4
		print("[cqb] gunship gone=%s, back on foot=%s, walker camera live=%s, player is the parked jet=%s" % [
			str(not is_instance_valid(world.called_gunship)), str(world.on_foot),
			str(is_instance_valid(world.walker) and world.walker.cam.current), str(world.player == world.cqb_parked)])
	if _cqb_sup >= 1 and is_instance_valid(world.cqb_tel) and world.street_fight._cqb_tel_fired and _cqb_sup < 9 \
			and _cqb_t > 30.0:
		_cqb_sup = 9
		print("[cqb] fire support %s fired from %.0f m; last burst %.0f m from the mark" % [
			world.cqb_tel.display_name(), world.cqb_tel.global_position.distance_to(world.walker.global_position),
			Sim.last_burst.distance_to(Vector3(world.cqb.centre.x + 40, Sim.last_burst.y, world.cqb.centre.y - 90))])
	if _cqb_t > 62.0:
		if world.street_fight._cqb_tel_fired:
			print("[cqb] the last thing to go off was %.0f m from the fire mission's mark" % 
				Vector2(Sim.last_burst.x - (world.cqb.centre.x + 40.0), Sim.last_burst.z - (world.cqb.centre.y - 90.0)).length())
		if not world.street_fight._cqb_tel_fired:
			print("[cqb] fire support never fired: lay error %.2f, timer %.1f" % [
				world.cqb_tel.lay_error() if is_instance_valid(world.cqb_tel) else -1.0, world.cqb_tel_t])
		var st2: Dictionary = world.mode.hud_state()
		var total: int = int((st2["kills"] as Dictionary).get(0, 0)) \
			+ int((st2["kills"] as Dictionary).get(1, 0))
		print("[cqb] RESULT: %s — %d kills in a minute" % [
			"the fight happens" if total > 0 else "FAILED, nobody found anybody", total])
		world.get_tree().quit()
#endregion


#region --cqbfix=
## The things a street fight kept getting wrong, each checked against the real
## code paths: a grenade through a window and a doorway, a vault through a
## window, a walk along inside a scaffold, a block's footprint against its
## walls, the cruise missile's fins and steering, and what is coming in drawn
## on the map. --cqbfix=DIR, with --preset=cqb; pictures go in DIR.
var _cqb_fix := ""

func tick_cqb_fix() -> void:
	if _cqb_fix != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		var cf := _cqb_fix
		_cqb_fix = ""
		_run_cqb_fix(cf)

func _run_cqb_fix(dir: String) -> void:
	world.shot_frames = 1 << 30
	for i in 60:
		await world.get_tree().physics_frame
	var bad := PackedStringArray()
	var w: Walker = world.walker
	# A wall with a window and a doorway in it, built the way a ground floor
	# is, out in the open well clear of the town.
	# somewhere level, with nothing standing on it
	var wall0 := Vector3.INF
	for k in 400:
		var a: float = float(k) * 2.399
		var rr: float = 30.0 + float(k) * 1.5
		var c := Vector3(w.global_position.x + cos(a) * rr, 0.0, w.global_position.z + sin(a) * rr)
		var h0: float = Sim.height_at(c.x, c.z)
		var flat := true
		for dx in [0.0, 6.0, 12.0]:
			for dz in [-5.0, 0.0, 5.0]:
				if absf(Sim.height_at(c.x + dx, c.z + dz) - h0) > 0.12 \
						or Obstacles.hit(Vector3(c.x + dx, h0 + 1.0, c.z + dz), 1.5) >= 0:
					flat = false
		if flat:
			wall0 = Vector3(c.x, h0, c.z)
			break
	if wall0 == Vector3.INF:
		print("[cqbfix] RESULT: FAILED — nowhere level to build the test wall")
		world.get_tree().quit()
		return
	var made: Array = []
	# along x, 0.4 thick; window from 2 to 3.6 along it, door from 6 to 8.4
	for seg in [[0.0, 2.0, 0.0, 2.25], [2.0, 3.6, 0.0, 1.0], [3.6, 6.0, 0.0, 2.25],
			[8.4, 12.0, 0.0, 2.25], [0.0, 12.0, 2.25, 3.4]]:
		var mid := wall0 + Vector3((float(seg[0]) + float(seg[1])) * 0.5, float(seg[2]), 0.0)
		made.append(Obstacles.add_box(mid, (float(seg[1]) - float(seg[0])) * 0.5,
			float(seg[3]) - float(seg[2]), 0.2, 0.0))
	# grenades: thrown at the window from four metres out, and at the doorway
	# thrown from four metres out so as to cross the wall at the middle of
	# the opening: 1.6 m up for the window, 1.1 for the door
	for case in [["window", 2.8, 1.6], ["doorway", 7.2, 1.1]]:
		var f := Firearm.Frag.new()
		f.fuse = 3.0
		f.thrower = w
		world.add_child(f)
		f.global_position = wall0 + Vector3(float(case[1]), float(case[2]) + 0.6, 4.0)
		# 0.4 s to the wall at 10 m/s, falling 7 * 0.16 = 1.12 against a 1.6 m/s rise
		f.vel = Vector3(0.0, 1.3, -10.0)
		var went := false
		for i in 150:
			await world.get_tree().physics_frame
			if not is_instance_valid(f):
				break
			if f.global_position.z < wall0.z - 0.5:
				went = true
		var end_at: Vector3 = f.global_position - wall0 if is_instance_valid(f) else Vector3.INF
		if not went and is_instance_valid(f):
			var gp: Vector3 = f.global_position
			var tt: float = Obstacles.segment(gp + Vector3(0, 0, 0.6), gp - Vector3(0, 0, 0.6))
			var sid: int = Obstacles.seg_id
			if sid >= 0:
				print("[cqbfix]   in the way at %.2f: box %d centre %s half %s base %.2f top %.2f (ours: %s); vel %s" % [
					tt, sid, str((Obstacles.centre_of(sid) - wall0).snapped(Vector3.ONE * 0.01)),
					str(Obstacles.half_of(sid)), Obstacles.centre_of(sid).y - wall0.y,
					Obstacles.top_of(sid) - wall0.y, str(made.has(sid)), str(f.vel.snapped(Vector3.ONE * 0.01))])
			else:
				print("[cqbfix]   nothing in the way along z; vel %s" % str(f.vel.snapped(Vector3.ONE * 0.01)))
		if is_instance_valid(f):
			f.queue_free()
		print("[cqbfix] grenade through the %s: %s (ended at %s from the wall)" % [case[0],
			"went through" if went else "BOUNCED", str(end_at.snapped(Vector3.ONE * 0.01))])
		if not went:
			bad.append("grenade bounced off the %s" % case[0])
	# and one at the solid wall beside the window still comes back
	var f2 := Firearm.Frag.new()
	f2.fuse = 3.0
	world.add_child(f2)
	f2.global_position = wall0 + Vector3(1.0, 1.5, 3.0)
	f2.vel = Vector3(0.0, 0.5, -9.0)
	var through_wall := false
	for i in 150:
		await world.get_tree().physics_frame
		if is_instance_valid(f2) and f2.global_position.z < wall0.z - 0.5:
			through_wall = true
	if is_instance_valid(f2):
		f2.queue_free()
	print("[cqbfix] grenade at the wall: %s" % ("WENT THROUGH" if through_wall else "bounced"))
	if through_wall:
		bad.append("grenade went through a solid wall")
	# a vault through the window, from in front of it
	var keep: Vector3 = w.global_position
	w.global_position = wall0 + Vector3(2.8, 0.0, 0.2 + 0.42 + 0.15)
	w.global_position.y = Sim.height_at(w.global_position.x, w.global_position.z)
	var vaulted: bool = w.climb._begin_traverse(Vector3(0, 0, -1), false)
	print("[cqbfix] at the window: %s" % (w._trav if vaulted else "nothing"))
	if not vaulted or w._trav != "vault":
		bad.append("could not vault through the window (%s)" % (w._trav if vaulted else "nothing"))
	w._trav = ""
	w.global_position = keep
	for id in made:
		Obstacles.remove(int(id))
	# walking along inside a scaffold
	var walked := 0
	var tried := 0
	for t in TownSet.live:
		if not is_instance_valid(t):
			continue
		for sc in (t as TownSet).scaffolds:
			var mid: Vector3 = sc[0]
			var axis: Vector3 = sc[1]
			var run: float = sc[2]
			var ok := true
			var u := -run * 0.5 + 0.6
			while u < run * 0.5 - 0.6:
				var p: Vector3 = mid + axis * u
				p.y = Sim.height_at(p.x, p.z)
				if Obstacles.blocks(p, Walker.BODY_R) >= 0:
					ok = false
				u += 0.3
			tried += 1
			if ok:
				walked += 1
	print("[cqbfix] scaffolds walked along inside: %d of %d" % [walked, tried])
	if tried > 0 and walked < tried:
		bad.append("%d of %d scaffolds cannot be walked through" % [tried - walked, tried])
	# town blocks: does the obstacle stop at the wall?
	var worst := 0.0
	var n_blocks := 0
	for b in world.scenery._breakable:
		if not (b as Dictionary).has("town_kind"):
			continue
		for xf in (b["xforms"] as Array):
			var x: Transform3D = xf
			if Vector2(x.origin.x - world.cqb.centre.x, x.origin.z - world.cqb.centre.y).length() > 200.0:
				continue
			var id: int = Obstacles.hit(x.origin + Vector3(0, 6.0, 0), 0.0)
			if id < 0:
				continue
			var half: Vector2 = Obstacles.half_of(id)
			worst = maxf(worst, absf(half.x - x.basis.x.length() * 0.5))
			worst = maxf(worst, absf(half.y - x.basis.z.length() * 0.5))
			n_blocks += 1
	print("[cqbfix] %d town blocks: the obstacle stands at most %.2f m off the wall" % [n_blocks, worst])
	if worst > 0.05:
		bad.append("block obstacles stand %.2f m off their walls" % worst)
	# the pictures want the street, not the deploy screen that is up over it
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	if is_instance_valid(world.hud):
		world.hud.show_help = false
	# the cruise missile, flown: handed over, then aimed hard right and down
	world.cqb.streaks.pick_at = w.global_position + Vector3(260.0, 0.0, -180.0)
	world.cqb.streaks.pick_at.y = Sim.height_at(world.cqb.streaks.pick_at.x, world.cqb.streaks.pick_at.z)
	world.cqb.streaks.call_in("cruise_at")
	var cm: CruiseMissile = world.cqb.streaks.cruise
	Engine.time_scale = 3.0
	while is_instance_valid(cm) and not cm._held:
		await world.get_tree().physics_frame
	Engine.time_scale = 1.0
	if not is_instance_valid(cm):
		bad.append("the cruise missile never reached the handover")
	else:
		for i in 20:
			await world.get_tree().process_frame
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/cruise_level.png" % dir)
		var most_fin := 0.0
		var most_bank := 0.0
		for i in 50:
			cm._turn_aim(-0.012, -0.006)
			await world.get_tree().physics_frame
			if not is_instance_valid(cm):
				break
			for d in cm._defl:
				most_fin = maxf(most_fin, absf(float(d)))
			most_bank = maxf(most_bank, absf(cm._bank))
		await RenderingServer.frame_post_draw
		world.get_viewport().get_texture().get_image().save_png("%s/cruise_turning.png" % dir)
		print("[cqbfix] cruise missile aimed right and down: fins up to %.0f deg, bank up to %.0f deg, aim %.0f deg off the flight" % [
			rad_to_deg(most_fin), rad_to_deg(most_bank),
			rad_to_deg(cm.vel.angle_to(cm._aim)) if is_instance_valid(cm) else -1.0])
		if most_fin < deg_to_rad(8.0):
			bad.append("the fins hardly moved")
	# what is coming in, on the map: mortars, a gun run and a nuke
	world.cqb.streaks.pick_at = w.global_position + Vector3(120.0, 0.0, -60.0)
	world.cqb.streaks.call_in("mortar_at")
	world.cqb.streaks.strafe_from = w.global_position + Vector3(-80.0, 0.0, 90.0)
	world.cqb.streaks.pick_at = w.global_position + Vector3(-80.0, 0.0, 260.0)
	world.cqb.streaks.call_in("strafe_at")
	world.cqb.streaks.pick_at = w.global_position + Vector3(400.0, 0.0, 300.0)
	world.cqb.streaks.call_in("tacnuke_at")
	var inbound: Array = world.cqb.streaks.inbound()
	print("[cqbfix] inbound for the map: %s" % ", ".join(PackedStringArray(
		inbound.map(func(d: Dictionary) -> String: return "%s %s" % [d["kind"], d.get("label", "")]))))
	if inbound.size() < 3:
		bad.append("the map was given only %d inbound" % inbound.size())
	world.map.toggle()
	world.map.globe = false
	world.map.zoom = 2200.0
	world.map.centre = Vector2(w.global_position.x + 120.0, w.global_position.z + 60.0)
	world.map.follow = false
	for i in 10:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/map_inbound.png" % dir)
	# the nuke is not something to leave going off in the test
	world.cqb.streaks.nukes.clear()
	print("[cqbfix] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED — " + "; ".join(bad)))
	world.get_tree().quit()
#endregion


#region --aimtest
var _aim_test := false
var _aim_t := 0.0

func tick_aim(delta: float) -> void:
	if _aim_test and is_instance_valid(world.walker) and is_instance_valid(world.walker.body):
		_aim_t += delta
		if _aim_t > 2.0:
			_aim_test = false
			var body: Pilot = world.walker.body
			var worst := Vector2.ZERO
			var worst_at := 0.0
			for i in 37:
				var pitch := deg_to_rad(lerpf(-80.0, 80.0, float(i) / 36.0))
				body.pose_aim(pitch)
				body.force_update_transform()
				for c in body.find_children("*", "Node3D", true, false):
					(c as Node3D).force_update_transform()
				var e: Vector2 = body.grip_error()
				if e.x + e.y > worst.x + worst.y:
					worst = e
					worst_at = rad_to_deg(pitch)
			print("[aim] worst hand-to-grip error: right %.3f m, left %.3f m at %.0f deg pitch" % [
				worst.x, worst.y, worst_at])
			var zr := -9.0
			var zl := -9.0
			var yr := 9.0
			var yl := 9.0
			for i2 in 37:
				var pit := deg_to_rad(lerpf(-80.0, 80.0, float(i2) / 36.0))
				body.pose_aim(pit)
				body.force_update_transform()
				for c in body.find_children("*", "Node3D", true, false):
					(c as Node3D).force_update_transform()
				var eb: Array = body.elbow_pos()
				zr = maxf(zr, (eb[0] as Vector3).z)
				zl = maxf(zl, (eb[1] as Vector3).z)
				yr = minf(yr, (eb[0] as Vector3).y)
				yl = minf(yl, (eb[1] as Vector3).y)
			# torso half-depth is 0.12, so anything past that is outside the body
			print("[aim] elbow worst aft: right %+.2f, left %+.2f (torso back at +0.12); lowest y right %.2f left %.2f" % [
				zr, zl, yr, yl])
			world.get_tree().quit()
#endregion


#region --dotshot
## --dotshot=DIR: the carbine with a red dot, brought up to the eye, and a
## picture through it (windowed).
var _dot_shot := ""

func tick_dot_shot() -> void:
	if _dot_shot == "" or not is_instance_valid(world.walker) or not is_instance_valid(world.walker.body):
		return
	var dir := _dot_shot
	_dot_shot = ""
	_run_dot_shot(dir)

func _run_dot_shot(dir: String) -> void:
	for i in 90:
		await world.get_tree().physics_frame
	DirAccess.make_dir_recursive_absolute(dir)
	var w: Walker = world.walker
	w.apply_class({"primary": "carbine", "second": "smg", "sight": "dot"})
	w.hold_ads = true
	for i in 120:
		await world.get_tree().physics_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png(dir.path_join("dot_ads.png"))
	print("[dotshot] saved")
	world.get_tree().quit()
#endregion

#region --sighttest
## Every weapon brought up to the eye: how far its sight line is off the line
## the rounds are sent down. --preset=cqb:f16 --sighttest
var _sight_test := false

func tick_sight() -> void:
	if _sight_test and is_instance_valid(world.walker) and is_instance_valid(world.walker.body):
		_sight_test = false
		_run_sight_test()

func _run_sight_test() -> void:
	for i in 90:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	w.hold_ads = true
	var worst := 0.0
	var pitch_worst := 0.0
	var near_worst := INF
	for i in Firearm.KIT.size():
		var g: Dictionary = Firearm.KIT[i]
		w._take_up(i, false)
		for f in 70:
			await world.get_tree().physics_frame
		var res: Array = []
		for phase in ["still", "recoil"]:
			if phase == "recoil":
				w.body.kick(1.0)
				var k: float = float(g["kick"])
				w.pitch += k * 0.45
				w._recoil = minf(w._recoil + k * 0.9, 0.12)
				await world.get_tree().physics_frame
				await world.get_tree().physics_frame
			await world.get_tree().process_frame
			var cam_xf: Transform3D = w.cam.global_transform
			var gx: Transform3D = w.body.gun_node.global_transform
			var look: Vector3 = -cam_xf.basis.z
			var bore: Vector3 = -gx.basis.z
			var ang: float = rad_to_deg(look.angle_to(bore)) * 60.0   # minutes of angle
			# the sight line: `sight` above the bore, along it
			var sp: Vector3 = gx * Vector3(0, float(g["sight"]), -0.05)
			var rel: Vector3 = cam_xf.affine_inverse() * sp
			res.append("%s %.0f MOA, sight %+.1f/%+.1f cm off the eye" % [phase, ang,
				rel.x * 100.0, rel.y * 100.0])
			if phase == "still":
				worst = maxf(worst, ang)
		print("[sight] %-10s %s" % [String(g["id"]), "; ".join(PackedStringArray(res))])
		w._recoil = 0.0
		# and with the view up and down: the arms are only so long, and the
		# weapon must stay on the line of sight and clear of the lens
		var pres: Array = []
		for pv in [0.9, 0.5, -0.5, -0.9]:
			w.pitch = pv
			for f in 50:
				await world.get_tree().physics_frame
			await world.get_tree().process_frame
			var cx: Transform3D = w.cam.global_transform
			var gx2: Transform3D = w.body.gun_node.global_transform
			var sp2: Vector3 = cx.affine_inverse() * (gx2 * Vector3(0, float(g["sight"]), -0.05))
			var near := INF
			for mi in w.body.gun_node.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				var ab: AABB = m.get_aabb()
				for c in 8:
					var q: Vector3 = cx.affine_inverse() * (m.global_transform * ab.get_endpoint(c))
					near = minf(near, -q.z)
			pres.append("%+.1f: off %+.1f/%+.1f cm, nearest %.0f cm" % [pv, sp2.x * 100.0, sp2.y * 100.0, near * 100.0])
			pitch_worst = maxf(pitch_worst, Vector2(sp2.x, sp2.y).length())
			near_worst = minf(near_worst, near)
		w.pitch = 0.0
		print("[sight]            pitched %s" % "; ".join(PackedStringArray(pres)))
	print("[sight] worst at rest: %.0f MOA; worst off the eye pitched %.1f cm; nearest to the lens %.0f cm" % [worst, pitch_worst * 100.0, near_worst * 100.0])
	world.get_tree().quit()
#endregion


#region --dolltest
## A man who is killed falls as himself: his own uniform, helmet, face and kit,
## not a stack of boxes in his colours. One enemy is put in front of the
## player and shot; every limb of what falls has to be drawn with his parts.
##   --preset=cqb:foot --dolltest     (--dollshot=DIR to photograph it)
var _doll_test := false

func tick_doll_test() -> void:
	if not _doll_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_doll_test = false
	_run_doll_test()

func _run_doll_test() -> void:
	for i in 120:
		await world.get_tree().physics_frame
	if is_instance_valid(world.deploy_ui):
		world.deploy_ui.visible = false
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).alive and (sd as Soldier).team == 1:
			man = sd
			break
	if man == null:
		print("[doll] RESULT: SKIPPED -- no enemy")
		world.get_tree().quit()
		return
	var me: Vector3 = world.walker.global_position
	var at := me + Vector3(0, 0, -4.0)
	at.y = Sim.height_at(at.x, at.z)
	man.set_physics_process(false)
	man.set_process(false)
	man.global_position = at
	for i in 4:
		await world.get_tree().process_frame
	var eye := at + Vector3(2.2, 1.5, 2.6)
	await _rig_photo(eye, at + Vector3(0, 0.9, 0), "doll_alive")
	var had: Array = world.find_children("*", "Ragdoll", true, false)
	# where his limbs are, posed, the moment before
	var was := {}
	for k in ["fore_r", "fore_l", "shin_l", "head"]:
		was[k] = (man.body.get(k) as Node3D).global_position
	man._last_head = false
	man._last_low = false
	man.vel = Vector3.ZERO      # standing still: what moves him is the shot
	# rifle rounds until he drops: a big enough hit leaves nothing to fall
	for i in 20:
		if not man.alive:
			break
		man.take_hit(26.0, world.walker)
	var doll: Ragdoll = null
	for ch in world.find_children("*", "Ragdoll", true, false):
		if not had.has(ch):
			doll = ch
	if doll == null:
		print("[doll] RESULT: FAILED -- nothing fell (alive %s)" % str(man.alive if is_instance_valid(man) else false))
		world.get_tree().quit()
		return
	var worst := 0.0
	for k in was:
		if doll.bodies.has(k):
			worst = maxf(worst, (doll.bodies[k] as Node3D).global_position.distance_to(was[k]))
	print("[doll] limbs start %.3f m at most from where the figure had them" % worst)
	var y0 := {}
	for k in doll.bodies:
		y0[k] = (doll.bodies[k] as Node3D).global_position.y
	var p0: Vector3 = (doll.bodies["pelvis"] as Node3D).global_position
	var rise := 0.0
	var fastest := 0.0
	var gap := 0.0
	# each limb's joint, as it sits in what it hangs from
	var pins: Array = []
	for l in Ragdoll.POSED:
		if String(l[1]) != "" and doll.bodies.has(l[0]) and doll.bodies.has(l[1]):
			var pa: Node3D = doll.bodies[l[1]]
			pins.append([pa, doll.bodies[l[0]], pa.global_transform.affine_inverse() * (doll.bodies[l[0]] as Node3D).global_position])
	var shot_dir: Vector3 = (at - world.walker.global_position)
	shot_dir.y = 0.0
	await _rig_photo(eye, at + Vector3(0, 0.9, 0), "doll_falling")
	for i in 150:
		await world.get_tree().physics_frame
		for k in doll.bodies:
			if is_instance_valid(doll.bodies[k]):
				var sp: float = (doll.bodies[k] as RigidBody3D).linear_velocity.length()
				if sp > fastest + 1.0 and OS.has_environment("DOLL_DEBUG"):
					print("[doll] frame %d: %s at %.1f m/s, %.2f m up" % [i, k, sp,
						(doll.bodies[k] as Node3D).global_position.y - at.y])
				fastest = maxf(fastest, sp)
				if k in ["pelvis", "torso"]:
					rise = maxf(rise, (doll.bodies[k] as Node3D).global_position.y - float(y0[k]))
		for pn in pins:
			if is_instance_valid(pn[0]) and is_instance_valid(pn[1]):
				gap = maxf(gap, ((pn[0] as Node3D).global_transform * (pn[2] as Vector3)).distance_to((pn[1] as Node3D).global_position))
	var moved: Vector3 = (doll.bodies["torso"] as Node3D).global_position - p0
	moved.y = 0.0
	print("[doll] body rose %.2f m; fastest limb %.1f m/s; widest a joint opened %.3f m; chest went %.2f m, %.0f deg off the line of the shot" % [
		rise, fastest, gap, moved.length(), rad_to_deg(moved.angle_to(shot_dir))])
	var lie: Vector3 = (doll.bodies["pelvis"] as Node3D).global_position if doll.bodies.has("pelvis") else at
	await _rig_photo(lie + Vector3(1.8, 3.2, 1.8), lie, "doll_down")
	var dressed := 0
	var boxes := 0
	for k in doll.bodies:
		var b: Node = doll.bodies[k]
		if b.get_node_or_null("M") != null:
			boxes += 1
		elif b.find_children("*", "MeshInstance3D", true, false).size() > 0:
			dressed += 1
	print("[doll] %d limbs drawn as him, %d as plain boxes; missing %s" % [dressed, boxes, str(doll.lost)])
	print("[doll] RESULT: %s" % ("ok" if boxes == 0 and dressed == doll.bodies.size()
		and worst < 0.02 and rise < 0.1 and fastest < 7.0 and gap < 0.04 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --hitboxtest
## Rounds hit a man where he is drawn. Lines are aimed at the middle of every
## part of every soldier's figure, from several sides, while the fight goes
## on; each is asked of the old upright column and of the drawn limbs. And
## lines aimed a hand's width clear of him have to miss.
##   --preset=cqb:foot --hitboxtest
var _hitbox_test := false

func tick_hitbox_test() -> void:
	if not _hitbox_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_hitbox_test = false
	_run_hitbox_test()

func _run_hitbox_test() -> void:
	for i in 900:
		await world.get_tree().physics_frame
	var old_hit := 0
	var new_hit := 0
	var lines := 0
	var clear_hit := 0
	var clear_lines := 0
	var by_part := {}
	for sd in world.cqb.soldiers:
		if not is_instance_valid(sd) or not (sd as Soldier).alive:
			continue
		var man: Soldier = sd
		var fig: Pilot = man.body
		for mi in fig.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if not m.is_visible_in_tree() or fig.weapon_mount.is_ancestor_of(m):
				continue
			var part: String = String(m.get_parent().name)
			var c: Vector3 = m.global_transform * m.get_aabb().get_center()
			for a in 4:
				var dir := Vector3(cos(a * TAU / 4.0 + 0.3), 0.05, sin(a * TAU / 4.0 + 0.3)).normalized()
				var from: Vector3 = c - dir * 30.0
				var to: Vector3 = c + dir * 2.0
				lines += 1
				var o: Vector2 = Firearm.body_hit(man.global_position, man.crouching, from, to)
				var n: Vector2 = fig.bullet_hit(from, to)
				if o.x > 0.0:
					old_hit += 1
				if n.x > 0.0:
					new_hit += 1
				var e: Array = by_part.get(part, [0, 0, 0])
				e[0] += 1
				e[1] += 1 if o.x > 0.0 else 0
				e[2] += 1 if n.x > 0.0 else 0
				by_part[part] = e
		# clear of him: a line past his chest 45 cm to the side
		var chest: Vector3 = fig.torso.to_global(Vector3(0, 0.25, 0))
		for a in 4:
			var dir2 := Vector3(cos(a * TAU / 4.0), 0.0, sin(a * TAU / 4.0))
			var side := dir2.cross(Vector3.UP).normalized() * 0.45
			clear_lines += 1
			if fig.bullet_hit(chest + side - dir2 * 30.0, chest + side + dir2 * 2.0).x > 0.0:
				clear_hit += 1
	for part in by_part:
		var e: Array = by_part[part]
		print("[hitbox] %-9s %4d lines: column %3d%%, drawn limbs %3d%%" % [part, e[0],
			int(100.0 * e[1] / maxf(e[0], 1.0)), int(100.0 * e[2] / maxf(e[0], 1.0))])
	print("[hitbox] %d lines at drawn parts: column %d%%, drawn limbs %d%%; %d of %d lines 45 cm clear of the chest hit" % [
		lines, int(100.0 * old_hit / maxf(lines, 1.0)), int(100.0 * new_hit / maxf(lines, 1.0)), clear_hit, clear_lines])
	print("[hitbox] RESULT: %s" % ("ok" if lines > 0 and new_hit >= lines * 0.9 and clear_hit == 0 else "FAILED"))
	world.get_tree().quit()
#endregion


#region --floorstest
## The floors above the street: every opened building with stairs has them
## built; a man on foot walks up them to the top floor and down again; the
## lift carries him up and he walks out of it; a soldier sent to a window on
## an upper floor gets there by the stairs. --preset=cqb:foot --cqbtown=1
## --floorstest (--floorshot=DIR, windowed: pictures of the streets and from
## a window)
var _fl_test := false
var _fl_shot := ""
var _fl_sh: BuildingShell = null
var _fl_bench_only := false

## What a man walking and a round flying cost against the town's obstacle
## field: `Obstacles.blocks` at the feet of men in the streets and the
## buildings, and `segment` along lines of sight at chest height.
func _fl_bench() -> void:
	var ts: TownSet = null
	for t in TownSet.live:
		ts = t
	if ts == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pts: Array = []
	for i in 3000:
		var x: float = ts.centre.x + rng.randf_range(-110.0, 110.0)
		var z: float = ts.centre.y + rng.randf_range(-110.0, 110.0)
		var y: float = Sim.height_at(x, z) + (rng.randf_range(0.0, 14.0) if i % 3 == 0 else 0.1)
		pts.append(Vector3(x, y, z))
	var t0: int = Time.get_ticks_usec()
	var hits := 0
	for p in pts:
		if Obstacles.blocks(p, 0.36) >= 0:
			hits += 1
	var t1: int = Time.get_ticks_usec()
	var segs := 0
	for i in 600:
		var a: Vector3 = pts[i]
		var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var b: Vector3 = a + dir * rng.randf_range(20.0, 120.0)
		if Obstacles.segment(a + Vector3(0, 1.4, 0), b + Vector3(0, 1.4, 0)) < 1.0:
			segs += 1
	var t2: int = Time.get_ticks_usec()
	var biggest := 0
	var total := 0
	var cells := 0
	for k in Obstacles._cells:
		var n: int = (Obstacles._cells[k] as PackedInt32Array).size()
		if absf(float(int(k / 16777216.0)) * Obstacles.CELL - ts.centre.x) < 140.0:
			biggest = maxi(biggest, n)
			total += n
			cells += 1
	print("[floors] bench: blocks %.2f us each (%d of 3000 blocked), segment %.1f us each (%d of 600 stopped); town cells %d, %.0f boxes a cell on average, %d at most" % [
		float(t1 - t0) / 3000.0, hits, float(t2 - t1) / 600.0, segs, cells,
		float(total) / maxf(1.0, float(cells)), biggest])

#region flinch
## --flinchtest (--flinchshot=DIR, windowed): a man hit by a round is thrown
## by it the way it was going and comes back; a blast close by shoves him;
## the player's view is knocked off by a hit and comes back to where it was.
var _fh_test := false

func tick_flinch_test() -> void:
	if not _fh_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_fh_test = false
	_run_flinch_test()

func _run_flinch_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive() and is_instance_valid((sd as Soldier).body):
			man = sd
			break
	if man == null:
		print("[flinch] RESULT: SKIPPED -- no soldier")
		world.get_tree().quit()
		return
	man.health = 10000.0
	CqbMatch.scripted = true
	# a round into his chest from in front of him
	var fwd: Vector3 = -man.global_transform.basis.z
	var chest: Vector3 = man.global_position + Vector3(0, 1.25, 0)
	var from: Vector3 = chest + fwd * 30.0
	var hit: Vector2 = man.bullet_hit(from, chest - fwd * 2.0)
	var tor0: Basis = man.body.torso.transform.basis
	var gun0: Vector3 = man.body.weapon_mount.position if is_instance_valid(man.body.weapon_mount) else Vector3.ZERO
	if hit.x > 0.0:
		man.take_hit(30.0, world.walker)
	var peak := 0.0
	var gun_peak := 0.0
	var back_by := -1.0

	for k in 90:
		await world.get_tree().physics_frame
		if not is_instance_valid(man):
			break
		var dev: float = man.body._fl.length()
		peak = maxf(peak, dev)
		if is_instance_valid(man.body.weapon_mount):
			gun_peak = maxf(gun_peak, man.body.weapon_mount.position.distance_to(gun0))
		if k == 6 and _fl_shot != "":
			await _fl_photo("flinch_hit", man.global_position + man.global_transform.basis.x * 3.5
				+ Vector3(0, 1.4, 0), man.global_position + Vector3(0, 1.0, 0))

		if dev < 0.01 and peak > 0.05 and back_by < 0.0:
			back_by = float(k) / float(Engine.physics_ticks_per_second)
	print("[flinch] a round in the chest (hit %s): chest thrown %.2f rad at most, the weapon %.2f m, settled after %.2f s; the chest pitched %s" % [
		str(hit), peak, gun_peak, back_by, "back" if man.body._fl_v.x >= -100.0 and tor0 != null else "?"])
	if hit.x <= 0.0:
		bad.append("the round missed him")
	elif peak < 0.08:
		bad.append("no flinch from a round in the chest")
	elif back_by < 0.0:
		bad.append("the flinch never settled")
	# a blast four metres off
	var p0: Vector3 = man.global_position
	var at: Vector3 = p0 + man.global_transform.basis.x * 4.0 + Vector3(0, 0.3, 0)
	Effects._blast_infantry(world, at, 5.0)
	var moved := 0.0
	var peak2 := 0.0
	for k in 40:
		await world.get_tree().physics_frame
		if not is_instance_valid(man):
			break
		peak2 = maxf(peak2, man.body._fl.length())
		moved = maxf(moved, Vector2(man.global_position.x - p0.x, man.global_position.z - p0.z).length())
		if k == 5 and _fl_shot != "":
			await _fl_photo("flinch_blast", man.global_position - man.global_transform.basis.z * 4.0
				+ Vector3(0, 1.4, 0), man.global_position + Vector3(0, 1.0, 0))
	print("[flinch] a blast 4 m off: thrown %.2f rad, shoved %.2f m" % [peak2, moved])
	if peak2 < 0.08:
		bad.append("no flinch from a blast beside him")
	if moved < 0.2:
		bad.append("a blast beside him did not move him")
	# the player, hit from in front
	var w: Walker = world.walker
	w.health = 10000.0
	var wc: Vector3 = w.global_position + Vector3(0, 1.25, 0)
	var wf: Vector3 = -w.global_transform.basis.z
	var wh: Vector2 = w.bullet_hit(wc + wf * 30.0, wc - wf * 2.0)
	if wh.x > 0.0:
		w.take_hit(30.0, man)
	var jp := 0.0
	var jb := -1.0
	for k in 90:
		await world.get_tree().physics_frame
		jp = maxf(jp, w._jolt.length())
		if jp > 0.01 and w._jolt.length() < 0.002 and jb < 0.0:
			jb = float(k) / float(Engine.physics_ticks_per_second)
	print("[flinch] the player hit (%s): view knocked %.3f rad, back after %.2f s" % [str(wh), jp, jb])
	if wh.x > 0.0 and jp < 0.02:
		bad.append("the player's view did not move when he was hit")
	print("[flinch] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region knife
## --knifetest (--knifeshot=DIR): the player's knife kills a man from behind and
## wounds one from in front; a soldier with the player in reach uses his.
var _kn_test := false

func tick_knife_test() -> void:
	if not _kn_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_kn_test = false
	_run_knife_test()

## Stand `man` in front of the player, `gap` metres off, facing away or not.
func _kn_place(man: Soldier, gap: float, away: bool) -> void:
	var w: Walker = world.walker
	var fwd := Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
	var p: Vector3 = w.global_position + fwd * gap
	man.global_position = Vector3(p.x, w.global_position.y, p.z)
	man.yaw = w.yaw if away else w.yaw + PI
	man.health = 100.0
	man.armour = 0.0
	man.vel = Vector3.ZERO

func _run_knife_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var w: Walker = world.walker
	w.health = 10000.0
	var foes: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive() and (sd as Soldier).team != w.side:
			foes.append(sd)
	if foes.size() < 3:
		print("[knife] RESULT: SKIPPED -- %d of the other side" % foes.size())
		world.get_tree().quit()
		return
	# 1: from behind
	var a: Soldier = foes[0]
	_kn_place(a, 1.3, true)
	a.set_process(false)
	await world.get_tree().physics_frame
	w._melee_t = 0.0
	w.melee_landed = false
	for k in 40:
		await world.get_tree().physics_frame
		if k == 12 and _fl_shot != "":
			await _fl_photo("knife_back", w.global_position + Vector3(0, 1.6, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(2.6, 0.2, -0.8), w.global_position + Vector3(0, 1.1, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(0, 0, -0.8))
	var a_dead: bool = not is_instance_valid(a) or not a.is_alive()
	print("[knife] the player, from behind at 1.3 m: %s" % ("killed him" if a_dead else "he has %.0f left" % a.health))
	if not a_dead:
		bad.append("a stab in the back did not kill")
	# 2: from in front
	var b: Soldier = foes[1]
	_kn_place(b, 1.3, false)
	b.set_process(false)
	await world.get_tree().physics_frame
	w._melee_t = 0.0
	w.melee_landed = false
	var peak := 0.0
	for k in 40:
		await world.get_tree().physics_frame
		if is_instance_valid(b):
			peak = maxf(peak, b.body._fl.length())
	var b_left: float = b.health if is_instance_valid(b) and b.is_alive() else 0.0
	print("[knife] the player, from in front: %.0f of 100 left, thrown %.2f rad" % [b_left, peak])
	if b_left > 60.0 and is_instance_valid(b) and b.is_alive():
		bad.append("a stab from the front hardly hurt")
	if is_instance_valid(b):
		b.set_process(true)
	# 3: a soldier with the player in reach
	var c: Soldier = foes[2]
	_kn_place(c, 1.2, false)
	c.target = w
	c.state = Soldier.FIGHT
	var h0: float = w.health
	var stabbed := false
	for k in 120:
		await world.get_tree().physics_frame
		if not is_instance_valid(c):
			break
		if c._melee_t >= 0.0:
			stabbed = true
		if k == 20 and _fl_shot != "" and stabbed:
			await _fl_photo("knife_ai", w.global_position + Vector3(0, 1.7, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(2.4, 0.2, -0.6), w.global_position + Vector3(0, 1.1, 0)
				+ Basis(Vector3.UP, w.yaw) * Vector3(0, 0, -0.6))
	print("[knife] a soldier with the player in reach: %s; the player lost %.0f" % [
		"stabbed" if stabbed else "did not use his knife", h0 - w.health])
	if not stabbed:
		bad.append("a soldier in arm's reach did not use his knife")
	elif h0 - w.health < 15.0:
		# what reaches the player is scaled by his armour (`_through_armour`)
		bad.append("the soldier's stab did not hurt the player")
	print("[knife] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region gundeath
## --gundeath: the man left standing in the street while the player is on a
## gunship's guns is killed (and then, a second time, simply goes): either
## way the player comes back on foot in the town, not in the aircraft parked
## at the start of the match.
var _gd_test := false

func tick_gundeath_test() -> void:
	if not _gd_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_gd_test = false
	_run_gundeath_test()

func _gd_check(tag: String, bad: Array) -> void:
	var w: Walker = world.walker
	# up and well, and the deploy screen up over him as after any death
	var ok: bool = world.on_foot and is_instance_valid(w) and not w.dead \
		and not is_instance_valid(world.crew.station_walker)
	if is_instance_valid(w):
		print("[gundeath]   dead %s visible %s processing %s deploy screen %s, the parked aircraft is %s" % [
			w.dead, w.visible, w.is_processing(),
			is_instance_valid(world.deploy_ui) and world.deploy_ui.visible,
			"the player" if world.player == world.cqb_parked and not world.on_foot else "not in use"])
	var near: float = -1.0
	if is_instance_valid(w):
		near = Vector2(w.global_position.x - world.cqb.centre.x, w.global_position.z - world.cqb.centre.y).length()
	print("[gundeath] %s: on foot %s, man %s, %.0f m from the middle of town, gunship %s, view %s" % [
		tag, world.on_foot, "alive" if ok else "NOT BACK", near,
		"up" if is_instance_valid(world.called_gunship) else "gone",
		"his" if is_instance_valid(w) and is_instance_valid(w.cam) and w.cam.current else "NOT his"])
	if not ok or near > 400.0:
		bad.append("%s: not back on foot in the town" % tag)

func _gd_board() -> bool:
	var c3 := Vector3(world.cqb.centre.x, 0.0, world.cqb.centre.y)
	c3.y = Sim.height_at(c3.x, c3.z)
	if not world.street_fight.cqb_gunship(c3, "ac130"):
		return false
	var t0 := Time.get_ticks_msec()
	while not is_instance_valid(world.crew.station_walker) and Time.get_ticks_msec() - t0 < 90000:
		await world.get_tree().physics_frame
	return is_instance_valid(world.crew.station_walker)

func _run_gundeath_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	# 1: killed at the guns' foot
	if not await _gd_board():
		print("[gundeath] RESULT: SKIPPED -- never got on the guns")
		world.get_tree().quit()
		return
	(world.crew.station_walker as Walker).take_hit(100000.0, null)
	for k in Engine.physics_ticks_per_second * 6:
		await world.get_tree().physics_frame
	_gd_check("killed while on the guns", bad)
	# 2: gone, without a death
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	if await _gd_board():
		var sw: Node = world.crew.station_walker
		sw.queue_free()
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
		_gd_check("gone while on the guns", bad)
	else:
		bad.append("could not get on the guns a second time")
	print("[gundeath] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ragshot
## --ragshot: a body already down is moved by a round through it and thrown
## by a blast beside it.
var _rs_test := false

func tick_ragshot_test() -> void:
	if not _rs_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_rs_test = false
	_run_ragshot_test()

func _rs_core(rd: Ragdoll) -> RigidBody3D:
	return rd.bodies.get("torso", rd.bodies.get("pelvis", null))

func _run_ragshot_test() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var man: Soldier = null
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			man = sd
			break
	if man == null:
		print("[ragshot] RESULT: SKIPPED -- no soldier")
		world.get_tree().quit()
		return
	var n0: int = Ragdoll.live.size()
	var other_side: int = 1 - man.team
	# a round, so he falls whole
	var chest: Vector3 = man.global_position + Vector3(0, 1.2, 0)
	var fwd: Vector3 = -man.global_transform.basis.z
	man.armour = 0.0
	man.health = 50.0
	man.bullet_hit(chest + fwd * 20.0, chest - fwd * 2.0)
	man.take_hit(60.0, world.walker)
	for k in Engine.physics_ticks_per_second * 3:
		await world.get_tree().physics_frame
	if Ragdoll.live.size() <= n0:
		print("[ragshot] RESULT: SKIPPED -- no body left")
		world.get_tree().quit()
		return
	var rd: Ragdoll = Ragdoll.live[Ragdoll.live.size() - 1]
	var core: RigidBody3D = _rs_core(rd)
	var p0: Vector3 = core.global_position
	# a round through the middle of him, from up and to the side
	var t := Tracer.new()
	t.small = true
	t.team = other_side
	t.dmg = 35.0
	var src: Vector3 = p0 + Vector3(-6.0, 4.0, 0.0)
	t.vel = (p0 - src).normalized() * 900.0
	world.add_child(t)
	t.global_position = src
	var peak := 0.0
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(core):
			peak = maxf(peak, core.linear_velocity.length())
	var moved: float = core.global_position.distance_to(p0) if is_instance_valid(core) else 0.0
	print("[ragshot] a round through the body: chest up to %.2f m/s, moved %.2f m" % [peak, moved])
	if peak < 0.3:
		bad.append("a round through a body did not move it")
	# a blast three metres off
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	var p1: Vector3 = core.global_position
	Effects._blast_infantry(world, p1 + Vector3(3.0, 0.3, 0.0), 6.0)
	var peak2 := 0.0
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
		if is_instance_valid(core):
			peak2 = maxf(peak2, core.linear_velocity.length())
	var moved2: float = core.global_position.distance_to(p1) if is_instance_valid(core) else 0.0
	print("[ragshot] a blast 3 m off: chest up to %.2f m/s, thrown %.2f m" % [peak2, moved2])
	if moved2 < 0.5:
		bad.append("a blast beside a body did not throw it")
	# a burst into him as he lies: fifteen rounds in half a second, on every
	# limb, and he must neither whirl nor be flung, and must come to rest
	for i in 150:
		await world.get_tree().physics_frame
	var rb: Ragdoll = null
	for x in Ragdoll.live:
		if is_instance_valid(x):
			rb = x
	var spin := 0.0
	# spin held, not a step's knock against the ground: the fastest any limb
	# turns on average over a sixth of a second
	var spin_win: Dictionary = {}
	var fast := 0.0
	var still_at := -1.0
	if rb != null:
		var limbs: Array = rb.bodies.keys()
		for f in 300:
			if f < 30 and f % 2 == 0 :
				var k: String = String(limbs[(f >> 1) % limbs.size()])
				var lb: RigidBody3D = rb.bodies[k]
				if is_instance_valid(lb):
					rb.struck(k, lb.global_position + Vector3(0.03, 0.05, 0.0), Vector3(1, -0.2, 0.3), 35.0)
			await world.get_tree().physics_frame
			var top := 0.0
			for k2 in rb.bodies:
				var o: RigidBody3D = rb.bodies[k2]
				if is_instance_valid(o):
					var win: Array = spin_win.get(k2, [])
					win.append(o.angular_velocity.length())
					if win.size() > 10:
						win.pop_front()
					spin_win[k2] = win
					if win.size() == 10:
						var sum := 0.0
						for v in win:
							sum += float(v)
						spin = maxf(spin, sum / 10.0)
					fast = maxf(fast, o.linear_velocity.length())
					top = maxf(top, o.linear_velocity.length())
			if f > 30 and still_at < 0.0 and top < 0.4:
				still_at = (f - 30) / 60.0
	print("[ragshot] a burst of 15: fastest limb %.2f m/s, held spin up to %.1f rad/s, at rest %s" % [fast, spin,
		"%.1f s after" % still_at if still_at >= 0.0 else "NEVER"])
	if fast > 9.5 or spin > 10.0:
		bad.append("a burst flung or spun the body")
	if still_at < 0.0:
		bad.append("the body did not come to rest after a burst")
	print("[ragshot] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ragpop
## --ragpop: bodies thrown into the air with nothing gone off. Men killed
## with an arm inside a parked car's box, a man killed standing on a body,
## and a body already lying where a car's box is put down as the player comes
## near. None of them may go up. (`--ragpop=base` without the fix.)
var _rag_pop := false

func tick_rag_pop() -> void:
	if not _rag_pop or not is_instance_valid(world.cqb):
		return
	_rag_pop = false
	_run_rag_pop()

func _rp_kill(man: Soldier, at: Vector3, fwd: Vector3) -> Ragdoll:
	man.global_position = at
	await world.get_tree().physics_frame
	man.global_position = at
	var n0: int = Ragdoll.live.size()
	var chest: Vector3 = at + Vector3(0, 1.2, 0)
	man.armour = 0.0
	man.health = 30.0
	man.bullet_hit(chest - fwd * 20.0, chest + fwd * 2.0)
	man.take_hit(35.0, world.walker)
	await world.get_tree().physics_frame
	for j in range(n0, Ragdoll.live.size()):
		if is_instance_valid(Ragdoll.live[j]):
			return Ragdoll.live[j]
	return null

## How far up any limb of `rd` goes over `secs`, and its fastest climb.
func _rp_watch(rd: Ragdoll, secs: float) -> Vector2:
	var start := {}
	for k in rd.bodies:
		start[k] = (rd.bodies[k] as Node3D).global_position.y
	var rise := 0.0
	var climb := 0.0
	for f in int(secs * Engine.physics_ticks_per_second):
		await world.get_tree().physics_frame
		if not is_instance_valid(rd):
			break
		for k in rd.bodies:
			var b: RigidBody3D = rd.bodies[k]
			if is_instance_valid(b):
				rise = maxf(rise, b.global_position.y - float(start[k]))
				climb = maxf(climb, b.linear_velocity.y)
	return Vector2(rise, climb)

func _run_rag_pop() -> void:
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var men: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			men.append(sd)
	var cars: Array = []
	for ts in TownSet.live:
		for pr in (ts as TownSet).props:
			if String(pr[0]) == "car":
				cars.append(pr)
	print("[ragpop] %d men, %d cars%s" % [men.size(), cars.size(), " (without the fix)" if Ragdoll.no_unstick else ""])
	var bad: Array = []
	var worst := Vector2.ZERO
	var mi := 0
	# 1: killed against a car, his arm in its box, falling away from it and into it
	for ci in mini(3, cars.size()):
		var pr: Array = cars[ci]
		var at: Vector3 = pr[1]
		var side := Basis(Vector3.UP, float(pr[2])).x
		world.obstacles.pin(at)
		var foot := at + side * 0.95
		foot.y = Sim.height_at(foot.x, foot.z)
		var rd: Ragdoll = await _rp_kill(men[mi], foot, -side if ci % 2 else side)
		mi += 1
		if rd == null:
			continue
		var w: Vector2 = await _rp_watch(rd, 3.0)
		print("[ragpop] against car %d: up %.2f m, climbing at most %.1f m/s" % [ci, w.x, w.y])
		worst = Vector2(maxf(worst.x, w.x), maxf(worst.y, w.y))
	# 2: killed standing on a body
	var under: Ragdoll = await _rp_kill(men[mi], _rp_open(), Vector3.FORWARD)
	mi += 1
	for f in 180:
		await world.get_tree().physics_frame
	if under != null:
		var core: Node3D = under.bodies.get("pelvis", under.bodies.get("torso"))
		var p: Vector3 = core.global_position
		var on: Ragdoll = await _rp_kill(men[mi], Vector3(p.x, Sim.height_at(p.x, p.z), p.z), Vector3.RIGHT)
		mi += 1
		if on != null:
			var w2: Vector2 = await _rp_watch(on, 3.0)
			var w3: Vector2 = await _rp_watch(under, 0.1)
			print("[ragpop] on another body: up %.2f m, climbing at most %.1f m/s" % [w2.x, w2.y])
			worst = Vector2(maxf(worst.x, w2.x), maxf(worst.y, maxf(w2.y, w3.y)))
	# 3: a body lying where a car's box comes down as the viewer comes near
	for ci in range(3, mini(6, cars.size())):
		var pr2: Array = cars[ci]
		var at2: Vector3 = pr2[1]
		world.obstacles.pin(at2 + Vector3(3000, 0, 3000))
		await world.get_tree().physics_frame
		var foot2 := at2 + Basis(Vector3.UP, float(pr2[2])).x * 0.6
		foot2.y = Sim.height_at(foot2.x, foot2.z)
		var rd3: Ragdoll = await _rp_kill(men[mi], foot2, Vector3.FORWARD)
		mi += 1
		if rd3 == null:
			continue
		for f in 150:
			await world.get_tree().physics_frame
		world.obstacles.pin(at2)
		var w4: Vector2 = await _rp_watch(rd3, 3.0)
		print("[ragpop] car's box put down round a body: up %.2f m, climbing at most %.1f m/s" % [w4.x, w4.y])
		worst = Vector2(maxf(worst.x, w4.x), maxf(worst.y, w4.y))
	world.obstacles.unpin()
	if worst.x > 0.6:
		bad.append("a body went %.2f m up" % worst.x)
	if worst.y > 4.0:
		bad.append("a limb climbed at %.1f m/s" % worst.y)
	print("[ragpop] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## Open ground in town, nothing standing on it.
func _rp_open() -> Vector3:
	var c: Vector2 = world.cqb.centre
	for i in 400:
		var x: float = c.x + randf_range(-80, 80)
		var z: float = c.y + randf_range(-80, 80)
		var g: float = Sim.height_at(x, z)
		if Obstacles.blocks(Vector3(x, g + 0.5, z), 2.5) < 0 and Obstacles.floor_under(x, z, g + 3.0) <= g + 0.05:
			return Vector3(x, g, z)
	return Vector3(c.x, Sim.height_at(c.x, c.y), c.y)
#endregion

#region ragstress
## --ragstress: a dozen men killed every way a man is killed in the street --
## light rounds and heavy, from every side, some on the storeys of buildings --
## then shot again as they lie, in bursts, and blasts let off beside some.
## No limb may whirl, none be flung, and none go into the floor or the ground.
var _rag_stress := false

func tick_rag_stress() -> void:
	if not _rag_stress or not is_instance_valid(world.cqb):
		return
	_rag_stress = false
	_run_rag_stress()

## A storey's floor somewhere in town: where a floor is well over the ground.
func _rs_storeys(n: int) -> Array:
	var out: Array = []
	var c: Vector2 = world.cqb.centre
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4000:
		if out.size() >= n:
			break
		var x: float = c.x + rng.randf_range(-260, 260)
		var z: float = c.y + rng.randf_range(-260, 260)
		var g: float = Sim.height_at(x, z)
		var fl: float = Obstacles.floor_under(x, z, g + 7.5)
		if fl > g + 2.5 and fl < g + 7.5:
			# and the floor goes on a metre and a half every way
			var whole := true
			for d in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				if absf(Obstacles.floor_under(x + d.x, z + d.y, fl + 0.5) - fl) > 0.05:
					whole = false
			if whole:
				out.append(Vector3(x, fl, z))
	return out

func _run_rag_stress() -> void:
	var bad: Array = []
	for k in 180:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var men: Array = []
	for sd in world.cqb.soldiers:
		if is_instance_valid(sd) and (sd as Soldier).is_alive():
			men.append(sd)
		if men.size() >= 12:
			break
	var up: Array = _rs_storeys(4)
	print("[ragstress] %d men, %d of them put on a storey" % [men.size(), up.size()])
	var amounts := [35.0, 60.0, 120.0, 240.0]
	var n0: int = Ragdoll.live.size()
	for i in men.size():
		var man: Soldier = men[i]
		if i < up.size():
			man.global_position = up[i]
			for f in 3:
				await world.get_tree().physics_frame
		var ang: float = TAU * float(i) / men.size()
		var fwd := Vector3(sin(ang), 0.0, cos(ang))
		var chest: Vector3 = man.global_position + Vector3(0, 1.2 if i % 3 else 0.5, 0)
		man.armour = 0.0
		man.health = 30.0
		man.bullet_hit(chest - fwd * 20.0, chest + fwd * 2.0)
		man.take_hit(float(amounts[i % amounts.size()]), world.walker)
	await world.get_tree().physics_frame
	var rags: Array = []
	for j in range(n0, Ragdoll.live.size()):
		var r: Ragdoll = Ragdoll.live[j]
		if is_instance_valid(r):
			rags.append(r)
	print("[ragstress] %d bodies" % rags.size())
	var spin := 0.0
	var spin_where := ""
	# after he is down: what shots and blasts into the body do
	var spin_late := 0.0
	# thrown by a blast: a fall again
	var spin_blast := 0.0
	var spin_log: Dictionary = {}
	var fast := 0.0
	var sunk := 0.0
	var sunk_where := ""
	var wins: Dictionary = {}
	var frames: int = Engine.physics_ticks_per_second * 9
	for f in frames:
		# at three seconds a burst into each, at five a blast by every third
		# at seven, real rounds: a rifle burst into each from wherever, and a
		# shotgun's eight pellets at once into every other one
		if f >= 420 and f < 450 and f % 3 == 0:
			for ri in rags.size():
				var r5: Ragdoll = rags[ri]
				if is_instance_valid(r5):
					var c5: RigidBody3D = _rs_core(r5)
					if c5 != null:
						var n_r: int = 8 if (ri % 2 == 0 and f == 420) else 1
						for pi in n_r:
							var src5: Vector3 = c5.global_position + Vector3(randf_range(-8, 8), randf_range(1.0, 5.0), randf_range(-8, 8))
							var t5 := Tracer.new()
							t5.small = true
							t5.team = 0 if f % 6 == 0 else 1
							t5.dmg = 35.0
							t5.vel = (c5.global_position + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) - src5).normalized() * 900.0
							world.add_child(t5)
							t5.global_position = src5
		if f >= 180 and f < 210 and f % 2 == 0:
			for r in rags:
				if is_instance_valid(r):
					var ks: Array = (r as Ragdoll).bodies.keys()
					var k: String = String(ks[(f >> 1) % ks.size()])
					var lb: RigidBody3D = r.bodies[k]
					if is_instance_valid(lb):
						r.struck(k, lb.global_position + Vector3(0.04, 0.06, 0.0), Vector3(randf_range(-1, 1), -0.3, randf_range(-1, 1)), 60.0)
		if f == 300:
			for ri in rags.size():
				var r2: Ragdoll = rags[ri]
				if ri % 3 == 0 and is_instance_valid(r2):
					var c2: RigidBody3D = _rs_core(r2)
					if c2 != null:
						Ragdoll.blast(c2.global_position + Vector3(2.0, 0.3, 1.0), 8.0)
		await world.get_tree().physics_frame
		for ri in rags.size():
			var r3: Ragdoll = rags[ri]
			if not is_instance_valid(r3):
				continue
			for k3 in r3.bodies:
				var o: RigidBody3D = r3.bodies[k3]
				if not is_instance_valid(o):
					continue
				var key: String = "%d:%s" % [ri, k3]
				var w3: Array = wins.get(key, [])
				w3.append(o.angular_velocity.length())
				if w3.size() > 10:
					w3.pop_front()
				wins[key] = w3
				if w3.size() == 10:
					var sum := 0.0
					for v in w3:
						sum += float(v)
					if f >= 150 and (f < 300 or f >= 420):
						spin_late = maxf(spin_late, sum / 10.0)
					elif f >= 300 and f < 420:
						spin_blast = maxf(spin_blast, sum / 10.0)
					if sum / 10.0 > spin:
						spin = sum / 10.0
						spin_where = "body %d %s at %.2f s (amount %.0f%s)" % [ri, k3, float(f) / 60.0,
							float(amounts[ri % amounts.size()]), ", storey" if ri < up.size() else ""]
					if sum / 10.0 > 10.0:
						var band: int = f >> 5
						if not spin_log.has("%d:%d" % [ri, band]):
							spin_log["%d:%d" % [ri, band]] = true
							print("[ragstress]   whirl: %s" % spin_where if sum / 10.0 >= spin else "[ragstress]   whirl: body %d %s %.1f at %.2f s" % [ri, k3, sum / 10.0, float(f) / 60.0])
				fast = maxf(fast, o.linear_velocity.length())
				var q: Vector3 = o.global_position
				var under: float = Ragdoll._under(q.x, q.z, q.y + 1.0)
				# its middle under the floor by more than half a limb is in it
				if under - q.y > sunk and f > 20:
					sunk = under - q.y
					sunk_where = "body %d %s%s, %.2f m under at %.1f s" % [ri, k3,
						" (on a storey)" if ri < up.size() else "", sunk, float(f) / 60.0]
	print("[ragstress] fastest limb %.2f m/s, held spin up to %.1f rad/s: %s" % [fast, spin, spin_where])
	print("[ragstress] once down: shot into, held spin up to %.1f rad/s; thrown by a blast, %.1f" % [spin_late, spin_blast])
	print("[ragstress] deepest any limb went into what is under it: %s" % (sunk_where if sunk > 0.0 else "never"))
	var still := 0
	for r4 in rags:
		if not is_instance_valid(r4):
			continue
		var rest := true
		for k4 in r4.bodies:
			var o4: RigidBody3D = r4.bodies[k4]
			if is_instance_valid(o4) and o4.linear_velocity.length() > 0.4:
				rest = false
		if rest:
			still += 1
	print("[ragstress] %d of %d at rest at the end" % [still, rags.size()])
	if fast > 12.0:
		bad.append("a limb was flung at %.1f m/s" % fast)
	# Going down an arm slaps the ground and the hips roll over at ten or so;
	# out of control was twenty-four to forty. Lying there, shot or thrown,
	# less.
	if spin > 14.0:
		bad.append("a limb whirled at %.1f rad/s as he fell" % spin)
	if spin_late > 10.0:
		bad.append("a limb whirled at %.1f rad/s under shots" % spin_late)
	if spin_blast > 14.0:
		bad.append("a limb whirled at %.1f rad/s thrown by a blast" % spin_blast)
	if sunk > 0.35:
		bad.append("a body went into the floor: " + sunk_where)
	if still < rags.size() - 1:
		bad.append("only %d of %d bodies came to rest" % [still, rags.size()])
	print("[ragstress] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region binotest
## --binotest: B on foot puts the binoculars up and they stay up, and no key
## a man on foot uses does two things on foot.
var _bino_test := false

func tick_bino_test() -> void:
	if not _bino_test or not is_instance_valid(world.walker) or not is_instance_valid(world.walker.body):
		return
	_bino_test = false
	_run_bino_test()

func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await world.get_tree().physics_frame

func _run_bino_test() -> void:
	var bad: Array = []
	for i in 90:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	await _press(KEY_B)
	for i in 40:
		await world.get_tree().physics_frame
	print("[bino] after B: binos %s, glass %.2f, knife %s" % [w.binos, w._bino, "swinging" if w._melee_t >= 0.0 else "still"])
	if not w.binos or w._bino < 0.9:
		bad.append("B did not put the binoculars up")
	await _press(KEY_B)
	for i in 40:
		await world.get_tree().physics_frame
	if w.binos:
		bad.append("B again did not put them down")
	# the knife on its own key, and the binoculars left alone by it
	await _press(KEY_T)
	for i in 3:
		await world.get_tree().physics_frame
	print("[bino] after T: knife %s, binos %s" % ["swinging" if w._melee_t >= 0.0 or w.melee_landed else "still", w.binos])
	if w.binos:
		bad.append("the knife key put the binoculars up")
	# no two of the things done on foot on one key
	var foot := [&"bay", &"melee", &"grenade", &"flashbang", &"pickup", &"prone", &"crouch",
		&"reload", &"fire_mode", &"camera", &"interact"]
	var seen := {}
	for act in foot:
		if not InputMap.has_action(act):
			continue
		for ev in InputMap.action_get_events(act):
			if ev is InputEventKey:
				var kc: int = (ev as InputEventKey).keycode
				if kc == 0:
					kc = (ev as InputEventKey).physical_keycode
				if seen.has(kc):
					bad.append("%s and %s are both on %s" % [seen[kc], act, OS.get_keycode_string(kc)])
				seen[kc] = act
	print("[bino] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region deployhold
## --deployhold: pausing and resuming in the fight never puts the deploy
## (loadout) screen up over a man who is already in it.
var _dh_test := false

func tick_deployhold_test() -> void:
	if not _dh_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_dh_test = false
	_run_deployhold_test()

func _run_deployhold_test() -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	if not is_instance_valid(world.deploy_ui):
		world.deploy_ui = DeployMenu.new()
		world.menu.get_parent().add_child(world.deploy_ui)
	world.deploy_ui.visible = false
	var ctl = world.controls
	# 1: left set from a deploy screen that was up at some earlier pause
	ctl._deploy_held = true
	ctl.deploy_yield(true)
	ctl.deploy_yield(false)
	print("[deployhold] in the fight, held left over: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if world.deploy_ui.visible:
		bad.append("the loadout screen came back up over a man in the fight")
	# 2: up when paused, and the man went in before the resume
	world.deploy_ui.visible = true
	ctl.deploy_yield(true)
	world.walker.shelter(false)
	world.walker.set_physics_process(true)
	ctl.deploy_yield(false)
	print("[deployhold] gone in under the pause: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if world.deploy_ui.visible:
		bad.append("the loadout screen came back up after he had gone in")
	# 3: still waiting to go in: it comes back
	world.walker.shelter(true)
	world.walker.set_physics_process(false)
	world.deploy_ui.visible = true
	ctl.deploy_yield(true)
	ctl.deploy_yield(false)
	print("[deployhold] still waiting: screen %s" % ("UP" if world.deploy_ui.visible else "shut"))
	if not world.deploy_ui.visible:
		bad.append("the deploy screen did not come back for a man still waiting")
	world.deploy_ui.visible = false
	print("[deployhold] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region ridedeath
## --ridedeath: killed in a street fight while the view rides one of his own
## rounds, the view comes back to him going down -- not to the chase camera,
## sitting on whatever aeroplane is parked at the field.
var _ride_death := false

func tick_ride_death() -> void:
	if not _ride_death or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_ride_death = false
	_run_ride_death()

func _run_ride_death() -> void:
	for k in 180:
		await world.get_tree().physics_frame
	var w: Walker = world.walker
	var t := Tracer.new()
	t.small = true
	t.team = 0
	t.dmg = 35.0
	t.vel = Vector3(0, 0.2, -1).normalized() * 300.0
	t.life = 3.0
	world.add_child(t)
	t.global_position = w.global_position + Vector3(0, 30.0, 0)
	world._ride(t)
	for k in 10:
		await world.get_tree().physics_frame
	var riding: bool = world.get_viewport().get_camera_3d() == world.cam
	w.take_hit(500.0, null)
	var cams: Dictionary = {}
	for k in 400:
		await world.get_tree().physics_frame
		var c: Camera3D = world.get_viewport().get_camera_3d()
		var who: String = "his own" if c == w.cam else ("the chase camera" if c == world.cam else str(c))
		cams[who] = true
	var last: Camera3D = world.get_viewport().get_camera_3d()
	var subj: Variant = world.cam.get("target")
	print("[ridedeath] riding the round: %s; killed; cameras since: %s; at the end: %s (chase camera on %s)" % [
		riding, ", ".join(cams.keys()), "his own" if last == w.cam else str(last), str(subj)])
	var ok: bool = riding and last == w.cam
	print("[ridedeath] RESULT: %s" % ("ok" if ok else "FAILED -- the view did not come back to him"))
	world.get_tree().quit()
#endregion

#region glass
## --glasstest: windows are shot out -- a car's screen and its side windows,
## a lorry's, and the windows of the floors over the ground floor -- and no
## window upstairs has a wall inside standing across it.
var _glass_test := false

func tick_glass_test() -> void:
	if not _glass_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_glass_test = false
	_run_glass_test()

## Fire a round square through pane `p`, from outside it; did it break?
func _gt_shoot(p: Array) -> bool:
	var node: Node = p[0]
	var c: Vector3 = p[1]
	var n: Vector3 = _gt_out(p)
	var src: Vector3 = c + n * 12.0
	world.obstacles.pin(c)
	var t := Tracer.new()
	t.small = true
	t.team = 1
	t.dmg = 35.0
	t.vel = (c - src).normalized() * 900.0
	world.add_child(t)
	t.global_position = src
	for k in 30:
		await world.get_tree().physics_frame
	return not is_instance_valid(node) or (node as Node).is_queued_for_deletion()

## Pane `p`'s normal, turned out of what it is in: away from the middle of
## the vehicle, or of the building.
func _gt_out(p: Array) -> Vector3:
	var n: Vector3 = p[2]
	var c: Vector3 = p[1]
	var par: Node3D = (p[0] as Node).get_parent() as Node3D
	var mid: Vector3 = par.global_position
	var sh := par.get_parent() as BuildingShell
	if sh != null:
		mid = sh.frame.origin
	var flat := Vector3(c.x - mid.x, 0.0, c.z - mid.z)
	return n if n.dot(flat) >= 0.0 else -n

func _run_glass_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var cars: Array = []
	var lorries: Array = []
	var upstairs: Array = []
	var ground := 0
	for p in TownSet.panes:
		if not is_instance_valid(p[0]):
			continue
		var par: Node = (p[0] as Node).get_parent()
		if (p as Array).size() > 6:
			# a car's has six or so; its first is the screen
			var m: Mesh = (par as MeshInstance3D).mesh
			if m != null and m.get_surface_count() > 1:
				cars.append(p)
			else:
				lorries.append(p)
		elif par.name == "Storey":
			upstairs.append(p)
		else:
			ground += 1
	print("[glass] panes: %d in cars, %d in lorries and buses, %d on the ground floors, %d upstairs" % [
		cars.size(), lorries.size(), ground, upstairs.size()])
	if cars.is_empty():
		bad.append("no glass in any car")
	if upstairs.is_empty():
		bad.append("no glass upstairs")
	# a wall inside across a window upstairs: anything solid along the inside
	# of the wall, the width of the window, at its middle's height. From the
	# places a man stands to look out (`windows`), which the old code had too.
	var across := 0
	var n_win := 0
	for ts in TownSet.live:
		for h in (ts as TownSet)._hollowed:
			if h.size() <= 6 or not is_instance_valid(h[6]):
				continue
			var sh: BuildingShell = h[6]
			for k in range(1, sh.windows.size()):
				for sp in sh.windows[k]:
					var out_l: Vector3 = sp[1]
					var al_l := Vector3(-out_l.z, 0, out_l.x)
					# the spot is three quarters of a metre in from the window
					var q_l: Vector3 = (sp[0] as Vector3) + out_l * (0.75 - TownSet.WALL_T * 0.5 - 0.2) \
						+ Vector3(0, (BuildingShell.SILL + BuildingShell.HEAD) * 0.5, 0)
					var a: Vector3 = sh.frame * (q_l - al_l * 0.55)
					var b: Vector3 = sh.frame * (q_l + al_l * 0.55)
					n_win += 1
					if Obstacles.segment(a, b) < 1.0:
						across += 1
						if across <= 8:
							var hid: int = Obstacles.seg_id
							var what := "?"
							for st2 in sh.storeys:
								for pt in (st2 as Dictionary)["parts"]:
									if int(pt[2]) == hid:
										what = "%s size %s mid %s" % [pt[4], pt[0], pt[1]]
							var hc: Vector3 = Obstacles.centre_of(hid)
							print("[glass]   floor %d window at %s out %s: %s; box %d at %s (%s from this one), half %s, %.1f high, block %d at %s" % [
								k, sp[0], out_l, what, hid, hc, sh.frame.affine_inverse() * hc, Obstacles.half_of(hid),
								Obstacles.height_of(hid), sh.block_id, sh.frame.origin])
	print("[glass] windows upstairs with a wall inside across them: %d of %d" % [across, n_win])
	if across > 0:
		bad.append("%d windows upstairs with a wall across them" % across)
	var tries: Array = []
	for i in mini(3, cars.size()):
		tries.append(["car pane %d" % i, cars[i * 7 % cars.size()]])
	if not lorries.is_empty():
		tries.append(["lorry or bus pane", lorries[0]])
	for i in mini(3, upstairs.size()):
		tries.append(["window upstairs %d" % i, upstairs[(i * 13) % upstairs.size()]])
	for shot in tries:
		var ok: bool = await _gt_shoot(shot[1])
		print("[glass] %s, %.1f m up: %s" % [shot[0], (shot[1][1] as Vector3).y - Sim.height_at((shot[1][1] as Vector3).x,
			(shot[1][1] as Vector3).z), "broke" if ok else "STILL THERE"])
		if not ok:
			bad.append("%s not broken" % shot[0])
	world.obstacles.unpin()
	print("[glass] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad.slice(0, 6))))
	world.get_tree().quit()
#endregion

#region race
## --racetest (with --preset=race): the course is laid, the others drive it
## ring to ring, and somebody gets to the finish.
var _race_test := false
## --raceself: your car driven round by the race's own driver, measuring how
## it holds the road -- slip, wheels off the ground, and the body in the ground.
var _race_self := false
## --railtest (--preset=race): a car driven at the side of a bridge stays on it.
var _rail_test := false

func tick_race_test() -> void:
	if not _race_test or not is_instance_valid(world.race) or world.race.racers.is_empty():
		return
	_race_test = false
	_run_race_test()

func _rail_drive(rc: Race) -> void:
	var tk: Tank = rc.me
	var bad: Array = []
	# the middle of the highest stretch of deck on the course
	var best_i := -1
	var best_h := 0.0
	for i in rc.course.size():
		var p: Vector3 = rc.course[i]
		var h: float = p.y - Sim.height_at(p.x, p.z)
		if h > best_h and Sim.roads.deck_side(p.x, p.z, p.y) != Vector3.INF:
			best_h = h
			best_i = i
	if best_i < 0:
		print("[rail] RESULT: FAILED -- no deck on the course")
		world.get_tree().quit()
		return
	while rc.t < 0.2:
		await world.get_tree().physics_frame
	for side in [1.0, -1.0]:
		var p: Vector3 = rc.course[best_i]
		var dir: Vector3 = rc._dir_at(best_i)
		var rt := Vector3(-dir.z, 0.0, dir.x)
		# aimed fifty degrees off the line at the side, at speed
		var aim: Vector3 = (dir + rt * side * 1.2).normalized()
		# on the deck: `ground_pose` puts it on the field, in the valley under it
		tk.global_transform = Transform3D(Basis(Vector3.UP, atan2(-aim.x, -aim.z)),
			p - rt * side * 3.0 + Vector3(0, tk.rest_height() + 0.05, 0))
		tk.linear_velocity = aim * 25.0
		tk.angular_velocity = Vector3.ZERO
		tk.reset_physics_interpolation()
		print("[rail] put at %s, course point %s" % [str(tk.global_position), str(p)])
		Input.action_press(&"pitch_down")
		var worst := 0.0
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			var q: Vector3 = tk.global_position
			var ds: Vector3 = Sim.roads.deck_side(q.x, q.z, q.y)
			if k < 6 or ds == Vector3.INF:
				print("[rail]   tick %d at %s, deck side %s, floor %.2f, ground %.1f" % [k, str(q), str(ds),
					Sim.roads.bridge_floor(q.x, q.z, q.y + 1.0), Sim.height_at(q.x, q.z)])
			if ds == Vector3.INF:
				worst = 99.0
				break
			worst = maxf(worst, ds.z)
		Input.action_release(&"pitch_down")
		var q2: Vector3 = tk.global_position
		print("[rail] at the %s parapet, %.0f m up: furthest out %.1f m from the middle, %.0f km/h after, %.1f m over the deck" % [
			"right" if side > 0.0 else "left", best_h, worst, tk.speed * 3.6,
			q2.y - Sim.roads.bridge_floor(q2.x, q2.z, q2.y + 1.0)])
		if worst > 8.5:
			bad.append("went off the %s side" % ("right" if side > 0.0 else "left"))
	print("[rail] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

func _race_self_drive(rc: Race) -> void:
	var tk: Tank = rc.me
	tk.scripted = true
	rc.autopilot = true
	for r in rc.racers:
		if r["tank"] == tk:
			r["at"] = 2
			r["skill"] = 1.0
			r["stuck"] = 0.0
	var slip_max := 0.0
	var slip_sum := 0.0
	var n := 0
	var dug_max := 0.0
	var dug_n := 0
	var air_n := 0
	var yaw_max := 0.0
	var t0 := Time.get_ticks_msec()
	var last := -100.0
	var b: AABB = tk.bounds
	var low: float = tk._wheel_r * 0.6
	var probes: Array = [Vector3(b.position.x, low, b.position.z), Vector3(b.end.x, low, b.position.z),
		Vector3(b.position.x, low, b.end.z), Vector3(b.end.x, low, b.end.z),
		Vector3(0, low, b.position.z), Vector3(0, low, b.end.z), Vector3(0, low * 0.8, 0)]
	while Time.get_ticks_msec() - t0 < 240000 and is_instance_valid(rc):
		await world.get_tree().physics_frame
		if rc.t < 0.5:
			continue
		var me_r: Dictionary = {}
		for r in rc.racers:
			if r["tank"] == tk:
				me_r = r
		if float(me_r.get("done", INF)) != INF:
			break
		if tk.linear_velocity.length() > 8.0:
			var sl: float = _slip_deg(tk)
			slip_max = maxf(slip_max, sl)
			slip_sum += sl
			n += 1
			yaw_max = maxf(yaw_max, absf(rad_to_deg(tk.angular_velocity.y)))
		var any_down := false
		for i in tk._w_comp.size():
			if tk._w_comp[i] > 0.0:
				any_down = true
		if not any_down:
			air_n += 1
			if air_n % 120 == 1:
				var gp: Vector3 = tk.global_position
				print("[race]   airborne at %s, %.0f km/h, %.2f m over the ground, vy %.1f, deck %s" % [str(gp.round()),
					tk.speed * 3.6, gp.y - Sim.height_at(gp.x, gp.z), tk.linear_velocity.y,
					str(Sim.roads.bridge_floor(gp.x, gp.z, gp.y + 0.5))])
				print("[race]     comp %s, wheels y %s" % [str(tk._w_comp), str(tk._w_wp)])
		var worst := 0.0
		for pr in probes:
			var wp: Vector3 = tk.global_transform * (pr as Vector3)
			var gy: float = Sim.height_at(wp.x, wp.z)
			gy = maxf(gy, Sim.roads.bridge_floor(wp.x, wp.z, wp.y + 0.5))
			worst = maxf(worst, gy - wp.y)
		if worst > 0.05:
			dug_n += 1
			if dug_n % 20 == 1:
				print("[race]   body %.2f m into the ground at %s, %.0f km/h, pitch %.1f deg" % [worst,
					str(tk.global_position.round()), tk.speed * 3.6, rad_to_deg(tk.rotation.x)])
		if tk.linear_velocity.length() > 8.0 and _slip_deg(tk) > 20.0 and int(Time.get_ticks_msec() / 250.0) % 8 == 0 and Engine.get_physics_frames() % 30 == 0:
			var near_v := ""
			for v in world.get_tree().get_nodes_in_group("vehicles"):
				if v != tk and is_instance_valid(v) and (v as Node3D).global_position.distance_to(tk.global_position) < 12.0:
					near_v += "%s %s %.1f m; " % [v.name, String(v.get("kind")), (v as Node3D).global_position.distance_to(tk.global_position)]
			var oid: int = Obstacles.hit(tk.global_position + Vector3(0, 0.8, 0), 2.0)
			print("[race]   sliding %.0f deg at %s, %.0f km/h, steer %.2f, yaw %.0f; near: %s obstacle %d %s; ground %.2f" % [
				_slip_deg(tk), str(tk.global_position.round()), tk.speed * 3.6, tk.in_steer,
				rad_to_deg(tk.angular_velocity.y), near_v, oid,
				str(Obstacles._ent[oid]) if oid >= 0 and oid < Obstacles._ent.size() else "",
				tk.global_position.y - Sim.height_at(tk.global_position.x, tk.global_position.z)])
			print("[race]     grip %.2f, %.1f m off the road's centreline, gear %d, throttle %.2f, brake %s" % [
				Sim.surface_grip(tk.global_position.x, tk.global_position.z),
				Sim.roads.road_distance(tk.global_position.x, tk.global_position.z), tk.gear + 1,
				tk.in_throttle, str(tk.in_brake)])
		dug_max = maxf(dug_max, worst)
		if rc.t - last >= 10.0:
			last = rc.t
			print("[race] self t %.0f: cp %d, %.0f km/h, slip %.1f, body under ground %.2f m" % [rc.t,
				int(me_r.get("cp", 0)), tk.speed * 3.6, _slip_deg(tk), worst])
	print("[race] self: slip most %.1f deg, mean %.2f deg; yaw rate most %.0f deg/s; all four off the ground %d ticks; body in the ground %d ticks, deepest %.2f m; time %s" % [
		slip_max, slip_sum / maxf(float(n), 1.0), yaw_max, air_n, dug_n, dug_max, Race._clock(rc.t)])
	print("[race] RESULT: %s" % ("ok" if dug_max < 0.15 and slip_max < 15.0 else "FAILED"))
	world.get_tree().quit()

func _run_race_test() -> void:
	var rc: Race = world.race
	var bad: Array = []
	print("[race] course %.0f m, %d stations, %d rings, %d racers, start at %s" % [rc._course_len(),
		rc.course.size(), rc.checkpoints.size(), rc.racers.size(), str(rc.course[0].round())])
	if rc.checkpoints.size() < 3:
		bad.append("a course of %d rings" % rc.checkpoints.size())
	for ci in rc.checkpoints.size():
		var cpp: Vector3 = rc.course[rc.checkpoints[ci]]
		print("[race]   ring %d at %s, ground %.1f" % [ci, str(cpp.round()), Sim.height_at(cpp.x, cpp.z)])
	# what else is about: a race has no threats in it
	for k in 120:
		await world.get_tree().physics_frame
	var census := {}
	for n in world.get_tree().get_nodes_in_group("hittable"):
		var nd := n as Node3D
		if nd == null or not nd.is_inside_tree():
			continue
		var tm: int = int(nd.get("team")) if nd.get("team") != null else -9
		var key := "%s team %d" % [nd.get_class() if nd.get_script() == null else String(nd.get_script().get_global_name()), tm]
		if nd.global_position.distance_to(rc.me.global_position) < 6000.0:
			census[key] = int(census.get(key, 0)) + 1
	census["satellites"] = world.get_tree().get_nodes_in_group("satellites").size()
	var shown := 0
	for n in rc._props:
		if is_instance_valid(n) and n is Tank and not (n as Node).is_in_group("no_lock"):
			shown += 1
	census["roadside armour marked as contacts"] = shown
	print("[race] about: %s" % str(census))
	if _race_self:
		await _race_self_drive(rc)
		return
	if _rail_test:
		await _rail_drive(rc)
		return
	var t0 := Time.get_ticks_msec()
	var last_print := -100.0
	while Time.get_ticks_msec() - t0 < 300000:
		await world.get_tree().physics_frame
		if not is_instance_valid(rc):
			break
		if rc.t - last_print >= 15.0:
			last_print = rc.t
			var row: Array = []
			for r in rc.racers:
				var tk: Tank = r["tank"]
				row.append("%s cp %d %.0f m/s%s" % [String(r["name"]), int(r["cp"]),
					tk.linear_velocity.length() if is_instance_valid(tk) else -1.0,
					" DONE %s" % Race._clock(float(r["done"])) if float(r["done"]) != INF else ""])
			print("[race] t %.0f  %s" % [rc.t, ", ".join(row)])
		var all_done := true
		for r in rc.racers:
			if r["tank"] != rc.me and float(r["done"]) == INF:
				all_done = false
		if all_done:
			break
	var done := 0
	for r in rc.racers:
		if r["tank"] != rc.me and float(r["done"]) != INF:
			done += 1
	print("[race] %d of %d others finished" % [done, rc.racers.size() - 1])
	if done == 0:
		bad.append("none of the others finished")
	print("[race] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region drive
## --drivetest: a car parked in the street is got into with U, driven, and got
## out of with U: he is put down beside it, and it no longer answers the keys.
var _drive_test := false

func tick_drive_test() -> void:
	if not _drive_test:
		return
	# picked off the menu, out of town: already in it
	if is_instance_valid(world.tank) and not is_instance_valid(world.cqb):
		_drive_test = false
		if _turn_test:
			_run_turn(world.tank)
		elif _runover:
			_run_runover(world.tank)
		else:
			_run_drive_out(world.tank, [])
		return
	if not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_drive_test = false
	_run_drive_test()

var _runover := false
## --turntest (with --drivetest): the turning circle on full lock at steady
## speeds, out on the apron.
var _turn_test := false

func _run_turn(tk: Tank) -> void:
	for k in 120:
		await world.get_tree().physics_frame
	tk.scripted = true
	var grass: Vector3 = tk.global_position
	var bad: Array = []
	for surf in ["tarmac", "grass"]:
		# the apron, clear of the flight line, or the field beside it
		var spot: Vector3 = Vector3(30.0, 0.0, -700.0) if surf == "tarmac" else grass
		spot.y = Sim.height_at(spot.x, spot.z)
		print("[turn] on %s (grip %.2f)" % [surf, Sim.surface_grip(spot.x, spot.z)])
		for want in [3.0, 6.0, 10.0, 15.0, 20.0, 28.0]:
			var row: Array = await _turn_at(tk, spot, want)
			print("[turn]   %.0f km/h: radius %.1f m, %.2f g, wheel %.1f deg, slip %.1f deg" % row)
			# at walking pace on full lock the middle of the car runs at an
			# angle to where it points -- the back wheels cut inside the front
			# -- which is the geometry, not a slide
			if float(row[0]) > 25.0 and float(row[4]) > 12.0:
				bad.append("%.0f deg of slip at %.0f km/h on %s" % [row[4], row[0], surf])
	print("[turn] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + "; ".join(bad)))
	world.get_tree().quit()

## Up to `want` m/s from a standstill at `spot`, then full lock held at that
## speed: [km/h, radius, g, road wheel angle, most slip].
func _turn_at(tk: Tank, spot: Vector3, want: float) -> Array:
	tk.global_transform = Tank.ground_pose(spot, 0.0, tk.rest_height())
	tk.linear_velocity = Vector3.ZERO
	tk.angular_velocity = Vector3.ZERO
	tk.reset_physics_interpolation()
	tk.in_steer = 0.0
	tk.in_throttle = 0.0
	for k in 30:
		await world.get_tree().physics_frame
	var t0 := 0
	while absf(tk.speed - want) > 0.5 and t0 < 1200:
		tk.in_throttle = clampf((want - tk.speed) * 0.5, -1.0, 1.0)
		tk.in_brake = tk.speed > want + 2.0
		await world.get_tree().physics_frame
		t0 += 1
	tk.in_brake = false
	var yaw_sum := 0.0
	var v_sum := 0.0
	var slip_max := 0.0
	var n := 0
	for k in Engine.physics_ticks_per_second * 4:
		tk.in_steer = 1.0
		tk.in_throttle = clampf((want - tk.speed) * 0.6 + 0.15, 0.0, 1.0)
		await world.get_tree().physics_frame
		if k > Engine.physics_ticks_per_second * 2:
			yaw_sum += absf(tk.angular_velocity.y)
			v_sum += tk.linear_velocity.length()
			slip_max = maxf(slip_max, _slip_deg(tk))
			n += 1
	var w: float = yaw_sum / maxf(float(n), 1.0)
	var v: float = v_sum / maxf(float(n), 1.0)
	return [v * 3.6, v / maxf(w, 0.001), v * w / 9.81, rad_to_deg(absf(tk._steer)), slip_max]

## --runovertest: a man standing on the apron, a car at 20 m/s into him. He
## is killed, falls as a whole body (not in pieces), and is thrown the way
## the car was going at about its speed.
func _run_runover(tk: Tank) -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	var fwd: Vector3 = -tk.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var s := Soldier.new()
	s.team = 1
	s.kit = "ak"
	s.callsign = "Target"
	s.name = "Target"
	world.add_child(s)
	var at: Vector3 = tk.global_position + fwd * 45.0
	at.y = Sim.height_at(at.x, at.z)
	s.global_position = at
	await world.get_tree().physics_frame
	# stood still where he is put: nothing of his own moves him
	s.set_physics_process(false)
	s.set_process(false)
	var rag_before: int = Ragdoll.live.size()
	tk.linear_velocity = fwd * 20.0
	Input.action_press(&"pitch_down")
	var hit_v := Vector3.ZERO
	for k in Engine.physics_ticks_per_second * 4:
		await world.get_tree().physics_frame
		if not s.alive:
			hit_v = tk.linear_velocity
			break
	Input.action_release(&"pitch_down")
	print("[runover] car at %.1f m/s, man %s" % [hit_v.length() if hit_v != Vector3.ZERO
		else tk.linear_velocity.length(), "dead" if not s.alive else "STILL STANDING"])
	if s.alive:
		bad.append("he was not killed")
	for k in 6:
		await world.get_tree().physics_frame
	var rd: Ragdoll = null
	for r in Ragdoll.live:
		if is_instance_valid(r) and (r as Node3D).global_position.distance_to(at) < 30.0:
			rd = r
	if Ragdoll.live.size() <= rag_before or rd == null:
		bad.append("no body fell (in pieces, or nothing)")
	else:
		var v := Vector3.ZERO
		var n := 0
		for b in rd.bodies.values():
			if b is RigidBody3D:
				v += (b as RigidBody3D).linear_velocity
				n += 1
		v /= maxf(float(n), 1.0)
		var along: float = v.dot(hit_v.normalized()) if hit_v != Vector3.ZERO else 0.0
		print("[runover] body: %d parts, moving %.1f m/s, %.1f m/s of it the car's way, %.1f m/s up" % [
			n, v.length(), along, v.y])
		if along < 0.5 * hit_v.length():
			bad.append("thrown at %.1f m/s, not the car's %.1f" % [along, hit_v.length()])
		var p0: Vector3 = _rag_mid(rd)
		for k in Engine.physics_ticks_per_second:
			await world.get_tree().physics_frame
		if is_instance_valid(rd):
			print("[runover] a second later the body is %.1f m on" % p0.distance_to(_rag_mid(rd)))
	print("[runover] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

func _rag_mid(rd: Ragdoll) -> Vector3:
	var p := Vector3.ZERO
	var n := 0
	for b in rd.bodies.values():
		if b is Node3D:
			p += (b as Node3D).global_position
			n += 1
	return p / maxf(float(n), 1.0)

## How far off its heading `tk` is travelling, in degrees.
func _slip_deg(tk: Tank) -> float:
	var v := Vector3(tk.linear_velocity.x, 0.0, tk.linear_velocity.z)
	if v.length() < 1.0:
		return 0.0
	var f: Vector3 = -tk.global_transform.basis.z
	f.y = 0.0
	return rad_to_deg(f.normalized().angle_to(v.normalized()))

func _tap(a: StringName) -> void:
	Sim._taps[a] = Time.get_ticks_msec()

func _run_drive_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	CqbMatch.scripted = true
	var car: MeshInstance3D = null
	for t in TownSet.live:
		for mi in t._cars:
			if TownSet._drivable(mi):
				car = mi
				break
	if car == null:
		print("[drive] RESULT: FAILED -- no parked car")
		world.get_tree().quit()
		return
	var w: Walker = world.walker
	var side: Vector3 = car.global_transform.basis.x.normalized()
	w.global_position = car.global_position + side * 1.5
	w.reset_physics_interpolation()
	for k in 10:
		await world.get_tree().physics_frame
	print("[drive] walker beside a car: target %s" % str(w.target_jet))
	if w.target_jet != car:
		bad.append("the parked car is not what U gets into")
	_tap(&"interact")
	for k in 30:
		await world.get_tree().physics_frame
	var tk: Tank = world.tank
	if not is_instance_valid(tk) or not tk.is_civil():
		print("[drive] RESULT: FAILED -- not in a car (on foot %s)" % world.on_foot)
		world.get_tree().quit()
		return
	print("[drive] in the %s, glass panes left on the street car: %s" % [tk.display_name(),
		str(is_instance_valid(car))])
	_run_drive_out(tk, bad)

## Drive `tk` off, get out with U, and see where he is and whether it still drives.
func _run_drive_out(tk: Tank, bad: Array) -> void:
	for k in 60:
		await world.get_tree().physics_frame
	# drive off down the street for two seconds
	var a0: Vector3 = tk.global_position
	Input.action_press(&"pitch_down")
	for k in Engine.physics_ticks_per_second * 2:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	print("[drive] drove %.1f m, %.1f m/s" % [tk.global_position.distance_to(a0), tk.linear_velocity.length()])
	if tk.global_position.distance_to(a0) < 3.0:
		bad.append("it did not drive")
	if not is_instance_valid(world.cqb):
		# out in the open: how it corners -- the angle between where it points
		# and where it is going, through a hard turn and out of it
		Input.action_press(&"pitch_down")
		# through the gears: 0-100 km/h and each change on the way
		var gear_was: int = tk.gear
		var t100 := -1.0
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			var tt: float = float(k) / Engine.physics_ticks_per_second
			if tk.gear != gear_was:
				print("[drive]   %.2f s: gear %d -> %d at %.0f km/h" % [tt, gear_was + 1, tk.gear + 1, tk.speed * 3.6])
				gear_was = tk.gear
			if t100 < 0.0 and tk.speed * 3.6 >= 100.0:
				t100 = tt
			if k % 30 == 0:
				print("[drive]   %.2f s: %3.0f km/h, gear %d, %4.0f rpm" % [tt, tk.speed * 3.6, tk.gear + 1, tk.rpm])
		print("[drive] 0-100 km/h: %s" % ("%.1f s" % t100 if t100 >= 0.0 else "not in 3 s"))
		var slip_max := 0.0
		Input.action_press(&"roll_right")
		for k in Engine.physics_ticks_per_second * 3:
			await world.get_tree().physics_frame
			slip_max = maxf(slip_max, _slip_deg(tk))
			if k % 40 == 0:
				print("[drive]   turning: %.1f m/s, slip %.1f deg, yaw rate %.0f deg/s, steer %.1f deg" % [
					tk.linear_velocity.length(), _slip_deg(tk), rad_to_deg(tk.angular_velocity.y),
					rad_to_deg(tk._steer)])
		Input.action_release(&"roll_right")
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
			if k % 30 == 0:
				print("[drive]   wheel straight: %.1f m/s, slip %.1f deg, yaw rate %.0f deg/s" % [
					tk.linear_velocity.length(), _slip_deg(tk), rad_to_deg(tk.angular_velocity.y)])
		print("[drive] most slip in the turn %.1f deg" % slip_max)
		# a slalom at speed, then braking hard in a turn: where a car that is
		# too eager to spin lets go
		var sl_max := 0.0
		var yaw_max := 0.0
		for leg in 6:
			var key: StringName = &"roll_right" if leg % 2 == 0 else &"roll_left"
			Input.action_press(key)
			for k in int(Engine.physics_ticks_per_second * 0.8):
				await world.get_tree().physics_frame
				sl_max = maxf(sl_max, _slip_deg(tk))
				yaw_max = maxf(yaw_max, absf(rad_to_deg(tk.angular_velocity.y)))
			Input.action_release(key)
		print("[drive] slalom at %.0f km/h: most slip %.1f deg, most yaw rate %.0f deg/s" % [
			tk.speed * 3.6, sl_max, yaw_max])
		Input.action_release(&"pitch_down")
		Input.action_press(&"roll_right")
		Input.action_press(&"pitch_up")
		var br_max := 0.0
		for k in Engine.physics_ticks_per_second * 2:
			await world.get_tree().physics_frame
			br_max = maxf(br_max, _slip_deg(tk))
		Input.action_release(&"pitch_up")
		Input.action_release(&"roll_right")
		print("[drive] braking in a turn: most slip %.1f deg, %.0f km/h at the end" % [br_max, tk.speed * 3.6])
		if sl_max > 12.0 or br_max > 15.0:
			bad.append("it slides: %.0f deg in the slalom, %.0f braking in a turn" % [sl_max, br_max])
	# U at speed is refused; braked to a stop it is not
	_tap(&"interact")
	for k in 10:
		await world.get_tree().physics_frame
	if world.on_foot:
		bad.append("got out at %.0f m/s" % tk.linear_velocity.length())
	Input.action_press(&"brakes")
	for k in Engine.physics_ticks_per_second * 8:
		await world.get_tree().physics_frame
		if tk.linear_velocity.length() < 1.0:
			break
	Input.action_release(&"brakes")
	_tap(&"interact")
	for k in 30:
		await world.get_tree().physics_frame
	var w2: Walker = world.walker
	if not world.on_foot or not is_instance_valid(w2):
		bad.append("not on foot after U")
	else:
		var off: float = w2.global_position.distance_to(tk.global_position)
		print("[drive] out: %.1f m from the car, occupied %s, world.tank %s, his view %s, car's view %s" % [
			off, tk.occupied, str(world.tank), w2.cam.current, tk.cam.current])
		if off > 5.0:
			bad.append("put down %.0f m from the car" % off)
	var a1: Vector3 = tk.global_position
	Input.action_press(&"pitch_down")
	for k in Engine.physics_ticks_per_second:
		await world.get_tree().physics_frame
	Input.action_release(&"pitch_down")
	var moved: float = tk.global_position.distance_to(a1)
	print("[drive] with him out and W held, the car moved %.1f m" % moved)
	if moved > 0.5:
		bad.append("the car still drives with him on foot")
	print("[drive] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()
#endregion

#region cars
## --carstest (--carshot=DIR, windowed, for pictures): the vehicles standing in
## a town's streets are cars of the place, lorries and the army's own, each
## with its solid boxes where it is drawn.
var _car_test := false
## --propshot: one picture of each kind of prop, not only the vehicles
var _prop_all := false

func tick_cars_test() -> void:
	if not _car_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_car_test = false
	_run_cars_test()

func _run_cars_test() -> void:
	var bad: Array = []
	for k in 240:
		await world.get_tree().physics_frame
	var counts := {}
	var seen := {}
	for t in TownSet.live:
		for pr in (t as TownSet).props:
			var k: String = pr[0]
			if not (k in ["car", "truck", "army", "bus"]):
				continue
			counts[k] = int(counts.get(k, 0)) + 1
			var at: Vector3 = pr[1]
			if not seen.has(k):
				seen[k] = pr
			# solid where it is drawn: a round across it at waist height stops
			var across := Basis(Vector3.UP, float(pr[2])) * Vector3(1, 0, 0)
			var f0: Vector3 = at + Vector3(0, 0.7, 0) - across * 4.0
			var f1: Vector3 = at + Vector3(0, 0.7, 0) + across * 4.0
			if Obstacles.segment(f0, f1) >= 1.0:
				bad.append("a %s with nothing solid where it stands" % k)
	print("[cars] %s; meshes built %d" % [str(counts), StreetCars._cache.size()])
	for k in ["car", "truck", "army"]:
		if int(counts.get(k, 0)) == 0:
			bad.append("no %s in the streets" % k)
	if _fl_shot != "":
		var n := 0
		var order: Array = []
		var kinds_seen := {}
		for t in TownSet.live:
			for pr in (t as TownSet).props:
				if _prop_all:
					if not kinds_seen.has(String(pr[0])):
						kinds_seen[String(pr[0])] = true
						order.append(pr)
					continue
				if String(pr[0]) == "army":
					order.push_front(pr)
				elif String(pr[0]) in ["car", "truck"]:
					order.append(pr)
		for pr in order:
			if n >= (20 if _prop_all else 12):
				break
			var at: Vector3 = pr[1]
			var yaw: float = float(pr[2]) + 0.8
			var eye: Vector3 = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 6.5 if pr[0] == "car" else 10.0) \
				+ Vector3(0, 1.9, 0)
			await _fl_photo("car%02d_%s" % [n, pr[0]], eye, at + Vector3(0, 0.8, 0))
			n += 1
	print("[cars] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad.slice(0, 6))))
	world.get_tree().quit()
#endregion

func tick_floors_test() -> void:
	if not _fl_test or not is_instance_valid(world.cqb) or not is_instance_valid(world.walker):
		return
	_fl_test = false
	_run_floors_test()

## Walk the player along `pts` (world points; y matters on stairs), a key
## held, facing each in turn. Returns whether he got to the last.
func _fl_walk(pts: PackedVector3Array, limit: float) -> bool:
	var w: Walker = world.walker
	var i := 0
	var t := 0.0
	var stuck_t := 0.0
	var last := w.global_position
	while i < pts.size() and t < limit:
		var q: Vector3 = pts[i]
		var d := Vector2(q.x - w.global_position.x, q.z - w.global_position.z)
		var dy_ok: bool = q.y < -1e8 or absf(q.y - w.global_position.y) < 1.4
		if d.length() < (0.5 if i == pts.size() - 1 else 0.6) and dy_ok:
			i += 1
			continue
		w.yaw = atan2(-d.x, -d.y)
		Input.action_press(&"pitch_down", 0.6)
		await world.get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
		stuck_t += 1.0 / float(Engine.physics_ticks_per_second)
		if stuck_t > 3.0:
			if w.global_position.distance_to(last) < 0.3:
				print("[floors]   stuck at %s heading for point %d of %d %s" % [
					str(w.global_position), i, pts.size(), str(q)])
				var ahead: Vector3 = w.global_position + Vector3(d.x, 0, d.y).normalized() * 0.3
				_fl_blame(ahead)
				if is_instance_valid(_fl_sh):
					var inv: Transform3D = _fl_sh.frame.affine_inverse()
					print("[floors]     in the building's frame: at %s, heading for %s; core %s" % [
						str((inv * w.global_position).snapped(Vector3.ONE * 0.01)),
						str((inv * Vector3(q.x, w.global_position.y, q.z)).snapped(Vector3.ONE * 0.01)),
						str(_fl_sh.core)])
				break
			last = w.global_position
			stuck_t = 0.0
	Input.action_release(&"pitch_down")
	for k in 10:
		await world.get_tree().physics_frame
	return i >= pts.size()

func _run_floors_test() -> void:
	var bad: Array = []
	for k in 120:
		await world.get_tree().physics_frame
	# every town's buildings have been opened up over a few frames
	var t_wait := Time.get_ticks_msec()
	var shells: Array = []
	while Time.get_ticks_msec() - t_wait < 20000:
		shells.clear()
		for t in TownSet.live:
			shells.append_array((t as TownSet).interiors())
		if not shells.is_empty() and Time.get_ticks_msec() - t_wait > 3000:
			break
		await world.get_tree().process_frame
	var opened := 0
	var lifts := 0
	var us := 0
	var worst := 0
	for t in TownSet.live:
		opened += int((t as TownSet).stats.get("interiors", 0))
		lifts += int((t as TownSet).stats.get("lifts", 0))
		us += int((t as TownSet).stats.get("interior_us", 0))
		worst = maxi(worst, int((t as TownSet).stats.get("interior_worst_us", 0)))
	print("[floors] %d buildings opened, %d with floors to go up to, %d lifts; building them %.1f ms in all, worst %.1f ms; %d boxes in the field" % [
		opened, shells.size(), lifts, us / 1000.0, worst / 1000.0, int(Obstacles.stats.get("count", 0))])
	var why := {}
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var hs: BuildingShell = h[6]
			var key := "stairs" if hs.interior else ("no plan, %d floors over" % roundi(
				(Obstacles.top_of(hs.block_id) - Obstacles.centre_of(hs.block_id).y) / TownSet.STOREY))
			why[key] = int(why.get(key, 0)) + 1
	print("[floors]   %s" % str(why))
	_fl_bench()
	if _fl_bench_only:
		print("[floors] RESULT: bench only")
		world.get_tree().quit()
		return
	if shells.is_empty():
		print("[floors] RESULT: FAILED -- no building with stairs")
		world.get_tree().quit()
		return
	if worst > 40000:
		bad.append("one building's floors took %.0f ms to build" % (worst / 1000.0))
	# the tallest, for the climb
	shells.sort_custom(func(a: BuildingShell, b: BuildingShell) -> bool:
		return a.storeys.size() > b.storeys.size())
	var sh: BuildingShell = shells[0]
	_fl_sh = sh
	var top: int = sh.storeys.size() - 1
	print("[floors] climbing a building of %d floors (%.0f x %.0f m)" % [top + 1, sh.half.x * 2.0, sh.half.y * 2.0])
	var w: Walker = world.walker
	var start: Vector3 = sh.flight_points(0)[0]
	start.y = Sim.height_at(start.x, start.z) + 0.1
	w.global_position = start
	w.vel = Vector3.ZERO
	for k in 20:
		await world.get_tree().physics_frame
	var direct := func(_a: Vector3, b: Vector3) -> PackedVector3Array:
		return PackedVector3Array([Vector3(b.x, -1e9, b.z)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spot: Array = []
	for k in 20:
		spot = sh.window_spot(rng)
		if not spot.is_empty() and sh.level_at(spot[0]) == top:
			break
	var goal: Vector3 = (spot[0] as Vector3) if not spot.is_empty() else sh.flight_points(top - 1)[3]
	var up: PackedVector3Array = sh.route(0, w.global_position, sh.level_at(goal), goal, direct)
	var got_up: bool = await _fl_walk(up, 90.0)
	var lvl: int = sh.level_at(w.global_position)
	print("[floors] up the stairs: %s, on floor %d of %d, %.1f m up" % [
		"there" if got_up else "NOT there", lvl, top, w.global_position.y - start.y])
	if not got_up or lvl != sh.level_at(goal):
		bad.append("the player did not get up the stairs (floor %d, wanted %d)" % [lvl, sh.level_at(goal)])
	if _fl_shot != "" and got_up:
		await _fl_photo("window", w.global_position + Vector3(0, 1.6, 0),
			w.global_position + (sh.frame.basis * (spot[1] as Vector3) if not spot.is_empty() else Vector3.FORWARD) * 30.0)
	# and back down
	var down_to: Vector3 = sh.flight_points(0)[0]
	var down: PackedVector3Array = sh.route(sh.level_at(w.global_position), w.global_position, 0, down_to, direct)
	var got_down: bool = await _fl_walk(down, 90.0)
	print("[floors] down again: %s, floor %d, %.1f m off the street" % [
		"there" if got_down else "NOT there", sh.level_at(w.global_position),
		w.global_position.y - Sim.height_at(w.global_position.x, w.global_position.z)])
	if not got_down or sh.level_at(w.global_position) != 0:
		bad.append("the player did not get back down the stairs")
	# the lift
	var lf: Lift = null
	for s2 in shells:
		if is_instance_valid((s2 as BuildingShell).lift):
			lf = (s2 as BuildingShell).lift
			break
	if lf == null:
		print("[floors] no lift in this town")
	else:
		var lsh: BuildingShell = lf.shell
		var in_car: Vector3 = lf._centre(lf.at_y)
		w.global_position = in_car + Vector3(0, 0.05, 0)
		w.vel = Vector3.ZERO
		for k in 20:
			await world.get_tree().physics_frame
		var rides: bool = lf.carries(w.global_position)
		var top_k: int = lf.tops.size() - 1
		lf.call_to(top_k)
		var tt := 0.0
		while (lf.moving() or lf.floor_i != top_k) and tt < 40.0:
			await world.get_tree().physics_frame
			tt += 1.0 / float(Engine.physics_ticks_per_second)
		for k in 30:
			await world.get_tree().physics_frame
		var want_y: float = lsh.frame.origin.y + float(lf.tops[top_k])
		print("[floors] the lift: in the car %s; up to floor %d in %.1f s, the man %.2f m off its floor" % [
			"yes" if rides else "NO", top_k, tt, w.global_position.y - want_y])
		if not rides or absf(w.global_position.y - want_y) > 0.3:
			bad.append("the lift did not carry the man up (%.2f m off)" % (w.global_position.y - want_y))
		# out of the doors
		var mid: float = (float(lf.shaft["s0"]) + float(lf.shaft["s1"])) * 0.5
		var out_pt: Vector3 = lsh.frame * lsh.core_point(mid, BuildingShell.SHAFT + 1.5,
			float(lf.tops[top_k]), true)
		var left_it: bool = await _fl_walk(PackedVector3Array([out_pt]), 8.0)
		print("[floors] out of the lift: %s, floor %d" % ["yes" if left_it else "NO", lsh.level_at(w.global_position)])
		if not left_it or lsh.level_at(w.global_position) != top_k:
			bad.append("could not walk out of the lift at the top")
		print("[floors]   lift broken %s, carries %s, moving %s, floor %d, doors %s" % [
			str(lf._broken), str(lf.carries(w.global_position)), str(lf.moving()), lf.floor_i,
			str(lf._doors[lf.floor_i])])
		var near_l: Array = Lift.near(w.global_position + Vector3.ZERO)
		print("[floors]   at the doors: prompt '%s'" % ("" if near_l.is_empty() else String(near_l[2])))
	# a soldier sent to a window on an upper floor
	var man: Soldier = null
	for s3 in world.cqb.soldiers:
		if s3 is Soldier and is_instance_valid(s3) and (s3 as Soldier).is_alive():
			if man == null:
				man = s3
			else:
				(s3 as Node).process_mode = Node.PROCESS_MODE_DISABLED
				(s3 as Node3D).global_position += Vector3(0, -500, 0)
	if man == null:
		bad.append("no soldier to send upstairs")
	else:
		var tgt: BuildingShell = shells[mini(1, shells.size() - 1)]
		var perch: Array = []
		for k in 30:
			perch = tgt.window_spot(rng)
			if not perch.is_empty() and tgt.level_at(perch[0]) >= 2:
				break
		if perch.is_empty():
			bad.append("no window to send him to")
		else:
			var p0: Vector3 = world.cqb.free_near(tgt.frame * Vector3(0, 0, tgt.half.y + 8.0))
			if p0 == Vector3.INF:
				p0 = world.cqb.free_near(tgt.frame.origin + Vector3(20, 0, 0))
			man.global_position = Vector3(p0.x, Sim.height_at(p0.x, p0.z), p0.z)
			CqbMatch.scripted = true
			man.set_meta("post", perch[0])
			man.new_orders()
			var t2 := 0.0
			var best := 99.0
			var next_log := 0.0
			while t2 < 120.0 and is_instance_valid(man) and man.is_alive():
				await world.get_tree().physics_frame
				t2 += 1.0 / float(Engine.physics_ticks_per_second)
				# shot on the way, and gone in the frame
				if not is_instance_valid(man):
					break
				if t2 >= next_log:
					next_log += 10.0
					if t2 > 15.0 and t2 < 25.0:
						var inv2: Transform3D = tgt.frame.affine_inverse()
						print("[floors]   his route, in the building's frame (half %s, core %s):" % [str(tgt.half), str(tgt.core)])
						for pi in man._path.size():
							var wpt: Vector2 = man._path[pi]
							var py: float = man._path_y[pi] if pi < man._path_y.size() else -1e9
							var lp3: Vector3 = inv2 * Vector3(wpt.x, py if py > -1e8 else tgt.frame.origin.y, wpt.y)
							print("[floors]     %d %s%s" % [pi, str(lp3.snapped(Vector3.ONE * 0.01)), " <" if pi == man._path_i else ""])
					if t2 > 25.0 and man._path_i < man._path.size():
						var wp: Vector2 = man._path[man._path_i]
						var to_wp := Vector3(wp.x - man.global_position.x, 0, wp.y - man.global_position.z)
						print("[floors]   next point %s (y %.1f), %.1f m off" % [str(wp),
							man._path_y[man._path_i] if man._path_i < man._path_y.size() else 0.0, to_wp.length()])
						_fl_blame(man.global_position + to_wp.normalized() * 0.3)
					print("[floors]   t=%.0f state %d at %s floor %d, goal %s up %s, path %d/%d (y %d)" % [
						t2, man.state, str(man.global_position.snapped(Vector3.ONE * 0.1)),
						tgt.level_at(man.global_position), str(man._goal.snapped(Vector3.ONE * 0.1)),
						str(man._goal_up), man._path_i, man._path.size(), man._path_y.size()])
				best = minf(best, man.global_position.distance_to(perch[0]))
				if man.global_position.distance_to(perch[0]) < 1.5:
					break
			if not is_instance_valid(man):
				print("[floors] the soldier sent upstairs died on the way")
				bad.append("the soldier died on the way up")
				man = null
			var mk: int = tgt.level_at(man.global_position) if man != null else -1
			var off_by: float = man.global_position.distance_to(perch[0]) if man != null else 99.0
			print("[floors] a soldier sent to a window on floor %d: on floor %d after %.0f s, %.1f m from it (nearest %.1f)" % [
				tgt.level_at(perch[0]), mk, t2, off_by, best])
			if man != null and (mk != tgt.level_at(perch[0]) or off_by > 2.5):
				bad.append("the soldier did not get up to the window")
			CqbMatch.scripted = false
	if _fl_shot != "":
		var o: Vector3 = sh.frame.origin
		var eye := o + sh.frame.basis * Vector3(0, 0, sh.half.y + 22.0)
		eye.y = Sim.height_at(eye.x, eye.z) + 1.7
		await _fl_photo("street", eye, o + Vector3(0, 8, 0))
		var eye2 := o + Vector3(60, 45, 70)
		await _fl_photo("above", eye2, o)
	print("[floors] RESULT: %s" % ("ok" if bad.is_empty() else "FAILED -- " + ", ".join(bad)))
	world.get_tree().quit()

## What is in the way at `p`: the box, and what part of which building it is.
func _fl_blame(p: Vector3) -> void:
	var id: int = Obstacles.blocks(p, Walker.BODY_R)
	if id < 0:
		print("[floors]     nothing in the way at %s (floor under %.2f)" % [str(p),
			Obstacles.floor_under(p.x, p.z, p.y)])
		return
	var what := "not a building's"
	for t in TownSet.live:
		for h in (t as TownSet)._hollowed:
			if (h as Array).size() < 7 or not is_instance_valid(h[6]):
				continue
			var hs: BuildingShell = h[6]
			if id == hs.block_id:
				what = "the block (first floor slab)"
			for k in hs.storeys.size():
				for part in (hs.storeys[k] as Dictionary)["parts"]:
					if int(part[2]) == id:
						what = "storey %d %s, size %s mid %s (frame)" % [k, String(part[4]),
							str(part[0]), str(part[1])]
			if is_instance_valid(hs.lift):
				for dd in hs.lift._doors:
					if int(dd[0]) == id:
						what = "a lift door, open %s" % str(dd[1])
	var c: Vector3 = Obstacles.centre_of(id)
	print("[floors]     in the way: box %d base %.2f top %.2f (feet %.2f), half %s: %s" % [
		id, c.y, Obstacles.top_of(id), p.y, str(Obstacles.half_of(id)), what])

func _fl_photo(nm: String, eye: Vector3, look: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(_fl_shot)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 20000.0
	cam.fov = 70.0
	cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	cam.make_current()
	for i in 20:
		await world.get_tree().process_frame
	await RenderingServer.frame_post_draw
	world.get_viewport().get_texture().get_image().save_png("%s/floors_%s.png" % [_fl_shot, nm])
	cam.queue_free()
	if is_instance_valid(world.walker) and is_instance_valid(world.walker.cam):
		world.walker.cam.make_current()
#endregion
