extends SceneTree
# 도전 모드 킹의 색(약점)이 밀자마자 바뀌지 않고, 맞는 순간마다 하나씩 바뀌는지 검사
var bad := 0

func check(name: String, got, want) -> void:
	if got != want:
		bad += 1
		push_error("%s: %s (기대 %s)" % [name, got, want])

func body_color(s: Node3D) -> Material:
	return s.get_child(0).get_meta("base_material")

func _initialize() -> void:
	var cyc := ["water", "fire", "elec"]
	# 살아남은 킹: 2박자와 3박자에 맞음. 계산이 끝난 값은 이미 elec
	var e := {type = "boss", weak = "elec", cyc = cyc, hn = 2, hp = 1, max = 3,
		hits = [{t = 2.0, dmg = 1}, {t = 3.0, dmg = 1}]}
	check("밀기 직후", Board.shown_weak(e, -0.5, true), "water")
	check("첫 타격", Board.shown_weak(e, 2.0, true), "fire")
	check("둘째 타격", Board.shown_weak(e, 3.0, true), "elec")
	check("연쇄가 끝난 뒤", Board.shown_weak(e, 0.0, false), "elec")
	# 3박자에 한꺼번에 세 번 맞고 쓰러진 킹: 색이 그대로여야 함
	var d := {type = "boss", weak = "water", cyc = cyc, hn = 3, hp = 0, max = 3, dead = true, deadT = 3.0,
		hits = [{t = 3.0, dmg = 1}, {t = 3.0, dmg = 1}, {t = 3.0, dmg = 1}]}
	for at in [-0.5, 2.9, 3.0, 4.0]:
		check("쓰러진 킹 %s" % at, Board.shown_weak(d, at, true), "water")
	# 스테이지 보스는 약점이 하나로 고정
	check("스테이지 보스", Board.shown_weak({type = "boss", weak = "fire", hits = [{t = 1.0}]}, 2.0, true), "fire")
	# 몸 색도 같이 바뀌는지
	var king := Pieces.build("boss", "water")
	Pieces.recolor(king, "water", "fire")
	var want := Pieces.build("boss", "fire")
	for i in king.get_child_count():
		check("킹 부품 %d" % i, king.get_child(i).get_meta("base_material"), want.get_child(i).get_meta("base_material"))
	king.free()
	want.free()
	print("boss_color ", "ok" if bad == 0 else "FAIL %d" % bad)
	quit(bad)
