class_name DevOptions
extends TestSuite
## Developer launch options: screenshots, scripted flights, camera placement,
## logging and boot switches. Not tests as such, but driven the same way.
##
## Command-line tests, split out of `world.gd`: see `TestHarness`.

## Claims the command-line flags this group owns; false if `a` is not one.
func parse_arg(a: String) -> bool:
	if a.begins_with("--shot="):
		world._shot = a.substr(7)
	elif a.begins_with("--auto="):
		world._auto = a.substr(7)
	elif a.begins_with("--dump="):
		world._dump = int(a.substr(7))
	elif a.begins_with("--view="):
		world._view = a.substr(7)
	elif a == "--spikeshot":
		# the minimap up and the two nearest hostiles tracking you, for --shot
		_spike_shot = true
	elif a.begins_with("--sideview="):
		# a camera off the player's left side at wheel height, DIST metres
		# out: for photographing how an aeroplane sits on its gear
		# (`=DIST,Z,H`: aimed Z metres along the body, H up, for a door)
		var sv := a.substr(11).split(",")
		_side_dist = float(sv[0])
		if sv.size() >= 3:
			_side_aim = Vector2(float(sv[1]), float(sv[2]))
	elif a == "--nocockpit":
		world._nocockpit = true
	elif a == "--openbay":
		world._openbay = true
	elif a.begins_with("--dist="):
		world._dist = float(a.substr(7))
	elif a.begins_with("--frames="):
		world.shot_at = int(a.substr(9))
	elif a == "--holdgun":
		_hold_gun = true
	elif a == "--zoom":
		_shot_zoom = true
	elif a == "--podmark":
		_shot_podmark = true
	elif a.begins_with("--podsky="):
		_shot_podsky = true
		var py: PackedStringArray = a.substr(9).split(",")
		_podsky_pitch = float(py[0])
		if py.size() > 1:
			_podsky_yaw = float(py[1])
	elif a == "--podsky":
		# with --preset=free:ID --shot=: the sensor page up on the TV channel,
		# looking just under the horizon -- the sky, the cloud and the haze
		_shot_podsky = true
	elif a == "--objshot":
		_shot_obj = true
	elif a.begins_with("--lookfrom="):
		var lv := a.substr(11).split(",")
		if lv.size() == 6:
			_look_from = Vector3(float(lv[0]), float(lv[1]), float(lv[2]))
			_look_at = Vector3(float(lv[3]), float(lv[4]), float(lv[5]))
	elif a.begins_with("--satview="):
		# --satview=ALT[,TILT_DEG[,PAN_KM]]: up into the satellite view, for a --shot
		var sv := a.substr(10).split(",")
		_sat_alt = float(sv[0])
		_sat_tilt = deg_to_rad(float(sv[1])) if sv.size() > 1 else 0.0
		_sat_pan = float(sv[2]) * 1000.0 if sv.size() > 2 else 0.0
		SatView.clear_air = sv.size() > 3 and sv[3] == "clear"
	elif a.begins_with("--menuflow="):
		# --menuflow=MISSION[,TOWN] (windowed, no preset, with --intro
		# --introshots=DIR): the hangar's satellite view, the mission picked,
		# photographed once it has gone there, and launched
		var mf := a.substr(11).split(",")
		_mf_mission = mf[0]
		_mf_town = int(mf[1]) if mf.size() > 1 else -1
	elif a.begins_with("--handoff="):
		# --handoff=SECS[,click]: the same, skipping the way down part way with
		# a key (W) or a click, as a player taking over would
		var hv := a.substr(10).split(",")
		_ho_skip = float(hv[0])
		_ho_click = hv.size() > 1 and hv[1] == "click"
		_handoff = true
		_intro_prof = true
	elif a == "--handoff":
		# with --intro: each drawn frame either side of the end of the way
		# down -- which camera, in what mode, how far from the aircraft
		_handoff = true
		_intro_prof = true
	elif a == "--introprof":
		# with --intro: every slow frame of the way down, and what it was
		_intro_prof = true
		Sim.profiling = true
	elif a.begins_with("--introshots="):
		# with --intro, windowed: a picture every half second of the way down
		# out of orbit into the match, into DIR
		_intro_dir = a.substr(13)
	elif a.begins_with("--satpan="):
		# with --satview: pan north this many km a second, to measure a pan
		_sat_pan_rate = float(a.substr(9)) * 1000.0
	elif a.begins_with("--at="):
		var av := a.substr(5).split(",")
		if av.size() == 3:
			world.start_at = Vector3(float(av[0]), float(av[1]), float(av[2]))
	elif a == "--standup":
		_su_on = true
	elif a == "--boardwalk":
		_bw_on = true
	elif a.begins_with("--standupshot="):
		_su_on = true
		_su_shot = a.substr(14)
	elif a == "--interiortest":
		_it_on = true
	elif a == "--quadhold":
		_qh_on = true
	elif a == "--flametest":
		_fl_test = true
	elif a.begins_with("--smallarms"):
		# --smallarms or --smallarms=KIT: magazines of KIT into a parked aircraft
		_sa_kit = a.substr(12) if a.begins_with("--smallarms=") else "carbine"
		# KIT,tail / KIT,main / KIT,body: at the player's helicopter instead
		if _sa_kit.contains(","):
			_sa_aim = _sa_kit.get_slice(",", 1)
			_sa_kit = _sa_kit.get_slice(",", 0)
	elif a.begins_with("--groundtest="):
		_gt_mode = a.substr(13)
	elif a.begins_with("--wingstrike"):
		# --wingstrike (a tower off the right wing) or --wingstrike=0 (dead ahead)
		_ws_off = float(a.substr(13)) if a.begins_with("--wingstrike=") else 12.0
		_ws_on = true
	elif a == "--noboard":
		world.skip_board = true
	elif a == "--cqbquiet":
		CqbMatch.quiet = true
		CqbMatch.plain = true
	elif a.begins_with("--cqbview="):
		# with --preset=cqb --shot=: fp, ads, adsup, adsdown, ads_<kit id>, look,
		# tp, tpads, reload, dmr, pistol, run, hipup (0.9 rad up off the sights), hipup2 (1.3)
		world.street_fight._cqb_view = a.substr(10)
	elif a.begins_with("--gtest="):
		world.veil.debug_strain = float(a.substr(8))
	elif a.begins_with("--runfor="):
		_run_for = float(a.substr(9))
	elif a == "--netlog":
		_net_log = true
		world.net.verbose = true
	elif a.begins_with("--bankdeg="):
		world._bank_deg = float(a.substr(10))
	elif a.begins_with("--dashalt="):
		world._dash_alt = float(a.substr(10))
	elif a == "--soundlog":
		_sound_log = true
	elif a == "--soundquit":
		_sl_quit = true
	elif a == "--ramptest":
		_ramp_test = true
	elif a == "--uexit":
		_uexit = true
	elif a == "--midairtest":
		_midair_test = true
	elif a == "--soundtrace":
		_trace_guns = true
		_sound_log = true
	elif a == "--phantomtest":
		_phantom = true
		_sound_log = true
	elif a.begins_with("--soundswitch="):
		_sound_switch = a.substr(14)
		_sound_log = true
		_sl_quit = true
	elif a.begins_with("--nukeshot="):
		for v in a.substr(11).split(","):
			_nuke_shot.append(float(v))
	elif a.begins_with("--roadprobe="):
		var rp := a.substr(12).split(",")
		_road_probe = Vector2(float(rp[0]), float(rp[1]))
	elif a == "--autodiag":
		world._auto_diag = true
	elif a == "--nobake" or a == "--clearbake" or a == "--boottime" \
			or a == "--debugroads":
		pass                       # already handled, before the bake loaded
	elif a == "--fx":
		_fx = true
	else:
		return false
	return true


#region --shot=

func tick_shot() -> void:
	if world._shot != "":
		world.shot_frames -= 1
		if world.shot_frames <= 0:
			harness._take_shot()
#endregion


#region --auto=
#endregion


#region --dump=
var _dump_t := 0.0

#region --boardwalk
## The walk out to an airliner: up its stair truck rather than through it.
## Each frame the man is on the stairs' run, how far he is off the line from
## their foot to their top -- above it is fine (he is on a tread), below is
## through them.
var _bw_on := false
var _bw_t := 0.0
var _bw_seen := false
var _bw_worst := 0.0
var _bw_top_y := -INF
var _bw_on_stairs := 0

func tick_board_walk(delta: float) -> void:
	if not _bw_on:
		return
	_bw_t += delta
	if world.boarding and is_instance_valid(world.pilot) and is_instance_valid(world.player):
		_bw_seen = true
		var sp: Dictionary = world.player.stairs_points()
		if sp.is_empty():
			print("[boardwalk] RESULT: FAILED -- this aircraft has no stairs")
			world.get_tree().quit()
			_bw_on = false
			return
		var foot: Vector3 = sp["foot"]
		var top: Vector3 = sp["top"]
		var p: Vector3 = world.pilot.global_position
		var run := Vector2(top.x - foot.x, top.z - foot.z)
		var along: float = Vector2(p.x - foot.x, p.z - foot.z).dot(run) / run.length_squared()
		var off: float = absf(Vector2(p.x - foot.x, p.z - foot.z).cross(run.normalized()))
		if along > 0.1 and along < 0.9 and off < 1.0:
			_bw_on_stairs += 1
			var shot: String = OS.get_environment("BW_SHOT")
			if shot != "" and (_bw_on_stairs == 40 or _bw_on_stairs == 150):
				world.get_viewport().get_texture().get_image().save_png(shot + "/bw_%d.png" % _bw_on_stairs)
			var line_y: float = lerpf(Sim.height_at(foot.x, foot.z), top.y, along)
			_bw_worst = minf(_bw_worst, p.y - line_y)
		_bw_top_y = maxf(_bw_top_y, p.y - Sim.height_at(p.x, p.z))
	elif _bw_seen or _bw_t > 60.0:
		_bw_on = false
		var seated: bool = is_instance_valid(world.player) and not world.on_foot
		print("[boardwalk] %d frames on the stairs, at worst %.2f m under their line; highest %.2f m up; in the seat=%s after %.1f s" % [
			_bw_on_stairs, -_bw_worst, _bw_top_y, str(seated), _bw_t])
		var ok: bool = _bw_seen and _bw_on_stairs > 30 and _bw_worst > -0.15 and seated
		print("[boardwalk] RESULT: %s" % ("ok" if ok else "FAILED"))
		world.get_tree().quit()
#endregion

func tick_dump(delta: float) -> void:
	if world._dump > 0 and is_instance_valid(world.player):
		_dump_t += delta
		if _dump_t > float(world._dump) * 0.008333:
			_dump_t = 0.0
			var b := world.player.global_transform.basis
			var bank := rad_to_deg(atan2(-b.x.y, b.y.y))
			var pit := rad_to_deg(asin(clampf(-b.z.y, -1.0, 1.0)))
			var hdg := fmod(rad_to_deg(atan2(-b.z.x, b.z.z)) + 360.0, 360.0)
			var av := world.player.angular_velocity
			print("t=%5.1f kias=%5.1f alt=%7.1f agl=%7.1f vs=%+6.1f aoa=%+5.1f beta=%+5.1f g=%+4.1f bank=%+6.1f pitch=%+5.1f hdg=%5.1f p=%+5.2f q=%+5.2f r=%+5.2f thr=%.2f pwr=%.2f fuel=%6.0f gnd=%s x=%7.1f z=%8.1f" % [
				Time.get_ticks_msec() * 0.001, world.player.ias * 1.94384, world.player.global_position.y,
				world.player.agl, world.player.vspeed, rad_to_deg(world.player.aoa), rad_to_deg(world.player.beta), world.player.g_load,
				bank, pit, hdg, av.dot(-b.z), av.dot(b.x), av.dot(b.y),
				world.player.throttle, world.player.power, world.player.fuel, str(world.player.on_ground),
				world.player.global_position.x, world.player.global_position.z])
