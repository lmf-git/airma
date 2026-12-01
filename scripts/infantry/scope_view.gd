class_name ScopeView
extends Node
## Looking through a glass sight: the scope on the rifle, and the magnified
## picture in its eyepiece.
##
## It used to be a black screen with a hole cut in it and the whole view
## zoomed behind the hole -- no scope, no rifle, no world round the edge of the
## glass. Now the view stays at the eye (`EYE_FOV`), the weapon stays in it,
## and a second camera looking down the scope's own axis draws into the
## eyepiece glass (`GunModel.eyepiece`), the reticle on it.
##
## The glass is a window, not a screen: a scope's eyepiece sends its picture to
## the eye at infinity, so the middle of the picture is wherever the scope
## points (the middle of the view, on the sights) and the rim of the glass only
## clips it. When the eyepiece moves off the eye -- the rifle swaying through a
## turn, coming up to the cheek -- the picture stays put and the glass moves
## over it, with the dark crescent of an eye out of the exit pupil.
##
## The picture is laid on in 2D, under the interface layer, over the glass's
## outline as the main camera sees it: drawn on a 3D surface it would go
## through the view's tone mapping a second time. Under the interface layer, so
## night vision and the water still see it.
##
## The magnification is the one the old zoom gave (`Walker.scope_fov`), worked
## against the main view's own field, so a target is the same size through the
## glass as it was before; aiming speed follows it (`Walker.look_fov`).

## The view's field while the eye is on a glass sight. Narrow enough that the
## eyepiece fills most of the screen, wide enough that the world round the
## scope is still there.
const EYE_FOV := 56.0
## How far behind the eyepiece the eye sits on the sights (`Walker._eye_relief_gap`).
const EYE_RELIEF := 0.062
const RIM := 40

var w: Walker
var _vp: SubViewport
var _cam: Camera3D
var _ret: Control
var _layer: CanvasLayer
var _lens: Control
var _mat: ShaderMaterial
var _poly := PackedVector2Array()
var _uv := PackedVector2Array()
var _outline := PackedVector2Array()
var _alpha := 0.0
## the reticle, in the picture's pixels
var _reticle := "cross"
var _unit := 1.0
var _rt := 100.0

## The rifle on the sights, drawn where it is against the eye to the hundredth
## of a millimetre.
##
## The man is kilometres from the origin, and positions out there are float32:
## they come in steps of about half a millimetre (at 4.7 km, 0.49 mm), and the
## GPU puts every vertex through world space at that grain. Six centimetres
## from the eye a half-millimetre step is half a degree -- the scope's body
## shivered by seven pixels at a time standing still, breath held, nothing
## moving at all but the rounding.
##
## So on the sights the rifle's own meshes skip the world: their material
## (`_lock_shader`) places each vertex straight into the view from a transform
## made of the body's own small numbers (`Walker.view_local`, the mount and the
## gun's own transforms). Everything else -- the lights, the sun and its
## shadows, the lamps in a room -- is the scene's own, so the rifle is lit like
## the hands holding it. It was a copy in a world of its own for a while, lit
## by a copy of the sun, and indoors it was lit like outdoors.
var _locked := {}
## the rifle's meshes are on this layer while they are locked: the scope's
## own camera must not see them, placed as they are against the main view
const LOCK_LAYER := 1 << 19

func _init(walker: Walker) -> void:
	w = walker

func _ready() -> void:
	name = "ScopeView"
	# after everything that moves the eye, the rifle and the camera's planes
	process_priority = 1001
	_vp = SubViewport.new()
	_vp.size = Vector2i(512, 512)
	_vp.transparent_bg = false
	_vp.own_world_3d = false
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.05
	_cam.far = 45000.0
	_vp.add_child(_cam)
	_cam.current = true
	_ret = Control.new()
	_ret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ret.draw.connect(_draw_reticle)
	_vp.add_child(_ret)

	_cam.cull_mask &= ~LOCK_LAYER

	_layer = CanvasLayer.new()
	# under the interface (layer 1), where the night-vision and water
	# effects read the screen from
	_layer.layer = 0
	add_child(_layer)
	_lens = Control.new()
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.visible = false
	_mat = ShaderMaterial.new()
	_mat.shader = _lens_shader()
	_lens.material = _mat
	_lens.draw.connect(_draw_lens)
	_layer.add_child(_lens)
	_poly.resize(RIM)
	_uv.resize(RIM)

