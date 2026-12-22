# godot --headless --script tests/skin_balance.gd
extends SceneTree
const Game = preload("res://main.gd")
const KEYS = ["", "water", "elec", "fire"]

func _init():
	print("stage,theme,foes,neutral,water,elec,fire,duplicates")
	var errors := 0
	for i in Rules.LEVELS.size():
		var m := Rules.gen_level(i)
		for line in m.sol:
			for d in line:
				m.doms.append(d.duplicate(true))
		var sim := Rules.simulate(m, Game.find_push_starts(m), true, {})
		var counts := [0, 0, 0, 0]
		var seen := {}
		var duplicates := 0
		for h in sim.hits:
			if h.kill:
				if seen.has(h.e):
					duplicates += 1
				seen[h.e] = true
				var key := KEYS.find(h.el)
				if key < 0:
					errors += 1
					continue
				counts[key] += 1
		if seen.size() != m.enemies.size() or duplicates:
			errors += 1
		print("%d,%s,%d,%d,%d,%d,%d,%d" % ([i+1, Rules.group_of(i), m.enemies.size()] + counts + [duplicates]))
	quit(int(errors > 0))
