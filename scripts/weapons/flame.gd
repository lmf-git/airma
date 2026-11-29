class_name Flame
extends Node3D
## A flamethrower's jet. While the trigger is held (`Firearm.fire` with a
## "flame" weapon, every puff) one stream hangs off the nozzle: a tube that
## opens out from a finger's width at the nozzle to a metre across where the
## fuel comes down, sagging under its own weight, drawn by a shader as fire
## running along it -- white at the nozzle, orange, then red and broken up
## into tongues at the end. It reaches as far as the first wall or the
## ground, and stops there.
##
## It was a burst of the ground fire's particles each puff: soft balls a
## metre or more across that drifted straight up, nothing coming out of the
## barrel at all.
##
## On the machine that fired it, the cone in front of the nozzle burns
## whoever is in it, and the ground where it comes down catches -- the white
## phosphorus streak's fire (`NapalmStrike`), lit at one spot for a few
## seconds.

## How far the jet reaches, how wide it opens, and what it does a second.
const REACH := 15.0
const SPREAD := deg_to_rad(8.0)
const DPS := 85.0
## How far the stream sags at full reach, and how wide it is at either end.
const SAG := 0.9
const R_NOZZLE := 0.035
const R_END := 0.55
## The ground fire it leaves: how long it burns, how often one is lit, and
## how many may burn at once over the whole world.
const PATCH_BURN := 7.0
const PATCH_EVERY := 0.45
const PATCH_MAX := 10
## How long a stream lives after its last puff: the trigger let go.
const HOLD := 0.14

static var _patches := 0
static var _last_patch := {}
static var _last_sound := {}
## shooter -> its stream, while one is burning
static var _streams := {}
static var _mesh: ArrayMesh = null
static var _shader: Shader = null

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _left := 0.0
var _on := 0.0
var _reach := REACH
var _key := 0

## One puff, from `muzzle` along `dir`. `hurt` is false for a copy of
## somebody else's (`NetLink.net_foot_shot`): it is only seen.
static func spray(world: Node, shooter: Node, team: int, muzzle: Vector3, dir: Vector3,
		dt: float, hurt: bool) -> void:
	if world == null or not world.is_inside_tree():
		return
	var key: int = shooter.get_instance_id() if is_instance_valid(shooter) else 0
	var reach: float = reach_of(muzzle, dir)
	var s: Flame = null
	var sv: Variant = _streams.get(key)
	if is_instance_valid(sv):
		s = sv as Flame
	if s == null:
		s = Flame.new()
		s._key = key
		world.add_child(s)
		_streams[key] = s
	s._aim(muzzle, dir, reach)
	# the roar of it, a few times a second rather than every puff
	var now: float = Time.get_ticks_msec() * 0.001
	if now - float(_last_sound.get(key, -9.0)) > 0.28:
		_last_sound[key] = now
		Sfx.play_at(world, "launch", muzzle, -9.0, randf_range(0.55, 0.7), 140.0)
	if not hurt:
		return
	var tip: Vector3 = muzzle + dir * reach + Vector3(0.0, -SAG * pow(reach / REACH, 2.0), 0.0)
	var by: Node = shooter if is_instance_valid(shooter) else null
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	var done: Dictionary = {}
	for grp in ["infantry", "hittable"]:
		for n in world.get_tree().get_nodes_in_group(grp):
			if done.has(n) or not is_instance_valid(n) or n == shooter or not (n is Node3D) \
					or not n.has_method("take_hit"):
				continue
			done[n] = true
			if n.has_method("is_alive") and not n.is_alive():
				continue
			if team >= 0 and ("team" in n) and int(n.get("team")) == team:
				continue
			var at: Vector3 = (n as Node3D).global_position
			if grp == "infantry":
				at += Vector3(0.0, 1.0, 0.0)
			var along: float = (at - muzzle).dot(dir)
			if along < 0.0 or along > reach + 0.6:
				continue
			var off: float = (at - (muzzle + dir * along)).length()
			if off > 0.5 + along * tan(SPREAD):
				continue
			# a vehicle or a drum takes the heat, not the full burn
			var k2: float = 1.0 if grp == "infantry" else 0.25
			n.take_hit(DPS * dt * k2, by)
			if n.has_method("blind"):
				n.blind(0.4)
	KillFeed.cause = was_cause
	# and the ground where it comes down catches
	var t_last: float = float(_last_patch.get(key, -9.0))
	if now - t_last > PATCH_EVERY and _patches < PATCH_MAX and reach > 2.0:
		_last_patch[key] = now
		var spot := Vector3(tip.x, Sim.height_at(tip.x, tip.z), tip.z)
		var fire := NapalmStrike.new()
		fire.from = spot
		fire.to = spot
		fire.delay = 0.0
		fire.burn = PATCH_BURN
		fire.quiet = true
		fire.owner_node = by
		fire.tree_exited.connect(func() -> void: _patches -= 1)
		_patches += 1
		world.add_child(fire)

## How far the jet gets from `muzzle` along `dir` before a wall or the ground.
static func reach_of(muzzle: Vector3, dir: Vector3) -> float:
	var reach: float = REACH * minf(Obstacles.segment(muzzle, muzzle + dir * REACH), 1.0)
	# walked out along the sagging line to where it meets the ground
	var steps := 12
	for i in range(1, steps + 1):
		var d: float = reach * float(i) / float(steps)
		var p: Vector3 = muzzle + dir * d + Vector3(0.0, -SAG * pow(d / REACH, 2.0), 0.0)
		if p.y < Sim.height_at(p.x, p.z):
			return maxf(d - reach / float(steps) * 0.5, 0.5)
	return maxf(reach, 0.5)