#endregion


#region --view=
#endregion


#region --nocockpit
#endregion


#region --openbay
#endregion


#region --dist=
#endregion


#region --frames=
#endregion


#region --holdgun
## Hold the jet's trigger down, for a picture of what its gun puts out.
var _hold_gun := false

func tick_hold_gun() -> void:
	if _hold_gun and world.running and is_instance_valid(world.player) and not world.on_foot:
		world.player.fire_gun(world)
#endregion


#region --zoom
## For pictures of the main view: hold the zoom, and put the pod on a point four
## kilometres ahead and close its page, so the mark it leaves can be seen.
var _shot_zoom := false

func tick_shot_zoom() -> void:
	if _shot_zoom and world.running and is_instance_valid(world.cam):
		world.cam.zoom = true
#endregion


#region --podmark
var _shot_podmark := false
var _shot_mark_t := 0.0

func tick_shot_podmark(delta: float) -> void:
	if _shot_podmark and world.running and is_instance_valid(world.player):
		_shot_mark_t += delta
		if _shot_mark_t > 1.5:
			_shot_podmark = false
			world.pod.platform = world.player
			if not world.pod.active:
				world.pod.toggle()
			var hh: float = world.player.global_position.y - Sim.height_at(
				world.player.global_position.x, world.player.global_position.z)
			world.pod.yaw = 0.25
			world.pod.pitch = -atan2(hh, 4000.0)
			world.pod._process(0.016)
			world.pod.designate()
			world.pod.toggle()
#endregion


#region --podsky
var _shot_podsky := false
var _podsky_t := 0.0
## --podsky=PITCH[,YAW]: where the pod looks, radians up from level and round
## from the nose, at its widest field of view
var _podsky_pitch := -0.03
var _podsky_yaw := 0.0

func tick_shot_podsky(delta: float) -> void:
	if _shot_podsky and world.running and is_instance_valid(world.player):
		_podsky_t += delta
		if _podsky_t > 1.0:
			world.pod.platform = world.player
			if not world.pod.active:
				world.pod.toggle()
			world.pod.channel = SensorPod.CH_TV
			world.pod.mode = SensorPod.SLEW
			world.pod.yaw = _podsky_yaw
			world.pod.pitch = _podsky_pitch
			world.pod.zoom_step = 0
#endregion


#region --objshot
## and an objective six kilometres out, for a picture of how it shows in flight
var _shot_obj := false

func tick_shot_obj() -> void:
	if _shot_obj and world.running and is_instance_valid(world.player):
		_shot_obj = false
		var fo: Vector3 = -world.player.global_transform.basis.z
		var lo: Vector3 = -world.player.global_transform.basis.x
		var op: Vector3 = world.player.global_position + fo * 5500.0 + lo * 2200.0
		Sim.set_objective(Vector3(op.x, Sim.height_at(op.x, op.z), op.z))
#endregion


#region --lookfrom=
## A fixed eye for screenshots: where it stands and what it looks at, in chart
## x and z and world y. The aeroplane cameras all chase something moving, so a
## picture of one piece of ground -- an abutment, a coastline -- had to be got
## by flying past it at the right moment.
var _look_from := Vector3.INF
var _look_at := Vector3.INF
var _look_cam: Camera3D = null

var _spike_shot := false

func tick_spike_shot() -> void:
	if not _spike_shot or not world.running or not is_instance_valid(world.player):
		return
	Sim.panel_left = 3
	var me: Aircraft = world.player
	var near: Array = []
	for n in world.get_tree().get_nodes_in_group("hittable"):
		if n is Node3D and "team" in n and int(n.team) != me.team and n != me:
			near.append(n)
	near.sort_custom(func(a, b): return (a as Node3D).global_position.distance_to(me.global_position) \
		< (b as Node3D).global_position.distance_to(me.global_position))
	for n2 in near.slice(0, 2):
		me.spike(n2)

var _side_dist := 0.0
var _side_cam: Camera3D = null
var _side_aim := Vector2(INF, INF)

func tick_side_view() -> void:
	if _side_dist <= 0.0 or not world.running or not is_instance_valid(world.player):
		return
	if _side_cam == null:
		_side_cam = Camera3D.new()
		_side_cam.fov = 40.0
		world.add_child(_side_cam)
		if is_instance_valid(world.hud):
			world.hud.visible = false
	var p: Node3D = world.player
	var b: Basis = p.global_transform.basis
	var ground: float = Sim.height_at(p.global_position.x, p.global_position.z)
	if _side_aim.x != INF:
		var at: Vector3 = p.global_position + b.z * _side_aim.x
		at.y = ground + _side_aim.y
		_side_cam.global_position = at - b.x * _side_dist + b.z * 0.01
		_side_cam.look_at(at, Vector3.UP)
		_side_cam.current = true
		return
	var eye: Vector3 = p.global_position - b.x * _side_dist
	eye.y = ground + 1.0
	_side_cam.global_position = eye
	_side_cam.look_at(Vector3(p.global_position.x, ground + 1.5, p.global_position.z), Vector3.UP)
	_side_cam.current = true

var _sat_alt := -1.0
var _sat_tilt := 0.0
var _sat_pan := 0.0
var _sat_pan_rate := 0.0

var _intro_dir := ""
var _mf_mission := ""
var _mf_town := -1
var _mf_t := 0.0
var _mf_step := 0
var _mf_worst := 0.0
var _mf_frames := 0

func tick_menu_flow(delta: float) -> void:
	if _mf_mission == "" or world.booting or world.running:
		return
	_mf_t += delta
	if _mf_t > 0.5:
		_mf_worst = maxf(_mf_worst, delta)
		_mf_frames += 1
	var shots: String = _intro_dir if _intro_dir != "" else "user://menuflow"
	if _mf_step == 0 and _mf_t > 2.5:
		_mf_step = 1
		DirAccess.make_dir_recursive_absolute(shots)
		world.get_viewport().get_texture().get_image().save_png("%s/menu_0_boot.png" % shots)
		if _mf_town >= 0:
			CqbMatch.town = _mf_town
		world.menu._select_mission(_mf_mission)
		world.controls.menu_refocus()
		print("[menuflow] picked %s, town %d; sat in menu %s" % [_mf_mission, CqbMatch.town,
			str(world.sat_view.in_menu())])
	elif _mf_step == 1 and _mf_t > 9.0:
		_mf_step = 2
		world.get_viewport().get_texture().get_image().save_png("%s/menu_1_focus.png" % shots)
		print("[menuflow] held over it at %.0f km; ground chunks pending %d; menu frames %d, worst %.0f ms" % [
			world.sat_view.view_height() * 0.001, world.terrain.pending_count(), _mf_frames, _mf_worst * 1000.0])
		var la: Array = world.menu.launch_args()
		var t_l := Time.get_ticks_msec()
		if _handoff and not _ip_hooked:
			_ip_hooked = true
			RenderingServer.frame_post_draw.connect(_ip_after_draw)
		world.session.on_launch(String(la[0]), String(la[1]))
		print("[menuflow] launched %s: %d ms in the call" % [str(la), Time.get_ticks_msec() - t_l])
var _intro_t := 0.0
var _intro_n := 0
var _intro_after := -1.0

var _intro_prof := false
var _ip_us := 0
var _ip_slow: Array = []
var _ip_n := 0
var _ip_jerk := 0.0
var _ip_meas := false
var _ip_jerk_at := ""
var _ip_dt0 := 0.016
var _ip_dorm := false
var _ip_win := PackedFloat32Array()
var _ip_rel0 := Vector3.INF
var _ip_rel1 := Vector3.INF

func _tick_intro_prof() -> void:
	if not _intro_prof:
		return
	var sv: SatView = world.sat_view
	var now: int = Time.get_ticks_usec()
	var inn: bool = is_instance_valid(sv) and sv.in_intro()
	if (inn or (_handoff and world.running)) and not _ip_hooked:
		_ip_hooked = true
		RenderingServer.frame_post_draw.connect(_ip_after_draw)
	if inn and _ip_us > 0:
		var dt: float = (now - _ip_us) / 1000.0
		_ip_n += 1
		var vrid: RID = world.get_viewport().get_viewport_rid()
		if not _ip_meas:
			_ip_meas = true
			RenderingServer.viewport_set_measure_render_time(vrid, true)
		var events := PackedStringArray()
		var dorm: bool = world.planet.dormant
		if dorm != _ip_dorm:
			events.append("ground %s" % ("hidden" if dorm else "shown"))
			_ip_dorm = dorm
		var pw: PackedFloat32Array = world.planet._patch_win
		if pw != _ip_win:
			events.append("new orbit picture")
			_ip_win = pw.duplicate()
		var tv: bool = world.terrain.visible
		if dt > 25.0 or not events.is_empty():
			events.append("gpu %.1f cpu %.1f" % [RenderingServer.viewport_get_measured_render_time_gpu(vrid),
				RenderingServer.viewport_get_measured_render_time_cpu(vrid)])
			if dt <= 25.0:
				_ip_slow.append("(%.0f ms at %.0f m: %s, terrain visible %s)" % [dt, sv.view_height(), ", ".join(events), str(tv)])
		if dt > 25.0:
			var parts := PackedStringArray(events)
			for r in Sim.prof_report().slice(0, 12):
				if float(r[1]) > 300.0 and String(r[0]) != "world.total":
					parts.append("%s %.1f" % [String(r[0]), float(r[1]) * 0.001])
			_ip_slow.append("%.0f ms at %.0f m: %s" % [dt, sv.view_height(), ", ".join(parts)])
	Sim.prof_reset()
	_ip_us = now if inn else 0
	if not inn and _ip_n > 0:
		print("[introprof] %d frames, %d over 25 ms; worst jerk against the aircraft below 400 m: %.2f m (%s)" % [
			_ip_n, _ip_slow.size(), _ip_jerk, _ip_jerk_at])
		for l in _ip_slow:
			print("[introprof]   " + String(l))
		_ip_n = 0
		_ip_slow.clear()
		if not _handoff:
			world.get_tree().quit()

var _ip_hooked := false
var _handoff := false
var _ho_after := -1
var _ho_log: Array = []

var _ho_pre := 0
var _ho_skip := -1.0
var _ho_min := INF
var _ho_min_at := ""
var _ho_click := false

