# 히든 스킨(왕의 유산)은 개발자 모드를 켰을 때만 꾸미기에 보이고 끼울 수 있는지 검사
# 실행: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --script tests/hidden_skin_test.gd [-- --shots=/tmp/폴더 --lang=en]  (찍을 때는 --headless 대신 xvfb-run)
extends SceneTree
var game
var bad := 0
var shots := ""

func _initialize() -> void:
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/"): return quit(1)
	create_timer(120.0).timeout.connect(func(): quit(2))
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("실패: ", what)

func wait(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	if shots == "": return
	await wait(60)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

# 꾸미기 창에 보이는 탭 이름들과 받침대의 단계들
func seen(what: Script, key: String) -> Array:
	return game.skins_box.find_children("*", "", true, false).filter(func(n): return n.get_script() == what and not n.is_queued_for_deletion() and n.is_visible_in_tree()).map(func(n): return n.info.p.skin if key == "tier" else n.caption)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if game.logo_layer: game.leave_logo()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="): TranslationServer.set_locale(a.substr(7))
		if a.begins_with("--shots="): shots = a.substr(8)
	game.show_screen("menu")
	await wait(5)
	var tab := preload("res://skin_tab.gd")
	var stand := preload("res://skin_stand.gd")

	game.open_skins()
	await wait(3)
	check(not "히든" in seen(tab, "name") and seen(stand, "tier") == [0, 1, 2], "보통 때는 히든 탭 없음")
	game.equip_skin("none", 3)
	check(game.skin_eq.none == 0, "보통 때는 못 끼움")
	game.skins_box.hide()

	game.unlock_dev()
	game.open_skins()
	await wait(3)
	check(seen(tab, "name").size() == 5 and "히든" in seen(tab, "name"), "개발자 모드에서 히든 탭이 보임")
	await shot("1_none")
	game.skins_tab = "hidden"
	game.refresh_skins()
	await wait(3)
	check(seen(stand, "tier") == [3], "히든 탭에 왕의 유산만")
	await shot("2_hidden")
	game.equip_skin("none", 3)
	check(game.skin_eq.none == 3 and game.board.skin_eq.none == 3, "끼워짐")
	check(not game.skin_open("fire", 3), "다른 속성에는 없음")
	await wait(3)
	await shot("3_worn")
	for k in ["n", "big", "split"]:
		var node = game.board.make_domino(game.board.dyn, {k = k, el = ""}, false)
		check(node.get_meta("chain_fx").tier == (3 if k == "n" else 2), k + " 모양")
		node.free()
	print("PASS 히든 스킨" if bad == 0 else "실패 %d개" % bad)
	quit(1 if bad else 0)
