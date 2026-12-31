# ===== 계정: 익명 번호표, 구글 로그인, 기록 보관 =====
# 처음에는 화면 없이 "익명 번호표"를 받아요. 번호표가 있어야 서버에서 내 줄만 고칠 수 있어요(순위는 rank.gd).
# 구글로 로그인하면 구글 계정의 번호표로 바꾸고, 저장 내용을 saves/{내 번호} 에도 올려요.
#   → 앱을 지웠다 깔아도 같은 구글 계정으로 로그인하면 같은 번호표를 받아 기록을 되찾아요.
# 구글 이메일은 Firebase 로그인 명단에만 있고, 게임은 읽지도 보여 주지도 않아요.
#
# 닉네임(me.name)은 두 가지예요.
#   번호(int)  = 뽑은 닉네임. 게임이 "조용한 비숍 27"처럼 바꿔 보여 주고, 영어로 켠 사람에게는 영어로 보여요.
#   글자(String) = 직접 쓴 닉네임. 한글·영어·숫자 2~8자이고, names_blocked.txt 의 말은 못 써요.
#                  남의 닉네임에 그런 말이 있으면 뽑은 닉네임으로 바꿔 보여 줘요.
extends Node

signal changed

const SafeFile = preload("res://safe_file.gd")
const Cloud = preload("res://cloud_save.gd")
const PATH := "user://account.cfg"
const SAVE_WAIT := 20000     # 저장 뒤 이만큼 모았다가 한 번에 올림 (서버 쓰기 아끼기)
const RETRY_WAIT := 60000
const SDK := "https://www.gstatic.com/firebasejs/13.5.1/"
# 닉네임 단어. 저장된 번호가 다른 닉네임으로 바뀌지 않게 순서를 바꾸지 말고, FIRST 뒤에만 더할 것
const FIRST := ["조용한", "용감한", "느긋한", "성실한", "엉뚱한", "날쌘", "든든한", "졸린", "배고픈", "수줍은", "당당한", "똑똑한",
	"신중한", "고집센", "유쾌한", "차분한", "씩씩한", "반짝이는", "떠도는", "외로운", "행운의", "꼼꼼한", "수상한", "엄격한"]
const LAST := ["폰", "비숍", "나이트", "룩", "퀸", "킹"]
const NAME_MIN := 2
const NAME_MAX := 8
static var letters: RegEx
static var blocked: PackedStringArray
static var allowed: PackedStringArray
const LOOKALIKE := ["o", "i", "z", "e", "a", "s", "g", "t", "b", "g"]   # 숫자를 닮은 영어 글자로

var game
var project := ""
var key := ""
var hosts := {auth = "https://identitytoolkit.googleapis.com", token = "https://securetoken.googleapis.com", store = "https://firestore.googleapis.com"}
# 구글 로그인을 할 수 있는 곳인지. 안드로이드는 로그인 플러그인을 넣을 때 켬
var google_ok := OS.has_feature("web")
var native_login: Object
var google_client := ""
var login_request := 0

# 기기에 저장하는 내 정보
#  refresh = 다음에도 같은 사람으로 로그인하는 열쇠, ready = 시작 화면을 지났는지, sent = 순위표에 올린 내 줄
#  terms = 동의한 이용 규칙의 판수(0 = 아직. 동의해야 순위와 맵이 올라감), blocked = 차단한 사람들 {로그인 번호: true}. 이 기기에만 둠
#  quiet = 로그아웃·삭제 때의 점수(이보다 높아야 새로 올림), cloud = 마지막으로 맞춘 서버 저장본의 시각
const EMPTY := {uid = "", refresh = "", google = false, ready = false, name = -1, sent = {}, quiet = 0, cloud = 0, terms = 0, blocked = {}}
var me := EMPTY.duplicate(true)
var patience := 12.0   # 답을 기다리는 시간(초). 검사는 게임 시간이 빨라 길게 잡음
var token := ""              # 한 시간쯤 쓰는 로그인 표
var token_until := 0

