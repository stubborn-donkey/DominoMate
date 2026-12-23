# 실제 연쇄 미리보기에서 첫 타격을 읽는다. 정답 배치나 고정된 화면 좌표는 사용하지 않는다.
extends RefCounted

const INTRO := {
	pawn="폰은 밀린 방향으로 한 칸 더 쳐",
	bishop="비숍은 양쪽 대각선을 쳐",
	knight="나이트는 밀린 방향에 따라 L자로 쳐",
	rook="룩은 직진해서 처음 닿는 걸 쳐",
}
const GOLD := Color("ffd560")

static func describe(m: Dictionary, prediction: Dictionary) -> Dictionary:
	var kind: String = m.lesson
	var index: int = m.enemies.find_custom(func(e): return e.pc == kind)
	if index < 0: return {}
	var step := {origin=Vector2i(m.enemies[index].x,m.enemies[index].y), routes=[], text=Rules.tl(INTRO[kind]), ready=false}
	for fall in prediction.get("efalls",[]):
		if m.enemies[fall.e].pc != kind or fall.v == null: continue
		var e: Dictionary = m.enemies[fall.e]
		step.origin = Vector2i(e.x,e.y)
		for offset: Vector2i in fall.targets:
			var cell: Vector2i = step.origin + offset
			if cell == step.origin or cell.x < 0 or cell.y < 0 or cell.x >= m.W or cell.y >= m.H: continue
			var bend: Vector2i = step.origin
			if kind == "knight":
				bend += Vector2i(offset.x,0) if absi(offset.x)==2 else Vector2i(0,offset.y)
			var open: bool = m.cells[cell.y*m.W+cell.x].t == "f"
			for items in [m.doms,m.enemies,m.balls]:
				if items.any(func(o): return o.x==cell.x and o.y==cell.y): open=false
			step.routes.append({cell=cell,bend=bend,open=open})
		step.ready = prediction.efalls.size()==m.enemies.size()
		if step.ready:
			step.text=Rules.tl("이제 밀어 봐!")
			if kind=="knight": step.text=Rules.tl("두 폰이 L자 끝에 있어. 밀어 봐!")
			if kind=="rook": step.text=Rules.tl("룩이 구슬을 쳐. 밀어 봐!")
		elif kind == "knight" or kind == "rook" or step.routes.is_empty():
			step.text=Rules.tl("말을 치는 방향을 바꿔 봐")
		elif step.routes.any(func(r): return r.open):
			step.text=Rules.tl("폰이 이 칸을 쳐. 여기에 놓아 봐") if kind=="pawn" else Rules.tl("빛나는 칸에 도미노를 놓아 봐")
		else:
			step.text=Rules.tl("다음 폰까지 이어 줘")
		break
	return step

static func draw(g, prediction: Dictionary) -> void:
	var step := describe(g.map,prediction)
	if step.is_empty(): return
	var canvas: Control = g.overlay
	var p: Vector2i = step.origin
	var start: Vector2 = g.cpos(p.x,p.y).round()
	if step.routes.is_empty():
		var pt := start + Vector2(0,-52+round(2*sin(g.clock*.006)))
		for j in 6: canvas.draw_rect(Rect2(pt.x-6+j,pt.y+2*j,13-j*2,2),GOLD)
	for path in step.routes:
		var c: Vector2i = path.cell
		var end: Vector2 = g.cpos(c.x,c.y).round()
		var bend: Vector2 = g.cpos(path.bend.x,path.bend.y).round()
		var corners := PackedVector2Array()
		for off in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			corners.append(g.cpos(c.x+off.x-.5,c.y+off.y-.5).round())
		if path.open: canvas.draw_colored_polygon(corners,Color(1,.68,.09,.17+.06*sin(g.clock*.004)))
		canvas.draw_polyline(corners,GOLD,1.8)
		var a := start + start.direction_to(end if bend==start else bend)*6
		var b := end + end.direction_to(bend)*8
		if bend!=start:
			canvas.draw_line(a,bend,Color("331e32"),4)
			canvas.draw_dashed_line(a,bend,GOLD,2,5)
			a=bend
		canvas.draw_line(a,b,Color("331e32"),4)
		g.arrow(a,b,GOLD,2.,true)
		canvas.draw_circle(a.lerp(b,fmod(g.clock/820.,1.)),2,Color.WHITE)
	g.guide_caption(step.text)
	if step.ready: g.guide_push()
