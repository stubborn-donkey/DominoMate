# 명예의 전당: 끝난 주마다 1위 한 줄. 왼쪽은 최근 우승자와 내 이력 (자료는 weekly_rank.gd)
extends "res://popup_panel.gd"

const Art = preload("res://arena_art.gd")
const Trophy = preload("res://trophy.gd")
# 3D 왕관(trophy.gd)을 줄인 그림: 가운데 보통 도미노, 양옆 불·물 도미노, 바깥 금 갈래, 띠에 루비
const CROWN := ["......ooo......", "...oooiiiooo...", "ooorroikiobbooo", "oyorroiiiobboyo", "olorroikiobbolo", "olyyyyyyyyyyydo", "oyyyyyrrryyyydo", "oddddddrddddddo", ".ooooooooooooo."]
const INK_OF := {o = "2a1218", y = "ffc93c", l = "fff3a6", d = "d98324", r = "f0452f", b = "3aa5ff", i = "f8ecca", k = "392338"}
const W := 456
const H := 260
const X := 170
const RW := W - X - 14
const TOP_Y := 41
const ROW := 36
const PAGE := 5
var game
var weekly
var rank
var again: Button
var fx := Control.new()
var time := 0.0
var maps := {}        # 주차 → 맵 그림에 쓸 판
var list := []        # 최근 주부터 {week, uid, name, score, players, wins 우승 횟수, both 공동 1위 수}
var own := {}         # {wins, best 최고 순위, weeks 참가한 주 수}
var page := 0
var older: Button
var newer: Button

func present(g) -> void:
	game = g
	weekly = g.arena.weekly
	font = game.font_bold
	rank = g.weekly_rank
	custom_minimum_size = Vector2(W, H)
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_STOP
	put(game.menu_btn("이번 주", true, game.open_weekly, self), Rect2(10, 5, 66, 30))
	var close: Button = game.icon_btn("close", game.close_modal, self)
	put(close, Rect2(W - 46, 5, 36, 30))
	close.accessibility_name = "닫기"
	newer = game.menu_btn("최근", true, turn.bind(-1), self)
	put(newer, Rect2(X, 223, 60, 28))
	older = game.menu_btn("이전", true, turn.bind(1), self)
	put(older, Rect2(W - 74, 223, 60, 28))
	again = game.menu_btn("다시 시도", false, retry, self)
	put(again, Rect2(X + RW / 2 - 60, 146, 120, 36))
	var trophy := Trophy.new()
	add_child(trophy)
	trophy.setup(Rect2(37, 45, 100, 76), true)
	fx.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fx)
	fx.draw.connect(draw_fx)
	rank.changed.connect(update)
	rank.load_hall()
	update()

func retry() -> void:
	rank.load_hall()
	update()

func update() -> void:
	list = rank.champions()
	own = rank.history()
	again.visible = rank.hall_state == "error" and list.is_empty()
	turn(0)

func put(b: Button, r: Rect2) -> void:
	b.custom_minimum_size = r.size
	b.position = r.position
	b.size = r.size

func turn(step: int) -> void:
	page = clampi(page + step, 0, maxi(0, (list.size() - 1) / PAGE))
	newer.visible = page > 0
	older.visible = (page + 1) * PAGE < list.size()
	queue_redraw()

func cell(x: int, y: int, w: int, s: String, col: String, side := HORIZONTAL_ALIGNMENT_LEFT, fs := 12) -> void:
	draw_string(font, Vector2(x, y), tr(s), side, w, fs, Color(col))

static func crown(c: CanvasItem, x: int, y: int) -> void:
	for j in CROWN.size():
		for i in CROWN[j].length():
			if CROWN[j][i] != ".": c.draw_rect(Rect2(x + i, y + j, 1, 1), Color(INK_OF[CROWN[j][i]]))

