extends Control

# 보관함과 보상 카드가 공유하는 기본 도미노 그림
var font: Font
const INK="160f1c"
const TINT={"":"ffdb85","fire":"ff763c","water":"4ddfff","elec":"ffdc35"}
func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))
func bevel(x,y,w,h,c,b=2):
	box(x+b,y,w-2*b,h,c)
	box(x,y+b,w,h-2*b,c)
func txt(x,y,s,c,sz=11):
	s=tr(s)
	var w=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(font,Vector2(round(x-w/2),y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color(c))
func draw_piece(p,x,y):
	var e=["","fire","water","elec"].find(p.el)
	var c=["efdfb3","ff6332","329eff","ffcd32"][e]
	var side=["997655","aa271c","144794","b36618"][e]
	var shine=["fff8e2","ffac50","83edff","ffed87"][e]
	var ink="1c1324"
	var fork=p.k=="split"
	var long=p.k=="big"
	var w=14 if long else 18
	var h=28 if long else 23
	var l=x-w/2
	var top=y-h
	if fork:
		for style in [0,1,2]:
			var b=1 if style==0 else 0
			var dx=2 if style==1 else 0
			var dy=-2 if style==1 else 0
			var paint=[ink,side,c][style]
			bevel(x-6-b+dx,y-14-b+dy,13+b*2,14+2*b,paint,1)
			for s in [-1,1]:
				for j in 10:
					box(x+s*j-4-b+dx,y-14-j-int(j*.33)-b+dy,8+2*b,8+2*b,paint)
		for s in [-1,1]:
			box(x+s*9-4,y-28,8,2,shine)
			box(x+s*9-2,y-25,4,4,ink)
	else:
		bevel(l-1,top-3,w+5,h+4,ink)
		bevel(l+2,top-2,w+1,h,side,1)
		bevel(l,top-2,w+2,4,shine,1)
		bevel(l,top,w,h,c,1)
		box(l,top+1,1,h-2,shine)
		for j in (2 if long else 1):
			var px=x-2+(j*5-2 if long else 0)
			var py=top+2+((1-j)*4 if long else 0)
			box(px,py,4,4,ink)
		box(l+2,y-14,w-4,1,ink)
	if e:
		var glyph=preload("res://domino_skin.gd").GLYPHS[e]
		for i in 11:
			for j in 11:
				var k=glyph[i][j]
				if k!=".":
					box(x-5+j,y-12+i,1,1,ink if k=="#" else ("fffadc" if k=="*" else ["","ff961f","5affff","ffec34"][e]))
