# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/theme_ring_test.gd
# 화면을 찍을 때는 --headless 대신 xvfb 로 띄우고 뒤에 -- --shots=/tmp/폴더 를 붙임 (매 프레임 저장)
extends SceneTree

var game
var ring
var bad := 0
var shots := ""
var shot := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	run.call_deferred()

func check(what: String, ok: bool) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok: bad += 1

func frames(n: int) -> void:
	for j in n:
		await process_frame
		if shots != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d.png" % [shots, shot])
			shot += 1

func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	root.push_input(e, true)

func swipe(from: Vector2, dx: float, n := 8, hold := 0) -> void:
	mouse(from, true)
	for j in n:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = from + Vector2(dx * (j + 1) / n, 0)
		m.global_position = m.position
		root.push_input(m, true)
		await frames(1)
	await frames(hold)
	mouse(from + Vector2(dx, 0), false)
	await frames(1)

func tap(at: Vector2) -> void:
	mouse(at, true)
	await frames(1)
	mouse(at, false)
	await frames(1)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	game.sfx.mute = true
	if game.logo_layer: game.leave_logo()
	var keep := shots
	shots = ""
	await frames(45)
	for th in ["tutorial", "normal"]:
		for i in Rules.theme_levels(th): game.stars[i] = 7
	game.memories_seen = {normal = true, pond = true}
	game.show_screen("themes")
	ring = game.theme_ring
	await frames(3)
	shots = keep
	check("처음엔 지금 깰 땅(연못)이 앞", ring.key() == "pond")
	await frames(20)
	var mid: Vector2 = ring.picture(ring.front()).get_center()
	var beside: Rect2 = ring.picture(3)
	await tap(Vector2(minf(ring.size.x - 12., beside.get_center().x + beside.size.x * .3), beside.get_center().y))
	await frames(75)
	check("오른쪽 땅을 누르면 → 능선", ring.key() == "elec" and ring.settled())
	check("앞에 온 땅만 처음부터 움직임", ring.moving == 3 and game.theme_frame > 0 and game.theme_frame < 26)
	await swipe(mid, -60, 4)
	await frames(75)
	check("짧게 휙 넘겨도 다음 땅 → 용암", ring.key() == "lava" and ring.settled())
	await swipe(mid, -170, 12, 6)
	await frames(75)
	check("끌어서 → 왕궁", ring.key() == "mix")
	await swipe(mid, -170, 12, 6)
	await frames(75)
	check("끝에서 더 넘기면 처음(튜토리얼)으로 이어짐", ring.key() == "tutorial" and ring.turn == 6.)
	check("넘기기만 하고 들어가지는 않음", game.screen == "themes" and game.tr_t0 < 0)
	await swipe(mid, 170, 12, 6)
	await frames(75)
	check("거꾸로도 이어짐", ring.key() == "mix")
	await swipe(mid, -20, 4, 6)
	await frames(45)
	check("조금 끌다 놓으면 제자리", ring.key() == "mix")
	await tap(mid)
	await frames(2)
	check("잠긴 땅을 누르면 창 없이 흔들리며 조건 강조", ring.nope > 0. and game.popup == null and not game.modal.visible and game.screen == "themes")
	check("조건 글", ring.condition(5).contains("13"))
	await frames(30)
	await frames(5)
	var side: Rect2 = ring.picture(0)
	await tap(Vector2(minf(ring.size.x - 12., side.get_center().x + side.size.x * .3), side.get_center().y))
	await frames(75)
	check("옆에 보이는 땅을 누르면 앞으로 옴", ring.key() == "tutorial" and game.screen == "themes")
	ring.step(1)
	await frames(75)
	check("이름표 값", ring.plate.accessibility_name.contains("39/39"))
	await tap(ring.plate.get_global_rect().get_center())
	await frames(1)
	check("화면을 덮는 전환 없이 땅이 옮겨 감", game.theme_entry != null and game.tr_t0 < 0 and game.themes_box.visible and game.title_sel.visible)
	await frames(40)
	check("이름표를 눌러 들어감", game.screen == "levels" and game.cur_theme == "normal" and game.theme_entry == null)
	check("칸이 모두 제자리에 놓임", game.tiles_t == INF and game.tile_parts.all(func(part): return part[1].visible and part[1].scale == Vector2.ONE and part[1].position.is_equal_approx(part[2] - part[3])))
	check("연출 뒤 화면 정리", not game.themes_box.visible and game.title_sel.modulate.a == 1. and game.note_pic.visible and game.map_frame.position == Vector2.ZERO and ring.scale == Vector2.ONE)
	game.back_pressed()
	await frames(1)
	check("뒤로 가면 땅이 돌아옴", game.screen == "themes" and game.theme_entry != null)
	await frames(30)
	check("돌아온 뒤 정리", game.theme_entry == null and not game.title_sel.visible and not ring.away and game.themes_box.modulate.a == 1.)
	check("돌아오면 보던 땅이 앞", ring.key() == "normal")
	# 새 땅 열림: 앞 땅에서 돌아간 뒤 잠금이 풀림
	for i in Rules.theme_levels("pond"): game.stars[i] = 1
	game.pending_theme = "elec"
	game.show_screen("themes")
	check("열리기 전 모습", game.theme_reveal != null and not ring.is_open(3))
	await frames(150)
	check("해금 뒤 능선이 앞에 열려 있음", game.theme_reveal == null and ring.key() == "elec" and ring.is_open(3) and ring.boost == 1.)
	game.pending_theme = "elec"
	game.show_screen("themes")
	await frames(4)
	game.back_pressed()
	check("해금 연출 건너뛰기", game.theme_reveal == null and ring.key() == "elec" and ring.settled() and ring.is_open(3))
	await frames(5)
	await tap(ring.picture(3).get_center())
	await frames(40)
	check("땅 입구 장면이 그림 자리에서 시작", game.gate_memory != null)
	game.back_pressed()
	await frames(45)
	check("입구 장면 뒤 스테이지 고르기", game.screen == "levels" and game.cur_theme == "elec")
	print("문제 %d" % bad)
	game.queue_free()
	await process_frame
	quit(mini(bad, 1))
