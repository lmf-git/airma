class_name FlightDeck
extends RefCounted
## What a big aeroplane has that a fighter does not, and what any aeroplane
## with somebody in it has: windows let into the skin of the nose with a flight
## deck behind them, wheel wells with doors cut out of the belly, and the crew.
##
## The airliner's windows were five tinted quads laid over the nose, half of
## them buried in the skin, and behind them nothing at all: the skin is one
## sided, so from the seat you saw out through the whole aeroplane, and from
## outside the glass was a dark stripe with no-one behind it. Its gear rotated
## out of solid belly. Both are now cut out of the fuselage's own panels (see
## `zones`): the panes and the doors are the skin that was there, so they meet
## it with no seam.

## Panels round a ring on anything with cut-outs: fifteen degrees each, so a
## window or a door can be a sensible shape.
const RING := 24
## How far in from the skin the flight deck's lining sits.
const LINING := 0.06

# ---------------------------------------------------------------- geometry
## Where on its ring a point of the skin lies, in degrees: 0 out along the
## right side, 90 the crown, 180 the left side, 270 the keel.
static func panel_angle(c: Vector3, stations: Array, inset := 0.0) -> float:
	var sec: Array = JetFactory._section_at(stations, c.z)
	var hw: float = maxf(float(sec[1]) - inset, 0.05)
	var hh: float = maxf(float(sec[2]) - inset, 0.05)
	var p: float = float(sec[4])
	var u: float = clampf(c.x / hw, -1.0, 1.0)
	var v: float = clampf((c.y - float(sec[3])) / hh, -1.0, 1.0)
	# undo the superellipse (see `MeshKit.ring`) to get the angle it was made at
	var cu: float = signf(u) * pow(absf(u), p * 0.5)
	var sv: float = signf(v) * pow(absf(v), p * 0.5)
	return fposmod(rad_to_deg(atan2(sv, cu)), 360.0)

## The point of a section's ring at `deg`, `inset` in from the skin.
static func ring_point(sec: Array, deg: float, inset := 0.0) -> Vector3:
	var t := deg_to_rad(deg)
	var hw: float = float(sec[1]) - inset
	var hh: float = float(sec[2]) - inset
	var e: float = 2.0 / float(sec[4])
	var cs := cos(t)
	var sn := sin(t)
	return Vector3(signf(cs) * pow(absf(cs), e) * hw,
		signf(sn) * pow(absf(sn), e) * hh + float(sec[3]), float(sec[0]))

## Every piece cut out of the fuselage skin: window panes (`glass`) and gear
## doors (`door`), each a run of stations along the body and a band of angles
## round it. Panels whose middle falls inside one are taken out of the skin
## and handed to it instead.
static func zones(spec: Dictionary) -> Array:
	var out: Array = []
	var sh: Dictionary = spec["shape"]
	if sh.has("flight_deck"):
		var wi := 0
		for w in sh["flight_deck"]["windows"]:
			# given for the right side; the left is its mirror (a -> 180 - a)
			out.append({"kind": "glass", "id": "w%d_r" % wi, "z0": float(w[0]), "z1": float(w[1]),
				"a0": float(w[2]), "a1": float(w[3])})
			out.append({"kind": "glass", "id": "w%d_l" % wi, "z0": float(w[0]), "z1": float(w[1]),
				"a0": 180.0 - float(w[3]), "a1": 180.0 - float(w[2])})
			wi += 1
	# Weapon bays that are cut from the skin: each door a band of the ring,
	# [from, to, hinge] degrees, over the bay's length.
	for bay in spec.get("bays", []):
		if not (bay as Dictionary).has("skin"):
			continue
		var pv: Vector3 = bay["pivot"]
		var half: float = float(bay["door_len"]) * 0.5
		var di := 0
		for d in bay["skin"]:
			out.append({"kind": "bay", "id": "b_%s_%d" % [String(bay["id"]), di], "bay": String(bay["id"]),
				"z0": pv.z - half, "z1": pv.z + half, "a0": float(d[0]), "a1": float(d[1]),
				"hinge": float(d[2]), "stay": true, "angle": float(bay["door_angle"]),
				"top": float(bay.get("well_top", pv.y + 0.6))})
			di += 1
	var gear: Array = spec["gear"]
	for gi in gear.size():
		var g: Dictionary = gear[gi]
		if not g.has("fold"):
			continue
		var p: Vector3 = g["pos"]
		var r: float = g["r"]
		var leg: float = float(g["pivot_y"]) - p.y
		if String(g["fold"]) == "fwd":
			# a nose leg folds forward into a well under the flight deck, two
			# doors along the keel that stay open while it is down
			var half: float = float(g.get("well_deg", 15.0))
			var z0: float = p.z - leg - r - 0.15
			var z1: float = p.z + 0.35
			out.append({"kind": "door", "id": "g%d_l" % gi, "gear": gi, "z0": z0, "z1": z1,
				"a0": 270.0 - half, "a1": 270.0, "hinge": 270.0 - half, "free": 270.0, "stay": true})
			out.append({"kind": "door", "id": "g%d_r" % gi, "gear": gi, "z0": z0, "z1": z1,
				"a0": 270.0, "a1": 270.0 + half, "hinge": 270.0 + half, "free": 270.0, "stay": true})
		else:
			# a main leg folds inboard and lays its wheels flat in the belly,
			# under a door hinged at the keel that shuts again once it is done
			var band: Vector2 = g.get("well_band", Vector2(210.0, 255.0))
			var a0 := band.x
			var a1 := band.y
			if p.x > 0.0:
				a0 = fposmod(180.0 - band.y, 360.0)
				a1 = fposmod(180.0 - band.x, 360.0)
			out.append({"kind": "door", "id": "g%d" % gi, "gear": gi,
				"z0": p.z - r - 0.22, "z1": p.z + r + 0.22, "a0": a0, "a1": a1,
				"hinge": a1 if p.x < 0.0 else a0, "free": a0 if p.x < 0.0 else a1, "stay": false})
	return out