func _ho_frame() -> void:
	var sv: SatView = world.sat_view
	var inn: bool = is_instance_valid(sv) and sv.in_intro()
	if _ho_after < 0 and _ho_pre < 4 and not inn:
		_ho_pre += 1
		var c: Camera3D = world.get_viewport().get_camera_3d()
		print("[handoff] launch frame %d: %s%s intro %s" % [_ho_pre, c.name,
			" mode %d" % int((c as ChaseCamera).mode) if c is ChaseCamera else "", str(inn)])
	if inn:
		_ho_after = 0
	elif _ho_after >= 0:
		_ho_after += 1
	if _ho_after < 0 or _ho_after > 8:
		return
	if inn and _ho_skip > 0.0 and sv._intro_t >= _ho_skip:
		_ho_skip = -1.0
		if _ho_click:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = true
			Input.parse_input_event(mb)
		else:
			var k := InputEventKey.new()
			k.physical_keycode = KEY_W
			k.keycode = KEY_W
			k.pressed = true
			Input.parse_input_event(k)
	var cam: Camera3D = world.get_viewport().get_camera_3d()
	var m := ""
	if cam is ChaseCamera:
		m = " mode %d" % int((cam as ChaseCamera).mode)
	var d := -1.0
	if is_instance_valid(world.player) and world.player.is_inside_tree():
		d = cam.global_position.distance_to(world.player.get_global_transform_interpolated().origin)
	if inn and d >= 0.0 and d < _ho_min:
		_ho_min = d
		_ho_min_at = "%.2f s in, %.0f m up" % [sv._intro_t, sv.view_height()]
	if _ho_after == 1:
		print("[handoff] closest to the aircraft on the way down: %.1f m at %s" % [_ho_min, _ho_min_at])
	var l := "%s %s%s far %.0f, %.1f m from the aircraft, fov %.0f%s" % [
		"in" if inn else "after %d" % _ho_after, cam.name, m, cam.far, d, cam.fov,
		", %.2f s in, %.0f m up" % [sv._intro_t, sv.view_height()] if inn else ""]
	_ho_log.append(l)
	if _intro_dir != "" and (not inn or sv._intro_t > sv._intro_len - 0.06):
		DirAccess.make_dir_recursive_absolute(_intro_dir)
		world.get_viewport().get_texture().get_image().save_png("%s/ho_%s.png" % [_intro_dir,
			"a%d" % _ho_after if not inn else "i%.2f" % sv._intro_t])
	if inn:
		_ho_log = _ho_log.slice(-3)
	if _ho_after == 8:
		for x in _ho_log:
			print("[handoff] " + String(x))
		world.get_tree().quit()

## Measured once the frame is drawn, so the view and the aeroplane are both as
## they were drawn: before the view's own update it is a frame behind, and an
## aeroplane at 230 m/s against uneven frames reads as a shake that is not there.
func _ip_after_draw() -> void:
	if _handoff:
		_ho_frame()
		return
	var sv: SatView = world.sat_view
	if not is_instance_valid(sv) or not sv.in_intro() or not is_instance_valid(world.player) \
			or not world.player.is_inside_tree() or world.on_foot:
		return
	var rel: Vector3 = sv.global_position - world.player.get_global_transform_interpolated().origin
	var fdt: float = maxf(world.get_process_delta_time(), 0.001)
	if _ip_rel1 != Vector3.INF and _ip_rel0 != Vector3.INF and sv.view_height() < 400.0:
		# a change of velocity, as metres a frame at sixty frames a second
		var jk: float = ((rel - _ip_rel1) / fdt - (_ip_rel1 - _ip_rel0) / _ip_dt0).length() / 60.0
		if jk > _ip_jerk:
			_ip_jerk = jk
			_ip_jerk_at = "%.0f m up, %.2f s in, frame %.1f ms" % [sv.view_height(), sv._intro_t, fdt * 1000.0]
	_ip_rel0 = _ip_rel1
	_ip_rel1 = rel
	_ip_dt0 = fdt

func _tick_intro_shots() -> void:
	_tick_intro_prof()
	if _intro_dir == "" or not world.running:
		return
	var sv: SatView = world.sat_view
	var dt: float = world.get_process_delta_time()
	if is_instance_valid(sv) and sv.in_intro():
		_intro_t += dt
		if _intro_t >= _intro_n * 0.5:
			DirAccess.make_dir_recursive_absolute(_intro_dir)
			world.get_viewport().get_texture().get_image().save_png("%s/intro_%02d.png" % [_intro_dir, _intro_n])
			print("[intro] %.1f s: %.0f m up, tilt %.2f" % [_intro_t, sv.view_height(), sv.tilt])
			_intro_n += 1
	elif _intro_n > 0:
		_intro_after = maxf(_intro_after, 0.0) + dt
		if _intro_after > 2.0:
			world.get_viewport().get_texture().get_image().save_png("%s/intro_after.png" % _intro_dir)
			print("[intro] done; camera %s, deploy up %s" % [world.get_viewport().get_camera_3d().name,
				str(is_instance_valid(world.deploy_ui) and world.deploy_ui.visible)])
			world.get_tree().quit()

func tick_sat_view() -> void:
	_tick_intro_shots()
	if _sat_pan_rate != 0.0 and is_instance_valid(world.sat_view) and world.sat_view.active():
		world.sat_view.call("_pan", 0.0, _sat_pan_rate * world.get_process_delta_time())
	if _sat_alt <= 0.0 or not world.running:
		return
	if not is_instance_valid(world.sat_view) or not world.sat_view.active():
		world.controls.toggle_sat_view()
		world.sat_view.alt = _sat_alt
		world.sat_view.set("_alt_s", _sat_alt)
		world.sat_view.tilt = _sat_tilt
		if _sat_pan != 0.0:
			world.sat_view.call("_pan", 0.0, _sat_pan)
		_sat_alt = -1.0

func tick_look_from() -> void:
	if _look_from != Vector3.INF and world.running:
		if _look_cam == null:
			# a height below -5000 is a height above the ground there instead:
			# -10000 + metres. For pictures of somewhere whose height is not known.
			if _look_from.y < -5000.0:
				_look_from.y = Sim.height_at(_look_from.x, _look_from.z) + (_look_from.y + 10000.0)
			if _look_at.y < -5000.0:
				_look_at.y = Sim.height_at(_look_at.x, _look_at.z) + (_look_at.y + 10000.0)
			_look_cam = Camera3D.new()
			_look_cam.fov = 60.0
			world.add_child(_look_cam)
			_look_cam.global_position = _look_from
			_look_cam.look_at(_look_at, Vector3.UP)
			if is_instance_valid(world.hud):
				world.hud.visible = false
		if not _look_cam.current:
			_look_cam.current = true
#endregion


#region --at=
#endregion


#region --noboard
#endregion


#region --cqbquiet
#endregion


#region --cqbview=

func tick_cqb_view() -> void:
	if world.street_fight._cqb_view != "" and is_instance_valid(world.cqb) and is_instance_valid(world.walker):
		# pose the player for a photograph
		var cv := world.street_fight._cqb_view
		world.walker.third = cv.begins_with("tp")
		world.walker.hold_ads = cv in ["ads", "tpads", "dmr", "adsup", "adsdown"] \
			or cv.begins_with("ads_")
		var want_kit: int = Firearm.index_of("dmr" if cv == "dmr" else ("pistol" if cv == "pistol"
			else ("shotgun" if cv == "shotgun" else "carbine")))
		# ads_<id>: on the sights of any weapon in the kit
		if cv.begins_with("ads_"):
			want_kit = Firearm.index_of(cv.substr(4))
		if world.walker.kit_idx != want_kit:
			if cv != "fp" and cv != "tp" and cv != "ads" and cv != "tpads" and cv != "reload" \
					and cv != "adsup" and cv != "adsdown" and not cv.ends_with("hipup") and cv != "hipup2":
				world.walker.slots[world.walker.slot] = want_kit
				world.walker.rearm()
			world.walker._take_up(want_kit, false)
		if cv == "reload" and world.walker.reloading <= 0.0:
			world.walker.ammo = 3
			world.walker.arms._begin_reload(world.walker.gun_spec())
		if cv == "reload" and world.walker.reloading < world.walker._reload_span * 0.55:
			world.walker.reloading = world.walker._reload_span * 0.55
		if cv == "look" or cv == "adsdown":
			world.walker.pitch = -0.9
		if cv == "adsup" or cv == "hipup" or cv == "tphipup":
			world.walker.pitch = 0.9
		if cv == "hipup2":
			world.walker.pitch = 1.3
		if cv.ends_with("chute") and not world.walker.chute:
			world.walker.global_position += Vector3(0, 150.0, 0)
			world.walker.on_floor = false
			world.walker.set_chute(true)
			world.walker.third = true
		if cv.begins_with("prone"):
			world.walker.prone = true
			world.walker.pitch = 0.0
			if cv == "pronetp":
				world.walker.third = true
#endregion


#region --gtest=
#endregion


#region --runfor=
var _run_for := 0.0
var _run_t := 0.0

func tick_run_for() -> void:
	if _run_for > 0.0:
		# wall clock, not sim time: --fixed-fps decouples the two, and net
		# tests need two processes to overlap for a real number of seconds
		_run_t = Time.get_ticks_msec() * 0.001
		if _run_t >= _run_for:
			world.get_tree().quit()
#endregion


#region --netlog
var _net_log := false
var _net_t := 0.0

func tick_net_log(delta: float) -> void:
	if _net_log and world.net and world.net.active:
		_net_t += delta
		if _net_t > 2.0:
			_net_t = 0.0
			var names: Array = []
			for pid in world.net.ghosts:
				var g = world.net.ghosts[pid]
				if is_instance_valid(g):
					names.append("%d@%s" % [pid, str(g.global_position.round())])
			var ai_n := 0
			var ai_where := ""
			var ai_keys: Array = world.net.ai_ghosts.keys()
			ai_keys.sort()          # a stable sample: dictionary order moves as ghosts die
			for k in ai_keys:
				if is_instance_valid(world.net.ai_ghosts[k]) and world.net.ai_ghosts[k].alive:
					ai_n += 1
					if ai_where == "":
						var gg = world.net.ai_ghosts[k]
						ai_where = "#%d %s v=%.0f" % [k,
							str(gg.global_position.round()),
							(gg.get_meta("net_vel", Vector3.ZERO) as Vector3).length()]
			var me := "-"
			if is_instance_valid(world.player):
				me = str(world.player.global_position.round())
			elif is_instance_valid(world.walker):
				me = str(world.walker.position.round())
			names.append("me" + me)
			if not world.net.is_host:
				var gn := 0
				var gd := ""
				for z in world.get_tree().get_nodes_in_group("zones"):
					for a in z.assets:
						if is_instance_valid(a) and a.has_meta("gnd_pos"):
							gn += 1
							if gd == "":
								gd = "%.2f m" % a.global_position.distance_to(
									a.get_meta("gnd_pos") as Vector3)
				names.append("garrison=%d lag=%s" % [gn, gd])
			if is_instance_valid(world.player):
				var tn := "none"
				if world.player.target != null and is_instance_valid(world.player.target):
					tn = "%s@%.0fkm" % [str(world.player.target.name).left(12),
						world.player.global_position.distance_to(world.player.target.global_position) * 0.001]
				var load_s := ""
				for wt in world.player.weapon_types:
					load_s += "%s:%d " % [wt, world.player.count_remaining(wt)]
				names.append("tgt=" + tn + " w=" + world.player.current_weapon()
					+ " jet=" + str(world.player.spec["name"]) + " [" + load_s.strip_edges() + "]")
			if not world.net.is_host:
				var wire: Vector2 = world.net.wire_rate()
				print("[net] %s  id=%d  roster=%d  ghosts=%d  ai=%d %s  tx=%d rx=%d (%.1f/%.1f kB/s, rtt %.0f ms)  %s" % [
					world.net.status, world.net.my_id, world.net.roster.size(), world.net.ghosts.size(),
					ai_n, ai_where, world.net.tx, world.net.rx, wire.x / 1024.0, wire.y / 1024.0, world.net.round_trip_ms(),
					", ".join(PackedStringArray(names))])
			else:
				var host_ai := 0
				var lowest := 1e9
				for n in world.get_tree().get_nodes_in_group("bandits"):
					if is_instance_valid(n) and n.is_alive():
						host_ai += 1
						lowest = minf(lowest, n.global_position.y)
				var worst: Node3D = null
				for n in world.get_tree().get_nodes_in_group("bandits"):
					if is_instance_valid(n) and n.global_position.y == lowest:
						worst = n
				if worst != null:
					names.append("lowest bandit y=%.0f agl=%.0f alive=%s wrecked=%s frozen=%s sleep=%s" % [
						lowest, worst.get("agl"), str(worst.get("alive")),
						str(worst.get("wrecked")), str(worst.get("freeze")),
						str(worst.get("sleeping"))])
				var wire2: Vector2 = world.net.wire_rate()
				print("[net] %s  id=%d  roster=%d  ghosts=%d  ai(sim)=%d  tx=%d rx=%d (%.1f/%.1f kB/s, rtt %.0f ms)  %s" % [
					world.net.status, world.net.my_id, world.net.roster.size(), world.net.ghosts.size(),
					host_ai, world.net.tx, world.net.rx, wire2.x / 1024.0, wire2.y / 1024.0, world.net.round_trip_ms(),
					", ".join(PackedStringArray(names))])
