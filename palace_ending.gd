# Pixel scene in 480 × 270 design coordinates. The board remains live during the zoom.
extends Control

const REVEAL := 362.0
const END := 388.0
var game
var result_panel
var board: Board
var worn: Node3D
var crown: Node3D
var sun: DirectionalLight3D
var view: SubViewportContainer
var fx: Control
var top: Control
var at := Vector2.ZERO
var frame := 0.0
var skippable := false

func begin(result, model: Node3D, can_skip: bool) -> void:
	result_panel = result
	game = result_panel.game
	board = result_panel.board
	worn = model
	skippable = can_skip
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	game.sfx.music("")
	if game.sfx.music_on:
		var song := AudioStreamPlayer.new()
		song.stream = preload("res://sfx/palace_dawn.ogg")
		song.volume_db = 2.5
		add_child(song)
		song.play()
	fx = Control.new()
	add_child(fx)
	fx.draw.connect(scene)
	view = SubViewportContainer.new()
	view.hide()
	view.position = Vector2(148, 25)
	fx.add_child(view)
	var vp = SubViewport.new()
	vp.size = Vector2i(184, 158)
	vp.transparent_bg = true
	vp.own_world_3d = true
	view.add_child(vp)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.72
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.75, 5), Vector3(0, .60, 0))
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.
	vp.add_child(sun)
	crown = worn.duplicate()
	vp.add_child(crown)
	top = Control.new()
	add_child(top)
	top.draw.connect(overlay)

func _draw() -> void:
	if frame >= 62 and frame < REVEAL:
		draw_rect(Rect2(Vector2.ZERO, size), Color("1a1424"))

func tick(delta: float) -> void:
	var previous_beat = result_panel.start_at + frame * .047
	# Reference frames at 30 fps, independent of the device refresh rate.
	frame += delta * 30.0
	top.position = ((size - Vector2(480, 270)) * .5).round()
	fx.position = top.position
	fx.visible = frame < REVEAL
	var beat = result_panel.start_at+frame*.047
	if frame<62:
		var q = smoothstep(0., 34., frame)
		board.off = Vector2.ZERO
		board.size = lerpf(result_panel.start_camera.size, 2.9, q)
		board.pitch = lerpf(result_panel.start_camera.pitch, 23., q)
		board.yaw = lerpf(result_panel.start_camera.yaw, -.54, q)
		board.focus = result_panel.start_camera.focus.lerp(Vector3(result_panel.target.x+.59, .65+board.crown_floor(result_panel.target, beat-result_panel.impact), result_panel.target.y+.64), q)
		board.apply_camera(size)
		board.update_frame(beat, true, game.clock/1000.)
		at = board.to_screen(worn.position+Vector3.UP*.32)-top.position
		# 엔딩에서는 착지 화음 대신 전용 음악을 이어 간다.
		if previous_beat < result_panel.impact and beat >= result_panel.impact:
			game.sfx.boss_break(true)
		for pair in [[.83, "box_thud", .86], [1.25, "knock", 1.], [1.48, "knock", 1.2]]:
			if beat-result_panel.impact>=pair[0] and previous_beat-result_panel.impact<pair[0]:game.sfx.play(pair[1], -3., pair[2])
	view.visible = frame>=62 and frame<REVEAL
	crown.visible = true
	sun.light_energy = .36+smoothstep(86., 205., frame)*.85
	crown.position = Vector3(0, -.09, 0)
	crown.rotation = Vector3(0, -.43*(1.-smoothstep(69., 176., frame)), 0)
	crown.scale = worn.scale
	queue_redraw()
	fx.queue_redraw()
	top.queue_redraw()

func box(x, y, w, h, c):
	fx.draw_rect(Rect2(round(x), round(y), round(w), round(h)), Color(c))

func disc(x, y, rad, c):
	for j in range(-rad, rad, 2):
		var w = round(sqrt(max(0, rad*rad-j*j)))
		box(x-w, y+j, w*2, 2, c)

