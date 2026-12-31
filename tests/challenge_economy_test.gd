extends SceneTree
const RelicRules = preload("res://relic_rules.gd")

func _initialize():
	go.call_deferred()

func go():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 4: await process_frame
	assert(g.test_session)
	seed(2120)
	var enemies := []
	for reward in [1,2,3,4,4,5,5,6]:
		enemies.append({dead=true})
		var board := {enemies=enemies,doms=[]}
		assert(RelicRules.outcome({}, {}, 0, 5, 5, board).gain == reward+2)
		enemies.append({type="pawn"})
		assert(RelicRules.outcome({coin=1}, {}, 0, 5, 5, board).gain == reward+1)
		enemies.pop_back()
	await g.new_run(false)
	g.hand.clear()
	g.stage = 10
	g.coins = 0
	await g.start_stage()
	assert(g.map.need == 8 and g.hand.is_empty() and g.no_challenge_move())
	assert(not g.pay_capsule() and g.capsule_price() == 4)
	g.try_push()
	g.popup.buttons[0].pressed.emit()
	assert(g.phase == "place")
	g.coins = 50
	assert(not g.no_challenge_move())
	g.gacha("shop")
	g.gacha_skip()
	g.capsule_cards[0].get_parent().pressed.emit()
	for i in 35: await process_frame
	var data = g.read_run_save()
	assert(data.coins == 46 and data.run.shop_draws == 1)
	g.resume_run(data)
	assert(g.capsule_price() == 5)
	g.retry()
	assert(g.coins == 43 and g.capsule_price() == 5)
	for cost in [5,6,7,8,8]:
		var before = g.coins
		assert(g.capsule_price() == cost and g.pay_capsule() and g.coins == before-cost)
	g.stage = 21
	g.hand.clear()
	await g.start_stage()
	assert(g.capsule_price() == 4 and g.map.need == 14)
	assert(g.hand.size() == 1 and g.hand[0].el == "water")
	g.stage = 27
	g.coins = 0
	g.hand.clear()
	await g.start_stage()
	assert(g.map.need == 16 and g.hand.is_empty())
	g.try_push()
	g.popup.buttons[1].pressed.emit()
	assert(g.phase == "result" and g.kills == 0)
	print("PASS challenge economy")
	g.queue_free()
	for i in 6: await process_frame
	# 종료할 때 오디오 스레드의 자원 해제를 기다린다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit()
