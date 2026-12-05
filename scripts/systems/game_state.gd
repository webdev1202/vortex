extends Node
## Autoload "GameState": settings, progression (credits, owned cars, upgrades,
## paint, career stars, records) and the save file.

const CarDefs = preload("res://scripts/systems/car_defs.gd")
const CareerDefs = preload("res://scripts/systems/career_defs.gd")
const TrackDefs = preload("res://scripts/systems/track_defs.gd")

const SAVE_PATH := "user://vortex_save.cfg"
const MAX_LEVEL := 5
const UPGRADE_COST := [1000, 1500, 2200, 3200, 4500]
const KINDS := ["engine", "handling", "nitro"]

var quality := 1        # 0 = Low, 1 = Medium, 2 = High
var fps_cap := 60       # 30 or 60
var best_times := {}    # track index -> best quick-race total time
var tt_best := {}       # track index -> best time-trial total time
var selected_car := 0
var selected_track := 0
var difficulty := 1     # 0 = Easy, 1 = Medium, 2 = High
var credits := 0
var owned: Array = [true, false, false, false, false, false]
var upgrades := {}      # str(car index) -> {"engine": n, "handling": n, "nitro": n}
var paint: Array = [0, 0, 0, 0, 0, 0]
var career_stars: Array = []
var race_cfg := {}      # set by the menu right before a race starts

func _init() -> void:
	career_stars.resize(CareerDefs.EVENTS.size())
	career_stars.fill(0)

func _ready() -> void:
	load_data()
	apply_settings()

func reset_progress() -> void:
	credits = 0
	owned = [true, false, false, false, false, false]
	upgrades = {}
	paint = [0, 0, 0, 0, 0, 0]
	career_stars.fill(0)
	best_times = {}
	tt_best = {}
	selected_car = 0
	selected_track = 0
	difficulty = 1
	race_cfg = {}

# ------------------------------------------------------------ settings
func apply_settings() -> void:
	Engine.max_fps = fps_cap
	var vp := get_tree().root
	match quality:
		0:
			vp.scaling_3d_scale = 0.6
			vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			vp.scaling_3d_scale = 0.8
			vp.msaa_3d = Viewport.MSAA_DISABLED
		_:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X

func quality_name() -> String:
	return ["LOW", "MEDIUM", "HIGH"][quality]

func cycle_quality() -> void:
	quality = (quality + 1) % 3
	apply_settings()
	save_data()

func toggle_fps() -> void:
	fps_cap = 30 if fps_cap == 60 else 60
	apply_settings()
	save_data()

# ------------------------------------------------------------ formatting
func format_time(t: float) -> String:
	if t <= 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]

