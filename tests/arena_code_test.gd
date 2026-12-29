# 공유 코드 검사: 스테이지 62판을 코드로 바꿨다 되돌려도 똑같고 정답으로 전멸되는지,
# 잘리거나 고친 코드를 거절하는지, 연쇄 규칙이 바뀌지 않았는지 확인
# 실행: godot --headless --script tests/arena_code_test.gd
extends SceneTree

const Code = preload("res://arena_code.gd")
# 연쇄 계산 결과를 모은 값. 이 검사가 실패하면 연쇄 규칙이 바뀐 것:
#  옛 맵의 결과가 달라질 수 있으니 일부러 바꾼 것인지 확인하고, 맞으면 Code.RULES 를 1 올린 뒤 새 값으로 고치기
const RULES_PRINT := "34440a6d56b583cd2085978c09d892c0"   # 12-29 판 배치 개편(71판)으로 판 묶음만 바뀜, 규칙은 그대로

var bad := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("실패: ", what)

func from_level(i: int) -> Dictionary:
	var m := Rules.parse_level(Rules.LEVELS[i], Rules.level_hand(i))
	var d := Code.blank(m.theme, m.W, m.H)
	d.name = String(Rules.LEVELS[i].n)
	for k in m.cells.size():
		d.tiles[k] = Code.TILES.find(m.cells[k].t)
		if m.cells[k].push:
			d.things[k] = {t = "push"}
	for e in m.enemies:
		var boss: bool = e.type == "boss"
		var pc: String = ("queen" if e.kind == "mid" else "king") if boss else e.pc
		d.things[e.y * m.W + e.x] = {t = "piece", pc = pc, el = e.weak if boss else e.imm, hp = e.hp}
	for b in m.balls:
		d.things[b.y * m.W + b.x] = {t = "ball"}
	for q in m.doms:
		d.things[q.y * m.W + q.x] = {t = "dom", k = q.p.k, el = q.p.el, dir = q.dir}
	for s in m.sol[0]:
		var n: int = Code.kind_index(s.p.k, s.p.el)
		d.bag[n] += 1
		d.sol.append({x = s.x, y = s.y, dir = s.dir, i = n})
	return d

func _init() -> void:
	var prints := ""
	var longest := 0
	var codes := []
	for i in Rules.LEVELS.size():
		var d := from_level(i)
		check(Code.proven(d), "%d판 정답" % (i + 1))
		var text := Code.encode(d)
		codes.append(text)
		longest = maxi(longest, text.length())
		var r := Code.decode("이거 깨 봐!\n" + text + "\n재밌음")
		check(r.has("map") and r.map == d, "%d판 되돌리기 %s" % [i + 1, r.get("error", "")])
		# 연쇄 결과 지문: 맞은 때와 피해
		var m := Code.to_board(d)
		var n0: int = m.doms.size()
		for s in d.sol:
			m.doms.append({x = s.x, y = s.y, dir = s.dir, p = Code.kind_of(s.i)})
		var starts := range(n0, m.doms.size()).filter(func(q): return m.cells[m.doms[q].y * m.W + m.doms[q].x].push)
		for h in Rules.simulate(m, starts, true, {}).hits:
			prints += "%d,%.2f,%d;" % [h.e, h.t, h.dmg]
	print("가장 긴 코드 %d자, 규칙 지문 %s" % [longest, prints.md5_text()])
	check(prints.md5_text() == RULES_PRINT, "연쇄 규칙이 바뀜 (위 설명 참고)")
	broken_codes(codes)
	every_part()
	hand_made()
	print("공유 코드 검사 ", "통과" if bad == 0 else "실패 %d개" % bad)
	quit(1 if bad else 0)

