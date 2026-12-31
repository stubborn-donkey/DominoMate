extends SceneTree
# 스테이지에서 놓던 배치가 게임을 껐다 켜도 남는지 (빈 임시 XDG_DATA_HOME 에서)
var g
var bad := 0

func check(name: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + name)
	if not ok: bad += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func boot() -> void:
	if g:
		g.queue_free()
		await frames(3)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	g.tele.enabled = false
	g.test_session = false   # 화면 없는 실행은 파일을 안 쓰므로, 임시 폴더에서만 진짜 저장을 켬
	g.load_save()
	g.load_drafts()

func layout() -> Array:
	var out := []
	for d in g.map.doms:
		if not d.get("fixed", false): out.append([d.x, d.y, int(d.dir), g.pk(d.p)])
	return out

func put(s: Dictionary, dir: int) -> void:
	g.sel_key = g.pk(s.p)
	g.click_cell(s.x, s.y, dir)

func _initialize() -> void:
	if not OS.get_user_data_dir().begins_with("/tmp/") or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		return quit(1)
	await boot()
	var lv: int = Rules.theme_levels("normal")[1]
	g.start_level(lv)
	await frames(5)
	var full: int = g.hand.size()
	var sol: Array = []
	for line in g.map.sol: sol.append_array(line)
	put(sol[0], sol[0].dir)
	put(sol[1], (int(sol[1].dir) + 2) % 8)
	put(sol[2], sol[2].dir)
	g.click_cell(sol[2].x, sol[2].y, null)   # 회수
	g.click_cell(sol[0].x, sol[0].y, (int(sol[0].dir) + 1) % 8)   # 돌리기
	var before := layout()
	check("두 개 놓음", before.size() == 2)
	check("놓자마자 파일에 쓰지는 않음", not FileAccess.file_exists(g.DRAFT_PATH))
	await frames(40)
	check("손을 멈추면 파일에 씀", FileAccess.file_exists(g.DRAFT_PATH))
	await boot()
	g.start_level(lv + 1)
	check("다른 판에는 안 나옴", layout().is_empty())
	g.start_level(lv)
	check("껐다 켜도 배치가 같음", layout() == before and g.hand.size() == full - 2)
	put(sol[2], sol[2].dir)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var kept := layout()
	await boot()
	g.start_level(lv)
	check("앱이 뒤로 가면 바로 저장", layout() == kept and kept.size() == 3)
	g.retry()
	check("다시 하기는 빈 판", layout().is_empty() and g.hand.size() == full)
	await frames(5)
	await boot()
	g.start_level(lv)
	check("다시 한 뒤에는 저장도 비움", layout().is_empty())
	put(sol[0], sol[0].dir)
	g.end_stage()
	g.close_stage_result()
	await boot()
	g.start_level(lv)
	check("끝낸 판의 배치는 지움", layout().is_empty())
	g.drafts[Rules.level_id(lv)] = {sign = 1, doms = [[sol[0].x, sol[0].y, 0, "n", ""]]}
	g.start_level(lv)
	check("판 모양이 바뀌었으면 쓰지 않음", layout().is_empty())
	var file := FileAccess.open(g.DRAFT_PATH, FileAccess.WRITE)
	file.store_string("망가진 파일")
	file.close()
	await boot()
	g.start_level(lv)
	check("파일이 망가져도 시작됨", layout().is_empty() and g.phase == "place")
	# 모든 판: 정답을 다 놓고 나갔다 와도 그대로 깨짐
	var broken := []
	for i in Rules.LEVELS.size():
		g.start_level(i)
		for line in g.map.sol:
			for s in line: put(s, s.dir)
		var want := layout()
		g.start_level((i + 1) % Rules.LEVELS.size())
		g.start_level(i)
		if layout() != want or not g.plan_wins(g.map.doms.filter(func(d): return not d.get("fixed", false))):
			broken.append(Rules.level_id(i))
		g.reset_stage()
		# 이전 판의 렌더링 노드가 다음 프레임에 해제되도록 한다.
		await frames(2)
	check("%d판 모두 배치가 그대로 돌아옴 %s" % [Rules.LEVELS.size(), broken], broken.is_empty())
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	g.queue_free()
	await frames(5)
	# 종료할 때 오디오 스레드의 자원 해제를 기다린다.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await process_frame
	quit(mini(bad, 1))
