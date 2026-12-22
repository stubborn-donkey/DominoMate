# 도전 별 사용 확인과 스킨 공개. 재화 변경은 호출자가 처리한다.
extends "res://domino_icon.gd"
var title: String
var tint: Color
var region: String
var stars: Vector2i
var balance: int
var price: int
var reveal: bool
var elapsed := 0.0
var model: Node3D
var primary: Button

func setup(game, key, rank, label, score, wallet, show_reward, accept, cancel):
	font = game.font_bold
	title = label
	stars = score
	region = Rules.TNAME[game.SKIN_THEME[key]]
	balance = wallet
	price = game.skin_price(key)
	reveal = show_reward
	var el: String = "" if key == "none" else key
	tint = Color(TINT[el])
	custom_minimum_size = Vector2(286,208)
	if reveal:
		var view := SubViewportContainer.new()
		view.position = Vector2(77,34)
		view.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(view)
		var vp := SubViewport.new()
		vp.size = Vector2i(132,106)
		vp.transparent_bg = true
		vp.own_world_3d = true
		view.add_child(vp)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 2.25
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0,1.6,3), Vector3(0,.76,0))
		var world := Node3D.new()
		vp.add_child(world)
		model = game.board.make_domino(world,{k="n",el=el,skin=rank},false)
	var left = game.menu_btn("닫기" if reveal else "취소",true,cancel,self)
	left.position = Vector2(18,158)
	left.size = Vector2(120,36)
	primary = game.menu_btn("바로 장착" if reveal else "해금",false,accept,self)
	primary.position = Vector2(147,158)
	primary.size = Vector2(121,36)
	set_process(reveal)

func _process(delta):
	elapsed += delta
	var f := smoothstep(0.,.53,elapsed)
	model.rotation.y = 1.21 + .18*sin(elapsed*2.8) - (1.-f)*PI
	model.position.y = -.55*(1.-f) + .036*sin(elapsed*3.)
	queue_redraw()

func diamond(x,y,r,c):
	for j in range(-r,r+1):
		var half = r-absi(j)
		box(x-half,y+j,half*2+1,1,c)

func glint(x,y,r,col):
	box(x-r,y,r*2+1,1,col)
	box(x,y-r,r*2+1,1,col)
	box(x-1,y-1,3,3,"fffadd")

func _draw():
	bevel(0,3,286,208,"0d0916",9)
	bevel(0,0,286,208,"643b2c",8)
	bevel(2,2,282,202,"edaf51",7)
	bevel(4,4,278,198,"382037",6)
	bevel(7,7,272,192,"1c1526",4)
	for j in 12:
		box(9,10+12*j,268,12,Color("1c1526").lerp(tint,(1.-absf(5.-j)/7.)*(.2 if reveal else .045)))
	for x in [9,276]:
		for y in [9,198]:
			diamond(x,y,8,"361e2b")
			diamond(x,y,6,"ffcc64")
			diamond(x,y,4,"81411e")
			diamond(x,y,3,tint)
			box(x-1,y-2,2,2,"fff8df")
	for s in [-1,1]:
		var x := 143+int(s)*70
		box(23 if s<0 else 213,25,50,1,"d19749")
		diamond(x,25,3,"ffce73")
		diamond(x+s*9,25,1,"ffe3a2")
	txt(143,31,"스킨 해금 완료" if reveal else tr("%s 해금") % tr(title),"ffe09a",15)
	if reveal:
		for j in 24:
			var a := TAU*j/24.
			var dir := Vector2.from_angle(a)
			var p := Vector2(143,87)
			var burst := smoothstep(.05,.52,elapsed)
			var fade := 1.-smoothstep(.5,.98,elapsed)
			var k := p+dir*Vector2(98,43)*burst
			if fade>0: draw_line(p.lerp(k,.34),k,Color(tint,.42*fade),2.)
			var pulse := sin(j*4.2+elapsed*4.)
			if j%3==0 and pulse>-.3: glint(round(k.x),round(k.y),3,tint)
			else: box(round(k.x),round(k.y),2,2,Color(tint,.56+.36*pulse))
		for j in 3:
			var w := 76+16*j
			box(143-w/2,119+3*j,w,3,["b2f3ff","486785","11111d"][j])
		txt(143,148,title,tint,16)
	else:
		txt(143,56,tr("%s 별  %d / %d") % [tr(region),stars.x,stars.y],"fff1d7",12)
		for i in 30:
			box(38+7*i,65,6,7,"ffc246" if i<stars.x else "a36beb")
			box(38+7*i,65,6,2,"ffe294" if i<stars.x else "e0c7ff")
		bevel(24,83,238,45,"110e19",4)
		txt(85,101,"도전 별 사용","dbb8ff",11)
		txt(85,119,tr("%d개")%price,"fff1d0",14)
		box(142,90,1,31,"594260")
		txt(202,101,"보유량","dbb8ff",11)
		txt(202,119,tr("%d개 → %d개")%[balance,balance-price],"fff1d0",13)
		txt(143,146,"스테이지 별 기록은 그대로 유지","d2bfd1",11)
