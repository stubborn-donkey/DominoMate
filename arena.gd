# ===== 메이트 아레나: 맵 만들기와 코드로 주고받기 =====
# 이 파일은 내 맵 목록, 코드 넣기, 시험과 플레이의 시작과 끝을 맡아요.
#  맵 자료와 공유 코드 = arena_code.gd, 만들기 화면 = arena_editor.gd, 칸 그림 = arena_art.gd
extends Control

const Code = preload("res://arena_code.gd")
const Art = preload("res://arena_art.gd")
const Editor = preload("res://arena_editor.gd")
const MenuArt = preload("res://menu_art.gd")
const PATH := "user://arena.bin"
const SLOTS := 20        # 내 맵 + 받은 맵

var game
var maps := []           # [{map, got 받은 맵인지, best 내 가장 적은 도미노 수(0 = 아직)}]
var sel := -1            # 목록에서 고른 맵
var editor: Editor
var home: Control
var list: VBoxContainer
var side: Control        # 오른쪽: 고른 맵의 그림과 할 일
var library: HBoxContainer
var welcome: HBoxContainer
var shelves: HBoxContainer
var scroll: ScrollContainer
var received := false
const Court = preload("res://court_art.gd")
var sandbox := false     # 놓아 둔 도미노를 바로 밀어 보는 중
var save_at := -1.0
var asking: Control      # 글 넣는 창

func setup(g) -> void:
	game = g
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	load_maps()
	home = Control.new()
	home.set_anchors_preset(PRESET_FULL_RECT)
	home.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(home)
	game.selection_backdrop(home)
	game.selection_header(home, "메이트 아레나", "모드 선택", "modes")
	build_home()
	editor = Editor.new()
	add_child(editor)
	editor.setup(game, self)
	show_page("")

# main.gd 의 show_screen 이 부름
func show_page(n: String) -> void:
	home.visible = n == "arena"
	editor.visible = n == "arena_edit"
	close_ask()
	if n == "arena":
		refresh()
	elif n == "arena_edit":
		if sel < 0 or sel >= maps.size() or maps[sel].got:
			new_map()
		editor.open(maps[sel].map)
	elif n != "":
		flush()

func _process(_d: float) -> void:
	if save_at >= 0.0 and game.clock > save_at:
		flush()

# ----- 저장 -----
func load_maps() -> void:
	maps = []
	if game.test_session:
		return
	var r: Dictionary = game.SafeFile.read(PATH)
	var saved = bytes_to_var(r.body) if r.ok and not r.old else null
	if saved is Dictionary and saved.get("maps") is Array:
		maps = saved.maps

func save_soon() -> void:
	save_at = game.clock + 500.0

func flush() -> void:
	if save_at < 0.0:
		return
	save_at = -1.0
	if not game.test_session:
		game.SafeFile.write(PATH, var_to_bytes({v = 1, maps = maps}), true)
		game.account.save_soon()

# ----- 목록 화면 -----
func add_intro(parent: Control, build: bool) -> void:
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(170,84)
	frame.clip_contents = true
	parent.add_child(frame)
	var art := Court.new(Court.Scene.WORKSHOP if build else Court.Scene.THRONE, game.icon_tex("star"))
	frame.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if build:
		art.set_anchors_and_offsets_preset(PRESET_CENTER)
		art.offset_left = -47
		art.offset_right = 47
		art.offset_top = -42
		art.offset_bottom = 42
		frame.draw.connect(func():
			var w := int(frame.size.x)
			Art.box(frame,0,0,w,84,"102833")
			for x in range(0,w,12): Art.box(frame,x,0,1,84,"1d4148")
			for y in range(6,84,12): Art.box(frame,0,y,w,1,"1d4148")
			for side_x in [19,w-19]:
				for i in 3:
					var y := 16+i*24
					Art.box(frame,side_x-10,y+8,21,3,"764938")
					Art.box(frame,side_x-10,y+8,21,1,"cd9860")
					var index: int = editor.keys.find("dom_n_" + ["water","fire","elec"][i] if side_x==19 else "piece_%s_" % ["pawn","rook","knight"][i])
					Art.stamp(frame, Vector2(side_x-10,y-12),20,index))
	var line := plain_label(tr("직접 만든 맵을 코드로 공유") if build else tr("친구가 만든 맵에 도전"), "fff1cc")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size", 11)
	parent.add_child(line)

