class_name PlayerJet
extends Aircraft
## Keyboard/mouse pilot. Mouse mode treats cursor offset from screen centre as
## a spring-centred stick; the keyboard always works as a fallback.

var mouse_fly := false
var stick := Vector2.ZERO
var msg := ""
var msg_t := 0.0
var kills := 0
var _mouse := Vector2.ZERO
var auto := ""            # scripted pilot used by the test harness
var active := true        # false while parked and waiting for a pilot
## Nobody in the seat, in the air: the crew is up and about inside.
var unattended := false
var pod: Node = null      # targeting pod, supplies the gunship aim point
var _auto_t := 0.0
var turn_speed := 250.0    # entry speed the turn test holds
var hover_alt := 900.0     # height the scripted hover holds
var _dash_alt := 1000.0
var bank_deg := 0.0
var orbit_alt := 2500.0
## Leaving: where it started from, and how far off it is taken away.
var _depart_from := Vector3.INF
const DEPART_GONE := 4000.0
var orbit_speed := 120.0

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("player")
	throttle = 0.0

func hit_radius() -> float:
	return 8.0

func _unhandled_input(e: InputEvent) -> void:
	if not alive:
		return
	# Not while ALT is held: the mouse is looking around then, or slewing the
	# sensor head. It flew the aeroplane as well, so aiming the pod with the
	# mouse stick on rolled the jet and broke the altitude hold.
	if e is InputEventMouseMotion and mouse_fly \
			and not Input.is_action_pressed(&"freelook"):
		var vp := get_viewport().get_visible_rect().size
		_mouse += Sim.mouse_rel(e as InputEventMouseMotion) / (vp.y * 0.42)
		_mouse.x = clampf(_mouse.x, -1.0, 1.0)
		_mouse.y = clampf(_mouse.y, -1.0, 1.0)

