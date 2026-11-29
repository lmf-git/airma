class_name IrLaser
extends Node3D
## An infrared aiming laser on a rifle. Invisible to the eye, so it is only
## drawn while the night vision is on (`IrLaser.nvg`): a hair-thin line out
## of the muzzle and a bright dot where it lands, laid over the tube's picture
## (`Overlay`) at the same width at any range.
##
## Where it lands is the first building (`Obstacles.segment`) or the ground
## along it; men are not tested, the beam just passes them.

## The night vision is on, on this machine. Set by `VisionFx.toggle_nvg`.
static var nvg := false
## Every beam that is lit this frame: drawn over the tube's picture by
## `IrLaser.Overlay`. The tube's amplifier saturates nearly the whole scene,
## so a beam drawn into the scene came out the same white as the ground under
## it; laid over the top it is the bright hair-line it is through real tubes.
static var lit_now: Array[IrLaser] = []
## How far the beam is drawn and tested.
const REACH := 400.0

var on := true
var _from := Vector3.ZERO
var _to := Vector3.ZERO

func _ready() -> void:
	top_level = true
	visible = false

## From the muzzle, along `dir`. Called by the owner every frame it is held.
func aim(from: Vector3, dir: Vector3) -> void:
	var lit: bool = on and nvg and dir.length_squared() > 0.5
	visible = lit
	if not lit:
		return
	dir = dir.normalized()
	var to: Vector3 = from + dir * REACH
	var f: float = Obstacles.segment(from, to)
	to = from + (to - from) * f
	to = _ground_cut(from, to)
	_from = from
	_to = to
	_hit = to.distance_to(from) < REACH - 1.0
	_frame = Engine.get_process_frames()
	if not lit_now.has(self):
		lit_now.append(self)

var _hit := false
var _frame := -1

func _exit_tree() -> void:
	lit_now.erase(self)

## Drawn last, over the night vision: each lit beam as a line from where it
## leaves the muzzle to where it lands, and the dot.
class Overlay extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		var vr := get_viewport_rect().size
		if size != vr:
			position = Vector2.ZERO
			size = vr
		queue_redraw()

	func _draw() -> void:
		if not IrLaser.nvg:
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var now: int = Engine.get_process_frames()
		var eye: Vector3 = cam.global_position
		var fwd: Vector3 = -cam.global_transform.basis.z
		for l in IrLaser.lit_now.duplicate():
			if not is_instance_valid(l) or not l.is_visible_in_tree() or now - l._frame > 2:
				IrLaser.lit_now.erase(l)
				continue
			var a: Vector3 = l._from
			var b: Vector3 = l._to
			# cut to the part in front of the camera
			var near := 0.3
			var da: float = (a - eye).dot(fwd)
			var db: float = (b - eye).dot(fwd)
			if da < near and db < near:
				continue
			if da < near:
				a = a.lerp(b, (near - da) / (db - da))
			elif db < near:
				b = b.lerp(a, (near - db) / (da - db))
			# In pieces, each drawn only if the camera can see it: laid over
			# the picture, a beam has no depth of its own, and one passing
			# behind a house was drawn across the front of it.
			var pieces: int = clampi(int(a.distance_to(b) / 8.0), 1, 16)
			var seen_end := true
			for k in pieces:
				var p0: Vector3 = a.lerp(b, float(k) / pieces)
				var p1: Vector3 = a.lerp(b, float(k + 1) / pieces)
				var mid: Vector3 = (p0 + p1) * 0.5
				seen_end = Obstacles.segment(eye, mid) > 0.98
				if not seen_end:
					continue
				var pa: Vector2 = cam.unproject_position(p0)
				var pb: Vector2 = cam.unproject_position(p1)
				draw_line(pa, pb, Color(0.85, 1.0, 0.85, 0.25), 3.0, true)
				draw_line(pa, pb, Color(0.95, 1.0, 0.95, 0.9), 1.2, true)
			if l._hit and seen_end and (l._to - eye).dot(fwd) > near:
				var pd: Vector2 = cam.unproject_position(l._to)
				draw_circle(pd, 5.0, Color(0.9, 1.0, 0.9, 0.35))
				draw_circle(pd, 2.2, Color(1, 1, 1, 0.95))

## Where the line first goes into the ground: coarse steps, then halved.
static func _ground_cut(a: Vector3, b: Vector3) -> Vector3:
	var n: int = clampi(int(a.distance_to(b) / 6.0), 1, 64)
	var prev: Vector3 = a
	for i in range(1, n + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		if p.y < Sim.height_at(p.x, p.z):
			var lo: Vector3 = prev
			var hi: Vector3 = p
			for _k in 6:
				var mid: Vector3 = (lo + hi) * 0.5
				if mid.y < Sim.height_at(mid.x, mid.z):
					hi = mid
				else:
					lo = mid
			return lo
		prev = p
	return b