#endregion


#region --bankdeg=
#endregion


#region --dashalt=
#endregion


#region --nukeshot=
## A mushroom cloud of a given age, set off in front of a --lookfrom camera so
## its shape can be photographed: --nukeshot=X,Z,LETHAL,AGE with --shot.
var _nuke_shot := PackedFloat32Array()
var _nuke_shot_done := false

func tick_nuke_shot() -> void:
	if _nuke_shot.size() == 4 and not _nuke_shot_done and world.running:
		_nuke_shot_done = true
		_set_off_nuke_shot()

func _set_off_nuke_shot() -> void:
	var at := Vector3(_nuke_shot[0], 0.0, _nuke_shot[1])
	at.y = Sim.height_at(at.x, at.z)
	Effects.nuke(world, at, _nuke_shot[2])
	await world.get_tree().process_frame
	for n in world.get_children():
		if (n.get_class() == "Node3D" and "lethal" in n and "_t" in n) or n is Shockwave:
			n.set("_t", _nuke_shot[3])
	print("[nukeshot] %.0f m lethal radius at %s, aged %.0f s" % [
		_nuke_shot[2], str(at.round()), _nuke_shot[3]])
#endregion


#region --roadprobe=
## The road at one spot, a metre at a time: the finished ground against the
## design surface along every leg that passes within 40 m, with the weights
## and the drop, so a gradient the test flags can be put down to the design
## or to how the design was laid into the ground. --roadprobe=X,Z
var _road_probe := Vector2.INF

func tick_road_probe() -> void:
	if _road_probe != Vector2.INF:
		_run_road_probe()
		_road_probe = Vector2.INF

func _run_road_probe() -> void:
	Sim.roads.resurvey_roads()
	var at := _road_probe
	print("[probe] limits: grade %.3f, max %.3f, hairpin %.3f" % [
		Sim.roads.road_grade_max, Sim.roads.road_grade_max, Sim.roads.road_grade_hairpin])
	for r in Sim.roads.ROADS:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var seg_d: float = a.distance_to(b)
		var t: float = clampf((at - a).dot(b - a) / maxf(seg_d * seg_d, 1e-6), 0.0, 1.0)
		if a.lerp(b, t).distance_to(at) > 40.0:
			continue
		print("[probe] leg %s -> %s, %.1f m, heading %.0f" % [str(a.round()), str(b.round()),
			seg_d, rad_to_deg(atan2(b.x - a.x, -(b.y - a.y)))])
		var prev_g := INF
		var prev_d := INF
		var steps: int = int(seg_d)
		for k in steps + 1:
			var q: Vector2 = a.lerp(b, float(k) / maxf(float(steps), 1.0))
			var g: float = Sim.survey_height_at(q.x, q.y)
			var made: Vector3 = Sim.roads.road_surface(q.x, q.y)
			var dsg: float = made.x + Sim.planet_drop(q.x, q.y)
			var line := "[probe]   %5.1f m  ground %8.3f" % [float(k) * seg_d / maxf(float(steps), 1.0), g]
			if prev_g != INF:
				line += " (%+5.1f%%)" % ((g - prev_g) / (seg_d / maxf(float(steps), 1.0)) * 100.0)
			line += "  design %8.3f" % dsg
			if prev_d != INF:
				line += " (%+5.1f%%)" % ((dsg - prev_d) / (seg_d / maxf(float(steps), 1.0)) * 100.0)
			line += "  off %+.3f  w %.2f  pad %.2f" % [g - dsg, made.y, Sim.pad_weight(q.x, q.y)]
			print(line)
			prev_g = g
			prev_d = dsg
	world.get_tree().quit()
#endregion


#region --autodiag
var _auto_diag_t := 0.0
var _auto_diag_n := 0

# What the autoland is actually commanding on the way down.
func tick_auto_diag(delta: float) -> void:
	if world._auto_diag and is_instance_valid(world.player):
		_auto_diag_t += delta
		var step := int(_auto_diag_t / 2.0)
		if step > _auto_diag_n:
			_auto_diag_n = step
			var pp := world.player.global_position
			print("[auto] t=%5.1f  x=%+7.1f z=%+8.1f y=%6.1f agl=%5.1f  ias=%5.1f kt  thr=%.2f  vs=%+5.2f  gnd=%s" % [
				_auto_diag_t, pp.x, pp.z, pp.y, world.player.agl, world.player.ias * 1.94384,
				world.player.throttle, world.player.linear_velocity.y, str(world.player.on_ground)])
#endregion


#region --nobake --clearbake --boottime
#endregion


#region --fx
var _fx := false
var _fx_t := 0.0

func tick_fx_2(delta: float) -> void:
	if _fx and is_instance_valid(world.player) and world.player.alive:
		_fx_t += delta
		world.player.set_bays(true)
		if _fx_t > 0.35:
			_fx_t = 0.0
			world.player.flares = 30
			world.player.chaff = 30
			world.player.dispense_all()
			if world.player.fire_cd <= 0.0 and world.player.count_remaining("aim120") > 0:
				world.player.selected = maxi(world.player.weapon_types.find("aim120"), 0)
				world.player.locked = true
				world.player.fire()
#endregion


#region --soundlog
## Every positional sound, by kind, and how far from the ears it was: printed
## every five seconds. With --soundswitch=MODE:VEH the match is changed half
## way through, to hear what the last one leaves playing.
var _sound_log := false
var _sound_switch := ""
var _sl_quit := false
var _sl_t := 0.0
var _sl_hooked := false
var _sl: Dictionary = {}
var _phantom := false
## Every gun sound printed with where it came from: --soundtrace.
var _trace_guns := false
var _ph_step := 0

## Runway start: a bomb off the rails on the runway, then out of the seat.
func _tick_phantom() -> void:
	var p: Aircraft = world.player
	if _ph_step == 0 and _sl_t > 3.0:
		_ph_step = 1
		if world.boarding:
			world.crew.end_boarding()
		for i in p.weapon_types.size():
			if String(WeaponSpec.get_spec(String(p.weapon_types[i])).get("kind", "")) == "bomb":
				p.selected = i
		print("[phantom] releasing %s on the runway: %s" % [p.current_weapon(), p.fire()])
	elif _ph_step == 1 and _sl_t > 20.0:
		_ph_step = 2
		print("[phantom] ejecting")
		world.crew.eject()

func tick_sound_log(delta: float) -> void:
	if not _sound_log or not world.running:
		return
	if not _sl_hooked:
		_sl_hooked = true
		Sfx.listen = func(id: String, pos: Vector3) -> void:
			var eye := world.get_viewport().get_camera_3d()
			var d: float = -1.0 if (eye == null or pos == Vector3.INF) \
				else eye.global_position.distance_to(pos)
			if (_phantom or _trace_guns) and id in ["rifle", "mg", "autocannon", "gun", "carbine", "smg", "shot_far",
					"dmr", "pistol", "shotgun", "lmg", "suppressed"]:
				print("[phantom] %s at %s (%.0f m), stack: %s" % [id, str(pos.round()), d,
					" < ".join(PackedStringArray(get_stack().slice(1, 5).map(
						func(f): return "%s:%d" % [String(f["source"]).get_file(), int(f["line"])])))])
			var e: Array = _sl.get(id, [0, 1e9, 0.0])
			e[0] = int(e[0]) + 1
			if d >= 0.0:
				e[1] = minf(float(e[1]), d)
			_sl[id] = e
	_sl_t += delta
	if _phantom:
		_tick_phantom()
	if fmod(_sl_t, 5.0) < delta:
		var parts: Array = []
		for k in _sl:
			parts.append("%s x%d (nearest %.0f m)" % [k, int(_sl[k][0]), float(_sl[k][1])])
		print("[sound] t=%.0f %s: %s" % [_sl_t, String(Sim.mission), ", ".join(PackedStringArray(parts))])
		_sl.clear()
	if _sound_switch != "" and _sl_t > 30.0:
		var parts2 := _sound_switch.split(":")
		_sound_switch = ""
		print("[sound] -> %s" % parts2[0])
		world._start(parts2[1] if parts2.size() > 1 else "f16", parts2[0])
	if _sl_t > 60.0 and _sl_quit:
		world.get_tree().quit()
#endregion


#region --midairtest
## Head-on with another aeroplane: the player's must come apart. --preset=free:f16
var _midair_test := false
var _ma_t := 0.0
var _ma_other: Aircraft = null

func tick_midair(delta: float) -> void:
	if not _midair_test or not world.running or not is_instance_valid(world.player):
		return
	_ma_t += delta
	var p: Aircraft = world.player
	if _ma_other == null and _ma_t > 2.0:
		_ma_other = PlayerJet.new()
		_ma_other.setup("su35")
		_ma_other.team = 1
		_ma_other.name = "Oncoming"
		world.add_child(_ma_other)
		var fwd: Vector3 = -p.global_transform.basis.z
		_ma_other.global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP),
			p.global_position + fwd * 600.0)
		_ma_other.linear_velocity = -fwd * 200.0
		_ma_other.throttle = 0.8
		print("[midair] an Su-35 600 m ahead, coming the other way, closing at %.0f m/s" % (
			(p.linear_velocity + fwd * 200.0).length()))
	if _ma_other != null and _ma_t > 8.0:
		print("[midair] RESULT: player %s, the other %s" % [
			"destroyed" if not p.is_alive() else "still flying",
			"destroyed" if not (is_instance_valid(_ma_other) and _ma_other.is_alive()) else "still flying"])
		world.get_tree().quit()
#endregion


#region --uexit
## U tapped as a man taps it -- a key event down, the same key up a moment
## later -- on the runway, stopped: he must be out and stay out.
## --preset=takeoff:f16 --uexit
var _uexit := false
var _ux_t := 0.0
var _ux_step := 0

