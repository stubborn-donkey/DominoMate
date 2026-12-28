# ===== 맵 만들기 화면 =====
# 실제 3D 판을 뒤에 그대로 보여 주고, 그 위에 이 화면이 도구 줄을 얹어요.
#  왼쪽: 도구 묶음(판·말·지형·장치·가방)  아래: 고른 묶음의 도구  오른쪽 아래: 시험
#  칸을 누르면 고른 도구를 놓고, 같은 것을 다시 누르면 치워요. 지형은 끌어서 이어 칠할 수 있어요.
extends "res://domino_icon.gd"

const Code = preload("res://arena_code.gd")
const Art = preload("res://arena_art.gd")
const TABS := ["판", "말", "지형", "장치", "가방"]
const TAB_W := 60
const TOP := 32          # 위 줄 높이
const BAR := 42          # 아래 도구 줄 높이
const TILE_NAMES := {f = "바닥", rock = "바위", hole = "구멍", water = "물", lily = "연잎", lava = "용암", wood = "나무더미",
	wire = "전선", puddle = "물웅덩이", mir0 = "반사벽 /", mir1 = "반사벽 \\", sw = "버튼", door = "문"}
const PIECE_NAMES := {pawn = "폰", bishop = "비숍", knight = "나이트", rook = "룩", queen = "퀸", king = "킹"}
const EL_NAMES := {"": "무속성", "fire": "불", "water": "물", "elec": "전기"}
const GROUND := ["f", "rock", "hole", "water", "lily", "lava", "wood", "wire", "puddle", "mir0", "mir1"]
const GEAR := ["push", "ball", "sw", "door", "n", "big", "split"]
const UNDO_MAX := 40

var game
var arena
var map := {}
var tab := 1
var undo := []
var ground := "rock"
var gear := "push"
var pen := {pc = "pawn", el = "", hp = 1}
var face := 0            # 회색 도미노가 볼 방향
var erase := false
var note := ""
var note_until := 0.0
var last_cell = null     # 끌어서 칠할 때 바로 앞 칸
var stroke := false
var stale := false       # 판을 다시 그려야 함
var spots := []          # 누를 수 있는 자리 [{r = 사각형, f = 할 일, on, kind, v}]
var hot := -1
var pics := {}           # 말 그림. 여기 담아 두지 않으면 그린 뒤 바로 지워져 하얗게 나옴

func setup(g, a) -> void:
	game = g
	arena = a
	font = g.font_bold
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(refresh)

func open(d: Dictionary) -> void:
	map = d
	undo.clear()
	tab = 1
	erase = false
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
	stale = true
	arena.save_soon()
	refresh()

func undo_last() -> void:
	if undo.is_empty():
		return say("되돌릴 것 없음")
	var old: Dictionary = undo.pop_back()
	map.assign(old)
	stale = true
	arena.save_soon()
	refresh()

func brush() -> Dictionary:
	match tab:
		1: return {t = "piece", pc = pen.pc, el = pen.el, hp = pen.hp}
		3:
			if gear in ["push", "ball"]:
				return {t = gear}
			if gear in ["sw", "door"]:
				return {tile = gear}
			return {t = "dom", k = gear, dir = face}
	return {tile = ground}

func paint(c: Vector2i, first: bool) -> void:
	var k: int = c.y * map.W + c.x
	var had = map.things.get(k)
	if tab in [0, 4] and not erase:
		return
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
	if had != null and had.t == b.t:
		if b.t == "dom" and had.k == b.k:   # 회색 도미노를 다시 누르면 45도씩 돌아감
			remember_once()
			had = had.duplicate()
			had.dir = (had.dir + 1) % 8
			face = had.dir
			map.things[k] = had
			game.sfx.play("turn")
			return changed()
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
	if map.bag[i] + step < 0:
		return
	remember()
	map.bag[i] += step
	changed()

# ----- 입력 -----
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			stroke = false
			last_cell = null
			hot = spot_at(ev.position)
			queue_redraw()
			if hot < 0 and board_area().grow(6).has_point(ev.position):
				touch_board(ev.position, true)
		else:
			var hit := hot
			hot = -1
			last_cell = null
			stroke = false
			queue_redraw()
			if hit >= 0 and spot_at(ev.position) == hit:
				game.sfx.play("click", -4.0)
				spots[hit].f.call()
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and last_cell != null:
		touch_board(ev.position, false)

