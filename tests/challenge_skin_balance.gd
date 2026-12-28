# godot --headless --script tests/challenge_skin_balance.gd -- 0 25 27
extends SceneTree

class Trial extends "res://main.gd":
	func clear_run_save() -> void: pass
	func begin_map(_text: String, _hints: Array = [], _elapsed_ms := 0.0) -> void: pass
	func tele_board_start(_extra: Dictionary) -> void: pass

	func draw_pack(free: bool) -> void:
		if not free and not pay_capsule(): return
		cap_th = Rules.STAGES[stage % 9 if free else slot()-1].th
		var options := capsule_options()
		# Prefer a relic from free capsules, otherwise take the most basic pieces.
		var choice := {}
		var best_count := -1
		for opt in options:
			if free and opt.has("relic"):
				relics[opt.relic] = 1
				RelicRules.acquired(run, opt.relic)
				return
			var amount: int = opt.get("items", []).count(["n", ""])
			if amount > best_count:
				best_count = amount
				choice = opt
		for it in choice.items: add_piece(it[0], it[1])
		sort_hand()

	func solve(sample: int) -> bool:
		for line in map.sol:
			for d in line:
				var idx := hand.find_custom(func(p): return pk(p) == pk(d.p))
				while idx < 0 and coins >= capsule_price():
					draw_pack(false)
					idx = hand.find_custom(func(p): return pk(p) == pk(d.p))
				if idx < 0:
					print("missing ",sample," ",stage," ",d.p)
					return false
				map.doms.append({x=d.x,y=d.y,dir=d.dir,p=hand.pop_at(idx)})
		var sim := Rules.simulate(map, find_push_starts(map), true, relics)
		var seen := {}
		var last_hit := {}
		for h in sim.hits: last_hit[h.e] = h
		var counts := [0,0,0,0,0]
		for h in last_hit.values():
			var e: Dictionary = map.enemies[h.e]
			if e.get("dead",false) and h.t == e.deadT:
				var key := ["","water","elec","fire","fall"].find(h.el)
				if key < 0:
					print("other ", h)
					return false
				counts[key] += 1
				seen[h.e] = true
		if seen.size() != map.enemies.size():
			print("unsolved ",sample," ",stage)
			return false
		# 실제 해금 집계와 독립적으로 계산한 마지막 타격 수를 비교한다.
		var before := skin_kills.duplicate()
		record_skin_kills(sim.hits)
		for i in SKIN_KEYS.size():
			var key: String = ["none", "water", "elec", "fire"][i]
			if skin_kills[key] - before[key] != counts[i]:
				push_error("skin mismatch %d / %d / %s" % [sample, stage, key])
				return false
		if skin_kills.has("fall") or sim.hits.filter(func(h): return h.kill).size() != seen.size():
			return false
		var result := RelicRules.outcome(relics,run,lap(),hp,max_hp,map)
		RelicRules.commit(run,result,lap())
		coins += result.gain
		if not result.special.is_empty():
			var extra: Dictionary = Rules.pick(result.special)
			add_piece(extra.k, extra.el)
		var fallen := []
		for d in map.doms:
			if d.get("fell",false): fallen.append(d)
			elif not d.get("fixed",false): hand.append(d.p)
		if relics.has("recycle") and fallen.size() > 0:
			var item: Dictionary = Rules.pick(fallen).p
			add_piece(item.k,item.el)
		sort_hand()
		print("%d,%d,%d,%d,%d,%d,%d,%d" % ([sample,stage,seen.size()] + counts))
		return true

func _init():
	var args := OS.get_cmdline_user_args()
	var errors := 0
	print("sample,stage,foes,neutral,water,elec,fire,fall")
	for sample in range(int(args[0]),int(args[1])):
		var g := Trial.new()
		g.title = Control.new()
		seed(317000+sample)
		g.new_run()
		while true:
			if not g.solve(sample):
				errors += 1
				break
			if g.stage >= int(args[2]): break
			g.draw_pack(true)
			g.stage += 1
			g.start_stage()
		g.title.free()
		g.piece_info.free()
		g.free()
	quit(int(errors > 0))
