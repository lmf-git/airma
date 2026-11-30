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

## The rifle as the eye sees it on the sights: a copy drawn in a world of its
## own, at its origin.
##
## The real one is out where the man is, kilometres from the origin, and
## positions there are float32: they come in steps of about half a millimetre
## (at 4.7 km, 0.49 mm). Six centimetres from the eye a half-millimetre step
## is half a degree -- the scope's body shivered by seven pixels at a time
## standing still, breath held and all, which is nothing moving at all, only
## the numbers. Here it is placed against the eye from the body's own small
## numbers (`Walker.view_local`, the mount and the gun's own transforms), so
## the steps are thousandths of a millimetre.
var _gvp: SubViewport
var _gcam: Camera3D
var _gsun: DirectionalLight3D
var _genv: Environment
var _gtex: TextureRect
var _copy: Node3D = null
var _copy_of: Node3D = null
var _src_nodes: Array = []
var _dst_nodes: Array = []
var _hidden: Array = []
var _sun: DirectionalLight3D = null
var _shade := 1.0
## the real rifle goes on this layer while the copy is up, and no camera of
## the man's sees it
const HIDE_LAYER := 1 << 19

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

	_cam.cull_mask &= ~HIDE_LAYER
	if is_instance_valid(w.cam):
		w.cam.cull_mask &= ~HIDE_LAYER

	_gvp = SubViewport.new()
	_gvp.own_world_3d = true
	_gvp.world_3d = World3D.new()
	_gvp.transparent_bg = true
	_gvp.handle_input_locally = false
	_gvp.gui_disable_input = true
	_gvp.msaa_3d = Viewport.MSAA_4X
	_gvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_gvp)
	_genv = Environment.new()
	_genv.background_mode = Environment.BG_CLEAR_COLOR
	_genv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_genv.tonemap_mode = Environment.TONE_MAPPER_ACES
	_genv.tonemap_white = 3.0
	_gvp.world_3d.environment = _genv
	_gcam = Camera3D.new()
	_gcam.near = 0.005
	_gcam.far = 20.0
	_gvp.add_child(_gcam)
	_gcam.current = true
	_gsun = DirectionalLight3D.new()
	_gsun.shadow_enabled = false
	_gvp.add_child(_gsun)

	_layer = CanvasLayer.new()
	# under the interface (layer 1), where the night-vision and water
	# effects read the screen from
	_layer.layer = 0
	add_child(_layer)
	_gtex = TextureRect.new()
	_gtex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gtex.texture = _gvp.get_texture()
	_gtex.visible = false
	_layer.add_child(_gtex)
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
	_show_real(true)
	if _gtex.visible:
		_gtex.visible = false
	if _gvp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_gvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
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
	# the rifle against the eye, from small numbers only
	var rel: Transform3D = w.view_local.affine_inverse() * body.transform \
		* body.weapon_mount.transform * body.gun_node.transform
	var cbasis: Basis = cam.global_basis.orthonormalized()
	var gx := Transform3D(cbasis, Vector3.ZERO) * rel
	var ep: Dictionary = GunModel.eyepiece(g)
	var sy: float = float(g["sight"])
	var r: float = float(ep["r"])
	var z: float = float(ep["z"]) + 0.0012
	var cpos: Vector3 = cam.global_position
	var fwd: Vector3 = -cbasis.z
	var gfwd: Vector3 = (-gx.basis.z).normalized()
	var glass: Vector3 = gx * Vector3(0.0, sy, z)
	if gfwd.dot(fwd) < 0.8 or glass.dot(fwd) < 0.004:
		_hide()
		return
	var vps: Vector2 = get_viewport().get_visible_rect().size
	_gun_copy(gx, cam, vps)
	cam = _gcam
	# The middle of the picture is the middle of the view: where the rounds
	# go (`WalkerArms` lays them down the line of sight). It was where the
	# rifle model pointed, and the rifle trails the view by a few pixels as
	# the aim wanders -- which the scope's power multiplied into a shake, and
	# which put the reticle as much as five mil off the strike.
	var axis_s: Vector2 = vps * 0.5
	var lens_c: Vector2 = cam.unproject_position(glass)
	var reach := 0.0
	var lens_r := 0.0
	for i in RIM:
		var t: float = TAU * float(i) / float(RIM)
		var q: Vector3 = gx * Vector3(cos(t) * r, sy + sin(t) * r, z)
		if cam.is_position_behind(q):
			_hide()
			return
		var sp: Vector2 = cam.unproject_position(q)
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
		cpos + fwd * maxf((gx * Vector3(0.0, sy, float(ep["front"]))).dot(fwd), 0.1))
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

## The copy of the rifle, posed where the real one is against the eye and lit
## as the real one would be, and the real one put out of the view's sight.
func _gun_copy(gx: Transform3D, cam: Camera3D, vps: Vector2) -> void:
	var real: Node3D = w.body.gun_node
	if _copy_of != real or not is_instance_valid(_copy):
		if is_instance_valid(_copy):
			_copy.queue_free()
		_show_real(true)
		_copy = real.duplicate() as Node3D
		_copy_of = real
		_gvp.add_child(_copy)
		_src_nodes = real.find_children("*", "Node3D", true, false)
		_dst_nodes = _copy.find_children("*", "Node3D", true, false)
	# legs, magazine, pump: whatever has moved on the real one
	if _src_nodes.size() == _dst_nodes.size():
		for i in _src_nodes.size():
			var a: Node3D = _src_nodes[i]
			var b: Node3D = _dst_nodes[i]
			if is_instance_valid(a) and is_instance_valid(b):
				b.transform = a.transform
				b.visible = a.visible
	_copy.global_transform = gx
	_gcam.global_transform = Transform3D(cam.global_basis.orthonormalized(), Vector3.ZERO)
	_gcam.fov = cam.fov
	if _gvp.size != Vector2i(vps):
		_gvp.size = Vector2i(vps)
	# the light: the sun's own, unless the man is in the shade of something
	if not is_instance_valid(_sun):
		_sun = null
		for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			if (l as Node3D).get_world_3d() == get_viewport().world_3d:
				_sun = l as DirectionalLight3D
				break
	var lit := 1.0
	if _sun != null:
		_gsun.global_basis = _sun.global_basis
		_gsun.light_color = _sun.light_color
		var eye: Vector3 = cam.global_position
		var to_sun: Vector3 = _sun.global_basis.z.normalized()
		lit = 1.0 if Obstacles.segment(eye, eye + to_sun * 120.0) >= 1.0 else 0.0
		_shade = lerpf(_shade, lit, 0.2)
		_gsun.light_energy = _sun.light_energy * _shade if _sun.visible else 0.0
	else:
		_gsun.light_energy = 0.0
	var env: Environment = get_viewport().world_3d.environment if get_viewport().world_3d != null else null
	if env != null:
		_genv.ambient_light_color = env.ambient_light_color
		_genv.ambient_light_energy = env.ambient_light_energy
	_gvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_gtex.size = vps
	_gtex.modulate.a = _alpha
	_gtex.visible = true
	# the real one fades out as the copy fades in: in the hand-over both are
	# in the same place to the half millimetre
	_show_real(_alpha < 0.5)

func _show_real(on: bool) -> void:
	if on:
		for m in _hidden:
			if is_instance_valid(m):
				(m as VisualInstance3D).layers = 1
		_hidden.clear()
		return
	if not _hidden.is_empty() or not is_instance_valid(_copy_of):
		return
	for m in _copy_of.find_children("*", "VisualInstance3D", true, false):
		(m as VisualInstance3D).layers = HIDE_LAYER
		_hidden.append(m)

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
