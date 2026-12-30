# 주간 대결 맵 후보 캐기 (시험용 도구)
#  스테이지 맵은 정답이 하나뿐인 것만 남기지만, 주간 맵은 풀이가 여러 개여야 해서 고르는 기준이 반대예요.
#   1) 넓은 판에 연쇄 하나를 먼저 깔고 말·지형을 놓음 (mine3.gd 의 build) → 적어도 한 번은 풀림
#   2) 시작 칸과 넉넉한 가방을 주고 컴퓨터가 여러 갈래로 다시 풀어 봄 (빔 탐색)
#   3) 처음 깐 풀이보다 훨씬 적게 풀리고, 모양이 다른 풀이가 많은 맵을 고름
#  빔 탐색 = 도미노를 하나씩 늘리면서, 단계마다 말을 많이 잡은 배치 몇 개만 남기고 이어 가는 방법.
#  모든 경우를 보지는 않으므로 찾은 최소 개수는 "지금까지 찾은 기록"이지 증명된 최소가 아님.
# 실행: godot --headless -s tests/weekly_mine.gd -- 씨앗 개수 W H 테마 깔개도미노 최소말수 빔폭 가지수 [저장 폴더]
extends "res://tests/mine3.gd"

const BAG := {"n": 20, "big": 4, "split": 4, "n:fire": 4, "n:water": 4, "n:elec": 4}
const DEPTH := 30
# 도미노 하나의 값: 1칸 10, 2칸·갈래 15, 속성 20. 합이 낮을수록 좋은 풀이
static func cost(p: Array) -> int:
	return p.reduce(func(s, q): return s + (20 if q.el != "" else (10 if q.k == "n" else 15)), 0)

# 결과: {깊이: [이긴 배치들]}. 처음 이긴 깊이에서 extra 단계 더 보고 멈춤
func beam(m: Dictionary, width: int, branch: int, extra: int, cap := DEPTH) -> Dictionary:
	var sv = Solver.new(m, [])
	sv.have = BAG
	var level := []
	var first = sv.probe([])
	level.append({p = [], f = first[1], used = {}})
	var wins := {}
	var stop := cap
	for d in range(1, cap + 1):
		var next := []
		var seen := {}
		for st in level:
			var kids := []
			var tried := {}
			for f in st.f:
				for v in (range(8) if f[2] < 0 else [f[2], (f[2] + 1) % 8, (f[2] + 7) % 8]):
					for kind in BAG:
						if st.used.get(kind, 0) >= BAG[kind]:
							continue
						var tk := [f[0], f[1], v, kind]
						if not tried.has(tk):
							tried[tk] = true
							kids.append(tk)
			kids.shuffle()
			for c in kids.slice(0, branch):
				var kp: PackedStringArray = c[3].split(":")
				var p: Array = st.p.duplicate()
				p.append({x = c[0], y = c[1], dir = c[2], k = kp[0], el = kp[1] if kp.size() > 1 else ""})
				var key: String = sv.key_of(p)
				if seen.has(key):
					continue
				seen[key] = true
				var r = sv.probe(p)
				if r[2]:
					continue
				if r[0]:
					if not wins.has(d):
						wins[d] = []
						stop = mini(stop, d + extra)
					wins[d].append(p)
					continue
				if r[1].is_empty():
					continue
				var u: Dictionary = st.used.duplicate()
				u[c[3]] = u.get(c[3], 0) + 1
				next.append({p = p, f = r[1], used = u, s = sv.hp_left * 10 - mini(r[1].size(), 12) * 0.5 + randf() * 6})
		if d >= stop or next.is_empty():
			break
		next.sort_custom(func(a, b): return a.s < b.s)
		# 앞 도미노 셋이 같은 배치끼리는 6분의 1까지만: 한 가지 풀이로만 몰리지 않게
		level = []
		var fam := {}
		for st in next:
			var h: Array = st.p.slice(0, 3)
			var fk := str(h)
			if fam.get(fk, 0) * 6 >= width:
				continue
			fam[fk] = fam.get(fk, 0) + 1
			level.append(st)
			if level.size() >= width:
				break
	return wins

# 서로 절반 넘게 다른 칸을 쓰는 풀이만 세기 (모양이 다른 풀이의 수)
static func distinct(list: Array) -> Array:
	var out := []
	for p in list:
		var a := {}
		for q in p:
			a[Vector2i(q.x, q.y)] = true
		if out.all(func(o): return a.keys().filter(func(c): return o.c.has(c)).size() * 2 <= a.size()):
			out.append({c = a, p = p})
	return out.map(func(o): return o.p)

# 골라 둔 맵을 여러 번 다시 풀어 풀이를 모음: 씨앗 난수시작 … 폴더 횟수
func again(sd: int, width: int, branch: int, dir: String, times: int, rs: int) -> void:
	var d: Dictionary = FileAccess.open("%s/%d.var" % [dir, sd], FileAccess.READ).get_var()
	var all := {}
	for n in d.wins:
		all[n] = d.wins[n].duplicate()
	for i in times:
		seed(rs * 1000 + i)
		var w := beam(d.m, width, branch, 2, d.planted.size() + 2)
		for n in w:
			all[n] = all.get(n, []) + w[n]
		print("seed=%d try=%d best=%s" % [sd, i, str(w.keys().min()) if not w.is_empty() else "none"])
	var sum := []
	var ks := all.keys()
	ks.sort()
	for n in ks:
		sum.append("%d:%d/%d" % [n, all[n].size(), distinct(all[n]).size()])
	print("ALL seed=%d planted=%d %s" % [sd, d.planted.size(), " ".join(sum)])
	d.wins = all
	FileAccess.open("%s/%d_all.var" % [dir, sd], FileAccess.WRITE).store_var(d)
	quit()

func main() -> void:
	var a := OS.get_cmdline_user_args()
	W = int(a[2])
	H = int(a[3])
	theme = a[4]
	if a.size() > 10:
		return again(int(a[0]), int(a[7]), int(a[8]), a[9], int(a[10]), int(a[1]))
	dmax = int(a[5])
	min_en = int(a[6])
	guard_max = 400
	for sd in range(int(a[0]), int(a[0]) + int(a[1])):
		seed(sd)
		if not build():
			continue
		# 두 번째 시작 칸: 푸는 길을 늘림
		for t in 200:
			var c := Vector2i(randi() % W, randi() % H)
			if isfree(c) and cells[key(c)].t == "f":
				cells[key(c)].push = true
				break
		var m := map_dict()
		m.theme = "boss"
		var sv = Solver.new(m, [])
		if not sv.probe(sol)[0]:
			continue
		var t0 := Time.get_ticks_msec()
		var wins := beam(m, int(a[7]), int(a[8]), 2, sol.size() + 1)
		if wins.is_empty():
			print("seed=%d planted=%d en=%d none" % [sd, sol.size(), ens.size()])
			continue
		var best: int = wins.keys().min()
		var txt := []
		for d in wins:
			txt.append("%d:%d/%d" % [d, wins[d].size(), distinct(wins[d]).size()])
		print("seed=%d planted=%d en=%d best=%d wins(n:all/distinct)=%s ms=%d" % [sd, sol.size(), ens.size(), best, " ".join(txt), Time.get_ticks_msec() - t0])
		if a.size() > 9:
			var f := FileAccess.open("%s/%d.var" % [a[9], sd], FileAccess.WRITE)
			f.store_var({m = m, wins = wins, planted = sol, rows = rows(), under = under(), elems = elems()})
	quit()