func touch_board(at: Vector2, first: bool) -> void:
	if tab == 4:
		return
	var c = game.board.cell_at(at)
	if c == null or (last_cell != null and c == last_cell):
		return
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
	spot(Rect2(left, 3, 76, 27), "text", "나가기", false, arena.leave_editor)
	spot(Rect2(left + 80, 3, 70, 27), "text", "되돌리기", false, undo_last)
	spot(Rect2(right - 74, 3, 74, 27), "text", "지우개", erase, func():
		erase = not erase
		refresh())
	spot(Rect2(left + 156, 3, right - left - 236, 27), "name", 0, false, arena.ask_name)
	for i in TABS.size():
		spot(Rect2(left, TOP + 4 + i * 37, TAB_W, 35), "tab", i, tab == i, func():
			tab = i
			erase = false
			refresh())
	var y := size.y - BAR + 2
	spot(Rect2(right - 92, y, 92, 37), "try", 0, true, arena.try_map)
	var x := left
	match tab:
		0:
			for th in Code.THEMES:
				var tw := 49 if th == "elec" else 41   # 영어 Factory 가 길어서 이 칸만 넓게
				spot(Rect2(x, y, tw, 37), "theme", th, map.theme == th, func():
					if map.theme != th:
						remember()
						map.theme = th
						changed())
				x += tw + 2
			x += 2
			for row in [["가로", 1, 0, map.W], ["세로", 0, 1, map.H]]:
				spot(Rect2(x, y, 20, 37), "step", "-", false, resize_map.bind(-row[1], -row[2]))
				spot(Rect2(x + 21, y, 32, 37), "count", [row[0], row[3]], false, func(): pass)
				spot(Rect2(x + 54, y, 20, 37), "step", "+", false, resize_map.bind(row[1], row[2]))
				x += 76
		1:
			for pc in Code.PIECES:
				spot(Rect2(x, y, 33, 37), "piece", pc, pen.pc == pc and not erase, func():
					pen.pc = pc
					pick())
				x += 34
			x += 4
			for el in Code.ELS:
				spot(Rect2(x, y, 26, 37), "el", el, pen.el == el, func():
					pen.el = el
					pick())
				x += 27
			x += 4
			spot(Rect2(x, y, 38, 37), "hp", ["체력", pen.hp], false, func():
				pen.hp = pen.hp % Code.HP_MAX + 1
				pick())
		2:
			for t in GROUND:
				spot(Rect2(x, y, 32, 37), "tile", t, ground == t and not erase, func():
					ground = t
					pick())
				x += 33.5
		3:
			for t in GEAR:
				spot(Rect2(x, y, 38, 37), "gear", t, gear == t and not erase, func():
					gear = t
					pick())
				x += 40
			spot(Rect2(x + 4, y, 62, 37), "face", 0, false, func():
				face = (face + 1) % 8
				pick())
		4:
			var o := bag_origin()
			for i in Code.DOMS.size() * Code.ELS.size():
				var p := o + Vector2(i % 4 * 86, i / 4 * 44)
				spot(Rect2(p, Vector2(28, 40)), "step", "-", false, add_bag.bind(i, -1))
				spot(Rect2(p + Vector2(54, 0), Vector2(28, 40)), "step", "+", false, add_bag.bind(i, 1))
	queue_redraw()

func pick() -> void:
	erase = false
	refresh()

func bag_origin() -> Vector2:
	var a := board_area()
	return (a.position + (a.size - Vector2(340, 128)) / 2).floor()

