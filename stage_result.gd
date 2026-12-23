# 스테이지 전용 결과. 판과 카메라를 그대로 이어 쓰고 점수 계산은 main에 둔다.
extends Control

const READY := 1.81
const BITS := Rules.STAR_ORDER
var game
var last_pointer := Vector2.INF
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
var survivors := []
var striker := -1
const STRIKE := 0.66
const FAIL_PITCH := 41.0
const FAIL_YAW := -0.13
var boss: bool
var heading: String
var caption: String
var detail: String
var placed_count: int
var goal_count: int
var inspecting := false
const PanelArt = preload("res://result_art.gd")
var panel := PanelArt.new()
var actions := Control.new()
var inspect_btn: Button
var replay_btn: Button
var hint_btn: Button   # 여러 번 실패했을 때만 나옴
var skip_btn: Button
var has_list := false
const PalaceEnding = preload("res://palace_ending.gd")
var ending: PalaceEnding

func start_ending(first_clear: bool) -> void:
	if failed or not boss or target.is_empty():
		return
	var body = board.en_nodes[game.map.enemies.find(target)]
	if not body.has_meta("worn"):
		return
	ending = PalaceEnding.new()
	add_child(ending)
	ending.begin(self, body.get_meta("worn"), not first_clear)

func in_ending() -> bool:
	return ending != null and ending.frame < PalaceEnding.REVEAL

func finish_ending() -> void:
	ending.hide()
	ending.queue_free()
	ending = null

func skip_ending() -> void:
	if ending.skippable:
		finish_ending()
		t = maxf(t, .69)
		advance(0.0)

func begin(owner_game, alive: Array, used: int, got: int, beat: float) -> void:
	game = owner_game
	board = game.board
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	start_at = beat
	earned = got
	record = game.stars.get(game.level, 0)
	failed = not alive.is_empty()
	var level: Dictionary = Rules.LEVELS[game.level]
	caption = "%d   %s" % [game.level + 1, tr(level.n)]
	var kind: String = level.get("kind", "")
	boss = not failed and kind in ["mid", "boss"]
	start_camera = {focus = board.center_now, pitch = board.pitch, yaw = board.yaw, size = board.size}
	placed_count = used
	goal_count = game.par()
	detail = tr("배치 %d개  /  목표 %d개") % [used, goal_count]
	if failed:
		heading = ""
		survivors = alive
		detail = tr("처치 %d / %d") % [game.map.enemies.size() - alive.size(), game.map.enemies.size()]
		choose_striker()
		game.sfx.play("fail", -4.0)
	else:
		for enemy in game.map.enemies:
			if boss and enemy.type != "boss":
				continue
			var end: float = enemy.get("brk", enemy.deadT + Board.BREAK_T)
			if target.is_empty() or end >= impact:
				target = enemy
				impact = end
		heading = "체크메이트!"
	add_child(panel)
	panel.setup(self)
	panel.add_child(actions)
	actions.mouse_filter = MOUSE_FILTER_IGNORE
	var next: int = game.level + 1
	var more := next < Rules.LEVELS.size() and Rules.group_of(next) == Rules.group_of(game.level)
	has_list = failed or more
	if failed:
		fail_actions()
	else:
		if has_list:
			action("목록", show_list)
		action("재도전", game.retry)
		if more:
			action("다음 스테이지", func(): game.enter_next_stage(next, last_pointer), true)
		elif game.pending_theme != "":
			action("테마 선택", func(): game.show_screen("themes"), true)
		else:
			action("스테이지 목록", show_list, true)
	inspect_btn = plain("판 보기", toggle_board)
	replay_btn = plain("다시보기", func(): leave(game.replay))
	advance(0.0)