func _pilot(delta: float) -> void:
	msg_t = maxf(msg_t - delta, 0.0)
	if not active and unattended:
		# Up out of the seat in the air: it flies on, on the autopilot, until
		# somebody sits down again.
		if ap_mode == "":
			set_autopilot("hold")
		fly_autopilot(delta)
		wheel_brake = false
		return
	if not active:
		throttle = 0.0
		in_pitch = 0.0
		in_roll = 0.0
		in_yaw = 0.0
		wheel_brake = true
		return
	if auto != "":
		_auto_pilot(delta)
		return
	if Sim.tapped(&"mouse_fly"):
		mouse_fly = not mouse_fly
		_mouse = Vector2.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_fly else Input.MOUSE_MODE_VISIBLE
		say("mouse stick " + ("ON" if mouse_fly else "OFF"))

	var kp := Sim.strength(&"pitch_up") - Sim.strength(&"pitch_down")
	var kr := Sim.strength(&"roll_right") - Sim.strength(&"roll_left")
	var target_stick := Vector2(kr, kp)
	if mouse_fly:
		target_stick = Vector2(clampf(_mouse.x + kr, -1, 1), clampf(-_mouse.y + kp, -1, 1))
		_mouse = _mouse.lerp(Vector2.ZERO, delta * 0.9)
	var rate := 7.5 if not mouse_fly else 14.0
	# Roll on its own, slower clock. A key is all or nothing, and at the pitch
	# axis's rate a tap of A or D was most of full aileron in a tenth of a
	# second on an aeroplane that rolls two hundred degrees a second: the wing
	# was down before the hand had finished pressing. Pitch has the airframe's
	# own inertia and the g limiter between the stick and the result; roll has
	# almost nothing, so the lag has to be here.
	var roll_rate := 3.6 if not mouse_fly else 9.0
	stick.x = lerpf(stick.x, target_stick.x, clampf(delta * roll_rate, 0.0, 1.0))
	stick.y = lerpf(stick.y, target_stick.y, clampf(delta * rate, 0.0, 1.0))
	in_roll = stick.x
	in_pitch = stick.y
	in_yaw = Sim.strength(&"yaw_right") - Sim.strength(&"yaw_left")

	var t := Sim.strength(&"throttle_up") - Sim.strength(&"throttle_down")
	throttle = clampf(throttle + t * delta * 0.55, 0.0, 1.0)
	# The autopilot has the stick unless the pilot takes it back. Taking hold of
	# it is the disconnect — there is no separate button to remember.
	if autopilot_on():
		if autopilot_interrupted(in_pitch, in_roll, in_yaw) or absf(t) > 0.01:
			set_autopilot("")
		else:
			fly_autopilot(delta)
	# Fuel goes in whenever you are in the box behind a tanker: there is no
	# switch, the same way there is no switch on the real thing once the boom
	# is flying. Sitting still on the ground gets you rearmed instead.
	update_refuel(delta)
	update_ground_service(delta)
	airbrake = Sim.held(&"brakes") and not on_ground
	wheel_brake = Sim.held(&"brakes") and on_ground

	if Sim.tapped(&"gear"):
		if on_ground and gear_down:
			say("gear locked down — weight on wheels")
		else:
			toggle_gear()
			say("gear " + ("down" if gear_down else "up"))
	if Sim.tapped(&"flaps"):
		flaps = 0.0 if flaps > 0.5 else 1.0
		say("flaps " + ("down" if flaps > 0.5 else "up"))
	if Sim.tapped(&"bay"):
		if bays.values().any(func(b): return b["kind"] == "internal"):
			var opening := not any_bay_open()
			set_bays(opening)
			say("weapon bay " + ("opening" if opening else "closing"))
		elif has_hold():
			toggle_ramp()
			say("cargo ramp " + ("opening" if ramp_open else "closing"))
		else:
			say("no internal bays on this airframe")
	if Sim.tapped(&"assist"):
		assist = not assist
		Sim.assist = assist
		Sim.save_settings()
		say("fly-by-wire " + ("ON" if assist else "OFF — you are on your own"))
	if Sim.tapped(&"cycle_weapon"):
		cycle_weapon()
		_announce_weapon()
	for i in 8:
		if Sim.tapped(StringName("weapon_%d" % (i + 1))):
			if i < weapon_types.size():
				set_weapon(i)
				_announce_weapon()
			else:
				say("no station %d on this jet" % (i + 1))
	if Sim.tapped(&"cycle_target") \
			and not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)):
		cycle_target()
		lock_presses_seen += 1
	if Sim.tapped(&"chaff"):
		drop_chaff()
	if Sim.tapped(&"flare"):
		if flares > 0:
			drop_flare()
		else:
			say("out of flares")
	if is_gunship_weapon(current_weapon()) and not Sim.ui_modal:
		if Sim.held(&"gun") or Sim.held(&"fire"):
			var aim := gunship_aim()
			if aim != Vector3.INF:
				battery.fire(get_tree().current_scene, aim)
			else:
				say("no aim point — ALT+right click for the pod, CTRL+T to designate")
	elif (Sim.held(&"gun") or Sim.held(&"fire")) and current_weapon() == "gun" \
			and not Sim.ui_modal:
		# Held, on either control. The trigger only fired the gun on the *tap*,
		# so with the gun selected and the trigger squeezed you got one burst
		# and nothing more until you let go and pulled again -- five seconds of
		# ammunition delivered four rounds at a time.
		if not fire_gun(get_tree().current_scene) and ammo <= 0:
			say("gun dry")
	if Sim.tapped(&"fire") and not Sim.ui_modal:
		if current_weapon() == "gun":
			pass                          # already firing, above, for as long as it is held
		else:
			var r := fire()
			if r == "":
				say("%s away" % WeaponSpec.get_spec(current_weapon())["short"])
			else:
				say(r)

## Where the battery is shooting: the pod point if it has one, otherwise a
## ray out of the left beam onto the ground.
func gunship_aim() -> Vector3:
	if pod != null and is_instance_valid(pod) and pod.active:
		var p: Vector3 = pod.aim_point()
		if p != Vector3.INF:
			return p
	var origin := global_position
	var dir := (-global_transform.basis.x - global_transform.basis.y * 1.4).normalized()
	var t := 40.0
	while t < 12000.0:
		var q := origin + dir * t
		if q.y <= Sim.height_at(q.x, q.z):
			return q
		t += 30.0
	return Vector3.INF

