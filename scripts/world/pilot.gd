class_name Pilot
extends Node3D
## Low-poly aircrew figure with procedural walk / climb / seated poses, and the
## ability to hand itself over to a physics ragdoll.

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var shin_l: Node3D
var shin_r: Node3D

var foot_l: Node3D
var foot_r: Node3D

var _head_meshes: Array = []
var weapon_mount: Node3D

const SUIT := Color(0.30, 0.33, 0.26)
const HARNESS := Color(0.16, 0.17, 0.15)
const HELMET := Color(0.80, 0.81, 0.83)
const VISOR := Color(0.10, 0.09, 0.06)

func _bit(size: Vector3, at: Vector3, col: Color) -> MeshInstance3D:
	var key := "box%s" % str(size)
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	return _put(_meshes[key], at, col)

# ------------------------------------------------------------------ shapes
# Rounded parts rather than boxes: a limb is a capsule, a head is a ball, a
# helmet is a dome. Every one of them is a shared resource, keyed on its size
# and its colour, so a squad of two dozen men makes each mesh and each
# material once -- the box figure built a fresh material for every part of
# every man.
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}

static func _mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if not _mats.has(k):
		var m := MeshKit.mat(col, 0.85, 0.0)
		# Whatever of him comes right up to the lens thins out instead of
		# filling it: looking down in first person the shoulders and the top of
		# the chest were twenty centimetres off the eye, and the view was the
		# inside of a sleeve. Further off he is solid -- he is not hidden, and
		# nobody else is ever that close to him. Not the hands, which are on
		# the weapon under the eye and are meant to be seen.
		if col != GLOVE:
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			m.distance_fade_min_distance = 0.22
			m.distance_fade_max_distance = 0.48
		_mats[k] = m
	return _mats[k]

func _put(m: Mesh, at: Vector3, col: Color, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Bit"
	mi.mesh = m
	mi.material_override = _mat(col)
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	return mi

## A capsule `len` long end to end, standing up its own Y.
func _cap(r: float, length: float, at: Vector3, col: Color, scl := Vector3.ONE,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var key := "cap%.3f_%.3f" % [r, length]
	if not _meshes.has(key):
		var cm := CapsuleMesh.new()
		cm.radius = r
		cm.height = maxf(length, r * 2.0 + 0.001)
		cm.radial_segments = 10
		cm.rings = 2
		_meshes[key] = cm
	return _put(_meshes[key], at, col, scl, rot)

func _ball(r: float, at: Vector3, col: Color, scl := Vector3.ONE, dome := false) -> MeshInstance3D:
	var key := "ball%.3f_%s" % [r, str(dome)]
	if not _meshes.has(key):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * (1.0 if dome else 2.0)
		sm.is_hemisphere = dome
		sm.radial_segments = 14
		sm.rings = 6 if dome else 8
		_meshes[key] = sm
	return _put(_meshes[key], at, col, scl)

# -------------------------------------------------------------------- kit
# Pouches, grenades, a radio and a face. Each is one mesh coloured per
# vertex and shared by every man, so the detail is three draws a figure,
# not thirty.
static var _kit: Dictionary = {}
static var _kit_mat: StandardMaterial3D = null

func _kit_mi(part: String) -> MeshInstance3D:
	if not _kit.has(part):
		_kit[part] = _build_kit(part)
	if _kit_mat == null:
		_kit_mat = MeshKit.mat(Color.WHITE, 0.85, 0.0)
		_kit_mat.vertex_color_use_as_albedo = true
		_kit_mat.vertex_color_is_srgb = true
		_kit_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_kit_mat.distance_fade_min_distance = 0.22
		_kit_mat.distance_fade_max_distance = 0.48
	var mi := MeshInstance3D.new()
	mi.name = "Kit"
	mi.mesh = _kit[part]
	mi.material_override = _kit_mat
	return mi

const POUCH := Color(0.25, 0.26, 0.21)
const FRAG := Color(0.24, 0.28, 0.17)
const SMOKE := Color(0.36, 0.38, 0.33)
const METAL := Color(0.45, 0.46, 0.47)

static func _build_kit(part: String) -> ArrayMesh:
	var st := MeshKit.begin()
	match part:
		"chest":
			# three magazine pouches across the front, flaps over them
			for x in [-0.085, 0.0, 0.085]:
				st.set_color(POUCH)
				MeshKit.box(st, Vector3(0.075, 0.10, 0.05), Vector3(x, 0.17, -0.172))
				st.set_color(HARNESS)
				MeshKit.box(st, Vector3(0.08, 0.022, 0.056), Vector3(x, 0.224, -0.172))
			# two frags high on the right, a smoke on the left
			for y in [0.30, 0.37]:
				st.set_color(FRAG)
				FlightDeck._tube(st, Vector3(0.15, y - 0.032, -0.15), Vector3(0.15, y + 0.032, -0.15),
					0.027, 0.027, 8)
				st.set_color(METAL)
				MeshKit.box(st, Vector3(0.010, 0.05, 0.010), Vector3(0.178, y, -0.15))
			st.set_color(SMOKE)
			FlightDeck._tube(st, Vector3(-0.155, 0.27, -0.145), Vector3(-0.155, 0.37, -0.145), 0.024, 0.024, 8)
			# a radio on the back of the left shoulder, and its whip
			st.set_color(POUCH)
			MeshKit.box(st, Vector3(0.07, 0.13, 0.08), Vector3(-0.13, 0.30, 0.15))
			st.set_color(HARNESS)
			FlightDeck._tube(st, Vector3(-0.13, 0.36, 0.16), Vector3(-0.15, 0.64, 0.19), 0.004, 0.003, 4)
			# shoulder straps of the carrier
			for x in [-0.12, 0.12]:
				MeshKit.box(st, Vector3(0.05, 0.03, 0.26), Vector3(x, 0.46, 0.0))
		"belt":
			st.set_color(HARNESS)
			MeshKit.box(st, Vector3(0.35, 0.045, 0.20), Vector3(0.0, 0.10, 0.0))
			st.set_color(POUCH)
			# dump pouch on the right hip, a first aid kit at the back,
			# a pistol magazine pair on the left
			MeshKit.box(st, Vector3(0.08, 0.12, 0.09), Vector3(0.20, 0.04, 0.05))
			MeshKit.box(st, Vector3(0.15, 0.08, 0.06), Vector3(0.0, 0.08, 0.13))
			MeshKit.box(st, Vector3(0.06, 0.08, 0.05), Vector3(-0.20, 0.07, -0.04))
		"face":
			# nose and mouth under the visor, ears either side
			st.set_color(SKIN.darkened(0.06))
			MeshKit.box(st, Vector3(0.022, 0.034, 0.024), Vector3(0.0, 0.084, -0.110))
			for x in [-0.099, 0.099]:
				MeshKit.box(st, Vector3(0.016, 0.042, 0.030), Vector3(x, 0.105, -0.008))
			st.set_color(Color(0.36, 0.18, 0.16))
			MeshKit.box(st, Vector3(0.042, 0.009, 0.010), Vector3(0.0, 0.047, -0.103))
			# brows above the visor line, chin strap down to the jaw
			st.set_color(Color(0.14, 0.11, 0.08))
			for x in [-0.036, 0.036]:
				MeshKit.box(st, Vector3(0.034, 0.008, 0.010), Vector3(x, 0.155, -0.104))
			st.set_color(HARNESS)
			for x in [-1.0, 1.0]:
				FlightDeck._tube(st, Vector3(x * 0.104, 0.15, -0.01), Vector3(x * 0.05, 0.02, -0.07),
					0.005, 0.005, 4)
			# the night sight mount on the front of the helmet
			st.set_color(Color(0.10, 0.10, 0.11))
			MeshKit.box(st, Vector3(0.045, 0.035, 0.022), Vector3(0.0, 0.205, -0.135))
	return MeshKit.finish(st)

func _joint(parent: Node3D, at: Vector3, nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = at
	parent.add_child(n)
	return n

## How tall he is drawn against the rig's own measurements: see `build`.
const STATURE := 0.94
const SKIN := Color(0.72, 0.58, 0.48)
const GLOVE := Color(0.20, 0.20, 0.22)
const BOOT := Color(0.12, 0.12, 0.13)

## `suit` and `helmet` are what he is wearing; `patch` is a flash on each
## shoulder, which is how you tell whose side a man is on across a street.
func build(suit := SUIT, helmet := HELMET, patch := Color(0, 0, 0, 0)) -> void:
	# The rig is drawn at 1.91 m to the top of the helmet, eyes at 1.73; a
	# man is nearer 1.80 and 1.65, and everything he stood beside -- a door,
	# a hold, an aeroplane -- looked a size too small. Scaled as a whole so
	# every limb, reach and pose keeps its proportions.
	scale = Vector3.ONE * STATURE
	hips = _joint(self, Vector3(0, 0.92, 0), "Hips")
	# pelvis: a capsule lying across, flattened front to back
	hips.add_child(_cap(0.12, 0.38, Vector3(0, 0.05, 0), suit, Vector3(1.0, 1.0, 0.78),
		Vector3(0, 0, PI * 0.5)))

	torso = _joint(hips, Vector3(0, 0.12, 0), "Torso")
	# chest and belly as one rounded trunk, broader than it is deep
	# Its top at the shoulder line, not a hand above it: the trunk came up to
	# the chin, and in first person it was the first thing under the eye --
	# ten centimetres off, filling the view whenever he looked down.
	torso.add_child(_cap(0.19, 0.50, Vector3(0, 0.23, 0), suit, Vector3(1.05, 1.0, 0.66)))
	# plate carrier over it, and the strap down the back
	torso.add_child(_cap(0.20, 0.30, Vector3(0, 0.27, 0), HARNESS, Vector3(1.06, 1.0, 0.74)))
	torso.add_child(_bit(Vector3(0.12, 0.30, 0.05), Vector3(0, 0.30, 0.135), HARNESS))
	# the neck, so the head is not sitting straight on the shoulders
	var neck := _cap(0.055, 0.14, Vector3(0, 0.55, 0), SKIN)
	torso.add_child(neck)

	head = _joint(torso, Vector3(0, 0.56, 0), "Head")
	head.add_child(_ball(0.105, Vector3(0, 0.115, -0.005), SKIN, Vector3(0.92, 1.08, 1.0)))
	head.add_child(_ball(0.138, Vector3(0, 0.135, 0.008), helmet, Vector3(1.0, 0.95, 1.06), true))
	head.add_child(_cap(0.032, 0.21, Vector3(0, 0.12, -0.098), VISOR, Vector3(1.0, 1.0, 0.7),
		Vector3(0, 0, PI * 0.5)))
	head.add_child(_cap(0.04, 0.10, Vector3(-0.125, 0.07, -0.02), Color(0.2, 0.2, 0.2)))
	# a face under the visor, ears, a chin strap and a night sight mount
	head.add_child(_kit_mi("face"))
	_head_meshes = head.get_children()
	# the neck goes with the head: in first person the eye is just above it
	_head_meshes.append(neck)
	# what he carries: magazines, grenades and a radio on the plate carrier,
	# a belt with its pouches round the hips
	torso.add_child(_kit_mi("chest"))
	hips.add_child(_kit_mi("belt"))

	for s in [-1.0, 1.0]:
		var sh := _joint(torso, Vector3(s * 0.25, 0.44, 0), "Shoulder")
		sh.add_child(_ball(0.072, Vector3(0, -0.01, 0), suit))
		sh.add_child(_cap(0.058, 0.33, Vector3(0, -0.15, 0), suit))
		if patch.a > 0.0:
			# its own material: the shared ones must not be lit up
			var pm := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.03, 0.10, 0.09)
			pm.mesh = pbm
			var lit := MeshKit.mat(patch, 0.85, 0.0)
			lit.emission_enabled = true
			lit.emission = patch
			lit.emission_energy_multiplier = 0.6
			pm.material_override = lit
			pm.position = Vector3(s * 0.055, -0.09, 0)
			sh.add_child(pm)
		var fo := _joint(sh, Vector3(0, -0.30, 0), "Elbow")
		fo.add_child(_ball(0.055, Vector3.ZERO, suit))
		fo.add_child(_cap(0.050, 0.29, Vector3(0, -0.13, 0), suit))
		var hand := _build_hand(fo, s)
		if s < 0:
			arm_l = sh
			fore_l = fo
			_hand_l = hand
		else:
			arm_r = sh
			fore_r = fo
			_hand_r = hand

	for s in [-1.0, 1.0]:
		var hp := _joint(hips, Vector3(s * 0.11, -0.04, 0), "Hip")
		hp.add_child(_cap(0.082, 0.48, Vector3(0, -0.21, 0), suit))
		var kn := _joint(hp, Vector3(0, -0.44, 0), "Knee")
		kn.add_child(_ball(0.07, Vector3.ZERO, suit))
		kn.add_child(_cap(0.066, 0.44, Vector3(0, -0.20, 0), suit))
		# The boot hangs off an ankle of its own. Fixed to the shin it could
		# only ever point where the shin pointed, so a planted foot stood on
		# its toe whenever the knee was bent.
		var an := _joint(kn, Vector3(0, -0.44, 0), "Ankle")
		an.add_child(_bit(Vector3(0.12, 0.035, 0.27), Vector3(0, -0.028, -0.06), BOOT))
		an.add_child(_cap(0.058, 0.25, Vector3(0, 0.012, -0.065), BOOT,
			Vector3(1.0, 1.0, 0.72), Vector3(PI * 0.5, 0, 0)))
		an.add_child(_cap(0.062, 0.12, Vector3(0, 0.05, 0.0), BOOT))
		if s < 0:
			leg_l = hp
			shin_l = kn
			foot_l = an
		else:
			leg_r = hp
			shin_r = kn
			foot_r = an

# ------------------------------------------------------------------ hands
# A hand is a wrist, a palm, four fingers of three joints and a thumb of two.
# Holding something, the wrist is turned to it and each finger is curled round
# it until it touches (see `_grip_fingers`); far from the camera the fingers
# are put away and a mitt is shown instead, which is one part to draw instead
# of fifteen.
const FINGER_LEN := [0.040, 0.028, 0.022]
const FINGER_AT := [-0.030, -0.010, 0.010, 0.030]
const FINGER_R := 0.0095
var _hand_l: Dictionary = {}
## Under a canopy: where each hand has hold of a riser, left then right, in
## world space. Empty otherwise. The owner hangs the rigging off these.
var risers: Array = []
var _hand_r: Dictionary = {}
## Live fingers only near the camera.
const FINGER_NEAR := 30.0

func _build_hand(fo: Node3D, side: float) -> Dictionary:
	var wrist := _joint(fo, Vector3(0, -0.275, 0), "Wrist")
	var palm := _joint(wrist, Vector3(0, -0.05, 0), "Palm")
	palm.add_child(_cap(0.022, 0.095, Vector3(0, -0.005, 0), GLOVE, Vector3(1.9, 1.0, 0.85)))
	var fingers: Array = []
	for fx in FINGER_AT:
		var chain: Array = []
		var parent: Node3D = palm
		var at := Vector3(fx, -0.045, 0.0)
		for k in FINGER_LEN.size():
			var j := _joint(parent, at, "Finger")
			var ln: float = FINGER_LEN[k] * (0.85 if absf(fx) > 0.02 else 1.0)
			j.add_child(_cap(FINGER_R * (1.0 - 0.1 * k), ln + FINGER_R, Vector3(0, -ln * 0.5, 0), GLOVE))
			chain.append(j)
			parent = j
			at = Vector3(0, -ln, 0)
		fingers.append(chain)
	# the thumb comes off the side of the palm toward the body's midline
	var tside: float = -side
	var t1 := _joint(palm, Vector3(tside * 0.040, -0.005, -0.012), "Thumb")
	t1.rotation = Vector3(0.0, 0.0, tside * 0.75)
	t1.add_child(_cap(0.011, 0.045, Vector3(0, -0.018, 0), GLOVE))
	var t2 := _joint(t1, Vector3(0, -0.036, 0), "Thumb")
	t2.add_child(_cap(0.010, 0.036, Vector3(0, -0.014, 0), GLOVE))
	var mitt := _cap(0.03, 0.12, Vector3(0, -0.075, 0.0), GLOVE, Vector3(1.5, 1.0, 1.0))
	mitt.visible = false
	wrist.add_child(mitt)
	return {"wrist": wrist, "palm": palm, "fingers": fingers, "thumb": [t1, t2],
		"mitt": mitt, "side": side, "live": true}

func _show_fingers(h: Dictionary, live: bool) -> void:
	if bool(h["live"]) == live:
		return
	h["live"] = live
	(h["palm"] as Node3D).visible = live
	(h["mitt"] as Node3D).visible = not live

## Turn the wrist to what the hand is holding and curl each finger round it.
## `g` is the grip point, `axis` the line of the grip through it and `r` its
## radius, all in world space; `palm_to` is roughly which way the palm faces.
## The fingers are solved in the plane across the grip: a chain starting
## beside it, laid along it and bent toward it a step at a time until the next
## step would go into it -- which is the touch.
func _grip_fingers(h: Dictionary, g: Vector3, axis: Vector3, r: float, palm_to: Vector3,
		trigger: bool) -> void:
	var wrist: Node3D = h["wrist"]
	var fo: Node3D = wrist.get_parent()
	var a: Vector3 = axis.normalized()
	var fwd: Vector3 = -fo.global_transform.basis.y.normalized()
	var d0: Vector3 = fwd - a * fwd.dot(a)
	if d0.length() < 1e-3:
		return
	d0 = d0.normalized()
	var n: Vector3 = a.cross(d0)
	if n.dot(palm_to) < 0.0:
		n = -n
	# hand frame: fingers down -Y, palm toward +Z, curl about X
	var yv: Vector3 = -d0
	var xv: Vector3 = yv.cross(n).normalized()
	var bw := Basis(xv, yv, n)
	wrist.transform.basis = fo.global_transform.basis.orthonormalized().inverse() * bw
	var rho: float = r + FINGER_R
	# the knuckles beside the grip, on the palm's side of it
	var root: Vector3 = g - n * rho
	var palm_at: Vector3 = root - d0 * 0.045
	(h["palm"] as Node3D).position = wrist.global_transform.affine_inverse() * palm_at
	(h["palm"] as Node3D).basis = Basis()
	var fingers: Array = h["fingers"]
	for fi in fingers.size():
		var chain: Array = fingers[fi]
		var th: float
		if trigger and fi == 0 and float(h["side"]) > 0.0:
			# the index finger along the trigger, not round the grip
			th = 0.30
		elif fi == 0 and trigger:
			th = _curl(rho, 0.85)
		else:
			th = _curl(rho, 1.0 - 0.08 * fi)
		for k in chain.size():
			(chain[k] as Node3D).rotation = Vector3(-th * (0.8 if k == 0 else 1.0), 0.0, 0.0)
	var thumb: Array = h["thumb"]
	(thumb[1] as Node3D).rotation = Vector3(-0.6, 0.0, 0.0)

## How far each joint of a finger bends to close round a grip `rho` from the
## knuckle line to its axis: stepped in until the chain would cut into it.
## In the plane across the grip, the finger starts at the origin heading +x and
## the grip's centre is at (0, rho).
func _curl(rho: float, scale_len: float) -> float:
	var best := 0.0
	var th := 0.0
	while th < 1.75:
		th += 0.06
		var p := Vector2.ZERO
		var heading := 0.0
		var inside := false
		for k in FINGER_LEN.size():
			heading += th * (0.8 if k == 0 else 1.0)
			p += Vector2(cos(heading), sin(heading)) * float(FINGER_LEN[k]) * scale_len
			if p.distance_to(Vector2(0.0, rho)) < rho - 0.003:
				inside = true
				break
		if inside:
			break
		best = th
	return best

## Fingers loosely curled: nothing in the hand.
func _relax_hand(h: Dictionary) -> void:
	(h["wrist"] as Node3D).transform.basis = Basis()
	(h["palm"] as Node3D).position = Vector3(0, -0.05, 0)
	for chain in h["fingers"]:
		for k in (chain as Array).size():
			((chain as Array)[k] as Node3D).rotation = Vector3(-0.35, 0.0, 0.0)

## Close to the camera the fingers are worked; further off they are a mitt.
func _hands_near() -> bool:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return true
	return cam.global_position.distance_squared_to(global_position) < FINGER_NEAR * FINGER_NEAR

## Lowest foot in body space. Procedural poses swing the legs, so without this
## the figure hovers whenever neither leg is vertical.
func lowest_foot() -> float:
	# start high, not at zero: if both feet are above the hips the body has to
	# come *down* to meet the ground, and clamping at zero left it hovering
	var lo := 9.0
	for kn in [shin_l, shin_r]:
		if not is_instance_valid(kn):
			continue
		var foot: Vector3 = kn.global_transform * Vector3(0, -0.44, -0.06)
		var local: Vector3 = global_transform.affine_inverse() * foot
		lo = minf(lo, local.y - 0.045)
	return 0.0 if lo > 8.0 else lo

## Hide just the head (and neck) so the same body and animation can be used in
## first person. The chest, arms and legs stay: the eye is in the head, clear of
## them, so looking down shows your own body and the weapon sits on it.
func set_head_visible(v: bool) -> void:
	for m in _head_meshes:
		if is_instance_valid(m):
			m.visible = v

# --------------------------------------------------------------------------
func pose_idle() -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, 0, 0, 0)
	_rot(head, 0, 0, 0)
	_rot(arm_l, 0.10, 0, 0.10)
	_rot(arm_r, 0.10, 0, -0.10)
	_rot(fore_l, 0.30, 0, 0)
	_rot(fore_r, 0.30, 0, 0)
	_rot(leg_l, 0, 0, 0)
	_rot(leg_r, 0, 0, 0)
	_rot(shin_l, 0, 0, 0)
	_rot(shin_r, 0, 0, 0)

## Under way on his feet: the still part of it. The stride -- legs, pelvis,
## shoulders, arms -- is laid over this by `_procedural_legs`.
func _pose_move_base(jog: float) -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, -0.03 - 0.06 * jog, 0, 0)
	_rot(head, 0.02 + 0.05 * jog, 0, 0)
	_rot(arm_l, 0.06, 0, 0.12)
	_rot(arm_r, 0.06, 0, -0.12)
	_rot(fore_l, 0.30 + 0.25 * jog, 0, 0)
	_rot(fore_r, 0.30 + 0.25 * jog, 0, 0)
	_rot(leg_l, 0, 0, 0.02)
	_rot(leg_r, 0, 0, -0.02)
	_rot(shin_l, -0.1, 0, 0)
	_rot(shin_r, -0.1, 0, 0)