# 여러 번 실패한 판: 윗줄에 재도전과 힌트를 나란히, 아랫줄에 건너뛰기까지 세 칸
func fail_actions() -> void:
	var with_hint: bool = game.stage_hint_ready()
	var with_skip: bool = game.stage_skip_ready()
	var third := 56 if with_skip else 86
	place(game.menu_btn("목록", true, func(): leave(show_list), actions), 17, 217, third, 34)
	place(game.menu_btn("다시보기", true, func(): leave(game.replay), actions), 78 if with_skip else 109, 217, third, 34)
	if with_skip:
		skip_btn = game.menu_btn("건너뛰기", true, func(): leave(func(): game.skip_stage(last_pointer)), actions)
		place(skip_btn, 139, 217, third, 34)
	var again: Button = game.menu_btn("재도전", false, func(): leave(game.retry), actions)
	again.set_meta("action_sfx", true)
	place(again, 17, 173, 86 if with_hint else 178, 39)
	if with_hint:
		hint_btn = game.menu_btn("", true, take_hint, actions)
		place(hint_btn, 109, 173, 86, 39)
		var price: int = game.stage_hint_price()
		hint_btn.accessibility_name = tr("힌트 무료") if price == 0 else tr("힌트 도전 별 %d개") % price
		hint_btn.draw.connect(draw_hint_price.bind(price))
		if price > 0:
			detail += "  ·  " + tr("도전 별 %d") % game.challenge_stars

func place(btn: Button, x: int, y: int, w: int, h: int) -> void:
	btn.position = Vector2(x, y)
	btn.size = Vector2(w, h)

func take_hint() -> void:
	if game.can_pay_stage_hint():
		return leave(game.retry_with_hint)
	# 별이 모자라면 왜 안 되는지와 얻는 곳을 바로 알림
	detail = "도전 모드에서 별 획득"
	game.sfx.play("blocked", -12.)
	panel.queue_redraw()

