class_name JetFactory
## Turns a JetSpec entry into a faceted low-poly airframe plus every moving part
## the flight model needs to drive: stabilators, gear legs, bay doors, stores
## and afterburner cones.

static func build(spec: Dictionary) -> Dictionary:
	var sh: Dictionary = spec["shape"]
	var paint: Color = sh["paint"]
	var dark: Color = sh["dark"]
	var mat_paint := MeshKit.panelled(paint, 0.42, 0.06, 1.9)
	var mat_dark := MeshKit.mat(dark, 0.62, 0.10)
	var mat_glass := MeshKit.mat(sh["glass"], 0.12, 0.65)
	mat_glass.emission_enabled = true
	mat_glass.emission = Color(0.16, 0.13, 0.05)
	mat_glass.rim_enabled = true
	mat_glass.rim = 0.8
	# A hood that opens is a bubble over a tub with a man in it, and he can be
	# seen in it -- and shot in it. A flight deck's windows are their own
	# panes (see `FlightDeck`); the old glazing laid over a transport's nose
	# stays opaque, since there is skin, not a cockpit, behind it.
	var deck: bool = sh.has("flight_deck")
	if bool(spec.get("canopy_opens", true)):
		mat_glass = FlightDeck.clear_glass(sh["glass"])

	var root := Node3D.new()
	root.name = "Model"
	var out := {"root": root, "doors": {}, "stores": {}, "gear": [], "ab": [], "nozzles": [],
				"stabs": [], "lights": [], "flaps": [], "ailerons": [], "rudders": [],
				"wheels": [], "cockpit_parts": [], "parts": {}, "canards": [], "props": [], "burners": [], "rotors": []}

	# ---------------------------------------------------------------- body
	var st := MeshKit.begin()
	var rings := []
	var sections: Array = sh["sections"]
	var cp0: Dictionary = sh["canopy"]
	var cz_a: float = minf(float(cp0["z0"]), float(cp0["z1"])) - 0.5
	var cz_b: float = maxf(float(cp0["z0"]), float(cp0["z1"])) + 0.3
	# Extra stations through the cockpit so the trough below has something to be
	# cut into: two rings over four metres makes a slot, not a cockpit.
	var stations: Array = []
	for i in sections.size():
		stations.append(sections[i])
		if i + 1 < sections.size():
			var z0: float = sections[i][0]
			var z1: float = sections[i + 1][0]
			if maxf(z0, z1) > cz_a and minf(z0, z1) < cz_b:
				var nsteps := int(absf(z1 - z0) / 0.6)
				for k in range(1, nsteps):
					var f := float(k) / float(nsteps)
					var mid: Array = []
					for c in 5:
						mid.append(lerpf(float(sections[i][c]), float(sections[i + 1][c]), f))
					stations.append(mid)
	# A cargo ramp is the underside of the tail, hinged at the back of the
	# hold, with the upper cargo door over it. The fuselage was one closed
	# shell, so lowering the ramp swung a deck down inside the skin and the
	# hold could not be seen into from behind. Stations at the front of the
	# hold, the hinge and the ramp's end, so the skin can be cut along exactly
	# those lines (see `_tail_piece`) and the inside lined from the front.
	var ramp_z := Vector2(INF, -INF)
	var hold_top := -INF
	var hold_front := INF
	if sh.has("hold"):
		var hp: Vector3 = sh["hold"]["pos"]
		var hh: Vector3 = sh["hold"]["half"]
		ramp_z = Vector2(hp.z + hh.z, hp.z + hh.z + float(sh["hold"].get("ramp_len", hh.z * 0.62)))
		hold_top = hp.y + hh.y
		hold_front = hp.z - hh.z
		for zc in [hold_front, ramp_z.x, ramp_z.y]:
			for i in stations.size() - 1:
				var za: float = stations[i][0]
				var zb: float = stations[i + 1][0]
				if za < zc - 0.05 and zb > zc + 0.05:
					var f: float = (zc - za) / (zb - za)
					var mid: Array = []
					for c in 5:
						mid.append(lerpf(float(stations[i][c]), float(stations[i + 1][c]), f))
					stations.insert(i + 1, mid)
					break
	# Windows and gear doors cut out of the skin (see `FlightDeck.zones`): a
	# station along each of their edges, and rings fine enough round to give
	# them a shape.
	var zones: Array = FlightDeck.zones(spec)
	var zone_quads := {}
	for zc in FlightDeck.splits(spec, zones):
		for i in stations.size() - 1:
			var za: float = stations[i][0]
			var zb: float = stations[i + 1][0]
			if absf(za - zc) < 0.03 or absf(zb - zc) < 0.03:
				break
			if za < zc and zb > zc:
				var f: float = (zc - za) / (zb - za)
				var mid: Array = []
				for c in 5:
					mid.append(lerpf(float(stations[i][c]), float(stations[i + 1][c]), f))
				stations.insert(i + 1, mid)
				break
	var ring_n: int = FlightDeck.RING if not zones.is_empty() else 12
	for s in stations:
		rings.append(MeshKit.ring(s[1], s[2], s[3], s[0], s[4], ring_n))
	var unmanned: bool = bool(spec.get("unmanned", false))
	# Only a fighter's hood sits in a trough cut in the spine. An airliner or
	# a tanker has a flight deck inside the nose behind windows, and cut like a
	# fighter its pilot sat on top of the fuselage with the whole nose in front
	# of him, from the windscreen to the horizon.
	if not unmanned and bool(spec.get("canopy_opens", true)):
		_cut_cockpit(rings, cz_a, cz_b, float(cp0["y"]) - 0.62)
	# The tail between the hinge and the end of the ramp is not airframe: the
	# belly is the ramp, the rest of it below the hold's ceiling the upper
	# cargo door. Each keeps its own panels, outside and in.
	var tail_cut := {"ramp": [], "door": []}
	var cut_out := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> bool:
		if not zones.is_empty():
			var zi: int = FlightDeck.zone_at(zones, (a + b + c + d) * 0.25, stations)
			if zi >= 0:
				var zid: String = zones[zi]["id"]
				if not zone_quads.has(zid):
					zone_quads[zid] = []
				(zone_quads[zid] as Array).append([a, b, c, d, n])
				return true
		var k: String = _tail_piece((a + b + c + d) * 0.25, n, ramp_z, hold_top)
		if k == "":
			return false
		(tail_cut[k] as Array).append([a, b, c, d, n])
		return true
	MeshKit.loft(st, rings, Vector3(0, 0, sections[int(sections.size() * 0.5)][0]),
		true, true, false, cut_out)
	var deck_parts: Array = []
	if deck:
		FlightDeck.build_glass(root, zones, zone_quads, FlightDeck.clear_glass(sh["glass"]),
			MeshKit.mat(Color(0.10, 0.10, 0.11), 0.7, 0.1))
		deck_parts = FlightDeck.build_deck(root, spec, stations, zones)
		if sh.has("cabin"):
			# the cabin behind it, and the stair truck at its forward door
			var cabin: Node3D = FlightDeck.build_cabin(root, spec, stations)
			out["cabin"] = cabin
			var ex: Dictionary = cabin.get_meta("exit")
			var ground := INF
			for g in spec["gear"]:
				ground = minf(ground, (g["pos"] as Vector3).y - float(g["r"]))
			var top := Vector3(float(ex["x"]), float(sh["cabin"]["floor"]),
				(float(ex["z0"]) + float(ex["z1"])) * 0.5)
			var run: float = (top.y - ground) / tan(deg_to_rad(36.0))
			var stairs_n: Node3D = FlightDeck.build_airstairs(root, top,
				Vector3(top.x - run, ground, top.z))
			stairs_n.visible = false
			out["airstairs"] = stairs_n
	# The hold's lining: the fuselage's own sections a little in from the
	# skin, from the bulkhead at the front of the hold to the tail. A box of
	# flat walls and a low flat ceiling inside a round fuselage was what the
	# hold was, and from inside -- or in through the open tail -- it was a
	# shed parked in an aeroplane. Lined to the end, too: the outer skin is
	# one sided, and from in the tail you looked out through it.
	var lining_st: SurfaceTool = null
	var lining_rings: Array = []
	if sh.has("hold"):
		for sx in stations:
			if float(sx[0]) >= hold_front - 0.01:
				lining_rings.append(MeshKit.ring(maxf(float(sx[1]) - LINING, 0.05),
					maxf(float(sx[2]) - LINING, 0.05), sx[3], sx[0], sx[4], 12))
		if lining_rings.size() > 1:
			lining_st = MeshKit.begin()
			var cut_in := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> bool:
				# the same pieces, by where the panel is and which way the
				# skin outside it faces
				var k: String = _tail_piece((a + b + c + d) * 0.25, -n, ramp_z, hold_top)
				if k == "":
					return false
				(tail_cut[k + "_in"] as Array).append([a, b, c, d, n])
				return true
			tail_cut["ramp_in"] = []
			tail_cut["door_in"] = []
			# the bulkhead faces aft, into the hold -- with the doorway up to
			# the flight deck through it, where there is one
			MeshKit.loft(lining_st, lining_rings, Vector3(0, 0, hold_front - 10.0),
				not deck, false, true, cut_in)
			if deck:
				FlightDeck.bulkhead(lining_st, lining_rings[0], Vector3(0, 0, 1),
					FlightDeck.deck_of(spec).get("door", []))
			# frames round it every metre and a half, standing off the lining
			var fz := hold_front + 0.8
			while fz < ramp_z.x - 0.3:
				var fs: Array = _section_at(stations, fz)
				var fr: Array = []
				for dz in [-0.05, 0.05]:
					fr.append(MeshKit.ring(float(fs[1]) - LINING - 0.09, float(fs[2]) - LINING - 0.09,
						fs[3], fz + dz, fs[4], 12))
				MeshKit.loft(lining_st, fr, Vector3(0, 0, fz), false, false, true)
				fz += 1.5

	# wings: the trailing edge is carved off and rebuilt as hinged flaperons
	var wing: Dictionary = sh["wing"].duplicate(true)
	var wspan: float = spec["span"]
	var c_root: float = 0.048 * wspan
	var c_tip: float = 0.030 * wspan
	var raw_poly: Array = wing["poly"]
	var te_tip: Vector2 = raw_poly[raw_poly.size() - 2]
	var te_root: Vector2 = raw_poly[raw_poly.size() - 1]
	var cut: Array = raw_poly.duplicate()
	cut[cut.size() - 2] = te_tip - Vector2(0.0, c_tip)
	cut[cut.size() - 1] = te_root - Vector2(0.0, c_root)
	wing["poly"] = cut
	# ventral strakes stay part of the shell
	for f in sh.get("vents", []):
		_add_fin(st, f, 1.0)
		_add_fin(st, f, -1.0)
	# vertical tails
	for f in sh.get("fins", []):
		var fin: Dictionary = f.duplicate(true)
		var fp: Array = fin["poly"]
		# poly is (z, height) ordered root-fwd, tip-fwd, tip-aft, root-aft
		var hinge_root: float = lerpf(fp[0].x, fp[3].x, 0.66)
		var hinge_tip: float = lerpf(fp[1].x, fp[2].x, 0.66)
		fin["poly"] = [fp[0], fp[1], Vector2(hinge_tip, fp[2].y), Vector2(hinge_root, fp[3].y)]
		var fin_sides: Array = [1.0, -1.0] if f["x"] > 0.001 else [1.0]
		for fs in fin_sides:
			var fst := MeshKit.begin()
			_add_fin(fst, fin, fs)
			var fnode := MeshKit.mi(MeshKit.finish(fst, mat_paint),
				"Fin" + ("R" if fs > 0 else "L"))
			root.add_child(fnode)
			out["parts"]["fin_" + ("r" if fs > 0 else "l")] = fnode
	# intakes: a lofted duct with a raked lip and a boundary layer splitter,
	# rather than a box stuck on the side
	for it in sh.get("intakes", []):
		var ipos: Vector3 = it["pos"]
		var isz: Vector3 = it["size"]
		var iyaw: float = deg_to_rad(float(it.get("yaw", 0.0)))
		if ipos.x > 0.01:
			_add_intake(st, ipos, isz, iyaw, 1.0, String(it.get("style", "caret")))
			_add_intake(st, Vector3(-ipos.x, ipos.y, ipos.z), isz, -iyaw, -1.0,
				String(it.get("style", "caret")))
		else:
			_add_intake(st, ipos, isz, iyaw, 1.0, String(it.get("style", "chin")))
	root.add_child(MeshKit.mi(MeshKit.finish(st, mat_paint), "Airframe"))

	for wside in [1.0, -1.0]:
		var wst := MeshKit.begin()
		_add_planform(wst, wing, wside)
		var wnode := MeshKit.mi(MeshKit.finish(wst, mat_paint),
			"Wing" + ("R" if wside > 0 else "L"))
		root.add_child(wnode)
		out["parts"]["wing_" + ("r" if wside > 0 else "l")] = wnode

	# ---------------------------------------------------- flaps and ailerons
	for side in [1.0, -1.0]:
		var wy: float = wing["y"]
		var hr := Vector3(te_root.x * side, wy, te_root.y - c_root)
		var ht := Vector3(te_tip.x * side, wy, te_tip.y - c_tip)
		var rr := Vector3(te_root.x * side, wy, te_root.y)
		var rt := Vector3(te_tip.x * side, wy, te_tip.y)
		for part in [[0.0, 0.52, "Flap"], [0.52, 1.0, "Aileron"]]:
			var t0: float = part[0]
			var t1: float = part[1]
			var quad := PackedVector3Array([
				hr.lerp(ht, t0), hr.lerp(ht, t1), rr.lerp(rt, t1), rr.lerp(rt, t0)])
			# The hinge line runs outboard, so the two wings' axes point in
			# opposite world directions. That is exactly what an aileron wants
			# and exactly what a flap does not: both flaps must go down
			# together, so the left one's axis is flipped to match the right.
			var axis := (ht - hr).normalized()
			if String(part[2]) == "Flap" and side < 0.0:
				axis = -axis
			var node := _hinged(quad, hr.lerp(ht, t0), axis, Vector3.UP,
				lerpf(0.10, 0.06, t0), mat_paint, str(part[2]))
			root.add_child(node)
			if part[2] == "Flap":
				out["flaps"].append(node)
			else:
				out["ailerons"].append({"node": node, "side": side})

	# ---------------------------------------------------------------- rudders
	for f in sh.get("fins", []):
		var sides: Array = [1.0, -1.0] if f["x"] > 0.001 else [1.0]
		for side in sides:
			var fp: Array = f["poly"]
			var cant: float = deg_to_rad(float(f["cant"])) * float(side)
			var up_f := Vector3(sin(cant), cos(cant), 0.0)
			var fwd_f := Vector3(0, 0, 1)
			var org := Vector3(f["x"] * side, 0, 0)
			var conv := func(pt: Vector2) -> Vector3:
				return org + fwd_f * pt.x + up_f * pt.y
			var h_root: float = lerpf(fp[0].x, fp[3].x, 0.66)
			var h_tip: float = lerpf(fp[1].x, fp[2].x, 0.66)
			var p_root: Vector3 = conv.call(Vector2(h_root, fp[3].y))
			var p_tip: Vector3 = conv.call(Vector2(h_tip, fp[2].y))
			var quad := PackedVector3Array([p_root, p_tip,
				conv.call(fp[2]), conv.call(fp[3])])
			var nrm := fwd_f.cross(up_f).normalized()
			var node := _hinged(quad, p_root, (p_tip - p_root).normalized(), nrm,
				f["t"] * 0.42, mat_paint, "Rudder")
			node.set_meta("side", side)
			root.add_child(node)
			out["rudders"].append(node)

	# ---------------------------------------------------------------- canopy
	var cp: Dictionary = sh["canopy"]
	var opens: bool = bool(spec.get("canopy_opens", true))
	var hinge_pt := Vector3(0.0, cp["y"], cp["z1"] + 0.15)
	var canopy_hinge := Node3D.new()
	canopy_hinge.name = "CanopyHinge"
	canopy_hinge.position = hinge_pt
	root.add_child(canopy_hinge)
	if opens:
		out["canopy"] = canopy_hinge
		out["parts"]["canopy"] = canopy_hinge
	var cst := MeshKit.begin()
	# A transport or a gunship has a flight deck with windows let into the nose,
	# not a blown bubble sitting proud of the spine. Anything that does not open
	# its hood gets glazing that follows the fuselage instead.
	if not opens and not deck:
		var gz0: float = cp["z0"]
		var gz1: float = cp["z1"]
		var gy: float = cp["y"]
		var gw: float = cp["w"]
		var panes := 5
		for i in panes:
			var f0 := float(i) / float(panes)
			var f1 := float(i + 1) / float(panes)
			var a0: float = lerpf(-1.05, 1.05, f0)
			var a1: float = lerpf(-1.05, 1.05, f1)
			var p0 := Vector3(sin(a0) * gw, gy + cos(a0) * 0.30, gz0)
			var p1 := Vector3(sin(a1) * gw, gy + cos(a1) * 0.30, gz0)
			var q0 := Vector3(sin(a0) * gw * 0.92, gy + cos(a0) * 0.26, gz1)
			var q1 := Vector3(sin(a1) * gw * 0.92, gy + cos(a1) * 0.26, gz1)
			MeshKit.quad(cst, p0, p1, q1, q0, Vector3(0, gy, (gz0 + gz1) * 0.5))
	elif opens:
		var crings := []
		var steps := 9
		for i in steps + 1:
			var t := float(i) / float(steps)
			var z: float = lerpf(cp["z0"], cp["z1"], t)
			var k := pow(sin(PI * clampf(t * 0.94 + 0.06, 0.0, 1.0)), 0.55)
			crings.append(MeshKit.ring(cp["w"] * k, cp["h"] * k, cp["y"], z, 2.4, 10))
		MeshKit.loft(cst, crings, Vector3(0, cp["y"], (cp["z0"] + cp["z1"]) * 0.5))
	var canopy_mi := MeshKit.mi(MeshKit.finish(cst, mat_glass), "Canopy")
	canopy_mi.position = -hinge_pt
	# A drone has no glazing: there is nobody in it to see out.
	if not unmanned:
		canopy_hinge.add_child(canopy_mi)

	# boarding ladder, shown while the canopy is up
	var lad := MeshKit.begin()
	var lx: float = -(cp["w"] + 0.85)
	var lz: float = lerpf(cp["z0"], cp["z1"], 0.62)
	for i in 4:
		var yy: float = cp["y"] - 0.55 - float(i) * 0.46
		MeshKit.box(lad, Vector3(0.44, 0.05, 0.13), Vector3(lx, yy, lz))
	MeshKit.box(lad, Vector3(0.07, 2.1, 0.07), Vector3(lx - 0.20, cp["y"] - 1.25, lz))
	MeshKit.box(lad, Vector3(0.07, 2.1, 0.07), Vector3(lx + 0.20, cp["y"] - 1.25, lz))
	var lad_mi := MeshKit.mi(MeshKit.finish(lad, MeshKit.mat(Color(0.72, 0.70, 0.20), 0.7, 0.2)), "Ladder")
	lad_mi.visible = false
	root.add_child(lad_mi)
	if opens:
		out["ladder"] = lad_mi
		out["ladder_pos"] = Vector3(lx - 0.55, 0.0, lz)
	elif not unmanned:
		# airliners and transports board through a door on the forward left
		var door := MeshKit.begin()
		var dz: float = lerpf(cp["z0"], cp["z1"], 0.75) + 1.2
		# an airliner's is the cabin's forward door, where its stairs go
		if sh.has("cabin"):
			dz = (float(sh["cabin"]["door"][0]) + float(sh["cabin"]["door"][1])) * 0.5
		var dw: float = 0.0
		for sec in sections:
			if absf(sec[0] - dz) < 3.0:
				dw = maxf(dw, sec[1])
		if sh.has("cabin"):
			# on a hinge at its forward edge: shut in the skin in the air,
			# swung out while the stairs are at it (`Aircraft._animate`)
			# cut from the skin (`FlightDeck.zones`), so it is the shape of
			# the hole it shuts, and the hole is really there when it is open
			var dq: Array = zone_quads.get("cabin_door", [])
			if not dq.is_empty():
				var jamb := MeshKit.begin()
				var hinge_n: Node3D = FlightDeck.build_cabin_door(dq, mat_paint,
					MeshKit.mat(Color(0.80, 0.80, 0.78), 0.85, 0.0), jamb)
				root.add_child(hinge_n)
				root.add_child(MeshKit.mi(MeshKit.finish(jamb,
					MeshKit.mat(Color(0.55, 0.56, 0.58), 0.6, 0.2)), "DoorFrame"))
				out["cabin_door"] = hinge_n
		else:
			MeshKit.box(door, Vector3(0.10, 1.85, 0.85), Vector3(-dw + 0.05, cp["y"] - 1.35, dz))
		var dmi := MeshKit.mi(MeshKit.finish(door,
			MeshKit.mat(Color(0.20, 0.21, 0.23), 0.7, 0.1)), "Door")
		root.add_child(dmi)
		out["ladder_pos"] = Vector3(-dw - 1.1, 0.0, dz)

	# ---------------------------------------------------------------- nozzles
	# A vectoring aircraft gets each nozzle on its own pivot so it can actually
	# swivel; everything else keeps them baked into the one mesh.
	var vector_nozzles: bool = float(spec.get("tvc_pitch", 0.0)) > 0.0 \
		or float(spec.get("tvc_yaw", 0.0)) > 0.0
	var nst := MeshKit.begin()
	var nozzles: Array = sh["nozzles"]
	var round_nozzle: bool = sh["nozzle_kind"] == "round"
	var nr := 0.62 if round_nozzle else 0.55
	for n_i in nozzles.size():
		var n: Vector3 = nozzles[n_i] if not vector_nozzles else Vector3.ZERO
		var nst_local := MeshKit.begin() if vector_nozzles else nst
		if round_nozzle:
			# convergent-divergent can: shroud, feathered petals, then the throat
			# capped: the shroud was a tube open at both ends, so between the
			# petals and the burner cone there was a ring you saw straight
			# through the aeroplane by. Both caps are hidden, one in the
			# fuselage and one behind the burner.
			MeshKit.cone(nst_local, nr * 1.16, nr * 1.10, -1.7, -0.55, n, 14, true)
			var petals := 12
			for i in petals:
				var a0 := TAU * float(i) / float(petals)
				var a1 := TAU * float(i + 0.82) / float(petals)
				var r_in := nr * 1.10
				var r_out := nr * 0.80
				var quad := PackedVector3Array([
					n + Vector3(cos(a0) * r_in, sin(a0) * r_in, -0.55),
					n + Vector3(cos(a1) * r_in, sin(a1) * r_in, -0.55),
					n + Vector3(cos(a1) * r_out, sin(a1) * r_out, 0.62),
					n + Vector3(cos(a0) * r_out, sin(a0) * r_out, 0.62)])
				MeshKit.quad(nst_local, quad[0], quad[1], quad[2], quad[3], n)
				# and its inner face, seen down the nozzle
				var pn: Vector3 = (quad[1] - quad[0]).cross(quad[3] - quad[0]).normalized()
				if pn.dot((quad[0] + quad[2]) * 0.5 - n) > 0.0:
					pn = -pn
				MeshKit.quad_n(nst_local, quad[0], quad[1], quad[2], quad[3], pn)
			MeshKit.cone(nst_local, nr * 0.78, nr * 0.66, 0.62, 1.05, n, 12, false)
			MeshKit.cone_in(nst_local, nr * 0.76, nr * 0.64, 0.62, 1.05, n, 12)
		else:
			# two dimensional vectoring nozzle: flat upper and lower ramps
			var hw := nr * 0.92
			for sy in [-1.0, 1.0]:
				var ramp := PackedVector2Array([Vector2(-hw, -1.5), Vector2(hw, -1.5),
					Vector2(hw * 0.86, 0.75), Vector2(-hw * 0.86, 0.75)])
				MeshKit.prism(nst_local, ramp, Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0),
					PackedFloat32Array([0.07, 0.07, 0.05, 0.05]),
					n + Vector3(0, sy * nr * 0.72, 0))
			for sx in [-1.0, 1.0]:
				var side := PackedVector2Array([Vector2(-nr * 0.80, -1.5), Vector2(nr * 0.80, -1.5),
					Vector2(nr * 0.66, 0.75), Vector2(-nr * 0.66, 0.75)])
				MeshKit.prism(nst_local, side, Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0),
					PackedFloat32Array([0.06, 0.06, 0.05, 0.05]), n + Vector3(sx * hw, 0, 0))
		if vector_nozzles:
			var pivot := Node3D.new()
			pivot.name = "Nozzle%d" % n_i
			pivot.position = nozzles[n_i]
			pivot.add_child(MeshKit.mi(MeshKit.finish(nst_local, mat_dark), "Can"))
			root.add_child(pivot)
			out["nozzles"].append(pivot)
	# nose probe
	MeshKit.cone(nst, 0.05, 0.005, 0.0, -1.1, Vector3(0, sections[0][3], sections[0][0]), 6)
	root.add_child(MeshKit.mi(MeshKit.finish(nst, mat_dark), "Nozzles"))

	# A high-bypass turbofan has no reheat, so nothing in its exhaust glows. The
	# afterburner *plume* was already suppressed for these, but the cone inside
	# the nozzle was lit regardless and `_animate` drives it to seven times
	# emission at full throttle — so the A-10 still had two orange afterburners
	# out of engines that physically cannot light one.
	var has_reheat: bool = float(spec.get("thrust_ab", 0.0)) \
		> float(spec.get("thrust_mil", 1.0)) * 1.04
	var glow_mat: StandardMaterial3D = MeshKit.mat(Color(0.05, 0.03, 0.02), 0.4, 0.0,
		Color(0.55, 0.16, 0.05)) if has_reheat \
		else MeshKit.mat(Color(0.045, 0.045, 0.05), 0.75, 0.05)
	for n in nozzles:
		var gst := MeshKit.begin()
		MeshKit.cone(gst, nr * 0.72, nr * 0.30, -0.5, 0.5, Vector3.ZERO, 12, true)
		var gmi := MeshKit.mi(MeshKit.finish(gst, glow_mat), "Burner")
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var host: Node3D = root
		if vector_nozzles:
			for pv in out["nozzles"]:
				if (pv as Node3D).position.is_equal_approx(n):
					host = pv
					break
		gmi.position = Vector3.ZERO if host != root else n
		host.add_child(gmi)
		# only a reheated engine is handed to the animation to be lit
		if has_reheat:
			out["burners"].append(gmi)

	# Afterburner plume. A flat additive cone just reads as a grey paper cone, so
	# this shades along the axis: white hot at the throat, through the blue
	# stoichiometric core, out to orange, with shock diamonds and an edge falloff
	# so it looks like a volume of burning gas.
	var flame_sh := Shader.new()
	flame_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float plume_len = 4.2;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform float flicker = 0.0;
