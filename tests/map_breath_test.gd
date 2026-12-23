# 로딩 화면을 그리며 쉬엄쉬엄 만든 도전 맵이, 한 번에 만든 맵과 똑같은지 (쉬는 동안 다른 곳에서 난수를 써도)
# 실행: godot --headless --script res://tests/map_breath_test.gd
extends SceneTree

var rests := 0

func rest() -> void:
	rests += 1
	if rests % 7 == 0:
		await process_frame
		randomize()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var bad := 0
	for stage in [1, 9, 18, 26, 27, 36]:
		var bag := []
		for i in 16: bag.append({k = ["n", "n", "big", "split"][i % 4], el = ["", "fire", "", "water", "elec"][i % 5], id = i})
		@warning_ignore("integer_division")
		var lap: int = (stage - 1) / 9
		var slot: int = (stage - 1) % 9 + 1
		seed(stage)
		var fast := Rules.gen(slot, bag, {}, lap, Rules.need_curve(stage))
		Rules.breath = rest
		seed(stage)
		var slow: Dictionary = await Rules.gen_slow(slot, bag, {}, lap, Rules.need_curve(stage))
		Rules.breath = Callable()
		if fast.is_empty() or var_to_str(fast) != var_to_str(slow):
			bad += 1
			printerr("STAGE %d: 맵이 다름" % stage)
	print("PASS 쉬엄쉬엄 만든 맵 (%d번 쉼)" % rests if bad == 0 else "FAIL %d" % bad)
	quit(1 if bad else 0)