func _key_u(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_U
	e.physical_keycode = KEY_U
	e.pressed = down
	Input.parse_input_event(e)

func tick_uexit(delta: float) -> void:
	if not _uexit or not world.running or not is_instance_valid(world.player):
		return
	_ux_t += delta
	if _ux_step == 0 and _ux_t > 3.0:
		if world.boarding:
			world.crew.end_boarding()
		world.player.linear_velocity = Vector3.ZERO
		world.player.throttle = 0.0
		_ux_step = 1
		_ux_t = 0.0
	elif _ux_step == 1 and _ux_t > 1.0:
		_key_u(true)
		_ux_step = 2
		_ux_t = 0.0
	elif _ux_step == 2 and _ux_t > 0.05:
		_key_u(false)
		_ux_step = 3
		_ux_t = 0.0
	elif _ux_step == 3 and _ux_t > 2.0:
		var out: bool = world.on_foot and not world.boarding
		print("[uexit] a quick tap of U: on foot %s, boarding %s -> %s" % [str(world.on_foot),
			str(world.boarding), "ok" if out else "FAILED, back in"])
		# and U again by the aeroplane gets him in, as it should
		_key_u(true)
		_ux_step = 4
		_ux_t = 0.0
	elif _ux_step == 4 and _ux_t > 0.05:
		_key_u(false)
		_ux_step = 5
		_ux_t = 0.0
	elif _ux_step == 5 and _ux_t > 2.0:
		print("[uexit] U again beside it: on foot %s, boarding %s -> %s" % [str(world.on_foot),
			str(world.boarding), "ok" if not world.on_foot else "FAILED, still out"])
		world.get_tree().quit()
#endregion


#region --ramptest
## Up the open ramp of a C-130 and into its hold on foot, then back out down it:
## the man is walked with the keys, and his height over the ground and where he
## is are printed as he goes. --preset=ramp:c130 --ramptest
var _ramp_test := false
var _rt_t := 0.0
var _rt_step := 0
var _rt_jet: Aircraft = null

func tick_ramp_test(delta: float) -> void:
	if not _ramp_test or not world.running or not is_instance_valid(world.walker):
		return
	_rt_t += delta
	var w: Walker = world.walker
	if _rt_step == 0 and _rt_t > 2.0:
		for j in world.parked:
			if is_instance_valid(j) and j.has_hold():
				_rt_jet = j
		if _rt_jet == null:
			print("[ramp] RESULT: FAILED -- no transport on the line")
			world.get_tree().quit()
			return
		_rt_jet.ramp_open = true
		_rt_jet.ramp_anim = 1.0
		var hold: Node3D = _rt_jet.hold_node()
		var half: Vector3 = hold.get_meta("half")
		var behind: Vector3 = hold.global_transform * Vector3(0.0, 0.0, half.z * 1.62 + 6.0)
		behind.y = Sim.height_at(behind.x, behind.z) + 0.1
		w.global_position = behind
		var fwd: Vector3 = (hold.global_position - behind)
		w.yaw = atan2(-fwd.x, -fwd.z)
		Input.action_press(&"pitch_down")
		_rt_step = 1
		_rt_t = 0.0
	elif _rt_step == 1:
		if fmod(_rt_t, 0.5) < delta:
			var g: float = Sim.height_at(w.global_position.x, w.global_position.z)
			print("[ramp] t=%.1f %.1f m over the ground, in the hold %s" % [_rt_t,
				w.global_position.y - g, str(w.frame != null)])
		if w.frame != null and _rt_t > 1.0:
			print("[ramp] aboard after %.1f s" % _rt_t)
			Input.action_release(&"pitch_down")
			_rt_step = 2
			_rt_t = 0.0
		elif _rt_t > 12.0:
			Input.action_release(&"pitch_down")
			print("[ramp] RESULT: FAILED -- never got aboard")
			world.get_tree().quit()
	elif _rt_step == 2 and _rt_t > 1.0:
		# and back out, down the ramp
		w.yaw += PI
		Input.action_press(&"pitch_down")
		_rt_step = 3
		_rt_t = 0.0
	elif _rt_step == 3:
		if fmod(_rt_t, 0.5) < delta:
			print("[ramp] out: t=%.1f local z %.1f y %.2f, in the hold %s" % [_rt_t,
				w.position.z, w.position.y, str(w.frame != null)])
		if w.frame == null:
			Input.action_release(&"pitch_down")
			var g2: float = Sim.height_at(w.global_position.x, w.global_position.z)
			print("[ramp] off the ramp after %.1f s, %.1f m over the ground" % [_rt_t,
				w.global_position.y - g2])
			print("[ramp] RESULT: ok")
			world.get_tree().quit()
		elif _rt_t > 15.0:
			print("[ramp] RESULT: FAILED -- could not walk out")
			world.get_tree().quit()
#endregion


#region --wingstrike
## Fly the aeroplane past a tower standing in its way: off to one side, so
## only a wing goes through it, or dead ahead. What it says after is which
## parts it lost and whether it is still flying. --preset=free:c130 --wingstrike
var _ws_on := false
var _ws_off := 12.0
var _ws_t := 0.0
var _ws_box := -1
var _ws_said := false

func tick_wing_strike(delta: float) -> void:
	if not _ws_on or not world.running or not is_instance_valid(world.player):
		return
	var jet: Aircraft = world.player
	_ws_t += delta
	if _ws_box < 0 and _ws_t > 2.0:
		# low enough for there to be anything to hit (`OBSTACLE_CEILING`)
		var gp: Vector3 = jet.global_position
		jet.global_position = Vector3(gp.x, Sim.height_at(gp.x, gp.z) + 100.0, gp.z)
		var xf := jet.global_transform
		var fwd: Vector3 = -xf.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var at: Vector3 = jet.global_position + fwd * 260.0 + right * _ws_off
		at.y = jet.global_position.y - 30.0
		_ws_box = Obstacles.add_box(at, 2.0, 60.0, 2.0, atan2(-fwd.x, -fwd.z))
		print("[wingstrike] %s at %.0f m/s; tower %.0f m right of its track, 260 m ahead" % [
			jet.name, jet.linear_velocity.length(), _ws_off])
		_ws_t = 0.0
	# a second after the tower, before a one-winged aeroplane reaches the
	# ground: what it lost, and whether it is still in one piece otherwise
	if _ws_box >= 0 and not _ws_said and _ws_t > 2.8:
		_ws_said = true
		var wings_lost: int = int(jet.lost.has("wing_l")) + int(jet.lost.has("wing_r"))
		print("[wingstrike] after: alive=%s health=%.0f lost=%s -- %s" % [str(jet.alive), jet.health,
			str(jet.lost.keys()), ("RESULT: wing torn off, still flying" if jet.alive and wings_lost == 1
				else ("RESULT: destroyed" if not jet.alive else "RESULT: untouched"))])
		Obstacles.remove(_ws_box)
		world.get_tree().quit()
#endregion


#region --groundtest
## The airframe on the ground. taxi: under power on the wheels for fifteen
## seconds -- nothing should touch but the tyres. belly: wheels up, level, a
## metre and a half off the ground at 65 m/s and sinking slowly -- it should
## slide to a stop. slam: the same at 25 m/s down -- a crash. wing: banked
## 35 degrees at that height -- the low wing should go.
## --preset=takeoff:c130 --groundtest=taxi, --preset=free:c130 --groundtest=belly
var _gt_mode := ""
var _gt_t := 0.0
var _gt_set := false
var _gt_said := false

var _gt_jet: Aircraft = null

func tick_ground_test(delta: float) -> void:
	# not running any more is fine once it has started: a crash ends the run
	if _gt_mode == "" or (not world.running and not _gt_set):
		return
	if _gt_jet == null and is_instance_valid(world.player):
		_gt_jet = world.player
	if _gt_jet == null:
		return
	if not is_instance_valid(_gt_jet):
		# gone: it was destroyed and cleared away
		if _gt_set and not _gt_said:
			_gt_said = true
			print("[groundtest] %s after %.1f s: destroyed and gone -- RESULT: %s" % [_gt_mode, _gt_t,
				"ok" if _gt_mode == "slam" else "FAILED"])
			world.get_tree().quit()
		return
	var jet: Aircraft = _gt_jet
	_gt_t += delta
	if _gt_set and not _gt_said and not world.running:
		_gt_said = true
		print("[groundtest] %s after %.1f s: alive=%s, the run ended -- RESULT: %s" % [_gt_mode, _gt_t,
			str(jet.alive), "ok" if _gt_mode == "slam" and not jet.alive else "FAILED"])
		world.get_tree().quit()
		return
	if not _gt_set and _gt_t > 2.0:
		_gt_set = true
		_gt_t = 0.0
		if world.boarding:
			world.crew.end_boarding()
		if _gt_mode == "taxi":
			jet.throttle = 0.55
			jet.power = 0.55
		else:
			var gp: Vector3 = jet.global_position
			var fwd: Vector3 = -jet.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var yaw: float = atan2(-fwd.x, -fwd.z)
			var bank: float = deg_to_rad(35.0) if _gt_mode == "wing" else 0.0
			var lift: float = 2.4 if _gt_mode == "wing" else 1.5
			var g: float = Sim.height_at(gp.x, gp.z)
			jet.gear_down = false
			jet.gear_anim = 0.0
			jet.throttle = 0.0
			jet.power = 0.0
			var body_low: float = 0.0
			var sh: Dictionary = jet.spec.get("shape", {})
			for sec in sh.get("sections", []):
				body_low = maxf(body_low, float(sec[2]) - float(sec[3]))
			jet.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, bank),
				Vector3(gp.x, g + body_low * 0.8 + lift, gp.z))
			jet.linear_velocity = fwd * 65.0 + Vector3(0, -25.0 if _gt_mode == "slam" else -1.0, 0)
			jet.angular_velocity = Vector3.ZERO
			world._reset_interp(jet)
		print("[groundtest] %s: %s" % [_gt_mode, jet.name])
		# a crash stops the harness ticking, so the end is heard, not looked for
		jet.died.connect(func(_w: Variant = null) -> void:
			if _gt_said:
				return
			_gt_said = true
			print("[groundtest] %s after %.1f s: destroyed -- RESULT: %s" % [_gt_mode, _gt_t,
				"ok" if _gt_mode == "slam" else "FAILED"])
			world.get_tree().quit())
	if _gt_set and not _gt_said and (_gt_t > 30.0 or not jet.alive):
		_gt_said = true
		var res := ""
		match _gt_mode:
			"taxi":
				res = "ok" if jet.alive and jet.health >= 99.0 and jet.lost.is_empty() else "FAILED"
			"belly":
				res = "ok" if jet.alive and jet.linear_velocity.length() < 8.0 else "FAILED"
			"slam":
				res = "ok" if not jet.alive else "FAILED"
			"wing":
				res = "ok" if (jet.lost.has("wing_l") or jet.lost.has("wing_r")) else "FAILED"
		print("[groundtest] %s after %.1f s: alive=%s health=%.0f speed %.1f agl %.1f lost=%s -- RESULT: %s" % [
			_gt_mode, _gt_t, str(jet.alive), jet.health, jet.linear_velocity.length(), jet.agl,
			str(jet.lost.keys()), res])
		world.get_tree().quit()
#endregion


#region --smallarms
## A man with a rifle against a parked aircraft: three magazines into it from
## twenty-five metres, and what it has left after each. A carbine should not
## bring an aeroplane down. --preset=ramp:c130 --smallarms[=KIT]
var _sa_kit := ""
var _sa_t := 0.0
var _sa_n := 0
var _sa_jet: Aircraft = null
var _sa_aim := ""
var _sa_car: Tank = null

