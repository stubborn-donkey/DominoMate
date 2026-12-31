# 도전 모드 창 (위클리 메이트 창과 같은 짜임): 왼쪽 = 하던 도전과 내 기록, 오른쪽 = 도전 랭킹 (자료는 rank.gd)
extends "res://popup_panel.gd"

const Court = preload("res://court_art.gd")
const W := 456
const H := 260
const X := 170        # 순위표 왼쪽 끝
const RW := W - X - 14
const TOP_Y := 58
const ROW := 15
const MEDAL := ["ffd457", "d5dbe6", "e39a5c"]
var game
var rank
var acc
var saved := {}       # 하던 도전의 저장 기록. 없으면 빈 값
var note := ""        # 이어하면 어디서부터인지, 코인이 드는지
var paid := false
var medals: Array[Texture2D] = []
var again: Button
var reroll: Button

func present(g) -> void:
	game = g
	rank = g.rank
	acc = g.account
	font = g.font_bold
	custom_minimum_size = Vector2(W, H)
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_STOP
	saved = g.read_run_save()
	read_saved()
	reroll = g.menu_btn("닉네임 바꾸기", true, reroll_name, self)
	put(reroll, Rect2(10, 5, 92, 30))
	var close: Button = g.icon_btn("close", g.close_modal, self)
	put(close, Rect2(W - 46, 5, 36, 30))
	close.accessibility_name = "닫기"
	if saved.is_empty():
		put(g.menu_btn("도전 시작", false, fresh, self), Rect2(14, 212, 146, 36))
	else:
		var restart: Button = g.menu_btn("새로 시작", true, fresh, self)
		var go_on: Button = g.menu_btn("이어하기", false, resume, self)
		if not TranslationServer.get_locale().begins_with("ko"):   # 영어는 글이 길어 서로 겹침
			for b in [restart, go_on]: b.add_theme_font_size_override("font_size", 10)
		put(restart, Rect2(14, 212, 60, 36))
		put(go_on, Rect2(78, 212, 82, 36))
	if saved.is_empty():
		var art := Court.new(Court.Scene.THRONE)
		art.clip_contents = true
		art.position = Vector2(17, 45)
		art.size = Vector2(140, 84)
		add_child(art)
	again = g.menu_btn("다시 시도", false, rank.refresh, self)
	put(again, Rect2(X + RW / 2 - 60, 146, 120, 36))
	rank.changed.connect(update)
	rank.refresh()
	update()

func read_saved() -> void:
	if saved.is_empty(): return
	for key in saved.relics:
		if medals.size() < game.RelicRules.LIMIT and not game.RelicRules.info(key).is_empty(): medals.append(game.charm(key))
	var cost: Dictionary = game.resume_price(saved)
	match saved.kind:
		"between": note = "보상 선택부터 시작"
		"pushed":
			paid = cost.coins > 0
			note = tr("이어하면 코인 -%d") % cost.coins if paid else ("모래시계로 무료 재도전" if cost.free else "무료 재도전")
		_: note = "도미노 배치부터 시작"

func resume() -> void:
	if game.tr_t0 >= 0: return
	var data := saved
	game.close_modal()
	game.go(game.resume_run.bind(data), "piece")

# 새 도전. 하던 기록이 있으면 지워도 되는지 먼저 물어봄
func fresh() -> void:
	if game.tr_t0 >= 0: return
	var g = game
	var enter := func():
		g.close_modal()
		g.go(g.call_challenger, "piece")
	if not g.has_run_save(): enter.call()
	elif saved.is_empty(): g.show_modal("도전 기록", "저장 기록 불러오기 실패\n기존 기록 삭제 후 새 도전 시작", [["취소", g.show_challenge], ["삭제 후 시작", enter]])
	else: g.show_modal("새 도전 시작", tr("진행 중인 %d단계 기록 삭제") % saved.stage + "\n" + tr("모은 코인과 유물도 사라짐"), [["취소", g.show_challenge], ["삭제 후 시작", enter]])

func reroll_name() -> void:
	if rank.state == "loading": return
	var g = game
	g.close_modal()
	g.open_account("name", g.open_challenge)

func update() -> void:
	again.visible = rank.state == "error"
	reroll.visible = rank.state == "ok" and not acc.me.sent.is_empty() and not game.test_session
	queue_redraw()

# 순위 줄을 누르면 그 사람을 신고하거나 차단
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or rank.state != "ok": return
	var i := floori((e.position.y - TOP_Y) / ROW)
	if e.position.x < X or i < 0 or i >= rank.rows.size() or rank.rows[i].uid == acc.me.uid: return
	game.about_user(rank.rows[i], game.open_challenge)

func put(b: Button, r: Rect2) -> void:
	b.custom_minimum_size = r.size
	b.position = r.position
	b.size = r.size

func cell(x: int, y: int, w: int, s: String, col: String, side := HORIZONTAL_ALIGNMENT_CENTER, fs := 12) -> void:
	draw_string(font, Vector2(x, y), tr(s), side, w, fs, Color(col))

static func comma(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3): s = s.insert(i, ",")
	return s

