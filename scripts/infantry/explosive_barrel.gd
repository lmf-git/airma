class_name ExplosiveBarrel
extends Node3D
## A red drum of fuel standing in a yard or at a kerb. A few rounds into it
## and it goes up: a blast that hurts whatever is round it, sets off any
## other drum close by, and leaves nothing standing where it was.
##
## In a session every machine has the same drums -- the town puts them down
## from its own seed (`TownSet`), so the n-th drum of a town is the same drum
## everywhere. The machine whose round (or blast) sets one off does the
## damage, as it does for a grenade it threw, and tells the others
## (`NetLink.barrel_blown`), which show the blast and take the drum away
## without hurting anybody a second time.

## Its town (`TownSet.key`) and which drum of that town it is.
var set_key := ""
var idx := -1
## The box that stops a man walking through it, until it goes.
var box := -1
## Nobody's: every side's rounds can hit it.
var team := -1
var hp := 36.0
var gone := false

const HEIGHT := 0.9
const RADIUS := 0.30
## How far the blast reaches, and how far it sets off another drum.
const BLAST := 6.0
const CHAIN := 5.5

static var _mesh: ArrayMesh = null

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("barrels")
	# shootable, but nobody's: no sensor locks on it or boxes it as a target
	add_to_group("no_lock")
	if _mesh == null:
		_mesh = _build_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Drum"
	mi.mesh = _mesh
	# the node is at the middle of the drum, where rounds are aimed and found
	mi.position = Vector3(0.0, -HEIGHT * 0.5, 0.0)
	add_child(mi)

static func _build_mesh() -> ArrayMesh:
	var st := MeshKit.begin()
	var red := Color(0.62, 0.11, 0.08)
	var rim := Color(0.30, 0.07, 0.05)
	st.set_color(red)
	MeshKit.cone(st, RADIUS, RADIUS, 0.0, HEIGHT, Vector3.ZERO, 14, true)
	# rolling hoops round it, and the bung on the lid
	st.set_color(rim)
	for y in [HEIGHT * 0.33, HEIGHT * 0.66]:
		MeshKit.cone(st, RADIUS + 0.012, RADIUS + 0.012, y - 0.02, y + 0.02, Vector3.ZERO, 14, false)
	st.set_color(Color(0.85, 0.78, 0.25))
	# a hazard band on the front (built lying along z, like the drum)
	MeshKit.box(st, Vector3(0.30, 0.012, 0.16), Vector3(0.0, RADIUS + 0.004, HEIGHT * 0.5))
	var m := MeshKit.finish(st)
	# painted steel, knocked about: the colours are the mesh's own
	m.surface_set_material(0, PropSkin.mat(PropSkin.PAINT, Color.WHITE, 0.6, 0.35, 1.0, true))
	# MeshKit.cone lofts along z: stand it up
	var out := ArrayMesh.new()
	var arr: Array = m.surface_get_arrays(0)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		vs[i] = up * vs[i]
		ns[i] = up * ns[i]
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, m.surface_get_material(0))
	return out

## Out to the corners of its box: a round is stopped on the box, and a ball
## any smaller than the box let it stop short of the drum and hit nothing.
func hit_radius() -> float:
	return Vector2(RADIUS, HEIGHT * 0.5).length() + 0.04

func is_alive() -> bool:
	return not gone

func take_hit(amount: float, from: Node = null) -> void:
	if gone or amount <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		blow(from)

## Set off here: the blast hurts, the drums near it follow, and everybody
## else is told.
func blow(by: Node = null) -> void:
	if gone:
		return
	_burst(true, by)
	if Sim.net != null and Sim.net.active and Sim.net.has_method("barrel_blown"):
		Sim.net.barrel_blown(set_key, idx)

## Set off on another machine: the same blast, hurting nobody here.
func blow_remote() -> void:
	if gone:
		return
	_burst(false, null)

func _burst(hurt: bool, by: Node) -> void:
	gone = true
	remove_from_group("hittable")
	if box >= 0:
		Obstacles.remove(box)
		box = -1
	visible = false
	var world := get_tree().current_scene
	var at := global_position
	var was_cause: String = KillFeed.cause
	var was_credit: Node = Effects.credit
	var was_mute: bool = Effects.mute_blast
	KillFeed.cause = "explosion"
	Effects.credit = by if is_instance_valid(by) else null
	Effects.mute_blast = not hurt
	Effects.explosion(world, at, BLAST, true, false)
	Effects.he_impact(world, at, 2.4, 260.0 if hurt else 0.0, by if is_instance_valid(by) else null)
	Effects.mute_blast = was_mute
	Effects.credit = was_credit
	KillFeed.cause = was_cause
	if hurt:
		# the drums beside it go up a moment after, one after another
		for b in get_tree().get_nodes_in_group("barrels"):
			var other := b as ExplosiveBarrel
			if other == null or other == self or other.gone:
				continue
			var d: float = other.global_position.distance_to(at)
			if d < CHAIN:
				var t := get_tree().create_timer(0.12 + d * 0.04)
				var who: Node = by if is_instance_valid(by) else null
				t.timeout.connect(func() -> void:
					if is_instance_valid(other):
						other.take_hit(999.0, who if is_instance_valid(who) else null))
	get_tree().create_timer(4.0).timeout.connect(queue_free)
