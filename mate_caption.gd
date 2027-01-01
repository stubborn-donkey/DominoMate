extends RefCounted

const MATE = preload("res://art/title/mate_guide.res")
var message := ""
var started := 0.0
var lines := PackedStringArray()
var width := 0
var max_width := 0
var shade: ImageTexture
var panel: ImageTexture

func _init() -> void:
	var image := Image.create(1,92,false,Image.FORMAT_RGBA8)
	for y in 92:
		image.set_pixel(0,y,Color(.06,.04,.104,.85*smoothstep(0.,98.,y)))
	shade = ImageTexture.create_from_image(image)

func layout(font: Font, limit: int) -> void:
	max_width = limit
	lines.clear()
	var line := ""
	for word in message.split(" ",false):
		var candidate := (line+" "+word).strip_edges()
		if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x > limit and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = candidate
	if not lines.is_empty() and line.length() <= 2 and lines[-1].contains(" "):
		var split_at := lines[-1].rfind(" ")
		var pair := lines[-1].substr(split_at+1)+" "+line
		if font.get_string_size(pair,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x <= limit:
			line = pair
			lines[-1] = lines[-1].left(split_at)
	lines.append(line)
	width = 0
	for row in lines:
		width = maxi(width,ceili(font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x))
	var image := Image.create(width+74,41+22*(lines.size()-1),false,Image.FORMAT_RGBA8)
	for x in image.get_width():
		var fade := smoothstep(0.,28.,x)*(1.-smoothstep(width+26.,width+74.,x))
		image.fill_rect(Rect2i(x,0,1,image.get_height()),Color(.105,.068,.13,.93*fade))
		image.set_pixel(x,0,Color(.87,.66,.34,.86*fade))
	panel = ImageTexture.create_from_image(image)

func draw(game, text: String, cells: Array) -> void:
	var ui: Control = game.overlay
	var font: Font = game.font_bold
	var left := int(game.edge_insets.x)
	var limit := mini(228,int(ui.size.x-game.edge_insets.y)-left-150)
	var now: float = game.clock
	if text != message or max_width != limit:
		message = text
		started = now
		layout(font,limit)
	var elapsed := now-started
	var end := maxf(3500.,1100.+text.length()*105.)
	if elapsed >= end+500.: return
	var base := roundf(game.dock.position.y)
	# Keep the highlighted route visible when the lesson uses the lower rows.
	for cell in cells:
		var point: Vector2 = game.cpos(cell.x,cell.y)
		if point.x < left+width+185 and point.y > base-(112 if point.x < left+150 else panel.get_height()+32):
			base = 108.
			break
	var alpha := smoothstep(0.,375.,elapsed)*(1.-smoothstep(end+150.,end+500.,elapsed))
	var ink := Color(Color.WHITE,alpha)
	ui.draw_texture_rect(shade,Rect2(0,base-92,ui.size.x,92),false,ink)
	var rise := roundf(8*(1.-alpha))
	ui.draw_texture_rect_region(MATE,Rect2(left,base-108+rise,136,108-rise),Rect2(0,0,136,108-rise),ink)
	var opacity := smoothstep(200.,500.,elapsed)*(1.-smoothstep(end,end+280.,elapsed))
	var at := Vector2(left+112,base-panel.get_height()-10+roundf(2*(1.-opacity)))
	ui.draw_texture(panel,at,Color(Color.WHITE,opacity))
	for i in lines.size():
		var pos := at+Vector2(25,27+22*i)
		ui.draw_string(font,pos,lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("faf0ce",opacity))
		if i==0 and text==game.tr("금색 칸에 도미노를 놓아 줘") and TranslationServer.get_locale().begins_with("ko"):
			ui.draw_string(font,pos,text.get_slice(" ",0),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("ffdb74",opacity))
