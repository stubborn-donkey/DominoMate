extends "res://popup_panel.gd"

const KING = preload("res://art/title/cascade.png")
var stage_mode: bool
var arena_mode: bool
var daily_mode: bool
var caption_font: Font
var rise := 10
var hint_cost: int

func present(game, key_name: String, rules: Array, first: bool, confirm: Callable) -> void:
	var stage := key_name == "stage"
	arena_mode = key_name == "arena"
	daily_mode = key_name == "daily"
	stage_mode = stage
	hint_cost = game.STAGE_HINT_STARS
	font = game.font_bold
	caption_font = game.caption_font
	heading = "스테이지 모드" if stage else "도전 모드"
	if arena_mode: heading = "메이트 아레나"
	if daily_mode: heading = "위클리 메이트"
	lines = PackedStringArray(rules)
	if key_name == "challenge": lines[2] = tr(lines[2]) % game.COST
	var symbols := ["star","star","star","book"] if stage else ["king","heart","coin2","star_dare"]
	if arena_mode: symbols = ["play","star","book","gear"]
	if daily_mode: symbols = ["flag","star","coin2","trophy"]
	for key in symbols:
		icons.append(game.icon_tex(key))
	custom_minimum_size = Vector2(376,240)
	texture_filter = TEXTURE_FILTER_NEAREST
	var label := "시작하기" if stage else "도전하기"
	if arena_mode: label = "아레나 입장"
	var action: Button = game.menu_btn(label if first else "확인",false,confirm,self)
	action.position = Vector2(112,189)
	action.size = Vector2(152,38)
	buttons.append(action)
	if first:
		var cancel: Button = game.icon_btn("close",game.close_modal,self)
		cancel.position = Vector2(331,5)
		cancel.size = Vector2(36,34)
		cancel.accessibility_name = tr("닫기")
	modulate.a = 0.
	var entry := create_tween().set_parallel()
	entry.tween_property(self,"modulate:a",1.,.14)
	entry.tween_method(lift,10.,0.,.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func lift(offset: float) -> void:
	rise = roundi(offset)
	queue_redraw()

# 네 줄을 한 번만 짚는다. 글자와 버튼은 처음부터 모두 활성화된다.
const BEAT := 1.24
var elapsed := 0.
var row := -1
var beat := 0.

func _process(delta: float) -> void:
	elapsed += delta
	var t := elapsed - .28
	if t < 0.: return
	row = floori(t / BEAT)
	beat = fmod(t, BEAT)
	if row >= lines.size():
		row = -1
		set_process(false)
	queue_redraw()

func draw_guide_king() -> void:
	var y := 45 + rise
	if row < 0:
		draw_texture_rect_region(KING,Rect2(13,y,100,110),Rect2(144,23,50,55))
		return
	# 발판은 고정하고 목 위에서 고개를 끄덕인다. 왕관이 두 프레임 늦게 따라온다.
	var turn := smoothstep(0.,.15,beat)*(1.-smoothstep(1.,BEAT,beat))
	var nod := sin(PI*clampf((beat-.08)/.32,0.,1.))
	var echo := sin(PI*clampf((beat-.5)/.24,0.,1.))
	var dx := roundi(turn*3.)
	var dy := roundi(nod*4.+echo*2.+turn*(row-1))
	var crown := roundi(3.*sin(PI*clampf((beat-.15)/.33,0.,1.)))
	draw_texture_rect_region(KING,Rect2(13,y+66,100,44),Rect2(144,56,50,22))
	draw_texture_rect_region(KING,Rect2(13+dx,y+42+dy,100,26),Rect2(144,44,50,13))
	draw_texture_rect_region(KING,Rect2(13+dx,y+dy+crown,100,44),Rect2(144,23,50,22))
	# 흰 눈을 설명 쪽으로 옮기고 문장 사이에 한 번 깜박인다.
	box(42+dx,y+48+dy,30,6,"070610")
	var h := 2 if beat>.88 and beat<.98 else 6
	for x in [48,64]:
		box(x+dx,y+50+dy+mini(row,2)-h/2,6,h,"fff3cc")

func _draw() -> void:
	Frame.frame(self)
	txt(188,26,heading,"ffe6ae",15)
	var trim := "e4a447" if stage_mode else "c695f2"
	var cloth := "833536" if stage_mode else "573769"
	if arena_mode:
		trim = "86eaca"
		cloth = "21564f"
	if daily_mode:
		trim = "b9a8ff"
		cloth = "3d3478"
	bevel(15,43,346,138,"221824",3)
	box(21,43,84,104,trim)
	box(23,43,80,102,cloth)
	for x in [28,96]: box(x,43,2,96,trim)
	for i in 7:
		box(21+i*6,146+i*2,84-i*12,3,trim)
		box(23+i*6,144+i*2,80-i*12,3,cloth)
	draw_guide_king()
	if arena_mode or daily_mode:
		for i in lines.size():
			var cy := 60 + i * 34
			if i: box(118,cy-17,232,1,"435054" if arena_mode else "453f66")
			if row == i:
				draw_rect(Rect2(112,cy-16,244,32),Color(trim,0.13))
				box(112,cy-13,2,26,trim)
			bevel(118,cy-9,18,18,"2f2a4d" if daily_mode else ("70bca9" if i==1 else "263b3a"),2)
			draw_texture(icons[i],(Vector2(127,cy)-icons[i].get_size()*.5).floor())
			draw_string(caption_font,Vector2(142,cy+4),tr(lines[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff0cd"))
		return
	if stage_mode: txt(63,174,"다시 하기 무료",trim,11)
	var centers := [57,84,111,151] if stage_mode else [56,81,113,155]
	for i in lines.size():
		var y: int = centers[i]
		if i:
			var bar: int = [0,70,97,125][i] if stage_mode else [0,68,93,134][i]
			box(118,bar,232,1,"513342")
		if row == i:
			var start: int = [44,71,98,126][i] if stage_mode else [44,69,94,135][i]
			var end: int = [70,97,125,179][i] if stage_mode else [68,93,134,179][i]
			var alpha := smoothstep(0.,.1,beat)*(1.-smoothstep(1.,BEAT,beat))
			draw_rect(Rect2(112,start,244,end-start),Color(trim,alpha*.14))
			for step in 4:
				draw_rect(Rect2(106+step+roundi(2*sin(beat*5)),y-3+step,1,7-step*2),Color(trim,alpha))
		var icon := icons[i]
		if not stage_mode and i==0:
			bevel(116,y-10,20,20,"c7aa87",3)
		draw_texture(icon,(Vector2(126,y)-icon.get_size()*.5).floor())
		var sub := ""
		if stage_mode and i==3:
			sub = tr("두 번째부터 도전 별 %d개씩 사용") % hint_cost
		elif not stage_mode and i==2:
			sub = tr("도미노 꾸러미 · 체력 회복 · 유물")
		elif not stage_mode and i==3:
			sub = tr("도전 별 +1 · 한 도전에서 최대 2개")
		if not sub.is_empty():
			draw_string(font,Vector2(143,y+14),sub,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(trim))
		var line := tr(lines[i])
		var px := 12 if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=210 else 11
		draw_string(font,Vector2(143,y+5 if sub.is_empty() else y-3),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("fff0cd"))
