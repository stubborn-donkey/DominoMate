extends SceneTree
const Record = preload("res://board_record.gd")
const Game = preload("res://main.gd")

func _init():
	var tele := preload("res://telemetry.gd").new()
	var queued := {name="board", t=1735689599.0, theme="pond", stage_name="old"}
	var fields := tele.firestore_fields(queued)
	assert(fields.t.stringValue == "2025-01-01 08:59:59+09:00")
	assert(not fields.has("theme") and not fields.has("stage_name"))
	assert(queued.t == 1735689599 and tele.firestore_fields(queued) == fields)
	assert(tele.firestore_fields({name="level_end", t=123}).t.integerValue == "123")
	tele.free()
	var g := Game.new()
	for k in 10: g.add_piece("n",["","","","water","fire","elec"][k%6])
	for i in 18:
		seed(1234+i)
		var m := Rules.gen(i%9+1,g.hand,{},int(i/9),0)
		var snapshot := Record.pack_map(m,g.hand,{},1234+i,0)
		var restored := Record.unpack_map(JSON.parse_string(JSON.stringify(snapshot)))
		assert(restored.board == m and restored.initial_hand == g.hand)
		var b: Dictionary = restored.board
		for line in b.sol:
			for d in line:
				b.doms.append({x=d.x,y=d.y,dir=d.dir,p=d.p})
		Rules.simulate(b,g.find_push_starts(b),true,restored.relics)
		assert(b.enemies.all(func(e):return e.get("dead",false)))
	var row := {first_push_sec=-1,attempt_sec=[],play_sec=10}
	Record.attempt(row,10,["a"],false)
	row.play_sec = 17
	Record.attempt(row,7,["b"],true)
	Record.resolve(row,2,true)
	Record.attempt(row,3,["c"],true)
	Record.resolve(row,0,true)
	assert(row.last_failed_layout == ["b"])
	assert(row.attempt_results == ["leave","fail","clear"])
	assert(row.attempt_remaining == [-1,2,0])
	assert(row.first_layout==["a"] and row.final_layout==["c"])
	assert(row.first_push_sec==17 and row.attempt_sec==[10,7,3])
	var old := {attempt_sec=[5],first_push_sec=5}
	Record.ensure_history(old)
	assert(old.attempt_results == ["unknown"] and old.attempt_remaining == [-1])
	for i in Record.MAX_ATTEMPTS:
		Record.attempt(old,2,[str(i)],true)
		Record.resolve(old,1,true)
	assert(old.attempts_truncated and old.attempt_sec.size() == Record.MAX_ATTEMPTS)
	assert(old.attempt_results.size() == old.attempt_remaining.size() and old.attempt_remaining.size() == old.attempt_sec.size())
	assert(old.last_failed_layout == [str(Record.MAX_ATTEMPTS-1)])
	g.piece_info.free()
	g.free()
	print("PASS: restored and solved 18 challenge boards, first and final attempts")
	quit()
