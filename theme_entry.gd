# 테마 회전판과 스테이지 지도를 잇는 연출. 화면을 덮지 않고, 고른 땅으로 다가가 들어가면
# 그 안에서 지도가 나타난다. 뒤로 가면 똑같은 장면을 거꾸로 돌려 멀어진다.
extends Control

const Ring = preload("res://theme_ring.gd")
const IN := .62
const OUT := .42
const CLOSER := 1.75       # 다가갔을 때 땅이 커지는 배수
var game
var key: String
var from: Rect2            # 시작할 때 땅 그림의 자리
var back := false          # 스테이지 → 회전판
var gate                   # 땅 입구 장면에서 이어질 때 그 장면
var t := 0.
var ready_frames := 0
var note_x := 0.

func begin(owner_game, theme: String, start: Rect2, backwards := false, scene: Control = null) -> void:
	game = owner_game
	key = theme
	back = backwards
	gate = scene
	from = start if not back else game.theme_ring.picture(Rules.THEME_ORDER.find(key))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	material = game.theme_ring.material
	game.theme_ring.away = true
	game.themes_box.show()
	game.levels_head.show()
	game.title_sel.show()
	# 뒤 배경은 두 화면이 똑같으니 한 장만 두고, 위의 것들만 바꿔치기 (배경이 번쩍이지 않게)
	for j in 2: game.levels_head.get_child(j).hide()
	pose()

func finish() -> void:
	if game.theme_entry != self: return
	game.theme_entry = null
	var ring: Control = game.theme_ring
	ring.away = false
	ring.scale = Vector2.ONE
	ring.pivot_offset = Vector2.ZERO
	ring.dimmer.show()
	for box in [game.levels_head, game.title_sel]:
		box.modulate.a = 1.
	fade_ring(1.)
	for j in 2: game.levels_head.get_child(j).show()
	game.themes_box.visible = game.screen == "themes"
	game.levels_head.visible = game.screen == "levels"
	game.title_sel.visible = game.screen == "levels"
	game.grow_map(1.)
	if back or game.screen != "levels": game.settle_tiles()
	else: game.tiles_go = game.tiles_t < INF
	if ready_frames >= 3: game.note_frame.position.x = note_x
	if is_instance_valid(gate): gate.queue_free()
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	ready_frames += 1
	if ready_frames < 3: return   # 스테이지 화면의 칸 자리가 잡힌 뒤 시작
	if ready_frames == 3: note_x = game.note_frame.position.x
	t += minf(delta, .05) / (OUT if back else IN)
	if not back and t >= .56: game.tiles_go = game.tiles_t < INF
	if t >= 1.:
		finish()
		return
	pose()

# 0 = 회전판, 1 = 스테이지 지도
func depth() -> float:
	return 1. - t if back else t

func closer() -> float:
	var q := clampf(depth() / .72, 0., 1.)
	return lerpf(1., CLOSER if gate == null else 1.3, q * q * (3. - 2. * q))

func pose() -> void:
	var q := depth()
	var levels := smoothstep(.54, .84, q)
	game.levels_head.modulate.a = levels
	game.title_sel.modulate.a = levels
	# 지도도 같은 방향으로 앞으로 다가와 자리를 잡음
	var settle := 1. - pow(1. - clampf((q - .4) / .6, 0., 1.), 3.)
	game.grow_map(lerpf(.82, 1., settle))
	if ready_frames >= 3: game.note_frame.position.x = note_x + roundf(18. * (1. - settle))
	var ring: Control = game.theme_ring
	ring.pivot_offset = from.get_center()
	ring.scale = Vector2.ONE * closer()
	fade_ring(0. if gate != null else 1. - smoothstep(.08, .5, q))
	if gate != null and is_instance_valid(gate): gate.visible = q < .3
	queue_redraw()

func fade_ring(a: float) -> void:
	var ring: Control = game.theme_ring
	ring.self_modulate.a = a
	for c in ring.get_children():
		if c != ring.dimmer: c.modulate.a = a
	for c in game.themes_box.get_children():
		if c != ring and c.get_index() > 0: c.modulate.a = a

func _draw() -> void:
	var q := depth()
	if gate != null:   # 입구 장면은 어둠에 잠겼다가 걷히며 지도로
		var dark := smoothstep(0., .28, q) * (1. - smoothstep(.32, .6, q))
		draw_rect(Rect2(Vector2.ZERO, size), Color(.055, .036, .075, dark))
	var z := closer()
	var r := Rect2(from.get_center() - from.size * z * .5, from.size * z)
	var a := 1. - smoothstep(.42, .66, q)
	if a > 0: draw_texture_rect_region(Ring.SHEET, r, Ring.cell(Rules.THEME_ORDER.find(key), game.theme_frame), Color(1, 1, 1, a))
