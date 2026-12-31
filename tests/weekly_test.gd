# 주간 시험 맵 검사: 맵 자료가 캐낸 맵과 같은지(저장된 풀이로 확인), 들어가기 → 밀기 → 결과 → 나갔다 와서 이어 하기
# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tests/weekly_test.gd -- 풀이.var [--shots=폴더] [--ko]
#  풀이.var 는 tests/weekly_big.gd 가 저장한 것. 정답이라 저장소에는 넣지 않음
extends SceneTree

const Weekly = preload("res://weekly.gd")
const Code = preload("res://arena_code.gd")
var game
var bad := 0
var shots := ""

func _initialize() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/"): return quit(1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	RenderingServer.render_loop_enabled = false   # --fixed-fps 와 함께: 찍을 때만 그림
	create_timer(400.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("통과: " if ok else "실패: ", what)

func wait(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	if shots == "": return
	RenderingServer.render_loop_enabled = true
	await wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false

func press(t: String) -> void:
	for b in game.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree():
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.position = b.get_global_rect().get_center()
				e.pressed = down
				root.push_input(e, true)
			await wait(3)
			return
	check(false, "단추 없음: " + t)

func settle() -> void:
	for i in 300:
		await process_frame
		if game.tr_t0 < 0: break
	await wait(60)

func layout(p: Array) -> Array:
	return p.map(func(q): return {x = q.x, y = q.y, dir = q.dir, i = Code.kind_index(q.k, q.el)})

func push_until_result() -> void:
	game.try_push()
	for i in 4000:
		await process_frame
		if game.phase == "result": break
	await wait(60)

func run() -> void:
	var data: Dictionary = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ).get_var()
	var d := Weekly.board(0)
	var n := 0
	var ok := 0
	var best: Array = data.wins[0]
	var worst: Array = data.wins[0]
	for p in data.wins:
		n += 1
		if Code.wins(d, layout(p)): ok += 1
		if Weekly.total(layout(p)) < Weekly.total(layout(best)): best = p
		if Weekly.total(layout(p)) > Weekly.total(layout(worst)): worst = p
	var hi := Weekly.total(layout(worst))
	var m := Code.to_board(d)
	var same := func(k): return m[k].size() == data.m[k].size() and m[k].all(func(e): return data.m[k].any(func(o): return ["x", "y", "pc", "hp", "imm", "weak"].all(func(f): return o.get(f) == e.get(f))))
	check(same.call("enemies") and same.call("balls") and range(m.cells.size()).all(func(i): return m.cells[i].t == data.m.cells[i].t and m.cells[i].push == data.m.cells[i].push), "캐낸 맵과 칸·말·구슬이 같음")
	check(n > 0 and ok == n, "저장된 풀이 %d개가 모두 전멸 (%d)" % [n, ok])
	check(Weekly.score(34, 34, layout(best)) == Weekly.info(0).par and best.size() == Weekly.info(0).count, "컴퓨터 기록 %d" % Weekly.info(0).par)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	if OS.get_cmdline_user_args().has("--ko"): TranslationServer.set_locale("ko")
	await settle()
	game.stars[preload("res://rules.gd").LEVELS.size() - 1] = 1   # 스테이지 모드를 끝까지 깨야 열림
	game.show_screen("modes")
	await settle()
	await shot("1_modes")
	Weekly.shift = Weekly.EPOCH - int(Time.get_unix_time_from_system()) + 60   # 1주차로 맞춤
	game.arena.weekly.roll()
	await press("위클리 메이트")
	await press("플레이")
	await shot("2_intro")
	await press("플레이")
	await settle()
	check(game.mode == "arena" and game.map.W == 20 and game.hand.size() == 40, "큰 판과 도미노 40개")
	await shot("3_board")
	var long: Array = layout(worst)
	long.sort_custom(func(a, b): return m.cells[a.y * m.W + a.x].push and not m.cells[b.y * m.W + b.x].push)   # 시작 칸 도미노부터
	# 도미노 하나를 빼서 거의 깬 배치를 만듦 (가장 적게 남는 것)
	var some := []
	var least := 99
	for i in long.size():
		var q := long.duplicate()
		q.remove_at(i)
		var left := Code.left_after(d, q)
		if left > 0 and left < least:
			least = left
			some = q
	game.arena.put_back(some)
	await wait(70)
	check(game.arena.weekly.layout.size() == some.size(), "놓은 배치 저장")
	await push_until_result()
	var dead: int = game.map.enemies.filter(func(e): return e.get("dead", false)).size()
	var part: int = Weekly.score(dead, 34, some)
	check(game.modal.visible and dead == 34 - least and dead > 0 and part == maxi(0, dead * 10 - Weekly.total(some)) and game.arena.weekly.best == part, "못 깨도 총점 기록 (말 %d개, %d점)" % [dead, part])
	check(Weekly.score(34, 34, range(40).map(func(i): return {i = Code.kind_index(["n", "big", "split", "n"][[20, 24, 28, 40].find_custom(func(t): return i < t)], "" if i < 28 else "fire")})) > Weekly.score(33, 34, range(12).map(func(_i): return {i = 0})), "가방을 다 써서 깨도, 감점 24 이상 쓰고 하나 남긴 사람보다 높음")
	await shot("4_fail")
	await press("나가기")
	await settle()
	check(game.screen == "modes", "나가면 모드 선택")
	check(game.modal.visible, "나가면 순위 창")
	await press("플레이")
	await settle()
	check(game.arena.placed_now(game.map).size() == some.size() and game.hand.size() == 40 - some.size(), "다시 들어오면 놓던 배치 그대로")
	game.reset_stage()
	game.arena.put_back(long)
	await push_until_result()
	check(game.arena.weekly.best == 420 - hi, "총점 %d 로 성공" % (420 - hi))
	await shot("5_clear")
	await press("다시 하기")
	await wait(30)
	await shot("6_again")
	game.reset_stage()
	game.arena.put_back(layout(best))
	await push_until_result()
	check(game.arena.weekly.best == Weekly.info(0).par, "컴퓨터 총점까지 올림")
	await press("나가기")
	await settle()
	await shot("7_modes_after")
	var again := Weekly.new()
	again.setup(game.arena)
	check(again.best == Weekly.info(0).par or game.test_session, "껐다 켜도 기록 남음")
	again.free()
	print("주간 시험 맵 검사: 문제 %d개" % bad)
	quit(1 if bad else 0)