# 게임 주인의 계정 번호. 그대로 적지 않고 되돌릴 수 없는 지문(sha256)으로 적음. 이 계정이면 개발자 버튼이 보임
# 계정을 더하려면 뒤에 한 줄 추가: 터미널에서 printf '계정번호' | sha256sum (번호는 Firebase 콘솔 Authentication 의 "사용자 UID")
const OWNER := ["6e36ef45d3ee906fc8fe980197918232a549b89412a1d897975eca3a2adea441"]
var owner_uids := OWNER      # 검사에서만 바꿈
var is_owner := false           # 서버가 확인해 준 로그인이 게임 주인인지 (기기에 저장하지 않음)

var state := "idle"          # idle · google 로그인 창 기다림 · busy 서버와 주고받는 중 · error
var found := false           # 방금 로그인한 계정에 예전 기록이 있었는지
var save_at := -1            # 기록을 올릴 시각
var syncing := false
var waiting: ConfigFile      # 다른 기기에서 온 기록. 판 중에는 바꾸지 않고 처음 화면에서 합침
var waiting_maps := []

func setup(g) -> void:
	game = g
	if not OS.has_feature("web") and OS.has_feature("android") and Engine.has_singleton("MateLogin"):
		native_login = Engine.get_singleton("MateLogin")
		google_client = str(ProjectSettings.get_setting("application/config/google_web_client_id", ""))
		google_ok = google_client.ends_with(".apps.googleusercontent.com")
	project = g.tele.project_id
	key = g.tele.api_key
	if not g.test_session:
		var r := SafeFile.read(PATH)
		var cf := ConfigFile.new()
		if r.ok and cf.parse(r.body.get_string_from_utf8()) == OK:
			for k in me: me[k] = cf.get_value("me", k, me[k])
	if me.name is int and me.name < 0: me.name = new_name()
	if me.google: save_at = Time.get_ticks_msec() + 1500   # 켤 때 다른 기기의 기록을 확인

func save() -> void:
	if game.test_session: return
	var cf := ConfigFile.new()
	for k in me: cf.set_value("me", k, me[k])
	SafeFile.write(PATH, cf.encode_to_text().to_utf8_buffer(), true)

func online() -> bool:
	return project != "" and key != ""

func can_google() -> bool:
	return google_ok and online() and not game.test_session

# ----- 닉네임 -----
static func new_name() -> int:
	return randi() % (FIRST.size() * LAST.size() * 100)

func name_text(n: Variant) -> String:
	if n is String:
		if name_ok(n) == "": return n
		n = absi(n.hash()) % (FIRST.size() * LAST.size() * 100)
	var word: int = n / 100
	return "%s %s %02d" % [tr(FIRST[(word / LAST.size()) % FIRST.size()]), tr(LAST[word % LAST.size()]), n % 100]

# 순위표에 보일 닉네임. 차단한 사람은 가림
func shown_name(row: Dictionary) -> String:
	return tr("차단한 사용자") if me.blocked.has(row.get("uid", "")) else name_text(row.name)

func block(uid: String, on: bool) -> void:
	if on: me.blocked[uid] = true
	else: me.blocked.erase(uid)
	save()
	game.arena.online.hide_blocked()

# 대사에서 부를 때는 번호를 뺌: "용감한 비숍"
func call_name() -> String:
	return me.name if me.name is String else name_text(me.name).left(-3)

# 직접 쓴 닉네임을 쓸 수 있는지. 되면 빈 글, 안 되면 이유
static func name_ok(n: String) -> String:
	if n.length() < NAME_MIN or n.length() > NAME_MAX: return "2~8자로 입력"
	if letters == null: letters = RegEx.create_from_string("^[\\x{AC00}-\\x{D7A3}A-Za-z0-9]+( [\\x{AC00}-\\x{D7A3}A-Za-z0-9]+)*$")
	if letters.search(n) == null: return "한글·영어·숫자만 가능"
	return "사용할 수 없는 닉네임" if is_bad(n) else ""

