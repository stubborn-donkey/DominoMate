# 주간 대결 순위 검사. 진짜 Firebase 대신 내 컴퓨터의 모의 서버만 씀 (켜는 법은 tests/rank_test.gd 맨 위와 같음)
#  XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tests/weekly_rank_test.gd -- 풀이.var [--shots=폴더] [--lang=en]
#  풀이.var 는 1주차 맵의 것 (sample-map-126432.var)
extends SceneTree

const Weekly = preload("res://weekly.gd")
const WeeklyRank = preload("res://weekly_rank.gd")
const Account = preload("res://account.gd")
const Code = preload("res://arena_code.gd")
var game
var bad := 0
var shots := ""
var w := 0

func _initialize() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/"): return quit(1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	create_timer(20000.0).timeout.connect(func(): quit(2))   # --fixed-fps 의 게임 시간
	RenderingServer.render_loop_enabled = false   # --fixed-fps 와 함께: 찍을 때만 그림
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("통과: " if ok else "실패: ", what)

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	if shots == "": return
	RenderingServer.render_loop_enabled = true
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false

func settle() -> void:
	while game.weekly_rank.state == "loading": await process_frame
	await frames(4)

func moved() -> void:
	for i in 400:
		await process_frame
		if game.tr_t0 < 0: break
	await frames(60)

