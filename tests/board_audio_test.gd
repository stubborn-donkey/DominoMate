# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/board_audio_test.gd
extends SceneTree

func _initialize():
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data+"/") or FileAccess.file_exists("user://save.cfg"):
		quit(1)
		return
	run.call_deferred()

func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	for i in 45: await process_frame
	g.start_level(0)
	var sound: Sfx = g.sfx
	for i in 4: await process_frame
	assert(sound._last.has("guide_light"))
	assert(not sound._room.playing)
	g.click_cell(5,1,null)
	assert(sound._last.has("blocked"))
	sound._last.erase("guide_light")
	for i in range(1,5):
		g.click_cell(i,1,0)
		assert(sound._last.has("guide_light") == (i == 4))
	sound._last.erase("guide_light")
	g.click_cell(4,1,2)
	assert(not sound._last.has("guide_light"))
	g.click_cell(4,1,0)
	assert(sound._last.has("guide_light"))
	sound.landing(3)
	assert(not sound._last.has("chain_beat"))
	sound.landing(4)
	assert(sound._last.has("chain_beat"))
	sound.music_on = false
	for theme in ["pond","elec","lava","mix"]:
		g.start_level(Rules.theme_levels(theme)[0])
		for i in 25: await process_frame
		assert(sound._room.stream == sound.ROOMS[theme] and sound._room.playing)
		assert(is_equal_approx(sound._room.volume_db,sound.ROOM_DB[theme]))
		sound.board_audio(theme,true,.5)
		assert(sound._room.volume_db < sound.ROOM_DB[theme])
	sound.mute = true
	sound.boss_break(true)
	sound.crown_landing(true)
	assert(not sound._last.has("boss_impact") and not sound._last.has("crown_resolve"))
	await process_frame
	assert(not sound._room.playing)
	sound.mute = false
	await process_frame
	assert(sound._room.playing)
	g.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	assert(not sound._room.playing)
	g.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	assert(sound._room.playing)
	g.show_screen("menu")
	await process_frame
	assert(not sound._room.playing)
	for level in [Rules.theme_levels("normal")[-2], Rules.theme_levels("normal")[-1], Rules.theme_levels("mix")[-1]]:
		sound._last.clear()
		g.start_level(level)
		for line in g.map.sol:
			for piece in line:
				g.map.doms.append({x=piece.x,y=piece.y,dir=piece.dir,p=piece.p})
				g.hand.erase(piece.p)
		g.board.build_dynamic()
		g.try_push()
		for frame in 450:
			await process_frame
			if g.stage_result: break
		assert(g.stage_result and g.stage_result.boss)
		for frame in 60:
			await process_frame
			if g.story: g.story.finish()   # 첫 클리어 영상은 건너뛰고 결과 소리 확인
		assert(sound._last.has("boss_impact"))
		assert(sound._last.has("crown_resolve"))
	g.queue_free()
	await process_frame
	print("PASS tutorial, chain, themes, mute, focus, menu, queen, king, palace")
	quit()