## KIT,driver: through the side window at the driver of the nearest closed
## 4x4 (--preset=ground:veh:humvee). He should die and the vehicle stop.
func _small_arms_driver() -> void:
	if _sa_car == null:
		if _sa_t < 3.0:
			return
		# one of its own, put down on open ground near the camera
		var c := Tank.new()
		c.setup(1, "humvee")
		world.add_child(c)
		var at: Vector3 = world.cam.global_position if is_instance_valid(world.cam) else Vector3.ZERO
		at += Vector3(40.0, 0.0, 0.0)
		c.global_position = Vector3(at.x, Sim.height_at(at.x, at.z) + 0.5, at.z)
		_sa_car = c
		_sa_car.ai = true
		_sa_car.freeze = true
		print("[smallarms] driver of %s" % _sa_car.kind)
		_sa_t = 0.0
		return
	var g: Dictionary = Firearm.spec(_sa_kit)
	if _sa_n < 10 and _sa_t > 0.15 and is_instance_valid(_sa_car):
		_sa_t = 0.0
		var cn: Node3D = _sa_car.crew[0]["node"]
		var mark: Vector3 = cn.global_transform * FlightDeck.HEAD_AT
		var from: Vector3 = mark - _sa_car.global_transform.basis.x * 25.0
		Firearm.fire(world, world, 1 - int(_sa_car.team), g, from, (mark - from).normalized(), 0.0)
		_sa_n += 1
	elif _sa_n >= 10 and _sa_t > 2.0:
		var ok: bool = is_instance_valid(_sa_car) and _sa_car.crew_dead and _sa_car.alive
		print("[smallarms] driver alive=%s crew_dead=%s vehicle intact=%s -- RESULT: %s" % [
			str(bool(_sa_car.crew[0]["alive"])) if is_instance_valid(_sa_car) else "-",
			str(_sa_car.crew_dead) if is_instance_valid(_sa_car) else "-",
			str(_sa_car.alive) if is_instance_valid(_sa_car) else "-", "ok" if ok else "FAILED"])
		world.get_tree().quit()

## KIT,barrel: into the nearest fuel drum of the town (--preset=cqb:foot):
## it should go up, and set off any drum next to it.
var _sa_drum: ExplosiveBarrel = null
var _sa_drums0 := 0
func _small_arms_barrel() -> void:
	var live: Array = world.get_tree().get_nodes_in_group("barrels").filter(
		func(b: Node) -> bool: return not (b as ExplosiveBarrel).gone)
	if _sa_drum == null:
		if _sa_t < 3.0:
			return
		if live.is_empty():
			print("[smallarms] RESULT: FAILED -- no drums in the town")
			world.get_tree().quit()
			return
		_sa_drums0 = live.size()
		_sa_drum = live[0]
		print("[smallarms] %d drums; shooting %s" % [live.size(), _sa_drum.name])
		_sa_t = 0.0
		return
	var g: Dictionary = Firearm.spec(_sa_kit)
	var flame: bool = g.get("flame", false)
	if _sa_n < (90 if flame else 8) and _sa_t > (0.05 if flame else 0.15) \
			and is_instance_valid(_sa_drum) and not _sa_drum.gone:
		_sa_t = 0.0
		var mark: Vector3 = _sa_drum.global_position
		var from: Vector3 = mark + (Vector3(1.0, 6.0, 0.4) if flame else Vector3(1.5, 12.0, 0.5))
		Firearm.fire(world, world, 0, g, from, (mark - from).normalized(), 0.0)
		_sa_n += 1
	elif _sa_t > 2.5:
		var gone_n: int = _sa_drums0 - live.size()
		print("[smallarms] after %d rounds: %d drums gone -- RESULT: %s" % [_sa_n, gone_n,
			"ok" if gone_n >= 1 else "FAILED"])
		world.get_tree().quit()

## --flametest (preset cqb:foot): the man on foot takes up the flamethrower
## and holds the trigger through the real input path; where the stream
## points against where he is looking.
var _fl_test := false
var _fl_t := 0.0
func _flame_test(delta: float) -> void:
	if not _fl_test or not is_instance_valid(world.walker) or not world.running:
		return
	var w: Walker = world.walker
	_fl_t += delta
	if _fl_t < 3.0:
		return
	if _fl_t < 3.1:
		w._take_up(Firearm.index_of("flamer"), false)
		w.ammo = 120
		w.pitch = 0.0
		return
	if _fl_t < 5.0:
		Input.action_press(&"foot_fire")
		return
	Input.action_release(&"foot_fire")
	_fl_test = false
	var sv: Variant = Flame._streams.get(w.get_instance_id())
	if not is_instance_valid(sv):
		print("[flame] RESULT: FAILED -- no stream")
	else:
		var fwd: Vector3 = -(sv as Node3D).global_transform.basis.z
		var look: Vector3 = -w.cam.global_transform.basis.z if is_instance_valid(w.cam) \
			else Vector3(-sin(w.yaw), 0.0, -cos(w.yaw))
		var off: float = rad_to_deg(fwd.angle_to(look))
		print("[flame] stream %s look %s: %.1f deg apart, stream pitch %.1f -- RESULT: %s" % [
			str(fwd.snapped(Vector3.ONE * 0.01)), str(look.snapped(Vector3.ONE * 0.01)), off,
			rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0))), "ok" if off < 6.0 else "FAILED"])
	world.get_tree().quit()

## --quadhold (preset ramp:c130): a quad bike driven up the open ramp of the
## parked transport into its hold (`Tank._try_hold`), carried when the
## aircraft moves, and driven back down the ramp onto the ground.
var _qh_on := false
var _qh_t := 0.0
var _qh_phase := ""
var _qh_jet: Aircraft = null
var _qh_quad: Tank = null
var _qh_local := Vector3.ZERO
var _qh_log: Array = []
var _qh_out := false
var _qh_quit := -1.0
func _quad_hold(delta: float) -> void:
	if _qh_quit >= 0.0:
		_qh_quit -= delta
		_qh_watch(delta)
		if _qh_quit < 0.0:
			world.get_tree().quit()
		return
	if not _qh_on or not world.running:
		return
	_qh_t += delta
	_qh_watch(delta)
	match _qh_phase:
		"":
			if _qh_t < 3.0:
				return
			for j in world.parked:
				if is_instance_valid(j) and j is Aircraft and (j as Aircraft).has_hold():
					_qh_jet = j
			if _qh_jet == null and is_instance_valid(world.player) and world.player.has_hold():
				_qh_jet = world.player
			if _qh_jet == null:
				_qh_end("FAILED -- no transport with a hold")
				return
			if not _qh_jet.ramp_open:
				_qh_jet.toggle_ramp()
			_qh_phase = "ramp"
			_qh_t = 0.0
		"ramp":
			if float(_qh_jet.ramp_anim) < 0.99:
				if _qh_t > 12.0:
					_qh_end("FAILED -- ramp never came down")
				return
			var h: Node3D = _qh_jet.hold_node()
			var half: Vector3 = h.get_meta("half")
			var run: float = float(h.get_meta("ramp_len", half.z * 0.62))
			# on the ground ten metres behind the foot of the ramp, nose to it
			var at: Vector3 = h.global_transform * Vector3(0.6, 0.0, half.z + run + 10.0)
			var hb: Basis = h.global_transform.basis
			var hfwd: Vector3 = -hb.z
			var yaw: float = atan2(-hfwd.x, -hfwd.z)
			var q := Tank.new()
			q.setup(0, "quad")
			world.add_child(q)
			q.global_transform = Transform3D(Basis(Vector3.UP, yaw + 0.15),
				Vector3(at.x, Sim.height_at(at.x, at.z) + 0.4, at.z))
			q.occupied = true
			q.scripted = true
			_qh_quad = q
			print("[quadhold] %s, ramp down; hold %.1f x %.1f m, quad %.1f m wide, %.1f m to the ramp" % [
				_qh_jet.spec["name"], half.x * 2.0, half.z * 2.0, q._size().x, 10.0])
			_qh_phase = "drive_in"
			_qh_t = 0.0
		"drive_in":
			var q: Tank = _qh_quad
			var h: Node3D = _qh_jet.hold_node()
			if q.hold == null:
				# steer for the middle of the ramp, then the middle of the hold
				var target: Vector3 = h.global_transform * Vector3(0.0, 0.0, 0.0)
				var to: Vector3 = (target - q.global_position)
				to.y = 0.0
				var fwd: Vector3 = -q.global_transform.basis.z
				fwd.y = 0.0
				var cr: float = fwd.normalized().cross(to.normalized()).y
				q.in_steer = clampf(-cr * 3.0, -1.0, 1.0)
				q.in_throttle = 0.45
				if _qh_t > 25.0:
					_qh_end("FAILED -- never got aboard (at %s in the hold's frame)" % str(
						(h.global_transform.affine_inverse() * q.global_position).snapped(Vector3.ONE * 0.1)))
				return
			if _qh_log.is_empty():
				_qh_log.append("aboard after %.1f s" % _qh_t)
			var lp: Vector3 = q.position
			q.in_steer = _qh_lane(q, true)
			# as far forward as the cargo lets it: the crates on the right start
			# a metre and a half ahead of the middle
			if lp.z > 1.4:
				q.in_throttle = 0.4
				if _qh_t > 40.0:
					_qh_end("FAILED -- stuck on the way in at z %.1f" % lp.z)
				return
			q.in_throttle = 0.0
			q.in_brake = true
			if absf(q._h_speed) > 0.05:
				return
			q.in_brake = false
			_qh_local = q.position
			_qh_log.append("parked in the hold at %s, %.2f m off the floor" % [
				str(lp.snapped(Vector3.ONE * 0.01)), lp.y])
			# the crates in there are solid to it, and where it is is clear
			var crates: Array = h.get_meta("crates", [])
			if not crates.is_empty():
				var c0: Vector3 = crates[0][0]
				_qh_log.append("cargo: into a crate blocked=%s, where it is parked blocked=%s" % [
					str(q._hits_cargo(Vector3(c0.x, 0, c0.z + 0.9), 0.0)), str(q._hits_cargo(lp, q._h_yaw))])
				if not q._hits_cargo(Vector3(c0.x, 0, c0.z + 0.9), 0.0) or q._hits_cargo(lp, q._h_yaw):
					_qh_end("FAILED -- the cargo is not solid to it, or it is parked in a crate")
					return
			# and the aircraft goes somewhere, with the quad in it
			var was: Vector3 = q.global_position
			# Moved at the same height over the ground where it lands: moved
			# at the same height in the world, on a slope it was put into the
			# hillside and blew up, taking the hold and the quad with it.
			var from_p: Vector3 = _qh_jet.global_position
			var to_p: Vector3 = from_p + Vector3(30.0, 0.0, -20.0)
			to_p.y += Sim.height_at(to_p.x, to_p.z) - Sim.height_at(from_p.x, from_p.z)
			_qh_jet.global_transform = Transform3D(
				_qh_jet.global_transform.basis.rotated(Vector3.UP, 0.4), to_p)
			_qh_jet.linear_velocity = Vector3.ZERO
			_qh_jet.angular_velocity = Vector3.ZERO
			_qh_phase = "carried"
			_qh_t = 0.0
			_qh_log.append("aircraft moved 36 m and turned 23 deg; quad was at %s" % str(was.round()))
		"carried":
			if _qh_t < 1.0:
				return
			var q: Tank = _qh_quad
			var h: Node3D = _qh_jet.hold_node()
			var drift: float = q.position.distance_to(_qh_local)
			var want: Vector3 = h.global_transform * _qh_local
			_qh_log.append("carried: %.2f m from where it was parked in the hold, %.2f m from where the hold now has it; aircraft intact=%s" % [
				drift, q.global_position.distance_to(want), str(_qh_jet.alive)])
			if not _qh_jet.alive:
				_qh_end("FAILED -- the aircraft was wrecked moving it")
				return
			if drift > 0.3 or q.global_position.distance_to(want) > 0.3:
				_qh_end("FAILED -- not carried with the aircraft")
				return
			_qh_phase = "drive_out"
			_qh_t = 0.0
		"drive_out":
			var q: Tank = _qh_quad
			if q.hold != null:
				q.in_throttle = -0.45
				q.in_steer = _qh_lane(q, false)
				if _qh_t > 30.0:
					_qh_end("FAILED -- never got back out (z %.1f)" % q.position.z)
				return
			if not _qh_out:
				_qh_out = true
				_qh_log.append("off the ramp after %.1f s" % _qh_t)
				q.in_throttle = 0.0
				q.in_brake = true
				_qh_t = 0.0
				return
			if _qh_t < 3.0:
				return
			var g: float = Sim.height_at(q.global_position.x, q.global_position.z)
			var h2: Node3D = _qh_jet.hold_node()
			var lz: float = (h2.global_transform.affine_inverse() * q.global_position).z
			var on: bool = absf(q.global_position.y - g) < 0.6 and not q.freeze
			_qh_log.append("on the ground: %.2f m above it, %.1f m behind the hold, frozen=%s" % [
				q.global_position.y - g, lz, str(q.freeze)])
			_qh_end("ok" if on else "FAILED -- not back on the ground")

