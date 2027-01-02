extends "res://domino_icon.gd"

const Art = preload("res://menu_art.gd")
const TABS = ["조작","모드","속성","기물","지형","유물","스토리"]
const TAB_W := 54      # 윗줄 갈래 하나의 폭
# 스토리 갈래의 영상 이름(intro/films, 장면 그림은 art/story). GROUPS 마지막 줄과 순서가 같음
const STORIES := ["first","normal","pond","elec","lava","mix","ending"]
const SCENES := [preload("res://art/story/first.png"),preload("res://art/story/normal.png"),preload("res://art/story/pond.png"),preload("res://art/story/elec.png"),preload("res://art/story/lava.png"),preload("res://art/story/mix.png"),preload("res://art/story/ending.png")]
const PAIRED := [1,2]   # 앞의 네 항목을 두 열로 놓는 갈래 (모드, 속성)
const FRAMES = {fire=71, water=56, elec=62, plain=66, steam=65, shock=57, weak=62, pawn=60, bishop=64, knight=64, rook=67}
const LEFT := 162      # 목록 "-" 표시가 놓이는 곳
const RIGHT := 436     # 글이 넘으면 안 되는 오른쪽 끝
const GROUPS = [
	["첫 연쇄","배치와 회수","도미노 종류","맞는 방향","시점 조작"],
	["스토리","별 세 개","도전 규칙","점수 계산","막혔을 때","코인과 힌트","도전 별","메이트 아레나","위클리 메이트"],
	["불","물","전기","무속성","증기","감전","약점과 면역"],
	["폰","비숍","나이트","룩","퀸과 킹"],
	["구멍과 바위","물과 용암","석탄과 낙뢰 자국","버튼과 문","구슬과 반사벽"],
	["획득과 보관","속성 강화","체력과 생존","코인 보너스","도전 지원"],
	["첫 이야기","봉쇄된 성문","침수된 정원","낙뢰의 능선","불타는 협곡","빼앗긴 왕궁","엔딩"]
]
const CLIPS = [
	["fire","water","elec","plain","steam","shock","weak"],
	["pawn","bishop","knight","rook",""]
]
const NOTES = [
	["석탄을 태워 주변 말까지 공격","불 연쇄는 용암을 통과"],
	["살아남은 일반 말을 한 칸 밀기","지나간 자리에 물길 생성"],
	["이어진 낙뢰 자국과 젖은 칸을 따라 이동","한 번에 여러 대상 공격"],
	["앞에서 받은 속성을 그대로 전달","불 다음에 놓으면 불 연쇄 유지"],
	["불과 물이 만나면 증기 발생","두 속성이 사라지고 무속성으로 진행"],
	["물 연쇄가 전기 도미노에 닿으면 발생","젖은 길 주변의 말까지 감전"],
	["같은 속성으로 공격하면 피해 0","약점: 물→불, 전기→물, 불→전기 피해 2"]
]
const PIECE_NOTES = [
	["맞은 방향으로 한 칸 타격","고정 일자 도미노는 반대쪽에서도 밀기 가능"],
	["쓰러지며 두 조각으로 분리","맞은 방향의 좌우 45도로 갈라져 타격"],
	["L자 끝의 두 칸을 동시에 타격","말을 꾹 누른 채 끌면 타격 칸 확인"],
	["맞은 방향으로 미끄러져 첫 대상 타격","벽, 구멍, 액체 앞에서 정지"]
]
const ROYAL_NOTES = ["보스의 색은 약점 속성","쓰러져도 추가 타격 없음","말을 꾹 눌러 약점과 면역 확인"]
const FIRST_STEPS = [["고르기","아래 보관함에서 도미노 선택"],["놓기","금색 시작 칸부터 빈칸 잇기"],["밀기","오른쪽 아래 밀기 버튼 누르기"]]
const SETS = [["fire","pearl","shock"],["feather","shield","twin"],["coin","gear","bounty"],["hourglass","book","lucky"]]
var game
var tab := 0
var page := 0
var tabs: Array[Button] = []
var topics: Array[Button] = []
var play_btn: Button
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
		tabs.append(hit(TABS[i],Rect2(12+i*TAB_W,2,TAB_W-1,36),select.bind(i)))
	hit("닫기",Rect2(397,2,53,36),game.help.hide)
	play_btn=hit("다시보기",Rect2(175,55,240,102),func(): game.replay_story(STORIES[page]))
	for i in 9:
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
	var paired:=tab in PAIRED
	var h:=int(196/(count-2 if paired else count))
	for i in topics.size():
		var b:=topics[i]
		b.visible=i<count
		if b.visible:
			b.accessibility_name=GROUPS[tab][i]
			# 앞의 네 개만 두 열에 배치해 모든 항목에 같은 높이를 확보한다.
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
	play_btn.visible=tab==6 and game.story_open(STORIES[page])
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

