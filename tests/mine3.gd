# 속성 테마 퍼즐 맵 캐기 (시험용 도구)
#  mine2.gd 처럼 정답 연쇄를 먼저 무작위로 깔고 → 맵으로 만들고 → 컴퓨터가 풀어서
#  "최소 개수 + 정답이 하나뿐"인 맵만 골라요. 여기에 테마별 지형을 섞어요.
#   pond(연못): 물 건너기(물 연쇄만), 물 비숍(물 면역)
#   elec(전기): 낙뢰 자국(이어진 낙뢰 자국 끝 도미노까지 한 번에), 불 나이트(체력2, 전기 약점), 전기 폰(전기 면역)
#   lava(용암): 용암 건너기(불 연쇄만), 나무더미(불이 번져 옆 칸을 침), 물 룩(체력2, 불 약점), 불 폰 폰(불 면역)
#   mix: 셋 다 조금씩
# 실행: godot --headless -s tests/mine3.gd -- 씨앗시작 개수 W H 테마 최대도미노 최소적 문(0/1) 보스체력
extends SceneTree

const Solver = preload("res://tests/solver.gd")
const D8 := Rules.D8

var W := 10
var H := 8
var theme := "pond"
var dmax := 8
var guard_max := 80   # build 가 이만큼 돌아도 안 끝나면 버림 (큰 맵은 늘림)
var min_en := 6
var use_door := false
var ball_max := 0        # 구슬을 이만큼까지 놓음 (0 = 안 씀)
var door_max := 1
var n_door := 0
var bhp := 0
var cells := []
var res := {}
var norock := {}
var ens := []
var balls := []
var sol := []
var sw_done := false
var door_done := false
var special := 0      # 테마 지형을 쓴 횟수
var mix_sp := 3       # 종합 판에 필요한 테마 지형 수
var leaves := []
var stat := [0, 0, 0, 0]

func key(c: Vector2i) -> int:
	return c.y * W + c.x

