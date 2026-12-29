extends SceneTree

# 실제 사용자 저장 파일에 접근하지 않도록 저장만 대체한다.
class Game extends "res://main.gd":
	var storage_error := false
	func write_save() -> Error:
		return ERR_CANT_CREATE if storage_error else OK
	func say(_text: String) -> void:
		pass

func _initialize():
	var g := Game.new()
	var ids := Rules.theme_levels("pond")
	for i in ids: g.stars[i] = 5
	for i in ids.slice(0,ids.size()-6): g.stars[i] = 7
	g.best.stage = 18
	g.skin_kills.water = 29
	assert(not g.skin_open("water",1) and not g.skin_open("water",2))
	g.skin_kills.water = 30
	assert(g.skin_open("water",1))
	g.challenge_stars = 4
	assert(not g.buy_skin("water",3))
	g.skin_kills.water = 50
	g.stars[ids[-1]] = 0
	assert(not g.buy_skin("water",4))
	g.stars[ids[-1]] = 5
	g.stars[ids[ids.size()-6]] = 7
	assert(g.skin_price("water") == 3)
	assert(not g.buy_skin("water",2))
	g.challenge_stars = 2
	assert(not g.buy_skin("water",3))
	g.challenge_stars = 4
	g.storage_error = true
	assert(not g.buy_skin("water",3) and g.challenge_stars == 4 and not g.skin_open("water",2))
	g.storage_error = false
	assert(g.buy_skin("water",3) and not g.buy_skin("water",3))
	assert(g.skin_open("water",2) and g.challenge_stars == 1 and g.theme_star_count("pond").x == ids.size() * 3 - 5)
	for i in Rules.theme_levels("lava"): g.stars[i] = 7
	g.skin_kills.fire = 50
	assert(g.skin_open("fire",2) and not g.buy_skin("fire",0))
	assert(not g.skin_open("none",3))
	g.run.star_id = "test"
	g.mode = "challenge"
	g.stage = 10
	g.map = {enemies=[{star_target=true,dead=true},{dead=false}]}
	g.kills = 1
	g.award_challenge_star()
	assert(g.challenge_stars == 1)
	g.map.enemies[1].dead = true
	g.kills = 2
	g.run.practice = true
	g.award_challenge_star()
	assert(g.challenge_stars == 1)
	g.run.practice = false
	g.award_challenge_star()
	g.award_challenge_star()
	assert(g.challenge_stars == 2 and g.run.stars == 1)
	for stage in [11,12]:
		g.stage = stage
		g.award_challenge_star()
	assert(g.challenge_stars == 3 and g.run.stars == 2 and g.stars_earned == 2)
	# 9단계 보스는 추첨 없이 확정: 졸개가 남아도 보스만 쓰러뜨리면 한 번
	g.run = {practice=false, stars=0, star_id="boss"}
	g.stage = 9
	g.map = {enemies=[{type="boss",dead=true},{type="slime"}]}
	g.kills = 1
	g.mark_challenge_star()
	assert(g.map.enemies[0].get("star_target", false) and not g.map.enemies[1].has("star_target"))
	g.award_challenge_star()
	g.award_challenge_star()
	assert(g.challenge_stars == 4 and g.run.stars == 1)
	g.run = {practice=false, stars=0, star_id="boss2"}
	g.map.enemies[0].dead = false
	g.map.enemies[1].dead = true
	assert(not g.wins_challenge_star())
	g.piece_info.free()
	g.free()
	print("PASS skin unlock and challenge stars")
	quit()
