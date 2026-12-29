# 새 도미노 카드: 새 요소가 처음 나오는 판(연습판)에 들어가면 한 번 보여 줌.
# 위에서부터 제목 → 이야기 두 줄(보스가 남긴 보석이 새 도미노가 됨) → 짧은 움직이는 장면 → 규칙 한 줄 → [해 보기]
extends "res://popup_panel.gd"
const Guide = preload("res://guide_book.gd")

# key → [제목, 이야기 1, 이야기 2, 장면 이름(art/guide), 규칙 한 줄, 도미노 속성]
const CARDS := {
	water = ["새 도미노: 물 도미노", "성채의 왕이 남긴 푸른 보석", "연못을 건널 물 도미노가 됨", "water", "물 도미노만 물을 건넘", "water"],
	elec = ["새 도미노: 전기 도미노", "연못의 왕이 남긴 노란 보석", "끊긴 전선을 깨울 전기 도미노가 됨", "elec", "전기는 전선 끝까지 한 번에", "elec"],
	fire = ["새 도미노: 불 도미노", "전기 군주가 남긴 붉은 보석", "용암을 건널 불 도미노가 됨", "fire", "불 도미노만 용암을 건넘", "fire"],
	final = ["세 보석을 함께", "용암의 왕이 남긴 왕궁 열쇠", "세 보석을 모두 써야 하는 곳", "weak", "물, 전선, 용암마다 맞는 도미노 고르기", ""],
	# 보스를 처음 이기면: 아버지(저주받은 왕)의 왕관에서 흩어진 보석을 하나씩 되찾음
	gem_normal = ["푸른 보석을 되찾음", "성채의 왕이 지키던 아버지 왕관의 보석", "다음 땅: 물에 잠긴 연못", "", "", "water"],
	gem_pond = ["노란 보석을 되찾음", "연못의 왕이 지키던 두 번째 보석", "다음 땅: 불빛이 꺼진 공장", "", "", "elec"],
	gem_elec = ["붉은 보석을 되찾음", "전기 군주가 지키던 마지막 보석", "다음 땅: 끓어오르는 용암", "", "", "fire"],
	gem_lava = ["왕궁 열쇠를 얻음", "세 보석이 모두 모임", "다음: 아버지가 기다리는 왕궁", "", "", ""],
	big = ["새 도미노: 2칸 도미노", "닫힌 문 앞에서 끊긴 길", "한 칸 건너뛰는 2칸 도미노로 넘기", "", "2칸 도미노는 한 칸 건너뛰어 쳐, 문을 넘어 봐", ""],
}
const W := 316
const H := 258

var key := ""
var clip: Texture2D
var frame := 0
var elapsed := 0.0
var t := 0.0

func setup_card(game, card_key: String, on_close: Callable) -> void:
	font = game.font_bold
	key = card_key
	var c: Array = CARDS[key]
	if c[3] != "":
		clip = load("res://art/guide/" + c[3] + ".png")
	custom_minimum_size = Vector2(W, H)
	var b: Button = game.menu_btn("계속" if key.begins_with("gem_") else "해 보기", false, on_close, self)
	b.position = Vector2((W - 148) / 2, H - 48)
	b.size = Vector2(148, 36)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	t += delta
	if clip:
		elapsed += delta
		var count: int = Guide.FRAMES[CARDS[key][3]]
		frame = mini(int(elapsed * 15) % (count + 15), count - 1)   # 끝 장면에서 1초 멈췄다 다시
	queue_redraw()

