extends Control
## Race HUD + multitouch controls, drawn in code. Handles raw screen touches so
## steering and gas/brake/nitro can be held at the same time.

signal pause_changed(paused: bool)
signal retry_requested
signal menu_requested
signal next_requested

var steer := 0.0
var gas := false
var brake := false
var nitro := false

var speed_kmh := 0.0
var nitro_frac := 1.0
var nitro_on := false
var lap := 1
var total_laps := 3
var race_time := 0.0
var last_lap := 0.0
var countdown_value := 0
var countdown_frac := 0.0
var go_timer := 0.0
var paused := false
var results: Dictionary = {}
var place := 1
var tt := false
var best_text := "--:--.--"
var field := 6
var map_pts := PackedVector2Array()
var map_dots: Array = []

var _touch := {}
var _r := {}
var _ov_pause := {}
var _ov_res := {}
var _sb_idle := {}
var _sb_on := {}
var _font: Font

const BLUE := Color(0.1, 0.65, 1.0)
const ORANGE := Color(1.0, 0.55, 0.1)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_fit_to_viewport()

## The HUD lives under a CanvasLayer, so size it from the real viewport every
## frame it changes (rotation, different phone aspect ratios, stretch).
func _fit_to_viewport() -> void:
	var vs := get_viewport_rect().size
	if vs.x < 100.0:
		return
	if size != vs or position != Vector2.ZERO or _r.is_empty():
		position = Vector2.ZERO
		size = vs
		_layout()

func _style(col: Color, active: bool, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.6 if active else 0.2)
	sb.border_color = Color(col.r, col.g, col.b, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	return sb

func _layout() -> void:
	var s := size
	if s.x < 100.0:
		return
	var m := s.y * 0.05
	var bs := s.y * 0.2
	_r.clear()
	_r["left"] = Rect2(m, s.y - m - bs, bs * 1.15, bs)
	_r["right"] = Rect2(m + bs * 1.15 + m * 0.6, s.y - m - bs, bs * 1.15, bs)
	_r["gas"] = Rect2(s.x - m - bs * 1.5, s.y - m - bs * 1.15, bs * 1.5, bs * 1.15)
	_r["brake"] = Rect2(s.x - m - bs * 1.5 - m * 0.6 - bs * 1.15, s.y - m - bs, bs * 1.15, bs)
	_r["nitro"] = Rect2(s.x - m - bs * 1.0, s.y - m - bs * 1.15 - m * 0.6 - bs * 0.9, bs, bs * 0.9)
	_r["pause"] = Rect2(s.x - m - bs * 0.5, m, bs * 0.5, bs * 0.5)
	var cols := {"left": BLUE, "right": BLUE, "gas": Color(0.2, 1.0, 0.5), "brake": Color(1.0, 0.25, 0.3), "nitro": ORANGE, "pause": Color(0.8, 0.85, 1.0)}
	for id in _r:
		var rad := int(_r[id].size.y * 0.22)
		_sb_idle[id] = _style(cols[id], false, rad)
		_sb_on[id] = _style(cols[id], true, rad)
	var bw := 360.0
	var bh := 64.0
	var cx := s.x * 0.5 - bw * 0.5
	_ov_pause = {
		"resume": Rect2(cx, s.y * 0.34, bw, bh),
		"retry": Rect2(cx, s.y * 0.34 + bh + 16, bw, bh),
		"menu": Rect2(cx, s.y * 0.34 + (bh + 16) * 2, bw, bh),
	}
	_ov_res = {
		"retry": Rect2(s.x * 0.5 - bw - 12, s.y * 0.79, bw, bh),
		"menu": Rect2(s.x * 0.5 + 12, s.y * 0.79, bw, bh),
	}
	for id in ["resume", "retry", "menu", "next"]:
		_sb_idle["ov_" + id] = _style(BLUE, false, 12)

func set_map(p: PackedVector2Array) -> void:
	map_pts = p

func set_paused(p: bool) -> void:
	paused = p
	_touch.clear()
	pause_changed.emit(p)

func _res_rects() -> Dictionary:
	var s := size
	var bw := 300.0
	var bh := 60.0
	var gap := 16.0
	var y := s.y * 0.83
	if results.get("next", false):
		var x0 := s.x * 0.5 - (bw * 3.0 + gap * 2.0) * 0.5
		return {"retry": Rect2(x0, y, bw, bh), "menu": Rect2(x0 + bw + gap, y, bw, bh), "next": Rect2(x0 + (bw + gap) * 2.0, y, bw, bh)}
	var x1 := s.x * 0.5 - bw - gap * 0.5
	return {"retry": Rect2(x1, y, bw, bh), "menu": Rect2(x1 + bw + gap, y, bw, bh)}

func _hit(p: Vector2) -> String:
	if not results.is_empty():
		var rr := _res_rects()
		for id in rr:
			if rr[id].has_point(p):
				return id
		return ""
	if paused:
		for id in _ov_pause:
			if _ov_pause[id].has_point(p):
				return id
		return ""
	for id in ["left", "right", "gas", "brake", "nitro", "pause"]:
		if _r.has(id) and (_r[id] as Rect2).grow(10.0).has_point(p):
			return id
	return ""

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_touch.erase(event.index)
	elif event is InputEventScreenDrag:
		if _touch.has(event.index):
			var id := _hit(event.position)
			if id in ["left", "right", "gas", "brake", "nitro"]:
				_touch[event.index] = id
			else:
				_touch.erase(event.index)

func _on_press(index: int, pos: Vector2) -> void:
	var id := _hit(pos)
	match id:
		"":
			return
		"pause":
			set_paused(true)
		"resume":
			set_paused(false)
		"next":
			next_requested.emit()
		"retry":
			retry_requested.emit()
		"menu":
			menu_requested.emit()
		_:
			_touch[index] = id

func _process(delta: float) -> void:
	_fit_to_viewport()
	go_timer = maxf(0.0, go_timer - delta)
	var v := _touch.values()
	steer = (1.0 if "right" in v else 0.0) - (1.0 if "left" in v else 0.0)
	gas = "gas" in v
	brake = "brake" in v
	nitro = "nitro" in v
	queue_redraw()

func _fmt(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]

func _text(txt: String, pos: Vector2, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font, pos, txt, align, width, fs, col)

func _ctext(txt: String, cx: float, y: float, fs: int, col: Color, outline := 0) -> void:
	var p := Vector2(cx - 400.0, y)
	if outline > 0:
		draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 800.0, fs, outline, Color(0, 0, 0, 0.8))
	draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 800.0, fs, col)

