extends "res://domino_icon.gd"

const Art = preload("res://menu_art.gd")
const TABS = ["조작","모드","속성","기물","지형","유물"]
const FRAMES = {fire=70, water=54, elec=61, plain=64, steam=64, shock=55, weak=60, pawn=58, bishop=63, knight=63, rook=67}
const GROUPS = [
	["첫 연쇄","배치와 회수","도미노 종류","맞는 방향","시점 조작"],
	["스테이지","별 세 개","막혔을 때","도전 모드","코인과 힌트","도전 별","점수 계산"],
	["불","물","전기","무속성","증기","감전","약점과 면역"],
	["폰","비숍","나이트","룩","퀸과 킹"],
	["구멍과 바위","물과 용암","장작과 전선","버튼과 문","구슬과 반사벽"],
	["획득과 보관","속성 강화","체력과 생존","코인 보너스","도전 지원"]
]
const CLIPS = [
	["fire","water","elec","plain","steam","shock","weak"],
	["pawn","bishop","knight","rook",""]
]
const NOTES = [
	["장작을 태워 주변 말까지 공격","불 연쇄는 용암을 통과"],
	["살아남은 일반 말을 한 칸 밀고","지나간 자리에 물길 생성"],
	["이어진 전선과 젖은 칸을 따라","한 번에 여러 대상 공격"],
	["앞에서 받은 속성을 그대로 전달","불 다음에 놓으면 불 연쇄 유지"],
	["불과 물이 만나면 증기 발생","두 속성이 사라지고 무속성으로 진행"],
	["물 연쇄가 전기 도미노에 닿으면","젖은 길 주변의 말도 감전"],
	["일반 말과 같은 속성은 피해 0","물로 불, 전기로 물, 불로 전기 공격 시 피해 2"]
]
const PIECE_NOTES = [
	["맞은 방향으로 한 칸 타격","고정 일자 도미노는 반대쪽에서도 밀기 가능"],
	["쓰러지며 두 조각으로 분리","맞은 방향에서 좌우 45도씩 갈라져 타격"],
	["L자 끝의 두 칸을 동시에 타격","말을 꾹 누르고 공격이 오는 쪽으로 끌어 확인"],
	["맞은 방향으로 미끄러져 첫 대상 타격","벽이나 구멍, 액체 앞에서 정지"]
]
const SETS = [["fire","pearl","shock"],["feather","shield","twin"],["coin","gear","bounty"],["hourglass","book","lucky"]]
var game
var tab := 0
var page := 0
var tabs: Array[Button] = []
var topics: Array[Button] = []
var clip: Texture2D
var frame := 0
var clip_key := ""
var elapsed := 0.0
var art := {}

func setup(owner_game):
	game=owner_game
	game.help.hidden.connect(release_clip)
	font=game.font_bold
	custom_minimum_size=Vector2(460,254)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for i in TABS.size():
		tabs.append(hit(TABS[i],Rect2(12+i*63,2,62,36),select.bind(i)))
	hit("닫기",Rect2(397,2,53,36),game.help.hide)
	for i in 7:
		topics.append(hit("",Rect2(),select_page.bind(i)))
	select(0)

