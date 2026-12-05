class_name StreetCars
extends RefCounted
## The vehicles standing in a town's streets.
##
## A car is a side profile drawn as an outline and given its width: a lower
## body with the wheel arches cut out of it, a glasshouse on top that leans in
## towards the roof, the pillars and roof over the glass, and the wheels,
## lamps, bumpers and plates. One mesh, coloured per vertex, one material for
## all of them, and the same mesh for every car of one style and paint, so a
## street of them costs what the boxes did.
##
## The army's own light vehicles and infantry carriers stand among them too,
## left where they stopped: those are the game's models (`TankModel`), built
## once per kind off the tree and baked into one mesh.

const STYLES := ["saloon", "hatch", "estate", "suv", "pickup", "van", "taxi"]

## How often each style turns up in a faction's towns.
const MIX := {
	"usa": {"pickup": 3, "suv": 3, "saloon": 2, "van": 1, "taxi": 1},
	"uk": {"hatch": 3, "estate": 2, "saloon": 2, "van": 1, "taxi": 1},
	"france": {"hatch": 3, "van": 2, "estate": 2, "saloon": 1},
	"russia": {"saloon": 3, "hatch": 1, "suv": 1, "van": 1, "estate": 1},
	"china": {"saloon": 2, "suv": 2, "hatch": 2, "van": 1, "taxi": 1},
	"iran": {"saloon": 3, "pickup": 2, "hatch": 2, "taxi": 1},
}

const TAXI := {"usa": Color(0.93, 0.72, 0.08), "uk": Color(0.05, 0.05, 0.06),
	"russia": Color(0.92, 0.78, 0.12), "china": Color(0.80, 0.52, 0.10),
	"iran": Color(0.92, 0.76, 0.14), "france": Color(0.86, 0.86, 0.84)}

const TYRE := Color(0.06, 0.06, 0.065)
const TRIM := Color(0.10, 0.10, 0.11)
const GLASS := Color(0.07, 0.09, 0.11)
const HUB := Color(0.62, 0.63, 0.64)
const HEAD := Color(0.92, 0.92, 0.86)
const TAIL := Color(0.62, 0.04, 0.04)
const PLATE := Color(0.90, 0.90, 0.86)

static var _cache := {}
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		# paint with the wear and the dirt of a street on it; the colours
		# are the mesh's own
		_mat = PropSkin.mat(PropSkin.PAINT, Color.WHITE, 0.34, 0.3, 1.0, true)
	return _mat

## What the pieces of a prop's `m` are drawn with: its own material, or for
## a vehicle coloured per vertex, the colour of its paint.
static func debris_material(m: Mesh) -> Material:
	if m == null or m.get_surface_count() == 0:
		return null
	var mt: Material = m.surface_get_material(0)
	if mt != _mat or _mat == null:
		return mt
	var arr: Array = m.surface_get_arrays(0)
	var cols: Variant = arr[Mesh.ARRAY_COLOR]
	var c := Color(0.3, 0.3, 0.32)
	if cols is PackedColorArray and (cols as PackedColorArray).size() > 0:
		c = (cols as PackedColorArray)[0]
	return MeshKit.mat(c, 0.5, 0.3)

static func style_for(faction: String, rng: RandomNumberGenerator) -> String:
	var mix: Dictionary = MIX.get(faction, MIX["usa"])
	var total := 0
	for k in mix:
		total += int(mix[k])
	var pick: int = rng.randi() % total
	for k in mix:
		pick -= int(mix[k])
		if pick < 0:
			return String(k)
	return "saloon"

## The sizes of a style, for its solid boxes as much as its mesh: length,
## width, where the wheels are, the waist the glass starts at, the roof, and
## where along it the glass and roof run.
static func dims(style: String) -> Dictionary:
	var d := {"len": 4.5, "w": 1.82, "r": 0.32, "wb": 2.70, "clear": 0.17, "belt": 0.92,
		"roof": 1.44, "ws0": -0.75, "ws1": -0.05, "rs1": 1.35, "rs0": 1.65, "tail": 1.98,
		"lean": 0.20, "cargo": false}
	match style:
		"hatch":
			d.merge({"len": 3.95, "w": 1.74, "wb": 2.50, "belt": 0.90, "roof": 1.46,
				"ws0": -0.55, "ws1": 0.15, "rs1": 1.55, "rs0": 1.86, "tail": 1.90}, true)
		"estate":
			d.merge({"len": 4.65, "belt": 0.93, "roof": 1.48, "ws0": -0.80, "ws1": -0.10,
				"rs1": 2.05, "rs0": 2.22, "tail": 2.25}, true)
		"suv":
			d.merge({"len": 4.75, "w": 1.92, "r": 0.38, "wb": 2.85, "clear": 0.24, "belt": 1.12,
				"roof": 1.78, "ws0": -0.78, "ws1": -0.15, "rs1": 2.10, "rs0": 2.24, "tail": 2.30,
				"lean": 0.12}, true)
		"pickup":
			d.merge({"len": 5.3, "w": 1.92, "r": 0.38, "wb": 3.20, "clear": 0.26, "belt": 1.12,
				"roof": 1.80, "ws0": -0.95, "ws1": -0.35, "rs1": 0.70, "rs0": 0.72, "tail": 2.60,
				"lean": 0.12}, true)
		"van":
			d.merge({"len": 4.9, "w": 1.90, "r": 0.33, "wb": 3.00, "belt": 1.02, "roof": 1.98,
				"ws0": -1.75, "ws1": -1.10, "rs1": -0.25, "rs0": -0.25, "tail": 2.42,
				"lean": 0.06, "cargo": true}, true)
		"taxi":
			d.merge({"roof": 1.48}, true)
	return d

