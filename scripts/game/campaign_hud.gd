class_name CampaignHud
extends Control
## The campaign's screens, over the game's own HUD: the title card a mission
## opens on, radio lines as subtitles, the objective and a marker on it, the
## prompt and bar for holding a key, a countdown, and the end screen.

var campaign: Campaign = null

## Where the current objective is, drawn as a marker with its distance.
var marker := Vector3.INF
var prompt := ""
## 0..1 while a key is being held, negative when nothing is.
var progress := -1.0
var countdown := ""

var _font: Font
var _objective := ""
var _obj_t := 0.0
var _obj_done := false
var _lines: Array = []        # [who, text, colour]
var _line_t := 0.0
var _cur: Array = []
var _flash := ""
var _flash_t := 0.0
var _card_t := -1.0
var _card_title := ""
var _card_lines: Array = []
var _end: Control = null

const CARD_SECS := 7.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font

func title_card(title: String, lines: Array) -> void:
	_card_title = title
	_card_lines = lines
	_card_t = 0.0

func say(who: String, text: String, col: Color) -> void:
	_lines.append([who, text, col])
	_log("%s: %s" % [who, text])

func _log(s: String) -> void:
	if OS.has_feature("headless") or OS.is_debug_build():
		print("[campaign %6.1f] %s" % [campaign.elapsed if campaign != null else 0.0, s])

func talking() -> bool:
	return not _lines.is_empty() or not _cur.is_empty()

func set_objective(text: String, at := Vector3.INF) -> void:
	_objective = text
	_log("OBJECTIVE: " + text)
	_obj_t = 0.0
	_obj_done = false
	marker = at
	flash("NEW OBJECTIVE")

func objective_done() -> void:
	if _objective == "":
		return
	_obj_done = true
	_obj_t = 0.0
	marker = Vector3.INF
	flash("OBJECTIVE COMPLETE")

func flash(text: String) -> void:
	_log("== " + text)
	_flash = text
	_flash_t = 0.0

func _process(dt: float) -> void:
	# A Control straight under a CanvasLayer is given no size of its own.
	var vr := get_viewport_rect().size
	if size != vr:
		position = Vector2.ZERO
		size = vr
	if get_tree().paused:
		queue_redraw()
		return
	if _card_t >= 0.0:
		_card_t += dt
		if _card_t > CARD_SECS:
			_card_t = -1.0
	# radio waits for the title card to go
	if _card_t < 0.0 or _card_t > CARD_SECS - 1.5:
		if _cur.is_empty() and not _lines.is_empty():
			_cur = _lines.pop_front()
			_line_t = 0.0
		if not _cur.is_empty():
			_line_t += dt
			if _line_t > maxf(2.6, String(_cur[1]).length() * 0.065):
				_cur = []
	_obj_t += dt
	_flash_t += dt
	if _obj_done and _obj_t > 3.0:
		_objective = ""
		_obj_done = false
	queue_redraw()

# ----------------------------------------------------------------- drawing
func _text(at: Vector2, s: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT,
		w := -1.0) -> void:
	# a shadow first: the street is every colour there is
	draw_string(_font, at + Vector2(1.5, 1.5), s, align, w, px, Color(0, 0, 0, col.a * 0.8))
	draw_string(_font, at, s, align, w, px, col)

