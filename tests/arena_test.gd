# 메이트 아레나 검사: 만들기 → 시험 → 코드 복사 → 삭제 → 코드 입력 → 플레이를 화면의 단추로 눌러 봄
# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/arena_test.gd
#  화면도 찍기: XDG_DATA_HOME=$(mktemp -d) xvfb-run godot --fixed-fps 60 --resolution 960x540 --script tests/arena_test.gd -- --shots=/tmp/폴더 [--lang=en]
extends SceneTree

const Code = preload("res://arena_code.gd")
var game
var arena
var ed
var bad := 0
var shots := ""

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if not data.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data) or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	# --fixed-fps 와 함께 쓸 때만: 찍을 때만 그려서 빨리 끝냄 (GPU 입자를 쓰게 되면 지울 것)
	RenderingServer.render_loop_enabled = false
	create_timer(300.0).timeout.connect(func(): quit(2))   # 어딘가에서 멈추면 끝냄
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func wait(n: int) -> void:
	for i in n:
		await process_frame

func shot(n: String) -> void:
	if shots == "":
		return
	RenderingServer.render_loop_enabled = true
	await wait(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false

func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = down
	root.push_input(e, true)

func tap(at: Vector2) -> void:
	mouse(at, true)
	mouse(at, false)
	await wait(2)

func motion(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = at
	root.push_input(mv, true)

func drag(at: Vector2, by: Vector2) -> void:
	mouse(at, true)
	motion(at + by)
	mouse(at + by, false)
	await wait(2)

# 도미노 모양을 누르고, 위로 뜬 줄에서 속성을 누름
func choose(k: String, el: String) -> void:
	await tool("shape", k)
	if ed.menu == "":   # 이미 열려 있어서 닫혔으면 다시 엶
		await tool("shape", k)
	await tool("choice", {k = k, el = el})
	check(ed.menu == "", "고르면 속성 줄이 닫힘")

func press_push() -> void:
	await tap(ed.spots.filter(func(s): return s.kind == "try")[0].r.get_center())

# 이름이 같은 단추를 실제 위치에서 누름
func press(t: String, inside: Node = game) -> void:
	for b in inside.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree():
			await tap(b.get_global_rect().get_center())
			return
	check(false, "단추 없음: " + t)

func tool(kind: String, v) -> void:
	for s in ed.spots:
		if s.kind == kind and typeof(s.v) == typeof(v) and s.v == v:
			await tap(s.r.get_center())
			return
	check(false, "도구 없음: %s %s" % [kind, v])

func cell_pos(x: int, y: int) -> Vector2:
	return game.board.to_screen(Vector3(x + 0.5, 0, y + 0.5))

func settle() -> void:   # 화면 전환이 끝날 때까지
	for i in 200:
		await process_frame
		if game.tr_t0 < 0:
			break
	await wait(20)

func until_result() -> void:
	for i in 1500:
		await process_frame
		if game.phase == "result":
			break
	await wait(15)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	if not load("res://arena_editor.gd").can_instantiate() or not game.get_script().can_instantiate():
		return quit(1)
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	arena = game.arena
	ed = arena.editor
	arena.online.state = "ok"
	arena.online.loaded_at = Time.get_ticks_msec()
	await settle()
	await wait(30)
	game.show_screen("modes")
	await wait(5)
	await shot("01_modes")
	await press("메이트 아레나")
	check(game.modal.visible and game.screen == "modes", "튜토리얼 전에는 잠김")
	game.close_modal()
	await press("데일리 메이트")
	check(game.modal.visible and game.screen == "modes", "데일리는 준비 중")
	game.close_modal()
	for i in Rules.theme_levels("tutorial"):
		game.stars[i] = 1
	await press("메이트 아레나")
	check(game.popup != null and not game.mode_briefed.has("arena"), "첫 안내")
	game.back_pressed()
	await press("메이트 아레나")
	await press("아레나 입장")
	await settle()
	check(game.read_save().get_value("mode_guide","arena",false), "첫 안내 완료 저장")
	check(arena.browsing and not arena.code_button.visible, "첫 화면은 모두의 맵")
	await tap(arena.shelves.get_child(2).get_global_rect().get_center())
	check(arena.received and arena.code_button.visible, "빈 보관함에서 코드 입력 가능")
	await press("?", arena)
	check(game.modal.visible,"도움말 다시 열기")
	await press("확인")
	game.back_pressed()
	await press("메이트 아레나")
	await settle()
	check(not game.modal.visible, "재입장 시 안내 생략")
	check(game.screen == "arena" and arena.browsing, "재입장도 모두의 맵")
	await shot("02_empty")

	# 만들기
	await press("새 맵 만들기")
	await settle()
	check(game.screen == "arena_edit" and arena.maps.size() == 1, "만들기 화면")
	var m: Dictionary = ed.map
	await tool("tab", 0)
	await tool("theme", "lava")
	check(m.theme == "lava", "테마")
	await shot("03_board")
	check(m.things.get(2 * 9 + 1, {}).get("t") == "push", "새 맵에는 시작 칸이 하나 있음")
	await tool("tab", 4)
	await tool("gear", "push")
	await tap(cell_pos(1, 2))
	check(m.things.size() == 0, "시작 도구로 다시 누르면 치움")
	await tool("tab", 0)
	check(not m.things.has(2 * 9 + 1), "시작 칸 치우기")
	await press_push()
	check(ed.tab == 4 and ed.starting, "시작 칸이 없으면 시작 칸 도구를 쥐여 줌")
	await shot("03b_start")
	await tap(cell_pos(1, 2))
	check(m.things.get(2 * 9 + 1, {}).get("t") == "push" and not ed.starting and m.trial.is_empty(), "도미노 묶음에서 시작 칸 놓기")
	await tool("tab", 3)
	await choose("bishop", "water")
	await tap(cell_pos(4, 2))
	await choose("pawn", "")
	await tap(cell_pos(5, 3))
	check(m.things.get(2 * 9 + 4, {}).get("pc") == "bishop" and m.things[2 * 9 + 4].el == "water", "말 놓기")
	await tap(cell_pos(5, 3))
	check(not m.things.has(3 * 9 + 5), "같은 말을 다시 누르면 치움")
	await tool("text", "되돌리기")
	check(m.things.has(3 * 9 + 5), "되돌리기")
	await tool("step", "+")
	check(ed.pen.hp == 2, "체력 올리기")
	await choose("king", "")
	await tap(cell_pos(7, 0))
	await tool("step", "-")
	await tool("step", "-")
	check(ed.pen.hp == 1, "체력은 1보다 작아지지 않음")
	await tool("shape", "queen")
	await shot("04b_menu")
	await choose("queen", "")
	await tap(cell_pos(8, 0))
	check(m.things.values().filter(Code.is_boss).size() == 1, "퀸과 킹은 하나만")
	await shot("04_pieces")
	await tool("text", "지우개")
	await tap(cell_pos(8, 0))
	check(not m.things.has(8), "지우개")
	# 지형: 끌어서 칠하기
	await tool("tab", 1)
	await tool("tile", "lava")
	mouse(cell_pos(0, 5), true)
	for x in range(1, 5):
		var mv := InputEventMouseMotion.new()
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		mv.position = cell_pos(x, 5)
		root.push_input(mv, true)
		await wait(1)
	mouse(cell_pos(4, 5), false)
	await wait(2)
	check(range(5).all(func(x): return Code.TILES[m.tiles[5 * 9 + x]] == "lava"), "끌어서 칠하기")
	await tool("text", "되돌리기")
	check(m.tiles[5 * 9] == 0 and m.tiles[5 * 9 + 4] == 0, "한 번에 칠한 것은 한 번에 되돌림")
	await tool("tile", "rock")
	await tap(cell_pos(7, 4))
	await tool("tile", "wood")
	await tap(cell_pos(0, 0))
	await shot("05_ground")
	# 고정 도미노: 끌면 그 방향, 그냥 누르면 회수. 속성도 고를 수 있음
	await tool("tab", 2)
	await choose("split", "fire")
	await drag(cell_pos(6, 1), Vector2(-30, 0))
	check(m.things.get(15) == {t = "dom", k = "split", el = "fire", dir = 4}, "고정 도미노 끌어서 놓기 %s" % [m.things.get(15)])
	await drag(cell_pos(6, 1), Vector2(25, 20))
	check(m.things[15].dir == 1, "고정 도미노 끌어서 돌리기")
	await shot("06_gear")
	await tap(cell_pos(6, 1))
	check(not m.things.has(15), "고정 도미노 회수")

	# 도미노 놓아 보기: 가방이 함께 채워지고 줄어듦
	await tool("tab", 4)
	await choose("n", "")
	await press_push()
	check(game.screen == "arena_edit" and ed.note != "", "시작 칸이 비면 밀 수 없음")
	await drag(cell_pos(1, 2), Vector2(30, 0))
	await choose("n", "fire")
	await tap(cell_pos(2, 2))
	check(m.trial.size() == 2 and m.trial[1].dir == 0 and m.trial[1].i == 1, "옆 도미노를 따라 방향이 정해짐")
	check(m.bag[0] == 1 and m.bag[1] == 1, "가방이 놓은 만큼 채워짐")
	await choose("n", "")
	await tap(cell_pos(8, 3))
	await tap(cell_pos(8, 3))
	check(m.trial.size() == 2 and m.bag[0] == 1, "회수하면 가방도 줄어듦")
	await shot("07_place")
	await tool("shape", "big")
	await shot("07c_menu")
	await tap(cell_pos(8, 5))
	check(ed.menu == "" and m.trial.size() == 3 and Code.kind_of(m.trial[2].i).k == "big", "속성 줄이 떠 있어도 판을 누르면 바로 놓임")
	await tool("text", "되돌리기")
	await choose("n", "")
	var ghost_at := cell_pos(4, 4)
	mouse(ghost_at, true)
	motion(ghost_at + Vector2(0, -25))
	await wait(3)
	await shot("07b_drag")
	motion(ghost_at)
	mouse(ghost_at, false)
	await wait(2)
	await tool("text", "되돌리기")

	# 바로 밀어 보기: 모자라면 남고, 고쳐서 다시 밀면 검증 완료
	var kills_before: Dictionary = game.skin_kills.duplicate()
	await press_push()
	check(game.mode == "arena" and game.phase == "anim", "바로 밀림")
	await until_result()
	check(game.modal.visible and m.sol.is_empty(), "실패하면 검증 안 됨")
	await shot("08_push_fail")
	await press("다시보기")
	check(game.phase == "anim", "다시보기")
	await until_result()
	await press("계속 편집")
	await wait(5)
	check(game.screen == "arena_edit" and ed.tab == 4 and not ed.undo.is_empty() and m.trial.size() == 2, "편집이 그대로 이어짐")
	await tap(cell_pos(3, 2))
	await press_push()
	await wait(75)
	await shot("09_pushing")
	await until_result()
	check(m.sol.size() == 3, "밀어 보기로 검증 완료")
	await shot("10_proven")
	await press("계속 편집")
	await wait(5)
	await tap(cell_pos(3, 2))
	check(m.trial.size() == 2 and m.bag[0] == 2 and Code.proven(m), "도미노를 거둬도 검증은 남음")
	await tool("tab", 4)
	await tool("bag", 0)
	var plus: Array = ed.spots.filter(func(s): return s.kind == "step" and s.v == "+")
	for i in 3:
		await tap(plus[0].r.get_center())
	check(m.bag[0] == 5 and Code.proven(m), "여분을 넣어도 검증은 남음")
	var minus: Array = ed.spots.filter(func(s): return s.kind == "step" and s.v == "-")
	for j in range(1,12):
		var old: int = m.bag[j]
		await tap(plus[j].r.position + Vector2(16,20))
		check(m.bag[j] == old + 1, "도미노를 눌러 가방에 추가")
		await tap(minus[j].r.get_center())
		check(m.bag[j] == old, "해당 수량만 감소")
	await shot("07_bag")

	# 판 크기: 줄여도 남은 칸은 그대로
	ed.resize_map(1, 0)
	check(m.W == 10 and m.things.get(2 * 10 + 1, {}).get("t") == "push", "넓히기")
	ed.undo_last()
	check(ed.map.W == 9 and ed.map == arena.maps[0].map, "넓히기 되돌리기")

	# 완성 시험: 놓아 둔 배치를 프로그램이 바로 계산함
	check(not m.sol.is_empty(), "크기를 되돌리면 검증도 돌아옴")
	m.sol = []
	arena.maps[0].map.name = "첫 맵"
	await tool("finish", 0)
	await wait(5)
	check(game.modal.visible and m.sol.is_empty() and game.screen == "arena_edit", "덜 놓으면 통과 못 함")
	await shot("09_fail")
	await press("계속 편집")
	await tool("shape", "n")
	await tap(cell_pos(3, 2))
	m.sol = []
	await tool("finish", 0)
	await wait(5)
	check(game.modal.visible and m.sol.size() == 3 and Code.proven(m), "완성 시험 통과")
	await shot("10b_finished")
	check(game.skin_kills == kills_before, "꾸미기 처치 수에 안 들어감")
	var code := Code.encode(m)
	await press("계속 편집")
	var kept: Array = m.trial.duplicate(true)
	m.trial.clear()
	await tool("finish", 0)
	check(game.modal.visible and game.popup.heading == "이전 기록 유지" and Code.proven(m), "도미노를 거둬도 완성은 남음")
	await press("계속 편집")
	m.trial.assign(kept)
	check(game.screen == "arena_edit" and not ed.map.sol.is_empty(), "편집으로 돌아옴")
	await shot("11_stamp")
	await tool("text", "나가기")
	await settle()
	check(game.screen == "arena" and not arena.browsing and not arena.received, "편집 후 내 맵으로")

	# 저장 파일
	arena.save_soon()
	arena.flush()
	check(game.test_session or FileAccess.file_exists("user://arena.bin"), "저장")

	# 코드 넣기
	arena.take_code("엉뚱한 글")
	check(game.modal.visible and arena.maps.size() == 1, "잘못된 코드 거절")
	await wait(10)
	await shot("12_wrong")
	game.close_modal()
	arena.take_code(code)
	check(game.modal.visible and arena.maps.size() == 1, "같은 맵은 하나만")
	game.close_modal()
	arena.maps.clear()
	arena.refresh()
	await wait(3)
	await tap(arena.shelves.get_child(2).get_global_rect().get_center())
	await press("코드 입력")
	check(arena.asking != null, "입력 창")
	await wait(5)
	await shot("13_input")
	var line: LineEdit = arena.asking.find_children("*", "LineEdit", true, false)[0]
	line.text = "도미노 메이트 맵 [첫 맵] " + code
	await press("확인", arena)
	check(arena.maps.size() == 1 and arena.maps[0].got and arena.maps[0].map.name == "첫 맵", "코드로 받음")
	var other := Code.blank("pond", 13, 9)
	other.name = "가나다라마바사아자차카타"
	arena.maps.append({map = other, got = false, best = 0})
	arena.refresh()
	await wait(5)
	await shot("14_list")
	await tap(arena.shelves.get_child(1).get_global_rect().get_center())
	check(arena.sel == 1 and arena.list.get_child_count() == 1, "내 맵만 표시")
	check(arena.side.get_child(-1).get_child_count() == 1, "제작 중 코드 복사 숨김")
	await press("관리")
	await press("삭제",game.popup)
	check(game.modal.visible and arena.maps.size()==2,"삭제 전 재확인")
	await press("취소",game.popup)
	await tap(arena.shelves.get_child(2).get_global_rect().get_center())
	check(arena.sel == 0 and arena.list.get_child_count() == 1, "받은 맵 선택")
	check(arena.side.get_child(-1).get_child_count() == 2, "받은 맵은 복사 가능")

	# 받은 맵 플레이
	await press("플레이")
	await settle()
	check(game.mode == "arena" and not arena.sandbox and game.hand.size() == 6, "플레이 시작")
	for x in [1, 2, 3]:
		game.click_cell(x, 2, 0)
	await wait(20)
	game.toggle_side()
	await wait(30)
	await shot("15_side")
	game.toggle_side()
	await wait(20)
	game.try_push()
	await until_result()
	check(arena.maps[0].best == 3, "내 기록")
	await shot("16_clear")
	await press("나가기")
	await settle()
	check(game.screen == "arena" and arena.received and not arena.browsing, "플레이 뒤 보관함으로")
	game.back_pressed()
	check(game.screen == "modes", "뒤로 가기")

	# 스테이지로 돌아가면 아레나 흔적이 없어야 함
	game.start_level(12)
	await wait(5)
	check(game.dock.arena.is_empty() and game.mode == "stage" and game.dock.goal_count == game.par(), "스테이지 명패")
	print("아레나 검사 ", "통과" if bad == 0 else "실패 %d개" % bad)
	# 고정 프레임 검사는 오디오 재생보다 빨리 끝날 수 있다.
	for player in game.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await wait(3)
	game.queue_free()
	await wait(6)
	quit(1 if bad else 0)