func pose_walk(t: float) -> void:
	_gait(t, 5.4, 0.52, 1.25, 0.40, 0.05)

## Shared gait. The knee is the thing that was missing: the old cycle only bent
## it behind the body, so the forward leg swung through dead straight and the
## foot skated along the ground looking for somewhere to land. A knee that
## flexes as the leg comes through, and an ankle that rolls with it, is most of
## what separates walking from sliding.
func _gait(t: float, freq: float, hip_amp: float, knee_amp: float,
		arm_amp: float, lean: float) -> void:
	var ph := t * freq
	var a := sin(ph)
	var b := sin(ph + PI)
	# knee flexes through the swing: rectified, phase led so the peak lands just
	# after the foot leaves the ground rather than at full stride
	var ka: float = knee_amp * pow(clampf(sin(ph + 2.0), 0.0, 1.0), 1.25)
	var kb: float = knee_amp * pow(clampf(sin(ph + 2.0 + PI), 0.0, 1.0), 1.25)
	# Forward is a NEGATIVE turn about x here: the figure faces -z, so a
	# positive one tips the head back over the heels. These were positive,
	# and he ran leaning backwards like a man being pulled along by a dog.
	_rot(hips, -lean * 0.6, 0, sin(ph * 2.0) * 0.03)
	_rot(torso, -lean, -a * 0.10, 0)         # shoulders counter-rotate the hips
	_rot(head, lean * 0.7, a * 0.05, 0)
	_rot(leg_l, a * hip_amp, 0, 0.02)
	_rot(leg_r, b * hip_amp, 0, -0.02)
	_rot(shin_l, -ka - 0.06, 0, 0)
	_rot(shin_r, -kb - 0.06, 0, 0)
	# arms oppose the legs, and the elbow closes as the arm comes forward
	_rot(arm_l, b * arm_amp + 0.10, 0, 0.12)
	_rot(arm_r, a * arm_amp + 0.10, 0, -0.12)
	_rot(fore_l, 0.42 + clampf(b, 0.0, 1.0) * 0.45, 0, 0)
	_rot(fore_r, 0.42 + clampf(a, 0.0, 1.0) * 0.45, 0, 0)

func pose_climb(t: float) -> void:
	var a := sin(t * 3.4)
	var b := -a
	_rot(hips, 0.12, 0, 0)
	_rot(torso, 0.10, 0, 0)
	_rot(head, -0.25, 0, 0)
	_rot(arm_l, 2.35 + a * 0.35, 0, 0.20)
	_rot(arm_r, 2.35 + b * 0.35, 0, -0.20)
	_rot(fore_l, 0.55, 0, 0)
	_rot(fore_r, 0.55, 0, 0)
	_rot(leg_l, 0.75 + b * 0.55, 0, 0)
	_rot(leg_r, 0.75 + a * 0.55, 0, 0)
	_rot(shin_l, -1.15 - maxf(b, 0.0) * 0.5, 0, 0)
	_rot(shin_r, -1.15 - maxf(a, 0.0) * 0.5, 0, 0)

## Run cycle: longer stride, forward lean, arms driving.
func pose_run(t: float) -> void:
	_gait(t, 8.6, 0.92, 1.95, 0.78, 0.17)

## Crouched: hips down, knees folded, weapon tucked in.
func pose_crouch(t: float, moving: bool) -> void:
	var a := sin(t * 4.4) * (1.0 if moving else 0.0)
	_rot(hips, 0.10, 0, 0)
	_rot(torso, -0.30, 0, 0)
	_rot(head, 0.22, 0, 0)
	_rot(leg_l, 1.05 + a * 0.35, 0, 0.10)
	_rot(leg_r, 1.05 - a * 0.35, 0, -0.10)
	_rot(shin_l, -1.55, 0, 0)
	_rot(shin_r, -1.55, 0, 0)
	_rot(arm_l, 1.10, 0, 0.28)
	_rot(arm_r, 1.10, 0, -0.28)
	_rot(fore_l, 0.75, 0, 0)
	_rot(fore_r, 0.75, 0, 0)

## In the air: legs trailing, arms out for balance.
func pose_air(up: bool) -> void:
	_rot(hips, 0.05, 0, 0)
	_rot(torso, 0.08, 0, 0)
	_rot(head, -0.10, 0, 0)
	_rot(arm_l, 1.25 if up else 0.65, 0, 0.45)
	_rot(arm_r, 1.25 if up else 0.65, 0, -0.45)
	_rot(fore_l, 0.60, 0, 0)
	_rot(fore_r, 0.60, 0, 0)
	_rot(leg_l, 0.55 if up else -0.25, 0, 0.05)
	_rot(leg_r, -0.35 if up else 0.35, 0, -0.05)
	_rot(shin_l, -0.95 if up else -0.35, 0, 0)
	_rot(shin_r, -0.55, 0, 0)

## Weapon up, both hands on it, torso squared to the aim direction.
const TORSO_BACK := 0.10         # back of the chest in torso space
const UPPER_ARM := 0.30          # shoulder to elbow
const FOREARM := 0.30            # elbow to hand
## Grips in weapon space: trigger hand and support hand.
const GRIP_R := Vector3(0.0, -0.07, 0.05)
const GRIP_L := Vector3(0.0, -0.05, -0.21)

func pose_aim(pitch_rad: float) -> void:
	# The weapon leads and the arms follow it, rather than the arms being posed
	# at fixed angles and the weapon hung wherever they happen to end up. Both
	# hands are solved onto the grips with two bone IK, so the elbows change
	# with the aim angle the way they have to.
	_rot(torso, clampf(-pitch_rad * 0.16, -0.20, 0.20), 0, 0)
	_rot(head, clampf(-pitch_rad * 0.34, -0.45, 0.45), 0, 0)
	aim_weapon(pitch_rad)
	if not is_instance_valid(weapon_mount) or not is_instance_valid(torso):
		return
	var to_torso := torso.global_transform.affine_inverse()
	_reach(arm_r, fore_r, to_torso * (weapon_mount.global_transform * GRIP_R), -1.0)
	_reach(arm_l, fore_l, to_torso * (weapon_mount.global_transform * GRIP_L), 1.0)

## Two bone IK. `target` is in the shoulder's parent space; `side` is -1 for the
## right arm and +1 for the left, and decides which way the elbow breaks. The
## limbs are modelled down the local -Y axis, so the solve builds a basis with
## -Y along the bone rather than the usual -Z.
func _reach(sh: Node3D, el: Node3D, target: Vector3, side: float) -> void:
	if not is_instance_valid(sh) or not is_instance_valid(el):
		return
	var v: Vector3 = target - sh.position
	var d: float = clampf(v.length(), 0.06, UPPER_ARM + FOREARM - 0.015)
	if v.length() < 1e-5:
		return
	var dir: Vector3 = v.normalized()
	# interior angle at the elbow, and how far the upper arm sits off the
	# straight line from shoulder to hand
	var ce: float = clampf((UPPER_ARM * UPPER_ARM + FOREARM * FOREARM - d * d)
		/ (2.0 * UPPER_ARM * FOREARM), -1.0, 1.0)
	var cs: float = clampf((UPPER_ARM * UPPER_ARM + d * d - FOREARM * FOREARM)
		/ (2.0 * UPPER_ARM * d), -1.0, 1.0)
	# a basis whose -Y runs to the target; the elbow breaks outward and back
	var ydir: Vector3 = -dir
	var hint := Vector3(side * 0.35, 0.0, 1.0).normalized()
	var xdir: Vector3 = ydir.cross(hint)
	if xdir.length() < 1e-4:
		xdir = Vector3(1, 0, 0)
	xdir = xdir.normalized()
	var zdir: Vector3 = xdir.cross(ydir).normalized()
	var flat := Basis(xdir, ydir, zdir)
	# Two solutions reach the same hand position: the elbow can break either
	# way round the shoulder-to-hand line. Picking by side alone put the right
	# arm's elbow behind the back -- the hand was on the grip and the limb was
	# routed round the wrong side of the body. Take whichever puts the elbow
	# lower, which is how a rifle is actually held.
	var lift := acos(cs)
	var bend := PI - acos(ce)
	# The shoulder swing and the elbow bend are a matched pair: mirroring one
	# without the other moves the hand off the grip entirely. Evaluate both
	# complete solutions and keep the one with the lower elbow.
	var b_neg := flat.rotated(xdir, -lift)
	var b_pos := flat.rotated(xdir, lift)
	var p_neg: Vector3 = sh.position + b_neg * Vector3(0, -UPPER_ARM, 0)
	var p_pos: Vector3 = sh.position + b_pos * Vector3(0, -UPPER_ARM, 0)
	# Score them: an elbow that ends up behind the shoulder blades is wrong
	# whatever else it has going for it, and after that lower is better.
	var e_neg: float = p_neg.y + (3.0 if p_neg.z > TORSO_BACK else 0.0)
	var e_pos: float = p_pos.y + (3.0 if p_pos.z > TORSO_BACK else 0.0)
	if e_pos < e_neg:
		sh.transform.basis = b_pos
		el.rotation = Vector3(-bend, 0, 0)
	else:
		sh.transform.basis = b_neg
		el.rotation = Vector3(bend, 0, 0)

## How far each hand is from its grip, in metres. Zero means the arms are
## actually holding the weapon rather than gesturing near it.
## Elbow positions in torso space, for checking the limb is not routed round
## the back of the body.
func elbow_pos() -> Array:
	return [fore_r.position if not is_instance_valid(fore_r) else
		(torso.global_transform.affine_inverse() * fore_r.global_position),
		fore_l.position if not is_instance_valid(fore_l) else
		(torso.global_transform.affine_inverse() * fore_l.global_position)]

func grip_error() -> Vector2:
	if not is_instance_valid(weapon_mount):
		return Vector2.ZERO
	var hr: Vector3 = fore_r.global_transform * Vector3(0, -FOREARM, 0)
	var hl: Vector3 = fore_l.global_transform * Vector3(0, -FOREARM, 0)
	return Vector2(hr.distance_to(weapon_mount.global_transform * GRIP_R),
		hl.distance_to(weapon_mount.global_transform * GRIP_L))

