extends Node2D

# 원래 연쇄의 왕관과 눈 부분만 잠깐 바꾼다. 보드의 진행 시간은 유지한다.
const SHEET := preload("res://art/title/cascade.png")
const SIZE := Vector2(200,80)
const NOD := [53,52,51,50,50,51,52,53,57,55,57,59,67,70,72,75]
const FPS := 20.0
var frame := 0
var reaction := -1
var elapsed := 0.0

func reset():
	frame=0
	reaction=-1
	queue_redraw()

func tap() -> bool:
	# 실제 충돌과 왕관이 돌아오는 장면에는 원본 동작을 우선한다.
	if reaction>=0 or (frame>=21 and frame<83):
		return false
	elapsed=0.0
	reaction=0
	queue_redraw()
	return true

func advance(time:float, delta:float):
	var next_frame:=mini(99,int(time*FPS))
	var next_pose:=reaction
	if reaction>=0:
		elapsed+=delta
		next_pose=int(elapsed*FPS)
		if next_pose>=NOD.size() or (next_frame>=37 and next_frame<83):
			next_pose=-1
	if frame!=next_frame or reaction!=next_pose:
		frame=next_frame
		reaction=next_pose
		queue_redraw()

func piece(index:int, region:Rect2):
	var start:=Vector2(index%10,index/10)*SIZE
	draw_texture_rect_region(SHEET,Rect2(region.position-SIZE/2,region.size),Rect2(start+region.position,region.size))

func _draw():
	draw_chain()
	draw_contact()

func draw_chain():
	if reaction<0:
		piece(frame,Rect2(Vector2.ZERO,SIZE))
		draw_gaze()
		return
	var pose:int=NOD[reaction]
	# 왕관 아래 왼쪽은 쓰러진 도미노와 겹치므로 눈 높이에선 더 좁게 자른다.
	piece(frame,Rect2(0,0,145,45))
	piece(pose,Rect2(145,0,55,45))
	piece(frame,Rect2(0,45,157,5))
	piece(pose,Rect2(157,45,43,5))
	piece(frame,Rect2(0,50,200,30))
	if reaction in [2,3,4,5,6]:
		var r:=3-absi(4-reaction)
		draw_rect(Rect2(88-r,-22,2*r+1,1),Color("ffe080"))
		draw_rect(Rect2(88,-23-r,1,2*r+3),Color("fff8cc"))

func draw_gaze():
	if frame<13 or frame>42:return
	var ink := Color("070610")
	var ivory := Color("faf0ce")
	var dy := 1 if frame==42 else 0
	draw_rect(Rect2(59,6+dy,14,4),ink)
	if frame>=30:draw_rect(Rect2(68,5+dy,3,1),ink)
	if frame<38:
		var height := 3 if frame<23 else 4
		for x in [59,67]:
			draw_rect(Rect2(x+int(frame>=30),10-height,3+int(frame>=26),height),ivory)
			if frame>=26:draw_rect(Rect2(x+1,5,2,1),ivory)
	else:
		for i in 3:
			for x in [59+i,71-i]:
				draw_rect(Rect2(x,6+i+dy,2,1),ivory)
				draw_rect(Rect2(x,10-i+dy,2,1),ivory)

# 원본 연쇄에서 다음 블록이 기울기 시작하는 프레임과 접점 (200×80).
const HITS := [19,25,31,37,42]
const POINTS := [Vector2(37,47),Vector2(65,47),Vector2(93,47),Vector2(121,47),Vector2(155,54)]
const TINTS := [Color("6cdcff"),Color("ffdf99"),Color("ff9340"),Color("ffdf99"),Color("ffe54c")]

func draw_contact():
	if frame<19 or frame>45:return
	for i in HITS.size():
		var age:int = frame-HITS[i]
		if age<0 or age>3:continue
		var p:Vector2 = POINTS[i]-SIZE/2
		var tint:Color = TINTS[i]
		var white := Color("fffce4")
		if age==0:
			draw_rect(Rect2(p-Vector2(4,1),Vector2(9,3)),tint)
			draw_rect(Rect2(p-Vector2(1,4),Vector2(3,8)),tint)
			draw_rect(Rect2(p-Vector2(3,0),Vector2(7,1)),white)
			draw_rect(Rect2(p-Vector2(0,3),Vector2(1,6)),white)
			draw_rect(Rect2(p-Vector2.ONE,Vector2(3,3)),white)
		# 짧게 위로 튀는 세 조각. 킹의 눈은 가리지 않는다.
		var rays := [Vector2(-8,-6),Vector2(-2,-12),Vector2(6,-9)]
		if i==4:rays = [Vector2(-10,-6),Vector2(-4,-14),Vector2(2,-10)]
		for j in rays.size():
			var ray:Vector2 = rays[j]
			if i%2:ray.x=-ray.x
			var tip := p+(ray*float([0.36,0.72,0.93,1.0][age])).round()
			var side := 2 if age<2 else 1
			draw_rect(Rect2(tip,Vector2(side,side)),tint)
			if age<3:
				draw_rect(Rect2(tip-(ray*0.16).round(),Vector2(side,side)),white if age<2 else tint)
