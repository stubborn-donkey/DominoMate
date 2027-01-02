# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/gate_memory_test.gd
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
	game.tele.enabled=false
	game.sfx.mute=true
	game.sfx.music_on=false
	if game.logo_layer: game.leave_logo()
	for j in 45: await process_frame
	game.show_screen("themes")
	game.select_theme("normal")
	assert(not game.gate_memory and not game.memories_seen.has("normal"))
	game.close_modal()
	game.stars[Rules.theme_levels("tutorial")[-1]]=1
	game.show_screen("themes")
	for j in 4: await process_frame
	game.select_theme("normal")
	assert(game.gate_memory and game.memories_seen.has("normal"))
	assert(game.read_save().get_value("story","normal_gate",false))
	for j in 210: await process_frame
	assert(game.gate_memory==null and game.screen=="levels" and game.tr_t0<0)
	game.show_screen("themes")
	game.select_theme("normal")
	assert(not game.gate_memory)
	for j in 45: await process_frame
	assert(game.screen=="levels")
	game.memories_seen.clear()
	game.load_save()
	assert(game.memories_seen.has("normal"))
	game.memories_seen.clear()
	game.show_screen("themes")
	game.select_theme("normal")
	var touch := InputEventScreenTouch.new()
	touch.pressed=true
	for j in 15: await process_frame
	game._input(touch)
	game._input(touch)   # 연타는 한 번으로 셈
	assert(game.gate_memory and game.gate_memory.asking())
	for j in 15: await process_frame
	game._input(touch)
	for j in 45: await process_frame
	assert(game.gate_memory==null and game.screen=="levels")
	var cf = game.read_save()
	cf.erase_section("story")
	cf.set_value("stage_stats","normal_1",{"visits":1})
	game.test_save = cf.encode_to_text()
	game.memories_seen.clear()
	game.load_save()
	assert(game.memories_seen.has("normal"))
	for n in range(2,Rules.THEME_ORDER.size()):
		var th = Rules.THEME_ORDER[n]
		game.stars[Rules.theme_levels(Rules.THEME_ORDER[n-1])[-1]]=1
		game.show_screen("themes")
		for j in 3: await process_frame
		assert(not game.memories_seen.has(th))
		game.select_theme(th)
		assert(game.gate_memory and game.gate_memory.key==th)
		game.back_pressed()
		for j in 45: await process_frame
		assert(game.gate_memory==null and game.screen=="levels")
		game.memories_seen.clear()
		game.load_save()
		assert(game.memories_seen.has(th))
		game.show_screen("themes")
		game.select_theme(th)
		assert(not game.gate_memory)
		for j in 45: await process_frame
		assert(game.screen=="levels")
	game.queue_free()
	await process_frame
	print("PASS locked, full play, return, skip, reload, legacy visit")
	quit()
