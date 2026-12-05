extends Node3D
## Main menu: 3D showcase (car on a turntable, sweeping camera) + code-built UI.

const CarBuilder = preload("res://scripts/vehicles/car_builder.gd")
const CarDefs = preload("res://scripts/systems/car_defs.gd")
const TrackDefs = preload("res://scripts/systems/track_defs.gd")
const CareerDefs = preload("res://scripts/systems/career_defs.gd")
const BLUE := Color(0.1, 0.65, 1.0)

var cam: Camera3D
var car: Node3D
var fade: ColorRect
var toast: Label
var modal: PanelContainer
var modal_title: Label
var modal_body: Label
var modal_buttons: VBoxContainer
var profile_label: Label
var _t := 0.0
var _starting := false
var _garage_open := false
var _view_car := 0

func _ready() -> void:
	_build_scene()
	_build_ui()

func _process(delta: float) -> void:
	_t += delta
	var a := 0.75 + (0.0 if _garage_open else sin(_t * 0.3) * 0.5)
	var r := 11.0 + sin(_t * 0.2) * 0.8
	cam.position = Vector3(sin(a) * r, 1.5 + sin(_t * 0.5) * 0.3, -cos(a) * r)
	cam.look_at(Vector3(0, 0.7, 0), Vector3.UP)

func _input(event: InputEvent) -> void:
	# Garage: drag a finger across the 3D view to spin the car.
	if _garage_open and event is InputEventScreenDrag and event.position.x > 420.0:
		car.rotation.y += event.relative.x * 0.012

func _emissive(c: Color, e := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.45)
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = GameState.quality >= 2
	env.glow_intensity = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.04, 0.09)
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.02, 0.025, 0.035)
	fm.metallic = 0.8
	fm.roughness = 0.25
	floor_mi.material_override = fm
	floor_mi.position.y = -0.2
	add_child(floor_mi)

	var plat := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 4.4
	cm.bottom_radius = 4.6
	cm.height = 0.2
	plat.mesh = cm
	plat.material_override = fm
	plat.position.y = -0.1
	add_child(plat)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.3
	tm.outer_radius = 4.5
	ring.mesh = tm
	ring.material_override = _emissive(BLUE)
	ring.position.y = 0.0
	add_child(ring)

	for i in 7:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 7.0 + (i % 3) * 3.0, 0.25)
		bar.mesh = bm
		bar.material_override = _emissive(BLUE if i % 2 == 0 else Color(1.0, 0.2, 0.7))
		bar.position = Vector3(-12.0 + i * 4.0, bm.size.y * 0.5, -14.0)
		add_child(bar)

	_set_showroom_car()

	var key := SpotLight3D.new()
	key.position = Vector3(5, 8, -7)
	key.light_energy = 9.0
	key.spot_range = 30.0
	key.spot_angle = 38.0
	key.light_color = Color(0.9, 0.95, 1.0)
	add_child(key)
	key.look_at(Vector3(0, 0.5, 0), Vector3.UP)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-5, 2.5, -4)
	fill.light_color = BLUE
	fill.light_energy = 3.5
	fill.omni_range = 16.0
	add_child(fill)
	var rim := OmniLight3D.new()
	rim.position = Vector3(4, 2.5, 5)
	rim.light_color = Color(1.0, 0.25, 0.7)
	rim.light_energy = 3.0
	rim.omni_range = 16.0
	add_child(rim)

	cam = Camera3D.new()
	cam.fov = 42.0
	cam.h_offset = -4.2
	add_child(cam)
	cam.make_current()

