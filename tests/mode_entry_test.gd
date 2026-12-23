# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/mode_entry_test.gd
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
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	game.show_screen("menu")
	for i in 30: await process_frame
	game.show_screen("intro")
	game.intro_done()
	for i in 18: await process_frame
	var cards = game.mode_cards
	assert(game.screen == "modes" and cards[0].position.y < cards[1].position.y)
	for i in 20: await process_frame
	for card in cards:
		assert(card.position.y == 0 and card.modulate.a == 1)
	game.show_screen("themes")
	game.show_screen("modes")
	assert(game.mode_entry == null)
	for idx in 2:
		game.begin_mode_entry()
		for i in 3: await process_frame
		var slot = cards[idx].get_parent()
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = slot.get_global_rect().get_center()
			event.pressed = pressed
			root.push_input(event,true)
		assert(game.tr_t0 >= 0 and game.mode_entry == null)
		assert(game.tr_kind == ("flip" if idx == 0 else "piece"))
		if idx == 0:
			for i in 60: await process_frame
			assert(game.screen == "themes")
			game.show_screen("modes")
			for i in 3: await process_frame
	print("PASS mode entrance, return, early stage and challenge taps")
	game.queue_free()
	for i in 3: await process_frame
	quit()