## A carbine on a mount fixed to the body. Hanging it off the end of the arm
## chain meant the shoulder and elbow angles decided where it pointed, which is
## why it ended up aimed at the sky; the mount is driven by the aim angle
## directly and the arms are posed to meet it.
func add_weapon() -> Node3D:
	weapon_mount = Node3D.new()
	weapon_mount.name = "WeaponMount"
	# Held closer in than it was: the support hand has to be able to reach the
	# foregrip, and at 0.17 out and 0.20 forward the left arm was 65 cm from a
	# shoulder that can only manage 58.
	weapon_mount.position = Vector3(0.10, 1.36, -0.16)
	add_child(weapon_mount)
	var w := Node3D.new()
	w.name = "Carbine"
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0.06, 0.09, 0.62), Vector3(0, 0, -0.10))
	MeshKit.box(st, Vector3(0.05, 0.16, 0.16), Vector3(0, -0.11, 0.14))
	MeshKit.box(st, Vector3(0.04, 0.06, 0.30), Vector3(0, 0.08, -0.02))
	MeshKit.box(st, Vector3(0.05, 0.12, 0.10), Vector3(0, -0.10, -0.12))
	w.add_child(MeshKit.mi(MeshKit.finish(st, MeshKit.mat(Color(0.13, 0.13, 0.14), 0.7, 0.2)), "M"))
	w.position = Vector3.ZERO
	weapon_mount.add_child(w)
	return w

## Point the weapon where the eye is looking.
func aim_weapon(pitch_rad: float) -> void:
	if is_instance_valid(weapon_mount):
		weapon_mount.rotation = Vector3(pitch_rad, 0.0, 0.0)

func pose_seated() -> void:
	_rot(hips, 0, 0, 0)
	_rot(torso, -0.14, 0, 0)
	_rot(head, 0.05, 0, 0)
	_rot(arm_l, 1.05, 0, 0.20)
	_rot(arm_r, 1.05, 0, -0.20)
	_rot(fore_l, 0.55, 0, 0)
	_rot(fore_r, 0.55, 0, 0)
	_rot(leg_l, 1.52, 0, 0.05)
	_rot(leg_r, 1.52, 0, -0.05)
	_rot(shin_l, -1.25, 0, 0)
	_rot(shin_r, -1.25, 0, 0)

func _rot(n: Node3D, x: float, y: float, z: float) -> void:
	if is_instance_valid(n):
		n.rotation = Vector3(x, y, z)

## Where a round from `from` to `to` meets the figure as it is drawn now, and
## what part: Vector2(how hard that part takes it, how far along the line), or
## nought for a miss. Head 2.4, chest and hips 1, arms and legs 0.75.
##
## The man was an upright column with a ball on it, whatever he was doing: a
## rifle arm held out in front of him, a knee down in a crouch, a lean out
## round a corner. Rounds through any of that went through him without a mark,
## and rounds into the air beside the drawn arm hit him.
func bullet_hit(from: Vector3, to: Vector3) -> Vector2:
	if not is_instance_valid(hips) or not is_inside_tree():
		return Vector2.ZERO
	var span: float = from.distance_to(to)
	if span < 1e-4:
		return Vector2.ZERO
	var sc: float = global_basis.get_scale().y
	var best := Vector2.ZERO
	best.y = INF
	# [a, b, radius, how hard it takes it]
	var parts: Array = [
		[head.to_global(Vector3(0, 0.06, 0)), head.to_global(Vector3(0, 0.2, 0)), 0.13, 2.4],
		[torso.to_global(Vector3(0, 0.08, 0)), torso.to_global(Vector3(0, 0.42, 0)), 0.19, 1.0],
		[hips.to_global(Vector3(0, -0.02, 0)), hips.to_global(Vector3(0, 0.12, 0)), 0.15, 1.0],
	]
	for pr in [[arm_l, fore_l], [arm_r, fore_r]]:
		var sh: Node3D = pr[0]
		var el: Node3D = pr[1]
		parts.append([sh.global_position, el.global_position, 0.065, 0.75])
		parts.append([el.global_position, el.to_global(Vector3(0, -ARM_2, 0)), 0.06, 0.75])
	for pr in [[leg_l, shin_l, foot_l], [leg_r, shin_r, foot_r]]:
		parts.append([(pr[0] as Node3D).global_position, (pr[1] as Node3D).global_position, 0.09, 0.75])
		parts.append([(pr[1] as Node3D).global_position, (pr[2] as Node3D).global_position, 0.075, 0.75])
	for p in parts:
		var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			from, to, p[0], p[1])
		if pts.size() == 2 and pts[0].distance_to(pts[1]) < float(p[2]) * sc:
			var t: float = from.distance_to(pts[0]) / span
			# the nearer part along the line takes it, the head before the
			# hand in front of it only when it is nearer
			if t < best.y - 0.002 or (absf(t - best.y) <= 0.002 and float(p[3]) > best.x):
				best = Vector2(float(p[3]), t)
	return best if best.x > 0.0 else Vector2.ZERO

## Hand the current pose over to a physics ragdoll and remove this figure.
func make_ragdoll(velocity: Vector3) -> Node3D:
	var rd := Ragdoll.new()
	rd.spawn_from(global_transform, velocity)
	var parent := get_parent()
	if parent:
		parent.add_child(rd)
	queue_free()
	return rd

# ============================================================================
# The armed rig.
#
# The poses above are fixed angles: a walk is a walk whatever the ground is
# doing, and the weapon was a box bolted to the chest that the arms were posed
# to meet. Seen from outside that is a man holding a rifle. Seen from inside his
# head it is a rifle that stays where the chest is while the view goes
# somewhere else -- look up and it drops out of the bottom of the screen, bring
# the sights up and nothing comes up.
#
# So the order is turned round. The eye leads: the weapon is placed where the
# eye needs it (on the sight line when aiming, down and across the body when
# running), the hands are solved onto it, and the feet are solved onto whatever
# is actually under them. The owner says what the man is doing by setting the
# `in_` values and calls `animate` once a frame; nothing else here needs to
# know whether he is a player or an AI.
# ============================================================================

const ARM_1 := 0.30              # shoulder to elbow
const ARM_2 := 0.33              # elbow to the middle of the fist
const LEG_1 := 0.44
const LEG_2 := 0.44
const HIP_Y := 0.92
const SOLE := 0.045
## Where the eye is, in the head joint's space.
const EYE_AT := Vector3(0.0, 0.15, -0.08)

var gun: Dictionary = {}
var gun_node: Node3D = null
var muzzle: Node3D = null
var _mag: Node3D = null

## Planar velocity in the body's own frame: x to his right, y forward.
var in_move := Vector2.ZERO
var in_crouch := false
## Crouched and resting the weapon on something: metres the kneeling body has
## come up (or down) to lay it on top. See `Walker._rest_up`.
var in_rest := 0.0
## Ducking under something low over his head -- a cockpit's overhead panel,
## the curve of a fuselage -- 0 upright to 1 well bent, without going down
## into a crouch: shoulders forward, head down, knees a little soft.
var in_stoop := 0.0
var _stoop_s := 0.0
## A pump being worked after a shot, 0 to 1 (-1 not), and whether this
## reload is from empty -- which ends with the charging handle pulled.
var in_pump := -1.0
var in_reload_empty := false
## The weapon is laid on something (a wall top, or the ground, lying down):
## a bipod comes down onto it.
var in_mount := false
## Flat on his front.
var in_prone := false
## How far down he actually is, 0 up to 1 flat. `in_prone` is what he has
## decided; this is where the body has got to. Every part of lying down --
## the pose, where the hips are, the eye, the weapon -- was switched on
## `in_prone` itself, so a man went from his feet to his belly, and back up
## again, inside a frame or two. Getting down takes about half a second and
## getting up a little longer, by way of a knee both times.
var _prone_s := 0.0
const PRONE_DOWN := 0.55
const PRONE_UP := 0.70

func prone_amount() -> float:
	return _prone_s * _prone_s * (3.0 - 2.0 * _prone_s)
## 0 on the ground, +1 going up, -1 coming down.
var in_air := 0
var in_pitch := 0.0
## 1 with the weapon up and ready, 0 carried low: sprinting, or nothing to do.
var in_ready := 1.0
var in_ads := 0.0
## 1 with the muzzle lifted clear of a wall in front of him.
var in_block := 0.0
## -1 leaning left round a corner, +1 right.
var in_lean := 0.0
## How far through a reload, 0 to 1, or negative when not reloading.
var in_reload := -1.0
## How fast the view is turning (yaw, pitch), for the weapon to lag behind.
var in_turn := Vector2.ZERO
## The sights' wander (`Walker.sway`): yaw, pitch. The view wanders by it, and
## on the sights the weapon goes with the view.
var in_sway := Vector2.ZERO
var in_foot_ik := true

## Something the whole body is doing, start to finish: "vault" over a low
## wall, "climb" onto a high one, "grab" a weapon off the ground, "slide" out
## of a sprint. `in_action_t` runs 0 to 1 through it and `in_point` is the
## place in the world the hands are going to -- the top of the wall, the rifle.
var in_action := ""
var in_action_t := 0.0
var in_point := Vector3.ZERO

## Counts footfalls. The owner watches it change and makes the noise.
var steps := 0

var _phase := 0.0
var _gait_ph := 0.0
var _ready_s := 1.0
var _kick := 0.0
var _draw := 0.0
var _hips_yaw := 0.0
var _pelvis := 0.0
var _g_l := 0.0
var _g_r := 0.0
var _sway := Vector2.ZERO
var _breath := 0.0
var _blend: Dictionary = {}
var _step_sign := 1.0
var _eye_s := Vector3(0.0, 1.73, EYE_FWD)
var _climb_ph := 0.0
var _pull := Vector3.ZERO
## How much of the view's pitch the chest takes. Looking down he bends at the
## waist as well as the neck: with the chest held up, a rifle pointed at his
## feet pivoted about the eye and its butt swung up over his shoulder and out
## through his back.
## Looking up, likewise: he leans back into it and the shoulders come up with
## the sights. Held at a third of the view, the shoulders stayed below a rifle
## pointed at the sky, the arms could not reach it, and it was pulled down to
## them -- off the line of sight and back into the lens.
func _chest_follow(look: float) -> float:
	if look >= 0.0:
		return lerpf(0.30, 0.62, clampf(look / 1.0, 0.0, 1.0))
	return lerpf(0.30, 0.60, clampf(-look / 1.2, 0.0, 1.0))

## Leaning back to look up pivots the chest at the waist, and that swung the
## shoulders a fifth of a metre back behind an eye that stays where it is:
## the weapon, pulled in to arms that short, came back into the lens. The
## hips go forward under him by this much instead -- an arched back, the feet
## where they were -- and the shoulders come with them, under the eye and a
## little ahead of where they stand, as they are on a man aiming high. Only
## looking up: looking down the bend at the waist is what keeps the butt out
## of his back.
const SHOULDER_UP := 0.44
const ARCH_FWD := 0.15
func _shoulders_back(look: float) -> float:
	if look <= 0.0:
		return 0.0
	return SHOULDER_UP * sin(look * _chest_follow(look)) + ARCH_FWD * clampf(look, 0.0, 1.4)

## The chest the weapon is kept clear of, smoothed: see `_place_weapon`.
var _chest_s := Transform3D()
## How far the support hand has come back along the fore-end to reach it.
var _grip_slide := 0.0
## A bipod, and how far down it is: 0 folded, 1 standing on its feet.
var _bipod_n: Node3D = null
var _bipod := 0.0
## The support hand goes to the legs and flips them down (or up) in the
## first part of this; they swing in the rest.
const BIPOD_TIME := 0.7
const BIPOD_REACH := 0.4

## Swing the legs to where `_bipod` has them.
func _swing_bipod(delta: float) -> void:
	if not is_instance_valid(_bipod_n):
		return
	_bipod = move_toward(_bipod, 1.0 if (in_mount and in_reload < 0.0) else 0.0, delta / BIPOD_TIME)
	var e: float = smoothstep(BIPOD_REACH, 1.0, _bipod)
	# Down as far as the thing it is laid on, not through it: a wall top or
	# the ground under a man lying behind it stops the feet.
	var drop_ang: float = PI * 0.5
	if e > 0.0:
		var h: Vector3 = _bipod_n.global_transform * (_bipod_n.get_child(0) as Node3D).position
		var surf: float = maxf(global_position.y + _floor_under(h), Obstacles.top_at(h.x, h.z))
		var ln: float = float((_bipod_n.get_child(0) as Node3D).get_meta("len"))
		var drop: float = h.y - surf
		if drop < ln:
			drop_ang = clampf(asin(clampf(drop / ln, 0.0, 1.0)), 0.25, PI * 0.5)
	for leg in _bipod_n.get_children():
		var l := leg as Node3D
		# folded forward along the barrel, then down onto it and splayed
		l.rotation = Vector3(-drop_ang * e, 0.0, -float(l.get_meta("side")) * 0.32 * e)

## How much of the support hand is on the bipod rather than the fore-end:
## all of it while the legs are being flipped, none once they are.
func _bipod_hand() -> float:
	if not is_instance_valid(_bipod_n) or _bipod <= 0.0 or _bipod >= 1.0:
		return 0.0
	# out to the legs, flip, and back to the fore-end
	return clampf(sin(PI * _bipod) * 1.6, 0.0, 1.0)

## Where the hand takes hold of the legs, in world space.
func _bipod_grip() -> Vector3:
	var leg := _bipod_n.get_child(0) as Node3D
	return leg.global_transform * Vector3(0.012, 0.0, -float(leg.get_meta("len")) * 0.45)

## How far the support shoulder has come forward onto a long gun, 0 to 1.
var _protract := 0.0
const SHOULDER_L := Vector3(-0.25, 0.44, 0.0)
const PROTRACT := Vector3(0.05, -0.015, -0.13)
const GRIP_SLIDE_MAX := 0.20
## Where the butt of a stocked weapon sits, along the line of sight from the
## eye (negative is ahead of it): at the hip, and shouldered.
const BUTT_HIP := -0.01
const BUTT_ADS := 0.01
## How far forward of the middle of him the eye is, standing. It was 7 cm:
## the head sat square over a chest that is 25 cm through, so in first person
## the eye was over the middle of the plate carrier, the chest filled the
## bottom of the view and the shoulders came up round the camera. A man
## looking down his sights has his head forward of his chest.
const EYE_FWD := -0.19
## How far back the eye goes, looking straight up: see `_eye_target`.
const EYE_TIP_BACK := 0.09
## ...and further at a run, where the whole of him leans into it.
const EYE_RUN := 0.12
var _sh_r := Vector3.INF
var _sh_l := Vector3.INF

## Put a weapon in his hands, replacing whatever was there.
func equip(g: Dictionary, quiet := false) -> void:
	if not is_instance_valid(weapon_mount):
		weapon_mount = Node3D.new()
		weapon_mount.name = "WeaponMount"
		add_child(weapon_mount)
	if is_instance_valid(gun_node):
		gun_node.queue_free()
	# its own copy: the table's entries are shared, and some are read-only
	gun = Firearm.seat_hand(g.duplicate())
	g = gun
	gun_node = Firearm.build(g, quiet)
	weapon_mount.add_child(gun_node)
	muzzle = gun_node.get_node("Muzzle") as Node3D
	_mag = gun_node.get_node("Mag") as Node3D
	_mag_box = AABB()
	for c in _mag.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			_mag_box = (c as MeshInstance3D).get_aabb()
	_bipod_n = gun_node.get_node_or_null("Bipod") as Node3D
	_pump_n = gun_node.get_node_or_null("Pump") as Node3D
	_bipod = 0.0
	_draw = 1.0
	_rear_high = _rear_at_eye(gun_node, float(g.get("sight", 0.08)))

