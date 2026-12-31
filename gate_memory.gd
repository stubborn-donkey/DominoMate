# 성문의 기억. 테마 카드에서 시작해 기존 지도 전환으로 끝난다.
extends "res://story_scene.gd"

const RING = preload("res://theme_ring.gd")
const START := 26
const CAPTIONS := {
	"pond": "첫 번째 방벽: 물에 잠긴 연못",
	"elec": "두 번째 방벽: 불 꺼진 공장",
	"lava": "세 번째 방벽: 끓어오르는 용암",
	"mix": "방벽 너머, 킹의 왕궁",
}
const CUES := {"normal":[52],"pond":[],"elec":[75,113],"lava":[75],"mix":[86,124]}
var key: String
var index: int
var leaving := false
var shown := Rect2()   # 지금 땅 그림이 있는 자리

func begin(game):
	key = game.cur_theme
	index = Rules.THEME_ORDER.find(key)
	game.theme_ring.away = true   # 같은 땅이 두 개로 겹쳐 보이지 않게
	f = START
	setup_scene(game, render)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.sfx.set_memory_volume(true)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size), Color(.065,.046,.10,smoothstep(26.,44.,f)))

func _process(delta):
	elapsed += delta
	var prev := f
	f = START + int(elapsed * 30.)
	if f == prev: return
	if not leaving:
		for i in CUES[key].size():
			var cue = CUES[key][i]
			if prev < cue and f >= cue:
				if key == "normal": g.sfx.play("ting",-13.,.74)
				else: g.sfx.play("ting",-9.,.90 if i==0 else 1.15)
		if key == "normal":
			if prev < 132 and f >= 132: g.sfx.play("switch",-3.)
			if prev < 136 and f >= 136: g.sfx.play("door",-6.,.85)
		if f >= 159: finish()
	queue_redraw()
	art.queue_redraw()

func finish():
	if leaving or g.gate_memory != self: return
	leaving = true
	# 땅 그림은 그대로 두고 나머지만 걷히며 스테이지 지도로 이어짐
	g.sfx.set_memory_volume(false)
	g.gate_memory = null
	mouse_filter = MOUSE_FILTER_IGNORE
	g.enter_levels(Rect2(art.global_position + shown.position * art.scale, shown.size * art.scale), self)

func close():
	g.theme_ring.away = false
	g.sfx.set_memory_volume(false)
	g.gate_memory = null
	hide()
	set_process(false)
	queue_free()

func render():
	var q=smoothstep(26.,44.,f)
	var from: Rect2=g.theme_ring.picture(index)
	var pos=(from.position-art.global_position)/art.scale
	var z=lerpf(from.size.x/136./art.scale.x,3.,q)
	var o=pos.lerp(Vector2(36,17),q).round()
	var tick=0 if f<132 else clampi(5+int((f-132)*.32),5,9)
	if key!="normal": tick=floori((f-START)/3.)%24
	if q>=1.:
		ending.frame=64.+.034*f
		ending.scene()
		art.draw_rect(Rect2(0,0,480,270),Color("130e21",.76))
		for i in 25:
			var p=Vector2(22+(i*137)%432,211-fmod(i*61+f*(.14+i%4*.075),210.))
			art.draw_rect(Rect2(p.round(),Vector2(2,2)),Color("ffcc77",.28+.23*sin(i+f*.07)))
	shown = Rect2(o,Vector2(136,64)*z)
	if not leaving: art.draw_texture_rect_region(RING.SHEET,shown,RING.cell(index,tick))
	if q<1.:return
	var dawn=smoothstep(44.,56.,f)
	if key!="normal":
		draw_memory(dawn)
		line(CAPTIONS[key],243,16,smoothstep(45.,53.,f)*(1.-smoothstep(147.,158.,f)))
		return
	var step=smoothstep(121.,133.,f)
	var p=Vector2(132+44*step,166-4*step-12*sin(PI*step))
	var a=smoothstep(46.,63.,f)*(1.-smoothstep(85.,109.,f))
	var spot=Vector2(338,141)
	if a>0:
		for r in [52,43,33]:art.draw_circle(spot-Vector2(0,42),r,Color(1,.68,.18,.077*a))
		art.draw_texture_rect(BODY,Rect2(spot-Vector2(24,94),Vector2(48,96)),false,Color(1,.89,.57,a*.89))
		for i in 14:
			var drift=smoothstep(82.,114.,f)
			var mote=spot+Vector2(sin(4*i+f*.03)*(17+drift*22),-6-i*5-drift*37)
			art.draw_rect(Rect2(mote.round(),Vector2(3,3)),Color("ffe7a2",a*.86))
	art.draw_rect(Rect2(p.x-18,164-5*step,36,5),Color("251324",.58*dawn))
	mate(p,1.35,40 if f>95 and f<113 else 0,dawn)
	var c=smoothstep(45.,53.,f)*(1.-smoothstep(147.,158.,f))
	line("킹은 왕궁을 세 겹의 방벽으로 둘러쌌다.",243,16,c)
	if f>131 and f<155:spark(Vector2(283,69),sin(PI*(f-131.)/24.)*1.45)

func signal_light(at: Vector2):
	for cue in CUES[key]:
		var t = (f-cue+4.)/22.
		if t<=0 or t>=1: continue
		var intensity = sin(PI*pow(t,.66))
		for r in [18,28,40]:
			art.draw_circle(at,r,Color("ffb737",.12*intensity))
		spark(at,2.1*intensity)

func draw_memory(alpha: float):
	match key:
		"pond":
			for i in 12:
				var glint = maxf(0.,sin(f*.095+i*1.8))
				var at = Vector2(224+i*29%124,119+i*13%25)
				art.draw_rect(Rect2(at,Vector2(2+9*glint,2)),Color("ffda91",glint*alpha))
			art.draw_rect(Rect2(139,150,34,5),Color("251324",.5*alpha))
			mate(Vector2(156,153),1.15,40 if f in range(96,102) else 0,alpha)
		"elec":
			art.draw_rect(Rect2(145,156,34,5),Color("251324",.5*alpha))
			mate(Vector2(162,158),1.15,0,alpha)
			signal_light(Vector2(317,33))
		"lava":
			# Stone at the edge of the molten path.
			var rim = PackedVector2Array([Vector2(171,166),Vector2(214,160),Vector2(228,172),Vector2(184,180)])
			for i in [8,4,0]:
				var slab = Transform2D(0.,Vector2(0,i))*rim
				art.draw_colored_polygon(slab,Color(["79606a","50384b","321e35"][i/4],alpha))
			art.draw_rect(Rect2(183,168,31,5),Color("251324",.54*alpha))
			var bow = smoothstep(113.,126.,f)
			mate(Vector2(199,170+3*bow),1.15,40 if bow>.3 else 0,alpha)
			signal_light(Vector2(280,52))
		"mix":
			var step = smoothstep(58.,74.,f)
			var p = Vector2(188+24*step,160-9*step-11*sin(step*PI))
			art.draw_rect(Rect2(p.x-13,158-9*step,26,4),Color("251324",.55*alpha))
			mate(p,.92,0,alpha)
			signal_light(p-Vector2(0,37))
