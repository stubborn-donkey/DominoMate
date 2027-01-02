# 도전 모드 두 방 맵 검사: 두 방 판이 잘 만들어지는지, 정답대로 전멸하는지, 버튼을 안 누르면 잠긴 방이 안 열리는지, 만드는 시간
# 실행: godot --headless --script res://tests/two_room_test.gd   (N=판당 횟수)
extends SceneTree

func bag(n: int, basic: bool) -> Array:
	var a := []
	for i in n:
		a.append({k = "n" if basic else ["n", "n", "big", "n", "split", "n"][i % 6], el = "" if basic else ["", "fire", "", "water", "", "elec", ""][i % 7], id = i})
	return a

# 정답대로 밀었을 때 살아남은 말. no_button이면 버튼을 보통 칸으로 바꿔서 밀어 봄
func left(m: Dictionary, no_button := false) -> Array:
	var b: Dictionary = {W = m.W, H = m.H, cells = m.cells.duplicate(true), enemies = m.enemies.duplicate(true), doms = m.doms.duplicate(true), balls = m.balls.duplicate(true)}
	for line in m.sol:
		for s in line: b.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
	if no_button:
		for c in b.cells:
			if c.t == "sw": c.t = "f"
	var starts := []
	for i in b.doms.size():
		if b.cells[b.doms[i].y * b.W + b.doms[i].x].push: starts.append(i)
	Rules.simulate(b, starts, true, {})
	return b.enemies.filter(func(e): return not e.get("dead", false))

func check(m: Dictionary, need: int) -> String:
	var used := 0
	for line in m.sol: used += line.size()
	if used != need: return "정답 %d개, 목표 %d개" % [used, need]
	if not left(m).is_empty(): return "정답대로 해도 말이 남음"
	@warning_ignore("integer_division")
	var wall: int = m.W / 2
	var doors := 0
	for y in m.H:
		var t: String = m.cells[y * m.W + wall].t
		if t == "door": doors += 1
		elif t != "rock": return "벽에 구멍"
	var pushes := [0, 0]
	var foes := [0, 0]
	for i in m.cells.size():
		if m.cells[i].push: pushes[0 if i % int(m.W) < wall else 1] += 1
	for e in m.enemies: foes[0 if e.x < wall else 1] += 1
	if mini(foes[0], foes[1]) < 1: return "빈 방이 있음"
	if m.rooms == "twin": return "" if doors == 0 and mini(pushes[0], pushes[1]) > 0 else "두 방 시작점이 이상함"
	if doors != 1 or mini(pushes[0], pushes[1]) != 0 or m.cells.filter(func(c): return c.t == "sw").size() != 1: return "문·버튼·시작점 수가 이상함"
	var locked := 0 if pushes[0] == 0 else 1
	var stay := left(m, true).filter(func(e): return (0 if e.x < wall else 1) == locked)
	return "" if stay.size() == foes[locked] else "버튼 없이 잠긴 방 말이 쓰러짐"

func _init() -> void:
	seed(20270102)
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 4
	var bad := 0
	# 나오는 비율: 판마다 정한 확률에 가까운지, 보스판과 처음 세 판에는 안 나오는지
	for stage in [4, 8, 17, 26, 35]:
		var hits := 0
		for i in 4000:
			@warning_ignore("integer_division")
			if Rules.room_kind((stage - 1) % 9 + 1, (stage - 1) / 9) != "": hits += 1
		if absf(hits / 4000.0 - Rules.room_chance(stage)) > 0.03: bad += 1
		print("STAGE %d 두 방 맵 비율 %.1f%%" % [stage, hits / 40.0])
	for i in 500:
		if Rules.room_kind(1 + i % 3, 0) != "" or Rules.room_kind(9, i % 4) != "": bad += 1
	for stage in [4, 5, 6, 7, 8, 10, 11, 12, 15, 17, 21, 24, 26, 29, 35]:
		@warning_ignore("integer_division")
		var lap: int = (stage - 1) / 9
		var need := Rules.need_curve(stage)
		for basic in [false, true]:
			var got := {twin = 0, gate = 0, plain = 0}
			var worst := 0
			var sum := 0
			var foes := 0
			for i in n:
				var hand := bag(8 + need, basic)
				Rules.room_force = ["twin", "gate"][i % 2]
				var t0 := Time.get_ticks_msec()
				var m := Rules.gen((stage - 1) % 9 + 1, hand, {}, lap, need)
				var ms := Time.get_ticks_msec() - t0
				sum += ms
				worst = maxi(worst, ms)
				foes += m.get("enemies", []).size()
				got[m.get("rooms", "plain")] += 1
				var why := "맵 없음" if m.is_empty() else (check(m, need) if m.has("rooms") else "")
				if why != "":
					bad += 1
					printerr("STAGE %d: %s" % [stage, why])
			print("STAGE %2d %s 도미노 %2d | 두 방 %d, 잠긴 방 %d, 보통 %d | 말 %.1f | 평균 %dms 최악 %dms" % [stage, "기본만" if basic else "섞임  ", need, got.twin, got.gate, got.plain, foes / float(n), sum / float(n), worst])
	print("PASS 두 방 맵" if bad == 0 else "FAIL %d" % bad)
	quit(1 if bad else 0)
