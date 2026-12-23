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
	assert(not game.gate_memory and not game.gate_seen)
	game.close_modal()
	game.stars[Rules.theme_levels("tutorial")[-1]]=1
	game.show_screen("themes")
	for j in 4: await process_frame
	game.select_theme("normal")
	assert(game.gate_memory and game.gate_seen)
	assert(game.read_save().get_value("story","normal_gate",false))
	for j in 180: await process_frame
	assert(game.gate_memory==null and game.screen=="levels" and game.tr_t0<0)
	game.show_screen("themes")
	game.select_theme("normal")
	assert(not game.gate_memory)
	for j in 45: await process_frame
	assert(game.screen=="levels")
	game.gate_seen=false
	game.load_save()
	assert(game.gate_seen)
	game.gate_seen=false
	game.show_screen("themes")
	game.select_theme("normal")
	var touch := InputEventScreenTouch.new()
	touch.pressed=true
	game._input(touch)
	game._input(touch)
	for j in 45: await process_frame
	assert(game.gate_memory==null and game.screen=="levels")
	var cf = game.read_save()
	cf.erase_section("story")
	cf.set_value("stage_stats","normal_1",{"visits":1})
	assert(preload("res://safe_file.gd").write(game.SAVE_PATH,cf.encode_to_text().to_utf8_buffer(),true))
	game.gate_seen=false
	game.load_save()
	assert(game.gate_seen)
	game.queue_free()
	await process_frame
	print("PASS locked, full play, return, skip, reload, legacy visit")
	quit()
