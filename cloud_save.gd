# 서버에 보관한 기록과 이 기기의 기록을 합치는 계산 (화면·인터넷과 상관없음, account.gd 가 씀)
extends RefCounted

const MAPS_MAX := 4 << 20
const LAYOUT := 2   # 판 이름표 배치 판수 (2 = 12-29 개편: 튜토리얼 8판, 속성 연습판을 각 땅 맨 앞으로)
const LEVEL_SECTIONS := ["stars2", "fails", "skipped", "stage_hints", "stage_stats"]

# 옛 배치로 적힌 판 기록을 새 이름표로 옮김 (예: 옛 tutorial_9 첫 물 → pond_1, 옛 pond_1 → pond_4)
static func upgrade(cf: ConfigFile) -> void:
	if int(cf.get_value("meta", "layout", 1)) >= LAYOUT:
		return
	for s in LEVEL_SECTIONS:
		if not cf.has_section(s): continue
		var old := {}
		for k in cf.get_section_keys(s): old[k] = cf.get_value(s, k)
		cf.erase_section(s)
		for i in Rules.LEVELS.size():
			var was := Rules.legacy_id(i)
			if was != "" and old.has(was):
				cf.set_value(s, Rules.level_id(i), old[was])
	cf.set_value("meta", "layout", LAYOUT)

# a = 이 기기, b = 서버. 어느 쪽에서든 얻은 것은 남기고, 설정은 이 기기 것을 씀
static func merge(a: ConfigFile, b: ConfigFile) -> ConfigFile:
	upgrade(a)
	upgrade(b)
	var out := ConfigFile.new()
	for s in b.get_sections():
		if s in ["dev", "settings"]: continue
		for k in b.get_section_keys(s): out.set_value(s, k, b.get_value(s, k))
	for s in a.get_sections():
		for k in a.get_section_keys(s):
			var x = a.get_value(s, k)
			var y = out.get_value(s, k) if out.has_section_key(s, k) else null
			if y == null or typeof(x) != typeof(y): out.set_value(s, k, x)
			else: out.set_value(s, k, pick(s, k, x, y))
	if a.get_value("best", "score", 0) != b.get_value("best", "score", 0):   # 최고 점수와 그때의 단계는 한 쌍
		var from := a if a.get_value("best", "score", 0) > b.get_value("best", "score", 0) else b
		out.set_value("best", "score_stage", from.get_value("best", "score_stage", 0))
	# 도전 별: 더 많이 모은 쪽의 잔액. 똑같이 모았으면 적은 쪽(이미 쓴 것) → 합치기로 별이 불어나지 않음
	if a.has_section_key("skins", "wallet") and b.has_section_key("skins", "wallet"):
		var ea: int = a.get_value("skins", "earned", 0)
		var eb: int = b.get_value("skins", "earned", 0)
		var from := a if ea > eb or (ea == eb and a.get_value("skins", "wallet") <= b.get_value("skins", "wallet")) else b
		for k in ["wallet", "star_run", "star_stage", "star_count"]:
			if from.has_section_key("skins", k): out.set_value("skins", k, from.get_value("skins", k))
	return out

static func pick(s: String, k: String, x, y):
	match s:
		"stars2", "skin_seen_bits": return x | y          # 별 1·2·3개를 비트로 적음
		"best", "skin_kills": return maxi(x, y)
		"skin_eq": return x if x != 0 else y
		"stage_hints":
			var seen := []
			for hint in x + y:
				if not seen.has(hint): seen.append(hint)
			return seen
		"stage_stats": return x if x.get("pushes", 0) >= y.get("pushes", 0) else y
		"skins":
			if k == "final" or k == "pending":
				var both: Dictionary = y.duplicate()
				both.merge(x, true)
				return both
			if k == "earned": return maxi(x, y)
	if x is bool and s != "settings": return x or y
	return x

# 아레나 맵: 같은 맵은 하나로, 다른 맵은 모두 남김
static func merge_maps(a: Array, b: Array) -> Array:
	var out := a.duplicate()
	var seen := {}
	for e in a: seen[var_to_bytes(e.map)] = e
	for e in b:
		var id := var_to_bytes(e.map)
		if not seen.has(id): out.append(e)
		else:
			if e.best > 0 and (seen[id].best == 0 or e.best < seen[id].best): seen[id].best = e.best
			if e.has("posted"): seen[id].posted = e.posted
	return out

static func pack_maps(maps: Array) -> String:
	return Marshalls.raw_to_base64(var_to_bytes(maps).compress(FileAccess.COMPRESSION_GZIP))

# 올바른 빈 보관함과 복원할 수 없는 자료를 구분한다.
static func decode_maps(text: String) -> Variant:
	var raw := Marshalls.base64_to_raw(text)
	if raw.size() < 18 or raw[0] != 0x1f or raw[1] != 0x8b or raw[2] != 8: return null
	raw = raw.decompress_dynamic(MAPS_MAX, FileAccess.COMPRESSION_GZIP)
	var maps = bytes_to_var(raw) if not raw.is_empty() else null
	if not maps is Array: return null
	for e in maps:
		if not (e is Dictionary and e.get("map") is Dictionary and e.get("best") is int and e.has("got")):
			return null
	return maps

static func unpack_maps(text: String) -> Array:
	var maps = decode_maps(text)
	return maps if maps is Array else []
