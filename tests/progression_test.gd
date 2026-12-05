extends SceneTree
## Headless logic test for credits, unlocks, upgrades, career and saving.

var gs

func fail(msg: String) -> void:
	printerr("PROGRESSION TEST FAILED: " + msg)
	quit(1)

func check(cond: bool, msg: String) -> bool:
	if not cond:
		fail(msg)
	return cond

func _initialize() -> void:
	await process_frame  # autoload ready
	gs = root.get_node("GameState")
	gs.reset_progress()
	var CarDefs = load("res://scripts/systems/car_defs.gd")
	# buying
	if not check(gs.buy_car(1) == "NOT ENOUGH CREDITS", "buy without credits"): return
	gs.credits = 10000
	if not check(gs.buy_car(1) == "", "buy car"): return
	if not check(gs.credits == 1000 and gs.owned[1], "credits/owned after buy"): return
	if not check(gs.buy_car(1) == "ALREADY OWNED", "double buy"): return
	# upgrades
	if not check(gs.buy_upgrade(2, "engine") == "UNLOCK THE CAR FIRST", "upgrade locked car"): return
	if not check(gs.buy_upgrade(1, "engine") == "", "engine lv1"): return
	if not check(gs.credits == 0, "engine cost"): return
	if not check(gs.buy_upgrade(1, "nitro") == "NOT ENOUGH CREDITS", "no credits upgrade"): return
	var e0: Dictionary = CarDefs.CARS[1]
	var e1: Dictionary = gs.effective_def(1)
	if not check(is_equal_approx(e1["max_speed"], e0["max_speed"] + 1.2), "engine stat applied"): return
	# quick race payout
	gs.race_cfg = gs.cfg_quick()
	var r: Dictionary = gs.award(gs.race_cfg, 1, 80.0)
	if not check(r["credits"] == 450 and gs.credits == 450, "quick payout %s" % str(r)): return
	# career: first clear pays full, repeat pays half, fail pays nothing
	gs.credits = 0
	var cfg: Dictionary = gs.cfg_career(0)
	if not check(gs.career_unlocked(0) and not gs.career_unlocked(1), "unlock chain start"): return
	r = gs.award(cfg, 1, 70.0)
	if not check(r["stars"] == 3 and r["credits"] == 1000 and gs.career_unlocked(1), "career first clear %s" % str(r)): return
	r = gs.award(cfg, 1, 70.0)
	if not check(r["credits"] == 500, "repeat pays half"): return
	r = gs.award(cfg, 5, 70.0)
	if not check(not r["success"] and r["credits"] == 0 and gs.career_stars[0] == 3, "fail keeps stars"): return
	# career time-trial event unlocks Halcyon GT (already owned -> nothing new), then Kestrel on event 6 path
	gs.owned[4] = false
	gs.career_stars[4] = 1
	var cfg5: Dictionary = gs.cfg_career(5)
	r = gs.award(cfg5, 1, 1.0)
	if not check(r["stars"] == 3 and gs.owned[4] and r["unlocked"].size() == 1, "tt event unlock %s" % str(r)): return
	# save / load roundtrip
	gs.paint[1] = 3
	gs.credits = 1234
	gs.save_data()
	var snap_owned: Array = gs.owned.duplicate()
	var snap_up: Dictionary = gs.upgrades.duplicate(true)
	var snap_stars: Array = gs.career_stars.duplicate()
	gs.reset_progress()
	gs.load_data()
	if not check(gs.credits == 1234 and gs.owned == snap_owned and gs.upgrades == snap_up and gs.career_stars == snap_stars and gs.paint[1] == 3, "save/load roundtrip"): return
	if not check(gs.fmt_int(1234567) == "1,234,567" and gs.fmt_int(12) == "12", "fmt_int"): return
	gs.reset_progress()
	gs.save_data()
	print("PROGRESSION TEST PASSED")
	quit(0)
