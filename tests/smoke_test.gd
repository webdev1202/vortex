extends SceneTree
## Headless smoke test: godot --headless --path . -s res://tests/smoke_test.gd
## For each track: builds the race with 5 AI cars, drives the player with a
## simple autopilot, and checks laps, standings, AI completion and track sanity.

const TrackDefs = preload("res://scripts/systems/track_defs.gd")

var gs

func fail(msg: String) -> void:
	printerr("SMOKE TEST FAILED: " + msg)
	quit(1)

func drive_player(race, dt: float) -> void:
	var car = race.car
	var tr = race.track
	var tgt: Vector3 = tr.pts[(car.track_idx + 9) % tr.count]
	var to: Vector3 = tgt - car.position
	var fwd := Vector3(-sin(car.yaw), 0, -cos(car.yaw))
	var ang := fwd.signed_angle_to(to, Vector3.UP)
	car.steer_in = clampf(-ang * 2.5, -1.0, 1.0)
	car.throttle_in = 1.0
	car.brake_in = 1.0 if (absf(ang) > 0.45 and car.speed_kmh() > 120.0) else 0.0
	car.nitro_in = absf(ang) < 0.05

func run_track(t: int, car_idx: int, diff: int, laps: int) -> bool:
	gs.selected_track = t
	gs.selected_car = car_idx
	gs.difficulty = diff
	var race = load("res://scenes/racing/race.tscn").instantiate()
	race.test_mode = true
	race.laps_override = laps
	root.add_child(race)
	await process_frame
	var tr = race.track
	var def: Dictionary = TrackDefs.TRACKS[t]
	var sep: float = tr.min_separation()
	print("[%s] %d samples, %.0f m, min separation %.1f m, %d racers" % [def["name"], tr.count, tr.length, sep, race.racers.size()])
	if sep < float(def["width"]) * 1.6:
		fail("track nearly crosses itself (separation %.1f)" % sep)
		return false
	if race.racers.size() != 6:
		fail("expected 6 racers")
		return false
	var dt := 1.0 / 60.0
	var frames := 0
	var wall := 0
	var top := 0.0
	var best_pos := 99
	while race.state != race.State.FINISHED and frames < 60 * 420:
		drive_player(race, dt)
		race.step(dt)
		frames += 1
		top = maxf(top, race.car.speed_kmh())
		best_pos = mini(best_pos, race.player_position())
		if absf(race.car.lateral) > tr.half_width - 1.05:
			wall += 1
	var pr = race.player_r
	print("  player: finished=%s time=%.1fs laps=%d top=%.0f km/h wall_frames=%d position=%d" % [str(pr["finished"]), race.race_time, pr["lap_times"].size(), top, wall, race.hud.results.get("pos", 0)])
	if race.state != race.State.FINISHED:
		fail("race did not finish")
		return false
	if pr["lap_times"].size() != laps:
		fail("wrong lap count")
		return false
	if wall > frames / 20:
		fail("player scraped walls too much")
		return false
	var rows: Array = race.hud.results["rows"]
	if rows.size() != 6:
		fail("standings rows %d" % rows.size())
		return false
	var seen := {}
	for r in rows:
		seen[r["pos"]] = true
	if seen.size() != 6:
		fail("positions not unique")
		return false
	# let the AI finish too
	var extra := 0
	while extra < 60 * 120:
		race.step(dt)
		extra += 1
		var all_done := true
		for r in race.racers:
			if not r["finished"]:
				all_done = false
		if all_done:
			break
	var ai_walls := 0
	for r in race.racers:
		if not r["finished"]:
			fail("%s did not finish (prog %.0f of %d)" % [r["name"], r["prog"], laps * tr.count])
			return false
		if not r["player"]:
			print("  AI %-6s finished at %.1fs" % [r["name"], r["finish_time"]])
		var p: Vector3 = r["car"].position
		if is_nan(p.x) or is_nan(p.z):
			fail("NaN position")
			return false
	race.queue_free()
	await process_frame
	return true

func _initialize() -> void:
	await process_frame  # autoload ready
	gs = root.get_node("GameState")
	if not await run_track(0, 0, 1, 3):
		return
	if not await run_track(1, 3, 2, 1):
		return
	if not await run_track(2, 5, 0, 1):
		return
	# every car must be able to complete a lap on the first track
	for c in [1, 2, 4]:
		if not await run_track(0, c, 1, 1):
			return
	print("SMOKE TEST PASSED")
	quit(0)
