extends SceneTree
const Guide = preload("res://mechanic_lesson.gd")

func _init():
	for i in range(Rules.LEVELS.size()).filter(func(q): return Rules.LEVELS[q].has("mechanic")):
		var fin: bool = Rules.LEVELS[i].mechanic == "final"
		var m := Rules.gen_level(i)
		m.mechanic = Rules.LEVELS[i].mechanic
		var initial := Guide.describe(m,{})
		assert(initial.text.is_empty()==fin)
		var hand := Rules.level_hand(i)
		for d in m.sol[0]:
			m.doms.append({x=d.x,y=d.y,dir=d.dir,p=hand[d.pi]})
			var n: int = m.doms.size()
			var o := Rules.simulate(m,[0],false,{})
			var s := Guide.describe(m,o)
			if fin:
				assert(s.text=="" and s.marks.is_empty())
				if n in [2,3,4]:
					var wrong := m.duplicate(true)
					wrong.doms[-1].p.el=""
					var hint := Guide.describe(wrong,Rules.simulate(wrong,[0],false,{}))
					assert(hint.text!="" and hint.marks.size()==1)
				continue
			assert(s.ready==(n==m.sol[0].size()))
			if n==2:
				match m.mechanic:
					"ball": assert(s.track.back()==Vector2i(7,1))
					"gate": assert(o.press>=0 and s.key=="" and s.marks.size()==2)
					"key": assert(s.track.find(Vector2i(6,1))>=0 and s.track.find(Vector2i(8,1))>s.track.find(Vector2i(6,1)))
					"water","elec","fire": assert(s.key=="n|"+m.mechanic)
			if m.mechanic=="gate" and n==4: assert(s.key=="big|")
			if m.mechanic=="key" and n==3: assert(s.track.back()==Vector2i(9,1))
			var el_k: int = ["water","elec","fire"].find(m.mechanic)
			if s.ready and el_k>=0:
				assert(s.key=="" and s.marks.size()==[2,16,6][el_k])
		assert(Rules.simulate(m,[0],false,{}).efalls.size()==m.enemies.size())
		print("PASS ",i+1," ",m.mechanic)
	quit()