## The solid boxes of a car of `style`, in its own frame: [size, centre].
static func solids(style: String) -> Array:
	var d := dims(style)
	var out: Array = [[Vector3(float(d["w"]), float(d["belt"]), float(d["len"])), Vector3.ZERO]]
	var z0: float = float(d["ws0"])
	var z1: float = float(d["len"]) * 0.5 - 0.1 if bool(d["cargo"]) else float(d["rs0"])
	out.append([Vector3(float(d["w"]) - 0.16, float(d["roof"]), z1 - z0), Vector3(0, 0, (z0 + z1) * 0.5)])
	return out

## `wheels` false leaves them off, for a car that is driven and has its own.
## Where each style's steering wheel is, and which way it faces, and how far
## back the front seats are: [centre, normal, seat z], by "style|faction".
static var steering := {}

static func car(style: String, paint: Color, faction := "", wheels := true) -> ArrayMesh:
	var key := "%s|%s|%s%s" % [style, paint.to_html(false), faction, "" if wheels else "|bare"]
	if _cache.has(key):
		return _cache[key]
	var d := dims(style)
	var st := MeshKit.begin()
	var L: float = d["len"]
	var hw: float = float(d["w"]) * 0.5
	var r: float = d["r"]
	var wb: float = d["wb"]
	var cl: float = d["clear"]
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var front: float = -L * 0.5
	var back: float = L * 0.5
	var wz: Array = [-wb * 0.5 - 0.05, wb * 0.5 - 0.05]
	# ---- the lower body, its outline round from the front bumper ----
	var p := PackedVector2Array()
	var bonnet_z: float = float(d["ws0"])
	var rs0: float = d["rs0"]
	var tail_z: float = float(d["tail"]) - 0.05 if style == "saloon" or style == "taxi" else back - 0.10
	# The cabin is open down to its floor between the screen and the back of
	# it: through the glass there are seats in it, and a dashboard and a wheel,
	# where there was a dark lump. Its floor is raised over the wheels, where
	# an arch comes up under it.
	var cab_f: float = bonnet_z + 0.04
	var cab_b: float = minf(rs0, tail_z - 0.02) - 0.04
	var lo: float = minf(cl + 0.30, belt - 0.25)
	var steps: Array = _cabin_floor(wz, r, cab_f, cab_b, lo, belt)
	p.append(Vector2(front + 0.06, cl + 0.10))
	# under it, with the arches cut out of the sill
	for zc in wz:
		var ra: float = r + 0.07
		p.append(Vector2(float(zc) - ra, cl))
		for k in 9:
			var a: float = PI - PI * float(k) / 8.0
			p.append(Vector2(float(zc) + ra * cos(a), maxf(r + ra * sin(a) * 0.92, cl)))
		p.append(Vector2(float(zc) + ra, cl))
	p.append(Vector2(back - 0.06, cl + 0.10))
	p.append(Vector2(back, cl + 0.42))
	# the tail: a boot, a hatch, or the back of a van or a pickup's bed
	p.append(Vector2(back - 0.05, belt - 0.02))
	p.append(Vector2(tail_z, belt + 0.02))
	# down into the cabin at the back of it, along its floor, up at the front
	p.append(Vector2(cab_b, belt))
	for i in range(steps.size() - 1, -1, -1):
		var sg: Array = steps[i]
		p.append(Vector2(float(sg[1]), float(sg[2])))
		p.append(Vector2(float(sg[0]), float(sg[2])))
	p.append(Vector2(cab_f, belt))
	p.append(Vector2(bonnet_z, belt))
	# the bonnet falls away to the nose
	p.append(Vector2(front + 0.30, belt - 0.12))
	p.append(Vector2(front + 0.04, belt - 0.22))
	p.append(Vector2(front, cl + 0.40))
	st.set_color(paint)
	_extrude(st, p, hw, hw)
	# the doors, standing up either side of the cabin's well -- a piece a
	# step of its floor, so they fill the well's side and no more: one box
	# down to the lowest step stood over the wheel arches, its face in the
	# body side's own plane, and the two fought over every pixel
	for sx in [-1.0, 1.0]:
		for sg in steps:
			var z0: float = float(sg[0])
			var z1: float = float(sg[1])
			var y0: float = float(sg[2])
			if z1 - z0 < 0.005 or belt - y0 < 0.005:
				continue
			MeshKit.box(st, Vector3(0.06, belt - y0, z1 - z0), Vector3(sx * (hw - 0.03), (belt + y0) * 0.5,
				(z0 + z1) * 0.5))
	# ---- the pillars and the roof round the glass (the glass is its own:
	# `glazing`, a pane at a time, put in by `TownSet`) ----
	var gb: float = hw - 0.05
	var gr: float = hw - float(d["lean"])
	var ws0: float = d["ws0"]
	var ws1: float = d["ws1"]
	var rs1: float = d["rs1"]
	st.set_color(paint)
	var lift := 0.012
	var bz: float = lerpf(ws1, rs1, 0.42)
	for sx in [-1.0, 1.0]:
		# A pillars, along the edge of the screen
		_pillar(st, Vector2(ws0, belt), Vector2(ws1, roof), 0.10, 1.0, gb, gr, belt, roof, lift, sx)
		# B pillar between the doors, and a C pillar at the back of the glass
		_pillar(st, Vector2(bz, belt), Vector2(bz, roof), 0.11, 0.0, gb, gr, belt, roof, lift, sx)
		if style == "saloon" or style == "taxi" or style == "estate" or style == "suv":
			var cz: float = lerpf(ws1, rs1, 0.80)
			_pillar(st, Vector2(cz, belt), Vector2(cz, roof), 0.09, 0.0, gb, gr, belt, roof, lift, sx)
		_pillar(st, Vector2(rs0, belt), Vector2(rs1, roof), 0.24 if style in ["saloon", "taxi"] else 0.14, -1.0,
			gb, gr, belt, roof, lift, sx)
	# the roof, a skin over the top of the glass
	MeshKit.box(st, Vector3(gr * 2.0 + 0.03, 0.05, rs1 - ws1 + 0.06), Vector3(0, roof + 0.01, (ws1 + rs1) * 0.5))
	# ---- inside ----
	var inn := MeshKit.begin()
	_cabin(inn, style, d, paint, faction, steps, cab_f, cab_b, gb, gr, wheels)
	if bool(d["cargo"]):
		# a van's box behind the cab, as tall as the cab
		var cb := PackedVector2Array([Vector2(rs0, belt), Vector2(rs0, roof), Vector2(back - 0.08, roof),
			Vector2(back - 0.03, belt)])
		_extrude(st, cb, gb + 0.02, gr + 0.02, belt, roof)
		st.set_color(TRIM)
		MeshKit.box(st, Vector3(0.02, roof - belt - 0.15, 0.02), Vector3(gb + 0.03, (belt + roof) * 0.5, lerpf(rs0, back, 0.55)))
		MeshKit.box(st, Vector3(0.02, roof - belt - 0.15, 0.02), Vector3(-gb - 0.03, (belt + roof) * 0.5, lerpf(rs0, back, 0.55)))
		MeshKit.box(st, Vector3(0.02, roof - cl - 0.25, 0.02), Vector3(0, (roof + cl) * 0.5, back + 0.005))
	if style == "pickup":
		# the bed: its sides and tailgate standing over the deck, the deck dark
		st.set_color(paint)
		for sx in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.08, 0.30, back - rs0 - 0.05), Vector3(sx * (hw - 0.04), belt + 0.15,
				(rs0 + back) * 0.5))
		MeshKit.box(st, Vector3(hw * 2.0, 0.30, 0.08), Vector3(0, belt + 0.15, back - 0.04))
		st.set_color(TRIM)
		MeshKit.box(st, Vector3(hw * 2.0 - 0.18, 0.02, back - rs0 - 0.14), Vector3(0, belt + 0.03, (rs0 + back) * 0.5))
	# ---- the trim ----
	st.set_color(TRIM)
	# bumpers, front and back, and the sills between the wheels
	MeshKit.box(st, Vector3(hw * 2.0 + 0.02, 0.20, 0.14), Vector3(0, cl + 0.22, front + 0.03))
	MeshKit.box(st, Vector3(hw * 2.0 + 0.02, 0.20, 0.14), Vector3(0, cl + 0.22, back - 0.03))
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.04, 0.10, wz[1] - wz[0] - (r + 0.07) * 2.0), Vector3(sx * (hw + 0.005),
			cl + 0.08, (float(wz[0]) + float(wz[1])) * 0.5))
		# a strip along the bottom of the windows, door handles, a mirror
		MeshKit.box(st, Vector3(0.03, 0.03, rs0 - ws0),
			Vector3(sx * (gb + 0.01), belt + 0.01, (ws0 + rs0) * 0.5))
		for hz in [lerpf(ws1, rs1, 0.30), lerpf(ws1, rs1, 0.72)]:
			MeshKit.box(st, Vector3(0.03, 0.04, 0.16), Vector3(sx * (hw + 0.01), belt - 0.12, hz))
		st.set_color(paint)
		MeshKit.box(st, Vector3(0.16, 0.10, 0.08), Vector3(sx * (gb + 0.10), belt + 0.10, ws0 + 0.12))
		st.set_color(TRIM)
	# the grille
	MeshKit.box(st, Vector3(hw * 0.95, 0.16, 0.04), Vector3(0, belt - 0.32, front + 0.03))
	# lamps: white at the front, red at the back
	st.set_color(HEAD)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.36, 0.11, 0.06), Vector3(sx * (hw - 0.26), belt - 0.27, front + 0.04))
	st.set_color(TAIL)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.30, 0.13, 0.05), Vector3(sx * (hw - 0.20), belt - 0.15, back - 0.01))
	# number plates: yellow at the back in Britain
	st.set_color(PLATE)
	MeshKit.box(st, Vector3(0.52, 0.11, 0.02), Vector3(0, cl + 0.22, front - 0.045))
	st.set_color(Color(0.92, 0.78, 0.10) if faction == "uk" else PLATE)
	MeshKit.box(st, Vector3(0.52, 0.11, 0.02), Vector3(0, cl + 0.47, back + 0.01))
	if style == "taxi":
		# the light on the roof
		st.set_color(Color(0.95, 0.90, 0.60))
		MeshKit.box(st, Vector3(0.62, 0.16, 0.22), Vector3(0, roof + 0.11, (ws1 + rs1) * 0.5))
	# ---- the wheels ----
	if wheels:
		for zc in wz:
			for sx in [-1.0, 1.0]:
				_wheel(st, Vector3(sx * (hw - 0.11), r, float(zc)), r, 0.22, sx)
	var m: ArrayMesh = MeshKit.finish(st, material())
	inn.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, cabin_material())
	_cache[key] = m
	return m

