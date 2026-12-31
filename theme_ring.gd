# 테마 고르기 회전판. 여섯 땅이 둥근 판 위에 빙 둘러서 있고, 판을 돌려 앞에 온 땅을 고른다.
# turn = 앞에 온 땅의 번호(소수 가능). 여섯 칸을 넘어가도 계속 커지기만 해서 끝없이 돈다.
extends Control

const SHEET = preload("res://art/title/themes.png")
const PIC := Vector2(136, 64)
const FOOT := Vector2(68, 44)      # 그림 속 땅의 한가운데 (판에 닿는 자리)
const NEAR := 2.0                  # 맨 앞 땅의 크기
const DEEP := 3.0                  # 클수록 뒤쪽이 더 작고 멀어 보임
const RADIUS := 325.0
const HORIZON := 58.0              # 판이 아득히 멀어지면 닿는 높이
const DROP := 122.0                # 그 높이에서 맨 앞 땅까지의 거리
# 판 안쪽에 서 있는 적 말들: [그림 줄(폰·비숍·나이트·룩·퀸), 각도(칸), 가운데에서의 거리, 보는 방향]
const MEN = preload("res://art/title/ring_pieces.png")
const MAN := Vector2(20, 40)
const MAN_FOOT := Vector2(10, 34)
const CROWD := [
	[0, .5, .80, 0.], [3, 1.42, .66, 2.], [2, 2.5, .72, 5.], [0, 3.45, .68, 1.], [1, 4.5, .72, 3.], [2, 5.5, .78, 1.],
	[4, 1.0, .30, 0.], [0, 2.9, .36, 0.], [1, 4.9, .38, 6.],
]
const STEP_PX := 150.0             # 한 칸 돌리는 데 끄는 거리
const TAP_PX := 7.0

var game
var turn := 0.0
var goal := 0.0
var faced := false                 # 처음 한 번은 지금 깰 땅을 앞에 둠
var drag := {}
var plate: Button
var prev: Button
var next: Button
var face := Control.new()
var disc := ColorRect.new()
# 해금 연출이 쓰는 값
var veil := ""                     # 아직 잠긴 모습으로 그릴 땅
var shade := 0.0
var boost := 1.0
var tilt := 0.0
var nope := 0.0                    # 잠긴 땅을 눌렀을 때 흔들리는 시간 (1 → 0)

func setup(owner_game) -> void:
	game = owner_game
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	var dim := ColorRect.new()   # 뒤 배경은 평면이라 거의 안 보이게 눌러 둠
	dim.color = Color("0b0710e6")
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.show_behind_parent = true
	add_child(dim)
	disc.set_anchors_preset(PRESET_FULL_RECT)
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	disc.show_behind_parent = true
	disc.material = ShaderMaterial.new()
	disc.material.shader = preload("res://theme_ring.gdshader")
	add_child(disc)
	plate = game.mk_btn("", enter, self)
	plate.size = Vector2(190, 40)
	bare(plate)
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.set_anchors_preset(PRESET_FULL_RECT)
	face.draw.connect(draw_plate)
	plate.add_child(face)
	prev = arrow(-1, "이전 테마")
	next = arrow(1, "다음 테마")
	resized.connect(place)
	place()

func bare(b: Button) -> void:   # 상자 없는 버튼
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())

# 넘기는 버튼: 그쪽으로 차례로 쓰러지는 도미노 세 개
func arrow(way: int, label: String) -> Button:
	var b: Button = game.mk_btn("", step.bind(way), self)
	bare(b)
	b.size = Vector2(56, 40)
	b.accessibility_name = tr(label)
	var ic := TextureRect.new()
	ic.texture = falling()
	ic.flip_h = way < 0
	ic.texture_filter = TEXTURE_FILTER_NEAREST
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(ic)
	b.button_down.connect(func(): ic.modulate = Color(1.25, 1.1, .6))
	b.button_up.connect(func(): ic.modulate = Color.WHITE)
	return b

