extends Node3D
## Race controller: builds the scene (environment, track, car, camera, HUD),
## runs countdown -> race -> finish, counts checkpoints and laps.

const Track = preload("res://scripts/gameplay/track.gd")
const Vehicle = preload("res://scripts/vehicles/vehicle.gd")
const Hud = preload("res://scripts/ui/hud.gd")

enum State { COUNTDOWN, RACING, FINISHED }

var test_mode := false          # used by tests/smoke_test.gd (no real input, manual stepping)
var state := State.COUNTDOWN
var total_laps := 3
var lap := 1
var next_cp := 1
var cps: Array = []
var race_time := 0.0
var lap_start := 0.0
var lap_times: Array = []
var countdown := 3.0

var track
var car
var cam: Camera3D
var hud
var speed_lines: ColorRect
var fade: ColorRect

var _cam_dir := Vector3(0, 0, -1)
var _shake := 0.0

func _ready() -> void:
	total_laps = GameState.total_laps
	_build_environment()
	track = Track.new()
	add_child(track)
	track.build()
	var n: int = track.count
	cps = [0, n / 4, n / 2, (3 * n) / 4]

	car = Vehicle.new()
	add_child(car)
	car.setup(GameState.car_color, track)
	var start_idx := n - 4
	car.place(track.pts[start_idx], track.yaw_at(start_idx), start_idx)
	car.collided.connect(func(s: float): _shake = maxf(_shake, s))
	_cam_dir = track.tangents[start_idx]

	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.1
	cam.far = 900.0
	add_child(cam)
	cam.make_current()

	_build_ui()
	_update_camera(0.0)
	if test_mode:
		set_physics_process(false)

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.02, 0.03, 0.12)
	sm.sky_horizon_color = Color(0.3, 0.1, 0.4)
	sm.ground_horizon_color = Color(0.3, 0.1, 0.4)
	sm.ground_bottom_color = Color(0.02, 0.02, 0.05)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = GameState.quality > 0
	env.glow_intensity = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.08, 0.22)
	env.fog_density = 0.0035
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -30, 0)
	sun.light_color = Color(0.7, 0.75, 1.0)
	sun.light_energy = 0.9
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
	match state:
		State.COUNTDOWN:
			countdown -= delta
			if countdown <= 0.0:
				state = State.RACING
				car.locked = false
				hud.go_timer = 0.9
		State.RACING:
			race_time += delta
			_update_progress()
	car.step(delta)
	_update_camera(delta)
	_update_hud()

func _circ_dist(a: int, b: int, n: int) -> int:
	var d := absi(a - b)
	return mini(d, n - d)

func _update_progress() -> void:
	var n: int = track.count
	if _circ_dist(car.track_idx, cps[next_cp % 4], n) > 8:
		return
	if next_cp == 4:
		var lt := race_time - lap_start
		lap_times.append(lt)
		lap_start = race_time
		hud.last_lap = lt
		if lap >= total_laps:
			_finish()
			return
		lap += 1
		next_cp = 1
	else:
		next_cp += 1

func _finish() -> void:
	state = State.FINISHED
	car.locked = true
	car.auto_brake = true
	var best := 99999.0
	for t in lap_times:
		best = minf(best, t)
	var rec := GameState.register_time(race_time)
	hud.results = {"total": race_time, "laps": lap_times.duplicate(), "best": best, "record": rec}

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
	hud.lap = lap
	hud.race_time = race_time
	if state == State.COUNTDOWN and countdown > 0.0:
		hud.countdown_value = ceili(countdown)
		hud.countdown_frac = ceilf(countdown) - countdown
	else:
		hud.countdown_value = 0
	var inten := clampf((car.speed_kmh() - 160.0) / 90.0, 0.0, 1.0) + (0.4 if car.nitro_active else 0.0)
	(speed_lines.material as ShaderMaterial).set_shader_parameter("intensity", clampf(inten, 0.0, 1.0))
