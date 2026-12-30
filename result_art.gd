extends Control

const W := 212
const H := 258
const Art = preload("res://menu_art.gd")
var result
var portraits := []
var standing := []
var highlights := {}
var single := false   # 버튼이 하나뿐이면 버튼 두 줄 사이의 칸막이를 그리지 않음

func setup(owner_result) -> void:
	result = owner_result
	size = Vector2(W,H)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	load_portraits()

func load_portraits() -> void:
	for e in result.game.map.enemies:
		var kind := "queen" if e.get("kind","") == "mid" else Pieces.kind(e.type)
		var el := Sprites.elem(e)
		var path := "res://art/pieces/%s_%s.png" % [kind, "none" if el == "" else el]
		var tex:Texture2D = load(path)
		if not e.get("dead",false):
			standing.append(portraits.size())
			if e.type == "boss":
				# 어두운 십자가와 화관이 성문에 묻히지 않게 실루엣을 밝힌다.
				var img := tex.get_image()
				for y in img.get_height():
					for x in img.get_width():
						if img.get_pixel(x,y).a > .5:
							img.set_pixel(x,y,Color("ffe096"))
				highlights[portraits.size()] = ImageTexture.create_from_image(img)
		portraits.append(tex)

func box(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),Color(col))

func label(s,y,px,col):
	s=tr(s)
	draw_string(result.game.font,Vector2(1,y+2),s,HORIZONTAL_ALIGNMENT_CENTER,W,px,Color("1d101d"))
	draw_string(result.game.font,Vector2(0,y),s,HORIZONTAL_ALIGNMENT_CENTER,W,px,Color(col))

const LAND := 1.86
const CROWN := [
	"...........o...........",
	"..........oyo..........",
	".........oywyo.........",
	".oo.......oyo.......oo.",
	"oyyo.....oywyo.....oyyo",
	".owyoo..oywwyyo..ooyyo.",
	".owygyooyyygyyyooygygo.",
	"..oygyyyyggrggyyyyygo..",
	"..owgyyyggrwrggyyygoo..",
	"..owyygyyggrggyygyygo..",
	"...ogggyyyyryyyygggo...",
	"...owwwyyyyyyyyyyyyo...",
	"...oyyggrgggggrggggo...",
	"...ogggggggggggggggo...",
	"....ooooooooooooooo...."
]
const METAL := {"o":"3b1922","g":"d5771d","y":"ffcb39","w":"fffac1","r":"e72d31"}

func recoil(t:float) -> float:
	var y:=0.
	if result.failed:
		var phase:=clampf((t-.38)/.18,0.,1.)
		return roundf(4*sin(TAU*phase)*(1-phase))
	for i in 3:
		if result.earned & result.BITS[i]:
			var u:=clampf((t-result.star_time(i))/.16,0.,1.)
			y+=4.5*sin(TAU*u)*(1-u)
	if result.earned==7:
		var u:=clampf((t-LAND)/.23,0.,1.)
		y+=6.*sin(TAU*u)*(1-u)
	return roundf(y)

func glint(x,y,r):
	box(x-r,y,2*r+1,1,"ffdf6b")
	box(x,y-r,1,2*r+1,"ffdf6b")
	box(x-1,y-1,3,3,"fff9df")

const COURT = preload("res://art/title/court.png")
const INK := "160f20"

func crest(t:float, gilded:bool):
	if not gilded:
		# 가운데 도미노 인장
		for side in [-1,1]:
			draw_set_transform(Vector2(106+side*6,16),side*.32)
			box(-6,-11,12,23,INK)
			box(-5,-10,10,19,"af8558")
			box(-5,-10,9,17,"fff1c0")
			box(-2,-7,3,3,INK)
			box(-4,-2,7,1,INK)
		draw_set_transform(Vector2.ZERO)
		return
	var u:=clampf((t-1.55)/(LAND-1.55),0.,1.)
	var y0:=roundi(-38+36*u*u-4*sin(PI*clampf((t-LAND)/.19,0,1)))
	for y in CROWN.size():
		for x in CROWN[y].length():
			var c:String=CROWN[y][x]
			if c!=".":box(83+2*x,y0+2*y,2,2,METAL[c])
	sparks(Vector2(106,21),t-LAND,18)
	if t>LAND:
		for i in 8:
			var r:=roundi(5*sin(PI*clampf((t-LAND-i*.11)/.34,0.,1.)))
			if r>0:glint([88,128,55,158,9,203,10,202][i],[7,9,7,7,46,46,236,236][i],r)