## The stations the skin needs so that every cut-out edge runs along one.
static func splits(spec: Dictionary, zs: Array) -> Array:
	var out: Array = []
	for z in zs:
		out.append(float(z["z0"]))
		out.append(float(z["z1"]))
	var sh: Dictionary = spec["shape"]
	if sh.has("flight_deck"):
		out.append(float(sh["flight_deck"]["bulkhead"]))
	return out

## Which cut-out a panel centred on `c` belongs to, or -1.
static func zone_at(zs: Array, c: Vector3, stations: Array, inset := 0.0) -> int:
	var ang := -1.0
	for i in zs.size():
		var z: Dictionary = zs[i]
		if c.z <= float(z["z0"]) or c.z >= float(z["z1"]):
			continue
		if ang < 0.0:
			ang = panel_angle(c, stations, inset)
		if ang > float(z["a0"]) and ang < float(z["a1"]):
			return i
	return -1

static func _ekey(a: Vector3, b: Vector3) -> String:
	var ka := "%d,%d,%d" % [roundi(a.x * 1000.0), roundi(a.y * 1000.0), roundi(a.z * 1000.0)]
	var kb := "%d,%d,%d" % [roundi(b.x * 1000.0), roundi(b.y * 1000.0), roundi(b.z * 1000.0)]
	return ka + "|" + kb if ka < kb else kb + "|" + ka

# ----------------------------------------------------------------- windows
## The panes, each the skin panels it replaced set a little in, with a dark
## frame round its outer edge and a jamb back to the lining, so the window is
## an opening in the skin and not a sticker on it.
static func build_glass(root: Node3D, zs: Array, quads: Dictionary, mat_glass: Material,
		mat_frame: Material) -> void:
	var gst := MeshKit.begin()
	var fst := MeshKit.begin()
	var any := false
	for z in zs:
		if String(z["kind"]) != "glass":
			continue
		var qs: Array = quads.get(z["id"], [])
		var uses := {}
		for q in qs:
			for e in 4:
				var k := _ekey(q[e], q[(e + 1) % 4])
				uses[k] = int(uses.get(k, 0)) + 1
		for q in qs:
			any = true
			var n: Vector3 = q[4]
			var cen: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			MeshKit.quad_n(gst, q[0] - n * 0.025, q[1] - n * 0.025, q[2] - n * 0.025,
				q[3] - n * 0.025, n)
			for e in 4:
				var a: Vector3 = q[e]
				var b: Vector3 = q[(e + 1) % 4]
				if int(uses[_ekey(a, b)]) > 1:
					continue
				var mid := (a + b) * 0.5
				var k: float = clampf(0.075 / maxf(mid.distance_to(cen), 0.01), 0.0, 0.45)
				var a2 := a.lerp(cen, k)
				var b2 := b.lerp(cen, k)
				var depth := n * LINING
				MeshKit.quad_n(fst, a, b, b2, a2, n)
				MeshKit.quad_n(fst, a - depth, b - depth, b2 - depth, a2 - depth, -n)
				var inward: Vector3 = cen - mid
				inward = (inward - n * inward.dot(n)).normalized()
				MeshKit.quad_n(fst, a, b, b - depth, a - depth, inward)
	if not any:
		return
	var gmi := MeshKit.mi(MeshKit.finish(gst, mat_glass), "Windscreen")
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gmi)
	root.add_child(MeshKit.mi(MeshKit.finish(fst, mat_frame), "WindowFrames"))

