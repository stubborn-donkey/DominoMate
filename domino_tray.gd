extends Control

signal selected(key: String)
const MAX_SLOTS := 6
const ARROW := 23
var font: Font
var chips: GridContainer
var push: Button
var prev: Button
var next: Button
var cells: Array[Button] = []
var items: Array = []
var first := 0
var count := 0
var current := ""
var stage := true
var goal_count := 0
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
	if stage:
		goal.tooltip_text = "%d. %s · 배치 %d개 / 목표 %d개 이하" % [stage_index+1, Rules.LEVELS[stage_index].n, placed, goal_count]
	chips.visible = not stage
	layout(changed)

func layout(reveal := true) -> void:
	if not push or size.x < 1: return
	var w := int(size.x)
	goal.position = Vector2(w-178,0)
	goal.size = Vector2(80,38)
	details.size = get_viewport_rect().size
	details.position = Vector2(0,38-details.size.y)
	push.position = Vector2(w-96,0)
	push.size = Vector2(90,38)
	chips.size = chips.get_combined_minimum_size()
	chips.position = Vector2(w-99-chips.size.x,round((38-chips.size.y)/2))
	var available := w-217 if stage else int(chips.position.x)-12
	var capacity := MAX_SLOTS if stage else MAX_SLOTS-1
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

func update_push(value: bool) -> void:
	if can_push != value:
		can_push = value
		queue_redraw()

const INK="160f1c"
const TINT={"":"ffdb85","fire":"ff763c","water":"4ddfff","elec":"ffdc35"}
func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))
func bevel(x,y,w,h,c,b=2):
	box(x+b,y,w-2*b,h,c)
	box(x,y+b,w,h-2*b,c)
