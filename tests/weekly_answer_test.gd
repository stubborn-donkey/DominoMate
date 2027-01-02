extends SceneTree
const W = preload("res://weekly.gd")
func _init():
	W.feed = [{id="local",par=88,count=1,rows=["Pp....","......","......","......"],elements="",under=""}]
	var r := {mapId="local",score=88,sol="0,0,0,0"}
	assert(W.checked_answer(0,r).size()==1)
	for bad in [{score=87},{mapId="old"},{sol="0,0,4,0"},{sol="0,0,0,40"},{sol="0,0,0,0 0,0,0,0"}]:
		assert(W.checked_answer(0,r.merged(bad,true)).is_empty())
	var w = W.new()
	w.arena={game={mode="arena",screen="",phase="place"},playing={weekly=true,past=true,trial=true,answer=true}}
	assert(not w.active())
	w.keep()
	assert(w.drafts.is_empty())
	w.free()
	print("PASS private solution verification and isolation")
	quit()
