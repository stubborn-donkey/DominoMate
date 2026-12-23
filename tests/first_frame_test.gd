extends SceneTree
# 새 판을 만든 바로 그 순간부터 말·도미노가 제자리에 있고 카메라도 새 판에 맞는지 검사 (다음 화면을 기다리지 않음)
#  실행: godot --headless --path . --script tests/first_frame_test.gd
var bad := 0

func _initialize() -> void:
	run.call_deferred()

func check(m: Node, name: String) -> void:
	for i in m.map.enemies.size():
		var e: Dictionary = m.map.enemies[i]
		var node: Node3D = m.board.en_nodes[i]
		if Vector2(node.position.x, node.position.z).distance_to(Vector2(e.x + 0.5, e.y + 0.55)) > 0.01:
			bad += 1
			print("말이 제자리에 없음: ", name, " ", e.type, " ", node.position)
	for i in m.map.doms.size():
		var d: Dictionary = m.map.doms[i]
		var node: Node3D = m.board.dom_nodes[i]
		if absf(node.position.x - d.x - 0.5) > 0.5 or absf(node.position.z - d.y - 0.5) > 0.5:
			bad += 1
			print("도미노가 제자리에 없음: ", name, " ", node.position)
	if absf(m.board.cam.basis.x.z) > 0.01:
		bad += 1
		print("카메라가 예전 각도 그대로임: ", name)

func run() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.new_run(false)
	for st in range(1, 19):
		for k in 3:
			seed(st * 100 + k)
			m.stage = st
			m.board.yaw = 0.5   # 앞 판에서 카메라를 돌려 둔 상태
			m.board.apply_camera(Vector2(480, 270))
			await m.start_stage()   # 만드는 동안 쉬었다 와도, 판이 나온 순간에 바로 검사
			check(m, "도전 %d" % st)
	m.reset_stage()
	check(m, "다시 하기")
	for i in Rules.LEVELS.size():
		m.start_level(i)
		check(m, "스테이지 %d" % i)
	print("첫 화면 검사: 문제 %d개" % bad)
	quit(1 if bad else 0)
