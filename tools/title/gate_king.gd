# 성문 무늬에 쓸 미노킹 찍기: 스토리 영상과 같은 모형(tests/mate_model.gd)을 정면에서, 도트 크기 그대로
#   xvfb-run godot --rendering-driver opengl3 --script tools/title/gate_king.gd -- --test-mode
# 결과: tools/title/gate_king.png → 이어서 make_gate.py 실행
extends SceneTree

const DOT := 46.0   # 모형 1칸이 도트 몇 개인지

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(160, 160)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 160.0 / DOT
	cam.position = Vector3(0, 1.75, 6)
	cam.rotation_degrees.x = -5
	view.add_child(cam)
	var king: MeshInstance3D = load("res://tests/mate_model.gd").new().model(1, 3)
	king.rotation = Vector3.ZERO
	king.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # 모형에 칠한 색 그대로
	view.add_child(king)
	for i in 4:
		await process_frame
	view.get_texture().get_image().save_png("res://tools/title/gate_king.png")
	quit()
