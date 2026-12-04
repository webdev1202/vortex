extends Node
## Autoload "GameState": settings + tiny save file. Phase 3 will extend this
## with credits, unlocked cars and career progress.

const SAVE_PATH := "user://vortex_save.cfg"

var quality := 1        # 0 = Low, 1 = Medium, 2 = High
var fps_cap := 60       # 30 or 60
var best_time := 0.0    # best race time in seconds (0 = none yet)
var car_color := Color(0.05, 0.55, 1.0)
var total_laps := 3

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
func register_time(t: float) -> bool:
	if best_time <= 0.0 or t < best_time:
		best_time = t
		save_data()
		return true
	return false

func format_time(t: float) -> String:
	if t <= 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "fps_cap", fps_cap)
	cfg.set_value("records", "best_time", best_time)
	cfg.save(SAVE_PATH)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("settings", "quality", 1)), 0, 2)
	fps_cap = 30 if int(cfg.get_value("settings", "fps_cap", 60)) == 30 else 60
	best_time = float(cfg.get_value("records", "best_time", 0.0))
