# ===== 주간 대결 순위 =====
# 하는 일: 이번 주 내 최고 총점을 서버(Firestore)에 올리고, 상위 10명·참가자 수·내 순위를 받아 와요.
#   weekly/{주차}/ranks/{내 번호} = {name, score 총점, kills 부순 말, count 도미노 수}   ← 누구나 봄
#   weekly/{주차}/plays/{내 번호} = {score, sol 배치}                                   ← 그 주가 끝나야 남에게 보임
# 두 줄은 한꺼번에 올림. 열리고 닫히는 시각은 서버 시계로 규칙(firebase/firestore.rules)이 막음.
extends Node

signal changed

const Code = preload("res://arena_code.gd")
const TOP := 10
const COUNT_MAX := 1000      # 참가자 수와 내 순위는 여기까지만 셈
const FRESH_MSEC := 60000    # 방금 받은 순위표는 1분 동안 다시 받지 않음

var game
var launch_foes := 0
var weekly
var account
var state := "idle"          # idle · loading · ok · error
var shown := 0               # 지금 화면에 필요한 주차
var tables := {}             # 주차 → {rows [{uid, name, score, kills, count, place}], players, place, me 내 줄 또는 {}, at 받은 시각}

func setup(g) -> void:
	game = g
	weekly = g.arena.weekly
	launch_foes = weekly.board(0).things.values().filter(func(x): return x.t == "piece").size()
	account = g.account

func table() -> Dictionary:
	return tables.get(shown, {rows = [], players = 0, place = 0, me = {}, at = -FRESH_MSEC})

func mine() -> Dictionary:
	if weekly.best <= 0 or weekly.record.is_empty() or weekly.week != weekly.this_week(): return {}
	return {name = account.me.name, score = weekly.best, kills = weekly.record.kills, count = weekly.record.count}

func posted() -> bool:
	return weekly.sent.get("week", -1) == weekly.week and weekly.sent.get("uid", "") == account.me.uid

func unsent() -> bool:
	var row := mine()
	if game.test_session or not account.me.terms or not weekly.sure() or row.is_empty() or row.score <= weekly.quiet: return false
	if not posted(): return true
	return row.score > weekly.sent.score or (var_to_str(row.name) != var_to_str(weekly.sent.name) and row.score == weekly.sent.score)

func renew() -> void:
	tables.clear()
	if state != "loading": state = "idle"
	changed.emit()

func show_week(w: int) -> void:
	shown = w
	refresh()

func refresh() -> void:
	if state == "loading": return   # 끝난 뒤 아래에서 화면에 필요한 주차인지 다시 봄
	var w := shown
	var now: bool = w == weekly.this_week()
	if tables.has(w) and not (now and unsent()) and Time.get_ticks_msec() - tables[w].at < FRESH_MSEC:
		state = "ok"
		changed.emit()
		return
	state = "loading"
	changed.emit()
	var ok: bool = account.online()
	if ok and now and unsent(): ok = await send()
	if ok: ok = await load_rows(w)
	state = "ok" if ok else "error"
	if w != shown:
		state = "idle"
		return refresh()
	changed.emit()

func where(w: int) -> String:
	return "%s/weekly/%d" % [account.docs(), w]

# 다른 기기에서 이미 더 좋은 기록을 올렸으면 그대로 둠
func send() -> bool:
	if not await account.login(): return false
	var w: int = weekly.week
	if not posted():
		var r: Dictionary = await account.mine("weekly/%d/ranks" % w, HTTPClient.METHOD_GET)
		if not r.code in [200, 404]: return false
		if r.code == 200:
			var up: Dictionary = account.values(r.data.fields)
			var old := modern(up, w)
			keep_sent(w, up)
			# 첫날의 단위로 적힌 줄은, 이 기기의 기록이 그보다 낮지 않으면 새 단위로 다시 올림
			var local_score: int = mine().get("score", 0)
			if local_score <= weekly.quiet: return true
			if not unsent() and not (old and local_score >= up.score): return true
	var row := mine()
	if row.is_empty(): return true
	var sol: String = pack(weekly.record.sol)
	var base: String = "projects/%s/databases/(default)/documents/weekly/%d/" % [account.project, w]
	var fields := {}
	for k in row: fields[k] = account.typed(row[k])
	var res: Dictionary = await account.authed(account.docs() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({writes = [
		{update = {name = base + "plays/" + account.me.uid, fields = {score = account.typed(row.score), sol = account.typed(sol)}}},
		{update = {name = base + "ranks/" + account.me.uid, fields = fields}}]}))
	if res.code != 200: return false
	keep_sent(w, row)
	return true

# Only the launch week has legacy scores. A partial clear never earns the clear bonus.
# Old and current fees are 10..20 and 2..4 per domino, respectively.
func modern(row: Dictionary, w: int) -> bool:
	if w != 0: return false
	var bonus := int(row.kills == launch_foes)
	var gross: int = row.kills * weekly.KILL + bonus * weekly.CLEAR
	if row.score <= gross - row.count * 2: return false
	var fee: int = gross * 10 - row.score
	if fee < row.count * 10 or fee > row.count * 20 or fee % 5 != 0: return false
	row.score = maxi(0, gross - fee / 5)
	return true

