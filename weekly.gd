# ===== 주간 대결 시험 맵: 난이도를 알아보려고 순위 없이 맵 하나만 넣어 둔 것 =====
# 판을 풀고 결과를 보여 주는 일은 메이트 아레나(arena.gd)의 "모두의 맵 풀기"를 그대로 써요.
# 여기서는 맵 자료, 내 기록, 놓다 만 배치를 맡아요. 맵은 tests/weekly_big.gd 로 찾은 것 (씨앗 126432).
extends Node

const Code = preload("res://arena_code.gd")
const PATH := "user://weekly.bin"
const ID := "weekly_test_126432"
const PAR := 4020       # 컴퓨터가 찾은 가장 높은 총점: 말 34개 3400 + 전멸 800 - 도미노 180 (증명된 최고는 아님)
const PAR_COUNT := 13   # 그 풀이의 도미노 수
const BAG := {"n": 20, "big": 4, "split": 4, "n:fire": 4, "n:water": 4, "n:elec": 4}
# P 시작 칸, O 구슬, s 버튼, D 문, p 폰, b 비숍, n 나이트, r 룩, k 체력 2 나이트, i 체력 2 룩
# o 구멍, # 바위, = 전선, ~ 물, ^ 용암, % 장작
const ROWS := [
	"===.pp....p....p#...",
	"=..=.%..~..p..Pk=n=n",
	"%.==n%.......kp=...=",
	"%.b....pp.rb....#b..",
	"..i..P~...=n...%.%%.",
	"%%..#O...nb=.D.%.p..",
	"..p...bb..n.p.....o.",
	"#^p..k.nb...~.#=====",
	".^.b=O...s..D.====.=",
	"..===.p.p~#....o....",
]
const UNDER := {Vector2i(10, 5): "wire", Vector2i(19, 1): "wire", Vector2i(15, 1): "wire"}   # 말이 서 있는 칸의 지형
const ELEMENTS := "4,2,elec 2,3,water 2,6,water 2,7,water 10,5,fire 17,3,elec 17,5,elec 9,5,water 7,6,fire 8,7,fire 17,1,fire 14,2,water 6,6,fire 7,7,water 15,0,fire 6,9,water 8,9,water 3,8,water 10,0,fire 10,3,fire 8,3,water 12,6,fire 2,4,elec 15,1,water 13,2,water 5,7,water"
const TILE := {"o": "hole", "#": "rock", "=": "wire", "~": "water", "^": "lava", "%": "wood", "s": "sw", "D": "door"}
const PIECE := {"p": "pawn", "b": "bishop", "n": "knight", "r": "rook", "k": "knight", "i": "rook"}

var arena
var best := 0        # 내 가장 높은 총점 (0 = 아직)
var layout := []     # 마지막으로 놓아 둔 배치. 나갔다 와도 이어서 고침
var wait := 0.0

# 총점 = 부순 말 × 100 + 전멸 보너스 800 - 쓴 도미노 감점 (0점 아래로는 안 내려감)
# 가방을 다 써도 감점이 560이라, 전멸하면 언제나 못 깬 사람보다 높음 (이 조건에는 455점이면 충분하고, 800은 도전 모드와 맞춘 값)
const KILL := 100
const CLEAR := 800

static func score(killed: int, foes: int, placed: Array) -> int:
	return maxi(0, killed * KILL + (CLEAR if killed == foes else 0) - total(placed))

# 도미노 하나의 감점: 1칸 10, 2칸·갈래 15, 속성 20
static func cost(p: Dictionary) -> int:
	return 20 if p.el != "" else (10 if p.k == "n" else 15)

static func total(placed: Array) -> int:
	return placed.reduce(func(sum, q): return sum + cost(Code.kind_of(q.i)), 0)

func setup(a) -> void:
	arena = a
	if arena.game.test_session: return
	var r: Dictionary = arena.game.SafeFile.read(PATH)
	var saved = bytes_to_var(r.body) if r.ok else null
	if saved is Dictionary and saved.get("id") == ID:
		# v0.1.75 까지는 전멸했을 때의 도미노 값(낮을수록 좋음)을 저장했음 → 총점으로 바꿈
		best = saved.get("score", 4200 - saved.best if saved.get("best", 0) > 0 else 0)
		layout = saved.layout

func save() -> void:
	if not arena.game.test_session:
		arena.game.SafeFile.write(PATH, var_to_bytes({id = ID, score = best, layout = layout}), true)

static func board() -> Dictionary:
	var d := Code.blank("boss", ROWS[0].length(), ROWS.size())
	d.name = Rules.tl("시험 맵")
	var els := {}
	for e in ELEMENTS.split(" "):
		var p: PackedStringArray = e.split(",")
		els[int(p[1]) * int(d.W) + int(p[0])] = p[2]
	for y in d.H:
		for x in d.W:
			var c: String = ROWS[y][x]
			var k: int = y * d.W + x
			if TILE.has(c): d.tiles[k] = Code.TILES.find(TILE[c])
			elif c == "P": d.things[k] = {t = "push"}
			elif c == "O": d.things[k] = {t = "ball"}
			elif PIECE.has(c):
				d.things[k] = {t = "piece", pc = PIECE[c], el = els.get(k, ""), hp = 2 if c in "ki" else 1}
				d.tiles[k] = Code.TILES.find(UNDER.get(Vector2i(x, y), "f"))
	for kind in BAG:
		var p: PackedStringArray = kind.split(":")
		d.bag[Code.kind_index(p[0], p[1] if p.size() > 1 else "")] = BAG[kind]
	return d

# 아레나가 쓰는 맵 한 줄의 모양
func entry() -> Dictionary:
	return {id = ID, weekly = true, uid = "", got = true, best = best, par = PAR, map = board()}

func active() -> bool:
	return arena.playing.get("weekly", false) and arena.game.mode == "arena" and arena.game.screen == ""

func play() -> void:
	arena.game.close_modal()
	arena.playing = entry()
	arena.game.go(func():
		arena.start(false)
		arena.put_back(layout)
		arena.game.ui())

func scored(points: int) -> void:
	best = maxi(best, points)
	save()

# 놓은 배치를 1초마다 보고, 달라졌으면 저장. 웹은 창이 갑자기 닫혀도 알려 주지 않아서 미리 해 둠
func _process(delta: float) -> void:
	wait += delta
	if wait < 1.0: return
	wait = 0.0
	keep()

func keep() -> void:
	if not active() or arena.game.phase != "place": return
	var now: Array = arena.placed_now(arena.game.map)
	if now != layout:
		layout = now
		save()