# 지금 고른 도구를 말로 (판 위 가운데에 작게)
func hint() -> String:
	if note != "":
		return tr(note)
	if erase:
		return tr("지우개: 칸을 누르거나 끌어서 비우기")
	match tab:
		0: return tr("테마와 판 크기")
		1:
			var el := tr(EL_NAMES[pen.el])
			if pen.pc in ["queen", "king"]:
				return tr("%s · 한 맵에 하나 · 약점 %s") % [tr(PIECE_NAMES[pen.pc]), el if pen.el != "" else tr("없음")]
			if pen.el == "":
				return "%s · %s" % [tr(PIECE_NAMES[pen.pc]), el]
			return tr("%s · %s 속성 · 약점 %s") % [tr(PIECE_NAMES[pen.pc]), el, tr(EL_NAMES[Code.COUNTER[pen.el]])]
		2: return tr(TILE_NAMES[ground])
		3: return tr({push = "금색 시작 칸 · 여기 놓인 도미노를 밀기", ball = "구슬 · 맞은 방향으로 굴러감",
			sw = "버튼 · 눌리면 모든 문이 열림", door = "문 · 버튼이 눌리면 열림",
			n = "고정된 1칸 도미노 · 다시 누르면 회전", big = "고정된 2칸 도미노 · 다시 누르면 회전",
			split = "고정된 갈래 도미노 · 다시 누르면 회전"}[gear])
	return tr("푸는 사람이 쓸 도미노 %d / %d") % [Code.bag_total(map), Code.BAG_MAX]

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
	if tab == 4:
		var o := bag_origin()
		bevel(o.x - 12, o.y - 10, 364, 148, INK)
		bevel(o.x - 11, o.y - 9, 362, 146, "87523d")
		bevel(o.x - 10, o.y - 8, 360, 144, "2a1c28")
		for i in map.bag.size():
			var p := o + Vector2(i % 4 * 86, i / 4 * 44)
			var n: int = map.bag[i]
			bevel(p.x + 28, p.y, 26, 40, "4a2c33" if n else "1c121d")
			draw_piece(Code.kind_of(i), p.x + 40, p.y + 34)
			bevel(p.x + 42, p.y + 25, 14, 15, INK)
			txt(p.x + 49, p.y + 37, str(n), "ffe9a8" if n else "8d7a80", 11)
	var info := hint()
	var iw := font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16
	var ix := roundf(area.get_center().x - iw / 2)
	bevel(ix, TOP + 2, iw, 17, "160f1cd8")
	draw_string(font, Vector2(ix + 8, TOP + 15), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ffe9a8"))
	for i in spots.size():
		draw_spot(spots[i], i == hot)

func draw_spot(s: Dictionary, down: bool) -> void:
	var r := Rect2(s.r.position.floor(), s.r.size)
	var x := r.position.x
	var y := r.position.y + (1 if down else 0)
	var mid := x + floorf(r.size.x / 2)
	if s.kind == "try":
		bevel(x, r.position.y, r.size.x, 37, INK, 3)
		bevel(x + 1, r.position.y + 2, r.size.x - 2, 33, "9a441d", 2)
		bevel(x + 1, y + 1, r.size.x - 2, 30, "ffe495", 2)
		bevel(x + 2, y + 3, r.size.x - 4, 27, "ffca45", 2)
		txt(mid, y + 23, "시험", "451d21", 17)
		return
	if s.kind == "name":
		bevel(x, y + 1, r.size.x, 25, "1c121d")
		var title: String = map.name if map.name != "" else tr("이름 없는 맵")
		var ok: bool = not map.sol.is_empty()
		draw_string(font, Vector2(x + 6, y + 18), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12 - (18 if ok else 0), 12, Color("fff0cd"))
		if ok:
			draw_texture(game.icon_tex("check"), Vector2(x + r.size.x - 18, y + 9))
		return
	if s.kind in ["count", "hp"]:
		if s.kind == "hp":   # 누르면 1~4로 바뀌는 단추
			plate(Rect2(x, y, r.size.x, r.size.y - (1 if down else 0)), false, down)
		txt(mid, y + 14, s.v[0], "c9a78c", 11)
		txt(mid, y + 31, str(s.v[1]), "ffe9a8", 12)
		return
	plate(Rect2(x, y, r.size.x, r.size.y - (1 if down else 0)), s.on, down)
	match s.kind:
		"text":
			label(mid, y + 18, s.v, s.on)
		"step":
			label(mid, y + floorf(r.size.y / 2) + 5, s.v, false)
		"tab":
			label(mid, y + 22, TABS[s.v], s.on)
		"theme":
			var names := {normal = "노말", pond = "연못", elec = "공장", lava = "용암", boss = "왕궁"}
			box(x + 5, y + 5, r.size.x - 10, 8, Art.FLOOR[s.v][0])
			box(x + 5, y + 5, floorf(r.size.x / 2) - 5, 8, Art.FLOOR[s.v][1])
			txt(mid, y + 29, names[s.v], "ffe9a8" if s.on else "f0dcc0", 11)
		"piece":
			var el: String = pen.el if pen.el != "" else "none"
			var path := "res://art/pieces/%s_%s.png" % [s.v, el]
			if not pics.has(path):
				pics[path] = load(path)
			draw_texture_rect_region(pics[path], Rect2(mid - 12, y - 1, 24, 36), Rect2(0, 12, 24, 36))
		"el":
			bevel(x + 6, y + 11, r.size.x - 12, 14, INK)
			bevel(x + 7, y + 12, r.size.x - 14, 12, Art.EL[s.v])
		"tile":
			Art.tile(self, x + 5, y + 8, 22, Code.TILES.find(s.v), map.theme)
		"gear":
			if s.v in ["sw", "door"]:
				Art.tile(self, x + 8, y + 8, 22, Code.TILES.find(s.v), map.theme)
			elif s.v in ["push", "ball"]:
				Art.tile(self, x + 8, y + 8, 22, 0, map.theme)
				Art.thing(self, x + 8, y + 8, 22, {t = s.v})
			else:
				draw_piece({k = s.v, el = ""}, mid - 1, y + 33)
		"face":
			var f: Vector2i = Rules.D8[face]
			var c := Vector2(x + 14, y + 18)
			for i in 5:   # 볼 방향 화살표
				box(c.x + f.x * (i * 2 - 4) - 1, c.y + f.y * (i * 2 - 4) - 1, 3, 3, "fff0cd" if i == 4 else "c9a78c")
			label(x + 42, y + 23, "방향", false)