func _draw() -> void:
	var vs := size
	if _end != null:
		return
	# the title card: black, then the lines typed out, then fading away
	if _card_t >= 0.0:
		var a := 1.0
		if _card_t > CARD_SECS - 1.5:
			a = clampf((CARD_SECS - _card_t) / 1.5, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.82 * a))
		var y := vs.y * 0.62
		var chars: int = int(_card_t * 28.0)
		_text(Vector2(vs.x * 0.08, y), "\"%s\"" % _card_title, 40, Color(1, 1, 1, a))
		y += 46.0
		for l in _card_lines:
			var s := String(l)
			var shown := s.substr(0, clampi(chars, 0, s.length()))
			chars -= s.length() + 6
			_text(Vector2(vs.x * 0.08, y), shown, 20, Color(0.75, 0.9, 0.8, a))
			y += 28.0
	# objective, top left
	if _objective != "":
		var col := Color(0.6, 1.0, 0.65) if _obj_done else Color(1, 1, 1)
		_text(Vector2(28, 132), "OBJECTIVE", 13, Color(1.0, 0.82, 0.45, 0.9))
		_text(Vector2(28, 154), ("✓ " if _obj_done else "") + _objective, 18, col)
	# the flash in the middle
	if _flash != "" and _flash_t < 2.6:
		var fa: float = clampf(minf(_flash_t * 4.0, (2.6 - _flash_t) * 1.5), 0.0, 1.0)
		_text(Vector2(0, vs.y * 0.24), _flash, 24, Color(1.0, 0.9, 0.55, fa),
			HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if countdown != "":
		_text(Vector2(0, vs.y * 0.17), countdown, 22, Color(1.0, 0.6, 0.45),
			HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if prompt != "":
		_text(Vector2(0, vs.y * 0.6), prompt, 18, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if progress >= 0.0:
		var bw := 260.0
		var r := Rect2(Vector2((vs.x - bw) * 0.5, vs.y * 0.6 + 14.0), Vector2(bw, 8))
		draw_rect(r, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position, Vector2(bw * clampf(progress, 0.0, 1.0), 8)), Color(1.0, 0.85, 0.4))
	# radio, bottom centre
	if not _cur.is_empty():
		var who := String(_cur[0])
		var line := String(_cur[1])
		var y := vs.y - 150.0
		var full := "%s:  %s" % [who, line]
		var w: float = _font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var x: float = (vs.x - w) * 0.5
		draw_rect(Rect2(Vector2(x - 14, y - 22), Vector2(w + 28, 32)), Color(0, 0, 0, 0.45))
		_text(Vector2(x, y), who + ":", 19, _cur[2])
		var ww: float = _font.get_string_size(who + ":  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		_text(Vector2(x + ww, y), line, 19, Color(0.95, 0.95, 0.95))
	_draw_marker(vs)
	_draw_friends()

## The camera the player is seeing through, and how its picture maps onto
## the screen: the gunship's sensor page draws its own camera full screen.
func _view() -> Array:
	var w: World = campaign.world if campaign != null else null
	if w != null and w.gunning and w.pod != null and w.pod.fullscreen and is_instance_valid(w.pod._cam):
		var vp: SubViewport = w.pod._vp
		return [w.pod._cam, size / Vector2(vp.size)]
	return [get_viewport().get_camera_3d(), Vector2.ONE]

func _draw_marker(vs: Vector2) -> void:
	if marker == Vector3.INF or campaign == null:
		return
	var v: Array = _view()
	var cam: Camera3D = v[0]
	if cam == null:
		return
	var at := marker + Vector3(0, 2.0, 0)
	var behind: bool = cam.is_position_behind(at)
	var p: Vector2 = cam.unproject_position(at) * (v[1] as Vector2)
	if behind:
		p = vs - p
	var inset := 40.0
	var off: bool = behind or p.x < inset or p.y < inset or p.x > vs.x - inset or p.y > vs.y - inset
	p = Vector2(clampf(p.x, inset, vs.x - inset), clampf(p.y, inset, vs.y - inset))
	if behind:
		p.y = vs.y - inset
	var col := Color(1.0, 0.85, 0.35, 0.95)
	var d := 0.0
	var m: Node3D = campaign.me()
	if m != null:
		d = m.global_position.distance_to(marker)
	var pts := PackedVector2Array([p + Vector2(-9, -16), p + Vector2(9, -16), p])
	draw_colored_polygon(pts, col)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.7), 1.5)
	var label := ("%d m" % int(d)) if d < 2000.0 else ("%.1f km" % (d / 1000.0))
	_text(p + Vector2(-40, -22), label, 14, col if not off else Color(col, 0.7),
		HORIZONTAL_ALIGNMENT_CENTER, 80)

## Over the gunship's picture, every man of ours carries a strobe: a small
## blue diamond, so that the people being covered are not the people shot.
func _draw_friends() -> void:
	if campaign == null or not campaign.world.gunning or not is_instance_valid(campaign.world.cqb):
		return
	var v: Array = _view()
	var cam: Camera3D = v[0]
	if cam == null:
		return
	var blink: bool = fmod(campaign.elapsed, 0.8) < 0.5
	for s in campaign.world.cqb.friends_of(0):
		if not is_instance_valid(s) or not (s is Soldier) or not s.is_alive():
			continue
		var at: Vector3 = (s as Node3D).global_position + Vector3(0, 1.8, 0)
		if cam.is_position_behind(at):
			continue
		var p: Vector2 = cam.unproject_position(at) * (v[1] as Vector2)
		var r := 5.0
		var dia := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r),
			p + Vector2(-r, 0), p + Vector2(0, -r)])
		draw_polyline(dia, Color(0.4, 0.8, 1.0, 1.0 if blink else 0.5), 2.0)

# --------------------------------------------------------------- the end
func end_screen(ok: bool, title: String, reason: String, stats: Array, next_ok: bool,
		finale: bool) -> void:
	close_end()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position = Vector2(size.x * 0.5 - 260.0, size.y * 0.26)
	box.add_theme_constant_override("separation", 10)
	shade.add_child(box)
	var head := Label.new()
	head.text = "MISSION COMPLETE" if ok else "MISSION FAILED"
	head.add_theme_font_size_override("font_size", 40)
	head.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.45, 0.4))
	box.add_child(head)
	var sub := Label.new()
	sub.text = "\"%s\"" % title + ("" if reason == "" else "\n" + reason)
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)
	if finale:
		var fin := Label.new()
		fin.text = "The city held. The campaign is over — thank you for playing."
		fin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fin.add_theme_font_size_override("font_size", 16)
		fin.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		box.add_child(fin)
	for s in stats:
		var l := Label.new()
		l.text = String(s)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", Color(0.7, 0.78, 0.86))
		box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	if next_ok:
		_button(row, "NEXT MISSION", func() -> void: campaign.play(campaign.index + 1))
	_button(row, "RETRY" if not ok else "PLAY AGAIN", func() -> void: campaign.play(campaign.index))
	_button(row, "HANGAR", func() -> void: campaign.to_hangar())
	_end = shade
	queue_redraw()

func close_end() -> void:
	if _end != null:
		_end.queue_free()
		_end = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _button(parent: Control, t: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(160, 48)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	parent.add_child(b)
