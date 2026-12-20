# 스테이지 전용 결과. 판과 카메라를 그대로 이어 쓰고 점수 계산은 main에 둔다.
extends Control

const DARK := [Color("#343649"), Color("#100f1d"), Color("#8f95ad"), Color("#171725")]
const GOLD := [Color("#ffcb45"), Color("#100f1d"), Color("#fff4a2"), Color("#ae5a1f")]
const READY := 1.81
const BITS := [1, 4, 2]
var game
var board: Board
var target: Dictionary = {}
var start_camera: Dictionary
var last_size := Vector2.ZERO
var start_at: float
var impact: float
var t := 0.0
var earned: int
var record: int
var failed: bool
var boss: bool
var heading: String
var caption: String
var detail: String
var inspecting := false
var actions := HBoxContainer.new()
var inspect_btn: Button
var replay_btn: Button

func begin(owner_game, alive: Array, used: int, got: int, beat: float) -> void:
	game = owner_game
	board = game.board
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	start_at = beat
	earned = got
	record = game.stars.get(game.level, 0)
	failed = not alive.is_empty()
	var level: Dictionary = Rules.LEVELS[game.level]
	caption = "%d   %s" % [game.level + 1, level.n]
	var kind: String = level.get("kind", "")
	boss = not failed and kind in ["mid", "boss"]
	start_camera = {focus = board.center_now, pitch = board.pitch, yaw = board.yaw, size = board.size}
	detail = "도미노 %d개  /  목표 %d개" % [used, game.par()]
	if failed:
		heading = "적 %d 남음" % alive.size()
		game.sfx.play("fail", -4.0)
	else:
		for enemy in game.map.enemies:
			if boss and enemy.type != "boss":
				continue
			var end: float = enemy.get("brk", enemy.deadT + Board.BREAK_T)
			if target.is_empty() or end >= impact:
				target = enemy
				impact = end
		heading = {"mid":"퀸 격파!", "boss":"테마 정복!"}.get(kind, "퍼펙트!" if earned == 7 else "클리어!")
		if earned & 2:
			detail += "  /  첫 도전 성공"
		elif record != earned:
			detail += "  /  누적 별 %d개" % game.star_n(record)
	add_child(actions)
	actions.add_theme_constant_override("separation", 7)
	var next: int = game.level + 1
	var more := next < Rules.LEVELS.size() and Rules.group_of(next) == Rules.group_of(game.level)
	if failed or more:
		action("목록", show_list, 88)
	if failed:
		action("리플레이", game.replay, 100)
		action("재도전", game.retry, 180, true)
	else:
		action("재도전", game.retry, 100)
		action("다음 스테이지" if more else "스테이지 목록", func():
			if more: game.enter_stage(next)
			else: game.show_title(true), 180, true)
	inspect_btn = plain("판 보기", toggle_board)
	replay_btn = plain("리플레이", func(): leave(game.replay))
	advance(0.0)

func plain(text: String, cb: Callable) -> Button:
	var btn: Button = game.mk_btn(text, cb, self)
	for state in ["normal","pressed","hover"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.size = Vector2(76, 34)
	btn.add_theme_color_override("font_shadow_color", Color("#130e20"))
	btn.add_theme_constant_override("shadow_offset_y", 1)
	return btn

func action(text: String, cb: Callable, width: int, primary := false) -> void:
	var btn: Button = game.mk_btn(text, func(): leave(cb), actions)
	btn.custom_minimum_size = Vector2(width, 39)
	var palette := GOLD if primary else DARK
	for state in ["normal", "hover", "pressed"]:
		var colors := palette.duplicate()
		if state == "pressed":
			colors[0] = colors[0].darkened(0.17)
		elif state == "hover":
			colors[0] = colors[0].lightened(0.1)
		btn.add_theme_stylebox_override(state, game.pix_box(colors))
		btn.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("#381e19") if primary else Color("#fff0d3"))

func leave(cb: Callable) -> void:
	game.close_stage_result()
	cb.call()

func show_list() -> void:
	game.show_title(true)

func toggle_board() -> void:
	inspecting = not inspecting
	inspect_btn.text = "결과 보기" if inspecting else "판 보기"
	advance(0.0)

func back() -> void:
	if inspecting: toggle_board()
	elif t < READY: advance(3.0)
	else: leave(show_list)

