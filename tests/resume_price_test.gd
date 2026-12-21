extends SceneTree

const Game = preload("res://main.gd")

func _initialize():
	var data := {kind="stage",relics={},run={},coins=17}
	for kind in ["stage", "between"]:
		data.kind = kind
		assert(Game.resume_price(data).coins == 0)
	data.kind = "pushed"
	for balance in [0,1,2,3,17]:
		data.coins = balance
		assert(Game.resume_price(data).coins == mini(balance,3))
	data.relics.hourglass = 1
	data.run.settled = 2
	assert(Game.resume_price(data).free and Game.resume_price(data).coins == 0)
	assert(not data.run.has("hourglass_used"))
	data.run.hourglass_used = 2
	assert(Game.resume_price(data).coins == 3)
	print("PASS resume price, partial balance, hourglass preview")
	quit()
