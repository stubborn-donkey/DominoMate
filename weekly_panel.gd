# 주간 대결 창: 왼쪽 = 이번 주 맵과 내 기록, 오른쪽 = 순위
# 순서: 부순 말이 많은 쪽 → 값의 합이 낮은 쪽 → 도미노가 적은 쪽 → 모두 같으면 공동 순위. 그래서 전멸시킨 사람은 늘 못 깬 사람보다 위
# 아직 화면 시안이라 게임에서 열리지 않음. 보여 줄 자료는 info 로 받음:
#  {week, over 끝난 주인지, left 남은 초, map, players 참가자 수, best 컴퓨터 값, foes 말 수, rows [{place, name, kills 부순 말, score 값, count 도미노, own}], me 내 줄 또는 {}}
extends "res://popup_panel.gd"

const Art = preload("res://arena_art.gd")
const W := 456
const H := 260
const X := 170        # 순위표 왼쪽 끝
const RW := W - X - 14
const TOP_Y := 58
const ROW := 15
const MEDAL := ["ffd457", "d5dbe6", "e39a5c"]
var info: Dictionary
var keys: Array

func present(game, data: Dictionary, on_play: Callable, on_week: Callable) -> void:
	font = game.font_bold
	info = data
	keys = game.arena.editor.keys
	custom_minimum_size = Vector2(W, H)
	texture_filter = TEXTURE_FILTER_NEAREST
	put(game.menu_btn("이번 주" if info.over else "지난주", true, on_week, self), Rect2(10, 5, 66, 30))
	var close: Button = game.icon_btn("close", game.close_modal, self)
	put(close, Rect2(W - 46, 5, 36, 30))
	close.accessibility_name = "닫기"
	put(game.menu_btn("1위 배치 보기" if info.over else "플레이", false, on_play, self), Rect2(14, 212, 146, 36))

func put(b: Button, r: Rect2) -> void:
	b.custom_minimum_size = r.size
	b.position = r.position
	b.size = r.size

func cell(x: int, y: int, w: int, s: String, col: String, side := HORIZONTAL_ALIGNMENT_CENTER, fs := 12) -> void:
	draw_string(font, Vector2(x, y), tr(s), side, w, fs, Color(col))

static func left_text(sec: int, t: Callable) -> String:
	if sec >= 86400: return t.call("%d일 %d시간 남음") % [sec / 86400, sec / 3600 % 24]
	return t.call("%d시간 %d분 남음") % [sec / 3600, sec / 60 % 60]

func line(y: int, row: Dictionary) -> void:
	var own: bool = row.get("own", false)
	if own: box(X, y - 11, RW, ROW - 1, "8a5424")
	var col := "fff4c9" if own else "eadccd"
	cell(X + 2, y, 34, str(row.place), MEDAL[row.place - 1] if row.place <= 3 else col)
	cell(X + 40, y, 100, row.name, col, HORIZONTAL_ALIGNMENT_LEFT)
	var all: bool = row.kills == info.foes
	cell(X + 138, y, 50, "전멸" if all else "%d/%d" % [row.kills, info.foes], "97f2cd" if all else col)
	cell(X + 190, y, 40, str(row.count), col)
	cell(X + 230, y, 36, str(row.score), "ffd86d" if own else "f3c65c", HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	Frame.frame(self)
	txt(W / 2, 26, tr("위클리 메이트 %d주차") % info.week, "ffe6ae", 14)
	# 왼쪽: 맵, 남은 시간, 내 기록
	bevel(14, 42, 146, 92, "12292e", 3)
	Art.map(self, Rect2(20, 47, 134, 66), info.map, keys)
	cell(14, 128, 146, tr("%d명 참가") % info.players if info.over else left_text(info.left, tr), "97f2cd", HORIZONTAL_ALIGNMENT_CENTER, 11)
	bevel(14, 138, 146, 68, "261b28", 3)
	if info.me.is_empty():
		cell(14, 160, 146, "아직 내 기록 없음", "d9b98f")
		cell(14, 184, 146, tr("%d명 참가") % info.players, "d9b98f")
	else:
		var all: bool = info.me.kills == info.foes   # 못 깼으면 컴퓨터 값 대신 부순 말을 보여 줌
		cell(16, 155, 71, "내 기록" if all else "부순 말", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		cell(87, 155, 71, "컴퓨터" if all else "내 값", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		box(87, 144, 1, 36, "543743")
		cell(16, 176, 71, str(info.me.score) if all else "%d/%d" % [info.me.kills, info.foes], "ffdc7c", HORIZONTAL_ALIGNMENT_CENTER, 18)
		cell(87, 176, 71, str(info.best if all else info.me.score), "fff1cc", HORIZONTAL_ALIGNMENT_CENTER, 18)
		bevel(20, 183, 134, 18, "19443e")
		cell(20, 196, 134, tr("상위 %d%%") % maxi(1, ceili(100.0 * info.me.place / info.players)), "97f2cd")
	# 오른쪽: 순위표
	box(X, 40, RW, 16, "54301f")
	cell(X + 2, 52, 34, "순위", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
	cell(X + 40, 52, 96, "닉네임", "d9b98f", HORIZONTAL_ALIGNMENT_LEFT, 11)
	cell(X + 138, 52, 50, "부순 말", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
	cell(X + 184, 52, 52, "도미노", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
	cell(X + 230, 52, 36, "값", "d9b98f", HORIZONTAL_ALIGNMENT_RIGHT, 11)
	for i in info.rows.size():
		if i % 2: box(X, TOP_Y + i * ROW, RW, ROW - 1, "38202a")
		line(TOP_Y + 11 + i * ROW, info.rows[i])
	if info.me.is_empty() or info.rows.any(func(r): return r.get("own", false)): return
	for i in 3: box(X + RW / 2 - 9 + i * 8, TOP_Y + info.rows.size() * ROW + 6, 2, 2, "d9b98f")
	line(TOP_Y + info.rows.size() * ROW + 26, info.me)
