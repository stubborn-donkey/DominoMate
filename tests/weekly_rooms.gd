# 방이 나뉜 주간 맵 캐기 (시험용 도구). 한 방의 버튼을 눌러야 벽의 문이 열림
#   gate : 시작 칸은 왼쪽 방에만. 왼쪽에서 버튼을 누르고, 열린 문으로 연쇄를 오른쪽 방까지 넘김
#   vault: 방마다 시작 칸이 있어 한 번 밀면 둘이 같이 출발. 왼쪽 버튼이 오른쪽 방 안의 금고 문을 엶 (문이 열린 뒤에 도착해야 함)
# 벽은 한 칸 두께 바위라 연쇄가 문으로만 넘어감. 그래서 모든 풀이가 버튼과 문을 꼭 씀
# 실행: godot --headless -s tests/weekly_rooms.gd -- gate|vault 씨앗 개수 W H 깔개도미노 최소말수 맵마다초 저장폴더
# 고른 맵을 더 깊이 풀기: tests/weekly_big.gd -- more 맵.var 난수 초
extends "res://tests/weekly_big.gd"

var kind_of_map := "gate"
var wall := {}         # 벽 칸
var split := 10        # 가운데 벽의 x
var vault := Rect2i()  # 금고 방 (vault 일 때만)
var share := {}        # 방 번호 → 그 방의 말 목표

# 방 번호: 0 왼쪽, 1 오른쪽, 2 금고
func room(c: Vector2i) -> int:
	if c.x < split: return 0
	return 2 if kind_of_map == "vault" and vault.has_point(c) else 1

func prepare() -> void:
	wall = {}
	split = W / 2 - 1 + randi() % 2
	for y in H: wall[Vector2i(split, y)] = true
	share = {0: min_en / 2 + 1, 1: min_en / 2 + 1}
	if kind_of_map == "vault":
		var w := 5
		var h := H / 2 - 1 + randi() % 2
		var top := randf() < 0.5
		vault = Rect2i(W - w, 0 if top else H - h, w, h)
		for x in range(W - w - 1, W): wall[Vector2i(x, h if top else H - h - 1)] = true
		for y in range(vault.position.y, vault.end.y): wall[Vector2i(W - w - 1, y)] = true
		share = {0: int(min_en * 0.5) + 2, 1: int(min_en * 0.42) + 2, 2: int(min_en * 0.3) + 1}
	for c in wall:
		cells[key(c)].t = "rock"
		take(c)

func first_cell() -> Vector2i:
	return Vector2i(randi() % split, randi() % H)

func more_starts(q: Array) -> void:
	if kind_of_map != "vault": return
	for t in 60:
		var c := Vector2i(split + 1 + randi() % (W - split - 1), randi() % H)
		var d := randi() % 8
		if room(c) != 1 or not isfree(c) or not isfree(c + D8[d]) or not isfree(c + D8[d] * 2): continue
		take(c)
		cells[key(c)].push = true
		sol.append({x = c.x, y = c.y, dir = d, k = "n", el = ""})
		q.append([c + D8[d], d, ""])
		return

func can_dom(c: Vector2i) -> bool:
	var r := room(c)
	return sol.filter(func(s): return room(Vector2i(s.x, s.y)) == r).size() < dmax * share[r] / float(min_en)

func wants_piece(c: Vector2i, _waiting: int, _target: int) -> bool:
	var r := room(c)
	return ens.filter(func(e): return room(Vector2i(e.x, e.y)) == r).size() < share[r]

func door_spot(c: Vector2i) -> bool:
	return wall.has(c) and cells[key(c)].t == "rock" and (kind_of_map == "gate" or c.x != split)

func sw_spot(c: Vector2i) -> bool:
	return room(c) == 0

func counts() -> Array:
	var n := [0, 0, 0]
	for e in ens: n[room(Vector2i(e.x, e.y))] += 1
	return n

func main() -> void:
	var a := OS.get_cmdline_user_args()
	kind_of_map = a[0]
	W = int(a[3])
	H = int(a[4])
	theme = "mix"
	dmax = int(a[5])
	min_en = int(a[6])
	guard_max = 400
	use_door = true
	ball_max = 3
	door_max = 1
	var made := 0
	for sd in range(int(a[1]), int(a[1]) + int(a[2])):
		seed(sd)
		if not build() or balls.size() < 2: continue
		var n := counts()
		if n[0] < min_en * 0.3 or n[1] < min_en * 0.25 or (kind_of_map == "vault" and n[2] < 4): continue
		made += 1
		var m := map_dict()
		m.theme = "boss"
		if not Solver.new(m, []).probe(sol)[0]: continue
		var out := {}
		var b := shrink(m, sol, int(a[7]) * 1000, out)
		report("%s seed=%d 방별 말=%s" % [kind_of_map, sd, n], m, sol, b, out)
		FileAccess.open("%s/%d.var" % [a[8], sd], FileAccess.WRITE).store_var({m = m, planted = sol, best = b, wins = out.values(), rows = rows(), under = under(), elems = elems()})
	print("만든 판 %d" % made)
	quit()
