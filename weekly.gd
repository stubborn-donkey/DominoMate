# ===== 주간 대결 "위클리 메이트": 일주일에 맵 하나, 총점으로 겨루기 =====
# 판을 풀고 결과를 보여 주는 일은 메이트 아레나(arena.gd)의 "모두의 맵 풀기"를 그대로 써요.
# 여기서는 이번 주가 몇 주차인지, 그 주의 맵, 점수 계산, 내 기록, 놓다 만 배치를 맡아요.
# 맵은 weekly_maps.gd 에 미리 적어 두고, 월요일 오전 9시(한국)가 되면 다음 줄로 저절로 넘어감. 순위는 weekly_rank.gd.
extends Node

const Code = preload("res://arena_code.gd")
const Maps = preload("res://weekly_maps.gd")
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

static var shift := 0         # 검사에서 날짜를 옮겨 볼 때만 씀 (초)
var arena
var week := 0        # best 와 layout 이 몇 주차 것인지 (0 = 1주차)
var best := 0        # 내 가장 높은 총점 (0 = 아직)
var record := {}     # 그때의 {kills, count, sol 배치}. 순위에 올릴 때 씀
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

# 그 주의 맵. 적어 둔 맵이 다 떨어지면 처음부터 다시 씀
static func info(w: int) -> Dictionary:
	return Maps.MAPS[posmod(w, Maps.MAPS.size())]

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
	if arena.game.test_session: return
	var r: Dictionary = arena.game.SafeFile.read(PATH)
	var saved = bytes_to_var(r.body) if r.ok else null
	if saved is Dictionary: restore(saved)

func restore(saved: Dictionary) -> void:
	if saved.has("week"):
		for k in ["week", "best", "record", "layout", "sent", "quiet"]: set(k, saved.get(k, get(k)))
		if not saved.has("unit"): rescore()
	elif saved.get("id") == "weekly_test_" + info(0).id:
		# 시험 맵 때의 기록에는 최고 점수의 배치가 없어서, 마지막에 놓아 둔 배치로 다시 계산함
		week = 0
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
		arena.game.SafeFile.write(PATH, var_to_bytes({week = week, best = best, record = record, layout = layout, sent = sent, quiet = quiet, unit = UNIT}), true)

# 배치를 화면 없이 밀어 보고 기록에 넣음
func judge(placed: Array) -> void:
	var d := board(week)
	var alive := Code.left_after(d, placed)
	if alive < 0: return
	var foes: int = d.things.values().filter(func(x): return x.t == "piece").size()
	scored(foes - alive, foes, placed)

# 월요일 9시가 지났으면 새 주로 넘어감
func roll() -> void:
	if week == this_week(): return
	week = this_week()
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
	return arena.playing.get("weekly", false) and not arena.playing.past and arena.playing.week == week and arena.game.mode == "arena" and arena.game.screen == ""

func play() -> void:
	roll()
	open(entry(week), layout)

func open(e: Dictionary, placed: Array) -> void:
	arena.game.close_modal()
	arena.playing = e
	arena.game.go(func():
		arena.start(false)
		arena.put_back(placed)
		arena.game.ui())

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
	if not active() or arena.game.phase != "place": return
	var placed: Array = arena.placed_now(arena.game.map)
	if placed != layout:
		layout = placed
		save()
