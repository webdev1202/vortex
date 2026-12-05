extends SceneTree
## Real-rendering check (needs a display or xvfb + software GPU):
##   xvfb-run godot --path . -s res://tests/render_test.gd -- /tmp/shots
## Prints draw-call counts and saves screenshots of the menu and each track.

var out_dir := "/tmp/shots"

func info(tag: String) -> void:
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var obj := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("%s: draw_calls=%d objects=%d primitives=%d" % [tag, dc, obj, prim])

func tap(pos: Vector2, index := 0) -> void:
	for pressed in [true, false]:
		var te := InputEventScreenTouch.new()
		te.index = index
		te.position = root.get_final_transform() * pos   # real fingers report window pixels
		te.pressed = pressed
		Input.parse_input_event(te)
		await process_frame

func fail(msg: String) -> void:
	printerr("RENDER TEST FAILED: " + msg)
	quit(1)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])

func _initialize() -> void:
	await process_frame  # autoload ready
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs = root.get_node("GameState")
	var menu = load("res://scenes/menus/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 5:
		await process_frame
	info("menu")
	await shot("menu")
	# REAL finger tap on the QUICK RACE button must open the setup panel
	var qr: Button = null
	for n in menu.find_children("*", "Button", true, false):
		if n.text == "QUICK RACE":
			qr = n
	await process_frame
	await tap(qr.get_global_rect().get_center())
	await process_frame
	if not menu.modal.visible:
		return fail("finger tap on QUICK RACE did nothing")
	print("menu finger tap OK")
	await shot("menu_setup")
	# Phase 3 screens (give some progress so they show real content)
	gs.reset_progress()
	gs.credits = 12400
	gs.owned = [true, true, false, false, false, false]
	gs.career_stars[0] = 3
	gs.career_stars[1] = 2
	menu._close_modal()
	menu._open_garage()
	await process_frame
	await process_frame
	await shot("garage")
	# drag a finger across the 3D view: the car must rotate
	var rot0: float = menu.car.rotation.y
	var de := InputEventScreenDrag.new()
	de.index = 0
	de.position = root.get_final_transform() * Vector2(1100, 300)
	de.relative = Vector2(80, 0)
	Input.parse_input_event(de)
	await process_frame
	if is_equal_approx(menu.car.rotation.y, rot0):
		return fail("garage drag did not rotate the car")
	print("garage drag-rotate OK")
	menu._close_modal()
	menu._open_career(0)
	await process_frame
	await process_frame
	await shot("career")
	menu._open_event_brief(2)
	await process_frame
	await process_frame
	await shot("career_brief")
	menu._open_events()
	await process_frame
	await process_frame
	await shot("events")
	menu._close_modal()
	gs.reset_progress()
	menu.queue_free()
	await process_frame
	for t in 3:
		gs.selected_track = t
		gs.selected_car = t
		var race = load("res://scenes/racing/race.tscn").instantiate()
		race.test_mode = true
		root.add_child(race)
		await process_frame
		for i in 260:
			race.car.throttle_in = 1.0
			race.step(1.0 / 60.0)
			if i % 20 == 0:
				await process_frame
		await process_frame
		info("track %d" % t)
		await shot("track%d" % t)
		race.queue_free()
		await process_frame
	# HUD must have a layout (this caught a real bug: HUD was blank on device)
	var race2 = load("res://scenes/racing/race.tscn").instantiate()
	race2.test_mode = true
	root.add_child(race2)
	for i in 6:
		await process_frame
	var rects: Dictionary = race2.hud._r
	print("HUD rects: %d  hud size: %s" % [rects.size(), str(race2.hud.size)])
	if rects.size() < 6:
		printerr("RENDER TEST FAILED: HUD has no touch zones")
		quit(1)
		return
	await shot("hud")
	# Real multitouch on the HUD: hold RIGHT (finger 0) and GAS (finger 1) together
	var hud = race2.hud
	for pair in [[0, hud._r["right"].get_center()], [1, hud._r["gas"].get_center()]]:
		var fe := InputEventScreenTouch.new()
		fe.index = pair[0]
		fe.position = root.get_final_transform() * pair[1]
		fe.pressed = true
		Input.parse_input_event(fe)
	await process_frame
	await process_frame
	if hud.steer != 1.0 or not hud.gas:
		return fail("multitouch: steer=%s gas=%s" % [hud.steer, hud.gas])
	print("HUD multitouch OK")
	for i in 2:
		var fr := InputEventScreenTouch.new()
		fr.index = i
		fr.pressed = false
		Input.parse_input_event(fr)
	await process_frame
	await tap(hud._r["pause"].get_center(), 2)
	if not hud.paused:
		return fail("pause tap")
	await tap(hud._ov_pause["resume"].get_center(), 3)
	if hud.paused:
		return fail("resume tap")
	get_root().get_tree().paused = false
	print("HUD pause/resume OK")
	print("RENDER TEST DONE")
	quit(0)
