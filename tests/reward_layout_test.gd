extends SceneTree

const Layout = preload("res://reward_layout.gd")

func _init():
	seed(392)
	var variants := []
	for k in ["n","big","split"]:
		for el in ["","fire","water","elec"]:
			variants.append([k,el])
	var checks := 0
	for width in [94,124]:
		for count in range(1,14):
			for trial in 120:
				var items := []
				for i in count:
					items.append(variants.pick_random() if trial else ["split","elec"])
				var before := items.duplicate(true)
				var pieces := Layout.arrange(items,width)
				assert(items == before)
				if count<=6: assert(pieces.size()==count)
				var rows := {}
				for p in pieces:
					for i in p.amount: before.erase([p.k,p.el])
					assert(p.pos.x-p.span*.5>=4 and p.pos.x+p.span*.5<=width-4)
					assert(p.pos.y-31*p.zoom>=26 and p.pos.y<=108)
					for other in rows.get(p.pos.y,[]):
						assert(abs(p.pos.x-other.pos.x)>=(p.span+other.span)*.5)
					if not rows.has(p.pos.y): rows[p.pos.y]=[]
					rows[p.pos.y].append(p)
				assert(before.is_empty())
				assert(rows.size()==(1 if pieces.size()<=2 else (2 if pieces.size()<=6 else 3)))
				checks+=1
	print("PASS reward layout: ",checks)
	quit()
