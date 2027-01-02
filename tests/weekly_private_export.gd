# godot --headless -s tests/weekly_private_export.gd -- 주차 /비공개경로/원본.var
# 공개 저장소 안에는 정답을 쓰지 않는다. 로컬의 신뢰하는 생성기 출력만 사용한다.
extends SceneTree
const W = preload("res://weekly.gd")
const Rank = preload("res://weekly_rank.gd")
const Code = preload("res://arena_code.gd")

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() != 2 or not a[0].is_valid_int() or not a[1].is_absolute_path() or a[1].begins_with("res://"):
		return quit(1)
	var w := int(a[0])-1
	if w < 0 or w >= W.Maps.MAPS.size(): return quit(1)
	var file := FileAccess.open(a[1],FileAccess.READ)
	if not file: return quit(1)
	var d = file.get_var()
	if not d is Dictionary or not d.has("best"): return quit(1)
	var m := W.info(w)
	var row := {week=w+1,mapId=m.id,score=m.par,sol=Rank.pack(d.best.map(func(q): return {x=q.x,y=q.y,dir=q.dir,i=Code.kind_index(q.k,q.el)}))}
	if W.checked_answer(w,row).is_empty():
		printerr("No matching clear at the recorded score")
		return quit(1)
	var path := OS.get_environment("HOME").path_join(".dominomate-private")
	if DirAccess.make_dir_recursive_absolute(path) != OK: return quit(1)
	var out := FileAccess.open(path.path_join("week-%d.json" % (w+1)), FileAccess.WRITE)
	if not out: return quit(1)
	out.store_string(JSON.stringify(row))
	out.close()
	print("Verified private answer for week ", w+1)
	quit()