## How far back, in the weapon's own frame, the rearmost part of it reaches
## that is up at the height of the sight line and close to it side to side --
## what would be in the eye if the weapon came back far enough. A rifle's stock
## runs back under the cheek, well below the line, and does not count; an SMG's
## receiver is up level with its sight, and when the butt went into the
## shoulder that receiver went past the eye: the camera was inside it, its sides
## faced away and were not drawn, and what was left was a sight on a mount with
## nothing under it.
static func _rear_at_eye(root: Node3D, sight: float) -> float:
	var rear := -INF
	var stack: Array = [[root, Transform3D()]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		for c in n.get_children():
			if not (c is Node3D):
				continue
			var cx: Transform3D = xf * (c as Node3D).transform
			stack.append([c, cx])
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var m: Mesh = (c as MeshInstance3D).mesh
				for si in m.get_surface_count():
					var vs: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
					for v in vs:
						var q: Vector3 = cx * v
						if q.y > sight - 0.045 and absf(q.x) < 0.05:
							rear = maxf(rear, q.z)
	return rear

## See `_rear_at_eye`; -INF for a weapon with nothing up there.
var _rear_high := -INF
## How far in front of the eye the nearest of that has to stay.
const EYE_RELIEF := 0.05

func has_gun() -> bool:
	return is_instance_valid(gun_node)

# ------------------------------------------------------------------ knife
var _knife: MeshInstance3D = null

## The knife in the support hand, out only while it is being used.
func _show_knife(yes: bool) -> void:
	if not yes:
		if _knife != null and is_instance_valid(_knife):
			_knife.visible = false
		return
	if _knife == null or not is_instance_valid(_knife):
		var st := MeshKit.begin()
		# grip in the fist, guard, and the blade on past the fingers
		MeshKit.box(st, Vector3(0.024, 0.11, 0.030), Vector3(0, -0.02, 0))
		MeshKit.box(st, Vector3(0.05, 0.012, 0.034), Vector3(0, -0.08, 0))
		var blade := MeshKit.begin()
		MeshKit.prism(blade, PackedVector2Array([Vector2(-0.014, -0.086), Vector2(0.016, -0.086),
			Vector2(0.012, -0.22), Vector2(-0.002, -0.27), Vector2(-0.014, -0.23)]),
			Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), PackedFloat32Array([0.003, 0.003, 0.002, 0.001, 0.002]))
		var m := MeshKit.finish(st, MeshKit.mat(Color(0.10, 0.10, 0.10), 0.7, 0.1))
		blade.commit(m)
		m.surface_set_material(1, MeshKit.mat(Color(0.55, 0.56, 0.58), 0.25, 0.9))
		_knife = MeshInstance3D.new()
		_knife.mesh = m
		_knife.name = "Knife"
		var palm: Node3D = (_hand_l.get("palm") as Node3D) if not _hand_l.is_empty() else null
		if palm != null and is_instance_valid(palm):
			palm.add_child(_knife)
			_knife.position = Vector3(0, -0.03, 0.0)
		else:
			fore_l.add_child(_knife)
			_knife.position = Vector3(0, -0.33, 0.0)
	_knife.visible = true

# ------------------------------------------------------------------ hit
## How a hit moves him: the chest (pitch, twist, roll), the head and the hips,
## each a spring knocked by the hit and settling back where the pose has it.
## Nothing else in the rig knows about it -- the pose is worked out as ever and
## this is put on top -- so a man takes a round mid-stride, on the sights or
## reloading, and goes on with what he was doing.
var _fl := Vector3.ZERO
var _fl_v := Vector3.ZERO
var _flh := Vector3.ZERO
var _flh_v := Vector3.ZERO
var _flp := Vector3.ZERO
var _flp_v := Vector3.ZERO
const FL_K := 150.0              # the chest's spring: back in about a third of a second
const FL_C := 12.0
const FLH_K := 230.0             # the neck's, quicker
const FLH_C := 15.0
const FLP_K := 110.0             # the hips', a stagger
const FLP_C := 12.0

## Knocked: `push` the way it shoved him, in the world; `at_h` how high on
## him it landed, metres over his feet; `force` from a graze (0.2) to a
## heavy round in the chest or a blast close by (1 and over).
func flinch(push: Vector3, at_h: float, force: float) -> void:
	var l: Vector3 = global_transform.basis.orthonormalized().inverse() * push
	l.y = 0.0
	l = l.normalized() if l.length() > 0.01 else Vector3(0, 0, 1)
	force = clampf(force, 0.0, 1.6)
	var low: bool = at_h < 0.9
	var on_head: bool = at_h > 1.5
	var chest: float = 0.45 if low else 1.0
	# the top of him goes the way he was pushed, and one shoulder first
	_fl_v += Vector3(l.z * 7.5 * chest, randf_range(-3.5, 3.5) * chest, -l.x * 6.0 * chest) * force
	# the head snaps with a round to it, and lags a little behind the chest
	# when the chest goes
	if on_head:
		_flh_v += Vector3(l.z * 16.0, randf_range(-7.0, 7.0), -l.x * 12.0) * force
	else:
		_flh_v += Vector3(-l.z * 2.5, randf_range(-2.0, 2.0), l.x * 2.5) * force
	# a leg knocked out from under him drops the hips; the rest shove them
	_flp_v += (Vector3(l.x, 0.0, l.z) * (1.1 if low else 0.55) + Vector3(0, -1.3 if low else -0.35, 0)) * force
	_kick = minf(_kick + 0.5 * force, 1.6)

## One step of the springs; false once they have all settled.
func _flinch_step(delta: float) -> bool:
	if _fl == Vector3.ZERO and _fl_v == Vector3.ZERO and _flh == Vector3.ZERO \
			and _flh_v == Vector3.ZERO and _flp == Vector3.ZERO and _flp_v == Vector3.ZERO:
		return false
	var n: int = maxi(1, ceili(delta / 0.016))
	var h: float = delta / float(n)
	for i in n:
		_fl_v += (-FL_K * _fl - FL_C * _fl_v) * h
		_fl += _fl_v * h
		_flh_v += (-FLH_K * _flh - FLH_C * _flh_v) * h
		_flh += _flh_v * h
		_flp_v += (-FLP_K * _flp - FLP_C * _flp_v) * h
		_flp += _flp_v * h
	_fl = _fl.clamp(Vector3(-0.6, -0.5, -0.5), Vector3(0.6, 0.5, 0.5))
	_flh = _flh.clamp(Vector3(-0.7, -0.6, -0.6), Vector3(0.7, 0.6, 0.6))
	_flp = _flp.clamp(Vector3(-0.25, -0.30, -0.25), Vector3(0.25, 0.05, 0.25))
	if _fl.length() + _fl_v.length() * 0.05 + _flh.length() + _flh_v.length() * 0.05 \
			+ _flp.length() + _flp_v.length() * 0.05 < 0.002:
		_fl = Vector3.ZERO
		_fl_v = Vector3.ZERO
		_flh = Vector3.ZERO
		_flh_v = Vector3.ZERO
		_flp = Vector3.ZERO
		_flp_v = Vector3.ZERO
	return true

## The shot going off: the weapon comes back into the shoulder and settles.
func kick(amount: float) -> void:
	_kick = minf(_kick + amount, 1.6)
	match _action():
		"auto":
			_eject()
		"bolt":
			# when the bolt comes back, a moment after the shot
			_eject_in = 0.38
		"pump":
			# when the pump reaches the back of its stroke (`_tick_eject`);
			# a man with no pump worked (an AI, a ghost) throws it anyway
			_eject_in = 0.30
			_pump_was = -1.0

## How the spent case comes out: "auto" with the shot, "bolt" or "pump" when
## the action is worked, "" not at all -- a launcher, a flamethrower, a drum
## of grenades that are fired from where they sit.
func _action() -> String:
	if gun.has("launcher") or gun.get("flame", false):
		return ""
	var cyc := String(gun.get("cycle", "pump" if gun.get("shells", false) else ""))
	if cyc == "pump" or cyc == "bolt":
		return cyc
	return "" if gun.get("shells", false) else "auto"

var _eject_in := -1.0
## How fast he is going, smoothed: a case keeps it as it leaves.
var _vel_s := Vector3.ZERO
var _last_at := Vector3.INF
var _pump_was := -1.0
## Spent cases are thrown only this close to the camera.
const EJECT_NEAR := 35.0

func _tick_eject(delta: float) -> void:
	if _eject_in < 0.0:
		_pump_was = in_pump
		return
	_eject_in -= delta
	# a worked pump throws the hull as it comes to the back
	var pumped: bool = in_pump >= 0.45 and _pump_was < 0.45 and _pump_was >= 0.0
	_pump_was = in_pump
	if pumped or _eject_in <= 0.0:
		_eject_in = -1.0
		_eject()

## The ejection port: the right side of the receiver, a little ahead of the
## grip; on a pistol, the slide.
func _port() -> Vector3:
	if gun.get("hand", false):
		return Vector3(0.016, 0.020, -0.025)
	return Vector3(0.028, 0.010, -0.035)

func _eject() -> void:
	if not has_gun() or not is_inside_tree() or not visible:
		return
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null or cam.global_position.distance_squared_to(global_position) > EJECT_NEAR * EJECT_NEAR:
		return
	var gx: Transform3D = gun_node.global_transform
	var gb: Basis = gx.basis.orthonormalized()
	var at: Vector3 = gx * _port()
	var id := String(gun.get("id", ""))
	var size: Vector3
	var col := Color(0.80, 0.62, 0.30)
	if Firearm.is_shotgun(gun):
		size = Vector3(0.020, 0.020, 0.062)
		col = Color(0.62, 0.10, 0.08)
	else:
		var c: Dictionary = Firearm.CAL.get(id, Firearm.CAL["carbine"])
		var d: float = float(c["d"])
		# the case: a little wider than the bullet and, on a rifle, twice as long
		size = Vector3(d * 1.3, d * 1.3, float(c["len"]) * (1.0 if gun.get("hand", false) else 1.9))
	# out to the right, up a little and a little back, never quite the same
	var v: Vector3 = gb * Vector3(randf_range(1.6, 2.6), randf_range(1.2, 2.0),
		randf_range(0.4, 1.0))
	if id == "minigun":
		v = gb * Vector3(randf_range(-0.3, 0.3), -randf_range(1.5, 2.5), 0.3)
	# Standing in an interior (a hold, a cabin) the case lands on its floor,
	# in its frame: the man's speed is then the aircraft's, which the case
	# shares without being given it.
	var frame: Node3D = null
	var up_n: Node = get_parent()
	while up_n != null and up_n is Node3D:
		if up_n.has_meta("walk"):
			frame = up_n
			break
		up_n = up_n.get_parent()
	if frame == null:
		# and the way the man was going
		v += _vel_s
	Effects.casing(get_tree().current_scene, at, v, gb * Basis(Vector3.UP, randf_range(-0.4, 0.4)),
		size, col, frame, floor_fn if frame == null else Callable())

func muzzle_pos() -> Vector3:
	return muzzle.global_position if is_instance_valid(muzzle) \
		else global_transform * Vector3(0.1, 1.4, -0.6)

## Where he is looking from.
##
## Not the head joint. The head rides the torso and the torso rides the gait,
## so an eye fixed in it comes down with every footfall and swings with every
## counter-rotation of the shoulders -- and the weapon, which is placed from
## the eye, shook in step whenever he walked with the sights up. The eye is a
## steady point for the stance he is in; the body moves underneath it and the
## arms take up the difference, which is what a man holding a rifle on a
## target while he walks is doing with his own.
func eye_pos() -> Vector3:
	return global_transform * _eye_s

func _eye_target() -> Vector3:
	# over, up and down for something: there the body really is leading
	if in_action in ["vault", "climb", "wall", "ladder", "grab"]:
		return global_transform.affine_inverse() * (head.global_transform * EYE_AT)
	var e := Vector3(0.0, 1.73, EYE_FWD)
	if in_action == "slide":
		e = Vector3(0.0, 0.80, -0.05)
	elif in_crouch:
		e = Vector3(0.0, 1.34 + in_rest, EYE_FWD - 0.06)
	else:
		# (not on the sights: the eye is where the weapon is placed from)
		e.z -= EYE_RUN * clampf((in_move.length() - 3.0) / 4.0, 0.0, 1.0) \
			* (1.0 - clampf(in_ads, 0.0, 1.0))
	# Looking steeply up the head tips back on the neck and the eye goes
	# back with it, over the shoulders: held where it was, the weapon pulled
	# in to his arms ended a few centimetres from it.
	e.z += EYE_TIP_BACK * smoothstep(0.6, 1.35, in_pitch) * (1.0 - prone_amount())
	# the eye goes down with the body, not ahead of it
	e = e.lerp(Vector3(0.0, 0.46, -0.10), prone_amount())
	e.x += in_lean * 0.26
	e.y -= absf(in_lean) * 0.04
	# bent under a low ceiling the eye goes down and forward with the head
	e.y -= STOOP_EYE_DOWN * _stoop_s
	e.z -= STOOP_EYE_FWD * _stoop_s
	return e

## Stepping. Each foot is planted and the body goes over it, then it is
## lifted and carried through to land ahead -- ahead along whichever way he
## is going, so a step sideways is a step sideways and backwards is
## backwards. Laid out in his own frame and put on the legs with the knee
## IK; `_plant_feet` then fits them to the ground (or a stair's treads).
##
## One phase drives all of it -- the legs, the pelvis, the shoulders, the
## arms -- so nothing swings out of time with the feet. A planted foot goes
## back under him at exactly the speed he goes forward, so it does not skate:
## how long it is down for (`duty`) is what makes a walk, a jog and a run.
var _step_ph := 0.0
var _step_dir := Vector3(0.0, 0.0, -1.0)
## 0 standing to 1 under way: how much of the stride's swing is on the body.
var _loco := 0.0
## What the pelvis has to come down for the planted foot to be reached.
var _drop := 0.0
var _foot_pitch := [0.0, 0.0]
var _foot_yaw := [0.0, 0.0]
var _proc_on := false
var _lock_on := false
## The stride's numbers this frame, for the upper body.
var _gait_k := {"jog": 0.0, "run": 0.0, "duty": 0.6, "fwd": 1.0}
## How far down the hips come crouched, which the feet are raised by here
## so that `_plant_feet` lowers the body to meet them.
const CROUCH_DROP := 0.27
## Where the hip joints are in the hips' frame, and the leg's reach with the
## knee never quite locked.
const HIP_AT := Vector3(0.11, -0.04, 0.0)
const REACH := (LEG_1 + LEG_2) * 0.985

