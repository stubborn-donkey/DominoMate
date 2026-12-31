# 해금 연출: 회전판이 새 땅으로 한 칸 돌아간 뒤, 그 땅의 잠금을 걷어 낸다.
extends Control

const SOUNDS := {normal = "door", pond = "water", elec = "elec", lava = "fire", mix = "door"}
const COLORS := {
	normal = ["ffda70", "fff2af", "fffacc", "ffa344"],
	pond = ["ffda70", "6eeaff", "fffacc", "3baaff"],
	elec = ["fff693", "e4fcff", "ffbf21", "8bdaff"],
	lava = ["ff8c24", "ffe16e", "ff5133", "ffd090"],
	mix = ["ffcf41", "fffcc2", "fff3a3", "ff9673"]
}
var game
var key: String
var ring
var sparks := Control.new()
var frame := 0.0

func begin(owner_game, target: String) -> void:
	game = owner_game
	key = target
	ring = game.theme_ring
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	ring.veil = key
	ring.approach(Rules.THEME_ORDER.find(key))
	add_child(sparks)
	sparks.z_index = 2
	sparks.mouse_filter = MOUSE_FILTER_IGNORE
	sparks.draw.connect(draw_sparks)

func finish() -> void:
	game.theme_reveal = null
	game.theme_heading.show()
	ring.veil = ""
	ring.shade = 0.
	ring.boost = 1.
	ring.tilt = 0.
	ring.turn = ring.goal
	ring.update_plate()
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	if game.tr_t0 >= 0 or not ring.settled():
		return
	var prev := frame
	frame += delta * 30.
	if frame >= 85:
		finish()
		return
	if prev < 16 and frame >= 16:
		game.sfx.play("knock", -7.)
	if prev < 28 and frame >= 28:
		ring.veil = ""
		ring.update_plate()
		game.sfx.play(SOUNDS[key], -5.)
	for beat in [30,36,43]:
		if prev < beat and frame >= beat:
			game.sfx.play("ting", -7., 1. + (beat-30)*.033)
	game.theme_heading.visible = frame < 29 or frame >= 76
	var lift := smoothstep(9.,21.,frame) * (1.-smoothstep(66.,85.,frame))
	var pulse := sin(PI * clampf((frame-28)/12.,0.,1.))
	ring.shade = smoothstep(9.,21.,frame) * (1.-smoothstep(61.,85.,frame))
	ring.boost = 1. + .05*lift + .042*pulse
	ring.tilt = .026*sin(frame*1.8) if frame > 15 and frame < 28 else 0.
	ring.queue_redraw()
	sparks.queue_redraw()

func draw_sparks() -> void:
	var age := (frame-28)/30.
	if age < 0: return
	var center: Vector2 = sparks.get_global_transform().affine_inverse() * (ring.get_global_transform() * ring.picture(ring.front()).get_center())
	var tint: Color = game.THEME_COL[key]
	if age < .36:
		var glow := tint.lerp(Color.WHITE,.68)
		glow.a = .22*(1.-age/.36)
		sparks.draw_rect(Rect2(center-Vector2(136,64),Vector2(272,128)),glow)
	for i in (56 if key == "mix" else 40):
		var t := age - (i%4)*.06
		if t < 0 or t > 1: continue
		var side := 1 if i%2 else -1
		var p: Vector2 = center + Vector2(side*(70+t*(24+(i*47)%50)),6-t*(124+i*79%95)*(1.-t))
		var col := Color(COLORS[key][i%4],1.-smoothstep(.45,.98,t))
		if key == "lava":
			p.y = center.y + 12 - t*(40+i%7*5)
			p.x += sin(t*12+i)*4
		if key == "elec" and i%4 < 2:
			var bend := Vector2(side*4,-4)
			sparks.draw_polyline(PackedVector2Array([p.round(),(p+bend).round(),(p+bend*.5+Vector2.UP*5).round(),(p+bend*2+Vector2.UP*4).round()]),col,1.)
		else:
			sparks.draw_rect(Rect2(p.round(),Vector2(2+i%2,2+i%4)),col)
			if i%5 == 1 or (key == "normal" and i%3 == 0):
				sparks.draw_rect(Rect2(p.round()+Vector2(-2,1),Vector2(7,1)),col)
	if frame < 76:
		var alpha := smoothstep(29.,39.,frame)*(1.-smoothstep(64.,76.,frame))
		var caption := tr("%s 개방") % tr(Rules.TNAME[key])
		var width := maxf(122,game.font_bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+20)
		var badge := 34 if key == "mix" else 0
		width += badge
		var pos := Vector2(roundf((size.x-width)*.5),10)
		sparks.draw_rect(Rect2(pos,Vector2(width,32)),Color("21182a",alpha))
		for y in [0,31]:
			sparks.draw_rect(Rect2(pos+Vector2(2,y),Vector2(width-4,1)),Color("e5ae53",alpha))
		sparks.draw_string(game.font_bold,pos+Vector2(badge,22),caption,HORIZONTAL_ALIGNMENT_CENTER,width-badge,18,Color("fff2bb",alpha))
		if key == "mix":
			var crown: Texture2D = game.charm("crown",2)
			var at := pos + Vector2(24,18-2*alpha) - crown.get_size()*.5
			sparks.draw_texture(crown,at.round(),Color(1,1,1,alpha))
