extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	assert("--test-mode" in OS.get_cmdline_user_args())
	TranslationServer.set_locale("ko")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.account.project=""
	game.tele.enabled=false
	game.sfx.mute=true
	game.sfx.music_on=false
	TranslationServer.set_locale("ko")
	if game.logo_layer: game.leave_logo()
	for i in 23: await process_frame
	game.story_seen=true
	var path=OS.get_environment("INTRO_DIR")
	for level in [0,1,2]:
		game.enter_stage(level)
		for i in 46: await process_frame
		for step in (3 if level==0 else 1):
			await RenderingServer.frame_post_draw
			print(level," ",step," ",game.mate_caption.message)
			root.get_texture().get_image().save_png(path+"/play%d%d.png"%[level,step])
			if level==0:
				if step==0: game.click_cell(1,1,0)
				for i in (12 if step==0 else 53): await process_frame
	quit()