func handle_event(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		back()
		return true
	if t >= READY:
		return false
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		advance(3.0)
		return true
	return false

func advance(delta: float) -> void:
	if delta > 0.0 and t >= 4.0 and size == last_size:
		return
	last_size = size
	var prev := t
	t = minf(4.0, t + delta)
	if failed: t = maxf(t, READY)
	var mid := roundf(size.x * 0.5)
	actions.visible = not inspecting and t >= 1.56
	actions.position = Vector2(mid - roundf(actions.get_combined_minimum_size().x * 0.5), size.y - 49 + roundf(54 * (1 - smoothstep(1.56, READY, t))))
	inspect_btn.visible = t >= READY
	inspect_btn.position = Vector2(3, 3)
	replay_btn.visible = not failed and not inspecting and t >= READY
	replay_btn.position = Vector2(size.x - 79, 3)
	var beat := start_at + t * 1.92
	if not failed and delta < 1.0:
		if start_at + prev * 1.92 < impact and beat >= impact:
			game.sfx.play("break_boss" if boss else "enemy_crack", -5.0)
		if boss:
			for hit in [0.83, 1.25, 1.48]:
				if start_at + prev * 1.92 < impact + hit and beat >= impact + hit:
					game.sfx.play("box_thud" if hit == 0.83 else "knock", -4.0 if hit == 0.83 else -10.0, hit)
					if hit == 0.83: game.buzz(55, 0.65)
		for j in 3:
			var moment := 1.15 + j * 0.17
			if prev < moment and t >= moment and (earned & BITS[j]):
				game.sfx.play("ting", -4.0, 1.0 + j * 0.14)
	board.shake = 0.0
	board.off = Vector2.ZERO
	if inspecting or failed:
		var area := Rect2(6, 30 if inspecting else 57, size.x - 12, size.y - (36 if inspecting else 143))
		board.pitch = game.stage_pitch()
		board.yaw = 0
		var fit := board.fit_params(area, size, board.pitch)
		board.size = fit.size
		board.focus = fit.focus
		board.off = fit.off
	else:
		var q := smoothstep(0.0, 1.15, t)
		var cell := board.enemy_pos(target, target.deadT, true) + board.slide_off(target, impact)
		var point := Vector3(cell.x + 0.55, 0.45, cell.y + 0.6)
		if boss:
			var resting_y := (0.57 if target.kind == "boss" else 0.45) + board.crown_floor(target, beat - impact)
			point.y = lerpf(1.08, resting_y, smoothstep(impact, impact + 0.83, beat))
		else:
			point = point.lerp(Vector3(game.map.W * 0.5, 0.3, game.map.H * 0.5), 0.55)
		board.focus = start_camera.focus.lerp(point, q)
		board.size = lerpf(start_camera.size, 3.28 if boss else 6.25, q)
		board.pitch = lerpf(start_camera.pitch, 28 if boss else 45, q)
		board.yaw = lerp_angle(start_camera.yaw, -0.49 if boss else -0.22, q)
	board.apply_camera(size)
	board.update_frame(beat, t < 3.5, game.clock / 1000.0)
	queue_redraw()

func word(text: String, y: int, px: int, color: Color) -> void:
	var font: Font = game.font
	var p := Vector2(roundf((size.x - font.get_string_size(text, 0, -1, px).x) * 0.5), y)
	for shift in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN * 2, Vector2.DOWN]:
		draw_string(font, p + shift, text, 0, -1, px, Color("#170f1e"))
	draw_string(font, p, text, 0, -1, px, color)

func _draw() -> void:
	if inspecting: return
	var mid := roundf(size.x * 0.5)
	var gold := Color("#ffcb46")
	var ivory := Color("#fff0c4")
	var fade := smoothstep(0.3, 1.1, t)
	for i in 90:
		var v := absf(i - 45) / 45.0
		draw_rect(Rect2(0, floorf(i * size.y / 90), size.x, ceilf(size.y / 90)), Color(0.027, 0.03, 0.095, (0.07 + 0.91 * v * v) * fade))
	if t < 0.86: return
	var y := roundi(-90 * (1 - smoothstep(0.86, 1.2, t)))
	var span: float = game.font.get_string_size(caption, 0, -1, 12).x * 0.5 + 10
	for side in [-1, 1]:
		var x: float = mid + side * (span + 19)
		draw_rect(Rect2(x - 17, y + 17, 34, 1), gold)
		draw_rect(Rect2(x + side * 21 - 1, y + 16, 3, 3), gold)
	word(caption, y + 22, 12, gold)
	word(heading, y + 51, 24, Color("#ff9876") if failed else ivory)
	if not failed:
		for j in 3:
			var z := clampf((t - 1.15 - 0.17 * j) * 7, 0, 1)
			if z <= 0: continue
			var x := mid + (j - 1) * 42
			var cy := 71 + absi(j - 1) * 5
			var w := roundf((1 + 0.9 * (1 - z)) * (39 if j == 1 else 26))
			var tex = game.icon_x("star" if record & BITS[j] else "star_e", 3 if j == 1 else 2)
			draw_texture_rect(tex, Rect2(x - floorf(w/2), cy - floorf(w/2), w, w), false)
		for i in (40 if earned == 7 else 14):
			var x := fmod(i * 137 + 39, size.x)
			var py := roundf(192 - fmod(i * 157 + 30 * t, 134))
			if absf(x - mid) < 94: continue
			draw_rect(Rect2(x, py, 2, 2), gold if i%2 else ivory)
	if actions.visible:
		word(detail, int(actions.position.y) - 11, 12, ivory)
