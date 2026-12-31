# 위클리 메이트 창: 왼쪽 = 그 주 맵과 내 기록, 오른쪽 = 순위 (자료는 weekly_rank.gd)
# 순서: 총점(weekly.gd 의 score)이 높은 쪽, 같으면 공동 순위
extends "res://popup_panel.gd"

const Art = preload("res://arena_art.gd")
const Hall = preload("res://hall_panel.gd")
const W := 456
const H := 260
const X := 170        # 순위표 왼쪽 끝
const RW := W - X - 14
const TOP_Y := 58
const ROW := 15
const MEDAL := ["ffd457", "d5dbe6", "e39a5c"]
var game
var rank
var weekly
var week := 0         # 보고 있는 주차
var over := false     # 끝난 주인지
var info := {}        # 화면에 그릴 자료 (update 가 채움)
var keys: Array
var again: Button
var flip: Button
var go_btn: Button
var asking := false   # 1위 배치를 받는 중
var won := {}         # 번호 → 우승 횟수
var second := 0.0

func present(g, first := -1) -> void:
	game = g
	rank = g.weekly_rank
	weekly = g.arena.weekly
	font = game.font_bold
	keys = game.arena.editor.keys
	custom_minimum_size = Vector2(W, H)
	texture_filter = TEXTURE_FILTER_NEAREST
	flip = game.menu_btn("명예의 전당", true, game.open_hall, self)
	put(flip, Rect2(10, 5, 86, 30))
	var close: Button = game.icon_btn("close", game.close_modal, self)
	put(close, Rect2(W - 46, 5, 36, 30))
	close.accessibility_name = "닫기"
	go_btn = game.menu_btn("플레이", false, start, self)
	put(go_btn, Rect2(14, 212, 146, 36))
	again = game.menu_btn("다시 시도", false, rank.refresh, self)
	put(again, Rect2(X + RW / 2 - 60, 146, 120, 36))
	mouse_filter = MOUSE_FILTER_STOP
	rank.changed.connect(update)
	rank.load_hall()   # 이름 옆 왕관과 우승 알림
	weekly.changed.connect(renew)
	show_week(first if first >= 0 else weekly.this_week())

func show_week(w: int) -> void:
	week = w
	over = w < weekly.this_week()
	info = {map = weekly.board(w), best = weekly.info(w).par}
	info.foes = info.map.things.values().filter(func(x): return x.t == "piece").size()
	rank.show_week(w)
	update()

# 맵 파일을 새로 받음: 보던 주를 새 맵으로 다시 그림
func renew() -> void:
	if not asking: show_week(week if over else weekly.this_week())

func update() -> void:
	var win: Dictionary = {} if asking or over else rank.new_win()
	if not win.is_empty():
		game.open_win.call_deferred(win)
		return
	won = rank.wins()
	var t: Dictionary = rank.table() if rank.shown == week else {rows = [], players = 0, me = {}}
	info.rows = t.rows
	info.players = t.players
	info.me = t.me
	if not over and weekly.best > 0 and (info.me.is_empty() or info.me.score < weekly.best):
		# 아직 순위에 안 올라간 이 기기의 기록 (인터넷이 없을 때 등)
		info.me = {place = 0, name = game.account.me.name, score = weekly.best, kills = weekly.record.kills, count = weekly.record.count}
	again.visible = rank.state == "error"
	go_btn.text = "플레이" if not over else ("불러오는 중" if asking else ("1위 배치 보기" if not info.rows.is_empty() else "맵 보기"))
	go_btn.visible = not weekly.newer(week)
	queue_redraw()

# 남은 시간을 1초마다 고쳐 그림. 창을 켜 둔 채 월요일 9시가 되면 새 주로 바뀜
func _process(delta: float) -> void:
	second += delta
	if second < 1.0: return
	second = 0.0
	if not over and week != weekly.this_week():
		weekly.roll()
		show_week(weekly.this_week())
	queue_redraw()

# 순위 줄을 누르면 그 사람을 신고하거나 차단
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or rank.state != "ok" or asking: return
	var i := floori((e.position.y - TOP_Y) / ROW)
	if e.position.x < X or i < 0 or i >= info.rows.size() or info.rows[i].uid == game.account.me.uid: return
	game.about_user(info.rows[i], game.open_weekly)

func start() -> void:
	if asking: return
	if over: watch()
	elif weekly.best > 0 or not weekly.layout.is_empty(): weekly.play()
	else: game.show_modal("점수 계산", "부순 말 하나 +10 · 전멸 +80\n도미노 -2 · 2칸과 갈래 -3 · 속성 -4\n못 깨도 총점이 순위에 남음", [["플레이", weekly.play], ["취소", game.open_weekly]])

# 끝난 주의 맵에 1위의 배치를 놓고 시작. 밀어 보거나 고쳐 볼 수 있고 기록에는 안 남음
func watch() -> void:
	var placed := []
	if not info.rows.is_empty():
		asking = true
		update()
		placed = await rank.layout_of(week, info.rows[0].uid)
		if not is_inside_tree() or is_queued_for_deletion(): return
		asking = false
		update()
	weekly.open(weekly.entry(week, true), placed)

func put(b: Button, r: Rect2) -> void:
	b.custom_minimum_size = r.size
	b.position = r.position
	b.size = r.size

