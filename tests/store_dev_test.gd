# 스토어 출시판에서는 개발자 모드가 안 열리고, 다른 판에서는 그대로 열리는지 검사
# 실행: godot --headless --script tests/store_dev_test.gd  (여는 쪽)
#       스토어 내보내기 파일로: godot --headless --main-pack store.pck --script 이 파일  (막는 쪽)
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.unlock_dev()
	var store := OS.has_feature("store")
	var ok: bool = g.dev_on != store
	print("%s 개발자 모드: 스토어판 %s, 열림 %s" % ["PASS" if ok else "FAIL", store, g.dev_on])
	quit(0 if ok else 1)
