# ===== 위클리 메이트의 맵 파일 받기: 앱을 업데이트하지 않아도 새 맵이 나오게 함 =====
# 깃허브 페이지(stubborn-donkey.github.io 저장소)의 domino-mate/weekly.json 을 읽어요. 웹 게임과 앱이 같은 파일을 봄.
# 파일 모양: {"format": 1, "maps": [1주차, 2주차, ...]}. 한 줄은 weekly_maps.gd 와 같고, rules(필요한 연쇄 규칙 번호)가 더 있음
# 파일은 tests/weekly_feed_export.gd 가 만들고 검사함.
extends RefCounted

const Code = preload("res://arena_code.gd")
const URL := "https://stubborn-donkey.github.io/domino-mate/weekly.json"
const PATH := "user://weekly_maps.bin"   # 마지막으로 받은 파일. 인터넷이 없을 때 씀
const FORMAT := 1
const FRESH_MSEC := 3600000              # 한 시간 안에는 다시 안 받음
const FLOOR := ".PO"                     # 빈 칸, 시작 칸, 구슬 (나머지 글자는 weekly.gd 의 TILE 과 PIECE)
# 이 앱이 모르는 규칙·글자가 든 맵 대신 넣는 줄. 업데이트하라고 안내하고 플레이는 막음
const NEWER := {id = "", newer = true, par = 0, count = 0, under = "", elements = "", rows = ["......", "......", "......", "......"]}

# 파일 글자 → 맵 목록. 파일이 통째로 이상하면 빈 목록 (받은 글자는 믿지 않고 하나씩 확인)
static func parse(text: String, letters: String) -> Array:
	if text.length() > 1000000: return []
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary: return []
	var d: Dictionary = json.data
	if not number(d.get("format"), FORMAT, FORMAT) or not d.get("maps") is Array: return []
	return d.maps.map(func(m): return read(m, letters))

static func number(v: Variant, low: int, high: int) -> bool:
	return (v is float or v is int) and v == floorf(v) and v >= low and v <= high

static func read(m: Variant, letters: String) -> Dictionary:
	if not m is Dictionary or not number(m.get("rules"), 1, Code.RULES): return NEWER
	if not number(m.get("par"), 1, 9999) or not number(m.get("count"), 1, 40): return NEWER
	for k in ["id", "under", "elements"]:
		if not m.get(k) is String: return NEWER
	if RegEx.create_from_string("^[0-9A-Za-z_]{1,32}$").search(m.id) == null: return NEWER
	var rows = m.get("rows")
	if not rows is Array or rows.size() < 4 or rows.size() > 14: return NEWER
	for r in rows:
		if not r is String or r.length() != str(rows[0]).length() or r.length() < 6 or r.length() > 24: return NEWER
		for c in r:
			if not (FLOOR + letters).contains(c): return NEWER
	if not "".join(rows).contains("P"): return NEWER
	for pair in [[m.under, Code.TILES], [m.elements, Code.ELS]]:
		for e in pair[0].split(" ", false):
			var p: PackedStringArray = e.split(",")
			if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not pair[1].has(p[2]): return NEWER
			if int(p[0]) < 0 or int(p[0]) >= rows[0].length() or int(p[1]) < 0 or int(p[1]) >= rows.size(): return NEWER
	return {id = m.id, par = int(m.par), count = int(m.count), under = m.under, elements = m.elements, rows = rows}
