# COUNT=12 FIRST=1 godot --headless -s tests/release_economy_sim.gd -- --test-mode
# 정답 경로의 구매 가능성만 검사한다. 경로가 막혀도 다른 해법이나 부분 처치로 진행할 수 있다.
extends "res://tests/challenge_floor_sim.gd"

func _init():
	assert("--test-mode" in OS.get_cmdline_user_args())
	var first := maxi(1, int(OS.get_environment("FIRST")))
	for id in range(first, first + maxi(1, int(OS.get_environment("COUNT")))):
		for mode in ["efficient", "fees", "waste"]:
			if not trial_run(id, mode):
				quit(1)
				return
		cache.clear()
	quit()

func trial_run(id: int, mode: String) -> bool:
	g = Game.new()
	for p in [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]:
		g.add_piece(p[0], p[1])
	var ok := true
	for st in range(1, 37):
		key_seed = id * 100000 + st * 100
		g.stage = st
		g.run.shop_draws = 0
		var slot: int = g.slot()
		var th: String = Rules.STAGES[slot-1].th
		var el: String = Rules.THE.get(th, "")
		if el != "" and not g.hand.any(func(p): return p.el == el):
			g.add_piece("n", el)
		var need := Rules.need_curve(st)
		seed(key_seed)
		var start := Time.get_ticks_msec()
		var m := Rules.gen(slot, g.hand, {}, g.lap(), need)
		var elapsed := Time.get_ticks_msec() - start
		if m.is_empty():
			printerr("EMPTY ", id, " ", mode, " ", st)
			ok = false
			break
		var used := []
		var count := 0
		for line in m.sol:
			for x in line:
				count += 1
				if x.pi >= 0: used.append(g.hand[x.pi].id)
				m.doms.append({x=x.x,y=x.y,dir=x.dir,p=x.p,fixed=false})
		Rules.simulate(m, Game.find_push_starts(m), true, {})
		var result := Game.RelicRules.outcome({}, {}, g.lap(), 5, 5, m)
		if result.loss or count != need or count != used.size() + m.extra:
			printerr("INVALID ", id, " ", mode, " ", st, " ", result.loss, " ", count, "/", need)
			ok = false
			break
		var before: int = g.coins
		var fee := 0
		if mode == "fees":
			fee = Game.HINT_COST if slot in [3,6] else (g.retry_price() if slot == 8 else 0)
			if fee > g.coins: fee = 0
			g.coins -= fee
		var size0: int = g.hand.size()
		var extra := []
		while extra.size() < m.extra and g.pay_capsule():
			capsule(th, g.run.shop_draws)
			extra = Rules.usable_pieces("normal", g.hand.slice(size0))
		var gap := maxi(0, m.extra - extra.size())
		var spent: int = before - g.coins - fee
		if not gap:
			for i in m.extra: used.append(extra[i].id)
			g.hand = g.hand.filter(func(p): return not used.has(p.id))
			g.coins += result.gain
			if mode == "waste":
				for i in mini(2, g.hand.size()): g.hand.pop_front()
		print("ROW,", ",".join([id,mode,st,need,m.extra,before,spent,fee,gap,g.coins,elapsed,g.run.shop_draws]))
		if gap: break
		if st < 36: capsule(Rules.STAGES[st%9].th, 50)
	g.piece_info.free()
	g.free()
	return ok
