# 도전 모드 비교 실험: 보유 도미노로 맵을 만드는 지금 방식(old)과, 단계 번호만으로 만드는 방식
#  base = 기본 1칸 + 테마 속성 1개,  div4 = 속성 도미노 (단계 ÷ 4)개,  lap = 속성 도미노를 바퀴 수만큼 (1바퀴 1개, 2바퀴 2개 ...)
# 실행: FIRST=1 COUNT=4 godot --headless --script res://tests/challenge_bag_free_sim.gd -- --test-mode
#  KIND=run(36단계까지 이어서) 또는 hand(정해진 가방으로 한 판씩)
# 플레이어는 컴퓨터: 정답 배치에서 시작해 없는 도미노를 바꿔 끼우고, 빼고, 돌려 보며 피해가 가장 작은 배치를 찾음
extends SceneTree
const Game = preload("res://main.gd")
const EVALS := 220
var g
var evals := 0

# 단계 번호만으로 정한 "정답용 가방"
static func plan(stage: int, mode: String) -> Array:
	var need := Rules.need_curve(stage)
	var th: String = Rules.STAGES[(stage - 1) % 9].th
	var k := 0
	if th != "normal":
		@warning_ignore("integer_division")
		var q := stage / 4
		k = {base = 0 if th == "boss" else 1, div4 = maxi(q, 0 if th == "boss" else 1), lap = (stage - 1) / 9 + 1}[mode]
	var a := []
	for i in need:
		var el := ""
		if i < k: el = ["fire", "water", "elec"][i % 3] if th == "boss" else Rules.THE[th]
		a.append({k = "n", el = el, id = -1000 - i})
	return a

func tag(p: Dictionary) -> String:
	return p.k + ":" + p.el

# 놓기 목록 [{x,y,dir,p(없으면 null)}] 을 밀어 본 결과
func score(m: Dictionary, set: Array) -> Dictionary:
	evals += 1
	var b := {W = m.W, H = m.H, cells = m.cells, enemies = m.enemies.duplicate(true), doms = m.doms.duplicate(true), balls = m.balls.duplicate(true)}
	var n0: int = b.doms.size()
	var starts := []
	for s in set:
		if s.p != null:
			if m.cells[s.y * m.W + s.x].push: starts.append(b.doms.size())
			b.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p, fixed = false})
	if starts.is_empty(): return {loss = 99, v = 0.0, spent = [], gain = 0, boss = true}
	Rules.simulate(b, starts, true, {})
	var loss := 0
	var kills := 0
	var boss := false
	for e in b.enemies:
		if e.get("dead", false): kills += 1
		else:
			loss += 3 if e.type == "boss" else 1
			if e.type == "boss": boss = true
	var spent := []
	var v := 0.0
	for i in range(n0, b.doms.size()):
		if b.doms[i].get("fell", false):
			spent.append(b.doms[i].p.id)
			v += 1.0 + (0.3 if b.doms[i].p.k != "n" or b.doms[i].p.el != "" else 0.0)
	@warning_ignore("integer_division")
	return {loss = loss, v = v, spent = spent, gain = mini(4, kills) + maxi(kills - 4, 0) / 2 + (2 if loss == 0 else 0), boss = boss}

func cost(r: Dictionary) -> float:
	return r.loss * 100.0 + r.v   # 도미노를 아끼려고 일부러 맞지는 않음

# 가방으로 정답 자리를 채우고 고쳐 봄. 돌려주는 값 = 가장 좋은 결과
func solve(m: Dictionary, hand: Array, budget := EVALS) -> Dictionary:
	var top := {loss = 99, v = 0.0}
	for round in 2:
		var rest := hand.duplicate()
		var set := []
		var lines: Array = m.sol.duplicate()
		if round == 1: lines.reverse()
		for line in lines:
			for s in line: set.append({x = s.x, y = s.y, dir = s.dir, p = null, w = tag(s.p)})
		for pass_i in 4:   # 똑같은 것 → 같은 모양 기본 → 같은 모양 아무거나 → 아무거나
			for s in set:
				if s.p != null: continue
				for j in rest.size():
					var p: Dictionary = rest[j]
					var ok: bool = tag(p) == s.w if pass_i == 0 else (p.k == "n" and p.el == "" if pass_i == 1 else (p.k == "n" if pass_i == 2 else true))
					if m.theme == "normal" and (p.el != "" or p.k == "split"): ok = false
					if ok:
						s.p = p
						rest.remove_at(j)
						break
		var cur := score(m, set)
		if cost(cur) < cost(top): top = cur
		if rest.is_empty() and set.is_empty(): break
		for i in budget / 2:
			var nset := set.duplicate(true)
			var nrest := rest.duplicate()
			var s: Dictionary = nset[randi() % nset.size()]
			var roll := randf()
			if roll < 0.35:
				if s.p == null: continue
				nrest.append(s.p)
				s.p = null
			elif roll < 0.8:
				if nrest.is_empty(): continue
				var j := randi() % nrest.size()
				var p: Dictionary = nrest[j]
				if m.theme == "normal" and (p.el != "" or p.k == "split"): continue
				if s.p != null and tag(p) == tag(s.p): continue
				nrest.remove_at(j)
				if s.p != null: nrest.append(s.p)
				s.p = p
			else:
				if s.p == null: continue
				s.dir = (int(s.dir) + (1 if randf() < 0.5 else 7)) % 8
			var r := score(m, nset)
			if cost(r) <= cost(cur) + (0.35 if randf() < 0.5 else 0.0):
				set = nset
				rest = nrest
				cur = r
				if cost(cur) < cost(top): top = cur
	return top

