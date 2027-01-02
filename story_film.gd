extends Control

# The frames are timed against the 30 fps masters, including the silent beats.
const FRAMES = {"first":1120,"normal":150,"pond":180,"elec":180,"lava":180,"mix":240,"ending":1635}
const FONT = preload("res://fonts/GmarketSansTTFBold.ttf")
var player := VideoStreamPlayer.new()
var captions := Control.new()
var game
var key: String
var lines: Array
var callback: Callable
var done := false
var elapsed := 0.0
var last_frame := -1
# 실수로 넘기지 않게: 첫 탭은 안내만 띄우고, 안내가 떠 있는 동안 다시 누르면 건너뜀
const ASK := 2.5
const AGAIN := .35   # 이보다 빠른 연타나 터치와 함께 오는 마우스 신호는 세지 않음
var asked := -10.0

func begin(owner_game, film: String, after: Callable) -> void:
	game = owner_game
	key = film
	callback = after
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	add_child(black)
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(player)
	player.expand = true
	player.texture_filter = TEXTURE_FILTER_NEAREST
	player.volume_db = -80.0 if game.sfx.mute else 0.0
	add_child(captions)
	captions.size = Vector2(480,270)
	captions.draw.connect(draw_caption)
	resized.connect(fit)
	fit()
	lines = make_lines()
	player.finished.connect(finish)
	player.stream = load("res://intro/films/%s.ogv" % key)
	if not player.stream:
		finish.call_deferred()
		return
	player.play()

func fit() -> void:
	var k := minf(size.x/480., size.y/270.)
	player.size = Vector2(480,270)*k
	player.position = ((size-player.size)*.5).round()
	captions.position = player.position
	captions.scale = Vector2.ONE*k

func make_lines() -> Array:
	if key=="first":
		var who: String = game.account.call_name().strip_edges()
		var invitation := tr("「이 전쟁의 첫 도미노는 네가 밀어 줘.」") if who.is_empty() else tr("「%s, 이 전쟁의 첫 도미노는 네가 밀어 줘.」") % who
		return [
			[9,144,tr("미노킹과 체스킹은 한 왕국을 함께 다스렸다.")],
			[145,264,tr("도미노와 체스 말은 오랫동안 이웃으로 살았다.")],
			[271,404,tr("그러나 체스킹은 왕좌를 독차지하고 싶었다.")],
			[405,462,tr("「하나의 왕국에…」")],
			[463,534,tr("「두 왕은 필요 없다.」")],
			[551,698,tr("체스킹은 체스 군단에 저주를 걸었다.")],
			[795,871,tr("그날 밤, 오랜 동맹은 무너졌다.")],
			[884,976,tr("왕좌를 되찾기 위해, 미노킹은 도미노를 불러 모았다.")],
			[1009,1101,invitation]]
	if key=="ending":
		return [
			[6,88,tr("체스킹  「왕좌는 둘이었건만…」")],
			[89,187,tr("「난 그대의 몫까지 갖고 싶었다.」")],
			[193,278,tr("「이젠 내 곁에 아무도 없구나.」")],
			[298,354,tr("미노킹  「체크메이트.」")],
			[1221,1277,tr("미노킹  「모두 돌아왔구나.」")],
			[1281,1363,tr("「이제야 한 판에 다 모였네.」")]]
	if key=="normal": return [[36,102,tr("체스킹  「성문을 닫아라.」")]]
	var line := {"pond":tr("성문이 무너지자 물이 밀려들었다."),"elec":tr("물에 잠겼던 돌길은 능선까지 이어졌다."),"lava":tr("체스킹은 마지막 길마저 끊어 버렸다."),"mix":tr("마지막 방벽 너머, 체스킹이 기다리고 있었다.")}
	if key=="lava": return [[8,66,tr("왕궁이 눈앞에 보였다.")],[69,167,line[key]]]
	return [[FRAMES[key]-111,FRAMES[key]-13,line[key]]]

func draw_caption() -> void:
	if asking():
		var left := ASK - (elapsed - asked)
		captions.draw_string(FONT,Vector2(0,22),tr("한 번 더 탭하여 건너뛰기"),HORIZONTAL_ALIGNMENT_RIGHT,468,12,Color(1,.945,.8,minf(1.,left*3.)))
	for cue in lines:
		if last_frame < cue[0] or last_frame >= cue[1]: continue
		var a := smoothstep(cue[0],cue[0]+9,last_frame)*(1.-smoothstep(cue[1]-10,cue[1],last_frame))
		var middle := key=="first" and last_frame>=1009
		var pt := 16 if middle else 14
		while pt>9 and FONT.get_string_size(cue[2],HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>462: pt-=1
		captions.draw_string(FONT,Vector2(0,141 if middle else 259),cue[2],HORIZONTAL_ALIGNMENT_CENTER,480,pt,Color(1,.92,.74,a))

func _process(delta: float) -> void:
	if done: return
	if player.paused != game.play_away: player.paused = game.play_away
	if player.paused: return
	elapsed += delta
	var frame := int(player.stream_position*30.)
	if frame != last_frame or asked >= 0.:
		last_frame = frame
		captions.queue_redraw()
	if frame >= FRAMES[key] or elapsed > FRAMES[key]/30.+1.: finish()

func asking() -> bool:
	return elapsed - asked < ASK

func tap() -> void:
	if done or elapsed < AGAIN: return
	if not asking():
		asked = elapsed
		captions.queue_redraw()
	elif elapsed - asked >= AGAIN: finish()

func close() -> void:
	done = true
	player.stop()
	hide()
	queue_free()
	if game.story == self: game.story = null
	if game.gate_memory == self: game.gate_memory = null

func finish() -> void:
	if done: return
	close()
	if callback.is_valid(): callback.call()
