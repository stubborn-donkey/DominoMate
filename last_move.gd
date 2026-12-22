# 마지막 한 수. 480×270 도트 장면을 30fps 기준으로 재생한다.
extends Control

var g
var f := 0
var elapsed := 0.0
var art := Control.new()
var ending := preload("res://palace_ending.gd").new()

func begin(game):
	g = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(art)
	art.size = Vector2(480,270)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(render)
	ending.fx = art
	ending.game = g
	add_child(ending)
	ending.hide()
	resized.connect(fit)
	fit()
	if g.sfx.music_on:
		var music := AudioStreamPlayer.new()
		music.stream = preload("res://sfx/last_move.ogg")
		add_child(music)
		music.play()

func fit():
	var k = minf(size.x / 480., size.y / 270.)
	art.scale = Vector2.ONE * k
	art.position = ((size - art.size * k) / 2).round()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("100919"))

func _process(delta):
	elapsed += delta
	var next := mini(395, int(elapsed * 30.))
	if next == f: return
	for i in range(f+1,next+1):
		if i==45:g.sfx.play("break_boss",-6.,.8)
		if i in [111,126,141]:g.sfx.play("enemy_hit",-5.,.72)
		if i in [297,304,311,318]:g.sfx.play("domino",-1.,.93+(i-297)*.01)
		if i in [325,332,339]:g.sfx.play("enemy_hit",-3.,1.1-(i-325)*.02)
		if i in [332,339]:g.sfx.play("break_pawn",-3.,1.08 if i==332 else .94)
		if i==350:g.sfx.play("break_rook",-1.,.88)
	f = next
	if f >= 395:
		finish()
	else:
		art.queue_redraw()

func finish():
	if g.story != self: return
	g.story = null
	hide()
	queue_free()
	g.start_level(0)

const KING=preload("res://art/title/cascade.png")
const BODY=preload("res://art/pieces/king_none.png")
func spark(p,k):
	p=p.round()
	art.draw_circle(p,8*k,Color(1,.65,.08,.27))
	art.draw_circle(p,4*k,Color(1,.85,.28,.64))
	for d in [Vector2.RIGHT,Vector2.DOWN]:
		art.draw_line(p-d*6*k,p+d*6*k,Color("fff9bd"),2)
	art.draw_rect(Rect2(p-Vector2(1,1),Vector2(3,3)),Color.WHITE)
func mate(p,k,pose=0,alpha=1.):
	var origin=Vector2(pose%10,floori(pose/10.))*Vector2(200,80)
	art.draw_texture_rect_region(KING,Rect2((p-Vector2(18,56)*k).round(),Vector2(36,56)*k),Rect2(origin+Vector2(149,21),Vector2(36,56)),Color(1,1,1,alpha))
func line(txt,y,px=16,alpha=1.):
	txt = tr(txt)
	art.draw_string(g.font_bold,Vector2(0,y+2),txt,HORIZONTAL_ALIGNMENT_CENTER,480,px,Color("190f24",alpha))
	art.draw_string(g.font_bold,Vector2(0,y),txt,HORIZONTAL_ALIGNMENT_CENTER,480,px,Color("ffecbd",alpha))
const TROOPS=[BODY,preload("res://art/pieces/pawn_none.png"),preload("res://art/pieces/rook_none.png"),preload("res://art/pieces/bishop_none.png"),preload("res://art/pieces/knight_none.png")]
func box(x,y,w,h,c):
	art.draw_rect(Rect2(round(x),round(y),round(w),round(h)),Color(c))
func eyes(p,k,charge,horse=false):
	if charge<=0:return
	var heat=1.+sin(minf(1.,charge/12.)*PI)*1.4
	art.draw_circle(p,5*k*heat,Color(1,.025,.08,.1))
	box(p.x-k*6*heat,p.y,k*12*heat,1,Color(1,.09,.1,.4))
	for s in [-1,1]:
		if horse and s>0:continue
		var a=p+Vector2(s*2*k,0)
		box(a.x-k*1.5,a.y-k,3*k,2*k,"970c35")
		box(a.x-k,a.y-k*.6,2*k,k*1.2,"ff3538")
		box(a.x-k*.6,a.y-k*.4,k*1.2,maxf(k*.75,1.),"fff1b1")
