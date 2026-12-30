# 모두의 맵 검사: 올리기, 목록, 풀기, 성공 수, 신고, 내리기, 계정 옮기기. Firebase 모의 서버가 있어야 함
#  1) firebase emulators:start --only auth,firestore --project demo-rank  (규칙 = firebase/firestore.rules)
#  2) XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/arena_online_test.gd -- [--shots=/tmp/폴더] [--lang=en]
extends SceneTree

const Account = preload("res://account.gd")
const Online = preload("res://arena_online.gd")
const Code = preload("res://arena_code.gd")
var game
var arena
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
	create_timer(100.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func shot(n: String) -> void:
	if shots == "": return
	await create_timer(.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func press(t: String) -> void:
	for b in game.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree():
			b.pressed.emit()
			await process_frame
			return
	check(false, "단추 없음: " + t)

func has_button(t: String) -> bool:
	return game.find_children("*", "Button", true, false).any(func(b): return b.text == t and b.is_visible_in_tree())

func server(a) -> void:
	a.project = "demo-rank"
	a.key = "test"
	a.hosts = {auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com", token = "http://127.0.0.1:9099/securetoken.googleapis.com", store = "http://127.0.0.1:8085"}

# 다른 사람 하나: 계정 + 그 사람의 "모두의 맵"
class Player extends Node:
	var game
	var account
	var online
	var reported := {}
	var done := {}

func person(nick: Variant) -> Player:
	var p := Player.new()
	root.add_child(p)
	p.game = {test_session = false, account = null}
	p.account = Account.new()
	p.add_child(p.account)
	p.account.game = {test_session = true}   # 파일에 저장하지 않게
	p.account.me = Account.EMPTY.duplicate(true)
	p.account.me.name = nick
	p.account.set_process(false)
	server(p.account)
	p.game.account = p.account
	p.online = Online.new()
	p.add_child(p.online)
	p.online.setup(p)
	return p

# 한 줄로 서 있는 말 하나를 도미노 n개로 쓰러뜨리는 맵
func line_map(title: String, n: int, theme: String, pc := "pawn", y := 2) -> Dictionary:
	var d := Code.blank(theme, 9, 6)
	d.name = title
	d.things[y * 9 + 1] = {t = "push"}
	d.things[y * 9 + 1 + n] = {t = "piece", pc = pc, el = "", hp = 1}
	d.things[(y + 2) * 9 + 3] = {t = "ball"}
	d.tiles[5] = 1
	d.tiles[(y + 1) * 9 + 6] = Code.TILES.find({pond = "water", lava = "lava", elec = "wire"}.get(theme, "rock"))
	for i in n: d.sol.append({x = 1 + i, y = y, dir = 0, i = 0})
	d.bag[0] = n + 1
	check(Code.proven(d), "시험용 맵이 깨져야 함: " + title)
	return d

func put(who: Player, id: String, fields: Dictionary, what: String) -> void:
	var f := {uid = {stringValue = who.account.me.uid}, name = {integerValue = "5"}, code = {stringValue = Code.encode(line_map("x", 5, "normal"))}, clears = {integerValue = "0"}, flags = {integerValue = "0"}}
	f.merge(fields, true)
	var code: int = await who.online.write([{update = {name = who.online.path("maps/" + id), fields = f}, updateTransforms = [{fieldPath = "t", setToServerValue = "REQUEST_TIME"}]}])
	check(code == 403, "막아야 함: %s (%d)" % [what, code])

func ready_list() -> void:
	while arena.online.state == "loading": await process_frame
	await process_frame

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	TranslationServer.set_locale("ko")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	arena = game.arena
	var acc = game.account
	await create_timer(1.5).timeout
	game.tele.enabled = false
	game.mode_briefed.arena = true
	game.show_screen("arena")
	await shot("1_welcome")
	arena.browse()
	await ready_list()
	check(arena.online.state == "error" and has_button("다시 시도"), "서버가 없으면 실패 표시")
	await shot("2_error")
	server(acc)
	await acc.ask("http://127.0.0.1:8085/emulator/v1/projects/demo-rank/databases/(default)/documents", HTTPClient.METHOD_DELETE)
	await press("다시 시도")
	await ready_list()
	check(arena.online.state == "ok" and arena.online.rows.is_empty(), "빈 목록")
	await shot("3_empty")
	# 다른 사람들이 올림
	var a := person("당나귀 왕")
	var b := person(12 * 600 + 295)   # 영어로 긴 이름
	var c := person("고양이")
	var first := line_map("용암 다리", 5, "lava")
	check(await a.online.post(first) == "", "올리기")
	check(await b.online.post(first) == "이미 올라온 맵", "같은 맵은 한 번만")
	check(await a.online.post(first) == "", "내가 올린 맵이면 그대로")
	check(await b.online.post(line_map("시1발", 4, "pond")) != "", "나쁜 이름은 못 올림")
	check(await b.online.post(line_map("연못 산책", 4, "pond", "bishop")) == "", "두 번째 맵")
	check(await c.online.post(line_map("", 6, "elec", "rook")) == "", "이름 없는 맵")
	# 서버 규칙
	var id := Online.id_of(first)
	var other := "0123456789abcdef0123"
	await put(b, id, {}, "남의 맵 덮어쓰기")
	await put(b, other, {uid = {stringValue = a.account.me.uid}}, "남의 이름으로 올리기")
	await put(b, other, {code = {stringValue = "<b>"}}, "코드가 아닌 글")
	await put(b, other, {clears = {integerValue = "50"}}, "성공 수 부풀려 올리기")
	await put(b, other, {name = {stringValue = "<b>x"}}, "이상한 닉네임")
	await put(b, "zz", {}, "이상한 번호")
	check(await b.online.write([{delete = b.online.path("maps/" + id)}]) == 403, "남의 맵 내리기 막기")
	check(await a.online.write([a.online.add_one(id, "clears")]) == 403, "자기 맵 성공 수 올리기 막기")
	check(await b.online.write([b.online.add_one(id, "flags")]) == 403, "신고 기록 없이 신고 수 올리기 막기")
	# 목록에서 골라 풀기
	game.test_session = false
	acc.me.ready = true
	acc.me.terms = game.TERMS
	await arena.online.load_rows()
	check(arena.online.rows.size() == 3 and arena.online.rows[2].id == id and arena.online.rows[2].author == "당나귀 왕", "최신 순서")
	arena.pick = id
	arena.refresh()
	await shot("4_list")
	check(arena.chosen().map.name == "용암 다리" and has_button("신고·차단"), "고른 맵")
	await press("플레이")
	await create_timer(1.6).timeout
	check(game.mode == "arena" and arena.goal() == 5, "모두의 맵 플레이")
	arena.online.rows = []   # 푸는 동안 목록이 바뀌어도
	arena.put_back(first.sol)
	await shot("5_play")
	game.try_push()
	for i in 4000:
		await process_frame
		if game.phase == "result": break
	await create_timer(1.2).timeout
	check(game.modal.visible and arena.done.get(id) == 5, "성공 기록")
	await shot("6_result")
	arena.leave()
	await create_timer(1.6).timeout
	await arena.online.load_rows()
	var row: Dictionary = arena.online.rows.filter(func(e): return e.id == id)[0]
	check(row.clears == 1 and row.best == 5 and arena.browsing, "성공한 사람 수 (%d)" % row.clears)
	# 보관
	arena.pick = id
	arena.refresh()
	await press("보관")
	check(arena.maps.size() == 1 and arena.maps[0].got and not arena.browsing, "받은 맵에 보관")
	# 내 맵 올리기
	var own := line_map("나의 첫 맵", 5, "elec", "knight")
	arena.maps.push_front({map = own, got = false, best = 0})
	arena.sel = 0
	arena.refresh()
	await shot("7_mine")
	await press("공개")
	await shot("8_ask")
	game.popup.buttons[1].pressed.emit()
	while arena.maps[0].get("posted", "") == "": await process_frame
	await process_frame
	check(arena.maps[0].posted == Online.id_of(own) and game.popup.heading == "공개 완료", "내 맵 공개")
	game.close_modal()
	check(has_button("공개 중"), "공개 중 표시")
	arena.browse()
	await ready_list()
	arena.pick = Online.id_of(own)
	arena.refresh()
	check(has_button("내리기") and not has_button("신고·차단"), "내 맵은 내리기")
	await shot("9_own")
	# 구글로 로그인하면 올린 맵도 새 계정으로
	var old: String = acc.me.uid
	var r: Dictionary = await acc.ask("%s/v1/accounts:signInWithIdp?key=test" % acc.hosts.auth, HTTPClient.METHOD_POST, JSON.stringify({
		postBody = "id_token=" + JSON.stringify({sub = "arena" + str(Time.get_ticks_usec()), email = "a@example.com", email_verified = true}).uri_encode() + "&providerId=google.com",
		requestUri = "http://localhost", returnSecureToken = true, returnIdpCredential = true}))
	await acc.adopt(r.data.localId, r.data.refreshToken, r.data.idToken)
	await arena.online.load_rows()
	row = arena.online.rows.filter(func(e): return e.id == Online.id_of(own))[0]
	check(acc.me.uid != old and row.uid == acc.me.uid, "올린 맵이 구글 계정으로 옮겨짐")
	# 내리기
	arena.pick = row.id
	arena.refresh()
	await press("내리기")
	game.popup.buttons[1].pressed.emit()
	while game.modal.visible: await process_frame
	check(not arena.maps[0].has("posted") and arena.online.rows.size() == 3, "내리기")
	# 신고: 세 사람이 신고하면 모두에게 숨음
	arena.pick = id
	arena.refresh()
	var maker: String = arena.chosen().uid
	await press("신고·차단")
	game.popup.buttons[1].pressed.emit()
	check(acc.me.blocked.has(maker) and not arena.online.rows.any(func(e): return e.uid == maker), "차단하면 그 사람의 맵이 모두 사라짐")
	acc.block(maker, false)
	await arena.online.load_rows()
	check(arena.online.rows.any(func(e): return e.id == id), "차단을 풀면 다시 보임")
	arena.pick = id
	arena.refresh()
	await press("신고·차단")
	await shot("10_report")
	game.popup.buttons[2].pressed.emit()
	check(not arena.online.rows.any(func(e): return e.id == id), "신고하면 내 목록에서 바로 사라짐")
	await create_timer(.6).timeout
	await b.online.report(id)
	await b.online.report(id)   # 두 번 신고해도 한 번만
	await b.online.load_rows()
	row = b.online.rows.filter(func(e): return e.id == id)[0] if b.online.rows.any(func(e): return e.id == id) else {}
	check(not row.is_empty(), "두 사람 신고로는 안 숨음")
	await c.online.report(id)
	await b.online.load_rows()
	check(not b.online.rows.any(func(e): return e.id == id), "세 사람이 신고하면 숨음")
	# 계정 삭제하면 올린 맵도 사라짐. 여러 쪽 넘기기
	for i in 24: check(await c.online.post(line_map("맵 %d" % i, 5, "normal")) == "", "많이 올리기")
	await arena.online.load_rows()
	check(arena.online.rows.size() == 20 and not arena.online.next.is_empty(), "한 쪽은 20개")
	await arena.online.load_rows(true)
	check(arena.online.rows.size() == 26 and arena.online.next.is_empty(), "더 보기 (%d)" % arena.online.rows.size())
	check((await c.online.take_down()).size() == 25, "올린 맵 모두 내리기")
	await arena.online.load_rows()
	check(arena.online.rows.size() == 1, "남은 맵 (%d)" % arena.online.rows.size())
	arena.browse()
	arena.flush()
	arena.load_maps()
	check(arena.done.get(id) == 5 and arena.reported.has(id), "성공·신고 기록 저장")
	print("모두의 맵 검사: 실패 %d" % bad if bad else "모두의 맵 검사 통과")
	game.queue_free()
	await process_frame
	quit(1 if bad else 0)
