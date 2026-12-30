# 도전 결과 창 찍기 (점수 표시 확인용): 점수 · 배점 · 가이드 점수 계산
# XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver opengl3 --resolution 2400x1080 --fixed-fps 60 --script tests/score_shot.gd -- 폴더 ko
extends SceneTree

func _initialize() -> void:
	RenderingServer.render_loop_enabled = false   # --fixed-fps 와 함께: 찍을 때만 그림
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(n)
	RenderingServer.render_loop_enabled = false

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	TranslationServer.set_locale(a[1])
	await frames(60)
	g.mode = "challenge"
	g.stage = 14
	g.best.score = 2410
	g.best.stage = 11
	g.run = g.ChallengeScore.new_run()
	g.run.merge({kills = 48, chain = 15, retries = 3, bosses = 1, hints = 2, clean = 9}, true)
	g.run_over(false)
	await frames(400)
	await shot("%s/run_%s.png" % [a[0], a[1]])
	g.final_box.get_child(1).get_children()[-1].select_tab(1)
	await frames(30)
	await shot("%s/rows_%s.png" % [a[0], a[1]])
	quit()
