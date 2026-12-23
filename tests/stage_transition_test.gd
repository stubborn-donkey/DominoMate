# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/stage_transition_test.gd
extends SceneTree

var game

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if data.is_empty() or not OS.get_user_data_dir().begins_with(data + "/") or not data.begins_with("/tmp/") or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		quit(1)
		return
	run.call_deferred()

func click(pressed: bool, pos: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = pressed
	game._input(event)
	if not game.stage_result:
		game._unhandled_input(event)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	game.show_screen("menu")
	game.tele.enabled = false
	game.sfx.mute = true
	game.sfx.music_on = false
	for i in 30: await process_frame
	for index in [0, 1, 6, 7]:
		game.start_level(index)
		for line in game.map.sol:
			for s in line:
				game.map.doms.append({x=s.x,y=s.y,dir=s.dir,p=s.p})
				game.hand.erase(s.p)
		game.board.build_dynamic()
		game.try_push()
		if index == 1: click(true, Vector2(200,100))
		for i in 600:
			if game.stage_result: break
			await process_frame
		var result = game.stage_result
		assert(result and not result.failed)
		result.advance(2.)
		if index < 2:
			if index == 1: click(false, Vector2(200,100))
			var button: Button = result.actions.get_child(-1)
			var location := button.get_global_rect().get_center()
			click(true, location)
			click(false, location)
			button.pressed.emit()
			for i in 3: await process_frame
			var stock: int = game.hand.size()
			var repeated := location + Vector2(2,1)
			var touch := InputEventScreenTouch.new()
			touch.position = repeated
			touch.pressed = true
			game._input(touch)
			assert(game.touches.is_empty())
			click(true, repeated)
			click(false, repeated)
			touch.pressed = false
			game._input(touch)
			assert(game.hand.size() == stock and game.down == null)
			if index == 1:
				for i in 6: await process_frame
				touch.pressed = true
				assert(not game.repeated_next_tap(touch))
			assert(game.level == index+1 and game.phase == "place")
			var start = game.map.sol[0][0]
			var point = game.cpos(start.x,start.y)
			click(true, point)
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(5,0)
			motion.position = point + motion.relative
			game._unhandled_input(motion)
			click(false, motion.position)
			assert(game.dom_at(start.x,start.y) != null and game.cam_man == null and game.down == null)
		else:
			assert(game.map.press_t >= 0)
			for t in [3.4,3.6,4.0]:
				result.advance(t-result.t)
				check_switch()
			result.toggle_board()
			check_switch()
			game.retry()
			await process_frame
			assert(game.board.door_nodes[0].visible)
	# 도전 모드에서 생성 중 들어온 입력은 새 판에 남기지 않는다.
	game.new_run()
	game.stage = 27
	for j in 15: game.add_piece("n", "")
	seed(394)
	game.start_stage()
	assert(game.generating)
	click(true, Vector2(210,105))
	assert(game.down == null and game.rdrag == null)
	for frame in 1500:
		if not game.generating and game.tr_t0 < 0: break
		await process_frame
	assert(not game.generating and not game.curtain.visible)
	assert(game.phase == "place" and game.stage == 27 and game.visit_on)
	click(false, Vector2(210,105))
	assert(game.map.doms.all(func(d): return d.get("fixed",false)))
	var saved = game.read_run_save()
	assert(saved.stage == 27 and saved.map.sol == game.map.sol)
	game.queue_free()
	for i in 5: await process_frame
	print("PASS repeated taps, first placement, switch, door, retry, challenge generation and save")
	quit()

func check_switch() -> void:
	assert(not game.board.door_nodes[0].visible)
	var button = game.board.sw_nodes[0]
	assert(button[0].position.y < button[1])