func _announce_weapon() -> void:
	var w := current_weapon()
	if w == "gun":
		say("gun selected — %d rounds" % ammo)
		return
	if is_gunship_weapon(w):
		say("%s selected" % weapon_label(w))
		return
	var ws := WeaponSpec.get_spec(w)
	var extra := ""
	if not any_bay_open() and bays.values().any(func(b): return b["kind"] == "internal"):
		extra = "  (press B to open the bay)"
	say("%s selected — %d left%s" % [ws["name"], count_remaining(w), extra])

## Threshold speed: 1.3 times the stall speed at the current weight, in knots
## indicated, which is what every approach in aviation is actually flown at.
func ref_speed_kt() -> float:
	var cl_max: float = spec["cl_alpha"] * spec["cl_max_aoa"] + float(spec.get("flap_cl", 0.42))
	var w: float = mass * 9.81
	var v_stall := sqrt(2.0 * w / (1.225 * spec["wing_area"] * maxf(cl_max, 0.4)))
	return v_stall * 1.3 * 1.94384

## Kilometres of final this aeroplane needs to come down from `entry_ms` to
## its approach speed, with gear and flap out and the throttle closed, on the
## three degree slope.
##
## Clean drag is all a heavy has to slow down with, and the slope is pushing it
## along at g sin 3: an airliner loses a knot in the time a fighter loses five.
## A twelve kilometre final for everything gave the fighters plenty and put the
## transports over the fence still forty knots fast.
func final_length(entry_ms: float) -> float:
	var want: float = ref_speed_kt() * 1.08 / 1.94384 + 2.0
	var g := 9.81
	var gam := deg_to_rad(Airbase.GLIDE)
	var w := mass * g * cos(gam)
	var s_area: float = spec["wing_area"]
	var k := 1.0 / (PI * float(spec["aspect"]) * float(spec["oswald"]))
	var v := entry_ms
	var run := 0.0
	const DT := 0.25
	while v > want and run < 60000.0:
		var q := 0.6125 * v * v
		var cl := w / (q * s_area)
		var cd: float = float(spec["cd0"]) + cl * cl * k + 0.054
		var a := q * s_area * cd / mass - g * sin(gam)
		if a <= 0.02:
			return 60000.0
		v -= a * DT
		run += v * DT
	# and settled at it a few kilometres before the threshold, not on it
	return run + 4000.0

## How many T presses actually reached the handler, for the harness.
var lock_presses_seen := 0

func cycle_target() -> void:
	var w := current_weapon()
	var ws := WeaponSpec.get_spec(w if w != "gun" else "aim9")
	# A bomb looks for things on the surface. Shipping is on the surface too,
	# and searching only "ground_targets" meant a warship could be locked with a
	# missile selected and became invisible the moment you reached for a bomb.
	var cand: Array = []
	var groups := ["hittable"]
	var air_only: bool = Aircraft.is_air_to_air(w)
	if String(ws["kind"]) == "bomb":
		groups = ["ground_targets", "ships"]
	for grp in groups:
		for n in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(n) or n == self:
				continue
			# An explicit hostile team, not merely the absence of a friendly
			# one. The carrier carries no `team` at all and sits in "hittable",
			# so it passed this test and the radar cycled onto your own ship.
			if not ("team" in n) or int(n.team) == team:
				continue
			if n.is_in_group("no_lock"):
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			# an air-to-air round is only offered things in the air
			if air_only and not Aircraft.is_airborne(n):
				continue
			if not cand.has(n):
				cand.append(n)
	if cand.is_empty() and (air_only or _own_spots(INF).is_empty()):
		say("no targets")
		target = null
		return
	if Sim.debug_weapons:
		print("[lock] %d hostile(s) in the world" % cand.size())
	# Ranked by where you are looking and then by range: see `target_cost`.
	var look := view_dir()
	var reach: float = float(Sim.RADAR_RANGES[Sim.radar_range_idx])
	var cost := func(n: Node3D) -> float:
		return target_cost(n, look, reach)
	cand = cand.filter(func(n): return \
		global_position.distance_to(n.global_position) < Sim.radar_reach(reach, n))
	# Terrain masking. A radar cannot see through a mountain: a contact in the
	# next valley is not a lock, and something sitting behind a ridge is hidden
	# until one of you comes up. Anything within a couple of kilometres stays
	# available so a target does not blink out as it crosses a hedge.
	var visible_now: Array = cand.filter(func(n): return \
		global_position.distance_to(n.global_position) < 2000.0 \
		or Sim.line_of_sight(global_position + Vector3(0, 4, 0),
			(n as Node3D).global_position + Vector3(0, 4, 0), 250.0))
	if Sim.debug_weapons:
		print("[lock] %d within radar range, %d of those not terrain masked" % [
			cand.size(), visible_now.size()])
	if not visible_now.is_empty():
		cand = visible_now
	else:
		cand = []
	# And our own laser spot, which is a mark rather than a contact: it is on
	# our side, so the hostile test above throws it out, and the pod is what is
	# looking at it, so terrain between it and the radar is beside the point.
	for sp in ([] if air_only else _own_spots(reach)):
		cand.append(sp)
	if cand.is_empty():
		say("no radar contacts — terrain masked")
		target = null
		return
	if Sim.debug_weapons:
		print("[lock] %d candidate(s) survived: reach %.0f km, weapon %s" % [
			cand.size(), reach * 0.001, w])
	_next_target(cand, cost)
	var d := global_position.distance_to(target.global_position) * 0.001
	say("target %s  %.1f km" % [Sim.label_of(target).left(18), d])

