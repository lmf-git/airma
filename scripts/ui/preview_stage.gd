class_name PreviewStage
extends CanvasLayer
## The hangar's turntable, in a world of its own, drawn over the planet.
##
## It was a rig stood 256 m over the home airfield with a camera of its own:
## to show a model the hangar left the view of the planet from orbit, and the
## ground round the field had to be built and drawn to stand behind it. A
## ship was put on the same rig, ended up wherever the hangar's change of
## backdrop left it and was never seen. Here the model, a camera and a light
## live in a transparent viewport laid over the right of the screen, so the
## planet stays behind it and nothing in the world has to be ready to look at.

## Where the menu's panel ends on screen: the stage takes the rest.
const PANEL_RIGHT := 760.0

## The turntable: what is on show is a child of this, scaled to fit.
var turntable: Node3D
var cam: Camera3D
var _vp: SubViewport
var _rect: TextureRect

func _init() -> void:
	name = "PreviewStage"
	# under the menu, over the 3D world
	layer = 0
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	_vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(150.0), 0.0)
	fill.light_energy = 0.35
	_vp.add_child(fill)
	turntable = Node3D.new()
	turntable.name = "Turntable"
	turntable.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_vp.add_child(turntable)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.1
	cam.far = 500.0
	_vp.add_child(cam)
	frame()
	_rect = TextureRect.new()
	_rect.texture = _vp.get_texture()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_rect)

## The camera on the turntable: a three-quarter view from a little above.
func frame(from := Vector3(30.0, 5.5, -30.0), at := Vector3.ZERO) -> void:
	# as a transform, not `look_at`: this runs before the stage is in the
	# tree, where `look_at` does nothing and the camera faced away
	cam.transform = Transform3D(Basis(), from).looking_at(at, Vector3.UP)

func _process(_dt: float) -> void:
	var on_show: bool = turntable.visible
	_rect.visible = on_show
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on_show \
		else SubViewport.UPDATE_DISABLED
	if not on_show:
		return
	# a ship or a tank on the turntable brings cameras of its own
	if not cam.current:
		cam.current = true
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var left: float = minf(PANEL_RIGHT, vs.x * 0.5)
	var want := Vector2(maxf(vs.x - left, 64.0), maxf(vs.y, 64.0))
	_rect.position = Vector2(left, 0.0)
	_rect.size = want
	var px := Vector2i(int(want.x), int(want.y))
	if _vp.size != px:
		_vp.size = px
