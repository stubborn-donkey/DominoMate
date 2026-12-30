# ===== 맵 만들기 화면 =====
# 실제 3D 판을 뒤에 그대로 보여 주고, 그 위에 이 화면이 도구 줄을 얹어요.
#  왼쪽: 도구 묶음  아래: 고른 묶음의 도구  오른쪽 아래: 밀기 (놓아 둔 도미노를 그 자리에서 밀어 봄)
#  칸을 누르면 고른 도구를 놓고, 같은 것을 다시 누르면 치워요. 지형은 끌어서 이어 칠할 수 있어요.
#  도미노는 게임과 똑같이: 누르면 놓기·회수, 누른 채 끌면 그 방향을 봐요.
extends "res://domino_icon.gd"

const Code = preload("res://arena_code.gd")
const Art = preload("res://arena_art.gd")
# 묶음은 만드는 차례대로: 판 크기 → 지형 → 장치(맵에 붙박이로 있는 것) → 말 → 도미노(푸는 사람이 쓰는 것)
const TABS := ["판", "지형", "장치", "말", "도미노"]
enum Tab {BOARD, GROUND, GEAR, PIECE, MINE}
const TAB_W := 60
const TOP := 32          # 위 줄 높이
const BAR := 50          # 아래 도구 줄 높이
const TILE_NAMES := {f = "바닥", rock = "바위", hole = "구멍", water = "물", lily = "연잎", lava = "용암", wood = "나무더미", puddle = "물웅덩이"}
const PIECE_NAMES := {pawn = "폰", bishop = "비숍", knight = "나이트", rook = "룩", queen = "퀸", king = "킹"}
const EL_NAMES := {"": "무속성", "fire": "불", "water": "물", "elec": "전기"}
const GROUND := ["f", "rock", "hole", "water", "lily", "puddle", "lava", "wood"]
const GEAR := ["ball", "mir0", "mir1", "sw", "door", "wire", "n", "big", "split"]
# 단추 그림 아래에 적는 짧은 이름
const SHORT := {f = "바닥", rock = "바위", hole = "구멍", water = "물", lily = "연잎", puddle = "웅덩이", lava = "용암", wood = "장작",
	ball = "구슬", mir0 = "반사벽", mir1 = "반사벽", sw = "버튼", door = "문", wire = "전선", push = "시작"}
const UNDO_MAX := 40
# 아이콘은 실제 게임 판을 찍은 그림 (tests/arena_icons.gd 가 만듦). 한 장에 ICON 크기로 이어 붙어 있음
const ICON := Art.ICON
const ICON_COLS := Art.ICON_COLS
const SHEET := Art.SHEET

static func icon_keys() -> Array:
	var out := GROUND + ["ball", "mir0", "mir1", "sw", "door", "wire", "push"]
	for k in Code.DOMS:
		for el in Code.ELS: out.append("dom_%s_%s" % [k, el])
	for pc in Code.PIECES:
		for el in Code.ELS: out.append("piece_%s_%s" % [pc, el])
	return out

var game
var arena
var map := {}
var tab := 0
var undo := []
var ground := "rock"
var gear := "ball"
var pen := {pc = "pawn", el = "", hp = 1}
var gear_el := ""        # 중립 도미노의 속성
var mine := 0            # 놓아 볼 도미노 종류 (Code.kind_of 번호)
var bag_open := false    # 도미노 묶음에서 가방 개수판을 펼침
var starting := false    # 도미노 묶음에서 시작 칸을 놓는 중
var menu := ""            # 속성 고르는 줄이 열린 도미노·말 모양 ("" = 닫힘)
var menu_x := 0.0
var els := {}            # 모양마다 마지막에 고른 속성. 열쇠 = "묶음 번호 + 모양"
var hold = null          # 도미노를 놓으려고 누르고 있는 칸 {c, p, dir}
var erase := false
var note := ""
var note_until := 0.0
var last_cell = null     # 끌어서 칠할 때 바로 앞 칸
var stroke := false
var stale := false       # 판을 다시 그려야 함
var spots := []          # 누를 수 있는 자리 [{r = 사각형, f = 할 일, on, kind, v}]
var hot := -1
var aims := Control.new()  # 도미노가 볼 방향 화살표 (카메라가 움직일 때도 맞도록 매번 다시 그림)
var keys := icon_keys()   # 아이콘 그림의 차례

