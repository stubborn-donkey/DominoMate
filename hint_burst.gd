extends RefCounted

# 새 힌트 한 칸에만 적용한다. 카메라를 돌려도 현재 실루엣에 붙도록 매 프레임 투영한다.
const FLASH := .35
const END := .70
var key: Array
var age := 0.

func _init(target: Array):
	key = target

func draw(canvas: Control, board: Board, s: Dictionary) -> void:
	var node: Node3D = board.hint_nodes.get(key)
	if not is_instance_valid(node): return
	var h: float = Rules.KIND[s.p.k].h
	var center := board.to_screen(node.position+Vector3.UP*h*.48)
	var unit := clampf(center.distance_to(board.to_screen(node.position+Vector3.UP*h)),6.,22.)
	var gold := Color("ffbd36")
	var white := Color("fff7cb")
	if age < FLASH:
		for i in 14:
			var t := smoothstep(.025*(i%5),FLASH,age)
			var a := i*2.4+t*.64
			var p := center+Vector2(cos(a),sin(a)*.87)*lerpf(unit*(1.9+i%3*.36),1.,t)
			var side := 2 if i%3 else 3
			canvas.draw_rect(Rect2(p.round(),Vector2.ONE*side),Color(gold.lerp(white,t),smoothstep(0.,.18,t)))
		return
	var t := (age-FLASH)/(END-FLASH)
	var fade := (1.-t)*(1.-t)
	var points := PackedVector2Array()
	for x in [-Board.DOM_T/2.,Board.DOM_T/2.]:
		for y in [0.,h]:
			for z in [-.45,.45]:
				points.append(board.to_screen(node.transform*Vector3(x,y,z)).round())
	var rim := Geometry2D.convex_hull(points)
	if rim.size() >= 4:
		canvas.draw_colored_polygon(rim.slice(0,-1),Color(white,.60*fade))
		canvas.draw_polyline(rim,Color(gold,fade),2.)
	for i in 8:
		var p := (center+Vector2.from_angle(i*PI/4+.19)*unit*(.7+1.25*t)).round()
		var r := roundi(3.*fade)
		canvas.draw_rect(Rect2(p-Vector2(r,0),Vector2(2*r+1,1)),Color(white,1.-t))
		canvas.draw_rect(Rect2(p-Vector2(0,r),Vector2(1,2*r+1)),Color(gold,1.-t))
