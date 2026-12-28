extends RefCounted

# 저장 데이터에서 쓰는 coin, lucky 키는 그림이 바뀌어도 유지한다.
const LIMIT := 6
const PERIOD := 3
const LEGACY := {
	recycle = {n="재활용 상자", d="판이 끝나면 넘어진 도미노 1개를 돌려받습니다."},
	vital = {n="튼튼한 몸", d="획득할 때 최대 체력과 현재 체력이 3 늘어납니다."}
}

static func info(key: String) -> Dictionary:
	return Rules.RELICS.get(key, LEGACY.get(key, {}))

# run 안에 저장한다. 다시 하기나 다시보기로 판 수가 늘지 않는다.
static func acquired(run: Dictionary, key: String) -> void:
	if key in ["hourglass", "book"]:
		run[key + "_start"] = int(run.get("settled", 0))

static func turns_left(run: Dictionary, key: String) -> int:
	var elapsed := int(run.get("settled", 0)) - int(run.get(key + "_start", 0))
	return PERIOD - 1 - elapsed % PERIOD

static func ready(run: Dictionary, key: String) -> bool:
	return turns_left(run,key) == 0 and run.get(key + "_used", -1) != run.get("settled", 0)

static func price(owned: Dictionary, run: Dictionary, key: String, cost: int) -> int:
	return 0 if owned.has(key) and ready(run, key) else cost

static func consume(run: Dictionary, key: String) -> void:
	run[key + "_used"] = run.get("settled", 0)

static func spent(run: Dictionary, key: String, lap: int) -> bool:
	match key:
		"shield", "pearl": return run.get(key + "_lap", -1) == lap
		"feather": return run.get("revived", false)
		"book", "hourglass": return not ready(run,key)
	return false

# 결과창과 실제 정산에 같은 계산을 쓴다. 결과를 받기 전에는 저장 상태를 바꾸지 않는다.
static func outcome(owned: Dictionary, run: Dictionary, lap: int, hp: int, maximum: int, board: Dictionary) -> Dictionary:
	var damage := 0
	var kills := 0
	var water := false
	var fallen := 0
	var special := []
	var bonus := {}
	for e in board.enemies:
		if not e.get("dead", false):
			damage += 3 if e.type == "boss" else 1
			continue
		kills += 1
		for h in e.get("hits", []):
			if h.get("kill", h.t == e.deadT) and h.el == "water" and h.dmg > 0:
				water = true
	for d in board.doms:
		if not d.get("fell", false): continue
		fallen += 1
		if not d.get("fixed", false) and d.p.k in ["big", "split"]:
			special.append(d.p)
	if owned.has("coin"): bonus.coin = 1
	if owned.has("gear") and fallen >= 8: bonus.gear = 1
	if owned.has("bounty") and kills >= 3: bonus.bounty = 2
	@warning_ignore("integer_division")
	var gain := mini(4, kills) + maxi(kills - 4, 0) / 2 + (2 if damage == 0 else 0)
	for amount in bonus.values(): gain += amount
	var pearl := owned.has("pearl") and water and hp < maximum and not spent(run,"pearl",lap)
	var shield := owned.has("shield") and damage >= 2 and not spent(run,"shield",lap)
	var loss := damage - int(shield)
	var remaining := hp + int(pearl) - loss
	var revive := remaining <= 0 and owned.has("feather") and not spent(run,"feather",lap)
	return {gain=gain, bonus=bonus, pearl=pearl, shield=shield, loss=loss, revive=revive,
		hp=1 if revive else remaining, special=special if owned.has("twin") else []}

static func commit(run: Dictionary, result: Dictionary, lap: int) -> void:
	if result.pearl: run.pearl_lap = lap
	if result.shield: run.shield_lap = lap
	if result.revive: run.revived = true
	run.settled = int(run.get("settled",0)) + 1
