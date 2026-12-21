extends SceneTree

const Game = preload("res://main.gd")
const BoardButton = preload("res://board_button.gd")

func _initialize():
	var transform := Transform2D.IDENTITY.scaled(Vector2(4,4))
	for width in [480,600]:
		var screen := Rect2(0,0,width*4,1080)
		assert(Game.lateral_insets(screen,transform,width) == Vector2.ZERO)
		assert(Game.lateral_insets(screen.grow_side(SIDE_LEFT,-80),transform,width) == Vector2(20,0))
		assert(Game.lateral_insets(screen.grow_side(SIDE_RIGHT,-80),transform,width) == Vector2(0,20))
		# 시스템이 이미 창을 이동했다면 여백을 중복으로 넣지 않는다.
		var offset := Vector2(80,0)
		screen.position = offset
		assert(Game.lateral_insets(screen,transform.translated(offset),width) == Vector2.ZERO)
	var pause := Game.PauseButton.new()
	for point in [Vector2(-8,-4),Vector2(27,31),Vector2(-3,10),Vector2(12,24)]:
		assert(pause._has_point(point))
	for point in [Vector2(-9,0),Vector2(12,32),Vector2(28,0)]:
		assert(not pause._has_point(point))
	pause.free()
	var button := BoardButton.new(BoardButton.Symbol.TOP,"위에서 보기",func(): pass)
	assert(button.custom_minimum_size == Vector2(38,36))
	button.free()
	print("PASS mobile safe area transforms and touch bounds")
	quit()