## A box lorry: a cab over the front wheels, a box body behind it, six wheels.
static func lorry(paint: Color, box: Color, faction := "") -> ArrayMesh:
	var key := "lorry|%s|%s|%s" % [paint.to_html(false), box.to_html(false), faction]
	if _cache.has(key):
		return _cache[key]
	var st := MeshKit.begin()
	var L := 7.6
	var hw := 1.22
	var r := 0.48
	var front: float = -L * 0.5
	var cab_back: float = front + 1.9
	# chassis rails, dark, the length of it
	st.set_color(TRIM)
	MeshKit.box(st, Vector3(1.0, 0.28, L - 0.4), Vector3(0, 0.78, 0.1))
	MeshKit.box(st, Vector3(hw * 2.0 + 0.02, 0.26, 0.16), Vector3(0, 0.52, front + 0.02))
	# the cab: a box with a raked screen
	st.set_color(paint)
	var cab := PackedVector2Array([Vector2(front, 0.62), Vector2(front, 1.80), Vector2(front + 0.18, 2.92),
		Vector2(cab_back, 2.98), Vector2(cab_back, 0.62)])
	_extrude(st, cab, hw, hw)
	st.set_color(GLASS)
	var scr := PackedVector2Array([Vector2(front - 0.012, 1.86), Vector2(front + 0.148, 2.80),
		Vector2(front + 0.25, 2.80), Vector2(front + 0.07, 1.86)])
	_extrude(st, scr, hw - 0.12, hw - 0.12)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.02, 0.80, 0.95), Vector3(sx * (hw + 0.005), 2.30, front + 0.85))
	# the box behind it
	st.set_color(box)
	MeshKit.box(st, Vector3(hw * 2.0 + 0.04, 2.55, L - 2.1), Vector3(0, 0.95 + 1.275, cab_back + 0.1 + (L - 2.1) * 0.5))
	st.set_color(TRIM)
	MeshKit.box(st, Vector3(hw * 2.0 + 0.06, 0.08, L - 2.1), Vector3(0, 0.95, cab_back + 0.1 + (L - 2.1) * 0.5))
	MeshKit.box(st, Vector3(0.03, 2.4, 0.03), Vector3(0, 2.25, L * 0.5 + 0.03))
	# lamps, plates, grille
	MeshKit.box(st, Vector3(hw * 1.3, 0.40, 0.04), Vector3(0, 1.25, front - 0.01))
	st.set_color(HEAD)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.30, 0.16, 0.05), Vector3(sx * (hw - 0.25), 0.95, front - 0.01))
	st.set_color(TAIL)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.24, 0.12, 0.05), Vector3(sx * (hw - 0.18), 0.90, L * 0.5 + 0.03))
	st.set_color(Color(0.92, 0.78, 0.10) if faction == "uk" else PLATE)
	MeshKit.box(st, Vector3(0.52, 0.11, 0.02), Vector3(0, 0.70, L * 0.5 + 0.06))
	# the mirrors out on arms
	st.set_color(TRIM)
	for sx in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.10, 0.36, 0.08), Vector3(sx * (hw + 0.22), 2.25, front + 0.25))
	for zc in [front + 0.95, L * 0.5 - 1.95, L * 0.5 - 0.95]:
		for sx in [-1.0, 1.0]:
			_wheel(st, Vector3(sx * (hw - 0.22), r, float(zc)), r, 0.34, sx)
	var m: ArrayMesh = MeshKit.finish(st, material())
	_cache[key] = m
	return m

