# 웹 화면 정지 단서만 기존 Firestore 대기열로 보낸다.
extends RefCounted

var bridge
var next_tick := 0
var action := "boot"
var target := ""

func start(tele) -> void:
	if not OS.has_feature("web") or not tele.fs_on():
		return
	bridge = JavaScriptBridge.get_interface("dominoWatch")
	if bridge != null:
		bridge.start()
		tele.stall_finished.connect(func(stamp): bridge.ack(stamp))

func stop() -> void:
	if bridge != null: bridge.stop()

func mark(game, step: String, destination := "") -> void:
	if bridge == null or game.tele.testing: return
	action = step
	target = destination
	tick(game, true)

func tick(game, force := false) -> void:
	if bridge == null or game.tele.testing: return
	var now := Time.get_ticks_msec()
	if not force and now < next_tick: return
	next_tick = now + 1000
	var row: Dictionary = game.record
	var area: String = game.screen if game.screen != "" else game.phase
	if game.paused: area = "pause"
	if game.replaying and game.anim != null: area = "replay"
	bridge.tick(game.tele.app_version, game.mode, row.get("level",""), area, row.get("board_id",""), action, target)
	var raw: String = bridge.take()
	if raw == "" or raw.length() > 512: return
	var event := decode(raw)
	if event.is_empty():
		bridge.ack(0)
		return
	for item in game.tele.fs_queue:
		if item.get("stall_ms",0) == event.stall_ms: return
	game.tele.log_event("web_stall",event)

# 읽어 온 저장소의 추가 키, 원문 오류, 주소 등은 전송하지 않는다.
static func decode(raw: String) -> Dictionary:
	var data = JSON.parse_string(raw)
	if not data is Dictionary: return {}
	if not data.has_all(["at","version","family","reason","mode","phase","level","board","action","gap_ms","destination"]): return {}
	if data.reason not in ["frame_gap","reload_gap","webgl_lost","runtime_error","memory_error"]: return {}
	if data.family not in ["edge","samsung","firefox","chrome","safari","other"]: return {}
	if data.mode not in ["stage","challenge"]: return {}
	if typeof(data.at) not in [TYPE_FLOAT,TYPE_INT] or typeof(data.gap_ms) not in [TYPE_FLOAT,TYPE_INT]: return {}
	if data.at < 1e12 or data.at > 4e12 or data.gap_ms < 0: return {}
	var safe := RegEx.create_from_string("^[a-zA-Z0-9_.-]{0,40}$")
	for field in ["version","phase","level","board","action","destination"]:
		if not data[field] is String or not safe.search(data[field]): return {}
	# 멈춘 자리: 오류 종류, 마지막 응답 뒤 지난 시간, 엔진 함수 번호만 (예전 기록에는 없음)
	var where = data.get("trace", "")
	if not where is String or not RegEx.create_from_string("^[a-z0-9_.]{0,120}$").search(where): where = ""
	return {schema=1,trace=where,stall_ms=int(data.at),t=int(data.at/1000.),source_ver=data.version,browser=data.family,
		reason=data.reason,mode=data.mode,phase=data.phase,level=data.level,
		related_board=data.board,action=data.action,destination=data.destination,
		gap_ms=mini(3600000,int(data.gap_ms))}
