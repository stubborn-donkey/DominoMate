# ===== 모두의 맵: 다른 사람이 올린 아레나 맵을 보고 내 맵을 올리기 =====
# Firestore 의 "maps" 표에 맵 하나가 한 줄이에요 (서버 규칙은 firebase/firestore.rules).
#   maps/{맵 번호} = {uid 올린 사람, name 닉네임, code 공유 코드, t 올린 시각, clears 성공한 사람 수, flags 신고 수}
# 맵 번호는 코드로 만든 값이라 같은 맵은 한 번만 올라가요.
# 받은 코드는 arena_code.gd 가 정답을 직접 돌려 보고, 깰 수 없는 맵은 목록에서 빼요.
extends Node

signal changed

const Code = preload("res://arena_code.gd")
const PAGE := 20             # 한 번에 받는 맵 수
const FRESH_MSEC := 60000
const FLAGS_HIDE := 3        # 서로 다른 사람이 이만큼 신고하면 숨김

var arena
var account
var state := "idle"          # idle · loading · ok · error
var rows := []               # [{id, uid, author, clears, map, got = true, best}]
var next := {}               # 다음 쪽을 받을 자리. 비면 끝
var loaded_at := -FRESH_MSEC

func setup(a) -> void:
	arena = a
	account = a.game.account

static func id_of(d: Dictionary) -> String:
	return Code.encode(d).sha256_text().left(20)

func path(id: String) -> String:
	return account.docs().get_slice("/v1/", 1) + "/" + id

func fresh() -> bool:
	return state == "ok" and Time.get_ticks_msec() - loaded_at < FRESH_MSEC

# ----- 목록 -----
func load_rows(more := false) -> void:
	if state == "loading": return
	state = "loading"
	changed.emit()
	var query := {from = [{collectionId = "maps"}], limit = PAGE,
		orderBy = [{field = {fieldPath = "t"}, direction = "DESCENDING"}, {field = {fieldPath = "__name__"}, direction = "DESCENDING"}]}
	if more: query.startAt = {values = [{timestampValue = next.t}, {referenceValue = next.id}], before = false}
	var got = await find(query)
	if got == null:
		state = "error"
	else:
		if not more: rows = []
		next = {}
		if got.size() == PAGE: next = {t = got[-1].fields.t.timestampValue, id = got[-1].name}
		for doc in got:
			var row := read(doc)
			if not row.is_empty() and not rows.any(func(e): return e.id == row.id): rows.append(row)
		state = "ok"
		loaded_at = Time.get_ticks_msec()
	changed.emit()

# 조건에 맞는 문서들. 실패하면 null
func find(query: Dictionary) -> Variant:
	if not account.online(): return null
	var r: Dictionary = await account.ask("%s:runQuery?key=%s" % [account.docs(), account.key], HTTPClient.METHOD_POST, JSON.stringify({structuredQuery = query}))
	if r.code != 200 or not r.data is Array: return null
	return r.data.filter(func(x): return x.has("document")).map(func(x): return x.document)

# 문서 하나를 목록 한 줄로. 못 쓰는 맵이면 빈 값
func read(doc: Dictionary) -> Dictionary:
	var f: Dictionary = account.values(doc.fields)
	var id := str(doc.name).get_file()
	var own: bool = f.uid == account.me.uid
	if not own and (f.get("flags", 0) >= FLAGS_HIDE or arena.reported.has(id) or account.me.blocked.has(f.uid)): return {}
	var r := Code.decode(f.code)
	if not r.has("map"): return {}
	if account.is_bad(r.map.name): r.map.name = ""
	return {id = id, uid = f.uid, author = account.name_text(f.name), clears = f.get("clears", 0), map = r.map, got = true, best = arena.done.get(id, 0)}

# ----- 올리기와 내리기 -----
# 결과: "" 성공, 아니면 이유
func post(d: Dictionary) -> String:
	if account.is_bad(d.name): return "맵 이름을 바꾼 뒤 올리기"
	return await send_code(Code.encode(d), id_of(d))

