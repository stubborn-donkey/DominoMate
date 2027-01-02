# 주간 맵 후보를 실제 게임 화면으로 찍기 (tests/weekly_mine.gd 가 저장한 .var)
# XDG_DATA_HOME=$(mktemp -d) xvfb-run godot --rendering-driver opengl3 --resolution 1920x1080 --script tests/weekly_shot.gd -- 맵.var 저장.png [풀이 개수 번호]
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var d: Dictionary = FileAccess.open(a[0], FileAccess.READ).get_var()
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.tele.enabled = false
	if g.logo_layer: g.leave_logo()
	for i in 60: await process_frame
	g.mode = "arena"
	g.title.visible = false
	g.screen = ""
	g.close_modal()
	g.relics = {}
	var m: Dictionary = d.m.duplicate(true)
	m.sol = []
	var hand := []
	for spec in [["n", "", 20], ["big", "", 4], ["split", "", 4], ["n", "fire", 4], ["n", "water", 4], ["n", "elec", 4]]:
		for i in spec[2]: hand.append({k = spec[0], el = spec[1], id = hand.size()})
	if a.size() > 3:
		for p in d.wins[int(a[2])][int(a[3])]:
			m.doms.append({x = p.x, y = p.y, dir = p.dir, p = {k = p.k, el = p.el, id = 0}})
	g.hand = hand
	g.uid = hand.size()
	g.map = m
	g.cur_theme = "mix"
	g.dock.arena = {title = "위클리 메이트", theme = "boss"}
	g.dock.enter_stage(0, g.groups().size())
	g.begin_map("")
	for i in 150: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
