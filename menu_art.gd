extends RefCounted

# 메뉴의 나무 틀과 금속 모서리. 터치 영역은 기존 컨테이너가 맡는다.
static func rect(c, x, y, w, h, color):
	c.draw_rect(Rect2(x,y,w,h), Color(color))

static func rivet(c, x, y):
	rect(c,x-2,y-1,5,4,"42202a")
	rect(c,x-1,y-2,3,4,"f4ac51")
	rect(c,x-1,y-2,2,2,"fff3b1")
	rect(c,x-1,y+1,3,1,"ab5831")

static func frame(c):
	var w = int(c.size.x)
	var h = int(c.size.y)
	rect(c,1,1,w-2,h-2,"803a2d")
	rect(c,2,2,w-4,h-4,"ac5732")
	rect(c,3,3,w-6,h-6,"743429")
	rect(c,6,5,w-12,h-10,"1c121d")
	rect(c,7,6,w-14,h-12,"41222b")
	rect(c,8,7,w-16,27,"673329")
	rect(c,8,34,w-16,1,"b76a39")
	rect(c,8,35,w-16,2,"241420")
	for x in [3,w-6]:
		for y in range(25,h-22,37):
			rect(c,x,y,2,18,"602a26")
			rect(c,x+1,y+6,1,9,"a44c2d")
	for x in [0,w-8]:
		for y in [0,h-8]:
			var l = x if x==0 else x-10
			rect(c,l,y,18,8,"351a1a")
			rect(c,l+1,y+1,16,5,"c57b3c")
			rect(c,l+1,y+1,16,1,"ffdf82")
			rect(c,x+1,y+6 if y==0 else y-9,6,11,"bd7137")
			rect(c,x+2,y+6 if y==0 else y-9,1,10,"f6bd5e")
			rivet(c,x+4,y+4)

static func heading(c, font, title):
	var w = int(c.size.x)
	rect(c,0,0,w,22,"190f19")
	rect(c,1,1,w-2,18,"753829")
	rect(c,2,2,w-4,2,"bd6934")
	rect(c,2,5,w-4,3,"904329")
	rect(c,1,18,w-2,2,"b46235")
	for x in [10,w-20]:
		rect(c,x,0,10,21,"411b20")
		rect(c,x+1,1,8,19,"b36935")
		rect(c,x+2,1,2,19,"ffcf67")
		rivet(c,x+5,10)
	c.draw_string(font,Vector2(0,15),Rules.tl(title),HORIZONTAL_ALIGNMENT_CENTER,w,11,Color("ffe5a2"))

static func medals(c, font, tray, origin := Vector2.ZERO, width := 0):
	var w := width if width > 0 else int(c.size.x)
	var labels := [Rules.tl("모두 처치"), Rules.tl("%d개 이하") % tray.goal_count, Rules.tl("첫 도전")]
	var over: bool = tray.placed > tray.goal_count and not (tray.earned & 4)
	c.draw_set_transform(origin)
	rect(c,0,0,w,78,"170f1a")
	rect(c,1,1,w-2,75,"311d28")
	for i in 3:
		var x := floori((i+.5)*w/3)
		var bit: int = Rules.STAR_ORDER[i]
		var done: bool = (tray.earned & bit) != 0
		var missed: bool = bit == 2 and not done and (tray.failed or (tray.earned & 1) != 0)
		var warning := bit == 4 and over
		var edge := "bc7535" if done else ("b85e50" if missed or warning else "69404a")
		if i: rect(c,floori(i*w/3),8,1,42,"643634")
		rect(c,x-17,6,34,28,edge)
		rect(c,x-18,8,36,24,edge)
		rect(c,x-16,7,32,26,"211320")
		rect(c,x-17,9,34,22,"211320")
		c.draw_set_transform(origin+Vector2(x-11,10),0,Vector2(2,2))
		tray.star(0,1,"a85724" if done else "241522","a85724" if done else "241522",c)
		tray.star(0,0,"ffbf36" if done else "3f2934","fff09a" if done else "a78068",c)
		c.draw_set_transform(origin)
		if missed:
			for j in 12:
				rect(c,x-12+2*j,29-2*j,4,4,"211320")
				rect(c,x-12+2*j,28-2*j,3,3,"ff9379")
		if warning:
			rect(c,x+7,17,14,16,"211320")
			rect(c,x+8,18,12,14,"d2693a")
			rect(c,x+13,20,2,6,"fff0c2")
			rect(c,x+13,28,2,2,"fff0c2")
		c.draw_string(font,Vector2(x-32,49),labels[i],HORIZONTAL_ALIGNMENT_CENTER,64,11,Color("ff9880" if missed or warning else "fff0d3"))
	rect(c,6,55,w-12,1,"784134")
	var status := Rules.tl("현재 배치  %d / %d개") % [tray.placed,tray.goal_count]
	if over: status = Rules.tl("%d / %d개  ·  %d개 회수 필요") % [tray.placed,tray.goal_count,tray.placed-tray.goal_count]
	c.draw_string(font,Vector2(0,70),status,HORIZONTAL_ALIGNMENT_CENTER,w,11,Color("ffad88" if over else "ffcf79"))
	c.draw_set_transform(Vector2.ZERO)

static func notice(c: Control):
	var w := int(c.size.x)
	var h := int(c.size.y)
	rect(c,0,2,w,h-2,"1b111c")
	rect(c,2,0,w-4,h,"1b111c")
	rect(c,1,2,w-2,h-4,"ac623a")
	rect(c,3,1,w-6,1,"ffcf72")
	rect(c,3,3,w-6,h-6,"46242a")
	rect(c,4,4,w-8,1,"68382d")
	for x in [8,w-9]:
		rivet(c,x,h/2)
