# 도전 랭킹 검사. 진짜 Firebase 대신 내 컴퓨터의 모의 서버(Firebase Emulator)만 씀
#  1) firebase/ 의 규칙으로 모의 서버 켜기: firebase emulators:start --only auth,firestore --project demo-rank (auth 9099, firestore 8085)
#     자바 21이면 firebase-tools 14 를 씀 (15부터는 자바 25 필요)
#  2) XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/rank_test.gd -- [--shots=/tmp/폴더] [--lang=en]
#  모의 서버가 없으면 닉네임과 실패 화면만 검사함
extends SceneTree

const Rank = preload("res://rank.gd")
var game
var bad := 0
var shots := ""

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data) or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	create_timer(80.0).timeout.connect(func(): quit(2))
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

func settle(r) -> void:
	while r.state == "loading": await process_frame

# 다른 사람 하나. 자기 계정으로 점수를 올림
func person(score: int, stage: int, at_name := -1) -> Node:
	var r = Rank.new()
	root.add_child(r)
	r.setup(game)
	server(r)
	if at_name >= 0: r.me.name = at_name
	check(await r.send({name = r.me.name, stage = stage, score = score}), "%d점 올리기" % score)
	return r

func server(r) -> void:
	r.project = "demo-rank"
	r.key = "test"
	r.hosts = {auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com", token = "http://127.0.0.1:9099/securetoken.googleapis.com", store = "http://127.0.0.1:8085"}

# 규칙이 막아야 하는 요청
func refused(r, uid: String, fields: Dictionary, what: String, auth := true) -> void:
	var out := {}
	for k in fields: out[k] = {integerValue = str(fields[k])} if fields[k] is int else {stringValue = fields[k]}
	var a = await r.ask("%s/ranks/%s" % [r.docs(), uid], HTTPClient.METHOD_PATCH, JSON.stringify({fields = out}), ["Authorization: Bearer " + r.token] if auth else [])
	check(a.code == 403, "막아야 함: %s (%d)" % [what, a.code])

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	TranslationServer.set_locale("ko")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	var rank = game.rank
	check(rank.project == "", "검사 실행에서는 진짜 서버 주소가 비어 있어야 함")
	var names := {}
	for n in Rank.FIRST.size() * Rank.LAST.size() * 100: names[rank.name_text(n)] = true
	check(names.size() == 14400, "닉네임이 서로 달라야 함 (%d)" % names.size())
	check(rank.name_text(99999) != "", "모르는 닉네임 번호도 읽혀야 함")
	game.show_screen("modes")
	await create_timer(1.0).timeout
	await shot("1_modes")
	game.open_rank()
	await settle(rank)
	check(rank.state == "error" and game.popup.again.visible, "서버가 없으면 실패 표시")
	await shot("2_error")
	game.back_pressed()
	check(not game.modal.visible, "뒤로 가기로 닫힘")
	server(rank)
	var ping = await rank.ask("http://127.0.0.1:8085/", HTTPClient.METHOD_GET, "")
	if ping.code != 200:
		print("모의 서버 없음: 닉네임·실패 화면만 검사")
		return done()
	ping = await rank.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank/databases/(default)/documents", HTTPClient.METHOD_DELETE, "")
	game.open_rank()
	await settle(rank)
	check(rank.state == "ok" and rank.rows.is_empty(), "빈 순위표")
	await shot("3_empty")
	game.close_modal()
	# 다른 사람 열둘
	var others := []
	for i in 12: others.append(await person([18240, 15310, 12980, 12980, 9470, 8120, 6650, 5230, 4080, 3560, 2900, 2410][i], [41, 36, 31, 32, 25, 22, 19, 16, 14, 12, 10, 9][i], 1127 * (i + 1)))
	# 규칙: 남의 줄, 낮은 점수, 이상한 값, 로그인 없음
	var o = others[0]
	var good := {name = 5, stage = 3, score = 99999}
	await refused(o, others[1].me.uid, good, "남의 줄 고치기")
	await refused(o, o.me.uid, {name = 5, stage = 3, score = 10}, "점수 내리기")
	await refused(o, o.me.uid, {name = "나쁜 말", stage = 3, score = 99999}, "글자 닉네임")
	await refused(o, o.me.uid, {name = 5, stage = 3, score = 99999, x = 1}, "없는 칸 더하기")
	await refused(o, o.me.uid, {name = 5, stage = 3, score = 99999999}, "말이 안 되는 점수")
	await refused(o, o.me.uid, good, "로그인 없이 올리기", false)
	var all = await o.ask(o.docs() + ":runQuery", HTTPClient.METHOD_POST, '{"structuredQuery":{"from":[{"collectionId":"ranks"}]}}')
	check(all.code == 403 or all.data[0].has("error"), "통째로 내려받기 막기 (%d)" % all.code)
	# 내 도전이 끝나면 저절로 올라감 (검사 실행은 저장·전송이 막혀 있어 잠깐 풂. 저장은 임시 폴더)
	game.test_session = false
	game.title.visible = false
	game.mode = "challenge"
	game.stage = 8
	game.run.merge({kills = 30, chain = 7, clean = 5}, true)
	rank.loaded_at = -Rank.FRESH_MSEC
	game.run_over(false)
	await settle(rank)
	check(rank.state == "ok" and rank.place == 13 and rank.me.sent.stage == 8, "내 순위 13위 (%d)" % rank.place)
	await create_timer(3.2).timeout
	await shot("4_result")
	game.open_rank()
	await shot("5_mine_below")
	check(game.popup.get_global_rect().size.y <= 270, "창이 화면 안에 들어옴")
	var uid: String = rank.me.uid
	var was: String = rank.name_text(rank.me.name)
	seed(7)
	game.popup.reroll.pressed.emit()
	await settle(rank)
	check(rank.name_text(rank.me.sent.name) != was and rank.me.uid == uid, "닉네임만 바뀌고 같은 사람")
	game.back_pressed()
	check(not game.modal.visible and game.final_box != null, "뒤로 가면 결과 창으로")
	# 다시 켜도 같은 사람: 저장한 열쇠로 로그인
	var twin = Rank.new()
	root.add_child(twin)
	twin.setup(game)
	server(twin)
	check(twin.me.uid == uid and twin.token == "" and not twin.unsent(), "저장한 내 정보 읽기")
	game.best.score = 9470
	game.best.score_stage = 24
	await twin.refresh()
	check(twin.state == "ok" and twin.me.uid == uid and twin.place == 5, "같은 점수는 같은 순위 (%d)" % twin.place)
	rank.me = twin.me.duplicate(true)
	rank.loaded_at = -Rank.FRESH_MSEC
	game.open_rank()
	await settle(rank)
	await shot("6_mine_top")
	game.close_modal()
	# 개발자 모드 점수는 안 올라감
	game.test_session = true
	game.best.score = 5000000
	check(not rank.unsent(), "개발자 모드 점수 제외")
	done()

func done() -> void:
	print("랭킹 검사: 실패 %d" % bad if bad else "랭킹 검사 통과")
	game.queue_free()
	await process_frame
	quit(1 if bad else 0)
