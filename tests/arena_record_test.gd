# 아레나 플레이 기록 검사. 실제로 보내지 않고 보낼 목록만 봄
# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tests/arena_record_test.gd
extends SceneTree

const Code = preload("res://arena_code.gd")
var bad := 0
var game
var arena

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data) or FileAccess.file_exists("user://save.cfg"):
		return quit(1)
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func rows(n: String) -> Array:
	return game.tele.fs_queue.filter(func(e): return e.name == n)

func settle() -> void:
	for i in 400:
		await process_frame
		if game.tr_t0 < 0: break
	for i in 20: await process_frame

func shove(layout: Array) -> void:
	arena.put_back(layout)
	game.try_push()
	for i in 4000:
		await process_frame
		if game.phase == "result": break
	for i in 10: await process_frame

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	arena = game.arena
	await settle()
	var tele = game.tele
	tele.project_id = "test"
	tele.api_key = "test"
	tele.fs_url = "http://127.0.0.1:1"
	tele.busy_fs = true    # 보내지 않고 쌓기만
	tele.enabled = true
	game.mode_briefed.arena = true
	# 만들기: 시작 → 완성 → 공개
	arena.new_map()
	var e: Dictionary = arena.maps[0]
	var d: Dictionary = e.map
	d.things[2 * 9 + 5] = {t = "piece", pc = "pawn", el = "", hp = 1}
	var sol := []
	for i in 4: sol.append({x = 1 + i, y = 2, dir = 0, i = 0})
	d.bag[0] = 5
	game.show_screen("arena_edit")
	arena.prove(sol)
	arena.prove(sol)
	e.posted = arena.online.id_of(d)
	arena.record.made(e, "posted")
	var make := rows("arena_make")
	check(make.map(func(r): return r.step) == ["new", "proven", "posted"], "단계마다 한 번: %s" % [make])
	check(make[0].make_id == make[2].make_id and make[2].map_id == e.posted and not make[0].has("map_id") and make[1].par == 4 and make[1].pieces == 1, "만들기 내용")
	# 만들기 화면의 밀기는 안 셈
	arena.start(true)
	await shove(sol)
	arena.leave()
	check(rows("arena_play").is_empty(), "만들기 화면의 밀기는 안 셈")
	# 한 번 못 깨고, 다음에 깨고, 다시보기, 나감
	arena.playing = {id = e.posted, uid = "other", author = "x", clears = 0, map = d, got = true, best = 0}
	arena.start(false)
	await shove(sol.slice(0, 3))
	check(arena.record.now.result == "fail", "한 번 실패")
	arena.again()
	for i in 90: await process_frame
	game.map.doms.append({x = 4, y = 2, dir = 0, p = game.hand.pop_back()})
	game.board.build_dynamic()
	await shove([])
	check(arena.record.now.result == "clear", "두 번째에 성공")
	arena.watch()
	for i in 4000:
		await process_frame
		if game.phase == "result": break
	arena.leave()
	await settle()
	var play := rows("arena_play")
	check(play.size() == 1, "나갈 때 한 건 (%d)" % play.size())
	var p: Dictionary = play[0]
	check(p.from == "online" and p.map_id == e.posted and p.result == "clear" and p.tries == 2 and p.clear_try == 2 and p.used == 4 and p.par == 4 and p.play_sec > 0, "플레이 내용: %s" % p)
	check(tele.firestore_fields(p).t.stringValue.ends_with("+09:00"), "시각 형식")
	# 안 밀고 나감, 내 맵
	arena.playing = {}
	arena.sel = 0
	arena.start(false)
	for i in 20: await process_frame
	game.show_screen("menu")
	p = rows("arena_play")[-1]
	check(p.from == "own" and p.result == "leave" and p.tries == 0, "안 밀고 나감: %s" % p)
	# 푸는 중에 꺼지면 다음에 켤 때
	game.test_session = false
	arena.maps[0].got = true
	arena.start(false)
	check(FileAccess.file_exists(arena.record.PATH), "푸는 중 저장")
	arena.record.now = {}
	arena.record.recover()
	check(rows("arena_play").size() == 3 and rows("arena_play")[-1].from == "code" and not FileAccess.file_exists(arena.record.PATH), "다음에 켤 때 보냄")
	print("아레나 기록 검사: 실패 %d" % bad if bad else "아레나 기록 검사 통과")
	tele.enabled = false
	game.test_session = true
	game.queue_free()
	await process_frame
	quit(1 if bad else 0)
