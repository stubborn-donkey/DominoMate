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

func setup(owner_game) -> void:
	game = owner_game
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	disc.set_anchors_preset(PRESET_FULL_RECT)
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	disc.show_behind_parent = true
	disc.material = ShaderMaterial.new()
	disc.material.shader = preload("res://theme_ring.gdshader")
	add_child(disc)
	plate = game.mk_btn("", enter, self)
	plate.size = Vector2(176, 34)
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.set_anchors_preset(PRESET_FULL_RECT)
	face.draw.connect(draw_plate)
	plate.add_child(face)
	prev = arrow(-1, "이전 테마")
	next = arrow(1, "다음 테마")
	resized.connect(place)
	place()

func arrow(way: int, label: String) -> Button:
	var b: Button = game.menu_btn("", true, step.bind(way), self)
	b.size = Vector2(44, 34)
	b.accessibility_name = tr(label)
	var ic := TextureRect.new()
	ic.texture = game.icon_tex("arrow_l")
	ic.flip_h = way > 0
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ic.offset_bottom = -4
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(ic)
	return b

func place() -> void:
	var y := lift() + 230
	var x := roundf(size.x * .5)
	plate.position = Vector2(x - 88, y)
	prev.position = Vector2(x - 140, y)
	next.position = Vector2(x + 96, y)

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

func busy() -> bool:
	return game.gate_memory != null or game.theme_reveal != null or game.tr_t0 >= 0

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var was := front()
	if drag.is_empty() and turn != goal:
		turn = lerpf(turn, goal, 1. - exp(-delta * 11.))
		if absf(turn - goal) < .004:
			turn = goal
		queue_redraw()
	if was != front():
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
	return 1. / (1. + DEEP * (1. - cos(angle(k))) * .5)

func picture(k: int) -> Rect2:
	var s := near_of(k)
	var foot := Vector2(size.x * .5 + spread() * sin(angle(k)) * s, lift() + HORIZON + DROP * s)
	var z := NEAR * s
	return Rect2((foot - FOOT * z).round(), PIC * z)

func by_depth() -> Array:
	var order := range(count())
	order.sort_custom(func(a, b): return near_of(a) < near_of(b))
	return order

func _draw() -> void:
	disc.material.set_shader_parameter("view", size)
	disc.material.set_shader_parameter("horizon", lift() + HORIZON)
	disc.material.set_shader_parameter("drop", DROP)
	disc.material.set_shader_parameter("deep", DEEP)
	disc.material.set_shader_parameter("radius", spread())
	disc.material.set_shader_parameter("turn", turn / count())
	var order := by_depth()
	for k in order:
		var s := near_of(k)
		var r := picture(k)
		var top: bool = k == order[-1]
		if top and shade > 0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(.045, .025, .09, .6 * shade))
		var open := is_open(k)
		var light := lerpf(.42, 1., smoothstep(.2, .95, s))
		var tone := Color(light, light, minf(1., light * 1.08))
		if not open: tone = tone * Color(.5, .48, .58)
		tone.a = 1.
		if top and (boost != 1. or tilt != 0.):
			var mid := r.get_center()
			draw_set_transform(mid, tilt, Vector2.ONE * boost)
			r.position -= mid
		draw_texture_rect_region(SHEET, r, Rect2(PIC.x * game.theme_frame, PIC.y * k, PIC.x, PIC.y), tone)
		if not open:
			var lock: Texture2D = game.icon_tex("lock")
			var z := 3. if s > .8 else (2. if s > .45 else 1.)
			var at := (r.position + r.size * Vector2(.5, .56) - lock.get_size() * z * .5).round()
			draw_texture_rect(lock, Rect2(at, lock.get_size() * z), false, Color(light, light, light))
		draw_set_transform(Vector2.ZERO)

func update_plate() -> void:
	var k := front()
	var th := key()
	var open := is_open(k)
	var gold := k == current()
	if open:
		for s in [["normal", 4, false], ["hover", 4, true], ["pressed", 1, true]]:
			plate.add_theme_stylebox_override(s[0], game.push_box(s[1], s[2], not gold))
	else:
		plate.add_theme_stylebox_override("normal", game.pix_box(game.STONE_D))
		plate.add_theme_stylebox_override("hover", game.pix_box(game.STONE_H))
		plate.add_theme_stylebox_override("pressed", game.pix_box(game.STONE_P))
	var score: Vector2i = game.theme_progress(th)
	var words := tr("%s 완료 %d/%d" if th == "tutorial" else "%s 별 %d/%d")
	plate.accessibility_name = words % [tr(Rules.TNAME[th]), score.x, score.y] if open else tr("%s 잠김") % tr(Rules.TNAME[th])
	face.queue_redraw()
	queue_redraw()

func draw_plate() -> void:
	var th := key()
	var open := is_open(front())
	var ink := Color("301a0b") if open and front() == current() else Color("fff1cc")
	var words: String = tr(Rules.TNAME[th])
	face.draw_string(game.font_bold, Vector2(14, 21), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	if open:
		var score: Vector2i = game.theme_progress(th)
		var t := "%d/%d" % [score.x, score.y]
		var w: float = game.font_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		face.draw_string(game.font_bold, Vector2(162 - w, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
		face.draw_texture(game.icon_tex("check" if th == "tutorial" else "star"), Vector2(roundf(162 - w - 17), 9))
	else:
		face.draw_texture(game.icon_x("lock", 2), Vector2(140, 6))
