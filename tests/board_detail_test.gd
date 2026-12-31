# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/board_detail_test.gd
extends SceneTree

var game

func _initialize() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	if data.is_empty() or not OS.get_user_data_dir().begins_with(data + "/") or not data.begins_with("/tmp/") or FileAccess.file_exists("user://save.cfg"):
		printerr("Run with a fresh temporary XDG_DATA_HOME")
		quit(1)
		return
	run.call_deferred()

func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	assert(game.test_session)
	if game.logo_layer: game.leave_logo()
	game.sfx.mute = true
	game.sfx.music_on = false
	game.show_screen("menu")
	for i in 20: await process_frame
	var board: Board = game.board
	for index in [22,32,43,52,12,1]:
		game.start_level(index)
		var fx = board.ambience
		var state = game.map.duplicate(true)
		var peak := 0
		for i in 75:
			fx.advance(1./30.,true)
			peak = maxi(peak,fx.used)
		print(index," peak ",peak)
		assert(peak <= fx.LIMIT)
		assert(peak>0)
		var frame = fx.frame
		fx.advance(1.,false)
		assert(not fx.visible and fx.frame==frame and state==game.map)
		await process_frame
	game.start_level(Rules.theme_levels("normal").back())
	for line in game.map.sol:
		for s in line:
			game.map.doms.append({x=s.x,y=s.y,dir=s.dir,p=s.p})
			game.hand.erase(s.p)
	board.build_dynamic()
	game.try_push()
	var king = game.map.enemies.filter(func(e):return e.type=="boss")[0]
	var body: Node3D = board.en_nodes[game.map.enemies.find(king)]
	var hit=king.hits[0]
	assert(not hit.kill and hit.impact != Vector2i.ZERO)
	var before=game.map.duplicate(true)
	board.update_frame(hit.t+.14,true,0.)
	assert(body.get_meta("chipped") and absf(body.basis.y.x)>.02)
	assert(body.get_meta("worn").basis.is_equal_approx(body.basis))
	assert(body.get_meta("bits").filter(func(b):return b.n.visible).size()==4)
	board.update_frame(hit.t+.82,true,0.)
	assert(body.get_meta("chipped") and absf(body.basis.y.x)<.001)
	assert(body.get_meta("bits").all(func(b):return not b.n.visible))
	board.update_frame(hit.t-.1,true,0.)
	assert(not body.get_meta("chipped") and game.map==before)
	game.start_level(32)
	var e=game.map.enemies[0]
	e.hits=[{t=1.,dmg=0,kill=false,impact=Vector2i.RIGHT}]
	board.update_frame(1.12,true,0.)
	assert(not board.en_nodes[0].get_meta("chipped",false))
	e.hits[0].dmg=1
	board.update_frame(1.12,true,0.)
	assert(board.en_nodes[0].basis.y.x>.02)
	game.reset_stage()
	assert(not board.en_nodes[0].get_meta("chipped",false))
	game.queue_free()
	for i in 4: await process_frame
	print("PASS ambient limits, impact direction, crown, chip, rewind, immunity, reset")
	quit()
