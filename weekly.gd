# ===== 주간 대결 시험 맵: 난이도를 알아보려고 순위 없이 맵 하나만 넣어 둔 것 =====
# 판을 풀고 결과를 보여 주는 일은 메이트 아레나(arena.gd)의 "모두의 맵 풀기"를 그대로 써요.
# 여기서는 맵 자료, 내 기록, 놓다 만 배치를 맡아요. 맵은 tests/weekly_mine.gd 로 찾은 것 (씨앗 50029).
extends Node

const Code = preload("res://arena_code.gd")
const PATH := "user://weekly.bin"
const ID := "weekly_test_50029"
const PAR := 8     # 컴퓨터가 찾은 가장 적은 도미노 수 (증명된 최소는 아님)
const BAG := {"n": 16, "big": 3, "split": 3, "n:fire": 3, "n:water": 3, "n:elec": 3}
# P 시작 칸, p 폰, b 비숍, n 나이트, r 룩, k 체력 2 물 나이트 / o 구멍, # 바위, = 전선, ~ 물, ^ 용암, % 장작
const ROWS := [
	"...=.p...rpb....",
	"..==..o^~....n%%",
	".k=.o...^..p...%",
	".....P....p....%",
	"..........b%pb..",
	"....%%...n.%.^.%",
	".....%%....P.r.%",
	"............bp.%",
	".#....p.~...p...",
	".o....b#..#.p...",
]
const ELEMENTS := "12,7,elec 12,8,water 12,9,elec 13,6,water 12,4,elec 10,4,elec 9,5,elec 13,1,elec 6,8,elec 11,0,elec 11,2,water 6,9,water 10,0,water 10,3,water 9,0,elec 1,2,water"
const TILE := {"o": "hole", "#": "rock", "=": "wire", "~": "water", "^": "lava", "%": "wood"}
const PIECE := {"p": "pawn", "b": "bishop", "n": "knight", "r": "rook", "k": "knight"}

var arena
var best := 0        # 내 가장 적은 도미노 수 (0 = 아직)
var layout := []     # 마지막으로 놓아 둔 배치. 나갔다 와도 이어서 고침
var wait := 0.0

func setup(a) -> void:
	arena = a
	if arena.game.test_session: return
	var r: Dictionary = arena.game.SafeFile.read(PATH)
	var saved = bytes_to_var(r.body) if r.ok else null
	if saved is Dictionary and saved.get("id") == ID:
		best = saved.best
		layout = saved.layout

func save() -> void:
	if not arena.game.test_session:
		arena.game.SafeFile.write(PATH, var_to_bytes({id = ID, best = best, layout = layout}), true)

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
			elif PIECE.has(c): d.things[k] = {t = "piece", pc = PIECE[c], el = els.get(k, ""), hp = 2 if c == "k" else 1}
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

func cleared(used: int) -> void:
	best = used if best == 0 else mini(best, used)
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