func send_code(code: String, id: String) -> String:
	if not account.online() or not await account.login(): return "서버 연결 실패 · 다시 시도"
	var code_now := await write([{
		update = {name = path("maps/" + id), fields = {uid = {stringValue = account.me.uid}, name = account.typed(account.me.name), code = {stringValue = code},
			clears = {integerValue = "0"}, flags = {integerValue = "0"}}},
		updateTransforms = [{fieldPath = "t", setToServerValue = "REQUEST_TIME"}],
		currentDocument = {exists = false}}])
	loaded_at = -FRESH_MSEC
	if code_now == 200: return ""
	if code_now == 409:   # 내가 전에 올려 둔 맵이면 그대로 씀
		var r: Dictionary = await account.ask("%s/maps/%s?key=%s" % [account.docs(), id, account.key], HTTPClient.METHOD_GET)
		if r.code == 200 and account.values(r.data.fields).uid == account.me.uid: return ""
	return "이미 올라온 맵" if code_now == 409 else "서버 연결 실패 · 다시 시도"

func remove(id: String) -> bool:
	if not account.online() or not await account.login(): return false
	var ok := await write([{delete = path("maps/" + id)}]) == 200
	if ok: rows = rows.filter(func(e): return e.id != id)
	loaded_at = -FRESH_MSEC
	return ok

# 여러 쓰기를 한꺼번에: 모두 되거나 모두 안 됨
func write(writes: Array) -> int:
	if arena.game.test_session: return 0
	return (await account.authed(account.docs() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({writes = writes}))).code

func add_one(id: String, field: String) -> Dictionary:
	return {transform = {document = path("maps/" + id), fieldTransforms = [{fieldPath = field, increment = {integerValue = "1"}}]}, currentDocument = {exists = true}}

# 처음 성공했을 때 성공한 사람 수를 하나 올림. 안 돼도 플레이에는 지장 없음
func cleared(row: Dictionary) -> void:
	if row.uid == account.me.uid or not account.online(): return
	row.clears += 1
	await write([add_one(row.id, "clears")])

# 신고: 내 화면에서는 바로 사라지고, 한 사람이 한 맵에 한 번만 셈
func report(id: String) -> void:
	rows = rows.filter(func(e): return e.id != id)
	changed.emit()
	if not account.online() or not await account.login(): return
	await write([{update = {name = path("reports/%s_%s" % [id, account.me.uid]), fields = {map = {stringValue = id}}}, currentDocument = {exists = false}},
		add_one(id, "flags")])

# 닉네임 신고: 맵 신고와 같은 표에 "user-번호" 로 적음. 한 사람이 한 사람을 한 번만. 보냈으면 true
func report_user(uid: String) -> bool:
	if not account.online() or not await account.login(): return false
	var to := "user-" + uid
	return await write([{update = {name = path("reports/%s_%s" % [to, account.me.uid]), fields = {map = {stringValue = to}}}}]) in [200, 403, 409]   # 403 = 이미 신고함

# 차단을 켜거나 끄면 목록에 바로 반영
func hide_blocked() -> void:
	rows = rows.filter(func(e): return not account.me.blocked.has(e.uid))
	loaded_at = -FRESH_MSEC
	changed.emit()

# ----- 계정이 바뀌거나 지워질 때 -----
# 내가 올린 맵을 모두 내리고 그 코드들을 돌려줌. 실패하면 null
func take_down() -> Variant:
	if not await account.login(): return null
	var codes := {}
	while true:
		var got = await find({from = [{collectionId = "maps"}], limit = PAGE,
			where = {fieldFilter = {field = {fieldPath = "uid"}, op = "EQUAL", value = {stringValue = account.me.uid}}}})
		if got == null: return null
		if got.is_empty(): break
		if await write(got.map(func(x): return {delete = x.name})) != 200: return null
		for x in got: codes[str(x.name).get_file()] = x.fields.code.stringValue
	loaded_at = -FRESH_MSEC
	return codes