func _procedural_legs(delta: float, speed: float) -> void:
	var lm := Vector3(in_move.x, 0.0, -in_move.y)
	if lm.length() < 0.05:
		return
	_proc_on = true
	# turned by its angle: a slerp from straight ahead to straight back has no
	# way round to go, and he backed away on feet still stepping forwards
	var a_now: float = atan2(_step_dir.x, -_step_dir.z)
	var a_want: float = atan2(lm.x, -lm.z)
	var a_new: float = lerp_angle(a_now, a_want, _k(delta, 9.0))
	_step_dir = Vector3(sin(a_new), 0.0, -cos(a_new))
	var jog: float = clampf((speed - 2.4) / 1.4, 0.0, 1.0)
	var run: float = clampf((speed - 4.8) / 2.4, 0.0, 1.0)
	var fwd_part: float = maxf(-_step_dir.z, 0.0)
	# steps a second: brisker the faster he goes, a little slower crouched
	var cad: float = clampf(1.65 + 0.27 * speed, 1.8, 3.4) * (0.86 if in_crouch else 1.0) \
		* lerpf(1.3, 1.0, fwd_part)
	var cyc: float = speed * 2.0 / cad          # ground covered in a cycle (two steps)
	# the planted foot can only go so far under him before the leg runs out;
	# past that he is in the air between steps, which is a jog
	# (sideways the legs open across him, which is less room than fore and aft)
	var reach_run: float = (0.95 if in_crouch else 0.74) * lerpf(0.62, 1.0, fwd_part)
	var duty: float = clampf(minf(lerpf(0.62, 0.38, jog), reach_run / maxf(cyc, 0.01)), 0.13, 0.66)
	var span: float = duty * cyc                # how far a planted foot goes under him
	_step_ph = fposmod(_step_ph + delta * cad * 0.5, 1.0)
	_gait_ph = _step_ph * TAU
	_gait_k = {"jog": jog, "run": run, "duty": duty, "fwd": fwd_part}
	var lift_h: float = (lerpf(0.07, 0.15, jog) + 0.08 * run) * (0.8 if in_crouch else 1.0)
	var raise: float = CROUCH_DROP if in_crouch else 0.0
	var width: float = lerpf(0.105, 0.08, jog)
	var tgt: Array = [Vector3.ZERO, Vector3.ZERO]
	var down: Array = [false, false]
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var c: float = fposmod(_step_ph + 0.5 * float(i), 1.0)
		var rel: float
		var up := 0.0
		var pitch := 0.0
		var back := 0.0
		if c < duty:
			var s: float = c / duty
			rel = lerpf(0.5, -0.5, s)
			down[i] = true
			# walking, the heel comes up and he rolls off the toe; running
			# he is on the ball of the foot throughout
			var heel: float = smoothstep(0.62, 1.0, s) * (1.0 - jog * 0.7)
			up = 0.085 * heel
			pitch = -0.55 * heel - 0.12 * run
		else:
			var u: float = (c - duty) / (1.0 - duty)
			rel = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, u))
			up = lift_h * sin(PI * pow(u, 0.8))
			# a runner's heel comes up behind him before the knee drives through
			# (high: low behind him, with the knee bent forward, he knelt)
			var heel_up: float = maxf(run, jog * 0.45) * sin(PI * clampf(u / 0.6, 0.0, 1.0))
			back = heel_up * 0.10
			up += heel_up * 0.42
			# toe down as it leaves, toe up to land on the heel
			pitch = lerpf(-0.55 + 0.25 * jog, 0.22 * (1.0 - jog), smoothstep(0.05, 0.9, u))
			up += 0.02 * maxf(pitch, 0.0)
		# Going sideways each foot keeps to its own side, out as far as its
		# share of the step needs, so they close up and open out again -- a
		# shuffle -- and never cross. Held to its side instead, the trailing
		# foot was dragged along the ground.
		var lane: float = maxf(width, 0.05 + span * 0.5 * absf(_step_dir.x))
		var p := Vector3(side * lane, SOLE + raise + up, 0.0) + _step_dir * (rel * span - back)
		tgt[i] = p
		_foot_pitch[i] = pitch
	# The pelvis goes down as far as the planted leg needs to reach its foot
	# -- lowest with the feet apart, highest passing over the one foot, which
	# is the rise and fall of a walk -- and a runner sinks onto each landing.
	var need := 0.0
	for i in 2:
		if not down[i]:
			continue
		var p: Vector3 = tgt[i]
		var hip := Vector3(HIP_AT.x * (-1.0 if i == 0 else 1.0), HIP_Y + HIP_AT.y, 0.0)
		var horiz: float = Vector2(p.x - hip.x, p.z - hip.z).length()
		var v_need: float = sqrt(maxf(REACH * REACH - horiz * horiz, 0.04))
		need = maxf(need, (hip.y - p.y) - v_need)
		var c: float = fposmod(_step_ph + 0.5 * float(i), 1.0)
		need = maxf(need, 0.0) + 0.035 * jog * sin(PI * c / duty)
	_drop = lerpf(_drop, need, _k(delta, 30.0))
	hips.position.y = HIP_Y - _drop
	_loco_body(_loco)
	var to_hips := hips.transform.affine_inverse()
	_two_bone(leg_l, shin_l, to_hips * (tgt[0] as Vector3), LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
	_two_bone(leg_r, shin_r, to_hips * (tgt[1] as Vector3), LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	# what the pose blend carries on from when he stops
	for n in [leg_l, leg_r, shin_l, shin_r]:
		_blend[n] = (n as Node3D).quaternion

## The stride on the top half, `w` of it: the pelvis over the planted foot,
## dropping on the side that is swinging and turning with the leg that is
## coming through; the shoulders turning back against it; the arms swinging
## against the legs; a lean into the way he is going.
func _loco_body(w: float) -> void:
	if w < 0.005:
		return
	var jog: float = _gait_k["jog"]
	var run: float = _gait_k["run"]
	var duty: float = _gait_k["duty"]
	var fwd: float = _gait_k["fwd"]
	var u: float = _step_ph
	var over_l: float = cos(TAU * (u - duty * 0.5))     # 1 over the left foot, -1 the right
	var sway: float = -lerpf(0.032, 0.012, jog) * over_l * w
	var roll: float = -lerpf(0.055, 0.035, jog) * over_l * w
	var yaw: float = -lerpf(0.10, 0.17, jog) * fwd * cos(TAU * u) * w
	var lean: float = (0.03 + 0.06 * jog + 0.06 * run) * lerpf(0.4, 1.0, fwd) * w
	var steady: bool = has_gun() and _ready_s > 0.5
	if steady:
		lean *= 0.6
	var axis: Vector3 = Vector3.UP.cross(_step_dir)
	hips.position.x += sway
	var tilt := Basis.IDENTITY
	if axis.length() > 0.01:
		tilt = Basis(axis.normalized(), lean)
	hips.transform.basis = tilt * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * hips.transform.basis
	# the shoulders against the hips: square to the front with a rifle up
	torso.transform.basis = Basis(Vector3.UP, -yaw * (1.0 if steady else 1.7)) \
		* Basis(Vector3.BACK, -roll * 0.9) * torso.transform.basis
	head.transform.basis = Basis(Vector3.BACK, roll * 0.3) * head.transform.basis
	if not has_gun():
		var amp: float = lerpf(0.32, 0.75, jog) * fwd * w
		var sw_l: float = -cos(TAU * u) * amp
		arm_l.rotation.x += sw_l
		arm_r.rotation.x -= sw_l
		fore_l.rotation.x += maxf(sw_l, 0.0) * 0.6 + jog * 0.7 * w
		fore_r.rotation.x += maxf(-sw_l, 0.0) * 0.6 + jog * 0.7 * w

## Standing: each foot stays where it was put while he turns or shifts over
## it, and when it has been left too far behind -- turned on the spot, or
## just stopped from a walk -- it is picked up and put down where it belongs,
## one foot at a time. Held where he stands (`_ref_xf`), so a man standing in
## a flying aircraft's hold keeps his feet on its floor.
var _lock: Array = [null, null]
var _lock_yaw := [0.0, 0.0]
var _lock_t := [-1.0, -1.0]
var _lock_from: Array = [Vector3.ZERO, Vector3.ZERO]
var _lock_from_yaw := [0.0, 0.0]

func _ref_xf() -> Transform3D:
	var p := get_parent()
	if p is Node3D and p.get_parent() is Node3D:
		return (p.get_parent() as Node3D).global_transform
	return Transform3D.IDENTITY

func _clear_locks() -> void:
	_lock = [null, null]
	_lock_t = [-1.0, -1.0]

func _idle_feet(delta: float) -> void:
	if not is_inside_tree():
		return
	_lock_on = true
	var ref: Transform3D = _ref_xf()
	var to_body: Transform3D = global_transform.affine_inverse() * ref
	var to_ref: Transform3D = ref.affine_inverse() * global_transform
	var body_yaw: float = (ref.basis.orthonormalized().inverse() * global_transform.basis.orthonormalized()).get_euler().y
	var armed: bool = has_gun()
	var rests: Array = [Vector3(-0.13, SOLE, -0.14), Vector3(0.14, SOLE, 0.10)] if armed \
		else [Vector3(-0.11, SOLE, 0.0), Vector3(0.11, SOLE, 0.0)]
	var feet: Array = [foot_l, foot_r]
	var inv := global_transform.affine_inverse()
	var to_hips := hips.transform.affine_inverse()
	for i in 2:
		var rest: Vector3 = rests[i]
		if _lock[i] == null:
			# from where the foot is now, so a stop finishes its step
			var now: Vector3 = inv * (feet[i] as Node3D).global_position
			now.y = SOLE
			_lock[i] = to_ref * now
			_lock_yaw[i] = body_yaw
			_lock_t[i] = -1.0
		var lb: Vector3 = to_body * (_lock[i] as Vector3)
		if lb.distance_to(rest) > 0.9:
			_lock[i] = to_ref * rest
			_lock_yaw[i] = body_yaw
			lb = rest
		var fy: float = wrapf(float(_lock_yaw[i]) - body_yaw, -PI, PI)
		if _lock_t[i] < 0.0:
			var off: float = Vector2(lb.x - rest.x, lb.z - rest.z).length()
			if (off > 0.12 or absf(fy) > 0.5) and _lock_t[1 - i] < 0.0:
				_lock_t[i] = 0.0
				_lock_from[i] = _lock[i]
				_lock_from_yaw[i] = _lock_yaw[i]
		var target: Vector3 = Vector3(lb.x, rest.y, lb.z)
		var pitch := 0.0
		if _lock_t[i] >= 0.0:
			_lock_t[i] = float(_lock_t[i]) + delta / 0.24
			var s: float = smoothstep(0.0, 1.0, minf(float(_lock_t[i]), 1.0))
			var from_b: Vector3 = to_body * (_lock_from[i] as Vector3)
			target = Vector3(lerpf(from_b.x, rest.x, s), rest.y + sin(PI * s) * 0.07, lerpf(from_b.z, rest.z, s))
			fy = lerp_angle(wrapf(float(_lock_from_yaw[i]) - body_yaw, -PI, PI), 0.0, s)
			pitch = -0.25 * sin(PI * s)
			if float(_lock_t[i]) >= 1.0:
				_lock[i] = to_ref * rest
				_lock_yaw[i] = body_yaw
				_lock_t[i] = -1.0
				fy = 0.0
		_foot_yaw[i] = fy
		_foot_pitch[i] = pitch
		if i == 0:
			_two_bone(leg_l, shin_l, to_hips * target, LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
		else:
			_two_bone(leg_r, shin_r, to_hips * target, LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	for n in [leg_l, leg_r, shin_l, shin_r]:
		_blend[n] = (n as Node3D).quaternion

const STOOP_EYE_DOWN := 0.26
const STOOP_EYE_FWD := 0.16
## Bend at the waist and the knees for `in_stoop`, over whatever stance the
## legs are in. Not when he is already down in a crouch.
func _stoop(delta: float) -> void:
	_stoop_s = lerpf(_stoop_s, 0.0 if in_crouch else clampf(in_stoop, 0.0, 1.0), _k(delta, 7.0))
	var s: float = _stoop_s
	if s < 0.002:
		return
	hips.position.y -= 0.11 * s
	torso.transform.basis = Basis(Vector3.RIGHT, -0.50 * s) * torso.transform.basis
	head.transform.basis = Basis(Vector3.RIGHT, 0.28 * s) * head.transform.basis
	for leg in [leg_l, leg_r]:
		(leg as Node3D).rotation.x += 0.42 * s
	for shin in [shin_l, shin_r]:
		(shin as Node3D).rotation.x -= 0.85 * s

func _k(delta: float, rate: float) -> float:
	return 1.0 - exp(-delta * rate)

## Feet apart, one ahead of the other, weight forward: standing to shoot.
func pose_stance() -> void:
	_rot(hips, -0.03, 0, 0)
	_rot(torso, -0.08, 0, 0)
	_rot(head, 0.05, 0, 0)
	_rot(leg_l, 0.20, 0, 0.07)
	_rot(leg_r, -0.13, 0, -0.08)
	_rot(shin_l, -0.24, 0, 0)
	_rot(shin_r, -0.16, 0, 0)

## One knee nearly down, the other up: small behind cover and steady to shoot.
func pose_kneel(t: float, moving: bool) -> void:
	if moving:
		pose_crouch(t, true)
		return
	_rot(hips, 0.0, 0, 0)
	_rot(torso, -0.14, 0, 0)
	_rot(head, 0.08, 0, 0)
	_rot(leg_l, 1.30, 0, 0.10)
	_rot(shin_l, -1.50, 0, 0)
	_rot(leg_r, 0.22, 0, -0.12)
	_rot(shin_r, -1.75, 0, 0)

## Drive the whole figure for one frame from the `in_` values.
func animate(delta: float) -> void:
	if not is_instance_valid(hips):
		return
	if delta > 0.0:
		var gp: Vector3 = global_position
		if _last_at != Vector3.INF:
			_vel_s = _vel_s.lerp((gp - _last_at) / delta, _k(delta, 10.0))
			if _vel_s.length() > 60.0:
				_vel_s = Vector3.ZERO
		_last_at = gp
	_tick_eject(delta)
	var speed: float = in_move.length()
	var moving: bool = speed > 0.4
	# Which way the legs are going. They can only swing fore and aft, so the
	# hips turn to face the way he is moving and the chest turns back to face
	# the way he is looking; past side-on he is walking backwards instead.
	var ang: float = atan2(in_move.x, in_move.y) if moving else 0.0
	var backward: bool = absf(ang) > deg_to_rad(105.0)
	if backward:
		ang = wrapf(ang + PI, -PI, PI)
	# The hips turn a little into a forward diagonal and no further: the feet
	# step whichever way he is going (`_procedural_legs`). Turned the whole
	# way to face the direction of travel, a sidestep twisted him sixty
	# degrees at the waist and the legs scissored across each other.
	var hip_want: float = clampf(-ang * 0.5, -0.45, 0.45) if absf(ang) < 1.2 else 0.0
	_hips_yaw = lerp_angle(_hips_yaw, hip_want, _k(delta, 8.0))
	_phase += delta * clampf(speed / 4.2, 0.0, 2.2) * (-1.0 if backward else 1.0)

	var armed: bool = has_gun()
	var act: float = clampf(in_action_t, 0.0, 1.0)
	_proc_on = false
	_lock_on = false
	var grounded: bool = in_air == 0 and in_action == "" and not in_prone
	_loco = lerpf(_loco, 1.0 if (moving and grounded) else 0.0, _k(delta, 7.0))
	if not moving:
		_drop = lerpf(_drop, 0.0, _k(delta, 10.0))
	var lying: bool = in_prone and in_action == "" and in_air == 0
	_prone_s = move_toward(_prone_s, 1.0 if in_prone else 0.0,
		delta / (PRONE_DOWN if in_prone else PRONE_UP))
	var ps: float = prone_amount()
	var shifting: bool = _prone_s > 0.0 and _prone_s < 1.0
	if in_action == "chute":
		# Hanging in the harness: legs together and a little forward, knees
		# soft for the landing, head up to the canopy. It was the jump pose --
		# arms out, one knee up -- held for the whole descent, with a rifle at
		# the shoulder.
		var sway: float = sin(_breath * 1.3) * 0.05
		_rot(hips, 0.10, 0, sway)
		_rot(torso, -0.06, in_lean * -0.25, -in_lean * 0.18)
		_rot(head, -0.30, 0, 0)
		_rot(leg_l, 0.30, 0, 0.03)
		_rot(leg_r, 0.24, 0, -0.03)
		_rot(shin_l, -0.42, 0, 0)
		_rot(shin_r, -0.36, 0, 0)
		_breath += delta
		_gait_ph = 0.0
	elif in_action == "wall" or in_action == "ladder":
		# On a wall or a ladder. The pose is only where the limbs start from:
		# every hand and foot is then solved onto the face, or onto a rung.
		_climb_ph += delta * clampf(speed, 0.0, 3.5) * 1.5 * signf(in_move.y + 0.001)
		pose_climb(0.0)
		_rot(hips, 0.06, 0, sin(_climb_ph * 3.4) * 0.07)
		_rot(torso, 0.04, sin(_climb_ph * 3.4) * 0.10, 0)
		_rot(head, -0.35, 0, 0)
		_gait_ph = 0.0
	elif lying and _prone_s > 0.3:
		# flat, chest propped on the elbows, and a leopard crawl to move
		# (the first part of going down is spent getting onto a knee, which is
		# the crouch below: he does not pitch forward off his feet)
		var crawl: float = sin(_phase * 7.0) * (1.0 if moving else 0.0)
		_rot(hips, -1.44, 0, crawl * 0.10)
		_rot(torso, 0.20, crawl * -0.12 * (1.0 - clampf(in_ads, 0.0, 1.0)), 0)
		_rot(head, 1.00, 0, 0)
		_rot(leg_l, 0.06 + maxf(crawl, 0.0) * 0.55, 0, 0.16)
		_rot(leg_r, 0.06 + maxf(-crawl, 0.0) * 0.55, 0, -0.16)
		_rot(shin_l, -maxf(crawl, 0.0) * 0.9, 0, 0)
		_rot(shin_r, -maxf(-crawl, 0.0) * 0.9, 0, 0)
		_rot(arm_l, 2.2, 0, 0.3)
		_rot(arm_r, 2.2, 0, -0.3)
		_gait_ph = _phase * 3.5
	elif in_action == "vault":
		# one hand on the top, both knees up and through
		pose_air(true)
		_rot(hips, 0.25, 0, -0.30 * sin(act * PI))
		_rot(torso, -0.40 * sin(act * PI), 0, 0)
		_rot(leg_l, 1.25, 0, 0.10)
		_rot(leg_r, 1.05, 0, -0.10)
		_rot(shin_l, -1.50, 0, 0)
		_rot(shin_r, -1.25, 0, 0)
		_gait_ph = 0.0
	elif in_action == "climb":
		# hauling up on the arms, then a knee over the edge
		pose_climb(act * 3.2)
		if act > 0.62:
			var over: float = smoothstep(0.62, 1.0, act)
			_rot(leg_l, lerpf(0.75, 1.55, over), 0, 0.15)
			_rot(shin_l, -1.65, 0, 0)
			_rot(torso, -0.10 - 0.45 * sin(over * PI), 0, 0)
		_gait_ph = 0.0
	elif in_action == "slide":
		# on one hip with the lead leg out, weapon still up
		_rot(hips, 0.55, 0, 0.16)
		_rot(torso, -0.30, 0, 0)
		_rot(head, -0.20, 0, 0)
		_rot(leg_l, 1.20, 0, 0.06)
		_rot(shin_l, -0.22, 0, 0)
		_rot(leg_r, 1.15, 0, -0.30)
		_rot(shin_r, -1.70, 0, 0)
		_gait_ph = 0.0
	elif in_action == "grab":
		# down on a knee and a hand to the ground
		pose_kneel(0.0, false)
		_rot(torso, -0.10 - 0.55 * sin(act * PI), 0, 0)
		_gait_ph = 0.0
	elif in_air != 0:
		pose_air(in_air > 0)
		_gait_ph = 0.0
	elif in_crouch:
		# moving, the legs are stepped (`_procedural_legs`) over a still pose
		if moving:
			pose_crouch(_phase, false)
		elif armed:
			pose_kneel(_phase, false)
		else:
			pose_crouch(_phase, false)
		_gait_ph = _phase * 4.4
	elif moving:
		_pose_move_base(clampf((speed - 2.4) / 1.4, 0.0, 1.0))
	else:
		if armed:
			pose_stance()
		else:
			pose_idle()
		_gait_ph = 0.0
	# a footfall each time the stride passes through the middle
	if moving and in_air == 0:
		var sg: float = signf(sin(_gait_ph))
		if sg != 0.0 and sg != _step_sign:
			_step_sign = sg
			steps += 1

	# Ease between poses. Each of those functions writes angles outright, so
	# stopping, crouching or leaving the ground was a single-frame snap.
	# ...and getting down or up is slower than any of those: it is the whole
	# body going through a right angle, not a knee bending.
	var kb: float = _k(delta, 7.0 if shifting else 18.0)
	for n in [hips, torso, head, leg_l, leg_r, shin_l, shin_r, arm_l, arm_r, fore_l, fore_r]:
		var q: Quaternion = (n as Node3D).quaternion
		var was: Quaternion = _blend.get(n, q)
		q = was.slerp(q, kb)
		_blend[n] = q
		(n as Node3D).quaternion = q

	if in_action == "throw":
		var wind: float = sin(clampf(act / 0.5, 0.0, 1.0) * PI * 0.5) if act < 0.5 \
			else 1.0 - smoothstep(0.5, 0.75, act) * 1.6
		torso.quaternion = torso.quaternion * Quaternion(Vector3.UP, wind * 0.45) \
			* Quaternion(Vector3.RIGHT, -0.18 * maxf(-wind, 0.0))
	_ready_s = lerpf(_ready_s, in_ready if armed else 0.0, _k(delta, 9.0))
	# With the weapon up the top half stops swinging. A walk throws the
	# shoulders about, and a man carrying a rifle at the ready holds his chest
	# still over legs that are doing all of it.
	# only a man on the ground is any part of the way to lying on it
	var ps_l: float = ps if (in_action == "" and in_air == 0) else 0.0
	if armed and ps_l < 1.0 and in_action == "":
		var still: float = _ready_s * 0.8 * (1.0 - ps_l)
		torso.quaternion = torso.quaternion.slerp(Quaternion(Vector3.RIGHT, -0.08), still)
		var hq: Quaternion = hips.quaternion
		hips.quaternion = hq.slerp(Quaternion(Vector3.RIGHT, hq.get_euler().x), still * 0.7)
	var long_gun: bool = armed and not gun.get("hand", false)
	var blade: float = (-0.40 if long_gun else 0.0) * _ready_s
	var look: float = in_pitch * lerpf(0.35, 1.0, _ready_s)

	# Layer the look and the lean over the gait.
	if ps_l >= 1.0:
		# lying down: no turning at the hips, and he looks by lifting the chest
		hips.position = Vector3(0.0, 0.20, 0.55)
		torso.transform.basis = Basis(Vector3.RIGHT, clampf(look, -0.2, 0.5) * 0.5) \
			* torso.transform.basis
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -1.2)
	elif ps_l > 0.0:
		# On the way down, or the way up: part of each of the two below. The
		# hips travel from where a standing man has them to where a lying one
		# does, and the turning at the waist goes out as he gets lower.
		var up: float = 1.0 - ps_l
		hips.transform.basis = Basis(Vector3.UP, _hips_yaw * up) \
			* Basis(Vector3.BACK, -in_lean * 0.22 * up) * hips.transform.basis
		_pelvis = lerpf(_pelvis, 0.0, _k(delta, 12.0))
		hips.position = Vector3(in_lean * 0.13, HIP_Y + _pelvis, 0.0).lerp(
			Vector3(0.0, 0.20, 0.55), ps_l)
		torso.transform.basis = Basis(Vector3.UP, (-_hips_yaw + blade) * up) \
			* Basis(Vector3.RIGHT, lerpf(look * _chest_follow(look), clampf(look, -0.2, 0.5) * 0.5, ps_l)) \
			* torso.transform.basis
		var head_up := Quaternion(Basis(Vector3.UP, -blade) * Basis(Vector3.RIGHT, look * 0.42))
		head.quaternion = head_up.slerp(head.quaternion, ps_l)
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, lerpf(-0.2, -1.2, ps_l))
	else:
		hips.transform.basis = Basis(Vector3.UP, _hips_yaw) \
			* Basis(Vector3.BACK, -in_lean * 0.22) * hips.transform.basis
		hips.position = Vector3(in_lean * 0.13, HIP_Y, -_shoulders_back(look))
		torso.transform.basis = Basis(Vector3.UP, -_hips_yaw + blade) \
			* Basis(Vector3.RIGHT, look * _chest_follow(look)) * torso.transform.basis
		head.transform.basis = Basis(Vector3.UP, -blade) * Basis(Vector3.RIGHT, look * 0.42)
		if moving and in_air == 0 and in_action == "" and ps_l <= 0.0:
			_procedural_legs(delta, speed)
		else:
			_loco_body(_loco)
		if not moving and in_air == 0 and in_action == "" and not in_crouch and ps_l <= 0.0:
			_idle_feet(delta)
		else:
			if not moving:
				_clear_locks()
		if moving:
			_clear_locks()
		_plant_feet(delta)
		_stoop(delta)
	# knocked by a round or a blast, and springing back (`flinch`)
	if _flinch_step(delta) and ps_l < 1.0:
		torso.transform.basis = Basis.from_euler(_fl * (1.0 - ps_l)) * torso.transform.basis
		hips.position += _flp * (1.0 - ps_l)
		if ps_l <= 0.0:
			head.transform.basis = Basis.from_euler(_flh) * head.transform.basis
	if in_action == "slide":
		hips.position.y = 0.36
	# the eye settles to where this stance puts it, with only a breath of the
	# stride left in it
	var want_eye: Vector3 = _eye_target()
	if moving and in_air == 0 and in_action == "":
		var bob: float = 0.011 * (1.0 - 0.85 * clampf(in_ads, 0.0, 1.0)) \
			* (1.8 if speed > 6.2 else 1.0)
		want_eye.y -= absf(sin(_gait_ph)) * bob
		want_eye.x += sin(_gait_ph) * bob * 0.5
	_eye_s = _eye_s.lerp(want_eye, _k(delta, 13.0))

	if not armed or in_action in ["chute", "wall", "ladder", "climb"]:
		_protract = 0.0
		arm_l.position = SHOULDER_L
	if not armed:
		return
	if in_action == "chute":
		# weapon on its sling, hands up on the risers: the one he is pulling
		# down on comes lower than the other
		_sling_weapon()
		var to_t := torso.global_transform.affine_inverse()
		var up: Vector3 = global_transform.basis.y
		var rt: Vector3 = global_transform.basis.x
		risers.clear()
		for sgn in [-1.0, 1.0]:
			var pull: float = clampf(in_lean * sgn, 0.0, 1.0)
			var riser: Vector3 = global_transform.origin + up * (2.02 - pull * 0.22) \
				+ rt * sgn * 0.27 - global_transform.basis.z * 0.02
			_two_bone(arm_r if sgn > 0.0 else arm_l, fore_r if sgn > 0.0 else fore_l,
				to_t * riser, ARM_1, ARM_2, Vector3(sgn * 0.9, -0.3, -0.5))
			risers.append(riser)
			# and the hand shut round the riser rather than open beside it
			var h: Dictionary = _hand_r if sgn > 0.0 else _hand_l
			if not h.is_empty():
				var near: bool = _hands_near() and visible
				_show_fingers(h, near)
				if near:
					_grip_fingers(h, riser, up, 0.012,
						-rt * sgn - global_transform.basis.z * 0.4, false)
		return
	if in_action == "wall" or in_action == "ladder":
		_sling_weapon()
		_climb_limbs(delta)
		return
	if in_action == "climb":
		_sling_weapon()
		_hands_to_ledge(act)
		return
	# The support shoulder comes forward round the chest onto a long gun, as
	# it does on a man holding one: square to it, a 63 cm arm fell five or
	# six centimetres short of the fore-end, and the hand was slid back to
	# the magazine well with daylight between it and the handguard.
	var prot: float = _ready_s if not gun.get("hand", false) else 0.0
	if in_reload >= 0.0:
		prot *= 0.5
	_protract = lerpf(_protract, prot, _k(delta, 8.0))
	_place_weapon(delta, look, moving, speed)
	_swing_bipod(delta)
	_hold_weapon()
	if in_action == "throw":
		# The support hand: off the weapon, to the pouch, back past the ear,
		# and through. The rifle stays in the other one.
		var tt := torso.global_transform.affine_inverse()
		var held: Vector3 = tt * (weapon_mount.global_transform * _grip_l())
		var pouch := Vector3(-0.17, 0.04, -0.15)
		var cocked := Vector3(-0.34, 0.60, 0.24)
		var thrown := Vector3(-0.10, 0.52, -0.56)
		var hand: Vector3
		if act < 0.22:
			hand = held.lerp(pouch, smoothstep(0.0, 0.22, act))
		elif act < 0.50:
			hand = pouch.lerp(cocked, smoothstep(0.22, 0.50, act))
		elif act < 0.68:
			hand = cocked.lerp(thrown, smoothstep(0.50, 0.68, act))
		else:
			hand = thrown.lerp(held, smoothstep(0.68, 1.0, act))
		_two_bone(arm_l, fore_l, hand, ARM_1, ARM_2,
			Vector3(-0.8, -0.2 if act > 0.3 and act < 0.7 else -1.0, 0.4))
	_show_knife(in_action == "stab")
	if in_action == "stab":
		# The support hand off the weapon, down to the knife at the hip, and
		# a thrust out at chest height; the chest turns into it and he leans
		# in behind the blade.
		var tt := torso.global_transform.affine_inverse()
		var held: Vector3 = tt * (weapon_mount.global_transform * _grip_l())
		var drawn := Vector3(-0.22, 0.06, -0.10)
		var out := Vector3(-0.04, 0.36, -0.66)
		var hand: Vector3
		if act < 0.28:
			hand = held.lerp(drawn, smoothstep(0.0, 0.28, act))
		elif act < 0.42:
			hand = drawn.lerp(out, smoothstep(0.28, 0.42, act))
		elif act < 0.58:
			hand = out
		else:
			hand = out.lerp(held, smoothstep(0.58, 1.0, act))
		_two_bone(arm_l, fore_l, hand, ARM_1, ARM_2, Vector3(-0.9, -0.5, 0.2))
	if in_action == "vault" or in_action == "grab":
		# the support hand leaves the weapon for the wall, or the ground
		var w: float = sin(act * PI)
		w = clampf(w * 1.6, 0.0, 1.0)
		var to_torso := torso.global_transform.affine_inverse()
		var on_gun: Vector3 = to_torso * (weapon_mount.global_transform * _grip_l())
		var side: Vector3 = global_transform.basis.x * (-0.22 if in_action == "vault" else 0.0)
		_two_bone(arm_l, fore_l, on_gun.lerp(to_torso * (in_point + side), w), ARM_1, ARM_2,
			Vector3(-0.45, -1.0, 0.15))

## How far apart a ladder's rungs are.
const RUNG := 0.30

## All four limbs onto what he is climbing. `in_point` is a point on the face
## in front of his chest. On a wall each limb reaches in turn, opposite hand
## and foot together; on a ladder they go to the rungs, which do not move, so a
## hand stays where it is until it lets go for the next one up -- that is what
## makes it read as climbing rather than as paddling at the wall.
func _climb_limbs(delta: float) -> void:
	if in_action != "ladder":
		_limb_rung.clear()
	var up: Vector3 = global_transform.basis.y
	var right: Vector3 = global_transform.basis.x
	var to_torso := torso.global_transform.affine_inverse()
	var to_hips := hips.global_transform.affine_inverse()
	var ladder: bool = in_action == "ladder"
	var beat: float = _climb_ph * 3.4
	for lr in [-1.0, 1.0]:
		var sgn: float = lr
		# the hand on this side, and the foot on the other, move together
		var reach: float = sin(beat) * sgn
		var hand: Vector3 = in_point + right * sgn * (0.20 if ladder else 0.24) \
			+ up * reach * 0.19
		var foot: Vector3 = in_point + right * sgn * (0.13 if ladder else 0.17) \
			- up * (1.52 + reach * 0.19)
		if ladder:
			# Onto the rungs: the nearest one, held until the next is nearer,
			# and then carried up (or down) to it, off the ladder and back
			# on. Snapped straight to it, every hand and foot jumped a rung
			# in one frame.
			var back: Vector3 = global_transform.basis.z
			var hy: Vector2 = _rung_track("h%d" % int(sgn), snappedf(hand.y, RUNG), delta)
			hand.y = hy.x
			hand += back * hy.y * 0.08
			var fy: Vector2 = _rung_track("f%d" % int(sgn), snappedf(foot.y, RUNG), delta)
			foot.y = fy.x
			foot += back * fy.y * 0.07
		else:
			# the foot stands off the wall a little; it is on a hold, not in it
			foot += global_transform.basis.z * 0.06
		var arm: Node3D = arm_r if sgn > 0.0 else arm_l
		var fore: Node3D = fore_r if sgn > 0.0 else fore_l
		var leg: Node3D = leg_r if sgn > 0.0 else leg_l
		var shin: Node3D = shin_r if sgn > 0.0 else shin_l
		var boot: Node3D = foot_r if sgn > 0.0 else foot_l
		_two_bone(arm, fore, to_torso * hand, ARM_1, ARM_2, Vector3(sgn * 0.9, -0.5, 0.3))
		# knees out and forward, the way they go against a wall
		_two_bone(leg, shin, to_hips * (foot + up * SOLE), LEG_1, LEG_2, Vector3(sgn * 0.7, 0.3, -1.0))
		# toes to the wall, heel dropped
		boot.transform.basis = shin.global_transform.basis.orthonormalized().inverse() \
			* (global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, 0.25))

## Each hand and foot on a ladder: [from y, to y, 0..1 of the move between].
var _limb_rung := {}
const RUNG_MOVE := 0.26

## Where limb `key` is on the ladder with `want` the rung it should be on:
## (its height, how far off the ladder it is lifted for the move, 0 to 1).
func _rung_track(key: String, want: float, dt: float) -> Vector2:
	var st: Array = _limb_rung.get(key, [])
	if st.is_empty() or absf(float(st[1]) - want) > RUNG * 3.5:
		# just got on (or was put somewhere): straight there
		st = [want, want, 1.0]
	elif absf(float(st[1]) - want) > 0.001:
		var e0: float = smoothstep(0.0, 1.0, float(st[2]))
		st = [lerpf(float(st[0]), float(st[1]), e0), want, 0.0]
	st[2] = minf(float(st[2]) + dt / RUNG_MOVE, 1.0)
	_limb_rung[key] = st
	var e: float = smoothstep(0.0, 1.0, float(st[2]))
	return Vector2(lerpf(float(st[0]), float(st[1]), e), sin(PI * float(st[2])))

## Across the back, out of the way of both hands.
func _sling_weapon() -> void:
	if not _hand_r.is_empty():
		_relax_hand(_hand_r)
		_relax_hand(_hand_l)
	var to_body := global_transform.affine_inverse()
	var back: Transform3D = to_body * torso.global_transform
	weapon_mount.transform = back * Transform3D(
		Basis(Vector3.BACK, 0.9) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.02, 0.30, 0.17))

