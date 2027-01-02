# ===== 메이트 아레나: 공개 맵 도전, 제작과 보관 =====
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
var maps := []           # [{map, got 받은 맵인지, best 내 가장 적은 도미노 수(0 = 아직), posted 모두의 맵에 올린 번호}]
var sel := -1            # 목록에서 고른 맵
var editor: Editor
var home: Control
var list: VBoxContainer
var side: Control        # 오른쪽: 고른 맵의 그림과 할 일
var code_button: Button
var shelves: HBoxContainer
var scroll: ScrollContainer
var received := false
var online := preload("res://arena_online.gd").new()   # 모두의 맵
var record := preload("res://arena_record.gd").new(self)   # 플레이 기록
var weekly := preload("res://weekly.gd").new()   # 주간 대결 시험 맵
var browsing := false    # 모두의 맵을 보는 중
var pick := ""           # 모두의 맵에서 고른 맵 번호
var playing := {}        # 풀고 있는 모두의 맵. 그동안 목록이 바뀌어도 그대로
var done := {}           # 모두의 맵에서 성공한 맵 번호 → 내 가장 적은 도미노 수
var reported := {}         # 신고해서 안 볼 맵 번호
const Court = preload("res://court_art.gd")
var sandbox := false     # 놓아 둔 도미노를 바로 밀어 보는 중
var save_at := -1.0
var web_field := preload("res://arena_web.gd").new()
var asking: Control      # 글 넣는 창

func setup(g) -> void:
	game = g
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	load_maps()
	add_child(online)
	online.setup(self)
	add_child(weekly)
	weekly.setup(self)
	record.recover()
	online.changed.connect(func(): if browsing and home.visible: refresh())
	home = Control.new()
	home.set_anchors_preset(PRESET_FULL_RECT)
	home.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(home)
	game.selection_backdrop(home)
	game.selection_header(home, "메이트 아레나", "모드 선택", "modes")
	var help: Button = game.menu_btn("?",true,guide,home)
	help.accessibility_name = tr("메이트 아레나 도움말")
	help.set_anchors_preset(PRESET_TOP_RIGHT)
	help.position = Vector2(home.size.x-49,8)
	help.size = Vector2(39,34)
	var create: Button = game.menu_btn("새 맵 만들기",true,make_new,home)
	jade(create)
	create.set_anchors_preset(PRESET_TOP_RIGHT)
	create.position = Vector2(home.size.x-142,8)
	create.size = Vector2(88,34)
	create.add_theme_font_size_override("font_size",12)
	build_home()
	editor = Editor.new()
	add_child(editor)
	editor.setup(game, self)
	show_page("")

# 설명 창의 네 줄. 모드 고르기의 물음표와 아레나 안의 물음표가 같이 씀
const GUIDE := [
	"모두의 맵에서 골라 도전",
	"마음에 드는 맵은 보관함에 저장",
	"받은 코드는 보관함에서 입력",
	"새 맵을 만들고 완성 시험 후 공개",
]
func guide(enter := Callable()) -> void:
	game.show_mode_guide("arena", GUIDE, enter)

func show_page(n: String, from_modes := false) -> void:
	home.visible = n == "arena"
	editor.visible = n == "arena_edit"
	close_ask()
	playing = {}
	if n == "arena":
		if from_modes: browse()
		else: refresh()
	elif n == "arena_edit":
		if sel < 0 or sel >= maps.size() or maps[sel].got:
			new_map()
		editor.open(maps[sel].map)
	elif n != "":
		flush()

func _process(delta: float) -> void:
	web_field.poll()
	record.tick(delta)
	if home.visible and size.x>0:
		var pad: Vector2 = game.edge_insets
		if home.offset_left != pad.x or home.offset_right != -pad.y:
			home.offset_left = pad.x
			home.offset_right = -pad.y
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
		done = saved.get("done", {})
		reported = saved.get("reported", {})

func save_soon() -> void:
	save_at = game.clock + 500.0

