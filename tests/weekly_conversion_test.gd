extends SceneTree
const Weekly = preload("res://weekly.gd")
class FakeRank:
	extends "res://weekly_rank.gd"
	func query(_w: int, _call: String, q: Dictionary) -> Variant:
		var result = []
		for i in 11:
			var row = {score = 70 if i < 10 else 60, kills = 1 if i < 10 else 7, count = 3 if i < 10 else 5}
			result.append({document={name="rows/"+str(i), fields=row}})
		return result.slice(0, q.structuredQuery.limit)
class FakeAccount:
	var me := {uid="10", name=3, terms=1}
	func values(fields): return fields
func _initialize():
	var r=FakeRank.new()
	var w=Weekly.new()
	w.arena={game={test_session=true}}
	w.week=Weekly.this_week()
	r.setup({SafeFile=preload("res://safe_file.gd"),arena={weekly=w},account=FakeAccount.new(),test_session=false})
	for example in [[70,1,3,4],[50,1,5,0],[4,1,3,4],[60,7,5,60],[4020,34,13,384],[384,34,13,384]]:
		var row={score=example[0],kills=example[1],count=example[2]}
		r.modern(row,0)
		assert(row.score==example[3])
	assert(await r.load_rows(0))
	assert(r.table().players==11 and r.table().rows.size()==10 and r.table().me.place==1)
	assert(r.table().rows[1].place==2 and r.table().rows[9].place==2)
	w.best=4
	w.record={kills=1,count=3}
	w.sign_out()
	assert(not r.unsent())
	w.best=6
	r.account.me.terms=0
	assert(not r.unsent())
	r.account.me.terms=1
	assert(r.unsent())
	w.free()
	r.free()
	print("PASS weekly migration, mixed top ten, ties and logout")
	quit()
