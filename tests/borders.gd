extends "res://tests/two_crowns.gd"

var key=OS.get_environment("BORDER")
var molten=false
var wall=[]

var cloudbank=[]
var bridge=[]
var fissures=[]
var summit=Vector3(2.6,4.1,-9)
var flood
var cascade
var droplets=[]
var torch=OmniLight3D.new()
var length=180

var cold=Color("4985bf")
var rust=Color("a24e31")

func bright():
	var m=bake()
	m.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

var monarch
var shadow
var slabs=[]

var ring
func river(hot):
	var m=MeshInstance3D.new()
	m.mesh=PlaneMesh.new()
	m.mesh.size=Vector2(30,38)
	m.mesh.subdivide_width=105
	m.mesh.subdivide_depth=190
	m.material_override=ShaderMaterial.new()
	m.material_override.shader=preload("res://tests/border_surface.gdshader")
	m.material_override.set_shader_parameter("hot",hot)
	m.material_override.set_shader_parameter("surge",key=="pond")
	root.add_child(m)
	return m

func causeway():
	g.lathe([[0,0],[1,0]],Color("100b17"),20)
	shadow=bright()
	shadow.position=Vector3(0,1.519,-5.9)
	for j in 15:
		box(0,-.44,0,4.1,.86,.97,Slate if j%2 else Ink)
		for side in [-1,1]:
			box(1.95*side,0,0,.09,.08,.94,Gold)
		var slab=bake()
		slab.position=Vector3(0,-1,12-j)
		slabs.append(slab)
	g.lathe([[1,0],[1.08,0]],Color("ffca58"),48)
	ring=bright()
	ring.position=Vector3(0,1.56,-5.9)

func arrival(i):
	var fall=clampf((i-104.)/33.,0,1)
	var age=maxi(i-137,0)
	var quake=sin(age*1.9)*.34*exp(-age*.11)
	monarch.position.y=1.5+4.1*(1.-fall*fall)
	monarch.visible=i>=96
	shadow.visible=i>=96
	shadow.scale=Vector3.ONE*(.15+1.55*smoothstep(96,137,i))
	ring.visible=age>0 and age<7
	ring.scale=Vector3.ONE*(1.+age*.45)
	ring.position.y=1.56-age*.036
	for j in slabs.size():
		var a=clampf((i-j*4.-4)/21.,0.,1.)
		slabs[j].position.y=-1.25+1.43*a+.24*sin(a*PI)
	flood.position.y=.67-.67*smoothstep(12,106,i)
	if i<96:
		var t=smoothstep(0,107,i)
		cam.position=Vector3(1.26-t*1.4,1.42+.51*t,15.-13*t)
		cam.look_at(Vector3(0,.44+t,-2.1+11*(1-t)))
	elif i<167:
		var t=smoothstep(96,166,i)
		cam.fov=43+12*smoothstep(137,149,i)
		cam.position=Vector3(-2.2+t,2.55+quake,-1.1-t*.62)
		cam.look_at(Vector3(0,2.54-.67*t+quake*.3,-5.9))
	else:
		var t=smoothstep(167,234,i)
		cam.position=Vector3(1.5-1.38*t,1.24+4.96*t,1.84-3.86*t)
		cam.look_at(Vector3(0,4.41+1.97*t,-5.9))
	torch.position=Vector3(0,1.86,-3.7)
	torch.light_energy=3+31*exp(-age*.12) if i>=137 else 3

