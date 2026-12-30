extends "res://result_art.gd"

const Score = preload("res://challenge_score.gd")
const HEART_HEAL_START := 0.26
const HEART_BREAK_START := 0.85
const HEART_STEP := 0.075
const HEART_BREAK_DURATION := 0.33
const Rank = preload("res://rank_panel.gd")
const SCORE_START := 0.9      # 코인이 다 들어온 뒤 점수가 오르기 시작
const SCORE_TIME := 0.9
const SCORE_END := SCORE_START + SCORE_TIME
var g
var outcome: Dictionary
const CLEAR_TRIM := 16
var clear: bool
var final_hp: int
var points: int
var total_before: int   # 이번 판 전까지의 점수
var total_after: int
var shown := 0          # 지금 화면에 보이는 점수
var tick_at := 0.0
var note: String
var star_won := false
var t := 0.0
var last_gain := 0
var paid := false   # 전멸이면 재도전이 없으니 바로 합산. 아니면 다음으로 넘어갈 때 받으므로 지갑은 그대로 보여 줌

func setup_round(game, settlement: Dictionary) -> void:
	g = game
	outcome = settlement
	texture_filter = TEXTURE_FILTER_NEAREST
	var count: int = g.map.enemies.size()
	clear = g.kills == count
	custom_minimum_size = Vector2(W,H-CLEAR_TRIM if clear else H)
	var boss_alive: bool = g.boss_survived()
	var heal: int = g.boss_heal(outcome.hp)
	final_hp = maxi(0, outcome.hp + heal)
	var fallen: int = g.map.doms.filter(func(d): return d.get("fell",false)).size()
	points = Score.SHOW * Score.board_gain(g.run,g.stage,g.kills,count,fallen,boss_alive,outcome.hp,g.is_boss())
	var raw: int = Score.SHOW * Score.calculate(g.run,g.stage,0).raw
	total_before = maxi(0,raw)
	total_after = maxi(0,raw+points)
	shown = total_before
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
	# 스테이지 실패 창과 같은 배치. 재도전을 못 하면 넘어가는 버튼 하나만 크게
	if retryable:
		var cost: int = g.retry_price()
		add_retry("이어하기",17,false,cost,true)
		add_retry("처음부터",109,true,cost,false)
		add_action(action,17,217,178,34,true,accept_round)
	else:
		single = true
		add_action(action,17,179 if clear else 187,178,48,false,accept_round)
	g.sfx.play("ting" if clear else "box_thud",-5.0)

func add_action(text:String,x:int,y:int,w:int,h:int,wood:bool,cb:Callable) -> Button:
	var btn: Button = g.menu_btn(text,wood,cb,self)
	btn.position = Vector2(x,y)
	btn.size = Vector2(w,h)
	return btn

# 윗줄에 이름, 아랫줄에 드는 코인. 둘 다 값이 같음
func add_retry(text:String,x:int,wood:bool,cost:int,keep:bool) -> void:
	var btn := add_action("",x,173,86,39,wood,retry_round.bind(keep))
	btn.set_meta("action_sfx",true)
	btn.accessibility_name = tr(text)+(tr(" 코인 %d")%cost if cost else tr(", 무료"))
	btn.draw.connect(func():
		var dy := 3 if btn.button_pressed else 0
		btn.draw_string(g.font_bold,Vector2(0,16+dy),tr(text),HORIZONTAL_ALIGNMENT_CENTER,86,12,Color("faf0ce" if wood else "301a0b"))
		if cost == 0:
			btn.draw_string(g.font_bold,Vector2(0,30+dy),tr("무료"),HORIZONTAL_ALIGNMENT_CENTER,86,11,Color("8ffadc" if wood else "1c5a45"))
			return
		btn.draw_texture(g.icon_tex("coin2"),Vector2(31,19+dy))
		btn.draw_string(g.font_bold,Vector2(47,30+dy),str(cost),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffe69c" if wood else "301a0b")))

func accept_round():
	g.res_panel.hide()
	g.settle(outcome)

func retry_round(keep := true):
	g.res_panel.hide()
	if keep: g.retry_kept()
	else: g.retry()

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
	count_score(previous)
	queue_redraw()
	var last_break := HEART_BREAK_START + maxi(0, g.hp - final_hp - 1) * HEART_STEP
	if t >= maxf(SCORE_END + .5, last_break + HEART_BREAK_DURATION):
		set_process(false)

# 점수가 빠르게 오르다 끝에서 느려지며 멈춘다. 오르는 동안 점점 높아지는 소리
func count_score(previous: float) -> void:
	if points <= 0: return
	var u := clampf((t-SCORE_START)/SCORE_TIME,0,1)
	shown = roundi(lerpf(total_before,total_after,1-pow(1-u,3)))
	if u > 0 and u < .85 and t >= tick_at:
		g.sfx.play("coin",-17.0,1.1+.6*u)
		tick_at = t+.07
	if previous < SCORE_END and t >= SCORE_END:
		g.sfx.play("ting",-9.0,1.2)
		g.buzz(20,.4)

func _draw():
	frame(t+LAND-.5 if clear else t,clear,CLEAR_TRIM if clear else 0)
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
	# 코인 그림과 숫자를 한 덩어리로 칸 가운데에 두고, 받은 코인은 숫자 오른쪽 끝에 맞춰 바로 위에 붙임
	var coin = g.icon_tex("coin2")
	var final_width: int = ceili(g.font.get_string_size(str(g.coins+(outcome.gain if paid else 0)),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)
	var left := 65-roundi((16+final_width)/2.)
	var right := left+16+final_width
	draw_texture(coin,Vector2(left,153))
	draw_string(g.font,Vector2(24,166),str(g.coins+last_gain),HORIZONTAL_ALIGNMENT_RIGHT,right-24,18,Color("ffda70"))
	if outcome.gain:
		var gain_text := tr("다음 +%d") if not paid and final_hp > 0 else "+%d"
		small_gain(20,right,gain_text%outcome.gain,"b39c74" if paid else "8f8199")
	box(106,144,1,22,"694e53")
	draw_score(109,77)
	for i in mini(4,outcome.gain) if paid else 0:
		var u := (t-.18-i*.075)/.39
		if u>0 and u<1:
			draw_texture(coin,Vector2(left+16-16*u,99+54*u-19*sin(PI*u)).round())

# 이번 판에서 얻은 코인·점수: 칸 오른쪽 위에 작게
func small_gain(left: int, right: int, text: String, col: String) -> void:
	draw_string(g.font,Vector2(left,149),text,HORIZONTAL_ALIGNMENT_RIGHT,right-left,8,Color(col))

# 가운데: 올라가는 총점. 이번 판에서 얻은 점수는 눈에 덜 띄게 칸 오른쪽 위에 작게
func draw_score(x: int, room: int) -> void:
	small_gain(x,190,tr("+%d점") %points,"7faea3")
	var text := Rank.comma(shown)
	var age := t-SCORE_END
	var landed := points > 0 and age >= 0 and age < .3
	var up := roundi(3*sin(PI*age/.3)) if landed else 0
	draw_string(g.font,Vector2(x,166-up),text,HORIZONTAL_ALIGNMENT_CENTER,room,18 if text.length() < 7 else 14,Color("fffbe0" if landed else "ffda70"))
	if points > 0: sparks(Vector2(x+room/2.,161),age,10)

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