func _style_btn(b: Button, primary: bool) -> void:
	var dis := StyleBoxFlat.new()
	dis.bg_color = Color(0.04, 0.05, 0.08, 0.6)
	dis.border_color = Color(0.25, 0.3, 0.4)
	dis.border_width_left = 5
	dis.set_corner_radius_all(4)
	dis.content_margin_left = 18
	dis.content_margin_top = 8
	dis.content_margin_bottom = 8
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.55, 0.65))
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		var a := 0.9 if st != "normal" else 0.7
		sb.bg_color = Color(0.1, 0.45, 0.8, a) if (primary or st != "normal") else Color(0.04, 0.06, 0.1, a)
		sb.border_color = BLUE
		sb.border_width_left = 5
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(300, 50)

func _make_btn(text: String, primary: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	_style_btn(b, primary)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _label(text: String, size: int, col: Color, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.3, 0.6))
	return l

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.9))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var shade := TextureRect.new()
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.5
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var col := VBoxContainer.new()
	col.position = Vector2(56, 28)
	col.add_theme_constant_override("separation", 6)
	root.add_child(col)
	col.add_child(_label("VORTEX", 84, Color.WHITE, 6))
	col.add_child(_label("RACING", 44, BLUE))
	col.add_child(_label("BEYOND THE LIMIT", 18, Color(0.6, 0.7, 0.85)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)
	col.add_child(_make_btn("QUICK RACE", true, _open_setup.bind(true)))
	col.add_child(_make_btn("CAREER", false, _open_career.bind(0)))
	col.add_child(_make_btn("GARAGE", false, _open_garage))
	col.add_child(_make_btn("EVENTS", false, _open_events))
	col.add_child(_make_btn("CAR COLLECTION", false, _open_setup.bind(false)))
	col.add_child(_make_btn("SETTINGS", false, _open_settings))
	col.add_child(_make_btn("CREDITS", false, _open_credits))

	var foot := _label("VAYORA GAMING   |   v0.1.0  PHASE 1", 14, Color(0.45, 0.55, 0.7))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(56, 690)
	root.add_child(foot)

	var pp := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.03, 0.05, 0.1, 0.8)
	psb.border_color = BLUE
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(8)
	psb.set_content_margin_all(12)
	pp.add_theme_stylebox_override("panel", psb)
	pp.anchor_left = 1.0
	pp.anchor_right = 1.0
	pp.offset_left = -296.0
	pp.offset_right = -56.0
	pp.offset_top = 28.0
	pp.custom_minimum_size = Vector2(240, 0)
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile_label = _label("", 18, Color.WHITE)
	pp.add_child(profile_label)
	root.add_child(pp)
	_refresh_profile()

	toast = _label("", 24, Color.WHITE, 0)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.position = Vector2(500, 640)
	toast.modulate.a = 0.0
	root.add_child(toast)

	modal = PanelContainer.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.03, 0.05, 0.1, 0.96)
	msb.border_color = BLUE
	msb.set_border_width_all(2)
	msb.set_corner_radius_all(14)
	msb.set_content_margin_all(24)
	modal.add_theme_stylebox_override("panel", msb)
	modal.position = Vector2(440, 150)
	modal.custom_minimum_size = Vector2(400, 0)
	modal.visible = false
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	modal.add_child(mv)
	modal_title = _label("", 34, BLUE)
	modal_body = _label("", 20, Color(0.85, 0.9, 1.0))
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.custom_minimum_size = Vector2(380, 0)
	modal_buttons = VBoxContainer.new()
	modal_buttons.add_theme_constant_override("separation", 8)
	mv.add_child(modal_title)
	mv.add_child(modal_body)
	mv.add_child(modal_buttons)
	root.add_child(modal)

	var fl := CanvasLayer.new()
	fl.layer = 10
	add_child(fl)
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fade)

func _refresh_profile() -> void:
	var t: Dictionary = TrackDefs.TRACKS[GameState.selected_track]
	profile_label.text = "PLAYER 01\nCREDITS  %s\nCAREER  %d/%d STARS\n%s\nBEST  %s" % [GameState.fmt_int(GameState.credits), GameState.career_total_stars(), GameState.career_stars.size() * 3, t["name"], GameState.format_time(GameState.best_for(GameState.selected_track))]