func _ready() -> void:
	if _mesh == null:
		_mesh = _build_mesh()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("seed", randf() * 10.0)
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# it is long and thin and moves every frame: never culled by its own box
	_mi.extra_cull_margin = 4.0
	add_child(_mi)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.20)
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	add_child(_light)

func _exit_tree() -> void:
	if _streams.get(_key) == self:
		_streams.erase(_key)

func _aim(muzzle: Vector3, dir: Vector3, reach: float) -> void:
	_left = HOLD
	_reach = reach
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98
		else Vector3.RIGHT), muzzle)
	# the sag is straight down in the world, whichever way it is pointed
	var down_local: Vector3 = global_transform.basis.inverse() * Vector3.DOWN
	_mat.set_shader_parameter("reach", reach)
	_mat.set_shader_parameter("sag", SAG * pow(reach / REACH, 2.0))
	_mat.set_shader_parameter("down", down_local)

func _process(delta: float) -> void:
	_left -= delta
	# lit at once, dying away over a fifth of a second once let go
	_on = move_toward(_on, 1.0 if _left > 0.0 else 0.0, delta * (12.0 if _left > 0.0 else 5.0))
	_mat.set_shader_parameter("on", _on)
	var t: float = Time.get_ticks_msec() * 0.001
	_light.light_energy = _on * (2.4 + sin(t * 31.0) * 0.5 + sin(t * 17.0) * 0.4)
	_light.position = Vector3(0.0, 0.0, -_reach * 0.6)
	if _on <= 0.0 and _left < -0.3:
		queue_free()

## The tube, unit length down -Z: v runs 0 at the nozzle to 1 at the end, u
## round it. Its width and its sag are worked out in the shader.
static func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 24
	var segs := 10
	for i in rings:
		for k in segs:
			var corners := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			for c in corners:
				var v: float = float(c[0]) / float(rings)
				var u: float = float(c[1]) / float(segs)
				var a: float = TAU * u
				var n := Vector3(cos(a), sin(a), 0.0)
				st.set_normal(n)
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(n.x, n.y, -v))
	return st.commit()

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float reach = 15.0;
uniform float sag = 0.9;
uniform vec3 down = vec3(0.0, -1.0, 0.0);
uniform float on = 1.0;
uniform float seed = 0.0;
uniform float r_nozzle = 0.035;
uniform float r_end = 0.55;
varying float along;
varying vec3 axis_v;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	along = UV.y;
	// which way the stream runs, as the camera sees it
	axis_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	float v = UV.y;
	// it opens out fast past the nozzle, then spreads more slowly
	float r = mix(r_nozzle, r_end, pow(v, 0.7));
	// and it billows: the edge breathes along its length
	float ang = UV.x * 6.2831853;
	r *= 0.8 + 0.35 * noise(vec2(v * 9.0 - TIME * 7.0 + seed + sin(ang), cos(ang) * 1.2));
	vec3 p = vec3(VERTEX.xy * r, VERTEX.z * reach);
	p += down * sag * v * v;
	VERTEX = p;
}

void fragment() {
	float v = along;
	// tongues of flame running down the stream, faster than the eye follows
	// round the tube by its angle, so it has no seam where it closes
	float ang = UV.x * 6.2831853;
	vec2 q = vec2(v * reach * 1.3 - TIME * 18.0 + seed + sin(ang) * 1.3, cos(ang) * 1.3);
	float n = noise(q) * 0.6 + noise(q * 2.3 + 3.1) * 0.4;
	n = clamp((n - 0.25) * 1.6, 0.0, 1.0);
	// The soft edge: the tube is seen through its middle, not its rim. Looked
	// at down its own length -- from behind the man firing it -- every face
	// is edge on, and it vanished; it is solid fire end-on instead.
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float end_on = abs(dot(axis_v, normalize(VIEW)));
	float body = max(pow(face, 1.2), smoothstep(0.55, 0.95, end_on) * 0.8);
	// nozzle white-hot and thin, orange in the middle, red, then sooty
	vec3 hot = vec3(1.0, 0.92, 0.62);
	vec3 mid = vec3(1.0, 0.45, 0.06);
	vec3 red = vec3(0.80, 0.14, 0.02);
	vec3 soot = vec3(0.16, 0.10, 0.08);
	vec3 col = mix(hot, mid, smoothstep(0.0, 0.30, v));
	col = mix(col, red, smoothstep(0.45, 0.85, v));
	// the tongues are the bright part, what is between them darker
	col *= 0.65 + 0.7 * n;
	col = mix(col, soot, smoothstep(0.80, 1.0, v) * (1.0 - n));
	float torn = smoothstep(0.08, 0.80, v);
	float a = body * mix(1.0, smoothstep(0.15 + 0.35 * torn, 0.75, n), torn);
	a *= smoothstep(0.0, 0.03, v) * (1.0 - smoothstep(0.86, 1.0, v));
	ALBEDO = col;
	ALPHA = clamp(a * on * 0.85, 0.0, 1.0);
}
"""
