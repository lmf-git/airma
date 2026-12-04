class_name BridgeFall
extends Node3D
## A span of a road bridge coming down: the deck as it was drawn, let go of at
## whichever end lost its support first, falling to the ground under it and
## lying there. Whatever is underneath when it lands is crushed.
##
## The span's own node is hidden the moment it fails (`Scenery.drop_span`), and
## the road it carried is gone from `Sim.roads` at the same moment, so a man
## or a vehicle on it falls with it rather than standing on air.

## The deck's own drawing, copied off the span that was standing.
var _body: Node3D = null
var _from := Transform3D.IDENTITY
## The two ends of the span's chord, as it stood, and how far each falls.
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _drop_a := 0.0
var _drop_b := 0.0
## How long after the other the second end lets go: the span hinges on the
## end still on its bearing, then slides off it.
var _lag_a := 0.0
var _lag_b := 0.0
var _t := 0.0
var _landed := false
## The ground under it, along the chord, for the crush when it lands.
var _half_w := 8.5
var _shooter: Node = null

const G := 9.8

## `span` is the standing span's node; `a` and `b` its ends (deck top, in the
## world), `fail_a`/`fail_b` which of them lost its support.
static func start(parent: Node, span: Node3D, a: Vector3, b: Vector3,
		fail_a: bool, fail_b: bool, half_w: float, shooter: Node = null) -> BridgeFall:
	var f := BridgeFall.new()
	f.name = "BridgeFall"
	f._body = span.duplicate() as Node3D
	f._body.visible = true
	f._from = span.global_transform
	f._a = a
	f._b = b
	f._half_w = half_w
	f._shooter = shooter
	f._drop_a = maxf(a.y - Sim.roads.BRIDGE_GIRDER - Sim.height_at(a.x, a.z), 0.0)
	f._drop_b = maxf(b.y - Sim.roads.BRIDGE_GIRDER - Sim.height_at(b.x, b.z), 0.0)
	# the end that failed goes at once; the other once the deck has swung
	# far enough to pull it off its bearing
	f._lag_a = 0.0 if fail_a else 0.7
	f._lag_b = 0.0 if fail_b else 0.7
	if not fail_a and not fail_b:
		f._lag_a = 0.0
		f._lag_b = 0.0
	f.add_to_group("rubble")
	parent.add_child(f)
	f.add_child(f._body)
	f._body.global_transform = f._from
	return f

## Cleared rather than carried when the chart moves, as the heaps are.
func clear_now() -> void:
	queue_free()

func _process(delta: float) -> void:
	if _landed:
		set_process(false)
		return
	_t += delta
	var da: float = minf(0.5 * G * pow(maxf(_t - _lag_a, 0.0), 2.0), _drop_a)
	var db: float = minf(0.5 * G * pow(maxf(_t - _lag_b, 0.0), 2.0), _drop_b)
	_pose(da, db)
	if da >= _drop_a and db >= _drop_b:
		_landed = true
		_land()

## The chord from a to b moved rigidly to its ends dropped by `da` and `db`.
func _pose(da: float, db: float) -> void:
	var a2 := _a - Vector3(0.0, da, 0.0)
	var b2 := _b - Vector3(0.0, db, 0.0)
	var v0 := _b - _a
	var v1 := b2 - a2
	var turn := Basis.IDENTITY
	if v0.length() > 0.5 and v1.length() > 0.5:
		turn = Basis(Quaternion(v0.normalized(), v1.normalized()))
	var move := Transform3D(turn, a2 - turn * _a)
	_body.global_transform = move * _from

func _land() -> void:
	var world: Node = get_tree().current_scene if is_inside_tree() else null
	if world == null:
		return
	var mid := (_a + _b) * 0.5
	var run := Vector2(_b.x - _a.x, _b.z - _a.z)
	var run_len: float = run.length()
	var g: float = Sim.height_at(mid.x, mid.z)
	var fwd := Vector3(run.x, 0.0, run.y).normalized() if run_len > 0.5 else Vector3.FORWARD
	var xf := Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(mid.x, g, mid.z))
	CollapseDust.burst(world, xf, Vector2(_half_w + 4.0, run_len * 0.5 + 4.0), 0.0, 8.0, 0.8)
	_crush(Vector2(_a.x, _a.z), Vector2(_b.x, _b.z))

## Everything under the deck where it came down.
func _crush(a2: Vector2, b2: Vector2) -> void:
	var who: Array = get_tree().get_nodes_in_group("infantry")
	for n in get_tree().get_nodes_in_group("hittable"):
		if not who.has(n):
			who.append(n)
	var was_cause: String = KillFeed.cause
	KillFeed.cause = "explosion"
	for n in who:
		if not is_instance_valid(n) or not (n is Node3D) or not n.has_method("take_hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var p: Vector3 = (n as Node3D).global_position
		var q := Vector2(p.x, p.z)
		if Sim.roads.seg_dist(q, a2, b2) > _half_w + 0.5:
			continue
		if p.y - Sim.height_at(p.x, p.z) > Sim.roads.BRIDGE_GIRDER + 4.0:
			continue
		n.take_hit(1000.0, _shooter if is_instance_valid(_shooter) else null)
	KillFeed.cause = was_cause
