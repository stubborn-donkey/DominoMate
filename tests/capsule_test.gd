extends SceneTree

const Game = preload("res://main.gd")
const TRIALS := 50000

func _init() -> void:
	var game := Game.new()
	seed(7231)
	var bad := 0
	for lucky in [false, true]:
		if lucky:
			game.relics.lucky = 1
		var hits := 0
		for i in TRIALS:
			game.cap_th = Rules.STAGES[i % 9].th
			game.hp = game.max_hp - i % 5
			var cards := game.capsule_options()
			var seen := {}
			for card in cards:
				if seen.has(card.rar):
					bad += 1
				seen[card.rar] = true
				if card.has("relic"):
					hits += 1
					if game.relics.has(card.relic):
						bad += 1
				if card.has("heal") and (game.hp == game.max_hp or card.heal != mini(3,game.max_hp-game.hp)):
					bad += 1
				if game.cap_th == "normal":
					for piece in card.get("items", []):
						if piece[1] != "":
							bad += 1
			if cards.size() != (4 if lucky else 3):
				bad += 1
		var rate := 100.0 * hits / TRIALS
		print("lucky=",lucky," hits=",hits," rate=",rate,"%")
		if absf(rate - Game.RELIC_PERCENT) > 0.5:
			bad += 1
	for key in Rules.RELICS:
		game.relics[key] = 1
	game.hp = game.max_hp
	for i in 1000:
		var cards := game.capsule_options()
		if cards.size()!=4 or cards.any(func(o):return not o.has("items")):
			bad += 1
	game.free()
	print("failures ",bad)
	quit(1 if bad else 0)