## Glass that can be seen through. The canopies were opaque mirrors: nobody
## could be seen in an aeroplane, so there was nobody in one to shoot.
static func clear_glass(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(tint.r, tint.g, tint.b, 0.42)
	m.roughness = 0.04
	m.metallic = 0.55
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.6
	m.emission_enabled = true
	m.emission = Color(0.05, 0.045, 0.02)
	return m

# --------------------------------------------------------------- the inside
## The flight deck's lining, floor, panels, seats and the bulkhead behind
## them. Returns the parts, for the cockpit list.
static func build_deck(root: Node3D, spec: Dictionary, stations: Array, zs: Array) -> Array:
	var fd: Dictionary = spec["shape"]["flight_deck"]
	var bulk: float = fd["bulkhead"]
	var floor_y: float = fd["floor"]
	var panel_z: float = fd["panel_z"]
	var parts: Array = []

	# lining: the fuselage's own sections a little in, from the nose back to
	# the bulkhead, with the windows left open in it
	var rings: Array = []
	for s in stations:
		if float(s[0]) <= bulk + 0.001:
			rings.append(MeshKit.ring(maxf(float(s[1]) - LINING, 0.04), maxf(float(s[2]) - LINING, 0.04),
				s[3], s[0], s[4], RING))
	var lst := MeshKit.begin()
	var held := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, _n: Vector3) -> bool:
		var zi: int = zone_at(zs, (a + b + c + d) * 0.25, stations, LINING)
		return zi >= 0 and String(zs[zi]["kind"]) == "glass"
	MeshKit.loft(lst, rings, Vector3.ZERO, false, false, true, held)
	# the bulkhead, facing forward into the flight deck
	var back: PackedVector3Array = rings[rings.size() - 1]
	var bc := MeshKit.centroid(back)
	for i in back.size():
		MeshKit.tri_n(lst, bc, back[i], back[(i + 1) % back.size()], Vector3(0, 0, -1))
	var lining := MeshKit.mi(MeshKit.finish(lst, MeshKit.mat(Color(0.56, 0.59, 0.62), 0.8, 0.05)), "DeckLining")
	lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lining)
	parts.append(lining)

	var bins := {}
	var mats := {
		"floor": MeshKit.mat(Color(0.17, 0.19, 0.23), 0.95, 0.0),
		"panel": MeshKit.mat(Color(0.33, 0.36, 0.40), 0.75, 0.15),
		"black": MeshKit.mat(Color(0.05, 0.05, 0.055), 0.9, 0.0),
		"seat": MeshKit.mat(Color(0.20, 0.22, 0.27), 0.9, 0.0),
		"metal": MeshKit.mat(Color(0.55, 0.57, 0.6), 0.35, 0.8),
		"sky": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.10, 0.32, 0.75)),
		"ground": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.42, 0.24, 0.10)),
		"green": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.10, 0.75, 0.25)),
		"amber": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.95, 0.55, 0.08)),
		"white": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.75, 0.78, 0.8)),
		"magenta": MeshKit.mat(Color.BLACK, 0.5, 0.0, Color(0.8, 0.15, 0.7)),
	}
	var box := func(kind: String, size: Vector3, at: Vector3) -> void:
		if not bins.has(kind):
			bins[kind] = MeshKit.begin()
		MeshKit.box(bins[kind], size, at)

	# floor, from the foot of the panel to the bulkhead
	var fz: float = panel_z - 0.1
	var fst := MeshKit.begin()
	while fz < bulk - 0.01:
		var z2: float = minf(fz + 0.3, bulk)
		var w0: float = JetFactory._half_width(JetFactory._section_at(stations, fz), floor_y, LINING)
		var w1: float = JetFactory._half_width(JetFactory._section_at(stations, z2), floor_y, LINING)
		MeshKit.quad_n(fst, Vector3(-w0, floor_y, fz), Vector3(w0, floor_y, fz),
			Vector3(w1, floor_y, z2), Vector3(-w1, floor_y, z2), Vector3.UP)
		fz = z2
	var floor_mi := MeshKit.mi(MeshKit.finish(fst, mats["floor"]), "DeckFloor")
	root.add_child(floor_mi)
	parts.append(floor_mi)

	# The main panel: a wall across the nose from the floor up to the
	# glareshield, shaped to the section, so nothing ahead of it shows.
	var gs_y: float = fd["glareshield"]
	var pst := MeshKit.begin()
	var psec: Array = JetFactory._section_at(stations, panel_z)
	var bands := 6
	for i in bands:
		var y0: float = lerpf(floor_y, gs_y, float(i) / float(bands))
		var y1: float = lerpf(floor_y, gs_y, float(i + 1) / float(bands))
		var w0: float = JetFactory._half_width(psec, y0, LINING) - 0.01
		var w1: float = JetFactory._half_width(psec, y1, LINING) - 0.01
		MeshKit.quad_n(pst, Vector3(-w0, y0, panel_z), Vector3(w0, y0, panel_z),
			Vector3(w1, y1, panel_z), Vector3(-w1, y1, panel_z), Vector3(0, 0, 1))
	var panel_mi := MeshKit.mi(MeshKit.finish(pst, mats["panel"]), "MainPanel")
	root.add_child(panel_mi)
	parts.append(panel_mi)
	# glareshield over it, with the autopilot panel along its face
	var gw: float = JetFactory._half_width(psec, gs_y, LINING) - 0.04
	box.call("black", Vector3(gw * 2.0, 0.07, 0.36), Vector3(0, gs_y + 0.035, panel_z + 0.16))
	box.call("panel", Vector3(1.10, 0.10, 0.05), Vector3(0, gs_y - 0.02, panel_z + 0.355))
	for dx in [-0.40, -0.16, 0.08, 0.32]:
		box.call("amber", Vector3(0.09, 0.025, 0.01), Vector3(dx, gs_y - 0.005, panel_z + 0.383))
	# Six screens: each pilot's attitude and navigation display, and the
	# engine and system pages in the middle.
	var sy: float = gs_y - 0.24
	for side in [-1.0, 1.0]:
		for slot in [[0.86, "pfd"], [0.56, "nd"]]:
			var cx: float = side * float(slot[0])
			var at := Vector3(cx, sy, panel_z + 0.012)
			box.call("black", Vector3(0.25, 0.25, 0.02), at)
			if slot[1] == "pfd":
				box.call("sky", Vector3(0.13, 0.07, 0.01), at + Vector3(0, 0.035, 0.011))
				box.call("ground", Vector3(0.13, 0.07, 0.01), at + Vector3(0, -0.035, 0.011))
				box.call("amber", Vector3(0.07, 0.008, 0.012), at + Vector3(0, 0, 0.012))
				box.call("white", Vector3(0.03, 0.15, 0.01), at + Vector3(-0.09, 0, 0.011))
				box.call("white", Vector3(0.03, 0.15, 0.01), at + Vector3(0.09, 0, 0.011))
			else:
				box.call("green", Vector3(0.16, 0.006, 0.01), at + Vector3(0, 0.03, 0.011))
				box.call("green", Vector3(0.11, 0.006, 0.01), at + Vector3(0, -0.02, 0.011))
				box.call("magenta", Vector3(0.006, 0.12, 0.01), at + Vector3(0.01, 0.0, 0.012))
				box.call("white", Vector3(0.02, 0.02, 0.012), at + Vector3(0, -0.08, 0.012))
	for row in [[sy, "upper"], [sy - 0.29, "lower"]]:
		var at := Vector3(0, float(row[0]), panel_z + 0.012)
		box.call("black", Vector3(0.25, 0.25, 0.02), at)
		for gx in [-0.05, 0.05]:
			box.call("green", Vector3(0.06, 0.06, 0.01), at + Vector3(gx, 0.06, 0.011))
		for k in 4:
			box.call("white", Vector3(0.16, 0.006, 0.01), at + Vector3(0, -0.02 - 0.025 * k, 0.011))
	# a standby clock and gauges either side of the middle
	for dx in [-0.22, 0.22]:
		box.call("black", Vector3(0.08, 0.08, 0.02), Vector3(dx, sy - 0.03, panel_z + 0.012))
		box.call("white", Vector3(0.05, 0.05, 0.01), Vector3(dx, sy - 0.03, panel_z + 0.023))

	# centre pedestal: thrust levers, radio and flight management boxes
	var ped_len := 1.05
	var ped_z: float = panel_z + ped_len * 0.5 + 0.05
	box.call("panel", Vector3(0.46, 0.58, ped_len), Vector3(0, floor_y + 0.29, ped_z))
	box.call("black", Vector3(0.40, 0.02, ped_len - 0.1), Vector3(0, floor_y + 0.585, ped_z))
	for lx in [-0.07, 0.07]:
		box.call("metal", Vector3(0.035, 0.16, 0.035), Vector3(lx, floor_y + 0.66, panel_z + 0.42))
		box.call("black", Vector3(0.09, 0.04, 0.05), Vector3(lx, floor_y + 0.75, panel_z + 0.42))
	for mx in [-0.11, 0.11]:
		box.call("black", Vector3(0.15, 0.02, 0.2), Vector3(mx, floor_y + 0.60, panel_z + 0.18))
		box.call("green", Vector3(0.11, 0.004, 0.06), Vector3(mx, floor_y + 0.612, panel_z + 0.12))
	for rz in [0.68, 0.84]:
		box.call("amber", Vector3(0.10, 0.004, 0.02), Vector3(-0.08, floor_y + 0.597, panel_z + rz))
		box.call("amber", Vector3(0.10, 0.004, 0.02), Vector3(0.08, floor_y + 0.597, panel_z + rz))

	# the two seats, side consoles and side sticks
	var sx: float = fd["seat_x"]
	var hz: float = fd["hips_z"]
	var hy: float = fd["hips_y"]
	for side in [-1.0, 1.0]:
		var x: float = side * sx
		box.call("seat", Vector3(0.52, 0.11, 0.52), Vector3(x, hy - 0.17, hz + 0.02))
		box.call("seat", Vector3(0.52, 0.82, 0.13), Vector3(x, hy + 0.26, hz + 0.31))
		box.call("seat", Vector3(0.34, 0.22, 0.12), Vector3(x, hy + 0.80, hz + 0.33))
		box.call("metal", Vector3(0.26, hy - 0.22 - floor_y, 0.36),
			Vector3(x, floor_y + (hy - 0.22 - floor_y) * 0.5, hz + 0.02))
		for ax in [-0.29, 0.29]:
			box.call("seat", Vector3(0.06, 0.06, 0.40), Vector3(x + ax, hy + 0.10, hz - 0.02))
		# rudder pedals
		for px in [-0.10, 0.10]:
			box.call("black", Vector3(0.09, 0.16, 0.03), Vector3(x + px, floor_y + 0.12, hz - 0.62))
		# outboard console and the stick on it
		var cx: float = side * (sx + 0.58)
		var cw: float = 0.34
		box.call("panel", Vector3(cw, 0.62, 1.25), Vector3(cx, floor_y + 0.31, hz - 0.12))
		box.call("black", Vector3(cw - 0.04, 0.02, 1.1), Vector3(cx, floor_y + 0.62, hz - 0.12))
		box.call("black", Vector3(0.07, 0.04, 0.07), Vector3(cx - side * 0.04, floor_y + 0.65, hz - 0.22))
		box.call("black", Vector3(0.04, 0.15, 0.045), Vector3(cx - side * 0.04, floor_y + 0.74, hz - 0.23))
	# the overhead panel, under the crown between and above the pilots
	var oz0: float = hz - 0.55
	var oz1: float = minf(hz + 0.75, bulk - 0.05)
	var ocen: float = (oz0 + oz1) * 0.5
	var crown: float = float(JetFactory._section_at(stations, oz0)[2]) + float(JetFactory._section_at(stations, oz0)[3])
	var oy: float = crown - LINING - 0.16
	box.call("panel", Vector3(0.86, 0.07, oz1 - oz0), Vector3(0, oy, ocen))
	for k in 6:
		var zz: float = lerpf(oz0 + 0.1, oz1 - 0.1, float(k) / 5.0)
		box.call("black", Vector3(0.7, 0.01, 0.10), Vector3(0, oy - 0.04, zz))
		box.call("white" if k % 2 == 0 else "amber", Vector3(0.025, 0.006, 0.025),
			Vector3(-0.2 + 0.08 * k, oy - 0.047, zz))
	# the door in the bulkhead
	box.call("seat", Vector3(0.72, 1.85, 0.04), Vector3(0.0, floor_y + 0.93, bulk - 0.03))
	box.call("metal", Vector3(0.05, 0.05, 0.05), Vector3(0.28, floor_y + 1.0, bulk - 0.06))

	for kind in bins:
		var mi := MeshKit.mi(MeshKit.finish(bins[kind], mats[kind]), "Deck_" + String(kind))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		parts.append(mi)
	return parts

