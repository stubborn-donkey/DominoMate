# 도전 보스판 검사: 가방에 기본 도미노만 있어도 보스가 나오고, 정답 개수가 곡선대로이고, 시작점이 정한 수를 안 넘는지
# 실행: godot --headless --script res://tests/boss_gen_test.gd
extends SceneTree

func _init() -> void:
	seed(20261223)
	var bad := 0
	for stage in [9, 18, 27, 36]:
		for size in [8, 9, 14]:
			for rep in 3:
				var bag := []
				for i in size: bag.append({k = "n", el = "", id = i})
				var need := Rules.need_curve(stage)
				var t0 := Time.get_ticks_msec()
				@warning_ignore("integer_division")
				var m := Rules.gen(9, bag, {}, (stage - 1) / 9, need)
				var used := 0
				for line in m.sol: used += line.size()
				if used != need or m.sol.size() > Rules.STARTS_MAX or not m.enemies.any(func(e): return e.type == "boss"):
					bad += 1
					printerr("STAGE %d 가방 %d: 정답 %d개(목표 %d), 시작점 %d개, 보스 없음 또는 개수 다름, %dms" % [stage, size, used, need, m.sol.size(), Time.get_ticks_msec() - t0])
	print("PASS 보스판 만들기" if bad == 0 else "FAIL %d" % bad)
	quit(1 if bad else 0)