## Both hands on the edge while he hauls, then pressing down on it as the
## chest comes level.
func _hands_to_ledge(act: float) -> void:
	var to_torso := torso.global_transform.affine_inverse()
	var right: Vector3 = global_transform.basis.x
	for pair in [[arm_l, fore_l, -1.0], [arm_r, fore_r, 1.0]]:
		var sgn: float = pair[2]
		var hold: Vector3 = in_point + right * sgn * 0.22
		if in_action == "wall":
			# one hand going up as the other takes the weight
			hold += global_transform.basis.y * sgn * sin(_climb_ph * 3.4) * 0.17
		_two_bone(pair[0] as Node3D, pair[1] as Node3D, to_torso * hold, ARM_1, ARM_2,
			Vector3(sgn * 0.8, -0.4 if act < 0.6 else 0.6, 0.5))

## Stand him on what is actually there. The gait swings the legs through the
## air as if the ground were a table; this finds the ground under each foot,
## drops the pelvis until the lower one reaches, and bends the other knee.
func _plant_feet(delta: float) -> void:
	if in_action in ["wall", "ladder", "chute"]:
		hips.position.y = HIP_Y
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -0.3) if in_action == "chute" \
				else Basis.IDENTITY
		return
	if in_air != 0 or not is_inside_tree() or in_action in ["vault", "climb", "slide"]:
		_pelvis = lerpf(_pelvis, 0.0, _k(delta, 12.0))
		hips.position.y = HIP_Y + _pelvis
		for f in [foot_l, foot_r]:
			(f as Node3D).transform.basis = Basis(Vector3.RIGHT, -0.45)
		return
	var inv := global_transform.affine_inverse()
	var a_l: Vector3 = inv * foot_l.global_position
	var a_r: Vector3 = inv * foot_r.global_position
	# how far the gait left the lower foot off the floor, with the hips at
	# their nominal height
	# (the ankle rides half a boot above the sole)
	var lift: float = SOLE - minf(a_l.y, a_r.y)
	# stepping, the stride has put the pelvis where it goes (`_drop`): both
	# feet off the ground between a runner's steps is not a reason to sink
	if _proc_on:
		lift = -(CROUCH_DROP if in_crouch else 0.0)
	var g_l := 0.0
	var g_r := 0.0
	if in_foot_ik:
		g_l = _floor_under(global_transform * a_l)
		g_r = _floor_under(global_transform * a_r)
	_g_l = lerpf(_g_l, g_l, _k(delta, 16.0))
	_g_r = lerpf(_g_r, g_r, _k(delta, 16.0))
	# the pelvis comes down for the lower foot, never up for the higher one
	_pelvis = lerpf(_pelvis, lift + minf(minf(_g_l, _g_r), 0.0), _k(delta, 14.0))
	# kneeling up, or down, to rest the weapon: the legs take it, the feet
	# stay where they are
	hips.position.y = HIP_Y + _pelvis - _drop + (in_rest if in_crouch else 0.0)
	var to_hips := hips.transform.affine_inverse()
	var swing_l: float = a_l.y + lift
	var swing_r: float = a_r.y + lift
	a_l.y = swing_l + _g_l
	a_r.y = swing_r + _g_r
	_two_bone(leg_l, shin_l, to_hips * a_l, LEG_1, LEG_2, Vector3(-0.14, 0.0, -1.0))
	_two_bone(leg_r, shin_r, to_hips * a_r, LEG_1, LEG_2, Vector3(0.14, 0.0, -1.0))
	# Flat on the ground when it is on the ground, toe down as it comes
	# through the air.
	var gb: Basis = global_transform.basis.orthonormalized()
	var fi := 0
	for pair in [[foot_l, shin_l, swing_l], [foot_r, shin_r, swing_r]]:
		var toe: float = -clampf(float(pair[2]) * 3.0, 0.0, 0.75)
		var fyaw: float = _hips_yaw
		if _proc_on or _lock_on:
			toe = float(_foot_pitch[fi])
		if _lock_on:
			fyaw = float(_foot_yaw[fi])
		fi += 1
		var want: Basis = gb * Basis(Vector3.UP, fyaw) * Basis(Vector3.RIGHT, toe)
		(pair[0] as Node3D).transform.basis = \
			(pair[1] as Node3D).global_transform.basis.orthonormalized().inverse() * want