static var _shader: Shader = null

static func _lens_shader() -> Shader:
	if _shader != null:
		return _shader
	_shader = Shader.new()
	_shader.code = """
shader_type canvas_item;
uniform vec2 lens_c;
uniform float lens_r = 100.0;
// where the bright part of the exit pupil sits, in lens radii from the middle
uniform vec2 pupil = vec2(0.0);
uniform float fade = 1.0;
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 p = (lp - lens_c) / lens_r;
	// the inside of the tube, darkening into the rim
	float rim = 1.0 - smoothstep(0.80, 1.0, length(p));
	// the eye off the exit pupil: a crescent of black on the far side
	float eye = 1.0 - smoothstep(0.70, 1.02, length(p - pupil));
	COLOR = vec4(c * rim * eye, fade);
}
"""
	return _shader

var _lens_r := 0.0
var _half := 0.0
var _lens_c := Vector2.ZERO
var _axis := Vector2.ZERO

## True while the magnified picture is on the glass.
func showing() -> bool:
	return _lens.visible and _alpha > 0.01

## Whether a point on the screen is behind the glass.
func covers(sp: Vector2) -> bool:
	return showing() and sp.distance_to(_lens_c) < _lens_r * 0.98

## Where a point in the world shows in the glass, on the screen; NAN off it.
func through(at: Vector3) -> Vector2:
	if not showing() or _cam.is_position_behind(at):
		return Vector2(NAN, NAN)
	var n: float = float(_vp.size.x)
	var sp: Vector2 = _axis + (_cam.unproject_position(at) - Vector2(n, n) * 0.5) * (_half / (n * 0.5))
	return sp if covers(sp) else Vector2(NAN, NAN)

