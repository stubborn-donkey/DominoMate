extends SceneTree
# 도전 결과 창: 이어하기는 배치를 남기고 처음부터는 비움. 둘 다 코인은 한 번만. 판 보기·다시보기는 화면 위
var g
var bad := 0
var out := ""

func check(name: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + name)
	if not ok: bad += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(name: String) -> void:
	if out == "": return
	await frames(70)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func push() -> void:
	g.try_push()
	await process_frame
	g.anim.stop = 0.0
	g.anim.at = 1e6
	while g.phase != "result": await process_frame
	await frames(3)

func buttons() -> Array:
	return g.res_panel.get_child(0).get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion())

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): out = a.substr(8)
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
	if g.logo_layer:
		g.logo_layer.queue_free()
		g.logo_layer = null
	await g.new_run()
	g.title.visible = false
	g.screen = ""
	g.stage = 6
	g.coins = 7
	for key in Rules.RELICS.keys().slice(0, 3): g.relics[key] = 1
	await g.start_stage()
	var x: Dictionary = g.map.sol[0][0]
	g.add_piece(x.p.k, x.p.el)
	g.snap.hand = g.hand.duplicate(true)
	g.sel_key = g.pk(x.p)
	g.click_cell(x.x, x.y, x.dir)
	var laid: Array = g.layout_rows(g.map.doms)
	await push()
	check("버튼 셋", buttons().size() == 3)
	check("판 보기·다시보기가 위에", g.res_board.visible and g.res_replay.visible)
	await shot("c1-fail")
	g.res_board.pressed.emit()
	await frames(40)
	check("판 보기로 창이 숨음", g.res_hidden and g.res_k < 0.1 and not g.res_replay.visible and g.res_board.text == "결과 보기")
	await shot("c2-board")
	g.res_board.pressed.emit()
	await frames(40)
	check("다시 누르면 창이 돌아옴", g.res_k > 0.9)
	g.res_replay.pressed.emit()
	check("다시보기", g.phase == "anim" and g.replaying)
	await process_frame
	g.anim.stop = 0.0
	g.anim.at = 1e6
	while g.phase != "result": await process_frame
	await frames(3)
	var before: int = g.coins
	var price: int = g.retry_price()
	buttons()[0].pressed.emit()
	await frames(2)
	check("이어하기는 배치 그대로", g.layout_rows(g.map.doms) == laid and g.coins == before - price)
	check("놓는 중에는 위 버튼이 없음", not g.res_board.visible and not g.res_replay.visible)
	await push()
	before = g.coins
	price = g.retry_price()
	buttons()[1].pressed.emit()
	await frames(2)
	check("처음부터는 빈 판", g.layout_rows(g.map.doms).is_empty() and g.coins == before - price)
	g.coins = 0
	g.relics = {}
	g.sel_key = g.pk(x.p)
	g.click_cell(x.x, x.y, x.dir)
	await push()
	check("코인이 없으면 넘어가기만", buttons().size() == 1)
	await shot("c3-nocoin")
	for e in g.map.enemies:
		e.dead = true
		e.deadT = 0.0
	g.end_stage()
	await frames(2)
	check("전멸이면 넘어가기만", buttons().size() == 1)
	await shot("c4-clear")
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(mini(bad, 1))
