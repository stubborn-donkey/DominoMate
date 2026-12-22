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
			result.actions.get_child(-1).pressed.emit()
			for i in 20: await process_frame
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
	game.queue_free()
	for i in 5: await process_frame
	print("PASS stage transitions, first placement, switch, door and retry")
	quit()

func check_switch() -> void:
	assert(not game.board.door_nodes[0].visible)
	var button = game.board.sw_nodes[0]
	assert(button[0].position.y < button[1])
