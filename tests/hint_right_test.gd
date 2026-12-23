extends SceneTree
# 맞게 놓은 칸은 힌트로 나오지 않아야 함. 저장된 정답과 종류나 방향이 달라도 깨지면 맞힌 것 (12-24)
var g
var bad := 0

func check(name: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("FAIL ", name)

func _initialize() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 20: await process_frame
	var swapped := 0
	var needed := 0
	var slowest := 0
	for lv in Rules.LEVELS.size():
		g.start_level(lv)
		var id: String = Rules.level_id(lv)
		var sol: Array = []
		for line in g.map.sol: sol.append_array(line)
		var full: Array = g.hand.duplicate()
		for k in sol.size():
			var s: Dictionary = sol[k]
			for p in full:
				for dir in 8:
					if dir != s.dir and g.pk(p) != g.pk(s.p): continue   # 하나만 바꿔 봄
					g.map.doms = g.map.doms.filter(func(d): return d.get("fixed", false))
					g.hand = full.duplicate()
					g.hand.erase(p)
					g.map.doms.append({x = s.x, y = s.y, dir = dir, p = p})
					var t := Time.get_ticks_usec()
					var got: bool = g.hint_matches(s)
					slowest = maxi(slowest, Time.get_ticks_usec() - t)
					# 따로 계산한 답: 나머지를 정답대로 채울 수 있고, 밀면 전멸하는지
					var rest: Array = g.hand.duplicate()
					var plan := [{x = s.x, y = s.y, dir = dir, p = p}]
					var enough := true
					for o in sol:
						if o == s: continue
						var at := rest.find_custom(func(q): return g.pk(q) == g.pk(o.p))
						if at < 0: enough = false
						else: rest.remove_at(at)
						plan.append({x = o.x, y = o.y, dir = o.dir, p = o.p})
					var want: bool = enough and g.plan_wins(plan)
					check("%s 칸 %d,%d 방향 %d %s: 나온 값 %s" % [id, s.x, s.y, dir, g.pk(p), got], got == want)
					if want and (dir != s.dir or g.pk(p) != g.pk(s.p)):
						swapped += 1
						g.hint_list = []
						var n = g.next_hint()
						check("%s 맞힌 칸이 힌트로 나옴" % id, n == null or g.map.sol[n[0]][n[1]] != s)
					elif not enough: needed += 1
	print("달라도 맞는 배치 %d가지, 다른 칸에 필요한 도미노라 틀린 배치 %d가지, 계산 최대 %.1fms" % [swapped, needed, slowest / 1000.0])
	check("다른 배치도 맞힌 것으로 본 경우가 있음", swapped > 0)
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(mini(bad, 1))