func draw_hint_price(price: int) -> void:
	var down := 3 if hint_btn.button_pressed else 0
	var enough: bool = game.can_pay_stage_hint()
	var word := tr("힌트")
	var tag := tr("무료") if price == 0 else str(price)
	var ink := Color("faf0ce") if enough else Color("a98f7f")
	var font: Font = game.font_bold
	var a := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var b := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var icon := 0 if price == 0 else 18
	var x := roundf((hint_btn.size.x - a - 6 - icon - b) / 2)
	hint_btn.draw_string(font, Vector2(x + 1, 23 + down), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("301a0b"))
	hint_btn.draw_string(font, Vector2(x, 22 + down), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	x += a + 6
	if price > 0:   # 도전 별: 꾸미기 화면과 같은 보라색 보석 별
		hint_btn.draw_texture(game.icon_tex("star"), Vector2(x, 11 + down), Color.WHITE if enough else Color(.6, .55, .6))
		hint_btn.draw_rect(Rect2(x + 4, 16 + down, 5, 5), Color("803dc2"))
		hint_btn.draw_rect(Rect2(x + 5, 16 + down, 2, 2), Color("fff3ff"))
		x += icon
	hint_btn.draw_string(font, Vector2(x, 22 + down), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("8df0c9") if price == 0 else (Color("ffe293") if enough else Color("ff9d84")))

func plain(text: String, cb: Callable) -> Button:
	var btn: Button = game.mk_btn(text, cb, self)
	for state in ["normal","pressed","hover"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.size = Vector2(76, 34)
	btn.add_theme_color_override("font_shadow_color", Color("#130e20"))
	btn.add_theme_constant_override("shadow_offset_y", 1)
	return btn

func action(text: String, cb: Callable, primary := false) -> void:
	var index := actions.get_child_count()
	var btn: Button = game.menu_btn(text, not primary, func(): leave(cb), actions)
	if cb == game.retry:
		btn.set_meta("action_sfx", true)
	var full := primary or (not failed and index == 0 and not has_list)
	btn.position = Vector2(17 if full else 17+index*92, 173 if primary else 217)
	btn.size = Vector2(178 if full else 86, 39 if primary else 34)

func leave(cb: Callable) -> void:
	game.close_stage_result()
	cb.call()

func show_list() -> void:
	game.show_title(true)

func toggle_board() -> void:
	inspecting = not inspecting
	if failed: t = 4.0
	inspect_btn.text = "결과 보기" if inspecting else "판 보기"
	advance(0.0)

func back() -> void:
	if ending != null:
		skip_ending()
		return
	if inspecting: toggle_board()
	elif not failed and t < READY: advance(3.0)
	else: leave(show_list)

func handle_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		last_pointer = event.position
	if event.is_action_pressed("ui_cancel"):
		back()
		return true
	if ending != null:
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
			skip_ending()
		return true
	if failed or t >= READY:
		return false
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		if t >= 1.05 and (event is InputEventScreenTouch or event is InputEventMouseButton):
			for btn in actions.get_children():
				if btn.get_global_rect().has_point(event.position):
					return false
		advance(3.0)
		return true
	return false

static func star_time(i: int) -> float:
	return 1.15 + i * 0.17

func advance(delta: float) -> void:
	if ending != null:
		ending.tick(delta)
		if in_ending():
			return
		if t == 0.0:
			t = .69
		if ending.frame >= PalaceEnding.END:
			finish_ending()
	if delta > 0.0 and t >= 4.0 and size == last_size:
		return
	last_size = size
	var prev := t
	t = minf(4.0, t + delta)

	var slide := 1.0 if failed else smoothstep(.68,1.05,t)
	panel.visible = not inspecting and slide > 0
	panel.position = Vector2(size.x - roundf(220 * slide), roundf((size.y-panel.size.y)*.5) + panel.recoil(t))
	panel.queue_redraw()
	actions.visible = not inspecting
	inspect_btn.visible = failed or t >= READY
	inspect_btn.position = Vector2(3,3)
	replay_btn.visible = not failed and not inspecting and t >= READY
	replay_btn.position = Vector2(size.x - 298, 3)
	var beat := start_at + t * 1.92
	if not failed and delta < 1.0:
		if start_at + prev * 1.92 < impact and beat >= impact:
			if boss: game.sfx.boss_break(target.kind == "boss")
			else: game.sfx.play("enemy_crack", -5.0)
		if boss:
			for hit in [0.83, 1.25, 1.48]:
				if start_at + prev * 1.92 < impact + hit and beat >= impact + hit:
					if hit == 0.83:
						game.sfx.crown_landing(target.kind == "boss")
						game.buzz(55, 0.65)
					else:
						game.sfx.play("knock", -10., hit)
		for j in 3:
			var moment := star_time(j)
			if prev < moment and t >= moment and (earned & BITS[j]):
				game.sfx.play("ting", -9.0 if boss else -4.0, 1.0 + j * 0.14)
				game.sfx.play("knock", -10., 1.3)
		if earned == 7 and prev < PanelArt.LAND and t >= PanelArt.LAND:
			game.sfx.play("box_thud", -8. if boss else -4.)
			game.sfx.play("ting", -8. if boss else -4., 1.55)
			game.buzz(45, .55)
	board.shake = 0.0
	board.off = Vector2.ZERO
	if inspecting:
		var area := Rect2(6, 30, size.x - 12, size.y - 36)
		board.pitch = game.stage_pitch()
		board.yaw = 0
		var fit := board.fit_params(area, size, board.pitch)
		board.size = fit.size
		board.focus = fit.focus
		board.off = fit.off
	elif failed:
		frame_survivors()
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
	if not inspecting:
		var move := smoothstep(0.,.64,t) if failed else slide
		board.off.x = 110.0 * board.size / size.y * move
	board.apply_camera(size)
	# 연출이 끝나면 기본 판과 같은 최종 시각으로 문·스위치·탄 장작 상태를 유지한다.
	board.update_frame(beat if t < 3.5 else 1e9, t < 3.5, game.clock / 1000.0)
	if failed and not inspecting:
		counterattack(prev)
	queue_redraw()

# 보스 우선, 그 외에는 마지막으로 넘어진 패에 가장 가까운 말을 고른다.
func choose_striker() -> void:
	var origin := Vector2(game.map.W, game.map.H) * 0.5
	var last := -INF
	for d in game.map.doms:
		if d.get("fell", false) and d.fallT > last:
			last = d.fallT
			origin = Vector2(d.x, d.y)
	var nearest := INF
	for i in game.map.enemies.size():
		var e: Dictionary = game.map.enemies[i]
		if e.get("dead", false): continue
		var distance := origin.distance_squared_to(Vector2(e.x, e.y))
		if e.type == "boss" or distance < nearest:
			striker = i
			nearest = distance
		if e.type == "boss": break

# 남은 말의 발끝부터 왕관까지 카메라 평면에 투영해 제목과 버튼 사이에 맞춘다.
func frame_survivors() -> void:
	var right := Vector3.RIGHT.rotated(Vector3.UP, FAIL_YAW)
	var up := Vector3.UP.rotated(Vector3.RIGHT, -deg_to_rad(FAIL_PITCH)).rotated(Vector3.UP, FAIL_YAW)
	var bounds := Rect2()
	var center := Vector3.ZERO
	for e in survivors:
		var foot := Vector3(e.x + 0.5, 0, e.y + 0.55)
		center += foot
		var p := Vector2(right.dot(foot), up.dot(foot))
		var box := Rect2(p - Vector2(0.53, 0.39), Vector2(1.06, board.actor_height(e) * up.y + 0.72))
		bounds = bounds.merge(box) if bounds.has_area() else box
	center /= survivors.size()
	var offset := bounds.get_center() - Vector2(right.dot(center), up.dot(center))
	var zoom := maxf(5.3, maxf(bounds.size.x / (size.x - 258), bounds.size.y / (size.y - 72)) * size.y)
	var q := smoothstep(0.0, 0.64, t)
	board.focus = start_camera.focus.lerp(center + right * offset.x + up * (offset.y - 6.0 * zoom / size.y), q)
	board.size = lerpf(start_camera.size, zoom, q)
	board.pitch = lerpf(start_camera.pitch, FAIL_PITCH, q)
	board.yaw = lerp_angle(start_camera.yaw, FAIL_YAW, q)

# update_frame이 복원한 모델에만 한 박자 움직임을 더한다. 판과 정답은 건드리지 않는다.
func counterattack(prev: float) -> void:
	if prev < .38 and t >= .38: game.sfx.play("box_thud", -6.)
	if prev < STRIKE and t >= STRIKE:
		game.sfx.play("knock", -8.0)
		game.buzz(20, 0.28)
	if t < 0.29 or t >= 0.94: return
	var actor: Node3D = board.en_nodes[striker]
	# 바닥을 축으로 화면 좌우로 한 번 까딱한다.
	var left := smoothstep(0.29, 0.46, t) - smoothstep(0.46, STRIKE, t)
	var right := smoothstep(0.46, STRIKE, t) - smoothstep(STRIKE, 0.94, t)
	var axis := Vector3.BACK.rotated(Vector3.UP, board.yaw)
	actor.basis = Basis(axis, deg_to_rad(6.0 * left - 7.0 * right)) * actor.basis
	if actor.has_meta("worn"):
		board.sync_worn_crown(actor)

func draw_counter() -> void:
	if t < 0.29: return
	var e: Dictionary = game.map.enemies[striker]
	var base := board.to_screen(Vector3(e.x + 0.5, 0, e.y + 0.55)).round()
	var radius := clampf(size.y / board.size * 0.48, 9, 27)
	var pulse := clampf((t - STRIKE) / 0.32, 0, 1)
	for side in [-1, 1]:
		var p := base + Vector2(side * roundf(radius), 1)
		var mark := PackedVector2Array([p + Vector2(0,-5), p, p + Vector2(-side*5,2)])
		draw_polyline(mark, Color("#36172a"), 4)
		draw_polyline(mark, Color("#ffab62"), 2)
		if pulse > 0 and pulse < 1:
			for j in 3:
				var ray := Vector2(side, (j-1)*0.48)
				var point := p + ray * (4 + pulse * 27)
				draw_line(point.round(), (point + ray * (1-pulse)*13).round(), Color(1,0.68,0.32,1-pulse), 3)

func _draw() -> void:
	if inspecting: return
	for i in 36:
		var shade := .72*pow(1.-i/36.,2)
		for y in [i*2,size.y-2-i*2]:
			draw_rect(Rect2(0,y,size.x,2),Color(.045,.025,.09,shade))
	if failed:
		draw_counter()
		var pulse := sin(PI * clampf((t - .56) / .36,0,1))
		for i in 18:
			draw_rect(Rect2(i*2,0,2,size.y),Color(.86,.18,.06,.38*pulse*(1-i/18.)))

	else:
		for i in (46 if earned==7 else 19):
			var a := t - star_time(i%3)
			if a < 0 or a > 1.7: continue
			var p := Vector2(size.x-220,90) + Vector2(-120-i*57%300,-75-i*41%222)*a + Vector2.DOWN*300*a*a
			draw_rect(Rect2(p.round(), Vector2(3,5)), Color("ffca49") if i%2 else Color("fff2aa"))
