# 도전 창의 성 장면 영상: 단계마다 창을 열어 지금 자리까지 걸어 들어가는 모습
# XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --rendering-driver opengl3 --resolution 960x540 --fixed-fps 30 --write-movie a.avi --script tests/castle_walk_reel.gd -- --test-mode
extends "res://tests/challenge_panel_test.gd"

func run() -> void:
	RenderingServer.render_loop_enabled = false
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	TranslationServer.set_locale("ko")
	game.show_screen("modes")
	for i in 40: await process_frame
	game.new_run()
	for i in 60: await process_frame
	game.best = {stage = 14, kills = 60, chain = 9, clears = 0, score = 2210, score_stage = 12}
	game.coins = 17
	for k in Rules.RELICS.keys().slice(0, 4): game.relics[k] = 1
	for st in [1, 3, 5, 7, 9, 12]:
		game.stage = st
		game.save_run("stage")
		game.show_screen("modes")
		game.finish_mode_entry()
		game.open_challenge()
		ranks(true)
		RenderingServer.render_loop_enabled = true
		print("SHOW ", st, " ", Engine.get_frames_drawn())
		for i in 100: await process_frame
		if st == 9 and shots != "": root.get_texture().get_image().save_png(shots + "/king.png")
		RenderingServer.render_loop_enabled = false
		game.close_modal()
	quit()
