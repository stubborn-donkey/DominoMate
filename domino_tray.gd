extends "res://domino_icon.gd"

signal selected(key: String)
const MAX_SLOTS := 6
const ARROW := 23
var chips: GridContainer
var push: Button
var prev: Button
var next: Button
var cells: Array[Button] = []
var items: Array = []
var first := 0
var count := 0
var current := ""
var hint_key := ""

static func hint_corners(canvas: Control, points: PackedVector2Array) -> void:
	for i in 4:
		var a := points[i]
		var b := points[(i+1)%4]
		var step := (b-a).normalized() * minf(8.0,a.distance_to(b)*0.3)
		for w in [4,2]:
			var ink := Color("201725") if w==4 else Color("98e6d4")
			canvas.draw_line(a,(a+step).round(),ink,w)
			canvas.draw_line(b,(b-step).round(),ink,w)

# 구매 시에만 필요한 칸까지 스크롤하고 선택은 유지한다.
func reveal_hint(key: String) -> void:
	if count == 0: return
	for i in items.size():
		if items[i].k == key:
			first = clampi(first,i-count+1,i)
			layout(false)
			return

func mark_hint(key: String) -> void:
	if key == hint_key: return
	hint_key = key
	queue_redraw()

var stage := true
var goal_count := 0
var arena := {}   # 직접 만든 맵을 할 때 명패에 쓸 {title, theme}. 비어 있으면 스테이지
var stage_index := 0
var initial_kinds := 0
var placed := 0
var earned := 0
var goal := Button.new()
var details := Button.new()
var failed := false
var can_push := false
var lift := 1.0
var tween: Tween

func setup(face: Font, grid: GridContainer, action: Button) -> void:
	font = face
	chips = grid
	push = action
	push.button_down.connect(queue_redraw)
	push.button_up.connect(queue_redraw)
	push.item_rect_changed.connect(queue_redraw)
	transparent(push)
	for i in MAX_SLOTS:
		var cell := Button.new()
		cell.focus_mode = Control.FOCUS_NONE
		transparent(cell)
		add_child(cell)
		cells.append(cell)
		cell.pressed.connect(choose.bind(i))
	prev = arrow("◀", -1)
	next = arrow("▶", 1)
	for button in [goal, details]:
		transparent(button)
		button.focus_mode = Control.FOCUS_NONE
		add_child(button)
	goal.pressed.connect(func():
		if not arena.is_empty(): return   # 직접 만든 맵에는 별 조건이 없음
		details.show()
		details.queue_redraw())
	details.hide()
	details.pressed.connect(details.hide)
	details.draw.connect(draw_details)
	resized.connect(layout)
	get_viewport().size_changed.connect(layout)
	chips.minimum_size_changed.connect(layout)
	layout()

