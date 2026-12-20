extends RefCounted

# 한 칸, 두 칸, 갈래의 외곽선까지 포함한 폭. 배치 전용 복사본만 정렬한다.
const WIDTH := {"n":24, "big":20, "split":32}

static func arrange(items: Array, width: int) -> Array:
	var pieces := []
	var groups := {}
	for item in items:
		var key: String = item[0]+":"+item[1]
		if items.size()>6 and groups.has(key):
			groups[key].amount += 1
			continue
		var priority := int(item[1]!="")*2 + int(item[0]!="n")
		var p := {k=item[0],el=item[1],amount=1,priority=priority,order=pieces.size()}
		groups[key] = p
		pieces.append(p)
	pieces.sort_custom(func(a,b):
		return a.priority < b.priority if a.priority!=b.priority else a.order>b.order)
	var n := pieces.size()
	if n == 0: return []
	var rows := 1 if n<=2 else (2 if n<=6 else 3)
	var at := 0
	for row in rows:
		var back := row==0 and rows==2
		var count := floori(float(n-at)/(rows-row))
		if n==3 and back: count=2
		var spread: bool = n==3 and width>=120 and pieces[0].k!="split" and pieces[1].k!="split"
		var base := 92 if rows==1 else (107 if not back else (83 if spread else 66))
		if rows==3: base=51+row*28
		var line := pieces.slice(at,at+count)
		at += count
		# 세 개 중 마지막에 착지할 블록을 가운데 놓는다.
		if count==3: line.insert(1,line.pop_back())
		var gap := 4 if width>100 else 2
		var total := 0.0
		for p in line:
			var target := 1.0 if back else 1.12
			if rows==1: target=1.6
			elif rows==3: target=.73
			elif spread and back: target=1.12
			elif not back and p==pieces.back(): target=1.5 if spread and p.k!="split" else 1.23
			p.zoom=target
			total+=WIDTH[p.k]*target
		var ratio := minf(1.0,(width-12-gap*(count-1))/total)
		var space := 0.0
		for p in line:
			p.zoom*=ratio
			p.span=WIDTH[p.k]*p.zoom
			space+=p.span
		var spacing := 0.0
		if count>1:
			spacing=minf(50.0 if spread else 10.0,(width-12-space)/(count-1))
		var x := (width-space-spacing*(count-1))*.5
		for p in line:
			p.pos=Vector2(roundf(x+p.span*.5),base)
			x+=p.span+spacing
	for i in n:
		var p=pieces[i]
		p.land=.83+i*minf(.08,.42/maxi(1,n-1))
		if i==n-1 and n>1: p.land+=.09
	return pieces
