# 주간 대결의 큰 맵 캐기 (시험용 도구). 큰 판은 처음부터 푸는 방법(weekly_mine.gd 의 빔 탐색)이 자주 막혀서 반대로 해요.
#   1) 연쇄 하나를 깔아 맵을 만듦 → 그 배치가 첫 풀이. 구슬·버튼·문이 꼭 들어감
#   2) 풀이에서 도미노 한 무더기를 걷어 내고, 그 빈자리를 더 싼 도미노로 다시 이어 봄
#   3) 싸지면 바꾸고, 정해 둔 시간 동안 되풀이함. 찾은 값은 "지금까지의 기록"이지 증명된 최소가 아님
# 실행: godot --headless -s tests/weekly_big.gd -- 씨앗 개수 W H 깔개도미노 최소말수 맵마다초 저장폴더
#       godot --headless -s tests/weekly_big.gd -- more 저장한맵.var 난수 초   (고른 맵을 더 깊이 풀기 → 이름_난수.var)
extends "res://tests/weekly_mine.gd"

const RANGE := 100000   # 가방에 없는 도미노를 쓰면 붙는 벌점

static func kind(q: Dictionary) -> String:
	return q.k + (":" + q.el if q.el != "" else "")

static func price(p: Array) -> int:
	var u := {}
	var over := 0
	for q in p:
		u[kind(q)] = u.get(kind(q), 0) + 1
		if u[kind(q)] > BAG.get(kind(q), 0): over += 1
	return cost(p) + over * RANGE

# 안 넘어진 도미노를 뺀 배치
static func only(p: Array, f: Array) -> Array:
	return range(p.size()).filter(func(i): return f[i]).map(func(i): return p[i])

# 걷어 낸 배치 p 의 빈자리(c 근처)에 도미노를 depth 개까지 더해 bound 이하로 전멸시키는 배치 찾기.
# 걷어 낸 곳 뒤쪽 도미노는 서 있는 채로 두었다가, 다시 이어지면 그대로 씀
func complete(sv, p: Array, c: Vector2, depth: int, bound: int, width: int, branch: int, out: Dictionary) -> Variant:
	var best = null
	var level := [p]
	for step in depth + 1:
		var next := []
		var seen := {}
		for st in level:
			var tries := [st]
			if step > 0:
				tries = []
				var kids := {}
				for f in st.f:
					var far := Vector2(f[0] - c.x, f[1] - c.y).length()
					for v in (range(8) if f[2] < 0 else [f[2], (f[2] + 1) % 8, (f[2] + 7) % 8]):
						for kd in BAG:
							kids[[f[0], f[1], v, kd]] = far + randf() * 5 + (0.0 if kd == "n" else randf() * 4)
				var ks := kids.keys()
				ks.sort_custom(func(x, y): return kids[x] < kids[y])
				for k in ks.slice(0, branch):
					var kp: PackedStringArray = k[3].split(":")
					tries.append(st.p + [{x = k[0], y = k[1], dir = k[2], k = kp[0], el = kp[1] if kp.size() > 1 else ""}])
			for n in tries:
				var id: String = sv.key_of(n)
				if seen.has(id):
					continue
				seen[id] = true
				var r = sv.probe(n)
				var hp: int = sv.hp_left
				if step > 0 and not sv.fell[-1]:
					continue
				var on := only(n, sv.fell)
				var pr := price(on)
				if pr > bound:
					continue
				if r[0]:
					if on.size() < n.size() and not (sv.probe(on)[0] and not sv.fell.has(false)):
						continue
					if pr < RANGE:
						out[sv.key_of(on)] = on
					if best == null or pr < price(best):
						best = on
						bound = pr
					continue
				next.append({p = n, f = r[1], s = pr + hp * 9 + randf() * 8})
		next.sort_custom(func(x, y): return x.s < y.s)
		level = next.slice(0, width)
		if level.is_empty():
			break
	return best

func shrink(m: Dictionary, start: Array, ms: int, out: Dictionary) -> Array:
	var sv = Solver.new(m, [])
	sv.loose = true
	var cur := start
	var best := start
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		var left := 1.0 - float(Time.get_ticks_msec() - t0) / ms
		var slack := 10 if randf() < 0.3 * left else 0   # 가끔은 조금 비싸져도 넘어가서 다른 길을 찾음
		var q: Dictionary = cur.pick_random()
		var c := Vector2(q.x, q.y)
		var rad: float = [0.5, 1.5, 2.5, 3.5].pick_random()
		var keep := cur.filter(func(o): return Vector2(o.x, o.y).distance_to(c) > rad)
		var gone := cur.size() - keep.size()
		if gone > 7:
			continue
		var n = complete(sv, keep, c, gone + (1 if gone < 3 else 0), price(cur) + slack, 6, 24, out)
		if n != null:
			cur = n
			if price(n) < price(best): best = n
	return best

func used(m: Dictionary, p: Array) -> Array:
	var sv = Solver.new(m, [])
	sv.probe(p)
	return [sv.rolled, sv.pressed]

# 버튼을 없애도 되는 풀이인지 (문이 안 열려도 전멸)
func needs_door(m: Dictionary, p: Array) -> bool:
	var m2: Dictionary = m.duplicate(true)
	for c in m2.cells:
		if c.t == "sw": c.t = "f"
	return not Solver.new(m2, []).probe(p)[0]

func report(tag: String, m: Dictionary, start: Array, best: Array, out: Dictionary) -> void:
	var h := {}
	for p in out.values(): h[cost(p)] = h.get(cost(p), 0) + 1
	var ks := h.keys()
	ks.sort()
	print("%s en=%d planted=%d/%d best=%d/%d 구슬·버튼=%s 문 필요=%s 풀이=%d %s" % [tag, m.enemies.size(), start.size(), price(start), best.size(), price(best), used(m, best), needs_door(m, best), out.size(), ks.slice(0, 12).map(func(k): return "%d:%d" % [k, h[k]])])

func main() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "more":
		var d: Dictionary = FileAccess.open(a[1], FileAccess.READ).get_var()
		var out := {}
		seed(int(a[2]))
		var from: Array = d.planted if int(a[2]) % 2 else d.best
		var b := shrink(d.m, from, int(a[3]) * 1000, out)
		report("more %s" % a[2], d.m, from, b, out)
		d.best = b
		d.wins = out.values()
		FileAccess.open(a[1].get_basename() + "_%s.var" % a[2], FileAccess.WRITE).store_var(d)
		return quit()
	W = int(a[2])
	H = int(a[3])
	theme = "mix"
	dmax = int(a[4])
	min_en = int(a[5])
	guard_max = 400
	use_door = true
	ball_max = 3
	door_max = 2
	for sd in range(int(a[0]), int(a[0]) + int(a[1])):
		seed(sd)
		if not build() or balls.size() < 2:
			continue
		for t in 200:
			var c := Vector2i(randi() % W, randi() % H)
			if isfree(c) and cells[key(c)].t == "f":
				cells[key(c)].push = true
				break
		var m := map_dict()
		m.theme = "boss"
		if not Solver.new(m, []).probe(sol)[0]:
			continue
		var out := {}
		var b := shrink(m, sol, int(a[6]) * 1000, out)
		report("seed=%d" % sd, m, sol, b, out)
		FileAccess.open("%s/%d.var" % [a[7], sd], FileAccess.WRITE).store_var({m = m, planted = sol, best = b, wins = out.values(), rows = rows(), under = under(), elems = elems()})
	quit()
