extends Control
const Passive = preload("res://relic_rules.gd")

var game
var picked := -1
var flight := -1.0
var age := -1.0
var origin := Vector2.ZERO
var keys := []
var buttons := []
var close := Button.new()
var active := ""
var text := ""
var notices := []
var spacing := 30
var top := 37
var bottom := 232
var landing := -1

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in Passive.LIMIT:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.modulate.a = 0
		b.hide()
		b.pressed.connect(func(): picked = i if picked != i else -1)
		buttons.append(b)
		add_child(b)
	close.modulate.a = 0
	close.focus_mode = FOCUS_NONE
	close.accessibility_name = "유물 설명 닫기"
	close.pressed.connect(dismiss)
	close.hide()
	add_child(close)

func dismiss() -> bool:
	if picked == -1: return false
	picked = -1
	close.hide()
	return true

func acquire(key, from):
	dismiss()
	landing = game.relics.keys().find(key)
	origin = from
	flight = 0
	notices.clear()
	age = -1

func notify_effect(key, message):
	if active == key and age >= 0 and age < 16: return
	active = key
	text = message
	age = 0.0

func show_result(result):
	notices.clear()
	age = -1
	for k in result.bonus:
		notices.append([k,tr("코인 +%d") % result.bonus[k]])
	if result.pearl: notices.append(["pearl","체력 +1"])
	if result.shield: notices.append(["shield","피해 -1"])
	if result.revive: notices.append(["feather","부활"])
	if not result.special.is_empty(): notices.append(["twin","특수 회수"])

func reset():
	dismiss()
	age = -1
	flight = -1
	notices.clear()

func _process(delta):
	var enabled = game.mode == "challenge" and not game.title.visible and not game.relics.is_empty()
	if not enabled or game.modal.visible or game.side_open or game.help.visible:
		reset()
		hide()
		return
	show()
	var vp := get_viewport_rect().size
	var new_keys = game.relics.keys()
	if keys != new_keys:
		dismiss()
		keys = new_keys
	# 메뉴 버튼과 도전 별 칸(시험용 정답 버튼까지) 바로 아래에서 시작해 서로 겹치지 않게 함
	top = 5 + ceili(game.hud.get_combined_minimum_size().y)
	bottom = int(vp.y) - game.DOCK_H
	spacing = mini(30, floori(float(bottom-top)/Passive.LIMIT))
	var placing = game.phase == "place" and game.dock_t > 0.9 and game.cam_man == null
	if not placing:
		dismiss()
		if game.phase != "place": flight = -1
	if game.phase != "result": notices.clear()
	if age >= 0 and not game.paused:
		var previous := age
		age += delta*30
		# 앞선 유물 알림을 기다린 뒤 방패가 실제로 표시된 시점에 맞춘다.
		if active == "shield" and previous < 5 and age >= 5:
			game.sfx.play("shield")
		if age >= 34: age = -1
	if age < 0 and not notices.is_empty():
		var item = notices.pop_front()
		notify_effect(item[0],item[1])
	if flight >= 0 and placing:
		flight += delta*30
		if flight >= 40: flight = -1
	for i in buttons.size():
		var b: Button = buttons[i]
		b.visible = placing and i < keys.size() and (i != landing or flight < 0 or flight >= 24)
		if b.visible:
			b.position = Vector2(2,top+i*spacing)
			b.size = Vector2(34,spacing)
			b.accessibility_name = Passive.info(keys[i]).n
	close.visible = picked >= 0
	close.position = Vector2(0,bottom)
	close.size = Vector2(minf(bar_width(),vp.x-100),game.DOCK_H)
	queue_redraw()

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func shine(p,c):
	box(p.x-2,p.y,5,1,c)
	box(p.x,p.y-2,1,5,c)

func label(x,y,s,c):
	s=tr(s)
	draw_string(game.font_bold,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(c))