static var fall_tex: ImageTexture
static func falling() -> ImageTexture:
	if fall_tex: return fall_tex
	var img := Image.create(54, 32, false, Image.FORMAT_RGBA8)
	# [밑동 오른쪽 아래, 기운 각도, 색]. 뒤엣것이 앞엣것에 기대는 모양
	for d in [[Vector2(31, 28), 58., "fff1cc"], [Vector2(21, 28), 36., "e6d6b0"], [Vector2(12, 28), 14., "c2b18e"]]:
		var up := Vector2.UP.rotated(deg_to_rad(d[1]))
		var left := up.rotated(-PI / 2)
		var fill := Color(d[2])
		for y in 32:
			for x in 54:
				var q: Vector2 = Vector2(x + .5, y + .5) - d[0]
				var h := q.dot(up)
				var w := q.dot(left)
				if h < -1.2 or h > 23.2 or w < -1.2 or w > 8.2: continue
				var c := fill
				if h < 0. or h > 22. or w < 0. or w > 7.: c = Color("1a1020")
				elif w < 2.: c = fill.darkened(.3)   # 두께(아래로 향한 면)
				elif absf(h - 11.) < .7: c = fill.darkened(.55)
				img.set_pixel(x, y, c)
	fall_tex = ImageTexture.create_from_image(img)
	return fall_tex

func place() -> void:
	var y := lift() + 228
	var x := roundf(size.x * .5)
	plate.position = Vector2(x - 95, y)
	prev.position = Vector2(x - 158, y)
	next.position = Vector2(x + 102, y)

func lift() -> float:   # 세로로 긴 화면에서는 가운데로 내림
	return roundf(maxf(0., size.y - 270.) * .5)

func spread() -> float:   # 옆으로 긴 폰에서는 고리를 조금 넓힘
	return RADIUS * clampf(size.x / 480., 1., 1.2)

func count() -> int:
	return Rules.THEME_ORDER.size()

func front() -> int:
	return posmod(roundi(turn), count())

func key() -> String:
	return Rules.THEME_ORDER[front()]

func is_open(k: int) -> bool:
	return Rules.THEME_ORDER[k] != veil and game.theme_open(Rules.THEME_ORDER[k])

func settled() -> bool:
	return drag.is_empty() and is_equal_approx(turn, goal)

# 지금 깰 땅: 열렸고 아직 보스를 못 깬 첫 땅
func current() -> int:
	for k in count():
		if is_open(k) and not game.cleared(Rules.theme_levels(Rules.THEME_ORDER[k])[-1]):
			return k
	return -1

func refresh() -> void:
	drag = {}
	var k := Rules.THEME_ORDER.find(game.cur_theme) if faced else current()
	faced = true
	turn = float(maxi(0, k))
	goal = turn
	update_plate()

# 해금: 바로 앞 땅에서 시작해 새 땅으로 한 칸 돌아감
func approach(k: int) -> void:
	turn = k - 1.
	goal = k
	update_plate()

func step(way: int) -> void:
	if busy(): return
	goal = roundf(goal) + way

func enter() -> void:
	if busy(): return
	if absf(turn - goal) > .3: return
	game.select_theme(key())

func refuse() -> void:
	nope = 1.
	game.sfx.play("knock", -5., .8)
	game.buzz(20)

# 여는 조건: 앞 땅의 마지막 판
func condition(k: int) -> String:
	var before: String = Rules.THEME_ORDER[k - 1]
	return tr("%s %d단계 클리어 시 해금") % [tr(Rules.TNAME[before]), Rules.theme_levels(before).size()]

func busy() -> bool:
	return game.gate_memory != null or game.theme_reveal != null or game.tr_t0 >= 0

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if nope > 0:
		nope = maxf(0., nope - delta * 1.6)
		face.queue_redraw()
		queue_redraw()
	var was := front()
	if drag.is_empty() and turn != goal:
		turn = lerpf(turn, goal, 1. - exp(-delta * 11.))
		if absf(turn - goal) < .004:
			turn = goal
		queue_redraw()
	if was != front():
		nope = 0.
		game.sfx.play("place", -15., 1.12)
		update_plate()

