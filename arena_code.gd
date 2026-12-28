# ===== 맵 만들기: 맵 자료와 공유 코드 (화면과 상관없는 순수한 계산) =====
# 맵 하나는 아래 모양의 사전이에요.
#  {name 이름, theme 테마, W 가로, H 세로,
#   tiles 칸마다 지형 번호(TILES의 순서),
#   things 칸 번호 → 그 위에 놓인 것 하나,
#   bag 도미노 종류마다 개수(KINDS의 순서),
#   trial 만드는 사람이 만들기 화면에서 놓아 본 도미노 (sol과 같은 모양, 코드에는 안 담김),
#   sol 만든 사람이 직접 전멸한 배치 [{x, y, dir, i 종류 번호}]}
# things 의 값: {t = "push"} 밀기 칸 / {t = "ball"} 구슬 / {t = "dom", k, el, dir} 고정 도미노 /
#              {t = "piece", pc 말 모양, el 속성, hp 체력}
#
# 공유 코드는 이 내용을 비트(0과 1)로 촘촘히 담고 글자로 바꾼 거예요. 앞의 "DM1-"은 코드 형식 번호예요.
# 남이 보낸 글자를 읽는 곳이라, 범위를 벗어난 값은 모두 거절해요.
extends RefCounted

const HEAD := "DM1-"
# 연쇄 계산(rules.gd의 Sim)이 바뀌어 옛 맵의 결과가 달라질 수 있을 때 1 올려요. tests/arena_code_test.gd 가 알려 줘요.
const RULES := 2  # 긴 구슬 경로의 40칸 제한 해제
const W_MIN := 6
const W_MAX := 13
const H_MIN := 4
const H_MAX := 9
const BAG_MAX := 16     # 가방에 넣을 수 있는 도미노 수
const PUSH_MAX := 3     # 밀기 칸 수
const NAME_MAX := 12    # 이름 글자 수
const HP_MAX := 4

# 순서를 바꾸면 옛 코드가 다르게 읽혀요. 새 것은 맨 뒤에만 더하기
const THEMES := ["normal", "pond", "elec", "lava", "boss"]
const TILES := ["f", "rock", "hole", "water", "lily", "lava", "wood", "wire", "puddle", "mir0", "mir1", "sw", "door"]
const THINGS := ["push", "ball", "piece", "dom"]
const PIECES := ["pawn", "bishop", "knight", "rook", "queen", "king"]
const ELS := ["", "fire", "water", "elec"]
const DOMS := ["n", "big", "split"]
const FOE_TYPE := {pawn = "slime", bishop = "drop", knight = "iron", rook = "ice"}
const COUNTER := {"": "", "fire": "water", "water": "elec", "elec": "fire"}   # 속성 말의 약점

# 도미노 종류 12가지: 번호 = 모양 × 4 + 속성
static func kind_index(k: String, el: String) -> int:
	return DOMS.find(k) * 4 + ELS.find(el)

static func kind_of(i: int) -> Dictionary:
	return {k = DOMS[i / 4], el = ELS[i % 4]}

static func blank(theme := "normal", w := 9, h := 6) -> Dictionary:
	var tiles := []
	tiles.resize(w * h)
	tiles.fill(0)
	var bag := []
	bag.resize(DOMS.size() * ELS.size())
	bag.fill(0)
	return {name = "", theme = theme, W = w, H = h, tiles = tiles, things = {}, bag = bag, trial = [], sol = []}

static func bag_total(d: Dictionary) -> int:
	var n := 0
	for c in d.bag:
		n += c
	return n

static func count_things(d: Dictionary, kind: String) -> int:
	return d.things.values().filter(func(v): return v.t == kind).size()

static func is_boss(v: Dictionary) -> bool:
	return v.t == "piece" and v.pc in ["queen", "king"]

# 이 지형 위에 이것을 놓을 수 있나
static func fits(tile: int, thing: Dictionary) -> bool:
	var t: String = TILES[tile]
	match thing.t:
		"push": return t == "f"
		"ball": return t in ["f", "wire", "puddle"]
	return t in ["f", "wire", "puddle", "lily"]

# 판을 시작하기에 모자란 것. 다 갖췄으면 빈 글
static func missing(d: Dictionary) -> String:
	if count_things(d, "push") == 0:
		return "금색 시작 칸이 필요함"
	if count_things(d, "piece") == 0:
		return "쓰러뜨릴 말이 필요함"
	if bag_total(d) == 0:
		return "가방에 도미노가 필요함"
	return ""