static func lorry_solids() -> Array:
	return [[Vector3(2.48, 3.5, 7.6), Vector3.ZERO]]

## An army vehicle of `kind` (`VehicleSpec.KINDS`) as one mesh, standing on
## the ground at its origin: [mesh, its bounds].
static func army(kind: String) -> Array:
	var key := "army|" + kind
	if _cache.has(key):
		return _cache[key]
	var tk := Tank.new()
	tk.kind = kind
	tk._cls = String(VehicleSpec.KINDS[kind].get("class", "mbt"))
	tk._model.build()
	# no one is left sitting in it
	var skip := {}
	for c in tk.crew:
		skip[(c as Dictionary)["node"]] = true
	var groups := {}
	_gather(tk, Transform3D.IDENTITY, skip, groups)
	var raw := ArrayMesh.new()
	for g in groups.values():
		(g[0] as SurfaceTool).commit(raw)
		raw.surface_set_material(raw.get_surface_count() - 1, g[1])
	var box: AABB = raw.get_aabb()
	# stood on its wheels or its tracks: the bottom of it at the origin
	var shift := Transform3D(Basis.IDENTITY, Vector3(0, -box.position.y, 0))
	var out := ArrayMesh.new()
	for s in raw.get_surface_count():
		var t := SurfaceTool.new()
		t.append_from(raw, s, shift)
		t.commit(out)
		out.surface_set_material(s, raw.surface_get_material(s))
	tk.free()
	var res: Array = [out, out.get_aabb()]
	_cache[key] = res
	return res

