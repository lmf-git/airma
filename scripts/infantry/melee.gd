class_name Melee
extends RefCounted
## The knife: for a man close enough to touch.
##
## A stab is a short action, `SPAN` long: the hand comes off the weapon, back,
## and through, and it lands at `STRIKE` of the way. What it lands on is the
## nearest man of the other side in front of the attacker and within `REACH`,
## with nothing solid between them. From behind -- the attacker coming from
## the way the man has his back to -- it kills; from in front it is a heavy
## wound, and it throws him (`Soldier.melee_hit`, `Walker.melee_hit`).

const SPAN := 0.5
const STRIKE := 0.42
const REACH := 2.0
const FRONT := 120.0
const BACK := 400.0
## How far either side of straight ahead it still finds him, as a cosine.
const CONE := 0.55

## The man `who` (of side `side`, facing `facing`) can reach, or null.
static func victim(who: Node3D, side: int, facing: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var at: Vector3 = who.global_position
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	for n in who.get_tree().get_nodes_in_group("infantry"):
		if n == who or not (n is Node3D) or not n.has_method("melee_hit"):
			continue
		var nd := n as Node3D
		var their: int = int(nd.get("team")) if "team" in nd else int(nd.get("side")) if "side" in nd else -1
		if their == side:
			continue
		if nd.has_method("is_alive") and not nd.call("is_alive"):
			continue
		if "dead" in nd and bool(nd.get("dead")):
			continue
		var to: Vector3 = nd.global_position - at
		if absf(to.y) > 1.3:
			continue
		var flat := Vector3(to.x, 0.0, to.z)
		var d: float = flat.length()
		if d > REACH or d < 0.01:
			continue
		if (flat / d).dot(f) < CONE:
			continue
		# not through a wall
		var a: Vector3 = at + Vector3(0, 1.1, 0)
		if Obstacles.segment(a, nd.global_position + Vector3(0, 1.1, 0)) < 1.0:
			continue
		if d < best_d:
			best_d = d
			best = nd
	return best

## `who` stabs `v`: how hard depends on which way `v` is facing.
static func strike(who: Node3D, v: Node3D) -> void:
	if v == null or not is_instance_valid(v) or not v.has_method("melee_hit"):
		return
	var dir: Vector3 = v.global_position - who.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else -who.global_transform.basis.z
	var yaw_v: float = float(v.get("yaw")) if "yaw" in v else v.global_rotation.y
	var their_fwd := Vector3(-sin(yaw_v), 0.0, -cos(yaw_v))
	# his back to the blade: the attacker is going the way he faces
	var behind: bool = their_fwd.dot(dir) > 0.35
	Sfx.play_at(who.get_tree().current_scene, "hit_body", v.global_position + Vector3(0, 1.1, 0),
		-4.0, randf_range(0.8, 0.95), 40.0)
	v.call("melee_hit", dir, BACK if behind else FRONT, who)

## The swing through the air, heard whether or not it finds anyone.
static func swish(who: Node3D) -> void:
	Sfx.play_at(who.get_tree().current_scene, "cloth", who.global_position + Vector3(0, 1.3, 0),
		-6.0, randf_range(1.5, 1.8), 25.0)
