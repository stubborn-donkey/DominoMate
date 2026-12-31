# ===== 도전 랭킹 =====
# 하는 일: 내 최고 점수를 Firebase(Firestore)의 "ranks" 표에 한 줄로 올리고, 상위 10명과 내 순위를 받아 와요.
#   ranks/{내 번호} = {name: 닉네임(번호나 글자), stage: 도달한 단계, score: 도전 점수}   ← 한 사람이 한 줄
# 번호표와 닉네임은 account.gd, 서버 쪽 규칙은 firebase/firestore.rules, 켜는 방법은 firebase/README.md.
extends Node

signal changed

const TOP := 10
const COUNT_MAX := 1000      # 내 순위는 여기까지만 셈
const FRESH_MSEC := 60000    # 방금 받은 순위표는 1분 동안 다시 받지 않음

var game
var account
var state := "idle"          # idle · loading · ok · error
var rows := []               # 상위 10명 [{uid, name, stage, score, place}]
var place := 0               # 내 순위 (0 = 아직 없음, COUNT_MAX 보다 크면 그 밖)
var loaded_at := -FRESH_MSEC
var again := false

func setup(g) -> void:
	game = g
	account = g.account

# 서버에 올릴 내 줄. 아직 점수가 없으면 빈 값
func mine() -> Dictionary:
	if game.best.score <= 0: return {}
	return {name = account.me.name, stage = maxi(1, game.best.score_stage if game.best.score_stage > 0 else game.best.stage), score = game.best.score}

# 개발자 모드의 점수는 올리지 않음
func unsent() -> bool:
	var row := mine()
	if game.test_session or not account.me.terms or row.is_empty() or row.score <= account.me.quiet: return false
	return row != account.me.sent and row.score >= account.me.sent.get("score", 0)

# 계정이나 닉네임이 바뀌면 다시 받음
func renew() -> void:
	loaded_at = -FRESH_MSEC
	place = 0
	if unsent(): refresh()
	elif state == "ok": state = "idle"
	changed.emit()

# 새 기록이 있으면 올리고 순위표를 다시 받음. 인터넷이 없어 실패하면 다음에 열 때 다시 올림
func refresh() -> void:
	if state == "loading":
		again = true
		return
	if state == "ok" and not unsent() and Time.get_ticks_msec() - loaded_at < FRESH_MSEC:
		return
	state = "loading"
	changed.emit()
	var ok: bool = account.online()
	if ok and unsent():
		ok = await send(mine())
	if ok:
		ok = await load_rows()
	state = "ok" if ok else "error"
	if ok: loaded_at = Time.get_ticks_msec()
	changed.emit()
	if again:
		again = false
		refresh()

func send(row: Dictionary) -> bool:
	var fields := {}
	for k in row: fields[k] = account.typed(row[k])
	var r: Dictionary = await account.mine("ranks", HTTPClient.METHOD_PATCH, fields)
	if r.code != 200: return false
	account.me.sent = row
	account.save()
	return true

func load_rows() -> bool:
	var url: String = account.docs()
	var key: String = account.key
	var r: Dictionary = await account.ask(url + ":runQuery?key=" + key, HTTPClient.METHOD_POST, JSON.stringify({structuredQuery = {
		from = [{collectionId = "ranks"}], limit = TOP,
		orderBy = [{field = {fieldPath = "score"}, direction = "DESCENDING"}]}}))
	if r.code != 200 or not r.data is Array: return false
	var list := []
	for item in r.data:
		if not item.has("document"): continue   # 아무도 없으면 시각만 옴
		var row: Dictionary = account.values(item.document.fields)
		row.uid = str(item.document.name).get_file()
		row.place = list.size() + 1
		if not list.is_empty() and list[-1].score == row.score: row.place = list[-1].place   # 같은 점수 = 같은 순위
		list.append(row)
	var at := 0
	for row in list:
		if row.uid == account.me.uid: at = row.place
	var sent: Dictionary = account.me.sent
	if at == 0 and not sent.is_empty():
		# 나보다 점수가 높은 사람 수 + 1. 줄을 다 받지 않고 개수만 물어봄
		r = await account.ask(url + ":runAggregationQuery?key=" + key, HTTPClient.METHOD_POST, JSON.stringify({structuredAggregationQuery = {
			aggregations = [{alias = "n", count = {}}],
			structuredQuery = {from = [{collectionId = "ranks"}], limit = COUNT_MAX,
				where = {fieldFilter = {field = {fieldPath = "score"}, op = "GREATER_THAN", value = {integerValue = str(sent.score)}}}}}}))
		if r.code != 200 or not r.data is Array: return false
		at = int(r.data[0].result.aggregateFields.n.integerValue) + 1
	rows = list
	place = at
	return true
