# 두 손가락 조작 검사: 판이 손가락을 따라 도는지, 확대·회전해도 손가락 사이에 있던 곳이 그대로인지
# XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tests/two_finger_test.gd
extends SceneTree

var g
var bad := 0

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("통과: " if ok else "실패: ", what)

func finger(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for i in n: await process_frame

# 판 위의 점 → 화면
func seen(w: Vector3) -> Vector2:
	return g.board.cam.unproject_position(w) * g.board.shrink

# 화면의 점 → 판 위 (보는 곳과 같은 높이)
func under(p: Vector2) -> Vector3:
	var o: Vector3 = g.board.cam.project_ray_origin(p / g.board.shrink)
	var n: Vector3 = g.board.cam.project_ray_normal(p / g.board.shrink)
	return o + n * ((g.board.focus.y - o.y) / n.y)

# 두 손가락을 가운데 c, 간격 d, 각도 a 에서 → 다른 값으로 옮김
func two(c: Vector2, d: float, a: float, c2: Vector2, d2: float, a2: float) -> void:
	var at := func(t: float, s: int): return c.lerp(c2, t) + Vector2.from_angle(lerpf(a, a2, t)) * lerpf(d, d2, t) / 2 * s
	finger(0, at.call(0.0, -1), true)
	finger(1, at.call(0.0, 1), true)
	await frames(2)
	for j in range(1, 21):
		drag(0, at.call(j / 20.0, -1))
		drag(1, at.call(j / 20.0, 1))
		await frames(1)
	await frames(60)
	finger(1, at.call(1.0, 1), false)
	finger(0, at.call(1.0, -1), false)
	await frames(4)

func fresh() -> void:
	g.cam_man = null
	await frames(120)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	await frames(60)
	g.open_stage(3) if g.has_method("open_stage") else g.arena.weekly.play()
	await frames(400)
	for view in [1, 0]:   # 비스듬히 보기, 위에서 보기
		g.view = view
		var name := "비스듬히" if view == 1 else "위에서"
		var c := Vector2(200, 110)
		for turn in [0.6, -0.6]:
			await fresh()
			var held := under(c)
			var mark := held + Vector3(2, 0, 0)
			var before: float = (seen(mark) - c).angle()
			await two(c, 100, 0.2, c, 100, 0.2 + turn)
			var got := wrapf((seen(mark) - c).angle() - before, -PI, PI)
			check(signf(got) == signf(turn) and absf(got - turn) < 0.25, "%s: 손가락 %.1f 회전 → 판 %.2f" % [name, turn, got])
			check(seen(held).distance_to(c) < 3, "%s: 회전해도 잡은 곳이 제자리" % name)
		await fresh()
		var held := under(c)
		var size0: float = g.board.size
		await two(c, 80, 0.2, c, 160, 0.2)
		check(absf(g.board.size / size0 - 0.5) < 0.03, "%s: 벌리면 확대" % name)
		check(seen(held).distance_to(c) < 3, "%s: 확대해도 잡은 곳이 제자리" % name)
		await fresh()
		held = under(c)
		await two(c, 90, 0.2, c + Vector2(60, 25), 120, 0.7)
		check(seen(held).distance_to(c + Vector2(60, 25)) < 3, "%s: 옮기면서 확대·회전해도 손가락을 따라감" % name)
	print("두 손가락 검사: 문제 %d개" % bad)
	quit(1 if bad else 0)
