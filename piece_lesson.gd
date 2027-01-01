# 실제 연쇄 미리보기에서 첫 타격을 읽는다. 정답 배치나 고정된 화면 좌표는 사용하지 않는다.
extends RefCounted

const INTRO := {
	pawn="폰은 밀린 방향으로 한 칸 더 쳐",
	bishop="비숍은 양쪽 대각선을 쳐",
	knight="나이트는 L자 끝의 두 칸을 쳐",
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
			# 타격 지점은 L자 끝이지만 폰이 이어 치는 방향은 실제 연쇄에서 읽는다.
			var follow := Vector2i.ZERO
			if kind == "knight":
				for hit in prediction.efalls:
					var pawn: Dictionary = m.enemies[hit.e]
					if pawn.pc == "pawn" and Vector2i(pawn.x,pawn.y) == cell and is_equal_approx(hit.t,fall.tc):
						follow = hit.v
						break
			var open: bool = m.cells[cell.y*m.W+cell.x].t == "f"
			for items in [m.doms,m.enemies,m.balls]:
				if items.any(func(o): return o.x==cell.x and o.y==cell.y): open=false
			step.routes.append({cell=cell,follow=follow,open=open})
		step.ready = prediction.efalls.size()==m.enemies.size()
		if step.ready:
			step.text=Rules.tl("이제 밀어 봐!")
			if kind=="knight": step.text=Rules.tl("두 폰이 대각선으로 넘어져")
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
		var corners := PackedVector2Array()
		for off in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			corners.append(g.cpos(c.x+off.x-.5,c.y+off.y-.5).round())
		if path.open: canvas.draw_colored_polygon(corners,Color(1,.68,.09,.17+.06*sin(g.clock*.004)))
		canvas.draw_polyline(corners,GOLD,1.8)
		var a := start + start.direction_to(end)*6
		var b := end + end.direction_to(start)*10
		canvas.draw_line(a,b,Color("331e32"),4)
		g.arrow(a,b,GOLD,2.,true)
		canvas.draw_circle(a.lerp(b,fmod(g.clock/820.,1.)),2,Color.WHITE)
		if path.follow != Vector2i.ZERO:
			var next: Vector2i = c + path.follow
			var delta: Vector2 = g.cpos(next.x,next.y) - end
			var tail := end + delta*.55
			var tip := end + delta*.96
			g.arrow(tail,tip,Color("24172e"),4.)
			g.arrow(tail,tip,Color("85eedb"),2.)
	g.guide_caption(step.text,[p]+step.routes.map(func(route): return route.cell))
	if step.ready: g.guide_push()