func on_weapon_hit(what: Node, _wid: String) -> void:
	if what.has_method("is_alive") and not what.is_alive():
		return
	say("splash")

func say(t: String) -> void:
	msg = t
	msg_t = 3.2

func explode(with_pilot := true) -> void:
	if alive:
		Sim.report("AIRCRAFT DESTROYED", Sim.Ev.BAD)
	super.explode(with_pilot)


# ---------------------------------------------------------------------------
## Scripted pilot: flies a circuit without a human. Used by the command line
## test harness and available as a demo.
func _auto_pilot(delta: float) -> void:
	_auto_t += delta
	var _kias := ias * 1.94384
	match auto:
		"depart":
			# done: wings level, climbing away, and gone once it is well off
			if _depart_from == Vector3.INF:
				_depart_from = global_position
			var bd := global_transform.basis
			var bank_d := atan2(-bd.x.y, bd.y.y)
			in_roll = clampf(-bank_d * 1.6 - angular_velocity.dot(-bd.z) * 0.9, -1.0, 1.0)
			in_yaw = 0.0
			in_pitch = clampf((8.0 - linear_velocity.y) * 0.05 + 0.08, -0.3, 0.5)
			throttle = 1.0
			if global_position.distance_to(_depart_from) > DEPART_GONE:
				queue_free()
		"takeoff":
			throttle = 1.0
			wheel_brake = _auto_t < 1.0
			if on_ground:
				flaps = 1.0
				in_pitch = 0.6 if ias > rotate_speed() else 0.0
				in_roll = 0.0
				in_yaw = clampf(-global_position.x * 0.05 - linear_velocity.x * 0.2, -0.5, 0.5)
			else:
				in_yaw = 0.0
				if agl > 40.0:
					gear_down = false
					flaps = 0.0
				if global_position.y < 550.0:
					_hold_pitch(14.0, 0.0)
				else:
					_hold(900.0, 0.0, 250.0)
		"land":
			_fly_approach()
		"fight":
			set_bays(true)
			if missile_warn > 0.0:
				# break into the missile and pump flares
				drop_flare()
				throttle = 1.0
				in_roll = 1.0
				in_pitch = 0.85
				in_yaw = 0.0
				return
			if target == null or not is_instance_valid(target) \
					or (target.has_method("is_alive") and not target.is_alive()):
				cycle_target()
			if target and is_instance_valid(target):
				var rel: Vector3 = target.global_position - global_position
				_hold_pitch(clampf(rad_to_deg(asin(clampf(rel.normalized().y, -1, 1))), -15.0, 20.0),
					rad_to_deg(atan2(rel.x, -rel.z)))
				throttle = 0.9
				var d := rel.length()
				var ang := rad_to_deg((-global_transform.basis.z).angle_to(rel))
				# Pick by range, then fall back to whatever is actually left.
				# Choosing the weapon and deciding to shoot were separate before,
				# so it emptied the Sidewinder rails at seven miles where they
				# cannot reach, then spent the rest of the fight pulling the
				# trigger on a rail with nothing on it.
				var want := "aim120" if d > 8000.0 else "aim9"
				if count_remaining(want) <= 0:
					want = "aim9" if want == "aim120" else "aim120"
				var reach := 22000.0 if want == "aim120" else 8000.0
				if ang < 12.0 and d < reach and fire_cd <= 0.0 \
						and count_remaining(want) > 0:
					selected = maxi(weapon_types.find(want), 0)
					var res := fire()
					if res != "":
						say(res)
				if d < 1200.0 and ang < 4.0:
					fire_gun(get_tree().current_scene)
			else:
				_hold(4000.0, 0.0, 250.0)
		"dash":
			# full burner, hold altitude, let it run out to its top speed
			throttle = 1.0
			_hold(_dash_alt, 0.0, 9999.0)
			throttle = 1.0
		"bank":
			# hold a commanded bank angle with the stick centred in pitch, so the
			# only thing acting on the flight path is where the lift vector points
			throttle = 0.72
			var b := global_transform.basis
			var bank := atan2(-b.x.y, b.y.y)
			in_roll = clampf((deg_to_rad(bank_deg) - bank) * 2.0, -1.0, 1.0)
			in_pitch = 0.0
			in_yaw = 0.0
		"turn":
			# Sustained turn: roll to the commanded bank and hold full aft stick,
			# with the throttle trimming to hold the entry speed. Leaving the
			# burner in instead just accelerates out of the turn, which measures
			# nothing -- the jet ends up at Mach 2 pulling the same g at a third
			# of the turn rate.
			throttle = clampf(0.5 + (turn_speed - linear_velocity.length()) * 0.03,
				0.0, 1.0)
			var tb := global_transform.basis
			var tbank := atan2(-tb.x.y, tb.y.y)
			in_roll = clampf((deg_to_rad(bank_deg) - tbank) * 2.2, -1.0, 1.0)
			in_pitch = 1.0 if _auto_t > 2.0 else 0.0
			in_yaw = 0.0
		"tumble":
			# through every attitude there is: continuous roll with the nose
			# tracing a loop, so the camera meets inverted flight, the vertical
			# and everything between
			throttle = 1.0
			in_roll = 1.0
			in_pitch = 0.55 + 0.45 * sin(_auto_t * 0.7)
			in_yaw = 0.0
		"hold":
			pass          # the harness drives the stick directly
		"hover":
			# Convert first, then add power. Swivelling the nozzle with the
			# throttle already open just accelerates the aeroplane down the
			# runway while the doors are still moving.
			hover_cmd = true
			in_roll = 0.0
			in_yaw = 0.0
			if jetborne < 0.98:
				throttle = 0.0
				in_pitch = 0.0
			else:
				# throttle is now a height lever
				throttle = clampf(0.62 + (hover_alt - global_position.y) * 0.05
					- linear_velocity.y * 0.11, 0.0, 1.0)
				# and the nose comes up to kill any drift, not down
				var fwd_v: float = linear_velocity.dot(-global_transform.basis.z)
				in_pitch = clampf(fwd_v * 0.06, -0.4, 0.4)
		"orbit":
			# left hand pylon turn: what the aircraft does while the crew is aft
			# working the guns
			var b := global_transform.basis
			var bank := atan2(-b.x.y, b.y.y)
			var want_bank := deg_to_rad(-24.0)
			# Round the mark, when the sensor is holding one. A fixed bank
			# circles wherever the aeroplane happened to be, so the mark swept
			# through the battery's arc once a lap and sat outside it the rest
			# of the time -- the guns can only train forty-five degrees either
			# side of the port beam.
			var mark := _orbit_mark()
			in_yaw = 0.0
			if mark != Vector3.INF:
				want_bank = _pylon_bank(mark)
				# The rudder keeps the mark on the beam; the bank only holds
				# the circle. Everything was done with roll, so every small
				# drift of the mark fore or aft was a change of bank, and the
				# aeroplane spent the whole orbit rocking from one to another
				# with the sight swinging under the gunner's hand. Positive is
				# nose right: the mark drawing ahead wants the turn eased.
				in_yaw = clampf(_pylon_err * 1.4, -0.6, 0.6)
			# and against its own rate of roll, so it settles on a bank
			# instead of wallowing through it
			var roll_rate: float = angular_velocity.dot(-b.z)
			in_roll = clampf((want_bank - bank) * 1.6 - roll_rate * 0.9, -1.0, 1.0)
			var err := orbit_alt - global_position.y
			var want_vs := clampf(err * 0.16, -12.0, 12.0)
			in_pitch = clampf((want_vs - linear_velocity.y) * 0.09 + 0.10, -0.4, 0.6)
			throttle = clampf(0.45 + (orbit_speed - linear_velocity.length()) * 0.02, 0.1, 1.0)
		"wait":
			throttle = 0.0
			in_pitch = 0.0
			in_roll = 0.0
			in_yaw = 0.0
			wheel_brake = true
		_:
			throttle = 0.75
			_hold(2000.0, 0.0, 240.0)

