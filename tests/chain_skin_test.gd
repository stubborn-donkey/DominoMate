extends SceneTree

func _initialize():
	check.call_deferred()

func check():
	var board := Board.new()
	root.add_child(board)
	for tier in 4:
		for element in ["fire", "water", "elec"]:
			board.skin_eq = {"none":tier, element:2}
			var data := Rules.parse_level({th="normal", map=[".....",".P...","....."]}, [])
			for i in 3:
				data.doms.append({x=i+1,y=1,dir=0,p={k="n",el=element if i==0 else ""},fixed=i==2})
			board.build_terrain(data)
			Rules.simulate(data,[0],true,{})
			board.build_dynamic()
			var d: Dictionary = data.doms[1]
			d.lean = true
			var node = board.dom_nodes[1]
			var body = node.get_node("tilt").get_child(0)
			var hull = body.get_child(0)
			var rest = body.transform
			var material = hull.material_override
			var fx = node.get_meta("chain_fx")
			assert(fx.tier == tier and d.fallEl == element)
			assert(board.dom_nodes[2].get_meta("chain_fx").tier == 0)
			for frame in 90:
				board.update_frame(d.fallT + frame / 30.0,true,0)
				if frame == 14:
					if tier == 3: assert(body.get_meta("royal_element") == element)
					assert(hull.material_override.get_shader_parameter("element") == ["fire","water","elec"].find(element))
					assert((body.transform!=rest) == (element=="water"))
				if frame == 35:
					assert((fx.halo!=null and fx.halo.visible) == (tier>=2))
					assert((fx.plume!=null and fx.plume.visible) == (tier>=2 and element=="fire"))
			board.update_frame(0,false,0)
			if tier == 3: assert(body.get_meta("royal_element") == "")
			assert(body.transform == rest and hull.material_override == material)
			assert(not fx.visible and not body.get_meta("accent").visible)
	board.free()
	print("PASS: 12 skin/element combinations, inherited elements, fixed blocks, reset")
	quit()
