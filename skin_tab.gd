extends "res://domino_icon.gd"

const GLYPHS = preload("res://domino_skin.gd").GLYPHS
const PAINT = ["ede3ca","ff7842","55d6ff","ffdc45","c391ff"]   # 마지막은 히든
const DARK = ["585260","792c26","124783","77501c","48236f"]
var index: int
var selected: bool
var unread: bool
var caption: String
var age := 0.

func setup(i, label, on, fresh, animate):
	index = i
	caption = label
	selected = on
	unread = fresh
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	age = 0. if selected and animate else .55
	set_process(age < .55)

func _process(delta):
	age += delta
	queue_redraw()
	if age >= .55:
		set_process(false)

func _draw():
	var w := roundi(size.x)
	var m := roundi(w*.5)
	var color := Color(PAINT[index])
	var rim := color if selected else Color("625963")
	var core := Color(DARK[index]) if selected else Color("342e3b")
	bevel(0,0,w,29,"130f1a",4)
	bevel(1,1,w-2,26,rim,3)
	bevel(2,2,w-4,24,core,3)
	box(5,2,w-10,1,"fff0c6" if selected else "80717b")
	box(3,17,w-6,8,Color(0,0,0,.15))
	# 보석(20점)과 글을 한 덩어리로 가운데에 둔다. 글 길이는 언어마다 달라서 재서 맞춘다.
	var px_size := 12
	var wide := font.get_string_size(tr(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,px_size).x
	if wide > w-28:   # 탭이 다섯 개면 긴 영어는 글씨를 줄임
		px_size = 10
		wide = font.get_string_size(tr(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,px_size).x
	var x := roundi(m-(22+wide)*.5)+10
	# 팔각 보석에 도미노 각인을 새긴다.
	bevel(x-10,4,20,20,"18131d",5)
	bevel(x-9,5,18,18,rim,4)
	bevel(x-8,6,16,16,Color(DARK[index]).darkened(.46),4)
	box(x-4,6,8,1,color)
	box(x-5,7,3,1,"fffac7")
	if index == 0:
		bevel(x-4,8,8,12,"f5edcf",1)
		box(x-1,10,2,2,"302235")
		box(x-4,14,8,1,"776450")
	elif index == 4:
		# 작은 왕관
		for i in [-4,-1,2]: box(x+i,9,2,6,"ffd45f")
		box(x-4,13,8,4,"ffd45f")
		box(x-4,16,8,1,"b8782c")
		box(x-1,14,2,2,"a95bff")
	else:
		for i in 11:
			for j in 11:
				var mark = GLYPHS[index][i][j]
				if mark != ".":
					var ink := color if mark == "o" else Color("fffbd6")
					if mark == "#": ink = Color("160f21")
					box(x-5+j,9+i,1,1,ink if selected else ink.lerp(Color("635863"),.2))
	txt(x+12+wide*.5,19,caption,"fff9dc" if selected else "dacec5",px_size)
	if unread:
		bevel(w-16,4,11,13,"ad3727",2)
		box(w-12,6,2,5,"fff7be")
		box(w-12,13,2,2,"fff7be")
	if selected:
		box(4,25,w-8,2,color)
		for j in 3:
			box(m-4+j,27+j,9-2*j,1,color)
	if age >= .55: return
	var p := age/.55
	var hot := Color("fffbe1")
	hot.a = 1.-p*p
	for side in [-1,1]:
		var u := roundi(m+side*(m-6)*sin(p*PI*.5))
		box(u-3,25,7,1,hot)
		box(u,23,1,5,hot)
		for j in 3:
			var px := roundi(m+side*(33+j*5))
			var y := roundi(21-p*(12+j*2))
			match index:
				0, 4:
					box(px-2,y,5,1,hot)
					box(px,y-2,1,5,hot)
				1:
					box(px+roundi(sin(p*8+j)),y,2,4,color)
					box(px,y+3,2,2,hot)
				2:
					box(px,roundi(21-sin(p*PI)*(6+j*4)),2,2,hot)
				3:
					for k in 5:
						box(px+roundi(sin(k+j+floor(p*7))*2),y+k,3,1,hot)
