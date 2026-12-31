# xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/ring_pieces_art.gd
# 테마 회전판에 세우는 적 말 그림. 게임의 말을 그대로 찍어 art/title/ring_pieces.png 한 장에 담는다.
# 가로: 폰·비숍·나이트·룩·퀸, 세로: 보는 방향 8가지 (판이 돌면 말도 함께 돎)
extends SceneTree

const KINDS := ["slime", "drop", "iron", "ice", "queen"]
const CELL := Vector2i(20, 40)
const VIEW := Vector2i(64, 96)

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	var vp := SubViewport.new()
	vp.size = VIEW
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var b := Board.new()
	vp.add_child(b)
	b.outline_pp.hide()
	b.focus = Vector3(0, .8, 0)
	b.pitch = 22
	b.yaw = 0.
	b.size = 4.8
	b.apply_camera(VIEW)
	var sheet := Image.create(CELL.x * KINDS.size(), CELL.y * 8, false, Image.FORMAT_RGBA8)
	for i in KINDS.size():
		var obj := Pieces.queen("") if KINDS[i] == "queen" else Pieces.build(KINDS[i], "")
		b.terrain.add_child(obj)
		for v in 8:
			obj.rotation.y = v * TAU / 8.
			for j in 3: await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			if v == 0: print(KINDS[i], " ", img.get_used_rect())
			var cam := b.get_viewport().get_camera_3d()
			var foot := cam.unproject_position(Vector3.ZERO)
			# 발밑 한가운데가 칸의 (10, 34)에 오게
			sheet.blit_rect(img, Rect2i(Vector2i(foot.round()) - Vector2i(10, 34), CELL), Vector2i(i * CELL.x, v * CELL.y))
		obj.free()
	vp.free()
	quit(sheet.save_png("res://art/title/ring_pieces.png"))
