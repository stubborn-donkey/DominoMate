# 도전 결과 창: 코인은 다음으로 넘어갈 때만 들어오고, 재도전하면 값만 빠지는지 검사
# 실행: godot --headless --script tests/round_wallet_test.gd -- --test-mode
extends SceneTree

var bad := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	await g.new_run()
	g.stage = 4
	g.coins = 7
	await g.start_stage()
	await finish(g, 1)
	check("결과 창이 떠도 코인 그대로", g.coins == 7 and g.run.coins == 0)
	check("받을 코인 표시", g.res_panel.get_child(0).outcome.gain > 0 and not g.res_panel.get_child(0).paid)
	g.res_panel.get_child(0).retry_round()
	check("재도전은 3코인만 빠짐", g.coins == 4 and g.run.coins == 0)
	await finish(g, 1)
	g.res_panel.get_child(0).retry_round()
	check("두 번째도 3코인", g.coins == 1)
	await finish(g, 1)
	check("코인이 모자라면 재도전 불가", not g.can_retry())
	var gain: int = g.res_panel.get_child(0).outcome.gain
	g.res_panel.get_child(0).accept_round()
	check("넘어갈 때 한 번만 받음", g.coins == 1 + gain and g.run.coins == gain)
	g.settle({})   # 두 번 눌러도 다시 받지 않음
	check("두 번 정산 안 됨", g.coins == 1 + gain)
	print("PASS" if bad == 0 else "문제 %d개" % bad)
	g.queue_free()
	for i in 5: await process_frame
	# 고정 FPS 검사에서도 오디오 스레드가 재생 자원을 정리할 시간을 준다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(mini(bad, 1))

# 말 left개만 남기고 판을 끝낸 상태로 만들기
func finish(g, left: int) -> void:
	for i in g.map.enemies.size():
		if i >= left:
			g.map.enemies[i].dead = true
			g.map.enemies[i].deadT = 0.0
	g.end_stage()
	await process_frame