## Which army vehicles a town of `faction` has standing in it: its own
## side's light vehicles and carriers.
static func army_kinds(faction: String) -> Array:
	var out: Array = []
	for k in VehicleSpec.KINDS:
		var kd: Dictionary = VehicleSpec.KINDS[k]
		var cls: String = String(kd.get("class", ""))
		if not (cls == "lav" or cls == "ifv") or String(kd.get("faction", "")) != faction:
			continue
		if String((kd.get("chassis", {}) as Dictionary).get("mount", "")) == "quad":
			continue
		out.append(k)
	return out

static func _gather(n: Node, xf: Transform3D, skip: Dictionary, groups: Dictionary) -> void:
	for c in n.get_children():
		if skip.has(c) or not (c is Node3D):
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null and mi.visible:
			var src: ArrayMesh = mi.mesh as ArrayMesh
			if src == null:
				# a cylinder or a sphere, made as triangles all the same
				src = ArrayMesh.new()
				for s in mi.mesh.get_surface_count():
					src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
					src.surface_set_material(s, mi.mesh.surface_get_material(s))
			for s in src.get_surface_count():
				if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var m: Material = mi.get_surface_override_material(s)
				if m == null:
					m = mi.material_override
				if m == null:
					m = src.surface_get_material(s)
				var fmt: int = src.surface_get_format(s) & (Mesh.ARRAY_FORMAT_NORMAL
					| Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TANGENT
					| Mesh.ARRAY_FORMAT_INDEX)
				var gk := "%d|%d" % [m.get_instance_id() if m != null else 0, fmt]
				if not groups.has(gk):
					groups[gk] = [SurfaceTool.new(), m]
				((groups[gk] as Array)[0] as SurfaceTool).append_from(src, s, cx)
		_gather(c, cx, skip, groups)

## An outline in (z, y), given its width across x: `w0` either side at `y0`
## and `w1` at `y1`, and in between as the height goes.
static func _extrude(st: SurfaceTool, poly: PackedVector2Array, w0: float, w1: float,
		y0 := 0.0, y1 := 1.0) -> void:
	var thick := PackedFloat32Array()
	for q in poly:
		var t: float = clampf((q.y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0) if w0 != w1 else 0.0
		thick.append(lerpf(w0, w1, t))
	MeshKit.prism(st, poly, Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0), thick)

