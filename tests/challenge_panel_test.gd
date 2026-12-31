# 도전 모드 창 검사와 화면 찍기 (진짜 서버는 안 씀, 순위는 지어낸 값)
# XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --rendering-driver opengl3 --resolution 960x540 --script tests/challenge_panel_test.gd -- --test-mode [--shots=폴더] [--lang=en]
extends SceneTree

var game
var bad := 0
var shots := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	create_timer(100.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func shot(n: String) -> void:
	if shots == "": return
	await create_timer(.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func buttons() -> Array:
	return game.popup.find_children("*", "Button", true, false).filter(func(b): return b.visible)

func press(text: String) -> void:
	for b in buttons():
		if b.text == text:
			b.pressed.emit()
			return
	check(false, "단추 없음: " + text)

func ranks(on: bool) -> void:
	var r = game.rank
	r.rows = []
	var names := ["당나귀왕", "번개새", "도미노장인", "밤하늘7", "Knight", "민지", "시바견", "하나치킨", "grape", "Mate 24"]
	var score := [18240, 15310, 12980, 12980, 9470, 8120, 6650, 5230, 4080, 3560]
	if on:
		for i in 10: r.rows.append({uid = "u%d" % i, name = names[i], stage = [41, 36, 31, 32, 25, 22, 19, 16, 14, 12][i], score = score[i], place = 3 if i == 3 else i + 1})
	r.place = 23 if on else 0
	game.account.me.sent = {name = "고집당나귀", stage = 12, score = 2210} if on else {}
	r.state = "ok"
	r.changed.emit()

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	check(game.test_session, "--test-mode 로 실행")
	TranslationServer.set_locale("ko")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	game.show_screen("modes")
	await create_timer(1.0).timeout
	await shot("0_modes")
	game.open_challenge()
	check(game.popup.again.visible, "서버가 없으면 다시 시도")
	ranks(false)
	await shot("1_first")
	press("도전 시작")
	check(game.tr_t0 >= 0 and not game.modal.visible, "바로 새 도전")
	await create_timer(5.0).timeout
	check(game.has_run_save() and game.stage == 1, "도전이 시작됨")
	# 12단계까지 간 것처럼
	game.stage = 12
	game.best = {stage = 14, kills = 60, chain = 9, clears = 0, score = 2210, score_stage = 12}
	game.relics = {}
	for k in Rules.RELICS.keys().slice(0, 4): game.relics[k] = 1
	game.relics.hourglass = 1
	game.coins = 17
	game.hp = 4
	await game.start_stage()
	await create_timer(1.0).timeout
	for kind in ["stage", "pushed", "between"]:
		if kind == "pushed": game.run.hourglass_used = game.run.get("settled", 0)
		game.save_run(kind)
		game.show_screen("modes")
		game.finish_mode_entry()
		game.open_challenge()
		ranks(true)
		game.popup.reroll.show()   # 검사 실행에서는 숨는 단추도 화면에 보이게
		check(root.get_visible_rect().encloses(game.popup.get_global_rect()), "창이 화면 안")
		await shot("2_" + kind)
		if kind == "pushed": check(game.popup.paid, "이어하기 코인 안내")
		game.back_pressed()
		check(not game.modal.visible, "뒤로 가기로 닫힘")
	game.open_challenge()
	var at := Rect2()
	for b in buttons():
		if b.text == "새로 시작": at = b.get_global_rect()
	press("새로 시작")
	await process_frame
	for b in buttons():
		if b.text == "삭제 후 시작": check(not b.get_global_rect().intersects(at), "두 번 눌러도 안 지워짐")
	await shot("3_confirm")
	check(game.has_run_save(), "묻는 동안 기록이 남음")
	press("취소")
	press("이어하기")
	await create_timer(2.0).timeout
	check(game.stage == 12 and game.screen == "", "하던 단계부터 이어짐")
	print("PASS" if bad == 0 else "FAIL %d" % bad)
	game.queue_free()
	await process_frame
	quit(mini(bad, 1))
