extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	if not "--test-mode" in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/"):
		quit(1)
		return
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	assert(g.test_session and not g.tele.enabled)
	if g.logo_layer: g.leave_logo()
	g.sfx.mute=true
	TranslationServer.set_locale("ko")
	for i in Rules.LEVELS.size(): g.stars[i]=7
	var idx=Rules.theme_levels("pond")[2]
	var board_map=Rules.gen_level(idx)
	for pos in [Vector2i(2,2),Vector2i(3,2),Vector2i(5,4)]:
		board_map.cells[pos.y*board_map.W+pos.x].t="lily"
	board_map.cells[4*board_map.W+6].t="water"
	g.level_cache[idx]=board_map
	g.start_level(idx)
	g.finish_arrival()
	for f in 15: await process_frame
	var count_before=g.hand.size()
	g.click_cell(6,4,0)
	assert(g.map.doms.is_empty() and g.hand.size()==count_before)
	g.click_cell(2,2,0)
	assert(g.map.doms.size()==1 and g.hand.size()==count_before-1)
	print("PASS water blocked, stone placed")
	if OS.has_environment("STONE_SHOT"):
		for f in 16: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("STONE_SHOT"))
	g.queue_free()
	await process_frame
	quit()
