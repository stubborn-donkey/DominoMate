extends SceneTree
# 스테이지에서 막혔을 때: 2번 실패부터 힌트, 4번 실패부터 건너뛰기 (12-24)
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
	var first: int = Rules.theme_levels("normal")[0]
	g.start_level(first)
	await frames(60)
	await fail_once()
	check("1번 실패: 도움 없음", g.stage_result.hint_btn == null and g.stage_result.skip_btn == null)
	g.stage_result.leave(g.retry)
	await fail_once()
	await shot("help_free")
	check("첫 힌트는 무료", g.stage_hint_price() == 0 and g.can_pay_stage_hint())
	check("2번 실패: 힌트만", g.stage_result.hint_btn != null and g.stage_result.skip_btn == null)
	g.stage_result.leave(g.retry_with_hint)
	await frames(5)
	check("힌트 하나 보임", g.hint_list.size() == 1 and g.board.hint_nodes.size() == 1 and g.show_sol and g.map.doms.filter(func(d): return not d.get("fixed", false)).is_empty())
	await shot("help_hint")
	await fail_once()
	g.stage_result.leave(g.retry)
	await frames(5)
	check("그냥 재도전해도 본 힌트는 남음", g.board.hint_nodes.size() == 1)
	await fail_once()
	check("4번 실패: 힌트와 건너뛰기", g.stage_result.hint_btn != null and g.stage_result.skip_btn != null)
	await shot("help_fail")
	check("두 번째 힌트는 도전 별 1개, 별이 없으면 못 삼", g.stage_hint_price() == 1 and not g.can_pay_stage_hint())
	g.stage_result.hint_btn.pressed.emit()
	await shot("help_poor")
	check("별이 모자라면 실패 화면 그대로", g.stage_result != null and g.hint_list.size() == 1)
	check("다음 판은 아직 잠김", not g.unlocked(first + 1))
	g.stage_result.leave(func(): g.skip_stage(Vector2.INF))
	await frames(20)
	check("다음 판으로 감", g.level == first + 1 and g.unlocked(first + 1))
	check("건너뛴 판은 별 없음, 안 깬 판", not g.cleared(first) and g.stars.get(first, 0) == 0)
	check("새 판에는 힌트 없음", g.hint_list.is_empty() and g.board.sol_only.is_empty())
	g.start_level(first)
	await frames(5)
	check("다시 들어가면 본 힌트 유지", g.board.hint_nodes.size() == 1)
	g.skipped.clear()
	g.load_save()
	check("건너뛴 기록이 저장됨", g.skipped.has(first))
	# 맞힌 자리는 그대로 두고, 그 자리는 힌트로 주지 않음 (진짜로 밀어서 실패)
	g.stage_hints.clear()
	g.start_level(first)
	await frames(60)
	var sol: Array = []
	for line in g.map.sol: sol.append_array(line)
	var starts: Array = sol.filter(func(s): return g.map.cells[s.y * g.map.W + s.x].push)
	var right: Dictionary = starts[0]
	var wrong: Dictionary = sol.filter(func(s): return s != right)[0]
	g.sel_key = g.pk(right.p)
	g.click_cell(right.x, right.y, right.dir)
	g.sel_key = g.pk(wrong.p)
	g.click_cell(wrong.x, wrong.y, (int(wrong.dir) + 4) % 8)
	check("맞은 것 하나, 방향 틀린 것 하나 놓음", g.map.doms.filter(func(d): return not d.get("fixed", false)).size() == 2)
	var bag: int = g.hand.size()
	g.try_push()
	for i in 1500:
		if g.stage_result != null: break
		await process_frame
	check("진짜로 실패함", g.stage_result != null and g.stage_result.failed)
	g.stage_result.leave(g.retry_with_hint)
	await frames(5)
	var mine: Array = g.map.doms.filter(func(d): return not d.get("fixed", false))
	check("맞힌 도미노만 남음", mine.size() == 1 and g.hint_matches(right) and g.hand.size() == bag + 1)
	check("힌트는 아직 못 맞힌 자리", g.hint_list.size() == 1 and not g.hint_matches(g.map.sol[g.hint_list[0][0]][g.hint_list[0][1]]) and g.board.hint_nodes[g.hint_list[0]].visible)
	await shot("help_keep")
	# 힌트는 정답 개수까지만
	g.challenge_stars = 0
	g.retry_with_hint()
	check("별 없이는 힌트가 안 늘어남", g.hint_list.size() == 1)
	g.challenge_stars = 50
	g.retry_with_hint()
	check("별 1개를 내고 두 번째 힌트", g.hint_list.size() == 2 and g.challenge_stars == 49)
	g.stage_hints.clear()
	g.load_save()
	check("산 힌트와 남은 별이 저장됨", g.stage_hints.get(first, []).size() == 2 and g.challenge_stars == 49)
	for i in 30:
		if g.stage_hint_ready(): g.retry_with_hint()
	check("힌트를 다 보면 더 안 나옴", not g.stage_hint_ready())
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
	g.hint_list.clear()
	g.pre_push = g.map.duplicate(true)
	g.retry()
	g.buy_hint()
	check("도전: 앞 시도에서 맞힌 칸도 힌트로 안 줌", g.hint_list.size() == 1 and g.hint_list[0] != [0, 0])
	g.end_stage()
	await frames(60)
	check("도전 결과 창에서 메뉴 버튼 숨김", g.res_panel.visible and not g.hud.visible)
	g.toggle_side()
	check("뒤로 버튼·B 키로도 안 열림", not g.side_open)
	await shot("help_chal")
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