func ridge():
	# Broad shelves on either side of the pass.
	for layer in 3:
		var last=Vector3.ZERO
		for j in range(-28,29):
			var x=j*.82
			var h=3.3+layer*.56+1.04*cos((x-2.6+layer*6)*.39)+.14*sin(x*1.3)+randf_range(-.065,.065)
			var top=Vector3(x,h,-9.-layer*5+randf_range(-.19,.19))
			if layer==0 and j==3: summit=top
			if j>-28:
				var a=Vector3(last.x,-1,last.z+4.)
				var b=Vector3(top.x,-1,top.z+4.)
				var tone=Color("38364e").lightened(.09*layer+.025*(j%3))
				g.quad(last,a,b,top,tone)
				g.quad(last,last.lerp(a,.075),top.lerp(b,.075),top,Color("88849b"))
			last=top
	if not molten:
		for j in 24:
			var z=10-j*.72
			var y=.24+maxf(0,j-8)*.19
			var x=1.14*sin(j*.32)+.07*j
			for k in [-1,0,1]:
				box(x+k*.99,y*.5,z,.96,y,.695,Color("a7a3ad") if (j+k)%2 else Color("898599"))
			for s in [-1,1]:
				box(x+s*1.64,y*.5,z,.24,y+.21,.71,Slate)
				if j%5==0:
					box(x+s*1.64,y+.34,z,.39,.79,.4,Ink)
					box(x+s*1.64,y+.75,z,.45,.09,.45,Gold)
				box(x+s*3.31,y*.48-.32,z,2.9,y+randf_range(.1,.69),.76,Color("3b3c52"))
	bake()
	for layer in 3:
		var bank=MeshInstance3D.new()
		bank.mesh=QuadMesh.new()
		bank.mesh.size=Vector2(56,10)
		bank.position=Vector3(0,9.3+layer*.6,-18+layer*6)
		bank.material_override=ShaderMaterial.new()
		bank.material_override.shader=preload("res://tests/storm_bank.gdshader")
		bank.material_override.set_shader_parameter("layer",float(layer))
		root.add_child(bank)
		cloudbank.append(bank)
	if molten: palace_road()

func palace_road():
	for side in [-1,1]:
		for j in 19:
			var h=.88+.41*sin(j*2.4+side)
			box(side*(5.85+.51*sin(j)),h*.5-1.,j-6,5.2,h,1.04,Slate)
			box(side*(7.26+.36*cos(j)),h-.67,j-6,4.7,h,1.04,Ink)
	for j in range(-3,4):
		var x=j*1.31
		var h=[4.,5.6,4.6,7.,4.6,5.6,4.][j+3]
		box(x,h*.5,-6,1.37,h,1.8,Ink)
		box(x,h-.15,-6,1.54,.16,2.,Gold)
		for s in [-1,1]:
			box(x+s*.48,h+.24,-6,.33,.56,1.78,Slate)
			box(x+s*.29,h-1.2,-5.08,.13,.66,.08,Gold)
	box(0,1.4,-5.,1.6,3.,.28,Wine)
	box(0,4.45,-5.,.21,1.74,.19,Gold)
	box(0,4.71,-5.,1.05,.22,.19,Gold)
	bake()
	for j in 16:
		var z=-4.5+j*.9
		for k in [-1,0,1]:
			box(0,0,0,1.32,.62,.89,Slate if (j+k)%2 else Color("79758a"))
			if k!=0: box(k*.56,.41,0,.19,.26,.9,Ink)
			var stone=bake()
			stone.position=Vector3(k*1.34,.52,z)
			bridge.append([stone,stone.position,58+j*2+randf_range(0,7)])
		for k in [-1,1]:
			box(0,0,0,.059,.05,.96,Color("ff5225"))
			var crack=bright()
			crack.position=Vector3(.67*k,.84,z)
			fissures.append([crack,j])

func thunder():
	var age=frame-(121 if key=="elec" else 65)
	if age<0 or age>8: return
	var fade=[1.,.79,.26,.08,.55,.31,.17,.08,.03][age]
	var hit=cam.unproject_position(summit).round()
	var prev=hit
	for offset in [Vector2(4,-12),Vector2(3,-18),Vector2(16,-34),Vector2(11,-39),Vector2(24,-54),Vector2(30,-73),Vector2(26,-80),Vector2(46,-110),Vector2(53,-165)]:
		var tip=hit+offset
		fx.draw_line(prev,tip,Color("92abff",.21*fade),6)
		fx.draw_line(prev,tip,Color("ecfaff",fade),1.6)
		if offset.y==-54:
			fx.draw_polyline(PackedVector2Array([tip,tip+Vector2(-15,6),tip+Vector2(-19,16),tip+Vector2(-36,29)]),Color("b8dfff",fade*.79),1)
		prev=tip
	fx.draw_rect(Rect2(0,0,480,270),Color(.69,.86,1,.23*fade))