func tower(x:int,t:float,gold:bool):
	# 성벽 양쪽의 중립 도미노가 타격에 반응한다.
	var tilt:=0.
	if result.failed:
		tilt=sin(clampf((t-.64)/.52,0.,1.)*TAU)*.12
	draw_set_transform(Vector2(x,49),tilt)
	box(-13,-35,26,37,INK)
	box(-11,-37,22,3,INK)
	box(-11,-34,22,34,"99652f" if gold else "84768a")
	box(-11,-35,19,31,"ffcb49" if gold else "ebd7aa")
	box(-11,-35,19,3,"fffad2")
	box(-11,-32,2,26,"fff3bf")
	box(-5,-29,7,7,INK)
	box(-8,-19,13,2,INK)
	box(9,-31,2,21,"cc902d" if gold else "b39c86")
	draw_set_transform(Vector2.ZERO)

func frame(t:float, gilded := false, trim := 0):
	var gold:bool=gilded or (result.earned==7 and t>=result.star_time(2))
	var rim:="ffed8f" if gold else "a39faa"
	var mid:="ecaa2e" if gold else "5e5a75"
	var shade:="88401d" if gold else "373046"
	var accent:="ff8860" if result.failed else ("ffe27c" if gold else "74eed3")
	# 도미노 탑 사이의 계단식 아치
	box(5,48,202,204-trim,INK)
	box(9,51,194,205-trim,INK)
	box(11,52,190,202-trim,shade)
	for i in 5:
		var inset:=65-i*12
		box(inset,13+i*6,W-2*inset,14,INK)
		box(inset+2,15+i*6,W-2*inset-4,11,rim)
		box(inset+2,17+i*6,W-2*inset-4,10,mid)
		box(inset+6,19+i*6,W-2*inset-12,10,shade)
	box(28,41,156,14,shade)
	box(15,47,182,127,INK)
	draw_texture_rect(COURT,Rect2(16,49,180,90),false,Color("ffe9da"))
	# 원근감 있는 체스판
	for row in 3:
		var y:=115+row*7
		for i in range(-5,5):
			var x:=106+i*(15+row)
			var dx:=106+i*(16+row)
			var color:="51465e" if (i+row)%2==0 else "958495"
			draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+15+row,y),Vector2(dx+16+row,y+7),Vector2(dx,y+7)]),Color(color))
	box(15,136,182,34,"211725")
	box(16,137,180,2,mid)
	for x in [12,189]:
		for j in 6:
			box(x,54+j*14,11,13,mid)
			box(x,54+j*14,11,2,rim)
			box(x+7,56+j*14,4,11,shade)
		box(x-4,132,19,6,INK)
		box(x-3,132,17,3,rim)
		box(x-3,135,17,3,mid)
	# 테마색이 비치는 성문
	for i in 12:
		var glow:=Color(accent)
		glow.a=.018
		draw_rect(Rect2(25+i*4,53+i*2,162-i*8,61-i*2),glow)
	for x in [21,191]:
		tower(x,t,gold)
		box(x-16,45,32,11,INK)
		box(x-15,46,30,3,rim)
		box(x-15,49,30,4,mid)
		box(x-13,53,26,2,shade)
		Art.rivet(self,x,50)
	for x in [7,192]:
		for y in ([151,240-trim] if single else [151,207,240]):
			box(x,y,13,12,INK)
			box(x+1,y+1,11,9,mid)
			Art.rivet(self,x+6,y+5)
	for y in ([170,252-trim] if single else [170,214,252]):
		box(15,y,182,2,mid)
		box(15,y,182,1,rim)
	box(37,27,138,20,INK)
	box(39,29,134,16,"4f3030" if gold else "272035")
	for x in [44,167]:Art.rivet(self,x,37)
	label(result.caption,42,12,"ffe8ab")
	crest(t,gold)
	if not result.failed:label(result.heading,71,20,accent)