func setup(g, a) -> void:
	game = g
	arena = a
	font = g.font_bold
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(refresh)
	aims.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	aims.mouse_filter = MOUSE_FILTER_IGNORE
	aims.show_behind_parent = true
	aims.draw.connect(draw_aims)
	add_child(aims)

func open(d: Dictionary) -> void:
	if not is_same(map, d):   # 밀어 보고 돌아왔을 때는 도구와 되돌리기 기록을 그대로 둠
		undo.clear()
		tab = Tab.BOARD
		erase = false
		starting = false
		bag_open = false
	map = d
	hold = null
	menu = ""
	last_cell = null
	stroke = false
	say("")
	rebuild()

func say(t: String) -> void:
	note = t
	note_until = game.clock + 2200.0
	queue_redraw()

# 판이 보일 자리 (main.gd 의 카메라가 물어봄)
func board_area() -> Rect2:
	var pad: Vector2 = game.edge_insets
	return Rect2(pad.x + TAB_W + 8, TOP + 14, size.x - pad.x - pad.y - TAB_W - 12, size.y - TOP - BAR - 24)

func rebuild() -> void:
	stale = false
	game.map = Code.to_board(map)
	for s in map.trial:
		game.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = Code.kind_of(s.i)})
	game.phase = "place"
	game.show_sol = false
	game.cam_man = null
	game.board.build_terrain(game.map)
	game.board.build_dynamic()
	game.board.build_trail([])
	game.board.show_solution(false)
	game.board.update_frame(1e9, false, game.clock / 1000.0)
	refresh()

func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	if stale:
		rebuild()
	aims.queue_redraw()
	if note != "" and game.clock > note_until:
		note = ""
		queue_redraw()

# ----- 고치기 -----
func remember() -> void:
	undo.append(map.duplicate(true))
	if undo.size() > UNDO_MAX:
		undo.pop_front()

# 고친 뒤 꼭 부름: 맵이 달라졌으니 '검증 완료'를 떼고 저장 예약
func changed() -> void:
	map.sol = []
	# 놓아 본 도미노가 설 수 없게 된 칸이면 거둠
	for s in map.trial.duplicate():
		var k: int = s.y * map.W + s.x
		if s.x >= map.W or s.y >= map.H or not can_stand(k):
			drop_trial(s)
	touched()

# 맵은 그대로이고 놓아 본 도미노만 달라짐
func touched() -> void:
	note = ""
	stale = true
	arena.save_soon()
	refresh()

func can_stand(k: int) -> bool:
	var t: String = Code.TILES[map.tiles[k]]
	return not Rules.NOSTAND.has(t.left(3)) and not Rules.NOSTAND.has(t) and map.things.get(k, {t = "push"}).t == "push"

# ----- 놓아 보는 도미노. 가방은 놓은 만큼 저절로 채워짐 -----
func trial_at(c: Vector2i):
	for s in map.trial:
		if s.x == c.x and s.y == c.y:
			return s
	return null

func trial_count(i: int) -> int:
	return map.trial.filter(func(s): return s.i == i).size()

func drop_trial(s: Dictionary) -> void:
	# 가방에 따로 더 넣은 것이 없으면 같이 줄임. 검증한 배치가 쓰는 개수보다는 줄이지 않음
	var used: int = map.sol.filter(func(q): return q.i == s.i).size()
	if map.bag[s.i] == trial_count(s.i) and map.bag[s.i] > used:
		map.bag[s.i] -= 1
	map.trial.erase(s)

# 도미노 칸에서 손을 뗌. dir: null = 그냥 누름, 0~7 = 끈 방향
func drop_domino(c: Vector2i, dir) -> void:
	var k: int = c.y * map.W + c.x
	var own := tab == Tab.MINE
	var had = map.things.get(k)
	var here = trial_at(c) if own else (had if had != null and had.t == "dom" else null)
	if here != null:
		if dir == null:   # 회수
			remember()
			if own:
				drop_trial(here)
			else:
				map.things.erase(k)
			game.sfx.play("recall")
		elif dir != here.dir:
			remember()
			here.dir = dir
			game.set_dir(dir)
			game.sfx.play("turn")
		else:
			return
		if own:
			return touched()
		return changed()
	if own and not can_stand(k):
		game.sfx.play("blocked", -12.0)
		return say("여기엔 도미노 세우기 불가")
	if own and trial_count(mine) >= map.bag[mine] and Code.bag_total(map) >= Code.BAG_MAX:
		game.sfx.play("blocked", -12.0)
		return say(tr("도미노는 %d개까지") % Code.BAG_MAX)
	remember()
	var d: int = facing(c, dir)
	game.set_dir(d)
	game.sfx.play("place", -5.0)
	if own:
		map.trial.append({x = c.x, y = c.y, dir = d, i = mine})
		map.bag[mine] = maxi(map.bag[mine], trial_count(mine))
		return touched()
	if not Code.fits(map.tiles[k], {t = "dom"}):
		map.tiles[k] = 0
	map.things[k] = {t = "dom", k = gear, el = gear_el, dir = d}
	changed()