# 지금 모자란 자리에 맞는 카드, 아니면 도미노가 많은 카드. 체력이 2 이하면 회복 카드. 유물은 고르지 않음
func capsule(th: String, want: Dictionary) -> void:
	g.cap_th = th
	var best = null
	var bs := -1.0
	for o in g.capsule_options():
		var sc := 0.0
		if o.has("heal"): sc = 9.0 if g.hp <= 2 else 0.5
		for it in o.get("items", []):
			sc += 1.0 + (1.2 if want.has(it[0] + ":" + it[1]) else 0.0)
		if sc > bs:
			bs = sc
			best = o
	if best.has("heal"): g.hp = mini(5, g.hp + best.heal)
	for it in best.get("items", []): g.add_piece(it[0], it[1])

func lacking(m: Dictionary, hand: Array) -> Dictionary:
	var have := {}
	for p in hand: have[tag(p)] = have.get(tag(p), 0) + 1
	var out := {}
	for line in m.sol:
		for s in line:
			var t := tag(s.p)
			if have.get(t, 0) > 0: have[t] -= 1
			else: out[t] = out.get(t, 0) + 1
	return out

func make(stage: int, mode: String, key: int) -> Dictionary:
	seed(key)
	@warning_ignore("integer_division")
	var m := Rules.gen((stage - 1) % 9 + 1, g.hand if mode == "old" else plan(stage, mode), {}, (stage - 1) / 9, Rules.need_curve(stage))
	return m

func fresh() -> void:
	g = Game.new()
	for p in [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]: g.add_piece(p[0], p[1])

func drop() -> void:
	g.piece_info.free()
	g.free()

func play(id: int, mode: String, waste: int) -> void:
	fresh()
	var st := 1
	var again := 0
	while st <= 36:
		var th: String = Rules.STAGES[(st - 1) % 9].th
		var el: String = Rules.THE.get(th, "")
		if el != "" and not g.hand.any(func(p): return p.el == el): g.add_piece("n", el)
		var key := id * 100000 + st * 100 + again * 7
		var t := Time.get_ticks_msec()
		var m := make(st, mode, key)
		t = Time.get_ticks_msec() - t
		g.run.shop_draws = 0
		var size0: int = g.hand.size()
		var coin0: int = g.coins
		var r := solve(m, g.hand)
		var first: int = r.loss
		var n := 0
		while r.loss > 0 and n < 6 and g.pay_capsule():
			n += 1
			capsule(th, lacking(m, g.hand))
			var r2 := solve(m, g.hand)
			if cost(r2) < cost(r): r = r2
		var lack := lacking(m, g.hand)
		var lack_el := 0
		for q in lack:
			if not q.ends_with(":"): lack_el += lack[q]
		if r.loss == 99: r = {loss = m.enemies.size(), v = 0, spent = [], gain = 0, boss = m.enemies.any(func(e): return e.type == "boss")}
		g.hand = g.hand.filter(func(p): return not r.spent.has(p.id))
		for j in mini(waste, g.hand.size()): g.hand.pop_front()
		g.hp -= r.loss
		g.coins += r.gain
		print("ROW,", ",".join([id, mode, waste, st, again, Rules.need_curve(st), m.enemies.size(), size0, coin0, first, n, r.loss, r.spent.size(), lack_el, g.hp, g.coins, g.hand.size(), t, m.get("rooms", "-")]))
		if g.hp <= 0: break
		if r.boss:
			again += 1
			if again > 3: break
		else:
			if th == "boss": g.hp = mini(5, g.hp + 2)
			again = 0
			st += 1
		var nt: String = Rules.STAGES[(st - 1) % 9].th
		capsule(nt, {"n:" + Rules.THE.get(nt, "-"): true})
	drop()

# 가방을 정해 놓고 한 판: 특수 도미노가 실제로 이득인지
func hands(id: int) -> void:
	for st in [12, 15, 21, 24]:
		var need := Rules.need_curve(st)
		var el: String = Rules.THE[Rules.STAGES[(st - 1) % 9].th]
		for h in [["여유 기본+3", need + 3, 0, 0], ["딱 맞음", need, 0, 0], ["기본-3", need - 3, 0, 0], ["기본-3 갈래2", need - 3, 2, 0], ["기본-3 2칸2", need - 3, 0, 2], ["기본-5", need - 5, 0, 0]]:
			for mode in ["old", "base", "div4", "lap"]:
				g = Game.new()
				g.add_piece("n", el)
				for i in h[1] - 1: g.add_piece("n", "")
				for i in h[2]: g.add_piece("split", "")
				for i in h[3]: g.add_piece("big", "")
				var m := make(st, mode, id * 1000 + st)
				var r := solve(m, g.hand, EVALS * 3)
				print("HAND,", ",".join([id, mode, st, h[0], need, mini(r.loss, m.enemies.size()), r.get("spent", []).size(), m.enemies.size()]))
				drop()

func _init() -> void:
	assert("--test-mode" in OS.get_cmdline_user_args())
	var first := int(OS.get_environment("FIRST"))
	for id in range(first, first + maxi(1, int(OS.get_environment("COUNT")))):
		if OS.get_environment("KIND") == "hand": hands(id)
		else:
			for mode in ["old", "base", "div4", "lap"]:
				for waste in [0, 2]: play(id, mode, waste)
	quit()