func build_home() -> void:
	welcome = HBoxContainer.new()
	welcome.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	welcome.offset_top = 36
	welcome.alignment = BoxContainer.ALIGNMENT_CENTER
	welcome.add_theme_constant_override("separation", 12)
	home.add_child(welcome)
	for build in [true, false]:
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 9)
		var panel: Control = game.slab(stack, Vector2(9, 7))
		panel.size_flags_vertical = SIZE_SHRINK_CENTER
		panel.custom_minimum_size = Vector2(204, 196)
		welcome.add_child(panel)
		add_intro(stack,build)
		var button: Button = game.menu_btn("새 맵 만들기" if build else "코드 입력", not build, make_new if build else ask_code, stack)
		button.custom_minimum_size.y = 42
	var row := HBoxContainer.new()
	library = row
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_top = 48
	row.offset_bottom = -8
	row.offset_left = 10
	row.offset_right = -10
	row.add_theme_constant_override("separation", 8)
	home.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	left.add_child(tools)
	game.menu_btn("새 맵 만들기", false, make_new, tools).size_flags_horizontal = SIZE_EXPAND_FILL
	game.menu_btn("코드 입력", true, ask_code, tools).size_flags_horizontal = SIZE_EXPAND_FILL
	shelves = HBoxContainer.new()
	shelves.add_theme_constant_override("separation", 3)
	left.add_child(shelves)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	var frame: Control = game.slab(scroll, Vector2(4, 4))
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(frame)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	var card: Control = game.slab(side, Vector2(8, 6))
	card.custom_minimum_size = Vector2(200, 0)
	row.add_child(card)

func title_of(d: Dictionary) -> String:
	return d.name if d.name != "" else tr("이름 없는 맵")

# 맵 상태 한 줄: [글, 색]
func state_of(e: Dictionary) -> Array:
	if e.got:
		return [tr("%d개로 성공") % e.best, "8ffadc"] if e.best else [tr("도전 중"), "ffe293"]
	return [tr("공유 가능"), "8ffadc"] if not e.map.sol.is_empty() else [tr("제작 중"), "c9a78c"]

func plain_label(t: String, col: String) -> Label:
	var l: Label = game.shadow_label(t, Color(col))
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # 사용자가 지은 이름은 번역하지 않음
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

func switch_shelf(got: bool) -> void:
	received = got
	sel = maps.find_custom(func(e): return e.got == got)
	scroll.scroll_vertical = 0
	refresh()

func manage_map() -> void:
	game.show_modal("맵 관리", title_of(maps[sel].map), [["취소",game.close_modal], ["삭제",ask_delete]])

func refresh() -> void:
	for box in [list, side, shelves]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	welcome.visible = maps.is_empty()
	library.visible = not maps.is_empty()
	if maps.is_empty():
		sel = -1
		received = false
		return
	if sel >= maps.size(): sel = -1
	if sel < 0: sel = maps.find_custom(func(e): return e.got == received)
	if sel >= 0: received = maps[sel].got
	for got in [false,true]:
		var count := maps.filter(func(e): return e.got == got).size()
		var tab: Button = game.mk_btn((tr("받은 맵") if got else tr("내 맵")) + "  " + str(count), switch_shelf.bind(got), shelves)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 29
		for st in ["normal","hover","pressed"]:
			tab.add_theme_stylebox_override(st, game.pix_box(game.JADE if received == got else game.WSLAB))
	for i in maps.size():
		var e: Dictionary = maps[i]
		if e.got != received: continue
		var b: Button = game.mk_btn("", func():
			sel = i
			refresh(), list)
		b.custom_minimum_size.y = 40
		b.mouse_filter = MOUSE_FILTER_PASS
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, game.pix_box(game.JADE if i == sel else game.WSLAB))
		b.draw.connect(func(): Art.map(b, Rect2(7,5,56,28),e.map))
		var name_l := plain_label(title_of(e.map), "fff1cc")
		name_l.position = Vector2(69, 4)
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.anchor_right = 1.0
		name_l.offset_right = -5
		name_l.add_theme_font_size_override("font_size", 11)
		b.add_child(name_l)
		var state := state_of(e)
		var badge := PanelContainer.new()
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.position = Vector2(69,19)
		badge.add_theme_stylebox_override("panel", game.pix_box(game.WSLAB_D,Vector2(5,1)))
		var status := plain_label(state[0], state[1])
		status.add_theme_font_size_override("font_size", 11)
		badge.add_child(status)
		b.add_child(badge)
	if sel < 0:
		var empty := plain_label(tr("받은 맵 없음") if received else tr("내 맵 없음"), "e5cfa1")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 92
		list.add_child(empty)
		add_intro(side,not received)
		return
	var cur: Dictionary = maps[sel]
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(170, 92)
	pic.draw.connect(func(): Art.map(pic, Rect2(Vector2.ZERO, pic.size).grow(-5), cur.map, editor.keys))
	side.add_child(pic)
	var info := plain_label(tr("도미노 %d개") % Code.bag_total(cur.map) if cur.map.sol.is_empty()
			else tr("도미노 %d개 · 제작자 %d개로 성공") % [Code.bag_total(cur.map), cur.map.sol.size()], "e5cfa1")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11)
	side.add_child(info)
	var r1 := HBoxContainer.new()
	var r2 := HBoxContainer.new()
	side.add_child(r1)
	side.add_child(r2)
	if cur.got:
		wide(r1, "플레이", false, play)
	else:
		wide(r1, "편집", false, func(): game.go(func(): game.show_screen("arena_edit")))
	if not cur.map.sol.is_empty(): wide(r2, "코드 복사", true, copy_code)
	var manage: Button = game.menu_btn("관리", true, manage_map, r2)
	manage.custom_minimum_size = Vector2(65,32)
	manage.size_flags_horizontal = SIZE_EXPAND_FILL if cur.map.sol.is_empty() else SIZE_FILL
	for st in ["normal","pressed","hover"]:
		manage.add_theme_stylebox_override(st,game.pix_box(game.WSLAB_H if st=="hover" else game.WSLAB))

