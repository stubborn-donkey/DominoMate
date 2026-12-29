extends Control

# 성 안팎의 장면. 그림은 입력을 받지 않는다.
enum Scene { ROAD, THRONE, HALL, WORKSHOP, CALENDAR }
const CASCADE = preload("res://art/title/cascade.png")
var scene: Scene
var tick := 0
var elapsed := 0.0
var star: Texture2D
var lights := Control.new()
var torchlight: ImageTexture
var chain_frame := 0

func _init(kind: Scene, icon: Texture2D = null):
	scene = kind
	if kind==Scene.HALL:
		var halo := Image.create(45,45,false,Image.FORMAT_RGBA8)
		for y in 45:
			for x in 45:
				var distance := Vector2(x-22,y-22).length()/22.0
				var tint := Color.WHITE
				tint.a = pow(maxf(0,1-distance),2)
				halo.set_pixel(x,y,tint)
		torchlight = ImageTexture.create_from_image(halo)
	star = icon
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	lights.mouse_filter = MOUSE_FILTER_IGNORE
	lights.draw.connect(draw_lights)
	add_child(lights)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))

func _process(delta):
	elapsed += delta
	if elapsed >= 0.125:
		elapsed = fmod(elapsed, 0.125)
		tick = (tick + 1) % 48
		lights.queue_redraw()

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func glow(x,y,w,h,c):
	lights.draw_rect(Rect2(x,y,w,h),Color(c))

func disc(x,y,r,c,target=self):
	for i in range(-r,r+1,2):
		var dx := roundi(sqrt(maxi(0,r*r-i*i)))
		target.draw_rect(Rect2(x-dx,y+i,dx*2,2),Color(c))

func skyline(w,h,fire):
	var colors := ["372039","67263a","983338","c44a35","f37e3c","ffc05a"] if fire else ["292244","403965","565185","92709b","e69486","ffce90"]
	for i in 6:
		var y:=floori(i*h/6.0)
		box(0,y,w,floori((i+1)*h/6.0)-y,colors[i])
	for i in 14:
		var x = (i*43+5)%w
		var y = (i*17+1)%(h/2)
		box(x,y,2,1,"ffcc88" if fire else "ffe5bc")
	for i in 7:
		var x = (i*37+5)%(w-26)
		var y = h/2+(i*11)%(h/3)
		box(x,y,25,2,"ffad6566" if fire else "ffcebc77")
		box(x+7,y-2,11,2,"ffad6555" if fire else "ffcebc55")
	for i in range(0,w,8):
		var n:=mini(8,w-i)
		var height = 4+(i*13%19)
		box(i,h-height,n,height,"742938" if fire else "544166")
	for side in [-1,1]:
		var x = w/2 + side*(w/2-20)
		var c = "371c2c" if fire else "312846"
		for j in 3:
			var y = h-24-(16 if j==1 else 5-j*3)
			var tx = x+side*(j-1)*13
			box(tx-6,y,12,h-y,c)
			for k in 3:box(tx-6+k*5,y-3,3,4,c)
			for k in 2:
				box(tx-2,y+5+k*10,3,5,"ffad57" if fire else "fbb988")
		box(x-16,h-14,32,14,c)

func torch(x,y,phase):
	var n = (tick+phase)%6
	if torchlight:
		var r = 42 + n%3
		lights.draw_texture_rect(torchlight,Rect2(x-r,y-7-r,r*2,r*2),false,Color("ff7c237a"))
	else:
		disc(x,y-5,17,"ff70231c",lights)
		disc(x,y-5,11,"ff8c3338",lights)
	glow(x-2,y,5,13,"231520")
	glow(x-6,y,13,4,"321321")
	glow(x-5,y,11,2,"ebb153")
	glow(x-3,y+4,7,3,"9d502c")
	glow(x-4,y-8,9,8,"eb4b1b")
	glow(x-3,y-12+n%3,5,10,"ff7b20")
	glow(x-3+n%4,y-16+n%3,3,6,"ff9625")
	glow(x+3,y-10+n%4,2,8,"ff7826")
	glow(x-2,y-7,5,7,"ffcc35")
	glow(x-1,y-5+n%3,3,5-n%3,"fff4ab")
	glow(x+4-n,y-16-n,2,2,"ffbf4c")

func panorama():
	var road := scene==Scene.ROAD
	skyline(180,64,not road)
	box(0,62,180,22,"211829" if road else "451b27")
	for j in 3:
		var step = 14+j*4
		for i in range(-4,4):
			var col = (["786581","534763"] if road else ["944235","572235"])[(i+j+4)%2]
			box(90+i*step,57+j*8,step-1,7,col)
	if road:
		for i in 3:
			var x = 51+28*i
			var y = 36-i*4
			box(x-6,y+33,34,11,"372a43")
			box(x-6,y+33,34,4,"a98b86")
			box(x-6,y+37,34,2,"705365")
			box(x-2,y+33,24,2,"302134")
			draw_texture_rect_region(CASCADE,Rect2(x,y,22,36),Rect2(3+28*i,38,22,36))
			draw_texture(star,Vector2(54+i*19,17-i*5))
	else:
		for side in [-1,1]:
			var x = 90+side*36
			box(x-9,57,18,14,"311c27")
			box(x-11,54,22,4,"b65b33")
		for j in 3:
			box(53+j*6,72-j*5,74-j*12,5,"341725")
			box(53+j*6,72-j*5,74-j*12,1,"eb9845")
		draw_texture_rect_region(CASCADE,Rect2(66,6,48,60),Rect2(145,18,48,60))
	box(0,82,180,2,"17101b")