## Down the middle of the channel the crates leave, going forward or back:
## heading toward the lane line, and the lane line closing on the middle.
const QH_LANE := -0.10
func _qh_lane(q: Tank, forward: bool) -> float:
	var off: float = q._h_pos.x - QH_LANE
	var yaw: float = wrapf(q._h_yaw, -PI, PI)
	# going forward a positive heading carries it to -x; backing, to +x
	var want: float = clampf(off * 0.9, -0.35, 0.35) * (1.0 if forward else -1.0)
	# a positive steer turns the heading down going forward, up going back
	var st: float = (yaw - want) * 3.0 if forward else (want - yaw) * 3.0
	return clampf(st, -1.0, 1.0)

func _qh_end(result: String) -> void:
	for l in _qh_log:
		print("[quadhold] " + String(l))
	print("[quadhold] RESULT: " + result)
	_qh_on = false
	# in a window, a moment to see where it finished
	_qh_quit = 0.0 if DisplayServer.get_name() == "headless" else 3.0
	if _qh_quit <= 0.0:
		world.get_tree().quit()

## Someone watching: the view follows the quad, behind it outside and inside
## the hold as a driver's would.
func _qh_watch(delta: float) -> void:
	var q: Tank = _qh_quad
	if q == null or not is_instance_valid(q) or not is_instance_valid(q.cam):
		return
	q.cam.current = true
	if q.hold != null:
		q._hold_camera(delta)
		return
	var fwd: Vector3 = -q.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var want: Vector3 = q.global_position - fwd * 6.5 + Vector3(0, 2.6, 0) + q.global_transform.basis.x * 2.0
	q.cam.global_position = q.cam.global_position.lerp(want, clampf(delta * 4.0, 0.0, 1.0)) \
		if q.cam.global_position.distance_to(want) < 30.0 else want
	q.cam.look_at(q.global_position + Vector3(0, 0.8, 0), Vector3.UP)

## --interiortest (preset ramp:c130 / ramp:c17 / ramp:a320): a man walking
## about inside -- up to the flight deck, into the seat at the helm, out of
## it again and back -- with the real movement keys.
var _it_on := false
var _it_t := 0.0
var _it_step := 0
var _it_jet: Aircraft = null
var _it_path: Array = []
var _it_log: Array = []
var _it_frame: Node3D = null

func _interior_test(delta: float) -> void:
	if not _it_on or not world.running:
		return
	_it_t += delta
	match _it_step:
		0:
			if _it_t < 3.0:
				return
			for j in world.parked:
				if is_instance_valid(j) and j is Aircraft and (j as Aircraft).interior() != null:
					_it_jet = j
			if _it_jet == null:
				_it_end("FAILED -- no aircraft with an inside on the ramp")
				return
			var w: Walker = world.walker
			if not is_instance_valid(w):
				_it_end("FAILED -- nobody on foot")
				return
			if _it_jet.has_method("stairs_info") and not _it_jet.stairs_info().is_empty():
				# an airliner: up the stair truck from the ground
				var si: Dictionary = _it_jet.stairs_info()
				var foot: Vector3 = si["foot"]
				var top: Vector3 = si["top"]
				var away: Vector3 = Vector3(foot.x - top.x, 0.0, foot.z - top.z).normalized()
				var st: Vector3 = foot + away * 1.5
				w.global_position = Vector3(st.x, Sim.height_at(st.x, st.z) + 0.05, st.z)
				# then along the galley to the cockpit door and through it
				var cab: Node3D = si["frame"]
				var ex: Dictionary = cab.get_meta("exit")
				var dzm: float = (float(ex["z0"]) + float(ex["z1"])) * 0.5
				var doorway: Dictionary = (cab.get_meta("walk") as Array)[1]
				_it_path = [["world", top + (top - foot).normalized() * 0.5],
					["frame", Vector3(0.0, 0.0, dzm)],
					["frame", Vector3(0.0, 0.0, float(doorway["z0"]) - 0.1)]]
				_it_log.append("%s: stair truck at the door, %.1f m up" % [_it_jet.spec["name"], top.y - foot.y])
			else:
				var h: Node3D = _it_jet.interior()
				var half: Vector3 = h.get_meta("half")
				var walk: Array = h.get_meta("walk")
				var stairs: Dictionary = walk[1]
				var sx: float = (float(stairs["x0"]) + float(stairs["x1"])) * 0.5
				w.enter_frame(h, _it_jet)
				w.position = Vector3(sx, 0.0, float(stairs["z1"]) + 1.0)
				var dfl: float = float(stairs["y0"])
				_it_path = [["frame", Vector3(sx, 0.0, float(stairs["z1"]) - 0.2)],
					["frame", Vector3(sx, dfl, -half.z - 0.9)]]
				_it_log.append("%s: in the hold, the deck %.2f m up a %.1f m stair" % [
					_it_jet.spec["name"], dfl, float(stairs["z1"]) - float(stairs["z0"])])
			_it_step = 1
			_it_t = 0.0
		1:
			# along the path, then to the helm and into the seat
			var w: Walker = world.walker
			if _it_path.is_empty():
				var h: Node3D = w.frame
				if h == null or not h.has_meta("helm"):
					_it_end("FAILED -- not inside anything at the end of the path")
					return
				var helm: Vector3 = h.get_meta("helm")
				if w.position.distance_to(helm) > 0.5:
					if not _it_walk(w, helm, true) or _it_t > 40.0:
						_it_end("FAILED -- could not reach the helm (at %s, helm %s)" % [
							str(w.position.snapped(Vector3.ONE * 0.01)), str(helm)])
					return
				_it_stop()
				_it_log.append("at the helm after %.1f s, %.2f m above the floor of the frame" % [_it_t, w.position.y])
				var roof: float = FlightDeck.roof_at(h, w.position)
				var eye_l: float = (h.global_transform.affine_inverse() * w.body.eye_pos()).y
				_it_log.append("headroom at the helm %.2f m: stooping %.2f, eye %.2f m up, %.2f m under the roof" % [
					roof - w.position.y, w.body.in_stoop, eye_l - w.position.y, roof - eye_l])
				_it_frame = h
				_it_tap(&"interact")
				_it_step = 2
				_it_t = 0.0
				return
			var leg: Array = _it_path[0]
			var inside: bool = leg[0] == "frame"
			if inside and w.frame == null:
				if _it_t > 30.0:
					_it_end("FAILED -- never got inside")
				return
			var target: Vector3 = leg[1]
			var here: Vector3 = w.position if inside else w.global_position
			if Vector2(here.x - target.x, here.z - target.z).length() < 0.4 or (not inside and w.frame != null):
				if not inside and w.frame != null:
					_it_log.append("off the stairs into the %s after %.1f s" % [w.frame.name, _it_t])
					var own: Node = w.frame_owner
					if is_instance_valid(own) and own.has_method("has_cabin_door") and own.has_cabin_door():
						var hf: Vector3 = w.frame.get_meta("half")
						var ex: Dictionary = w.frame.get_meta("exit")
						var out_p := Vector3(-hf.x - 0.3, 0.0, (float(ex["z0"]) + float(ex["z1"])) * 0.5)
						var open_ok: bool = w._frame_floor(out_p, 0.0) != -INF
						own.toggle_cabin_door()
						var shut_blocks: bool = not own.cabin_door_open and w._frame_floor(out_p, 0.0) == -INF
						own.toggle_cabin_door()
						var reopened: bool = own.cabin_door_open and w._frame_floor(out_p, 0.0) != -INF
						_it_log.append("door: open lets him out=%s, shut stops him=%s, opens again=%s" % [
							str(open_ok), str(shut_blocks), str(reopened)])
				elif inside:
					_it_log.append("at %s, %.2f m up, stooping %.2f" % [str(target), here.y, w.body.in_stoop])
				_it_path.pop_front()
				return
			if not _it_walk(w, target, inside) or _it_t > 40.0:
				_it_end("FAILED -- stuck on the way to %s (at %s, y %.2f)" % [str(target),
					str(here.snapped(Vector3.ONE * 0.01)), here.y])
		2:
			if _it_t < 1.5:
				return
			var seated: bool = world.player == _it_jet and not world.on_foot
			_it_log.append("U at the helm: in the seat=%s" % str(seated))
			if not seated:
				_it_end("FAILED -- U at the helm did not put him in the seat")
				return
			world.crew.try_dismount()
			_it_step = 3
			_it_t = 0.0
		3:
			if _it_t < 1.0:
				return
			var w: Walker = world.walker
			var inside_ok: bool = is_instance_valid(w) and w.frame == _it_frame
			_it_log.append("out of the seat: standing in the %s=%s" % [
				_it_frame.name, str(inside_ok)])
			if not inside_ok:
				_it_end("FAILED -- out of the seat but not standing inside")
				return
			if _it_frame.has_meta("exit"):
				# an airliner: back aft through the cockpit door and out
				var ex: Dictionary = _it_frame.get_meta("exit")
				var dzm: float = (float(ex["z0"]) + float(ex["z1"])) * 0.5
				_it_path = [["frame", Vector3(0.0, 0.0, dzm - 0.9)], ["frame", Vector3(0.0, 0.0, dzm)],
					["frame", Vector3(float(ex["x"]) - 0.6, 0.0, dzm)]]
			else:
				var walk: Array = _it_frame.get_meta("walk")
				var stairs: Dictionary = walk[1]
				var sx: float = (float(stairs["x0"]) + float(stairs["x1"])) * 0.5
				_it_path = [["frame", Vector3(sx, float(stairs["y0"]), float(stairs["z0"]) + 0.2)],
					["frame", Vector3(sx, 0.0, float(stairs["z1"]) + 0.8)]]
			_it_step = 4
			_it_t = 0.0
		4:
			var w: Walker = world.walker
			if _it_path.is_empty():
				_it_stop()
				if _it_frame.has_meta("exit"):
					_it_step = 5
					_it_t = 0.0
					return
				_it_log.append("back down on the hold floor: %.2f m up" % w.position.y)
				_it_end("ok" if absf(w.position.y) < 0.05 else "FAILED -- not back on the floor")
				return
			var leg: Array = _it_path[0]
			var target: Vector3 = leg[1]
			if w.frame == null:
				# out of the door: done with the inside
				_it_log.append("out of the door onto the stairs after %.1f s" % _it_t)
				_it_path.clear()
				return
			if Vector2(w.position.x - target.x, w.position.z - target.z).length() < 0.4:
				_it_path.pop_front()
				return
			if not _it_walk(w, target, true) or _it_t > 40.0:
				_it_end("FAILED -- stuck on the way back to %s (at %s)" % [str(target),
					str(w.position.snapped(Vector3.ONE * 0.01))])
		5:
			# down the stair truck to the ground
			var w: Walker = world.walker
			var si: Dictionary = _it_jet.stairs_info()
			var foot: Vector3 = si["foot"]
			var top: Vector3 = si["top"]
			var past: Vector3 = foot + Vector3(foot.x - top.x, 0.0, foot.z - top.z).normalized() * 1.5
			if Vector2(w.global_position.x - past.x, w.global_position.z - past.z).length() > 0.5:
				if not _it_walk(w, past, false) or _it_t > 30.0:
					_it_end("FAILED -- stuck on the stairs at %s" % str(w.global_position.snapped(Vector3.ONE * 0.01)))
				return
			_it_stop()
			var g: float = Sim.height_at(w.global_position.x, w.global_position.z)
			_it_log.append("down the stairs to the ground: %.2f m above it, inside=%s" % [
				w.global_position.y - g, str(w.frame != null)])
			_it_end("ok" if absf(w.global_position.y - g) < 0.3 and w.frame == null else "FAILED -- not on the ground")

