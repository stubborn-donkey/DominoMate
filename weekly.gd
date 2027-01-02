# ===== 주간 대결 "위클리 메이트": 일주일에 맵 하나, 총점으로 겨루기 =====
# 판을 풀고 결과를 보여 주는 일은 메이트 아레나(arena.gd)의 "모두의 맵 풀기"를 그대로 써요.
# 여기서는 이번 주가 몇 주차인지, 그 주의 맵, 점수 계산, 내 기록, 놓다 만 배치를 맡아요.
# 맵은 weekly_feed.gd 가 인터넷에서 받아 오고, 못 받으면 앱에 든 weekly_maps.gd 를 씀. 월요일 오전 9시(한국)가 되면 다음 줄로 저절로 넘어감. 순위는 weekly_rank.gd.
extends Node

const Code = preload("res://arena_code.gd")
const Maps = preload("res://weekly_maps.gd")
const Feed = preload("res://weekly_feed.gd")
const PATH := "user://weekly.bin"
const EPOCH := 1798416000     # 1주차 시작: 2026-12-28 월요일 09:00 (한국). 서버 규칙(firebase/firestore.rules)에도 같은 값
const WEEK := 604800          # 일주일은 604800초
const BAG := {"n": 20, "big": 4, "split": 4, "n:fire": 4, "n:water": 4, "n:elec": 4}
const TILE := {"o": "hole", "#": "rock", "=": "wire", "~": "water", "^": "lava", "%": "wood", "s": "sw", "D": "door"}
const PIECE := {"p": "pawn", "b": "bishop", "n": "knight", "r": "rook", "k": "knight", "i": "rook"}

# 총점 = 부순 말 × 10 + 전멸 보너스 80 - 쓴 도미노 감점 (0점 아래로는 안 내려감). 말과 전멸은 도전 모드와 같은 값
# 가방을 다 쓴 감점은 112. 말을 하나만 남긴 사람도 감점이 22를 넘어서(8주치 맵은 29 이상), 전멸하면 언제나 더 높음
const KILL := 10
const CLEAR := 80
const UNIT := 1      # 저장에 적는 점수 단위. 12-30 첫날의 저장(말 하나 100점)에는 없음

const LOOP := 8      # 그 주의 맵이 어디에도 없을 때 다시 돌려 쓰는 맵 수. 바꾸면 사람마다 맵이 달라지니 그대로 둘 것

signal changed       # 맵 파일을 새로 받아 이번 주나 지난주 맵이 바뀌었을 수 있음
static var feed := []        # 인터넷에서 받은 맵 목록 (0 = 1주차)
var feed_at := -Feed.FRESH_MSEC   # 이번 실행에서 마지막으로 받은 때
var pulling := false
static var shift := 0         # 검사에서 날짜를 옮겨 볼 때만 씀 (초)
var arena
var week := 0        # best 와 layout 이 몇 주차 것인지 (0 = 1주차)
var best := 0        # 내 가장 높은 총점 (0 = 아직)
var record := {}     # 그때의 {kills, count, sol 배치}. 순위에 올릴 때 씀
var map_id := ""     # best 와 layout 이 어느 맵 것인지
var drafts := {}     # 코드로 미리 해 보는 맵에 놓던 배치 {맵 이름: 배치}
var layout := []     # 마지막으로 놓아 둔 배치. 나갔다 와도 이어서 고침
var sent := {}       # 순위에 올라간 내 줄 {week, uid, name, score, kills, count}
var quiet := 0       # 로그아웃할 때의 점수: 이보다 높아야 새 계정으로 올림
var wait := 0.0

static func now() -> int:
	return int(Time.get_unix_time_from_system()) + shift

static func this_week() -> int:
	return maxi(0, floori(float(now() - EPOCH) / WEEK))

static func left() -> int:
	return EPOCH + (this_week() + 1) * WEEK - now()

