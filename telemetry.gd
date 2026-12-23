# 플레이 기록 보내기 (Firebase)
#
# 하는 일: 테스터가 어느 판에서 막히고, 어떻게 깼는지를 Firebase로 모아요.
#  - Firestore(파이어스토어): 판별 요약과 첫 배치·마지막 배치를 events에 저장
#  - Google Analytics(구글 애널리틱스): 같은 기록을 짧게 줄여 보내서 그래프·깔때기로 보기
#
# 설정은 res://telemetry.cfg 에 넣어요. 값이 비어 있으면 그쪽으로는 아무것도 안 보내요.
# 인터넷이 없거나 실패하면 user://telemetry_queue.json 에 쌓아 뒀다가 나중에 다시 보내요.
# 이름·이메일 같은 개인 정보는 안 보내고, 기기마다 무작위로 만든 번호(uid)만 붙여요.
extends Node

signal stall_finished(stamp: float)

const CONFIG_PATH := "res://telemetry.cfg"
const ID_PATH := "user://telemetry_id.cfg"
const QUEUE_PATH := "user://telemetry_queue.json"
const MAX_QUEUE := 500        # 오래 못 보내도 이 개수까지만 쌓음 (오래된 것부터 버림)
const RETRY_SEC := 30.0       # 실패하면 이만큼 기다렸다 다시 보냄
const GA_BATCH := 25          # 애널리틱스는 한 번에 25개까지 받음
const GA_PARAMS := 25         # 애널리틱스 기록 하나에 붙일 수 있는 값 수

var enabled := false
var project_id := ""          # Firebase 프로젝트 ID
var api_key := ""             # Firebase 웹 API 키 (공개돼도 되는 값, 보안은 Firestore 규칙이 맡음)
var measurement_id := ""      # 애널리틱스 측정 ID (G-로 시작)
var api_secret := ""          # 애널리틱스 Measurement Protocol 비밀값
var fs_url := ""              # 시험용으로 주소를 바꿀 때
var ga_url := ""

var uid := ""                 # 이 기기의 무작위 번호
var app_version := ""
var fs_queue := []            # Firestore로 보낼 기록
var ga_queue := []            # 애널리틱스로 보낼 기록
var busy_fs := false
var busy_ga := false
var wait_until := 0.0         # 실패 뒤 다시 보내기까지 기다리는 시각
var http_fs: HTTPRequest
var http_ga: HTTPRequest

func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(CONFIG_PATH) == OK:
		project_id = str(cf.get_value("firebase", "project_id", ""))
		api_key = str(cf.get_value("firebase", "api_key", ""))
		measurement_id = str(cf.get_value("analytics", "measurement_id", ""))
		api_secret = str(cf.get_value("analytics", "api_secret", ""))
	# 시험: -- --telemetry-test=http://127.0.0.1:8765 이면 두 곳 다 그 주소로 보냄
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--telemetry-test="):
			var base := a.split("=", true, 1)[1]
			project_id = "test"
			api_key = "test"
			measurement_id = "G-TEST"
			api_secret = "test"
			fs_url = base + "/fs"
			ga_url = base + "/ga"
	# 자동 테스트는 진짜 Firebase로 안 보냄 (가짜 서버 시험만 허용)
	if fs_url == "" and test_run():
		project_id = ""
		measurement_id = ""
	enabled = fs_on() or ga_on()
	if not enabled:
		return
	# 시작 화면에 보이는 버전 번호와 같은 값 (웹 배포 때 0.1.<배포 번호>로 바뀜)
	app_version = preload("res://build_info.gd").VERSION
	load_id()
	load_queue()
	http_fs = HTTPRequest.new()
	http_fs.timeout = 15.0
	# 웹에서는 브라우저가 이미 압축을 풀어 줘서, 고도가 또 풀려다 실패함 → 답을 실패로 보고 같은 기록을 계속 다시 보냄
	http_fs.accept_gzip = false
	add_child(http_fs)
	http_fs.request_completed.connect(_fs_done)
	http_ga = HTTPRequest.new()
	http_ga.timeout = 15.0
	http_ga.accept_gzip = false
	add_child(http_ga)
	http_ga.request_completed.connect(_ga_done)

# 사람이 하는 게 아니라 테스트로 돌리는 중인가
#  - headless: 화면 없이 돌리는 검사
#  - 리눅스에서 고도 편집기로 실행: Claude가 작업하는 컴퓨터 (폰은 Android, 웹은 Web으로 나옴)
#  - navigator.webdriver: 프로그램이 조종하는 브라우저면 참 (사람이 켠 브라우저는 거짓)
func test_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("navigator.webdriver ? 'yes' : 'no'", true)) == "yes"
	return OS.get_name() == "Linux" and OS.has_feature("editor")

func fs_on() -> bool:
	return project_id != "" and api_key != ""

func ga_on() -> bool:
	return measurement_id != "" and api_secret != ""

# 기기 번호: 처음 켤 때 한 번 만들어 저장 (앱을 지우면 새 번호)
func load_id() -> void:
	var cf := ConfigFile.new()
	if cf.load(ID_PATH) == OK:
		uid = str(cf.get_value("id", "uid", ""))
	if uid == "":
		var c := Crypto.new()
		uid = c.generate_random_bytes(8).hex_encode()
		cf.set_value("id", "uid", uid)
		cf.save(ID_PATH)

func load_queue() -> void:
	if not FileAccess.file_exists(QUEUE_PATH):
		return
	var f := FileAccess.open(QUEUE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		fs_queue = d.get("fs", [])
		ga_queue = d.get("ga", [])

func save_queue() -> void:
	var f := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({fs = fs_queue, ga = ga_queue}))

# ----- 게임에서 부르는 곳 -----

