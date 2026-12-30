extends "res://popup_panel.gd"

# 완성한 판과 기록은 즉시 보이고, 도장은 조금 늦게 찍힌다.
const Art = preload("res://arena_art.gd")
const Weekly = preload("res://weekly.gd")
var board: Dictionary
var keys: Array
var creator: bool
var used: int
var record: int
var rival_score := 0
var tally := {}       # 주간 대결의 점수 계산 {killed, foes, minus, points}. 비어 있으면 보통 맵
var clock := 0.0
var sfx
const IMPACT := 0.31
# 주간 대결: 부순 말 → 전멸 → 도미노 감점 순서로 [시작, 끝] 동안 숫자가 바뀌고, 총점이 같이 움직임
const COUNT := [[0.35, 1.15], [1.25, 1.65], [1.75, 2.1]]
const COUNT_END := 2.1
var impact := IMPACT   # 도장이 찍히는 때. 주간 대결은 총점이 다 나온 뒤
var shown := [0, 0, 0]
var tick_at := 0.0

func present(game, entry: Dictionary, amount: int, actions: Array) -> void:
	board = entry.map
	keys = game.arena.editor.keys
	creator = not entry.got
	used = amount
	record = entry.best
	sfx = game.sfx
	font = game.font_bold
	heading = "맵 완성" if creator else "체크메이트"
	tally = entry.get("tally", {})
	if not tally.is_empty():
		rival_score = entry.par
		impact = COUNT_END + 0.2
		if tally.killed < tally.foes: heading = tr("남은 적 %d") % (tally.foes - tally.killed)
	custom_minimum_size = Vector2(372,215)
	for i in actions.size():
		var button: Button = game.menu_btn(actions[i][0], i == 1, actions[i][1], self)
		button.position = Vector2(16+i*174,160)
		button.size = Vector2(166,40)
		buttons.append(button)

func _process(delta: float) -> void:
	var before := clock
	clock += delta
	if not tally.is_empty(): count(before)
	if before < impact and clock >= impact and (tally.is_empty() or tally.killed == tally.foes):
		sfx.play("box_thud",-5.0,1.12)
		sfx.play("ting",-7.0,1.1,0.09)
	queue_redraw()
	if clock > impact + 0.65: set_process(false)

func count(before: float) -> void:
	var goal := [tally.killed * Weekly.KILL, Weekly.CLEAR if tally.killed == tally.foes else 0, -tally.minus]
	for i in 3:
		var u := clampf((clock-COUNT[i][0])/(COUNT[i][1]-COUNT[i][0]),0,1)
		var value := roundi(goal[i]*(1-pow(1-u,2)))
		if value != shown[i] and clock >= tick_at:
			sfx.play("coin",-15.0,0.8 if i == 2 else 1.0+0.3*i+0.4*u)
			tick_at = clock+0.07
		shown[i] = value
	if before < COUNT_END and clock >= COUNT_END: sfx.play("ting",-9.0,1.2)

# 창을 누르면 숫자가 오르는 것을 건너뜀
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not tally.is_empty() and clock < COUNT_END:
		clock = COUNT_END-0.001
		accept_event()

func _draw() -> void:
	Frame.frame(self)
	txt(186,26,heading,"ffe6ae",16)
	bevel(14,44,344,108,"211925",3)
	bevel(18,48,154,100,"12292e",3)
	Art.map(self,Rect2(26,55,138,84),board,keys)
	if not tally.is_empty(): return draw_tally()
	var best: int = board.sol.size()
	var note: String
	if creator:
		note = tr("코드로 공유 가능")
	elif used == best:
		note = tr("제작자와 같은 개수")
	elif used < best:
		note = tr("제작자보다 %d개 절약") % (best-used)
	else:
		note = tr("내 최고 기록 %d개") % record
	var title: String = board.name if board.name != "" else tr("이름 없는 맵")
	draw_string(font,Vector2(179,64),title,HORIZONTAL_ALIGNMENT_CENTER,172,12,Color("fff1cc"))
	box(184,72,162,1,"543743")
	txt(224,90,"이번 배치","e5cfa1")
	txt(306,90,"내 기록" if creator else "제작자","e5cfa1")
	box(265,80,1,36,"543743")
	txt(224,113,str(used),"ffdc7c",20)
	txt(306,113,str(best),"fff1cc",20)
	bevel(182,122,166,21,"19443e")
	txt(265,137,note,"97f2cd",11)
	seal()

static func comma(n: int) -> String:
	return str(n) if n < 1000 else "%d,%03d" % [n / 1000, n % 1000]

# 주간 대결: 총점이 어떻게 나왔는지 한 줄씩
func draw_tally() -> void:
	var all: bool = tally.killed == tally.foes
	var rows := [[tr("부순 말 %d/%d") % [tally.killed, tally.foes], "+" + comma(shown[0]) if shown[0] else "0", "fff1cc"],
		["전멸", "+%d" % shown[1] if shown[1] else "0", "97f2cd" if all else "8f7f86"],
		[tr("쓴 도미노 %d개") % used, "%d" % shown[2], "ff9b81"]]
	for i in 3:
		var y := 60 + i * 15
		draw_string(font,Vector2(184,y),tr(rows[i][0]),HORIZONTAL_ALIGNMENT_LEFT,100,11,Color("e5cfa1"))
		draw_string(font,Vector2(284,y),rows[i][1],HORIZONTAL_ALIGNMENT_RIGHT,62,12,Color(rows[i][2]))
	box(184,96,162,1,"543743")
	draw_string(font,Vector2(184,114),tr("총점"),HORIZONTAL_ALIGNMENT_LEFT,60,12,Color("fff1cc"))
	var age := clock-COUNT_END
	var landed := age >= 0 and age < 0.3
	var up := roundi(3*sin(PI*age/0.3)) if landed else 0
	draw_string(font,Vector2(244,116-up),comma(maxi(0,shown[0]+shown[1]+shown[2])),HORIZONTAL_ALIGNMENT_RIGHT,102,20,Color("fffbe0" if landed else "ffdc7c"))
	bevel(180,122,168,21,"19443e")
	var note: String = tr("내 최고 기록 %s") % comma(record)
	if tally.points > rival_score: note = tr("컴퓨터보다 %d점 높음") % (tally.points - rival_score)
	elif tally.points == record: note = tr("컴퓨터 기록 %s") % comma(rival_score)
	if age >= 0: txt(264,137,note,"97f2cd",11)
	if all: seal()

func seal() -> void:
	if clock < impact - 0.17: return
	var t := clock - impact
	var scale_factor := 1.0 + 0.65 * pow(clampf(-t/0.17,0,1),2)
	var center := Vector2(153,125)
	draw_set_transform(center,0,Vector2.ONE * scale_factor)
	for side in [-1,1]:
		box(side*6-4,8,8,12,"8a3632")
		box(side*6-3,8,6,10,"dd5032")
	for layer in 4:
		var r := 16-layer*2
		var col: String = ["241421","ffcf61","a25823","216455"][layer]
		bevel(-r,-r,r*2,r*2,col,5)
	for i in 6: box(-8+i,-1+i,3,3,"fff1b3")
	for i in 11: box(-3+i,4-i,3,3,"fff1b3")
	draw_set_transform(Vector2.ZERO)
	if t < 0 or t > 0.55: return
	for i in 14:
		var dir := Vector2.from_angle(i*TAU/14)
		var p := center + dir*(19+(22+i%4*5)*t*2) + Vector2(0,50*t*t)
		draw_rect(Rect2(p.round(),Vector2(2+i%2,2)),Color("ffda76",1-t/0.55))