# 게임 판(rules.gd와 board.gd가 쓰는 모양)으로 바꾸기
static func to_board(d: Dictionary) -> Dictionary:
	var cells := []
	for i in d.tiles.size():
		var t: String = TILES[d.tiles[i]]
		var c := {t = t, push = false}
		if t.begins_with("mir"):
			c.t = "mir"
			c.m = int(t.substr(3))
		cells.append(c)
	var out := {W = d.W, H = d.H, cells = cells, enemies = [], balls = [], doms = [], sol = [],
		theme = d.theme, decor = "mix" if d.theme == "boss" else d.theme}
	var keys: Array = d.things.keys()
	keys.sort()
	for k in keys:
		var v: Dictionary = d.things[k]
		var x: int = k % d.W
		var y: int = k / d.W
		match v.t:
			"push": cells[k].push = true
			"ball": out.balls.append({x = x, y = y})
			"dom": out.doms.append({x = x, y = y, dir = v.dir, p = {k = v.k, el = v.el, id = -1}, fixed = true})
			"piece":
				if is_boss(v):   # 퀸·킹은 면역이 없고, 고른 속성이 약점
					out.enemies.append({x = x, y = y, type = "boss", imm = "", weak = v.el, hp = v.hp, max = v.hp,
						kind = "mid" if v.pc == "queen" else "boss"})
				else:
					out.enemies.append({x = x, y = y, type = FOE_TYPE[v.pc], pc = v.pc, hp = v.hp, max = v.hp,
						imm = v.el, weak = COUNTER[v.el]})
	return out

static func to_hand(d: Dictionary) -> Array:
	var hand := []
	for i in d.bag.size():
		for n in d.bag[i]:
			var p := kind_of(i)
			p.id = hand.size()
			hand.append(p)
	return hand

# 이 배치로 밀면 전멸하나 (가방 개수와 놓을 수 있는 칸인지도 확인)
static func wins(d: Dictionary, placed: Array) -> bool:
	return left_after(d, placed) == 0

# 이 배치로 밀었을 때 남는 말의 수. 밀 수 없는 배치면 -1
static func left_after(d: Dictionary, placed: Array) -> int:
	if placed.is_empty() or missing(d) != "":
		return -1
	var m := to_board(d)
	var left: Array = d.bag.duplicate()
	var used := {}
	var starts := []
	for s in placed:
		if s.x < 0 or s.y < 0 or s.x >= d.W or s.y >= d.H or used.has(Vector2i(s.x, s.y)):
			return -1
		used[Vector2i(s.x, s.y)] = true
		left[s.i] -= 1
		var k: int = s.y * d.W + s.x
		if left[s.i] < 0 or Rules.NOSTAND.has(m.cells[k].t):
			return -1
		if d.things.has(k) and d.things[k].t != "push":
			return -1
		m.doms.append({x = s.x, y = s.y, dir = s.dir, p = kind_of(s.i)})
	for i in m.doms.size():   # 게임과 같이, 밀기 칸 위의 도미노가 모두 함께 밀림
		if m.cells[m.doms[i].y * m.W + m.doms[i].x].push:
			starts.append(i)
	if starts.is_empty():
		return -1
	Rules.simulate(m, starts, true, {})
	return m.enemies.filter(func(e): return not e.get("dead", false)).size()

static func proven(d: Dictionary) -> bool:
	return wins(d, d.sol)

# 이름 다듬기: 줄바꿈 같은 보이지 않는 글자를 빼고 길이를 맞춤
static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().strip_escapes():
		var u := c.unicode_at(0)
		# 글자 방향을 뒤집거나 안 보이는 글자, 다른 글자에 겹쳐 쌓이는 글자는 뺌
		if u < 32 or (u >= 0x7f and u < 0xa0) or (u >= 0x300 and u < 0x370) or (u >= 0x200b and u <= 0x200f) \
				or (u >= 0x2028 and u <= 0x202e) or (u >= 0x2060 and u <= 0x206f) or u == 0xfeff or u >= 0xfff0:
			continue
		out += c
	return out.substr(0, NAME_MAX).strip_edges()

# ----- 비트 쓰기와 읽기 -----
class Bits:
	var bytes := PackedByteArray()
	var at := 0          # 지금까지 쓰거나 읽은 비트 수
	var bad := false     # 끝을 넘어 읽으려 했음

	func put(value: int, n: int) -> void:
		for i in range(n - 1, -1, -1):
			if at % 8 == 0:
				bytes.append(0)
			if (value >> i) & 1:
				bytes[at / 8] |= 128 >> (at % 8)
			at += 1

	func take(n: int) -> int:
		var v := 0
		for i in n:
			if at / 8 >= bytes.size():
				bad = true
				return 0
			v = v << 1 | (1 if bytes[at / 8] & (128 >> (at % 8)) else 0)
			at += 1
		return v

# 오타 확인 값 16비트 (md5 앞부분)
static func checksum(body: PackedByteArray) -> int:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(body)
	var r := h.finish()
	return r[0] << 8 | r[1]