func line(y: int, row: Dictionary, own: bool) -> void:
	if own: box(X, y - 11, RW, ROW - 1, "8a5424")
	var col := "fff4c9" if own else "eadccd"
	cell(X + 2, y, 34, str(row.place) if row.place > 0 and row.place <= rank.COUNT_MAX else "-", MEDAL[row.place - 1] if row.place in [1, 2, 3] else col)
	cell(X + 40, y, 120, acc.shown_name(row), col, HORIZONTAL_ALIGNMENT_LEFT)
	cell(X + 160, y, 52, str(row.stage), col)
	cell(X + 212, y, 54, comma(row.score), "ffd86d" if own else "f3c65c", HORIZONTAL_ALIGNMENT_RIGHT)

# 내 순위 한 줄
func spot() -> String:
	if rank.state == "loading": return "순위 불러오는 중"
	if rank.state != "ok" or acc.me.sent.is_empty() or rank.place <= 0: return "순위에 아직 안 올라감"
	return tr("%d위 밖") % rank.COUNT_MAX if rank.place > rank.COUNT_MAX else tr("도전 랭킹 %d위") % rank.place

func _draw() -> void:
	Frame.frame(self)
	txt(W / 2, 26, "도전 모드", "ffe6ae", 14)
	var y := 138   # 내 기록 칸의 위
	if saved.is_empty():
		bevel(14, 42, 146, 90, "12292e", 3)
	else:
		y = 153
		bevel(14, 42, 146, 107, "12292e", 3)
		cell(14, 57, 146, "진행 중인 도전", "97f2cd", HORIZONTAL_ALIGNMENT_CENTER, 11)
		cell(14, 81, 146, tr("%d단계") % saved.stage, "ffcf61", HORIZONTAL_ALIGNMENT_CENTER, 20)
		var heart: Texture2D = game.icon_tex("heart")
		var coin: Texture2D = game.icon_tex("coin2")
		draw_texture(heart, Vector2(32, 96 - heart.get_height() / 2))
		cell(45, 100, 40, "%d / %d" % [saved.hp, saved.max_hp], "fff2da", HORIZONTAL_ALIGNMENT_LEFT)
		draw_texture(coin, Vector2(100, 96 - coin.get_height() / 2))
		cell(116, 100, 40, str(saved.coins), "ffdb73", HORIZONTAL_ALIGNMENT_LEFT)
		if medals.is_empty(): cell(14, 121, 146, "보유 유물 없음", "8fa9a4", HORIZONTAL_ALIGNMENT_CENTER, 11)
		for i in medals.size(): draw_texture(medals[i], Vector2(87 - medals.size() * 11 + i * 22 + 3, 109))
		cell(14, 142, 146, note, "ffbe77" if paid else "d8cdb4", HORIZONTAL_ALIGNMENT_CENTER, 11)
	bevel(14, y, 146, 206 - y, "261b28", 3)
	if game.best.stage <= 0:
		cell(14, y + (206 - y) / 2 + 5, 146, "아직 내 기록 없음", "d9b98f")
	else:
		var low := 38 if saved.is_empty() else 28
		cell(16, y + (17 if saved.is_empty() else 13), 71, "최고 단계", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		cell(87, y + (17 if saved.is_empty() else 13), 71, "최고 점수", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		box(87, y + 5, 1, low - 4, "543743")
		cell(16, y + low, 71, str(game.best.stage), "ffdc7c", HORIZONTAL_ALIGNMENT_CENTER, 18 if saved.is_empty() else 16)
		cell(87, y + low, 71, comma(game.best.score), "fff1cc", HORIZONTAL_ALIGNMENT_CENTER, 18 if saved.is_empty() else 16)
		bevel(20, 188, 134, 15, "19443e")
		cell(20, 199, 134, spot(), "97f2cd", HORIZONTAL_ALIGNMENT_CENTER, 11)
	# 오른쪽: 순위표
	box(X, 40, RW, 16, "54301f")
	var fs := 11 if TranslationServer.get_locale().begins_with("ko") else 9
	cell(X + 2, 52, 34, "순위", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, fs)
	cell(X + 40, 52, 120, "닉네임 (신고)", "d9b98f", HORIZONTAL_ALIGNMENT_LEFT, fs)
	cell(X + 160, 52, 52, "스테이지", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, fs)
	cell(X + 212, 52, 54, "점수", "d9b98f", HORIZONTAL_ALIGNMENT_RIGHT, fs)
	if rank.state == "error" or rank.state != "ok" and rank.rows.is_empty():
		txt(X + RW / 2, 124, "순위 불러오기 실패" if rank.state == "error" else "순위 불러오는 중", "fff0cd", 12)
		return
	if rank.rows.is_empty(): txt(X + RW / 2, 130, "아직 등록된 기록 없음", "fff0cd", 12)
	var seen := false
	for i in rank.rows.size():
		var row: Dictionary = rank.rows[i]
		var own: bool = row.uid == acc.me.uid
		seen = seen or own
		if i % 2 and not own: box(X, TOP_Y + i * ROW, RW, ROW - 1, "38202a")
		line(TOP_Y + 11 + i * ROW, row, own)
	if seen: return
	var end: int = TOP_Y + rank.rows.size() * ROW
	if acc.me.sent.is_empty():
		txt(X + RW / 2, 240, "도전을 마치면 내 순위 표시", "d9b98f", 12)
		return
	for i in 3: box(X + RW / 2 - 9 + i * 8, end + 6, 2, 2, "d9b98f")
	var me: Dictionary = acc.me.sent.duplicate()
	me.place = rank.place
	line(end + 26, me, true)