func _gui_input(ev: InputEvent) -> void:
	if busy(): return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				drag = {x = ev.position.x, from = turn, moved = false, speed = 0., at = game.clock}
			elif not drag.is_empty():
				release(ev.position)
			accept_event()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			step(1 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			accept_event()
	elif ev is InputEventMouseMotion and not drag.is_empty():
		var dx: float = ev.position.x - drag.x
		if absf(dx) > TAP_PX: drag.moved = true
		if drag.moved:
			var was := front()
			var to: float = drag.from - dx / STEP_PX
			var span := maxf(1., game.clock - drag.at) / 1000.
			drag.speed = lerpf(drag.speed, (to - turn) / span, .5)
			drag.at = game.clock
			turn = to
			goal = turn
			if was != front():
				game.sfx.play("place", -15., 1.12)
				update_plate()
			queue_redraw()
		accept_event()

func release(at: Vector2) -> void:
	var d := drag
	drag = {}
	if d.moved:
		# 휙 넘기면 짧게 끌어도 다음 땅으로. 손을 멈췄다 떼면 가까운 땅으로
		var flick: float = 0. if game.clock - d.at > 90. else clampf(d.speed * .12, -1., 1.)
		goal = roundf(turn + flick)
		if absf(flick) > .2 and goal == roundf(d.from):
			goal += signf(flick)
		return
	goal = roundf(turn)
	var k := pick(at)
	if k < 0: return
	if k == front(): enter()
	else: goal = roundf(turn) + nearest(k)

# 앞에서 k번 땅까지 가까운 쪽으로 몇 칸
func nearest(k: int) -> int:
	var n := count()
	return posmod(k - front() + n / 2 - 1, n) - n / 2 + 1

func pick(at: Vector2) -> int:
	var order := by_depth()
	order.reverse()
	for k in order:
		var r := picture(k)
		if r.grow_individual(-r.size.x * .1, 0, -r.size.x * .1, 0).has_point(at): return k
	return -1

func angle(k: int) -> float:
	return (k - turn) * TAU / count()

func near_of(k: int) -> float:   # 맨 앞 1, 뒤로 갈수록 작아짐
	return near_at(cos(angle(k)))

func near_at(z: float) -> float:
	return 1. / (1. + DEEP * (1. - z) * .5)

func picture(k: int) -> Rect2:
	var s := near_of(k)
	var foot := Vector2(size.x * .5 + spread() * sin(angle(k)) * s, lift() + HORIZON + DROP * s)
	var z := NEAR * s
	return Rect2((foot - FOOT * z).round(), PIC * z)

func draw_man(m: Array) -> void:
	var a := angle(0) + float(m[1]) * TAU / count()
	var s := near_at(m[2] * cos(a))
	var foot := Vector2(size.x * .5 + spread() * m[2] * sin(a) * s, lift() + HORIZON + DROP * s).round()
	var z := NEAR * s * 1.25
	for row in [[.42, 0.], [.30, 2.]]:   # 발밑 그림자
		var w := roundf(MAN.x * z * row[0])
		draw_rect(Rect2(foot + Vector2(-w, row[1] - 1.), Vector2(w * 2., 2.)), Color(.03, .02, .05, .45))
	# 판이 돌면 말도 같이 돌아 보이게 여덟 방향 그림 중에서 고름
	var view := posmod(roundi(a / TAU * 8. + m[3]), 8)
	var light := lerpf(.5, .95, smoothstep(.25, .7, s))
	draw_texture_rect_region(MEN, Rect2((foot - MAN_FOOT * z).round(), (MAN * z).round()), Rect2(Vector2(m[0], view) * MAN, MAN), Color(light * .72, light * .64, light * .84))

func by_depth() -> Array:
	var order := range(count())
	order.sort_custom(func(a, b): return near_of(a) < near_of(b))
	return order

# 잠긴 땅: 색이 빠지고 움직임도 멈춘 석상 (첫 장면만 회색으로)
static var stone_tex: ImageTexture
static func stone() -> ImageTexture:
	if stone_tex: return stone_tex
	var img := SHEET.get_image().get_region(Rect2i(0, 0, int(PIC.x), SHEET.get_height()))
	img.adjust_bcs(1., .9, .06)
	stone_tex = ImageTexture.create_from_image(img)
	return stone_tex

func _draw() -> void:
	disc.material.set_shader_parameter("view", size)
	disc.material.set_shader_parameter("horizon", lift() + HORIZON)
	disc.material.set_shader_parameter("drop", DROP)
	disc.material.set_shader_parameter("deep", DEEP)
	disc.material.set_shader_parameter("radius", spread())
	disc.material.set_shader_parameter("turn", turn / count())
	var order := by_depth()
	# 말들은 뒤에 선 땅보다 앞, 앞에 선 땅보다 뒤에 그려야 해서 깊이 순서로 끼워 넣음
	var men := CROWD.map(func(m): return [m[2] * cos(angle(0) + m[1] * TAU / count()), m])
	men.sort_custom(func(a, b): return a[0] < b[0])
	for k in order:
		while not men.is_empty() and men[0][0] < cos(angle(k)):
			draw_man(men.pop_front()[1])
		var s := near_of(k)
		var r := picture(k)
		var top: bool = k == order[-1]
		if top and shade > 0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(.045, .025, .09, .6 * shade))
		var open := is_open(k)
		var light := lerpf(.42, 1., smoothstep(.2, .95, s))
		var tone := Color(light, light, minf(1., light * 1.08))
		if not open: tone = tone * Color(.62, .6, .7)
		tone.a = 1.
		if top and nope > .45:
			r.position.x += roundf(sin(nope * 46.) * 5. * (nope - .45) / .55)
		if top and (boost != 1. or tilt != 0.):
			var mid := r.get_center()
			draw_set_transform(mid, tilt, Vector2.ONE * boost)
			r.position -= mid
		if open:
			draw_texture_rect_region(SHEET, r, Rect2(PIC.x * game.theme_frame, PIC.y * k, PIC.x, PIC.y), tone)
		else:
			draw_texture_rect_region(stone(), r, Rect2(0, PIC.y * k, PIC.x, PIC.y), tone)
		draw_set_transform(Vector2.ZERO)

