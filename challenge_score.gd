extends RefCounted

const HAND_CAP := 10
# 화면에는 10배로 보여 줌: 주간 대결과 같은 단위(말 하나 100점)로 맞추려고.
# 저장·서버 순위·플레이 기록은 예전 단위 그대로라서, 이미 올라간 기록을 고칠 필요가 없음
const SHOW := 10

static func new_run() -> Dictionary:
	return {kills=0, coins=0, chain=0, retries=0, bosses=0, hints=0, clean=0, practice=false}

static func restore(saved: Dictionary) -> Dictionary:
	if not saved.has("hints"):
		saved.legacy = true
	saved.merge(new_run())
	return saved

static func commit_board(run: Dictionary, kills: int, enemies: int, fallen: int, boss_alive: bool, hp: int) -> void:
	# 보스가 살아서 같은 판을 다시 할 때는 최종 시도만 인정한다.
	if boss_alive and hp > 0:
		return
	run.kills += kills
	run.chain = maxi(run.chain, fallen)
	if hp > 0 and enemies > 0 and kills == enemies:
		run.clean += 1

static func calculate(run: Dictionary, stage: int, remaining: int) -> Dictionary:
	var groups := {"스테이지 통과":0, "적 처치":0, "보너스":0, "힌트·재시도":0}
	var rows := [
		["통과한 판", stage - 1, 200, "스테이지 통과"],
		["전멸 보너스", run.clean, 80, "보너스"],
		["적 처치", run.kills, 10, "적 처치"],
		["보스 격파", run.bosses, 150, "보너스"],
		["최고 연쇄", run.chain, 15, "보너스"],
		["남은 도미노", mini(remaining, HAND_CAP), 5, "보너스"],
		["힌트 사용", run.hints, -40, "힌트·재시도"],
		["다시 하기", run.retries, -20, "힌트·재시도"],
	]
	var total := 0
	for row in rows:
		var points: int = row[1] * row[2]
		groups[row[3]] += points
		total += points
	return {groups=groups, rows=rows, total=maxi(0,total), raw=total}

static func title(run: Dictionary, stage: int) -> String:
	if run.practice: return "연습 기록"
	if run.get("legacy",false): return "이전 버전 기록"
	if run.bosses > 0 and run.hints == 0 and run.retries == 0: return "그랜드마스터"
	if run.chain >= 15: return "연쇄의 달인"
	if stage >= 5 and run.hints == 0: return "전략가"
	if stage >= 5 and run.retries == 0: return "승부사"
	return "도전 기록"

# 이번 판을 확정하면 늘어나는 점수. 가방 정산은 도전 종료 때만 적용한다.
static func board_gain(run: Dictionary, stage: int, kills: int, enemies: int, fallen: int, boss_alive: bool, hp: int, boss: bool) -> int:
	var projected := run.duplicate()
	commit_board(projected, kills, enemies, fallen, boss_alive, hp)
	var passed := hp > 0 and not boss_alive
	if passed and boss:
		projected.bosses += 1
	return calculate(projected, stage + int(passed), 0).raw - calculate(run, stage, 0).raw
