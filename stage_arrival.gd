# 실제 말과 구조물의 높이만 잠시 바꾼다. 승패 계산과 배치 데이터는 건드리지 않는다.
extends RefCounted

const END := .55
const FALL := .13
const PUFF := .22
var impacts := []
var thud_at := INF
var time: float
var drops := []
var tray := 0.

func _init(board: Board, delay: float):
	time = -delay
	for prop in board.arrival_props:
		add(prop, .04, .075, .42, board.m.W)
	for piece in board.dom_nodes + board.ball_nodes:
		add(piece, .105, .085, .56, board.m.W)
	for piece in board.en_nodes:
		add(piece, .18, .17, .82, board.m.W)
	# 한 칸에 받침과 스위치 등 여러 부품이 있어도 착지는 한 번만 그린다.
	var occupied := {}
	for drop in drops:
		drop.node.hide()
		var p: Vector3 = drop.node.position
		var cell := Vector2i(floori(p.x),floori(p.z))
		if drop.height < .5:
			if occupied.has(cell): continue
			occupied[cell] = true
		impacts.append({at=drop.start+FALL, pos=Vector3(p.x,.02,p.z), small=drop.height<.5})

	# 연속해서 떨어져도 한 번만 울린다. 실제 착지 중 가운데 순간에 맞춘다.
	var landings: Array[float] = []
	for hit in impacts:
		if not hit.small: landings.append(hit.at)
	if landings.is_empty():
		for hit in impacts: landings.append(hit.at)
	if not landings.is_empty():
		landings.sort()
		thud_at = landings[(landings.size()-1) >> 1]

func add(node: Node3D, start: float, spread: float, height: float, width: int):
	var offset := clampf(node.position.x / width,0.,1.)
	drops.append({node=node, base=node.position.y, start=start+spread*offset, height=height})

func advance(delta: float, sfx: Node) -> bool:
	var prev := time
	time += delta
	tray = smoothstep(.39, END, time)
	if time >= END: return true
	for drop in drops:
		var node: Node3D = drop.node
		var age: float = time - drop.start
		node.visible = age >= 0
		if age < 0: continue
		# 중력 가속 후 바닥에서 작게 한 번만 튄다.
		var lift := 1. - pow(minf(age/FALL,1.),2.)
		var bounce := clampf((age-FALL)/.065,0.,1.)
		node.position.y = drop.base + drop.height*(lift + .22*bounce*(1.-bounce))
	if prev < thud_at and time >= thud_at:
		sfx.play("stage_thud",-5.)
	return false

# 바로 밑에 눌린 먼지가 먼저 퍼지고, 가장자리 알갱이는 포물선을 그리며 가라앉는다.
# 별도 노드나 난수를 만들지 않아 재시작·건너뛰기 때 이전 판의 잔상이 남지 않는다.
func draw_dust(canvas: Control, board: Board) -> void:
	var unit := board.to_screen(Vector3.ZERO).distance_to(board.to_screen(Vector3.RIGHT))
	for hit in impacts:
		var age: float = time - hit.at
		var life := minf(PUFF, END-hit.at)
		if age < 0. or age >= life: continue
		var t := age/life
		var spread := 1.-(1.-t)*(1.-t)
		var foot := board.to_screen(hit.pos)
		var scale := clampf(unit/26.,.72,1.25) * (.68 if hit.small else 1.)
		var fade := 1.-smoothstep(.38,1.,t)
		for side in [-1,1]:
			for j in 3:
				var u := clampf(t*1.15-j*.075,0.,1.)
				var x: float = side*(4.+spread*(6.+j*2.5))
				var y: float = 2.-u*(1.-u)*(7.+j*5.+side)
				var r := maxi(1,roundi(scale*(3.6-j*.65)*(1.-u*.78)))
				var center := (foot+Vector2(x,y)*scale).round()
				canvas.draw_rect(Rect2(center-Vector2(r,r-1),Vector2(2*r,r+1)),Color(.58,.48,.47,.77*fade))
				canvas.draw_rect(Rect2(center-Vector2(r-1,r),Vector2(2*r-1,r)),Color(.99,.88,.7,.93*fade))
			if not hit.small:
				var chip := Vector2(side*(6.+11.*spread),-27.*t*(1.-t))
				canvas.draw_rect(Rect2((foot+chip*scale).round(),Vector2(2,2)),Color(1.,.92,.75,fade))

func finish():
	for drop in drops:
		if is_instance_valid(drop.node):
			drop.node.position.y = drop.base
			drop.node.show()