func update_plate() -> void:
	var k := front()
	var th := key()
	var open := is_open(k)
	var score: Vector2i = game.theme_progress(th)
	var words := tr("%s 완료 %d/%d" if th == "tutorial" else "%s 별 %d/%d")
	plate.accessibility_name = words % [tr(Rules.TNAME[th]), score.x, score.y] if open else tr("%s 잠김") % tr(Rules.TNAME[th]) + ", " + condition(k)
	face.queue_redraw()
	queue_redraw()

const NAME_PX := 28
func draw_plate() -> void:
	var th := key()
	var open := is_open(front())
	var ink := Color("9c92a6")
	if open: ink = Color("ffd35a") if front() == current() else Color("fff1cc")
	var words: String = tr(Rules.TNAME[th])
	var font: Font = game.font_bold
	var score: Vector2i = game.theme_progress(th)
	var note := "%d/%d" % [score.x, score.y] if open else ""
	var icon: Texture2D = game.icon_tex("check" if th == "tutorial" else "star") if open else game.icon_x("lock", 2)
	var px := NAME_PX if open else 22
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var tail := icon.get_width() + (4. + font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if open else 0.)
	var x := roundf((face.size.x - w - 10. - tail) * .5)
	var y := 30. if open else 20.
	face.draw_string_outline(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("0b0710"))
	face.draw_string(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	x += roundf(w) + 10.
	face.draw_texture(icon, Vector2(x, roundf(y - 9. - icon.get_height() * .5)))
	if open:
		face.draw_string(font, Vector2(x + icon.get_width() + 4., 26), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff1cc"))
	else:
		var glow := Color("c9bccb").lerp(Color("ffd35a"), smoothstep(0., .5, nope))
		face.draw_string(font, Vector2(-20, 35), condition(front()), HORIZONTAL_ALIGNMENT_CENTER, face.size.x + 40., 12, glow)