func txt(x,y,s,c,sz=11):
	var w=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(font,Vector2(round(x-w/2),y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color(c))
func draw_piece(p,x,y):
	var e=["","fire","water","elec"].find(p.el)
	var c=["efdfb3","ff6332","329eff","ffcd32"][e]
	var side=["997655","aa271c","144794","b36618"][e]
	var shine=["fff8e2","ffac50","83edff","ffed87"][e]
	var ink="1c1324"
	var fork=p.k=="split"
	var long=p.k=="big"
	var w=14 if long else 18
	var h=28 if long else 23
	var l=x-w/2
	var top=y-h
	if fork:
		for style in [0,1,2]:
			var b=1 if style==0 else 0
			var dx=2 if style==1 else 0
			var dy=-2 if style==1 else 0
			var paint=[ink,side,c][style]
			bevel(x-6-b+dx,y-14-b+dy,13+b*2,14+2*b,paint,1)
			for s in [-1,1]:
				for j in 10:
					box(x+s*j-4-b+dx,y-14-j-int(j*.33)-b+dy,8+2*b,8+2*b,paint)
		for s in [-1,1]:
			box(x+s*9-4,y-28,8,2,shine)
			box(x+s*9-2,y-25,4,4,ink)
	else:
		bevel(l-1,top-3,w+5,h+4,ink)
		bevel(l+2,top-2,w+1,h,side,1)
		bevel(l,top-2,w+2,4,shine,1)
		bevel(l,top,w,h,c,1)
		box(l,top+1,1,h-2,shine)
		for j in (2 if long else 1):
			var px=x-2+(j*5-2 if long else 0)
			var py=top+2+((1-j)*4 if long else 0)
			box(px,py,4,4,ink)
		box(l+2,y-14,w-4,1,ink)
	if e:
		var glyph=preload("res://domino_skin.gd").GLYPHS[e]
		for i in 11:
			for j in 11:
				var k=glyph[i][j]
				if k!=".":
					box(x-5+j,y-12+i,1,1,ink if k=="#" else ("fffadc" if k=="*" else ["","ff961f","5affff","ffec34"][e]))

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
		var bx=x+sw-8
		var extra=6 if s.n>=10 else 0
		bevel(bx-8-extra,18,17+extra,17,INK)
		bevel(bx-7-extra,19,15+extra,15,color if on else "996449")
		bevel(bx-6-extra,20,13+extra,13,"281925",1)
		txt(bx-extra/2,32,str(s.n),"fff3cc",9 if extra else 11)
	if stage:
		draw_set_transform(Vector2(w-480,0))
		draw_stage()
		draw_set_transform(Vector2.ZERO)
	var x=round(push.position.x)+1
	var dy=3 if push.button_pressed else 0
	var ready=can_push
	bevel(x,1,88,35,INK,3)
	bevel(x+2,3,84,31,"7e3720",2)
	bevel(x+2,2+dy,84,28,"bd6324",2)
	bevel(x+2,2+dy,84,26,"ffe495" if ready else "ecc07a",2)
	bevel(x+3,4+dy,82,24,"ffbd37" if ready else "de9041",2)
	box(x+4,5+dy,80,9,"ffcf51" if ready else "eda74c")
	box(x+5,3+dy,78,1,"fff7c7")
	box(x+5,27+dy,78,1,"ed8623" if ready else "b65b2e")
	for i in [x+6,x+79]:
		box(i,14+dy,3,3,"9b4b25")
		box(i,14+dy,2,1,"fff2ad")
	txt(x+44,26+dy,"PUSH","ffdf81",20)
	txt(x+44,25+dy,"PUSH","481f21",20)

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
	var theme := Rules.group_of(stage_index)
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
	return 148 if initial_kinds<=3 else (240 if initial_kinds<=5 else 272)

func plaque():
	var left=plaque_left()
	var w=300-left
	var y=5
	bevel(left,y,w,27,D)
	bevel(left+1,y+1,w-2,24,"a1653f")
	bevel(left+2,y+2,w-4,22,"3a202a")
	box(left+4,y+1,w-8,1,"e4ab66")
	if initial_kinds<=5:
		theme_mark(left+9,y+7)
	if initial_kinds<=3:
		var title=Rules.LEVELS[stage_index].n
		txt((left+22+270)*.5,y+17,title,"fff0d4")
	if initial_kinds<=5:
		box(270,y+4,1,18,"a06139")
	bevel(274,y+3,23,19,"793727",1)
	box(275,y+3,21,1,"af5530")
	var n=str(stage_index+1)
	txt(285.5,y+17,n,"ffe381")

func draw_stage():
	var over := placed > goal_count
	plaque()
	var x=303
	var y=5
	bevel(x,y,78,26,"9d603f")
	bevel(x,y,78,25,D)
	bevel(x+1,y+1,76,23,"53232a" if over else "35202a")
	star(x+6,y+7,"35202a" if not over else "773c42","ffe07b" if not over else "ff8875")
	var label="%d / %d"%[placed,goal_count]
	txt(x+41,y+17,label,"ff9b81" if over else G)
	box(x+66,y+12,5,1,"d19c68")
	box(x+67,y+11,3,1,"d19c68")
	box(x+68,y+10,1,1,"d19c68")

func draw_details() -> void:
	var pos := details.size - Vector2(278,142)
	details.draw_rect(Rect2(Vector2.ZERO,details.size),Color("12101f80"))
	details.draw_set_transform(pos)
	details.draw_rect(Rect2(0,0,179,101),Color(D))
	details.draw_rect(Rect2(1,1,177,98),Color("ab6942"))
	details.draw_rect(Rect2(2,2,175,96),Color("2c1c27"))
	details.draw_rect(Rect2(4,4,171,21),Color("58302e"))
	details.draw_string(font,Vector2(14,19),"별 획득 조건",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(G))
	details.draw_string(font,Vector2(156,19),"×",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff0d4"))
	var texts := ["적 모두 쓰러뜨리기","실패 없이 첫 클리어","도미노 %d개 이하로 클리어"%goal_count]
	if failed and not (earned & 2): texts[1] = "첫 도전 실패 · 획득 불가"
	for i in 3:
		var y := 33+i*22
		var done := (earned & (1<<i)) != 0
		var warn := not done and ((i==2 and placed>goal_count) or (i==1 and failed))
		star(14,y,G if done else "382331",G if done else "ba9575",details)
		details.draw_string(font,Vector2(32,y+10),texts[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("ff9681" if warn else "fff0d4"))
		if i<2:details.draw_rect(Rect2(14,y+16,150,1),Color("55333a"))
