# 테마 회전판과 스테이지 지도를 잇는 연출. 화면을 덮지 않고, 앞에 있던 땅이 날아가
# 스테이지 화면 오른쪽 칸에 앉는 동안 그 자리에서 지도가 펼쳐진다. 뒤로 가면 거꾸로 돌아온다.
extends Control

const Ring = preload("res://theme_ring.gd")
const IN := .62
const OUT := .40
var game
var key: String
var from: Rect2
var back := false          # 스테이지 → 회전판
var gate                   # 땅 입구 장면에서 이어질 때 그 장면
var t := 0.
var ready_frames := 0
var landed := false

func begin(owner_game, theme: String, start: Rect2, backwards := false, scene: Control = null) -> void:
	game = owner_game
	key = theme
	from = start
	back = backwards
	gate = scene
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	material = game.theme_ring.material
	game.theme_ring.away = true
	game.note_pic.hide()
	game.themes_box.show()
	game.levels_head.show()
	game.title_sel.show()
	# 뒤 배경은 두 화면이 똑같으니 한 장만 두고, 위의 것들만 바꿔치기 (배경이 번쩍이지 않게)
	for j in 2: game.levels_head.get_child(j).hide()
	pose(0.)

func finish() -> void:
	if game.theme_entry != self: return
	game.theme_entry = null
	game.theme_ring.away = false
	game.note_pic.show()
	for box in [game.levels_head, game.title_sel]:
		box.modulate.a = 1.
	fade_ring(1.)
	for j in 2: game.levels_head.get_child(j).show()
	game.themes_box.visible = game.screen == "themes"
	game.levels_head.visible = game.screen == "levels"
	game.title_sel.visible = game.screen == "levels"
	game.unfold_map(1.)
	if is_instance_valid(gate): gate.queue_free()
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	ready_frames += 1
	if ready_frames < 3: return   # 스테이지 화면의 칸 자리가 잡힌 뒤 시작
	t += minf(delta, .05) / (OUT if back else IN)
	if not back and not landed and t >= .74:
		landed = true
		game.sfx.play("place", -8., .9)
	if t >= 1.:
		finish()
		return
	pose(t)

func pose(q: float) -> void:
	var levels := smoothstep(.12, .55, q) if not back else 1. - smoothstep(.1, .7, q)
	game.levels_head.modulate.a = levels
	game.title_sel.modulate.a = levels
	fade_ring(1. - smoothstep(0., .4, q) if not back else smoothstep(.3, 1., q))
	game.unfold_map(smoothstep(.3, 1., q) if not back else 1. - smoothstep(0., .75, q))
	if gate != null:   # 입구 장면은 어둠에 잠겼다가 걷히며 지도로
		if is_instance_valid(gate): gate.visible = q < .24
		levels = smoothstep(.24, .3, q)
		game.levels_head.modulate.a = levels
		game.title_sel.modulate.a = levels
		fade_ring(0.)
	queue_redraw()

func fade_ring(a: float) -> void:
	var ring: Control = game.theme_ring
	ring.self_modulate.a = a
	for c in ring.get_children():
		if c != ring.dimmer: c.modulate.a = a
	for c in game.themes_box.get_children():
		if c != ring and c.get_index() > 0: c.modulate.a = a

func _draw() -> void:
	var k := Rules.THEME_ORDER.find(key)
	var home: Rect2 = game.note_pic.get_global_rect()
	var a: Rect2 = from if not back else home
	var b: Rect2 = home if not back else game.theme_ring.picture(k)
	if ready_frames < 3: b = a
	var q := clampf(t / (.78 if not back else 1.), 0., 1.)
	q = q * q * (3. - 2. * q)
	var r := Rect2(a.position.lerp(b.position, q), a.size.lerp(b.size, q))
	r.position.y -= sin(PI * q) * 12.   # 살짝 떠서 날아감
	if gate != null:
		var dark := smoothstep(0., .22, t) * (1. - smoothstep(.3, .6, t))
		draw_rect(Rect2(Vector2.ZERO, size), Color(.055, .036, .075, dark))
	draw_texture_rect_region(Ring.SHEET, r, Ring.cell(k, game.theme_frame))