# 볼 방향: 끈 방향 → 옆 도미노가 이어지는 방향 → 마지막 방향 (게임과 같음)
func facing(c: Vector2i, dir) -> int:
	if dir != null:
		return dir
	var ad = game.auto_dir(c.x, c.y)
	return ad if ad != null else game.last_dir

func domino_tool() -> bool:
	return not erase and ((tab == Tab.MINE and not starting) or (tab == Tab.GEAR and gear in Code.DOMS))

func show_ghost() -> void:
	if hold == null or trial_at(hold.c) != null or map.things.get(hold.c.y * map.W + hold.c.x, {}).get("t") == "dom":
		return game.board.set_ghost(null, 0, null)
	game.board.set_ghost(hold.c, facing(hold.c, hold.dir), Code.kind_of(mine) if tab == Tab.MINE else {k = gear, el = gear_el})

func undo_last() -> void:
	if undo.is_empty():
		return say("되돌릴 것 없음")
	var old: Dictionary = undo.pop_back()
	map.assign(old)
	touched()

func brush() -> Dictionary:
	match tab:
		Tab.PIECE: return {t = "piece", pc = pen.pc, el = pen.el, hp = pen.hp}
		Tab.MINE: return {t = "push"}
		Tab.GEAR: return {t = gear} if gear == "ball" else {tile = gear}
	return {tile = ground}

func paint(c: Vector2i, first: bool) -> void:
	var k: int = c.y * map.W + c.x
	var had = map.things.get(k)
	if tab == Tab.BOARD and not erase:
		return
	var set_down = trial_at(c)
	if erase and set_down != null:
		remember_once()
		drop_trial(set_down)
		game.sfx.play("recall")
		return touched()
	var b := {tile = "f"} if erase else brush()
	if b.has("tile"):
		var id: int = Code.TILES.find(b.tile)
		if map.tiles[k] == id:
			# 같은 지형을 다시 누르면 바닥으로 (끌 때는 그대로 둠)
			if first and not erase and id != 0:
				id = 0
			elif not (erase and had != null):
				return
		remember_once()
		map.tiles[k] = id
		if had != null and (erase or not Code.fits(id, had)):
			map.things.erase(k)
		game.sfx.play("recall" if id == 0 else "place", -10.0)
		return changed()
	if not first:
		return
	if had == b:
		remember_once()
		map.things.erase(k)
		game.sfx.play("recall")
		return changed()
	if b.t == "push" and Code.count_things(map, "push") >= Code.PUSH_MAX:
		game.sfx.play("blocked", -12.0)
		return say(tr("시작 칸은 %d개까지") % Code.PUSH_MAX)
	remember_once()
	if Code.is_boss(b):   # 퀸·킹은 한 맵에 하나: 있던 것을 옮김
		for i in map.things.keys():
			if Code.is_boss(map.things[i]):
				map.things.erase(i)
	if not Code.fits(map.tiles[k], b):
		map.tiles[k] = 0
	map.things[k] = b
	starting = false   # 시작 칸을 놓았으면 이어서 도미노를 놓게 함
	game.sfx.play("place", -5.0)
	changed()

func remember_once() -> void:
	if not stroke:
		stroke = true
		remember()

func resize_map(dw: int, dh: int) -> void:
	var w := clampi(map.W + dw, Code.W_MIN, Code.W_MAX)
	var h := clampi(map.H + dh, Code.H_MIN, Code.H_MAX)
	if w == map.W and h == map.H:
		return say(tr("판 크기는 %d×%d에서 %d×%d까지") % [Code.W_MIN, Code.H_MIN, Code.W_MAX, Code.H_MAX])
	remember()
	var tiles := []
	var things := {}
	for y in h:
		for x in w:
			var inside: bool = x < map.W and y < map.H
			var k: int = y * map.W + x
			tiles.append(map.tiles[k] if inside else 0)
			if inside and map.things.has(k):
				things[y * w + x] = map.things[k]
	map.W = w
	map.H = h
	map.tiles = tiles
	map.things = things
	changed()