func wide(parent: Node, t: String, wood: bool, f: Callable) -> void:
	var b: Button = game.menu_btn(t, wood, f, parent)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 32

func full() -> bool:
	if maps.size() < SLOTS:
		return false
	game.show_modal("맵 보관함 가득 참", tr("맵은 %d개까지 보관\n쓰지 않는 맵 삭제 필요") % SLOTS, [["확인", game.close_modal]])
	return true

func new_map() -> void:
	var fresh := Code.blank()
	fresh.things[2 * fresh.W + 1] = {t = "push"}   # 시작 칸은 꼭 필요하니 처음부터 하나 놓아 둠
	maps.push_front({map = fresh, got = false, best = 0})
	sel = 0
	save_soon()

func make_new() -> void:
	if full():
		return
	game.go(func():
		new_map()
		game.show_screen("arena_edit"))

func ask_delete() -> void:
	game.show_modal("맵 삭제", tr("%s\n삭제하면 되돌릴 수 없음") % title_of(maps[sel].map), [["취소", game.close_modal], ["삭제", func():
		game.close_modal()
		maps.remove_at(sel)
		sel = -1
		save_soon()
		refresh()]])

# ----- 코드 주고받기 -----
func copy_code() -> void:
	var e: Dictionary = maps[sel]
	if e.map.sol.is_empty() or not Code.proven(e.map):
		e.map.sol = []
		return game.show_modal("아직 공유 불가", "편집 화면에서 완성 시험을 눌러\n통과하면 코드 생성", [["확인", game.close_modal]])
	var code := Code.encode(e.map)
	var text := "%s [%s]\n%s" % [tr("도미노 메이트 맵"), title_of(e.map), code]
	if OS.has_feature("web"):
		# 복사를 막는 브라우저에서는 코드가 담긴 창을 띄워 직접 복사하게 함
		JavaScriptBridge.eval("(function(t){var f=function(){window.prompt('',t)};try{navigator.clipboard.writeText(t).catch(f)}catch(e){f()}})(%s)" % JSON.stringify(text), true)
	else:
		DisplayServer.clipboard_set(text)
	game.show_modal("코드 복사 완료", "대화창에 붙여넣어 보내기\n받은 사람은 코드 입력에 붙여넣기", [["확인", game.close_modal]])

func ask_code() -> void:
	if full():
		return
	ask_text("받은 코드 입력", "", 1200, take_code)

func take_code(text: String) -> void:
	if text.strip_edges() == "":
		return
	var r := Code.decode(text)
	if r.has("error"):
		return game.show_modal("코드 확인 실패", r.error, [["확인", game.close_modal]])
	var code := Code.encode(r.map)
	for i in maps.size():   # 이미 받은 맵이면 그 맵을 고름
		if not maps[i].map.sol.is_empty() and Code.encode(maps[i].map) == code:
			sel = i
			refresh()
			return game.show_modal("이미 있는 맵", "보관함에 같은 맵이 있음", [["확인", game.close_modal]])
	maps.push_front({map = r.map, got = true, best = 0})
	sel = 0
	save_soon()
	refresh()
	game.sfx.play("get_item", -3.0)

