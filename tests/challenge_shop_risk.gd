# Fixed stage 21, pond. Two shop offers at 4+5 coins. No relics owned.
extends SceneTree
const Game = preload("res://main.gd")
func _init():
	assert("--test-mode" in OS.get_cmdline_user_args())
	var g = Game.new()
	g.cap_th = "pond"
	const N = 10000
	for health in [5,3]:
		g.hp = health
		var hist = {}
		for sample in N:
			var total := 0
			for roll in 2:
				seed(91100000+sample*2+roll)
				var most := 0
				for option in g.capsule_options():
					var plain := 0
					for it in option.get("items",[]):
						if it[0]=="n" and it[1]=="": plain+=1
					most = maxi(most,plain)
				total+=most
			hist[total]=hist.get(total,0)+1
		print("hp=",health," plain tiles from two offers=",hist)
		for count in range(5,11):
			var enough := 0
			for total in hist:
				if total+count>=14: enough+=hist[total]
			print(health,",",count,",",enough,",",N)
	g.piece_info.free()
	g.free()
	quit()