## A wheel on the axle across x: the tyre, and the hub on the side `side` faces.
static func _wheel(st: SurfaceTool, c: Vector3, r: float, w: float, side: float) -> void:
	var seg := 14
	var hx: float = w * 0.5
	st.set_color(TYRE)
	for k in seg:
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		var d0 := Vector3(0, sin(a0), cos(a0))
		var d1 := Vector3(0, sin(a1), cos(a1))
		var n := (d0 + d1).normalized()
		MeshKit.quad_n(st, c + d0 * r + Vector3(-hx, 0, 0), c + d1 * r + Vector3(-hx, 0, 0),
			c + d1 * r + Vector3(hx, 0, 0), c + d0 * r + Vector3(hx, 0, 0), n)
		# the tyre's wall, and the wheel inside it
		var o := Vector3(side * hx, 0, 0)
		var nn := Vector3(side, 0, 0)
		st.set_color(TYRE)
		MeshKit.quad_n(st, c + o + d0 * r, c + o + d1 * r, c + o + d1 * r * 0.66, c + o + d0 * r * 0.66, nn)
		st.set_color(HUB)
		MeshKit.tri_n(st, c + o * 1.02, c + o * 1.02 + d0 * r * 0.66, c + o * 1.02 + d1 * r * 0.66, nn)
		st.set_color(TYRE)
		var oi := -o
		MeshKit.quad_n(st, c + oi + d0 * r, c + oi + d1 * r, c + oi, c + oi, -nn)