func hall():
	# 원래 궁전의 양쪽 깃발과 벽에만 문장과 조명을 넣는다.
	for side in [-1,1]:
		var x=240+side*152
		box(x-37,5,74,63,"421d2f")
		for j in 9:
			box(x-37+4*j,68+j*3,74-8*j,3,"421d2f")
		for a in [-1,1]:
			box(x+31*a,5,2,62,"925033")
			box(x+26*a,5,1,62,"63303a")
			for j in 8:
				box(x+(31-j*4)*a,67+j*3,4,2,"935034")
		# 왕관과 도미노 점 두 개
		for j in range(-1,2):
			var px=x+12*j
			var py=31+abs(j)*6
			box(px-2,py,5,4,"edaf53")
			for k in 6:
				box(px-1-j*k-k/2,py+4+k*2,3+k,2,"c07b42")
		box(x-9,46,20,5,"c07b42")
		box(x-9,52,20,2,"e4a752")
		for y in [60,66]:box(x-1,y,3,3,"ad6543")
		var fire_x=240+side*173
		box(fire_x-5,141,11,4,"231521")
		box(fire_x-4,141,9,2,"ab5a32")
		for j in 5:
			box(fire_x-12+j*2,168+j*4,25-j*4,2,"ffad5422")
		var end=240+side*94
		box(end-18,71,36,1,"91523b")
		box(end+side*18-2,69,5,5,"ce8741")
		box(end+side*18-1,70,2,2,"ffe998")

static func trim(b:Button,primary:bool):
	var w=int(b.size.x)
	var h=int(b.size.y)-5
	var off=3 if b.button_pressed else 0
	var dark=Color("b46723" if primary else "733622")
	var light=Color("fff399" if primary else "eca853")
	for x in [4,w-6]:
		for y in [4,h-6]:
			var sx=1 if x==4 else -1
			var sy=1 if y==4 else -1
			b.draw_rect(Rect2(x if sx==1 else x-8,y+off,10,2),dark)
			b.draw_rect(Rect2(x,(y if sy==1 else y-6)+off,2,8),dark)
			b.draw_rect(Rect2(x,y+off,2,2),light)
	if primary:
		for x in [20,w-21]:
			for k in 5:
				b.draw_rect(Rect2(x-k,h/2-5+k+off,2*k+1,11-2*k),dark)
			b.draw_rect(Rect2(x-2,h/2-2+off,5,5),Color("ae3721"))
			b.draw_rect(Rect2(x-1,h/2-2+off,2,2),light)

# 카드 그림은 높이 84에 폭 94부터 확장. 같은 성을 서로 다른 시간대에서 본다.
func workshop():
	var extra := floori((size.x-94)/2)
	box(-extra,0,96+2*extra,84,"122432")
	for j in 6:
		box(-extra,10*j,96+2*extra,10,["122432","163142","184354","216368","338778","6bb389"][j])
	for x in range(-43,142,12):
		box(x,0,1,57,"93ffdc22")
	for y in range(6,57,12):
		box(-extra,y,96+2*extra,1,"93ffdc22")
	for side in [-extra,80+extra]:
		box(side,23,14,38,"183540")
		for i in 3: box(side+5*i,20,4,5,"183540")
		box(side+5,29,3,7,"ffc568")
	# 조립 중인 체스판과 빈 배치 칸
	for j in 4:
		for i in 5:
			var x := 12+i*14
			var y := 40+j*9
			box(x,y,14,13,"14192c")
			box(x,y,13,8,"406169" if (i+j)%2 else "55837e")
			box(x,y,13,1,"80afa1")
			if j==3: box(x,y+8,13,4,"2b3748")
	for i in 2:
		var x := 13+i*14
		box(x,60,13,4,"192535")
		draw_texture_rect_region(CASCADE,Rect2(x,41,12,20),Rect2(3+28*(1-i),38,22,36))
	draw_texture_rect_region(CASCADE,Rect2(58,19,24,30),Rect2(145,18,48,60))
	for x in [39,53]:
		for y in [56,67]:
			box(x,y,3,2,"b4ffe7")
			box(x,y-2 if y==67 else y,2,4,"b4ffe7")
	box(43,61,8,2,"66eacd")