# 설명 줄 폭: 기본 219, 글이 길면(영어) 글에 맞춰 넓힘
func bar_width() -> float:
	if picked < 0 or picked >= keys.size(): return 219.0
	var effect: String = tr(game.RELIC_EFFECT[keys[picked]]).replace("\n"," ")
	return maxf(219,39+game.font_bold.get_string_size(effect,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+26)

func plate(x,y,w,h,c):
	box(x,y,w,h,"180f1c")
	box(x+2,y+1,w-4,h-2,"63332c")
	box(x+3,y+3,w-6,h-6,"291927")
	box(x+3,y+1,w-6,1,c)
	box(x+3,y+h-2,w-6,1,"925239")

func icon(key,p,diam,tint=Color.WHITE):
	var rect=Rect2(p.floor()-Vector2.ONE*floor(diam*.5),Vector2.ONE*diam)
	var tex = game.charm(key)
	draw_texture_rect(tex,Rect2(rect.position+Vector2(0,2),rect.size),false,Color(0,0,0,.65))
	draw_texture_rect(tex,rect,false,tint)

func center(i):
	return Vector2(19,top+floori(spacing*0.5)+i*spacing)

func path(t):
	var end = center(landing)
	return origin.bezier_interpolate(origin+Vector2(-42,-42),Vector2(26,minf(72,end.y)),end,clampf(t,0,1))

func _draw():
	if age >= 0:
		var y := 12 if game.anim else (top if game.phase == "place" else 40)
		draw_set_transform(Vector2(0,y))
		plate(8,0,116,29,"ff9a41")
		icon(active,Vector2(24,14),19)
		label(40,19,text,"ffdd80")
		for i in 10:
			box(12+(i*37)%101,2-fmod(age+i*9,18)*.6,2,2,"ffd75e" if i%2 else "ff8639")
		draw_set_transform(Vector2.ZERO)
		if game.anim: return
	for i in keys.size():
		if not buttons[i].visible or (age>=0 and i==0): continue
		var p = center(i)
		var spent := Passive.spent(game.run,keys[i],game.lap())
		icon(keys[i],p,21,Color(.55,.52,.58) if spent else Color.WHITE)
		if spent: box(14,p.y+10,11,1,"a69194")
		if picked==i:
			for a in [-1,1]:
				for b in [-1,1]:
					box(19+a*12-(4 if a>0 else 0),p.y+b*12,5,1,"ffda71")
					box(19+a*12,p.y+b*12-(4 if b>0 else 0),1,5,"ffda71")
	if picked>=0 and picked<keys.size():
		var key=keys[picked]
		var status=""
		if key in ["book","hourglass"]:
			var n := Passive.turns_left(game.run,key)
			status = tr(" · %d판 후") % n if n else tr(" · 무료" if Passive.ready(game.run,key) else " · 사용함")
		elif Passive.spent(game.run,key,game.lap()):
			status = tr(" · 사용함")
		plate(0,bottom,close.size.x,38,"f6b962")
		icon(key,Vector2(19,bottom+18),23)
		label(39,bottom+15,tr(Passive.info(key).n)+status,"ffb164")
		label(39,bottom+30,tr(game.RELIC_EFFECT[key]).replace("\n"," "),"fff3da")
		label(close.size.x-19,bottom+23,"×","e0aa7f")
	if flight<0 or landing<0 or landing>=keys.size() or game.cam_man!=null: return
	if flight<24:
		for j in range(14,0,-1):
			if flight*2<j:continue
			var a=path((flight-j*.5)/24.0)
			var s=1+floor((14-j)/4.)
			box(a.x,a.y,s,s,"ffb543" if j<7 else "fc7436")
			if j%3==0:shine(a+Vector2(sin(j)*7,cos(j)*7),"ffe48c")
		var pos=path(flight/24.0)
		icon(keys[landing],pos,30 if flight<15 else 25)
		shine(pos+Vector2(13,-11),"fff7bf")
	else:
		var u=(flight-24)/16.0
		for j in 10:
			var p=center(landing)+Vector2.from_angle(TAU*j/10)*(10+u*14)
			if u<.6:shine(p,"ffdb61")
			else:box(p.x,p.y,1,1,"ffb349")
		icon(keys[landing],center(landing),25 if u<.24 else 21)