func transparent(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		button.add_theme_stylebox_override(state,empty)

func arrow(caption: String, step: int) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = caption
	button.pressed.connect(func():
		first += step
		layout(false))
	add_child(button)
	return button

func choose(i: int) -> void:
	if i >= count: return
	if tween: tween.kill()
	lift = 0.0
	tween = create_tween()
	tween.tween_method(raise_piece,0.0,1.0,0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	selected.emit(items[first+i].k)

func raise_piece(value: float) -> void:
	lift = value
	queue_redraw()

# 입장할 때만 명패 폭을 결정한다. 배치, 회수, 다시 하기는 이 값을 유지한다.
func enter_stage(index: int, kinds: int) -> void:
	stage_index = index
	initial_kinds = kinds
	first = 0
	details.hide()
	queue_redraw()

func refresh(groups: Array, key: String, is_stage: bool, target: int, used := 0, stars := 0, missed := false) -> void:
	var changed := key != current or stage != is_stage
	items = groups
	current = key
	stage = is_stage
	goal_count = target
	placed = used
	earned = stars
	failed = missed
	goal.visible = stage
	if not stage: details.hide()
	if stage and not arena.is_empty():
		goal.tooltip_text = tr("도미노 값의 합") if arena.has("cost") else tr("배치 %d개 / 제작자 %d개") % [placed, goal_count]
	elif stage:
		goal.tooltip_text = tr("%d. %s · 배치 %d개 / 목표 %d개 이하") % [stage_index+1, tr(Rules.LEVELS[stage_index].n), placed, goal_count]
	chips.visible = not stage
	layout(changed)

func layout(reveal := true) -> void:
	if not push or size.x < 1: return
	var w := int(size.x)
	goal.position = Vector2(w-178,0)
	goal.size = Vector2(80,38)
	details.size = get_viewport_rect().size
	details.position = Vector2(-position.x,38-details.size.y)
	push.position = Vector2(w-96,0)
	push.size = Vector2(90,38)
	chips.size = chips.get_combined_minimum_size()
	chips.position = Vector2(w-99-chips.size.x,round((38-chips.size.y)/2))
	var available := w-217 if stage else int(chips.position.x)-12
	var capacity := MAX_SLOTS
	var scroll := items.size()>capacity or items.size()*39>available
	if scroll:
		available -= 2*ARROW
		capacity = clampi(floori(available/39.0),1,capacity)
	count = mini(items.size(),capacity)
	first = clampi(first,0,items.size()-count)
	if reveal and count:
		for i in items.size():
			if items[i].k == current:
				first = clampi(first,i-count+1,i)
				break
	var spacing := mini(44,floori(float(available)/maxi(1,count)))
	var start := 8 + (ARROW if scroll else 0)
	for i in MAX_SLOTS:
		var cell := cells[i]
		cell.visible = i < count
		if not cell.visible: continue
		cell.position = Vector2(start+spacing*i,0)
		cell.size = Vector2(spacing,38)
		var item: Dictionary = items[first+i]
		cell.tooltip_text = "%s ×%d" % [Rules.pname(item.p),item.n]
	prev.visible = scroll
	next.visible = scroll
	prev.position = Vector2(7,2)
	next.position = Vector2(start+spacing*count+1,2)
	prev.size = Vector2(ARROW-1,34)
	next.size = prev.size
	prev.disabled = first==0
	next.disabled = first+count>=items.size()
	queue_redraw()

var goal_glint := false

func highlight_push() -> void:
	can_push = true
	goal_glint = true
	if flash: flash.kill()
	pulse(0.)
	flash = create_tween()
	flash.tween_method(pulse,0.,1.,.54)

func update_push(value: bool) -> void:
	if can_push != value:
		can_push = value
		goal_glint = false
		if flash: flash.kill()
		beat = 1.
		if value:
			flash = create_tween()
			flash.tween_method(pulse,0.,1.,.48)
		queue_redraw()

func _draw():
	if not push or size.x < 1:return
	var w=int(size.x)
	box(0,0,w,38,INK)
	box(0,1,w,35,"754132")
	box(0,1,w,1,"bc7950")
	box(0,3,w,30,"472635")
	box(0,5,w,27,"593031")
	for i in 68:
		box(i*71%w,6+(i*11)%25,mini(w-i*71%w,5+i*17%31),1,"683733" if i%2 else "482331")
	box(0,33,w,1,"9e5b38")
	box(0,35,w,2,"321c26")
	for x in [0,w-5]:
		box(x,1,5,35,"865137")
		box(x,1,4,32,"c48746")
		box(x,1,1,32,"ffda89")
		for y in [5,28]:box(x+1,y,2,2,INK)
	if count:
		bevel(cells[0].position.x-1,2,cells[0].size.x*count+3,32,INK)
	for i in count:
		var s=items[first+i]
		var x=int(cells[i].position.x)+1
		var sw=int(cells[i].size.x)-2
		var on=s.k==current
		var color=TINT[s.p.el]
		bevel(x,3,sw,30,color if on else "87523d")
		bevel(x+1,4,sw-2,28,color if on else "251827")
		bevel(x+2,5,sw-4,26,INK)
		box(x+3,7,sw-6,23,"392432" if not on else Color(color).lerp(Color(INK),.78))
		box(x+5,28,sw-10,2,"211325")
		if on:
			box(x+4,3,sw-8,1,"fff6c4")
			box(x+6,31,sw-12,1,"fff6c4")
		draw_piece(s.p,x+15,30-round(4*lift) if on else 30)
		if arena.has("cost"):   # 주간 대결: 도미노 하나의 값
			box(x+sw-17,5,14,11,INK)
			txt(x+sw-10,14,str(arena.cost.call(s.p)),"ffcf62",9)
		var bx=x+sw-8
		var extra=6 if s.n>=10 else 0
		bevel(bx-8-extra,18,17+extra,17,INK)
		bevel(bx-7-extra,19,15+extra,15,color if on else "996449")
		bevel(bx-6-extra,20,13+extra,13,"281925",1)
		txt(bx-extra/2,32,str(s.n),"fff3cc",9 if extra else 11)
		if s.k == hint_key:
			hint_corners(self,PackedVector2Array([Vector2(x,3),Vector2(x+sw,3),Vector2(x+sw,34),Vector2(x,34)]))
	if stage:
		draw_set_transform(Vector2(w-480,0))
		draw_stage()
		draw_set_transform(Vector2.ZERO)
	var x=round(push.position.x)+1
	var dy=3 if push.button_pressed else 0
	draw_push(x,dy,can_push)

func draw_push(x,dy,ready):
	var lit := "ffca45" if ready else "633638"
	var face := "451d21" if ready else "ffcc83"
	bevel(x,1,88,35,INK,3)
	bevel(x+2,3,84,31,"9a441d" if ready else "381c26",2)
	bevel(x+2,2+dy,84,28,"ed8925" if ready else "915136",2)
	bevel(x+2,2+dy,84,26,"ffe495" if ready else "bb7947",2)
	bevel(x+3,4+dy,82,24,lit,2)
	box(x+4,5+dy,80,9,"ffda60" if ready else "703d37")
	box(x+5,3+dy,78,1,"fff7c7" if ready else "efb873")
	box(x+5,27+dy,78,1,"ed8623" if ready else "4a2531")
	draw_push_symbol(x,dy,ready,face,lit)

const D = "19131e"
const G = "ffcf62"

func star(x,y,fill,edge,canvas=self):
	var shape=[".....#.....","....###....","....###....","###########",".#########.","..#######..","..#######..","..#######..",".####.####.",".##.....##."]
	for i in shape.size():
		for j in 11:
			if shape[i][j]=="#":
				var inner=i>0 and i<9 and j>0 and j<10 and shape[i][j-1]=="#" and shape[i][j+1]=="#" and shape[i-1][j]=="#" and shape[i+1][j]=="#"
				canvas.draw_rect(Rect2(x+j,y+i,1,1),Color(fill if inner else edge))

func theme_mark(x,y):
	var theme: String = arena.theme if not arena.is_empty() else Rules.group_of(stage_index)
	var element: int = {"lava":1, "pond":2, "elec":3}.get(theme,0)
	if not element:
		star(x,y,"ffca52","ffe992")
		return
	var tile=preload("res://domino_skin.gd").GLYPHS[element]
	var colors = [[],["f14f25","ff9125","fff29a"],["267ddd","4de5ff","eeffff"],["df8115","ffda38","fffad8"]][element]
	for i in 11:
		for j in 11:
			var symbol=tile[i][j]
			if symbol!=".":box(x+j,y+i,1,1,colors["#o*".find(symbol)])

func plaque_left() -> int:
	# 안전 여백을 제외한 폭을 기준으로 처음 손패가 들어갈 공간을 확보한다.
	# 남은 개수가 달라져도 판 번호와 명패는 움직이지 않는다.
	var room := int(size.x) - 8 - initial_kinds * 44
	if initial_kinds <= 3 and room >= 332: return 148
	if initial_kinds <= 5 and room >= 240: return 240
	return 272

func plaque():
	var left=plaque_left()
	var w=300-left
	var y=5
	bevel(left,y,w,27,D)
	bevel(left+1,y+1,w-2,24,"a1653f")
	bevel(left+2,y+2,w-4,22,"3a202a")
	box(left+4,y+1,w-8,1,"e4ab66")
	if left<=240:
		theme_mark(left+9,y+7)
	if not arena.is_empty():
		if left==148:   # 사용자가 지은 이름: 번역하지 않고 칸에 맞춰 자름
			draw_string(font,Vector2(left+24,y+17),arena.title,HORIZONTAL_ALIGNMENT_CENTER,122,11,Color("fff0d4"))
		return
	if left==148:
		var title=Rules.LEVELS[stage_index].n
		txt((left+22+270)*.5,y+17,title,"fff0d4")
	if left<=240:
		box(270,y+4,1,18,"a06139")
	bevel(274,y+3,23,19,"793727",1)
	box(275,y+3,21,1,"af5530")
	var n=str(stage_index+1)
	txt(285.5,y+17,n,"ffe381")

func draw_stage():
	if arena.has("cost"): return draw_total()
	var over := placed > goal_count
	plaque()
	var x=303
	var y=5
	bevel(x,y,78,26,"9d603f")
	bevel(x,y,78,25,D)
	bevel(x+1,y+1,76,23,"53232a" if over else "35202a")
	if arena.is_empty():
		star(x+6,y+7,"35202a" if not over else "773c42","ffe07b" if not over else "ff8875")
	else:
		bevel(x+8,y+5,9,15,"f2dbab",1)
		box(x+11,y+8,3,3,D)
		box(x+9,y+12,7,1,D)
	# 한 자리에서 두 자리로 넘어가도 별과 화살표 사이에서 각 숫자의 중심을 유지한다.
	var ink := "ff9b81" if over else G
	txt(x+28,y+17,str(placed),ink)
	txt(x+41,y+17,"/",ink)
	txt(x+54,y+17,str(goal_count),ink)
	if not arena.is_empty(): return   # 눌러서 볼 별 조건이 없으니 화살표도 없음
	box(x+66,y+12,5,1,"d19c68")
	box(x+67,y+11,3,1,"d19c68")
	box(x+68,y+10,1,1,"d19c68")

# 주간 대결: 놓은 도미노 값의 합 / 컴퓨터 기록 (처음 깰 때까지는 합만)
func draw_total():
	plaque()
	bevel(303,5,78,26,"9d603f")
	bevel(303,5,78,25,D)
	bevel(304,6,76,23,"35202a")
	if goal_count == 0:
		txt(342,22,str(placed),G,12)
		return
	var ink := "ff9b81" if placed > goal_count else G
	txt(321,22,str(placed),ink)
	txt(342,22,"/",ink)
	txt(363,22,str(goal_count),ink)

const MedalArt = preload("res://menu_art.gd")

func draw_details() -> void:
	var w := 222
	var x := clampf(position.x + goal.position.x + goal.size.x/2 - w/2., 4, details.size.x-w-4)
	var pos := Vector2(x,details.size.y-149).round()
	details.draw_rect(Rect2(Vector2.ZERO,details.size),Color("12101f80"))
	details.draw_set_transform(pos)
	MedalArt.rect(details,0,0,w,106,D)
	MedalArt.rect(details,1,1,w-2,102,"ac623a")
	MedalArt.rect(details,2,2,w-4,100,"46242a")
	MedalArt.rect(details,3,3,w-6,1,"ffcf72")
	for pin in [11,w-12]: MedalArt.rivet(details,pin,13)
	details.draw_string(font,Vector2(0,18),tr("별 획득 조건"),HORIZONTAL_ALIGNMENT_CENTER,w,12,Color(G))
	MedalArt.medals(details,font,self,pos+Vector2(4,23),w-8)

var beat := 1.
var flash: Tween
func pulse(value):
	beat = value
	if beat >= 1.: goal_glint = false
	queue_redraw()

func stone(px,py,angle,paint,spot):
	# 픽셀 격자에 맞춰 회전한 패를 그린다.
	var axis := Vector2(sin(angle),-cos(angle))
	var across := Vector2(cos(angle),sin(angle))
	for j in range(-17,4):
		for i in range(-4,20):
			var v := Vector2(i,j)
			var h := v.dot(axis)
			var a := absf(v.dot(across))
			if h >= 0 and h <= 15 and a <= 2.8 and (a < 2.2 or (h>.7 and h<14.4)):
				box(px+i,py+j,1,1,spot if (absf(h-11.5)<1.45 and a<1.2) else paint)

func draw_push_symbol(x,y,ready,face,lit):
	var text_x = x+58
	var ink = face if ready else "ffdda3"
	if ready:
		stone(x+28,y+23,.08,ink,lit)
		stone(x+18,y+23,.04+.26*smoothstep(.19,.50,beat),ink,lit)
		stone(x+8,y+23,.05+.52*smoothstep(.02,.28,beat),ink,lit)
	else:
		# 금색 시작 칸 위에 놓을 도미노 한 개
		bevel(x+10,y+16,22,9,"d78d47",2)
		bevel(x+11,y+17,20,7,"301b2b",1)
		for dx in [13,26]:
			box(x+dx,y+19,2,2,"ffbd4c")
		bevel(x+15,y+5,12,16,"2b1620",2)
		bevel(x+16,y+6,10,14,"ad6844",1)
		bevel(x+16,y+6,8,13,ink,1)
		box(x+19,y+8,2,2,"4a2531")
		box(x+16,y+12,8,1,"985036")
		box(x+19,y+15,2,2,"4a2531")
	box(x+36,y+8,1,16,"c4852b" if ready else "49202a")
	box(x+37,y+8,1,16,"ffed92" if ready else "9b5d3f")
	txt(text_x+1,y+24,"밀기","ffeb94" if ready else "361b24",17)
	txt(text_x+1,y+23,"밀기",ink,17)
	if ready and beat<1.:
		if goal_glint:
			# 두 줄의 빛이 테두리를 따라 양 끝에서 교차한다.
			for j in 4:
				var u := clampf(beat*1.24-j*.055,0.,1.)
				var dx := roundi(76*u)
				var color := "fffde4" if j==0 else "ffef96"
				if u>0 and u<1:
					box(x+4+dx,y+1,5,2,color)
					box(x+79-dx,y+27,5,2,color)
			var gleam := roundi(10*sin(beat*PI))
			for edge in [x+2,x+84]:
				box(edge,y+15-gleam,2,gleam*2,"fff0a0")
		var sx = x+6+roundi(75*beat)
		var r = roundi(4*sin(beat*PI))
		box(sx-r,y+4,2*r+1,1,"fffde4")
		box(sx,y+4-r,1,2*r+1,"fffde4")