func calendar():
	var extra := floori((size.x-94)/2)
	box(-extra,0,96+2*extra,84,"251f41")
	for j in 5:
		box(-extra,12*j,96+2*extra,12,["211d3b","322955","51417b","805990","d38288"][j])
	for i in 15: box((i*27+5)%94,(i*13+3)%48,2,1,"ffe9ac")
	for x in [-extra,78+extra]:
		box(x,39,16,27,"382c56")
		for j in 3: box(x+6*j,36,4,5,"382c56")
		box(x+6,44,3,6,"f9b87d")
	for i in 3:
		box(9+5*i,74-5*i,76-10*i,5,"483355")
		box(9+5*i,74-5*i,76-10*i,1,"be87a4")
	box(20,18,54,47,"211629")
	box(22,20,50,43,"a86647")
	box(23,21,48,39,"e8bc7c")
	box(23,21,48,35,"ffe4aa")
	box(23,21,48,11,"b54343")
	box(23,21,48,2,"ff976c")
	box(23,32,48,2,"803439")
	for x in [29,59]:
		box(x,13,7,14,"371e36")
		box(x+2,14,3,10,"ffbb44")
		box(x+2,14,3,3,"fff5bf")
	for x in [27,61]:
		for y in [38,45,52]: box(x,y,6,2,"c79667")
	draw_texture_rect(star,Rect2(35,34,24,22),false)

func _draw():
	if scene in [Scene.WORKSHOP,Scene.CALENDAR]:
		draw_set_transform(Vector2(floorf((size.x-94)/2),0))
	if scene==Scene.WORKSHOP:
		workshop()
		return
	if scene==Scene.CALENDAR:
		calendar()
		return
	if scene==Scene.HALL:
		hall()
		return
	draw_set_transform(Vector2(floorf((size.x-180)/2),0))
	panorama()

func draw_lights():
	if scene in [Scene.WORKSHOP,Scene.CALENDAR]:
		lights.draw_set_transform(Vector2(floorf((size.x-94)/2),0))
	if scene==Scene.WORKSHOP:
		var y := 23 + roundi(2*sin(tick*TAU/24))
		lights.draw_texture_rect_region(CASCADE,Rect2(39,y,16,26),Rect2(31,38,22,36))
		for i in 3:
			glow(42+5*i,y+29+(tick/2+i*2)%6,1,2,"afffdf")
		return
	if scene==Scene.CALENDAR:
		for pos in [Vector2i(14,24),Vector2i(80,13),Vector2i(77,53)]:
			var r: int = (tick+pos.y)%24
			if r<5:
				r = 3-absi(2-r)
				glow(pos.x-r,pos.y,2*r+1,1,"fff4bb")
				glow(pos.x,pos.y-r,1,2*r+1,"fff4bb")
		return
	if scene==Scene.HALL:
		cascade_light()
		torch(67,133,0)
		torch(413,133,3)
		return
	lights.draw_set_transform(Vector2(floorf((size.x-180)/2),0))
	if scene==Scene.THRONE:
		torch(54,43,0)
		torch(126,43,3)
	else:
		var i := tick / 16
		if tick%16<4:
			var x := 60+i*19
			var y := 20-i*5
			var r := 1 if tick%16 in [0,3] else 2
			glow(x-r,y,2*r+1,1,"fff8c9")
			glow(x,y-r,1,2*r+1,"fff8c9")

func sync_chain(frame:int):
	var active := frame if frame >= 14 and frame <= 49 else 0
	if active != chain_frame:
		chain_frame = active
		lights.queue_redraw()

func pool(x,y,w,h,tint:Color,energy:float):
	tint.a = energy
	lights.draw_texture_rect(torchlight,Rect2(x-w,y-h,2*w,2*h),false,tint)

func cascade_light():
	var f := chain_frame
	if f==0:return
	# 파란 도미노 밑에서 체스판을 따라 이동하는 반사광
	if f<=33:
		var water := sin(PI*(f-13)/21.0)
		var center := 99+3*(f-14)
		pool(center,193,96,26,Color("238cff"),water*0.88)
		for i in 9:
			var x := center+(i*37)%87-44
			var y := 197+(i*5)%11
			glow(x,y,5+i%4*3,1,Color(0.42,0.9,1,water*(0.65 if i%2 else 0.38)))
	if f>=26 and f<=41:
		var heat := sin(PI*(f-25)/17.0)
		pool(207,192,86,25,Color("ff5413"),heat*0.8)
		for x in [67,413]:
			pool(x,117,68,66,Color("ff5b10"),heat*0.85)
			for i in 5:
				var h := roundi(heat*(19-abs(i-2)*5+(i*7+f*3+x)%7))
				var dx:int = x-7+i*3
				glow(dx,126-h,3,h+4,"ff5512")
				glow(dx,129-h,2,h,"ffb629")
				if h>10:glow(dx+1,121-h,2,2,"ffdc64")
	if f>=38:
		var flash := [0.12,0.22,0.4,0.64,1.0,0.76,0.54,0.4,0.28,0.17,0.1,0.05][f-38] as float
		pool(309,164,139,115,Color("ffdf6a"),flash)
		pool(308,191,119,23,Color("fff9bf"),flash)
		for x in [151,329]:
			pool(x,123,48,116,Color("ffde75"),flash*0.52)
			glow(x,86,2,66,Color(1,0.92,0.58,flash*0.65))
