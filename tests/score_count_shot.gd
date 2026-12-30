# 점수 오르는 연출과 도전 별·유물 자리 찍기
# XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver opengl3 --resolution 2400x1080 --fixed-fps 60 --script tests/score_count_shot.gd -- 폴더 ko
extends SceneTree

var g
var dir := ""

func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	RenderingServer.render_loop_enabled = false

func board(stage: int, relic_n: int) -> void:
	g.run = g.ChallengeScore.new_run()
	g.run.merge({kills = 14, chain = 9, clean = 2, star_id = "shot"}, true)
	g.stage = stage
	g.coins = 7 if relic_n == 6 else 128
	g.challenge_stars = 12
	g.relics.clear()
	for k in g.RELIC_EFFECT.keys().slice(0, relic_n): g.relics[k] = true
	await g.start_stage()
	await frames(240)

func result(left: int, n: String) -> void:
	for i in g.map.enemies.size():
		if i >= left:
			g.map.enemies[i].dead = true
			g.map.enemies[i].deadT = 0.0
	for d in g.map.doms: d.fell = true
	g.end_stage()
	for i in 8:
		await shot("%s_%d" % [n, i])
		await frames(18)

func run() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	TranslationServer.set_locale(a[1])
	await frames(60)
	g.title.visible = false
	g.screen = ""
	g.mode = "challenge"
	await board(4, 6)
	await shot("rail")
	g.rail.picked = 0
	await frames(3)
	await shot("rail_picked")
	g.rail.picked = -1
	await result(0, "clear")
	await board(4, 3)
	await result(1, "fail")
	g.res_panel.hide()
	for tally in [[30, "weekly_fail"], [34, "weekly_clear"]]:
		var e: Dictionary = g.arena.weekly.entry(0)
		var pts: int = tally[0] * 100 + (800 if tally[0] == 34 else 0) - 210
		e.best = pts
		e.tally = {killed = tally[0], foes = 34, minus = 210, points = pts}
		g.arena.playing = e
		g.arena.result(18, [["나가기", g.close_modal], ["다시 하기", g.close_modal]])
		for i in 8:
			await shot("%s_%d" % [tally[1], i])
			await frames(18)
		g.close_modal()
	quit()