# 판별 기록. t는 시작 시각이며 전송 시각으로 덮어쓰지 않는다.
func log_event(name: String, params: Dictionary = {}) -> void:
	if not enabled:
		return
	var ev := params.duplicate(true)
	ev.name = name
	ev.uid = uid
	if not ev.has("t"): ev.t = int(Time.get_unix_time_from_system())
	ev.ver = app_version
	ev.os = OS.get_name()
	if fs_on():
		fs_queue.append(ev)
		if fs_queue.size() > MAX_QUEUE:
			fs_queue.pop_front()
	if ga_on() and name != "web_stall":
		ga_queue.append(ev)
		if ga_queue.size() > MAX_QUEUE:
			ga_queue.pop_front()
	save_queue()
	flush()

# ----- 보내기 -----

func _process(_d: float) -> void:
	if enabled and (not fs_queue.is_empty() or not ga_queue.is_empty()):
		flush()

func flush() -> void:
	if not enabled or Time.get_ticks_msec() / 1000.0 < wait_until:
		return
	if not busy_fs and not fs_queue.is_empty():
		send_fs()
	if not busy_ga and not ga_queue.is_empty():
		send_ga()

# 대기열과 GA는 원래 초를 유지하고 Firestore에 보내는 판 기록만 한국 시각으로 표시한다.
func firestore_fields(event: Dictionary) -> Dictionary:
	var fields := to_fields(event)
	if event.get("name") in ["board","web_stall"]:
		# 변경 전 저장한 판을 이어하거나 대기열에서 재전송할 때도 같은 형식을 쓴다.
		fields.erase("theme")
		fields.erase("stage_name")
		var kst := Time.get_datetime_string_from_unix_time(int(event.t) + 9 * 3600, true)
		fields.t = {stringValue = kst + "+09:00"}
	return fields

# Firestore: 기록 하나 = 문서 하나 (REST API, 로그인 없이 "새로 만들기"만 허용하는 규칙과 같이 씀)
func send_fs() -> void:
	var url := fs_url if fs_url != "" else \
		"https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/events?key=%s" % [project_id, api_key]
	var id := str(fs_queue[0].get("board_id",""))
	if fs_queue[0].has("stall_ms"):
		id = "stall_%s_%d" % [fs_queue[0].uid, int(fs_queue[0].stall_ms)]
	if id != "":
		url += ("&" if url.contains("?") else "?") + "documentId=" + id.uri_encode()
	var body := JSON.stringify({fields = firestore_fields(fs_queue[0])})
	busy_fs = true
	if http_fs.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		busy_fs = false
		fail()

func _fs_done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	busy_fs = false
	var item: Dictionary = fs_queue[0]
	var duplicate := code == 409 and (item.has("board_id") or item.has("stall_ms"))
	if result == HTTPRequest.RESULT_SUCCESS and ((code >= 200 and code < 300) or duplicate):
		fs_queue.pop_front()
		save_queue()
		if item.has("stall_ms"): stall_finished.emit(item.stall_ms)
	elif result == HTTPRequest.RESULT_SUCCESS and code >= 400 and code < 500 and code != 429:
		# 규칙에 막힌 기록(형식 문제)은 계속 다시 보내 봐야 안 되니 버림
		push_warning("telemetry: Firestore가 기록을 거절함 (%d)" % code)
		fs_queue.pop_front()
		save_queue()
		if item.has("stall_ms"): stall_finished.emit(item.stall_ms)
	else:
		fail()

# Firestore 문서 형식으로 바꾸기: {"이름": {"stringValue": "값"}} 처럼 값마다 종류를 적어야 해요
func to_fields(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[str(k)] = to_value(d[k])
	return out

func to_value(v) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {booleanValue = v}
		TYPE_INT:
			return {integerValue = str(v)}
		TYPE_FLOAT:
			# JSON으로 복원한 대기열의 정수는 Godot에서 float로 읽힌다.
			if v == floor(v): return {integerValue = str(int(v))}
			return {doubleValue = v}
		TYPE_ARRAY:
			var vals := []
			for x in v:
				vals.append(to_value(x))
			return {arrayValue = {values = vals}}
		TYPE_DICTIONARY:
			return {mapValue = {fields = to_fields(v)}}
	return {stringValue = str(v)}

# 애널리틱스(Measurement Protocol): 여러 기록을 한 번에. 값은 글자 100자까지라 긴 목록(도미노 자리)은 뺌
func send_ga() -> void:
	var url := ga_url if ga_url != "" else \
		"https://www.google-analytics.com/mp/collect?measurement_id=%s&api_secret=%s" % [measurement_id, api_secret]
	var evs := []
	for ev in ga_queue.slice(0, GA_BATCH):
		var p := {engagement_time_msec = maxi(1,int(ev.get("play_sec",0))*1000)}
		for k in ev:
			if k in ["name", "uid", "session", "t"]:
				continue
			var v = ev[k]
			if v is Array or v is Dictionary:
				continue
			if v is bool:
				v = int(v)
			if v is String:
				v = v.left(100)
			if p.size() >= GA_PARAMS:   # 애널리틱스는 기록 하나에 값 25개까지 (넘는 값은 Firestore에만)
				break
			p[k] = v
		evs.append({name = ev.name, params = p})
	var body := JSON.stringify({client_id = uid, timestamp_micros = int(ga_queue[0].t) * 1000000, events = evs})
	busy_ga = true
	http_ga.set_meta("n", evs.size())
	if http_ga.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		busy_ga = false
		fail()

func _ga_done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	busy_ga = false
	if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
		ga_queue = ga_queue.slice(int(http_ga.get_meta("n", 1)))
		save_queue()
	else:
		fail()

func fail() -> void:
	wait_until = Time.get_ticks_msec() / 1000.0 + RETRY_SEC