# 그 주의 맵: 받은 파일 → 앱에 든 목록 → 둘 다 없으면 1~8주차 맵을 다시 돌림
static func info(w: int) -> Dictionary:
	if w >= 0 and w < feed.size(): return feed[w]
	return Maps.MAPS[w if w >= 0 and w < Maps.MAPS.size() else posmod(w, LOOP)]

# 이 앱으로는 풀 수 없는 새 규칙의 맵인가
static func newer(w: int) -> bool:
	return info(w).has("newer")

# 이번 주 맵이 모두와 같은 맵이 확실한가. 아니면 풀 수는 있어도 순위에는 안 올림
func sure() -> bool:
	return week < maxi(feed.size(), Maps.MAPS.size()) or feed_at >= 0

# 맵 파일 받기. 창을 열 때 부르고, 다 받으면 changed 로 알림
func pull() -> void:
	if pulling or arena.game.test_session or (feed_at >= 0 and Time.get_ticks_msec() - feed_at < Feed.FRESH_MSEC): return
	pulling = true
	var text: String = await fetch(Feed.URL)
	pulling = false
	if take(text):
		arena.game.SafeFile.write(Feed.PATH, text.to_utf8_buffer(), true)

func fetch(url: String) -> String:
	var http := HTTPRequest.new()
	http.timeout = 12.0
	http.accept_gzip = false   # 웹에서는 브라우저가 이미 압축을 풀어 줌
	http.body_size_limit = 1000000
	add_child(http)
	var text := ""
	if http.request(url) == OK:
		var done: Array = await http.request_completed
		if done[0] == HTTPRequest.RESULT_SUCCESS and done[1] == 200: text = done[3].get_string_from_utf8()
	http.queue_free()
	return text

func take(text: String) -> bool:
	var got := Feed.parse(text, "".join(TILE.keys() + PIECE.keys()))
	if got.is_empty(): return false
	feed = got
	feed_at = Time.get_ticks_msec()
	roll()
	changed.emit()
	return true

static func score(killed: int, foes: int, placed: Array) -> int:
	return maxi(0, killed * KILL + (CLEAR if killed == foes else 0) - total(placed))

# 도미노 하나의 감점: 1칸 2, 2칸·갈래 3, 속성 4
static func cost(p: Dictionary) -> int:
	return 4 if p.el != "" else (2 if p.k == "n" else 3)

static func total(placed: Array) -> int:
	return placed.reduce(func(sum, q): return sum + cost(Code.kind_of(q.i)), 0)

static func board(w: int) -> Dictionary:
	var m := info(w)
	var d := Code.blank("boss", m.rows[0].length(), m.rows.size())
	d.name = Rules.tl("위클리 메이트 %d주차") % (w + 1)
	var spots := func(text: String) -> Dictionary:   # "x,y,값 ..." → {칸 번호: 값}
		var out := {}
		for e in text.split(" ", false):
			var p: PackedStringArray = e.split(",")
			out[int(p[1]) * int(d.W) + int(p[0])] = p[2]
		return out
	var els: Dictionary = spots.call(m.elements)
	var under: Dictionary = spots.call(m.under)
	for y in d.H:
		for x in d.W:
			var c: String = m.rows[y][x]
			var k: int = y * d.W + x
			if TILE.has(c): d.tiles[k] = Code.TILES.find(TILE[c])
			elif c == "P": d.things[k] = {t = "push"}
			elif c == "O": d.things[k] = {t = "ball"}
			elif PIECE.has(c):
				d.things[k] = {t = "piece", pc = PIECE[c], el = els.get(k, ""), hp = 2 if c in "ki" else 1}
				d.tiles[k] = Code.TILES.find(under.get(k, "f"))
	for kind in BAG:
		var p: PackedStringArray = kind.split(":")
		d.bag[Code.kind_index(p[0], p[1] if p.size() > 1 else "")] = BAG[kind]
	return d