func server(a) -> void:
	a.project = "demo-rank"
	a.key = "test"
	a.patience = 2000.0
	a.hosts = {auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com", token = "http://127.0.0.1:9099/securetoken.googleapis.com", store = "http://127.0.0.1:8085"}

func typed(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d: out[k] = Account.typed(d[k])
	return out

# 두 줄(순위 + 배치)을 한꺼번에 올림. token 이 owner 면 규칙을 건너뜀
func put(a, week: int, uid: String, row: Dictionary, play = null, token = null) -> int:
	var base := "projects/demo-rank/databases/(default)/documents/weekly/%d/" % week
	var writes := [{update = {name = base + "ranks/" + uid, fields = typed(row)}}]
	if play != null: writes.append({update = {name = base + "plays/" + uid, fields = typed(play)}})
	return (await a.ask(a.docs() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({writes = writes}), [] if token == "" else ["Authorization: Bearer " + (a.token if token == null else token)])).code

func person() -> Node:
	var a = Account.new()
	root.add_child(a)
	a.setup(game)
	server(a)
	a.me = Account.EMPTY.duplicate(true)
	a.set_process(false)
	await a.login()
	return a

func layout(p: Array) -> Array:
	return p.map(func(q): return {x = q.x, y = q.y, dir = q.dir, i = Code.kind_index(q.k, q.el)})

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	TranslationServer.set_locale("ko")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	var acc = game.account
	var rank = game.weekly_rank
	var week = game.arena.weekly
	w = Weekly.this_week()
	# 날짜: 월요일 09:00 에 넘어가는지
	var real := int(Time.get_unix_time_from_system())
	for t in [["2026-12-30T00:00:00", 0], ["2027-01-03T23:59:59", 0], ["2027-01-04T00:00:00", 1], ["2027-02-22T00:00:00", 8]]:   # 세계시 00:00 = 한국 09:00
		Weekly.shift = int(Time.get_unix_time_from_datetime_string(t[0])) - real
		var got := Weekly.this_week()
		check(got == t[1], "%s → %d주차" % [t[0], got + 1])
	Weekly.shift = 0
	for m in Weekly.Maps.MAPS.size():
		var d := Weekly.board(m)
		var kinds: Array = d.things.values().map(func(x): return x.t)
		check(kinds.has("ball") and kinds.has("push") and d.tiles.has(Code.TILES.find("sw")) and d.tiles.has(Code.TILES.find("door")), "%d주차 맵에 구슬·시작 칸·버튼·문" % (m + 1))
	var data: Dictionary = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ).get_var()
	var best: Array = layout(data.best)
	check(WeeklyRank.unpack(WeeklyRank.pack(best)) == best and WeeklyRank.unpack("1,2,9,0").is_empty() and WeeklyRank.unpack("x").is_empty(), "배치를 글자로 바꾸고 되돌리기")
	# 시험 맵 때의 저장
	week.restore({id = "weekly_test_126432", score = 9999, layout = best})
	check(week.best == 384 and week.record.kills == 34 and week.layout == best, "시험 때 저장은 마지막 배치로 다시 계산")
	var first := {week = 0, best = 3050, record = {kills = 33, count = best.size(), sol = best}, layout = best, sent = {week = 0, uid = "x", score = 3050}, quiet = 0}
	week.restore(first)
	check(week.best == 330 - Weekly.total(best) and week.sent.is_empty() and week.quiet == 0, "첫날 저장(100점 단위)은 새 단위로 다시 셈")
	week.restore(first.merged({quiet = 3050}, true))
	check(week.quiet == week.best and week.best > 0, "로그아웃한 점수도 새 단위로")
	week.restore({week = 0, best = 100, record = {kills = 14, count = 1, sol = best}, unit = 1})
	check(week.best == 100, "새 단위 저장은 그대로")
	week.quiet = 0
	week.restore({week = -5, best = 10, record = {}, layout = best, sent = {}, quiet = 3})
	check(week.best == 0 and week.layout.is_empty() and week.week == w, "주가 바뀌면 새로 시작")
	game.show_screen("modes")
	await moved()
	await shot("1_modes")
	game.stars[preload("res://rules.gd").LEVELS.size() - 1] = 1   # 스테이지 모드를 끝까지 깨야 열림
	game.open_daily()
	await settle()
	check(rank.state == "error" and game.popup.again.visible and game.popup.go_btn.visible, "서버가 없어도 플레이는 됨")
	await shot("2_error")
	server(acc)
	var ping = await acc.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank:ruleCoverage", HTTPClient.METHOD_GET, "")
	if ping.code != 200:
		print("모의 서버 없음: 나머지 검사는 건너뜀")
		return done()
	await acc.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank/databases/(default)/documents", HTTPClient.METHOD_DELETE, "")
	rank.refresh()
	await settle()
	check(rank.state == "ok" and rank.table().rows.is_empty(), "빈 순위표")
	await shot("3_empty")
	# 규칙
	var a = await person()
	var b = await person()
	var row := {name = 5, score = 280, kills = 33, count = 18}
	var play := {score = 280, sol = WeeklyRank.pack(best)}
	var uid: String = a.me.uid
	check(await put(a, w, uid, row, play) == 200, "정상 기록")
	check(await put(a, w, uid, row.merged({score = 281}, true), play.merged({score = 281}, true)) == 200, "더 높은 총점")
	for bad_try in [["낮은 총점", w, uid, row, play], ["배치 없이 점수만", w, uid, row.merged({score = 290}, true), null],
			["배치와 다른 점수", w, uid, row.merged({score = 290}, true), play], ["남의 줄", w, b.me.uid, row, play],
			["다음 주에 미리", w + 1, uid, row, play], ["식에 안 맞는 총점", w, uid, row.merged({score = 400}, true), play.merged({score = 400}, true)],
			["너무 많은 말", w, uid, row.merged({score = 640, kills = 61}, true), play.merged({score = 640}, true)], ["없는 칸", w, uid, row.merged({score = 285, x = 1}, true), play.merged({score = 285}, true)],
			["이상한 닉네임", w, uid, row.merged({score = 285, name = "<b>"}, true), play.merged({score = 285}, true)]]:
		check(await put(a, bad_try[1], bad_try[2], bad_try[3], bad_try[4]) == 403, "막음: " + bad_try[0])
	if w > 0: check(await put(a, w - 1, uid, row, play) == 403, "막음: 끝난 주")
	var stranger := await put(b, w, b.me.uid, row, play, "")
	check(stranger in [401, 403], "막음: 로그인 없이 (%d)" % stranger)
	check((await b.authed("%s/weekly/%d/plays/%s" % [b.docs(), w, uid], HTTPClient.METHOD_GET)).code == 403, "진행 중에는 남의 배치가 안 보임")
	check((await a.authed("%s/weekly/%d/plays/%s" % [a.docs(), w, uid], HTTPClient.METHOD_GET)).code == 200, "내 배치는 보임")
	var all = await b.ask("%s/weekly/%d:runQuery" % [b.docs(), w], HTTPClient.METHOD_POST, '{"structuredQuery":{"from":[{"collectionId":"ranks"}]}}')
	check(all.code == 403 or all.data[0].has("error"), "통째로 내려받기 막기")
	# 다른 사람 스물다섯. 총점이 같은 사람도 있음
	var names := ["도미노장인", "밤샘나이트", "룩앤롤", "퀸갬빗", "한수위", "비숍의꿈", "구슬굴러", "느긋한폰", "체크맨", "불꽃갈래"]
	for i in 25:
		var minus: int = [37, 38, 41, 41, 48, 39, 42, 34, 39, 46][i] if i < 10 else 30
		var kills: int = 34 if i < 5 else (33 if i < 7 else (32 if i < 10 else 31 - (i - 10) / 2))
		var sc := kills * 10 + (80 if kills == 34 else 0) - minus
		await put(b, w, "p%02d" % i, {name = names[i] if i < 10 else i * 997, score = sc, kills = kills, count = clampi(minus * 5 / 13, 1, 40)}, {score = sc, sol = WeeklyRank.pack(best)}, "owner")
	# 내 기록: 못 깬 판도 올라감 (검사 실행은 전송이 막혀 있어 잠깐 풂. 저장은 임시 폴더)
	game.test_session = false
	acc.me.ready = true
	acc.me.terms = game.TERMS
	acc.me.name = "당나귀"
	var part := []
	for i in best.size():
		var q := best.duplicate()
		q.remove_at(i)
		var left := Code.left_after(Weekly.board(w), q)
		if left > 4 and (part.is_empty() or left < 34 - part[0]): part = [34 - left, q]
	# 첫날 100점 단위로 올라가 있던 내 줄과 남의 줄
	week.best = 0
	week.sent = {}
	week.quiet = 0
	week.scored(part[0], 34, part[1])
	await acc.login()
	var first_score: int = part[0] * 100 - Weekly.total(part[1]) * 5
	await put(b, w, acc.me.uid, {name = 5, score = first_score, kills = part[0], count = part[1].size()}, {score = first_score, sol = WeeklyRank.pack(part[1])}, "owner")
	await put(b, w, "p24", {name = 24 * 997, score = 24 * 100 - 150, kills = 24, count = 11}, {score = 2250, sol = WeeklyRank.pack(best)}, "owner")
	rank.renew()
	rank.show_week(w)
	await settle()
	var t: Dictionary = rank.table()
	var above: int = range(25).filter(func(_i): return true).size()
	var now_row: Dictionary = acc.values((await acc.mine("weekly/%d/ranks" % w, HTTPClient.METHOD_GET)).data.fields)
	check(now_row.score == week.best and week.best < 400 and first_score > 2000, "첫날 단위의 내 줄이 새 단위로 바뀜 (%d → %d)" % [first_score, now_row.score])
	check(t.rows.all(func(r): return r.score <= 420) and range(1, t.rows.size()).all(func(i): return t.rows[i].score <= t.rows[i - 1].score), "첫날 단위의 남의 줄도 새 단위로 보이고 차례가 맞음")
	check(rank.state == "ok" and week.sent.score == week.best and t.me.score == week.best and t.players == 27, "못 깬 기록도 올라감 (%d점, %d위, %d명)" % [week.best, t.me.place, t.players])
	check(t.rows.size() == 10 and t.rows[2].place == 3 and t.rows[3].place == 3 and t.rows[4].place == 5, "같은 총점은 공동 순위")
	await shot("4_mine_below")
	# 실제로 풀어서 1위: 화면에서 플레이 → 밀기 → 결과 → 순위 창
	game.popup.go_btn.pressed.emit()
	await moved()
	check(game.mode == "arena" and game.map.W == 20, "순위 창에서 플레이")
	game.reset_stage()
	game.arena.put_back(best)
	game.try_push()
	for i in 6000:
		await process_frame
		if game.phase == "result": break
	await frames(60)
	await settle()
	check(week.best == 384 and week.sent.score == 384, "깨자마자 순위에 올라감")
	game.arena.leave()
	await moved()
	await settle()
	check(game.screen == "modes" and game.popup != null and rank.table().me.place == 1, "나가면 순위 창, 1위")
	await shot("5_first_place")
	# 다른 기기: 같은 계정에 더 좋은 기록이 있으면 그대로 둠
	week.sent = {}
	week.best = 100
	rank.renew()
	rank.show_week(w)
	await settle()
	check(rank.state == "ok" and rank.table().me.score == 384 and week.sent.score == 384, "다른 기기의 더 좋은 기록을 지킴")
	# 닉네임만 바꿈
	week.best = 384
	acc.rename("새이름")
	rank.renew()
	rank.show_week(w)
	await settle()
	check(rank.table().me.name == "새이름", "닉네임이 순위에도 바뀜")
	# 일주일 뒤: 지난주 순위와 1위 배치. 모의 서버의 시계는 못 옮기니 배치 줄은 막히는 것까지 확인
	Weekly.shift = Weekly.WEEK
	week.roll()
	check(week.best == 0 and Weekly.this_week() == w + 1, "다음 주로 넘어감")
	game.open_weekly()
	await settle()
	await halled()
	check(game.popup.get_script() == preload("res://win_panel.gd") and game.popup.win.week == w and game.popup.win.score == 384 and rank.told == w, "우승을 한 번 알려 줌")
	await shot("7_win")
	game.open_weekly()
	await settle()
	check(game.popup.get_script() == preload("res://weekly_panel.gd"), "우승 알림은 한 번만")
	game.popup.flip.pressed.emit()
	await halled()
	check(game.popup.list.size() == w + 1 and game.popup.list[0].name == "새이름" and game.popup.list[0].players == 27 and rank.history() == {wins = 1, best = 1, weeks = 1}, "명예의 전당에 내 우승")
	await shot("8_hall")
	await more_weeks(b, best)
	game.open_weekly(w)
	await settle()
	check(game.popup.over and game.popup.info.me.score == 384 and game.popup.go_btn.text == "1위 배치 보기", "지난주 순위와 내 순위")
	await shot("6_last_week")
	Weekly.shift = 0
	# 이미 끝난 주의 배치는 누구나 받음 (규칙으로는 -1주차를 못 쓰니, 규칙을 건너뛰어 놓고 시계 대신 owner 로 읽음)
	var seen = await acc.ask("%s/weekly/%d/plays/%s" % [acc.docs(), w, "p00"], HTTPClient.METHOD_GET, "", ["Authorization: Bearer owner"])
	check(WeeklyRank.unpack(Account.values(seen.data.fields).sol) == best, "저장된 배치를 그대로 되돌림")
	week.open(week.entry(w, true), best)
	await moved()
	check(game.map.doms.size() == best.size() and not week.active(), "지난주 맵에 1위 배치가 놓임")
	var was: Array = week.layout.duplicate()
	await frames(90)
	check(week.layout == was, "지난주 맵은 내 배치로 저장되지 않음")
	# 로그아웃·삭제
	week.roll()
	week.scored(34, 34, best)
	week.sent = {}
	rank.renew()
	rank.show_week(w)
	await settle()
	var mine_uid: String = acc.me.uid
	check(await rank.take_down(true) and rank.hall.is_empty(), "계정 삭제 때 줄 내리기")
	check((await acc.ask("%s/weekly/%d/ranks/%s" % [acc.docs(), w, mine_uid], HTTPClient.METHOD_GET)).code == 404, "순위에서 사라짐")
	week.sign_out()
	check(not rank.unsent(), "로그아웃 뒤 같은 점수는 다시 올라가지 않음")
	done()

func halled() -> void:
	while game.weekly_rank.hall_state == "loading": await process_frame
	await frames(4)

# 여러 주가 쌓인 명예의 전당: 공동 1위, 졌지만 참가한 주, 아무도 안 한 주, 쪽 넘기기, 다시 받지 않기
func more_weeks(b, best: Array) -> void:
	var rank = game.weekly_rank
	var acc = game.account
	var me: String = acc.me.uid
	var tables := [
		[["p00", 390], ["p01", 380], [me, 300]],
		[["p00", 380], [me, 380], ["p02", 10]],
		[],
		[["p03", 200]],
		[["p00", 210], ["p01", 100]],
		[["p04", 150], [me, 100]]]
	for i in tables.size():
		for r in tables[i]:
			await put(b, w + 1 + i, r[0], {name = {p00 = "체크마스터", p01 = "밤샘폰", p03 = "도미노박사", p04 = "Rookie7"}.get(r[0], 7), score = r[1], kills = 30, count = 20}, {score = r[1], sol = WeeklyRank.pack(best)}, "owner")
	Weekly.shift = 7 * Weekly.WEEK
	rank.renew()
	game.open_weekly()
	await settle()
	await halled()
	check(game.popup.win.week == w + 2 and game.popup.win.both == 2, "밀린 우승은 가장 최근 것만, 공동 1위")
	game.open_hall()
	await halled()
	var hall = game.popup
	check(hall.list.map(func(c): return c.week - w) == [6, 5, 4, 2, 1, 0], "아무도 안 한 주는 빠지고 최근 주부터")
	check(hall.list[3].uid == me and hall.list[3].both == 2 and hall.list[1].wins == 3, "공동 1위도 우승으로 셈")
	check(rank.history() == {wins = 2, best = 1, weeks = 4}, "내 이력 %s" % rank.history())
	await shot("9_hall_many")
	hall.turn(1)
	check(hall.page == 1 and hall.newer.visible and not hall.older.visible, "쪽 넘기기")
	check(rank.missing().is_empty(), "받은 주는 다시 받지 않음")
	game.open_weekly()
	await settle()
	await shot("10_crowns")
	game.account.me.uid = ""
	check(rank.history().weeks == 0 and rank.missing().size() == 7, "계정이 바뀌면 내 이력을 새로 받음")
	game.account.me.uid = me
	Weekly.shift += Weekly.WEEK * 2
	check(rank.missing().size() == 9, "일주일이 지나면 다시 확인")
	Weekly.shift = Weekly.WEEK

func done() -> void:
	print("주간 순위 검사: 문제 %d개" % bad)
	game.queue_free()
	await process_frame
	# 종료할 때 오디오 스레드의 자원 해제를 기다린다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(1 if bad else 0)
