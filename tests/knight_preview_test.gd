extends SceneTree

func _init():
	var map := Rules.parse_level({th="normal",map=[".......",".......",".......","...n...",".......",".......","......."]},[])
	var center := Vector2i(3,3)
	for v: Vector2i in Rules.D8:
		var offsets := Rules.knight_cells(v)
		assert(offsets.size()==2)
		map.doms = [{x=3-v.x,y=3-v.y,dir=Rules.D8.find(v),p={k="n",el=""}}]
		for offset: Vector2i in offsets:
			assert(Rules.knight_obstacle(map,center,offset)==Vector2i.ZERO)
			var dest := center+offset
			map.doms.append({x=dest.x,y=dest.y,dir=Rules.D8.find(offset.sign()),p={k="n",el=""}})
		var result := Rules.simulate(map,[0],false,{})
		assert(result.falls.size()==3)
	assert(Rules.knight_cells(Vector2i.UP).has(Vector2i(-1,-2)))
	assert(Rules.knight_cells(Vector2i(1,-1)).has(Vector2i(2,-1)))
	for j in [1,2]:
		var tile: Dictionary = map.cells[(3-j)*7+3]
		for t in ["rock","water","lava","hole","door","wood","mir"]:
			tile.t=t
			assert(Rules.knight_obstacle(map,center,Vector2i(1,-2))==Vector2i(0,-j))
			assert(Rules.knight_obstacle(map,center,Vector2i(2,-1))==Vector2i.ZERO)
		tile.t="door"
		assert(Rules.knight_obstacle(map,center,Vector2i(1,-2),true)==Vector2i.ZERO)
		tile.t="floor"
	print("PASS knight preview: all eight hits, both legs, obstacles and open doors")
	quit()
