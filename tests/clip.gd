# 가이드용 짧은 장면 찍기: 작은 맵을 만들어 정답대로 놓고 밀어요.
# 실행: tests/make_guide_clips.sh fire  (240x120 장면을 8열로 이어 붙인 그림 한 장을 저장)
# 판 전체와 말 머리까지 장면 안에 들어오게 카메라를 고정함
# 맵 글자는 Rules.parse_level 과 같고, 지형은 ter 줄에 따로:  w 물  l 디딤돌  ~ 낙뢰 자국  u 물웅덩이  t 석탄 더미  v 용암
# foes 로 말의 종류를 바꿀 수 있어요 (x,y 순서로 적힌 말 차례대로)
extends Node

const CLIPS := {
	fire = {map = ["P......", "....p..", "......."], ter = ["...ttt.", ".......", "......."], hand = ["n:fire", "n:fire", "n:fire"], sol = "0,0,0,f 1,0,0,f 2,0,0,f", foes = ["ice"]},
	water = {map = ["P..p..", "......"], hand = ["n:water", "n:water", "n:water"], sol = "0,0,0,w 1,0,0,w 2,0,0,w", foes = ["ice"]},
	elec = {map = ["P...p.p", "......."], ter = ["...~~~~", "......."], hand = ["n:elec", "n:elec", "n:elec"], sol = "0,0,0,e 1,0,0,e 2,0,0,e", foes = ["iron", "iron"]},
	plain = {map = ["P..p.", "....."], hand = ["n:fire", "n", "n"], sol = "0,0,0,f 1,0,0 2,0,0", foes = ["ice"]},
	steam = {map = ["P..p.", "....."], hand = ["n:fire", "n:water", "n"], sol = "0,0,0,f 1,0,0,w 2,0,0", foes = ["flame"]},
	shock = {map = ["P....", ".pp.."], hand = ["n:water", "n:water", "n:elec"], sol = "0,0,0,w 1,0,0,w 2,0,0,e", foes = ["slime", "slime"]},
	weak = {map = ["P.p..", ".....", "P.p.."], hand = ["n:fire", "n:fire", "n:fire", "n:fire"], sol = "0,0,0,f 1,0,0,f 0,2,0,f 1,2,0,f", foes = ["ice", "flame"]},
	pawn = {map = ["P.p..", ".....", "....p"], hand = ["n", "n"], sol = "0,0,0 1,0,0 3,0,0", foes = ["slime", "slime"]},
	bishop = {map = ["...p.", "P.b..", "...p."], hand = ["n", "n"], sol = "0,1,0 1,1,0", foes = ["slime", "drop", "slime"]},
	knight = {map = ["....p.", "P.n...", "....p."], hand = ["n", "n"], sol = "0,1,0 1,1,0", foes = ["slime", "iron:1", "slime"]},
	rook = {map = ["P.r..p.", "......."], hand = ["n", "n"], sol = "0,0,0 1,0,0", foes = ["ice:1", "slime"]},
}
const TER := {"w": "water", "l": "lily", "~": "wire", "u": "puddle", "t": "wood", "v": "lava"}

var t := 0
const SHOT := Rect2i(120, 60, 240, 120)   # 480x270 화면에서 잘라 쓸 곳
const HEAD := 16.0   # 판 위로 솟는 말 머리와 불꽃 자리
const FIRST := 22    # 여기부터 두 프레임에 한 장씩
var out := ""
var frames: Array[Image] = []
var main
var name_ := ""

func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			name_ = a.substr(7)
		if a.begins_with("--clip-out="):
			out = a.substr(11)
	var C: Dictionary = CLIPS[name_].duplicate(true)
	# 지형 글자는 바닥(.)으로 바꿔 읽은 뒤 따로 칠함
	var rows: Array = []
	var ter := {}
	for y in C.map.size():
		rows.append(C.map[y])
		if C.has("ter"):
			var s: String = C.ter[y]
			for x in s.length():
				if TER.has(s[x]):
					ter[Vector2i(x, y)] = TER[s[x]]
	var L := {n = "", th = "normal", map = rows, hand = C.hand, sol = C.sol}
	var hand := []
	for i in C.hand.size():
		var a: PackedStringArray = String(C.hand[i]).split(":")
		hand.append({k = a[0], el = a[1] if a.size() > 1 else "", id = i})
	var m: Dictionary = Rules.parse_level(L, hand)
	for k in ter:
		m.cells[k.y * m.W + k.x].t = ter[k]
	var i := 0
	for e in m.enemies:
		if i < C.foes.size():
			var fa: PackedStringArray = String(C.foes[i]).split(":")   # "iron:1" = 체력 1로
			var f: Dictionary = Rules.FOES[fa[0]]
			e.type = fa[0]
			e.hp = int(fa[1]) if fa.size() > 1 else f.hp
			e.max = e.hp
			e.imm = f.imm
			e.weak = f.weak
			e.pc = f.pc
		i += 1
	main.mode = "stage"
	main.level = 20   # 튜토리얼 안내 글이 안 나오는 판 번호
	main.title.visible = false
	main.screen = ""
	main.hand = hand
	main.uid = hand.size()
	main.map = m
	for tt in m.sol:
		for x in tt:
			if x.pi >= 0:
				x.p = hand[x.pi]
	main.cur_theme = "normal"
	main.follow = false
	main.no_final = true
	main.begin_map("")

func _process(_d: float) -> void:
	t += 1
	if t == 3:
		for turn in main.map.sol:
			for s in turn:
				main.hand.erase(s.p)
				main.map.doms.append({x = s.x, y = s.y, dir = s.dir, p = s.p})
		main.board.build_dynamic()
		main.ui()
	if t == FIRST + 4:
		main.try_push()
		main.anim.fx = []   # '쾅!' 같은 글씨는 빼서 영어 화면에서도 그대로 씀
	hold_camera()
	if t >= FIRST and (t - FIRST) % 2 == 0:
		grab()
	if t > 240 or (t > FIRST + 4 and main.phase == "result"):
		set_process(false)
		save.call_deferred()

func hold_camera() -> void:
	var b = main.board
	var vp := get_viewport().get_visible_rect().size
	var fit = b.fit_params(Rect2(SHOT.position.x + 3, SHOT.position.y + HEAD, SHOT.size.x - 6, SHOT.size.y - HEAD - 2), vp, 52.0)
	b.size = fit.size
	b.focus = fit.focus
	b.off = fit.off
	b.pitch = 52.0
	b.yaw = 0.0
	b.apply_camera(vp)

func grab() -> void:
	await RenderingServer.frame_post_draw
	frames.append(get_viewport().get_texture().get_image().get_region(SHOT))

func save() -> void:
	await RenderingServer.frame_post_draw
	var sheet := Image.create_empty(SHOT.size.x * 8, SHOT.size.y * ceili(frames.size() / 8.0), false, Image.FORMAT_RGB8)
	for i in frames.size():
		frames[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, SHOT.size), Vector2i(i % 8 * SHOT.size.x, i / 8 * SHOT.size.y))
	sheet.save_png(out)
	print("FRAMES %s=%d" % [name_, frames.size()])
	get_tree().quit()
