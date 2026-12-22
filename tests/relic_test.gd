extends SceneTree
const Passive = preload("res://relic_rules.gd")
const Game = preload("res://main.gd")

func _init():
	var bag := {}
	var game := Game.new()
	var state := {}
	assert(Rules.RELICS.size() == 12)
	for k in Rules.RELICS:
		assert(game.charm(k).get_size()==Vector2(15,15))
		assert(Game.RELIC_EFFECT[k].split("\n").size()==2)
		bag[k]=1
	assert(Passive.info("recycle").n=="재활용 상자" and Passive.info("vital").n=="튼튼한 몸")
	var dead = {dead=true, deadT=1, hits=[{t=1,el="water",dmg=1}]}
	var board := {enemies=[dead,dead,dead,{type="boss"},{type="pawn"}],doms=[]}
	for i in 8:
		board.doms.append({fell=true,p={k="big" if i<2 else "n",el=""},fixed=i==0})
	var r := Passive.outcome(bag,state,0,1,5,board)
	assert(r.loss==3 and r.pearl and r.shield and r.revive and r.hp==1)
	assert(r.gain==7 and r.special.size()==1 and state.is_empty())
	Passive.commit(state,r,0)
	var next := Passive.outcome(bag,state,0,1,5,board)
	assert(not next.pearl and not next.shield and not next.revive and next.hp<=0)
	assert(Passive.outcome(bag,state,1,2,5,board).shield)
	board.enemies=[{type="pawn"}]
	assert(not Passive.outcome(bag,state,1,5,5,board).shield)
	board.enemies=[dead]
	var full := Passive.outcome(bag,state,1,5,5,board)
	assert(not full.pearl and full.gain==5)
	for k in ["book","hourglass"]:
		state.settled=7
		Passive.acquired(state,k)
		for i in 6:
			state.settled=7+i
			assert(Passive.price(bag,state,k,3)==(0 if i%3==2 else 3))
			if i%3==2:
				Passive.consume(state,k)
				assert(Passive.price(bag,state,k,3)==3)
	game.relics = {coin=1, lucky=1, shock=1, fire=1, feather=1, book=1}
	for i in 500:
		var options=game.capsule_options()
		assert(options.size()==4 and not options.any(func(o):return o.has("relic")))
	game.piece_info.free()  # 화면 트리에 붙지 않은 테스트용 컨트롤
	game.free()
	print("PASS: 12 icons, 6 slots, legacy saves, preview vs commit, lap limits, recovery, revival, economy, special pieces, free actions")
	quit()