## The point the gunner is working, if there is one: an area or a point track.
## Slewing is not a mark -- the sight is being moved, and an orbit chasing it
## would chase the gunner's hand.
func _orbit_mark() -> Vector3:
	if pod == null or not is_instance_valid(pod) or not bool(pod.get("active")):
		return Vector3.INF
	if int(pod.get("mode")) == SensorPod.SLEW:
		return Vector3.INF
	return pod.call("aim_point")

## Bank for a left-hand pylon turn about `mark`: whatever holds this range at
## this speed, tightened while the mark is falling behind the port beam -- too
## little bank, the circle is wider than the range -- and eased off while it is
## drawing ahead, so it settles abeam, where the battery points.
var _pylon_err := 0.0

func _pylon_bank(mark: Vector3) -> float:
	var to := mark - global_position
	to.y = 0.0
	var r: float = maxf(to.length(), 1.0)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var port := -global_transform.basis.x
	port.y = 0.0
	if fwd.length() < 0.01 or port.length() < 0.01:
		return deg_to_rad(-24.0)
	# zero with the mark on the port beam, positive ahead of it, negative behind
	var ahead: float = atan2(to.dot(fwd.normalized()), to.dot(port.normalized()))
	var v: float = maxf(Vector2(linear_velocity.x, linear_velocity.z).length(), 30.0)
	var hold: float = atan(v * v / (9.81 * r))
	# And at a range the guns can work. Held at whatever range it started, a
	# mark designated nine kilometres out stayed nine kilometres out, where the
	# 105 has to be laid seventeen degrees above the horizon to reach it and
	# the mount stops at five. A gunship works from about as far out as it is
	# high: too far, and the mark is carried ahead of the beam so the circle
	# spirals in; too close, behind it so the circle opens out.
	var above: float = maxf(global_position.y - Sim.height_at(mark.x, mark.z), 300.0)
	# ...but never tighter than the aeroplane can actually fly at this speed
	# with bank left over to steer with. Asked for a circle it could not hold,
	# it sat at the stop, overshot, and swung wide for half a lap at a time.
	var r_fly: float = v * v / (9.81 * tan(deg_to_rad(28.0)))
	#
	# Twice its height out, and never inside three kilometres. At 1.2 times
	# and a floor of fifteen hundred metres the circle was as tight as the
	# aeroplane could fly at all: held at the bank stop the whole way round
	# with nothing left to correct with. At three kilometres and a hundred
	# metres a second it is nineteen degrees of bank and a lap in three minutes.
	var r0: float = maxf(clampf(above * 2.0, 3000.0, 5000.0), r_fly)
	var want_ahead: float = clampf((r - r0) / r0, -0.5, 1.0) * deg_to_rad(60.0)
	_pylon_err = ahead - want_ahead
	# Right bank allowed too, a little: with the mark dead ahead the way round
	# to having it on the port bow is a turn to starboard, and a left-only
	# orbit flew straight over it and took a whole lap to come back.
	var want: float = clampf(hold - (ahead - want_ahead) * 0.5,
		deg_to_rad(-25.0), deg_to_rad(35.0))
	return -want