func add_bag(i: int, step: int) -> void:
	if step > 0 and Code.bag_total(map) >= Code.BAG_MAX:
		return say(tr("도미노는 %d개까지") % Code.BAG_MAX)
	if step < 0 and map.bag[i] <= trial_count(i):
		if map.bag[i] > 0:
			say("판에 놓은 도미노를 먼저 회수")
		return
	remember()
	map.bag[i] += step
	if not Code.proven(map):   # 검증한 배치에 쓴 도미노를 뺐으면 다시 검증
		map.sol = []
	touched()

# ----- 입력 -----
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			stroke = false
			last_cell = null
			hot = spot_at(ev.position)
			if menu != "" and hot < 0:   # 판을 누르면 닫고, 고른 도미노를 바로 놓음
				menu = ""
				refresh()
			queue_redraw()
			if hot < 0 and board_area().grow(6).has_point(ev.position):
				touch_board(ev.position, true)
		else:
			var hit := hot
			if hold != null:
				var put: Dictionary = hold
				hold = null
				game.board.set_ghost(null, 0, null)
				drop_domino(put.c, put.dir)
			hot = -1
			last_cell = null
			stroke = false
			queue_redraw()
			if hit >= 0 and spot_at(ev.position) == hit:
				game.sfx.play("click", -4.0)
				spots[hit].f.call()
	elif ev is InputEventMouseMotion and hold != null:
		var dv: Vector2 = ev.position - hold.p
		if dv.length() > 10:   # 게임과 같은 거리
			hold.dir = game.screen_dir(hold.c, dv)
		show_ghost()
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and last_cell != null:
		touch_board(ev.position, false)

func touch_board(at: Vector2, first: bool) -> void:
	if bag_open:
		return
	var c = game.board.cell_at(at)
	if c == null or (last_cell != null and c == last_cell):
		return
	if first and domino_tool():
		hold = {c = c, p = at, dir = null}
		return show_ghost()
	last_cell = c
	paint(c, first)

func spot_at(at: Vector2) -> int:
	for i in range(spots.size() - 1, -1, -1):
		if spots[i].r.has_point(at):
			return i
	return -1

# ----- 그리기 -----
func spot(r: Rect2, kind: String, v, on: bool, f: Callable) -> void:
	spots.append({r = r, kind = kind, v = v, on = on, f = f})

