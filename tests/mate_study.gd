# Godot --resolution 480x270 -s tests/mate_study.gd -- --test-mode
extends SceneTree
const Geo=preload("res://title_geometry.gd")
const ink=Color("18101d")
const cream=Color("faf0ce")
const gold=Color("facb42")
const edge=Color("fff0a0")
const bronze=Color("ba7124")
const blue=Color("3c8cd9")
const sky=Color("9fe0ff")
var g
var path=OS.get_environment("INTRO_DIR")
var views=[]
var icons=[]
var game

func render(kind,small,extra=0,yaw=-.43,style=0):
	var vp=SubViewport.new()
	vp.size=Vector2i(29+extra,27+extra) if small else Vector2i(236,212)
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam=Camera3D.new()
	vp.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.04 if small else 3.09
	cam.position=Vector3(0,3.48 if small else 3,8)
	cam.look_at(Vector3(0,1.8-extra*.019 if small else 1.29,0))
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.59
	cam.environment=env
	var key=DirectionalLight3D.new()
	vp.add_child(key)
	key.rotation_degrees=Vector3(-39,24,0)
	key.light_energy=1.12
	var actor=preload("res://tests/mate_model.gd").new().model(kind,style)
	actor.rotation.y=yaw
	vp.add_child(actor)
	return vp

func _initialize():
	run.call_deferred()

