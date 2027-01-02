# 판 배치 개편(12-29) 저장 옮기기 검사: 옛 이름표의 기록이 같은 판의 새 이름표로 가는지
# 실행: godot --headless -s tests/save_layout_test.gd
extends SceneTree

const Cloud = preload("res://cloud_save.gd")
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok: fails += 1

func idx(name: String) -> int:
	for i in Rules.LEVELS.size():
		if Rules.LEVELS[i].n == name: return i
	return -1

func _init() -> void:
	var cf := ConfigFile.new()
	cf.parse('[stars2]\ntutorial_3=7\ntutorial_9=5\ntutorial_12=1\nnormal_1=7\nnormal_10=3\npond_1=4\nmix_10=7\n[stage_stats]\ntutorial_10={"visits": 2}\n[fails]\nlava_1=true\n')
	Cloud.upgrade(cf)
	var get := func(sec, name):
		var key := Rules.level_id(idx(name))
		return cf.get_value(sec, key) if cf.has_section_key(sec, key) else null
	check(get.call("stars2", "비숍 갈래") == 7, "튜토리얼 3번은 그대로")
	check(get.call("stars2", "첫 물") == 5 and Rules.level_id(idx("첫 물")) == "pond_1", "첫 물 → 연못 1번")
	check(get.call("stars2", "첫 종합") == 1 and Rules.level_id(idx("첫 종합")) == "mix_1", "첫 종합 → 왕궁 1번")
	check(get.call("stars2", "열 개의 말") == 7 and Rules.level_id(idx("열 개의 말")) == "normal_4", "옛 노말 1번 → 노말 4번")
	check(get.call("stars2", "성채의 왕") == 3, "옛 노말 보스 기록 유지")
	check(get.call("stars2", "물가") == 4 and Rules.level_id(idx("물가")) == "pond_4", "옛 연못 1번 → 연못 4번")
	check(get.call("stars2", "저주받은 왕") == 7, "옛 왕궁 보스 기록 유지")
	check(get.call("stage_stats", "첫 전기") is Dictionary, "기록(stage_stats)도 옮김")
	check(get.call("fails", "뜨거운 땅") == true, "실패 기록도 옮김")
	check(get.call("stars2", "첫 걸음") == null and get.call("stars2", "얕은 물") == null, "새 판은 빈 기록")
	check(cf.get_section_keys("stars2").size() == 7, "기록 수 그대로")
	# 두 번 해도 바뀌지 않음
	var before := cf.encode_to_text()
	Cloud.upgrade(cf)
	check(cf.encode_to_text() == before, "한 번만 옮김")
	# 서버 기록(옛 배치)과 이 기기 기록(새 배치)을 합쳐도 섞이지 않음
	var old := ConfigFile.new()
	old.parse('[stars2]\npond_1=6\n')
	var now := ConfigFile.new()
	now.parse('[meta]\nlayout=2\n[stars2]\npond_1=1\n')
	var m := Cloud.merge(now, old)
	check(m.get_value("stars2", "pond_1") == 1 and m.get_value("stars2", "pond_4") == 6, "합치기 전에 옛 배치를 옮김")
	now.set_value("stage_hints", "normal_1", [[0,0],[0,1]])
	old.set_value("stage_hints", "normal_1", [[0,0],[0,2]])
	var joined := Cloud.merge(now,old)
	check(joined.get_value("stage_hints","normal_1") == [[0,0],[0,1],[0,2]], "기기별 힌트 합치기")
	check(Cloud.merge(joined,old).get_value("stage_hints","normal_1").size() == 3, "힌트 중복 병합 방지")
	print("저장 배치 검사 실패: %d" % fails)
	quit(int(fails > 0))