# 욕설·야한 말이 들어 있는지. 숫자를 끼우거나 닮은 숫자로 바꾸거나 글자를 늘려 피하는 것도 봄
static func is_bad(n: String) -> bool:
	if blocked.is_empty():
		for line: String in FileAccess.get_file_as_string("res://names_blocked.txt").split("\n"):
			line = line.strip_edges()
			if line.begins_with("+"): allowed.append(line.substr(1))
			elif line != "" and not line.begins_with("#"): blocked.append(line)
	var plain := n.to_lower().replace(" ", "")
	for word in allowed: plain = plain.replace(word, "_")
	var no_digit := ""       # 시1발 → 시발
	var alike := plain       # sh1t → shit
	for i in 10:
		alike = alike.replace(str(i), LOOKALIKE[i])
	for c in plain:
		if not c in "0123456789": no_digit += c
	var forms := [plain, no_digit, alike, plain.replace("8", char(0xD314))]   # 씨8 → 씨팔
	for f: String in forms.duplicate():
		var once := ""       # fuuuck → fuck
		for c in f:
			if not once.ends_with(c): once += c
		forms.append(once)
	for word in blocked:
		for f: String in forms:
			if word in f: return true
	return false

# 직접 쓴 닉네임으로 바꿈. 안 되면 이유를 돌려줌
func write_name(raw: String) -> String:
	var n := " ".join(raw.strip_edges().split(" ", false))
	var why := name_ok(n)
	if why == "": rename(n)
	return why

func reroll() -> void:
	rename(new_name())

func rename(n: Variant) -> void:
	me.name = n
	save()
	save_soon()
	changed.emit()

# ----- 서버와 주고받기 -----
func ask(url: String, method: int, body := "", headers: Array = []) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = patience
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

# 내 번호표가 필요한 요청
func mine(path: String, method: int, fields := {}) -> Dictionary:
	if not await login(): return {code = 0, data = null}
	return await authed("%s/%s/%s" % [docs(), path, me.uid], method, JSON.stringify({fields = fields}) if not fields.is_empty() else "")

func authed(url: String, method: int, body := "") -> Dictionary:
	if not await login(): return {code = 0, data = null}
	var r := await ask(url, method, body, ["Authorization: Bearer " + token])
	if r.code == 401: token = ""
	return r

func login() -> bool:
	if token != "" and Time.get_ticks_msec() < token_until: return true
	var r := {}
	if me.refresh != "":
		r = await ask("%s/v1/token?key=%s" % [hosts.token, key], HTTPClient.METHOD_POST,
			JSON.stringify({grant_type = "refresh_token", refresh_token = me.refresh}))
		if r.code == 200 and r.data is Dictionary:
			keep_login(r.data.id_token, r.data.refresh_token, r.data.user_id, int(r.data.expires_in))
			return true
		# 400 = 사라진 계정. 그 밖은 잠깐 안 되는 것이니 계정을 그대로 둠
		if r.code != 400 or me.google: return false   # 구글 계정이면 익명으로 바꾸지 않고 다시 로그인하게 둠
	r = await ask("%s/v1/accounts:signUp?key=%s" % [hosts.auth, key], HTTPClient.METHOD_POST, '{"returnSecureToken":true}')
	if r.code != 200 or not r.data is Dictionary: return false
	me.sent = {}
	keep_login(r.data.idToken, r.data.refreshToken, r.data.localId, int(r.data.expiresIn))
	return true

func keep_login(id_token: String, refresh_token: String, uid: String, sec: int) -> void:
	token = id_token
	token_until = Time.get_ticks_msec() + maxi(0, sec - 60) * 1000
	me.refresh = refresh_token
	me.uid = uid
	save()
	var was := is_owner
	is_owner = me.google and uid.sha256_text() in owner_uids
	if is_owner != was: changed.emit()

