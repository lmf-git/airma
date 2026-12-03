class_name CollapseDust
extends Node3D
## The cloud a storey coming down throws out: dust rolling out of every side of
## the building at the height it fell to and along the street at its foot,
## swelling for a few seconds, hanging, and settling. While it is thick nobody
## sees through it (`SmokeScreen.clouds`), as nobody does through the real one.
##
## The building's dust was the half-second ball a shell bursts with: a storey
## dropped onto the one under it with no more to show for it than a grenade.

## Puffs alive anywhere, all clouds together: a block coming down a storey at
## a time throws a cloud for each, and they would otherwise pile up.
const BUDGET := 240
static var _alive := 0
static var _mat: StandardMaterial3D = null
static var _mesh: SphereMesh = null

const GROW := 2.6
const HOLD := 9.0
const THIN := 5.0

## [node, velocity, full size]
var _puffs: Array = []
var _t := 0.0
var _sight: Array = []

## A cloud for a building of `half` (x, z) in the frame `xf`, from storey
## height `lo` to `hi` above the frame's origin, `strength` 0..1.
static func burst(world: Node, xf: Transform3D, half: Vector2, lo: float, hi: float,
		strength := 1.0) -> void:
	if world == null or _alive >= BUDGET:
		return
	var d := CollapseDust.new()
	world.add_child(d)
	d._make(xf, half, lo, hi, clampf(strength, 0.2, 1.0))

func _make(xf: Transform3D, half: Vector2, lo: float, hi: float, strength: float) -> void:
	if _mat == null:
		# as the smoke screen's is, and for the same reasons: solid, so the
		# haze of the air lies over it, and its own light, so it is the colour
		# of dust whatever the sky is
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_mat.albedo_color = Color(0.70, 0.65, 0.56)
		_mat.emission_enabled = true
		_mat.emission = Color(0.42, 0.39, 0.33)
		_mat.roughness = 1.0
		_mesh = SphereMesh.new()
		_mesh.radius = 1.0
		_mesh.height = 2.0
		_mesh.radial_segments = 10
		_mesh.rings = 6
	var b: Basis = xf.basis.orthonormalized()
	var room: int = mini(BUDGET - _alive, int(14 + 26 * strength))
	var ground: float = Sim.height_at(xf.origin.x, xf.origin.z)
	var perim: float = 4.0 * (half.x + half.y)
	for i in room:
		# round the walls, out of the side it is on
		var u: float = randf() * perim
		var lp: Vector3
		var out: Vector3
		if u < 2.0 * half.x:
			var sx: float = u - half.x
			var sz: float = half.y if i % 2 == 0 else -half.y
			lp = Vector3(sx, 0, sz)
			out = Vector3(0, 0, signf(sz))
		else:
			var v: float = fmod(u - 2.0 * half.x, 2.0 * half.y) - half.y
			var sx2: float = half.x if i % 2 == 0 else -half.x
			lp = Vector3(sx2, 0, v)
			out = Vector3(signf(sx2), 0, 0)
		# a third of it along the street at the foot of the building: the
		# dust falls and rolls out under what is still coming down
		var low: bool = i % 3 == 0
		lp.y = (ground - xf.origin.y + 0.8) if low else randf_range(lo, hi)
		var at: Vector3 = xf.origin + b * lp
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = at
		mi.scale = Vector3.ONE * 0.3
		var size: float = randf_range(1.8, 3.6) * (0.7 + 0.5 * strength) * (1.25 if low else 1.0)
		var vel: Vector3 = (b * out) * randf_range(2.0, 6.0) * (1.4 if low else 1.0) \
			+ Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 1.2), randf_range(-0.8, 0.8))
		_puffs.append([mi, vel, size])
		_alive += 1
	# for the lines of sight: the thick of it, at the foot and up the side
	var c: Vector3 = xf.origin + b * Vector3(0, (lo + hi) * 0.5, 0)
	var foot: Vector3 = Vector3(xf.origin.x, ground + 1.5, xf.origin.z)
	var reach: float = maxf(half.x, half.y) + 3.0
	_sight = [[c, 0.0], [foot, 0.0]]
	_sight[0].append(reach)
	_sight[1].append(reach * 1.3)
	for e in _sight:
		SmokeScreen.clouds.append(e)

func _process(delta: float) -> void:
	var _pd := Sim.prof_at()
	_t += delta
	var grow: float = clampf(_t / GROW, 0.0, 1.0)
	var thin: float = clampf((_t - GROW - HOLD) / THIN, 0.0, 1.0)
	var k: float = 1.0 - exp(-delta * 0.9)
	for p in _puffs:
		var mi: MeshInstance3D = p[0]
		var v: Vector3 = p[1]
		mi.global_position += v * delta
		# it rolls out and stops; what goes up keeps going up, slowly
		p[1] = Vector3(v.x * (1.0 - k), lerpf(v.y, 0.25, k), v.z * (1.0 - k))
		var s: float = float(p[2]) * (0.25 + 0.75 * (1.0 - pow(1.0 - grow, 2.0))) \
			* (1.0 + 0.25 * thin) * (1.0 - thin)
		# thinning, it shrinks away rather than fading: see `_make`
		mi.scale = Vector3.ONE * maxf(s, 0.001)
	for e in _sight:
		e[1] = float(e[2]) * grow * (1.0 - thin)
	Sim.prof_end(&"fx.dust", _pd)
	if thin >= 1.0:
		queue_free()

func _exit_tree() -> void:
	for e in _sight:
		SmokeScreen.clouds.erase(e)
	_sight.clear()
	_alive -= _puffs.size()
	_puffs.clear()
