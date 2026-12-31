# 우승 왕관 3D: 방석에 올린 왕관이 천천히 한 바퀴씩 돎. 명예의 전당과 우승 알림에 씀
# 킹의 왕관을 본뜬 여덟 갈래 금관. 네 갈래는 도미노(보통·불·물·전기), 네 갈래는 구슬 달린 뿔
extends SubViewportContainer

const Pieces = preload("res://pieces.gd")
const GOLD := Color("#ffbf39")
const LIGHT := Color("#ffe58a")
const DEEP := Color("#c9741f")
const RUBY := Color("#e8323c")
const DOMINO := [Color("#f3e3b8"), Color("#ff6332"), Color("#3aa5ff"), Color("#ffe04a")]
const INK := Color("#392338")
const TURN := 6.0            # 한 바퀴 도는 시간(초)
const STEP := 1.0 / 15.0     # 도트 그림답게 1초에 15번만 그림 (배터리도 아낌)
var vp := SubViewport.new()
var spin := Node3D.new()
var time := 0.0
var drawn := -1

# stand = 돌받침대까지 그리기
func setup(area: Rect2, stand: bool) -> void:
	position = area.position
	size = area.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	vp.size = Vector2i(area.size)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.86 if stand else 1.24
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.3 if stand else 1.9, 4), Vector3(0, .17 if stand else .44, 0))
	var edge := MeshInstance3D.new()   # 판의 말들과 같은 1도트 테두리
	edge.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://outline.gdshader")
	m.render_priority = 100
	m.set_shader_parameter("gap", .16)
	m.set_shader_parameter("line_color", Color("#22101f"))
	edge.material_override = m
	edge.extra_cull_margin = 16384
	edge.position.z = -1
	cam.add_child(edge)
	vp.add_child(spin)
	crown(spin)
	if stand: pedestal()
	turn()

static var mats := {}

static func paint(c: Color, shine: float) -> ShaderMaterial:
	var key := [c, shine]
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://trophy.gdshader")
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("shine", shine)
		mats[key] = m
	return mats[key]

static func part(r: Node3D, mesh: Mesh, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = paint(c, .75 if c == GOLD or c == LIGHT or c == DEEP else 0.0)
	r.add_child(mi)

static func block(r: Node3D, dims: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = dims
	part(r, m, c, pos, rot)

static func crown(r: Node3D) -> void:
	part(r, Pieces.lathe([[.40, .06], [.45, .10], [.45, .20], [.41, .23]], 16), DEEP)
	part(r, Pieces.lathe([[.41, .20], [.47, .46], [.43, .46], [.37, .20]], 16), GOLD)
	part(r, Pieces.lathe([[.40, .24], [.30, .52], [.12, .62], [0, .64]], 12), Color("#8e2440"))   # 안쪽 벨벳
	for i in 8:
		var a := TAU * i / 8
		var out := Vector3(sin(a), 0, cos(a))
		var lean := Vector3(.16, a, 0)
		if i % 2 == 0:   # 도미노
			var arm := Node3D.new()
			r.add_child(arm)
			arm.position = out * .45 + Vector3.UP * .60
			arm.rotation = lean
			block(arm, Vector3(.23, .40, .10), DOMINO[i / 2], Vector3.ZERO)
			block(arm, Vector3(.17, .025, .11), INK, Vector3.ZERO)
			for y in [-.10, .10]: block(arm, Vector3(.065, .065, .11), INK, Vector3(0, y, 0))
			block(r, Vector3(.13, .13, .07), RUBY, out * .455 + Vector3.UP * .155, Vector3(0, a, PI / 4))
		else:   # 구슬 달린 뿔
			part(r, Pieces.lathe([[.115, 0], [.05, .24], [0, .26]], 6), GOLD, out * .44 + Vector3.UP * .42, lean)
			part(r, Pieces.lathe([[0, -.075], [.075, -.03], [.075, .03], [0, .075]], 8), LIGHT, out * .485 + Vector3.UP * .71)
			block(r, Vector3(.09, .09, .06), Color("#fff1d4"), out * .455 + Vector3.UP * .155, Vector3(0, a, 0))

func pedestal() -> void:
	# 방석은 왕관과 함께 돎
	block(spin, Vector3(1.12, .15, 1.12), Color("#b52c40"), Vector3(0, -.03, 0))
	block(spin, Vector3(1.16, .035, 1.16), GOLD, Vector3(0, -.03, 0))
	for x in [-1, 1]:
		for z in [-1, 1]: part(spin, Pieces.lathe([[0, -.24], [.07, -.20], [.05, 0], [0, .03]], 6), GOLD, Vector3(x * .57, -.03, z * .57))
	var base := Node3D.new()
	vp.add_child(base)
	base.position.y = -1.06   # lathe 는 높이 0 위로만 그림
	base.rotation.y = PI / 8
	var stone := Color("#a79dbd")
	part(base, Pieces.lathe([[.70, 0], [.70, .10], [.50, .18], [0, .18]], 8), stone)
	part(base, Pieces.lathe([[.46, .18], [.42, .82], [0, .82]], 8), stone)
	part(base, Pieces.lathe([[.475, .62], [.475, .69], [.43, .69]], 8), GOLD)
	part(base, Pieces.lathe([[.56, .82], [.66, .86], [.66, .94], [0, .94]], 8), stone)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	time += delta
	if int(time / STEP) != drawn: turn()

func turn() -> void:
	drawn = int(time / STEP)
	spin.rotation.y = TAU * fmod(drawn * STEP, TURN) / TURN + .3
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