func flush() -> void:
	weekly.keep()
	if save_at < 0.0:
		return
	save_at = -1.0
	if not game.test_session:
		game.SafeFile.write(PATH, var_to_bytes({v = 1, maps = maps, done = done, reported = reported}), true)
		game.account.save_soon()

# ----- 목록 화면 -----
func jade(button: Button) -> void:
	for i in 3:
		button.add_theme_stylebox_override(["normal","hover","pressed"][i],
			game.push_box(1 if i==2 else 4, i>0, false, game.JADE_H if i else game.JADE))

func add_intro(parent: Control, build: bool) -> void:
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(170,84)
	frame.clip_contents = true
	parent.add_child(frame)
	var art := Court.new(Court.Scene.WORKSHOP if build else Court.Scene.THRONE, game.icon_tex("star"))
	frame.add_child(art)
	# 성 양쪽에 기둥과 긴 깃장을 두고, 공방 양쪽에는 말과 도미노를 진열한다.
	art.set_anchors_and_offsets_preset(PRESET_CENTER)
	art.offset_top = -42
	art.offset_bottom = 42
	if not build:
		art.offset_left = -90
		art.offset_right = 90
		frame.draw.connect(func(): Art.box(frame,0,0,frame.size.x,84,"241724"))
		var trim := Control.new()
		trim.mouse_filter = MOUSE_FILTER_IGNORE
		trim.set_anchors_preset(PRESET_FULL_RECT)
		frame.add_child(trim)
		trim.draw.connect(func():
			var w := int(trim.size.x)
			var pillar := maxi(12,ceili((w-170)/2.0))
			for x in [0,w-pillar]:
				Art.box(trim,x,0,pillar,84,"321d2d")
				Art.box(trim,x+3,0,pillar-6,80,"4f2b36")
				for y in [0,6,70,76]:
					Art.box(trim,x,y,pillar,5,"774137")
					Art.box(trim,x,y,pillar,1,"c58049")
				if pillar >= 34:
					var cx: int = x + pillar/2
					Art.box(trim,cx-14,19,28,45,"2a1723")
					Art.box(trim,cx-11,16,22,3,"2a1723")
					Art.box(trim,cx-10,22,20,38,"5a2830")
					Art.box(trim,cx-10,48,20,10,"9b4134")
					Art.box(trim,cx-15,56,30,5,"814331")
					Art.box(trim,cx-15,56,30,2,"e7a651")
					Art.stamp(trim,Vector2(cx-14,28),28,editor.keys.find("piece_knight_"))
			for x in [w/2-66,w/2+66]:
				Art.box(trim,x-11,6,22,3,"ffbf55")
				for i in 10:
					Art.box(trim,x-10+i,9,20-i*2,24+i,"601833" if i==0 else "a32c38")
				for i in 5: Art.box(trim,x-4+i,15-i,9-2*i,3+2*i,"ffcd65"))
	else:
		art.offset_left = -47
		art.offset_right = 47
		frame.draw.connect(func():
			var w := int(frame.size.x)
			Art.box(frame,0,0,w,84,"102833")
			for x in range(0,w,12): Art.box(frame,x,0,1,84,"1d4148")
			for y in range(6,84,12): Art.box(frame,0,y,w,1,"1d4148")
			if w >= 256:
				for cx in [w/4-4,w-w/4+4]:
					for i in 3:
						var px: int = cx + [-8,8,0][i]
						var py := 23+i*18
						Art.box(frame,px-6,py-6,12,12,"409188")
						Art.box(frame,px-5,py-5,10,10,"143640")
						Art.box(frame,px-1,py-1,3,3,"8bdebd")
					Art.box(frame,cx-1,23,10,1,"409188")
					Art.box(frame,cx+8,23,1,12,"409188")
					Art.box(frame,cx+8,47,1,13,"409188")
			for side_x in [19,w-19]:
				for i in 3:
					var y := 16+i*24
					Art.box(frame,side_x-10,y+8,21,3,"764938")
					Art.box(frame,side_x-10,y+8,21,1,"cd9860")
					var index: int = editor.keys.find("dom_n_" + ["water","fire","elec"][i] if side_x==19 else "piece_%s_" % ["pawn","rook","knight"][i])
					Art.stamp(frame, Vector2(side_x-10,y-12),20,index))
	var line := plain_label(tr("내 맵을 만들고 공개") if build else (tr("다른 사람이 만든 맵에 도전") if browsing else tr("코드로 받은 맵도 여기에 보관")), "fff1cc")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size", 11)
	parent.add_child(line)