func inb(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H

func isfree(c: Vector2i) -> bool:
	return inb(c) and not res.has(key(c))

func take(c: Vector2i) -> void:
	res[key(c)] = true

func tel(th: String) -> String:
	return {pond = "water", elec = "elec", lava = "fire"}.get(th, "")

func pick_theme() -> String:
	if theme == "mix":
		return ["pond", "elec", "lava"][randi() % 3]
	return theme

# 적 놓기. pc = 모양, el = 속성 말이면 그 속성 (자기 속성 면역, 상극 약점: 불←물, 물←전기, 전기←불)
#  ty 를 주면 FOES 의 특별한 말 (불 나이트·물 룩: 체력 2)
const WEAK := {"": "", "fire": "water", "water": "elec", "elec": "fire"}
func add_enemy(c: Vector2i, pc: String, ty: String = "", el: String = "") -> void:
	if ty == "":
		var t0: String = {pawn = "slime", bishop = "drop", knight = "iron", rook = "ice"}[pc]
		ens.append({x = c.x, y = c.y, type = t0, pc = pc, hp = 1, max = 1, imm = el, weak = WEAK[el], th = false})
	else:
		var fo: Dictionary = Rules.FOES[ty]
		ens.append({x = c.x, y = c.y, type = ty, pc = fo.pc, hp = fo.hp, max = fo.hp, imm = fo.imm, weak = fo.weak, th = true})
	take(c)

# 이 연쇄(속성 el)로 쓰러뜨릴 수 있는 말 속성 하나 고르기
func piece_el(el: String) -> String:
	var opts := []
	for e2 in ["", "fire", "water", "elec"]:
		if e2 != "" and e2 == el:
			continue
		var w := 1.0
		if theme == "mix":
			w = 1.0 if e2 == "" else 1.5
		elif e2 == tel(theme):
			w = 3.0
		elif e2 == "":
			w = 1.5
		else:
			w = 0.7
		opts.append([e2, w])
	var tot := 0.0
	for o in opts:
		tot += o[1]
	var r := randf() * tot
	for o in opts:
		r -= o[1]
		if r <= 0:
			return o[0]
	return ""

# 도미노 하나 놓기 (속성 el), 넘어진 뒤 연쇄 속성을 돌려줌
func put_dom(c: Vector2i, f: int, k: String, own: String, el: String) -> String:
	take(c)
	sol.append({x = c.x, y = c.y, dir = f, k = k, el = own})
	if own == "":
		return el
	return own

# 이 연쇄 속성에서 다음 칸으로 갈 수 있는 방향
func good_dir(c: Vector2i, v: int) -> int:
	var f: int = (v + [0, 1, 7][randi() % 3]) % 8
	for _t in 4:
		if isfree(c + D8[f]) and isfree(c + D8[f] * 2):
			break
		f = (v + [0, 1, 7][randi() % 3]) % 8
	return f

# 낙뢰 자국이나 나무 덩어리 (상하좌우로 이어진 칸들), start부터 n칸
func blob_walk(start: Vector2i, n: int) -> Array:
	var path := [start]
	var cur := start
	for i in n - 1:
		var opts := []
		for a in Rules.DIRS:
			var nc: Vector2i = cur + a
			if isfree(nc) and not nc in path:
				# 다른 덩어리 칸과 붙지 않게 (자기 앞 칸 빼고)
				var ok := true
				for b in Rules.DIRS:
					var nb: Vector2i = nc + b
					if nb != cur and nb in path:
						ok = false
				if ok:
					opts.append(nc)
		if opts.is_empty():
			break
		cur = opts[randi() % opts.size()]
		path.append(cur)
	return path

# ----- tests/weekly_rooms.gd (두 방 판) 가 바꿔 쓰는 자리. 여기 기본값은 한 방 판 그대로 -----
func prepare() -> void:                        # 깔기 전에 벽 세우기
	pass
func first_cell() -> Vector2i:                 # 첫 시작 칸
	return Vector2i(randi() % W, randi() % H)
func more_starts(_q: Array) -> void:           # 다른 방의 시작 칸
	pass
func can_dom(_c: Vector2i) -> bool:            # 이 칸에 도미노를 더 깔아도 되는가
	return sol.size() < dmax
func wants_piece(_c: Vector2i, waiting: int, target: int) -> bool:   # 이 칸 근처에 말이 더 필요한가
	return ens.size() + waiting < target
func door_spot(c: Vector2i) -> bool:           # 문을 달아도 되는 칸
	return isfree(c)
func sw_spot(_c: Vector2i) -> bool:            # 버튼을 놓아도 되는 칸
	return true

func build() -> bool:
	cells = []
	res = {}
	norock = {}
	ens = []
	balls = []
	sol = []
	leaves = []
	sw_done = false
	door_done = false
	n_door = 0
	special = 0
	for i in W * H:
		cells.append({t = "f", push = false})
	prepare()
	var p := first_cell()
	if not isfree(p):
		return false
	take(p)
	cells[key(p)].push = true
	var d := randi() % 8
	for _t in 8:
		if isfree(p + D8[d]) and isfree(p + D8[d] * 2):
			break
		d = randi() % 8
	var el0 := tel(pick_theme()) if randf() < 0.35 else ""
	sol.append({x = p.x, y = p.y, dir = d, k = "n", el = el0})
	var q := [[p + D8[d], d, el0]]
	more_starts(q)
	var guard := 0
	var n_en_target := min_en + randi() % 4
	while q.size() > 0:
		guard += 1
		if guard > guard_max:
			return false
		var a = q.pop_front()
		var c: Vector2i = a[0]
		var v: int = a[1]
		var el: String = a[2]
		var vv: Vector2i = D8[v]
		if not isfree(c):
			continue
		var dom_ok := can_dom(c)
		var want_more := wants_piece(c, q.size(), n_en_target)
		var th := pick_theme()
		var te := tel(th)
		# 속성 도미노 고르기: 지금 연쇄 속성이 테마 속성이 아니면 테마 속성 도미노로 바꿈 (물·불 섞이면 증기라 피함)
		var own := ""
		if el != te and not (el == "water" and te == "fire") and not (el == "fire" and te == "water"):
			own = te
		var el2 := own if own != "" else el
		# ---- 테마 지형 ----
		if dom_ok and want_more and randf() < 0.45 and (own != "" or el == te):
			if th == "pond" or th == "lava":
				# 물/용암 건너기
				var f: int = v
				var L := 1 + randi() % 3
				var ok := true
				for j in range(1, L + 2):
					if not isfree(c + D8[f] * j):
						ok = false
				if ok:
					put_dom(c, f, "n", own, el)
					for j in range(1, L + 1):
						cells[key(c + D8[f] * j)].t = "water" if th == "pond" else "lava"
						take(c + D8[f] * j)
					special += 1
					q.append([c + D8[f] * (L + 1), f, el2])
					continue
			elif th == "elec":
				# 낙뢰 자국: 이 도미노가 낙뢰 자국 첫 칸을 치면, 이어진 낙뢰 자국 끝에 세운 도미노가 넘어짐
				var f: int = v if v % 2 == 0 else (v + 1) % 8
				var w0: Vector2i = c + D8[f]
				if isfree(w0):
					take(c)
					var path := blob_walk(w0, 3 + randi() % 2)
					if path.size() >= 3:
						res.erase(key(c))
						put_dom(c, f, "n", own, el)
						for w in path:
							cells[key(w)].t = "wire"
							take(w)
						var we: Vector2i = path[-1]
						var g := randi() % 8
						for _t in 8:
							if isfree(we + D8[g]) and isfree(we + D8[g] * 2):
								break
							g = randi() % 8
						sol.append({x = we.x, y = we.y, dir = g, k = "n", el = ""})
						# 낙뢰 자국 가운데 칸에 적을 올려 두면 같이 감전
						if randf() < 0.5 and path.size() >= 3:
							var mid: Vector2i = path[1 + randi() % (path.size() - 2)] if path.size() > 3 else path[1]
							if randf() < 0.3:
								add_enemy(mid, "knight", "iron")
							else:
								add_enemy(mid, ["pawn", "bishop", "knight", "rook"][randi() % 4], "", piece_el("elec"))
						special += 1
						q.append([we + D8[g], g, "elec"])
						continue
					res.erase(key(c))
		if th == "lava" and dom_ok and want_more and randf() < 0.35 and (own != "" or el == te):
			# 나무더미: 불이 번지며 나무 옆 칸을 상하좌우로 침
			var f: int = v if v % 2 == 0 else (v + 1) % 8
			var w0: Vector2i = c + D8[f]
			if isfree(w0):
				take(c)
				var path := blob_walk(w0, 2 + randi() % 3)
				res.erase(key(c))
				put_dom(c, f, "n", own, el)
				for w in path:
					cells[key(w)].t = "wood"
					take(w)
				# 나무 옆 빈 칸 중 1~2곳에서 연쇄가 이어지고, 나머지 옆 칸은 비워 둠(바위 안 놓음)
				var outs := []
				for w in path:
					for a2 in Rules.DIRS:
						var nb: Vector2i = w + a2
						if isfree(nb) and nb != c:
							outs.append([nb, D8.find(a2)])
				outs.shuffle()
				var nout := 0
				for o in outs:
					if not isfree(o[0]):
						continue
					if nout < 1 + randi() % 2:
						q.append([o[0], o[1], "fire"])
						nout += 1
					else:
						take(o[0])
				special += 1
				continue
		# ---- 문: 버튼이 있으면 2칸 도미노로 열린 문 넘기 ----
		if use_door and sw_done and not door_done and dom_ok and randf() < 0.8:
			var f: int = v if v % 2 == 0 else (v + (1 if randf() < 0.5 else 7)) % 8
			var dc: Vector2i = c + D8[f]
			if door_spot(dc) and isfree(dc + D8[f]):
				take(c)
				sol.append({x = c.x, y = c.y, dir = f, k = "big", el = ""})
				cells[key(dc)].t = "door"
				take(dc)
				n_door += 1
				door_done = n_door >= door_max
				q.append([dc + D8[f], f, el])
				continue
		if use_door and not sw_done and sw_spot(c) and randf() < 0.3 and q.size() > 0:
			cells[key(c)].t = "sw"
			take(c)
			sw_done = true
			continue
		# ---- 보통 도미노 ----
		if dom_ok and randf() < 0.4:
			var f := good_dir(c, v)
			var o2 := own if randf() < 0.3 else ""
			var e3 := put_dom(c, f, "n", o2, el)
			q.append([c + D8[f], f, e3])
			continue
		if not want_more:
			add_enemy(c, "pawn", "", piece_el(el))
			if isfree(c + vv):
				take(c + vv)
				leaves.append([c + vv, v])
			continue
		# ---- 구슬: 굴러가는 길에 버튼을 둘 수 있음 (mine2.gd 와 같은 방법) ----
		if balls.size() < ball_max and randf() < 0.25:
			var L := 2 + randi() % 4
			if range(1, L + 1).all(func(j): return isfree(c + vv * j)):
				balls.append({x = c.x, y = c.y})
				take(c)
				for j in range(1, L + 1):
					take(c + vv * j)
				if use_door and not sw_done and sw_spot(c):
					cells[key(c + vv * (1 + randi() % L))].t = "sw"
					sw_done = true
				q.append([c + vv * (L + 1), v, el])
				continue
		# ---- 말 ----
		var pcs := ["pawn", "bishop", "knight", "rook"]
		var pc: String = pcs[randi() % 4]
		var ty := ""
		var pel := piece_el(el)
		# 가끔 체력 2 갑옷 말 (그 약점 속성 연쇄일 때만): 불 나이트(전기 약점) / 물 룩(불 약점)
		if randf() < 0.12 and el == "elec":
			ty = "iron"
			pc = "knight"
		elif randf() < 0.12 and el == "fire":
			ty = "ice"
			pc = "rook"
		match pc:
			"pawn":
				add_enemy(c, "pawn", ty, pel)
				q.append([c + vv, v, el])
			"bishop":
				add_enemy(c, "bishop", ty, pel)
				for dd in [1, 7]:
					var nv: int = (v + dd) % 8
					q.append([c + D8[nv], nv, el])
			"knight":
				add_enemy(c, "knight", ty, pel)
				for o in Rules.knight_cells(vv):
					var step := Vector2i(signi(o.x), 0) if absi(o.x) == 2 else Vector2i(0, signi(o.y))
					for j in [1, 2]:
						norock[key(c + step * j)] = true
					var t2: Vector2i = c + o
					if inb(t2):
						q.append([t2, D8.find(Vector2i(signi(o.x), signi(o.y))), el])
			"rook":
				var L := 1 + randi() % 4
				var ok := true
				for j in range(1, L + 1):
					if not isfree(c + vv * j):
						ok = false
				if not ok:
					add_enemy(c, "pawn", "", pel)
					q.append([c + vv, v, el])
					continue
				add_enemy(c, "rook", ty, pel)
				for j in range(1, L + 1):
					take(c + vv * j)
				q.append([c + vv * (L + 1), v, el])
	if ball_max > 0 and balls.is_empty():
		return false
	if ens.size() < min_en:
		stat[1] += 1
		return false
	if special < (2 if theme != "mix" else mix_sp):
		stat[2] += 1
		return false
	if use_door and n_door == 0:
		return false
	# 장식 지형·바위·구멍 (정답 길은 피함)
	var fr := []
	for k in W * H:
		if not res.has(k) and not norock.has(k):
			fr.append(k)
	fr.shuffle()
	var nr := int(fr.size() * randf_range(0.1, 0.22))
	for j in nr:
		var r := randf()
		var dec: String = {pond = "water", lava = "lava", elec = "puddle", mix = "water"}[theme]
		if r < 0.4 and dec != "puddle":
			cells[fr[j]].t = dec
		elif r < 0.75:
			cells[fr[j]].t = "rock"
		else:
			cells[fr[j]].t = "hole"
	return true

func map_dict() -> Dictionary:
	return {W = W, H = H, cells = cells.duplicate(true), enemies = ens.duplicate(true), balls = balls.duplicate(true), doms = [], theme = theme}

func rows() -> Array:
	var g := []
	for k in W * H:
		var c: Dictionary = cells[k]
		g.append("P" if c.push else {f = ".", rock = "#", hole = "o", sw = "s", door = "D", water = "~", wire = "=", puddle = ",", wood = "%", lava = "^"}.get(c.t, "?"))
	for b in balls:
		g[b.y * W + b.x] = "O"
	for e in ens:
		var ch: String
		if e.type == "boss":
			ch = "B"
		elif e.th:
			ch = {flame = "f", iron = "k", ice = "i", drop = "d", spark = "z"}[e.type]
		else:
			ch = {pawn = "p", bishop = "b", knight = "n", rook = "r"}[e.pc]
		g[e.y * W + e.x] = ch
	var out := []
	for y in H:
		out.append("".join(g.slice(y * W, (y + 1) * W)))
	return out

# 속성 말 목록 "x,y,속성 ..."
func elems() -> String:
	var u := []
	for e in ens:
		if not e.th and e.type != "boss" and e.imm != "":
			u.append("%d,%d,%s" % [e.x, e.y, e.imm])
	return " ".join(u)

# 말이 서 있는 칸의 지형 (바닥이 아니면)
func under() -> String:
	var u := []
	for e in ens:
		var t: String = cells[e.y * W + e.x].t
		if t != "f":
			u.append("%d,%d,%s" % [e.x, e.y, t])
	return " ".join(u)

func hand_of(s: Array) -> Array:
	var h := []
	for x in s:
		h.append(x.k + (":" + x.el if x.get("el", "") != "" else ""))
	return h

func _init() -> void:
	main()

func main() -> void:   # tests/weekly_mine.gd 가 바꿔 씀
	var a := OS.get_cmdline_user_args()
	var s0 := int(a[0])
	var cnt := int(a[1])
	W = int(a[2])
	H = int(a[3])
	theme = a[4]
	dmax = int(a[5])
	min_en = int(a[6])
	use_door = a[7] == "1"
	bhp = int(a[8])
	var min_mn := int(a[9]) if a.size() > 9 else 5         # 이보다 적은 도미노로 풀리면 버림 (어려운 판 캐기)
	var lim := int(a[10]) if a.size() > 10 else 120000     # 컴퓨터가 풀 때 탐색 한도
	mix_sp = int(a[11]) if a.size() > 11 else 3
	for sd in range(s0, s0 + cnt):
		seed(sd)
		if not build():
			continue
		stat[0] += 1
		var m := map_dict()
		var sv = Solver.new(m, hand_of(sol))
		if not sv.probe(sol)[0]:
			stat[3] += 1
			continue
		sv.limit_nodes = lim
		var best = sv.solve(sol.size())
		if best == null:
			continue
		var mn: int = best.size()
		if mn < min_mn:
			continue
		var hand := hand_of(best)
		var sv2 = Solver.new(m, hand)
		sv2.limit_nodes = lim
		var c: int = sv2.count(mn, 2)
		if sv2.nodes > sv2.limit_nodes:
			continue
		# 속성 도미노를 하나도 안 쓰는 풀이면 테마 맛이 없으니 버림
		var nel := 0
		for x in best:
			if x.get("el", "") != "":
				nel += 1
		printerr("cand seed=%d min=%d count=%d el=%d" % [sd, mn, c, nel])
		if c == 2 and nel > 0:
			# 정답이 2개면: 다른 풀이에만 쓰이는 빈 칸에 바위를 놓아 하나로 좁혀 봄
			var mine := {}
			for x in best:
				mine["%d,%d" % [x.x, x.y]] = true
			var alts := []
			for wk in sv2.wins.keys():
				for pos in String(wk).split(" "):
					if not mine.has(pos):
						alts.append(pos)
			for pos in alts:
				var xy: PackedStringArray = pos.split(",")
				var kk := int(xy[1]) * W + int(xy[0])
				if cells[kk].t != "f" or cells[kk].push:
					continue
				cells[kk].t = "rock"
				var m2 := map_dict()
				var sv3 = Solver.new(m2, hand)
				var ok3: bool = sv3.probe(best)[0]
				if ok3:
					sv3.limit_nodes = lim
					var c3: int = sv3.count(mn, 2)
					if c3 == 1 and sv3.nodes <= sv3.limit_nodes:
						c = 1
						printerr("  fixed by rock at " + pos)
						break
				cells[kk].t = "f"
		if c > 1 or nel == 0:
			continue
		print("FOUND seed=%d W=%d H=%d th=%s en=%d min=%d count=%d nodes=%d hand=%s sol=%s" % [sd, W, H, theme, ens.size(), mn, c, sv.nodes, ",".join(hand), sv.key_of(best)])
		print("MAP " + "|".join(rows()))
		print("UNDER " + under())
		print("ELEM " + elems())
	printerr("STAT built=%d fewen=%d fewspecial=%d probefail=%d" % stat)
	quit()