func scene() -> void:
	if frame<62:return
	var q = smoothstep(75., 200., frame)
	var t = frame-62
	for j in 54:
		var a = j/53.
		var night = Color("231934").lerp(Color("9e5673"), a)
		var day = Color("7c77b4").lerp(Color("ffa17b"), minf(1, a*1.6)).lerp(Color("ffe49a"), a*a)
		box(0, j*4, 480, 4, night.lerp(day, q))
	var y = 178-119*q-9*smoothstep(202., 328., frame)
	for j in 18:
		var a = j*TAU/18+.06*q
		var p = Vector2(240, y)
		var rays = PackedVector2Array([p, p+Vector2.from_angle(a)*210, p+Vector2.from_angle(a+.092)*210])
		fx.draw_colored_polygon(rays, Color(1, .91, .65, .082*q))
	for i in [72, 57, 43, 29]:
		disc(240, round(y), i, "ffde8c30" if i>29 else "fff3bd")
	for i in 15:
		var x = fmod(i*137+t*(.09+i%3*.05), 590)-70
		var cy = 12+i*71%108
		var cl = Color("ffd4ac").lerp(Color("fff7c6"), q)
		cl.a = .19
		box(x, cy, 24+i%5*12, 2, cl)
		box(x+11, cy-3, 10+i%5*7, 3, cl)
	for k in 3:
		for x in range(0, 480, 3):
			var ht = round((sin(x*.046+k*2)+.43*cos(x*.15)+.22*sin(x*.3))*9+abs(x-240)*.13)
			var sy = 139+k*17-ht
			box(x, sy, 3, 212-sy, ["c17880", "945673", "573d60"][k])
	for side in [-1, 1]:
		for j in 16:
			var x = 240+side*(49+j*10)
			var h = 13+j*7%27
			box(x, 184-h, 10, h, "493351")
			if j%4==2:
				box(x, 151-h, 11, h+35, "493351")
				for z in 7:box(x-2+z, 151-h-z*3, 15-2*z, 3, "493351")
				box(x+4, 155-h, 2, 6, "ffc378")
			if j%3:box(x+4, 188-h, 2, 4, "e0936e")
		for j in 32:
			var x = round(240+side*(65+j*4))
			box(x, 183-j%2*5, 6, 31, "312337")
		for j in 37:
			var w = 96+round(45*pow(1-j/37., 3))
			box(0 if side<0 else 480-w, j*4, w, 4, "1c1629")
		for pair in [[55, 109], [4, 76]]:
			var x = pair[0] if side<0 else 480-pair[1]
			var w = pair[1]-pair[0]
			box(x, 0, w, 210, "21192e")
			for j in range(5, w-3, 9):
				box(x+j, 0, 6, 185, "3a2c46")
				box(x+j, 0, 1, 185, "584058")
			box(x+w-4 if side<0 else x, 0, 3, 188, "c47b58")
			for a in [0, 160]:
				for j in 4:
					var ext = (3-j if a==0 else j)*3
					box(x-ext, a+j*7, w+2*ext, 7, "181428")
					box(x-ext, a+j*7, w+2*ext, 2, "845363" if j!=2 else "d4945e")
		for j in 8:
			var x = 111+j*3
			box(x if side<0 else 476-x, 0, 4, 38-j*5, "d39362")
	for j in 5:
		box(0, 186+j*8, 480, 8, "39283e")
		box(0, 186+j*8, 480, 2, "805064")
		box(180-j*10, 186+j*8, 120+j*20, 7, "962e45")
	box(0, 220, 480, 50, "1a1424")
	for i in 5:
		var w = [79, 74, 68, 60, 58][i]
		box(240-w, 177+8*i, w*2, 8, ["ffd181", "87484c", "482537", "342037", "26192e"][i])
	box(164, 174, 152, 4, "482537")
	box(169, 171, 142, 4, "fed391")
	for j in range(0, 52, 4):
		box(240-j, 173+j/4., j*2, 2, "6e1e31")
	box(210, 171, 60, 4, "7d3940")
	box(217, 169, 46, 2, "482637")
	for i in 17:
		var x = 90+i*127%300
		var y0 = 178-fmod((i*41+t*(.14+.08*(i%4))), 167)
		box(x+cos(i+t*.045)*5, y0, 2, 2, "fff8bd")
	if frame>=156:
		var a = smoothstep(156., 189., frame)*(1.-smoothstep(243., 275., frame))
		var ink = Color("ffe8a3", a)
		# 닉네임 길이에 따라 글 너비가 달라지므로 양옆 장식은 글 끝에 맞춘다.
		var words: String = tr("%s, 왕궁에 아침이 돌아왔다") % game.account.call_name()
		var side_at := int(game.font_bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x*.5)+14
		for side in [-1, 1]:
			box(240+side*(side_at+25)-15, 243, 30, 1, Color("e09b54", a))
			for j in range(-4, 5):box(240+side*side_at-4+abs(j), 243+j, 9-2*abs(j), 1, ink)
		fx.draw_string(game.font_bold, Vector2(0, 249+round((1-a)*6)), words, HORIZONTAL_ALIGNMENT_CENTER, 480, 16, ink)
	# A small flock crosses the opening, one bird follows late.
	for i in 5:
		var n = frame-136-i*9-(36 if i==4 else 0)
		var x = 106+n*2
		if x<118 or x>361:continue
		var h = 84-i*7-n*.25+4*sin(n*.055+i)
		var wing = round(2.4*sin(n*.41+i))
		for side in [-1, 1]:
			box(x+side*2-1, h, 3, 1, "51394e")
			box(x+side*4-1, h+wing*.5, 2, 1, "51394e")
			box(x+side*5-1, h+wing, 2, 1, "51394e")
		box(x-1, h+1, 3, 1, "51394e")
	# A hairline crack in the stone.
	for k in 4:box(288+(k%2)*2, 171+2*k, 3, 2, "563136")
	if frame>=205:
		var v = smoothstep(205., 244., frame)
		var h = round(19*v)
		var x = 289+round(2*sin(frame*.075)*v)
		for j in int(h):
			var sx = 289+round((x-289)*pow(j/maxf(h, 1.), 2)+sin(j*.29))
			box(sx-2, 171-j, 4, 1, "243735")
			box(sx-1, 171-j, 2, 1, "98c762")
		for side in [-1, 1]:
			var u = smoothstep(215., 238., frame-side*4)
			for j in int(10*u):
				var thick = 1+round(2*sin(j*PI/10))
				box(288+side*j, 166-j*.55-thick, 2, thick*2, "214440")
				box(288+side*j, 166-j*.55-thick, 2, thick, "91cd67")
		var bloom = smoothstep(234., 255., frame)
		if bloom>0:
			for j in 5:
				var angle = j*TAU/5.-PI*.5
				var pos = Vector2(x, 171-h)+Vector2.from_angle(angle)*bloom*5.
				disc(pos.x, pos.y, ceili(4*bloom), "ffb570")
				disc(pos.x, pos.y-1, ceili(3*bloom), "fff6d5")
			disc(x, 171-h, 3, "d67620")
			disc(x, 170-h, 2, "ffdc48")

