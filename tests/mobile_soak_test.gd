# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/mobile_soak_test.gd -- --test-mode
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

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	assert(game.test_session and not game.tele.enabled)
	game.sfx.mute=true
	game.sfx.music_on=false
	for i in 10: await process_frame
	var baseline := 0
	var start := Time.get_ticks_msec()
	var levels := [0,1,2,6,12,21,22,32,43,52]
	var laps := 100 if "--long" in OS.get_cmdline_user_args() else 10
	for lap in laps:
		var times := []
		for idx in levels:
			var t := Time.get_ticks_usec()
			game.start_level(idx)
			times.append((Time.get_ticks_usec()-t)/1000.)
			for i in 3: await process_frame
			var s: Dictionary = game.map.sol[0][0]
			game.sel_key=game.pk(s.p)
			game.click_cell(s.x,s.y,s.dir)
			assert(game.dock.placed > 0)
			await process_frame
			game.reset_stage()
			for i in 3: await process_frame
			assert(game.dock.placed==0 and game.phase=="place")
			if idx in [0,21]:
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
				assert(game.stage_result and not game.stage_result.failed)
				game.stage_result.advance(3.8)
				game.retry()
				for i in 3: await process_frame
				assert(not game.stage_result)
		game.show_screen("menu")
		for i in 15: await process_frame
		var nodes := get_node_count()
		if lap==1: baseline=nodes
		print("lap=",lap+1," nodes=",nodes," orphan=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)," memMiB=",snappedf(OS.get_static_memory_usage()/1048576.,.01)," tweens=",get_processed_tweens().size()," enter_ms=",times," total_s=",(Time.get_ticks_msec()-start)/1000.)
		assert(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0)
		if lap>1: assert(nodes<=baseline+5)
	game.queue_free()
	for i in 5: await process_frame
	print("PASS ",laps*levels.size()," entries and resets, ",laps*2," accelerated wins with retries")
	quit()
