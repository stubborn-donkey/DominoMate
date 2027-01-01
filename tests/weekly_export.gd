# 캔 맵(.var)들을 weekly_maps.gd 로 옮겨 적기. 정답은 적지 않고 컴퓨터 기록만 남김. 준 차례대로 1주차부터 쓰임
# godot --headless -s tests/weekly_export.gd -- a.var b.var ...   (같은 맵의 결과가 여럿이면 a.var+a_2.var 처럼 이어 씀)
extends "res://tests/weekly_big.gd"

func main() -> void:
	var out := "# 주간 대결 맵 목록 (tests/weekly_export.gd 가 만든 파일. 이미 열린 주의 줄은 바꾸거나 옮기지 말고, 새 맵은 맨 뒤에 더하기)\n"
	out += "# P 시작 칸, O 구슬, s 버튼, D 문, p 폰, b 비숍, n 나이트, r 룩, k 체력 2 나이트, i 체력 2 룩, o 구멍, # 바위, = 낙뢰 자국, ~ 물, ^ 용암, % 석탄\n"
	out += "# par = 컴퓨터가 찾은 가장 높은 총점(증명된 최고는 아님), count = 그때 도미노 수, under = 말이 선 칸의 지형, elements = 말의 속성\nconst MAPS := [\n"
	for arg in OS.get_cmdline_user_args():
		var d = null
		var best = null
		for f in arg.split("+"):
			d = FileAccess.open(f, FileAccess.READ).get_var()
			if best == null or price(d.best) < price(best): best = d.best
		assert(price(best) < RANGE and Solver.new(d.m, []).probe(best)[0])
		var els: String = d.elems
		for e in d.m.enemies:
			if e.th: els += " %d,%d,%s" % [e.x, e.y, e.imm]
		out += "\t{id = \"%s\", par = %d, count = %d,\n\t\tunder = \"%s\",\n\t\telements = \"%s\",\n\t\trows = [\n" % [arg.split("+")[0].get_file().get_basename().trim_prefix("sample-map-").get_slice("_", 0), d.m.enemies.size() * 10 + 80 - cost(best) / 5, best.size(), d.under, els.strip_edges()]
		for r in d.rows: out += "\t\t\t\"%s\",\n" % r
		out += "\t\t]},\n"
		print(arg.get_file(), " 말 ", d.m.enemies.size(), " 구슬 ", d.m.balls.size(), " 값 ", cost(best), " 도미노 ", best.size(), " 쓰임 ", used(d.m, best), " 문 필요 ", needs_door(d.m, best))
	FileAccess.open("res://weekly_maps.gd", FileAccess.WRITE).store_string(out + "]\n")
	quit()
