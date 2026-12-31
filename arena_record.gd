# ===== 아레나 플레이 기록 (telemetry.gd 로 보냄, 형식은 firebase/BOARD_TELEMETRY.md) =====
#  arena_play: 맵 하나를 풀고 나갈 때 한 건. 만들기 화면의 "밀기"는 세지 않음
#  arena_make: 맵 하나가 새로 생김 → 깰 수 있게 완성 → 공개, 단계마다 한 번
extends RefCounted

const BoardRecord = preload("res://board_record.gd")
const Code = preload("res://arena_code.gd")
const PATH := "user://arena_play.bin"   # 푸는 중에 꺼지면 다음에 켤 때 보냄

var arena
var now := {}        # 지금 풀고 있는 맵의 기록. 비면 기록하지 않음
var ms := 0.0

func _init(a) -> void:
	arena = a

# ----- 풀기 -----
func start(e: Dictionary) -> void:
	ms = 0.0
	var online: bool = e.has("id")
	var own: bool = e.uid == arena.game.account.me.uid if online else not e.got
	now = {schema = 1, board_id = BoardRecord.new_id(), t = int(Time.get_unix_time_from_system()), dev = arena.game.dev_on,
		map_id = e.id if online else arena.online.id_of(e.map), from = "weekly" if e.has("weekly") else ("own" if own else ("online" if online else "code")),
		result = "leave", tries = 0, clear_try = 0, play_sec = 0, used = 0, par = e.count if e.has("weekly") else arena.goal()}
	if e.has("weekly"):
		now.week = e.week
		now.past = e.past
	checkpoint()

func tick(delta: float) -> void:
	if not now.is_empty() and arena.game.clock_running(): ms += delta * 1000.0

func push(used: int) -> void:
	if now.is_empty(): return
	now.tries += 1
	if now.result != "clear": now.used = used
	checkpoint()

# 연쇄가 끝남. 한 번이라도 깼으면 clear, 밀었지만 못 깼으면 fail
func settle(cleared: bool, used: int) -> void:
	if now.is_empty(): return
	if not cleared:
		if now.result != "clear": now.result = "fail"
	elif now.result != "clear":
		now.result = "clear"
		now.clear_try = now.tries
		now.used = used
	else: now.used = mini(now.used, used)
	checkpoint()

func finish() -> void:
	if now.is_empty(): return
	now.play_sec = int(ms / 1000.0)
	now.dev = now.dev or arena.game.dev_on
	arena.game.tele.log_event("arena_play", now)
	now = {}
	if saving() and FileAccess.file_exists(PATH): DirAccess.remove_absolute(PATH)

func saving() -> bool:
	return not arena.game.test_session and arena.game.tele.enabled

func checkpoint() -> void:
	if now.is_empty() or not saving(): return
	now.play_sec = int(ms / 1000.0)
	arena.game.SafeFile.write(PATH, var_to_bytes(now))

func recover() -> void:
	if not saving() or not FileAccess.file_exists(PATH): return
	var saved: Dictionary = arena.game.SafeFile.read(PATH)
	var last = bytes_to_var(saved.body) if saved.ok else null
	if last is Dictionary and last.has("board_id"): arena.game.tele.log_event("arena_play", last)
	DirAccess.remove_absolute(PATH)

# ----- 만들기 -----
# e.make = 맵을 만드는 동안 같은 번호, e.steps = 이미 보낸 단계. 이 기록이 생기기 전에 만든 맵은 번호가 없어 보내지 않음
func made(e: Dictionary, step: String) -> void:
	if not e.has("make") or e.steps.has(step): return
	e.steps.append(step)
	arena.save_soon()
	var row := {schema = 1, board_id = "make_%s_%s" % [e.make, step], make_id = e.make, step = step, dev = arena.game.dev_on,
		pieces = e.map.things.values().filter(func(x): return x.t == "piece").size(), par = e.map.sol.size()}
	if step == "posted": row.map_id = e.posted
	arena.game.tele.log_event("arena_make", row)
