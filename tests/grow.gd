# 판 어렵게 키우기 (시험용): 정답이 하나뿐인 판에 말을 하나씩 더 놓아 봄
#  더 놓은 뒤에도 "정답 하나뿐 + 필요한 도미노가 늘어남"이면 받아들이고, 목표 개수까지 되풀이
# 실행: godot --headless -s tests/grow.gd -- 씨앗 시도횟수 목표개수 "맵|..." "정답" "밑지형" "속성"
extends SceneTree

const Solver = preload("res://tests/solver.gd")
const LIM := 250000

func hand_of(sol: String) -> Array:
	var h := []
	for part in sol.split(" "):
		var a := part.split(",")
		var tag: String = a[3] if a.size() > 3 else ""
		var el := ""
		for e2 in Rules.EL_TAG:
			if tag.contains(Rules.EL_TAG[e2]):
				el = e2
		h.append({k = "big" if tag.contains("b") else "n", el = el})
	return h

func elem_str(elm: Dictionary) -> String:
	var es := []
	for k in elm:
		es.append("%s,%s" % [k, elm[k]])
	return " ".join(es)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	var tries := int(a[1])
	var target := int(a[2])
	var rows: Array = Array(a[3].split("|"))
	var sol: String = a[4]
	var und: String = a[5] if a.size() > 5 else ""
	var elm := {}
	if a.size() > 6:
		for part in a[6].split(" ", false):
			var q := part.split(",")
			elm["%s,%s" % [q[0], q[1]]] = q[2]
	var k: int = sol.split(" ").size()
	var H := rows.size()
	var W: int = rows[0].length()
	for t in tries:
		if k >= target:
			break
		var x := randi() % W
		var y := randi() % H
		if rows[y][x] != ".":
			continue
		var ch: String = ["p", "b", "n", "r", "p", "b"][randi() % 6]
		var el: String = ["", "fire", "water", "elec"][randi() % 4]
		var r2: Array = rows.duplicate()
		r2[y] = r2[y].substr(0, x) + ch + r2[y].substr(x + 1)
		var e2: Dictionary = elm.duplicate()
		if el != "":
			e2["%d,%d" % [x, y]] = el
		var hand := hand_of(sol)
		hand.append({k = "n", el = ""})
		hand.append({k = "n", el = ["fire", "water", "elec"][randi() % 3]})
		var L2 := {map = r2, sol = sol, th = "normal", under = und, elements = e2}
		var m2 := Rules.parse_level(L2, hand)
		var sv = Solver.new(m2, hand)
		sv.limit_nodes = LIM
		var best = sv.solve(k + 1)
		if best == null or best.size() <= k:
			continue
		var hk := []
		var nel := 0
		for b in best:
			hk.append({k = b.k, el = b.get("el", "")})
			if b.get("el", "") != "":
				nel += 1
		if nel == 0:
			continue
		var sv3 = Solver.new(m2, hk)
		sv3.limit_nodes = LIM
		var c: int = sv3.count(best.size(), 2)
		if c != 1 or sv3.nodes > LIM:
			continue
		rows = r2
		elm = e2
		sol = sv.key_of(best)
		k = best.size()
		printerr("grow t=%d min=%d" % [t, k])
		print("FOUND seed=%s W=%d H=%d th=mix en=0 min=%d count=1 nodes=%d hand=- sol=%s" % [a[0] + "_" + str(k), W, H, k, sv.nodes, sol])
		print("MAP " + "|".join(rows))
		print("UNDER " + und)
		print("ELEM " + elem_str(elm))
	quit()