# ----- 구글 로그인 (웹) -----
# 구글이 만든 Firebase 자바스크립트를 불러와 로그인 창을 띄움. 결과는 window.dmLogin.out 에 글자로 받아 옴
# 창은 누른 직후에만 열 수 있어서, 버튼이 보일 때 미리 불러 둠
func prepare_google() -> void:
	if not can_google() or not OS.has_feature("web"): return
	JavaScriptBridge.eval("""
		window.dmLogin = window.dmLogin || {out: '', load() {
			this.ready = this.ready || Promise.all([import('%sfirebase-app.js'), import('%sfirebase-auth.js')]).then(([app, m]) => {
				this.m = m;
				this.auth = m.initializeAuth(app.initializeApp({apiKey: '%s', projectId: '%s', authDomain: '%s.firebaseapp.com'}, 'login'),
					{persistence: m.inMemoryPersistence, popupRedirectResolver: m.browserPopupRedirectResolver});
			}).catch(e => { this.ready = null; throw e; });
			return this.ready;
		}, async open() {
			this.out = '';
			try {
				if (!this.auth) await this.load();
				const google = new this.m.GoogleAuthProvider();
				google.setCustomParameters({prompt: 'select_account'});
				const user = (await this.m.signInWithPopup(this.auth, google)).user;
				this.out = JSON.stringify({uid: user.uid, refresh: user.refreshToken, token: await user.getIdToken()});
			} catch (e) { this.out = JSON.stringify({error: String(e.code || e)}); }
		}};
		window.dmLogin.load().catch(() => {});
	""" % [SDK, SDK, key, project, project], true)

func google_login() -> void:
	if not can_google() or state in ["google", "busy"]: return
	prepare_google()
	state = "google"
	login_request += 1
	if native_login:
		native_login.begin(google_client)
	else:
		JavaScriptBridge.eval("window.dmLogin.open()", true)
	changed.emit()

# 창을 닫지 않고 게임으로 돌아온 사람이 갇히지 않게
func cancel_google() -> void:
	if state != "google": return
	login_request += 1
	if native_login: native_login.cancel()
	state = "idle"
	changed.emit()

# Credential Manager returns a Google ID token. Exchange it for Firebase credentials.
func native_result(value: String, serial: int) -> void:
	if serial != login_request or state != "google": return
	if value in ["cancel", "error"]:
		state = "idle" if value == "cancel" else "error"
		changed.emit()
		return
	var body := {requestUri = "https://%s.firebaseapp.com" % project,
		postBody = "id_token=%s&providerId=google.com" % value.uri_encode(), returnSecureToken = true}
	var r := await ask("%s/v1/accounts:signInWithIdp?key=%s" % [hosts.auth, key], HTTPClient.METHOD_POST, JSON.stringify(body))
	if serial != login_request or state != "google": return
	if r.code == 200 and r.data is Dictionary and not r.data.get("needConfirmation", false):
		var data: Dictionary = r.data
		if ["localId","refreshToken","idToken"].all(func(k): return data.get(k) is String and not data[k].is_empty()):
			adopt(data.localId, data.refreshToken, data.idToken)
			return
	state = "error"
	changed.emit()

func _process(_d: float) -> void:
	if state == "google" and native_login:
		var value: String = native_login.poll()
		if not value.is_empty(): native_result(value, login_request)
	if state == "google" and OS.has_feature("web"):
		var raw := str(JavaScriptBridge.eval("window.dmLogin.out", true))
		if raw != "":
			JavaScriptBridge.eval("window.dmLogin.out = ''", true)
			var got = JSON.parse_string(raw)
			if got is Dictionary and got.has("uid"):
				adopt(got.uid, got.refresh, got.token)
			else:
				var closed: bool = got is Dictionary and "popup" in str(got.get("error", "")) and "closed" in str(got.error)
				if not closed: push_warning("google login failed: " + raw)
				state = "idle" if closed else "error"
				changed.emit()
	if waiting and at_home(): apply_waiting()
	if save_at >= 0 and Time.get_ticks_msec() > save_at: sync()

