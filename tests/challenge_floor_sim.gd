# XDG_DATA_HOME=/tmp/floor godot --headless --script tests/challenge_floor_sim.gd -- --test-mode
# FIRST, COUNT, WASTE, PLAN, STRESS 사용법은 CHALLENGE_FLOOR_RESULTS.md 참고.
extends SceneTree
const Game = preload("res://main.gd")
const LOW = [0,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13,14,14,15,15,16]
const HIGH = [0,3,3,4,4,5,5,6,6,7,8,8,9,10,10,11,11,11,12,13,13,14,14,15,15,15,16,16]
var g
var cache := {}
var key_seed: int

func capsule(theme, roll):
	seed(key_seed + roll)
	g.cap_th = theme
	var best = []
	for opt in g.capsule_options():
		var items = opt.get("items", [])
		if items.size() > best.size(): best = items
	for it in best: g.add_piece(it[0],it[1])

func support(th,boss):
	if g.hand.size()<2:
		for i in 2: g.add_piece("n","")
	if boss:
		while g.hand.size()<8: g.add_piece("n","")
	if th=="normal":
		for i in maxi(0,4-Rules.usable_pieces(th,g.hand).size()): g.add_piece("n","")
	var el = Rules.THE.get(th,"")
	if el!="" and not g.hand.any(func(p): return p.el==el): g.add_piece("n",el)

func make(slot,lap,n,offset=0):
	var key = str(key_seed,":",offset,":",n,":",g.hand)
	if not cache.has(key):
		seed(key_seed+offset)
		var start = Time.get_ticks_msec()
		var m = Rules.gen(slot,g.hand,{},lap,n)
		assert(not m.is_empty())
		m.ms = Time.get_ticks_msec()-start
		m.count = 0
		m.missing = 0
		for line in m.sol:
			for x in line:
				m.count += 1
				if x.pi<0: m.missing += 1
		cache[key] = m
	return cache[key]

# Test every combination of line prefixes that can be filled with purchased plain tiles.
func attempt(m,extra,lap):
	var best = null
	var ways = 1
	var full = extra.size()>=m.missing
	if not full:
		for line in m.sol: ways *= line.size()+1
	for code in ways:
		var pos = code
		var used = []
		var add = []
		var v = 0
		for line in m.sol:
			var take = line.size() if full else pos%(line.size()+1)
			pos = floori(float(pos)/(line.size()+1))
			for j in take:
				var x = line[j]
				if x.pi<0:
					if v>=extra.size():
						v+=1
						break
					used.append(extra[v].id)
					v+=1
				else: used.append(g.hand[x.pi].id)
				add.append({x=x.x,y=x.y,dir=x.dir,p=x.p,fixed=false})
		if v>extra.size(): continue
		var board = m.duplicate(true)
		board.doms.append_array(add)
		var starts = Game.find_push_starts(board)
		if starts.is_empty(): continue
		Rules.simulate(board,starts,true,{})
		var outcome = Game.RelicRules.outcome({}, {},lap,g.hp,5,board)
		# Historical experiments measure the original per-kill income.
		outcome.gain = board.enemies.filter(func(e): return e.get("dead",false)).size() + (2 if outcome.loss==0 else 0)
		var spent = []
		for j in used.size():
			if board.doms[m.doms.size()+j].get("fell",false): spent.append(used[j])
		if best==null or outcome.loss<best.loss or (outcome.loss==best.loss and spent.size()<best.spent.size()):
			best = {loss=outcome.loss, gain=outcome.gain, spent=spent, boss_alive=board.enemies.any(func(e): return e.type=="boss" and not e.get("dead",false))}
	return best

func play(id,waste,plan,start=1,balance=0):
	g = Game.new()
	for p in [["n",""],["n",""],["n",""],["n",""],["n","fire"],["n","water"],["n","elec"],["big",""],["split",""]]:
		g.add_piece(p[0],p[1])
	g.coins=balance
	if start>1:
		g.hand.clear()
		for j in (8 if start==27 else 4):
			g.add_piece("n","water" if j==0 else "")
	for st in range(start,37 if start==1 else start+1):
		key_seed = id*100000+st*100
		var slot=(st-1)%9+1
		var lap=floori((st-1)/9.0)
		var th=Rules.STAGES[slot-1].th
		var pre=g.hand.size()
		support(th,slot==9)
		var size0=g.hand.size()
		var c0=g.coins
		var low=LOW[mini(27,st)]
		var budget=Rules.usable_pieces(th,g.hand).size()+floori(c0/4.0)*3
		var legacy=[3,3,4,4,5,5,6,6,7][st-1] if st<=9 else mini(16,8+floori((st-10)/2.0))
		var n=mini(legacy,budget)
		if plan!="base":
			n=mini(HIGH[mini(27,st)],budget)
			if slot!=9:
				if plan=="B": n=maxi(n,low)
				if plan in ["plus1","plus2"]:
					n=maxi(n,mini(low,budget+int(plan.right(1))))
		var m=make(slot,lap,n)
		var ms=m.ms
		var buys=0
		var extra=[]
		while extra.size()<m.missing and g.coins>=4:
			g.coins-=4
			buys+=1
			capsule(th,buys)
			extra=Rules.usable_pieces("normal",g.hand.slice(size0))
		var shortfall=maxi(0,m.missing-extra.size())
		var fallback=0
		if (plan=="A" or (plan!="base" and slot==9)) and (shortfall>0 or m.count<low):
			var limit=mini(HIGH[mini(st,27)],Rules.usable_pieces(th,g.hand).size())
			for offset in [60,61]:
				var other=make(slot,lap,limit,offset)
				ms+=other.ms
				if other.missing==0 and (m.missing>extra.size() or other.count>m.count or (other.count==m.count and Rules.hard_score(other)>Rules.hard_score(m))):
					m=other
					fallback=1
		var result=attempt(m,extra,lap)
		var blocked=result==null
		if blocked: result={loss=0,gain=0,spent=[]}
		g.hand=g.hand.filter(func(p):return not result.spent.has(p.id))
		var drain=mini(waste,g.hand.size())
		for j in drain: g.hand.pop_front()
		g.hp-=result.loss
		g.coins+=result.gain
		if slot==9 and g.hp>0 and result.loss==0: g.hp=mini(5,g.hp+2)
		print("ROW,",",".join([id,waste,plan,st,low,n,m.count,m.enemies.size(),size0,size0-pre,c0,buys,shortfall,fallback,int(blocked),result.loss,g.hp,g.coins,g.hand.size(),drain,ms]))
		if blocked or g.hp<=0: break
		capsule(Rules.STAGES[st%9].th,50)
	# Game never enters the tree, so its precreated piece panel has no parent.
	g.piece_info.free()
	g.free()

func _init():
	assert("--test-mode" in OS.get_cmdline_user_args())
	var first=int(OS.get_environment("FIRST"))
	var count=maxi(1,int(OS.get_environment("COUNT")))
	var plans=OS.get_environment("PLAN")
	if plans=="": plans="base,A,B"
	for id in range(first,first+count):
		cache.clear()
		for plan in plans.split(","):
			if OS.get_environment("STRESS")=="1":
				for st in ([21] if plan.begins_with("plus") else [21,27]):
					for coins in [0,4,12]: play(id,0,plan,st,coins)
			else:
				play(id,int(OS.get_environment("WASTE")),plan)
	quit()
