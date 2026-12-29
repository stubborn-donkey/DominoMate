extends "res://result_art.gd"

const Score = preload("res://challenge_score.gd")
const HEART_HEAL_START := 0.26
const HEART_BREAK_START := 0.85
const HEART_STEP := 0.075
const HEART_BREAK_DURATION := 0.33
var g
var outcome: Dictionary
var clear: bool
var final_hp: int
var points: int
var note: String
var star_won := false
var t := 0.0
var last_gain := 0
var paid := false   # 전멸이면 재도전이 없으니 바로 합산. 아니면 다음으로 넘어갈 때 받으므로 지갑은 그대로 보여 줌

func setup_round(game, settlement: Dictionary) -> void:
	g = game
	outcome = settlement
	texture_filter = TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(W,H)
	var count: int = g.map.enemies.size()
	clear = g.kills == count
	var boss_alive: bool = g.boss_survived()
	var heal: int = g.boss_heal(outcome.hp)
	final_hp = maxi(0, outcome.hp + heal)
	var fallen: int = g.map.doms.filter(func(d): return d.get("fell",false)).size()
	points = Score.board_gain(g.run,g.stage,g.kills,count,fallen,boss_alive,outcome.hp,g.is_boss())
	var action := "다음 스테이지"
	if final_hp == 0:
		action = "도전 종료"
	elif boss_alive:
		action = "같은 판 계속"
	result = {game=g,earned=0,failed=false,caption="STAGE %d"%g.stage,heading="체크메이트" if clear else ""}
	if not clear:
		load_portraits()
	paid = clear
	if clear:
		var effects := PackedStringArray()
		if outcome.pearl: effects.append(tr("진주"))
		if heal: effects.append(tr("회복 +%d") %heal)
		if not outcome.special.is_empty(): effects.append(tr("특수 회수"))
		note = " · ".join(effects) if not effects.is_empty() else "전멸 보너스 2코인"
	star_won = g.wins_challenge_star()
	if star_won:
		note = tr("도전 별 +1  ·  보유 %d개") % (g.challenge_stars + 1)
	var retryable: bool = not clear and g.can_retry()
	add_action(action,17,175,89 if retryable else 178,false,accept_round)
	if retryable:
		var cost: int = g.retry_price()
		var retry = add_action("무료 재도전" if cost==0 else "재도전       ",107,175,88,true,retry_round)
		retry.set_meta("action_sfx", true)
		if cost:
			retry.accessibility_name = tr("재도전 코인 %d") %cost
			retry.draw.connect(func():
				retry.draw_texture(g.icon_tex("coin2"),Vector2(52,11))
				retry.draw_string(g.font,Vector2(68,22),str(cost),HORIZONTAL_ALIGNMENT_LEFT,16,12,Color("ffe69c")))
	add_action("판 보기",17,214,87,true,inspect_board)
	add_action("다시보기",107,214,88,true,g.replay)
	g.sfx.play("ting" if clear else "box_thud",-5.0)

func add_action(text:String,x:int,y:int,w:int,wood:bool,cb:Callable) -> Button:
	var btn: Button = g.menu_btn(text,wood,cb,self)
	btn.position = Vector2(x,y)
	btn.size = Vector2(w,35)
	return btn

func accept_round():
	g.res_panel.hide()
	g.settle(outcome)

func retry_round():
	g.res_panel.hide()
	g.retry_kept()

func inspect_board():
	g.res_hidden = true

func _process(dt):
	if not is_visible_in_tree(): return
	var previous := t
	t += dt
	# 여러 하트가 연달아 바뀌어도 첫 변화에만 소리를 낸다.
	if final_hp < g.hp and previous < HEART_BREAK_START and t >= HEART_BREAK_START:
		g.sfx.play("heart_break")
	elif final_hp > g.hp and previous < HEART_HEAL_START and t >= HEART_HEAL_START:
		g.sfx.play("heart_heal")
	var gain := roundi(outcome.gain*smoothstep(.35,.85,t))
	if paid and gain != last_gain:
		g.sfx.play("coin",-10.0,1.0+.2*t)
		last_gain = gain
	queue_redraw()
	var last_break := HEART_BREAK_START + maxi(0, g.hp - final_hp - 1) * HEART_STEP
	if t >= maxf(1.5, last_break + HEART_BREAK_DURATION):
		set_process(false)

