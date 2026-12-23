# 성문의 기억. 테마 카드에서 시작해 기존 지도 전환으로 끝난다.
extends "res://story_scene.gd"

const MINI = preload("res://art/title/themes.png")
const START := 26
var index := Rules.THEME_ORDER.find("normal")
var leaving := false

func begin(game):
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
		if prev < 52 and f >= 52: g.sfx.play("ting",-13.,.74)
		if prev < 132 and f >= 132: g.sfx.play("switch",-3.)
		if prev < 136 and f >= 136: g.sfx.play("door",-6.,.85)
		if f >= 159: finish()
	queue_redraw()
	art.queue_redraw()

func finish():
	if leaving or g.gate_memory != self: return
	leaving = true
	g.go(func(): g.show_screen("levels"))

func close():
	g.sfx.set_memory_volume(false)
	g.gate_memory = null
	hide()
	set_process(false)
	queue_free()

func render():
	var q=smoothstep(26.,44.,f)
	var pos=(g.theme_art[index].get_global_rect().position+Vector2(4,3)-art.global_position)/art.scale
	var z=lerpf(1./art.scale.x,3.,q)
	var o=pos.lerp(Vector2(36,17),q).round()
	var tick=0 if f<132 else clampi(5+int((f-132)*.32),5,9)
	if q>=1.:
		ending.frame=64.+.034*f
		ending.scene()
		art.draw_rect(Rect2(0,0,480,270),Color("130e21",.76))
		for i in 25:
			var p=Vector2(22+(i*137)%432,211-fmod(i*61+f*(.14+i%4*.075),210.))
			art.draw_rect(Rect2(p.round(),Vector2(2,2)),Color("ffcc77",.28+.23*sin(i+f*.07)))
	art.draw_texture_rect_region(MINI,Rect2(o,Vector2(136,64)*z),Rect2(136*tick,64*index,136,64))
	if q<1.:return
	var dawn=smoothstep(44.,56.,f)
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
	line("아버지는 늘 저 문 앞에서 날 기다리셨어.",243,16,c)
	if f>131 and f<155:spark(Vector2(283,69),sin(PI*(f-131.)/24.)*1.45)