func wave(p:Vector2,age:float):
	if age<0 or age>.32:return
	var u:=age/.32
	var r:=12.+43.*(1.-(1.-u)*(1.-u))
	var pts:=PackedVector2Array()
	for i in 33:
		pts.append((p+Vector2.from_angle(i*TAU/32)*Vector2(r,r*.65)).round())
	draw_polyline(pts,Color(1.,.62,.12,.9*(1-u)),4.-3.*u)
	draw_polyline(pts,Color(1.,1.,.8,.95*(1-u)),1.)

func sparks(p:Vector2, age:float, count:int):
	if age<0 or age>.44:return
	var u:=age/.44
	for i in count:
		var a:=i*TAU/count
		var v:=Vector2.from_angle(a)
		var q:=(p+v*(8+(1-pow(1-u,2))*(17+i%4*4))+Vector2.DOWN*15*u*u).round()
		draw_line(q,(q+v*(1-u)*7).round(),Color(1,.69 if i%2 else .96,.36,1-u),2)

func stars(t:float):
	for i in 3:
		var age:float=t-result.star_time(i)
		var p:=Vector2(106+46*(i-1),91 if i==1 else 97)
		var r:=19 if i==1 else 16
		var bit:int=result.BITS[i]
		var lit:bool=result.record & bit != 0
		var fresh:bool=result.earned & bit != 0
		var slot=result.game.icon_tex("star_e")
		draw_texture_rect(slot,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false)
		if not lit or (fresh and age<-.14):continue
		var k:=1.0
		if fresh:
			k+=.7*(1-smoothstep(-.14,0.,age))-.16*sin(PI*clampf(age/.14,0,1))
		var half:=roundf(r*k)
		var off:=Vector2.UP*roundf((k-1)*22)
		draw_texture_rect(result.game.icon_tex("star"),Rect2(p+off-Vector2.ONE*half,Vector2.ONE*half*2),false)
		if fresh:
			wave(p,age)
			sparks(p,age,14)

func remaining(t:float, base_y := 129, max_h := 68, brightness := 1.0):
	# 실제 남은 말만 체스판에 착지한다. 한꺼번에 몰리지 않게 중심부터 펼친다.
	var n:=standing.size()
	var gap:=mini(40,floori(154./maxi(1,n)))
	for i in n:
		var idx:int=standing[i]
		var tex:Texture2D=portraits[idx]
		var e:Dictionary=result.game.map.enemies[idx]
		var x:=roundf(106+(i-(n-1)*.5)*gap)
		var z:=absf(i-(n-1)*.5)
		var delay:=.38+minf(.26,z*.08)
		var u:=clampf((t-delay+.23)/.23,0.,1.)
		if u==0:continue
		var h:=mini(max_h + (2 if e.type=="boss" else 0),gap*2)
		var w:=roundf(h*tex.get_width()/float(tex.get_height()))
		var bounce:=sin(PI*clampf((t-delay)/.15,0,1))
		var y:=roundf(base_y-10*(1-u*u)-4*bounce)
		var r:=mini(gap-2,int(w*.8))
		if result.failed:
			# 남은 말 아래에 한 겹 더 넓은 접지 그림자를 깐다.
			draw_rect(Rect2(x-roundf(r*.5)-3,base_y-3,r+6,6),Color("1b102887"))
			var radius := minf(gap*.58, h*.29)
			for j in 6:
				draw_circle(Vector2(x,y-h*.4).round(),radius*(1.-.12*j),Color(1.,.80,.38,.048*u))
		box(x-roundf(r*.5),base_y-2,r,4,"221725")
		var angle:=sin(TAU*clampf((t-.60)/.55,0,1))*.12
		draw_set_transform(Vector2(x,y),angle)
		var dest:=Rect2(-floorf(w*.5),-h,w,h)
		if highlights.has(idx):
			for d in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
				draw_texture_rect(highlights[idx],Rect2(dest.position+d,dest.size),false,Color(1,1,1,u))
		draw_texture_rect(tex,dest,false,Color(brightness,brightness,brightness,u))
		draw_set_transform(Vector2.ZERO)
		if t>=delay and t<delay+.27:
			var p:=(t-delay)/.27
			for s in [-1,1]:
				var q:=Vector2(x+s*(r*.45+13*p),base_y-1-7*sin(PI*p)).round()
				draw_rect(Rect2(q,Vector2(3,2)),Color(1,.62,.23,1-p))

