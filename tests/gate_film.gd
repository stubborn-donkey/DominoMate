extends "res://tests/two_crowns.gd"

func run():
	if "--test-mode" not in OS.get_cmdline_user_args():
		quit(1)
		return
	TranslationServer.set_locale("ko")
	root.size=Vector2i(480,270)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(cam)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Ink
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9285ae")
	env.ambient_light_energy=.83
	cam.environment=env
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-34,24,0)
	sun.light_color=Color("ffc684")
	sun.light_energy=1.65
	hall()
	var fire=OmniLight3D.new()
	root.add_child(fire)
	fire.position=Vector3(-1,5,15)
	fire.light_color=Color("ffb759")
	fire.omni_range=10
	fire.light_energy=6
	g.plinth()
	g.pose.origin.y=1.48
	g.shaft()
	g.pose.origin.y=4.72
	g.lathe([[.67,0],[1.09,.75],[1.09,.9],[0,.9]],Gold)
	box(0,1.52,0,.28,1.43,.3,Ink)
	box(0,1.76,0,1.08,.3,.3,Ink)
	var king=bake()
	king.position=Vector3(0,.08,3)
	king.scale=Vector3.ONE*.74
	var iron=Color("51465a")
	for s in [-1,1]:
		var door=doors[0 if s<0 else 1]
		door.mesh=null
		for j in 7:
			box(-s*(.25+j*.50),4.5,.24,.495,9,.27,Color("422437") if j%2 else Color("522c39"))
		for x in [.19,3.27]:
			box(-s*x,4.4,.34,.35,8.8,.21,iron)
			box(-s*x,4.4,.46,.066,8.8,.05,Gold)
		for y in [.47,2.05,5.52,7.25]:
			box(-s*1.75,y,.41,3.49,.45,.24,iron)
			box(-s*1.75,y+.20,.55,3.48,.06,.04,Gold)
			for x in [.24,.82,1.75,2.68,3.23]:
				box(-s*x,y,.57,.14,.14,.12,Gold)
		# Two halves of the king's seal meet on impact.
		for j in range(-11,12):
			var w=(12-abs(j))*.145
			box(-s*(3.5-w*.5),3.76+j*.138,.51,w,.14,.13,Gold if abs(j)>9 else iron)
			if w>.32: box(-s*(3.5-(w-.28)*.5),3.76+j*.138,.60,w-.28,.14,.09,Ink)
		var armor=bake()
		armor.reparent(door,false)
		box(-s*3.39,3.76,.70,.20,1.85,.15,Gold)
		box(-s*3.13,4.02,.70,.73,.24,.15,Gold)
		var emblem=bake()
		emblem.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		emblem.reparent(door,false)
	g.arch(0,11.34,3.5,4.86)
	box(0,8.85,11.43,1.02,1.61,.42,Slate)
	box(0,8.8,11.71,.17,1.06,.15,Gold)
	box(0,8.94,11.71,.62,.17,.15,Gold)
	for s in [-1,1]:
		for j in 5:
			box(s*4.02,.5+j,11.05,1.02,.955,.98,Slate if j%2 else iron)
		for y in [.42,4.8]:
			box(s*4.02,y,11.14,1.42,.76,1.48,iron)
			box(s*4.02,y+.28,11.14,1.48,.10,1.56,Gold)
		for j in 3:
			box(s*5.59,2.5+j*.19,11.09,1.7,.08,.12,Gold)

		for j in 10:
			for k in 3:
				box(s*(4.76+k*2.43),j+.5,10.43,2.39,.96,.25,Slate if (j+k)%2 else Color("383045"))
		for x in [3.86,6.88]:
			box(s*x,5,10.76,.66,10,.78,Slate)
			for y in [.36,.96,5.9,7.2]:
				box(s*x,y,10.76,.84,.18,.91,Gold)
		box(s*5.36,5.1,10.65,1.68,6,.16,Wine)
		for x in [4.62,6.1]: box(s*x,5.1,10.75,.05,6,.06,Gold)
		for y in [2.2,2.46,6.4]: box(s*5.36,y,10.75,1.68,.075,.06,Gold)
		box(s*5.36,4.35,10.76,.26,1.94,.1,Gold)
		box(s*5.36,4.69,10.76,1.23,.28,.1,Gold)
	bake()
	root.add_child(fx)
	fx.draw.connect(draw)
	var ink=ColorRect.new()
	ink.size=Vector2(480,270)
	ink.material=ShaderMaterial.new()
	ink.material.shader=preload("res://title_palette.gdshader")
	root.add_child(ink)
	for i in 150:
		frame=i
		fire.light_energy=8.0+1.6*sin(i*.09)+4.0*exp(-abs(i-107)*.2)
		if "--draft" in OS.get_cmdline_user_args() and i not in [16,65,95,120]: continue
		var t=smoothstep(12,113,i)
		var hit=maxf(0,i-107)
		var shake=sin(hit*2.9)*.19*exp(-hit*.24)
		cam.fov=47+7*t
		cam.position=Vector3(.42*(1-t),4.75-4.09*t+shake,6.35+18.9*t)
		cam.look_at(Vector3(0,4.66-1.42*t+1.55*smoothstep(79,120,i),3+6*t))
		king.rotation.y=.32*smoothstep(9,38,i)
		var angle=1.38*(1.-pow(clampf((i-62.)/45.,0,1),2))
		doors[0].rotation.y=angle
		doors[1].rotation.y=-angle
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%i)

	quit()
func draw():
	for j in 74:
		var k=frame-107
		var p=Vector2(240+sin(j*14.)*k*5,215-abs(sin(j*83.))*k*5+.22*k*k)
		if k>0: fx.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(1,.77,.46,.86*(1.-smoothstep(1,20,k))))
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	subtitle(tr("체스킹  「성문을 닫아라.」"),36,102)
	fx.draw_rect(Rect2(0,0,480,270),Color(Color.BLACK,1.-smoothstep(0,9,frame)+smoothstep(128,149,frame)))
