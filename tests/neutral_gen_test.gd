extends SceneTree
const Game = preload("res://main.gd")

func _init():
	var counts := {}
	var bag := []
	for i in 20:
		var piece := {k="n", el="", id=i}
		if i >= 15:
			piece.k = ["big","split","n","n","n"][i-15]
			piece.el = ["","","fire","water","elec"][i-15]
		bag.append(piece)
	for stage in range(1,19):
		var slot := (stage-1)%9+1
		for sample in 10:
			seed(33000 + stage*100 + sample)
			var m := Rules.gen(slot,bag,{},floori((stage-1)/9.0),Rules.need_curve(stage))
			if not counts.has(m.theme): counts[m.theme] = {n=0,big=0,split=0}
			for d in m.doms:
				assert(d.fixed and d.p.fixed and d.p.el=="")
				counts[m.theme][d.p.k] += 1
			for line in m.sol:
				m.doms.append_array(line)
			Rules.simulate(m, Game.find_push_starts(m), true, {})
			if m.enemies.any(func(e): return not e.get("dead",false)) or m.doms.any(func(d): return not d.get("fell",false)):
				print("Failed ",stage," ",sample)
				quit(1)
				return
	print(counts)
	for th in ["normal","pond","elec","lava","boss"]:
		if not counts.has(th) or counts[th].values().min() == 0:
			quit(1)
			return
	print("PASS: 180 challenge maps, all neutral shapes and solutions")
	quit()
