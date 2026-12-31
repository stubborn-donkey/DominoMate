# 우승 알림: 1위로 끝난 주가 지난 뒤 처음 위클리에 들어올 때 한 번
extends "res://popup_panel.gd"

const Trophy = preload("res://trophy.gd")
var win := {}
var who := ""
var tick := 0.0

func present(g, w: Dictionary) -> void:
	win = w
	who = g.account.name_text(g.account.me.name)
	font = g.font_bold
	custom_minimum_size = Vector2(300, 206)
	texture_filter = TEXTURE_FILTER_NEAREST
	var spots := [Rect2(16, 156, 130, 38), Rect2(154, 156, 130, 38)]
	var acts := [["명예의 전당", g.open_hall], ["확인", g.open_weekly]]
	for i in 2:
		var b: Button = g.menu_btn(acts[i][0], i > 0, acts[i][1], self)
		b.position = spots[i].position
		b.size = spots[i].size
		buttons.append(b)
	var trophy := Trophy.new()
	add_child(trophy)
	trophy.setup(Rect2(96, 44, 108, 64), false)

func _process(d: float) -> void:
	if int((tick + d) * 6) != int(tick * 6): queue_redraw()
	tick += d

func _draw() -> void:
	Frame.frame(self)
	txt(150, 26, tr("%d주차 우승") % (win.week + 1), "ffe6ae", 14)
	bevel(15, 43, 270, 106, "261b28", 3)
	for r in [38, 28, 18]:
		for i in range(-r, r + 1, 2):
			var dx := roundi(sqrt(r * r - i * i))
			box(150 - dx, clampi(76 + i, 45, 147), dx * 2, 2, "ffb54716")
	for i in 10:   # 흩날리는 금빛 조각
		var x := 34 + i * 26
		box(x, 48 + (i * 37 + int(tick * 6) * 3) % 60, 3, 3, ["ffd457", "ff7a4a", "5fd0ff"][i % 3])
	txt(150, 119, who, "ffe08a", 16)
	txt(150, 139, (tr("공동 1위 %d명 · %d점") % [win.both, win.score]) if win.both > 1 else tr("%d명 중 1위 · %d점") % [win.players, win.score], "eadccd", 12)