# 잘린 코드, 한 글자 고친 코드, 엉뚱한 글
func broken_codes(codes: Array) -> void:
	for text in ["", "안녕", "DM1-", "DM1-!!!!", "DM1-AAAAAAAAAAAAAAAA", "DM2-abcdefghijkl", "DM1-" + "A".repeat(5000)]:
		check(Code.decode(text).has("error"), "거절: " + text.left(20))
	seed(7)
	for text: String in codes:
		check(Code.decode(text.left(text.length() - 1 - randi() % 20)).has("error"), "잘린 코드")
		var at := 4 + randi() % (text.length() - 5)
		check(Code.decode(text.left(at) + ("A" if text[at] != "A" else "B") + text.substr(at + 1)).has("error"), "고친 코드")
		# 두 줄로 나뉜 코드는 읽혀야 함
		check(Code.decode(text.insert(40, "\n")).has("map"), "두 줄 코드")
	# 확인 값까지 맞춘 가짜: 아무 값이나 넣어도 멈추거나 이상한 맵이 나오지 않아야 함
	var opened := 0
	for i in 3000:
		var body := PackedByteArray([1])
		for k in 10 + randi() % 90:
			body.append(randi() % 256 if randi() % 3 else 0)
		var sum := Code.checksum(body)
		var all := PackedByteArray([sum >> 8, sum & 255])
		all.append_array(body)
		if Code.decode("DM1-" + Marshalls.raw_to_base64(all).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")).has("map"):
			opened += 1
	check(opened == 0, "가짜 코드가 열림 %d" % opened)

# 스테이지에 없는 지형·장치·말도 빠짐없이 되돌아오는지 (정답 검사는 빼고 내용만)
func every_part() -> void:
	var d := Code.blank("boss", 13, 9)
	for i in Code.TILES.size():
		d.tiles[i] = i
	var k := 20
	for pc in Code.PIECES:
		for el in Code.ELS:
			if pc in ["queen", "king"] and not (pc == "king" and el == "fire"):
				continue
			d.things[k] = {t = "piece", pc = pc, el = el, hp = 1 + k % 4}
			k += 1
	for kind in Code.DOMS:
		for dir in 8:
			d.things[k] = {t = "dom", k = kind, el = Code.ELS[dir % 4], dir = dir}
			k += 1
	d.things[k] = {t = "ball"}
	d.things[k + 1] = {t = "push"}
	for i in d.bag.size():
		d.bag[i] = 1
	d.name = "가나다라마바사아자차카타"
	var text := Code.encode(d)
	var b := Code.Bits.new()
	var std := text.substr(4).replace("-", "+").replace("_", "/")
	while std.length() % 4:
		std += "="
	b.bytes = Marshalls.base64_to_raw(std).slice(2)
	var r := Code.read_map(b)
	r.erase("newer")
	check(r == d, "모든 부품 되돌리기")
	check(Code.decode(text).get("error", "") == "지금 규칙으로는 깰 수 없는 맵", "정답 없는 맵 거절")
	check(Code.clean_name(" 가\n나\u202e다\u200b ") == "가나다", "이름 다듬기")

# 반사벽과 갈래를 쓰는 맵: 도미노가 구슬을 치고, 벽에서 꺾인 구슬이 말을 침
func hand_made() -> void:
	var d := Code.blank("normal", 8, 5)
	d.name = "거울"
	d.bag[0] = 1
	d.things[1 * 8 + 0] = {t = "push"}
	d.things[1 * 8 + 1] = {t = "ball"}
	d.tiles[1 * 8 + 5] = Code.TILES.find("mir1")
	d.things[4 * 8 + 5] = {t = "piece", pc = "pawn", el = "", hp = 1}
	d.sol = [{x = 0, y = 1, dir = 0, i = 0}]
	check(Code.proven(d), "반사벽 맵")
	check(Code.decode(Code.encode(d)).has("map"), "반사벽 코드")
	var s := Code.blank("normal", 8, 5)
	s.bag[Code.kind_index("split", "")] = 1
	s.things[2 * 8 + 1] = {t = "push"}
	s.things[1 * 8 + 2] = {t = "piece", pc = "pawn", el = "", hp = 1}
	s.things[3 * 8 + 2] = {t = "piece", pc = "rook", el = "fire", hp = 1}
	s.sol = [{x = 1, y = 2, dir = 0, i = Code.kind_index("split", "")}]
	check(Code.proven(s), "갈래 맵")
	check(Code.decode(Code.encode(s)).has("map"), "갈래 코드")
	s.sol.append(s.sol[0].duplicate())
	check(not Code.proven(s), "가방보다 많이 쓴 정답")