func ask_name() -> void:
	ask_text(tr("맵 이름 (%d자까지)") % Code.NAME_MAX, maps[sel].map.name, Code.NAME_MAX, func(t: String):
		maps[sel].map.name = Code.clean_name(t)
		save_soon()
		editor.queue_redraw())

# 글 넣기. 웹은 폰 자판이 게임 안에서 뜨지 않아 브라우저의 입력 창을 씀
func ask_text(caption: String, now: String, most: int, done: Callable) -> void:
	close_ask()
	if OS.has_feature("web"):
		# 입력 창이 떠 있는 동안 게임이 멈추는 것은 정상이라, 멈춤 감시를 잠깐 끔
		var watch: bool = game.stall_watch.bridge != null
		var js := "(function(){var w=%s&&window.dominoWatch;if(w)w.stop();var v=window.prompt(%s,%s);if(w)w.start();return v===null?'':'='+v})()"
		var got = JavaScriptBridge.eval(js % ["true" if watch else "false", JSON.stringify(tr(caption)), JSON.stringify(now)], true)
		if got is String and got.begins_with("="):
			done.call(got.substr(1).left(most))
		return
	asking = Control.new()
	asking.set_anchors_preset(PRESET_FULL_RECT)
	asking.mouse_filter = MOUSE_FILTER_STOP
	add_child(asking)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	asking.add_child(dim)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var panel: Control = game.slab(v, Vector2(12, 8))
	panel.set_anchors_preset(PRESET_CENTER_TOP)   # 폰 자판이 화면 아래를 가려서 위쪽에
	panel.offset_left = -160
	panel.offset_right = 160
	panel.offset_top = 10
	asking.add_child(panel)
	var head: Label = game.shadow_label(caption, Color("#facb42"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var line := LineEdit.new()
	line.text = now
	line.max_length = most
	line.custom_minimum_size.y = 28
	line.add_theme_stylebox_override("normal", game.pix_box(game.WSLAB_D, Vector2(6, 4)))
	line.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	line.add_theme_color_override("font_color", Color("#fff1cc"))
	v.add_child(line)
	var row := HBoxContainer.new()
	v.add_child(row)
	var accept := func():
		var t := line.text
		close_ask()
		done.call(t)
	wide(row, "취소", true, close_ask)
	wide(row, "붙여넣기", true, func():
		# 여러 줄로 복사된 글도 한 줄로 이어서 넣음
		line.text = DisplayServer.clipboard_get().replace("\r", "").replace("\n", " ").left(most)
		line.caret_column = line.text.length())
	wide(row, "확인", false, accept)
	line.text_submitted.connect(func(_t): accept.call())
	line.grab_focus()

func close_ask() -> void:
	if asking:
		asking.queue_free()
		asking = null

# 뒤로 가기 단추. 이 화면에서 처리했으면 true
func back() -> bool:
	if asking:
		close_ask()
		return true
	if game.screen == "arena_edit":
		leave_editor()
		return true
	if game.screen == "arena":
		game.show_screen("modes")
		return true
	return false

func leave_editor() -> void:
	game.go(func(): game.show_screen("arena"))

# ----- 시험과 플레이 -----
# 완성 시험: 놓아 둔 도미노로 모두 쓰러지는지 프로그램이 그 자리에서 계산함 (연쇄를 보여 주지는 않음)
func try_map() -> void:
	if editor.need_start():
		return
	var why := Code.missing(editor.map)
	if why != "":
		game.sfx.play("blocked", -12.0)
		return editor.say(why)
	var d: Dictionary = editor.map
	var alive := Code.left_after(d, d.trial)
	if alive == 0:
		prove(d.trial)
	elif d.sol.is_empty():   # 전에 성공한 배치도 없음
		if alive < 0:
			editor.pick_domino()
			game.sfx.play("blocked", -12.0)
			return editor.say("금색 시작 칸에 도미노 먼저 놓기")
		return game.show_modal(tr("남은 적 %d") % alive, "지금 놓은 도미노로는 전멸 실패",
				[["계속 편집", game.close_modal], ["밀어 보기", func():
					game.close_modal()
					push_now()]])
	game.sfx.play("clear")
	game.show_modal("맵 완성", tr("도미노 %d개로 성공\n이제 코드로 공유 가능") % d.sol.size(),
			[["코드 복사", share], ["계속 편집", game.close_modal]])

# 성공한 배치를 정답으로 적어 둠. 더 적은 수로 성공했을 때만 바꿈
func prove(used: Array) -> void:
	var d: Dictionary = maps[sel].map
	if d.sol.is_empty() or used.size() < d.sol.size():
		d.sol = used.duplicate(true)
		save_soon()
	editor.refresh()

func share() -> void:
	game.close_modal()
	game.go(func():
		game.show_screen("arena")
		copy_code())

# 밀어 보기: 만들기 화면에 놓아 둔 도미노를 그대로 밀어 결과를 봄. 말이 없거나 덜 만든 맵도 됨
func push_now() -> void:
	if editor.need_start():
		return
	if not editor.ready_to_push():
		game.sfx.play("blocked", -12.0)
		return editor.say("금색 시작 칸에 도미노 먼저 놓기")
	flush()
	start(true)
	put_back(maps[sel].map.trial)
	game.try_push()

# 배치대로 판에 도미노를 놓음
func put_back(layout: Array) -> void:
	for s in layout:
		var k := Code.kind_of(s.i)
		var j: int = game.hand.find_custom(func(p): return p.k == k.k and p.el == k.el)
		if j >= 0:
			game.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = game.hand[j]})
			game.hand.remove_at(j)
	game.board.build_dynamic()
	game.settle_board()