func _soon(title: String, phase: String) -> void:
	_toast("%s arrives in %s" % [title, phase])

func _toast(msg: String) -> void:
	toast.text = msg
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)

func _show_modal(title: String, body: String) -> void:
	modal_buttons.remove_theme_constant_override("separation")
	modal.size = Vector2.ZERO
	modal_title.text = title
	modal_body.text = body
	modal_body.visible = true
	modal.position = Vector2(440, 150)
	for c in modal_buttons.get_children():
		c.queue_free()
	modal.visible = true

func _open_credits() -> void:
	_show_modal("CREDITS", "VORTEX RACING\nA Vayora Gaming production\nDeveloped by Vayora Ltd\n\nBuilt with Godot Engine (MIT license).\nAll cars, tracks and visuals are original and procedurally generated.")
	modal_buttons.add_child(_make_btn("BACK", true, _close_modal))

func _open_settings() -> void:
	_show_modal("SETTINGS", "")
	var gfx := _make_btn("", false, func(): pass)
	var fps := _make_btn("", false, func(): pass)
	var refresh := func():
		gfx.text = "GRAPHICS:  " + GameState.quality_name()
		fps.text = "FRAME RATE:  %d FPS" % GameState.fps_cap
	for c in gfx.pressed.get_connections():
		gfx.pressed.disconnect(c["callable"])
	for c in fps.pressed.get_connections():
		fps.pressed.disconnect(c["callable"])
	gfx.pressed.connect(func():
		GameState.cycle_quality()
		refresh.call())
	fps.pressed.connect(func():
		GameState.toggle_fps()
		refresh.call())
	refresh.call()
	modal_buttons.add_child(gfx)
	modal_buttons.add_child(fps)
	modal_buttons.add_child(_make_btn("BACK", true, _close_modal))

func _set_showroom_car(idx := -1) -> void:
	if idx < 0:
		idx = GameState.selected_car
	var rot := 0.0
	if car != null:
		rot = car.rotation.y
		car.queue_free()
	var d: Dictionary = CarDefs.CARS[idx]
	car = CarBuilder.build(GameState.paint_color(idx), d["style"])
	car.rotation.y = rot
	add_child(car)

func _open_setup(race_mode: bool) -> void:
	_show_modal("QUICK RACE" if race_mode else "CAR COLLECTION", "")
	modal.position = Vector2(390, 20)
	modal_body.visible = false
	var car_btn := _make_btn("", false, Callable())
	var tag := _label("", 18, Color(0.6, 0.7, 0.85))
	var bars := {}
	modal_buttons.add_child(car_btn)
	modal_buttons.add_child(tag)
	for key in ["SPEED", "ACCEL", "HANDLING", "NITRO"]:
		var row := HBoxContainer.new()
		var lbl := _label(key, 16, Color(0.8, 0.88, 1.0))
		lbl.custom_minimum_size = Vector2(110, 0)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(240, 16)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lbl)
		row.add_child(bar)
		modal_buttons.add_child(row)
		bars[key] = bar
	var track_btn := _make_btn("", false, Callable())
	var track_sub := _label("", 16, Color(0.6, 0.7, 0.85))
	var diff_btn := _make_btn("", false, Callable())
	if race_mode:
		modal_buttons.add_child(track_btn)
		modal_buttons.add_child(track_sub)
		modal_buttons.add_child(diff_btn)
	var refresh := func():
		var d: Dictionary = CarDefs.CARS[GameState.selected_car]
		car_btn.text = "CAR:  " + d["name"]
		tag.text = d["tag"] if GameState.owned[GameState.selected_car] else "LOCKED  -  unlock in Garage or Career"
		var sb := CarDefs.stat_bars(d)
		for k in sb:
			bars[k].value = sb[k]
		var t: Dictionary = TrackDefs.TRACKS[GameState.selected_track]
		track_btn.text = "TRACK:  " + t["name"]
		track_sub.text = "%s  -  %d laps" % [t["sub"], t["laps"]]
		diff_btn.text = "DIFFICULTY:  " + TrackDefs.DIFFICULTY[GameState.difficulty]
		_set_showroom_car()
		_refresh_profile()
	if not GameState.owned[GameState.selected_car]:
		GameState.selected_car = 0
	car_btn.pressed.connect(func():
		if race_mode:
			GameState.selected_car = GameState.next_owned(GameState.selected_car)
		else:
			GameState.selected_car = (GameState.selected_car + 1) % CarDefs.CARS.size()
		GameState.save_data()
		refresh.call())
	track_btn.pressed.connect(func():
		GameState.selected_track = (GameState.selected_track + 1) % TrackDefs.TRACKS.size()
		GameState.save_data()
		refresh.call())
	diff_btn.pressed.connect(func():
		GameState.difficulty = (GameState.difficulty + 1) % 3
		GameState.save_data()
		refresh.call())
	if race_mode:
		modal_buttons.add_child(_make_btn("START RACE", true, func():
			GameState.race_cfg = GameState.cfg_quick()
			_start_race()))
	modal_buttons.add_child(_make_btn("BACK", false, _close_modal))
	refresh.call()