## How far above or below his own origin the floor is at a point.
## Where the floor is under a point, in the world, when he is standing on
## something the ground does not know about -- a stair truck's treads, an
## aircraft's deck: NAN for "the ground".
var floor_fn: Callable

func _floor_under(at: Vector3) -> float:
	if floor_fn.is_valid():
		var fy: float = floor_fn.call(at)
		if not is_nan(fy):
			return clampf(fy - global_position.y, -0.45, 0.45)
	# What his body stands on, so the feet and the body agree: the drawn
	# ground, not the sampled one, and a roof, a deck or the road up to one
	# only if he could be standing on it. On the true ground his feet went
	# into the grass or hung over it wherever the mesh cut a corner.
	var y: float = Terrain.foot_ground(at.x, at.z, global_position.y + 0.1,
		global_position + Vector3(0.0, 1.7, 0.0))
	return clampf(y - global_position.y, -0.45, 0.45)

## The magazine through a reload, in step with the support hand
## (`_hold_weapon`): pulled down out of the well and let go, then the fresh
## one brought up from the pouch in the hand and pushed home. It was hidden
## for the middle of the reload and appeared in the well all at once.
const MAG_OUT := 0.15
## The magazine as it was built, in the weapon's frame (zero size: none).
var _mag_box := AABB()

## Where the support hand closes on the magazine while it is in the well, in
## the weapon's frame: low on its body, below the receiver, or under the base
## of a pistol's. It was one point for every weapon, (0, -0.16, -0.07), which
## is inside an M4's magazine, in front of an AK's and nowhere near an MP7's
## (in its grip), so the hand went through whichever it was.
func _mag_hold() -> Vector3:
	if gun.get("shells", false):
		# under the loading port, a shell pushed up into it
		return Vector3(0.0, -0.075, -0.10)
	var hand: bool = gun.get("hand", false)
	if _mag_box.size == Vector3.ZERO:
		return Firearm.GRIP_R + Vector3(0.0, -0.085, 0.0) if hand else Vector3(0.0, -0.16, -0.07)
	var c: Vector3 = _mag_box.get_center()
	if hand or _mag_wide():
		return Vector3(c.x, _mag_box.position.y - 0.012, c.z)
	return Vector3(c.x, minf(_mag_box.position.y + _mag_box.size.y * 0.35, -0.085), c.z)

## The support hand through a reload: where it is going, in the weapon's frame,
## and whether it has something in it. Between the fore-end, the magazine and
## the pouch it goes round the weapon, under it and out to the left, and not
## through it in a straight line: from the fore-end to an M4's magazine that
## line went in at the front of the magazine and out of its back.
## Returns [hand point, mag offset (or null: hidden), "mag" / "shell" / ""].
func _reload_hand(p: float, fore: Vector3, pouch: Vector3) -> Array:
	var hold: Vector3 = _mag_hold()
	var down := Vector3(0.0, -1.0, 0.0)
	var below: Vector3 = hold + down * MAG_OUT
	var aside := Vector3(-0.045, -0.06, 0.0)
	if gun.get("shells", false):
		if p < 0.22:
			return [_arc(fore, hold, aside, smoothstep(0.0, 0.22, p)), Vector3.ZERO, ""]
		if p < 0.46:
			return [_arc(hold, pouch, aside, smoothstep(0.22, 0.46, p)), Vector3.ZERO, ""]
		if p < 0.72:
			return [_arc(pouch, hold, aside, smoothstep(0.46, 0.72, p)), Vector3.ZERO, "shell"]
		return [_arc(hold, fore, aside, smoothstep(0.72, 1.0, p)), Vector3.ZERO, ""]
	if p < 0.22:
		return [_arc(fore, hold, aside, smoothstep(0.0, 0.22, p)), Vector3.ZERO,
			"mag" if p > 0.16 else ""]
	if p < 0.30:
		var out: Vector3 = down * MAG_OUT * smoothstep(0.22, 0.30, p)
		return [hold + out, out, "mag"]
	if p < 0.46:
		# let go of the old one; to the pouch
		return [_arc(below, pouch, aside, smoothstep(0.30, 0.46, p)), null, ""]
	if p < 0.62:
		# the fresh one up from the pouch to under the well, from the side
		var h: Vector3 = _arc(pouch, below, aside, smoothstep(0.46, 0.62, p))
		return [h, h - hold, "mag"]
	if p < 0.72:
		var o: Vector3 = down * MAG_OUT * (1.0 - smoothstep(0.62, 0.72, p))
		return [hold + o, o, "mag"]
	return [_arc(hold, fore, aside, smoothstep(0.72, 1.0, p)), Vector3.ZERO, ""]

## A box or a drum rather than a stick magazine.
func _mag_wide() -> bool:
	return _mag_box.size.x > 0.04

## From `a` to `b` bowed out by `bow` in the middle.
static func _arc(a: Vector3, b: Vector3, bow: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) + bow * (4.0 * t * (1.0 - t))

## Where the weapon goes: built in the eye's frame, so that wherever he looks
## it is where the eye expects it.
func _place_weapon(delta: float, look: float, moving: bool, speed: float) -> void:
	var inv := global_transform.affine_inverse()
	var eye: Vector3 = _eye_s
	var hand: bool = gun.get("hand", false)
	var sight: float = gun.get("sight", 0.08)
	var hip := Vector3(0.09, -0.15, -0.36) if hand else Vector3(0.125, -0.150, -0.25)
	var ads := Vector3(0.0, -sight, -0.40) if hand else Vector3(0.0, -sight, -0.235)
	# A long gun with a stock is placed by its butt, not by its receiver: the
	# butt goes into the pocket of the shoulder, at the front of the chest, and
	# the rest of the weapon is wherever that puts it. Placed a fixed distance
	# ahead of the eye, every stock longer than a carbine's went through the
	# shoulder and out of the back, and in first person ended in the lens.
	var butt: float = (0.09 + float(gun.get("stock", 0.0))) if not hand else 0.0
	if float(gun.get("stock", 0.0)) > 0.0:
		hip.z = BUTT_HIP - butt
		ads.z = BUTT_ADS - butt
	# and on the sights, nothing that is at the height of the eye comes back
	# into it: the weapon goes forward, along the line, until it is clear
	if _rear_high > -INF:
		ads.z = minf(ads.z, -EYE_RELIEF - _rear_high)
	var low := Vector3(0.10, -0.42, -0.22) if hand else Vector3(0.03, -0.37, -0.20)
	# propped on the elbows: the weapon is up at the eye, not down at a
	# hip he is lying on, or the muzzle is in the dirt
	var down: float = prone_amount()
	hip.y = lerpf(hip.y, -0.09, down)
	low.y = lerpf(low.y, -0.12, down)
	var a: float = clampf(in_ads, 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)
	var r: float = _ready_s
	var off: Vector3 = low.lerp(hip.lerp(ads, a), r)
	var yaw_r: float = (0.0 if hand else 0.70) * (1.0 - r)
	var pitch_r: float = (-0.95 if hand else -0.62) * (1.0 - r)
	var roll_r := 0.0
	var loose: float = 1.0 - 0.8 * a
	# On a glass sight the scope is a few centimetres from the eye, and a
	# millimetre of bob there is a degree of the body of the scope swimming
	# about the view. The cheek is down on the comb: the weapon and the head
	# move as one, and what wanders is the view itself (`Walker._steady`).
	var held_k: float = 1.0 - a if gun.get("scope", false) else 1.0
	loose *= held_k
	# the weapon has weight: it trails the view as it turns
	_sway = _sway.lerp(Vector2(clampf(in_turn.x, -6.0, 6.0), clampf(in_turn.y, -6.0, 6.0)),
		_k(delta, 9.0))
	# On the sights the weapon may move but not turn away from the eye: any
	# rotation there points the sight picture somewhere other than where the
	# rounds are going, which is the centre of the view.
	var turn: float = loose * (1.0 - a)
	off.x += _sway.x * 0.010 * loose
	off.y += _sway.y * 0.008 * loose
	yaw_r += _sway.x * 0.018 * turn
	pitch_r -= _sway.y * 0.014 * turn
	roll_r += _sway.x * 0.020 * loose
	# and it rides the stride
	if moving and in_air == 0:
		var amp: float = (0.013 if speed > 6.2 else 0.006) * loose
		off.y -= absf(sin(_gait_ph)) * amp
		off.x += sin(_gait_ph) * amp * 0.7
		roll_r += sin(_gait_ph) * amp * 1.4
	_breath += delta
	off.y += sin(_breath * 1.7) * 0.0022 * (1.0 - 0.5 * a) * held_k
	off.x += sin(_breath * 1.1) * 0.0014 * (1.0 - 0.5 * a) * held_k
	# recoil: back into the shoulder, muzzle up
	_kick = lerpf(_kick, 0.0, _k(delta, 15.0))
	# Aimed, the climb is the view's (the owner lifts it with the recoil) and
	# the weapon goes with it; the muzzle flipping on its own here put the
	# sights a degree or more off the rounds through every burst -- six or
	# seven on a pistol.
	off.z += _kick * (0.030 if not hand else 0.022)
	pitch_r += _kick * (0.035 if not hand else 0.16) * (1.0 - a)
	off.y += _kick * 0.004 * (1.0 - a)
	# a hit throws the weapon with the chest it is held against
	if _fl != Vector3.ZERO:
		pitch_r += _fl.x * 0.9
		yaw_r += _fl.y * 0.8
		roll_r += _fl.z * 0.7
		off += Vector3(-_fl.z * 0.40 + _flp.x, _flp.y - absf(_fl.x) * 0.05, _fl.x * 0.30 + _flp.z)
	# reloading: the weapon rolls over and tips up so the magazine well is
	# where the other hand can get at it
	if in_reload >= 0.0:
		var dip: float = sin(clampf(in_reload, 0.0, 1.0) * PI)
		dip = pow(dip, 0.6)
		off += Vector3(-0.03, -0.055, 0.02) * dip
		roll_r -= 0.55 * dip
		pitch_r += 0.30 * dip
		yaw_r += 0.18 * dip
	# coming up out of the holster or off the sling
	_draw = move_toward(_draw, 0.0, delta * 3.2)
	var dr: float = _draw * _draw
	off.y -= 0.26 * dr
	pitch_r -= 0.9 * dr

	# up against a wall: muzzle to the sky, weapon drawn in to the chest
	var bl: float = in_block * in_block * (3.0 - 2.0 * in_block)
	off += Vector3(-0.02, -0.10, 0.10) * bl
	pitch_r += 1.15 * bl

	# Carried low at a run it is held across the body, not pointed where he is
	# looking: tipping it with the view swung the butt up over the shoulder and
	# through his back whenever he looked down mid-sprint.
	# Off the sights it follows the view down only so far: a rifle held at the
	# hip and pointed at his boots has its butt behind his shoulder.
	var held: float = lerpf(maxf(look, -0.75), look, a)
	var aim := Basis(Vector3.BACK, -in_lean * 0.10) \
		* Basis(Vector3.RIGHT, held * lerpf(0.25, 1.0, r))
	var wb: Basis = aim * Basis(Vector3.UP, yaw_r) * Basis(Vector3.RIGHT, pitch_r) \
		* Basis(Vector3.BACK, roll_r)
	var at: Vector3 = eye + aim * off
	# Arms are only so long. If the trigger hand cannot get there the weapon
	# comes to the hand, not the other way about -- otherwise looking straight
	# up leaves a rifle floating a hand's breadth beyond the fingers.
	# Where the shoulders are on average, not where this instant of the
	# stride has thrown them. They move with every step, so a weapon pulled in
	# to suit them exactly brings the stride into the sights by another road.
	var ks: float = _k(delta, 3.0)
	if _sh_r == Vector3.INF:
		ks = 1.0
		_sh_r = Vector3.ZERO
		_sh_l = Vector3.ZERO
	arm_l.position = SHOULDER_L + PROTRACT * _protract
	_sh_r = _sh_r.lerp(inv * arm_r.global_position, ks)
	_sh_l = _sh_l.lerp(inv * arm_l.global_position, ks)
	var sh_r: Vector3 = _sh_r
	var v: Vector3 = at + wb * Firearm.GRIP_R - sh_r
	var reach: float = ARM_1 + ARM_2 - 0.035
	var pull := Vector3.ZERO
	if v.length() > reach:
		pull = v.normalized() * (v.length() - reach)
	var sh_l: Vector3 = _sh_l
	# The support hand comes back along the fore-end before the weapon comes
	# back toward the body: pulling the weapon in put the butt into the chest.
	_grip_slide = 0.0
	var v2: Vector3 = at - pull + wb * _grip_l() - sh_l
	# (not off a fore grip, which is bolted where it is, nor off a pump,
	# which is what the hand is there to work)
	if v2.length() > reach and not hand and not gun.has("foregrip") \
			and not Firearm.is_shotgun(gun):
		var along: Vector3 = wb * Vector3.BACK
		var need: float = v2.length() - reach
		# how far back along the weapon closes that gap, roughly
		var k: float = maxf(-v2.normalized().dot(along), 0.35)
		_grip_slide = minf(need / k, GRIP_SLIDE_MAX)
		v2 = at - pull + wb * _grip_l() - sh_l
	if v2.length() > reach and in_reload < 0.0:
		pull += v2.normalized() * (v2.length() - reach) * 0.85
	# On the sights the weapon stays on the line of sight whatever the arms
	# would like: pulled toward the shoulders it went off the eye by five or
	# six centimetres looking up, and back toward the lens. The hands stretch
	# the last bit instead.
	pull *= 1.0 - a
	_pull = pull
	var placed: Vector3 = at - _pull
	if not hand and float(gun.get("stock", 0.0)) > 0.0:
		# Against where the chest is on average, not where this instant of
		# the stride has put it: measured against the swaying chest, the
		# weapon was shoved along its line and back with every step, and on
		# the sights it pumped toward the eye and away by ten centimetres.
		var chest_now: Transform3D = inv * torso.global_transform
		if _chest_s == Transform3D():
			_chest_s = chest_now
		else:
			var kc: float = _k(delta, 1.5)
			_chest_s = Transform3D(
				_chest_s.basis.orthonormalized().slerp(chest_now.basis.orthonormalized(), kc),
				_chest_s.origin.lerp(chest_now.origin, kc))
		placed += _clear_of_chest(_chest_s, placed, wb, butt)
	# The wander is the man's whole aim drifting -- head, cheek and weapon
	# together. It moved the view and left the weapon behind, so on the sights
	# the scope swam about the view by the wander's whole size (twenty pixels
	# and more on a scope at the eye) and a dot drifted off its own aim point.
	if a > 0.0 and in_sway != Vector2.ZERO:
		var rs := Basis(Vector3.UP, in_sway.x * a) * Basis(Vector3.RIGHT, in_sway.y * a)
		placed = eye + rs * (placed - eye)
		wb = rs * wb
	weapon_mount.transform = Transform3D(wb, placed)