func fmt_int(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out

# ------------------------------------------------------------ cars
func upgrades_of(i: int) -> Dictionary:
	var u: Dictionary = upgrades.get(str(i), {})
	return {"engine": int(u.get("engine", 0)), "handling": int(u.get("handling", 0)), "nitro": int(u.get("nitro", 0))}

func paint_color(i: int) -> Color:
	var idx: int = paint[i]
	if idx <= 0 or idx >= CarDefs.PAINTS.size():
		return CarDefs.CARS[i]["color"]
	return CarDefs.PAINTS[idx]["color"]

func effective_def(i: int) -> Dictionary:
	var d := CarDefs.effective(CarDefs.CARS[i], upgrades_of(i))
	d["color"] = paint_color(i)
	return d

func ai_def(i: int, level: int) -> Dictionary:
	return CarDefs.effective(CarDefs.CARS[i], {"engine": level, "handling": level, "nitro": level})

func next_owned(from: int) -> int:
	for k in range(1, CarDefs.CARS.size() + 1):
		var j := (from + k) % CarDefs.CARS.size()
		if owned[j]:
			return j
	return 0

func upgrade_cost(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	return UPGRADE_COST[level]

## Returns "" on success, otherwise a short reason to show the player.
func buy_upgrade(car: int, kind: String) -> String:
	if not owned[car]:
		return "UNLOCK THE CAR FIRST"
	var lvl: int = upgrades_of(car)[kind]
	if lvl >= MAX_LEVEL:
		return "ALREADY MAXED"
	var cost := upgrade_cost(lvl)
	if credits < cost:
		return "NOT ENOUGH CREDITS"
	credits -= cost
	var u := upgrades_of(car)
	u[kind] = lvl + 1
	upgrades[str(car)] = u
	save_data()
	return ""

func buy_car(car: int) -> String:
	if owned[car]:
		return "ALREADY OWNED"
	var price: int = CarDefs.PRICES[car]
	if credits < price:
		return "NOT ENOUGH CREDITS"
	credits -= price
	owned[car] = true
	save_data()
	return ""

# ------------------------------------------------------------ career
func career_unlocked(e: int) -> bool:
	return e == 0 or int(career_stars[e - 1]) > 0

func career_total_stars() -> int:
	var t := 0
	for s in career_stars:
		t += int(s)
	return t

func medal_stars(track: int, t: float) -> int:
	var m: Array = TrackDefs.TRACKS[track]["medals"]
	if t <= m[0]:
		return 3
	if t <= m[1]:
		return 2
	if t <= m[2]:
		return 1
	return 0

# ------------------------------------------------------------ race setup
func cfg_quick() -> Dictionary:
	return {"mode": "quick", "track": selected_track, "laps": int(TrackDefs.TRACKS[selected_track]["laps"]),
		"car": selected_car, "skill": TrackDefs.AI_SKILL[difficulty], "ai_level": 0, "event": -1, "name": "QUICK RACE"}

func cfg_tt(track: int) -> Dictionary:
	return {"mode": "tt", "track": track, "laps": int(TrackDefs.TRACKS[track]["laps"]),
		"car": selected_car, "skill": 0.0, "ai_level": 0, "event": -1, "name": "TIME TRIAL"}

func cfg_career(e: int) -> Dictionary:
	var ev: Dictionary = CareerDefs.EVENTS[e]
	var mode := "tt" if ev["type"] == "tt" else "career"
	return {"mode": mode, "track": ev["track"], "laps": int(TrackDefs.TRACKS[ev["track"]]["laps"]) if mode == "tt" else int(ev["laps"]),
		"car": selected_car, "skill": ev["skill"], "ai_level": ev["ai_level"], "event": e, "name": ev["name"]}

## Pays out a finished race. position: 1..6 (ignored for time trials).
func award(cfg: Dictionary, position: int, time: float) -> Dictionary:
	var res := {"credits": 0, "stars": 0, "success": true, "unlocked": [], "record": false}
	var mode: String = cfg["mode"]
	var ev_i: int = cfg["event"]
	if mode == "tt":
		var stars := medal_stars(cfg["track"], time)
		res["stars"] = stars
		res["record"] = register_tt(cfg["track"], time)
		res["credits"] = [0, 200, 350, 600][stars]
		if ev_i >= 0:
			res = _career_payout(res, ev_i, stars)
	elif mode == "career":
		var stars := clampi(4 - position, 0, 3)
		res["stars"] = stars
		res = _career_payout(res, ev_i, stars)
	else:
		res["credits"] = 150 + (6 - position) * 60
		res["record"] = register_time(cfg["track"], time)
	credits += int(res["credits"])
	save_data()
	return res

func _career_payout(res: Dictionary, ev_i: int, stars: int) -> Dictionary:
	var ev: Dictionary = CareerDefs.EVENTS[ev_i]
	res["success"] = stars > 0
	if stars > 0:
		var repeat: bool = int(career_stars[ev_i]) > 0
		var base := int(ev["reward"] * [0.0, 0.45, 0.7, 1.0][stars])
		res["credits"] = int(base * (0.5 if repeat else 1.0))
		career_stars[ev_i] = maxi(int(career_stars[ev_i]), stars)
		var u: int = ev["unlock"]
		if u >= 0 and not owned[u]:
			owned[u] = true
			res["unlocked"].append(CarDefs.CARS[u]["name"])
	else:
		res["credits"] = 0
	return res

func register_time(track: int, t: float) -> bool:
	var old: float = best_times.get(track, 0.0)
	if old <= 0.0 or t < old:
		best_times[track] = t
		return true
	return false

func register_tt(track: int, t: float) -> bool:
	var old: float = tt_best.get(track, 0.0)
	if old <= 0.0 or t < old:
		tt_best[track] = t
		return true
	return false

func best_for(track: int) -> float:
	return best_times.get(track, 0.0)

func tt_for(track: int) -> float:
	return tt_best.get(track, 0.0)

# ------------------------------------------------------------ save / load
func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "fps_cap", fps_cap)
	cfg.set_value("records", "best_times", best_times)
	cfg.set_value("records", "tt_best", tt_best)
	cfg.set_value("selection", "car", selected_car)
	cfg.set_value("selection", "track", selected_track)
	cfg.set_value("selection", "difficulty", difficulty)
	cfg.set_value("progress", "credits", credits)
	cfg.set_value("progress", "owned", owned)
	cfg.set_value("progress", "upgrades", upgrades)
	cfg.set_value("progress", "paint", paint)
	cfg.set_value("progress", "career_stars", career_stars)
	cfg.save(SAVE_PATH)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("settings", "quality", 1)), 0, 2)
	fps_cap = 30 if int(cfg.get_value("settings", "fps_cap", 60)) == 30 else 60
	var bt = cfg.get_value("records", "best_times", {})
	if bt is Dictionary:
		best_times = bt
	var tb = cfg.get_value("records", "tt_best", {})
	if tb is Dictionary:
		tt_best = tb
	selected_car = clampi(int(cfg.get_value("selection", "car", 0)), 0, 5)
	selected_track = clampi(int(cfg.get_value("selection", "track", 0)), 0, 2)
	difficulty = clampi(int(cfg.get_value("selection", "difficulty", 1)), 0, 2)
	credits = maxi(0, int(cfg.get_value("progress", "credits", 0)))
	var ow = cfg.get_value("progress", "owned", owned)
	if ow is Array and ow.size() == owned.size():
		owned = ow
	owned[0] = true
	var up = cfg.get_value("progress", "upgrades", {})
	if up is Dictionary:
		upgrades = up
	var pa = cfg.get_value("progress", "paint", paint)
	if pa is Array and pa.size() == paint.size():
		paint = pa
	var cs = cfg.get_value("progress", "career_stars", career_stars)
	if cs is Array and cs.size() == career_stars.size():
		career_stars = cs
	if not owned[selected_car]:
		selected_car = 0