func _hide() -> void:
	_lens_r = 0.0
	_half = 0.0
	_lock(false)
	if _lens.visible:
		_lens.visible = false
	_alpha = 0.0
	if _vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _process(_delta: float) -> void:
	var cam: Camera3D = w.cam
	if not is_instance_valid(cam) or not cam.current or w.third or w.dead \
			or w._bino > 0.3 or not w.body.has_gun():
		_hide()
		return
	var g: Dictionary = w.gun_spec()
	if not g.get("scope", false):
		_hide()
		return
	_alpha = smoothstep(0.55, 0.92, w._ads)
	if _alpha <= 0.01:
		_hide()
		return
	var body: Pilot = w.body
	# The rifle against the eye, in the view's own frame, from small numbers
	# only: x right, y up, -z ahead.
	var rel: Transform3D = w.view_local.affine_inverse() * body.transform \
		* body.weapon_mount.transform * body.gun_node.transform
	var ep: Dictionary = GunModel.eyepiece(g)
	var sy: float = float(g["sight"])
	var r: float = float(ep["r"])
	var z: float = float(ep["z"]) + 0.0012
	var cbasis: Basis = cam.global_basis.orthonormalized()
	var cpos: Vector3 = cam.global_position
	var fwd: Vector3 = -cbasis.z
	var glass: Vector3 = rel * Vector3(0.0, sy, z)
	if (-rel.basis.z).normalized().z > -0.8 or -glass.z < 0.004:
		_hide()
		return
	var vps: Vector2 = get_viewport().get_visible_rect().size
	_lock(true)
	_place_locked(rel)
	var f: float = vps.y * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	# The middle of the picture is the middle of the view: where the rounds
	# go (`WalkerArms` lays them down the line of sight). It was where the
	# rifle model pointed, and the rifle trails the view by a few pixels as
	# the aim wanders -- which the scope's power multiplied into a shake, and
	# which put the reticle as much as five mil off the strike.
	var axis_s: Vector2 = vps * 0.5
	var lens_c: Vector2 = _view_px(glass, vps, f)
	var reach := 0.0
	var lens_r := 0.0
	for i in RIM:
		var t: float = TAU * float(i) / float(RIM)
		var q: Vector3 = rel * Vector3(cos(t) * r, sy + sin(t) * r, z)
		if q.z > -0.002:
			_hide()
			return
		var sp: Vector2 = _view_px(q, vps, f)
		_poly[i] = sp
		reach = maxf(reach, sp.distance_to(axis_s))
		lens_r += sp.distance_to(lens_c) / float(RIM)
	if lens_r < 4.0 or not lens_c.is_finite():
		_hide()
		return
	# The picture's half-width on the screen, just past the glass's furthest
	# rim from the axis, and the field that puts it there at the scope's power.
	# Held steady: worked from the glass's own size, and only let out when
	# the glass wanders further off the middle than that covers. Following
	# the rim every frame changed the picture's field a little each frame.
	_lens_r = lens_r if _lens_r <= 0.0 else lerpf(_lens_r, lens_r, 0.1)
	_half = maxf(_lens_r * 1.3, _half * 0.98) if _half > 0.0 else _lens_r * 1.3
	_half = maxf(_half, reach * 1.03 + 2.0)
	var half: float = _half
	var zoom: float = w.scope_fov(g)
	var tan_s: float = half * tan(deg_to_rad(zoom * 0.5)) / (vps.y * 0.5)
	_cam.fov = clampf(rad_to_deg(2.0 * atan(tan_s)), 0.2, 150.0)
	for i in RIM:
		_uv[i] = Vector2(0.5, 0.5) + (_poly[i] - axis_s) / (2.0 * half)
	# one picture size for the whole of the climb onto the sights: a fresh
	# render target every frame of it is not cheap
	var n: int = clampi(int(snappedf(vps.y * 0.85, 64.0)), 256, 1280)
	if _vp.size.x != n:
		_vp.size = Vector2i(n, n)
		_ret.size = Vector2(n, n)
	# down the line of sight, from about where the objective is
	_cam.global_transform = Transform3D(cbasis,
		cpos + fwd * maxf(-(rel * Vector3(0.0, sy, float(ep["front"]))).z, 0.1))
	# the air and the cloud are carried round the view's own camera at a fifth
	# of its far plane: see as far as it does or draw neither (`SensorPod`)
	_cam.far = w.cam.far
	_cam.near = maxf(0.03, w.cam.far / 1.0e7)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var ks: float = float(n) * 0.5 / half
	_reticle = String(g.get("reticle", "cross"))
	_unit = ks * _lens_r / 500.0
	_rt = _lens_r * ks
	_ret.queue_redraw()

	_lens_c = lens_c
	_axis = axis_s
	_outline = _poly.duplicate()
	_outline.append(_poly[0])
	_lens.size = vps
	_mat.set_shader_parameter("lens_c", lens_c)
	_mat.set_shader_parameter("lens_r", lens_r)
	_mat.set_shader_parameter("pupil", ((lens_c - axis_s) / lens_r * 1.6).limit_length(1.2))
	_mat.set_shader_parameter("fade", _alpha)
	_lens.visible = true
	_lens.queue_redraw()

## A point in the view's frame on the screen, as the view's camera draws it.
static func _view_px(p: Vector3, vps: Vector2, f: float) -> Vector2:
	return vps * 0.5 + Vector2(p.x, -p.y) * (f / -p.z)

static var _lock_sh: Shader = null

## A plain lit surface that places its vertices in the view itself, from
## `eye_xf` (the mesh in the view's frame), instead of through the world.
static func _lock_shader() -> Shader:
	if _lock_sh != null:
		return _lock_sh
	_lock_sh = Shader.new()
	_lock_sh.code = """
shader_type spatial;
render_mode skip_vertex_transform;
uniform mat4 eye_xf;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_k = 0.0;

void vertex() {
	VERTEX = (eye_xf * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(eye_xf) * NORMAL);
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = emission.rgb * emission_k;
}
"""
	return _lock_sh

