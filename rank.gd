# ===== 도전 랭킹 =====
# 하는 일: 내 최고 점수를 Firebase(Firestore)의 "ranks" 표에 한 줄로 올리고, 상위 10명과 내 순위를 받아 와요.
#   ranks/{내 번호} = {name: 닉네임 번호, stage: 도달한 단계, score: 도전 점수}   ← 한 사람이 한 줄
#
# 닉네임은 글자 대신 번호로 저장해요. 게임이 번호를 "조용한 비숍 27"처럼 바꿔 보여 주니까
# 나쁜 말을 올릴 수 없고, 영어로 켠 사람에게는 영어 닉네임으로 보여요.
#
# 내 줄만 고칠 수 있게 "익명 로그인"을 써요. 화면 없이 뒤에서 되고 이메일 같은 개인 정보는 안 받아요.
# 서버 쪽 규칙은 firebase/firestore.rules, 켜는 방법은 firebase/README.md 의 "도전 랭킹".
extends Node

signal changed

const SafeFile = preload("res://safe_file.gd")
const PATH := "user://rank.cfg"
const TOP := 10
const COUNT_MAX := 1000      # 내 순위는 여기까지만 셈
const FRESH_MSEC := 60000    # 방금 받은 순위표는 1분 동안 다시 받지 않음
# 닉네임 단어. 저장된 번호가 다른 닉네임으로 바뀌지 않게 순서를 바꾸지 말고, FIRST 뒤에만 더할 것
const FIRST := ["조용한", "용감한", "느긋한", "성실한", "엉뚱한", "날쌘", "든든한", "졸린", "배고픈", "수줍은", "당당한", "똑똑한",
	"신중한", "고집센", "유쾌한", "차분한", "씩씩한", "반짝이는", "떠도는", "외로운", "행운의", "꼼꼼한", "수상한", "엄격한"]
const LAST := ["폰", "비숍", "나이트", "룩", "퀸", "킹"]

var game
var project := ""
var key := ""
var hosts := {auth = "https://identitytoolkit.googleapis.com", token = "https://securetoken.googleapis.com", store = "https://firestore.googleapis.com"}

# 기기에 저장하는 내 정보. refresh 는 다음에도 같은 사람으로 로그인하는 열쇠
var me := {uid = "", refresh = "", name = -1, sent = {}}
var token := ""              # 한 시간쯤 쓰는 로그인 표
var token_until := 0

var state := "idle"          # idle · loading · ok · error
var rows := []               # 상위 10명 [{uid, name, stage, score, place}]
var place := 0               # 내 순위 (0 = 아직 없음, COUNT_MAX 보다 크면 그 밖)
var loaded_at := -FRESH_MSEC
var again := false

func setup(g) -> void:
	game = g
	project = g.tele.project_id
	key = g.tele.api_key
	if not g.test_session:
		var r := SafeFile.read(PATH)
		var cf := ConfigFile.new()
		if r.ok and cf.parse(r.body.get_string_from_utf8()) == OK:
			for k in me: me[k] = cf.get_value("me", k, me[k])
	if me.name < 0:
		me.name = new_name()

func save() -> void:
	if game.test_session: return
	var cf := ConfigFile.new()
	for k in me: cf.set_value("me", k, me[k])
	SafeFile.write(PATH, cf.encode_to_text().to_utf8_buffer(), true)

# ----- 닉네임 -----
static func new_name() -> int:
	return randi() % (FIRST.size() * LAST.size() * 100)

func name_text(n: int) -> String:
	var word := n / 100
	return "%s %s %02d" % [tr(FIRST[(word / LAST.size()) % FIRST.size()]), tr(LAST[word % LAST.size()]), n % 100]

func reroll() -> void:
	if state == "loading": return
	me.name = new_name()
	save()
	refresh()

# ----- 게임에서 부르는 곳 -----
# 서버에 올릴 내 줄. 아직 점수가 없으면 빈 값
func mine() -> Dictionary:
	if game.best.score <= 0: return {}
	return {name = me.name, stage = maxi(1, game.best.score_stage if game.best.score_stage > 0 else game.best.stage), score = game.best.score}

# 개발자 모드의 점수는 올리지 않음
func unsent() -> bool:
	return not game.test_session and not mine().is_empty() and mine() != me.sent

