# 적을 남긴 판의 결과 창이, 적이 더 적은 다음 판의 결과 때 다시 그려지지 않는지 확인
#  (예전에는 옛 창이 지워지기 직전에 새 판의 말 목록을 읽어 없는 번호를 찾았음)
extends SceneTree

func _initialize() -> void:
	var m = load("res://main.gd").new()
	root.add_child(m)
	await create_timer(0.5).timeout
	if m.logo_layer:
		m.logo_layer.queue_free()
		m.logo_layer = null
	await m.new_run()
	m.title.visible = false
	m.screen = ""
	for r in 6:
		m.hp = 5
		m.stage = [6, 1][r % 2]
		await m.start_stage()
		var x: Dictionary = m.map.sol[0][0]
		m.add_piece(x.p.k, x.p.el)   # 가방에 없는 도미노가 정답에 들 수 있어 하나 줌
		m.sel_key = m.pk(x.p)
		m.click_cell(x.x, x.y, x.dir)
		m.try_push()
		await process_frame
		assert(m.anim != null)
		m.anim.stop = 0.0
		m.anim.at = 1e6
		while m.phase != "result":
			await process_frame
		assert(m.res_panel.get_child_count() == 1, "옛 결과 창이 아직 붙어 있음")
		await create_timer(0.1).timeout
	print("PASS only the current result panel stays attached")
	quit()
