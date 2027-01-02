# 도전 랭킹·계정·기록 보관 검사. 진짜 Firebase 대신 내 컴퓨터의 모의 서버(Firebase Emulator)만 씀
#  1) firebase/ 의 규칙으로 모의 서버 켜기: firebase emulators:start --only auth,firestore --project demo-rank (auth 9099, firestore 8085)
#     자바 21이면 firebase-tools 14 를 씀 (15부터는 자바 25 필요)
#  2) XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/rank_test.gd -- [--shots=/tmp/폴더] [--lang=en]
#  모의 서버가 없으면 닉네임과 실패 화면만 검사함
extends SceneTree

const Rank = preload("res://rank.gd")
const Account = preload("res://account.gd")
const Cloud = preload("res://cloud_save.gd")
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
	create_timer(110.0).timeout.connect(func(): quit(2))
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
func person(score: int, stage: int, at_name: int) -> Node:
	var a = Account.new()
	root.add_child(a)
	a.setup(game)
	server(a)
	a.me = Account.EMPTY.duplicate(true)
	a.set_process(false)
	var r: Dictionary = await a.mine("ranks", HTTPClient.METHOD_PATCH, {name = {integerValue = str(at_name)}, stage = {integerValue = str(stage)}, score = {integerValue = str(score)}})
	check(r.code == 200, "%d점 올리기" % score)
	return a