# 지금 상태에 맞는 단추 자리를 다시 정함
func refresh() -> void:
	if map.is_empty() or size.x < 1:
		return
	spots.clear()
	var left: float = game.edge_insets.x + 4
	var right: float = size.x - game.edge_insets.y - 4
	spot(Rect2(left, 3, 54, 27), "text", "나가기", false, arena.leave_editor)
	spot(Rect2(left + 57, 3, 66, 27), "text", "되돌리기", false, undo_last)
	spot(Rect2(left + 126, 3, 58, 27), "text", "지우개", erase, func():
		erase = not erase
		menu = ""
		bag_open = false
		refresh())
	spot(Rect2(right - 92, 3, 92, 27), "finish", 0, false, arena.try_map)
	spot(Rect2(left + 187, 3, right - left - 282, 27), "name", 0, false, arena.ask_name)
	for i in TABS.size():
		spot(Rect2(left, TOP + 3 + i * 37, TAB_W, 35), "tab", i, tab == i, func():
			tab = i
			erase = false
			bag_open = false
			starting = i == Tab.MINE and no_start()
			menu = ""
			refresh())
	var y := size.y - BAR + 2
	spot(Rect2(right - 92, y, 92, 45), "try", 0, ready_to_push(), arena.push_now)
	var x := left
	match tab:
		Tab.BOARD:
			for th in Code.THEMES:
				var tw := 49 if th == "elec" else 41   # 영어 Factory 가 길어서 이 칸만 넓게
				spot(Rect2(x, y, tw, 45), "theme", th, map.theme == th, func():
					if map.theme != th:
						remember()
						map.theme = th
						changed())
				x += tw + 2
			x += 2
			for row in [["가로", 1, 0, map.W], ["세로", 0, 1, map.H]]:
				spot(Rect2(x, y, 20, 45), "step", "-", false, resize_map.bind(-row[1], -row[2]))
				spot(Rect2(x + 21, y, 32, 45), "count", [row[0], row[3]], false, func(): pass)
				spot(Rect2(x + 54, y, 20, 45), "step", "+", false, resize_map.bind(row[1], row[2]))
				x += 76
		Tab.PIECE:
			for pc in Code.PIECES:
				shape_spot(x, pc, pen.pc == pc)
				x += 45
			x += 6
			spot(Rect2(x, y, 25, 45), "step", "-", false, change_hp.bind(-1))
			spot(Rect2(x + 26, y, 34, 45), "count", ["체력", pen.hp], false, func(): pass)
			spot(Rect2(x + 61, y, 25, 45), "step", "+", false, change_hp.bind(1))
		Tab.GROUND:
			for t in GROUND:
				spot(Rect2(x, y, 44, 45), "tile", t, ground == t and not erase, func():
					ground = t
					pick())
				x += 46
		Tab.GEAR:
			for t in GEAR:
				if t in Code.DOMS:
					shape_spot(x + 6, t, gear == t)   # 중립 도미노: 조금 띄움
					x += 41
				else:
					var wide := 42 if t == "sw" else 40   # 영어 Button 이 길어서 이 칸만 넓게
					spot(Rect2(x, y, wide, 45), "gear", t, gear == t and not erase, func():
						gear = t
						menu = ""
						pick())
					x += wide + 1
		Tab.MINE:
			x += TAB_W + 4   # 속성 줄이 왼쪽 묶음 단추를 가리지 않게
			spot(Rect2(x, y, 44, 45), "gear", "push", starting and not erase, func():
				starting = true
				menu = ""
				bag_open = false
				pick())
			x += 50
			for t in Code.DOMS:
				shape_spot(x, t, Code.kind_of(mine).k == t and not starting and not bag_open)
				x += 46
			spot(Rect2(x + 4, y, 60, 45), "bag", 0, bag_open, func():
				bag_open = not bag_open
				starting = false
				menu = ""
				pick())
	if bag_open:
		var o := bag_origin()
		for i in Code.DOMS.size() * Code.ELS.size():
			var p := o + Vector2(i % 4 * 86, i / 4 * 44)
			spot(Rect2(p, Vector2(54, 40)), "step", "+", false, add_bag.bind(i, 1))
			spot(Rect2(p + Vector2(54, 0), Vector2(28, 40)), "step", "-", false, add_bag.bind(i, -1))
	if menu != "":
		for i in Code.ELS.size():
			spot(Rect2(menu_x + i * 48, y - 54, 47, 45), "choice", {k = menu, el = Code.ELS[i]}, el_of(menu) == Code.ELS[i], func():
				choose(menu, Code.ELS[i])
				menu = ""
				refresh())
	queue_redraw()

# ----- 도미노와 말 고르기: 아래에는 모양만, 누르면 그 위로 속성 넷 -----
func shape_spot(x: float, k: String, on: bool) -> void:
	spot(Rect2(x, size.y - BAR + 2, 40 if tab == Tab.GEAR else 44, 45), "shape", k, on and not erase, func():
		var opened := menu == k
		starting = false
		bag_open = false
		choose(k, el_of(k))
		menu = "" if opened else k
		menu_x = minf(x, size.x - game.edge_insets.y - 199)
		pick())

func el_of(k: String) -> String:
	return els.get(str(tab) + k, "")

func choose(k: String, el: String) -> void:
	els[str(tab) + k] = el
	if tab == Tab.MINE:
		mine = Code.kind_index(k, el)
	elif tab == Tab.PIECE:
		pen.pc = k
		pen.el = el
	else:
		gear = k
		gear_el = el

func change_hp(step: int) -> void:
	pen.hp = clampi(pen.hp + step, 1, Code.HP_MAX)
	pick()

# 게임 화면과 같은 방향 화살표: 놓은 도미노는 옅게, 끌고 있는 도미노는 또렷하게
func draw_aims() -> void:
	if map.is_empty() or bag_open:
		return
	var rows := []
	for d in game.map.doms:
		if hold == null or hold.dir == null or hold.c != Vector2i(d.x, d.y):
			rows.append([d, 0.55, 1.0])
	if hold != null:
		var there = game.dom_at(hold.c.x, hold.c.y)
		if there == null or hold.dir != null:
			var p: Dictionary = there.p if there != null else (Code.kind_of(mine) if tab == Tab.MINE else {k = gear, el = gear_el})
			rows.append([{x = hold.c.x, y = hold.c.y, dir = facing(hold.c, hold.dir), p = p}, 0.95, 2.0])
	for r in rows:
		var d: Dictionary = r[0]
		for t in game.targets_of(d):
			game.arrow(game.cpos(d.x, d.y), game.cpos(lerpf(d.x, t.x, 0.8), lerpf(d.y, t.y, 0.8)), Color(1, 1, 1, r[1]), r[2], false, aims)

