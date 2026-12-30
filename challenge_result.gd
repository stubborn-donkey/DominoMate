extends "res://result_art.gd"

const Score = preload("res://challenge_score.gd")
const TABS := ["점수", "배점", "기록"]
const STEP := .30
const FINISH := .22 + STEP * 4
var g
var t := 0.0
var score: Dictionary
var previous: Dictionary
var page := 0
var record := false
var last := -1
var keep: Button   # 최고 기록을 냈는데 로그인하지 않았을 때: 구글로 기록 지키기

func setup_view(game, old_best: Dictionary, summary: Dictionary) -> void:
	g = game
	previous = old_best
	# 화면에 보이는 점수는 10배 (challenge_score.gd 의 SHOW)
	score = {groups = {}, rows = [], total = summary.total * Score.SHOW, raw = summary.raw * Score.SHOW}
	for key in summary.groups: score.groups[key] = summary.groups[key] * Score.SHOW
	for row in summary.rows: score.rows.append([row[0], row[1], row[2] * Score.SHOW, row[3]])
	record = g.best.score > previous.score
	result = {game=g,earned=0,failed=false,caption=Score.title(g.run,g.stage),heading="STAGE %d"%g.stage}
	custom_minimum_size = Vector2(430,258)
	texture_filter = TEXTURE_FILTER_NEAREST
	for i in 2:
		var btn = g.menu_btn("다시 도전" if i==0 else "처음 화면",i==1,g.leave_run_result.bind(i==0),self)
		btn.position = Vector2(17+i*108,208)
		btn.size = Vector2(68,39)
	var cup = g.menu_btn("",true,g.open_rank,self)
	cup.icon = g.icon_big("trophy")
	cup.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cup.position = Vector2(87,208)
	cup.size = Vector2(36,39)
	cup.accessibility_name = "도전 랭킹"
	if record and g.account.can_google() and not g.account.me.google:
		g.account.prepare_google()
		keep = g.menu_btn("구글로 기록 지키기",false,func():
			g.open_account("account")
			g.account.google_login(),self)
		keep.position = Vector2(226,214)
		keep.size = Vector2(189,27)
		keep.custom_minimum_size.y = 27
		keep.hide()
	for i in TABS.size():
		var tab = g.mk_btn("",select_tab.bind(i),self)
		tab.flat = true
		tab.position = Vector2(218+i*68,40)
		tab.size = Vector2(68,30)
		tab.accessibility_name = TABS[i]

func select_tab(index: int) -> void:
	page = index
	t = maxf(t,FINISH)
	if keep: keep.visible = page == 0 and not g.account.me.google
	queue_redraw()

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_tab(page)
		accept_event()

func _process(dt):
	t += dt
	var step := clampi(floori((t-.22)/STEP),-1,4)
	if step != last:
		if step == 4:
			g.sfx.play("ting" if record else "box_thud",-5.0)
			if record: g.buzz(75,.5)
		elif step >= 0 and score.groups.values()[step] != 0:
			g.sfx.play("coin",-12.0, .9+step*.1 if step<3 else .8)
		last = step
	if keep: keep.visible = page == 0 and t > FINISH and not g.account.me.google
	queue_redraw()
	if t > FINISH+1.2: set_process(false)

func line(s,x,y,w,c="ffedc9",align=HORIZONTAL_ALIGNMENT_LEFT,px=12):
	s=tr(s)
	draw_string(g.font,Vector2(x,y),s,align,w,px,Color(c))

