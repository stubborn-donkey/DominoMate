# 새 도전을 시작할 때: 킹이 내려앉으며 닉네임을 부르는 짧은 연출 (누르면 바로 넘어감)
# 보스 입장 연출(boss_entry.gd)과 같은 자리를 써서, 입력 막기와 건너뛰기를 main.gd 가 똑같이 맡음
extends CanvasLayer

const KING = preload("res://art/pieces/king_none.png")
const LONG := 2.3
const LAND := .34        # 킹이 내려앉는 때
const CALL := .62        # 이름이 한 글자씩 나오기 시작하는 때
const LETTER := .055
const STAMP := 1.3       # 넘을 기록
var game
var scene := Control.new()
var name_line := ""
var goal := ""           # 넘을 내 최고 점수. 처음이면 "첫 도전"
var px := 26
var t := 0.0
var landed := false
var letters := 0
var stamped := false

func begin(owner_game) -> void:
	game = owner_game
	layer = 100
	add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.mouse_filter = Control.MOUSE_FILTER_STOP
	scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_line = game.account.call_name()
	goal = tr("첫 도전") if game.best.score <= 0 else tr("최고 점수  %d") % (game.best.score * game.ChallengeScore.SHOW)
	for size in [32, 26, 20, 16]:
		px = size
		if width(name_line) <= 250: break
	scene.draw.connect(draw_scene)

func width(s: String) -> float:
	return game.font_bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

func finish() -> void:
	if is_queued_for_deletion(): return
	game.boss_entry = null
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	t += minf(delta, .05)   # 맵을 만드느라 화면이 잠깐 멈춰도 연출을 건너뛰지 않음
	if not landed and t >= LAND:
		landed = true
		game.sfx.play("box_thud", -5.0)
		game.buzz(40, .5)
	var n := clampi(floori((t - CALL) / LETTER), 0, name_line.length())
	if n > letters and name_line[n - 1] != " ": game.sfx.play("place", -14.0, .95 + n * .02)
	letters = n
	if not stamped and t >= STAMP:
		stamped = true
		game.sfx.play("royal_hit", -8.0, .94)
	if t >= LONG: finish()
	scene.queue_redraw()

func draw_scene() -> void:
	var c := scene
	var out := 1.0 - smoothstep(LONG - .3, LONG - .02, t)
	var a := smoothstep(0., .16, t) * out
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(Color("#25132b"), a))
	c.draw_set_transform(((c.size - Vector2(480, 270)) * .5).floor())
	var gold := Color("#ffd266")
	for x in range(-80, 520, 40):
		for y in range(0, 280, 40):
			if (x + y) % 80 == 0: c.draw_rect(Rect2(x + floorf(t * 22), y, 40, 40), Color(gold, a * .038))
	for y in [26, 242]: c.draw_rect(Rect2(0, y, 480, 2), Color(gold, .48 * a))
	# 킹: 위에서 떨어져 쿵
	var fall := clampf(t / LAND, 0., 1.)
	var since := t - LAND
	var shake := roundf(sin(68 * since) * 4 * maxf(0., 1. - since / .17)) if since > 0 else 0.
	var y := roundf(lerpf(-200, 28, fall * fall)) + shake
	if since >= 0 and since < .35:
		for n in 28:
			var ang := TAU * n / 28
			c.draw_rect(Rect2((Vector2(112, 222) + Vector2(cos(ang), sin(ang) * .18) * (30 + since * 300)).round(), Vector2(6, 2)), Color(gold, (1 - since / .35) * a))
	for n in 6: c.draw_circle(Vector2(112, 112), 104 - n * 15, Color(gold, .05 * a))   # 어두운 왕관이 묻히지 않게 뒤에 빛
	c.draw_texture_rect(KING, Rect2(64, y, 96, 192), false, Color(1, 1, 1, a))
	# 이름 부르기
	var font: Font = game.font_bold
	var show := smoothstep(CALL - .16, CALL, t) * a
	for at in [102, 156]:
		c.draw_rect(Rect2(196, at, 264, 1), Color(gold, show * .65))
		c.draw_rect(Rect2(326, at - 1, 4, 3), Color(gold, show))
	c.draw_string(font, Vector2(196, 92), tr("도전자"), HORIZONTAL_ALIGNMENT_CENTER, 264, 14, Color(gold, show))
	var x0 := roundf(328 - width(name_line) / 2)
	var base := 130 + roundi(px * .38)
	c.draw_string(font, Vector2(x0 + 2, base + 2), name_line.left(letters), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("#140a1a"), a))
	c.draw_string(font, Vector2(x0, base), name_line.left(letters), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("#fff1d4"), a))
	if t >= STAMP:
		var hit := roundf(sin(60 * (t - STAMP)) * 3 * maxf(0., 1. - (t - STAMP) / .15))
		c.draw_string(font, Vector2(196, 178 + hit), goal, HORIZONTAL_ALIGNMENT_CENTER, 264, 12, Color(gold, a * .85))
