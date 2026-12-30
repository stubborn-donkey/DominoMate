# 도전 랭킹 창: 순위 · 닉네임 · 스테이지 · 점수. 상위 10명 아래에 "···"와 내 줄 (자료는 rank.gd)
extends "res://popup_panel.gd"

const W := 372
const LEFT := 14
const TOP_Y := 60
const ROW := 15
const MEDAL := ["ffd457", "d5dbe6", "e39a5c"]
var rank
var acc
var again: Button
var reroll: Button

func present(game) -> void:
	font = game.font_bold
	rank = game.rank
	acc = game.account
	custom_minimum_size = Vector2(W, 262)
	texture_filter = TEXTURE_FILTER_NEAREST
	reroll = game.menu_btn("닉네임 바꾸기", true, reroll_name, self)
	reroll.position = Vector2(10, 5)
	reroll.size = Vector2(92, 30)
	reroll.custom_minimum_size = Vector2(92, 30)
	var close: Button = game.icon_btn("close", game.close_modal, self)
	close.position = Vector2(W - 46, 5)
	close.size = Vector2(36, 30)
	close.accessibility_name = "닫기"
	again = game.menu_btn("다시 시도", false, rank.refresh, self)
	again.position = Vector2(W / 2 - 60, 146)
	again.size = Vector2(120, 36)
	mouse_filter = MOUSE_FILTER_STOP
	rank.changed.connect(update)
	rank.refresh()
	update()

# 순위 줄을 누르면 그 사람을 신고하거나 차단
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or rank.state != "ok": return
	var i := floori((e.position.y - TOP_Y) / ROW)
	if i < 0 or i >= rank.rows.size() or rank.rows[i].uid == acc.me.uid: return
	rank.game.about_user(rank.rows[i], rank.game.open_rank)

func reroll_name() -> void:
	if rank.state == "loading": return
	var game = rank.game
	game.close_modal()
	game.open_account("name", game.open_rank)

func update() -> void:
	again.visible = rank.state == "error"
	reroll.visible = rank.state == "ok" and not acc.me.sent.is_empty() and not rank.game.test_session
	queue_redraw()

func cell(x: int, y: int, w: int, s: String, col: String, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, Vector2(x, y), tr(s), side, w, 12, Color(col))

static func comma(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3): s = s.insert(i, ",")
	return s

func line(y: int, place: String, row: Dictionary, own: bool) -> void:
	if own: box(LEFT, y - 11, W - LEFT * 2, ROW - 1, "8a5424")
	var col := "fff4c9" if own else "eadccd"
	cell(LEFT + 4, y, 50, place, MEDAL[row.place - 1] if row.place in [1, 2, 3] else col, HORIZONTAL_ALIGNMENT_CENTER)
	cell(LEFT + 64, y, 150, acc.shown_name(row), col)
	cell(LEFT + 210, y, 56, str(row.stage), col, HORIZONTAL_ALIGNMENT_CENTER)
	cell(LEFT + 266, y, 70, comma(row.score), "ffd86d" if own else "f3c65c", HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	Frame.frame(self)
	txt(W / 2, 26, "도전 랭킹", "ffe6ae", 14)
	if rank.state != "ok":
		txt(W / 2, 124, "순위 불러오기 실패" if rank.state == "error" else "순위 불러오는 중", "fff0cd", 12)
		return
	box(LEFT, 40, W - LEFT * 2, 16, "54301f")
	cell(LEFT + 4, 52, 50, "순위", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER)
	cell(LEFT + 64, 52, 146, "닉네임 (눌러서 신고)", "d9b98f")
	cell(LEFT + 210, 52, 56, "스테이지", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER)
	cell(LEFT + 266, 52, 70, "점수", "d9b98f", HORIZONTAL_ALIGNMENT_RIGHT)
	if rank.rows.is_empty():
		txt(W / 2, 130, "아직 등록된 기록 없음", "fff0cd", 12)
	var seen := false
	for i in rank.rows.size():
		var row: Dictionary = rank.rows[i]
		var own: bool = row.uid == acc.me.uid
		seen = seen or own
		if i % 2 and not own: box(LEFT, TOP_Y + i * ROW, W - LEFT * 2, ROW - 1, "38202a")
		line(TOP_Y + 11 + i * ROW, str(row.place), row, own)
	if seen: return
	var y: int = TOP_Y + rank.rows.size() * ROW
	if acc.me.sent.is_empty():
		txt(W / 2, 243, "도전을 마치면 내 순위 표시", "d9b98f", 12)
		return
	for i in 3: box(W / 2 - 9 + i * 8, y + 5, 2, 2, "d9b98f")
	var own_row: Dictionary = acc.me.sent.duplicate()
	own_row.place = rank.place
	line(y + 24, str(rank.place) if rank.place <= rank.COUNT_MAX else tr("%d위 밖") % rank.COUNT_MAX, own_row, true)
