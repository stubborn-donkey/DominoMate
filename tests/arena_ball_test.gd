extends SceneTree

const Code = preload("res://arena_code.gd")

# 제보된 13×5 맵. 아래 줄에서 시작해 여덟 번 반사된 뒤 가운데 줄 폰을 친다.
static func spiral() -> Dictionary:
	var d := Code.blank("normal", 13, 5)
	for p in [Vector2i(12,4), Vector2i(1,0), Vector2i(11,3), Vector2i(2,1)]:
		d.tiles[p.y*d.W+p.x] = Code.TILES.find("mir0")
	for p in [Vector2i(12,0), Vector2i(1,3), Vector2i(11,1), Vector2i(2,2)]:
		d.tiles[p.y*d.W+p.x] = Code.TILES.find("mir1")
	d.things[52] = {t="push"}
	d.things[53] = {t="ball"}
	d.things[36] = {t="piece", pc="pawn", el="", hp=1}
	d.bag[0] = 1
	d.trial = [{x=0,y=4,dir=0,i=0}]
	return d

func _init() -> void:
	var d := spiral()
	var m := Code.to_board(d)
	m.doms.append({x=0,y=4,dir=0,p=Code.kind_of(0)})
	var preview := Rules.simulate(m, [0], false, {})
	var result := Rules.simulate(m, [0], true, {})
	var roll: Dictionary = result.rolls[0]
	print("last=",roll.path[-1]," contact=",roll.contact," reflections=",result.fx.filter(func(f): return f.txt=="팅!").size())
	if preview.rolls != result.rolls or roll.contact != Vector2i(10,2) or not Code.wins(d,d.trial):
		quit(1)
		return
	d.sol = d.trial
	if not Code.decode(Code.encode(d)).has("map"):
		quit(1)
		return
	# 닫힌 거울 사각형에서는 같은 거울에서 같은 방향이 반복되기 전에 멈춘다.
	var loop := Code.blank("normal",6,4)
	loop.things[2] = {t="ball"}
	for k in [0,23]: loop.tiles[k] = Code.TILES.find("mir0")
	for k in [5,18]: loop.tiles[k] = Code.TILES.find("mir1")
	var sim := Rules.Sim.new(Code.to_board(loop), {})
	sim.roll(0,1,0,"",0)
	if sim.out.rolls[0].path.size() != 19:
		print("loop path size=",sim.out.rolls[0].path.size())
		quit(1)
		return
	# 첫 구슬이 지난 거울도 다음 구슬을 반사해야 한다.
	var shared := Code.blank("normal",6,4)
	shared.tiles[4] = Code.TILES.find("mir1")
	shared.things[1] = {t="ball"}
	shared.things[2] = {t="ball"}
	sim = Rules.Sim.new(Code.to_board(shared), {})
	sim.roll(1,1,0,"",0)
	sim.roll(0,1,0,"",5)
	if sim.out.rolls[1].path[-1].y != 3:
		quit(1)
		return
	print("PASS spiral, preview, arena solution, sharing, closed loop and two balls")
	quit()
