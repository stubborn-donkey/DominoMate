# 인터넷에서 받는 주간 맵 검사. 진짜 주소 대신 내 컴퓨터의 작은 서버에서 받음 (먼저 켜기: python3 -m http.server 8099 -d 빈폴더)
# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tests/weekly_feed_test.gd -- 서버폴더 [--shots=폴더] [--lang=en]
extends SceneTree
const Weekly = preload("res://weekly.gd")
const Feed = preload("res://weekly_feed.gd")
const Code = preload("res://arena_code.gd")
var game
var week
var bad := 0
var shots := ""
var dir := ""

func _initialize() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/"): return quit(1)
	dir = OS.get_cmdline_user_args()[0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	RenderingServer.render_loop_enabled = false   # --fixed-fps 와 함께: 찍을 때만 그림
	create_timer(5000.0).timeout.connect(func(): quit(2))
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

func file(maps: Array) -> String:
	return JSON.stringify({format = 1, maps = maps})

func at(w: int) -> void:   # w 번째 주의 첫 시각으로
	Weekly.shift = Weekly.EPOCH + w * Weekly.WEEK + 60 - int(Time.get_unix_time_from_system())

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	await wait(200)
	game.show_screen("modes")
	await wait(200)
	week = game.arena.weekly
	var maps := []
	for m in Weekly.Maps.MAPS: maps.append(m.merged({rules = 1}))
	var fresh: Dictionary = maps[3].merged({id = "new9"}, true)
	# 9주차: 앱에 든 맵이 떨어진 주
	at(8)
	week.roll()
	check(Weekly.info(8).id == maps[0].id and not week.sure(), "파일이 없으면 앱에 든 맵을 돌려 쓰고, 순위에는 안 올림")
	week.scored(5, 30, [{x = 0, y = 0, dir = 0, i = 0}])
	game.test_session = false
	game.account.me.terms = game.TERMS
	check(week.best == 48 and not game.weekly_rank.unsent(), "그때의 기록은 기기에만 남음")
	FileAccess.open(dir + "/weekly.json", FileAccess.WRITE).store_string(file(maps + [fresh]))
	var text: String = await week.fetch("http://127.0.0.1:8099/weekly.json")
	check(text != "" and week.take(text) and Weekly.info(8).id == "new9" and week.sure(), "앱을 안 바꿔도 9주차에 새 맵이 나옴")
	check(week.best == 0 and week.record.is_empty(), "다른 맵으로 낸 기록은 새 맵 순위에 안 섞임")
	check(Weekly.board(8).things == Weekly.board(3).things, "받은 맵이 그대로 놓임")
	week.scored(5, 30, [{x = 0, y = 0, dir = 0, i = 0}])
	game.account.me.terms = 0
	check(not game.weekly_rank.unsent(), "규칙에 동의하기 전에는 새 맵 기록도 전송하지 않음")
	game.account.me.terms = game.TERMS
	check(game.weekly_rank.unsent(), "새 맵의 기록은 순위에 올림")
	week.take(text)
	check(week.best == 48, "같은 파일을 다시 받아도 기록이 남음")
	at(9)
	week.roll()
	check(Weekly.info(9).id == maps[1].id and week.sure(), "파일에도 없는 10주차는 모두 같은 맵(2주차)을 돌려 씀")
	at(8)
	week.roll()
	# 저장과 다시 켜기
	week.scored(6, 30, [{x = 0, y = 0, dir = 0, i = 0}])
	game.SafeFile.write(Feed.PATH, text.to_utf8_buffer(), true)
	Weekly.feed = []
	var again := Weekly.new()
	again.setup(game.arena)
	check(Weekly.info(8).id == "new9" and again.best == 58, "껐다 켜면 인터넷 없이도 받아 둔 맵과 기록이 그대로")
	again.free()
	check(await week.fetch("http://127.0.0.1:8099/none.json") == "" and await week.fetch("http://127.0.0.1:1/x") == "" and not week.take("") and Weekly.info(8).id == "new9", "못 받으면 가지고 있던 맵을 그대로 씀")
	for junk in ["<html>", "[]", '{"format":2,"maps":[{}]}', '{"format":1}', '{"format":1,"maps":[]}']:
		check(not week.take(junk) and Weekly.info(8).id == "new9", "이상한 파일은 버림: " + junk)
	# 모르는 규칙의 맵
	var letters := "".join(Weekly.TILE.keys() + Weekly.PIECE.keys())
	for odd in [{rules = Code.RULES + 1}, {rows = ["Pz....", "......", "......", "......"]}, {rows = ["P.....", "...", "......", "......"]}, {elements = "99,0,fire"}, {elements = "1,1,ice"}, {par = "x"}, {rows = 3}, {id = "../a"}, {count = null}]:
		check(Feed.read(fresh.merged(odd, true), letters).has("newer"), "이 앱이 모르는 맵은 막음: %s" % odd)
	check(Feed.read(null, letters).has("newer"), "빈 줄도 막음")
	week.best = 0
	game.test_session = true
	game.open_weekly()
	await wait(60)
	check(game.popup.go_btn.visible, "맵을 알면 플레이 단추가 보임")
	await shot("1_week9")
	week.take(file(maps + [fresh.merged({rules = Code.RULES + 1}, true)]))
	await wait(60)
	check(Weekly.newer(8) and not game.popup.go_btn.visible, "모르는 규칙이면 열려 있던 창이 업데이트 안내로 바뀜")
	week.play()
	await wait(60)
	check(game.screen == "modes", "모르는 맵은 시작되지 않음")
	await shot("2_newer")
	game.popup.show_week(week.this_week() - 1)
	await wait(30)
	check(game.popup.over and game.popup.go_btn.visible and not Weekly.newer(7), "지난주 맵은 그대로 볼 수 있음")
	# 아레나에서 코드로 미리 해 보기
	at(0)
	week.take(file(maps + [fresh]))
	check(week.ahead("위클리 3") < 0, "주인이 아니면 미리 해 보기 안 됨")
	game.dev_on = true
	check(week.ahead("위클리 3") == 2 and week.ahead(" weekly-9 ") == 8 and week.ahead("위클리 0") < 0 and week.ahead("위클리 10") < 0 and week.ahead("DM1-abc") < 0, "코드 알아보기")
	game.close_modal()
	game.stars["tutorial_0"] = 1
	game.show_screen("arena")
	await wait(200)
	game.arena.take_code("위클리 9")
	await wait(300)
	var e: Dictionary = game.arena.playing
	check(e.get("week") == 8 and e.map.things == Weekly.board(8).things and game.hand.size() == 40 and game.screen == "", "코드로 9주차 맵이 열림")
	await shot("3_practice")
	var start: Array = e.map.things.keys().filter(func(k): return e.map.things[k].t == "push")
	var one := [{x = start[0] % e.map.W, y = start[0] / e.map.W, dir = 0, i = 0}]
	week.best = 0
	game.arena.put_back(one)
	await wait(90)
	game.try_push()
	for i in 6000:
		await process_frame
		if game.phase == "result": break
	await wait(200)
	check(game.phase == "result" and week.best == 0 and week.record.is_empty(), "연습은 이번 주 기록에 안 들어감")
	await shot("4_practice_result")
	game.arena.leave()
	await wait(300)
	check(game.screen == "arena" and game.arena.maps.is_empty(), "나가면 아레나로 돌아감")
	game.arena.take_code("위클리 9")
	await wait(300)
	check(game.arena.placed_now(game.map) == one, "다시 들어가면 놓던 배치가 그대로")
	Weekly.feed = []
	Weekly.shift = 0
	print("주간 맵 파일 검사: 문제 %d개" % bad)
	game.queue_free()
	await wait(3)
	# 고정 FPS 검사에서도 오디오 스레드가 재생 자원을 정리할 시간을 준다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(1 if bad else 0)
