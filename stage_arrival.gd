# 실제 말과 구조물의 높이만 잠시 바꾼다. 승패 계산과 배치 데이터는 건드리지 않는다.
extends RefCounted

const END := .55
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
	for drop in drops: drop.node.hide()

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
		var lift := 1. - pow(minf(age/.13,1.),2.)
		var bounce := clampf((age-.13)/.065,0.,1.)
		node.position.y = drop.base + drop.height*(lift + .22*bounce*(1.-bounce))
	if prev < .31 and time >= .31:
		sfx.play("place",-14.,.9)
	elif prev < .46 and time >= .46:
		sfx.play("place",-13.,1.06)
	return false

func finish():
	for drop in drops:
		if is_instance_valid(drop.node):
			drop.node.position.y = drop.base
			drop.node.show()
