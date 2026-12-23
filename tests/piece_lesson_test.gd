extends SceneTree
const Lesson = preload("res://piece_lesson.gd")

func _init():
	var targets := {1:[Vector2i(5,2)],2:[Vector2i(6,2),Vector2i(6,4)],4:[Vector2i(8,1),Vector2i(8,3)],5:[Vector2i(9,1)]}
	for level in targets:
		var m := Rules.gen_level(level)
		m.lesson = Rules.LEVELS[level].lesson
		assert(Lesson.describe(m,{}).routes.is_empty())
		var hand := Rules.level_hand(level)
		for d in m.sol[0]:
			m.doms.append({x=d.x,y=d.y,dir=d.dir,p=hand[d.pi]})
			var result := Rules.simulate(m,[0],false,{})
			var guide := Lesson.describe(m,result)
			if not guide.routes.is_empty():
				assert(guide.routes.size()==targets[level].size())
				for path in guide.routes: assert(path.cell in targets[level])
			if m.doms.size()==m.sol[0].size():
				assert(guide.ready and not guide.routes.is_empty())
			else:
				assert(not guide.ready)
			if level==2 and m.doms.size()==4: assert(guide.routes.all(func(r): return r.open))
			if level==4 and guide.ready:
				for path in guide.routes:
					var expected := Vector2i(1,-1) if path.cell.y==1 else Vector2i(1,1)
					assert(path.follow == expected)
			if level==5 and guide.ready:
				m.cells[1*m.W+6].t="rock"
				var stopped := Lesson.describe(m,Rules.simulate(m,[0],false,{}))
				assert(not stopped.ready and stopped.routes[0].cell==Vector2i(5,1))
	var m := Rules.parse_level({th="normal",map=[".......",".......",".......","...n...",".......",".......","......."]},[])
	m.lesson="knight"
	for v: Vector2i in Rules.D8:
		m.doms=[{x=3-v.x,y=3-v.y,dir=Rules.D8.find(v),p={k="n",el=""}}]
		var step := Lesson.describe(m,Rules.simulate(m,[0],false,{}))
		assert(step.routes.size()==2)
		for path in step.routes:
			assert(path.cell-Vector2i(3,3) in Rules.knight_cells(v))
			assert(path.follow==Vector2i.ZERO)
		var with_pawns := m.duplicate(true)
		for path in step.routes:
			with_pawns.enemies.append({x=path.cell.x,y=path.cell.y,type="slime",pc="pawn",hp=1,max=1,imm="",weak=""})
		var actual := Rules.simulate(with_pawns,[0],false,{})
		var shown := Lesson.describe(with_pawns,actual)
		assert(shown.ready and shown.routes.size()==2)
		for path in shown.routes:
			assert(path.follow==(path.cell-shown.origin).sign())
			var enemy: int = with_pawns.enemies.find_custom(func(e): return Vector2i(e.x,e.y)==path.cell)
			assert(actual.efalls.any(func(hit): return hit.e==enemy and hit.targets==[path.follow]))
	m.cells[3*7+4].t="rock"
	assert(Lesson.describe(m,Rules.simulate(m,[0],false,{})).routes.size()==1)
	print("PASS four lessons, rook stop, eight knight directions and blocked branch")
	quit()
