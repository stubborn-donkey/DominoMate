# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/first_story_test.gd
extends SceneTree

var game

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if data.is_empty() or not OS.get_user_data_dir().begins_with(data + "/") or not data.begins_with("/tmp/") or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	game.show_screen("levels")
	game.sfx.mute = true
	game.sfx.music_on = false
	game.enter_stage(0)
	assert(game.story != null and not game.visit_on)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	for n in 2:   # 첫 탭은 안내만, 두 번째에 건너뜀
		for j in 15: await process_frame
		assert(game.story != null)
		game._input(tap)
	assert(game.story == null and game.visit_on and game.map.doms.is_empty())
	assert(game.first_step().cell == Vector2i(1,1))
	game.click_cell(2,1,null)
	assert(game.first_step().cell == Vector2i(1,1))
	game.click_cell(3,2,null)
	assert(game.first_step().cell == Vector2i(3,2))
	game.click_cell(3,2,null)
	game.click_cell(1,1,2)
	assert(game.first_step().cell == Vector2i(1,1))
	game.click_cell(1,1,0)
	assert(game.first_step().cell == Vector2i(3,1))
	game.click_cell(3,1,null)
	game.click_cell(4,1,null)
	assert(game.first_step().cell.x == -1)
	game.retry()
	assert(game.story == null and game.first_step().cell == Vector2i(1,1))
	game.show_screen("levels")
	game.enter_stage(0)
	assert(game.story == null)
	game.show_screen("levels")
	game.story_seen = false
	game.stars[0] = 1
	game.enter_stage(0)
	assert(game.story == null)
	game.show_screen("levels")
	game.stars.clear()
	game.enter_stage(0,game.title)
	for i in 1170: await process_frame
	assert(game.story == null and game.phase == "place" and game.map.doms.is_empty())
	assert(game.try_ms < 1800)
	print("PASS story, skip, first steps, retry, re-entry, clock")
	game.queue_free()
	await process_frame
	quit()