func _small_btn(text: String, primary := false, cb := Callable()) -> Button:
	var b := _make_btn(text, primary, cb)
	b.custom_minimum_size = Vector2(340, 42)
	b.add_theme_font_size_override("font_size", 20)
	return b

func _stat_rows(bars: Dictionary) -> void:
	for key in ["SPEED", "ACCEL", "HANDLING", "NITRO"]:
		var row := HBoxContainer.new()
		var lbl := _label(key, 15, Color(0.8, 0.88, 1.0))
		lbl.custom_minimum_size = Vector2(110, 0)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(230, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lbl)
		row.add_child(bar)
		modal_buttons.add_child(row)
		bars[key] = bar

func _close_modal() -> void:
	modal.visible = false
	modal_body.visible = true
	if _garage_open:
		_garage_open = false
		_set_showroom_car()
	_refresh_profile()

# ---------------------------------------------------------------- Garage
func _open_garage() -> void:
	_show_modal("GARAGE", "")
	modal.position = Vector2(390, 10)
	modal_body.visible = false
	modal_buttons.add_theme_constant_override("separation", 5)
	_garage_open = true
	_view_car = GameState.selected_car
	var cash := _label("", 20, Color(1.0, 0.8, 0.3))
	var car_btn := _small_btn("")
	var tag := _label("", 15, Color(0.6, 0.7, 0.85))
	var bars := {}
	var up_btns := {}
	var paint_btn := _small_btn("")
	var act_btn := _small_btn("", true)
	modal_buttons.add_child(cash)
	modal_buttons.add_child(car_btn)
	modal_buttons.add_child(tag)
	_stat_rows(bars)
	for kind in GameState.KINDS:
		var b := _small_btn("")
		up_btns[kind] = b
		modal_buttons.add_child(b)
	modal_buttons.add_child(paint_btn)
	modal_buttons.add_child(act_btn)
	modal_buttons.add_child(_small_btn("BACK", false, _close_modal))
	var refresh := func():
		var i: int = _view_car
		var d: Dictionary = CarDefs.CARS[i]
		var own: bool = GameState.owned[i]
		cash.text = "CREDITS  " + GameState.fmt_int(GameState.credits)
		car_btn.text = "%s%s" % [d["name"], "" if own else "   (LOCKED)"]
		tag.text = d["tag"]
		var bd := CarDefs.stat_bars(GameState.effective_def(i))
		for k in bd:
			bars[k].value = bd[k]
		var ups := GameState.upgrades_of(i)
		for kind in GameState.KINDS:
			var lvl: int = ups[kind]
			var cost := GameState.upgrade_cost(lvl)
			up_btns[kind].text = "%s  LV %d/5   %s" % [String(kind).to_upper(), lvl, "MAX" if lvl >= GameState.MAX_LEVEL else "UPGRADE  " + GameState.fmt_int(cost)]
			up_btns[kind].disabled = not own or lvl >= GameState.MAX_LEVEL
		paint_btn.text = "PAINT:  " + String(CarDefs.PAINTS[GameState.paint[i]]["name"])
		paint_btn.disabled = not own
		if not own:
			act_btn.text = "UNLOCK  -  " + GameState.fmt_int(CarDefs.PRICES[i])
			act_btn.disabled = false
		elif GameState.selected_car == i:
			act_btn.text = "SELECTED"
			act_btn.disabled = true
		else:
			act_btn.text = "SELECT FOR RACING"
			act_btn.disabled = false
		_set_showroom_car(i)
		_refresh_profile()
	car_btn.pressed.connect(func():
		_view_car = (_view_car + 1) % CarDefs.CARS.size()
		refresh.call())
	for kind in GameState.KINDS:
		up_btns[kind].pressed.connect(func():
			var err := GameState.buy_upgrade(_view_car, kind)
			if err != "":
				_toast(err)
			refresh.call())
	paint_btn.pressed.connect(func():
		GameState.paint[_view_car] = (int(GameState.paint[_view_car]) + 1) % CarDefs.PAINTS.size()
		GameState.save_data()
		refresh.call())
	act_btn.pressed.connect(func():
		if not GameState.owned[_view_car]:
			var err := GameState.buy_car(_view_car)
			if err != "":
				_toast(err)
		else:
			GameState.selected_car = _view_car
			GameState.save_data()
		refresh.call())
	refresh.call()