func play() -> void:
	flush()
	game.go(func(): start(false))

func start(from_editor: bool) -> void:
	sandbox = from_editor
	var d: Dictionary = maps[sel].map
	game.tele_visit_end("menu")
	game.mode = "arena"
	game.tries = 0
	game.title.visible = false
	game.screen = ""
	game.close_modal()
	game.relics = {}
	game.hand = Code.to_hand(d)
	game.uid = game.hand.size()
	game.map = Code.to_board(d)
	game.cur_theme = "mix" if d.theme == "boss" else d.theme
	game.dock.arena = {title = title_of(d), theme = d.theme}
	game.dock.enter_stage(0, game.groups().size())
	game.begin_map("")

# 목표 개수: 제작자가 쓴 수, 아직 없으면 가방 전체
func goal() -> int:
	var d: Dictionary = maps[sel].map
	return d.sol.size() if not d.sol.is_empty() else Code.bag_total(d)

func placed_now(m: Dictionary) -> Array:
	var out := []
	for q in m.get("doms", []):
		if not q.get("fixed", false):
			out.append({x = q.x, y = q.y, dir = q.dir, i = Code.kind_index(q.p.k, q.p.el)})
	return out

# 연쇄가 끝남 (main.gd 의 end_stage 가 부름)
func finish() -> void:
	game.phase = "result"
	game.ui()
	var alive: int = game.map.enemies.filter(func(e): return not e.get("dead", false)).size()
	var used := placed_now(game.pre_push)
	if sandbox and (alive > 0 or game.map.enemies.is_empty()):
		var fell: int = game.map.doms.filter(func(q): return q.get("fell", false)).size()
		return game.show_modal(tr("남은 적 %d") % alive if alive else "밀어 보기", tr("넘어진 도미노 %d개") % fell,
				[["계속 편집", leave], ["다시보기", watch]])
	if alive > 0:
		return game.show_modal(tr("남은 적 %d") % alive, "", [["다시 하기", again], ["나가기", leave]])
	var e: Dictionary = maps[sel]
	if sandbox:
		prove(used)
		return game.show_modal("밀어 보기 성공", tr("도미노 %d개로 성공\n이제 코드로 공유 가능") % used.size(),
				[["계속 편집", leave], ["코드 복사", share]])
	var first: bool = e.best == 0
	if first or used.size() < e.best:
		e.best = used.size()
		save_soon()
	var note := tr("제작자보다 적은 도미노") if used.size() < e.map.sol.size() else \
		(tr("제작자와 같은 개수") if used.size() == e.map.sol.size() else tr("제작자는 %d개로 성공") % e.map.sol.size())
	game.show_modal("성공", tr("도미노 %d개로 성공") % used.size() + "\n" + note, [["나가기", leave], ["다시 하기", again]])

# 다시 하기: 방금 민 배치를 그대로 놓아 두고 고쳐서 다시 밀 수 있게 함
func again() -> void:
	game.close_modal()
	var before := placed_now(game.pre_push)
	game.reset_stage()
	put_back(before)
	game.say("앞서 놓은 배치 그대로")
	game.ui()

func watch() -> void:
	game.close_modal()
	game.replay()

func leave() -> void:
	if sandbox:   # 여러 번 고쳐 가며 밀어 보니, 전환 연출 없이 바로 돌아감
		return game.show_screen("arena_edit")
	game.go(func(): game.show_screen("arena"))
