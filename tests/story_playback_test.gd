extends SceneTree
func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/") or not "--test-mode" in OS.get_cmdline_user_args():
		quit(1)
		return
	run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	assert(game.test_session and not game.tele.enabled)
	if game.logo_layer: game.leave_logo()
	game.sfx.mute=true
	game.sfx.music_on=false
	for i in 20: await process_frame
	for key in ["normal","pond","elec","lava","mix","ending"]:
		game.play_story(key)
		var film=game.story
		var frames=film.FRAMES[key]
		for i in frames+12:
			await process_frame
			if not game.story:
				print(key," finished ",i)
				break
			if i%60==42:
				assert(film.player.is_playing() and film.last_frame>0)
				if OS.has_environment("FILM_CAPTURE"):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(OS.get_environment("FILM_CAPTURE").path_join(key+str(i)+".png"))
		assert(not game.story)
	for k in Rules.THEME_ORDER.size():
		var level=Rules.theme_levels(Rules.THEME_ORDER[k])[-1]
		var expected=Rules.THEME_ORDER[k+1] if k<5 else "ending"
		assert(game.clear_film(level)==expected)
		assert(game.clear_film(level-1)=="")
		game.start_level(level)
		for i in 3: await process_frame
		for line in game.map.sol:
			for piece in line:
				game.map.doms.append({x=piece.x,y=piece.y,dir=piece.dir,p=piece.p})
				game.hand.erase(piece.p)
		game.board.build_dynamic()
		game.try_push()
		game.anim.step=70.
		for i in 320:
			await process_frame
			if game.story: break
		assert(game.stage_result and not game.stage_result.failed)
		assert(game.story and game.story.key==expected)
		var tap=InputEventScreenTouch.new()
		tap.pressed=true
		for i in 15: await process_frame
		game._input(tap)
		game._input(tap)
		assert(game.story and game.story.asking())
		for i in 15: await process_frame
		game._input(tap)
		assert(game.story==null)
		for i in 50: await process_frame
		assert(game.stage_result.t>=game.stage_result.READY)
		if k<5:
			assert(game.memories_seen.has(expected) and game.clear_film(level)=="")
		game.close_stage_result()
		game.show_screen("menu")
		print("PASS clear, film, skip and result ",expected)
	game.queue_free()
	await process_frame
	quit()
