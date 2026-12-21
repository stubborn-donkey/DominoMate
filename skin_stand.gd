extends "res://domino_icon.gd"

var piece: Node3D
var view: SubViewportContainer
var info: Dictionary
var title: String
var tint: Color
var goals: Array
var equipped: bool
var fresh: bool
var elapsed := 0.0

func setup(board, key, tier, label, progress, worn, newly_open):
	title = label
	goals = progress
	equipped = worn
	fresh = newly_open
	var el: String = "" if key == "none" else key
	tint = Color(TINT[el])
	info = {x = tier, dir = 0, fallEl = el, p = {k = "n", el = el, id = -1, skin = tier}}
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	view = SubViewportContainer.new()
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.stretch = true
	view.position = Vector2(2, 3)
	view.size = Vector2(132, 114)
	add_child(view)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(view.size)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	view.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.65
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.95, 3), Vector3(0, .88, 0))
	var root := Node3D.new()
	viewport.add_child(root)
	piece = board.make_domino(root, info.p, false)
	piece.rotation.y = 1.24
	if not goals.is_empty() or fresh:
		view.self_modulate = Color.BLACK
		var lock := Control.new()
		lock.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(lock)
		lock.draw.connect(func():
			var c := Color("ffc965")
			lock.draw_rect(Rect2(62, 54, 12, 11), c)
			lock.draw_rect(Rect2(65, 57, 6, 7), Color("150e20"))
			lock.draw_rect(Rect2(58, 61, 20, 16), Color("140f1a"))
			lock.draw_rect(Rect2(60, 62, 16, 12), c)
			lock.draw_rect(Rect2(60, 62, 16, 2), Color("fff4be"))
			lock.draw_rect(Rect2(66, 65, 4, 4), Color("54272a"))
			lock.draw_rect(Rect2(67, 68, 2, 4), Color("54272a")))
		if fresh:
			var tw := create_tween()
			tw.tween_interval(.36)
			tw.tween_property(lock, "position:y", -8, .12)
			tw.tween_callback(lock.hide)
			tw.tween_property(view, "self_modulate", Color.WHITE, .23)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))

func replay():
	if goals.is_empty():
		elapsed = .8

func _process(delta):
	elapsed += delta
	var beat := (fmod(elapsed, 5.4) - 1.45) * 1.6 if equipped else -1.
	var tilt := piece.get_node("tilt") as Node3D
	var angle := Board.fall_angle(maxf(beat, 0), Rules.KIND.n.h, 1., false)
	var turn := smoothstep(-.95, .26, beat) * (1. - smoothstep(2.75, 3.55, beat))
	angle *= 1. - smoothstep(2.65, 3.45, beat)
	piece.rotation.y = lerpf(1.28 + .18*sin(elapsed*2), .38, turn)
	piece.position.x = -.74 * smoothstep(.15, 1.3, beat) * turn
	tilt.rotation.z = -angle
	if equipped:
		piece.get_meta("chain_fx").update(info, tilt, beat, elapsed)
	queue_redraw()

func meter(goal, y):
	txt(68, y, "%s  %d/%d" % goal, "f2dfc6", 10)
	box(13, y+4, 110, 4, "110e17")
	box(14, y+5, 108, 2, "524155")
	box(14, y+5, round(108.*goal[1]/maxi(goal[2],1)), 2, tint)

func _draw():
	var active := goals.is_empty()
	var gold := Color("ffce58")
	var edge := gold if equipped else Color("765342")
	bevel(0,0,136,174,edge,3)
	bevel(2,2,132,170,"221a28",2)
	var base := Color("191522")
	for i in 9:
		box(4,4+i*12,128,12,base.lerp(tint,(i+1)*(.025 if active else .012)))
	for s in 2:
		var x := 5+119*s
		box(x,7,7,98,"402e3a")
		box(x+2,7,2,98,"654647")
		for y in [6,94]:
			box(x-1,y,9,5,"986341")
			box(x-1,y,9,1,"e7b866")
		for j in 5:
			box(12+j*5 if s==0 else 119-j*5,24-j*5,5,2,"79503d")
	var rank: int = info.p.skin
	for i in range([0,6,12][rank]):
		var p := fmod(elapsed*.42+i*.317,1.)
		var x := 19+(i*37)%99
		var y := roundi(94-70*p)
		var c := tint * Color(1,1,1,sin(p*PI)*(.87 if active else .45))
		box(x,y,2,2,c)
		if fresh and elapsed>.42 and elapsed<1.22:
			var pt := Vector2(68,63)+Vector2.from_angle(i*PI/6)*(elapsed-.42)*70
			box(round(pt.x)-2,round(pt.y),5,1,gold)
			box(round(pt.x),round(pt.y)-2,1,5,gold)
	# 돌로 쌓은 단과 체스판 상판
	var trim := Color(["807987","b9abb0","efaa46"][rank])
	var slab := Color(["49404e","514459","754137"][rank])
	for i in 2:
		var w := 90+i*12
		var y := 99+i*7
		bevel(68-w/2,y,w,8,"140f1b",2)
		box(69-w/2,y+1,w-2,5,slab)
		box(69-w/2,y+1,w-2,2,trim)
		for x in range(33+i*10,110,23):
			box(x,y+1,1,5,"2c222d")
	for i in 4:
		for j in 6:
			box(32-i*3+j*(12+i),87+i*3,12+i,3,"89756d" if (i+j)%2 else "483a49")
	if rank:
		for s in [-1,1]:
			var x: int = 68+s*40
			bevel(x-5,97,10,13,slab,2)
			box(x-3,97,6,10,trim)
			box(x-3,97,6,2,"fff0c7")
			box(x-1,101,2,3,"52313a")
		box(34,100,68,1,tint if active else trim)
	if rank == 2:
		for s in [-1,1]:
			for j in 3:
				box(68+s*(10+j*5)-3,104-j,6,2,trim)
				box(68+s*(10+j*5)-3,108-j,4,1,trim)
		for j in range(-6,7):
			var half := 6-absi(j)
			box(68-half,105+j,half*2+1,1,"ffc75c")
			if half > 1:
				box(70-half,105+j,half*2-3,1,tint.darkened(.5) if j>0 else tint)
		box(66,103,3,2,"fff4ce")
	box(4,115,128,1,"765342")
	if active:
		txt(68,134,title,"fff1cc",12)
		bevel(14,142,108,24,"ffc453" if equipped else "935032",2)
		box(16,142,104,2,"ffe793" if equipped else "d69152")
		txt(68,158,"장착 중" if equipped else "장착","402021" if equipped else "fff4d7")
	elif goals.size()==1:
		txt(68,133,"해금 조건","d5b794")
		meter(goals[0],152)
	else:
		meter(goals[0],128)
		txt(68,147,"또는","bb9b83",10)
		meter(goals[1],160)
