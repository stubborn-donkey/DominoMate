extends SceneTree

const Game = preload("res://main.gd")
var failures := 0

func expect(actual: Vector2i, expected: Vector2i, context: String) -> void:
	if actual != expected:
		push_error("%s: expected %s, got %s" % [context, expected, actual])
		failures += 1

func _init() -> void:
	var game := Game.new()
	var all := 0
	for th in ["normal", "pond", "elec", "lava", "mix"]: all += Rules.theme_levels(th).size() * 3
	var tut := Rules.theme_levels("tutorial").size()
	expect(game.collection_stars(), Vector2i(0, all), "새 기록")
	for i in Rules.theme_levels("tutorial"):
		game.stars[i] = 7
	expect(game.theme_progress("tutorial"), Vector2i(tut, tut), "튜토리얼 완료")
	expect(game.theme_star_count("tutorial"), Vector2i.ZERO, "튜토리얼 수집 대상 제외")
	expect(game.collection_stars(), Vector2i(0, all), "튜토리얼만 완료")
	game.stars.clear()
	for th in ["normal", "pond", "elec", "lava", "mix"]:
		for i in Rules.theme_levels(th):
			game.stars[i] = 7
		var full := Rules.theme_levels(th).size() * 3
		expect(game.theme_star_count(th), Vector2i(full, full), th)
	expect(game.collection_stars(), Vector2i(all, all), "본편만 만점")
	game.stars[Rules.theme_levels("mix")[-1]] = 5
	for i in Rules.theme_levels("tutorial"):
		game.stars[i] = 7
	expect(game.collection_stars(), Vector2i(all - 1, all), "튜토리얼 만점으로 본편 별을 보충할 수 없음")
	game.piece_info.free()  # 화면을 만들지 않아 게임 트리에 연결되지 않은 컨트롤
	game.free()
	print("collection_stars failures: ", failures)
	quit(int(failures > 0))