## A pillar on side `sx` (-1 or 1) of the glass: a strip `wide` along the line
## from `a` to `b`, behind it (`align` 1), in front (-1) or across it (0),
## from a little inside the glass to `lift` proud of it. They were slabs the
## width of the car, which did not matter while the glass was a dark lump and
## was a wall across the windscreen once it could be seen through.
static func _pillar(st: SurfaceTool, a: Vector2, b: Vector2, wide: float, align: float, gb: float,
		gr: float, y0: float, y1: float, lift: float, sx: float) -> void:
	var dz := Vector2(wide * 0.5, 0.0)
	var mid := Vector2((wide * 0.5 + 0.01) * align, 0.0)
	var poly: Array = [a + mid - dz, b + mid - dz, b + mid + dz, a + mid + dz]
	var outer: Array = []
	var inner: Array = []
	var c := Vector3.ZERO
	for q in poly:
		var t: float = clampf(((q as Vector2).y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0)
		var w: float = lerpf(gb, gr, t)
		outer.append(Vector3(sx * (w + lift), (q as Vector2).y, (q as Vector2).x))
		inner.append(Vector3(sx * (w - 0.05), (q as Vector2).y, (q as Vector2).x))
		c += outer[-1] + inner[-1]
	c /= 8.0
	MeshKit.quad(st, outer[0], outer[1], outer[2], outer[3], c)
	MeshKit.quad(st, inner[0], inner[1], inner[2], inner[3], c)
	for i in 4:
		var j: int = (i + 1) % 4
		MeshKit.quad(st, outer[i], outer[j], inner[j], inner[i], c)

## The cabin's floor from `z0` to `z1`: [from, to, height] along it, at `lo`
## and raised where a wheel arch comes up under it.
static func _cabin_floor(wz: Array, r: float, z0: float, z1: float, lo: float, belt: float) -> Array:
	var ra: float = r + 0.07
	var hi: float = minf(r + ra * 0.92 + 0.05, belt - 0.08)
	var cuts: Array = [z0, z1]
	var raised: Array = []
	for zc in wz:
		var a: float = float(zc) - ra - 0.04
		var b: float = float(zc) + ra + 0.04
		if b > z0 and a < z1 and hi > lo:
			raised.append([a, b])
			cuts.append(clampf(a, z0, z1))
			cuts.append(clampf(b, z0, z1))
	cuts.sort()
	var out: Array = []
	for i in cuts.size() - 1:
		var a2: float = cuts[i]
		var b2: float = cuts[i + 1]
		if b2 - a2 < 0.01:
			continue
		var m: float = (a2 + b2) * 0.5
		var h: float = lo
		for rr in raised:
			if m > float(rr[0]) and m < float(rr[1]):
				h = hi
		if not out.is_empty() and absf(float(out[-1][2]) - h) < 1e-4:
			out[-1][1] = b2
		else:
			out.append([a2, b2, h])
	return out

static var _cabin_mat: ShaderMaterial = null

## What the inside of a car is covered in: cloth and vinyl, the colours the
## mesh's own.
static func cabin_material() -> ShaderMaterial:
	if _cabin_mat == null:
		_cabin_mat = PropSkin.mat(PropSkin.CLOTH, Color.WHITE, 0.95, 0.0, 1.0, true)
	return _cabin_mat

## Inside a car: carpet, the door cards, the dashboard and the wheel -- on
## the right in Britain -- the front seats, a bench behind them where there
## is the room, and the headlining.
static func _cabin(inn: SurfaceTool, style: String, d: Dictionary, paint: Color, faction: String,
		steps: Array, cab_f: float, cab_b: float, gb: float, gr: float, wheel := true) -> void:
	var hw: float = float(d["w"]) * 0.5
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var ws1: float = d["ws1"]
	var rs1: float = d["rs1"]
	var lo: float = INF
	for sg in steps:
		lo = minf(lo, float(sg[2]))
	var trims: Array = [Color(0.13, 0.13, 0.14), Color(0.42, 0.37, 0.30), Color(0.24, 0.17, 0.12)]
	var seat_c: Color = trims[absi(hash(paint.to_html(false) + style)) % trims.size()]
	inn.set_color(Color(0.09, 0.09, 0.09))
	for sg in steps:
		MeshKit.box(inn, Vector3(gb * 2.0 - 0.10, 0.02, float(sg[1]) - float(sg[0])),
			Vector3(0, float(sg[2]) + 0.01, (float(sg[0]) + float(sg[1])) * 0.5))
	inn.set_color(seat_c.darkened(0.35))
	for sx in [-1.0, 1.0]:
		for sg in steps:
			if float(sg[1]) - float(sg[0]) < 0.005 or belt - float(sg[2]) < 0.005:
				continue
			MeshKit.box(inn, Vector3(0.02, belt - float(sg[2]), float(sg[1]) - float(sg[0])),
				Vector3(sx * (hw - 0.07), (belt + float(sg[2])) * 0.5, (float(sg[0]) + float(sg[1])) * 0.5))
	# the dashboard, across under the screen
	var dash_d := 0.42
	inn.set_color(Color(0.06, 0.06, 0.07))
	MeshKit.box(inn, Vector3(gb * 2.0 - 0.12, belt + 0.07 - (lo + 0.25), dash_d),
		Vector3(0, (belt + 0.07 + lo + 0.25) * 0.5, cab_f + dash_d * 0.5))
	# the front seats, and the wheel in front of the driver's
	var zf: float = clampf(ws1 + 0.45, cab_f + dash_d + 0.45, cab_b - 0.30)
	var sxw: float = hw * 0.48
	for sx in [-1.0, 1.0]:
		_seat(inn, Vector3(sx * sxw, lo, zf), 0.50, belt, roof, seat_c, true)
	var drv: float = 1.0 if faction == "uk" else -1.0
	var wc := Vector3(drv * sxw, belt + 0.04, lerpf(cab_f + dash_d, zf, 0.25))
	var wn := Vector3(0, 0.5, 1).normalized()
	# a car that is driven turns its own (see `TankModel._build_car`)
	steering["%s|%s" % [style, faction]] = [wc, wn, zf, Vector3(0, lo + 0.24, zf - 0.22)]
	inn.set_color(Color(0.05, 0.05, 0.05))
	if wheel:
		_ring(inn, wc, 0.18, wn)
	# the console between them
	inn.set_color(Color(0.07, 0.07, 0.08))
	MeshKit.box(inn, Vector3(0.20, 0.24, 0.55), Vector3(0, lo + 0.12, zf - 0.10))
	# a bench behind, if the cabin goes back that far -- and inside the
	# back window: it rakes forward as it rises, and a bench whose back and
	# headrests stood straight up came out through the glass
	var zr: float = minf(cab_b - 0.32, zf + 1.0)
	if not bool(d["cargo"]):
		var rs0g: float = d["rs0"]
		var head_top: float = minf(minf(belt + 0.30, roof - 0.30) + 0.12, roof - 0.14) + 0.08
		var zg: float = rs0g + (rs1 - rs0g) * clampf((head_top - belt) / maxf(roof - belt, 0.01), 0.0, 1.0)
		zr = minf(zr, zg - 0.36)
	if zr - zf > 0.60:
		_seat(inn, Vector3(0, lo, zr), gb * 2.0 - 0.24, belt, roof, seat_c, false)
	inn.set_color(Color(0.55, 0.53, 0.50))
	MeshKit.box(inn, Vector3(gr * 2.0 - 0.04, 0.02, rs1 - ws1), Vector3(0, roof - 0.03, (ws1 + rs1) * 0.5))

## A seat `wide` across with its front edge's middle over `at` (on the
## floor): its frame, cushion, back, and a headrest -- one, or two on a bench.
static func _seat(inn: SurfaceTool, at: Vector3, wide: float, belt: float, roof: float, col: Color,
		single: bool) -> void:
	var fl: float = at.y
	inn.set_color(col.darkened(0.5))
	MeshKit.box(inn, Vector3(wide * 0.7, 0.14, 0.36), Vector3(at.x, fl + 0.07, at.z))
	inn.set_color(col)
	MeshKit.box(inn, Vector3(wide, 0.11, 0.48), Vector3(at.x, fl + 0.195, at.z))
	var top: float = minf(belt + 0.30, roof - 0.30)
	MeshKit.box(inn, Vector3(wide, top - (fl + 0.25), 0.12), Vector3(at.x, (top + fl + 0.25) * 0.5, at.z + 0.26))
	var heads: Array = [0.0] if single else [-wide * 0.3, wide * 0.3]
	for hx in heads:
		MeshKit.box(inn, Vector3(0.24, 0.16, 0.10), Vector3(at.x + float(hx), minf(top + 0.12, roof - 0.14),
			at.z + 0.28))

## A steering wheel: a flat ring `r` across at `c`, facing `n`, seen from
## either side.
static func _ring(inn: SurfaceTool, c: Vector3, r: float, n: Vector3) -> void:
	var u := Vector3.RIGHT
	var v: Vector3 = n.cross(u).normalized()
	var seg := 14
	for k in seg:
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		var d0: Vector3 = u * cos(a0) + v * sin(a0)
		var d1: Vector3 = u * cos(a1) + v * sin(a1)
		var p0: Vector3 = c + d0 * r
		var p1: Vector3 = c + d1 * r
		var q0: Vector3 = c + d0 * (r - 0.035)
		var q1: Vector3 = c + d1 * (r - 0.035)
		MeshKit.quad_n(inn, p0, p1, q1, q0, n)
		MeshKit.quad_n(inn, p0, p1, q1, q0, -n)
	# the spoke across, and the column down into the dash
	MeshKit.box(inn, Vector3(r * 2.0 - 0.04, 0.03, 0.02), c)
	MeshKit.box(inn, Vector3(0.05, 0.05, 0.25), c - n * 0.13)

# --------------------------------------------------------------------- glass
## The panes of a car of `style`, in its own frame: [a, b, c, d] each, a to b
## along its bottom edge and d over a. `TownSet` hangs each on the car on its
## own, so a round through one breaks that one.
static func glazing(style: String) -> Array:
	var d := dims(style)
	var hw: float = float(d["w"]) * 0.5
	var gb: float = hw - 0.05
	var gr: float = hw - float(d["lean"])
	var belt: float = d["belt"]
	var roof: float = d["roof"]
	var ws0: float = d["ws0"]
	var ws1: float = d["ws1"]
	var rs0: float = d["rs0"]
	var rs1: float = d["rs1"]
	var bz: float = lerpf(ws1, rs1, 0.42)
	var out: Array = []
	out.append([Vector3(-gb, belt, ws0), Vector3(gb, belt, ws0), Vector3(gr, roof, ws1), Vector3(-gr, roof, ws1)])
	if not bool(d["cargo"]):
		out.append([Vector3(-gb, belt, rs0), Vector3(gb, belt, rs0), Vector3(gr, roof, rs1),
			Vector3(-gr, roof, rs1)])
	for sx in [-1.0, 1.0]:
		out.append([Vector3(sx * gb, belt, ws0 + 0.06), Vector3(sx * gb, belt, bz), Vector3(sx * gr, roof, bz),
			Vector3(sx * gr, roof, ws1 + 0.06)])
		out.append([Vector3(sx * gb, belt, bz), Vector3(sx * gb, belt, rs0 - 0.04),
			Vector3(sx * gr, roof, rs1 - 0.04), Vector3(sx * gr, roof, bz)])
	return out

## A lorry's: its screen and the cab's two side windows, over the dark of the
## cab.
static func lorry_glazing() -> Array:
	var hw := 1.22
	var front := -3.8
	var w: float = hw - 0.12
	var out: Array = [[Vector3(-w, 1.86, front - 0.03), Vector3(w, 1.86, front - 0.03), Vector3(w, 2.80, front + 0.13),
		Vector3(-w, 2.80, front + 0.13)]]
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw + 0.025)
		out.append([Vector3(x, 1.9, front + 0.375), Vector3(x, 1.9, front + 1.325), Vector3(x, 2.7, front + 1.325),
			Vector3(x, 2.7, front + 0.375)])
	return out