## Face `to` and hold forward. False once he has stopped making any headway.
var _it_last := Vector3.INF
var _it_still := 0.0
func _it_walk(w: Walker, to: Vector3, inside: bool) -> bool:
	var here: Vector3 = w.position if inside else w.global_position
	var d := Vector3(to.x - here.x, 0.0, to.z - here.z)
	w.yaw = atan2(-d.x, -d.z)
	Input.action_press(&"pitch_down")
	if _it_last != Vector3.INF and here.distance_to(_it_last) < 0.002:
		_it_still += world.get_physics_process_delta_time()
	else:
		_it_still = 0.0
	_it_last = here
	return _it_still < 2.0

## A real key press for `action`, as a player's would be: `Sim.tapped` reads
## key events, and `Input.action_press` makes none.
func _it_tap(action: StringName) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := (ev as InputEventKey).duplicate() as InputEventKey
			k.pressed = true
			Input.parse_input_event(k)
			var up := k.duplicate() as InputEventKey
			up.pressed = false
			Input.parse_input_event.call_deferred(up)
			return

func _it_stop() -> void:
	Input.action_release(&"pitch_down")
	_it_last = Vector3.INF
	_it_still = 0.0

func _it_end(result: String) -> void:
	_it_stop()
	for l in _it_log:
		print("[interior] " + String(l))
	print("[interior] RESULT: " + result)
	_it_on = false
	world.get_tree().quit()

## --standup (preset free:c130 / free:c17 / free:a320): up out of the seat
## in the air with U, standing inside while the autopilot holds it, and back
## into the seat at the helm.
var _su_on := false
var _su_t := 0.0
var _su_step := 0
var _su_jet: Aircraft = null
var _su_alt := 0.0
var _su_shot := ""
func _stand_up(delta: float) -> void:
	if not _su_on or not world.running:
		return
	_su_t += delta
	match _su_step:
		0:
			if _su_t < 3.0 or not is_instance_valid(world.player):
				return
			_su_jet = world.player
			_su_alt = _su_jet.global_position.y
			print("[standup] %s at %.0f m, %.0f m/s" % [_su_jet.spec["name"], _su_alt,
				_su_jet.linear_velocity.length()])
			world.crew.try_dismount()
			_su_step = 1
			_su_t = 0.0
		1:
			if _su_t < 1.0:
				return
			var w: Walker = world.walker
			var inside: bool = is_instance_valid(w) and w.frame == _su_jet.interior()
			print("[standup] up out of the seat: on foot=%s, standing inside=%s, autopilot %s" % [
				str(world.on_foot), str(inside), _su_jet.ap_mode])
			if _su_shot != "":
				var vc: Camera3D = world.get_viewport().get_camera_3d()
				print("[standup] view from %s (%s), walker cam current=%s, aircraft model visible=%s, interior visible=%s" % [
					str(vc.global_position.round()) if vc else "-", str(vc.get_path()) if vc else "-",
					str(w.cam.current) if is_instance_valid(w) else "-",
					str((_su_jet._model["root"] as Node3D).is_visible_in_tree()),
					str(_su_jet.interior().is_visible_in_tree())])
				world.get_viewport().get_texture().get_image().save_png(_su_shot)
			if not inside:
				_su_finish("FAILED -- not standing inside")
				return
			# TAB while standing: the autopilot is on the menu, and it takes
			world.actions.open_for_foot(_su_jet)
			var ids: Array = world.actions.items.map(func(it: Dictionary) -> String: return String(it["id"]))
			print("[standup] TAB while up: %s" % str(ids))
			if not ids.has("aploiter"):
				_su_finish("FAILED -- no autopilot on the menu while standing")
				return
			world.actions.chose.emit("aploiter")
			world.actions.close()
			_su_step = 2
			_su_t = 0.0
		2:
			if _su_t < 20.0:
				return
			var drift: float = _su_jet.global_position.y - _su_alt
			var bank: float = rad_to_deg(asin(clampf(-_su_jet.global_transform.basis.x.y, -1.0, 1.0)))
			print("[standup] 20 s with nobody in the seat: autopilot %s, banked %.0f deg, %.0f m off the height, alive=%s, %.0f m/s" % [
				_su_jet.ap_mode, bank, drift, str(_su_jet.alive), _su_jet.linear_velocity.length()])
			if _su_jet.ap_mode != "loiter":
				_su_finish("FAILED -- the loiter set from TAB did not stay on")
				return
			if not _su_jet.alive or absf(drift) > 150.0:
				_su_finish("FAILED -- it did not hold on the autopilot")
				return
			var w: Walker = world.walker
			w.position = w.frame.get_meta("helm")
			_it_tap(&"interact")
			_su_step = 3
			_su_t = 0.0
		3:
			if _su_t < 1.0:
				return
			var seated: bool = world.player == _su_jet and not world.on_foot and _su_jet.active
			print("[standup] back in the seat: %s" % str(seated))
			_su_finish("ok" if seated else "FAILED -- could not sit back down")

func _su_finish(r: String) -> void:
	print("[standup] RESULT: " + r)
	_su_on = false
	world.get_tree().quit()

func tick_small_arms(delta: float) -> void:
	_stand_up(delta)
	_interior_test(delta)
	_quad_hold(delta)
	_flame_test(delta)
	if _sa_kit == "" or not world.running:
		return
	if _sa_aim == "" and not is_instance_valid(world.walker):
		return
	_sa_t += delta
	if _sa_aim == "driver":
		_small_arms_driver()
		return
	if _sa_aim == "barrel":
		_small_arms_barrel()
		return
	if _sa_jet == null:
		if _sa_t < 3.0:
			return
		if _sa_aim == "pilot" and is_instance_valid(world.player):
			# KIT,pilot: through the window at whoever sits at the eye of the
			# player's own aircraft, on the ground (--preset=takeoff:a320)
			_sa_jet = world.player
			# held where it is: on the takeoff preset it rolls away
			_sa_jet.freeze = true
			# and crewed: on the preset it waits for a pilot, with the seats empty
			_sa_jet.set("auto", "")
		elif _sa_aim != "" and world.player is Helicopter:
			_sa_jet = world.player
			if _sa_jet.has_method("set_hover_hold"):
				_sa_jet.call("set_hover_hold", true)
		else:
			for j in world.parked:
				if is_instance_valid(j) and j is Aircraft:
					_sa_jet = j
		if _sa_jet == null:
			print("[smallarms] RESULT: FAILED -- nothing parked")
			world.get_tree().quit()
			return
		print("[smallarms] %s at %s, health %.0f" % [_sa_kit, _sa_jet.name, _sa_jet.health])
		_sa_t = 0.0
		return
	if not is_instance_valid(_sa_jet):
		print("[smallarms] after %d rounds: destroyed and gone -- RESULT: FAILED" % _sa_n)
		world.get_tree().quit()
		return
	var g: Dictionary = Firearm.spec(_sa_kit)
	var mag: int = int(g["mag"])
	if _sa_n < mag * 3 and _sa_t > 0.1:
		_sa_t = 0.0
		var c: Vector3 = _sa_jet.global_position + Vector3(0, 0.5, 0)
		var side: Vector3 = _sa_jet.global_transform.basis.x
		var from: Vector3 = c + side * 25.0 + Vector3(0, 0.5, 0)
		var mark: Vector3 = c + Vector3(randf_range(-2, 2), randf_range(-0.5, 0.5), randf_range(-4, 4))
		var rotors: Array = (_sa_jet.spec.get("shape", {}) as Dictionary).get("rotors", [])
		var xf: Transform3D = _sa_jet.global_transform
		if _sa_aim == "pilot":
			var cn: Node3D = _sa_jet.crew[0]["node"] if not _sa_jet.crew.is_empty() else null
			mark = xf * (cn.transform * FlightDeck.HEAD_AT) if cn != null else xf * _sa_jet.cockpit_offset()
			mark += Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))
			# from out on the captain's side, level with the window
			from = mark - side * 25.0
		elif _sa_aim == "tail" and rotors.size() > 1:
			mark = xf * (rotors[1]["pos"] as Vector3) + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), 0)
			from = mark + side * 25.0
		elif _sa_aim == "main" and not rotors.is_empty():
			var hub: Vector3 = xf * (rotors[0]["pos"] as Vector3)
			mark = hub + xf.basis.x * randf_range(1.5, 6.0) * (1.0 if randf() < 0.5 else -1.0) \
				+ xf.basis.z * randf_range(-5.0, 5.0)
			# from off to the side and a little below, outboard of the body
			from = mark + Vector3(0, -4.0, 0) + side * 25.0 * signf((mark - hub).dot(side) + 0.001)
		var aim: Vector3 = (mark - from).normalized()
		# as the other side: rounds pass through their own side's aircraft
		var who: Node = world
		if is_instance_valid(world.walker):
			who = world.walker
		Firearm.fire(world, who, 1 - int(_sa_jet.team), g, from, aim, 0.0)
		_sa_n += 1
		if _sa_n % mag == 0:
			print("[smallarms] after %d rounds (%d magazines): alive=%s health=%.1f lost=%s%s" % [_sa_n,
				int(float(_sa_n) / float(mag)), str(_sa_jet.alive), _sa_jet.health, str(_sa_jet.lost.keys()),
				(" main rotor %.0f tail rotor %.0f" % [float(_sa_jet.get("main_rotor_hp")),
					float(_sa_jet.get("tail_rotor_hp"))]) if _sa_jet is Helicopter else ""])
	elif _sa_n >= mag * 3 and _sa_t > 3.0:
		if _sa_aim == "pilot":
			print("[smallarms] crew alive %s, crew_dead=%s is_alive=%s health=%.1f -- RESULT: %s" % [
				str(_sa_jet.crew.map(func(c: Dictionary) -> bool: return bool(c["alive"]))),
				str(_sa_jet.crew_dead), str(_sa_jet.is_alive()), _sa_jet.health,
				"ok" if not _sa_jet.crew.is_empty() and not bool(_sa_jet.crew[0]["alive"]) else "FAILED"])
			world.get_tree().quit()
			return
		print("[smallarms] RESULT: %s" % ("ok" if _sa_aim != "" or (_sa_jet.alive and _sa_jet.lost.is_empty()) else "FAILED"))
		world.get_tree().quit()
#endregion
