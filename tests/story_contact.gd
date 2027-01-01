extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	assert("--test-mode" in OS.get_cmdline_user_args())
	var path=OS.get_environment("INTRO_DIR")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.tele.enabled=false
	TranslationServer.set_locale("ko")
	game.account.project=""
	game.sfx.mute=true
	game.sfx.music_on=false
	if game.logo_layer: game.leave_logo()
	for i in 56: await process_frame
	game.story_seen=true
	game.enter_stage(0)
	for i in 75: await process_frame
	game.ui_root.hide()
	game.overlay.hide()
	var overlay=Control.new()
	root.add_child(overlay)
	overlay.draw.connect(func():
		for y in [0,237]: overlay.draw_rect(Rect2(0,y,480,33),Color.BLACK)
		overlay.draw_string(preload("res://fonts/GmarketSansTTFBold.ttf"),Vector2(0,258),tr("「도미노를 네게 맡길게. 저 폰부터 쓰러뜨리자.」"),HORIZONTAL_ALIGNMENT_CENTER,480,14,Color("fff0cb")))
	await process_frame
	await RenderingServer.frame_post_draw
	var scene=root.get_texture().get_image()
	scene.resize(480,270,Image.INTERPOLATE_NEAREST)
	scene.save_png(path+"/5.png")
	var panel=Image.create(480,1350,false,Image.FORMAT_RGBA8)
	for i in 5:
		var shot=Image.load_from_file(path+"/%d.png"%(i+1))
		shot.convert(Image.FORMAT_RGBA8)
		panel.blit_rect(shot,Rect2i(0,0,480,270),Vector2i(0,270*i))
	panel.save_png(path+"/story.png")
	quit()
