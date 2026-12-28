extends SceneTree

func _initialize():
	check.call_deferred()

func check():
	var board := Board.new()
	root.add_child(board)
	for tier in 3:
		for element in ["fire","water","elec"]:
			board.skin_eq = {element: tier, "none": tier}
			var data := Rules.parse_level({th="normal", map=[".........",".........",".........",".........",".........","........."]},[])
			for item in [["big",1,4,6],["split",5,4,6],["n",1,2,6],["n",4,3,5],["n",6,3,7]]:
				data.doms.append({x=item[1],y=item[2],dir=item[3],p={k=item[0],el=element if item[0]!="n" else ""}})
			board.build_terrain(data)
			var result := Rules.simulate(data,[0,1],true,{})
			assert(result.falls.size()==5)
			for f in result.falls:
				assert(f.el==element)
			board.build_dynamic()
			for i in 2:
				var node = board.dom_nodes[i]
				assert(node.get_meta("chain_fx").tier==tier)
				assert(node.has_meta("skin_fx")== (tier==2))
				board.play_placement(i)
			board.update_frame(0,false,0)
			board.update_frame(0,false,.2)
			for frame in 54:
				board.update_frame(frame/25.,true,1.)
				for i in 2:
					var fx = board.dom_nodes[i].get_meta("chain_fx")
					if frame==25:
						assert(fx.visible and fx.used>0)
					assert(fx.used<=fx.multimesh.instance_count)
			board.update_frame(0,false,2.)
			for i in 2:
				assert(not board.dom_nodes[i].get_meta("chain_fx").visible)
	for shape in ["big","split"]:
		var p := {k=shape,el="water",skin=2}
		var fixed := board.make_domino(board.dyn,p,true)
		assert(not fixed.has_meta("skin_fx"))
		assert(fixed.get_meta("chain_fx").tier==0)
		var hull = fixed.get_node("tilt").get_child(0).get_child(0)
		assert(hull.material_override.get_shader_parameter("col").is_equal_approx(Board.FIXED_COL.lerp(Rules.EL.water.c, 0.45)))   # 속성 있는 고정 도미노 (직접 만든 맵)
		var plain = board.make_domino(board.dyn,{k=shape,el="",skin=2},true).get_node("tilt").get_child(0).get_child(0)
		assert(plain.material_override.get_shader_parameter("col").is_equal_approx(Board.FIXED_COL))
		assert(not board.make_domino(board.dyn,p,false,.4).has_meta("chain_fx"))
		var data := Rules.parse_level({th="normal", map=["......","......","......"]},[])
		data.doms=[{x=1,y=1,dir=0,p={k="n",el="fire"}},{x=2,y=1,dir=0,p={k=shape,el=""},fixed=true}]
		board.build_terrain(data)
		Rules.simulate(data,[0],true,{})
		board.build_dynamic()
		board.update_frame(1.5,true,2.)
		assert(board.dom_nodes[1].get_meta("chain_fx").el=="fire")
	board.free()
	print("PASS: 18 special skins, 9 chains, inheritance, ghost, fixed and reset")
	quit()