# ----- 저장 -----
func setup(a) -> void:
	arena = a
	week = this_week()
	map_id = info(week).id
	if arena.game.test_session: return
	var kept: Dictionary = arena.game.SafeFile.read(Feed.PATH)
	if kept.ok: feed = Feed.parse(kept.body.get_string_from_utf8(), "".join(TILE.keys() + PIECE.keys()))
	map_id = info(week).id
	var r: Dictionary = arena.game.SafeFile.read(PATH)
	var saved = bytes_to_var(r.body) if r.ok else null
	if saved is Dictionary: restore(saved)

func restore(saved: Dictionary) -> void:
	if saved.has("week"):
		for k in ["week", "best", "record", "layout", "sent", "quiet", "drafts"]: set(k, saved.get(k, get(k)))
		map_id = saved.get("map", Maps.MAPS[posmod(week, LOOP)].id)
		if not saved.has("unit"): rescore()
	elif saved.get("id") == "weekly_test_" + info(0).id:
		# 시험 맵 때의 기록에는 최고 점수의 배치가 없어서, 마지막에 놓아 둔 배치로 다시 계산함
		week = 0
		map_id = Maps.MAPS[0].id
		layout = saved.get("layout", [])
		judge(layout)
	roll()

# 첫날의 저장: 최고 기록의 배치로 총점을 새 단위로 다시 셈. 순위에 올린 줄도 새 단위로 다시 올리게 됨
func rescore() -> void:
	var held: bool = quiet > 0 and quiet >= best
	best = 0
	sent = {}
	if not record.is_empty():
		best = score(record.kills, board(week).things.values().filter(func(x): return x.t == "piece").size(), record.sol)
	quiet = best if held else 0

func save() -> void:
	if not arena.game.test_session:
		arena.game.SafeFile.write(PATH, var_to_bytes({week = week, best = best, record = record, layout = layout, sent = sent, quiet = quiet, unit = UNIT, map = map_id, drafts = drafts}), true)

# 배치를 화면 없이 밀어 보고 기록에 넣음
func judge(placed: Array) -> void:
	var d := board(week)
	var alive := Code.left_after(d, placed)
	if alive < 0: return
	var foes: int = d.things.values().filter(func(x): return x.t == "piece").size()
	scored(foes - alive, foes, placed)

# 월요일 9시가 지났거나 이번 주 맵이 바뀌었으면 새로 시작
func roll() -> void:
	if week == this_week() and map_id == info(week).id: return
	week = this_week()
	map_id = info(week).id
	sent = {}
	best = 0
	record = {}
	layout = []
	quiet = 0
	save()

# 로그아웃: 이 기기의 기록은 남고, 순위에는 더 높은 점수를 내야 다시 올라감
func sign_out() -> void:
	quiet = best
	sent = {}
	save()

# ----- 풀기 -----
# 아레나가 쓰는 맵 한 줄의 모양. past = 끝난 주의 맵이라 기록이 남지 않음
func entry(w: int, past := false) -> Dictionary:
	var m := info(w)
	return {id = "weekly_" + m.id, weekly = true, week = w, past = past, uid = "", got = true, best = 0 if past else best, par = m.par, count = m.count, map = board(w)}

func active() -> bool:
	return arena.playing.get("weekly", false) and not arena.playing.past and current(arena.playing) and arena.game.mode == "arena" and arena.game.screen == ""

# 풀고 있는 맵이 지금 이 주의 맵인가
func current(e: Dictionary) -> bool:
	return e.week == week and e.id == "weekly_" + map_id

func play() -> void:
	roll()
	if newer(week): return
	open(entry(week), layout)

func open(e: Dictionary, placed: Array) -> void:
	arena.game.close_modal()
	arena.playing = e
	arena.game.go(func():
		arena.start(false)
		arena.put_back(placed)
		arena.game.ui(), "piece")