func hit(label:String,rect:Rect2,action:Callable) -> Button:
	var b:=Button.new()
	b.accessibility_name=label
	b.position=rect.position
	b.size=rect.size
	b.focus_mode=Control.FOCUS_NONE
	for state in ["normal","pressed","hover","focus","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.pressed.connect(action)
	add_child(b)
	return b

func select(index:int):
	tab=index
	var count:int=GROUPS[tab].size()
	var paired:=tab==2
	var h:=int(196/(count-2 if paired else count))
	for i in topics.size():
		var b:=topics[i]
		b.visible=i<count
		if b.visible:
			b.accessibility_name=GROUPS[tab][i]
			# 기본 속성 네 개만 두 열에 배치해 모든 항목에 같은 높이를 확보한다.
			if paired and i<4:
				b.position=Vector2(14+(i%2)*61,47+int(i/2)*h)
				b.size=Vector2(61,h)
			else:
				b.position=Vector2(14,47+(i-2 if paired else i)*h)
				b.size=Vector2(122,h)
	select_page(0)

func select_page(index:int):
	page=index
	clip_key=CLIPS[tab-2][page] if tab in [2,3] else ""
	clip=load("res://art/guide/"+clip_key+".png") if clip_key!="" else null
	frame=0
	elapsed=0
	set_process(clip!=null)
	queue_redraw()

func release_clip():
	clip=null
	set_process(false)

func _process(delta):
	if not is_visible_in_tree(): return
	elapsed+=delta
	var count:int=FRAMES[clip_key]
	var next:=mini(int(elapsed*15)%(count+15),count-1)
	if frame!=next:
		frame=next
		queue_redraw()

func picture(key:String,x:int,y:int,h:int):
	if not art.has(key):
		art[key]=load("res://art/pieces/"+key+".png")
	var image:Texture2D=art[key]
	var w:=roundi(h*image.get_width()/float(image.get_height()))
	draw_texture_rect(image,Rect2(x-w/2,y-h,w,h),false)

func icon(key:String,x:int,y:int):
	var image:Texture2D=game.icon_big(key)
	draw_texture(image,Vector2(x-image.get_width()/2,y-image.get_height()/2))

func _draw():
	Art.frame(self)
	for i in tabs.size():
		var x:=13+i*63
		if tab==i:
			bevel(x,8,60,25,"e4a435",2)
			box(x+2,9,56,2,"ffe090")
		txt(x+30,25,TABS[i],"311922" if tab==i else "ffe9c1",12)
	box(394,11,1,19,"aa6241")
	txt(422,25,"닫기","fff0d3",12)
	bevel(13,44,124,199,"281923",3)
	for i in GROUPS[tab].size():
		var b:=topics[i]
		var y:=int(b.position.y)
		var h:=int(b.size.y)
		var x:=int(b.position.x)
		var w:=int(b.size.x)
		if page==i:
			bevel(x+2,y,w-4,h-3,"753a29",2)
			box(x+2,y+3,3,h-9,"ffca51")
		elif y>47:
			box(x+11,y-2,w-22,1,"52303a")
		if w==61 and i%2==1: box(x,y+5,1,h-13,"52303a")
		txt(x+w/2,y+h/2+3,GROUPS[tab][i],"ffda76" if i==page else "e9cfae",12)
	bevel(144,44,303,199,"281c29",3)
	if clip:
		bevel(172,52,246,126,"945039",3)
		draw_texture_rect_region(clip,Rect2(175,55,240,120),Rect2(frame%8*240,frame/8*120,240,120))
		var notes:Array=NOTES[page] if tab==2 else PIECE_NOTES[page]
		txt(295,202,notes[0],"ffda87",12)
		txt(295,224,notes[1],"fff0d3",12)
	elif tab==0: controls()
	elif tab==1: modes()
	elif tab==3: royalty()
	elif tab==4: terrain()
	elif tab==5: relics()

func lines(title:String,rows:Array):
	txt(295,73,title,"ffda87",14)
	box(162,87,267,1,"674031")
	for i in rows.size():
		var y:=110+i*33
		if i: box(162,y-18,267,1,"49303a")
		txt(295,y,rows[i],"fff0d3",12)

func row(y:int,label:String,body:String):
	txt(200,y,label,"ffcf6b",12)
	draw_string(font,Vector2(248,y),tr(body),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))

func controls():
	if page==0:
		txt(295,69,"도미노를 이어 말 쓰러뜨리기","ffdc89",13)
		for i in 6:
			var x:=166+i*43
			box(x,83,42,41,"61596a" if i%2 else "797081")
			box(x,124,42,4,"42394d")
			if i==0:
				box(x+1,84,40,39,"ffcf59")
				box(x+3,86,36,35,"312332")
			if i<5: draw_piece({k="n",el=""},x+20,117)
			else: picture("pawn_none",x+21,121,60)
		for i in 5:
			var x:=204+i*43
			box(x-3,103,9,2,"ffdf84")
			for j in 4:box(x+j,100+j,2,8-2*j,"ffdf84")
		row(157,"고르기","아래 보관함에서 도미노 선택")
		row(188,"놓기","금색 시작 칸부터 빈칸 잇기")
		row(219,"밀기","오른쪽 아래 밀기 버튼 누르기")
	elif page==1:
		lines("배치와 회수",["빈칸을 누르면 선택한 도미노 배치","누른 채 끌면 그 방향으로 배치","놓은 도미노를 끌어 방향 변경","다시 누르면 보관함으로 회수"])
	elif page==2:
		for i in 3:
			var x:=200+i*95
			var kind:String=["n","big","split"][i]
			draw_piece({k=kind,el=""},x,99)
			txt(x,122,Rules.KIND[kind].n,"ffda87",12)
			for j in 3:
				for k in 3:
					var on:bool=[j==1 and k==1,j==1 and k==0,j!=1 and k==1][i]
					box(x-22+j*15,136+15*k,13,13,"ffce54" if on else ("fff1d3" if k==2 and j==1 else "514554"))
		txt(295,205,"흰 칸에서 위로 넘어질 때","fff0d3",12)
		txt(295,225,"금색 칸이 타격 위치","ffda87",12)
	elif page==3:
		lines("도미노의 등을 밀기",["진행 방향 차이가 45도 이하면 연쇄","옆면을 맞으면 흔들리고 멈춤","고정 도미노는 회수와 회전 불가","빈틈을 이어 다음 도미노까지 연결"])
	else:
		lines("시점 조작",["두 손가락으로 이동 · 확대 · 회전","오른쪽 아래에서 위쪽 시점으로 전환","초기화 버튼으로 처음 시점 복귀","PC  우클릭 드래그 · 휠 확대 · C 복귀"])

