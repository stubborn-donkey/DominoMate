# godot --headless --script tests/map_search_test.gd
extends SceneTree

var start := 0
var longest := 0
var slices := 0

func pause_search():
	var elapsed := Time.get_ticks_usec() - start
	if elapsed < 8000: return
	longest = maxi(longest, elapsed)
	slices += 1
	await process_frame
	randi()
	start = Time.get_ticks_usec()

func _initialize():
	run.call_deferred()

func run():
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
		seed(key)
		slices = 0
		longest = 0
		Rules.breath = pause_search
		start = Time.get_ticks_usec()
		var result := await Rules.gen_slow(slot,bag,{},lap,need)
		Rules.breath = Callable()
		longest = maxi(longest,Time.get_ticks_usec()-start)
		assert(not expected.is_empty() and result == expected)
		assert(randf() == star_roll)
		for line in result.sol: result.doms.append_array(line)
		Rules.simulate(result,preload("res://main.gd").find_push_starts(result),true,{})
		assert(result.enemies.all(func(e):return e.get("dead",false)))
		print("stage %d, slices %d, longest %.1f ms" % [stage,slices+1,longest/1000.])
	print("PASS seeded search, interference, solutions and star roll")
	quit()