# ----- 미리 해 보기: 아레나의 "코드 입력"에 "위클리 3" 이라고 쓰면 3주차 맵이 열림. 기록은 안 남음 -----
# 만드는 사람이 난이도를 보려는 것이라, 게임 주인의 계정이나 개발자 모드에서만 됨
static func is_week_code(text: String) -> bool:
	return RegEx.create_from_string("^\\s*(?i:위클리|weekly)[\\s-]*[0-9]{1,3}\\s*(정답)?\\s*$").search(text) != null

func ahead(text: String) -> int:
	if not arena.game.is_dev(): return -1
	var m := RegEx.create_from_string("^\\s*(?i:위클리|weekly)[\\s-]*([0-9]{1,3})\\s*$").search(text)
	var w := int(m.get_string(1)) - 1 if m else -1
	return w if w < maxi(feed.size(), Maps.MAPS.size()) and not newer(w) else -1

func practice(w: int) -> void:
	var e := entry(w, true)
	e.trial = true
	open(e, drafts.get(e.id, []))

# 이번 판의 총점을 돌려주고, 최고 기록이면 남김
func scored(kills: int, foes: int, placed: Array) -> int:
	var points := score(kills, foes, placed)
	if points > best:
		best = points
		record = {kills = kills, count = placed.size(), sol = placed.duplicate(true)}
		save()
	return points

# 놓은 배치를 1초마다 보고, 달라졌으면 저장. 웹은 창이 갑자기 닫혀도 알려 주지 않아서 미리 해 둠
func _process(delta: float) -> void:
	wait += delta
	if wait < 1.0: return
	wait = 0.0
	keep()

func keep() -> void:
	if arena.playing.has("answer"): return
	if arena.playing.has("trial") and arena.game.mode == "arena" and arena.game.screen == "" and arena.game.phase == "place":
		var now_placed: Array = arena.placed_now(arena.game.map)
		if now_placed != drafts.get(arena.playing.id, []):
			drafts[arena.playing.id] = now_placed
			save()
		return
	if not active() or arena.game.phase != "place": return
	var placed: Array = arena.placed_now(arena.game.map)
	if placed != layout:
		layout = placed
		save()

# 소유자 전용: 컴퓨터가 찾은 정답 보기. 정말 전멸하고 점수가 맞는지 다시 확인한 뒤에 보여 준다.
var reading_answer := false

static func checked_answer(w: int, data: Dictionary) -> Array:
	if w < 0 or w >= maxi(feed.size(), Maps.MAPS.size()) or newer(w): return []
	var m := info(w)
	if data.get("mapId") != m.id or data.get("score") != m.par: return []
	var text = data.get("sol")
	if not text is String or text.length() >= 600: return []
	var placed := preload("res://weekly_rank.gd").unpack(text)
	if placed.size() != m.count or not Code.wins(board(w), placed): return []
	var foes := Code.count_things(board(w), "piece")
	return placed if score(foes, foes, placed) == m.par else []

func show_answer(w: int) -> void:
	var g = arena.game
	var user = g.account
	if reading_answer or not user.is_owner or g.test_session: return
	reading_answer = true
	var m := info(w)   # 정답은 맵을 만들 때 events 에 함께 넣어 둠. events 는 규칙상 주인만 읽음
	var r: Dictionary = await user.authed(user.docs() + "/events/weekly_answer_%s_%d" % [m.id, m.par], HTTPClient.METHOD_GET)
	reading_answer = false
	if not user.is_owner or g.screen != "arena" or g.tr_t0 >= 0: return
	if r.code != 200 or not r.data is Dictionary:
		g.say("등록된 풀이 없음" if r.code == 404 else "풀이 조회 실패")
		return
	var placed := checked_answer(w, user.values(r.data.get("fields", {})))
	if placed.is_empty():
		g.say("맵과 풀이가 일치하지 않음")
		return
	var e := entry(w, true)
	e.trial = true
	e.answer = true
	open(e, placed)
