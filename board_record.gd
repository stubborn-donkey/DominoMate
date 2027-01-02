# 판 하나를 정산할 때까지 기기에서만 누적한다.
extends RefCounted

const FORMAT := 2
const GENERATOR := 2   # 2 = 도전 모드에 두 방 맵이 섞임
const MAX_MAP_BYTES := 1048576
const MAX_ATTEMPTS := 1024

static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func pack_map(board: Dictionary, hand: Array, relics: Dictionary, map_seed: int, need: int) -> Dictionary:
	var raw := var_to_bytes({board=board, initial_hand=hand, relics=relics})
	return {generator_ver=GENERATOR, seed=map_seed, need=need, size=[board.W,board.H],
		codec="godot4-deflate", data=Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))}

static func unpack_map(snapshot: Dictionary) -> Dictionary:
	if snapshot.get("codec") != "godot4-deflate": return {}
	var packed := Marshalls.base64_to_raw(snapshot.data)
	var raw := packed.decompress_dynamic(MAX_MAP_BYTES, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return {}
	var decoded = bytes_to_var(raw)
	if not decoded is Dictionary or not decoded.has_all(["board","initial_hand","relics"]): return {}
	return decoded

static func layout(doms: Array) -> Array:
	var out := []
	for d in doms:
		if not d.get("fixed",false):
			out.append("%d,%d,%d,%s,%s" % [d.x,d.y,d.dir,d.p.k,d.p.el])
	return out

static func start(game, extra: Dictionary) -> Dictionary:
	var stage_mode: bool = game.mode == "stage"
	var row := {schema=FORMAT, board_id=new_id(), t=int(Time.get_unix_time_from_system()),
		mode=game.mode, dev=game.dev_on, result="leave", retries=0, draws=0, hints=0,
		play_sec=0, first_push_sec=-1, attempt_sec=[], attempt_results=[], attempt_remaining=[],
		first_layout=[], final_layout=[], last_failed_layout=[],
		enemies=game.map.enemies.size(), remaining=game.map.enemies.size()}
	if stage_mode:
		row.level = Rules.level_id(game.level)
		row.first_clear = false
		row.stars = 0
	else:
		if not game.run.has("tele_id"): game.run.tele_id = new_id()
		row.run_id = game.run.tele_id
		row.level = "c%d" % game.stage
		row.stage = game.stage
		row.practice = game.run.practice
		row.hp = [game.hp,game.hp]
		row.relics = game.relics.keys()
		row.challenge_star = false
		row.map = pack_map(game.map,game.hand,game.relics,extra.get("seed",-1),extra.get("need",-1))
	return row

# 구형 중간 저장에 없던 결과는 추측하지 않고 시간 배열과 같은 길이로 채운다.
static func ensure_history(row: Dictionary) -> void:
	if row.has("attempt_results"): return
	row.attempt_results = []
	row.attempt_remaining = []
	row.last_failed_layout = []
	for i in row.attempt_sec.size():
		row.attempt_results.append("unknown")
		row.attempt_remaining.append(-1)

static func attempt(row: Dictionary, seconds: int, placed: Array, pushed: bool) -> void:
	ensure_history(row)
	if row.attempt_sec.size() < MAX_ATTEMPTS:
		row.attempt_sec.append(seconds)
		# 결과가 나오기 전에 종료돼도 실패로 세지 않는다.
		row.attempt_results.append("leave")
		row.attempt_remaining.append(-1 if pushed else row.get("enemies",-1))
	else:
		row.attempts_truncated = true
	if row.attempt_sec.size() == 1:
		row.first_layout = placed
	row.final_layout = placed
	if pushed and row.first_push_sec < 0:
		row.first_push_sec = row.play_sec

static func resolve(row: Dictionary, remaining: int, pushed: bool) -> void:
	row.result = "clear" if remaining == 0 else ("fail" if pushed else "giveup")
	row.remaining = remaining
	if row.result == "fail":
		row.last_failed_layout = row.final_layout.duplicate()
	if not row.get("attempts_truncated",false):
		row.attempt_results[-1] = row.result
		row.attempt_remaining[-1] = remaining