varying float axial;
varying float radial;
void vertex() {
	axial = clamp(VERTEX.z / plume_len, 0.0, 1.0);
	radial = clamp(length(VERTEX.xy) / max(plume_len * 0.16, 0.001), 0.0, 1.0);
}
void fragment() {
	float t = axial;
	vec3 core = vec3(1.00, 0.96, 0.90);
	vec3 blue = vec3(0.42, 0.62, 1.00);
	vec3 warm = vec3(1.00, 0.46, 0.12);
	vec3 col = mix(core, blue, smoothstep(0.02, 0.22, t));
	col = mix(col, warm, smoothstep(0.45, 0.95, t));
	// shock diamonds down the first half of the plume
	float diamonds = 0.55 + 0.45 * sin(t * 34.0) * exp(-t * 5.0);
	float edge = 1.0 - smoothstep(0.35, 1.0, radial);
	float fade = (1.0 - smoothstep(0.55, 1.0, t)) * (0.35 + 0.65 * heat);
	ALBEDO = col * diamonds;
	ALPHA = edge * fade * (0.85 + flicker);
}
"""
	var flame_mat := ShaderMaterial.new()
	flame_mat.shader = flame_sh
	flame_mat.set_shader_parameter("plume_len", 4.2)
	flame_mat.set_shader_parameter("heat", 1.0)
	# over the cloud deck and the air shells, as the smoke trails are
	flame_mat.render_priority = 6
	# no reheat, no plume either
	for n in (nozzles if has_reheat else []):
		var fst := MeshKit.begin()
		MeshKit.cone(fst, nr * 0.80, 0.03, 0.0, 4.2, Vector3.ZERO, 8, false)
		var fmi := MeshKit.mi(MeshKit.finish(fst, flame_mat.duplicate()), "AB")
		fmi.position = n + Vector3(0, 0, 0.5)
		fmi.scale = Vector3(0.001, 0.001, 0.001)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fmi)
		out["ab"].append(fmi)

	# ------------------------------------------------------------- cargo hold
	# A walkable interior carried as a child of the airframe. Occupants are
	# parented into it, so they inherit the aircraft motion exactly and never
	# fight the flight physics.
	if sh.has("hold"):
		var hd: Dictionary = sh["hold"]
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = hd["pos"]
		hold.set_meta("half", hd["half"])          # Vector3: x, headroom, z
		var hw: Vector3 = hd["half"]
		# Lighter, and never quite black: it was dark grey with nothing to
		# light it but what came in at the ramp, and from the front of a
		# C-17's hold you could not see the far end of it.
		var mat_hold := MeshKit.mat(Color(0.46, 0.48, 0.47), 0.9, 0.05, Color(0.035, 0.036, 0.035))
		var hold_st := MeshKit.begin()
		# the floor, as wide as the fuselage is at that height
		var fw: float = hw.x
		var mid: Array = _section_at(stations, hd["pos"].z)
		var w_floor: float = _half_width(mid, hd["pos"].y, LINING)
		if w_floor > 0.5:
			fw = w_floor
		MeshKit.box(hold_st, Vector3(fw * 2.0, 0.14, hw.z * 2.0), Vector3(0, -0.07, 0))
		hold.add_child(MeshKit.mi(MeshKit.finish(hold_st, mat_hold), "Shell"))
		# strip lights down the ceiling, either side
		var lamps := MeshKit.begin()
		var top_y: float = float(mid[3]) + float(mid[2]) - LINING - 0.12 - hd["pos"].y
		for sx in [-0.45, 0.45]:
			var lamp_z: float = -hw.z + 1.0
			while lamp_z < hw.z - 0.8:
				MeshKit.box(lamps, Vector3(0.12, 0.04, 1.1), Vector3(sx * fw * 0.6, top_y - absf(sx) * 0.15, lamp_z))
				lamp_z += 2.4
		var lamp_mi := MeshKit.mi(MeshKit.finish(lamps,
			MeshKit.mat(Color(0.9, 0.9, 0.85), 0.5, 0.0, Color(0.9, 0.88, 0.78))), "Lamps")
		lamp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hold.add_child(lamp_mi)
		if lining_st != null:
			var lmi := MeshKit.mi(MeshKit.finish(lining_st, mat_hold), "Lining")
			lmi.position = -hold.position
			hold.add_child(lmi)
		# crates bolted to the floor: part of the hold, so they never drift
		var crate_st := MeshKit.begin()
		# and solid, to anything driven about in the hold (`Tank._hits_cargo`)
		hold.set_meta("crates", hd.get("crates", []))
		for c in hd.get("crates", []):
			MeshKit.box(crate_st, c[1], c[0])
		hold.add_child(MeshKit.mi(MeshKit.finish(crate_st,
			MeshKit.mat(Color(0.34, 0.32, 0.24), 0.95, 0.0)), "Cargo"))
		# Where a man can walk in it (`Walker._step_in_frame`): the floor,
		# round the crates, and -- with a flight deck ahead of it -- up the
		# stairs at the front and through the doorway to it.
		var solids: Array = []
		for c in hd.get("crates", []):
			solids.append([c[0], c[1]])
		var walk: Array = [{"x0": -(fw - 0.35), "x1": fw - 0.35, "z0": -hw.z + 0.35, "z1": hw.z + 0.05,
			"y0": 0.0, "y1": 0.0}]
		hold.set_meta("ramp_len", float(hd.get("ramp_len", hw.z * 0.62)))
		if deck:
			var fdk: Dictionary = FlightDeck.deck_of(spec)
			var hp: Vector3 = hd["pos"]
			var deck_door: Array = fdk["door"]
			var dfl: float = float(fdk["floor"]) - hp.y
			var front: float = -hw.z
			var slen: float = float(hd.get("stair_len", 2.6))
			var sx0: float = float(deck_door[0]) + 0.1
			var sx1: float = float(deck_door[1]) - 0.1
			walk.append({"x0": sx0, "x1": sx1, "z0": front - 0.35, "z1": front + slen,
				"y0": dfl, "y1": 0.0})
			var dw: float = _half_width(_section_at(stations, float(fdk["hips_z"])),
				float(fdk["floor"]) + 0.3, LINING) - 0.35
			walk.append({"x0": -dw, "x1": dw, "z0": float(fdk["panel_z"]) + 0.75 - hp.z,
				"z1": front - 0.15, "y0": dfl, "y1": dfl})
			for sd in FlightDeck.deck_solids(fdk, hp.y):
				solids.append([(sd[0] as Vector3) - Vector3(0, 0, hp.z), sd[1]])
			hold.set_meta("helm", FlightDeck.helm_of(fdk, hp.y) - Vector3(0, 0, hp.z))
			var stair_st := MeshKit.begin()
			var s_bot := Vector3((sx0 + sx1) * 0.5, 0.0, front + slen)
			var s_top := Vector3((sx0 + sx1) * 0.5, dfl, front - 0.30)
			FlightDeck.stairs(stair_st, s_bot, s_top, sx1 - sx0 + 0.2)
			hold.set_meta("treads", [[s_bot, s_top, sx1 - sx0 + 0.2, 0.2]])
			hold.add_child(MeshKit.mi(MeshKit.finish(stair_st,
				MeshKit.mat(Color(0.36, 0.37, 0.36), 0.85, 0.3)), "Stairs"))
		hold.set_meta("walk", walk)
		hold.set_meta("solid", solids)
		# and what is over his head, to duck under (`FlightDeck.roof_at`)
		hold.set_meta("stations", stations)
		hold.set_meta("origin", hd["pos"])
		if deck:
			hold.set_meta("overhead", [FlightDeck.overhead_of(FlightDeck.deck_of(spec), stations)])
		# The rear ramp: one piece, the belly outside and the deck on top of
		# it. Shut, it lies along the underside of the tail, rising with it;
		# lowered, it is the flat deck tipped down that men walk up (see
		# `Walker._ramp_floor`).
		var ramp := Node3D.new()
		ramp.name = "Ramp"
		ramp.position = Vector3(0, 0, hw.z)
		var hinge: Vector3 = hold.position + ramp.position
		var run: float = ramp_z.y - ramp_z.x
		var s0: Array = _section_at(stations, ramp_z.x)
		var s1: Array = _section_at(stations, ramp_z.y)
		# shut, at the angle the belly rises at between the hinge and the end
		var rise: float = atan2((float(s1[3]) - float(s1[2])) - (float(s0[3]) - float(s0[2])), run)
		rise = clampf(rise, 0.0, deg_to_rad(40.0))
		ramp.set_meta("shut_angle", rise)
		var to_ramp := Basis(Vector3.RIGHT, rise)      # the shut ramp's frame
		var rst := MeshKit.begin()
		var steps := 6
		var prev: Array = []
		var deck_w := PackedFloat32Array()
		for k in steps + 1:
			var t: float = float(k) / float(steps)
			var z: float = ramp_z.x + run * t
			var y: float = hinge.y + run * t * tan(rise)
			var w: float = _half_width(_section_at(stations, z), y, LINING + 0.04)
			w = clampf(w, 0.3, hw.x)
			deck_w.append(w)
			var row: Array = [Vector3(-w, y, z), Vector3(w, y, z), Vector3(w, y - 0.14, z),
				Vector3(-w, y - 0.14, z)]
			for i in 4:
				row[i] = to_ramp * ((row[i] as Vector3) - hinge)
			if not prev.is_empty():
				var up: Vector3 = Vector3.UP
				MeshKit.quad_n(rst, prev[0], prev[1], row[1], row[0], up)
				MeshKit.quad_n(rst, prev[3], prev[2], row[2], row[3], -up)
				MeshKit.quad_n(rst, prev[1], prev[2], row[2], row[1], Vector3.RIGHT)
				MeshKit.quad_n(rst, prev[0], prev[3], row[3], row[0], Vector3.LEFT)
			prev = row
		MeshKit.quad_n(rst, prev[0], prev[1], prev[2], prev[3], Vector3.BACK)
		# what can be stood on, from the hinge to the end (`Walker._ramp_half`)
		ramp.set_meta("deck_w", deck_w)
		ramp.add_child(MeshKit.mi(MeshKit.finish(rst,
			MeshKit.mat(Color(0.27, 0.28, 0.27), 0.9, 0.1)), "RampDeck"))
		var skin_st := MeshKit.begin()
		var lin_st := MeshKit.begin()
		for q in tail_cut["ramp"]:
			MeshKit.quad_n(skin_st, to_ramp * (q[0] - hinge), to_ramp * (q[1] - hinge),
				to_ramp * (q[2] - hinge), to_ramp * (q[3] - hinge), to_ramp * (q[4] as Vector3))
		for q in tail_cut.get("ramp_in", []):
			MeshKit.quad_n(lin_st, to_ramp * (q[0] - hinge), to_ramp * (q[1] - hinge),
				to_ramp * (q[2] - hinge), to_ramp * (q[3] - hinge), to_ramp * (q[4] as Vector3))
		ramp.add_child(MeshKit.mi(MeshKit.finish(skin_st, mat_paint), "RampSkin"))
		ramp.add_child(MeshKit.mi(MeshKit.finish(lin_st, mat_hold), "RampLining"))
		ramp.rotation.x = -rise
		hold.add_child(ramp)
		# The upper cargo door: the rest of the tail over the ramp, which goes
		# up into the tail as the ramp goes down -- not down with it.
		var door := Node3D.new()
		door.name = "CargoDoor"
		var pivot := Vector3(0, hold_top, ramp_z.x)
		door.position = pivot - hold.position
		var dst := MeshKit.begin()
		var dlin := MeshKit.begin()
		var low := 0.0
		for q in tail_cut["door"]:
			for c in 4:
				low = minf(low, (q[c] as Vector3).y - pivot.y)
			MeshKit.quad_n(dst, q[0] - pivot, q[1] - pivot, q[2] - pivot, q[3] - pivot, q[4])
		for q in tail_cut.get("door_in", []):
			MeshKit.quad_n(dlin, q[0] - pivot, q[1] - pivot, q[2] - pivot, q[3] - pivot, q[4])
		door.add_child(MeshKit.mi(MeshKit.finish(dst, mat_paint), "DoorSkin"))
		door.add_child(MeshKit.mi(MeshKit.finish(dlin, mat_hold), "DoorLining"))
		# how far it has to go up to be clear of the opening
		door.set_meta("lift", -low)
		hold.add_child(door)
		out["cargo_door"] = door
		root.add_child(hold)
		out["hold"] = hold
		out["ramp"] = ramp

	# ---------------------------------------------------------------- podded fans
	for pod in sh.get("pods", []):
		for pside in [1.0, -1.0]:
			var pp: Vector3 = pod["pos"]
			pp = Vector3(pp.x * pside, pp.y, pp.z)
			var pr: float = pod["r"]
			var pl: float = pod["len"]
			var pst := MeshKit.begin()
			MeshKit.cone(pst, pr * 0.86, pr, -pl * 0.5, -pl * 0.18, pp, 12, false)
			MeshKit.cone(pst, pr, pr * 0.90, -pl * 0.18, pl * 0.5, pp, 12, false)
			MeshKit.box(pst, Vector3(0.22, 1.05, pl * 0.34), pp + Vector3(0, pr * 0.8, -pl * 0.1))
			root.add_child(_mounted(MeshKit.mi(MeshKit.finish(pst, mat_paint), "Nacelle")))
			var fst2 := MeshKit.begin()
			# the inside of the cowling, from the lip to the tailpipe
			MeshKit.cone_in(fst2, pr * 0.84, pr * 0.97, -pl * 0.5, -pl * 0.18, pp, 12)
			MeshKit.cone_in(fst2, pr * 0.97, pr * 0.87, -pl * 0.18, pl * 0.5, pp, 12)
			MeshKit.cone(fst2, pr * 0.80, pr * 0.20, -pl * 0.42, -pl * 0.18, pp, 12, true)
			# turbine bullet in the tailpipe. Without it the nacelle was a tube
			# open at the back and you could see through the engine.
			MeshKit.cone(fst2, pr * 0.74, pr * 0.26, pl * 0.5, pl * 0.28, pp, 12, true)
			root.add_child(_mounted(MeshKit.mi(MeshKit.finish(fst2, mat_dark), "FanFace")))

	# ------------------------------------------------------- side firing battery
	# Barrels run out through the port side of the belly, the way a gunship
	# actually carries them, rather than hanging off pylons.
	# The barrels are on trunnions, so they are built as their own nodes and
	# aimed. Merged into the airframe mesh they could not move at all: the
	# battery sat at a fixed depression while the rounds flew off to wherever
	# the sensor was pointing, so the guns visibly had nothing to do with the
	# fire coming out of them.
	var sg: Array = sh.get("side_guns", [])
	if not sg.is_empty():
		var fixed := MeshKit.begin()
		var mounts := Node3D.new()
		mounts.name = "SideGuns"
		for gi in sg.size():
			var g: Dictionary = sg[gi]
			var at: Vector3 = g["pos"]
			var barrel: float = g["length"]
			var rad: float = g["radius"]
			# sponson blister and recoil housing stay on the fuselage
			MeshKit.box(fixed, Vector3(0.55, rad * 4.0, rad * 7.0),
				at + Vector3(0.10, 0, 0))
			MeshKit.box(fixed, Vector3(rad * 8.0, rad * 4.0, rad * 4.0),
				at + Vector3(rad * 5.0, 0, 0))
			# trunnion and barrel, in the mount's own frame: built straight out
			# to port along -X, and the rest depression is the mount's own
			# rotation, so aiming it is a matter of setting that rotation.
			var gst := MeshKit.begin()
			var out_dir := Vector3(-1.0, 0.0, 0.0)
			var seg := 9
			for i in seg:
				var t0 := float(i) / float(seg)
				var t1 := float(i + 1) / float(seg)
				var r0: float = lerpf(rad * 1.55, rad, t0)
				var r1: float = lerpf(rad * 1.55, rad, t1)
				var a := out_dir * (barrel * t0)
				var b := out_dir * (barrel * t1)
				var ring_a := MeshKit.ring(r0, r0, 0.0, 0.0, 2.0, 8)
				var ring_b := MeshKit.ring(r1, r1, 0.0, 0.0, 2.0, 8)
				var fa := PackedVector3Array()
				var fb := PackedVector3Array()
				for k in ring_a.size():
					fa.append(a + Vector3(0, ring_a[k].y, ring_a[k].x))
					fb.append(b + Vector3(0, ring_b[k].y, ring_b[k].x))
				MeshKit.loft(gst, [fa, fb], (a + b) * 0.5, false, false)
			if rad > 0.09:
				MeshKit.box(gst, Vector3(0.34, rad * 3.0, rad * 3.0),
					out_dir * barrel)
			var mount := MeshKit.mi(MeshKit.finish(gst, mat_dark), "Gun%d" % gi)
			mount.position = at
			mount.rotation = Vector3(0.0, 0.0,
				deg_to_rad(float(g.get("depress", 10.0))))
			mounts.add_child(mount)
		root.add_child(MeshKit.mi(MeshKit.finish(fixed, mat_dark), "GunSponsons"))
		root.add_child(mounts)

	# ------------------------------------------------------------------ rotors
	for ro in sh.get("rotors", []):
		var hub := Node3D.new()
		hub.name = "Rotor"
		hub.position = ro["pos"]
		if ro.get("axis", "y") == "x":
			hub.rotation = Vector3(0, 0, deg_to_rad(90.0))     # tail rotor
		else:
			hub.rotation = Vector3(deg_to_rad(-float(ro.get("tilt", 0.0))), 0, 0)
		var rr: float = ro["radius"]
		var blades: int = int(ro.get("blades", 4))
		var bst := MeshKit.begin()
		MeshKit.cone(bst, 0.30, 0.22, -0.30, 0.30, Vector3.ZERO, 8)
		for bnum in blades:
			var ang := TAU * float(bnum) / float(blades)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var blade := PackedVector2Array([Vector2(0.30, -0.02), Vector2(rr, -0.02),
				Vector2(rr, 0.02), Vector2(0.30, 0.02)])
			MeshKit.prism(bst, blade, dir, Vector3(0, 1, 0), dir.cross(Vector3(0, 1, 0)).normalized(),
				PackedFloat32Array([float(ro.get("chord", 0.36)), float(ro.get("chord", 0.36)) * 0.8,
					float(ro.get("chord", 0.36)) * 0.8, float(ro.get("chord", 0.36))]))
		hub.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "Blades"))
		# translucent disc so it reads as a spinning rotor at speed
		var dst := MeshKit.begin()
		var ring := MeshKit.ring(rr, rr, 0.0, 0.0, 2.0, 24)
		var flat := PackedVector3Array()
		for pt in ring:
			flat.append(Vector3(pt.x, 0.0, pt.y))
		MeshKit.face(dst, flat, Vector3(0, -1.0, 0))
		var dmat := MeshKit.mat(Color(0.10, 0.10, 0.11, 0.18), 0.9, 0.0)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var disc := MeshKit.mi(MeshKit.finish(dst, dmat), "Disc")
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.add_child(disc)
		root.add_child(hub)
		out["rotors"].append({"node": hub, "rate": float(ro.get("rate", 28.0)), "disc": disc})

	# ---------------------------------------------------------------- propellers
	for pr in sh.get("props", []):
		var sides: Array = [1.0, -1.0] if absf((pr["pos"] as Vector3).x) > 0.01 else [1.0]
		for pside in sides:
			var ppos: Vector3 = pr["pos"]
			ppos = Vector3(ppos.x * pside, ppos.y, ppos.z)
			# A pusher's disc is where it is asked for, at the end of the
			# fuselage, with nothing but a spinner behind it. Built as a wing
			# nacelle it got a metre-wide pod hung past the tail and its blades
			# turning inside the fuselage three metres further forward.
			var pusher: bool = bool(pr.get("pusher", false))
			if not pusher:
				var nac := MeshKit.begin()
				MeshKit.cone(nac, 0.95, 0.55, -2.6, 2.4, ppos, 10)
				root.add_child(_mounted(MeshKit.mi(MeshKit.finish(nac, mat_paint), "Nacelle")))
			var hub := Node3D.new()
			hub.name = "Prop"
			hub.position = ppos if pusher else ppos + Vector3(0, 0, -2.8)
			var bst := MeshKit.begin()
			var pr_r: float = pr["r"]
			for bnum in 4:
				var ang := TAU * float(bnum) / 4.0
				var dir := Vector3(cos(ang), sin(ang), 0.0)
				var blade := PackedVector2Array([Vector2(0.30, -0.28), Vector2(pr_r, -0.14),
					Vector2(pr_r, 0.14), Vector2(0.30, 0.30)])
				MeshKit.prism(bst, blade, dir, Vector3(0, 0, 1),
					dir.cross(Vector3(0, 0, 1)).normalized(),
					PackedFloat32Array([0.07, 0.03, 0.03, 0.07]))
			if pusher:
				MeshKit.cone(bst, 0.16, 0.02, 0.0, 0.45, Vector3.ZERO, 8)
			else:
				MeshKit.cone(bst, 0.34, 0.16, -0.5, 0.3, Vector3.ZERO, 8)
			hub.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "Blades"))
			root.add_child(_mounted(hub))
			out["props"].append(hub)

	# ------------------------------------------------------------------ canards
	if sh.has("canard"):
		var cn: Dictionary = sh["canard"]
		var cpoly: Array = cn["poly"]
		var c_xr := 1e9
		var c_zmin := 1e9
		var c_zmax := -1e9
		for pt in cpoly:
			c_xr = minf(c_xr, pt.x)
			c_zmin = minf(c_zmin, pt.y)
			c_zmax = maxf(c_zmax, pt.y)
		var c_hinge := lerpf(c_zmin, c_zmax, 0.40)
		for cside in [1.0, -1.0]:
			var pivot := Node3D.new()
			pivot.name = "Canard" + ("R" if cside > 0 else "L")
			pivot.position = Vector3(c_xr * cside, cn["y"], c_hinge)
			var cnst := MeshKit.begin()
			_add_planform(cnst, cn, cside, Vector3(-c_xr * cside, -cn["y"], -c_hinge))
			pivot.add_child(MeshKit.mi(MeshKit.finish(cnst, mat_paint), "Mesh"))
			root.add_child(pivot)
			out["canards"].append(pivot)
			out["parts"]["canard_" + ("r" if cside > 0 else "l")] = pivot

	# ---------------------------------------------------------------- stabilators
	# Optional. A flying wing has no tailplane at all: it trims and controls on
	# elevons along its own trailing edge, and asking for a stabilator it does
	# not have would only put one there.
	var stb: Dictionary = sh.get("stab", {})
	var poly: Array = stb.get("poly", [])
	var zmin := 1e9
	var zmax := -1e9
	var xr := 1e9
	for p in poly:
		zmin = minf(zmin, p.y)
		zmax = maxf(zmax, p.y)
		xr = minf(xr, p.x)
	if not poly.is_empty() and bool(stb.get("elevator", false)) and poly.size() == 4:
		# A fixed tailplane with an elevator hinged on the back of it, the way
		# a transport, an A-10 or a light aircraft is built. Everything had a
		# fighter's all-moving slab, swinging seventeen degrees each way and
		# scissoring for roll, which nothing of theirs does.
		# poly is (span, chord): root leading, tip leading, tip trailing, root trailing
		var e_root: float = lerpf(float(poly[0].y), float(poly[3].y), 0.70)
		var e_tip: float = lerpf(float(poly[1].y), float(poly[2].y), 0.70)
		var fixed_d: Dictionary = stb.duplicate()
		fixed_d["poly"] = [poly[0], poly[1], Vector2(poly[2].x, e_tip), Vector2(poly[3].x, e_root)]
		var elev_d: Dictionary = stb.duplicate()
		elev_d["poly"] = [Vector2(poly[3].x, e_root), Vector2(poly[2].x, e_tip), poly[2], poly[3]]
		elev_d["t_root"] = float(stb["t_root"]) * 0.7
		elev_d["t_tip"] = float(stb["t_tip"]) * 0.7
		for side in [1.0, -1.0]:
			var fixed_n := Node3D.new()
			fixed_n.name = "Stab" + ("R" if side > 0 else "L")
			var fst := MeshKit.begin()
			_add_planform(fst, fixed_d, side)
			fixed_n.add_child(MeshKit.mi(MeshKit.finish(fst, mat_paint), "Mesh"))
			# the elevator turns about its hinge line, root to tip
			var h0 := Vector3(float(poly[3].x) * side, float(stb["y"]), e_root)
			var h1 := Vector3(float(poly[2].x) * side, float(stb["y"]), e_tip)
			var elev := Node3D.new()
			elev.name = "Elevator"
			elev.position = h0
			elev.set_meta("hinge", (h1 - h0).normalized() * side)
			var est := MeshKit.begin()
			_add_planform(est, elev_d, side, -h0)
			elev.add_child(MeshKit.mi(MeshKit.finish(est, mat_paint), "Mesh"))
			fixed_n.add_child(elev)
			root.add_child(fixed_n)
			out["stabs"].append(elev)
			out["parts"]["stab_" + ("r" if side > 0 else "l")] = fixed_n
	elif not poly.is_empty():
		var hinge_z := lerpf(zmin, zmax, 0.42)
		for side in [1.0, -1.0]:
			var pivot := Node3D.new()
			pivot.name = "Stab" + ("R" if side > 0 else "L")
			pivot.position = Vector3(xr * side, stb["y"], hinge_z)
			var sst := MeshKit.begin()
			_add_planform(sst, stb, side, Vector3(-xr * side, -stb["y"], -hinge_z))
			pivot.add_child(MeshKit.mi(MeshKit.finish(sst, mat_paint), "Mesh"))
			root.add_child(pivot)
			out["stabs"].append(pivot)
			out["parts"]["stab_" + ("r" if side > 0 else "l")] = pivot

	# ---------------------------------------------------------------- gear
	var mat_strut := MeshKit.mat(Color(0.62, 0.64, 0.66), 0.35, 0.85)
	var mat_tyre := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.85, 0.0)
	var gear_doors: Array = []
	var well_st: SurfaceTool = null
	for gi in (spec["gear"] as Array).size():
		var g: Dictionary = spec["gear"][gi]
		var p: Vector3 = g["pos"]
		var glen: float = g["len"]
		var pivot := Node3D.new()
		pivot.name = "Gear"
		var fold: String = String(g.get("fold", ""))
		if fold != "":
			# A leg that stows in a well hangs from up inside the wing or the
			# well, not from the skin: drawn from the belly it folded half its
			# wheel out through the bottom of the aeroplane.
			var leg: float = float(g["pivot_y"]) - p.y
			pivot.position = Vector3(p.x, float(g["pivot_y"]), p.z)
			pivot.set_meta("leg", leg)
			pivot.set_meta("fold", fold)
			pivot.set_meta("fold_sign", -signf(p.x))
			_build_leg(pivot, g, leg, mat_strut, mat_tyre, mat_paint, out)
		else:
			# the leg hangs from the wheel well in the belly down to the axle
			pivot.position = Vector3(p.x, p.y + glen, p.z)
			var strut := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.085
			cyl.bottom_radius = 0.065
			cyl.height = glen
			cyl.radial_segments = 8
			strut.mesh = cyl
			strut.material_override = mat_strut
			strut.position = Vector3(0, -glen * 0.5, 0)
			pivot.add_child(strut)
			var wm := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = g["r"]
			wc.bottom_radius = g["r"]
			wc.height = g["r"] * 0.66
			wc.radial_segments = 12
			wm.mesh = wc
			wm.material_override = mat_tyre
			wm.rotation_degrees = Vector3(0, 0, 90)
			wm.position = Vector3(0, -glen, 0)
			pivot.add_child(wm)
			out["wheels"].append({"node": wm, "r": g["r"]})
		root.add_child(pivot)
		out["gear"].append(pivot)
	# the doors and wells of the legs that have them, cut from the skin
	var mat_well := MeshKit.mat(Color(0.33, 0.35, 0.37), 0.85, 0.2)
	for z in zones:
		if String(z["kind"]) != "door":
			continue
		var qs: Array = zone_quads.get(z["id"], [])
		if qs.is_empty():
			continue
		var door := FlightDeck.build_door(z, qs, stations, mat_paint, mat_well)
		root.add_child(door)
		gear_doors.append(door)
		if well_st == null:
			well_st = MeshKit.begin()
		var gz: Dictionary = spec["gear"][int(z["gear"])]
		FlightDeck.build_cavity(well_st, z, stations, float(gz["pivot_y"]) + float(gz["r"]) + 0.25)
	if well_st != null:
		root.add_child(MeshKit.mi(MeshKit.finish(well_st, mat_well), "GearWells"))
	out["gear_doors"] = gear_doors

	# ---------------------------------------------------------------- bays
	var mat_bay := MeshKit.mat(Color(0.09, 0.10, 0.11), 0.8, 0.1)
	# a bay cut from the skin is lined in the light grey bays are painted
	var mat_bay_in := MeshKit.mat(Color(0.52, 0.54, 0.56), 0.7, 0.15)
	for bay in spec["bays"]:
		var doors: Array[Node3D] = []
		if bay.has("skin"):
			# doors cut from the skin over a lined bay (see `FlightDeck.zones`)
			var bst := MeshKit.begin()
			for z in zones:
				if String(z["kind"]) != "bay" or String(z["bay"]) != String(bay["id"]):
					continue
				var qs: Array = zone_quads.get(z["id"], [])
				if qs.is_empty():
					continue
				var door := FlightDeck.build_door(z, qs, stations, mat_paint, mat_bay_in)
				root.add_child(door)
				doors.append(door)
				FlightDeck.build_cavity(bst, z, stations, float(z["top"]))
			root.add_child(MeshKit.mi(MeshKit.finish(bst, mat_bay_in), "BayLining"))
		elif bay["kind"] == "internal":
			var pv: Vector3 = bay["pivot"]
			var span: float = bay["door_span"]
			var dlen: float = bay["door_len"]
			var sides: Array = [-1.0, 1.0]
			if bay.has("side"):
				sides = [float(bay["side"])]
			# recess so the open bay reads as a cavity
			var cheek: bool = bay.get("door_kind", "belly") == "cheek"
			var cav := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cav.material_override = mat_bay
			if cheek:
				cbox.size = Vector3(span * 0.5, span * 0.9, dlen * 0.92)
				cav.position = pv + Vector3(sides[0] * span * 0.18, -span * 0.42, 0)
			else:
				cbox.size = Vector3(span * (2.0 if sides.size() > 1 else 1.0) * 0.94, 0.62, dlen * 0.94)
				cav.position = pv + Vector3(0.0 if sides.size() > 1 else sides[0] * span * 0.5, 0.30, 0)
			cav.mesh = cbox
			root.add_child(cav)
			for sd in sides:
				var hinge := Node3D.new()
				hinge.name = "Door"
				hinge.position = pv + Vector3(0, 0, 0) if cheek else pv + Vector3(sd * span, 0, 0)
				var plate := MeshInstance3D.new()
				var b := BoxMesh.new()
				if cheek:
					b.size = Vector3(0.06, span, dlen)
					plate.position = Vector3(0, -span * 0.5, 0)
				else:
					b.size = Vector3(span, 0.06, dlen)
					plate.position = Vector3(-sd * span * 0.5, 0, 0)
				plate.mesh = b
				plate.material_override = MeshKit.panelled(paint.darkened(0.06), 0.45, 0.06, 0.9)
				hinge.add_child(plate)
				hinge.set_meta("side", sd)
				root.add_child(hinge)
				doors.append(hinge)
		out["doors"][bay["id"]] = doors
		# stores
		var idx := 0
		for stn in bay["stations"]:
			var holder := Node3D.new()
			holder.name = "Store"
			_mounted(holder)
			# Hung off the wing the model actually has. The pylon positions are
			# authored by eye, and on a cropped-delta planform they missed: an
			# F-16's wingtip rails sat thirty centimetres outboard of the tip
			# and nearly two metres ahead of the tip chord, so the Sidewinders
			# floated in clear air beside the aeroplane. Anything on the wing is
			# now put back on it, with the authored position only saying WHICH
			# station it is.
			var pos: Vector3 = stn["pos"]
			if bay["kind"] == "external":
				pos = _on_wing(raw_poly, float(wing["y"]), pos,
					bool(stn.get("tip", false)),
					float(WeaponSpec.get_spec(String(stn["weapon"])).get("length", 3.0)))
			holder.position = pos
			if bay["kind"] == "external" and not stn.get("tip", false):
				var pyl := MeshInstance3D.new()
				var pb := BoxMesh.new()
				# tall enough to actually reach the wing it hangs from, rather
				# than stopping short and leaving the store floating
				pb.size = Vector3(0.16, maxf(float(wing["y"]) - pos.y, 0.42) + 0.16, 1.1)
				pyl.mesh = pb
				pyl.material_override = mat_paint
				pyl.position = Vector3(0, pb.size.y * 0.5 + 0.10, 0)
				holder.add_child(pyl)
			holder.visible = bay["kind"] == "external"
			var mi := MeshKit.mi(WeaponSpec.build_mesh(stn["weapon"]), "Round")
			mi.rotation_degrees = Vector3(0, 0, 0)
			holder.add_child(mi)
			root.add_child(holder)
			out["stores"][str(bay["id"], "#", idx)] = holder
			idx += 1

	# ---------------------------------------------------------------- lights
	# On the wingtip the aeroplane actually has. Placed from the span in the
	# data and the leading-edge z, a navigation light on a swept wing ended up
	# outboard of the tip and a metre or two ahead of it -- a red lamp hanging
	# in the air off the F-16's wing with nothing under it.
	var tip_x: float = _tip_x(raw_poly)
	var tip_c: Vector2 = _chord_at(raw_poly, tip_x)
	for l in [[-1.0, Color(1.0, 0.15, 0.15)], [1.0, Color(0.2, 1.0, 0.35)]]:
		var lm := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.09
		sp.height = 0.18
		sp.radial_segments = 6
		sp.rings = 4
		lm.mesh = sp
		lm.material_override = MeshKit.mat(Color.BLACK, 0.4, 0.0, l[1])
		lm.position = Vector3(float(l[0]) * tip_x, float(wing["y"]) + 0.05,
			lerpf(tip_c.x, tip_c.y, 0.62))
		lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(_mounted(lm))
		out["lights"].append(lm)

	# ------------------------------------------------- cockpit furniture
	# Everything is placed relative to the eye point, because a glare shield a
	# few centimetres out of place fills the whole first-person view.
	var eye := Vector3(0.0, cp["y"] - 0.10, lerpf(cp["z0"], cp["z1"], 0.34))
	var coam := MeshKit.begin()
	MeshKit.box(coam, Vector3(1.24, 0.26, 0.66), eye + Vector3(0, -0.54, -0.78))
	MeshKit.box(coam, Vector3(1.06, 0.34, 0.10), eye + Vector3(0, -0.66, -1.09))
	# The windscreen bow frames the view from the seat; seen from outside
	# through a clear hood it stood out of the canopy, so it is its own part
	# and is drawn only with the camera in the seat (`Aircraft._refresh_crew`).
	var bow := MeshKit.begin()
	for sx in [-1.0, 1.0]:
		MeshKit.box(coam, Vector3(0.13, 0.34, 1.7), eye + Vector3(sx * 0.60, -0.50, -0.10))
		# windscreen bow: high enough to frame the view instead of splitting it
		MeshKit.box(bow, Vector3(0.035, 0.66, 0.04), eye + Vector3(sx * 0.53, 0.12, -1.30))
	MeshKit.box(bow, Vector3(1.10, 0.04, 0.04), eye + Vector3(0, 0.45, -1.30))
	var bow_mi := MeshKit.mi(MeshKit.finish(bow, MeshKit.mat(Color(0.085, 0.09, 0.095), 0.92, 0.0)), "Bow")
	bow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow_mi.visible = false
	root.add_child(bow_mi)
	out["cockpit_parts"].append(bow_mi)
	out["bow"] = bow_mi
	var coam_mi := MeshKit.mi(MeshKit.finish(coam, MeshKit.mat(Color(0.085, 0.09, 0.095), 0.92, 0.0)), "Coaming")
	coam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coam_mi)
	out["cockpit_parts"].append(coam_mi)

	# ---- cockpit tub and seat -------------------------------------------
	# The trough cut into the spine above needs a floor and walls, or you see
	# straight through the aeroplane; and the pilot needs something to sit in.
	var tub := MeshKit.begin()
	var floor_y: float = cp["y"] - 0.62
	var tz0: float = minf(cp["z0"], cp["z1"]) - 0.4
	var tz1: float = maxf(cp["z0"], cp["z1"]) + 0.2
	var tlen: float = tz1 - tz0
	var tmid: float = (tz0 + tz1) * 0.5
	# Floor, low side sills and a rear bulkhead only. The first version boxed the
	# well in on all four sides at head height, which looked like a cockpit from
	# outside and like the inside of a crate from the seat: the forward wall sat
	# straight across the view. The coaming ahead of the pilot already closes
	# the front off.
	MeshKit.box(tub, Vector3(1.12, 0.05, tlen), Vector3(0, floor_y, tmid))
	for sx in [-1.0, 1.0]:
		MeshKit.box(tub, Vector3(0.06, 0.34, tlen), Vector3(sx * 0.56, floor_y + 0.17, tmid))
	MeshKit.box(tub, Vector3(1.12, 0.60, 0.06), Vector3(0, floor_y + 0.30, tz1))
	var tub_mi := MeshKit.mi(MeshKit.finish(tub,
		MeshKit.mat(Color(0.055, 0.06, 0.065), 0.95, 0.0)), "CockpitTub")
	tub_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tub_mi)
	out["cockpit_parts"].append(tub_mi)

	# ejection seat: pan, back, headbox
	var seat := MeshKit.begin()
	var seat_z: float = lerpf(cp["z0"], cp["z1"], 0.62)
	MeshKit.box(seat, Vector3(0.52, 0.09, 0.52), Vector3(0, floor_y + 0.20, seat_z))
	MeshKit.box(seat, Vector3(0.52, 0.72, 0.10), Vector3(0, floor_y + 0.56, seat_z + 0.28))
	MeshKit.box(seat, Vector3(0.40, 0.24, 0.14), Vector3(0, floor_y + 0.98, seat_z + 0.26))
	for sx in [-1.0, 1.0]:
		MeshKit.box(seat, Vector3(0.07, 0.50, 0.30), Vector3(sx * 0.26, floor_y + 0.50, seat_z + 0.10))
	var seat_mi := MeshKit.mi(MeshKit.finish(seat,
		MeshKit.mat(Color(0.10, 0.11, 0.12), 0.85, 0.0)), "Seat")
	seat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(seat_mi)
	out["cockpit_parts"].append(seat_mi)
	# where a seated figure's backside goes, which is not where the eye goes
	out["seat"] = Vector3(0, floor_y + 0.25, seat_z - 0.04)

	# instrument glow strip so the dash is not a black void at night-ish angles
	var dash := MeshKit.begin()
	MeshKit.box(dash, Vector3(0.62, 0.02, 0.13), eye + Vector3(0, -0.42, -1.02))
	var dash_mi := MeshKit.mi(MeshKit.finish(dash,
		MeshKit.mat(Color(0.03, 0.05, 0.05), 0.6, 0.0, Color(0.03, 0.13, 0.09))), "Dash")
	dash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dash_mi)
	out["cockpit_parts"].append(dash_mi)

	# A flight deck has its own furniture (see `FlightDeck.build_deck`): a
	# fighter's tub, ejection seat and coaming in the middle of an airliner's
	# nose were what its captain used to sit in.
	if deck:
		for part in out["cockpit_parts"]:
			root.remove_child(part)
			(part as Node).free()
		out["cockpit_parts"] = deck_parts
		out.erase("bow")
	# A drone has no cockpit to furnish. The seat and the eye point are kept --
	# the first-person view is the nose camera -- but nothing is built there.
	if unmanned:
		for part in out["cockpit_parts"]:
			root.remove_child(part)
			(part as Node).free()
		out["cockpit_parts"] = []
		out.erase("bow")
		_add_sensor_ball(root, sh, mat_dark, mat_glass)

	# tailhook, stowed under the aft fuselage
	var tail_z: float = sections[sections.size() - 1][0] - 1.2
	var hook := Node3D.new()
	hook.name = "HookPivot"
	hook.position = Vector3(0, sections[sections.size() - 1][3] - 0.45, tail_z - 1.6)
	var hst := MeshKit.begin()
	MeshKit.box(hst, Vector3(0.13, 0.13, 2.5), Vector3(0, 0, 1.25))
	MeshKit.box(hst, Vector3(0.42, 0.26, 0.34), Vector3(0, -0.06, 2.5))
	hook.add_child(MeshKit.mi(MeshKit.finish(hst, MeshKit.mat(Color(0.16, 0.16, 0.17), 0.7, 0.4)), "Hook"))
	root.add_child(hook)
	hook.visible = not unmanned
	out["hook"] = hook
	out["hook_tip"] = hook.position + Vector3(0, 0, 2.5)

	# The tip vortex leaves the trailing edge of the tip, not a point abeam it.
	out["tips"] = [Vector3(tip_x, float(wing["y"]), lerpf(tip_c.x, tip_c.y, 0.92)),
		Vector3(-tip_x, float(wing["y"]), lerpf(tip_c.x, tip_c.y, 0.92))]
	# Where the navigation lamps go, so the aeroplane hangs them off the wing
	# rather than off half the span in the data table.
	out["nav_tips"] = [Vector3(-tip_x, float(wing["y"]) + 0.05, lerpf(tip_c.x, tip_c.y, 0.62)),
		Vector3(tip_x, float(wing["y"]) + 0.05, lerpf(tip_c.x, tip_c.y, 0.62))]
	out["cockpit"] = Vector3(0.0, cp["y"] - 0.10, lerpf(cp["z0"], cp["z1"], 0.34))
	# The crew, hidden until an aircraft has somebody in it: a model built
	# for a parked line or a hangar is empty. The first is whoever sits at
	# the eye point. A captain sits on the left, his first officer on the
	# right; the eye goes in the captain's seat.
	var crew: Array = []
	if deck:
		var fd: Dictionary = FlightDeck.deck_of(spec)
		var hips := Vector3(-float(fd["seat_x"]), float(fd["hips_y"]), float(fd["hips_z"]))
		out["seat"] = hips
		out["cockpit"] = hips + Vector3(0, 0.75, -0.08)
		for side in [-1.0, 1.0]:
			var fig: Node3D = FlightDeck.crew_figure("airline", side, hash(str(spec.get("name", "")) + str(side)))
			fig.position = Vector3(side * float(fd["seat_x"]), hips.y, hips.z)
			crew.append(fig)
	elif not unmanned:
		var fig1: Node3D = FlightDeck.crew_figure("aircrew", 1.0, hash(str(spec.get("name", ""))))
		fig1.position = out["seat"]
		crew.append(fig1)
	for f in crew:
		(f as Node3D).visible = false
		root.add_child(f)
	out["crew"] = crew
	_hang_on_wings(root, out, sh)
	return out

## A leg that stows in a well: oleo, a bogie of one or two wheels (child 1, so
## `Aircraft._draw_oleo` can slide it), a drag brace and, for a main leg, the
## door on its outer face that closes the slot it folds into.
static func _build_leg(pivot: Node3D, g: Dictionary, leg: float, mat_strut: Material,
		mat_tyre: Material, mat_paint: Material, out: Dictionary) -> void:
	var r: float = g["r"]
	var sr: float = clampf(r * 0.2, 0.08, 0.15)
	var strut := MeshInstance3D.new()
	strut.name = "Strut"
	var cyl := CylinderMesh.new()
	cyl.top_radius = sr
	cyl.bottom_radius = sr * 0.85
	cyl.height = leg
	cyl.radial_segments = 10
	strut.mesh = cyl
	strut.material_override = mat_strut
	strut.position = Vector3(0, -leg * 0.5, 0)
	pivot.add_child(strut)
	var bogie := Node3D.new()
	bogie.name = "Bogie"
	bogie.position = Vector3(0, -leg, 0)
	pivot.add_child(bogie)
	var parts := MeshKit.begin()
	var twin: bool = bool(g.get("twin", false))
	var wx: float = r * 0.36 + 0.07 if twin else 0.0
	# chrome slider out of the oleo, the axle and a torque link
	MeshKit.box(parts, Vector3(sr * 1.3, 0.55, sr * 1.3), Vector3(0, 0.28, 0))
	MeshKit.box(parts, Vector3(wx * 2.0 + 0.1, 0.11, 0.11), Vector3.ZERO)
	MeshKit.box(parts, Vector3(0.05, 0.32, 0.05), Vector3(0, 0.22, -sr - 0.06))
	bogie.add_child(MeshKit.mi(MeshKit.finish(parts, mat_strut), "Axle"))
	var mat_hub := MeshKit.mat(Color(0.70, 0.71, 0.73), 0.4, 0.7)
	for side in ([-1.0, 1.0] if twin else [0.0]):
		var wm := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = r
		wc.bottom_radius = r
		wc.height = r * 0.62
		wc.radial_segments = 16
		wm.mesh = wc
		wm.material_override = mat_tyre
		wm.rotation_degrees = Vector3(0, 0, 90)
		wm.position = Vector3(float(side) * wx, 0, 0)
		var hub := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = r * 0.55
		hc.bottom_radius = r * 0.55
		hc.height = r * 0.64
		hc.radial_segments = 12
		hub.mesh = hc
		hub.material_override = mat_hub
		wm.add_child(hub)
		bogie.add_child(wm)
		out["wheels"].append({"node": wm, "r": r})
	# a drag brace from the leg back up to the structure
	var fold: String = g["fold"]
	var brace := MeshKit.begin()
	var b0 := Vector3(0, -leg * 0.55, 0)
	var b1 := Vector3(0, -0.05, 0.3) if fold == "fwd" else Vector3(0, -0.05, -leg * 0.35)
	FlightDeck._tube(brace, b0, b1, 0.045, 0.045, 6)
	pivot.add_child(MeshKit.mi(MeshKit.finish(brace, mat_strut), "Brace"))
	if fold == "in":
		# outer face of the leg: flush under the wing once it is folded
		var s: float = signf(float((g["pos"] as Vector3).x))
		var ld := MeshKit.begin()
		MeshKit.box(ld, Vector3(0.04, leg * 0.82, 0.62), Vector3(s * (sr + 0.06), -leg * 0.45, 0))
		pivot.add_child(MeshKit.mi(MeshKit.finish(ld, mat_paint), "LegDoor"))

## Everything mounted out on a wing -- the engines and their propellers, the
## stores under it, the lamp on its tip -- goes on the wing, so that it goes
## with it. They were all on the airframe: a wing torn off left its engines
## and pylons hanging in the air where it had been, propellers turning.
## Something that hangs off a wing if it is out on one: see `_hang_on_wings`.
static func _mounted(n: Node3D) -> Node3D:
	n.set_meta("mountable", true)
	return n

static func _hang_on_wings(root: Node3D, out: Dictionary, sh: Dictionary) -> void:
	var parts: Dictionary = out["parts"]
	if not parts.has("wing_r") or not parts.has("wing_l"):
		return
	var body := 0.5
	for sec in sh.get("sections", []):
		body = maxf(body, float(sec[1]))
	var lamps: Array = out.get("lights", [])
	for n in root.get_children():
		var nd := n as Node3D
		if nd == null:
			continue
		# by what it is, not its name: a second of anything is "@Node3D@12"
		if not nd.has_meta("mountable") and not lamps.has(nd):
			continue
		var x: float = nd.position.x
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			x = (nd.transform * (nd as MeshInstance3D).get_aabb().get_center()).x
		if absf(x) < body + 0.3:
			continue
		var wing: Node3D = parts["wing_r" if x > 0.0 else "wing_l"]
		var keep := nd.transform
		root.remove_child(nd)
		wing.add_child(nd)
		nd.transform = wing.transform.affine_inverse() * keep

## The sensor turret under a drone's chin: a gimballed ball with a window in
## it, which is the drone's whole reason for being up there. Optional -- a
## one-way attack drone has no use for one.
static func _add_sensor_ball(root: Node3D, sh: Dictionary, mat_dark: Material, mat_glass: Material) -> void:
	if not sh.has("sensor"):
		return
	var sn: Dictionary = sh["sensor"]
	var at: Vector3 = sn["pos"]
	var r: float = float(sn.get("r", 0.3))
	var bst := MeshKit.begin()
	MeshKit.box(bst, Vector3(r * 0.7, r * 0.6, r * 0.7), at + Vector3(0, r * 0.75, 0))
	root.add_child(MeshKit.mi(MeshKit.finish(bst, mat_dark), "SensorMount"))
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	ball.mesh = sm
	ball.material_override = MeshKit.mat(Color(0.30, 0.31, 0.32), 0.6, 0.2)
	ball.position = at
	ball.name = "SensorBall"
	root.add_child(ball)
	var win := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r * 0.42
	wm.bottom_radius = r * 0.42
	wm.height = 0.04
	wm.radial_segments = 10
	win.mesh = wm
	win.material_override = mat_glass
	win.rotation_degrees = Vector3(90, 0, 0)
	win.position = at + Vector3(0, -r * 0.2, -r * 0.96)
	root.add_child(win)

## How far in from the skin the hold's lining is.
const LINING := 0.12

## Which piece of the tail a fuselage panel belongs to, by its middle `c` and
## its outward normal `n`: "ramp" for the belly between the hinge and the end
## of the ramp, "door" for the rest of the tail there below the hold's
## ceiling, "" for the airframe.
static func _tail_piece(c: Vector3, n: Vector3, ramp_z: Vector2, top: float) -> String:
	if c.z <= ramp_z.x or c.z >= ramp_z.y:
		return ""
	if n.y < -0.3:
		return "ramp"
	if c.y < top:
		return "door"
	return ""

## The fuselage's section [z, half width, half height, centre height, power]
## at `z`, between the stations either side.
static func _section_at(stations: Array, z: float) -> Array:
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		if float(a[0]) <= z and float(b[0]) >= z:
			var f: float = (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			var mid: Array = []
			for c in 5:
				mid.append(lerpf(float(a[c]), float(b[c]), f))
			return mid
	return stations[0] if z < float(stations[0][0]) else stations[stations.size() - 1]

## Half the width of a section at height `y`, `inset` in from the skin.
static func _half_width(sec: Array, y: float, inset: float) -> float:
	var hw: float = float(sec[1]) - inset
	var hh: float = float(sec[2]) - inset
	var p: float = float(sec[4])
	var v: float = clampf(absf(y - float(sec[3])) / maxf(hh, 0.01), 0.0, 1.0)
	# the ring is |x / hw|^p + |y / hh|^p = 1 (see `MeshKit.ring`)
	return hw * pow(maxf(1.0 - pow(v, p), 0.0), 1.0 / p)

## Sink a trough into the top of the fuselage so the crew sit IN the aeroplane
## instead of on top of the skin. The upper vertices of every station inside the
## cockpit are pulled down to the sill, fading in and out along the length so it
## reads as a well with a coaming rather than a slot chopped through the spine.
static func _cut_cockpit(rings: Array, z_a: float, z_b: float, sill: float) -> void:
	var span: float = maxf(z_b - z_a, 0.001)
	for r in rings.size():
		var ring: PackedVector3Array = rings[r]
		if ring.is_empty():
			continue
		var z: float = ring[0].z
		if z < z_a or z > z_b:
			continue
		var u: float = clampf((z - z_a) / span, 0.0, 1.0)
		var depth: float = sin(u * PI)             # nothing at the ends, full in the middle
		for i in ring.size():
			var p: Vector3 = ring[i]
			var t: float = TAU * float(i) / float(ring.size())
			# only the upper surface, and only the middle of it: the sides stay
			# where they are so there is still a rail to sit behind
			var top_amt: float = clampf((sin(t) - 0.30) / 0.70, 0.0, 1.0)
			if top_amt <= 0.0:
				continue
			p.y = lerpf(p.y, minf(p.y, sill), top_amt * depth)
			ring[i] = p
		rings[r] = ring

## One engine inlet. The duct is lofted from a raked lip back into the fuselage
## so it reads as an opening with depth, with a splitter plate holding it off the
## skin the way a real supersonic inlet does.
static func _add_intake(st: SurfaceTool, at: Vector3, size: Vector3, yaw: float,
		side: float, style: String) -> void:
	var hw: float = size.x * 0.5
	var hh: float = size.y * 0.5
	var length: float = size.z
	# lip is raked back at the top on a caret inlet, straight on a chin inlet
	var rake: float = 0.55 if style == "caret" else 0.18
	var rings: Array = []
	var steps := 5
	for i in steps + 1:
		var t := float(i) / float(steps)
		# lip -> throat -> merge into the skin
		var w: float = lerpf(hw, hw * 0.62, t)
		var h: float = lerpf(hh, hh * 0.72, t)
		var power: float = lerpf(1.45 if style == "caret" else 2.6, 3.2, t)
		var z: float = -length * 0.5 + length * t
		var ring := MeshKit.ring(w, h, 0.0, 0.0, power, 10)
		var out := PackedVector3Array()
		for pt in ring:
			# rake the lip: the outboard top corner leads
			var lead: float = rake * (1.0 - t) * (pt.y / maxf(h, 0.01)) * hh
			var lx: float = pt.x
			var ly: float = pt.y
			var lz: float = z + lead
			# yaw the whole duct outboard
			var rx: float = lx * cos(yaw) - lz * sin(yaw)
			var rz: float = lx * sin(yaw) + lz * cos(yaw)
			out.append(at + Vector3(rx, ly, rz))
		rings.append(out)
	# Close the aft end. The duct was lofted open at both ends, so where it runs
	# into the fuselage there was a hole straight into the airframe: a ray that
	# found it came out the far side and you looked through the aeroplane. The
	# cap is buried in the fuselage and never seen.
	MeshKit.loft(st, rings, at, false, true)
	# inlet face: a dark recessed cap just inside the lip
	var cap: PackedVector3Array = rings[0]
	var sunk := PackedVector3Array()
	for pt in cap:
		sunk.append(pt + Vector3(sin(yaw), 0, cos(yaw)) * (length * 0.30))
	MeshKit.loft(st, [cap, sunk], at, false, true)
	# and a liner just inside it. The well was a single skin facing outward, so
	# looking into the intake from an angle you saw nothing at all where its far
	# wall should be and the sky came through the side of the aeroplane.
	var lin_a := PackedVector3Array()
	var lin_b := PackedVector3Array()
	for k in cap.size():
		lin_a.append(at + (cap[k] - at) * 0.985)
		lin_b.append(at + (sunk[k] - at) * 0.985)
	MeshKit.loft(st, [lin_a, lin_b], at, false, false, true)
	# boundary layer splitter between the duct and the fuselage
	var sp := PackedVector2Array([
		Vector2(-length * 0.48, -hh * 0.9), Vector2(length * 0.35, -hh * 0.75),
		Vector2(length * 0.35, hh * 0.85), Vector2(-length * 0.42, hh * 0.95)])
	MeshKit.prism(st, sp, Vector3(sin(yaw), 0, cos(yaw)), Vector3(0, 1, 0),
		Vector3(cos(yaw), 0, -sin(yaw)),
		PackedFloat32Array([0.05, 0.05, 0.05, 0.05]),
		at - Vector3(side * hw * 0.98, 0, 0))

# ---------------------------------------------------------------------------
## Build a control surface as its own node hinged about `axis`. `poly` are the
## surface corners in aircraft space; `n` is the surface normal (thickness
## direction). Deflection is a rotation about the node's local Y.
static func _hinged(poly: PackedVector3Array, p0: Vector3, axis: Vector3, n: Vector3,
		thick: float, mat: Material, nm: String) -> Node3D:
	var node := Node3D.new()
	node.name = nm
	var zdir := axis.cross(n).normalized()
	var xdir := axis.cross(zdir).normalized()
	node.transform = Transform3D(Basis(xdir, axis, zdir), p0)
	# Remember the rest orientation: assigning `rotation.y` later would replace the
	# whole basis with a plain Euler rotation and throw the hinge frame away.
	node.set_meta("rest", node.transform.basis)
	var flat := PackedVector2Array()
	var th := PackedFloat32Array()
	for w in poly:
		var d := w - p0
		flat.append(Vector2(d.dot(axis), d.dot(zdir)))
		th.append(thick * 0.5)
	var st := MeshKit.begin()
	MeshKit.prism(st, flat, Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), th)
	node.add_child(MeshKit.mi(MeshKit.finish(st, mat), "Mesh"))
	return node

static func _add_planform(st: SurfaceTool, w: Dictionary, side: float, off := Vector3.ZERO) -> void:
	var poly := PackedVector2Array()
	var raw: Array = w["poly"]
	var xmax := 0.0
	for p in raw:
		xmax = maxf(xmax, p.x)
	var xmin := 1e9
	for p in raw:
		xmin = minf(xmin, p.x)
	var thick := PackedFloat32Array()
	for i in raw.size():
		var p: Vector2 = raw[i]
		poly.append(p)
		var t := inverse_lerp(xmin, maxf(xmax, xmin + 0.01), p.x)
		thick.append(lerpf(w["t_root"], w["t_tip"], clampf(t, 0.0, 1.0)))
	MeshKit.prism(st, poly, Vector3(side, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0),
		thick, off + Vector3(0, w["y"], 0))

static func _add_fin(st: SurfaceTool, f: Dictionary, side: float) -> void:
	var raw: Array = f["poly"]
	var poly := PackedVector2Array()
	for p in raw:
		poly.append(p)
	var thick := PackedFloat32Array()
	var ymax := 0.0
	for p in raw:
		ymax = maxf(ymax, absf(p.y))
	for p in raw:
		thick.append(lerpf(f["t"], f["t"] * 0.42, clampf(absf(p.y) / maxf(ymax, 0.01), 0.0, 1.0)))
	var cant := deg_to_rad(f["cant"]) * side
	# poly is (z, height): up axis is tilted outboard by the cant angle
	var up := Vector3(sin(cant), cos(cant), 0.0)
	var fwd := Vector3(0, 0, 1)
	MeshKit.prism(st, poly, fwd, up, up.cross(fwd).normalized(), thick,
		Vector3(f["x"] * side, 0, 0))

# --------------------------------------------------------------------------
# Wing planform queries. `poly` is the wing outline in (half-span, z): it runs
# from the root leading edge outboard along the leading edge to the tip, then
# back along the trailing edge to the root. Everything that has to sit ON the
# wing -- pylons, wingtip rails, navigation lamps, the vortex source -- asks
# these rather than guessing from the span and a single leading-edge corner,
# which is how stores and lamps ended up floating clear of the aeroplane.

## Outboard-most station of the planform.
static func _tip_x(poly: Array) -> float:
	var x := 0.0
	for p in poly:
		x = maxf(x, float((p as Vector2).x))
	return x

## Index of the tip, which is where the leading edge chain ends and the
## trailing edge chain begins.
static func _tip_index(poly: Array) -> int:
	var best := 0
	for i in poly.size():
		if float((poly[i] as Vector2).x) > float((poly[best] as Vector2).x):
			best = i
	return best

## Leading and trailing edge z at a half-span station, as (fore, aft).
static func _chord_at(poly: Array, x: float) -> Vector2:
	var tip := _tip_index(poly)
	var le: Array = []
	for i in range(0, tip + 1):
		le.append(poly[i])
	var te: Array = []
	for i in range(poly.size() - 1, tip - 1, -1):
		te.append(poly[i])
	return Vector2(_edge_z(le, x), _edge_z(te, x))

## Walk one edge chain, which runs inboard to outboard, and read off its z.
static func _edge_z(chain: Array, x: float) -> float:
	if chain.is_empty():
		return 0.0
	if chain.size() == 1 or x <= float((chain[0] as Vector2).x):
		return float((chain[0] as Vector2).y)
	for i in range(1, chain.size()):
		var a: Vector2 = chain[i - 1]
		var b: Vector2 = chain[i]
		if x <= b.x:
			var t: float = 0.0 if absf(b.x - a.x) < 0.0001 else (x - a.x) / (b.x - a.x)
			return lerpf(a.y, b.y, t)
	return float((chain[chain.size() - 1] as Vector2).y)

## Put a station back on the wing. `pos` only says which station it is -- how
## far out, and whether it hangs under the wing or sits on the tip rail; where
## it actually goes comes from the planform. A station inboard of the wing root
## is a fuselage or centreline station and is left exactly where it was put.
static func _on_wing(poly: Array, wing_y: float, pos: Vector3, tip: bool,
		length: float) -> Vector3:
	if poly.size() < 3:
		return pos
	var root_x: float = float((poly[0] as Vector2).x)
	var tip_x := _tip_x(poly)
	var ax := absf(pos.x)
	if ax + 0.05 < root_x or tip_x - root_x < 0.4:
		return pos
	var sx: float = 1.0 if pos.x >= 0.0 else -1.0
	# A tip rail is ON the tip; anything else keeps clear of both ends of the
	# wing so the pylon has skin to bolt to.
	ax = tip_x if tip else clampf(ax, root_x + 0.25, tip_x - 0.30)
	var c := _chord_at(poly, ax)
	var z: float
	if tip:
		# tail level with the trailing edge, so the round overhangs forward the
		# way a wingtip missile does instead of sitting in front of the wing
		z = c.y - length * 0.5 + 0.10
	else:
		# centred on the chord: a long round then overhangs at both ends, which
		# is what a pylon load looks like
		z = lerpf(c.x, c.y, 0.46)
	# Under the skin, keeping the authored clearance when it was deeper than the
	# pylon needs. A tip rail sits in the plane of the wing instead.
	var y: float = (wing_y + 0.04) if tip else (wing_y - maxf(wing_y - pos.y, 0.36))
	return Vector3(sx * ax, y, z)
