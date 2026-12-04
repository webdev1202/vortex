extends Node3D
## Race controller: builds the scene (environment, track, six cars, camera,
## HUD), runs countdown -> race -> finish, counts checkpoints and laps for every
## car, ranks the field, resolves car-to-car collisions and builds the results.

const Track = preload("res://scripts/gameplay/track.gd")
const Vehicle = preload("res://scripts/vehicles/vehicle.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const TrackDefs = preload("res://scripts/systems/track_defs.gd")
const CarDefs = preload("res://scripts/systems/car_defs.gd")
const AIDriver = preload("res://scripts/ai/ai_driver.gd")

enum State { COUNTDOWN, RACING, FINISHED }

const PLAYER_SLOT := 3
const AI_NAMES := ["VEGA", "RYKER", "MAKO", "SABLE", "ORION", "JETT"]

var test_mode := false          # used by tests (manual stepping, no real input)
var laps_override := 0
var state := State.COUNTDOWN
var total_laps := 3
var race_time := 0.0
var countdown := 3.0

var track
var track_def: Dictionary
var car                         # the player's Vehicle
var player_r: Dictionary
var racers: Array = []          # one Dictionary per car (see _make_racer)
var cps: Array = []
var cam: Camera3D
var hud
var speed_lines: ColorRect
var fade: ColorRect

var _cam_dir := Vector3(0, 0, -1)
var _shake := 0.0

func _ready() -> void:
	track_def = TrackDefs.TRACKS[GameState.selected_track]
	total_laps = laps_override if laps_override > 0 else int(track_def["laps"])
	_build_environment(track_def)
	track = Track.new()
	add_child(track)
	track.build(track_def)
	var n: int = track.count
	cps = [0, n / 4, n / 2, (3 * n) / 4]
	_spawn_racers()

	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.1
	cam.far = 1200.0
	add_child(cam)
	cam.make_current()
	_cam_dir = track.tangents[player_r["last_idx"]]

	_build_ui()
	_update_camera(0.0)
	if test_mode:
		set_physics_process(false)

func _make_racer(def: Dictionary, nm: String, is_player: bool, slot: int, skill: float) -> Dictionary:
	var n: int = track.count
	var row := slot / 2
	var col := slot % 2
	var idx := n - 4 - row * 3
	var lat: float = (-0.4 if col == 0 else 0.4) * track.half_width * 0.8
	var v := Vehicle.new()
	add_child(v)
	v.setup(def["color"], track, def)
	v.place(track.pts[idx] + track.rights[idx] * lat, track.yaw_at(idx), idx)
	var r := {
		"car": v, "ai": null, "name": nm, "player": is_player, "color": def["color"],
		"lap": 1, "next_cp": 1, "prog": float(idx - n), "last_idx": idx,
		"finished": false, "finish_time": 0.0, "lap_times": [], "lap_start": 0.0,
	}
	if not is_player:
		var ai := AIDriver.new()
		ai.car = v
		ai.track = track
		ai.skill = skill
		ai.lane = lat
		ai.lane_now = lat
		r["ai"] = ai
	return r

func _spawn_racers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.selected_track * 100 + GameState.difficulty * 10 + GameState.selected_car
	var base: float = TrackDefs.AI_SKILL[GameState.difficulty]
	var others: Array = []
	for i in CarDefs.CARS.size():
		if i != GameState.selected_car:
			others.append(i)
	var slots: Array = []
	for s in 6:
		if s != PLAYER_SLOT:
			slots.append(s)
	for k in others.size():
		var d: Dictionary = CarDefs.CARS[others[k]]
		var sk := base + rng.randf_range(-0.025, 0.025)
		racers.append(_make_racer(d, AI_NAMES[k], false, slots[k], sk))
	player_r = _make_racer(CarDefs.CARS[GameState.selected_car], "YOU", true, PLAYER_SLOT, 1.0)
	racers.append(player_r)
	car = player_r["car"]
	car.collided.connect(func(s: float): _shake = maxf(_shake, s))

func _build_environment(t: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = t["sky_top"]
	sm.sky_horizon_color = t["sky_horizon"]
	sm.ground_horizon_color = t["sky_horizon"]
	sm.ground_bottom_color = Color(t["sky_top"]).darkened(0.6)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = t["ambient"]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = GameState.quality > 0
	env.glow_intensity = t["glow"]
	env.fog_enabled = true
	env.fog_light_color = t["fog"]
	env.fog_density = t["fog_density"]
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = t["sun_rot"]
	sun.light_color = t["sun"]
	sun.light_energy = t["sun_energy"]
	sun.shadow_enabled = GameState.quality >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _build_ui() -> void:
	var l1 := CanvasLayer.new()
	l1.layer = 1
	add_child(l1)
	speed_lines = ColorRect.new()
	speed_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.78;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float lines = hash(vec2(floor(a * 60.0), floor(TIME * 14.0)));
	float streak = smoothstep(0.82, 1.0, lines);
	float mask = smoothstep(0.35, 0.95, r);
	COLOR = vec4(tint.rgb, streak * mask * intensity * 0.55);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	speed_lines.material = mat
	l1.add_child(speed_lines)

	var l2 := CanvasLayer.new()
	l2.layer = 2
	l2.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(l2)
	hud = Hud.new()
	l2.add_child(hud)
	hud.total_laps = total_laps
	hud.field = racers.size()
	hud.set_map(_minimap_points())
	hud.pause_changed.connect(func(p: bool): get_tree().paused = p)
	hud.retry_requested.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	hud.menu_requested.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn"))

	var l3 := CanvasLayer.new()
	l3.layer = 10
	l3.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(l3)
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l3.add_child(fade)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.7)

func _minimap_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	var range_v: Vector2 = track.bmax - track.bmin
	var sc := 1.0 / maxf(range_v.x, range_v.y)
	var off := (Vector2.ONE - range_v * sc) * 0.5
	var step := maxi(1, track.count / 90)
	for i in range(0, track.count, step):
		var p: Vector3 = track.pts[i]
		out.append(Vector2((p.x - track.bmin.x) * sc + off.x, (p.z - track.bmin.y) * sc + off.y))
	out.append(out[0])
	return out

func _map_pos(p: Vector3) -> Vector2:
	var range_v: Vector2 = track.bmax - track.bmin
	var sc := 1.0 / maxf(range_v.x, range_v.y)
	var off := (Vector2.ONE - range_v * sc) * 0.5
	return Vector2((p.x - track.bmin.x) * sc + off.x, (p.z - track.bmin.y) * sc + off.y)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and hud != null and hud.results.is_empty():
		hud.set_paused(not hud.paused)

func _physics_process(delta: float) -> void:
	_read_input()
	step(delta)

func _read_input() -> void:
	var l := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var r := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var up := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var dn := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	car.steer_in = clampf(hud.steer + (1.0 if r else 0.0) - (1.0 if l else 0.0), -1.0, 1.0)
	car.throttle_in = 1.0 if (hud.gas or up) else 0.0
	car.brake_in = 1.0 if (hud.brake or dn) else 0.0
	car.nitro_in = hud.nitro or Input.is_key_pressed(KEY_SPACE)

func step(delta: float) -> void:
	if state == State.COUNTDOWN:
		countdown -= delta
		if countdown <= 0.0:
			state = State.RACING
			for r in racers:
				r["car"].locked = false
			hud.go_timer = 0.9
	else:
		race_time += delta

	var cars: Array = []
	for r in racers:
		cars.append(r["car"])
	if state != State.COUNTDOWN:
		for r in racers:
			if r["ai"] != null and not r["finished"]:
				var gap: float = r["prog"] - player_r["prog"]
				var rubber := clampf(-gap / 800.0, -0.05, 0.06)
				r["ai"].think(delta, cars, 1.0 + rubber)
	_collide_cars()
	for r in racers:
		r["car"].step(delta)
		_update_racer(r)
	_update_camera(delta)
	_update_hud()

func _collide_cars() -> void:
	for i in racers.size():
		for j in range(i + 1, racers.size()):
			var a = racers[i]["car"]
			var b = racers[j]["car"]
			var d: Vector3 = b.position - a.position
			if d.length_squared() > 30.0:
				continue
			var fa := Vector3(-sin(a.yaw), 0.0, -cos(a.yaw))
			var ra := Vector3(-fa.z, 0.0, fa.x)
			var lx := d.dot(ra)
			var lz := d.dot(fa)
			var pen_x := 2.0 - absf(lx)
			var pen_z := 4.5 - absf(lz)
			if pen_x <= 0.0 or pen_z <= 0.0:
				continue
			var n: Vector3
			var overlap: float
			var longitudinal := false
			if pen_x < pen_z:
				n = ra * (1.0 if lx >= 0.0 else -1.0)
				overlap = pen_x
			else:
				n = fa * (1.0 if lz >= 0.0 else -1.0)
				overlap = pen_z
				longitudinal = true
			a.position -= n * overlap * 0.5
			b.position += n * overlap * 0.5
			var rel: float = (b.vel - a.vel).dot(n)
			if rel < 0.0:
				var imp: float = -1.2 * rel * 0.5
				a.vel -= n * imp
				b.vel += n * imp
				var strength := clampf(absf(rel) / 14.0, 0.0, 1.0)
				if racers[i]["player"] or racers[j]["player"]:
					car.collided.emit(strength)
			if longitudinal:
				var rear = a if lz >= 0.0 else b
				var front = b if lz >= 0.0 else a
				rear.spd = lerpf(rear.spd, front.spd, 0.25)
			else:
				a.spd *= 0.99
				b.spd *= 0.99

func _circ_dist(a: int, b: int, n: int) -> int:
	var d := absi(a - b)
	return mini(d, n - d)

func _update_racer(r: Dictionary) -> void:
	var c = r["car"]
	var n: int = track.count
	var d := posmod(c.track_idx - r["last_idx"] + n / 2, n) - n / 2
	r["prog"] += d
	r["last_idx"] = c.track_idx
	if state == State.COUNTDOWN or r["finished"]:
		return
	if _circ_dist(c.track_idx, cps[r["next_cp"] % 4], n) > 8:
		return
	if r["next_cp"] == 4:
		var lt: float = race_time - r["lap_start"]
		r["lap_times"].append(lt)
		r["lap_start"] = race_time
		if r["player"]:
			hud.last_lap = lt
		if r["lap"] >= total_laps:
			r["finished"] = true
			r["finish_time"] = race_time
			c.locked = true
			c.auto_brake = true
			if r["player"] and state == State.RACING:
				_finish_race()
			return
		r["lap"] += 1
		r["next_cp"] = 1
	else:
		r["next_cp"] += 1

func _score(r: Dictionary) -> float:
	if r["finished"]:
		return 1.0e9 - r["finish_time"]
	return r["prog"]

func standings() -> Array:
	var list: Array = racers.duplicate()
	list.sort_custom(func(a, b): return _score(a) > _score(b))
	return list

func player_position() -> int:
	return standings().find(player_r) + 1

func _fmt(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]

func _finish_race() -> void:
	state = State.FINISHED
	var best := 99999.0
	for t in player_r["lap_times"]:
		best = minf(best, t)
	var rec := GameState.register_time(GameState.selected_track, player_r["finish_time"])
	var rows: Array = []
	var list := standings()
	var n: int = track.count
	for k in list.size():
		var r: Dictionary = list[k]
		var txt := ""
		if r["finished"]:
			txt = _fmt(r["finish_time"])
		else:
			var remaining: float = maxf(0.0, total_laps * n - r["prog"]) * (track.length / n)
			txt = "~" + _fmt(race_time + remaining / maxf(r["car"].vel.length(), 20.0))
		var nm: String = r["name"]
		if not r["player"]:
			nm = "%s  (%s)" % [r["name"], CarDefs.CARS[_car_index_for(r)]["name"]]
		rows.append({"pos": k + 1, "name": nm, "time": txt, "player": r["player"]})
	hud.results = {
		"pos": list.find(player_r) + 1, "field": list.size(), "total": player_r["finish_time"],
		"best": best, "record": rec, "rows": rows, "track": track_def["name"],
	}

func _car_index_for(r: Dictionary) -> int:
	for i in CarDefs.CARS.size():
		if CarDefs.CARS[i]["color"] == r["color"]:
			return i
	return 0

func _update_camera(delta: float) -> void:
	var fwd := Vector3(-sin(car.yaw), 0.0, -cos(car.yaw))
	var heading := fwd
	if car.vel.length() > 5.0:
		heading = fwd.lerp(car.vel.normalized(), 0.35).normalized()
	_cam_dir = _cam_dir.slerp(heading, clampf(5.0 * delta, 0.0, 1.0)).normalized()
	var spd_f := clampf(car.vel.length() / 70.0, 0.0, 1.0)
	var dist := 6.5 + spd_f * 1.8 + (1.5 if car.nitro_active else 0.0)
	var target: Vector3 = car.position
	var base := target - _cam_dir * dist + Vector3.UP * (2.6 + spd_f * 0.3)
	if state == State.COUNTDOWN:
		var intro := clampf(countdown / 3.0, 0.0, 1.0)
		base = target + (base - target).rotated(Vector3.UP, intro * 1.4) + Vector3.UP * intro * 2.0
	_shake = maxf(0.0, _shake - delta * 2.5)
	var sh := _shake * 0.35 + (0.04 if car.nitro_active else 0.0)
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * sh
	cam.position = base + off
	cam.look_at(target + Vector3.UP * 1.0 + _cam_dir * 4.0, Vector3.UP)
	var fov_t := 68.0 + spd_f * 14.0 + (10.0 if car.nitro_active else 0.0)
	cam.fov = lerpf(cam.fov, fov_t, clampf(4.0 * delta, 0.0, 1.0))

func _update_hud() -> void:
	hud.speed_kmh = car.speed_kmh()
	hud.nitro_frac = car.nitro / car.nitro_capacity
	hud.nitro_on = car.nitro_active
	hud.lap = player_r["lap"]
	hud.race_time = player_r["finish_time"] if player_r["finished"] else race_time
	hud.place = player_position() if state != State.FINISHED else hud.results.get("pos", 1)
	var dots: Array = []
	for r in racers:
		dots.append([_map_pos(r["car"].position), r["color"], r["player"]])
	hud.map_dots = dots
	if state == State.COUNTDOWN and countdown > 0.0:
		hud.countdown_value = ceili(countdown)
		hud.countdown_frac = ceilf(countdown) - countdown
	else:
		hud.countdown_value = 0
	var inten := clampf((car.speed_kmh() - 160.0) / 90.0, 0.0, 1.0) + (0.4 if car.nitro_active else 0.0)
	(speed_lines.material as ShaderMaterial).set_shader_parameter("intensity", clampf(inten, 0.0, 1.0))