# ---------------------------------------------------------------- Career
func _open_career(page: int) -> void:
	var events: Array = CareerDefs.EVENTS
	var per := 4
	var pages := (events.size() + per - 1) / per
	page = clampi(page, 0, pages - 1)
	_show_modal("CAREER   %d/%d STARS" % [GameState.career_total_stars(), events.size() * 3], "")
	modal.position = Vector2(390, 20)
	modal_body.visible = false
	modal_buttons.add_theme_constant_override("separation", 6)
	for i in range(page * per, mini(page * per + per, events.size())):
		var ev: Dictionary = events[i]
		var st: int = GameState.career_stars[i]
		var unlocked := GameState.career_unlocked(i)
		var kind := "TIME TRIAL" if ev["type"] == "tt" else "%d LAPS" % ev["laps"]
		var b := _small_btn("%02d  %s   %s" % [i + 1, ev["name"], ("*".repeat(st) + "-".repeat(3 - st)) if unlocked else "LOCKED"])
		b.custom_minimum_size = Vector2(420, 48)
		b.disabled = not unlocked
		b.pressed.connect(_open_event_brief.bind(i))
		modal_buttons.add_child(b)
		var sub := _label("%s  -  %s  -  REWARD %s" % [TrackDefs.TRACKS[ev["track"]]["name"], kind, GameState.fmt_int(ev["reward"])], 14, Color(0.6, 0.7, 0.85))
		modal_buttons.add_child(sub)
	var nav := HBoxContainer.new()
	var prev := _small_btn("PREV", false, _open_career.bind(page - 1))
	var nxt := _small_btn("NEXT", false, _open_career.bind(page + 1))
	prev.custom_minimum_size = Vector2(205, 42)
	nxt.custom_minimum_size = Vector2(205, 42)
	prev.disabled = page == 0
	nxt.disabled = page >= pages - 1
	nav.add_child(prev)
	nav.add_child(nxt)
	modal_buttons.add_child(nav)
	modal_buttons.add_child(_small_btn("BACK", false, _close_modal))