# 우승한 사람의 이름: 왕관, 두 번부터 왕관 오른쪽 위에 횟수, 이름. y 는 글자 바닥 줄
# 긴 닉네임이 w 를 넘으면 글씨를 줄임
static func winner(c: CanvasItem, f: Font, x: int, y: int, w: int, text: String, wins: int, col: String) -> void:
	crown(c, x, y - 8)
	var gap := 19
	if wins > 1:
		var times := str(wins)
		var at := Vector2(x + 11, y - 4)
		c.draw_string_outline(f, at, times, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(INK_OF.o))
		c.draw_string(f, at, times, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fff4c9"))
		gap = maxi(gap, 13 + ceili(f.get_string_size(times, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x))
	var size := 12
	if gap + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w: size = 10
	c.draw_string(f, Vector2(x + gap, y), text, HORIZONTAL_ALIGNMENT_LEFT, w - gap, size, Color(col))

static func days(w: int, epoch: int) -> String:
	var a := Time.get_datetime_dict_from_unix_time(epoch + w * 604800 + 32400)
	var b := Time.get_datetime_dict_from_unix_time(epoch + w * 604800 + 32400 + 518400)
	return "%d.%d - %d.%d" % [a.month, a.day, b.month, b.day]

# 붉은 방의 배경. 가운데 3D 왕관은 trophy.gd
func display(x: int, y: int, w: int) -> void:
	bevel(x, y, w, 122, "1b1220", 3)
	for i in 5: box(x + 3, y + 3 + i * 15, w - 6, 15, ["2b1a33", "351d38", "45213a", "572638", "6b2d36"][i])
	var mid := x + w / 2
	for r in [34, 26, 18]:
		for i in range(-r, r + 1, 2):
			var dx := roundi(sqrt(r * r - i * i))
			box(mid - dx, clampi(y + 30 + i, y + 3, y + 76), dx * 2, 2, "ffb54718")
	for s in [-1, 1]:
		var fx: int = mid + s * 59
		box(fx - 9, y + 3, 18, 42, "6d2433")
		box(fx - 9, y + 3, 2, 42, "b0643a")
		box(fx + 7, y + 3, 2, 42, "b0643a")
		for i in 5: box(fx - 9 + i * 2, y + 45 + i * 2, 18 - i * 4, 2, "6d2433")
		crown(self, fx - 7, y + 18)
		box(mid + s * 45 - 2, y + 46, 4, 12, "2a1218")
		box(mid + s * 45 - 4, y + 43, 8, 3, "c57b3c")

# 살아 있는 부분: 횃불, 왕관 둘레의 반짝임. 1초에 8번만 다시 그림
func draw_fx() -> void:
	var mid := 87
	var beat := int(time * 8)
	for s in [-1, 1]:
		var x: int = mid + s * 45
		var n: int = (beat + s * 2 + 6) % 4
		fx.draw_rect(Rect2(x - 3, 79 - n % 2, 6, 7 + n % 2), Color("ff7b20"))
		fx.draw_rect(Rect2(x - 2 + n % 3, 75 - n % 3, 3, 6), Color("ff9a30"))
		fx.draw_rect(Rect2(x - 1, 78 + n % 2, 3, 7 - n % 2), Color("ffe05a"))
		fx.draw_rect(Rect2(x - 2 + (beat * 3 + s) % 5, 72 - beat % 5 * 3, 1, 1), Color("ffbf4c"))
	for i in 6:   # 열십자 반짝임
		var age := (beat + i * 5) % 30
		if age > 4: continue
		var turn: int = (beat + i * 5) / 30
		var p := Vector2(mid - 30 + (i * 23 + turn * 17) % 61, 54 + (i * 13 + turn * 11) % 34)
		var arm: int = [1, 2, 3, 2, 1][age]
		fx.draw_rect(Rect2(p.x - arm, p.y, arm * 2 + 1, 1), Color("fff3b1"))
		fx.draw_rect(Rect2(p.x, p.y - arm, 1, arm * 2 + 1), Color("fff3b1"))

func _process(delta: float) -> void:
	var was := int(time * 8)
	time += delta
	if int(time * 8) != was: fx.queue_redraw()

func _draw() -> void:
	Frame.frame(self)
	txt(W / 2, 26, "명예의 전당", "ffe6ae", 14)
	display(14, 42, 146)
	if list.is_empty():
		cell(14, 144, 146, "첫 우승자 자리" if rank.hall_state != "loading" else "불러오는 중", "ffe08a", HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var top: Dictionary = list[0]
		bevel(20, 120, 134, 38, "261b28", 3)
		cell(20, 135, 134, name_of(top), "ffe08a", HORIZONTAL_ALIGNMENT_CENTER, 14)
		cell(20, 151, 134, tr("%d주차 우승 · %d점") % [top.week + 1, top.score], "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
	# 내 이력
	bevel(14, 170, 146, 78, "261b28", 3)
	cell(14, 184, 146, "내 이력", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
	box(22, 189, 130, 1, "543743")
	var facts := [["우승", tr("%d번") % own.wins], ["최고 순위", "-" if own.best == 0 else (tr("%d위") if own.best <= rank.COUNT_MAX else tr("%d위 밖")) % mini(own.best, rank.COUNT_MAX)], ["참가", tr("%d주") % own.weeks]]
	for i in 3:
		cell(26, 204 + i * 17, 70, facts[i][0], "eadccd")
		cell(90, 204 + i * 17, 60, facts[i][1], "ffdc7c" if i == 0 else "fff1cc", HORIZONTAL_ALIGNMENT_RIGHT)
	# 주마다 한 줄
	if list.is_empty(): txt(X + RW / 2, 124 if again.visible else 134, {loading = "불러오는 중", error = "기록 불러오기 실패"}.get(rank.hall_state, "이번 주가 끝나면 첫 우승자 등록"), "fff0cd", 12)
	for i in mini(PAGE, list.size() - page * PAGE):
		row(TOP_Y + i * ROW, list[page * PAGE + i])
	if list.size() > PAGE: txt(X + RW / 2, 241, "%d / %d" % [page + 1, (list.size() - 1) / PAGE + 1], "d9b98f", 12)

func name_of(c: Dictionary) -> String:
	return game.account.shown_name(c)

func row(y: int, c: Dictionary) -> void:
	var mine: bool = c.uid == game.account.me.uid and c.uid != ""
	bevel(X, y, RW, ROW - 3, "8a5424" if mine else "38202a", 2)
	if not maps.has(c.week): maps[c.week] = weekly.board(c.week)
	if not weekly.newer(c.week): Art.map(self, Rect2(X + 7, y + 4, 42, 23), maps[c.week])
	cell(X + 58, y + 14, 60, tr("%d주차") % (c.week + 1), "ffe6ae")
	cell(X + 58, y + 27, 70, days(c.week, weekly.EPOCH), "e9c9a0" if mine else "a98b7a", HORIZONTAL_ALIGNMENT_LEFT, 10)
	winner(self, font, X + 122, y + 15, 106, name_of(c), c.wins, "fff4c9" if mine else "fff0cd")
	cell(X + 122, y + 28, 96, (tr("공동 1위 %d명") % c.both) if c.both > 1 else tr("%d명 중 1위") % c.players, "e9c9a0" if mine else "a98b7a", HORIZONTAL_ALIGNMENT_LEFT, 10)
	cell(X + 214, y + 21, 44, str(c.score), "ffd86d", HORIZONTAL_ALIGNMENT_RIGHT, 14)
	for k in 4: box(X + RW - 9 + k, y + 13 + k, 1, 7 - 2 * k, "d9a86a")

# 줄을 누르면 그 주의 순위와 맵이 열림
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.position.x < X: return
	var i := floori((e.position.y - TOP_Y) / ROW)
	if i < 0 or i >= mini(PAGE, list.size() - page * PAGE): return
	game.open_weekly(list[page * PAGE + i].week)
