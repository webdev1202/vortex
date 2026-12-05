extends Node3D
## Arcade vehicle controller. Not a rigid-body sim: speed along the heading is
## integrated directly, velocity chases the heading with a grip factor (low
## grip = drift), and a spring-damper drives body pitch/roll (suspension feel).

const CarBuilder = preload("res://scripts/vehicles/car_builder.gd")

signal collided(strength: float)

# Tuning. Phase 2/3 will load these per car from resources.
var max_speed := 60.0      # m/s  (~216 km/h)
var nitro_bonus := 24.0
var accel := 24.0
var brake_force := 48.0
var turn_rate := 2.2
var grip := 7.0
var drift_grip := 1.5
var nitro_capacity := 100.0
var nitro_drain := 30.0
var nitro_regen := 4.0

# State
var yaw := 0.0
var spd := 0.0
var vel := Vector3.ZERO
var nitro := 100.0
var nitro_active := false
var drifting := false
var locked := true
var auto_brake := false
var track = null
var track_idx := 0
var lateral := 0.0

# Inputs (set by the race each tick)
var steer_in := 0.0
var throttle_in := 0.0
var brake_in := 0.0
var nitro_in := false

var _steer := 0.0
var _body: Node3D
var _wheels: Array = []
var _roll := 0.0
var _roll_v := 0.0
var _pitch := 0.0
var _pitch_v := 0.0
var _prev_spd := 0.0
var _smoke_l: CPUParticles3D
var _smoke_r: CPUParticles3D
var _flame: CPUParticles3D

func apply_def(d: Dictionary) -> void:
	max_speed = d["max_speed"]
	accel = d["accel"]
	turn_rate = d["turn"]
	grip = d["grip"]
	drift_grip = d["grip"] * 0.21
	nitro_capacity = d["nitro"]
	nitro = nitro_capacity

func setup(paint: Color, trk, def: Dictionary = {}, fx := true) -> void:
	track = trk
	if not def.is_empty():
		apply_def(def)
	nitro = nitro_capacity
	var visual := CarBuilder.build(paint, def.get("style", {}))
	add_child(visual)
	_body = visual.get_node("Body")
	_wheels = visual.get_meta("wheels")
	var rear_z: float = visual.get_meta("rear_z")
	var wl: Vector3 = (_wheels[2] as Node3D).position
	var wr: Vector3 = (_wheels[3] as Node3D).position
	_smoke_l = _make_puff(Vector3(wl.x, 0.25, wl.z), Color(0.85, 0.85, 0.9), 0.9, 36, 1.0, 2.5, 1.6, 0.6)
	_smoke_r = _make_puff(Vector3(wr.x, 0.25, wr.z), Color(0.85, 0.85, 0.9), 0.9, 36, 1.0, 2.5, 1.6, 0.6)
	_flame = _make_puff(Vector3(0, 0.55, rear_z + 0.15), Color(0.35, 0.75, 1.0), 0.28, 40, 9.0, 13.0, 0.5, 0.0)
	if fx:
		add_child(_smoke_l)
		add_child(_smoke_r)
		add_child(_flame)
	else:
		_smoke_l.free()
		_smoke_r.free()
		_flame.free()
		_smoke_l = null
		_smoke_r = null
		_flame = null

func _make_puff(pos: Vector3, col: Color, life: float, amt: int, vmin: float, vmax: float, sz: float, up: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amt
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, up, 1)
	p.spread = 22.0
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, 0.4 * up, 0)
	p.scale_amount_min = sz * 0.6
	p.scale_amount_max = sz
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 0.75))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.position = pos
	return p

func place(pos: Vector3, new_yaw: float, idx: int) -> void:
	position = pos
	yaw = new_yaw
	rotation = Vector3(0, yaw, 0)
	spd = 0.0
	vel = Vector3.ZERO
	track_idx = idx
	nitro = nitro_capacity

func speed_kmh() -> float:
	return vel.length() * 3.6