# 구글 계정의 번호표로 바꾸고, 그 계정의 기록과 이 기기의 기록을 합침
func adopt(uid: String, refresh: String, id_token: String) -> void:
	state = "busy"
	found = false
	changed.emit()
	# 지난 주들의 줄까지 내림: 번호표가 바뀌면 다시는 지울 수 없어서
	if me.uid != "" and me.uid != uid and not me.google: await game.weekly_rank.take_down(true)
	if me.uid != "" and me.uid != uid and not me.google and not me.sent.is_empty():
		await mine("ranks", HTTPClient.METHOD_DELETE)   # 익명으로 올린 줄이 순위표에 하나 더 남지 않게
	var posted = null       # 로그인 없이 올린 맵은 구글 계정으로 옮김
	if me.uid != "" and me.uid != uid:   # 내 맵 목록에서 지운 맵도 공개된 채로 남아 있을 수 있어서 늘 서버에 물어봄
		posted = await game.arena.online.take_down()
	if me.uid != uid:
		me.sent = {}
		me.cloud = 0
	# Keep logout score floors. A first guest sign-in already has a zero floor.
	me.google = true
	keep_login(id_token, refresh, uid, 3600)
	var r := await mine("ranks", HTTPClient.METHOD_GET)
	if r.code == 200:
		found = true
		me.sent = values(r.data.fields)
		me.name = me.sent.name
	if posted:
		for id in posted: await game.arena.online.send_code(posted[id], id)
	var ok := await sync()
	state = "idle" if ok or r.code in [200, 404] else "error"
	if found: me.ready = true
	save()
	if game.rank: game.rank.renew()
	if game.weekly_rank: game.weekly_rank.renew()
	changed.emit()

# 서버는 값마다 종류를 적어 주고받음: {integerValue = "3"} 이나 {stringValue = "글"}
static func values(fields: Dictionary) -> Dictionary:
	var out := {}
	for k in fields:
		if fields[k].has("integerValue"): out[k] = int(fields[k].integerValue)
		elif fields[k].has("stringValue"): out[k] = str(fields[k].stringValue)
	return out

static func typed(v: Variant) -> Dictionary:
	return {stringValue = v} if v is String else {integerValue = str(v)}

# ----- 기록 보관 -----
func save_soon() -> void:
	if me.google and save_at < 0 and not game.test_session:
		save_at = Time.get_ticks_msec() + SAVE_WAIT

func save_now() -> void:
	if save_at >= 0: sync()

func at_home() -> bool:
	return game.title.visible and game.screen in ["menu", "modes"] and game.tr_t0 < 0

# 서버 저장본을 확인하고(다른 기기에서 바뀌었으면 합치고) 이 기기의 기록을 올림
func sync() -> bool:
	if syncing or not me.google or not online() or game.test_session: return false
	syncing = true
	save_at = -1
	var ok := await exchange()
	syncing = false
	if not ok and save_at < 0: save_at = Time.get_ticks_msec() + RETRY_WAIT
	return ok