func keep_sent(w: int, row: Dictionary) -> void:
	weekly.sent = row.duplicate()
	weekly.sent.week = w
	weekly.sent.uid = account.me.uid
	weekly.save()

func query(w: int, call: String, q: Dictionary) -> Variant:
	var r: Dictionary = await account.ask("%s:%s?key=%s" % [where(w), call, account.key], HTTPClient.METHOD_POST, JSON.stringify(q))
	return r.data if r.code == 200 and r.data is Array else null

func count(w: int, above := -1) -> int:
	var q := {from = [{collectionId = "ranks"}], limit = COUNT_MAX}
	if above >= 0:
		q.where = {fieldFilter = {field = {fieldPath = "score"}, op = "GREATER_THAN", value = {integerValue = str(above)}}}
	var got = await query(w, "runAggregationQuery", {structuredAggregationQuery = {aggregations = [{alias = "n", count = {}}], structuredQuery = q}})
	return -1 if got == null else int(got[0].result.aggregateFields.n.integerValue)

func load_rows(w: int) -> bool:
	# In week zero the server sorts mixed units. Normalize before taking the top ten.
	var batch := COUNT_MAX if w == 0 else TOP
	var got = await query(w, "runQuery", {structuredQuery = {from = [{collectionId = "ranks"}], limit = batch,
		orderBy = [{field = {fieldPath = "score"}, direction = "DESCENDING"}]}})
	if got == null: return false
	var t := {rows = [], players = 0, place = 0, me = {}, at = 0}
	var rows := []
	for item in got:
		if not item.has("document"): continue   # 아무도 없으면 시각만 옴
		var row: Dictionary = account.values(item.document.fields)
		row.uid = str(item.document.name).get_file()
		modern(row, w)
		if row.score > 0: rows.append(row)
	rows.sort_custom(func(a, b): return a.score > b.score)
	for row in rows:
		row.place = t.rows.size() + 1
		if not t.rows.is_empty() and t.rows[-1].score == row.score: row.place = t.rows[-1].place   # 같은 총점 = 공동 순위
		t.rows.append(row)
		if row.uid == account.me.uid: t.me = row
	t.players = t.rows.size()
	if w == 0:
		t.rows = t.rows.slice(0, TOP)
	elif t.rows.size() == TOP:
		t.players = await count(w)
		if t.players < 0: return false
	if w != 0 and t.me.is_empty() and t.rows.size() == TOP and account.me.uid != "" and not game.test_session:
		var r: Dictionary = await account.mine("weekly/%d/ranks" % w, HTTPClient.METHOD_GET)
		if not r.code in [200, 404]: return false
		if r.code == 200:
			t.me = account.values(r.data.fields)
			modern(t.me, w)
			t.me.uid = account.me.uid
			var above: int = await count(w, t.me.score)
			if above < 0: return false
			t.me.place = above + 1
	t.at = Time.get_ticks_msec()
	tables[w] = t
	return true

# 끝난 주의 배치 하나 받기. 못 받으면 빈 목록
func layout_of(w: int, uid: String) -> Array:
	var r: Dictionary = await account.ask("%s/plays/%s?key=%s" % [where(w), uid, account.key], HTTPClient.METHOD_GET)
	if r.code != 200 or not r.data is Dictionary: return []
	return unpack(account.values(r.data.fields).get("sol", ""))

# 배치 ↔ 글자: "x,y,방향,종류 x,y,방향,종류 ..."
static func pack(placed: Array) -> String:
	return " ".join(placed.map(func(q): return "%d,%d,%d,%d" % [q.x, q.y, q.dir, q.i]))

static func unpack(text: String) -> Array:
	var out := []
	for part in text.split(" ", false):
		var p := part.split(",")
		if p.size() != 4 or not Array(p).all(func(n): return n.is_valid_int()): return []
		var q := {x = int(p[0]), y = int(p[1]), dir = int(p[2]), i = int(p[3])}
		if q.x < 0 or q.y < 0 or q.dir < 0 or q.dir > 7 or q.i < 0 or q.i >= Code.DOMS.size() * Code.ELS.size(): return []
		out.append(q)
	return out

# 계정이 바뀌기 전에 이번 주 내 줄을 내림. every = 계정을 지우거나 구글 계정으로 바꿀 때: 지난 주들의 줄까지 모두
func take_down(every := false) -> bool:
	var weeks := range(weekly.this_week() + 1) if every else [weekly.this_week()]
	if not every and not posted(): return true
	var base: String = "projects/%s/databases/(default)/documents/weekly/" % account.project
	while not weeks.is_empty():   # 한 번에 500개까지만 보낼 수 있음
		var writes := []
		for w in weeks.slice(0, 200):
			for part in ["ranks", "plays"]: writes.append({delete = "%s%d/%s/%s" % [base, w, part, account.me.uid]})
		weeks = weeks.slice(200)
		if (await account.authed(account.docs() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({writes = writes}))).code != 200: return false
	weekly.sent = {}
	weekly.save()
	return true
