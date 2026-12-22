extends "res://domino_icon.gd"

const FaceArt = preload("res://domino_skin.gd")
const NAMES = {pawn="폰",bishop="비숍",knight="나이트",rook="룩"}
const FALL = {pawn="앞으로 한 칸",bishop="앞 대각선 두 곳",rook="직선 첫 대상"}
const GOLD = Color("ffcf54")
const MINT = Color("85eedb")
var pc: String
var weak: String
var immune: String
var caption: String
var detail: String
var cell: Vector2i
var source: Vector2i
var paths: Array[Dictionary] = []
var body: Vector2
var right: bool
var boss: bool
var cycling: bool
var grid: Array
var axis: Vector2
var detached := false

func begin(game, e: Dictionary) -> void:
	cell = Vector2i(e.x,e.y)
	var foe: Dictionary = Rules.FOES[e.type]
	boss = e.type == "boss"
	cycling = e.has("cyc")
	pc = e.get("pc",foe.get("pc","pawn"))
	immune = e.get("imm",foe.get("imm",""))
	weak = e.get("weak",foe.get("weak",""))
	grid = game.GLYPH.get(pc,[])
	if boss:
		caption = "퀸" if e.get("kind","") == "mid" else "킹"
		detail = tr("체력 %d  ·  추가타 없음") % e.hp
	else:
		caption = (tr(Rules.EL[immune].n)+" " if immune else "") + tr(NAMES[pc])
		detail = FALL.get(pc,"")
	size = Vector2(card_width(174,44),48 + (26 if weak or immune else 0))
	paths.clear()
	if pc == "knight" and not boss:
		size = Vector2(card_width(186,54),76 if weak or immune else 58)
		set_source(game,game.screen_dir(cell,Vector2.DOWN),false)
	queue_redraw()

