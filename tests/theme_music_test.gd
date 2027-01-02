extends SceneTree

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/") or not "--test-mode" in OS.get_cmdline_user_args():
		quit(1)
		return
	run.call_deferred()

func run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	assert(g.test_session and not g.tele.enabled)
	if g.logo_layer: g.leave_logo()
	g.show_screen("menu")
	assert(g.current_music() == "menu")
	g.show_screen("intro")
	assert(g.current_music() == "")
	g.show_screen("modes")
	g.title.hide()
	g.screen = ""
	g.sfx.music_on = true
	for k in ["tutorial","normal","pond","elec","lava","mix","weekly"]:
		g.mode = "arena" if k == "weekly" else "stage"
		g.arena.playing = {"weekly":1}
		g.map = {"theme":"normal","decor":k}
		assert(g.current_music() == k and g.sfx.MUSIC[k].loop)
		g.sfx.music(k)
		var tw = g.sfx._bgm_tw
		g.sfx.music(k)
		assert(tw == g.sfx._bgm_tw)
		if k not in ["weekly","tutorial"]:
			g.mode = "challenge"
			g.map = {"theme":"boss" if k == "mix" else k}
			assert(g.current_music() == k)
	g.sfx.music_on = false
	g.sfx.music("weekly")
	assert(g.sfx._bgm_name == "")
	g.map = {}
	g.show_screen("menu")
	g.queue_free()
	await process_frame
	print("PASS theme music, challenge, weekly, intro, mute and continuity")
	quit()