func step(delta: float) -> void:
	var thr := throttle_in
	var brk := brake_in
	var st := steer_in
	var want_nitro := nitro_in
	if locked:
		thr = 0.0
		st = 0.0
		want_nitro = false
		brk = 0.5 if auto_brake else 0.0
	_steer = move_toward(_steer, st, 7.0 * delta)

	nitro_active = want_nitro and nitro > 0.0 and spd > 5.0
	var top := max_speed + (nitro_bonus if nitro_active else 0.0)

	drifting = absf(spd) > 22.0 and ((brk > 0.3 and absf(_steer) > 0.3) or (absf(_steer) > 0.9 and spd > max_speed * 0.8))

	if nitro_active:
		nitro = maxf(0.0, nitro - nitro_drain * delta)
		thr = 1.0
	elif drifting:
		nitro = minf(nitro_capacity, nitro + 14.0 * delta)   # drifting charges nitro
	else:
		nitro = minf(nitro_capacity, nitro + nitro_regen * delta)

	if thr > 0.0:
		if spd < 0.0:
			spd += accel * 2.0 * thr * delta
		else:
			var k := 1.0 - clampf(spd / top, 0.0, 1.0) * 0.8
			spd += accel * k * (1.9 if nitro_active else 1.0) * thr * delta
	if brk > 0.0:
		if spd > 0.5:
			spd = move_toward(spd, 0.0, brake_force * (0.25 if drifting else 1.0) * brk * delta)
		elif thr <= 0.0:
			spd = maxf(spd - accel * 0.5 * delta, -12.0)
	if thr <= 0.0 and brk <= 0.0:
		spd = move_toward(spd, 0.0, 5.0 * delta)
	if spd > top:
		spd = move_toward(spd, top, 18.0 * delta)
	if drifting:
		spd *= 1.0 - 0.12 * delta

	var sf := clampf(absf(spd) / 10.0, 0.0, 1.0) * (1.0 - clampf((absf(spd) - 25.0) / 100.0, 0.0, 0.45))
	var tr := turn_rate * (1.35 if drifting else 1.0)
	yaw -= _steer * tr * sf * signf(spd) * delta

	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var g := drift_grip if drifting else grip
	vel = vel.lerp(fwd * spd, clampf(g * delta, 0.0, 1.0))
	position += vel * delta
	position.y = 0.0

	if track != null:
		_keep_on_road(delta)

	rotation = Vector3(0.0, yaw, 0.0)
	_update_visuals(delta)

func _keep_on_road(delta: float) -> void:
	track_idx = track.nearest_index(position, track_idx)
	var right: Vector3 = track.rights[track_idx]
	lateral = (position - track.pts[track_idx]).dot(right)
	var limit: float = track.half_width - 1.0
	if absf(lateral) > limit:
		var side := signf(lateral)
		position -= right * side * (absf(lateral) - limit)
		var vn := vel.dot(right) * side
		if vn > 0.0:
			vel -= right * side * vn * 1.4
			if vn > 3.0:
				collided.emit(clampf(vn / 15.0, 0.0, 1.0))
				spd *= 1.0 - clampf(vn * 0.015, 0.0, 0.35)
				_pitch_v += 1.0
				_roll_v += side * 1.2
		spd *= 1.0 - 0.8 * delta

func _update_visuals(delta: float) -> void:
	var accel_long := (spd - _prev_spd) / maxf(delta, 0.0001)
	_prev_spd = spd
	var roll_t := _steer * 0.06 * clampf(spd / 40.0, 0.0, 1.2) * (1.6 if drifting else 1.0)
	var pitch_t := clampf(accel_long * 0.0012, -0.05, 0.07)
	_roll_v += ((roll_t - _roll) * 140.0 - _roll_v * 14.0) * delta
	_roll += _roll_v * delta
	_pitch_v += ((pitch_t - _pitch) * 140.0 - _pitch_v * 14.0) * delta
	_pitch += _pitch_v * delta
	if _body:
		_body.rotation = Vector3(_pitch, 0.0, _roll)
	var spin := vel.length() / 0.42 * delta * signf(spd if spd != 0.0 else 1.0)
	for i in _wheels.size():
		var w: Node3D = _wheels[i]
		w.rotation.x -= spin
		if i < 2:
			w.rotation.y = -_steer * 0.4
	var smoking := drifting or (brake_in > 0.5 and spd > 30.0 and not locked)
	if _smoke_l:
		_smoke_l.emitting = smoking
		_smoke_r.emitting = smoking
		_flame.emitting = nitro_active