func unit(id,x,y,k,charge,light=1.):
	var p=Vector2(round(x),round(y))
	var c=Color.WHITE.lerp(Color("543857"),smoothstep(-6.,3.,charge))*Color(light,light,light)
	box(x-k*9,y-k,18*k,k*2,"191327")
	art.draw_texture_rect(TROOPS[id],Rect2(p-Vector2(12,47)*k,Vector2(24,48)*k),false,c)
	var at=p-Vector2(0,[25,22,21,25,26][id])*k
	if id!=4:box(x-4*k,at.y-k,8*k,2*k,"211325")
	eyes(at,k,charge,id==4)
func red():
	for i in 38:
		var x=fmod(i*83+sin(i+f*.05)*6+500,480)
		var y=216-fmod(31*i+f*(.35+i%3*.24),216)
		box(x,y,1+i%2,2,Color("ff7851",.3+.26*sin(i+f*.09)))
func floor_tiles(y):
	box(0,y,480,222-y,"332336")
	for j in 4:
		var v=y+(220-y)*j*j/16.
		var h=(220-y)*(j*2+1)/16.
		for i in range(-10,10):
			var w=36+j*12
			box(241+w*i,v+1,w-2,h-2,"4a3447" if (i+j)%2 else "3d2c41")
			box(242+w*i,v+1,w-4,1,"674352")
func render():
	if f<395:
		ending.frame=64.+f*.029
		ending.scene()
		if f<102:
			var k=3.25+smoothstep(0.,77.,f)*.67
			var v=smoothstep(20.,56.,f)
			box(0,0,480,220,Color(.11,.01,.13,.64*v))
			var jewel=Vector2(240,174-29*k).round()
			art.draw_circle(jewel,75,Color(.96,.01,.17,.12*v))
			unit(0,240,174,k,f-47)
			for s in [-1,1]:
				var a=jewel
				for j in 9:
					var b=a+Vector2(12*s,round(13*sin(4*j+f*.2)))
					if j<v*9 and f<55:art.draw_line(a,b,Color("ff4560"),2)
					a=b
			if f<45:spark(jewel,1.2)
			else:
				box(234,jewel.y-6,12,12,"9f092c")
				box(237,jewel.y-4,6,8,"ff5858")
			if f>=44 and f<54:box(0,0,480,220,Color(1,.18,.25,(54-f)*.052))
			red()
			line("왕이 저주에 잠겼다.",250,16,smoothstep(9.,23.,f))
		elif f<210:
			box(0,0,480,220,"22092498")
			floor_tiles(116)
			for j in 3:box(199-j*6,108+j*3,82+j*12,3,["955365","653347","40253b"][j])
			unit(0,240,108,2.,80)
			for row in 3:
				var count=6-row
				for j in range(-count,count):
					var x=240+(j+.5)*(39+row*10)
					var delay=108+row*15+abs(j+.5)*4
					var age=f-delay
					var y=132+row*25+6*smoothstep(-5.,0.,age)
					unit([[1,3,2,1],[4,1,2,1],[2,1,1,3]][row][abs(j if j>=0 else -1-j)%4],x,y,1.4+row*.38,age,.66+row*.17)
			red()
			line("왕국의 모든 군대가 적이 되었다.",250,16,smoothstep(102.,115.,f))
		else:
			box(0,0,480,220,"1f1021c0")
			floor_tiles(126)
			for s in [-1,1]:
				for j in 3:unit(1 if j!=1 else 2,240+s*(84+j*66),133,2.,100,.49)
			red()
			if f<258:
				box(202,198,76,6,"1d1224")
				mate(Vector2(240,202+3*smoothstep(218.,241.,f)),2.25,40 if f>227 and f<249 else 0)
				line("「아버지…」",250,16,1.-smoothstep(246.,258.,f))
			else:
				box(0,0,480,150,"120e208c")
				floor_tiles(149)
				var lean=-.08*smoothstep(278.,291.,f)+.31*smoothstep(291.,297.,f)-.23*smoothstep(297.,309.,f)
				box(22,192,46,5,"1c1224")
				art.draw_set_transform(Vector2(45,195),lean)
				mate(Vector2.ZERO,1.48)
				art.draw_set_transform(Vector2.ZERO)
				for j in 7:
					var x=97+j*49
					if j<4 or f<297+j*7+(11 if j==6 else 7):box(x-21,193,32,4,"1a1123")
				for j in range(6,-1,-1):
					var x=97+j*49
					var age=f-297-j*7
					var t=clampf(age/7.,0.,1.)
					var angle=.53*t*(.5+.5*t)+.59*smoothstep(7.,17.,age)
					if j==3:angle+=.45*smoothstep(13.,21.,age)
					if j==6:angle+=.45*smoothstep(9.,18.,age)
					var pivot=Vector2(x,195)
					art.draw_set_transform(pivot,angle)
					if j<4:
						box(-20,-58,20,58,"150e1e")
						box(-18,-56,16,54,"aa875e")
						box(-18,-56,13,54,"fff0c7")
						box(-18,-29,13,27,"d8bb93")
						box(-18,-30,13,2,"503545")
						for y in [-43,-16]:box(-14,y-2,5,5,"33223b")
					else:
						art.draw_set_transform(pivot+Vector2(-5,0).rotated(angle),angle)
						var elapsed=age-(11 if j==6 else 7)
						if elapsed<0:unit(1 if j<6 else 2,-10,0,2.,100 if age<3 else -9)
						else:fracture(pivot,elapsed,j)
					art.draw_set_transform(Vector2.ZERO)
					if age>=0 and age<12:
						var pt=Vector2(x-21,153)
						spark(pt,(1.-age/12.)*(1.4 if j>=4 else .85))
						for n in 5:
							var at=pt+Vector2.from_angle(-2.8+n*.6)*age*(1.2+n%3)+Vector2(0,age*age*.13)
							box(at.x,at.y,3,3,Color("ffcf6c",1.-age/12.))
				if f<374:line("「아무리 많아도, 시작은 하나면 돼.」",250,16,smoothstep(258.,269.,f)*(1.-smoothstep(359.,374.,f)))
	if f>=379 and f<410:box(0,0,480,270,Color(.06,.035,.1,1.-abs(395.-f)/16.))