## Out of the chest. Whatever the pose has done -- carried low across him at a
## run, the view tipped down so the weapon swings in under the chin, the chest
## leaning into a stride, the arms too short and pulling it in -- the stock
## does not go into the body: the weapon slides forward along its own line
## until it is clear, which moves it without pointing it anywhere else.
## How far forward along its own line the weapon has to go, from `at` with
## basis `wb` (both in the body's frame), for no point of its stock to be inside
## the chest. `chest` is the torso joint in the body's frame.
## The trunk and the plate carrier, as a box in the torso's frame: across, up
## from the joint, and how far in front of it the front of the chest is.
const CHEST_HALF := 0.22
const CHEST_TOP := 0.52
const CHEST_FRONT := -0.155
func _clear_of_chest(chest: Transform3D, at: Vector3, wb: Basis, butt: float) -> Vector3:
	var to_t: Transform3D = chest.affine_inverse()
	var fwd: Vector3 = (wb * Vector3.FORWARD).normalized()
	# the chest's own forward, in the body's frame: what "in front" means
	var out_t: Vector3 = (to_t.basis * fwd)
	var gain: float = -out_t.z
	# How far in, with soft edges. A box with hard sides made the answer jump:
	# a point of the stock just off the side of the chest counted for nothing,
	# the push for some other point brought it round in front, and the next
	# frame it counted in full -- the weapon pumped toward the eye and away.
	var need := 0.0
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var q: Vector3 = to_t * (at + wb * Vector3(0.0, -0.03, butt * f))
		# full strength anywhere over the chest, fading only outside it
		var wx: float = 1.0 - smoothstep(CHEST_HALF, CHEST_HALF + 0.10, absf(q.x))
		var wy: float = smoothstep(-0.20, -0.10, q.y) \
			* (1.0 - smoothstep(CHEST_TOP, CHEST_TOP + 0.10, q.y))
		need = maxf(need, (q.z - CHEST_FRONT) * wx * wy)
	if need <= 0.0:
		return Vector3.ZERO
	# Along its own line while that line has some way out of the chest in it.
	# Pointed at the ground across him -- carried at a run and looking down --
	# it has next to none, and the weapon is not being aimed anyway: it comes
	# straight out from the chest instead. Blended, not switched.
	var t: float = smoothstep(0.2, 0.45, gain)
	return fwd * (need / maxf(gain, 0.2)) * t \
		+ chest.basis.orthonormalized() * Vector3(0.0, 0.0, -need) * (1.0 - t)

func _grip_l() -> Vector3:
	return gun.get("grip_l", Vector3(0.0, -0.05, -0.22)) + Vector3(0.0, 0.0, _grip_slide + _pump_back())

## The pump's part, and how far back it is.
var _pump_n: Node3D = null
const PUMP_STROKE := 0.085
func _pump_back() -> float:
	if in_pump < 0.0 or not is_instance_valid(_pump_n):
		return 0.0
	return PUMP_STROKE * sin(PI * clampf(in_pump, 0.0, 1.0))

## The charging handle, for the pull at the end of a reload from empty: on
## the top at the back of an AR, the left side of a SCAR, and the bolt carrier
## on the right of an AK. Where it is, which way the hand's palm faces to take
## it, and where the elbow goes to get there. The hand went to the handle
## itself, centre of the fist on it, and the AK's is on the far side of the
## receiver from the support hand: the arm went through the weapon to reach it.
func _charge_at() -> Vector3:
	match String(gun.get("id", "")):
		"ak":
			return Vector3(0.034, 0.012, -0.05)
		"scar":
			return Vector3(-0.040, 0.014, -0.17)
		_:
			return Vector3(0.0, 0.030, 0.105)

## [palm faces (weapon frame), grip axis, grip radius, elbow pole (torso)]
func _charge_grip() -> Array:
	match String(gun.get("id", "")):
		"ak":
			# over the top, fingers down onto the knob on the right
			return [Vector3(0.35, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), 0.010, Vector3(-0.7, 0.7, 0.3)]
		"scar":
			# from the left side, as the handle is
			return [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.010, Vector3(-1.0, -0.2, 0.3)]
		_:
			# from above, two fingers either side of the T and pulled back
			return [Vector3(0.0, -1.0, -0.5), Vector3(1.0, 0.0, 0.0), 0.008, Vector3(-0.8, 0.5, 0.3)]

## Both hands onto it. The support hand leaves the fore-end during a reload and
## goes to the magazine, to the pouch on his belt, and back.
func _hold_weapon() -> void:
	var to_torso := torso.global_transform.affine_inverse()
	var wm := weapon_mount.global_transform
	var gn: Transform3D = wm * gun_node.transform if is_instance_valid(gun_node) else wm
	var gb: Basis = gn.basis.orthonormalized()
	if is_instance_valid(_pump_n):
		_pump_n.position = Vector3(0.0, 0.0, _pump_back())
	_two_bone(arm_r, fore_r, to_torso * (wm * Firearm.GRIP_R), ARM_1, ARM_2,
		Vector3(0.55, -1.0, 0.35))
	var grip: Vector3 = to_torso * (wm * _grip_l())
	var pole := Vector3(-0.45, -1.0, 0.15)
	# what the support hand closes on through a reload: [point, axis, radius,
	# palm], all in the world, or empty for an open hand
	var hold: Array = []
	if in_reload >= 0.0:
		var p: float = clampf(in_reload, 0.0, 1.0)
		var to_gun: Transform3D = gn.affine_inverse()
		var fore: Vector3 = to_gun * (wm * _grip_l())
		var pouch: Vector3 = to_gun * (torso.global_transform * Vector3(-0.17, 0.04, -0.15))
		var r: Array = _reload_hand(p, fore, pouch)
		var at: Vector3 = r[0]
		if is_instance_valid(_mag):
			_mag.visible = r[1] != null
			_mag.position = r[1] if r[1] != null else Vector3.ZERO
		match String(r[2]):
			"mag":
				if gun.get("hand", false) or _mag_wide():
					# under the base of the grip (or of a box or a drum, too
					# wide to get the fingers round), palm up, pushing it home
					hold = [gn * at, gb * Vector3(0.0, 0.0, 1.0), 0.014, gb * Vector3(0.0, 1.0, 0.0)]
				else:
					# palm on the left side of it, fingers round the front
					var rad: float = clampf(minf(_mag_box.size.z, 0.07) * 0.5, 0.016, 0.034) \
						if _mag_box.size != Vector3.ZERO else 0.025
					hold = [gn * at, gb * Vector3(0.0, -1.0, 0.0), rad, gb * Vector3(1.0, 0.0, 0.0)]
			"shell":
				hold = [gn * at, gb * Vector3(0.0, 0.0, 1.0), 0.012, gb * Vector3(0.0, 1.0, 0.0)]
		var tgt: Vector3 = gn * at
		if not hold.is_empty():
			# the fist sits to the palm's side of what it holds, not in it
			tgt -= (hold[3] as Vector3).normalized() * (float(hold[2]) + FINGER_R) * 0.8
		grip = to_torso * tgt
	elif is_instance_valid(_mag):
		_mag.visible = true
		_mag.position = Vector3.ZERO
	# On a bipod a fifty is steadied from under the butt, not the fore-end:
	# the support hand goes back to the rear grip once the legs are down.
	if is_instance_valid(_bipod_n) and String(gun.get("id", "")) == "fifty" and in_reload < 0.0:
		var rear := Vector3(0.0, -0.10, 0.10 + float(gun.get("stock", 0.0)) - 0.09)
		grip = grip.lerp(to_torso * (wm * rear), smoothstep(0.75, 1.0, _bipod))
	# From empty, the fresh magazine in, the hand goes up to the charging
	# handle, pulls it back and lets it fly, then back to the fore-end.
	var charging := false
	if in_reload >= 0.72 and in_reload_empty and not gun.get("shells", false) \
			and not gun.get("hand", false):
		var q: float = (in_reload - 0.72) / 0.28
		var pull: float = 0.07 * smoothstep(0.40, 0.65, q) * (1.0 - smoothstep(0.72, 0.78, q))
		var cg: Array = _charge_grip()
		var handle_w: Vector3 = gn * (_charge_at() + Vector3(0.0, 0.0, pull))
		var palm: Vector3 = (gb * (cg[0] as Vector3)).normalized()
		var on: Vector3 = to_torso * (handle_w - palm * (float(cg[2]) + FINGER_R) * 0.8)
		var k: float = smoothstep(0.0, 0.32, q) * (1.0 - smoothstep(0.82, 1.0, q))
		# up and over, not straight through the receiver
		var lift: Vector3 = to_torso.basis * (gb * Vector3(-0.06, 0.07, 0.0)) * sin(PI * k) * 0.6
		grip = grip.lerp(on, k) + lift
		pole = pole.lerp(cg[3], smoothstep(0.0, 0.6, k))
		charging = k > 0.5
		if charging:
			hold = [handle_w, gb * (cg[1] as Vector3), float(cg[2]), palm]
	var bh: float = _bipod_hand()
	if bh > 0.0:
		grip = grip.lerp(to_torso * _bipod_grip(), bh)
	_two_bone(arm_l, fore_l, grip, ARM_1, ARM_2, pole)
	if bh > 0.5:
		# a hand round a leg, not holding the fore-end
		_relax_hand(_hand_l)
		_show_fingers(_hand_l, _hands_near() and visible)
		_hands_on_weapon_r(wm)
		return
	if in_reload >= 0.0 or charging:
		_hands_on_weapon_r(wm)
		if _hand_l.is_empty():
			return
		var near: bool = _hands_near() and visible
		_show_fingers(_hand_l, near)
		if hold.is_empty() or not near:
			_relax_hand(_hand_l)
		else:
			_grip_fingers(_hand_l, hold[0], hold[1], hold[2], hold[3], false)
		return
	_hands_on_weapon(wm, grip)

## Only the firing hand on the weapon.
func _hands_on_weapon_r(wm: Transform3D) -> void:
	if _hand_r.is_empty():
		return
	var near: bool = _hands_near() and visible
	_show_fingers(_hand_r, near)
	if near:
		var wb: Basis = wm.basis.orthonormalized()
		_grip_fingers(_hand_r, wm * Firearm.GRIP_R, wb * Vector3(0.0, -0.96, 0.27).normalized(),
			0.016, wb * Vector3(-1.0, 0.0, 0.0), true)

## The fingers round the pistol grip and the fore-end, while the weapon is in
## the hands and somebody is close enough to see them.
func _hands_on_weapon(wm: Transform3D, grip_l_t: Vector3) -> void:
	if _hand_r.is_empty():
		return
	var near: bool = _hands_near() and visible
	_show_fingers(_hand_r, near)
	_show_fingers(_hand_l, near)
	if not near:
		return
	var wb: Basis = wm.basis.orthonormalized()
	var hand_gun: bool = gun.get("hand", false)
	# the pistol grip raked back a little, its line up and down the weapon
	var grip_axis: Vector3 = wb * Vector3(0.0, -0.96, 0.27).normalized()
	_grip_fingers(_hand_r, wm * Firearm.GRIP_R, grip_axis, 0.016, wb * Vector3(-1.0, 0.0, 0.0),
		true)
	if in_reload >= 0.0:
		_relax_hand(_hand_l)
		return
	if hand_gun:
		# the support hand cups the firing hand
		_grip_fingers(_hand_l, wm * (Firearm.GRIP_R + Vector3(0.0, -0.01, 0.0)), grip_axis, 0.03,
			wb * Vector3(1.0, 0.0, 0.0), false)
		return
	if gun.has("foregrip"):
		# round the fore grip, up and down it, the palm on its left side
		_grip_fingers(_hand_l, torso.global_transform * grip_l_t, wb * Vector3(0.0, -1.0, 0.06),
			0.014, wb * Vector3(1.0, 0.0, 0.0), false)
		return
	# under the fore-end, along the barrel
	_grip_fingers(_hand_l, torso.global_transform * grip_l_t, wb * Vector3(0.0, 0.0, -1.0), 0.022,
		wb * Vector3(0.0, 1.0, 0.0), false)

## Two bone IK with a pole. `root` and `mid` are a limb modelled down its own
## -Y; `target` is in the root's parent space; `pole` says which way the joint
## in the middle should point, in that same space. Arms and legs both come
## through here -- the only difference between an elbow and a knee is the pole.
func _two_bone(root: Node3D, mid: Node3D, target: Vector3, l1: float, l2: float,
		pole: Vector3) -> void:
	var v: Vector3 = target - root.position
	var dist: float = v.length()
	if dist < 1e-4:
		return
	var dir: Vector3 = v / dist
	var d: float = clampf(dist, absf(l1 - l2) + 0.02, l1 + l2 - 0.003)
	var p: Vector3 = pole - dir * pole.dot(dir)
	if p.length() < 1e-3:
		p = Vector3.FORWARD - dir * Vector3.FORWARD.dot(dir)
	if p.length() < 1e-3:
		p = Vector3.RIGHT
	p = p.normalized()
	var ca: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sa: float = sqrt(1.0 - ca * ca)
	var upper: Vector3 = dir * ca + p * sa
	var joint: Vector3 = root.position + upper * l1
	var lower: Vector3 = (root.position + dir * d - joint).normalized()
	var x_axis: Vector3 = dir.cross(p).normalized()
	var y_axis: Vector3 = -upper
	var b := Basis(x_axis, y_axis, x_axis.cross(y_axis))
	root.transform.basis = b
	var ll: Vector3 = b.inverse() * lower
	mid.rotation = Vector3(atan2(-ll.z, -ll.y), 0.0, 0.0)

## How far each hand is from where it should be on the current weapon, and how
## far each foot is from the floor: what the rig is for, as numbers.
func rig_error() -> Dictionary:
	var out := {"hand_r": 0.0, "hand_l": 0.0, "foot_l": 0.0, "foot_r": 0.0}
	if has_gun():
		var wm := weapon_mount.global_transform
		out["hand_r"] = (fore_r.global_transform * Vector3(0, -ARM_2, 0)).distance_to(
			wm * Firearm.GRIP_R)
		out["hand_l"] = (fore_l.global_transform * Vector3(0, -ARM_2, 0)).distance_to(
			wm * _grip_l())
	# on a wall: how far each hand and foot is from the face it should be on
	if in_action in ["wall", "ladder"]:
		var fwd: Vector3 = -global_transform.basis.z
		out["hand_r"] = absf((fore_r.global_transform * Vector3(0, -ARM_2, 0) - in_point).dot(fwd))
		out["hand_l"] = absf((fore_l.global_transform * Vector3(0, -ARM_2, 0) - in_point).dot(fwd))
		out["foot_l"] = absf((foot_l.global_position - in_point).dot(fwd))
		out["foot_r"] = absf((foot_r.global_position - in_point).dot(fwd))
		return out
	for pair in [["foot_l", foot_l], ["foot_r", foot_r]]:
		var at: Vector3 = (pair[1] as Node3D).global_position
		out[pair[0]] = at.y - SOLE - (global_position.y + _floor_under(at))
	return out