func _pitch_deg() -> float:
	return rad_to_deg(asin(clampf(-global_transform.basis.z.y, -1.0, 1.0)))

func _bank() -> float:
	var b := global_transform.basis
	return atan2(-b.x.y, b.y.y)

## Hold a pitch attitude and wings level on the given heading.
func _hold_pitch(deg: float, hdg_deg: float) -> void:
	in_pitch = clampf((deg - _pitch_deg()) * 0.09, -0.6, 0.9)
	var fwd := -global_transform.basis.z
	var hdg := rad_to_deg(atan2(fwd.x, -fwd.z))
	var herr := wrapf(hdg_deg - hdg, -180.0, 180.0)
	# Bank authority has to match the aeroplane. Commanding 43 degrees on a
	# transport that rolls at 0.95 rad/s means the correction is still going in
	# long after it was needed, and the approach turns into a 1.5 Hz wallow.
	var auth: float = clampf(float(spec["max_roll_rate"]) / 4.1, 0.22, 1.0)
	var lim: float = 0.75 * auth
	var want_bank := clampf(deg_to_rad(herr * 2.5 * auth), -lim, lim)
	# Damp on measured roll rate as well as bank error. Without it a large
	# aeroplane, which cannot roll anywhere near as fast as the loop expects,
	# overshoots every correction and wallows through plus and minus forty
	# degrees all the way down the approach.
	var roll_rate: float = angular_velocity.dot(-global_transform.basis.z)
	in_roll = clampf((want_bank - _bank()) * 1.8 - roll_rate * (0.8 / auth), -1.0, 1.0)
	in_yaw = 0.0