func keep():
	for s in [-1,1]:
		for j in 5:
			var x=s*(4.9+2.5*j)
			var h=[10,6,8,12,7][j]
			box(x,h/2.,-9,2.45,h,4,Slate)
			for n in [-1,1]:
				box(x+n*.81,h+.5,-8,.71,1.15,3,Ink)
			for y in [h-1,h-1.32]: box(x,y,-9,2.6,.17,4.34,Gold)
			box(x,h-3.5,-6.93,1.3,4,.22,Wine)
			box(x,h-3.2,-6.78,.18,1.72,.12,Gold)
			box(x,h-2.9,-6.78,.91,.19,.12,Gold)
	g.arch(0,-9,3.96,4.3)
	for i in 8:
		box(0,i*.21-.14,-4.2-i*.4,8.1,.28,4,Slate)
		box(0,i*.21,-2.26-i*.4,3.3,.06,.45,Wine)
	bake()
	for j in range(-9,10):
		box(j*.56,4,-13,.54,10,.25,Color("fbaf4f") if j%2 else Color("d06030"))
	bright()
	g.plinth()
	g.pose.origin.y=1.48
	g.shaft()
	g.pose.origin.y=4.72
	g.lathe([[.67,0],[1.09,.75],[1.09,.9],[0,.9]],Gold)
	box(0,1.52,0,.28,1.43,.3,Ink)
	box(0,1.76,0,1.08,.3,.3,Ink)
	var king=bake()
	monarch=king
	king.position=Vector3(0,1.5,-5.9)
	king.scale=Vector3.ONE*.82

