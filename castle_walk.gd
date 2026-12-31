# 도전 창의 움직이는 장면: 멀리 보이는 성에서 시작해, 단계를 깰수록 성문과 복도를 지나 킹에게 가까워짐
# 한 바퀴(9판)마다 다시 성 밖에서 시작하고 하늘빛이 바뀜. 창을 열면 성 밖에서 지금 자리까지 걸어 들어감
extends SubViewportContainer

const Pieces = preload("res://pieces.gd")
const Trophy = preload("res://trophy.gd")
const SHADER = preload("res://castle_walk.gdshader")
const WALL := Color("#81779f")
const STONE := Color("#9a90b4")
const GOLD := Color("#ffbf39")
const STEP := 1.0 / 15.0     # 도트 그림답게 1초에 15번만 그림 (배터리도 아낌)
const WALK := 1.8            # 들어가는 시간(초)
# 바퀴 안의 판(1~9) → 카메라 z. 성문은 14, 킹은 0
const PATH := [42.0, 34.0, 27.5, 21.5, 16.6, 12.6, 9.6, 7.2, 5.2]
# 바퀴마다 하늘 [위, 아래, 달빛]
const SKY := [["#17163a", "#6b4a86", "#a9a2e8"], ["#2b1238", "#b0503f", "#e2a08c"], ["#07131f", "#1f6470", "#86d2cf"]]
var vp := SubViewport.new()
var cam := Camera3D.new()
var mats := {}
var flames: Array[Node3D] = []
var flags: Array[Node3D] = []
var eyes: Node3D
var moon := Color.WHITE
var goal := 0.0      # 0 = 첫 판, 8 = 킹 앞
var time := 0.0
var drawn := -1

func setup(area: Rect2, slot: int, lap: int) -> void:
	position = area.position
	size = area.size
	goal = slot - 1
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	var sky: Array = SKY[lap % SKY.size()]
	moon = Color(sky[2])
	vp.size = Vector2i(area.size)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	cam.fov = 40
	cam.far = 110
	vp.add_child(cam)
	outside(sky)
	inside()
	turn()

func paint(c: Color, pattern := 0) -> ShaderMaterial:
	var key := [c, pattern]
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("moon", moon)
		m.set_shader_parameter("pattern", pattern)
		mats[key] = m
	return mats[key]

func part(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, host: Node = vp) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation = rot
	mi.material_override = m
	host.add_child(mi)
	return mi