func _btn(id: String) -> void:
	var r: Rect2 = _r[id]
	var on := id in _touch.values()
	draw_style_box(_sb_on[id] if on else _sb_idle[id], r)
	var c := r.get_center()
	match id:
		"left":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r.size.x * 0.22, 0), c + Vector2(r.size.x * 0.14, -r.size.y * 0.28), c + Vector2(r.size.x * 0.14, r.size.y * 0.28)]), Color.WHITE)
		"right":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r.size.x * 0.22, 0), c + Vector2(-r.size.x * 0.14, -r.size.y * 0.28), c + Vector2(-r.size.x * 0.14, r.size.y * 0.28)]), Color.WHITE)
		"pause":
			draw_rect(Rect2(c.x - r.size.x * 0.2, c.y - r.size.y * 0.25, r.size.x * 0.14, r.size.y * 0.5), Color.WHITE)
			draw_rect(Rect2(c.x + r.size.x * 0.06, c.y - r.size.y * 0.25, r.size.x * 0.14, r.size.y * 0.5), Color.WHITE)
		_:
			var fs := int(r.size.y * 0.24)
			_text(id.to_upper(), Vector2(r.position.x, c.y + fs * 0.35), fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _panel(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.1, 0.92)
	sb.border_color = BLUE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	draw_style_box(sb, r)

func _ovbtn(id: String, r: Rect2, label: String) -> void:
	draw_style_box(_sb_idle["ov_" + id], r)
	_text(label, Vector2(r.position.x, r.position.y + r.size.y * 0.66), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw() -> void:
	if size.x < 100.0 or _r.is_empty():
		return
	var s := size
	var m := s.y * 0.05
	var cx := s.x * 0.5

	_text("LAP %d/%d" % [mini(lap, total_laps), total_laps], Vector2(m, m + 30), 34, Color(0.75, 0.9, 1.0))
	_text(_fmt(race_time), Vector2(m, m + 84), 50, Color.WHITE)
	if last_lap > 0.0:
		_text("LAST  " + _fmt(last_lap), Vector2(m, m + 118), 22, Color(0.6, 0.7, 0.85))
	if tt:
		_text("BEST  " + best_text, Vector2(m, m + 168), 30, ORANGE)
	else:
		_text("POS %d/%d" % [place, field], Vector2(m, m + 168), 40, ORANGE if place == 1 else Color.WHITE)

	# Minimap
	if map_pts.size() > 2:
		var mr := Rect2(s.x - m - s.y * 0.1 - 14.0 - 150.0, m, 150.0, 150.0)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.0, 0.02, 0.05, 0.55)
		bg.set_corner_radius_all(10)
		draw_style_box(bg, mr)
		var inner := mr.grow(-12.0)
		var poly := PackedVector2Array()
		for q in map_pts:
			poly.append(inner.position + q * inner.size)
		draw_polyline(poly, Color(1, 1, 1, 0.35), 3.0, true)
		for dd in map_dots:
			var c: Vector2 = inner.position + (dd[0] as Vector2) * inner.size
			draw_circle(c, 7.0 if dd[2] else 4.5, Color.WHITE if dd[2] else dd[1])

	# Speedometer gauge
	var gc := Vector2(cx, s.y - m - 95.0)
	var rad := s.y * 0.14
	draw_arc(gc, rad, deg_to_rad(135), deg_to_rad(405), 48, Color(1, 1, 1, 0.12), 10.0, true)
	var frac := clampf(speed_kmh / 320.0, 0.0, 1.0)
	if frac > 0.01:
		draw_arc(gc, rad, deg_to_rad(135), deg_to_rad(135 + 270 * frac), 48, ORANGE if nitro_on else BLUE, 10.0, true)
	_ctext(str(int(speed_kmh)), gc.x, gc.y + 20, 60, Color.WHITE)
	_ctext("KM/H", gc.x, gc.y + 48, 18, Color(0.6, 0.7, 0.85))

	# Nitro bar
	var nb := Rect2(cx - 150.0, s.y - m * 0.9 - 12.0, 300.0, 12.0)
	draw_rect(nb, Color(1, 1, 1, 0.15))
	draw_rect(Rect2(nb.position, Vector2(nb.size.x * clampf(nitro_frac, 0.0, 1.0), nb.size.y)), ORANGE if nitro_on else BLUE)

	if results.is_empty():
		for id in _r:
			_btn(id)

	if countdown_value > 0:
		var fs := int(180.0 * (1.25 - 0.25 * countdown_frac))
		_ctext(str(countdown_value), cx, s.y * 0.45 + fs * 0.3, fs, Color(1, 1, 1, 1.0 - 0.5 * countdown_frac), 10)
	elif go_timer > 0.0:
		_ctext("GO!", cx, s.y * 0.45 + 50, 170, Color(0.3, 1.0, 0.5, clampf(go_timer / 0.9, 0.0, 1.0)), 10)

	if not results.is_empty():
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
		var pr := Rect2(s.x * 0.24, s.y * 0.04, s.x * 0.52, s.y * 0.9)
		_panel(pr)
		var is_tt: bool = results.get("tt", false)
		_ctext(("TIME TRIAL" if is_tt else "RACE COMPLETE") + "  -  " + String(results["track"]), cx, s.y * 0.11, 28, BLUE)
		if is_tt:
			_ctext(_fmt(results["total"]), cx, s.y * 0.24, 64, Color.WHITE)
			_ctext("BEST LAP %s" % _fmt(results["best"]), cx, s.y * 0.30, 24, Color(0.8, 0.88, 1.0))
		else:
			var rp: int = results["pos"]
			_ctext("POSITION %d / %d" % [rp, results["field"]], cx, s.y * 0.22, 52, ORANGE if rp == 1 else Color.WHITE)
			_ctext("TIME %s     BEST LAP %s" % [_fmt(results["total"]), _fmt(results["best"])], cx, s.y * 0.285, 22, Color(0.8, 0.88, 1.0))
		var lines: Array = results.get("lines", [])
		for i in lines.size():
			_ctext(lines[i][0], cx, s.y * (0.35 if not is_tt else 0.38) + i * 30.0, 24, lines[i][1])
		var rows: Array = results["rows"]
		var x0 := pr.position.x + 36.0
		var iw := pr.size.x - 72.0
		for i in rows.size():
			var row: Dictionary = rows[i]
			var y := s.y * 0.49 + i * 32.0
			if row["player"]:
				draw_rect(Rect2(x0 - 12.0, y - 23.0, iw + 24.0, 30.0), Color(BLUE.r, BLUE.g, BLUE.b, 0.3))
			var col := Color.WHITE if row["player"] else Color(0.8, 0.88, 1.0)
			_text("%d" % row["pos"], Vector2(x0, y), 22, col)
			_text(row["name"], Vector2(x0 + 40.0, y), 22, col)
			_text(row["time"], Vector2(x0, y), 22, col, HORIZONTAL_ALIGNMENT_RIGHT, iw)
		var rr := _res_rects()
		_ovbtn("retry", rr["retry"], "RETRY")
		_ovbtn("menu", rr["menu"], "MAIN MENU")
		if rr.has("next"):
			_ovbtn("next", rr["next"], "NEXT EVENT")
	elif paused:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
		_ctext("PAUSED", cx, s.y * 0.26, 64, Color.WHITE)
		_ovbtn("resume", _ov_pause["resume"], "RESUME")
		_ovbtn("retry", _ov_pause["retry"], "RESTART")
		_ovbtn("menu", _ov_pause["menu"], "MAIN MENU")
