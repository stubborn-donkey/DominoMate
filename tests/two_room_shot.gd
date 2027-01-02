# 도전 모드 두 방 맵을 실제 게임 화면으로 찍기: 처음 모습, 정답을 놓은 모습, 민 뒤
# 실행: xvfb-run godot --rendering-driver opengl3 --resolution 1280x576 --script res://tests/two_room_shot.gd -- --test-mode --lang=ko --shots=폴더
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var dir := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): dir = a.split("=")[1]
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await create_timer(1.0).timeout
	g.title.visible = false
	for shot in [[6, "twin", 11], [8, "gate", 3], [26, "gate", 7]]:
		g.stage = shot[0]
		g.mode = "challenge"
		g.dev_fill()
		Rules.room_force = shot[1]
		seed(shot[2])
		await g.start_stage()
		await create_timer(5.0).timeout
		await save(dir + "/%d-%s-1.png" % [shot[0], shot[1]])
		for line in g.map.sol:
			for s in line:
				g.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
		g.board.build_dynamic()
		await create_timer(1.0).timeout
		await save(dir + "/%d-%s-2.png" % [shot[0], shot[1]])
		g.try_push()
		await create_timer(3.0).timeout
		await save(dir + "/%d-%s-3.png" % [shot[0], shot[1]])
		for i in 60:
			if g.phase != "anim": break
			await create_timer(1.0).timeout
		await create_timer(2.0).timeout
		await save(dir + "/%d-%s-4.png" % [shot[0], shot[1]])
		print(shot, " phase ", g.phase, " left ", g.map.enemies.filter(func(e): return not e.get("dead", false)).size())
	quit()

func save(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
