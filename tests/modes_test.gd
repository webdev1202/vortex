extends SceneTree
## Runs real races in each mode (time trial, career race) with the autopilot and
## checks results, rewards and the career unlock chain. Prints autopilot times
## so medal targets can be sanity-checked.

const TrackDefs = preload("res://scripts/systems/track_defs.gd")
var gs

func fail(msg: String) -> void:
	printerr("MODES TEST FAILED: " + msg)
	quit(1)

func drive(race) -> void:
	var car = race.car
	var tr = race.track
	var tgt: Vector3 = tr.pts[(car.track_idx + 9) % tr.count]
	var fwd := Vector3(-sin(car.yaw), 0, -cos(car.yaw))
	var ang := fwd.signed_angle_to(tgt - car.position, Vector3.UP)
	car.steer_in = clampf(-ang * 2.5, -1.0, 1.0)
	car.throttle_in = 1.0
	car.brake_in = 1.0 if (absf(ang) > 0.45 and car.speed_kmh() > 120.0) else 0.0
	car.nitro_in = absf(ang) < 0.05

func run(cfg: Dictionary) -> Object:
	gs.race_cfg = cfg
	var race = load("res://scenes/racing/race.tscn").instantiate()
	race.test_mode = true
	root.add_child(race)
	await process_frame
	var frames := 0
	while race.state != race.State.FINISHED and frames < 60 * 500:
		drive(race)
		race.step(1.0 / 60.0)
		frames += 1
	return race

func _initialize() -> void:
	await process_frame  # autoload ready
	gs = root.get_node("GameState")
	gs.reset_progress()
	for t in 3:
		var race = await run(gs.cfg_tt(t))
		var tm: float = race.player_r["finish_time"]
		var res: Dictionary = race.hud.results
		print("TT %s: autopilot %.1fs (medals %s) stars=%d rows=%d racers=%d" % [TrackDefs.TRACKS[t]["name"], tm, str(TrackDefs.TRACKS[t]["medals"]), gs.medal_stars(t, tm), res.get("rows", []).size(), race.racers.size()])
		if race.state != race.State.FINISHED or not res.get("tt", false) or race.racers.size() != 1 or res["rows"].size() != 0:
			return fail("time trial results wrong")
		race.queue_free()
		await process_frame
	# career race: event 0 must pay out and unlock event 1
	gs.credits = 0
	var race = await run(gs.cfg_career(0))
	var res: Dictionary = race.hud.results
	print("career e0: pos=%d lines=%s credits=%d stars=%s next=%s" % [res["pos"], str(res["lines"]), gs.credits, str(gs.career_stars.slice(0, 3)), str(res["next"])])
	if res["pos"] > 3 or gs.credits <= 0 or not gs.career_unlocked(1) or not res["next"]:
		return fail("career event did not pay out / unlock next")
	race.queue_free()
	await process_frame
	gs.reset_progress()
	gs.save_data()
	print("MODES TEST PASSED")
	quit(0)