func _open_event_brief(e: int) -> void:
	var ev: Dictionary = CareerDefs.EVENTS[e]
	var is_tt: bool = ev["type"] == "tt"
	var t: Dictionary = TrackDefs.TRACKS[ev["track"]]
	var lines := "%s\n" % t["name"]
	if is_tt:
		var m: Array = t["medals"]
		lines += "TIME TRIAL  -  %d LAPS\nGOLD %s   SILVER %s   BRONZE %s" % [t["laps"], GameState.format_time(m[0]), GameState.format_time(m[1]), GameState.format_time(m[2])]
	else:
		lines += "RACE  -  %d LAPS  -  5 RIVALS\nFinish top 3: 1st = 3 stars" % ev["laps"]
	lines += "\nREWARD up to %s credits" % GameState.fmt_int(ev["reward"])
	if int(ev["unlock"]) >= 0 and not GameState.owned[ev["unlock"]]:
		lines += "\nUNLOCKS: " + String(CarDefs.CARS[ev["unlock"]]["name"])
	_show_modal("%02d  %s" % [e + 1, ev["name"]], lines)
	modal.position = Vector2(390, 60)
	modal_buttons.add_theme_constant_override("separation", 8)
	if not GameState.owned[GameState.selected_car]:
		GameState.selected_car = 0
	var car_btn := _small_btn("")
	var refresh := func():
		car_btn.text = "CAR:  " + String(CarDefs.CARS[GameState.selected_car]["name"])
		_set_showroom_car()
	car_btn.pressed.connect(func():
		GameState.selected_car = GameState.next_owned(GameState.selected_car)
		GameState.save_data()
		refresh.call())
	modal_buttons.add_child(car_btn)
	modal_buttons.add_child(_small_btn("START EVENT", true, func():
		GameState.race_cfg = GameState.cfg_career(e)
		_start_race()))
	modal_buttons.add_child(_small_btn("BACK", false, _open_career.bind(e / 4)))
	refresh.call()

# ---------------------------------------------------------------- Events (Time Trial)
func _open_events() -> void:
	_show_modal("EVENTS  -  TIME TRIAL", "")
	modal.position = Vector2(390, 50)
	modal_body.visible = true
	modal_buttons.add_theme_constant_override("separation", 8)
	if not GameState.owned[GameState.selected_car]:
		GameState.selected_car = 0
	var track_btn := _small_btn("")
	var car_btn := _small_btn("")
	var refresh := func():
		var t: Dictionary = TrackDefs.TRACKS[GameState.selected_track]
		var m: Array = t["medals"]
		track_btn.text = "TRACK:  " + String(t["name"])
		car_btn.text = "CAR:  " + String(CarDefs.CARS[GameState.selected_car]["name"])
		modal_body.text = "%d laps against the clock.\nYOUR BEST  %s\nGOLD %s   SILVER %s   BRONZE %s" % [t["laps"], GameState.format_time(GameState.tt_for(GameState.selected_track)), GameState.format_time(m[0]), GameState.format_time(m[1]), GameState.format_time(m[2])]
		_set_showroom_car()
		_refresh_profile()
	track_btn.pressed.connect(func():
		GameState.selected_track = (GameState.selected_track + 1) % TrackDefs.TRACKS.size()
		GameState.save_data()
		refresh.call())
	car_btn.pressed.connect(func():
		GameState.selected_car = GameState.next_owned(GameState.selected_car)
		GameState.save_data()
		refresh.call())
	modal_buttons.add_child(track_btn)
	modal_buttons.add_child(car_btn)
	modal_buttons.add_child(_small_btn("START TIME TRIAL", true, func():
		GameState.race_cfg = GameState.cfg_tt(GameState.selected_track)
		_start_race()))
	modal_buttons.add_child(_small_btn("BACK", false, _close_modal))
	refresh.call()

func _start_race() -> void:
	if _starting:
		return
	_starting = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/racing/race.tscn"))
