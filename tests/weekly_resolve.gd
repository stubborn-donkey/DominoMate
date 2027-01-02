# 공개된 맵의 정답 파일(.var)을 잃어버렸을 때: 맵 번호(씨앗)로 같은 맵을 다시 만들고, 적어 둔 점수(par)와 도미노 수(count)가 똑같은 풀이를 다시 찾기
# godot --headless -s tests/weekly_resolve.gd -- weekly.json 저장폴더 맵마다초 주차 주차 ...
extends "res://tests/weekly_big.gd"

func remake(row: Dictionary) -> Dictionary:
	W = row.rows[0].length()
	H = row.rows.size()
	theme = "mix"
	guard_max = 400
	use_door = true
	ball_max = 3
	door_max = 2
	for d in range(20, 32):
		for me in range(20, 38):
			dmax = d
			min_en = me
			seed(int(row.id))
			if not build() or balls.size() < 2: continue
			for t in 200:
				var c := Vector2i(randi() % W, randi() % H)
				if isfree(c) and cells[key(c)].t == "f":
					cells[key(c)].push = true
					break
			if Array(rows()) == Array(row.rows) and under() == row.under:
				var m := map_dict()
				m.theme = "boss"
				return m
	return {}

func nudge(m: Dictionary, pool: Array, want: int, count: int, ms: int, out: Dictionary) -> void:
	var sv = Solver.new(m, [])
	sv.loose = true
	pool.sort_custom(func(a, b): return absi(price(a) - want) + absi(a.size() - count) * 5 < absi(price(b) - want) + absi(b.size() - count) * 5)
	pool = pool.slice(0, 30)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		var cur: Array = pool.pick_random()
		var q: Dictionary = cur.pick_random()
		var c := Vector2(q.x, q.y)
		var rad: float = [0.5, 1.5, 2.5].pick_random()
		var keep := cur.filter(func(o): return Vector2(o.x, o.y).distance_to(c) > rad)
		if cur.size() - keep.size() <= 5: complete(sv, keep, c, cur.size() - keep.size() + 2, want, 6, 24, out)

func main() -> void:
	var a := OS.get_cmdline_user_args()
	var feed: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0])).maps
	for w in a.slice(3):
		var row: Dictionary = feed[int(w) - 1]
		var m := remake(row)
		if m.is_empty():
			print(w, "주차: 같은 맵을 못 만듦")
			continue
		var t0 := Time.get_ticks_msec()
		var want: int = (m.enemies.size() * 10 + 80 - int(row.par)) * 5
		var out := {}
		var hit := []
		var turn := 0
		while hit.is_empty() and not FileAccess.file_exists("%s/%s.var" % [a[1], row.id]) and Time.get_ticks_msec() - t0 < int(a[2]) * 1000:
			turn += 1
			seed(turn + int(OS.get_environment("LUCK")) * 1000)
			# 적어 둔 점수 근처의 풀이들을 모은 뒤, 그 둘레를 조금씩 바꿔 봄 (더 좋은 풀이로 지나쳐 버리지 않게)
			var pool := out.values().filter(func(p): return price(p) <= want + 30 and price(p) >= want - 40 and absi(p.size() - int(row.count)) <= 3)
			if pool.size() < 5: shrink(m, sol, 6000, out)
			else: nudge(m, pool, want, int(row.count), 4000, out)
			for p in out.values():
				if price(p) == want and p.size() == int(row.count): hit = p
		var low := 99999
		for p in out.values(): low = mini(low, price(p))
		print("%s주차 %s: 목표 %d, 찾은 최소 %d, %s, %d초" % [w, row.id, want, low, "찾음" if hit else "못 찾음", (Time.get_ticks_msec() - t0) / 1000])
		if hit:
			FileAccess.open("%s/%s.var" % [a[1], row.id], FileAccess.WRITE).store_var({m = m, planted = sol, best = hit, rows = rows(), under = under(), elems = elems()})
	quit()