func build_home() -> void:
	var row := HBoxContainer.new()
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
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	code_button = game.menu_btn("코드 입력", false, ask_code, left)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	var card: Control = game.slab(side, Vector2(8, 6))
	card.custom_minimum_size = Vector2(200, 0)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.24
	row.add_child(card)

func title_of(d: Dictionary) -> String:
	return d.name if d.name != "" else tr("이름 없는 맵")

# 맵 상태 한 줄: [글, 색]
func state_of(e: Dictionary) -> Array:
	if e.has("id"): return [tr("%d명 성공 · %s") % [e.clears, e.author], "8ffadc" if e.best else "e5cfa1"]
	if e.get("posted", "") != "": return [tr("공개 중"), "ffe293"]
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
	browsing = false
	sel = maps.find_custom(func(e): return e.got == got)
	scroll.scroll_vertical = 0
	refresh()

func browse() -> void:
	browsing = true
	scroll.scroll_vertical = 0
	if not online.fresh() and online.state != "loading": online.load_rows()
	else: refresh()

# 지금 고른 맵: 모두의 맵에서 골랐으면 그 줄, 아니면 내 보관함의 맵
func chosen() -> Dictionary:
	if not playing.is_empty(): return playing
	if not browsing: return maps[sel]
	for e in online.rows:
		if e.id == pick: return e
	return {}

func manage_map() -> void:
	game.show_modal("맵 관리", title_of(maps[sel].map), [["취소",game.close_modal], ["삭제",ask_delete]])

func refresh() -> void:
	for box in [list, side, shelves]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	if sel >= maps.size(): sel = -1
	if sel < 0 and not browsing: sel = maps.find_custom(func(e): return e.got == received)
	if sel >= 0: received = maps[sel].got
	code_button.visible = received and not browsing
	for n in 3:
		var got := n == 2
		var on := browsing if n == 0 else not browsing and received == got
		var label := tr("모두의 맵")
		if n != 0:
			var count := maps.filter(func(e): return e.got == got).size()
			label = (tr("보관함") if got else tr("내 맵")) + " " + str(count)
		var tab: Button = game.mk_btn(label, browse if n == 0 else switch_shelf.bind(got), shelves)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 32
		tab.add_theme_font_size_override("font_size", 12)
		tab.add_theme_color_override("font_color", Color("fff3c9" if on else "cfb69f"))
		for st in ["normal","hover","pressed"]:
			tab.add_theme_stylebox_override(st, game.pix_box(game.JADE if on else game.WSLAB))
	if browsing: return show_online()
	for i in maps.size():
		var e: Dictionary = maps[i]
		if e.got != received: continue
		add_row(e, i == sel, func():
			sel = i
			refresh())
	if sel < 0:
		var empty := plain_label(tr("보관한 맵 없음") if received else tr("내 맵 없음"), "e5cfa1")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 92
		list.add_child(empty)
		add_intro(side,not received)
		return
	show_card(maps[sel])

