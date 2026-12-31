# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/mode_entry_test.gd -- --lang=ko
extends SceneTree

const ChallengePanel = preload("res://challenge_panel.gd")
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
	game.start_game()
	for i in 20: await process_frame
	assert(game.screen == "intro" and game.intro_player.paused)
	for i in 13: await process_frame
	assert(not game.intro_player.paused and game.intro_player.is_playing())
	var video := game.intro_player.get_global_rect() as Rect2
	assert(root.get_visible_rect().grow(1).encloses(video))
	assert(absf(video.size.x - video.size.y*16/9) < 2)
	game.intro_done()
	for i in 18: await process_frame
	var cards = game.mode_cards
	assert(game.screen == "modes" and cards[0].position.y < cards[1].position.y)
	for i in 20: await process_frame
	for card in cards:
		assert(card.position.y == 0 and card.modulate.a == 1)
	var first := cards[0].get_global_rect() as Rect2
	var last := cards[-1].get_global_rect() as Rect2
	var width := root.get_visible_rect().size.x
	assert(first.position.x >= 0 and last.end.x <= width)
	assert(absf(last.end.x - first.position.x - minf(width-22,782)) <= 2)
	game.show_screen("themes")
	game.show_screen("modes")
	assert(game.mode_entry == null)
	# 네 모드 모두 물음표가 있고, 잠긴 모드에서도 설명만 열림 (봤다는 표시는 안 남음)
	assert(cards.size() == 4)
	for card in cards:
		var marks: Array = card.find_children("*","Button",true,false).filter(func(b): return b.text == "?")
		assert(marks.size() == 1 and marks[0].size.x <= 14 and marks[0].size.y <= 14)
		# 글자 왼쪽 아래 20칸을 눌러도 물음표가 받고, 누르는 자리가 카드 밖으로 나가지 않음
		var hit: Vector2 = marks[0].size + Vector2(-26,14)
		assert(marks[0]._has_point(hit) and not marks[0]._has_point(marks[0].size + Vector2(4,0)))
		assert(card.find_children("*","Button",true,false).size() == 2)   # 물음표와 입장 단추뿐
		marks[0].pressed.emit()
		assert(game.modal.visible and game.popup.lines.size() == 4 and game.popup.buttons[0].text == "확인")
		game.popup.buttons[0].pressed.emit()
		assert(not game.modal.visible and game.mode_briefed.is_empty() and game.screen == "modes")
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
		var key := "stage" if idx==0 else "challenge"
		assert(game.modal.visible and game.popup and game.tr_t0<0)
		assert(not game.mode_briefed.has(key))
		game.back_pressed()
		assert(not game.modal.visible and not game.mode_briefed.has(key))
		var help_button: Button
		var action: Button
		for b in cards[idx].find_children("*","Button",true,false):
			if b.text == "?": help_button = b
			else: action = b
		help_button.pressed.emit()
		assert(game.modal.visible and game.popup.buttons[0].text == "확인")
		var guide = game.popup
		for line in 4:
			guide._process(.52 if line==0 else guide.BEAT)
			assert(guide.row == line and not guide.buttons[0].disabled)
		guide._process(guide.BEAT)
		assert(guide.row == -1 and not guide.is_processing())
		game.popup.buttons[0].pressed.emit()
		assert(not game.mode_briefed.has(key) and game.tr_t0<0)
		action.pressed.emit()
		assert(game.modal.visible)
		game.popup.buttons[0].pressed.emit()
		assert(game.read_save().get_value("mode_guide",key,false))
		if idx == 1:   # 도전은 랭킹 창을 거쳐 시작
			assert(game.popup is ChallengePanel and game.tr_t0 < 0)
			for b in game.popup.find_children("*","Button",true,false):
				if b.text == "도전 시작": b.pressed.emit()
		assert(game.tr_t0 >= 0 and game.mode_entry == null)
		assert(game.tr_kind == ("flip" if idx == 0 else "piece"))
		if idx == 0:
			for i in 60: await process_frame
			assert(game.screen == "themes")
			game.show_screen("modes")
			for i in 3: await process_frame
	for i in 80: await process_frame
	game.show_screen("modes")
	assert(game.has_run_save())
	game.mode_briefed.erase("challenge")
	for button in cards[1].find_children("*","Button",true,false):
		if button.text not in ["?",""]: button.pressed.emit()
	assert(game.popup is ChallengePanel and not game.popup.saved.is_empty())
	game.back_pressed()
	game.clear_run_save()
	game.mode_briefed.clear()
	game.load_save()
	assert(game.mode_briefed.size()==2)
	for idx in 2:
		game.show_screen("modes")
		for i in 3: await process_frame
		for button in cards[idx].find_children("*","Button",true,false):
			if button.text not in ["?",""]: button.pressed.emit()
		if idx == 1:
			assert(game.popup is ChallengePanel)
			game.close_modal()
			continue
		assert(not game.modal.visible and game.tr_t0>=0)
		for i in 60: await process_frame
	print("PASS first entry, back, help, saved guide flags and repeat entry in both modes")
	game.queue_free()
	for i in 3: await process_frame
	quit()