func overlay() -> void:
	if 172<=frame and frame<214:
		var u = clampf((frame-172)/36., 0., 1.)
		var p = Vector2(241+48*u, 159+12*u-43*4*u*(1.-u)).round()
		var a = 1.-smoothstep(206., 214., frame)
		top.draw_circle(p, 6, Color(1, .8, .23, .28*a))
		top.draw_rect(Rect2(p-Vector2(1, 3), Vector2(3, 7)), Color(1, .91, .5, a))
		top.draw_rect(Rect2(p-Vector2(3, 1), Vector2(7, 3)), Color(1, .99, .81, a))

	if frame>162 and frame<180:
		var sh = sin((frame-162.)*PI/18.)
		var point = Vector2(242, 159)
		for vec in [Vector2.RIGHT, Vector2.DOWN]:
			top.draw_line(point-vec*round(10*sh), point+vec*round(10*sh), Color(1, 1, .78, sh), 1)
	var q = smoothstep(33., 60., frame)
	if frame<62:
		for j in 18:
			var a = TAU*j/18.
			var rad = 88+13*sin(j*3)
			var pt = at+Vector2(cos(a), sin(a)*.73)*rad*(1.-q)
			var col = Color(["ffb74e", "7fecff", "ff775a", "fff6a1"][j%4], smoothstep(30., 44., frame))
			top.draw_rect(Rect2(pt.round(), Vector2(3, 3)), col)
		if frame>=43:
			for i in 7:
				var radius = pow((frame-43)/19., 3)*330
				top.draw_circle(at, radius*(1.-.1*i), Color(1, .84, .48, .25))
	if frame>=62 and frame<111:
		for j in 18:
			var a = j*2.4
			var u = (frame-62)/46.
			var pt = Vector2(240, 139)+Vector2(cos(a), sin(a)*.7)*(56+u*(76+j*5%130))+Vector2.DOWN*(u*u*112)
			top.draw_rect(Rect2(pt.round(), Vector2(3, 4)), Color("fffadb", 1.-u))
	if frame>=51 and frame<80:
		top.draw_rect(Rect2(-top.position, size), Color(1, .95, .75, smoothstep(52., 61., frame)*(1.-smoothstep(63., 80., frame))))
	if frame>=306:
		top.draw_rect(Rect2(-top.position, size), Color(.026, .016, .045, smoothstep(306., 346., frame)*(1.-smoothstep(362., 388., frame))))
	# 어두워진 화면에 체크메이트 (킹을 쓰러뜨려 저주가 풀림)
	if frame>=300 and frame<366:
		var a = smoothstep(300., 316., frame)*(1.-smoothstep(354., 366., frame))
		var said: String = tr("체크메이트!")
		top.draw_string(game.font_bold, Vector2(-top.position.x, 244+round((1-a)*5)), said, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color("ffe8a3", a))
		top.draw_string(game.font_bold, Vector2(-top.position.x, 262), tr("저주가 풀리고, 말들은 판 위의 자리로 돌아갔다"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color("d9c39a", a*smoothstep(318., 330., frame)))