# 오른쪽 칸: 고른 맵의 그림과 할 일
func show_card(cur: Dictionary) -> void:
	var title := plain_label(title_of(cur.map),"ffdd8b")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size",13)
	side.add_child(title)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(170, 74)
	pic.size_flags_vertical = SIZE_EXPAND_FILL
	pic.draw.connect(func():
		var w := int(pic.size.x)
		var h := int(pic.size.y)
		Art.box(pic,0,0,w,h,"15232b")
		for x in range(w/2%12,w,12): Art.box(pic,x,0,1,h,"213640")
		for y in range(h/2%12,h,12): Art.box(pic,0,y,w,1,"213640")
		for x in [0,w-2]:
			for y in [0,h-2]:
				Art.box(pic,x if x==0 else x-5,y,7,2,"d69753")
				Art.box(pic,x,y if y==0 else y-5,2,7,"d69753")
		Art.map(pic,Rect2(Vector2.ZERO,pic.size).grow(-6),cur.map,editor.keys))
	side.add_child(pic)
	var info := plain_label(tr("도미노 %d개") % Code.bag_total(cur.map) if cur.map.sol.is_empty()
			else tr("도미노 %d개 · 제작자 %d개로 성공") % [Code.bag_total(cur.map), cur.map.sol.size()], "e5cfa1")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11)
	if game.caption_font.get_string_size(info.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= 176:
		info.add_theme_font_override("font", game.caption_font)
	side.add_child(info)
	var r1 := HBoxContainer.new()
	var r2 := HBoxContainer.new()
	side.add_child(r1)
	side.add_child(r2)
	if browsing:
		wide(r1, "플레이", false, play)
		wide(r2, "보관", true, keep)
		if cur.uid == game.account.me.uid: wide(r2, "내리기", true, ask_take_down.bind(cur.id))
		else: wide(r2, "신고·차단", true, ask_report)
		return
	if cur.got:
		wide(r1, "플레이", false, play)
	else:
		wide(r1, "편집", false, func(): game.go(func(): game.show_screen("arena_edit"), "gate"))
		if not cur.map.sol.is_empty(): wide(r1, "공개 중" if cur.get("posted", "") != "" else "공개", true, post)
	if not cur.map.sol.is_empty(): wide(r2, "코드 복사", true, copy_code)
	var manage: Button = game.menu_btn("관리", true, manage_map, r2)
	manage.custom_minimum_size = Vector2(65,32)
	manage.size_flags_horizontal = SIZE_EXPAND_FILL if cur.map.sol.is_empty() else SIZE_FILL
	for st in ["normal","pressed","hover"]:
		manage.add_theme_stylebox_override(st,game.pix_box(game.WSLAB_H if st=="hover" else game.WSLAB))

# 목록 한 줄: 작은 맵 그림, 이름, 상태
func add_row(e: Dictionary, on: bool, tapped: Callable) -> void:
	var b: Button = game.mk_btn("", tapped, list)
	b.custom_minimum_size.y = 39
	b.mouse_filter = MOUSE_FILTER_PASS
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, game.pix_box(game.JADE if on else game.WSLAB))
	b.draw.connect(func():
		if on: Art.box(b,2,4,3,b.size.y-8,"ffce61")
		Art.map(b, Rect2(9,4,54,28),e.map))
	var name_l := plain_label(title_of(e.map), "fff1cc")
	name_l.position = Vector2(69, 3)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.anchor_right = 1.0
	name_l.offset_right = -5
	name_l.add_theme_font_size_override("font_size", 12)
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
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var fit := func():
		status.custom_minimum_size.x = minf(status.get_theme_font("font").get_string_size(
			status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+2, maxf(0,b.size.x-88))
		badge.reset_size()
	b.resized.connect(fit)
	fit.call()

# ----- 모두의 맵 -----
func show_online() -> void:
	if chosen().is_empty(): pick = online.rows[0].id if not online.rows.is_empty() else ""
	for e in online.rows:
		add_row(e, e.id == pick, func():
			pick = e.id
			refresh())
	var word := ""
	if online.state == "loading": word = "맵 불러오는 중"
	elif online.state == "error": word = "맵 불러오기 실패"
	elif online.rows.is_empty(): word = "아직 올라온 맵 없음"
	if word != "":
		var line := plain_label(tr(word), "e5cfa1")
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.custom_minimum_size.y = 60 if online.rows.is_empty() else 24
		list.add_child(line)
	if online.state == "error": wide(list, "다시 시도", false, online.load_rows)
	elif online.state == "ok" and not online.next.is_empty(): wide(list, "더 보기", true, online.load_rows.bind(true))
	if pick == "": add_intro(side, false)
	else: show_card(chosen())

func notice(title: String, body: String) -> void:
	game.show_modal(title, body, [["확인", game.close_modal]])

# 모두의 맵에 올리기. 이미 올렸으면 내릴지 물어봄
func post() -> void:
	var e: Dictionary = maps[sel]
	if e.get("posted", "") != "": return ask_take_down(e.posted)
	if not Code.proven(e.map): return copy_code()   # 아직 공유 불가 안내
	if not game.agreed(): return game.ask_terms(post, game.close_modal)
	game.show_modal("모두의 맵에 공개", tr("%s\n내 닉네임과 함께 모두에게 보임") % title_of(e.map), [["취소", game.close_modal], ["공개", func():
		game.close_modal()
		game.show_modal("모두의 맵에 공개", "올리는 중", [])
		var why: String = await online.post(e.map)
		if why == "":
			e.posted = online.id_of(e.map)
			record.made(e, "posted")
			save_soon()
			if home.visible: refresh()
		notice("공개 완료" if why == "" else "공개 실패", why if why != "" else "모두의 맵에서 누구나 도전 가능")]])

func ask_take_down(id: String) -> void:
	game.show_modal("공개 중인 맵", "모두의 맵에서 내리기\n내 맵은 그대로 보관", [["취소", game.close_modal], ["내리기", func():
		game.show_modal("공개 중인 맵", "내리는 중", [])
		var ok: bool = await online.remove(id)
		if ok:
			for e in maps:
				if e.get("posted", "") == id: e.erase("posted")
			save_soon()
		if home.visible: refresh()
		if ok: game.close_modal()
		else: notice("내리기 실패", "서버 연결 실패 · 다시 시도")]])

func ask_report() -> void:
	var id := pick
	var who: String = chosen().uid
	game.show_modal("신고·차단", "이상한 맵이나 나쁜 이름은 신고\n차단하면 만든 사람의 맵 모두 숨김", [["취소", game.close_modal], ["차단", func():
		game.close_modal()
		game.account.block(who, true)], ["신고", func():
		game.close_modal()
		reported[id] = true
		save_soon()
		online.report(id)]])

# 모두의 맵에서 고른 맵을 보관함에 넣어 둠
func keep() -> void:
	if full(): return
	take_code(Code.encode(chosen().map))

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
	browsing = false
	maps.push_front({map = fresh, got = false, best = 0, make = record.BoardRecord.new_id(), steps = []})
	sel = 0
	record.made(maps[0], "new")
	save_soon()

func make_new() -> void:
	if full():
		return
	game.go(func():
		new_map()
		game.show_screen("arena_edit"), "gate")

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
		web_field.open(tr("코드 복사"),text,1200,copy_complete,true)
		return
	DisplayServer.clipboard_set(text)
	if DisplayServer.clipboard_get().replace("\r","") != text:
		ask_text("선택된 코드를 길게 눌러 복사",text,1200,Callable())
		return
	copy_complete("copied")

func copy_complete(status: String) -> void:
	if status != "copied": return
	game.show_modal("코드 복사 완료", "대화창에 붙여넣어 보내기\n받은 사람은 코드 입력에 붙여넣기", [["확인", game.close_modal]])

func ask_code() -> void:
	if not game.is_dev() and full():
		return
	ask_text("받은 코드 입력", "", 1200, take_code)

func take_code(text: String) -> void:
	if text.strip_edges() == "":
		return
	if weekly.is_week_code(text):
		take_week(text)
		return
	if full(): return
	var r := Code.decode(text)
	if r.has("error"):
		return game.show_modal("코드 확인 실패", r.error, [["확인", game.close_modal]])
	browsing = false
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

# "위클리 3"(미리 해 보기)과 "위클리 3 정답"(컴퓨터 풀이). 게임 주인의 계정에서만 열리고, 안 열리면 까닭을 알려 줌
func take_week(text: String) -> void:
	var user = game.account
	# 게임을 켠 직후나 인터넷이 끊겼던 뒤에는 로그인 확인이 아직 안 끝났을 수 있어서 먼저 기다림
	if user.me.google and not user.is_owner: await user.login()
	if not is_inside_tree() or game.screen != "arena" or game.tr_t0 >= 0: return
	var answer := text.strip_edges().ends_with("정답")
	if not (user.is_owner if answer else game.is_dev()):
		var why := "게임 주인의 구글 계정에서만 열림"
		if user.me.google and user.token == "": why = "로그인 확인 실패 · 인터넷 연결 확인"
		elif not user.me.google: why = "게임 주인의 구글 계정에서만 열림\n지금은 구글 로그인 안 됨"
		return game.show_modal("코드 확인 실패", why, [["확인", game.close_modal]])
	var w := weekly.ahead(text.strip_edges().trim_suffix("정답"))
	if w < 0: return game.show_modal("코드 확인 실패", "없는 주차", [["확인", game.close_modal]])
	if answer and game.test_session:   # 개발자 모드에서는 서버에 묻지 않음
		return game.show_modal("코드 확인 실패", "개발자 모드에서는 안 열림\n새로고침 뒤 다시 입력", [["확인", game.close_modal]])
	if answer: weekly.show_answer(w)
	else: weekly.practice(w)

func ask_name() -> void:
	ask_text(tr("맵 이름 (%d자까지)") % Code.NAME_MAX, maps[sel].map.name, Code.NAME_MAX, func(t: String):
		maps[sel].map.name = Code.clean_name(t)
		save_soon()
		editor.queue_redraw())

# 글 넣기. 웹은 모바일 자판이 열리는 HTML 입력 칸을 사용
# host = 창을 얹을 곳. 비우면 아레나 화면
func ask_text(caption: String, now: String, most: int, done: Callable, host: Node = self) -> void:
	close_ask()
	if OS.has_feature("web"):
		web_field.open(tr(caption),now,most,done)
		return
	asking = Control.new()
	asking.set_anchors_preset(PRESET_FULL_RECT)
	asking.mouse_filter = MOUSE_FILTER_STOP
	host.add_child(asking)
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
	line.custom_minimum_size.y = 36
	line.add_theme_stylebox_override("normal", game.pix_box(game.WSLAB_D, Vector2(6, 4)))
	line.add_theme_stylebox_override("focus", game.pix_box(game.JADE,Vector2(6,4)))
	line.add_theme_color_override("font_color", Color("#fff1cc"))
	v.add_child(line)
	var row := HBoxContainer.new()
	v.add_child(row)
	var accept := func():
		var t := line.text
		close_ask()
		if done.is_valid(): done.call(t)
	if not done.is_valid():
		line.editable = false
		wide(row, "확인", false, close_ask)
		line.grab_focus()
		line.select_all()
		return
	wide(row, "취소", true, close_ask)
	wide(row, "붙여넣기", true, func():
		# 여러 줄로 복사된 글도 한 줄로 이어서 넣음
		line.text = DisplayServer.clipboard_get().replace("\r", "").replace("\n", " ").left(most)
		line.caret_column = line.text.length())
	wide(row, "확인", false, accept)
	line.text_submitted.connect(func(_t): accept.call())
	line.grab_focus()

func close_ask() -> void:
	web_field.close()
	if asking:
		asking.queue_free()
		asking = null

# 뒤로 가기 단추. 이 화면에서 처리했으면 true
func back() -> bool:
	if asking or web_field.pending != null:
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
	game.go(func(): game.show_screen("arena"), "gate")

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
	elif not d.sol.is_empty():
		# 저장된 정답과 방금 시험한 배치를 구분한다.
		return game.show_modal("이전 기록 유지", "현재 배치는 미완성\n이전에 성공한 배치로 공유 가능",
				[["계속 편집", game.close_modal], ["코드 복사", share]])
	else:
		if alive < 0:
			editor.pick_domino()
			game.sfx.play("blocked", -12.0)
			return editor.say("금색 시작 칸에 도미노 먼저 놓기")
		return game.show_modal(tr("남은 적 %d") % alive, "지금 놓은 도미노로는 전멸 실패",
				[["계속 편집", game.close_modal], ["밀어 보기", func():
					game.close_modal()
					push_now()]])
	result(d.trial.size(), [["코드 복사", share], ["계속 편집", game.close_modal]])

func result(used: int, actions: Array) -> void:
	game.remove_popup()
	game.modal_panel.hide()
	var panel := preload("res://arena_result.gd").new()
	game.popup = panel
	game.modal.get_child(1).add_child(panel)
	panel.present(game, chosen(), used, actions)
	game.modal.show()

# 성공한 배치를 정답으로 적어 둠. 더 적은 수로 성공했을 때만 바꿈
func prove(used: Array) -> void:
	var d: Dictionary = maps[sel].map
	if d.sol.is_empty() or used.size() < d.sol.size():
		d.sol = used.duplicate(true)
		save_soon()
	record.made(maps[sel], "proven")
	editor.refresh()

func share() -> void:
	game.close_modal()
	game.show_screen("arena")
	copy_code()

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
	playing = chosen() if browsing else {}
	game.go(func(): start(false), "piece")

func start(from_editor: bool) -> void:
	sandbox = from_editor
	var d: Dictionary = chosen().map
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
	if playing.has("weekly"): game.dock.arena.cost = weekly.cost
	game.dock.enter_stage(0, game.groups().size())
	game.begin_map("")
	if not from_editor and not playing.has("trial"): record.start(chosen())

# 목표 개수: 제작자가 쓴 수, 아직 없으면 가방 전체
func goal() -> int:
	if playing.has("weekly"): return 0   # 주간 시험 맵은 총점으로 겨뤄서 목표 개수가 없음
	var d: Dictionary = chosen().map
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
	record.settle(alive == 0, used.size())
	if sandbox and (alive > 0 or game.map.enemies.is_empty()):
		var fell: int = game.map.doms.filter(func(q): return q.get("fell", false)).size()
		return game.show_modal(tr("남은 적 %d") % alive if alive else "밀어 보기", tr("넘어진 도미노 %d개") % fell,
				[["계속 편집", leave], ["다시보기", watch]])
	if not sandbox and playing.has("weekly"): return finish_weekly(alive, used)
	if alive > 0:
		return game.show_modal(tr("남은 적 %d") % alive, "", [["다시 하기", again], ["나가기", leave]])
	var e: Dictionary = chosen()
	if sandbox:
		prove(used)
		return result(used.size(), [["계속 편집", leave], ["코드 복사", share]])
	var first: bool = e.best == 0
	if first or used.size() < e.best:
		e.best = used.size()
		if e.has("id"): done[e.id] = e.best
		save_soon()
	if first and e.has("id"): online.cleared(e)
	result(used.size(), [["나가기", leave], ["다시 하기", again]])

# 주간 대결: 못 깨도 총점이 남음
func finish_weekly(alive: int, used: Array) -> void:
	var foes: int = game.map.enemies.size()
	var points: int = weekly.score(foes - alive, foes, used)
	weekly.roll()
	var official: bool = not playing.past and weekly.current(playing)
	if not record.now.is_empty():
		record.now.past = not official
		record.now.points = maxi(record.now.get("points", 0), points)
		record.checkpoint()
	if official:
		weekly.scored(foes - alive, foes, used)
		playing.best = weekly.best
		if game.weekly_rank.unsent(): game.weekly_rank.show_week(weekly.week)
	else: playing.best = maxi(playing.best, points)
	playing.tally = {killed = foes - alive, foes = foes, minus = weekly.total(used), points = points}
	result(used.size(), [["나가기", leave], ["다시 하기", again]] if alive == 0 else [["다시 하기", again], ["나가기", leave]])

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
	weekly.keep()
	if playing.has("weekly") and not playing.has("trial"):   # 모드 고르기 위에 순위 창을 다시 띄움
		game.go(func():
			game.show_screen("modes")
			game.open_weekly.call_deferred(), "gate")
		return
	game.go(func(): game.show_screen("arena"), "gate")