# ------------------------------------------------------------------- crew
## A seated crewman, built as a handful of meshes rather than the walking
## rig: there is one or two in every aeroplane in the sky. The origin is his
## hips; he faces -Z. `kind` "airline" is shirt sleeves and a headset,
## "aircrew" a flying suit and a helmet. `outboard` is the side his
## stick is on (-1 left), for where the hands go.
static func crew_figure(kind: String, outboard: float, seed_v: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var airline: bool = kind == "airline"
	var top: Color = Color(0.88, 0.89, 0.91) if airline else Pilot.SUIT
	var legs: Color = Color(0.10, 0.12, 0.19) if airline else Pilot.SUIT.darkened(0.08)
	var skin: Color = [Color(0.86, 0.68, 0.56), Color(0.70, 0.52, 0.40),
		Color(0.48, 0.33, 0.24), Color(0.80, 0.62, 0.50)][rng.randi() % 4]
	var fig := Node3D.new()
	fig.name = "Crew"
	var body := MeshKit.begin()
	var lower := MeshKit.begin()
	var hands := MeshKit.begin()
	# trunk: pelvis to shoulders, wider than deep
	var levels := [[-0.06, 0.17, 0.12, 0.0], [0.18, 0.15, 0.11, 0.03], [0.36, 0.185, 0.115, 0.05],
		[0.48, 0.20, 0.11, 0.06], [0.55, 0.12, 0.08, 0.06]]
	var rings: Array = []
	for lv in levels:
		var r := PackedVector3Array()
		for i in 10:
			var t := TAU * float(i) / 10.0
			r.append(Vector3(cos(t) * float(lv[1]), float(lv[0]), float(lv[3]) + sin(t) * float(lv[2])))
		rings.append(r)
	MeshKit.loft(body, rings, Vector3(0, 0.25, 0.04))
	if not airline:
		# harness straps
		MeshKit.box(body, Vector3(0.05, 0.42, 0.24), Vector3(-0.09, 0.30, 0.05))
		MeshKit.box(body, Vector3(0.05, 0.42, 0.24), Vector3(0.09, 0.30, 0.05))
	var knee_y: float = 0.02 if airline else 0.12
	var ankle := Vector3(0, -0.45, -0.52) if airline else Vector3(0, -0.22, -0.80)
	for s in [-1.0, 1.0]:
		var hip := Vector3(s * 0.10, -0.02, 0.0)
		var knee := Vector3(s * 0.12, knee_y, -0.45)
		var ank := Vector3(s * 0.12, ankle.y, ankle.z)
		_tube(lower, hip, knee, 0.085, 0.065)
		_tube(lower, knee, ank, 0.06, 0.045)
		MeshKit.box(lower, Vector3(0.10, 0.08, 0.25), ank + Vector3(0, -0.03, -0.08))
		# arms: the outboard hand on the stick or throttle, the other on his knee
		var sh := Vector3(s * 0.20, 0.47, 0.06)
		var hand: Vector3
		if airline:
			hand = Vector3(s * 0.52, 0.24, -0.15) if s == outboard else Vector3(s * 0.13, 0.08, -0.30)
		else:
			hand = Vector3(0.02, 0.08, -0.38) if s > 0.0 else Vector3(-0.28, 0.20, -0.22)
		var elbow: Vector3 = (sh + hand) * 0.5 + Vector3(s * 0.07, -0.12, 0.06)
		_tube(body, sh, elbow, 0.055, 0.048)
		_tube(body, elbow, hand, 0.046, 0.038)
		MeshKit.box(hands, Vector3(0.075, 0.05, 0.10), hand + Vector3(0, 0, -0.03))
	var mb := MeshKit.mi(MeshKit.finish(body, MeshKit.mat(top, 0.85, 0.0)), "Body")
	var ml := MeshKit.mi(MeshKit.finish(lower, MeshKit.mat(legs, 0.85, 0.0)), "Legs")
	var mh := MeshKit.mi(MeshKit.finish(hands, MeshKit.mat(skin if airline else Pilot.GLOVE, 0.8, 0.0)), "Hands")
	for m in [mb, ml, mh]:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fig.add_child(m)
	# the head on a pivot of its own, so it can drop when he is hit
	var hp := Node3D.new()
	hp.name = "HeadPivot"
	hp.position = Vector3(0, 0.56, 0.06)
	fig.add_child(hp)
	var neck := MeshKit.begin()
	_tube(neck, Vector3(0, -0.02, 0), Vector3(0, 0.10, -0.01), 0.05, 0.048)
	hp.add_child(MeshKit.mi(MeshKit.finish(neck, MeshKit.mat(skin, 0.8, 0.0)), "Neck"))
	var head := _sphere(0.105, Vector3(0, 0.17, -0.02), MeshKit.mat(skin, 0.75, 0.0), Vector3(0.92, 1.08, 1.0))
	head.name = "Head"
	hp.add_child(head)
	if airline:
		var hair := _sphere(0.112, Vector3(0, 0.19, 0.0),
			MeshKit.mat([Color(0.08, 0.06, 0.05), Color(0.30, 0.22, 0.12), Color(0.55, 0.55, 0.55)][rng.randi() % 3], 0.9, 0.0),
			Vector3(0.95, 0.9, 1.0), true)
		hp.add_child(hair)
		var set_st := MeshKit.begin()
		MeshKit.box(set_st, Vector3(0.025, 0.06, 0.08), Vector3(-0.11, 0.16, -0.01))
		MeshKit.box(set_st, Vector3(0.025, 0.06, 0.08), Vector3(0.11, 0.16, -0.01))
		MeshKit.box(set_st, Vector3(0.24, 0.02, 0.03), Vector3(0, 0.285, 0.0))
		MeshKit.box(set_st, Vector3(0.012, 0.012, 0.09), Vector3(-0.09, 0.12, -0.08))
		hp.add_child(MeshKit.mi(MeshKit.finish(set_st, MeshKit.mat(Color(0.08, 0.08, 0.09), 0.6, 0.2)), "Headset"))
	else:
		hp.add_child(_sphere(0.138, Vector3(0, 0.19, -0.005), MeshKit.mat(Pilot.HELMET, 0.5, 0.1),
			Vector3(1.0, 0.95, 1.06)))
		var vis := MeshKit.begin()
		MeshKit.box(vis, Vector3(0.20, 0.07, 0.04), Vector3(0, 0.17, -0.13))
		MeshKit.box(vis, Vector3(0.09, 0.07, 0.07), Vector3(0, 0.08, -0.11))
		hp.add_child(MeshKit.mi(MeshKit.finish(vis, MeshKit.mat(Pilot.VISOR, 0.15, 0.6)), "Visor"))
	for c in hp.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fig.set_meta("head", hp)
	return fig

## Where a crewman can be hit, in his own frame: a ball round the head and
## a capsule up the trunk.
const HEAD_AT := Vector3(0, 0.73, 0.04)
const HEAD_R := 0.13
const TRUNK_A := Vector3(0, 0.02, 0.03)
const TRUNK_B := Vector3(0, 0.50, 0.06)
const TRUNK_R := 0.19

## Where along `from`-`to` it first passes through one of `crew` still
## alive ({node, alive}, figures under `owner`), as (fraction, index); x is
## -1 if it misses them all. Shared by aircraft and vehicles.
static func crew_cross(owner: Node3D, crew: Array, from: Vector3, to: Vector3) -> Vector2:
	var inv := owner.global_transform.affine_inverse()
	var la: Vector3 = inv * from
	var lb: Vector3 = inv * to
	var span: float = maxf(la.distance_to(lb), 0.001)
	var best := Vector2(-1.0, -1.0)
	for i in crew.size():
		if not bool(crew[i]["alive"]):
			continue
		var n: Node3D = crew[i]["node"] as Node3D
		if not is_instance_valid(n):
			continue
		# its frame relative to the owner, through any parents in between
		var xf: Transform3D = inv * n.global_transform
		var mid: Vector3 = xf * Vector3(0, 0.35, -0.1)
		if Geometry3D.get_closest_point_to_segment(mid, la, lb).distance_to(mid) > 0.9:
			continue
		var head: Vector3 = xf * HEAD_AT
		var hc: Vector3 = Geometry3D.get_closest_point_to_segment(head, la, lb)
		var t := -1.0
		if hc.distance_to(head) < HEAD_R:
			t = la.distance_to(hc) / span
		var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			la, lb, xf * TRUNK_A, xf * TRUNK_B)
		if pts[0].distance_to(pts[1]) < TRUNK_R:
			var tt: float = la.distance_to(pts[0]) / span
			t = tt if t < 0.0 else minf(t, tt)
		if t >= 0.0 and (best.x < 0.0 or t < best.x):
			best = Vector2(t, float(i))
	return best