func no_start() -> bool:
	return Code.count_things(map, "push") == 0

# 시작 칸이 하나도 없으면 바로 놓을 수 있게 도구를 쥐여 주고 true
func need_start() -> bool:
	if not no_start():
		return false
	tab = Tab.MINE
	starting = true
	bag_open = false
	menu = ""
	pick()
	game.sfx.play("blocked", -12.0)
	say("금색 시작 칸이 필요함")
	return true

func pick_domino() -> void:
	tab = Tab.MINE
	starting = false
	bag_open = false
	menu = ""
	pick()

func ready_to_push() -> bool:
	return map.trial.any(func(s): return map.things.get(s.y * map.W + s.x, {}).get("t") == "push")

func pick() -> void:
	erase = false
	refresh()

func bag_origin() -> Vector2:
	var a := board_area()
	return (a.position + (a.size - Vector2(340, 112)) / 2).floor()

# 지금 고른 도구를 말로 (판 위 가운데에 작게)
func hint() -> String:
	if note != "":
		return tr(note)
	if erase:
		return tr("지우개: 칸을 누르거나 끌어서 비우기")
	if bag_open:
		return tr("도미노를 눌러 추가 · %d / %d") % [Code.bag_total(map), Code.BAG_MAX]
	match tab:
		Tab.BOARD: return tr("테마와 판 크기")
		Tab.PIECE:
			var el := tr(EL_NAMES[pen.el])
			if pen.pc in ["queen", "king"]:
				return tr("%s · 한 맵에 하나 · 약점 %s") % [tr(PIECE_NAMES[pen.pc]), el if pen.el != "" else tr("없음")]
			if pen.el == "":
				return "%s · %s" % [tr(PIECE_NAMES[pen.pc]), el]
			return tr("%s · %s 속성 · 약점 %s") % [tr(PIECE_NAMES[pen.pc]), el, tr(EL_NAMES[Code.COUNTER[pen.el]])]
		Tab.GROUND: return tr(TILE_NAMES[ground])
		Tab.GEAR:
			if gear in Code.DOMS:
				return tr("중립 %s · 끌면 방향") % Rules.pname({k = gear, el = gear_el})
			return tr({mir0 = "반사벽 · 구슬을 튕겨 방향을 바꿈", mir1 = "반사벽 · 구슬을 튕겨 방향을 바꿈", wire = "전선 · 전기가 이어져 흐름", ball = "구슬 · 맞은 방향으로 굴러감",
				sw = "버튼 · 눌리면 모든 문이 열림", door = "문 · 버튼이 눌리면 열림"}[gear])
		Tab.MINE:
			if starting:
				return tr("판을 눌러 금색 시작 칸 놓기")
			if no_start():
				return tr("시작 칸 없음 · 아래 '시작'으로 놓기")
			return tr("%s 놓아 보기 · 끌면 방향") % Rules.pname(Code.kind_of(mine))
	return ""

func plate(r: Rect2, on: bool, down: bool) -> void:
	bevel(r.position.x, r.position.y, r.size.x, r.size.y, INK)
	bevel(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, "ffca45" if on else "87523d")
	bevel(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 4, "4a2c33" if on or down else "2a1c28")

func label(x: float, y: float, t: String, on: bool) -> void:
	txt(x, y, t, "ffe9a8" if on else "f0dcc0", 12)

