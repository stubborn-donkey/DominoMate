# 주간 맵 목록 전체 검사: 옮겨 적은 맵에서 캐낸 풀이가 정말 전멸하는지, 적어 둔 컴퓨터 기록이 맞는지, 주차가 차례대로인지
# godot --headless -s tests/weekly_maps_test.gd -- 풀이파일들...   (1주차부터 순서대로, 같은 맵은 a.var+b.var)
extends SceneTree
const Weekly = preload("res://weekly.gd")
const Code = preload("res://arena_code.gd")

func _initialize() -> void:
	var bad := 0
	var args := OS.get_cmdline_user_args()
	if args.size() != Weekly.Maps.MAPS.size(): bad += 1
	for w in args.size():
		var d := Weekly.board(w)
		var foes: int = d.things.values().filter(func(x): return x.t == "piece").size()
		var top := 0
		var n := 0
		var fail := 0
		var scores := {}
		for f in args[w].split("+"):
			for p in FileAccess.open(f, FileAccess.READ).get_var().wins:
				var l: Array = p.map(func(q): return {x = q.x, y = q.y, dir = q.dir, i = Code.kind_index(q.k, q.el)})
				n += 1
				if not Code.wins(d, l): fail += 1
				var sc := Weekly.score(foes, foes, l)
				scores[sc] = true
				top = maxi(top, sc)
		var ok: bool = fail == 0 and top == Weekly.info(w).par and args[w].contains(Weekly.info(w).id)
		if not ok: bad += 1
		print("통과: " if ok else "실패: ", "%d주차 %s 말 %d, 풀이 %d개(실패 %d), 점수 %d가지, 최고 %d" % [w + 1, Weekly.info(w).id, foes, n, fail, scores.size(), top])
	print("주간 맵 검사: 문제 %d개" % bad)
	quit(1 if bad else 0)
