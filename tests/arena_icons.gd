# 맵 만들기 화면의 아이콘 만들기: 실제 게임 판에 하나씩 놓고 찍어 art/arena/icons.png 한 장으로 모음
# 실행: XDG_DATA_HOME=$(mktemp -d) xvfb-run godot --resolution 960x540 --script tests/arena_icons.gd
extends SceneTree

const Code = preload("res://arena_code.gd")
const Editor = preload("res://arena_editor.gd")
const AT := Vector2i(4, 3)   # 찍을 칸
var game
var ed
var vp := SubViewport.new()
var cam := Camera3D.new()

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.tele.enabled = false
	if game.logo_layer: game.leave_logo()
	await frames(60)
	ed = game.arena.editor
	game.arena.maps = [{map = Code.blank(), got = false, best = 0}]
	game.arena.sel = 0
	game.show_screen("arena_edit")
	await frames(30)
	vp.size = Editor.ICON
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game.board.add_child(vp)
	vp.world_3d = game.board.cam.get_world_3d()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	var keys := Editor.icon_keys()
	var sheet := Image.create(Editor.ICON.x * Editor.ICON_COLS, Editor.ICON.y * ceili(keys.size() / float(Editor.ICON_COLS)), false, Image.FORMAT_RGBA8)
	for n in keys.size():
		var img := await photo(keys[n])
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, Editor.ICON), Vector2i(n % Editor.ICON_COLS, n / Editor.ICON_COLS) * Editor.ICON)
	sheet.save_png("res://art/arena/icons.png")
	print("아이콘 ", keys.size(), "개")
	quit()

func photo(key: String) -> Image:
	var d := Code.blank()
	var k: int = AT.y * d.W + AT.x
	var part := key.split("_")
	var tall := 0.0      # 키 큰 것은 멀리서, 위쪽을 봄
	match part[0]:
		"push", "ball": d.things[k] = {t = part[0]}
		"dom":
			d.things[k] = {t = "dom", k = part[1], el = part[2], dir = 2 if part[1] == "split" else 1}
			tall = {n = 0.6, big = 1.35, split = 1.0}[part[1]]
		"piece":
			d.things[k] = {t = "piece", pc = part[1], el = part[2], hp = 1}
			tall = {pawn = 0.5, bishop = 0.6, knight = 0.6, rook = 0.6, queen = 1.05, king = 1.25}[part[1]]
		_:
			d.tiles[k] = Code.TILES.find(key)
			tall = {rock = 0.45, wood = 0.4, door = 0.55, mir0 = 0.3, mir1 = 0.3}.get(key, 0.0)
			if key == "wire":   # 하나만 있으면 점처럼 보여서 옆 칸까지 이음
				for i in [k - 1, k + 1, k - d.W]: d.tiles[i] = d.tiles[k]
	ed.open(d)
	await frames(3)
	cam.global_transform = game.board.cam.global_transform
	cam.size = 1.0 + tall * 0.95
	var mid := Vector3(AT.x + 0.5, 0.05 + tall * 0.62, AT.y + 0.5)
	cam.global_position = mid + cam.global_basis.z * 20
	await frames(4)
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()