func trophies(t:float):
	var n:=portraits.size()
	var step:=mini(22,floori(156./maxi(1,n)))
	for i in n:
		var x:=roundf(W*.5+(i-(n-1)*.5)*step)
		var tex:Texture2D=portraits[i]
		var h:=mini(22,step+6)
		var w:=roundf(h*tex.get_width()/float(tex.get_height()))
		var hit:=smoothstep(1.02+i*.042,1.19+i*.042,t)
		var y:=roundf(134-h-3*sin(hit*PI))
		box(x-5,133,10,2,"8c481f")
		box(x-4,133,8,1,"ffda68")
		draw_texture_rect(tex,Rect2(x-floorf(w*.5),y,w,h),false)
		if hit>.3 and hit<.9:glint(x+5,y+4,2)

# 왕관이 닿을 때 이번 판의 세 조건을 모두 달성한 경우에만 각인한다.
func perfect_stamp(t:float) -> void:
	var age:=t-LAND
	var scale_factor:=1.+.32*(1.-smoothstep(-.12,0.,age))-.08*sin(PI*clampf(age/.16,0,1))
	draw_set_transform(Vector2(106,124),0.,Vector2.ONE*scale_factor)
	box(-48,-8,96,19,"301622")
	box(-45,-9,90,18,"ffcb45")
	box(-43,-7,86,14,"612426")
	draw_string(result.game.font,Vector2(-43,5),"PERFECT",HORIZONTAL_ALIGNMENT_CENTER,86,12,Color("fff1aa"))
	for side in [-1,1]:
		glint(49*side,0,3)
	draw_set_transform(Vector2.ZERO)

func _draw():
	var t:float=result.t
	frame(t)
	if result.failed:
		remaining(t,130,80,1.12)
	else:
		stars(t)
		if result.earned==7 and t>=LAND-.12:
			perfect_stamp(t)
		else:
			trophies(t)
	if result.failed or result.earned == 7:
		label(result.detail,159,12,"ffdfa7")
	else:
		stage_summary()

# 별 칸과 같은 누적 기록을 사용한다. 배치 수만 이번 판 기준이다.
func stage_summary() -> void:
	var missing_first: bool = (result.record & 2) == 0
	var missing_goal: bool = (result.record & 4) == 0
	var ratio := "%d/%d" % [result.placed_count, result.goal_count]
	var font: Font = result.game.font_bold
	var numbers := font.get_string_size(ratio, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var hint := tr("첫 도전") if missing_first else ""
	var hint_width := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var width := numbers + 16 + (17 if missing_goal else 0)
	if missing_first:
		width += 45 + hint_width
	var x := roundf((W-width)*.5)
	var empty_star: Texture2D = result.game.icon_tex("star_e")
	if missing_goal:
		draw_texture(empty_star,Vector2(x,148))
		x += 17
	box(x,145,11,18,"120d20")
	box(x+1,146,9,16,"c39e65")
	box(x+1,146,8,14,"fff1bb")
	box(x+3,149,4,3,"3a2330")
	box(x+1,154,8,1,"765030")
	x += 16
	draw_string(font,Vector2(x,159),ratio,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffb49a" if missing_goal else "ffdf99"))
	if missing_first:
		x += numbers + 13
		box(x,146,1,17,"694756")
		draw_texture(empty_star,Vector2(x+13,148))
		draw_string(font,Vector2(x+32,159),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffb49a"))
