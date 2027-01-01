# 잠긴 스킨의 진행도. 재화와 저장 데이터는 호출자가 관리한다.
extends "res://domino_icon.gd"

var title: String
var theme_name: String
var boss_name: String
var kill_label: String
var kills: int
var target: int
var stars: Vector2i
var boss: bool
var final_tier: bool
var can_buy: bool
var cost: int
var balance: int
var tint: Color
var star_icon: Texture2D   # 도전 별 그림

func setup(stand, region, count, needed, collected, defeated, wallet, price, can_pay):
	font = stand.font
	title = stand.title
	tint = stand.tint
	theme_name = Rules.TSHORT[region]
	boss_name = Rules.LEVELS[Rules.theme_levels(region)[-1]].n
	var element: String = stand.info.p.el
	kill_label = tr("%s 처치") % tr(Rules.EL[element].n)
	kills = count
	target = needed
	final_tier = stand.info.p.skin == 2
	stars = collected
	boss = defeated
	balance = wallet
	cost = price
	can_buy = can_pay
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# 조건을 충족해도 해금을 확정하기 전에는 잠금 아이콘만 보여 준다.
	var lock = stand.lock
	lock.pivot_offset = Vector2(68,65)
	lock.scale = Vector2(1.25,1.25)
	lock.position = Vector2(-24,-30)

func line_at(y, label, current, limit, color):
	var done = current >= limit
	var ink = Color("a8edbc") if done else Color("fff1d4")
	draw_string(font,Vector2(11,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f1dfce"))
	draw_string(font,Vector2(69,y),"%d/%d" % [mini(current,limit),limit],HORIZONTAL_ALIGNMENT_RIGHT,56,11,ink)
	box(11,y+4,114,5,"100c18")
	box(12,y+5,112,3,"514250")
	box(12,y+5,round(112.*minf(float(current)/limit,1.)),3,"89e4aa" if done else color)

# 영어 번역 끝의 ★ 는 글자 대신 보라색이 든 도전 별 그림으로 그린다 (스테이지 별과 구분)
func star_txt(x, y, text: String, color, px):
	if not text.ends_with("★"):
		return txt(x,y,text,color,px)
	text = text.trim_suffix("★")
	txt(x-7,y,text,color,px)
	var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_texture(star_icon,Vector2(roundi(x-7+w/2.),y-11))

func _draw():
	box(3,68,130,103,"211925")
	box(4,67,128,1,"835c42")
	txt(94,40,title,"fff2d6",12)
	if not final_tier:
		line_at(103,kill_label,kills,target,tint)
		txt(68,153,tr("%d마리 남음") % (target-kills),"ffe3ab",12)
		return
	line_at(83,kill_label,kills,target,tint)
	line_at(106,tr("%s 별") % tr(theme_name),stars.x,stars.y,"ffca48")
	draw_string(font,Vector2(11,131),tr(boss_name),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f1dfce"))
	draw_string(font,Vector2(69,131),tr("처치 완료" if boss else "미처치"),HORIZONTAL_ALIGNMENT_RIGHT,56,11,Color("99edad" if boss else "ffb58c"))
	if can_buy:
		bevel(9,141,118,25,"ffc356",2)
		box(11,141,114,2,"ffed9d")
		star_txt(68,157,tr("도전 별 %d개로 해금") % cost,"341b17",11)
	else:
		var message := ""
		if kills < target: message = tr("%d마리 남음") % (target-kills)
		elif not boss: message = "보스 처치 필요"
		elif cost > balance: message = tr("도전 별 %d개 부족") % (cost-balance)
		else: message = "별 수집 완료"
		box(11,140,114,1,"51384a")
		star_txt(68,157,tr(message),"e1c4ff" if boss and kills>=target else "ffe3ab",12)