# 새 기록이 있으면 올리고 순위표를 다시 받음. 인터넷이 없어 실패하면 다음에 열 때 다시 올림
func refresh() -> void:
	if state == "loading":
		again = true
		return
	if state == "ok" and not unsent() and Time.get_ticks_msec() - loaded_at < FRESH_MSEC:
		return
	state = "loading"
	changed.emit()
	var ok := project != "" and key != ""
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

# ----- 서버와 주고받기 -----
func ask(url: String, method: int, body: String, headers: Array = []) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 12.0
	http.accept_gzip = false   # 웹에서는 브라우저가 이미 압축을 풀어 줌 (telemetry.gd 와 같음)
	add_child(http)
	var out := {code = 0, data = null}
	if http.request(url, PackedStringArray(["Content-Type: application/json"] + headers), method, body) == OK:
		var done: Array = await http.request_completed
		if done[0] == HTTPRequest.RESULT_SUCCESS:
			out.code = done[1]
			out.data = JSON.parse_string(done[3].get_string_from_utf8())
	http.queue_free()
	return out

func docs() -> String:
	return "%s/v1/projects/%s/databases/(default)/documents" % [hosts.store, project]

func login() -> bool:
	if token != "" and Time.get_ticks_msec() < token_until: return true
	var r := {}
	if me.refresh != "":
		r = await ask("%s/v1/token?key=%s" % [hosts.token, key], HTTPClient.METHOD_POST,
			JSON.stringify({grant_type = "refresh_token", refresh_token = me.refresh}))
		if r.code == 200 and r.data is Dictionary:
			return keep_login(r.data.id_token, r.data.refresh_token, r.data.user_id, int(r.data.expires_in))
		if r.code != 400: return false   # 400 = 사라진 계정. 그 밖은 잠깐 안 되는 것이니 계정을 그대로 둠
	r = await ask("%s/v1/accounts:signUp?key=%s" % [hosts.auth, key], HTTPClient.METHOD_POST, '{"returnSecureToken":true}')
	if r.code != 200 or not r.data is Dictionary: return false
	me.sent = {}
	return keep_login(r.data.idToken, r.data.refreshToken, r.data.localId, int(r.data.expiresIn))

func keep_login(id_token: String, refresh_token: String, uid: String, sec: int) -> bool:
	token = id_token
	token_until = Time.get_ticks_msec() + maxi(0, sec - 60) * 1000
	me.refresh = refresh_token
	me.uid = uid
	save()
	return true

func send(row: Dictionary) -> bool:
	if not await login(): return false
	var fields := {}
	for k in row: fields[k] = {integerValue = str(row[k])}
	var r := await ask("%s/ranks/%s" % [docs(), me.uid], HTTPClient.METHOD_PATCH, JSON.stringify({fields = fields}), ["Authorization: Bearer " + token])
	if r.code == 401: token = ""
	if r.code != 200: return false
	me.sent = row
	save()
	return true

func load_rows() -> bool:
	var r := await ask(docs() + ":runQuery?key=" + key, HTTPClient.METHOD_POST, JSON.stringify({structuredQuery = {
		from = [{collectionId = "ranks"}], limit = TOP,
		orderBy = [{field = {fieldPath = "score"}, direction = "DESCENDING"}]}}))
	if r.code != 200 or not r.data is Array: return false
	var list := []
	for item in r.data:
		if not item.has("document"): continue   # 아무도 없으면 시각만 옴
		var f: Dictionary = item.document.fields
		var row := {uid = str(item.document.name).get_file(), place = list.size() + 1}
		for k in ["name", "stage", "score"]: row[k] = int(f[k].integerValue)
		if not list.is_empty() and list[-1].score == row.score: row.place = list[-1].place   # 같은 점수 = 같은 순위
		list.append(row)
	var at := 0
	for row in list:
		if row.uid == me.uid: at = row.place
	if at == 0 and not me.sent.is_empty():
		# 나보다 점수가 높은 사람 수 + 1. 줄을 다 받지 않고 개수만 물어봄
		r = await ask(docs() + ":runAggregationQuery?key=" + key, HTTPClient.METHOD_POST, JSON.stringify({structuredAggregationQuery = {
			aggregations = [{alias = "n", count = {}}],
			structuredQuery = {from = [{collectionId = "ranks"}], limit = COUNT_MAX,
				where = {fieldFilter = {field = {fieldPath = "score"}, op = "GREATER_THAN", value = {integerValue = str(me.sent.score)}}}}}}))
		if r.code != 200 or not r.data is Array: return false
		at = int(r.data[0].result.aggregateFields.n.integerValue) + 1
	rows = list
	place = at
	return true
