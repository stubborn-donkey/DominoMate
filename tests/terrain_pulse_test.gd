extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var board := Board.new()
	root.add_child(board)
	var data := Rules.parse_level({th="normal", map=[
		".P%%%..", ".^^^P..", ".P.....", "..~....", "...~...", ".P,,...",
		".P===..", "...=...", ".P^^..."]}, [])
	for row in [[1,0,0,"fire"], [4,1,4,"fire"], [1,2,1,"water"], [1,5,0,"water"], [1,6,0,"elec"], [1,8,0,"water"]]:
		data.doms.append({x=row[0], y=row[1], dir=row[2], p={k="n", el=row[3]}})
	board.build_terrain(data)
	var out := Rules.simulate(data, [0,1,2,3,4,5], false, {})
	var hits: Dictionary = out.terrain_fx
	assert(hits.size() == 13)
	for i in 3:
		assert(is_equal_approx(hits[Vector2i(2+i, 0)].t, 1.0 + i * 0.5))
		var lava: Dictionary = hits[Vector2i(3-i, 1)]
		assert(lava.direction == Vector2i.LEFT and is_equal_approx(lava.t, 1.0 + i * 0.4))
	assert(hits[Vector2i(3,4)].direction == Vector2i(1,1))
	assert(hits.has(Vector2i(2,5)) and not hits.has(Vector2i(3,5)))
	assert(not hits.has(Vector2i(2,8)))
	board.build_trail([], [], hits)
	assert(board.terrain_pulses[Vector2i(3,6)].links.size() == 2)
	for cell in hits:
		if hits[cell].kind == "wire":
			assert(hits[cell].t == 1.0)
	for frame in 120:
		board.update_frame(frame / 24.0, true, 0)
		for pulse in board.terrain_pulses.values():
			assert(pulse.used <= pulse.multimesh.instance_count)
	board.build_trail([])
	assert(board.terrain_pulses.is_empty() and board.wood_burn.is_empty())
	board.free()
	print("PASS terrain timing, direction, blocking, branching and cleanup")
	quit()
