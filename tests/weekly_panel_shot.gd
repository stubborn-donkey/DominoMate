# 주간 순위 창 시안 찍기 (이름·기록은 모두 지어낸 예시)
# XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver opengl3 --resolution 2400x1080 --fixed-fps 60 --script tests/weekly_panel_shot.gd -- 폴더 ko
extends SceneTree

func _initialize() -> void:
	RenderingServer.render_loop_enabled = false   # --fixed-fps 와 함께: 찍을 때만 그림
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func rows(list: Array) -> Array:
	var names := ["도미노장인", "밤샘나이트", "룩앤롤", "퀸갬빗", "한수위", "비숍의꿈", "구슬굴러", "느긋한폰", "체크맨", "불꽃갈래"]
	return range(list.size()).map(func(i): return {place = list[i][0], count = list[i][1], score = list[i][3] * 100 + (800 if list[i][3] == 34 else 0) - list[i][2], kills = list[i][3], name = names[i]})

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	TranslationServer.set_locale(a[1])
	await frames(60)
	g.show_screen("modes")
	await frames(120)
	var base := {week = 2, over = false, left = 5 * 86400 + 19 * 3600, map = g.arena.weekly.board(), players = 128, best = 4020, foes = 34,
		rows = rows([[1, 13, 185, 34], [2, 14, 190, 34], [3, 15, 205, 34], [3, 15, 205, 34], [5, 18, 240, 34], [6, 14, 195, 33], [7, 15, 210, 33], [8, 12, 170, 32], [9, 14, 195, 32], [10, 16, 230, 32]]),
		me = {place = 23, name = "당나귀", count = 13, score = 2715, kills = 29, own = true}}
	var first := base.duplicate()
	first.me = {}
	var last := base.duplicate()
	last.over = true
	last.me = {place = 6, name = "당나귀", count = 19, score = 3945, kills = 34, own = true}
	last.rows = base.rows.duplicate()
	last.rows[5] = last.me
	last.week = 1
	for shot in [["now", base], ["first", first], ["last", last]]:
		g.remove_popup()
		g.modal_panel.hide()
		var p := preload("res://weekly_panel.gd").new()
		g.popup = p
		g.modal.get_child(1).add_child(p)
		p.present(g, shot[1], g.close_modal, g.close_modal)
		g.modal.show()
		await frames(20)
		RenderingServer.render_loop_enabled = true
		await frames(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], shot[0], a[1]])
		RenderingServer.render_loop_enabled = false
	quit()
