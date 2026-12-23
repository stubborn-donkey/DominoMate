# Linux: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/stage_arrival_test.gd
extends SceneTree

var game

class AudioProbe extends Node:
	var heard := []
	func play(key: String, _volume: float, _pitch := 1.) -> void:
		heard.append(key)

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
	game.sfx.mute = true
	game.sfx.music_on = false
	if game.logo_layer: game.leave_logo()
	game.show_screen("menu")
	for i in 25: await process_frame
	# 일반 스테이지에 없는 고정 도미노도 테스트용 복사본에서 검증한다.
	game.level_cache[15] = Rules.gen_level(15)
	game.level_cache[15].doms.append({x=1,y=0,dir=0,p=Rules.FIXP.duplicate(),fixed=true})
	game.enter_stage(15)
	assert(game.arrival and not game.play_clock_on())
	assert(not game.board.arrival_props.is_empty() and not game.board.dom_nodes.is_empty())
	var effect = game.arrival
	var full := 0
	for hit in effect.impacts:
		if not hit.small: full += 1
		assert(hit.at >= effect.FALL and hit.at < effect.END)
	assert(full == game.board.dom_nodes.size()+game.board.ball_nodes.size()+game.board.en_nodes.size())
	var original = game.map.duplicate(true)
	for i in 4: await process_frame
	assert(not game.board.en_nodes[0].visible)
	for i in 7: await process_frame
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	game._input(touch)
	touch.pressed = false
	game._input(touch)
	assert(not game.arrival and game.map == original)
	for node in game.board.en_nodes + game.board.dom_nodes + game.board.arrival_props:
		assert(node.visible and is_zero_approx(node.position.y))
	game.reset_stage()
	assert(not game.arrival)
	var probe := AudioProbe.new()
	var landing = game.StageArrival.new(game.board,.22)
	assert(landing.impacts.any(func(hit): return hit.at == landing.thud_at))
	landing.advance(.22 + landing.thud_at - .01,probe)
	assert(probe.heard.is_empty())
	landing.advance(.02,probe)
	assert(probe.heard == ["stage_thud"])
	while not landing.advance(.033,probe): pass
	landing.finish()
	assert(probe.heard == ["stage_thud"])
	probe.free()
	game.sfx.mute = false
	game.enter_stage(12)
	game.finish_arrival()
	for i in 20: await process_frame
	assert(not game.sfx._last.has("stage_thud"))
	game.sfx.mute = true
	game.enter_stage(12)
	for i in 21: await process_frame
	assert(not game.arrival and game.play_clock_on())
	for line in game.map.sol:
		for s in line:
			game.click_cell(s.x,s.y,(s.dir+2)%8)
			assert(game.dock.goal_glint == (game.dock.placed == game.par() and game.push_ready()))
	assert(game.dock.goal_glint and game.hand.size()==2)
	for i in 20: await process_frame
	assert(not game.dock.goal_glint)
	game.queue_free()
	for i in 3: await process_frame
	print("PASS arrival, skip, reset, timing and incorrect solution at target count")
	quit()
