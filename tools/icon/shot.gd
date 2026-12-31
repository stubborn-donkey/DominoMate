# 앱 아이콘용 도미노 촬영: 게임 도미노 줄을 낮은 곳에서 올려다보며 찍는다.
# 실행: xvfb-run godot --rendering-driver opengl3 --path . -s res://tools/icon/shot.gd -- <저장 폴더> [176|144]
# 결과: body.png(도미노), fire.png(불꽃). 이어서 make_icon.py가 합친다.
extends SceneTree

const KINDS := ["fire", "", "water", "", "elec"]
const LEAN := [14, 26, 34, 40, 44]
const LIGHT := "vec3(1.0, 0.28, 0.3)"   # 앞면이 가장 밝게 보이는 빛 방향
var b: Board
var RES := 176   # 한 줄 제목 176, 두 줄 제목 144

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1:
		RES = int(OS.get_cmdline_user_args()[1])
	for fire in [false, true]:
		var vp := SubViewport.new()
		vp.size = Vector2i(RES, RES)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		b = Board.new()
		vp.add_child(b)
		b.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		b.cam.fov = 68 if RES == 176 else 73
		b.cam.near = 0.05
		b.cam.position = Vector3(2.3, 0.12, 1.7)
		b.cam.look_at(Vector3(0.1, 0.95, 0))
		b.cam.rotate_object_local(Vector3.BACK, deg_to_rad(-12))
		b.outline_pp.material_override.set_shader_parameter("gap", 0.12)
		b.outline_pp.material_override.set_shader_parameter("line_color", Color("#1a1020"))
		b.outline_pp.visible = not fire
		for k in range(KINDS.size() - 1, -1, -1):
			var n := b.make_domino(b.terrain, {k = "n", el = KINDS[k], skin = 0}, false)
			b.place_domino(n, 0.25 - k * 0.95, -0.5, 0, deg_to_rad(LEAN[k]))
			if KINDS[k] == "":
				pips(n)
			if fire:
				if k == 0:
					flame(n)
				n.get_node("tilt").hide()
		relight(b.terrain)
		for i in 5:
			await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out.path_join("fire.png" if fire else "body.png"))
		vp.free()
	quit()

# 제목 글자처럼 가운데 줄 위아래에 점을 하나씩 찍는다.
func pips(n: Node3D) -> void:
	var im := Image.create(32, 50, false, Image.FORMAT_RGBA8)
	for r in [Rect2i(4, 24, 24, 2), Rect2i(12, 9, 8, 8), Rect2i(12, 33, 8, 8)]:
		im.fill_rect(r, Color("#251832"))
	for q in n.get_node("tilt").get_child(0).get_children():
		if q is MeshInstance3D and q.mesh is QuadMesh:
			q.material_override = q.material_override.duplicate()
			q.material_override.albedo_texture = ImageTexture.create_from_image(im)

func flame(n: Node3D) -> void:
	var fx = n.get_meta("chain_fx")
	fx.prepare()
	fx.show()
	fx.ignite(n.get_node("tilt").transform * Vector3(-0.16, 1.3, 0), 0.35, 1)
	fx.multimesh.visible_instance_count = 0
	fx.plume.scale = Vector3(0.62, 0.6, 0.66)
	fx.plume.position.y -= 0.34

func relight(n: Node) -> void:
	if n is MeshInstance3D and n.material_override is ShaderMaterial and "vec3(-0.61, 0.92, 0.34)" in n.material_override.shader.code:
		var m: ShaderMaterial = n.material_override.duplicate()
		var sh := Shader.new()
		sh.code = m.shader.code.replace("vec3(-0.61, 0.92, 0.34)", LIGHT)
		m.shader = sh
		n.material_override = m
	for c in n.get_children():
		relight(c)