func fracture(p,t,j):
	art.draw_set_transform(Vector2.ZERO)
	var heavy=j==6
	var a=.939 if heavy else .53
	var center=p+Vector2(-15,-28).rotated(a)
	var rng=RandomNumberGenerator.new()
	rng.seed=370+j
	if t<6:
		var k=1.-t/6.
		art.draw_circle(center,34*k,Color(1,.71,.29,.36*k))
		for i in 9:
			var v=Vector2.from_angle(.3+i*TAU/9.)
			art.draw_line(center+v*6,center+v*(12+26*k),Color("ffe4a0",k),3)
	for row in 6:
		for col in 4:
			var src=Rect2(2+col*5,18+row*5,5,5)
			var b=p+Vector2(-30+col*10,-53+row*10).rotated(a)
			var vx=rng.randf_range(-2.9,3.8)+(col-1.5)*.42
			var vy=rng.randf_range(-6.1,-1.4)*(1.19 if heavy else 1.)
			var floor_y=rng.randf_range(189.,202.)
			var bounce=(-vy+sqrt(maxf(0.,vy*vy+.92*(floor_y-b.y))))/.46
			var time=maxf(0.,t-bounce)
			var y=b.y+vy*t+.23*t*t
			if time>0:y=floor_y+minf(0.,-time*1.95+.23*time*time)
			var x=b.x+vx*(minf(t,bounce)+minf(time,9.)*.42)
			var spin=rng.randf_range(-.37,.38)
			var scale_v=1.-smoothstep(16.,32.,t)*.87
			art.draw_set_transform(Vector2(round(x),round(y)),a+spin*minf(t,bounce+8),Vector2.ONE*scale_v)
			var shade=Color("fff3d1").lerp(Color("a47882"),smoothstep(2.,15.,t))
			art.draw_texture_rect_region(TROOPS[2 if heavy else 1],Rect2(-5,-5,10,10),src,shade)
	art.draw_set_transform(Vector2.ZERO)
	if t<10:spark(center,(1.-t/10.)*(2.4 if heavy else 1.6))