## A bus's: four down each side on each deck, over the band of dark glass.
static func bus_glazing(decks: int) -> Array:
	var out: Array = []
	for lvl in decks:
		var yc: float = 1.75 + float(lvl) * 1.85
		for sx in [-1.0, 1.0]:
			var x: float = sx * 1.285
			for k in 4:
				var zc: float = -3.525 + float(k) * 2.35
				out.append([Vector3(x, yc - 0.37, zc - 1.12), Vector3(x, yc - 0.37, zc + 1.12),
					Vector3(x, yc + 0.37, zc + 1.12), Vector3(x, yc + 0.37, zc - 1.12)])
	return out

static var _glass: StandardMaterial3D = null

## Glass with the inside of the car to be seen through it.
static func glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = MeshKit.mat(Color(0.16, 0.21, 0.24, 0.55), 0.04, 0.7)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass

## Pane `q` as a mesh, kept by `key` (a style and which pane).
static func pane_mesh(key: String, q: Array) -> ArrayMesh:
	var k := "pane|" + key
	if _cache.has(k):
		return _cache[k]
	var st := MeshKit.begin()
	var a: Vector3 = q[0]
	var n: Vector3 = ((q[1] as Vector3) - a).cross((q[3] as Vector3) - a).normalized()
	MeshKit.quad_n(st, q[0], q[1], q[2], q[3], n)
	var m: ArrayMesh = MeshKit.finish(st, glass_material())
	_cache[k] = m
	return m
