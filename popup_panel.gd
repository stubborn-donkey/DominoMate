extends "res://domino_icon.gd"

const Frame = preload("res://menu_art.gd")
var heading: String
var lines: PackedStringArray
var icons: Array[Texture2D] = []
var light_icons: Array[int] = []
var buttons: Array[Button] = []

func setup(game, caption: String, body: String, actions: Array, symbols: Array):
	font = game.font_bold
	heading = caption
	lines = tr(body).split("\n",false)
	for key in symbols:
		if key in ["reset","king"]: light_icons.append(icons.size())
		icons.append(game.icon_big(key))
	var rows := lines.size()
	var width := 316 if rows >= 3 else 292
	var height := 102 + (rows * 29 + 10 if rows else 0)
	custom_minimum_size = Vector2(width,height)
	var bw := (width-24-actions.size()*8)/actions.size() if actions.size()>1 else 148
	for i in actions.size():
		var button: Button = game.menu_btn(actions[i][0], i>0, actions[i][1],self)
		button.position = Vector2((width-bw)/2 if actions.size()==1 else 16+i*(bw+8), height-53)
		button.size = Vector2(bw,38)
		buttons.append(button)

func _draw():
	Frame.frame(self)
	var mid := int(size.x/2)
	txt(mid,26,heading,"ffe6ae",14)
	if lines.is_empty(): return
	bevel(15,43,size.x-30,lines.size()*29+5,"261b28",3)
	for i in lines.size():
		var y := 60+i*29
		if i: box(24,y-15,size.x-48,1,"4c3137")
		if i<icons.size():
			var icon := icons[i]
			if i in light_icons: bevel(25,y-11,22,22,"c7aa87",3)
			draw_texture(icon,Vector2(36-floori(icon.get_width()*.5),y-floori(icon.get_height()*.5)))
			draw_string(font,Vector2(56,y+5),tr(lines[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0cd"))
		else:
			txt(mid,y+5,lines[i],"fff0cd",12)
