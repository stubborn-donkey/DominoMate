# 해금 시 그리드를 다시 만들지 않고 같은 카드에서 잠금 표시만 걷어 낸다.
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
var card: Button
var cover := Control.new()
var sparks := Control.new()
var frame := 0.0

func begin(owner_game, target: String) -> void:
	game = owner_game
	key = target
	var index := Rules.THEME_ORDER.find(key)
	card = game.theme_art[index].get_parent()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	card.z_index = 11
	card.pivot_offset = card.custom_minimum_size * .5
	card.add_child(cover)
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cover.mouse_filter = MOUSE_FILTER_IGNORE
	var locked = game.pix_box(game.STONE_D)
	cover.draw.connect(func():
		cover.draw_style_box(locked, Rect2(Vector2.ZERO, cover.size))
		game.draw_theme(cover, index, false, false, Vector2i.ZERO))
	add_child(sparks)
	sparks.z_index = 2
	sparks.mouse_filter = MOUSE_FILTER_IGNORE
	sparks.draw.connect(draw_sparks)

func finish() -> void:
	game.theme_reveal = null
	game.theme_heading.show()
	card.z_index = 0
	card.rotation = 0
	card.scale = Vector2.ONE
	card.pivot_offset = Vector2.ZERO
	cover.hide()
	cover.queue_free()
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	if game.tr_t0 >= 0 or card.size.x < 1:
		return
	var prev := frame
	frame += delta * 30.
	if frame >= 85:
		finish()
		return
	if prev < 16 and frame >= 16:
		game.sfx.play("knock", -7.)
	if prev < 28 and frame >= 28:
		cover.hide()
		game.sfx.play(SOUNDS[key], -5.)
	for beat in [30,36,43]:
		if prev < beat and frame >= beat:
			game.sfx.play("ting", -7., 1. + (beat-30)*.033)
	game.theme_heading.visible = frame < 29 or frame >= 76
	var lift := smoothstep(9.,21.,frame) * (1.-smoothstep(66.,85.,frame))
	var pulse := sin(PI * clampf((frame-28)/12.,0.,1.))
	card.scale = Vector2.ONE * (1. + .085*lift + .042*pulse)
	card.rotation = .026*sin(frame*1.8) if frame > 15 and frame < 28 else 0.
	cover.queue_redraw()
	queue_redraw()
	sparks.queue_redraw()

func _draw() -> void:
	var shade := smoothstep(9.,21.,frame) * (1.-smoothstep(61.,85.,frame))
	draw_rect(Rect2(Vector2.ZERO,size),Color(.045,.025,.09,.55*shade))

func draw_sparks() -> void:
	var age := (frame-28)/30.
	if age < 0: return
	var center := sparks.get_global_transform().affine_inverse() * (card.get_global_transform() * card.pivot_offset)
	var tint: Color = game.THEME_COL[key]
	if age < .36:
		var glow := tint.lerp(Color.WHITE,.68)
		glow.a = .22*(1.-age/.36)
		sparks.draw_rect(Rect2(center-Vector2(76,51),Vector2(152,102)),glow)
	for i in (56 if key == "mix" else 40):
		var t := age - (i%4)*.06
		if t < 0 or t > 1: continue
		var side := 1 if i%2 else -1
		var p := center + Vector2(side*(35+t*(12+(i*47)%25)),6-t*(124+i*79%95)*(1.-t))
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
