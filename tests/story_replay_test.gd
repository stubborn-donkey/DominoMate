# 가이드 → 스토리에서 다시보기. XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/story_replay_test.gd -- --test-mode
# 화면도 찍으려면 --headless 대신 --rendering-driver opengl3, 끝에 --shots=폴더
extends SceneTree
var g
var shots := ""
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.trim_prefix("--shots=")
	run.call_deferred()
func wait(n: int) -> void:
	for i in n: await process_frame
func snap(name: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + name + ".png")
func tap(at: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = root.get_final_transform() * at
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		await process_frame
func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	g.sfx.mute = true
	if g.logo_layer: g.leave_logo()
	await wait(40)
	g.open_guide()
	g.guide_tab(6)
	await wait(3)
	await snap("1")
	await tap(g.book.play_btn.get_global_rect().get_center())
	assert(g.story != null, "첫 이야기가 열림")
	await wait(75)
	await snap("2")
	await tap(Vector2(200, 120))
	assert(g.story != null, "첫 탭은 안내만")
	await wait(15)
	await snap("ask")
	await tap(Vector2(200, 120))
	await wait(2)
	assert(g.story == null and g.help.visible and g.title.visible, "건너뛰면 가이드로")
	for page in range(1, 7):
		g.book.select_page(page)
		await wait(2)
		assert(not g.book.play_btn.visible, "아직 안 본 장면은 잠김")
	g.book.select_page(3)
	await wait(2)
	await snap("3")
	for key in ["normal", "pond", "elec", "lava", "mix"]: g.memories_seen[key] = true
	g.stars[Rules.LEVELS.size() - 1] = 1
	for page in range(1, 7):
		g.book.select_page(page)
		await wait(2)
		await snap("open%d" % page)
		await tap(g.book.play_btn.get_global_rect().get_center())
		assert(g.story != null and g.story.key == g.book.STORIES[page])
		if page > 1:
			g.story.finish()
			await wait(2)
		else:
			while g.story: await process_frame
		assert(g.story == null and g.help.visible and g.stage_result == null, "끝나면 가이드로")
	print("PASS story replay")
	quit()