func _hold(alt: float, hdg_deg: float, spd: float) -> void:
	var err := alt - global_position.y
	var want_pitch := clampf(err * 0.02 - linear_velocity.y * 0.9, -12.0, 15.0)
	_hold_pitch(want_pitch, hdg_deg)
	throttle = clampf(0.45 + (spd - linear_velocity.length()) * 0.02, 0.0, 1.0)

## The field this approach is flown to: whoever called the aircraft in sets
## it, and otherwise it is the home aerodrome.
var approach_base: Node3D = null
## The sink rate the flare began from; negative until it has.
var _flare_sink := -1.0

## Where the runway is, as a transform: the approach is flown in its frame.
##
## It was flown in the world's. That is the same thing only while the field is
## at sea level, and they no longer are: every one stands on its own ground. At
## a field three hundred metres up the slope "three degrees to the threshold"
## was aimed at a point three hundred metres under the concrete, so the traffic
## came down through the hills short of the runway at full descent rate.
func _approach_frame() -> Transform3D:
	if not is_instance_valid(approach_base):
		var sc := get_tree().current_scene
		var b: Variant = sc.get("base") if sc != null else null
		approach_base = b as Node3D if b is Node3D else null
	if is_instance_valid(approach_base):
		return approach_base.global_transform
	return Transform3D.IDENTITY

