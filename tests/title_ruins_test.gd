# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/title_ruins_test.gd -- --test-mode
extends SceneTree

func _initialize():
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data + "/"):
		quit(1)
		return
	if not "--test-mode" in OS.get_cmdline_user_args():
		quit(1)
		return
	run.call_deferred()

func check_orbit(title, sound):
	var period: float = title.DAWN_PERIOD if title.complete else title.NIGHT_PERIOD
	title.orbit_time = 0.
	title.update_camera()
	var start: Transform3D = title.camera.transform
	var target: Vector2 = title.crown_target.position
	title.advance(1.,sound,false)
	assert(title.orbit_time == 0. and title.camera.transform == start)
	for quarter in 4:
		title.advance(period/4.,sound,true)
		if quarter % 2 == 0:
			assert(absf(title.camera.position.x) > .9)
		assert(title.crown_target.position.distance_to(target) < 5.)
	assert(title.camera.transform.is_equal_approx(start))
	print("PASS orbit ", period, "s, pause, crown target, loop")

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	assert(game.test_session and not game.tele.enabled)
	game.sfx.mute=true
	game.sfx.music_on=false
	for i in 10: await process_frame
	game.stars.clear()
	for i in Rules.LEVELS.size(): game.stars[i]=1
	game.stars.erase(21)
	game.skipped[21]=true
	game.show_screen("menu")
	assert(not game.title_ruins.complete)
	assert(game.title_ruins.view.size == game.board.get_viewport().size)
	assert(game.title_ruins.image.scale == Vector2.ONE)
	assert(game.title_ruins.piece_material.shader == Pieces.SHADER)
	check_orbit(game.title_ruins,game.sfx)
	game.start_level(21)
	for i in 3: await process_frame
	for line in game.map.sol:
		for piece in line:
			game.map.doms.append({x=piece.x,y=piece.y,dir=piece.dir,p=piece.p})
			game.hand.erase(piece.p)
	game.board.build_dynamic()
	game.try_push()
	game.anim.step=70.
	for i in 240:
		await process_frame
		if game.stage_result: break
	assert(game.stage_result and not game.stage_result.failed and game.pending_collapse)
	game.close_stage_result()
	game.show_screen("menu")
	assert(game.title_ruins.elapsed==0 and game.title_ruins.complete)
	for i in 130: await process_frame
	assert(game.title_ruins.elapsed>=3.4 and not game.pending_collapse)
	game.show_screen("modes")
	game.show_screen("menu")
	assert(game.title_ruins.complete and game.title_ruins.elapsed>=3.4)
	check_orbit(game.title_ruins,game.sfx)
	assert(game.title_ruins.tap())
	print("PASS: ",Rules.LEVELS.size()," stages, skip, last clear, collapse, return")
	game.queue_free()
	for i in 5: await process_frame
	quit()