func cell(x: int, y: int, w: int, s: String, col: String, side := HORIZONTAL_ALIGNMENT_CENTER, fs := 12) -> void:
	draw_string(font, Vector2(x, y), tr(s), side, w, fs, Color(col))

static func comma(n: int) -> String:
	return str(n) if n < 1000 else "%d,%03d" % [n / 1000, n % 1000]

static func left_text(sec: int, t: Callable) -> String:
	if sec >= 86400: return t.call("%d일 %d시간 남음") % [sec / 86400, sec / 3600 % 24]
	return t.call("%d시간 %d분 남음") % [sec / 3600, sec / 60 % 60]

func line(y: int, row: Dictionary) -> void:
	var own: bool = row == info.me
	if own: box(X, y - 11, RW, ROW - 1, "8a5424")
	var col := "fff4c9" if own else "eadccd"
	cell(X + 2, y, 34, str(row.place) if row.place > 0 else "-", MEDAL[row.place - 1] if row.place in [1, 2, 3] else col)
	var wins: int = won.get(row.get("uid", ""), 0)
	if wins > 0: Hall.winner(self, font, X + 36, y, 102, game.account.shown_name(row), wins, col)
	else: cell(X + 40, y, 100, game.account.shown_name(row), col, HORIZONTAL_ALIGNMENT_LEFT)
	var all: bool = row.kills == info.foes
	cell(X + 138, y, 50, "전멸" if all else "%d/%d" % [row.kills, info.foes], "97f2cd" if all else col)
	cell(X + 190, y, 40, str(row.count), col)
	cell(X + 230, y, 36, comma(row.score), "ffd86d" if own else "f3c65c", HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	Frame.frame(self)
	txt(W / 2, 26, tr("위클리 메이트 %d주차") % (week + 1), "ffe6ae", 14)
	# 왼쪽: 맵, 남은 시간, 내 기록
	bevel(14, 42, 146, 92, "12292e", 3)
	if weekly.newer(week): cell(14, 84, 146, "새 규칙의 맵", "fff0cd")
	else: Art.map(self, Rect2(20, 47, 134, 66), info.map, keys)
	cell(14, 128, 146, tr("%d명 참가") % info.players if over else left_text(weekly.left(), tr), "97f2cd", HORIZONTAL_ALIGNMENT_CENTER, 11)
	bevel(14, 138, 146, 68, "261b28", 3)
	if weekly.newer(week): cell(14, 234, 146, "게임 업데이트 필요", "ffdc7c")
	if info.me.is_empty():
		cell(14, 160, 146, "아직 내 기록 없음", "d9b98f")
		if rank.state == "ok": cell(14, 184, 146, tr("%d명 참가") % info.players, "d9b98f")
	else:
		cell(16, 155, 71, "내 기록", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		cell(87, 155, 71, "컴퓨터", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, 11)
		box(87, 144, 1, 36, "543743")
		cell(16, 176, 71, comma(info.me.score), "ffdc7c", HORIZONTAL_ALIGNMENT_CENTER, 18)
		cell(87, 176, 71, comma(info.best), "fff1cc", HORIZONTAL_ALIGNMENT_CENTER, 18)
		bevel(20, 183, 134, 18, "19443e")
		var spot: String = tr("순위에 아직 안 올라감")
		if info.me.place > rank.COUNT_MAX: spot = tr("%d위 밖") % rank.COUNT_MAX
		elif info.me.place > 0: spot = tr("상위 %d%%") % maxi(1, ceili(100.0 * info.me.place / maxi(info.players, info.me.place)))
		elif rank.state == "loading": spot = tr("순위 불러오는 중")
		cell(20, 196, 134, spot, "97f2cd", HORIZONTAL_ALIGNMENT_CENTER, 12 if info.me.place > 0 else 10)
	# 오른쪽: 순위표
	box(X, 40, RW, 16, "54301f")
	var fs := 11 if TranslationServer.get_locale().begins_with("ko") else 9   # 영어는 칸 이름이 길어 서로 붙음
	cell(X + 2, 52, 34, "순위", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, fs)
	cell(X + 40, 52, 98, "닉네임 (신고)", "d9b98f", HORIZONTAL_ALIGNMENT_LEFT, fs)
	cell(X + 138, 52, 50, "부순 말", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, fs)
	cell(X + 184, 52, 52, "도미노", "d9b98f", HORIZONTAL_ALIGNMENT_CENTER, fs)
	cell(X + 230, 52, 36, "총점", "d9b98f", HORIZONTAL_ALIGNMENT_RIGHT, fs)
	if rank.state != "ok" and info.rows.is_empty() or rank.state == "error":
		txt(X + RW / 2, 124, "순위 불러오기 실패" if rank.state == "error" else "순위 불러오는 중", "fff0cd", 12)
		return
	if info.rows.is_empty(): txt(X + RW / 2, 130, "아직 등록된 기록 없음", "fff0cd", 12)
	for i in info.rows.size():
		if i % 2: box(X, TOP_Y + i * ROW, RW, ROW - 1, "38202a")
		line(TOP_Y + 11 + i * ROW, info.rows[i])
	if info.me.is_empty() or info.rows.has(info.me): return
	for i in 3: box(X + RW / 2 - 9 + i * 8, TOP_Y + info.rows.size() * ROW + 6, 2, 2, "d9b98f")
	line(TOP_Y + info.rows.size() * ROW + 26, info.me)