func exchange() -> bool:
	var uid: String = me.uid
	var r := await mine("saves", HTTPClient.METHOD_GET)
	if not r.code in [200, 404] or me.uid != uid: return false
	var local: ConfigFile = game.read_save()
	if local == null: local = ConfigFile.new()
	var maps: Array = game.arena.maps
	var condition := {exists = false}
	var stamp := int(me.cloud)
	if r.code == 200:
		if not r.data is Dictionary or not r.data.get("fields") is Dictionary or not r.data.get("updateTime") is String:
			return false
		var f: Dictionary = r.data.fields
		for key_name in ["t", "save", "arena", "name"]:
			if not f.get(key_name) is Dictionary: return false
		if not f.t.get("integerValue") is String or not f.t.integerValue.is_valid_int(): return false
		if not f.save.get("stringValue") is String or not f.arena.get("stringValue") is String: return false
		if not values({name = f.name}).has("name"): return false
		condition = {updateTime = r.data.updateTime}
		stamp = int(f.t.integerValue)
		var remote := ConfigFile.new()
		var decoded = Cloud.decode_maps(f.arena.stringValue)
		if decoded == null or remote.parse(f.save.stringValue) != OK: return false
		# 보관한 자료를 읽지 못했을 때는 빈 값으로 서버를 덮어쓰지 않는다.
		if stamp != me.cloud:
			found = true
			if me.sent.is_empty(): me.name = values({name = f.name}).name
			local = Cloud.merge(local, remote)
			maps = Cloud.merge_maps(maps, decoded)
			waiting = local
			waiting_maps = maps
			if at_home(): apply_waiting()
	var t := maxi(int(Time.get_unix_time_from_system() * 1000), maxi(int(me.cloud), stamp) + 1)
	var fields := {save = {stringValue = local.encode_to_text()},
		arena = {stringValue = Cloud.pack_maps(maps)}, name = typed(me.name), t = {integerValue = str(t)}}
	# 다른 기기가 먼저 저장했다면 다음 동기화 때 최신 자료를 받아 다시 합친다.
	r = await write_snapshot(uid, condition, fields)
	if r.code != 200 or me.uid != uid: return false
	# 플레이 중이면 홈에서 실제로 반영하기 전까지 다음 동기화에서도 다시 합친다.
	if waiting == null: me.cloud = t
	save()
	return true

func write_snapshot(uid: String, condition: Dictionary, fields: Dictionary) -> Dictionary:
	if me.uid != uid or not me.google: return {code = 0}
	var path := "projects/%s/databases/(default)/documents/saves/%s" % [project, uid]
	var write := {update = {name = path, fields = fields}, currentDocument = condition}
	return await authed(docs() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({writes = [write]}))

func apply_waiting() -> void:
	var cf := waiting
	waiting = null
	var now: ConfigFile = game.read_save()   # 기다리는 동안 이 기기에서 더 진행한 것까지 합침
	if now: cf = Cloud.merge(now, cf)
	SafeFile.write(game.SAVE_PATH, cf.encode_to_text().to_utf8_buffer(), true)
	game.load_save()
	game.arena.maps = Cloud.merge_maps(game.arena.maps, waiting_maps)
	game.arena.save_soon()
	game.arena.flush()
	game.refresh_modes()
	save_at = Time.get_ticks_msec() + SAVE_WAIT

# ----- 로그아웃과 삭제: 이 기기의 기록은 남고, 순위표에는 더 높은 점수를 내야 다시 올라감 -----
func logout() -> void:
	if state == "busy": return
	state = "busy"
	changed.emit()
	await sync()
	forget()

func forget() -> void:
	var next: Dictionary = EMPTY.duplicate(true)
	next.ready = true
	next.name = me.name
	next.quiet = game.best.score
	next.blocked = me.blocked
	if game.arena: game.arena.weekly.sign_out()
	me = next
	is_owner = false
	token = ""
	save_at = -1
	waiting = null
	save()
	state = "idle"
	if game.rank: game.rank.renew()
	if game.weekly_rank: game.weekly_rank.renew()
	changed.emit()

func erase() -> void:
	if state == "busy": return
	if me.uid == "": return forget()
	state = "busy"
	changed.emit()
	var ok: bool = await game.arena.online.take_down() != null
	if ok:
		for e in game.arena.maps: e.erase("posted")
		game.arena.save_soon()
	if ok: ok = await game.weekly_rank.take_down(true)
	for path in ["ranks", "saves"]:
		if ok: ok = (await mine(path, HTTPClient.METHOD_DELETE)).code == 200
	if ok:
		var r := await ask("%s/v1/accounts:delete?key=%s" % [hosts.auth, key], HTTPClient.METHOD_POST, JSON.stringify({idToken = token}))
		ok = r.code == 200
		if r.code == 400: token = ""   # 로그인한 지 오래됨. 다시 누르면 새 표로 지움
	if ok: return forget()
	state = "error"
	changed.emit()
