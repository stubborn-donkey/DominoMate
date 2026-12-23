extends SceneTree
# 시점 초기화 버튼: 어떤 상태에서 눌러도 처음 각도(비스듬히)로 돌아와야 함
var g
var bad := 0

func touch(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = on
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)

func drag(i: int, p: Vector2, r: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.relative = r
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for i in n: await process_frame

func tap(b: Control) -> void:
	var p := b.get_global_rect().get_center()
	touch(0, p, true)
	await frames(4)
	touch(0, p, false)
	await frames(90)

func twist() -> void:
	var a := Vector2(180, 120)
	var b := Vector2(280, 120)
	touch(0, a, true)
	touch(1, b, true)
	await frames(2)
	for j in 10:
		a.y -= 3
		b.y += 3
		drag(0, a, Vector2(0, -3))
		drag(1, b, Vector2(0, 3))
		await frames(1)
	touch(0, a, false)
	touch(1, b, false)
	await frames(30)

func check(name: String, ok: bool) -> void:
	print("%s %s  man=%s view=%d yaw=%.2f pitch=%.1f size=%.2f" % ["OK  " if ok else "FAIL", name, g.cam_man != null, g.view, g.board.yaw, g.board.pitch, g.board.size])
	if not ok: bad += 1

func _initialize() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	g.start_level(3)
	if g.arrival: g.finish_arrival()
	await frames(150)
	var pitch: float = g.board.pitch
	var size: float = g.board.size
	var home := func(): return g.cam_man == null and absf(g.board.yaw) < 0.02 and absf(g.board.pitch - pitch) < 1.0 and absf(g.board.size - size) < 0.1
	check("처음", home.call())
	await twist()
	check("두 손가락으로 돌림", g.cam_man != null and g.cam_btn.is_visible_in_tree())
	await tap(g.cam_btn)
	check("돌린 뒤 초기화", home.call())
	await tap(g.view_btn)
	check("위에서 보기", g.board.pitch > 85.0)
	await twist()
	await tap(g.cam_btn)
	check("위에서 보며 돌린 뒤 초기화", home.call())
	print("PASS" if bad == 0 else "FAILED %d" % bad)
	quit(bad)
