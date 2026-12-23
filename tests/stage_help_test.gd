extends SceneTree
# 스테이지에서 막혔을 때: 놓는 중에 메뉴에서 힌트, 4번 실패부터 건너뛰기 (12-24)
var g
var bad := 0

func check(name: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + name)
	if not ok: bad += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func fail_once() -> void:
	g.log_level_end(1)
	g.open_stage_result(g.map.enemies.duplicate(), 0, 0)
	await frames(3)

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await frames(60)
	root.get_texture().get_image().save_png("/tmp/s5/%s.png" % name)

func _initialize() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	check("도전 별 3개로 시작", g.challenge_stars == 3)
	g.write_save()
	g.load_save()
	check("다시 켜도 시작 별은 한 번만", g.challenge_stars == 3)
	var first: int = Rules.theme_levels("normal")[0]
	g.start_level(first)
	await frames(60)
	# 놓는 중에 메뉴에서 쓰는 힌트
	var ms: Dictionary = g.map.sol[0][0]
	g.sel_key = g.pk(ms.p)
	g.click_cell(ms.x, ms.y, ms.dir)
	g.toggle_side()
	await shot("mid_menu")
	g.tool_btns.hint.pressed.emit()
	await shot("mid_ask")
	check("실패 전이면 별 안내부터", g.popup != null and g.hint_list.is_empty() and not g.fails.has(first))
	g.popup.buttons[0].pressed.emit()
	check("무료 힌트 취소 시 첫 도전 유지", not g.fails.has(first) and g.hint_burst == null)
	g.ask_stage_hint()
	g.popup.buttons[1].pressed.emit()
	check("무료 힌트 사용 시 연출", g.hint_burst != null and not g.board.hint_nodes[g.hint_list[0]].visible)
	await frames(3)
	var h: Dictionary = g.map.sol[g.hint_list[0][0]][g.hint_list[0][1]]
	check("맞힌 칸은 빼고, 대신 놓지 않음", g.hint_matches(ms) and h != ms and g.dom_at(h.x, h.y) == null)
	check("첫 힌트 무료, '첫 도전' 별은 못 받음", g.challenge_stars == 3 and g.fails.has(first))
	await shot("mid_hint")
	# 힌트 칸에 방향을 틀리게 놓으면 실루엣이 그대로 보여서 틀린 걸 알 수 있음
	g.sel_key = g.pk(h.p)
	g.click_cell(h.x, h.y, (int(h.dir) + 2) % 8)
	await frames(3)
	check("방향이 틀리면 실루엣이 남음", g.dom_at(h.x, h.y) != null and g.board.hint_nodes[g.hint_list[0]].visible)
	await shot("mid_wrong")
	g.click_cell(h.x, h.y, h.dir)
	await frames(3)
	check("방향을 맞추면 실루엣이 사라짐", not g.board.hint_nodes[g.hint_list[0]].visible)
	g.toggle_side()
	await shot("mid_paid")
	g.tool_btns.hint.pressed.emit()
	check("추가 힌트는 확인 전 차감 없음", g.popup.cost == 1 and g.popup.balance == 3 and g.challenge_stars == 3)
	g.back_pressed()
	check("뒤로 가기는 결제 취소", not g.modal.visible and g.hint_list.size() == 1 and g.challenge_stars == 3)
	g.ask_stage_hint()
	var accept = g.popup.buttons[1]
	accept.pressed.emit()
	accept.pressed.emit()
	check("연타해도 한 번만 차감", g.popup == null and g.hint_list.size() == 2 and g.challenge_stars == 2)
	g.retry()
	await frames(3)
	check("다시 해도 연출 반복 없음", g.hint_burst == null)
	check("다시 해도 산 힌트는 남음", g.board.hint_nodes.size() == 2)
	g.stage_hints.clear()
	g.load_save()
	check("산 힌트와 남은 별이 저장됨", g.stage_hints.get(first, []).size() == 2 and g.challenge_stars == 2)
	g.challenge_stars = 0
	g.ask_stage_hint()
	check("별이 없으면 안 나옴", g.hint_list.size() == 2)
	g.challenge_stars = 50
	for i in 30:
		g.ask_stage_hint()
		if g.popup: g.popup.buttons[1].pressed.emit()
	check("힌트를 다 보면 별을 더 쓰지 않음", g.next_hint() == null and g.challenge_stars == 50 - (g.hint_list.size() - 2))
	# 밀지 않고 끝내면 결과 화면에 실루엣이 남지 않음
	g.end_stage()
	await frames(3)
	check("끝난 뒤에는 힌트 실루엣 없음", g.stage_result != null and g.board.hint_nodes.is_empty())
	await shot("mid_end")
	g.stage_result.leave(g.retry)
	g.lv_stat(first).fails = 0
	# 실패 화면
	await fail_once()
	check("1번 실패: 건너뛰기 없음", g.stage_result.skip_btn == null)
	for i in 3:
		g.stage_result.leave(g.retry)
		await fail_once()
	check("4번 실패: 건너뛰기", g.stage_result.skip_btn != null)
	await shot("mid_fail")
	check("다음 판은 아직 잠김", not g.unlocked(first + 1))
	g.stage_result.leave(func(): g.skip_stage(Vector2.INF))
	await frames(20)
	check("다음 판으로 감", g.level == first + 1 and g.unlocked(first + 1))
	check("건너뛴 판은 별 없음, 안 깬 판", not g.cleared(first) and g.stars.get(first, 0) == 0)
	check("새 판에는 힌트 없음", g.hint_list.is_empty() and g.board.sol_only.is_empty())
	g.skipped.clear()
	g.load_save()
	check("건너뛴 기록이 저장됨", g.skipped.has(first))
	# 테마 마지막 판을 건너뛰면 다음 테마가 열림
	var last: int = Rules.theme_levels("normal")[-1]
	var after: String = Rules.group_of(last + 1)
	g.start_level(last)
	check("다음 테마 잠김", not g.theme_open(after))
	g.lv_stat(last).fails = 4
	check("보스판도 건너뛰기 가능", g.stage_skip_ready())
	g.skip_stage(Vector2.INF)
	check("다음 테마 열림", g.theme_open(after) and g.screen == "themes")
	g.start_level(Rules.LEVELS.size() - 1)
	g.lv_stat(g.level).fails = 9
	check("맨 마지막 판은 건너뛰기 없음", not g.stage_skip_ready())
	# 결과 창이 뜬 동안에는 왼쪽 메뉴가 열리지 않음 (도전 모드)
	await g.new_run()
	await frames(60)
	# 도전 모드 힌트(코인)도 같은 규칙: 맞게 놓은 칸, 앞 시도에서 맞힌 칸은 빼고
	var cs: Dictionary = g.map.sol[0][0]
	g.coins = 20
	g.sel_key = g.pk(cs.p)
	g.click_cell(cs.x, cs.y, cs.dir)
	g.buy_hint()
	check("도전: 맞게 놓은 칸은 힌트로 안 줌", g.coins < 20 and g.hint_list.size() == 1 and g.hint_list[0] != [0, 0])
	check("도전 힌트는 확인창 없이 연출", g.popup == null and g.hint_burst != null)
	await frames(24)
	check("연출 후 실루엣만 유지", g.hint_burst == null and g.board.hint_nodes[g.hint_list[0]].visible)
	g.hint_list.clear()
	g.pre_push = g.map.duplicate(true)
	g.retry()
	g.relics.book = 1
	g.run.settled = 2
	g.run.book_start = 0
	var balance = g.coins
	g.buy_hint()
	check("유물 무료 힌트도 같은 연출", g.coins == balance and g.hint_burst != null and g.run.book_used == 2)
	check("도전: 앞 시도에서 맞힌 칸도 힌트로 안 줌", g.hint_list.size() == 1 and g.hint_list[0] != [0, 0])
	g.end_stage()
	await frames(60)
	check("도전 결과 창에서 메뉴 버튼 숨김", g.res_panel.visible and not g.hud.visible)
	g.toggle_side()
	check("뒤로 버튼·B 키로도 안 열림", not g.side_open)
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
