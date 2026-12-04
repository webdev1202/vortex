extends SceneTree
## Headless smoke test: godot --headless --path . -s res://tests/smoke_test.gd
## Loads menu, then runs a full 3-lap race with a simple autopilot.

func fail(msg: String) -> void:
	printerr("SMOKE TEST FAILED: " + msg)
	quit(1)

func _initialize() -> void:
	var menu = load("res://scenes/menus/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	for i in 30:
		menu._process(1.0 / 60.0)
	print("menu ok")
	menu.queue_free()

	var race = load("res://scenes/racing/race.tscn").instantiate()
	race.test_mode = true
	root.add_child(race)
	await process_frame
	var car = race.car
	var tr = race.track
	print("track: %d samples, %.0f m" % [tr.count, tr.length])

	var dt := 1.0 / 60.0
	var max_lat := 0.0
	var top := 0.0
	var wall_frames := 0
	var used_nitro := false
	var frames := 0
	while race.state != race.State.FINISHED and frames < 60 * 400:
		var tgt: Vector3 = tr.pts[(car.track_idx + 9) % tr.count]
		var to: Vector3 = tgt - car.position
		var fwd := Vector3(-sin(car.yaw), 0, -cos(car.yaw))
		var ang := fwd.signed_angle_to(to, Vector3.UP)
		car.steer_in = clampf(-ang * 2.5, -1.0, 1.0)
		car.throttle_in = 1.0
		car.brake_in = 1.0 if (absf(ang) > 0.45 and car.speed_kmh() > 120.0) else 0.0
		car.nitro_in = absf(ang) < 0.05 and frames % 600 < 120
		race.step(dt)
		frames += 1
		max_lat = maxf(max_lat, absf(car.lateral))
		top = maxf(top, car.speed_kmh())
		if absf(car.lateral) > tr.half_width - 1.05:
			wall_frames += 1
		if car.nitro_active:
			used_nitro = true
	print("frames=%d time=%.1fs laps=%s top=%.0f km/h max_lat=%.2f wall_frames=%d nitro=%s" % [frames, race.race_time, str(race.lap_times), top, max_lat, wall_frames, str(used_nitro)])
	if race.state != race.State.FINISHED:
		return fail("race did not finish")
	if race.lap_times.size() != race.total_laps:
		return fail("wrong lap count")
	if top < 100.0:
		return fail("car too slow")
	if max_lat > tr.half_width:
		return fail("car left the road")
	if race.hud.results.is_empty():
		return fail("no results")
	print("SMOKE TEST PASSED")
	quit(0)
