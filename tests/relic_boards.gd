# 도전 1~27판의 정답 및 한 곳을 45도 틀린 배치를 실제 규칙으로 실행한다.
# XDG_DATA_HOME=/tmp/relic_lab godot --headless --script tests/relic_boards.gd -- /tmp/boards.jsonl
extends SceneTree
const Game = preload("res://main.gd")

func outcome(board: Dictionary, buffs: Dictionary, wrong: int, turn: int) -> Array:
	var m := board.duplicate(true)
	if wrong >= 0:
		m.doms[wrong].dir = (m.doms[wrong].dir + turn + 8) % 8
	var sim := Rules.simulate(m, Game.find_push_starts(m), true, buffs)
	var damage := 0
	var kills := 0
	var boss := false
	var water := false
	for e in m.enemies:
		if e.get("dead", false):
			kills += 1
			for hit in e.hits:
				if hit.t == e.deadT and hit.el == "water":
					water = true
		elif e.type == "boss":
			damage += 3
			boss = true
		else:
			damage += 1
	var used := 0
	var special := false
	for d in m.doms:
		if d.get("fell", false) and not d.get("fixed", false):
			used += 1
			if d.p.k != "n":
				special = true
	return [damage, kills, int(boss), int(water), sim.falls.size(), used, int(special)]

func _init():
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var errors := 0
	for stage in range(1,28):
		for sample in 6:
			seed(20261000 + stage*100 + sample)
			var bag := []
			for i in 20:
				var piece := {k="n", el="", id=i}
				if i >= 15:
					piece.k = ["big","split","n","n","n"][i-15]
					piece.el = ["","","fire","water","elec"][i-15]
				bag.append(piece)
			var slot := (stage-1)%9+1
			var m := Rules.gen(slot,bag,{},floori((stage-1)/9.0),Rules.need_curve(stage))
			var start: int = m.doms.size()
			for line in m.sol:
				for d in line:
					m.doms.append(d)
			var runs := []
			for buffs in [{},{fire=true},{shock=true},{fire=true,shock=true}]:
				var results := [outcome(m,buffs,-1,0)]
				for i in range(start,m.doms.size()):
					for turn in [-1,1]:
						results.append(outcome(m,buffs,i,turn))
				runs.append(results)
			if runs[0][0][0] != 0 or runs[0].size()<3:
				errors += 1
			file.store_line(JSON.stringify([stage,m.doms.size()-start,runs]))
		file.flush()
		print(stage," errors ",errors)
	quit(int(errors>0))
