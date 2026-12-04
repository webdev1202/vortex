extends SceneTree
## Exercises menu panels and HUD multitouch handling.

func fail(msg: String) -> void:
	printerr("UI TEST FAILED: " + msg)
	quit(1)

func _initialize() -> void:
	var gs = root.get_node("GameState")
	var menu = load("res://scenes/menus/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu._open_settings()
	await process_frame
	var btns: Array = menu.modal_buttons.get_children()
	if btns.size() != 3:
		return fail("settings buttons: %d" % btns.size())
	var q0: int = gs.quality
	btns[0].pressed.emit()
	if gs.quality == q0:
		return fail("quality did not change")
	if not btns[0].text.contains(gs.quality_name()):
		return fail("label not refreshed")
	var f0: int = gs.fps_cap
	btns[1].pressed.emit()
	if gs.fps_cap == f0:
		return fail("fps did not change")
	menu._open_credits()
	menu._soon("GARAGE", "Phase 3")
	menu._refresh_profile()

	var race = load("res://scenes/racing/race.tscn").instantiate()
	race.test_mode = true
	root.add_child(race)
	await process_frame
	var hud = race.hud
	hud.size = Vector2(1280, 720)
	hud._layout()
	# two simultaneous touches: right-arrow + gas
	var rr: Rect2 = hud._r["right"]
	var gr: Rect2 = hud._r["gas"]
	hud._on_press(0, rr.get_center())
	hud._on_press(1, gr.get_center())
	hud._process(0.016)
	if hud.steer != 1.0 or not hud.gas:
		return fail("multitouch steer=%s gas=%s" % [hud.steer, hud.gas])
	hud._touch.erase(0)
	hud._process(0.016)
	if hud.steer != 0.0 or not hud.gas:
		return fail("release failed")
	hud._on_press(2, hud._r["nitro"].get_center())
	hud._process(0.016)
	if not hud.nitro:
		return fail("nitro touch")
	hud._on_press(3, hud._r["pause"].get_center())
	if not hud.paused:
		return fail("pause")
	hud._on_press(4, hud._ov_pause["resume"].get_center())
	if hud.paused:
		return fail("resume")
	root.get_tree().paused = false
	# countdown shows 3 then GO
	race.step(0.016)
	if hud.countdown_value != 3:
		return fail("countdown value %d" % hud.countdown_value)
	hud.queue_redraw()
	await process_frame
	print("UI TEST PASSED")
	quit(0)