func _draw():
	frame(t)
	box(212,34,217,215,"140e19")
	box(214,36,213,210,"68607a")
	box(216,38,209,206,"332b41")
	box(218,40,205,202,"211a2b")
	for i in TABS.size():
		var active := page == i
		var x := 218+i*68
		box(x,40,68,28,"543324" if active else "362b41")
		if active: box(x,66,68,2,"ffc85e")
		line(TABS[i],x,59,68,"ffe193" if active else "c5b7cc",HORIZONTAL_ALIGNMENT_CENTER,14)
	for x in [219,422]:
		for y in [41,240]: Art.rivet(self,x,y)
	var total: int = score.total
	match page:
		0: total = draw_summary()
		1: draw_score()
		2: draw_stats()
	var num := str(total)
	label(num,111,32 if num.length()<7 else 24,"ffdc68")
	if record and t>=FINISH:
		for x in [52,160]:
			glint(x,126,3)
			sparks(Vector2(x,126),t-FINISH,10)
		label("최고 기록 경신",130,12,"fff4b1")
	else:
		label("도전 점수",130,12,"fff4db")
	if g.run.practice or g.run.get("legacy",false):
		label("최고 점수 집계 제외",158,12,"ffb2a3")
	elif record and t>=FINISH and previous.score>0:
		label(tr("이전 최고 %d  (+%d)") %[previous.score*Score.SHOW,total-previous.score*Score.SHOW],158,12,"ffe8ae")
	else:
		label(tr("최고 점수  %d") %((g.best.score if t>=FINISH else previous.score)*Score.SHOW),158,14,"ffe8ae")
	var keys = g.relics.keys()
	if keys.is_empty(): label("보유 유물 없음",194,12,"baa3a0")
	for i in keys.size():
		var x = roundi(106+(i-(keys.size()-1)*.5)*29)
		box(x-12,176,25,25,"1b1322")
		draw_texture_rect(g.charm(keys[i],2),Rect2(x-11,177,23,23),false)

func draw_summary() -> int:
	var total := 0
	var i := 0
	for key in score.groups:
		var y := 98+i*36
		if i == 3: box(233,y-24,175,1,"594559")
		var u := smoothstep(.22+i*STEP,.22+(i+1)*STEP,t)
		var value := roundi(score.groups[key]*u)
		total += value
		var color := "ff998a" if value < 0 else ("ffe2a0" if value else "98899e")
		line(key,235,y,96,"e6d9d1",HORIZONTAL_ALIGNMENT_LEFT,14)
		line("%+d"%value if value else "0",330,y,76,color,HORIZONTAL_ALIGNMENT_RIGHT,16 if abs(value)<100000 else 12)
		i += 1
	if score.raw < 0: line("최저 점수는 0점",220,232,201,"bca7b8",HORIZONTAL_ALIGNMENT_CENTER)
	return maxi(0,total)

func draw_score() -> void:
	for i in score.rows.size():
		var y: int = 85+i*19
		var row = score.rows[i]
		var value: int = row[1]*row[2]
		var color := "ff9684" if row[2]<0 else "ffd066"
		line(row[0],226,y,80)
		line("%d x %d"%[row[1],abs(row[2])],293,y,69,"c9bace",HORIZONTAL_ALIGNMENT_RIGHT)
		line("%+d"%value if value else "0",362,y,53,color if value else "94869e",HORIZONTAL_ALIGNMENT_RIGHT,12 if abs(value)>=10000 else 14)
	var note := "남은 도미노는 최대 10개까지 반영"
	if score.raw<0: note = "감점 후 최저 점수는 0점"
	line(note,220,235,201,"bca7b8",HORIZONTAL_ALIGNMENT_CENTER)

func draw_stats() -> void:
	line("이번 도전",228,84,96)
	line("이전 최고",329,84,85,"ffce65",HORIZONTAL_ALIGNMENT_RIGHT)
	var rows = [["도달 단계",g.stage,previous.stage],["최고 연쇄",g.run.chain,previous.chain],["처치한 적",g.run.kills,previous.kills],["모은 코인",g.run.coins,-1],["보스 격파",g.run.bosses,-1],["다시 하기",g.run.retries,-1],["힌트 사용",g.run.hints,-1],["도전 별",g.run.get("stars",0),-1]]
	for i in rows.size():
		var y := 103+i*18
		var row = rows[i]
		if i%2==0: box(220,y-14,201,18,"342b3e")
		line(row[0],228,y,-1,"ffedc9",HORIZONTAL_ALIGNMENT_LEFT,11 if i==7 else 12)
		line(str(row[1]),295,y,43,"ffd066",HORIZONTAL_ALIGNMENT_RIGHT,14)
		line(str(row[2]) if row[2]>=0 else "-",341,y,71,"b4a6bd",HORIZONTAL_ALIGNMENT_RIGHT)