func run():
	assert("--test-mode" in OS.get_cmdline_user_args())
	TranslationServer.set_locale("ko")
	for k in 3:
		views.append(render(k,false,0,0.,3))
		icons.append(render(k,true,8,0.,3))
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var sheet:Image
	for k in 3:
		var icon=icons[k].get_texture().get_image()
		icon.save_png(path+"/icon%d.png"%k)
	var panel=Control.new()
	root.add_child(panel)
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	panel.draw.connect(func():
		panel.draw_rect(Rect2(0,0,480,270),ink)
		var font=preload("res://fonts/GmarketSansTTFBold.ttf")
		for k in [1,2]:
			var x=(k-1)*240
			panel.draw_rect(Rect2(x+2,2,236,266),Color("302939"))
			panel.draw_rect(Rect2(x+2,187,236,81),Color("463b4c"))
			panel.draw_set_transform(Vector2(x+120,232),0,Vector2(1,.18))
			panel.draw_circle(Vector2.ZERO,98,ink)
			panel.draw_set_transform(Vector2.ZERO)
			panel.draw_texture(views[k].get_texture(),Vector2(x+2,36))
			panel.draw_string(font,Vector2(x,24),tr("A   군주" if k==1 else "C   몰락한 군주").substr(4),HORIZONTAL_ALIGNMENT_CENTER,240,14,cream)
	)
	await process_frame
	await RenderingServer.frame_post_draw
	sheet=root.get_texture().get_image()
	sheet.save_png(path+"/native.png")
	sheet.resize(1440,810,Image.INTERPOLATE_NEAREST)
	sheet.save_png(path+"/compare.png")
	panel.hide()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.account.project=""
	game.tele.enabled=false
	game.sfx.mute=true
	game.sfx.music_on=false
	TranslationServer.set_locale("ko")
	if game.logo_layer: game.leave_logo()
	for i in 55: await process_frame
	game.story_seen=true
	game.enter_stage(0)
	if "--dialogue" in OS.get_cmdline_user_args():
		await dialogue()
		return
	for i in 65: await process_frame
	game.overlay.hide()
	var strip=Control.new()
	var layer=CanvasLayer.new()
	layer.layer=120
	root.add_child(layer)
	layer.add_child(strip)
	strip.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var text=game.first_step().text
	var w=ceilf(game.font_bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
	var x=roundf((480-w)*.5+13)
	var angles=[render(2,true,8,0.),render(2,true,8,0.,1),render(2,true,8,0.,3)]
	await process_frame
	await RenderingServer.frame_post_draw
	var portraits=[]
	for j in 3:
		portraits.append(ImageTexture.create_from_image(angles[j].get_texture().get_image().get_region(Rect2i(0,0,37,29))))
	var board=Image.create(300,156,false,Image.FORMAT_RGBA8)
	await process_frame
	await RenderingServer.frame_post_draw
	for k in 3:
		var draw_strip=func():
			var original=game.overlay
			game.overlay=strip
			game.guide_caption(text)
			game.overlay=original
			strip.draw_rect(Rect2(x-34,6,29,27),Color("211729"))
			strip.draw_rect(Rect2(x-46,4,45,30),Color("211729"))
			strip.draw_rect(Rect2(x-45,4,44,1),Color("d79c51"))
			strip.draw_texture(portraits[k],Vector2(x-42,4))
		strip.size=Vector2(480,270)
		strip.draw.connect(draw_strip)
		strip.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		board.blit_rect(frame,Rect2i(82,0,300,52),Vector2i(0,k*52))
		frame.save_png(path+"/size%d.png"%k)
		strip.draw.disconnect(draw_strip)
	board.resize(900,468,Image.INTERPOLATE_NEAREST)
	board.save_png(path+"/sizes.png")
	quit()

func dialogue():
	var portrait=render(2,false,0,0.,3)
	portrait.size=Vector2i(176,166)
	if "--bake-mate" in OS.get_cmdline_user_args():
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var image=portrait.get_texture().get_image().get_region(Rect2i(20,0,136,108))
		assert(ResourceSaver.save(ImageTexture.create_from_image(image),"res://art/title/mate_guide.res")==OK)
		quit()
		return
	for i in 120: await process_frame
	game.overlay.hide()
	var layer=CanvasLayer.new()
	layer.layer=121
	root.add_child(layer)
	var ui=Control.new()
	layer.add_child(ui)
	ui.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var step=game.first_step()
	var target=game.cpos(step.cell.x,step.cell.y).round()
	var font=game.font_bold
	var host=Control.new()
	host.size=Vector2(480,232)
	host.clip_contents=true
	layer.add_child(host)
	var mate=TextureRect.new()
	mate.texture=portrait.get_texture()
	mate.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var shade=Control.new()
	host.add_child(shade)
	shade.draw.connect(func():
		for y in range(140,232):
			shade.draw_rect(Rect2(0,y,480,1),Color(.06,.04,.104,.85*smoothstep(140.,238.,y))))
	host.add_child(mate)
	var caption=Control.new()
	host.add_child(caption)
	var lines=[]
	var arrange=func(message):
		lines.clear()
		var line=""
		for word in message.split(" "):
			var candidate=(line+" "+word).strip_edges()
			if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>228:
				lines.append(line)
				line=word
			else: line=candidate
		if lines.size()>0 and line.length()<=2 and lines[-1].contains(" "):
			var split_at=lines[-1].rfind(" ")
			line=lines[-1].substr(split_at+1)+" "+line
			lines[-1]=lines[-1].left(split_at)
		lines.append(line)
		caption.queue_redraw()
	arrange.call(step.text)
	caption.draw.connect(func():
		var w=26.
		for line in lines:
			w=maxf(w,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+26)
		var offset=(lines.size()-1)*22
		for x in range(-12,int(w)+36):
			var fade=smoothstep(-18.,16.,x)*(1.-smoothstep(w-12,w+36,x))
			caption.draw_rect(Rect2(x,-offset,1,41+offset),Color(.105,.068,.13,.93*fade))
			caption.draw_rect(Rect2(x,-offset,1,1),Color(.87,.66,.34,.86*fade))
		for n in lines.size():
			var pos=Vector2(13,27-offset+n*22)
			caption.draw_string(font,pos,lines[n],HORIZONTAL_ALIGNMENT_LEFT,-1,17,cream)
			var key=step.text.get_slice(" ",0)
			if n==0 and lines[n]==step.text and TranslationServer.get_locale().begins_with("ko"):
				caption.draw_string(font,pos,key,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("ffdb74")))
	for frame in 111:
		if frame==110:
			arrange.call(tr("도미노를 다음 칸 쪽으로 끌어 줘"))
		var amount=smoothstep(3.,12.,float(frame))*(1.-smoothstep(82.,90.,float(frame)))
		mate.position=Vector2(-20,roundf(124+8*(1.-amount)))
		mate.modulate.a=amount
		shade.modulate.a=amount
		var opacity=smoothstep(8.,15.,float(frame))*(1.-smoothstep(77.,84.,float(frame)))
		caption.position=Vector2(124,roundf(181+2*(1.-opacity)))
		caption.modulate.a=opacity
		if frame==110:
			mate.position.y=124
			caption.position.y=181
			for item in [mate,caption,shade]: item.modulate.a=1
		var draw_ui=func():
			var sy=target.y-30+roundf(2*sin(frame*.175))
			for j in 6: ui.draw_rect(Rect2(target.x-7+j,sy+j*2,15-2*j,2),gold)
			for i in [-1,1]:
				for k in [-1,1]:
					var a=target+Vector2(i*23,k*16)
					ui.draw_line(a,a-Vector2(i*9,0),edge,2)
					ui.draw_line(a,a-Vector2(0,k*7),edge,2)
		ui.draw.connect(draw_ui)
		ui.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path+("/long.png" if frame==110 else "/talk%03d.png"%frame))
		ui.draw.disconnect(draw_ui)
	quit()