## Fly the 3 degree slope to runway 36 and flare.
func _fly_approach() -> void:
	var frame := _approach_frame()
	var p: Vector3 = frame.affine_inverse() * global_position
	var lv: Vector3 = frame.basis.inverse() * linear_velocity
	var d := Vector2(p.x, p.z - Airbase.AIM_Z).length()
	gear_down = true
	flaps = 1.0
	if on_ground:
		throttle = 0.0
		wheel_brake = linear_velocity.length() < 70.0
		airbrake = true
		in_pitch = clampf(0.3 - linear_velocity.length() * 0.006, -0.3, 0.4)
		in_roll = 0.0
		in_yaw = clampf(-p.x * 0.04 - lv.x * 0.15, -0.5, 0.5)
		return
	# The slope is referenced to the threshold, not to the aiming point. Flown
	# straight at the aim point the aeroplane is only eighteen metres up three
	# hundred metres out, so the flare begins before the runway and the wheels
	# arrive on the threshold lip: measured, an F-22 touching at z=+1474 with
	# the paved surface ending at 1500, hard, and reported as a landing off the
	# paved surface because a few metres either way put it outside. A real three
	# degree approach crosses the threshold at fifty feet and touches down in
	# the zone beyond it, which is what the bias buys.
	var want_y: float = maxf((d + Airbase.THRESH_BIAS) * tan(deg_to_rad(Airbase.GLIDE)), 0.0)
	var err := want_y - p.y
	var want_vs := clampf(err * 0.28, -8.0, 6.0)
	# Flare on HEIGHT, not on a fixed sink rate. The old law commanded a steady
	# -0.7 m/s from the moment the aim point was inside 260 m, which is 13.6 m
	# up on a three degree slope: nineteen seconds in the air and most of a
	# kilometre of runway floating. Anything that could not out-sink its own
	# autothrottle simply flew the length of the runway and went around. Sink
	# proportional to height arrives at the ground promptly and still touches
	# down at half a metre a second.
	var flaring := p.y < 26.0
	var want_pitch := clampf((want_vs - lv.y) * 1.1 + 3.0, -6.0, 11.0)
	if flaring:
		# Begun higher and shallower than it was. At 18 m the old law commanded
		# the eight metres a second the aeroplane was already doing, so there
		# was nothing left to arrest and a fighter arrived at 7.9 m/s — a hard
		# landing every time. Starting at 26 m with a gentler gradient gives the
		# elevator, which is clamped at eleven degrees, time to do the work.
		#
		# Never more sink than it came down the slope with, and steered from
		# the attitude it has. The flare asked for 0.28 m/s per metre of height
		# -- seven at the top, more than a slow approach is doing -- around a
		# fixed three degrees: a delta riding the slope at nine and a half
		# degrees nose up was pushed over to one, sank at seven and a half,
		# and was still sinking at seven when it reached the runway.
		if _flare_sink < 0.0:
			_flare_sink = maxf(-lv.y, 0.55)
		want_vs = -clampf(p.y * 0.28, 0.55, _flare_sink)
		want_pitch = clampf(_pitch_deg() + (want_vs - lv.y) * 2.0, -2.0, 11.0)
	else:
		_flare_sink = -1.0
	# a heading off the runway's centreline, then turned into the world's
	var hdg_err := clampf(-p.x * 0.10 - lv.x * 0.6, -14.0, 14.0)
	var steer: Vector3 = frame.basis * Vector3(sin(deg_to_rad(hdg_err)), 0.0,
		-cos(deg_to_rad(hdg_err)))
	_hold_pitch(want_pitch, rad_to_deg(atan2(steer.x, -steer.z)))
	# Approach speed comes from the airframe, not a number. A fixed 160 kt was
	# fine for one weight and wrong for every other: fly a light jet at it and
	# there is so much surplus lift that it climbs away at idle rather than
	# coming down the slope.
	var want_kt: float = ref_speed_kt() * (1.08 if d > 900.0 else 1.0)
	# Thrust flies the path as well as the speed. On a heavy aeroplane the
	# elevator alone cannot buy a steeper descent while the autothrottle is busy
	# holding the speed it just lost: the two settle against each other and the
	# approach arrives high. Feeding the glide slope error into the throttle is
	# what actually brings it down, and it does nothing on an aircraft that is
	# already on slope.
	throttle = clampf(0.30 + (want_kt / 1.94384 - ias) * 0.045
		+ clampf(err, -80.0, 80.0) * 0.005, 0.0, 1.0)
	if flaring:
		# Closed at the very end rather than the moment the flare begins. A
		# fighter on approach is holding a lot of its weight on thrust; taking
		# it all away twenty-five metres up simply drops the aeroplane onto the
		# runway, and no amount of elevator inside an eleven degree clamp gets
		# it back. Idle below four metres, as you would.
		throttle = minf(throttle, 0.05 if p.y < 4.0 else 0.24)
