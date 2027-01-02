# 개발자 모드는 게임 주인의 구글 계정에서만, 아레나·위클리는 스테이지 모드를 끝까지 깨야 열리는지 검사
# 실행: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/dev_owner_test.gd
#  화면도 찍기: XDG_DATA_HOME=$(mktemp -d) xvfb-run godot --fixed-fps 30 --resolution 960x540 --script tests/dev_owner_test.gd -- --shots=/tmp/폴더 [--lang=en]
extends SceneTree

const Rules = preload("res://rules.gd")
var game
var bad := 0
var shots := ""

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		return quit(1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	create_timer(300.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func wait(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	if shots == "": return
	await wait(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func locked() -> bool:
	for open in [game.open_arena, game.open_daily]:
		open.call()
		var stopped: bool = game.modal.visible and game.popup.get_script() == game.NoticePanel and game.tr_t0 < 0
		game.close_modal()
		if not stopped: return false
	return true

# 코드 입력의 "위클리 N"·"위클리 N 정답": 주인이 아니면 까닭을 알려 주고, 주인이면 그 주차가 열림
func week_codes(acc) -> void:
	var arena = game.arena
	var why := func(code: String) -> String:
		arena.take_code(code)
		await wait(3)
		var said: String = "\n".join(game.popup.lines) if game.modal.visible else ""
		await shot("week_" + str(said.length()))
		game.close_modal()
		return said
	game.show_screen("arena")
	await wait(60)
	check(game.tr("없는 주차") == await why.call("위클리999정답"), "없는 주차 안내")
	check(not game.test_session or game.tr("개발자 모드에서는 안 열림\n새로고침 뒤 다시 입력") == await why.call("위클리1정답"), "개발자 모드 안내")
	acc.me.google = false
	acc.is_owner = false
	check(game.tr("게임 주인의 구글 계정에서만 열림\n지금은 구글 로그인 안 됨") == await why.call("위클리1정답"), "로그인 안 했을 때 안내")
	acc.me.google = true
	acc.keep_login("t", "r", "다른 사람", 3600)
	check(game.tr("게임 주인의 구글 계정에서만 열림") == await why.call(" 위클리 1 정답 "), "다른 계정일 때 안내")
	acc.keep_login("t", "r", "주인", 3600)
	arena.take_code("위클리 1")
	await wait(60)
	check(game.screen != "arena" and arena.playing.get("trial", false), "주인은 위클리 1 이 열림")
	game.close_modal()

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	var acc = game.account
	game.show_screen("menu")
	await wait(5)

	# 보통 사람: 개발자 버튼 없음, 두 모드 잠김
	acc.owner_uids = ["주인".sha256_text()]
	check(not game.dev_btn.visible and not game.is_dev(), "로그인 전에는 개발자 버튼 없음")
	game.press_dev()
	check(not game.dev_on and not game.modal.visible, "주인이 아니면 눌러도 안 켜짐")
	acc.me.google = false
	acc.keep_login("t", "r", "주인", 3600)
	check(not game.is_dev(), "구글 로그인이 아니면 안 됨")
	acc.me.google = true
	acc.keep_login("t", "r", "다른 사람", 3600)
	check(not game.is_dev() and game.arena.weekly.ahead("위클리 1") < 0, "다른 구글 계정은 안 됨")
	game.show_screen("modes")
	await wait(40)
	check(locked() and game.mode_rec.arena[1].text == "잠김" and game.mode_rec.daily[1].text == "잠김", "두 모드 잠김")
	await shot("1_locked")
	game.open_daily()
	await shot("2_locked_weekly")
	game.close_modal()

	# 마지막 판만 남으면 아직 잠김, 마지막 판을 깨면 열림
	for i in Rules.LEVELS.size() - 1: game.stars[i] = 1
	check(locked(), "마지막 판 전에는 잠김")
	game.stars[Rules.LEVELS.size() - 1] = 1
	game.modes_opened = true
	game.leave_last_stage()
	check(game.modal.visible and not game.modes_opened and game.mode_rec.daily[1].text != "잠김", "새 모드 알림")
	await shot("3_opened")
	game.close_modal()
	check(not locked(), "두 모드 열림")
	game.close_modal()
	game.stars.clear()
	await wait(80)

	# 주인: 로그인하면 바로 버튼이 보이고 두 모드가 열림. 켤 때 한 번 물어봄
	acc.keep_login("t", "r", "주인", 3600)
	check(game.is_dev() and game.dev_btn.visible and game.more_modes(), "주인 계정")
	check(not game.dev_on, "로그인만으로 저장이 멈추지 않음")
	check(game.arena.weekly.ahead("위클리 1") == 0, "주인은 위클리 미리 해 보기 됨")
	game.close_modal()
	await week_codes(acc)
	game.show_screen("menu")
	await shot("4_owner_menu")
	game.press_dev()
	check(not game.dev_on and game.modal.visible, "켜기 전에 물어봄")
	await shot("5_ask")
	for b in game.popup.find_children("*", "Button", true, false):
		if b.text == "켜기":
			b.pressed.emit()
			break
	check(game.dev_on and game.test_session and game.modal.visible, "켜면 개발자 창")
	await shot("6_dev")
	game.close_modal()
	game.dev_on = false
	acc.forget()
	check(not game.is_dev() and not game.dev_btn.visible and not game.more_modes(), "로그아웃하면 다시 숨음")
	print("PASS 개발자 모드·새 모드 잠금" if bad == 0 else "실패 %d개" % bad)
	game.queue_free()
	await wait(3)
	# 고정 FPS 검사에서도 오디오 스레드가 재생 자원을 정리할 시간을 준다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(mini(bad, 1))