## Put the rifle's meshes on the locked material (or take them off it).
func _lock(on: bool) -> void:
	if not on:
		for m in _locked:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_override = null
				(m as MeshInstance3D).layers = 1
		_locked.clear()
		return
	var real: Node3D = w.body.gun_node
	if not _locked.is_empty():
		var any: Object = _locked.keys()[0]
		if is_instance_valid(any) and real.is_ancestor_of(any as Node):
			return
		_lock(false)
	for n in real.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = _lock_shader()
		if src != null:
			if src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				# lit from inside: the red dot
				m.set_shader_parameter("albedo", Color.BLACK)
				m.set_shader_parameter("emission", src.albedo_color)
				m.set_shader_parameter("emission_k", 1.0)
			else:
				m.set_shader_parameter("albedo", src.albedo_color)
				m.set_shader_parameter("roughness", src.roughness)
				m.set_shader_parameter("metallic", src.metallic)
				if src.emission_enabled:
					m.set_shader_parameter("emission", src.emission)
					m.set_shader_parameter("emission_k", src.emission_energy_multiplier)
		mi.material_override = m
		mi.layers = LOCK_LAYER
		_locked[mi] = m

## Each locked mesh's place in the view this frame.
func _place_locked(rel: Transform3D) -> void:
	var root: Node3D = w.body.gun_node
	for mi in _locked:
		if not is_instance_valid(mi):
			continue
		var t: Transform3D = (mi as Node3D).transform
		var p: Node = (mi as Node).get_parent()
		while p != null and p != root:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		(_locked[mi] as ShaderMaterial).set_shader_parameter("eye_xf", rel * t)

func _draw_lens() -> void:
	if _alpha <= 0.01:
		return
	_lens.draw_polygon(_poly, PackedColorArray([Color.WHITE]), _uv, _vp.get_texture())

## The reticle, in the middle of the picture: in its pixels, sized for a glass
## five hundred screen pixels across (what the old full-screen one was drawn for).
func _draw_reticle() -> void:
	var n: float = float(_vp.size.x)
	var c := Vector2(n, n) * 0.5
	var u: float = _unit
	var r: float = _rt
	var far: float = n * 0.5
	var ink := Color(0.03, 0.03, 0.03, 0.95)
	if _reticle == "ring":
		# a lit ring and a dot, and nothing else in the way
		var lit := Color(1.0, 0.18, 0.10, 0.9)
		_ret.draw_arc(c, 34.0 * u, 0, TAU, 48, lit, maxf(1.6 * u, 1.0), true)
		_ret.draw_circle(c, 2.0 * u, lit)
	elif _reticle == "chevron":
		# the prism's chevron, lit amber, on a post, with the drop below it
		var amb := Color(1.0, 0.62, 0.12, 0.95)
		_ret.draw_line(c + Vector2(-9, 9) * u, c, amb, maxf(2.2 * u, 1.0), true)
		_ret.draw_line(c, c + Vector2(9, 9) * u, amb, maxf(2.2 * u, 1.0), true)
		_ret.draw_line(c + Vector2(0, 14 * u), c + Vector2(0, r * 0.55), ink, maxf(1.6 * u, 1.0))
		for k in range(1, 5):
			var y: float = (14.0 + k * 18.0) * u
			var hw: float = (10.0 - k * 1.5) * u
			_ret.draw_line(c + Vector2(-hw, y), c + Vector2(hw, y), ink, maxf(1.2 * u, 1.0))
		_ret.draw_line(c + Vector2(-far, 0), c + Vector2(-r * 0.55, 0), ink, maxf(1.4 * u, 1.0))
		_ret.draw_line(c + Vector2(r * 0.55, 0), c + Vector2(far, 0), ink, maxf(1.4 * u, 1.0))
	else:
		_ret.draw_line(c + Vector2(-far, 0), c + Vector2(-14 * u, 0), ink, maxf(2.0 * u, 1.0))
		_ret.draw_line(c + Vector2(14 * u, 0), c + Vector2(far, 0), ink, maxf(2.0 * u, 1.0))
		_ret.draw_line(c + Vector2(0, 14 * u), c + Vector2(0, far), ink, maxf(2.0 * u, 1.0))
		_ret.draw_line(c + Vector2(0, -far), c + Vector2(0, -14 * u), ink, maxf(1.0 * u, 1.0))
		for k in range(1, 5):
			_ret.draw_line(c + Vector2(-5, k * 22.0) * u, c + Vector2(5, k * 22.0) * u, ink,
				maxf(1.0 * u, 1.0))
		_ret.draw_circle(c, maxf(1.4 * u, 1.0), Color(0.9, 0.1, 0.05, 0.9))