## A crewman hit: slumped forward and to one side, head down.
static func slump(n: Node3D) -> void:
	if not is_instance_valid(n):
		return
	n.rotation = Vector3(-0.42, 0.0, randf_range(-0.3, 0.3))
	var hp: Variant = n.get_meta("head", null)
	if hp is Node3D and is_instance_valid(hp):
		(hp as Node3D).rotation = Vector3(-0.7, 0.0, randf_range(-0.5, 0.5))

static func _sphere(r: float, at: Vector3, m: Material, scl := Vector3.ONE, dome := false) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * (1.0 if dome else 2.0)
	sm.is_hemisphere = dome
	sm.radial_segments = 12
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = at
	mi.scale = scl
	return mi

## A tapered tube from `a` to `b`, capped.
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 7) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var ra := PackedVector3Array()
	var rb := PackedVector3Array()
	for i in seg:
		var t := TAU * float(i) / float(seg)
		var d := u * cos(t) + v * sin(t)
		ra.append(a + d * r0)
		rb.append(b + d * r1)
	for i in seg:
		var j := (i + 1) % seg
		var t := TAU * (float(i) + 0.5) / float(seg)
		MeshKit.quad_n(st, ra[i], ra[j], rb[j], rb[i], u * cos(t) + v * sin(t))
	for i in range(1, seg - 1):
		MeshKit.tri_n(st, ra[0], ra[i], ra[i + 1], -ax)
		MeshKit.tri_n(st, rb[0], rb[i], rb[i + 1], ax)