# 윗줄 글자 크기: 영어는 길어서 한 단계 작게, 모두 같은 크기로
static func tab_px(face:Font) -> int:
	for t in TABS:
		if face.get_string_size(Rules.tl(t),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x>TAB_W-6: return 10
	return 12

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
		var x:=13+i*TAB_W
		if tab==i:
			bevel(x,8,TAB_W-3,25,"e4a435",2)
			box(x+2,9,TAB_W-7,2,"ffe090")
		txt(x+(TAB_W-3)/2,25,TABS[i],"311922" if tab==i else "ffe9c1",tab_px(font))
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
		for i in notes.size(): item(202+i*22,notes[i])
		return
	var words:=text_page(tab,page,game.get_script().get_script_constant_map())
	if words: lines(words[0],words[1])
	elif tab==0: controls()
	elif tab==1: stars()
	elif tab==3: royalty()
	elif tab==5: relics()
	else: story()

# 목록 한 줄: 금색 "-" 다음에 글. 글이 [이름, 설명]이면 이름을 금색으로 앞에 세움
func item(y:int,entry,body_x:=0):
	box(LEFT,y-5,6,2,"ffca51")
	if entry is Array:
		draw_string(font,Vector2(LEFT+13,y),tr(entry[0]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffcf6b"))
		draw_string(font,Vector2(body_x,y),tr(entry[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))
	else:
		draw_string(font,Vector2(LEFT+13,y),tr(entry),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))

# 이름 칸은 가장 긴 이름에 맞춰서 설명 시작점을 한 줄로 맞춤
static func body_left(face:Font,rows:Array) -> int:
	var wide:=0.0
	for entry in rows:
		if entry is Array: wide=maxf(wide,face.get_string_size(Rules.tl(entry[0]),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
	return LEFT+13+ceili(wide)+12

func bullets(rows:Array,top:int,step:int):
	var x:=body_left(font,rows)
	for i in rows.size(): item(top+i*step,rows[i],x)

func lines(title:String,rows:Array):
	txt(295,69,title,"ffda87",14)
	box(LEFT,80,RIGHT-LEFT,1,"674031")
	var step:=mini(32,int(148/rows.size()))
	bullets(rows,86+int(step/2)+4,step)

# 글로만 된 쪽의 제목과 목록. K = main.gd 상수 (값이 바뀌면 글도 따라감)
static func text_page(t:int,p:int,K:Dictionary) -> Array:
	match [t,p]:
		[0,1]: return ["배치와 회수",[["놓기","빈칸 누르기"],["방향 정하기","누른 채 원하는 쪽으로 끌기"],["방향 바꾸기","놓은 도미노 끌기"],["회수","놓은 도미노 다시 누르기"]]]
		[0,3]: return ["도미노의 등을 밀기",["등 쪽 45도 안에서 맞으면 넘어짐","옆면을 맞으면 흔들리고 멈춤","고정 도미노는 회수와 회전 불가","빈틈을 이어 다음 도미노까지 연결"]]
		[0,4]: return ["시점 조작",[["이동","두 손가락으로 끌기"],["확대","두 손가락 벌리기"],["회전","두 손가락 비틀기"],["위에서 보기","오른쪽 아래 바둑판 버튼"],["처음 시점","오른쪽 아래 화살표 버튼"],["PC","우클릭 끌기, 휠, C 키"]]]
		[1,0]: return ["스토리 모드",["왕실 훈련장부터 테마별 퍼즐 진행","모든 말을 쓰러뜨리면 클리어","테마의 마지막 보스 처치 시 다음 테마 개방","다시 하기 무료"]]
		[1,4]: return ["스테이지에서 막혔을 때",[["힌트","메뉴에서 정답 칸 하나씩 확인"],["힌트 값",Rules.tl("첫 힌트 무료, 다음부터 도전 별 %d개") %K.STAGE_HINT_STARS],["빨간 테두리","힌트 칸에 잘못 놓은 도미노"],["건너뛰기",Rules.tl("%d번 실패하면 결과 화면에 등장") %K.STAGE_SKIP_FAILS]]]
		[1,2]: return ["도전 모드",["무작위 8판 뒤 보스 등장","남은 말 하나마다 체력 1 감소","보스가 남으면 체력 3 감소, 같은 판 재도전","체력이 남으면 다음 도전 계속"]]
		[1,5]: return ["코인 사용",[["처치","4기까지 1코인씩, 이후 2기당 1코인"],["전멸","2코인, 다음 판 무료 보상 1장"],["캡슐","한 판에서 뽑을수록 4~8코인"],["다시 하기",Rules.tl("%d코인") %K.RETRY_COST],["힌트",Rules.tl("%d코인") %K.HINT_COST]]]
		[1,6]: return ["도전 별",[Rules.tl("%d단계 보스를 처치하면 1개") %K.BOSS_STAR_STAGE,"별이 붙은 말을 포함해 모두 처치하면 1개","한 도전에서 최대 2개","스토리 모드 힌트와 도미노 꾸미기에 사용"]]
		[1,3]: return ["도전 점수",[["통과","200점"],["전멸","80점 추가"],["처치","1기당 10점"],["보스 격파","150점 추가"],["최고 연쇄","1개당 15점"],["남은 도미노","1개당 5점, 최대 10개"],["힌트","40점 감점"],["다시 하기","20점 감점"]]]
		[1,7]: return ["메이트 아레나",[["여는 법","마지막 스테이지 클리어"],["모두의 맵","다른 사람이 만든 맵에 도전"],["보관함","마음에 드는 맵 저장"],["코드 입력","친구에게 받은 맵 열기"],["맵 만들기","완성 시험 통과 후 공개"]]]
		[1,8]:
			var W=load("res://weekly.gd")
			return ["위클리 메이트",[["여는 법","마지막 스테이지 클리어"],["새 맵","매주 월요일 오전 9시 공개"],["점수",Rules.tl("1기당 %d점, 전멸 %d점 추가") %[W.KILL,W.CLEAR]],["감점",Rules.tl("1칸 %d점, 2칸과 갈래 %d점, 속성 %d점") %[W.cost({k="n",el=""}),W.cost({k="big",el=""}),W.cost({k="n",el="fire"})]],["순위","못 깨도 점수대로 기록"]]]
		[4,0]: return ["구멍과 바위",["구멍 위에는 배치 불가","2칸 도미노로 구멍 건너기","바위에 부딪히면 연쇄 중단","나이트도 막힌 길은 통과 불가"]]
		[4,1]: return ["물과 용암",["물 위에는 물 연쇄만 통과","용암 위에는 불 연쇄만 통과","물과 용암에 직접 배치 불가","디딤돌 위에는 도미노 배치 가능"]]
		[4,2]: return ["석탄과 낙뢰 자국",[["석탄","불이 닿으면 이어진 석탄으로 확산"],["석탄 옆 말","함께 불 피해"],["낙뢰 자국","전기가 이어진 길 전체에 전파"],["젖은 칸","낙뢰 자국처럼 전기 전달"]]]
		[4,3]: return ["버튼과 문",["버튼 위에 직접 배치 불가","도미노, 구슬, 룩으로 버튼 누르기","문이 열릴 때까지 잠깐의 시간 필요","열린 문은 2칸 도미노나 구슬로 통과"]]
		[4,4]: return ["구슬과 반사벽",[["구슬","맞은 방향으로 굴러 첫 대상 타격"],["반사벽","곧게 온 구슬을 90도 회전"],["도미노","반사벽에 막혀 정지"]]]
		[5,0]: return ["도전 모드 유물",[Rules.tl("캡슐에서 %d%% 확률로 한 장 등장") %K.RELIC_PERCENT,Rules.tl("미보유 유물만 등장, 최대 %d개") %K.RelicRules.LIMIT,"획득한 도전이 끝날 때까지 유지","메뉴에서 보유 유물을 눌러 효과 확인"]]
	return []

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
		bullets(FIRST_STEPS,159,30)
	else:
		for i in 3:
			var x:=200+i*95
			var kind:String=["n","big","split"][i]
			draw_piece({k=kind,el=""},x,99)
			txt(x,122,Rules.KIND[kind].n,"ffda87",12)
			for j in 3:
				for k in 3:
					var on:bool=[j==1 and k==1,j==1 and k==0,j!=1 and k==1][i]
					box(x-22+j*15,136+15*k,13,13,"ffce54" if on else ("fff1d3" if k==2 and j==1 else "514554"))
		for i in 2:
			box(LEFT+22,196+i*21,12,12,["fff1d3","ffce54"][i])
			draw_string(font,Vector2(LEFT+44,206+i*21),tr(["도미노를 놓은 칸, 위쪽으로 넘어질 때","타격하는 칸"][i]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))

func stars():
	txt(295,69,"별 세 개","ffda87",14)
	box(LEFT,80,RIGHT-LEFT,1,"674031")
	for i in 3:
		var y:=108+i*36
		icon("star",178,y-4)
		draw_string(font,Vector2(200,y),tr(["모든 말 처치","첫 시도에 클리어","목표 개수 이내로 클리어"][i]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0ce"))
	item(222,"다시 도전해도 획득한 별은 유지")

func royalty():
	for i in 2:
		var x:=229+i*132
		bevel(x-34,53,68,78,"80708a",3)   # 킹의 검은 십자가가 어두운 바탕에 묻히지 않게
		picture("queen_none" if i==0 else "king_none",x,128,70)
		txt(x,151,"퀸 · 중간보스" if i==0 else "킹 · 최종보스","ffda87",12)
	bullets(ROYAL_NOTES,180,22)

func story():
	var open:bool=play_btn.visible
	bevel(172,52,246,108,"945039",3)
	draw_texture_rect(SCENES[page],Rect2(175,55,240,102),false,Color.WHITE if open else Color(.16,.13,.2))
	if open:
		draw_circle(Vector2(295,106),19,Color(.1,.06,.12,.72))
		for j in 9: box(289+j*2,97+j,2,19-j*2,"ffda76")
	else: icon("lock",295,106)
	txt(295,186,GROUPS[6][page],"ffda87" if open else "b7a3a5",14)
	txt(295,212,"화면을 누르면 다시보기" if open else ("마지막 스테이지 클리어 시 공개" if page==6 else "이전 테마 클리어 시 공개"),"fff0d3",12)

# 두 줄짜리 유물 설명을 한 줄로. 조건과 효과가 따로인 것은 쉼표로 나눔
static func relic_line(effect:String,key:String) -> String:
	return effect.replace("\n",", " if key in ["pearl","feather","shield","gear","bounty"] else " ")

func relics():
	for i in 3:
		var key:String=SETS[page-1][i]
		var y:=53+i*61
		if i: box(158,y-5,275,1,"60393a")
		draw_texture_rect(game.charm(key),Rect2(162,y+8,36,36),false)
		draw_string(font,Vector2(211,y+20),tr(Rules.RELICS[key].n),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffda87"))
		box(211,y+33,6,2,"ffca51")
		draw_string(font,Vector2(224,y+38),relic_line(tr(game.RELIC_EFFECT[key]),key),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d3"))