func _draw():
	frame(t+LAND-.5 if clear else t,clear)
	if clear:
		box(24,76,164,60,"1b1323da")
		label(tr("처치  %d / %d") %[g.kills,g.map.enemies.size()],90,12,"ffedcb")
		draw_health(96)
		label(note,129,12,"ffdb84")
	else:
		box(24,49,164,41,"1b132359")
		box(24,90,164,46,"1b1323ed")
		remaining(t,88,48,1.45)
		if star_won:   # 졸개가 남았어도 보스를 잡아 별을 받은 경우
			# 영어로는 글이 칸보다 길어서 "도전 별" 자리는 그림으로 보여 준다
			var text := tr("남은 기물 %d개") %standing.size()
			var x := 106-roundi((g.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+42)/2.)
			draw_string(g.font,Vector2(x,106),text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffdb84"))
			x += roundi(g.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)+10
			draw_texture(g.icon_tex("star_dare"),Vector2(x,95))
			draw_string(g.font,Vector2(x+16,106),"+1",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffdb84"))
		else:
			label(tr("남은 기물 %d개") %standing.size(),106,14,"ffedcb")
		draw_health(114)
	var divider := 106
	var coin = g.icon_tex("coin2")
	draw_texture(coin,Vector2(26,148))
	var wallet := str(g.coins+last_gain)
	draw_string(g.font,Vector2(42,159),wallet,HORIZONTAL_ALIGNMENT_LEFT,32,14,Color("ffda70"))
	if outcome.gain:
		var offset: int = g.font.get_string_size(wallet,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var gain_text := tr("다음 +%d") if not paid and final_hp > 0 else "(+%d)"
		gain_text = gain_text%outcome.gain
		# 코인이 두 자리면 글이 길어지므로 가운데 줄을 오른쪽으로 민다
		divider = maxi(divider,49+offset+roundi(g.font.get_string_size(gain_text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x))
		draw_string(g.font,Vector2(45+offset,159),gain_text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("e0bd91") if paid else Color("a99bb3"))
	box(divider,144,1,20,"694e53")
	var score := tr("+%d점") %points
	var room := 186-divider-3
	var px := 14 if g.font.get_string_size(score,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x <= room else 12
	draw_string(g.font,Vector2(divider+3,159),score,HORIZONTAL_ALIGNMENT_CENTER,room,px,Color("86eed6"))
	for i in mini(4,outcome.gain) if paid else 0:
		var u := (t-.18-i*.075)/.39
		if u>0 and u<1:
			draw_texture(coin,Vector2(42-16*u,99+49*u-19*sin(PI*u)).round())

func draw_health(y:int):
	var heart = g.icon_x("heart",2)
	var spacing := mini(24,floori(148.0/g.max_hp))
	for i in g.max_hp:
		var p := Vector2(roundf(97+(i-(g.max_hp-1)*.5)*spacing),y)
		# 코인 합산이 끝난 뒤 오른쪽 하트부터 깨진다. 회복 시점은 유지한다.
		var age: float = t - HEART_HEAL_START - abs(i-g.hp)*HEART_STEP
		if final_hp < g.hp:
			age = t - HEART_BREAK_START - (g.hp-1-i)*HEART_STEP
		if i < (g.hp if age<0 else final_hp):
			draw_texture(heart,p)
		else:
			draw_texture(heart,p,Color(.37,.32,.44,.65) if clear else Color(.57,.52,.69,.82))
		if i>=final_hp and i<g.hp and age>=0 and age<HEART_BREAK_DURATION:
			var u := age/HEART_BREAK_DURATION
			for side in 2:
				var pos := p+Vector2(side*9+(side*2-1)*u*8,15*u*u-5*sin(PI*u)).round()
				draw_texture_rect_region(heart,Rect2(pos,Vector2(9,16)),Rect2(side*9,0,9,16),Color(1,1,1,1-u))