# -------------------------------------------------------------- gear wells
## A gear door: the skin panels of its zone, hinged along the zone's keel or
## outer edge, painted outside and grey inside. Returns its hinge node.
static func build_door(z: Dictionary, qs: Array, stations: Array, mat_paint: Material,
		mat_in: Material) -> Node3D:
	var s0: Array = JetFactory._section_at(stations, float(z["z0"]))
	var s1: Array = JetFactory._section_at(stations, float(z["z1"]))
	var ha: Vector3 = ring_point(s0, float(z["hinge"]))
	var hb: Vector3 = ring_point(s1, float(z["hinge"]))
	var axis := (hb - ha).normalized()
	var hinge := Node3D.new()
	hinge.name = "GearDoor"
	hinge.position = ha
	var ost := MeshKit.begin()
	var ist := MeshKit.begin()
	var cen := Vector3.ZERO
	for q in qs:
		var n: Vector3 = q[4]
		MeshKit.quad_n(ost, q[0] - ha, q[1] - ha, q[2] - ha, q[3] - ha, n)
		var o := n * 0.035
		MeshKit.quad_n(ist, q[0] - ha - o, q[1] - ha - o, q[2] - ha - o, q[3] - ha - o, -n)
		cen += (q[0] + q[1] + q[2] + q[3]) * 0.25 - ha
	if not qs.is_empty():
		cen /= float(qs.size())
	hinge.add_child(MeshKit.mi(MeshKit.finish(ost, mat_paint), "Skin"))
	hinge.add_child(MeshKit.mi(MeshKit.finish(ist, mat_in), "Inner"))
	# which way round the hinge swings the free edge out, away from the
	# middle of the fuselage
	var mid_y: float = float(s0[3])
	var test: Vector3 = Basis(axis, 0.2) * cen + ha
	var rest: Vector3 = cen + ha
	var sgn: float = 1.0 if Vector2(test.x, test.y - mid_y).length() > Vector2(rest.x, rest.y - mid_y).length() else -1.0
	var ang: float = deg_to_rad(float(z.get("angle", 82.0 if bool(z["stay"]) else 96.0)))
	hinge.set_meta("axis", axis)
	hinge.set_meta("ang", ang * sgn)
	hinge.set_meta("stay", bool(z["stay"]))
	return hinge