func server(a) -> void:
	a.project = "demo-rank"
	a.key = "test"
	a.hosts = {auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com", token = "http://127.0.0.1:9099/securetoken.googleapis.com", store = "http://127.0.0.1:8085"}

# 모의 서버의 구글 로그인 (진짜 구글 창 대신)
func google(a, who: String) -> void:
	var r: Dictionary = await a.ask("%s/v1/accounts:signInWithIdp?key=test" % a.hosts.auth, HTTPClient.METHOD_POST, JSON.stringify({
		postBody = "id_token=" + JSON.stringify({sub = who, email = who + "@example.com", email_verified = true}).uri_encode() + "&providerId=google.com",
		requestUri = "http://localhost", returnSecureToken = true}))
	check(r.code == 200, "모의 구글 로그인")
	await a.adopt(r.data.localId, r.data.refreshToken, r.data.idToken)

# 그 사람이 서버에 남길 수 있는 줄을 모두 만들어 둠 (모의 서버의 주인 권한으로 규칙을 건너뜀)
const OWNER := ["Authorization: Bearer owner"]
func plant(uid: String) -> void:
	for path in ["ranks/", "weekly/0/ranks/", "weekly/0/plays/"]:
		await game.account.ask("%s/%s%s" % [game.account.docs(), path, uid], HTTPClient.METHOD_PATCH, '{"fields":{"name":{"integerValue":"5"},"stage":{"integerValue":"3"},"score":{"integerValue":"50"}}}', OWNER)
	await game.account.ask("%s/maps/%s" % [game.account.docs(), uid.sha256_text().left(20)], HTTPClient.METHOD_PATCH, JSON.stringify({fields = {uid = {stringValue = uid}, code = {stringValue = "DM1-x"}}}), OWNER)

# 그 가운데 아직 남아 있는 것
func left(uid: String) -> Array:
	var out := []
	for path in ["ranks/" + uid, "saves/" + uid, "weekly/0/ranks/" + uid, "weekly/0/plays/" + uid]:
		if (await game.account.ask("%s/%s" % [game.account.docs(), path], HTTPClient.METHOD_GET, "", OWNER)).code != 404: out.append(path)
	var maps = await game.arena.online.find({from = [{collectionId = "maps"}], limit = 50, where = {fieldFilter = {field = {fieldPath = "uid"}, op = "EQUAL", value = {stringValue = uid}}}})
	if maps == null or not maps.is_empty(): out.append("maps")
	return out

func press(text: String) -> void:
	for b in game.popup.buttons:
		if b.text == text and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
	check(false, "단추 없음: " + text)

func tap_row(i: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(120, game.popup.TOP_Y + (i + .5) * game.popup.ROW)
	game.popup._gui_input(e)

func busy(a) -> void:
	while a.state == "busy": await process_frame

func merge_check() -> void:
	var a := ConfigFile.new()
	var b := ConfigFile.new()
	a.parse('[stars2]\ntutorial_1=1\ntutorial_2=4\n[best]\nscore=900\nscore_stage=5\nstage=9\n[skins]\nwallet=3\nearned=3\nfinal={}\n[settings]\nlang="ko"\n[skin_eq]\nfire=0\n[stage_stats]\ntutorial_1={"pushes":1}\n')
	b.parse('[stars2]\ntutorial_1=6\ntutorial_3=1\n[best]\nscore=1200\nscore_stage=7\nstage=7\n[skins]\nwallet=1\nearned=30\nfinal={"fire":true}\n[settings]\nlang="en"\n[skin_eq]\nfire=2\n[stage_stats]\ntutorial_1={"pushes":8}\n')
	for pair in [[a, b], [b, a]]:
		var m: ConfigFile = Cloud.merge(pair[0], pair[1])
		check(m.get_value("stars2", "tutorial_1") == 7 and m.get_value("stars2", "tutorial_2") == 4 and m.get_value("stars2", "tutorial_3") == 1, "별 합치기")
		check(m.get_value("best", "score") == 1200 and m.get_value("best", "score_stage") == 7 and m.get_value("best", "stage") == 9, "최고 기록 합치기")
		check(m.get_value("skins", "wallet") == 1 and m.get_value("skins", "earned") == 30 and m.get_value("skins", "final").has("fire"), "꾸밈과 도전 별 합치기")
		check(m.get_value("settings", "lang") == pair[0].get_value("settings", "lang"), "설정은 이 기기 것")
		check(m.get_value("skin_eq", "fire") == 2 and m.get_value("stage_stats", "tutorial_1").pushes == 8, "꾸밈 장착과 판 기록")
	var maps := [{map = {name = "가", W = 3}, got = false, best = 0}]
	var more := [{map = {name = "가", W = 3}, got = false, best = 2}, {map = {name = "나", W = 4}, got = true, best = 1}]
	check(Cloud.unpack_maps(Cloud.pack_maps(more)) == more and Cloud.unpack_maps("abcd").is_empty(), "맵 담고 풀기")
	var both := Cloud.merge_maps(maps, more)
	check(both.size() == 2 and both[0].best == 2, "맵 합치기")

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
	var acc = game.account
	merge_check()
	check(acc.project == "", "검사 실행에서는 진짜 서버 주소가 비어 있어야 함")
	var names := {}
	for n in Account.FIRST.size() * Account.LAST.size() * 100: names[acc.name_text(n)] = true
	check(names.size() == 14400, "닉네임이 서로 달라야 함 (%d)" % names.size())
	check(acc.name_text(99999) != "", "모르는 닉네임 번호도 읽혀야 함")
	game.show_screen("modes")
	await create_timer(1.6).timeout
	await shot("1_modes")
	game.open_rank()
	await settle(rank)
	check(rank.state == "error" and game.popup.again.visible, "서버가 없으면 실패 표시")
	await shot("2_error")
	game.back_pressed()
	check(not game.modal.visible, "뒤로 가기로 닫힘")
	server(acc)
	var ping = await acc.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank:ruleCoverage", HTTPClient.METHOD_GET, "")
	if ping.code != 200:
		print("모의 서버 없음: 닉네임·실패 화면만 검사")
		return done()
	ping = await acc.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank/databases/(default)/documents", HTTPClient.METHOD_DELETE, "")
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
	await refused(o, o.me.uid, {name = "<b>나쁨", stage = 3, score = 99999}, "이상한 글자 닉네임")
	await refused(o, o.me.uid, {name = "아홉글자가넘는이름", stage = 3, score = 99999}, "너무 긴 닉네임")
	await refused(o, o.me.uid, {name = 5, stage = 3, score = 99999, x = 1}, "없는 칸 더하기")
	await refused(o, o.me.uid, {name = 5, stage = 3, score = 99999999}, "말이 안 되는 점수")
	await refused(o, o.me.uid, good, "로그인 없이 올리기", false)
	var all = await o.ask(o.docs() + ":runQuery", HTTPClient.METHOD_POST, '{"structuredQuery":{"from":[{"collectionId":"ranks"}]}}')
	check(all.code == 403 or all.data[0].has("error"), "통째로 내려받기 막기 (%d)" % all.code)
	# 내 도전이 끝나면 저절로 올라감 (검사 실행은 저장·전송이 막혀 있어 잠깐 풂. 저장은 임시 폴더)
	game.test_session = false
	acc.me.ready = true
	game.title.visible = false
	game.mode = "challenge"
	game.stage = 8
	game.run.merge({kills = 30, chain = 7, clean = 5}, true)
	rank.loaded_at = -Rank.FRESH_MSEC
	acc.google_ok = true   # 웹처럼: 결과창에 "구글로 기록 지키기"가 나와야 함
	check(not rank.unsent(), "이용 규칙에 동의하기 전에는 올리지 않음")
	acc.me.terms = game.TERMS
	game.run_over(false)
	await settle(rank)
	check(rank.state == "ok" and rank.place == 13 and acc.me.sent.stage == 8, "내 순위 13위 (%d)" % rank.place)
	await create_timer(3.2).timeout
	await shot("4_result")
	game.open_rank()
	await shot("5_mine_below")
	# 순위 줄을 눌러 신고·차단
	tap_row(1)
	check(game.popup.heading == acc.name_text(rank.rows[1].name) and game.popup.buttons.size() == 3, "누른 줄의 사람")
	await shot("5b_about")
	press("신고")
	while game.popup.heading == "닉네임 신고" and game.popup.buttons.is_empty(): await process_frame
	check(game.popup.lines[0] == game.tr("신고 완료"), "닉네임 신고")
	var told: Dictionary = await acc.ask("%s/reports/user-%s_%s" % [acc.docs(), others[1].me.uid, acc.me.uid], HTTPClient.METHOD_GET, "", OWNER)
	check(told.code == 200, "신고가 서버에 남음 (%d)" % told.code)
	check(await game.arena.online.report_user(others[1].me.uid), "두 번 신고해도 괜찮음")
	press("확인")
	tap_row(1)
	press("차단")
	check(game.popup.get("rank") == rank and acc.shown_name(rank.rows[1]) == game.tr("차단한 사용자"), "차단하면 닉네임이 가려짐")
	await shot("5c_blocked")
	game.close_modal()
	game.open_account("account")
	await shot("5d_unblock")
	press("차단 해제")
	await shot("5e_unblock")
	press("차단 해제")
	check(acc.me.blocked.is_empty() and game.popup.page == "account", "차단 해제")
	game.close_modal()
	game.open_rank()
	check(game.popup.get_global_rect().size.y <= 270, "창이 화면 안에 들어옴")
	var uid: String = acc.me.uid
	var was: String = acc.name_text(acc.me.name)
	seed(7)
	game.close_modal()
	game.open_account("name", game.open_rank)   # 설정 → 계정 → 바꾸기와 같은 창
	check(game.popup.page == "name", "닉네임 바꾸기 창")
	press("다시 뽑기")
	press("확인")
	await settle(rank)
	check(acc.name_text(acc.me.sent.name) != was and acc.me.uid == uid, "닉네임만 바뀌고 같은 사람")
	game.back_pressed()
	check(not game.modal.visible and game.final_box != null, "뒤로 가면 결과 창으로")
	# 다시 켜도 같은 사람: 저장한 열쇠로 로그인
	var twin = Account.new()
	root.add_child(twin)
	twin.setup(game)
	server(twin)
	twin.set_process(false)
	check(twin.me.uid == uid and twin.token == "" and await twin.login() and twin.me.uid == uid, "저장한 내 정보로 다시 로그인")
	game.best.score = 9470
	game.best.score_stage = 24
	rank.loaded_at = -Rank.FRESH_MSEC
	game.open_rank()
	await settle(rank)
	check(rank.state == "ok" and rank.place == 5, "같은 점수는 같은 순위 (%d)" % rank.place)
	await shot("6_mine_top")
	game.close_modal()
	game.final_box.queue_free()
	game.final_box = null
	# 구글로 로그인: 번호표가 바뀌고 익명 줄은 지워지고 기록이 올라감
	game.show_screen("menu")
	game.stars[0] = 7
	game.arena.maps = [{map = {name = "내 맵", W = 6}, got = false, best = 0}]
	game.skin_eq.fire = 1
	game.skin_seen.fire = 1
	game.skin_kills.fire = 40
	game.challenge_stars = 77
	game.write_save()
	for wrong in ["", "가", "아홉글자가넘는이름", "<b>", "ㅋㅋㅋ", "ㅅㅂ", "시1발", "시 발", "씨8", "18놈", "시이발", "시발발", "Sh1t", "fuuuck", "f u c k", "야동킹", "s3x", "Admin 1", "운영자"]:
		check(acc.write_name(wrong) != "", "못 쓰는 닉네임: " + wrong)
	for fine in ["당나귀", "번개새", "다시 발견", "grape", "Peacock", "하나치킨", "도미노왕", "밤하늘 7", "Knight", "보지마요", "Mate 24", "강아지", "시바견", "민지", "Classic"]:
		check(acc.name_ok(fine) == "", "써도 되는 닉네임: " + fine)
	check(acc.name_text("시발") != "시발", "남의 나쁜 닉네임은 가려서 보임")
	check(acc.write_name(" 당나귀  왕 ") == "" and acc.me.name == "당나귀 왕" and acc.call_name() == "당나귀 왕", "직접 쓴 닉네임")
	var before: String = acc.me.name
	await plant(uid)
	await google(acc, "donkey")
	check(await left(uid) == [], "익명으로 남긴 위클리 줄과 맵이 남지 않음")
	await settle(rank)
	var gid: String = acc.me.uid
	check(acc.state == "idle" and acc.me.google and gid != uid and acc.me.cloud > 0 and not acc.found, "처음 구글 로그인")
	check(rank.place == 5 and acc.me.name == before, "순위와 닉네임이 이어짐 (%d)" % rank.place)
	var ghosts := 0
	rank.loaded_at = -Rank.FRESH_MSEC
	await rank.refresh()
	for row in rank.rows:
		if row.score == 9470: ghosts += 1
	check(ghosts == 2, "익명으로 올린 줄이 남지 않음 (%d)" % ghosts)
	# 보관한 기록은 남이 못 보고, 익명은 못 씀
	var peek: Dictionary = await o.ask("%s/saves/%s" % [o.docs(), gid], HTTPClient.METHOD_GET, "", ["Authorization: Bearer " + o.token])
	check(peek.code == 403, "남의 보관 기록 읽기 막기 (%d)" % peek.code)
	var sneak: Dictionary = await o.mine("saves", HTTPClient.METHOD_PATCH, {save = {stringValue = ""}, arena = {stringValue = ""}, name = {integerValue = "1"}, t = {integerValue = "1"}})
	check(sneak.code == 403, "익명은 기록 보관 불가 (%d)" % sneak.code)
	# 앱을 지웠다 다시 깐 것처럼: 이 기기의 파일과 진행을 모두 지우고 같은 계정으로
	wipe()
	check(not acc.me.ready and game.best.score == 0, "새로 깐 상태")
	game.show_screen("menu")
	await create_timer(.2).timeout
	check(not game.modal.visible and game.login_buttons[0].is_visible_in_tree(), "창 없이 로그인 단추부터")
	check(not game.home_buttons[2].visible, "고르기 전에는 게임 시작 단추가 없음")
	game.login_buttons[1].pressed.emit()
	check(game.modal.visible and game.popup.page == "name" and game.popup.close.visible, "로그인 없이 시작은 닉네임으로")
	await shot("7a_guest")
	game.back_pressed()
	check(not game.modal.visible and not acc.me.ready, "뒤로 가면 로그인 단추로")
	acc.state = "google"
	await process_frame
	await process_frame
	await shot("7c_wait")
	check(game.login_cancel.visible and not game.login_buttons[0].visible, "로그인 창을 기다리는 동안은 취소만")
	acc.state = "idle"
	await create_timer(.1).timeout
	await shot("7_start")
	await google(acc, "donkey")
	check(acc.found and acc.me.uid == gid and acc.me.name == before, "같은 번호표와 닉네임을 되찾음")
	check(game.stars[0] == 7 and game.best.score == 9470 and game.arena.maps.size() == 1, "별·최고 점수·맵을 되찾음")
	await create_timer(.2).timeout
	check(not game.modal.visible and game.home_buttons[2].visible and game.screen == "menu", "되찾으면 시작 화면으로")
	check(game.skin_eq.fire == 1 and game.challenge_stars == 77, "끼운 꾸미기와 별을 되찾음 (%d, %d)" % [game.skin_eq.fire, game.challenge_stars])
	await shot("7b_home")
	# 다른 기기에서 더 진행한 기록이 합쳐짐
	twin.me = acc.me.duplicate(true)
	twin.token = ""
	check(await twin.login(), "두 번째 기기 로그인")
	var snapshot: Dictionary = await acc.mine("saves", HTTPClient.METHOD_GET)
	var stale := {updateTime = snapshot.data.updateTime}
	var damaged: Dictionary = snapshot.data.fields.duplicate(true)
	damaged.arena.stringValue = "abcd"
	damaged.t.integerValue = "4"
	await twin.mine("saves", HTTPClient.METHOD_PATCH, damaged)
	check(not await acc.sync(), "손상된 맵 자료가 있으면 덮어쓰지 않음")
	var unchanged: Dictionary = await twin.mine("saves", HTTPClient.METHOD_GET)
	check(unchanged.data.fields.arena.stringValue == "abcd", "서버 원본 유지")
	var other := ConfigFile.new()
	other.parse('[stars2]\n%s=1\n' % load("res://rules.gd").level_id(1))
	await twin.mine("saves", HTTPClient.METHOD_PATCH, {save = {stringValue = other.encode_to_text()}, arena = {stringValue = Cloud.pack_maps([])}, name = Account.typed(before), t = {integerValue = "5"}})
	var conflict: Dictionary = await acc.write_snapshot(gid, stale, snapshot.data.fields)
	check(conflict.code in [400, 409, 412] and conflict.data.error.status == "FAILED_PRECONDITION", "동시 저장 시 오래된 요청 거부 (%d)" % conflict.code)
	game.title.visible = false
	var previous_stamp: int = acc.me.cloud
	check(await acc.sync() and acc.waiting != null and acc.me.cloud == previous_stamp, "플레이 중에는 병합 대기")
	check(await acc.sync() and acc.waiting != null, "홈 복귀 전 재저장")
	game.title.visible = true
	check(await acc.sync(), "다시 맞추기")
	check(game.stars[1] == 1 and game.stars[0] == 7, "두 기기의 별이 모두 남음")
	# 계정 창, 로그아웃, 삭제
	game.open_account("account")
	await shot("8_account")
	press("로그아웃")
	await busy(acc)
	check(not acc.me.google and acc.me.uid == "" and game.stars[0] == 7 and not rank.unsent(), "로그아웃해도 이 기기 기록은 남고 새 줄은 안 생김")
	await shot("9_account_local")
	game.close_modal()
	await google(acc, "donkey")
	game.open_account("account")
	await plant(gid)
	press("계정 삭제")
	await shot("10_erase")
	press("삭제")
	await busy(acc)
	check(acc.state == "idle" and acc.me.uid == "", "계정 삭제")
	var rest: Array = await left(gid)
	check(rest.is_empty(), "계정을 지우면 서버에 아무것도 안 남음 (%s)" % [rest])
	game.close_modal()
	twin.token = ""
	check(not await twin.login() or (await twin.mine("saves", HTTPClient.METHOD_GET)).code == 404, "서버의 보관 기록이 사라짐")
	# 로그인 없이 시작
	wipe()
	acc.google_ok = false
	game.show_screen("menu")
	await create_timer(.2).timeout
	check(game.popup.page == "name", "구글을 못 쓰는 곳은 닉네임부터")
	await shot("11_name")
	press("다시 뽑기")
	press("이 닉네임으로 시작")
	await create_timer(.2).timeout
	check(acc.me.ready and game.screen == "menu" and not game.modal.visible and game.home_buttons[2].visible, "닉네임 다음에 시작 화면")
	acc.me.terms = 0
	game.start_game()
	check(game.popup != null and game.popup.heading == "이용 규칙" and game.tr_t0 < 0, "처음 시작할 때 이용 규칙")
	await shot("11b_terms")
	press("동의")
	check(acc.me.terms == game.TERMS and not game.modal.visible and game.tr_t0 >= 0, "동의하면 시작")
	while game.tr_t0 >= 0: await process_frame
	game.show_screen("menu")
	await create_timer(1.5).timeout
	game.open_settings()
	await shot("11c_settings")
	game.settings.visible = false
	game.show_screen("modes")
	check(game.name_plate.text == acc.name_text(acc.me.name), "모드 선택에 내 닉네임")
	# 도전 시작: 닉네임을 부르는 연출
	game.mode_briefed.challenge = true
	game.call_challenger()
	check(game.boss_entry != null and game.boss_entry.name_line == acc.call_name(), "도전 시작 연출")
	for at in [.5, .95, 1.6]:
		while game.boss_entry and game.boss_entry.t < at: await process_frame
		await shot("12_call_%d" % int(at * 100))
	while game.boss_entry: await process_frame
	check(game.mode == "challenge" and not game.map.is_empty(), "연출 뒤 첫 판")
	game.mode = "stage"
	game.show_screen("menu")
	game.arrive_level(13)
	game.finish_arrival()
	check(acc.call_name() in game.msg.text.replace("\u2060", ""), "스테이지에서 닉네임 부르기: " + game.msg.text)
	await shot("13_stage")
	game.show_screen("menu")
	# 개발자 모드 점수는 안 올라감
	game.test_session = true
	game.best.score = 5000000
	check(not rank.unsent(), "개발자 모드 점수 제외")
	done()

func wipe() -> void:
	for f in DirAccess.get_files_at("user://"): DirAccess.remove_absolute("user://" + f)
	var acc = game.account
	acc.me = Account.EMPTY.duplicate(true)
	acc.me.name = 777
	acc.me.terms = game.TERMS
	acc.token = ""
	acc.save_at = -1
	acc.google_ok = true
	game.rank.renew()
	game.arena.maps = []
	game.stars.clear()
	for k in game.best: game.best[k] = 0
	game.challenge_stars = game.START_STARS
	game.stars_earned = 0
	for k in game.skin_eq:
		game.skin_eq[k] = 0
		game.skin_seen[k] = 0
		game.skin_kills[k] = 0

func done() -> void:
	print("랭킹 검사: 실패 %d" % bad if bad else "랭킹 검사 통과")
	game.queue_free()
	await process_frame
	# 종료할 때 오디오 스레드의 자원 해제를 기다린다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(1 if bad else 0)
