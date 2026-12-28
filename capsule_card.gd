extends "res://domino_icon.gd"

const Art = preload("res://menu_art.gd")
const Layout = preload("res://reward_layout.gd")
const OPEN := .55
const FLIGHT := .40
var g
var offer: Dictionary
var pieces: Array
var t := 0.0
var ready_at := 1.1
var flight := -1.0
var destination: Control
var revealed := false

func setup(game, option:Dictionary, index:int, width:int):
	g=game
	font=g.font
	offer=option
	t=-.14*index
	pieces=Layout.arrange(offer.get("items",[]),width)
	if not pieces.is_empty(): ready_at=pieces.back().land+.14
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func finish():
	t=ready_at+.6
	revealed=true
	queue_redraw()
	set_process(false)

func collect(bag:Control):
	if pieces.is_empty(): return
	destination=bag
	get_parent().clip_contents=false
	get_parent().z_index=2
	flight=0.0
	set_process(true)

func _process(dt):
	if not is_visible_in_tree(): return
	var old:=t
	t+=dt
	if flight>=0:
		flight+=dt
		queue_redraw()
		if flight>=FLIGHT: set_process(false)
		return
	if old<.32 and t>=.32: g.sfx.play("click",-10.0,.86)
	if old<OPEN and t>=OPEN:
		g.sfx.play("ting" if offer.has("relic") else "get_item",-10.0,1.2)
	for p in pieces:
		if old<p.land and t>=p.land:
			if p==pieces.back():
				g.sfx.play("box_thud",-7.0,1.15)
				g.buzz(20,.3)
				if p.el!="": g.sfx.play(p.el,-13.0,1.2)
			else: g.sfx.play("place",-10.0,1.1)
	if t>=ready_at: revealed=true
	queue_redraw()
	if t>ready_at+.55: set_process(false)

func _draw():
	var w:=int(size.x)
	var m:=floori(w*.5)
	var relic:=offer.has("relic")
	var tone:Color=offer.cc
	if not pieces.is_empty(): tone=Color(TINT[pieces.back().el])
	box(0,0,w,128,INK)
	var trim:="58dabc" if relic else "b57847"
	if get_parent().is_hovered() and revealed: trim="ffe788"
	bevel(1,1,w-2,126,trim,3)
	bevel(3,3,w-6,122,"211b2d",2)
	box(4,4,w-8,21,"164039" if relic else "493037")
	for x in [9,w-10]: Art.rivet(self,x,14)
	box(4,25,w-8,1,trim)
	for j in 9:
		draw_rect(Rect2(4+4*j,26+j*3,w-8-8*j,78-j*3),Color(tone,.025))
	for x in [9,w-14]:
		box(x,26,5,62,"1b1422")
		box(x,28,2,60,"694757")
		for y in [27,81]: box(x-2,y,9,3,"986044")
	for j in 3:
		var y:=87+j*10
		var step:=floori((w-10)/6.0)-2+j
		for i in range(-3,3):
			var x:=m+i*step
			var dx:=m+i*(step+1)
			draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+step,y),Vector2(dx+step+1,y+10),Vector2(dx,y+10)]),Color("5c4d5e" if (i+j)%2==0 else "403547"))
	box(5,117,w-10,2,"916248")
	box(9,119,w-18,3,"502f30")
	if t<OPEN+.25: draw_capsule(m)
	if t<OPEN: return
	var title:String=tr(Rules.RELICS[offer.relic].n if relic else offer.rar)
	txt(m,19,title,"95ffda" if relic else "ffe4ad",12 if font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=w-24 else 10)
	var age:=t-OPEN
	if age<.4:
		draw_texture_rect(g.rays_tex(offer.cc),Rect2(m-42,28,84,84),false,Color(1,1,1,1-age/.4))
	if pieces.is_empty():
		draw_bonus(m,relic,age)
		return
	if pieces.size() in [3,4,5,6]:
		var top:int=pieces[0].pos.y+1
		var step:=mini(w-12,106 if top>80 or pieces.size()==6 else 74)
		bevel(m-step/2,top,step,9,"1c1324",2)
		box(m-step/2+2,top+2,step-4,5,"634254")
		box(m-step/2+2,top+1,step-4,2,"b4865b")
	for i in pieces.size(): draw_reward(pieces[i],i)