## The well behind a door: its edge is the skin's own ring across the band
## at either end, walls straight up from the band's two edges, a ceiling at
## `top`. Faces inward, and open where the skin was.
static func build_cavity(st: SurfaceTool, z: Dictionary, stations: Array, top: float) -> void:
	var a0: float = z["a0"]
	var a1: float = z["a1"]
	var steps: int = maxi(roundi((a1 - a0) / 15.0), 1)
	var ends: Array = []
	for zz in [float(z["z0"]), float(z["z1"])]:
		var sec: Array = JetFactory._section_at(stations, zz)
		var edge := PackedVector3Array()
		for k in steps + 1:
			# a hair inside the skin so the edge never shows through it
			edge.append(ring_point(sec, lerpf(a0, a1, float(k) / float(steps)), 0.01))
		ends.append(edge)
	var e0: PackedVector3Array = ends[0]
	var e1: PackedVector3Array = ends[1]
	var first0 := e0[0]
	var last0 := e0[e0.size() - 1]
	var first1 := e1[0]
	var last1 := e1[e1.size() - 1]
	var up0f := Vector3(first0.x, top, first0.z)
	var up0l := Vector3(last0.x, top, last0.z)
	var up1f := Vector3(first1.x, top, first1.z)
	var up1l := Vector3(last1.x, top, last1.z)
	# the two end walls: the band's edge, then up and across the ceiling
	for which in 2:
		var e: PackedVector3Array = ends[which]
		var poly := PackedVector3Array(e)
		poly.append(up1l if which == 1 else up0l)
		poly.append(up1f if which == 1 else up0f)
		var c := MeshKit.centroid(poly)
		var n := Vector3(0, 0, 1) if which == 0 else Vector3(0, 0, -1)
		for i in poly.size():
			MeshKit.tri_n(st, c, poly[i], poly[(i + 1) % poly.size()], n)
	var mid_x: float = (first0.x + last0.x) * 0.5
	MeshKit.quad_n(st, first0, first1, up1f, up0f, Vector3(signf(mid_x - first0.x), 0, 0))
	MeshKit.quad_n(st, last0, last1, up1l, up0l, Vector3(signf(mid_x - last0.x), 0, 0))
	MeshKit.quad_n(st, up0f, up0l, up1l, up1f, Vector3.DOWN)