# 가운데 아래가 at 인 상자
func block(dims: Vector3, at: Vector3, c: Color, pattern := 0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = dims
	return part(b, paint(c, pattern), at + Vector3.UP * dims.y / 2)

func glow(dims: Vector3, at: Vector3, c: String, host: Node = vp) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = dims
	return part(b, Pieces.glow_mat(Color(c)), at, Vector3.ZERO, host)

func outside(sky: Array) -> void:
	# 하늘: 띠로 끊은 노을, 별, 달
	for i in 7:
		var c := Color(sky[1]).lerp(Color(sky[0]), i / 6.0)
		glow(Vector3(140, 4.0, .1), Vector3(0, 1.0 + i * 4.0, -30), "#" + c.to_html(false))
	glow(Vector3(140, 14, .1), Vector3(0, 33, -30.1), sky[0])
	for i in 26:
		var x := fmod(i * 17.3, 56.0) - 28.0
		glow(Vector3(.22, .22, .1), Vector3(x, 9.0 + fmod(i * 7.7, 13.0), -29), "#fff1d4" if i % 3 else "#c9b8ff")
	part(Pieces.lathe([[2.1, 0], [2.1, .1], [0, .1]], 14), Pieces.glow_mat(Color("#fff0c8")), Vector3(-17, 17, -28), Vector3(PI / 2, 0, 0))
	# 언덕과 길
	block(Vector3(120, 1, 60), Vector3(0, -1.02, 44), Color("#4c4468"))
	for i in 9: block(Vector3(1.9 - i % 2 * .25, .06, 1.7), Vector3(sin(i * 1.7) * .12, -.02, 15.6 + i * 2.2), Color("#94849c"))
	# 앞벽: 성문 구멍을 남기고 세 덩이
	for s in [-1, 1]:
		block(Vector3(4.4, 5.6, 1), Vector3(s * 3.6, 0, 13.6), WALL, 1)
		for i in 4: block(Vector3(.62, .6, 1.1), Vector3(s * (1.9 + i * 1.15), 5.6, 13.6), STONE)
		tower(Vector3(s * 6.3, 0, 13.4), 1.45, 7.6)
		tower(Vector3(s * 3.4, 4.0, 6.0), 1.15, 6.4)
		block(Vector3(9, 4.2, 1), Vector3(s * 12, 0, 12.6), WALL, 1)
		for i in 7: block(Vector3(.62, .6, 1.1), Vector3(s * (8.2 + i * 1.25), 4.2, 12.6), STONE)
		block(Vector3(.4, 3.5, 1.3), Vector3(s * 1.5, 0, 13.7), STONE)
	block(Vector3(3, 2.3, 1), Vector3(0, 3.3, 13.6), WALL, 1)
	block(Vector3(3.6, .42, 1.3), Vector3(0, 3.2, 13.7), STONE)
	block(Vector3(.62, .6, 1.1), Vector3(0, 5.9, 13.6), STONE)
	# 뒤의 큰 탑
	tower(Vector3(0, 4.0, 2.0), 1.9, 8.2)
	for y in [8.3, 9.9]: glow(Vector3(.5, .9, .1), Vector3(0, y, 3.95), "#ffc457")

func tower(at: Vector3, r: float, h: float) -> void:
	part(Pieces.lathe([[r, 0], [r, h], [0, h]], 8), paint(WALL, 0), at)
	part(Pieces.lathe([[r * 1.2, 0], [r * 1.2, .55], [0, .55]], 8), paint(STONE), at + Vector3.UP * h)
	part(Pieces.lathe([[r * 1.3, 0], [r * .5, 1.6], [0, 2.7]], 8), paint(Color("#a03a52")), at + Vector3.UP * (h + .55))
	glow(Vector3(.36, .8, .1), at + Vector3(0, h - 1.4, r), "#ffb347")
	block(Vector3(.08, 1.1, .08), at + Vector3.UP * (h + 3.0), STONE)
	var pole := Node3D.new()
	pole.position = at + Vector3.UP * (h + 3.8)
	vp.add_child(pole)
	glow(Vector3(1.0, .5, .05), Vector3(.5, 0, 0), "#ff6a4a", pole)
	flags.append(pole)

func inside() -> void:
	block(Vector3(6.6, 1, 17), Vector3(0, -1, 5.6), Color("#8d7f9f"), 2)
	block(Vector3(1.7, .04, 12), Vector3(0, 0, 8.2), Color("#b52c40"))
	for s in [-1, 1]:
		block(Vector3(.06, .05, 12), Vector3(s * .84, 0, 8.2), GOLD)
		block(Vector3(1, 6, 17), Vector3(s * 3.8, 0, 5.6), WALL, 1)
		for i in 5:   # 기둥과 횃불
			var z := 12.0 - i * 3.2
			block(Vector3(.62, 6, .62), Vector3(s * 2.95, 0, z), STONE)
			block(Vector3(.86, .4, .86), Vector3(s * 2.95, 0, z), STONE)
			block(Vector3(.2, .5, .2), Vector3(s * 2.45, 1.85, z), Color("#7a4326"))
			var f := Node3D.new()
			f.position = Vector3(s * 2.45, 2.5, z)
			vp.add_child(f)
			glow(Vector3(.34, .42, .34), Vector3.ZERO, "#ff7b20", f)
			glow(Vector3(.2, .34, .36), Vector3(0, .2, 0), "#ffb629", f)
			glow(Vector3(.12, .2, .38), Vector3(0, -.04, 0), "#fff4ab", f)
			flames.append(f)
			if i < 3:   # 기둥 사이 깃발
				block(Vector3(.06, 2.4, 1.1), Vector3(s * 3.26, 2.4, z - 1.6), Color("#7e2742"))
				block(Vector3(.08, .5, .5), Vector3(s * 3.24, 3.4, z - 1.6), GOLD)
	block(Vector3(8, .5, 17), Vector3(0, 5.6, 5.6), Color("#5e5478"))
	block(Vector3(8, 6, 1), Vector3(0, 0, -3), WALL, 1)
	# 킹 뒤의 붉은 천과 단
	block(Vector3(2.9, 5.2, .1), Vector3(0, .4, -2.4), Color("#b52c48"))
	for s in [-1, 1]: block(Vector3(.12, 5.2, .14), Vector3(s * 1.45, .4, -2.4), GOLD)
	for i in 3: block(Vector3(4.4 - i * .8, .24, 3.4 - i * .7), Vector3(0, i * .24, -.1), STONE if i % 2 == 0 else Color("#b3a8cc"))
	# 킹: 어두운 몸에 우승 왕관과 같은 금관, 빛나는 눈
	var king := Node3D.new()
	king.position = Vector3(0, .72, 0)
	king.scale = Vector3.ONE * 1.55
	vp.add_child(king)
	part(Pieces.lathe(Pieces.BASE + [[.17, .40], [.14, .60], [.28, .67], [.28, .74], [.21, .78], [.29, .92], [.29, 1.10], [0, 1.12]]), paint(Color("#3a3152")), Vector3.ZERO, Vector3.ZERO, king)
	part(Pieces.lathe([[.30, .166], [.30, .223], [.28, .223]]), Trophy.paint(GOLD, .75), Vector3.ZERO, Vector3.ZERO, king)
	var crown := Node3D.new()
	crown.position.y = 1.03
	crown.scale = Vector3.ONE * .72
	king.add_child(crown)
	Trophy.crown(crown)
	eyes = Node3D.new()
	king.add_child(eyes)
	for s in [-1, 1]: glow(Vector3(.12, .07, .05), Vector3(s * .11, .96, .27), "#ffe04a", eyes)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	time += delta
	if int(time / STEP) != drawn: turn()

static func at(k: float) -> float:
	var i := clampi(floori(k), 0, PATH.size() - 2)
	return lerpf(PATH[i], PATH[i + 1], clampf(k - i, 0, 1))

func turn() -> void:
	drawn = int(time / STEP)
	var t := drawn * STEP
	var go := clampf((t - .25) / WALK, 0, 1)
	var k := goal * (go * go * (3 - 2 * go))
	var z := at(k)
	var near := clampf(inverse_lerp(PATH[0], PATH[8], z), 0, 1)
	# 걷는 동안 위아래로 살짝, 멈추면 숨 쉬듯 천천히
	var walking := sin(go * PI) * minf(goal, 1)
	var sway := Vector3(sin(t * .8) * .07, sin(t * 1.3) * .035 + absf(sin(t * 7)) * .07 * walking, sin(t * .9) * .12)
	var eye := Vector3(0, lerpf(2.6, 2.05, near), z) + sway
	cam.look_at_from_position(eye, Vector3(0, lerpf(6.6, 2.25, smoothstep(0, .6, near)), minf(z - 3, 0)))
	for m in mats.values(): m.set_shader_parameter("beat", t)
	for i in flames.size():
		var n := (drawn * 3 + i * 5) % 7
		flames[i].scale = Vector3(1 - n * .03, 1 + n * .08, 1)
	eyes.visible = drawn % 50 > 1   # 가끔 눈을 깜빡임
	for i in flags.size(): flags[i].rotation.y = sin(t * 3 + i) * .5
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