func text_w(s: String, px := 11) -> float:
	return font.get_string_size(tr(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

# 맨 아래 줄 폭: 약점 그림 (순환) 면역 그림
func traits_width() -> float:
	var w := 0.0
	if weak: w += text_w("약점")+26 + (text_w("순환")+4 if cycling else 0.0)
	if immune: w += text_w("면역")+26 + (10 if weak else 0)
	return w

# 글이 길면(영어) 정보판을 글에 맞춰 넓힘
func card_width(base: int, cut: int) -> int:
	var texts := [text_w(caption,13),text_w(detail),traits_width()]
	if pc == "knight" and not boss:
		texts.append_array([text_w("공격이 오는 쪽으로 끌기"),text_w("타격할 칸 없음"),text_w(tr("쓰러질 때 타격 %d칸") % 8)])
	return maxi(base,cut+16+ceili(texts.max()))

func set_source(game, dir: int, dragged := true) -> void:
	if boss or pc != "knight": return
	source = Rules.D8[dir]
	paths.clear()
	for offset: Vector2i in Rules.knight_cells(-source):
		var stop := Rules.knight_obstacle(game.map,cell,offset)
		var bend := Vector2i(offset.x,0) if absi(offset.x)==2 else Vector2i(0,offset.y)
		var target := cell+offset
		var inside: bool = target.x>=0 and target.y>=0 and target.x<game.map.W and target.y<game.map.H
		paths.append({offset=offset,bend=bend,stop=stop,inside=inside})
	detail = "공격이 오는 쪽으로 끌기"
	if dragged:
		var count := 0
		for path in paths:
			if path.inside and path.stop == Vector2i.ZERO: count += 1
		detail = tr("쓰러질 때 타격 %d칸") % count if count else "타격할 칸 없음"
	queue_redraw()

func at(game, offset: Vector2i) -> Vector2:
	return game.cpos(cell.x+offset.x,cell.y+offset.y).round()

func locate(game) -> void:
	var vp: Vector2 = get_viewport_rect().size
	body = game.cpos(cell.x,cell.y,0.5).round()
	var limit := vp-size-Vector2(6,44)
	var gap := 38 if boss else 32
	var left_x := body.x-gap-size.x
	var right_x := body.x+gap
	right = right_x<=limit.x or left_x<6
	detached = false
	if not paths.is_empty():
		axis = (at(game,Vector2i.RIGHT)-at(game,Vector2i.ZERO)).normalized()
		if left_x>=6 and right_x<=limit.x:
			right = at(game,source).x>=body.x
	var y := clampf(body.y-size.y/2,6,limit.y)
	position = Vector2(clampf(right_x if right else left_x,6,limit.x),y).round()
	if paths:
		# 정보판이 공격 위치나 도착 칸에 겹칠 때만 빈 모서리로 옮긴다.
		var marks := [body,at(game,source)]
		for path in paths:
			if path.stop != Vector2i.ZERO:
				marks.append(at(game,path.stop))
			elif path.inside:
				marks.append(at(game,path.offset))
				marks.append(at(game,path.bend))
		var best := INF
		for corner in [position,Vector2(limit.x,6),Vector2(6,limit.y),limit,Vector2(36,6)]:
			var rect := Rect2(corner,size).grow(24)
			var cost := 0.0
			for mark in marks:
				if rect.has_point(mark): cost += 1
			if cost < best:
				best = cost
				position = corner
			if best == 0: break
		detached = absf(position.y+size.y/2-body.y)>size.y/2 or absf(position.x+size.x/2-body.x)>size.x/2+gap+2
	queue_redraw()

func draw_routes(game) -> void:
	if paths.is_empty(): return
	var canvas: Control = game.overlay
	var origin := at(game,Vector2i.ZERO)
	var from := at(game,source)
	var v := (origin-from).normalized()
	var tip := origin-v*9
	for width in [6,3]:
		var color := Color(INK) if width==6 else MINT
		canvas.draw_line(from,tip,color,width)
		for side in [-1,1]:
			canvas.draw_line(tip+v,tip-v*8+side*v.orthogonal()*6,color,width)
	for path in paths:
		var stop: Vector2i = path.stop
		if stop != Vector2i.ZERO:
			var hit := at(game,stop)
			canvas.draw_dashed_line(origin,hit,Color("ff8766"),2,4)
			for d in [Vector2(5,5),Vector2(5,-5)]:
				canvas.draw_line(hit-d,hit+d,Color(INK),4)
				canvas.draw_line(hit-d,hit+d,Color("ff7754"),2)
			continue
		if not path.inside: continue
		var target: Vector2i = cell+path.offset
		var elbow := at(game,path.bend)
		canvas.draw_dashed_line(origin,elbow,GOLD,2,4)
		canvas.draw_dashed_line(elbow,at(game,path.offset),GOLD,2,4)
		var pts := PackedVector2Array()
		for q in [Vector2(.08,.08),Vector2(.92,.08),Vector2(.92,.92),Vector2(.08,.92),Vector2(.08,.08)]:
			pts.append(game.board.to_screen(Vector3(target.x+q.x,0.03,target.y+q.y)).round())
		canvas.draw_colored_polygon(pts,Color(1,.77,.2,.21))
		canvas.draw_polyline(pts,Color(INK),4)
		canvas.draw_polyline(pts,GOLD,2)

func element(x:int,y:int,key:String):
	var glyph = FaceArt.GLYPHS[FaceArt.ELEMENTS.find(key)]
	for i in 11:
		for j in 11:
			var k = glyph[i][j]
			if k != ".":
				var c = TINT[key] if k=="o" or key=="elec" else "fff8ce"
				box(x+j*2,y+i*2,2,2,INK if k=="#" else c)

func _draw():
	var h := int(size.y)
	var w := int(size.x)
	var rim := "f4bb59" if boss else "c98d47"
	bevel(0,2,w,h,INK,4)
	bevel(0,0,w,h,rim,4)
	bevel(2,2,w-4,h-4,"35212a",3)
	var py := clampi(int(body.y-position.y),10,h-10)
	if not detached:
		for i in range(1,7):
			box(-i if right else w+i-1,py-7+i,1,15-2*i,rim)
	var cut := 54 if paths else 44
	box(cut,6,1,h-12,"785043")
	var mid := int((w+cut)/2)
	txt(mid,18,caption,TINT[immune],13)
	txt(mid,36,detail,"fff0d3",11)
	if boss:
		for x in range(3):
			box(10+x*10,16 if x==1 else 19,5,6,"ffdf82")
		bevel(11,24,23,8,"e89a37",2)
		box(13,33,19,2,"ffdf82")
		box(20,25,5,5,"be73ff" if caption=="퀸" else "ff6243")
		if caption=="킹":
			box(21,10,3,9,"ffdf82")
			box(18,12,9,3,"ffdf82")
	elif paths:
		for x in range(-2,3):
			for y in range(-2,3):
				var q := Vector2i(x,y)
				var color = INK
				if q==Vector2i.ZERO: color="fff0c7"
				if q==source: color=MINT
				for path in paths:
					if q==path.offset and path.inside and path.stop==Vector2i.ZERO: color=GOLD
					if q==path.stop and q!=Vector2i.ZERO: color="ff7754"
				var pos := Vector2(27,h/2)+Vector2(q).rotated(axis.angle())*(8.0/(absf(axis.x)+absf(axis.y)))
				box(round(pos.x)-3,round(pos.y)-3,6,6,color)
	else:
		for x in range(-1,2):
			for y in range(-2,1):
				var q := Vector2i(x,y)
				box(18+x*10,h/2+6+y*10,8,8,"fff0c7" if q==Vector2i.ZERO else ("ffcf54" if grid.has(q) else INK))
	if weak or immune:
		var y := h-19
		box(cut+6,y-13,w-cut-12,1,"704137")
		var x := roundi(mid-traits_width()/2)
		if weak:
			x = tag(x,y,"약점","ffdd98")
			element(x,y-10,weak)
			x += 22
			if cycling: x = tag(x+4,y,"순환","fff0d3")
			x += 10
		if immune:
			x = tag(x,y,"면역","fff0d3")
			element(x,y-10,immune)

# 글을 왼쪽부터 쓰고 다음 그림이 놓일 자리를 돌려줌
func tag(x:int,y:int,s:String,c:String) -> int:
	draw_string(font,Vector2(x,y+5),tr(s),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(c))
	return x+ceili(text_w(s))+4
