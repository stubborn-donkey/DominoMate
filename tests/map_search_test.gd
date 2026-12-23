# godot --headless --script tests/map_search_test.gd
extends SceneTree

func _init():
	var bag := []
	for j in 24:
		bag.append({k="n",el=["","","","","fire","elec","water",""][j%8],id=j})
	for stage: int in [1,9,16,27,44,54,90]:
		var slot := (stage-1)%9+1
		var lap := floori((stage-1)/9.)
		var need := Rules.need_curve(stage)
		var key := stage*1000+123
		seed(key)
		var expected := Rules.gen(slot,bag,{},lap,need)
		var star_roll := randf()
		var search := Rules.MapSearch.new(slot,bag,{},lap,need,key)
		var frames := 0
		var longest := 0
		var work := 0
		while true:
			var start := Time.get_ticks_usec()
			var done := search.advance(8000)
			var elapsed := Time.get_ticks_usec()-start
			longest = maxi(longest,elapsed)
			work += elapsed
			frames += 1
			if done: break
			randi() # 효과음 등 다른 소비자가 있어도 결과는 같아야 한다.
		assert(not expected.is_empty() and search.result == expected)
		assert(search.dice.unit() == star_roll)
		var m := search.result.duplicate(true)
		for line in m.sol: m.doms.append_array(line)
		Rules.simulate(m,preload("res://main.gd").find_push_starts(m),true,{})
		assert(m.enemies.all(func(e):return e.get("dead",false)))
		print("stage %d, slices %d, work %.1f ms, longest %.1f ms" % [stage,frames,work/1000.,longest/1000.])
	print("PASS seeded search, interference, solutions and star roll")
	quit()
