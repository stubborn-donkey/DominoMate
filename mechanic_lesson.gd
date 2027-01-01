# 판에 놓인 도미노와 현재 연쇄 예측만 사용한다.
extends RefCounted

const GOLD := Color("ffda68")
const MINT := Color("84ffcf")
const TINT := {water=Color("6eeaff"),elec=Color("fff078"),fire=Color("ff9561")}
const TERRAIN := {water="water",elec="wire",fire="lava"}
const INTRO := {
	ball="구슬은 처음 부딪힌 걸 쳐",
	gate="비숍으로 버튼을 치면 문이 열려",
	key="구슬을 버튼까지 굴려 봐",
	water="물 도미노로 물길을 건너 봐",
	elec="전기 도미노로 낙뢰 자국을 쳐 봐",
	fire="불 도미노로 용암을 건너 봐",
}
const BLOCKED := {
	water="물길엔 물 도미노",
	wire="낙뢰 자국엔 전기 도미노",
	lava="용암엔 불 도미노",
	wood="석탄엔 불 도미노",
}

static func tile(m: Dictionary, c: Vector2i) -> String:
	if c.x<0 or c.y<0 or c.x>=m.W or c.y>=m.H: return ""
	return m.cells[c.y*m.W+c.x].t

static func describe(m: Dictionary, o: Dictionary) -> Dictionary:
	var kind: String = m.mechanic
	var s := {text="",key="",marks={},track=[],ready=false}
	var lines: Array = o.get("lines",[])
	var fx: Dictionary = o.get("terrain_fx",{})
	if kind=="final":
		for l in lines:
			var c := Vector2i(l.x2,l.y2)
			var t := tile(m,c)
			if t in BLOCKED and (l.k=="rock" or (t=="wire" and not fx.has(c) and not o.get("falls",[]).any(func(h): return m.doms[h.d].x==c.x and m.doms[h.d].y==c.y))):
				s.text=Rules.tl(BLOCKED[t])
				s.marks[c]=GOLD
				break
		return s
	s.text=Rules.tl(INTRO[kind])
	s.ready=o.get("efalls",[]).size()==m.enemies.size()
	if kind in ["ball","key"]:
		var ball: Dictionary = m.balls[0]
		s.marks[Vector2i(ball.x,ball.y)]=GOLD
		if not o.get("rolls",[]).is_empty():
			var roll: Dictionary = o.rolls[0]
			for point in roll.path:
				if point.x!=round(point.x) or point.y!=round(point.y): break
				s.track.append(Vector2i(point.x,point.y))
			if roll.contact.x>=0:
				s.track.append(roll.contact)
				s.marks[roll.contact]=GOLD
			if kind=="ball":
				s.text=Rules.tl("폰 뒤로 연쇄를 이어 봐") if not o.efalls.is_empty() else Rules.tl("구슬이 폰 쪽으로 굴러가게 해 봐")
	if kind in ["gate","key"]:
		var pressed: bool = o.get("press",-1.)>=0
		var door := Vector2i(-1,-1)
		for i in m.cells.size():
			if m.cells[i].t=="door": door=Vector2i(i%m.W,i/m.W)
			if m.cells[i].t in ["sw","door"]:
				s.marks[Vector2i(i%m.W,i/m.W)]=MINT if pressed else GOLD
		if pressed:
			if kind=="gate":
				s.text=Rules.tl("비숍의 다른 갈래를 문까지 이어 봐")
				for l in lines:
					var point := Vector2i(l.x2,l.y2)
					if point.distance_squared_to(door)==1 and tile(m,point)=="f":
						s.text=Rules.tl("2칸 도미노는 한 칸 건너뛰어 쳐, 문을 넘어 봐")
						s.key="big|"
						break
			elif door in s.track:
				s.text=Rules.tl("문 너머로 구슬을 이어 받아 봐")
	if kind in TERRAIN:
		var color: Color = TINT[kind]
		for c in fx: s.marks[c]=color
		if fx.is_empty():
			# 연쇄가 지형 앞에 닿았을 때만 보관함을 가리킨다.
			for l in lines:
				var c := Vector2i(l.x2,l.y2)
				var d := Vector2i(l.x2-l.x1,l.y2-l.y1)
				if tile(m,c)==TERRAIN[kind] or tile(m,c+d)==TERRAIN[kind]:
					s.key="n|"+kind
					s.marks[c if tile(m,c)==TERRAIN[kind] else c+d]=color
					break
		elif kind=="water":
			s.text=Rules.tl("건너편에서 불 나이트까지 이어 봐")
		elif kind=="fire":
			s.text=Rules.tl("건너편 석탄까지 불을 이어 봐")
	if s.ready:
		s.key=""
		s.text=Rules.tl("이제 밀어 봐!")
		if kind=="elec": s.text=Rules.tl("세 말에 전기가 통해!")
		if kind=="fire": s.text=Rules.tl("석탄에 불이 번져. 밀어 봐!")
	return s

static func draw(g, o: Dictionary) -> void:
	var s := describe(g.map,o)
	if s.text=="": return
	var canvas: Control = g.overlay
	g.guide_caption(s.text,s.marks.keys()+s.track)
	if s.ready: g.guide_push()
	var pulse := sin(g.clock*.005)
	for c in s.marks:
		var tint: Color = s.marks[c]
		var corners := PackedVector2Array()
		for off in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			corners.append(g.cpos(c.x+off.x-.5,c.y+off.y-.5).round())
		if s.marks.size()>3:
			canvas.draw_colored_polygon(corners,Color(tint,.16+.07*pulse))
		else:
			canvas.draw_polyline(corners,Color(tint,.86+.14*pulse),2)
	if s.track.size()>1:
		var line := PackedVector2Array()
		for c in s.track: line.append(g.cpos(c.x,c.y))
		canvas.draw_polyline(line,Color("251c32"),4)
		for i in range(1,line.size()): canvas.draw_dashed_line(line[i-1],line[i],GOLD,2,5)
		var f := fmod(g.clock/170.,float(line.size()-1))
		var dot := line[int(f)].lerp(line[int(f)+1],f-int(f))
		canvas.draw_circle(dot,4,Color("216299"))
		canvas.draw_circle(dot,3,Color("a6faff"))
	if s.key!="" and g.sel_key!=s.key:
		for j in g.dock.count:
			if g.dock.items[g.dock.first+j].k != s.key: continue
			var rect: Rect2 = g.dock.cells[j].get_global_rect()
			for i in 6:
				canvas.draw_rect(Rect2(rect.get_center().x-6+i,rect.position.y-18+i*2+round(pulse*2),13-2*i,2),TINT.get(g.map.mechanic,GOLD))