func run():
	if not "--test-mode" in OS.get_cmdline_user_args(): quit(1); return
	seed(442)
	TranslationServer.set_locale("ko")
	root.size=Vector2i(480,270)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(cam)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("322844")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9a91ac")
	env.ambient_light_energy=.94
	cam.environment=env
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-37,30,0)
	sun.light_color=Color("ffdb94")
	root.add_child(torch)
	torch.omni_range=14
	torch.light_energy=6
	torch.position=Vector3(0,2,4)
	molten=key in ["lava","mix"]
	torch.light_color=Color("ff6b21") if molten else Color("77d6ff")
	for j in range(-8,9):
		for k in range(-8,13):
			box(j*1.19,-1.62 if key=="lava" else -.32,k*1.19,1.15,.59,1.15,Slate if (j+k)%2 else Ink)
	for s in [-1,1]:
		for j in 52:
			if key in ["elec","lava"]: continue
			var x=randf_range(3.8,12)
			var h=randf_range(1,6) if x>6 else randf_range(.4,2)
			box(x*s,h*.45,randf_range(-10,15),1.3,h,1.24,Slate if j%3 else Ink)
		for j in 7:
			if key in ["elec","lava"]: continue
			box(2.62*s,.54,j*2.5-2,.54,1.2,.54,Slate)
			box(2.62*s,1.16,j*2.5-2,.64,.14,.64,Gold)
	bake()
	if key=="pond":
		for j in range(-5,6):
			for n in 6:
				box(0,0,0,1.36,.85,1,Slate if (j+n)%2 else Ink)
				if n in [1,4]: box(0,.19,.5,1.35,.14,.1,Gold)
				var brick=bake()
				brick.position=Vector3(j*1.4,.43+n*.87,-2)
				wall.append([brick,brick.position,randf_range(.5,1.5)])
		for s in [-1,1]:
			box(s*3.9,3,-1.6,1,6.4,1.9,Ink)
			box(s*3.9,5.8,-1.6,1.4,.43,2.2,Gold)
		bake()
		for j in range(-14,15):
			box(j*.32,1.62,-3.6+randf()*.6,.38,3.25+randf()*.3,.68,[cold,Color("67cbe2"),Color("3260aa")][j%3])
		cascade=bright()
	elif key=="mix":
		length=240
		keep()
		causeway()
	else: ridge()

	flood=river(molten)
	flood.material_override.set_shader_parameter("slow_flow",key=="lava")
	for j in 85:
		box(0,0,0,.052,.08,.054,Gold if molten else Color("b2f4ff"))
		droplets.append(bright())
	root.add_child(fx)
	fx.draw.connect(draw)
	var ink=ColorRect.new()
	ink.size=Vector2(480,270)
	ink.material=ShaderMaterial.new()
	ink.material.shader=preload("res://title_palette.gdshader")
	root.add_child(ink)
	for i in length:
		frame=i
		flood.material_override.set_shader_parameter("tick",i/30.)
		if "--draft" in OS.get_cmdline_user_args() and i not in [32,76,94,145]: continue
		var q=smoothstep(0,length-1,i)
		if key in ["elec","lava"]:
			var strike=i-(121 if key=="elec" else 65)
			for k in 3:
				cloudbank[k].position.x=i*(.002+.003*k)
				var pulse=exp(-absf(strike+3)*.19) if not molten else 0.
				cloudbank[k].material_override.set_shader_parameter("pulse",pulse)
				cloudbank[k].material_override.set_shader_parameter("heat",smoothstep(62,152,i) if molten else 0.)
			if molten:
				for pair in fissures: pair[0].visible=i>=32+pair[1]*2 and i<58+pair[1]*2
				for row in bridge:
					if row[1].z < -2 or row[1].z>5: continue
					var fall=clampf((i-row[2])*.033,0,1)
					row[0].position=row[1]+Vector3(row[1].x*.21*fall,-4*fall*fall,0)
					row[0].rotation.z=fall*(row[1].x+.4)
			env.ambient_light_energy=1.12-.36*smoothstep(24,118,i)
			env.background_color=Color("68648b").lerp(Color("742e37"),q if molten else 0.)
			sun.light_energy=.94+(3.5*exp(-strike*.16) if strike>=0 and not molten else 0.)
		cam.fov=50
		if key=="pond":
			cam.position=Vector3(-1.2+q*2,1.1+q*2.3,6+q*7)
			cam.look_at(Vector3(0,2.5-q,-2+q*6))
			for row in wall:
				var p=row[1]
				var t=maxf(0,(i-37-abs(p.x)*6-row[2]*8)/30.)
				if abs(p.x)<3.6:
					row[0].position=p+Vector3(p.x*.7*t,3*t-5*t*t,4*t*row[2])
					row[0].rotation=Vector3(t*row[2],p.x*t,1.1*t)
			cascade.position.y=-2.37*smoothstep(55,145,i)+.06*sin(i*.34)
			flood.position.y=-.62+1.84*smoothstep(32,82,i)
		elif key=="elec":
			var lift=smoothstep(31,130,i)
			cam.fov=51.-5.*q
			flood.position.y=1.76-1.63*smoothstep(6,81,i)
			cam.position=Vector3(.54+.51*sin(q*PI),3.25+.72*lift+1.34*q,10-4.8*q)
			cam.look_at(Vector3(.6, .15+3.69*lift,5.7-14*lift-1.7*q))
		elif key=="lava":
			cam.position=Vector3(-.34+.46*q,3.8+1.17*q,10.9-1.21*q)
			cam.look_at(Vector3(0,2.98-.92*smoothstep(46,142,i),-4+4*q))

			torch.light_energy=1+10*smoothstep(72,153,i)
			flood.position.y=-1.06+1.61*smoothstep(67,163,i)
		else:
			arrival(i)
		for j in droplets.size():
			var drop=droplets[j]
			var a=fposmod(i+j*7,42)/42.
			var z=sin(2.13*j)*2.8
			var y=flood.position.y+4*a*(1.-a)*(.24+.12*(j%12))
			if key=="pond":
				z=(i/30.-1.55)*5.7-3.4+z*.61
				y+=1.04
			if key=="lava":
				var drift=fposmod(i*.006+j*.317,1.)
				y=flood.position.y+drift*(1.5+.32*(j%5))
				drop.scale=Vector3.ONE*.68*sin(PI*drift)
			if key=="mix":
				var burst=(i-137)/30.
				z=-5.9+burst*4*sin(j*2.6)
				y=1.5+burst*(3+j%8)-10*burst*burst
			drop.position=Vector3(sin(17.39*j)*3.4,y,z)
			drop.visible=(key=="pond" and i>53 and i<118) or (key=="lava" and i>88 and j%7==0) or (key=="mix" and i>=137 and i<168)
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%i)
	quit()

func draw():
	if key=="mix" and frame>=137:
		fx.draw_rect(Rect2(0,0,480,270),Color(1,.79,.35,.76*exp(-(frame-137)*.37)))
		for j in 42:
			var t=frame-137
			var p=Vector2(240+sin(j*3.2)*(40+5*t),183-t*(j%7+1)+.14*t*t)
			if t<30: fx.draw_rect(Rect2(p,Vector2(2,3)),Color(1,.83,.46,1.-t/30.))
	if key=="elec": thunder()
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	var line={"pond":tr("성문이 무너지자 물이 밀려들었다."),"elec":tr("물에 잠겼던 돌길은 능선까지 이어졌다."),"lava":tr("체스킹은 마지막 길마저 끊어 버렸다."),"mix":tr("마지막 방벽 너머, 체스킹이 기다리고 있었다.")}
	if key=="lava": subtitle(tr("왕궁이 눈앞에 보였다."),8,66)
	subtitle(line[key],length-111,length-13)
	fx.draw_rect(Rect2(0,0,480,270),Color(Color.BLACK,1.-smoothstep(0,10,frame)+smoothstep(length-14,length-1,frame)))
