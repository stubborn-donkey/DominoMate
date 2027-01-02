# 위클리 맵의 컴퓨터 정답을 모아 answers.json 하나로 만들기. 정답이 들었으니 공개 저장소에 넣지 않기
# godot --headless -s tests/weekly_answers_export.gd -- weekly.json 나갈파일.json 풀이1.var 풀이2.var ...
# weekly.json = 올릴(또는 올라간) 맵 파일. 풀이 파일은 이름이 맵 번호로 시작해야 함. 정말 전멸하고 컴퓨터 점수와 같은 것만 담음
extends SceneTree
const W = preload("res://weekly.gd")
const Feed = preload("res://weekly_feed.gd")
const Rank = preload("res://weekly_rank.gd")
const Code = preload("res://arena_code.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	W.feed = Feed.parse(FileAccess.get_file_as_string(a[0]), "".join(W.TILE.keys() + W.PIECE.keys()))
	var out := []
	var none := []
	for w in W.feed.size():
		var m: Dictionary = W.info(w)
		var row := {}
		for f in a.slice(2):
			if not f.get_file().get_basename().trim_prefix("sample-map-").split("_")[0] == m.id: continue
			var d = FileAccess.open(f, FileAccess.READ).get_var()
			if not d is Dictionary or not d.has("best"): continue
			var r := {week = w + 1, mapId = m.id, score = m.par, sol = Rank.pack(d.best.map(func(q): return {x = q.x, y = q.y, dir = q.dir, i = Code.kind_index(q.k, q.el)}))}
			if not W.checked_answer(w, r).is_empty(): row = r
		if row.is_empty(): none.append(w + 1)
		else: out.append(row)
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(out))
	print("정답 %d개, 없는 주차 %s" % [out.size(), none])
	quit(int(not none.is_empty()))