static func encode(d: Dictionary) -> String:
	var b := Bits.new()
	b.put(RULES, 8)
	b.put(THEMES.find(d.theme), 3)
	b.put(d.W - W_MIN, 3)
	b.put(d.H - H_MIN, 3)
	for i in d.tiles.size():
		var v = d.things.get(i)
		if d.tiles[i] == 0 and v == null:   # 빈 칸은 1비트
			b.put(0, 1)
			continue
		b.put(1, 1)
		b.put(d.tiles[i], 4)
		b.put(0 if v == null else 1, 1)
		if v == null:
			continue
		b.put(THINGS.find(v.t), 2)
		if v.t == "piece":
			b.put(PIECES.find(v.pc), 3)
			b.put(ELS.find(v.el), 2)
			b.put(v.hp - 1, 2)
		elif v.t == "dom":
			b.put(DOMS.find(v.k), 2)
			b.put(ELS.find(v.el), 2)
			b.put(v.dir, 3)
	for n in d.bag:
		b.put(1 if n else 0, 1)
		if n:
			b.put(n - 1, 4)
	b.put(d.sol.size(), 5)
	for s in d.sol:
		b.put(s.y * d.W + s.x, 7)
		b.put(s.dir, 3)
		b.put(s.i, 4)
	var title := clean_name(d.name).to_utf8_buffer()
	b.put(title.size(), 6)
	for u in title:
		b.put(u, 8)
	var sum := checksum(b.bytes)
	var all := PackedByteArray([sum >> 8, sum & 255])
	all.append_array(b.bytes)
	return HEAD + Marshalls.raw_to_base64(all).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")

# 글 속에서 코드를 찾아 맵으로 바꾸기. 결과 {map} 또는 {error = 이유}
static func decode(text: String) -> Dictionary:
	# 메신저가 긴 코드를 두 줄로 나눠도 읽게 빈칸과 줄바꿈을 먼저 뺌
	var at := text.find(HEAD)
	if at < 0:
		return {error = "맵 코드가 아님"}
	var broken := {error = "코드가 잘렸거나 잘못됨"}
	var hit := RegEx.create_from_string("^[A-Za-z0-9_\\-\\s]+").search(text.substr(at + HEAD.length(), 2000))
	if hit == null:
		return broken
	var body := RegEx.create_from_string("\\s+").sub(hit.get_string(), "", true)
	# 코드 뒤에 다른 글이 이어 붙었을 수 있어서, 확인 값이 맞는 길이를 찾음: 전체 → 첫 빈칸까지
	for cand in [body, hit.get_string().strip_edges().split(" ")[0].split("\n")[0]]:
		var r := read_body(cand)
		if not r.is_empty():
			return r
	return broken

static func read_body(body: String) -> Dictionary:
	if body.length() < 12 or body.length() > 1000 or body.length() % 4 == 1:
		return {}
	var std := body.replace("-", "+").replace("_", "/")
	while std.length() % 4:
		std += "="
	var all := Marshalls.base64_to_raw(std)
	if all.size() < 8:
		return {}
	var b := Bits.new()
	b.bytes = all.slice(2)
	if checksum(b.bytes) != (all[0] << 8 | all[1]):
		return {}
	var d := read_map(b)
	if d.is_empty():
		return {error = "코드 내용이 규칙에 안 맞음"}
	if d.newer:
		return {error = "더 새로운 버전의 맵, 게임 업데이트 필요"}
	d.erase("newer")
	if not proven(d):
		return {error = "지금 규칙으로는 깰 수 없는 맵"}
	return {map = d}

static func read_map(b: Bits) -> Dictionary:
	var rules := b.take(8)
	var th := b.take(3)
	var w := b.take(3) + W_MIN
	var h := b.take(3) + H_MIN
	if rules < 1 or th >= THEMES.size() or w > W_MAX or h > H_MAX:
		return {}
	var d := blank(THEMES[th], w, h)
	d.newer = rules > RULES
	if d.newer:
		return d
	for i in w * h:
		if b.take(1) == 0:
			continue
		var tile := b.take(4)
		if tile >= TILES.size():
			return {}
		d.tiles[i] = tile
		if b.take(1) == 0:
			continue
		var v := {t = THINGS[b.take(2)]}
		if v.t == "piece":
			var pc := b.take(3)
			if pc >= PIECES.size():
				return {}
			v.pc = PIECES[pc]
			v.el = ELS[b.take(2)]
			v.hp = b.take(2) + 1
		elif v.t == "dom":
			var k := b.take(2)
			if k >= DOMS.size():
				return {}
			v.k = DOMS[k]
			v.el = ELS[b.take(2)]
			v.dir = b.take(3)
		if not fits(tile, v):
			return {}
		d.things[i] = v
	for i in d.bag.size():
		d.bag[i] = b.take(4) + 1 if b.take(1) else 0
	for i in b.take(5):
		var c := b.take(7)
		var dir := b.take(3)
		var kind := b.take(4)
		if c >= w * h or kind >= d.bag.size():
			return {}
		d.sol.append({x = c % w, y = c / w, dir = dir, i = kind})
	var title := PackedByteArray()
	for i in b.take(6):
		title.append(b.take(8))
	if b.bad or bag_total(d) > BAG_MAX or count_things(d, "push") > PUSH_MAX:
		return {}
	if d.things.values().filter(is_boss).size() > 1:
		return {}
	d.name = clean_name(title.get_string_from_utf8())
	return d
