# See CHALLENGE_SUPPLY_RESULTS.md. Never starts a real game.
extends "res://tests/challenge_floor_sim.gd"

func trial(id, waste, aid, fees, policy):
	g = Game.new()
	for p in [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]:
		g.add_piece(p[0],p[1])
	var st = 1
	var repeat = 0
	while st<=36:
		key_seed = id*100000+st*100+repeat*4000
		var slot=(st-1)%9+1
		var lap=floori((st-1)/9.0)
		var th=Rules.STAGES[slot-1].th
		var pre=g.hand.size()
		var el=Rules.THE.get(th,"")
		if aid=="all":
			support(th,slot==9)
		elif aid=="theme" and el!="" and not g.hand.any(func(p):return p.el==el):
			g.add_piece("n",el)
		var size0=g.hand.size()
		var c0=g.coins
		var n=HIGH[mini(st,27)]
		var m=make(slot,lap,n)
		var tries=0
		while m.count!=n and tries<2:
			tries+=1
			m=make(slot,lap,n,60+tries)
		if m.count!=n:
			print("MISS,",",".join([id,waste,aid,fees,policy,st,n,m.count]))
			break
		# Fixed spending probes. Charge only; no simulated extra damage or improved play.
		var fee=0
		if fees!="none" and repeat==0:
			var delta=0 if fees=="flat" else mini(lap,3)
			if slot in [3,6]: fee=2+delta
			if slot==8: fee=3+delta
			if fee>g.coins: fee=0
			g.coins-=fee
		var buys=0
		var extra=[]
		var cost=4
		var prepaid=0
		while g.coins>=cost:
			if extra.size()>=m.missing:
				if policy!="early" or buys>0 or st==36: break
				prepaid=1
			g.coins-=cost
			buys+=1
			capsule(th,buys)
			extra=Rules.usable_pieces("normal",g.hand.slice(size0))
			cost=4 if policy in ["old","income"] else mini(8,4+buys)
		var spent=c0-g.coins-fee
		var shortfall=maxi(0,m.missing-extra.size())
		var gap=maxi(0,n-Rules.usable_pieces(th,g.hand).size())
		var r=attempt(m,extra,lap)
		var blocked=r==null
		if blocked: r={loss=0,gain=0,spent=[],boss_alive=false}
		var kills=r.gain-(2 if r.loss==0 and not blocked else 0)
		var income=r.gain if policy in ["old","prices"] else r.gain-ceili(maxi(0,kills-4)/2.0)
		g.hand=g.hand.filter(func(p):return not r.spent.has(p.id))
		var drain=mini(waste,g.hand.size())
		for j in drain: g.hand.pop_front()
		g.hp-=r.loss
		g.coins+=income
		if slot==9 and g.hp>0 and not r.boss_alive and not blocked: g.hp=mini(5,g.hp+2)
		print("ROW,",",".join([id,waste,aid,fees,policy,st,repeat,n,m.enemies.size(),size0,size0-pre,c0,m.missing,buys,spent,prepaid,fee,shortfall,gap,int(blocked),kills,r.loss,g.hp,income,g.coins,g.hand.size(),drain,tries,int(r.boss_alive)]))
		if blocked or g.hp<=0: break
		if r.boss_alive:
			repeat+=1
			assert(repeat<3)
		else:
			repeat=0
			st+=1
		if st<=36: capsule(Rules.STAGES[(st-1)%9].th,50)
	g.piece_info.free()
	g.free()

func _init():
	assert("--test-mode" in OS.get_cmdline_user_args())
	var first=int(OS.get_environment("FIRST"))
	var count=maxi(1,int(OS.get_environment("COUNT")))
	for id in range(first,first+count):
		cache.clear()
		for waste in [0,2]:
			for aid in ["all","theme","off"]:
				for fees in ["none","flat","rising"]:
					trial(id,waste,aid,fees,"both")
				if aid=="all":
					for policy in ["old","income","prices","early"]:
						trial(id,waste,aid,"none",policy)
	quit()
