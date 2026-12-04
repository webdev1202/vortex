extends Node
## Autoload "GameState": settings + tiny save file. Phase 3 will extend this
## with credits, unlocked cars and career progress.

const SAVE_PATH := "user://vortex_save.cfg"

var quality := 1        # 0 = Low, 1 = Medium, 2 = High
var fps_cap := 60       # 30 or 60
var best_times := {}    # track index -> best race time in seconds
var selected_car := 0
var selected_track := 0
var difficulty := 1     # 0 = Easy, 1 = Medium, 2 = Hard

func _ready() -> void:
	load_data()
	apply_settings()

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

## Returns true when this is a new best time.
func register_time(track: int, t: float) -> bool:
	var old: float = best_times.get(track, 0.0)
	if old <= 0.0 or t < old:
		best_times[track] = t
		save_data()
		return true
	return false

func best_for(track: int) -> float:
	return best_times.get(track, 0.0)

func format_time(t: float) -> String:
	if t <= 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "fps_cap", fps_cap)
	for k in best_times:
		cfg.set_value("records", "track_%d" % k, best_times[k])
	cfg.set_value("selection", "car", selected_car)
	cfg.set_value("selection", "track", selected_track)
	cfg.set_value("selection", "difficulty", difficulty)
	cfg.save(SAVE_PATH)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("settings", "quality", 1)), 0, 2)
	fps_cap = 30 if int(cfg.get_value("settings", "fps_cap", 60)) == 30 else 60
	for k in 3:
		var v := float(cfg.get_value("records", "track_%d" % k, 0.0))
		if v > 0.0:
			best_times[k] = v
	selected_car = clampi(int(cfg.get_value("selection", "car", 0)), 0, 5)
	selected_track = clampi(int(cfg.get_value("selection", "track", 0)), 0, 2)
	difficulty = clampi(int(cfg.get_value("selection", "difficulty", 1)), 0, 2)
