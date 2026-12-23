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
	check("1번 실패: 도움 없음", g.stage_result.help_btns.is_empty())
	g.stage_result.leave(g.retry)
	await fail_once()
	check("2번 실패: 힌트만", g.stage_result.help_btns.size() == 1)
	g.stage_result.leave(g.retry_with_hint)
	await frames(5)
	check("힌트 하나 보임", g.hint_list.size() == 1 and g.board.hint_nodes.size() == 1 and g.show_sol and g.map.doms.filter(func(d): return not d.get("fixed", false)).is_empty())
	await shot("help_hint")
	await fail_once()
	g.stage_result.leave(g.retry)
	await frames(5)
	check("그냥 재도전해도 본 힌트는 남음", g.board.hint_nodes.size() == 1)
	await fail_once()
	check("4번 실패: 힌트와 건너뛰기", g.stage_result.help_btns.size() == 2)
	await shot("help_fail")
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
	# 힌트는 정답 개수까지만
	for i in 30:
		if g.stage_hint_ready(): g.retry_with_hint()
	check("힌트를 다 보면 더 안 나옴", not g.stage_hint_ready() and g.next_hint() == null)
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
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
