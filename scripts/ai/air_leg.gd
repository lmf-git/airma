class_name AirLeg
extends RefCounted
## One aircraft's way to where it is going, from `Nav.air`: round the hostile
## air defences and over the high ground on the way, rather than straight at
## the goal at a height measured over the goal. Asked for again when the goal
## moves or the threats may have; until the first answer comes it is the goal.

var _pts := PackedVector3Array()
var _i := 0
var _goal := Vector3.INF
var _req := -1
var _age := 0.0
## How many routes it has had, for the tests.
var got := 0

const REDO := 20.0

## The point to steer at, on the way from `here` to `goal`: `agl` over the
## ground near the track, climbing no steeper than `climb`, threats of the
## other side to `team` kept clear. `next_at` is how close a point has to be
## before the one after it is taken.
func point(here: Vector3, goal: Vector3, team: int, agl: float, climb: float,
		next_at: float, delta: float) -> Vector3:
	_age += delta
	if Nav.current == null:
		return goal
	var moved: bool = _goal == Vector3.INF or Vector2(goal.x - _goal.x, goal.z - _goal.z).length() > 1000.0
	if _req < 0 and (moved or _age > REDO):
		_age = 0.0
		var want := goal
		_req = Nav.current.air(here, goal, agl, climb, Nav.threats_for(team),
			func(pts: PackedVector3Array, _ok: bool) -> void:
				_req = -1
				_pts = pts
				_i = 0
				_goal = want
				got += 1)
		if moved:
			_pts = PackedVector3Array()
	if _pts.is_empty():
		return goal
	while _i < _pts.size() - 1 and Vector2(_pts[_i].x - here.x, _pts[_i].z - here.z).length() < next_at:
		_i += 1
	return _pts[_i]

## Drop the route: the next call asks afresh.
func clear() -> void:
	if _req >= 0 and Nav.current != null:
		Nav.current.cancel(_req)
	_req = -1
	_pts = PackedVector3Array()
	_goal = Vector3.INF