func modes():
	match page:
		0: lines("스테이지 모드",["튜토리얼부터 테마별 퍼즐 진행","모든 말을 쓰러뜨리면 클리어","테마의 마지막 보스 처치 시 다음 테마 개방","다시 하기 무료"])
		1:
			for i in 3:
				var y:=80+i*49
				icon("star",180,y-4)
				draw_string(font,Vector2(207,y),tr(["모든 말 처치","첫 시도에 클리어","목표 개수 이내로 클리어"][i]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0ce"))
			txt(295,222,"다시 도전해도 획득한 별은 유지","ffda87",12)
		2: lines("스테이지에서 막혔을 때",["메뉴의 힌트로 정답 칸 하나씩 확인",tr("첫 힌트 무료 · 다음부터 도전 별 %d개") %game.STAGE_HINT_STARS,"틀리게 놓은 힌트 칸은 빨간 테두리",tr("%d번 실패하면 결과 화면에서 건너뛰기") %game.STAGE_SKIP_FAILS])
		3: lines("도전 모드",["무작위 8판 뒤 보스 등장","남은 말마다 체력 1 감소 · 보스는 3","보스가 살아남으면 같은 판에 재도전","체력이 남으면 다음 도전 계속"])
		4: lines("코인 사용",["처치당 1코인 · 전멸 시 추가 2코인",tr("캡슐 %d코인  ·  다시 하기 %d코인") %[game.COST,game.RETRY_COST],tr("힌트 %d코인  ·  청록색 칸과 보관함 확인") %game.HINT_COST,"판을 넘기면 무료 보상 한 장 선택"])
		5: lines("도전 별",[tr("%d단계 보스를 처치하면 1개") %game.BOSS_STAR_STAGE,"별이 붙은 말을 포함해 모두 처치하면 1개","한 도전에서 최대 2개","스테이지 힌트와 도미노 꾸미기에 사용"])
		6: lines("도전 점수",["통과 200점 · 전멸 추가 80점","처치 10점 · 보스 격파 추가 150점","최고 연쇄 ×15 · 남은 패 ×5 (최대 10개)","힌트 -40점 · 다시 하기 -20점"])

func royalty():
	for i in 2:
		var x:=229+i*132
		picture("queen_none" if i==0 else "king_none",x,128,70)
		txt(x,151,"퀸 · 중간보스" if i==0 else "킹 · 최종보스","ffda87",12)
	txt(295,181,"보스의 색은 약점 속성","fff0d3",12)
	txt(295,202,"쓰러져도 추가 타격 없음","fff0d3",12)
	txt(295,224,"말을 꾹 눌러 약점과 면역 확인","99dfcf",12)

func terrain():
	var entries:Array=[
		["구멍과 바위","구멍 위에는 배치 불가","2칸 도미노로 구멍 건너기","바위에 부딪히면 연쇄 중단","나이트도 막힌 길은 통과 불가"],
		["물과 용암","물 위에는 물 연쇄만 통과","용암 위에는 불 연쇄만 통과","물과 용암에 직접 배치 불가","연잎 위에는 도미노 배치 가능"],
		["장작과 전선","불이 닿으면 붙어 있는 장작으로 확산","주변 말에도 불 피해","전선에 전기가 닿으면 연결된 길에 전파","젖은 칸도 전기 전달"],
		["버튼과 문","버튼 위에 직접 배치 불가","도미노로 치거나 구슬과 룩으로 누르기","문이 열릴 때까지 잠깐의 시간 필요","열린 문은 2칸 도미노나 구슬로 통과"],
		["구슬과 반사벽","구슬을 치면 맞은 방향으로 이동","처음 닿은 대상을 치고 정지","반사벽에 직선으로 닿으면 90도 회전","도미노는 반사벽에서 정지"]][page]
	lines(entries[0],entries.slice(1))

func relics():
	if not page:
		lines("도전 모드 유물",[tr("캡슐에서 %d%% 확률로 한 장 등장") %game.RELIC_PERCENT,tr("미보유 유물만 등장 · 최대 %d개") %game.RelicRules.LIMIT,"획득한 도전이 끝날 때까지 유지","메뉴에서 보유 유물을 눌러 효과 확인"])
		return
	for i in 3:
		var key:String=SETS[page-1][i]
		var y:=53+i*61
		if i: box(158,y-5,275,1,"60393a")
		draw_texture_rect(game.charm(key),Rect2(162,y+8,36,36),false)
		draw_string(font,Vector2(211,y+14),tr(Rules.RELICS[key].n),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffda87"))
		var parts:PackedStringArray=tr(game.RELIC_EFFECT[key]).split("\n")
		for j in parts.size():
			draw_string(font,Vector2(211,y+31+15*j),parts[j],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))