func _draw() -> void:
	Frame.frame(self)
	var c: Array = CARDS[key]
	var mid := W / 2
	# 제목 옆에 새 도미노 그림 (살짝 들썩임)
	var tw: float = font.get_string_size(tr(c[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	txt(mid + 10, 27, c[0], "ffe6ae", 14)
	if not key.begins_with("gem_"):
		draw_piece({k = "big" if key == "big" else "n", el = c[5]}, roundi(mid + 10 - tw / 2 - 16), 31 - roundi(absf(sin(t * 3.0)) * 2))
	txt(mid, 47, c[1], "d9c39a", 11)
	txt(mid, 61, c[2], "fff0cd", 11)
	bevel(36, 68, 244, 124, "261b28", 3)
	if key.begins_with("gem_"):
		draw_gem(c[5])
	elif clip:
		draw_texture_rect_region(clip, Rect2(38, 70, 240, 120), Rect2(frame % 8 * 240, frame / 8 * 120, 240, 120))
	else:
		draw_bridge()
	txt(mid, 206, c[4], "ffe6ae", 11)

# 2칸 도미노 그림: 바닥 칸 다섯 개, 가운데 열린 문 칸을 건너뛰어 건너편 말을 침
func draw_bridge() -> void:
	var y0 := 140
	for i in 5:
		var x := 58 + i * 42
		box(x, y0, 38, 14, "4a4458" if i != 2 else "2b2333")
		box(x, y0, 38, 2, "6d6680" if i != 2 else "3a3044")
	# 열린 문 (기둥 둘)
	box(146, y0 - 30, 6, 30, "8a5a3a")
	box(186, y0 - 30, 6, 30, "8a5a3a")
	box(146, y0 - 34, 46, 5, "b98146")
	# 2칸 도미노가 넘어지며 닿는 곳: 깜빡이는 금빛 호
	var k := fmod(t, 1.6) / 1.6
	for j in 9:
		var q := j / 8.0
		if q > k + 0.15: break
		var px := lerpf(118, 222, q)
		var py := y0 - 44 - sin(q * PI) * 22
		box(roundi(px) - 2, roundi(py) - 2, 4, 4, "ffd45a")
	draw_piece({k = "big", el = ""}, 100, y0 + 2)
	# 건너편 폰 (금빛이 닿으면 기울어짐)
	var hit := k > 0.85
	var pxw := 240
	box(pxw - 7, y0 - 6, 14, 6, "2c2438")
	box(pxw - 5 + (3 if hit else 0), y0 - 20, 10, 14, "b9b0c8" if not hit else "e07a5f")
	box(pxw - 4 + (4 if hit else 0), y0 - 27, 8, 7, "d8d0e4" if not hit else "f0a080")

const GEM_COL := {water = ["2a6fd6", "4ddfff", "c8f6ff"], elec = ["c98a12", "ffdc35", "fff6b0"], fire = ["b8321e", "ff763c", "ffd0a0"]}
# 보석 그림: 가운데 큰 보석이 천천히 떠오르며 반짝임 (열쇠 카드는 세 보석이 나란히 + 금 열쇠)
func draw_gem(el: String) -> void:
	var cx := W / 2
	var cy := 130 + roundi(sin(t * 2.0) * 3)
	for r in [46, 34, 22]:
		draw_circle(Vector2(cx, cy), r, Color(1, 0.86, 0.45, 0.07))
	if el == "":
		for i in 3:
			gem(cx - 50 + i * 50, cy - 18, 0.6, ["water", "elec", "fire"][i])
		# 금 열쇠
		box(cx - 30, cy + 22, 44, 6, "e4a435")
		box(cx - 30, cy + 22, 44, 2, "ffe090")
		box(cx + 10, cy + 14, 14, 22, "e4a435")
		box(cx + 14, cy + 19, 6, 12, "261b28")
		box(cx - 26, cy + 28, 5, 8, "e4a435")
		box(cx - 16, cy + 28, 5, 6, "e4a435")
	else:
		gem(cx, cy, 1.0, el)
	# 반짝이 네 개가 차례로
	for i in 4:
		var ph := fmod(t * 1.3 + i * 0.25, 1.0)
		var a := sin(ph * PI)
		var p := Vector2(cx + [-44, 40, -30, 50][i], cy + [-30, -20, 28, 22][i])
		var l := roundi(2 + a * 5)
		draw_rect(Rect2(p.x - l, p.y, l * 2 + 1, 1), Color(1, 1, 0.85, a))
		draw_rect(Rect2(p.x, p.y - l, 1, l * 2 + 1), Color(1, 1, 0.85, a))

func gem(cx: int, cy: int, k: float, el: String) -> void:
	var c: Array = GEM_COL[el]
	var w := roundi(22 * k)
	var h := roundi(30 * k)
	# 도트 다이아몬드: 윗면(넓게) + 아래 뾰족
	for j in h:
		var top := roundi(h * 0.35)
		var half: int = w - roundi(absf(j - top) * (float(w) / top if j < top else float(w) / (h - top)))
		if j < top: half = roundi(w * 0.55 + (w * 0.45) * j / top)
		if half <= 0: continue
		var col: String = c[1]
		if j < top: col = c[2] if j < 2 else c[1]
		elif half < w * 0.4: col = c[0]
		box(cx - half, cy - top + j, half * 2, 1, col)
		box(cx - half, cy - top + j, maxi(1, roundi(half * 0.35)), 1, c[0] if j >= top else c[2])
	box(cx - roundi(w * 0.2), cy - roundi(h * 0.35) + 2, roundi(w * 0.25), roundi(3 * k), "ffffff")
