# 터지는 도중 다음 판으로 넘어가도 이전 판의 파편과 고리 애니메이션은 남지 않는다.
extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var board := Board.new()
	root.add_child(board)
	await process_frame
	var initial := get_processed_tweens().size()
	for tier in [0, 1, 2]:
		board.debris(Vector3.ZERO, Color.WHITE, "water", tier)
		await process_frame
		assert(board.fxn.get_child_count() > 0)
		board.build_trail([])
		for frame in 3:
			await process_frame
		assert(board.fxn.get_child_count() == 0)
		if get_processed_tweens().size() != initial:
			printerr("Debris tweens survived board change at tier ", tier)
			quit(1)
			return
	board.queue_free()
	await process_frame
	print("PASS debris cleanup")
	quit()
