extends SceneTree
# 실패한 뒤 "이어하기"가 놓은 배치를 그대로 되살리는지
var g
var bad := 0

func check(name: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + name)
	if not ok: bad += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func put(s: Dictionary, dir: int) -> void:
	g.sel_key = g.pk(s.p)
	g.click_cell(s.x, s.y, dir)

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await frames(90)
	root.get_texture().get_image().save_png("/tmp/kept/%s.png" % name)

func push_to_end() -> void:
	g.try_push()
	await process_frame
	g.anim.stop = 0.0
	g.anim.at = 1e6
	while g.phase != "result": await process_frame
	await frames(3)

func button(node: Node, text: String) -> Button:
	for b in node.find_children("*", "Button", true, false):
		if b.text == text: return b
	return null

func _initialize() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	if g.logo_layer:
		g.logo_layer.queue_free()
		g.logo_layer = null
	g.tele.enabled = false
	# 모든 스테이지: 정답에서 마지막 하나만 틀리게 놓고 민 뒤, 이어하기 → 그 하나만 고치면 깨짐
	var broken := []
	var tested := 0
	for i in Rules.LEVELS.size():
		g.start_level(i)
		var sol := []
		for line in g.map.sol: sol.append_array(line)
		var last: Dictionary = sol[-1]
		for s in sol: put(s, (int(s.dir) + 4) % 8 if s == last else s.dir)
		if g.push_starts().is_empty(): continue
		var want: Array = g.layout_rows(g.map.doms)
		var bag: int = g.hand.size()
		await push_to_end()
		if g.stage_result == null or not g.stage_result.failed: continue
		tested += 1
		if i == 14:
			await shot("1-fail")
			check("결과창에서 카메라 버튼 숨김", not g.whole_btn.visible)
			check("다시 시작 버튼", button(g.stage_result,"다시 시작") != null)
			var view := button(g.stage_result, "판 보기")
			var replay := button(g.stage_result, "다시보기")
			check("보기 버튼 나란히 표시", replay.position.x == view.position.x + view.size.x + 4)
			view.pressed.emit()
			check("판 보기 전환", view.text == "결과 보기" and not replay.visible)
			view.pressed.emit()
		button(g.stage_result, "배치 수정").pressed.emit()
		await frames(2)
		var same: bool = g.layout_rows(g.map.doms) == want and g.hand.size() == bag and g.phase == "place"
		same = same and not g.map.doms.any(func(d): return d.get("fell", false)) and g.kills == 0
		same = same and g.drafts.has(Rules.level_id(i))
		if i == 14: await shot("2-kept")
		put(last, last.dir)
		if not same or not g.plan_wins(g.map.doms.filter(func(d): return not d.get("fixed", false))):
			broken.append(Rules.level_id(i))
	check("스테이지 %d판: 배치가 그대로, 하나만 고치면 깨짐 %s" % [tested, broken], broken.is_empty() and tested > 40)
	# 처음부터는 빈 판
	g.drafts.clear()
	g.start_level(14)
	put(g.map.sol[0][0], g.map.sol[0][0].dir)
	var full: int = g.hand.size() + 1
	if g.push_starts().is_empty(): g.pre_push = g.map.duplicate(true)
	else: await push_to_end()
	g.close_stage_result()
	g.retry()
	check("처음부터는 빈 판", g.layout_rows(g.map.doms).is_empty() and g.hand.size() == full)
	# 도전 모드: 코인은 한 번만 빠지고 배치는 그대로
	await g.new_run()
	g.title.visible = false
	g.screen = ""
	g.stage = 6
	await g.start_stage()
	g.coins = 20
	var x: Dictionary = g.map.sol[0][0]
	g.add_piece(x.p.k, x.p.el)
	g.snap.hand = g.hand.duplicate(true)
	put(x, x.dir)
	var laid: Array = g.layout_rows(g.map.doms)
	await push_to_end()
	await shot("3-challenge")
	var coins: int = g.coins
	var cost: int = g.retry_price()
	var panel = g.res_panel.get_child(0)
	panel.retry_round()
	await frames(2)
	check("도전 모드도 배치 그대로", laid.size() == 1 and g.layout_rows(g.map.doms) == laid)
	check("도전 모드 코인은 한 번만 차감", g.coins == coins - cost)
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(mini(bad, 1))