func _draw() -> void:
	if map.is_empty() or font == null:
		return
	var w := size.x
	box(0, 0, w, TOP + 1, INK)
	box(0, 1, w, TOP - 2, "472635")
	box(0, TOP - 1, w, 1, "9e5b38")
	var y := size.y - BAR
	box(0, y - 2, w, BAR + 2, INK)
	box(0, y - 1, w, 1, "bc7950")
	box(0, y, w, BAR, "472635")
	var area := board_area()
	if bag_open:
		var o := bag_origin()
		bevel(o.x - 10, o.y - 22, 360, 158, INK)
		bevel(o.x - 9, o.y - 21, 358, 156, "478b80")
		bevel(o.x - 8, o.y - 20, 356, 154, "19282d")
		var total := Code.bag_total(map)
		for slot in Code.BAG_MAX:
			box(o.x+3+slot*21,o.y-13,19,6,"0e151f")
			if slot < total:
				box(o.x+3+slot*21,o.y-13,19,5,"ffca45" if total == Code.BAG_MAX else "58d8b6")

	var info := hint()
	var iw := font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16
	var ix := roundf(area.get_center().x - iw / 2)
	bevel(ix, TOP + 2, iw, 17, "160f1cd8")
	draw_string(font, Vector2(ix + 8, TOP + 15), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ffe9a8"))
	if menu != "":
		var my := size.y - BAR - 56
		bevel(menu_x - 4, my, 199, 53, INK)
		bevel(menu_x - 3, my + 1, 197, 51, "bc7950")
		bevel(menu_x - 2, my + 2, 195, 49, "472635")
	for i in spots.size():
		draw_spot(spots[i], i == hot)

static func icon_size(face: Font, text: String, room: float) -> int:
	for px in [11, 10]:
		if face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
			return px
	return 9

func icon_caption(mid: float, y: float, text: String, on: bool, width: float) -> void:
	txt(mid, y, text, "ffe9a8" if on else "f0dcc0", icon_size(font, tr(text), width - 2))

func draw_spot(s: Dictionary, down: bool) -> void:
	var r := Rect2(s.r.position.floor(), s.r.size)
	var x := r.position.x
	var y := r.position.y + (1 if down else 0)
	var mid := x + floorf(r.size.x / 2)
	if s.kind == "try":
		bevel(x, r.position.y, r.size.x, 45, INK, 3)
		bevel(x + 1, r.position.y + 2, r.size.x - 2, 41, "9a441d" if s.on else "381c26", 2)
		bevel(x + 1, y + 1, r.size.x - 2, 38, "ffe495" if s.on else "bb7947", 2)
		bevel(x + 2, y + 3, r.size.x - 4, 35, "ffca45" if s.on else "633638", 2)
		txt(mid, y + 26, "밀어 보기", "451d21" if s.on else "ffcc83", 13)
		return
	if s.kind == "finish":   # 만들기를 끝내는 단추: 다른 도구와 헷갈리지 않게 초록색과 깃발
		bevel(x, r.position.y, r.size.x, 27, INK)
		bevel(x + 1, r.position.y + 2, r.size.x - 2, 24, "153637")
		bevel(x + 1, y + 1, r.size.x - 2, 22, "95edc6")
		bevel(x + 2, y + 2, r.size.x - 4, 21, "2f7f6f")
		draw_texture(game.icon_tex("check"), Vector2(x + 8, y + 7))
		txt(mid + 7, y + 17, "완성 시험", "f2fff4", 12)
		return
	if s.kind == "name":
		bevel(x, y + 1, r.size.x, 25, "1c121d")
		var title: String = map.name if map.name != "" else tr("이름 없는 맵")
		var ok: bool = not map.sol.is_empty()
		var room := r.size.x - 38
		if font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x > room:
			while title.length() and font.get_string_size(title+"...",HORIZONTAL_ALIGNMENT_LEFT,-1,12).x > room:
				title = title.left(-1)
			title += "..."
		draw_string(font,Vector2(x+19,y+18), title,HORIZONTAL_ALIGNMENT_CENTER, room,12,Color("fff0cd"))
		var tip := x + r.size.x - 16
		for i in 9:
			box(tip+i,y+15-i,3,3,"ffa66c" if i>6 else "ffdb81")
		box(tip-1,y+17,2,2,"fff1cc")
		if ok: draw_texture(game.icon_tex("check"),Vector2(x+5,y+9))
		return
	if s.kind == "count":
		txt(mid, y + 17, s.v[0], "c9a78c", 11)
		txt(mid, y + 34, str(s.v[1]), "ffe9a8", 12)
		return
	if bag_open and s.kind == "step":
		var o := bag_origin()
		var i := int((r.position.y-o.y)/44)*4 + int((x-o.x)/86)
		var n: int = map.bag[i]
		if s.v == "+":
			bevel(x,y,54,40,"3c635d" if down else ("29443f" if n else "211e2a"))
			draw_piece(Code.kind_of(i), x+16,y+33)
			if not n: box(x,y,54,40,"18172288")
			txt(x+41,y+25,str(n),"ffe7aa" if n else "a09ca7",12)
		else:
			bevel(x,y,28,40,"815044" if down else ("53353b" if n else "252430"))
			box(x+9,y+19,10,2,"ffdeb2" if n else "5d5662")
		return
	plate(Rect2(x, y, r.size.x, r.size.y - (1 if down else 0)), s.on, down)
	match s.kind:
		"text":
			if s.v == "지우개":
				for j in 6: box(x+4+j,y+15-j,5,4,"ff9276" if j>2 else "f7dcac")
			elif s.v == "되돌리기":
				for j in 4: box(x+4+j,y+12-j,1,1+j*2,"ffcf81")
				box(x+8,y+11,5,2,"ffcf81")
				box(x+12,y+12,2,5,"ffcf81")
				box(x+9,y+16,4,2,"ffcf81")
			else:
				draw_texture(game.icon_tex("arrow_l"),Vector2(x+4,y+9))
			txt(mid+7,y+18,s.v,"ffe9a8" if s.on else "fff1db",11)
		"step":
			label(mid, y + floorf(r.size.y / 2) + 5, s.v, false)
		"tab":
			if s.on:
				box(x+2,y+2,r.size.x-4,31,"20564f")
				box(x+2,y+4,3,27,"80efd0")
			if s.v == Tab.MINE:
				bevel(mid-4,y+3,8,13,"ffe9b2",1)
				box(mid-1,y+6,2,2,INK)
				box(mid-3,y+9,6,1,INK)
			elif s.v == Tab.PIECE:
				draw_texture_rect_region(SHEET,Rect2(mid-10,y+2,20,14),Art.icon_rect(keys.find("piece_king_")))
			else:
				var tex: Texture2D = game.icon_tex(["v_top","drop","gear"][s.v])
				draw_texture(tex,Vector2(mid-floorf(tex.get_width()/2.0),y+4))
			txt(mid,y+29,TABS[s.v],"fff2bc" if s.on else "ecd7bc",11)
		"theme":
			var names := {normal = "노말", pond = "연못", elec = "공장", lava = "용암", boss = "왕궁"}
			box(x + 5, y + 5, r.size.x - 10, 14, Art.FLOOR[s.v][0])
			box(x + 5, y + 5, floorf(r.size.x / 2) - 5, 14, Art.FLOOR[s.v][1])
			icon_caption(mid, y + 36, names[s.v], s.on, r.size.x)
		"tile", "gear":
			icon(s.v, mid, y, r.size.x)
			icon_caption(mid, y + 41, tr(SHORT[s.v], "icon") if s.v == "ball" else SHORT[s.v],   # 영어 "구슬"은 판 이름으로도 쓰여 따로 옮김
					s.on, r.size.x)
		"bag":
			txt(mid, y + 17, "가방", "ffe9a8" if s.on else "f0dcc0", 11)
			txt(mid, y + 34, "%d / %d" % [Code.bag_total(map), Code.BAG_MAX], "ffe9a8", 12)
		"shape":
			if tab == Tab.MINE:   # 푸는 사람의 도미노는 게임 가방 그림 그대로
				draw_piece({k = s.v, el = el_of(s.v)}, mid - 4, y + 38)
			else:
				icon(icon_key(s.v, el_of(s.v)), mid, y, r.size.x)
				icon_caption(mid, y + 41, PIECE_NAMES[s.v] if tab == Tab.PIECE else "중립", s.on, r.size.x)
			for i in 4:   # 위로 열린다는 표시
				box(x + r.size.x - 8 - i, y + 5 + i, 1 + i * 2, 1, "ffe9a8")
		"choice":
			if tab == Tab.MINE:
				draw_piece(s.v, mid - 1, y + 38)
			else:
				icon(icon_key(s.v.k, s.v.el), mid, y, r.size.x)
				icon_caption(mid, y + 41, EL_NAMES[s.v.el], s.on, r.size.x)

func icon_key(k: String, el: String) -> String:
	return "%s_%s_%s" % ["piece" if tab == Tab.PIECE else "dom", k, el]

# 게임 판을 찍은 그림을 단추 위쪽에 그림. 단추가 좁으면 양옆을 잘라 냄
func icon(key: String, mid: float, y: float, room: float) -> void:
	var n := keys.find(key)
	var w := mini(ICON.x, int(room) - 4)
	draw_texture_rect_region(SHEET, Rect2(mid - w / 2, y + 2, w, ICON.y),
			Art.icon_rect(n,w))