func draw_capsule(m):
	var d:=maxf(0,t-OPEN)
	var y:=roundf(-49+98*ease(clampf(t/.33,0,1),2)-6*sin(PI*clampf((t-.33)/.1,0,1)))
	var x:float=m-20+roundf(2*sin(t*100)) if t>.34 else m-20
	var tint:=Color(1,1,1,1-d/.25)
	draw_texture(g.cap_half(offer.cc,false),Vector2(x,y+24+roundf(55*d)),tint)
	draw_texture(g.cap_half(offer.cc,true),Vector2(x-roundf(60*d),y-roundf(140*d)),tint)

func draw_bonus(m,relic,age):
	var tex:Texture2D=g.charm(offer.relic,3) if relic else g.icon_x("heart",4)
	var y:=roundf(54-11*sin(PI*minf(1,age/.35)))
	draw_texture(tex,(Vector2(m,y)-tex.get_size()*.5).round())
	var lines:String=tr(g.RELIC_EFFECT[offer.relic]) if relic else tr("체력 +%d") %offer.heal
	var i:=0
	for line in lines.split("\n"):
		var px:=12
		while px>9 and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>size.x-8: px-=1
		txt(m,95+16*i,line,"ffefca" if i==0 else "81e8cd",px)
		i+=1
	for s in [-1,1]:
		var x=m+s*(30 if size.x<100 else 36)
		var r=2+roundi(2*sin(minf(age,1)*PI))
		box(x-r,52,2*r+1,1,"caffec")
		box(x,52-r,1,2*r+1,"caffec")

func draw_reward(p,i):
	var age:float=t-p.land
	if age<-.22: return
	var pos:Vector2=p.pos
	var zoom:float=p.zoom
	if flight>=0:
		var q:=clampf((flight-.08*i/maxi(1,pieces.size()-1))/.31,0,1)
		if q>=1: return
		pos=pos.lerp(destination.global_position-global_position+destination.size*0.5,q)
		pos.y-=sin(q*PI)*26
		zoom*=1-.8*q
	else:
		var drop:=clampf(1+age/.22,0,1)
		pos.y-=minf(39,pos.y-28)*(1-drop*drop)+4*sin(PI*clampf(age/.14,0,1))
		zoom*=.4+.6*drop
		var radius:=roundi(p.span*.45)
		box(p.pos.x-radius,p.pos.y-1,radius*2,4,"19121dbf")
	pos=pos.round()
	draw_set_transform(pos,0,Vector2(zoom,zoom))
	draw_piece(p,-1,0)
	draw_set_transform(Vector2.ZERO)
	if p.amount>1 and flight<0:
		bevel(pos.x-10,pos.y-5,20,12,INK,1)
		txt(pos.x,pos.y+5,"×%d"%p.amount,"fff4bd",10)
	if flight<0 and age>=0 and age<.48:
		burst(pos,p.el,age/.48,zoom)

func burst(pos,el,u,z):
	var color:=Color(TINT[el],1-u)
	for side in [-1,1]:
		for k in 3:
			var x:=roundf(pos.x+side*(8*z+u*(7+k*5)))
			var y:=roundf(pos.y-2-(6+k*5)*sin(u*PI))
			if el=="fire":
				var h:=roundf((9+7*sin(k+u*11))*(1-u))
				draw_rect(Rect2(x-2,y-h,5,h+2),color)
				draw_rect(Rect2(x-1,y-h*.5,3,h*.5+1),Color(1,.88,.25,1-u))
			elif el=="water":
				draw_line(Vector2(x-side*2,y+2),Vector2(x,y-2),color,3)
				draw_rect(Rect2(x,y-2,2,2),Color(1,1,1,1-u))
			elif el=="elec":
				if k>0: continue
				var d:float=side*(4+roundf(3*sin(39*u)))
				draw_polyline(PackedVector2Array([Vector2(x,y),Vector2(x+d,y-8),Vector2(x,y-8),Vector2(x+d,y-22*z)]),color,2)
			elif u<.5:
				draw_rect(Rect2(x,y,2,2),color)
