# godot --resolution 480x270 --fixed-fps 30 -s tests/two_crowns.gd -- --test-mode
extends SceneTree
const Geo=preload("res://title_geometry.gd")
const Gold=Color("f8ad46")
const Wine=Color("822333")
const Slate=Color("484256")
const Ink=Color("1b1427")
var g=Geo.new()
var cam=Camera3D.new()
var fx=Control.new()
var backdrop
var doors=[]
var frame=0
var peace=false
var font=preload("res://fonts/GmarketSansTTFBold.ttf")

func box(x,y,z,w,h,d,c):
	g.box(Vector3(x,y,z),Vector3(w,h,d),c)

func bake():
	var obj=MeshInstance3D.new()
	obj.mesh=g.finish()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	obj.material_override=mat
	root.add_child(obj)
	g=Geo.new()
	return obj

func hall():
	for x in range(-8,8):
		for z in range(-10,13):
			box(x*1.5+.75,-.12,z*1.5,1.48,.24,1.48,Slate if (x+z)%2 else Color("716780"))
	box(0,.02,2,4,.04,20,Wine)
	for i in 17:
		box(0,i*.24,-6-i*.32,10,.27,8,Slate)
		box(0,i*.24+.106,-1.98-i*.32,10,.04,.04,Gold)
		box(0,i*.24+.156,-2.15-i*.32,4,.04,.35,Wine)
	for s in [-1,1]:
		box(s*1.89,.05,2,.06,.02,20,Gold)
		for z in range(-12,14,4):
			g.pose.origin=Vector3(s*5.8,0,z)
			g.lathe([[1,0],[1,.44],[.84,.52,Gold],[.78,1.3],[.69,1.4,Gold],[.61,9],[1,10,Gold]],Slate,12)
			g.pose=Transform3D.IDENTITY
			box(s*5.8,6,z+.78,1.25,6,.08,Wine)
			for y in [3.15,3.34,7]:
				box(s*5.8,y,z+.84,1.28,.058,.05,Gold)
		box(s*8,5,10,9,14,.7,Ink)
		box(s*3.63,5,10,.23,12,1,Gold)
	bake()
	g.arch(0,-11,5.1,6.75)
	for x in range(-8,9):
		box(x*.65,5,-13,.52,11,.25,Color("ffbf69") if abs(x)<7 else Slate)
	backdrop=bake()
	for s in [-1,1]:
		box(-s*1.75,5,0,3.46,10,.4,Ink)
		for x in [.13,.35,3.1,3.38]:
			box(-s*x,5,.23,.09,10,.12,Gold)
		for y in [.45,2.4,5,8]:
			box(-s*1.75,y,.24,3.45,.11,.14,Gold)
			for x in [.6,1.8,2.94]:
				box(-s*x,y,.33,.19,.19,.14,Gold)
		for j in range(-6,7):
			box(-s*1.75,3.7+j*.14,.26,.16+(6-abs(j))*.25,.15,.12,Gold if abs(j)>4 else Wine)
		var door=bake()
		door.position=Vector3(s*3.5,0,10)
		doors.append(door)

func _initialize():
	run.call_deferred()

func run():
	TranslationServer.set_locale("ko")
	root.size=Vector2i(480,270)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(cam)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Ink
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9285ae")
	env.ambient_light_energy=.46
	cam.environment=env
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-33,145,0)
	sun.light_color=Color("ffcb83")
	sun.light_energy=1.65
	sun.shadow_enabled=false
	for p in [Vector3(0,3,9),Vector3(0,6,-11),Vector3(-3,5,2)]:
		var light=OmniLight3D.new()
		root.add_child(light)
		light.position=p
		light.omni_range=9
		light.light_color=Color("ffad49")
		light.light_energy=6
	hall()
	g.plinth()
	g.pose.origin.y=1.48
	g.shaft()
	g.pose.origin.y=4.72
	g.lathe([[.67,0],[1.09,.75],[1.09,.9],[0,.9]],Gold)
	box(0,1.52,0,.28,1.43,.3,Ink)
	box(0,1.76,0,1.08,.3,.3,Ink)
	var king=bake()
	king.scale=Vector3.ONE*.69
	var body=Node3D.new()
	root.add_child(body)
	var mate=preload("res://tests/mate_model.gd").new().model(1,3)
	root.add_child(mate)
	mate.rotation=Vector3.ZERO
	mate.scale=Vector3.ONE*1.18
	mate.position=Vector3(-1.92,4.56,-8.93)
	var screen=throne(-1)
	var right=throne(1)
	var royal=king.duplicate()
	root.add_child(royal)
	royal.position=Vector3(1.92,4.56,-8.93)
	royal.scale=Vector3.ONE*.48
	var silhouette=StandardMaterial3D.new()
	silhouette.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	silhouette.albedo_color=Color("392e4e")
	silhouette.cull_mode=BaseMaterial3D.CULL_DISABLED
	var lit=king.material_override
	box(0,.065,2,3.65,.014,20,Wine)
	var pool=bake()
	var silk=ShaderMaterial.new()
	silk.shader=Shader.new()
	silk.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec2 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	float x=abs(pos.x);
	float light=1.-smoothstep(1.,9.,abs(pos.y-.5));
	float border=step(1.63,x)*step(x,1.69)+step(1.77,x);
	float stitch=step(abs(x-1.5)+abs(mod(pos.y,.62)-.31),.09);
	vec3 dye=mix(vec3(.25,.06,.17),vec3(.57,.12,.27),light*(1.-.42*smoothstep(1.1,1.65,x)));
	vec3 thread=vec3(.94,.62,.27)*(.55+.4*light);
	float shadow=smoothstep(1.,1.45,length(pos*vec2(.96,.76)));
	ALBEDO=mix(dye,thread,border+stitch)*(.42+.58*shadow);
}
"""
	pool.material_override=silk
	root.add_child(fx)
	fx.draw.connect(draw)
	var ink=ColorRect.new()
	ink.size=Vector2(480,270)
	ink.material=ShaderMaterial.new()
	ink.material.shader=preload("res://title_palette.gdshader")
	root.add_child(ink)
	if "--ending" in OS.get_cmdline_user_args():
		king.hide()
		royal.hide()
		mate.rotation.y=PI
		await dawn(right,sun,env,mate,screen)
		quit()
		return
	if "--panels" in OS.get_cmdline_user_args():
		await panels(king,mate,body,screen,pool,sun,env)
		quit()
		return
	if "--defeat" in OS.get_cmdline_user_args():
		royal.hide()
		restore(screen,0.)

		king.hide()
		pool.hide()
		await defeat(body,mate,sun,env)
		quit()
		return
	if "--revolt" in OS.get_cmdline_user_args():
		pool.hide()
		body.hide()
		doors[0].rotation.y=-1.38
		doors[1].rotation.y=1.38
		royal.hide()
		mate.rotation.y=PI
		await revolt(king,sun)
		quit()
		return
	# Rear dolly through the doors. The tall backs are behind the lens.
	backdrop.hide()
	for seat in [screen,right]:
		for j in [1,2,6]: seat.get_child(j).hide()
	for door in doors:
		door.position.z=-14
		door.position.y=2
	for side in [-1,1]:
		for j in 5:
			if j in [1,3]: continue
			var guard=Pieces.build(["pawn","iron","pawn"][j/2],"")
			root.add_child(guard)
			guard.position=Vector3(side*3.25,0,j*1.85)
			guard.scale=Vector3.ONE*1.96
	king.hide()
	g.pose.origin.y=4.72
	box(0,1.52,-.151,.29,1.43,.025,Gold)
	box(0,1.76,-.152,1.08,.31,.025,Gold)
	box(0,1.52,-.17,.20,1.34,.025,Ink)
	box(0,1.76,-.17,.99,.22,.025,Ink)
	var rim=bake()
	rim.reparent(royal,false)
	env.ambient_light_energy=.99
	var rim_light=OmniLight3D.new()
	root.add_child(rim_light)
	rim_light.position=Vector3(0,8,-12)
	rim_light.light_color=Color("91bbff")
	rim_light.omni_range=7.
	rim_light.light_energy=3.
	# Backlight the cross against the distant hall.
	for j in range(-5,6):
		var h=7.8-.16*j*j
		box(.55*j,.35+h*.5,9.35,.46,h,.3,Color("ffbd66") if j%2 else Color("e68f50"))
		box(.55*j,.4+h,9.35,.5,.12,.4,Gold)
	for y in [1.1,1.4,4.7]:
		box(0,y,9.12,6,.11,.24,Ink)
	bake()
	for side in [-1,1]:
		for j in [1,3]:
			var tile=Node3D.new()
			root.add_child(tile)
			Board.DominoSkin.build(tile,"",0,Color("fff1d3"),.3,.9)
			tile.rotation.y=-.46
			tile.position=Vector3(3.25*side,.015,1.85*j)
	for index in 405:
		peace=index>=145 and index<265
		var i=index if index<145 else maxi(145,index-120)
		frame=index if peace else i
		if "--draft" in OS.get_cmdline_user_args() and index not in [95,176,242,325]: continue
		var a=1.48*smoothstep(9,64,i)
		doors[0].rotation.y=a
		doors[1].rotation.y=-a
		cam.fov=51
		if peace:
			var travel=smoothstep(145,265,index)
			cam.position=Vector3(-.47+travel*.84,1.38+.9*travel,-2.92+2.26*travel)
			cam.look_at(Vector3(3.25,1.02,1.5+2.45*travel))
		elif i<145:
			var q=smoothstep(0,175,i)
			cam.position=Vector3(0,7.55+.92*q,-18.48+2.48*q)
			cam.look_at(Vector3(0,5.94,-9))
		else:
			var q=smoothstep(145,276,i)
			var z=-8.93+8.93*q
			var level=clampf((-z-2.)/.32,0.,16.)
			var y=.13+.24*level+.59*(1.-smoothstep(0,.21,q))
			royal.position=Vector3(1.92*(1.-q),y+abs(sin(q*PI*5))*.24,z)
			royal.scale=Vector3.ONE*lerpf(.48,.69,q)
			cam.position=Vector3(4.1-q,8.9-3.48*q,z-6.85)
			cam.look_at(royal.position+Vector3(0,2.03+.94*q,0))
			sun.light_color=Color("ffcb83").lerp(Color("ff542e"),q)
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%index)
	quit()

func draw():
	if "--ending" in OS.get_cmdline_user_args():
		dawn_overlay()
		return
	if "--panels" in OS.get_cmdline_user_args():
		draw_panel()
		return
	if "--defeat" in OS.get_cmdline_user_args():
		draw_ash()
		return
	if frame<64:
		var r=1+smoothstep(0,48,frame)*62
		for j in 18:
			fx.draw_rect(Rect2(240-r-j*2,0,2*r+j*4,270),Color(1,.65,.23,.025*(1.-smoothstep(36,64,frame))))
		fx.draw_rect(Rect2(239,0,2,270),Color(1,.85,.55,1-smoothstep(8,24,frame)))
	for j in 54:
		fx.draw_rect(Rect2(round(fposmod(j*67-frame*.14,480)),round(fposmod(j*j*31-frame*.22,270)),1+j%2,1),Color(1,.86,.54,.4))
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	if frame<285:
		if frame<145: subtitle(tr("미노킹과 체스킹은 한 왕국을 함께 다스렸다."),9,144)
		elif peace: subtitle(tr("도미노와 체스 말은 오랫동안 이웃으로 살았다."),145,264)
		else: subtitle(tr("그러나 체스킹은 왕좌를 독차지하고 싶었다."),151,284)
	else:
		var i=frame-285
		if i<46: subtitle(tr("「하나의 왕국에…」"),285,331)
		elif i<104: subtitle(tr("「두 왕은 필요 없다.」"),331,389)
		elif i<229: subtitle(tr("체스킹은 체스 군단에 저주를 걸었다."),398,513)
		else: subtitle(tr("그날 밤, 오랜 동맹은 무너졌다."),610,686)
		if i>386: fx.draw_rect(Rect2(0,33,480,204),Color(Color.BLACK,smoothstep(386,408,i)))

func revolt(king,sun):
	DirAccess.make_dir_recursive_absolute(OS.get_environment("INTRO_DIR"))
	var ranks=[]
	var faults=[]
	seed(936)
	for side in [-1,1]:
		for j in 5:
			var guard=Pieces.build(["pawn","iron","drop","iron","ice"][j],"")
			guard.position=Vector3(side*3.25,0,j*1.85)
			guard.scale=Vector3.ONE*1.96
			root.add_child(guard)
			ranks.append(guard)
			var p=Vector3(0,.094,0)
			for k in range(1,17):
				var end=guard.position*(k/16.)+Vector3(randf_range(-.19,.19),.094,randf_range(-.26,.26))
				var delta=end-p
				g.pose=Transform3D(Basis(Vector3.UP,-atan2(delta.z,delta.x)),(p+end)*.5)
				box(0,0,0,delta.length()+.04,.014,.12,Ink)
				box(0,.02,0,delta.length()+.03,.013,.044,Gold)
				var fissure=bake()
				fissure.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				faults.append([fissure,103+j*10+k*2])
				p=end
	var barriers=[]
	for j in 2:
		var side=1 if j==0 else -1
		var tile=Node3D.new()
		root.add_child(tile)
		Board.DominoSkin.build(tile,"",0,Color("ffefcb"),.3,.9)
		tile.position=Vector3(side*3.25,[.14,1.83][j],[-2.10,-4.35][j])
		tile.rotation.y=.52*side
		var fragments=[]
		for k in 30:
			var size=randf_range(.035,.118)
			var offset=Vector3(randf_range(-.31,.31),randf_range(.15,1.35),randf_range(-.18,.18))
			if k<6:
				size=.18
				offset=Vector3(.19*(1 if k%2 else -1),.23+.46*floorf(k/2.),0)
				box(0,0,0,.38,.435,.26,Color("ffefcb"))
				if k>=4: box(.13 if k%2==0 else -.13,.03,.14,.104,.21,.02,Ink)
				if k in [2,3]: box(0,0,.14,.38,.05,.02,Ink)
			else:
				g.chip(0,0,size,Color("ffe4a2") if k%3 else Gold)
			var bit=bake()
			if k>=6: bit.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			var velocity=Vector3(randf_range(1.3,3.45)*signf(offset.x),1.4+offset.y*2.,-randf_range(1.5,3.9))
			fragments.append([bit,offset,velocity,size])
		barriers.append([tile,fragments])
	var flare=OmniLight3D.new()
	root.add_child(flare)
	flare.light_color=Color("ff240c")
	flare.omni_range=10
	cam.fov=49
	# 30fps 기준 4초 / 2.8초 / 3초 / 4초. 행진은 기존 보폭과 속도를 유지한다.
	for output_frame in 474:
		var i := output_frame * .8
		if output_frame >= 294:
			i = 229 + (output_frame-294)
		elif output_frame >= 204:
			i = 151 + (output_frame-204)*78./90.
		elif output_frame >= 120:
			i = 96 + (output_frame-120)*55./84.
		if "--draft" in OS.get_cmdline_user_args() and output_frame not in [315,332,343,350,374,397,406,413,448,460]: continue
		frame=285+i
		var q=smoothstep(0,97,i)
		sun.light_color=Color("ff542e").lerp(Color("a42a40"),q)
		flare.position=Vector3(0,.57,0)
		flare.light_energy=12*smoothstep(94,102,i)*(1-.84*smoothstep(104,146,i))
		king.position.y=.28*smoothstep(76,95,i)*(1-smoothstep(95,101,i))
		for pair in faults:
			pair[0].visible=i>=pair[1]
			pair[0].material_override.albedo_color=Color("ff3518").lerp(Color("5b1028"),smoothstep(pair[1]+7,pair[1]+78,i))
		for n in ranks.size():
			var guard=ranks[n]
			var j=n%5
			var age=i-135-j*10
			var turn=smoothstep(42,73,age)
			guard.rotation.y=-PI*.5*turn if n>=5 else PI+PI*.5*turn
			var stride=clampf((output_frame-304-j*1.5)/26.,0.,6.)
			var phase=fmod(stride,1.)
			var distance=.96*(floorf(stride)+smoothstep(0.,1.,phase))
			guard.position.z=j*1.85-distance
			var stair=clampf((-guard.position.z-1.83)/.32,0.,16.)
			guard.position.y=.04+.24*stair+.29*sin(PI*phase)
			var color=Color("e9d6b0").lerp(Color("922442"),smoothstep(0,29,age))
			for part in guard.get_children():
				var mat=part.material_override
				if mat is ShaderMaterial:
					if not part.has_meta("own"):
						mat=mat.duplicate()
						part.material_override=mat
						part.set_meta("own",true)
					var c=color.lerp(Color("ff7332"),maxf(0,1-absf(age-13)/15.))
					if j%2 and part.position.y>1.04 and part.position.y<1.08 and age>5: c=Color("fff1a1")
					mat.set_shader_parameter("col",c)
		for j in barriers.size():
			var tile=barriers[j][0]
			var age=(output_frame-[342,402][j])/30.
			tile.visible=i>=229 and age<0
			for bit in barriers[j][1]:
				var shard=bit[0]
				shard.visible=age>=0
				if age<0: continue
				var t=minf(age,.56)
				shard.position=tile.position+bit[1].rotated(Vector3.UP,tile.rotation.y-PI/2)+bit[2]*t+Vector3.DOWN*10.*age*age
				shard.position.y=maxf(shard.position.y,bit[3]+.12+clampf((-shard.position.z-2.)*.75,0.,3.84))
				shard.rotation=Vector3(0,tile.rotation.y-PI/2,0)+bit[2]*t*2.
		if 77<=i and i<111:
			var shake=.063*sin(i*2.3)*(1.-smoothstep(102,111,i)) if i>100 else 0.
			cam.position=Vector3(1.2,.7+shake,3.35)
			cam.look_at(Vector3(0,.38,0))
		elif i<96:
			cam.position=Vector3(0,4.64,3.21-.98*q)
			cam.look_at(Vector3(0,4.78-.33*q+king.position.y,0))
		elif i<151:
			var t=smoothstep(96,164,i)
			cam.position=Vector3(0,6.6+5*t,5.8+1.4*t)
			cam.look_at(Vector3(0,.38,1.25+2.65*t))
		elif i<229:
			var t=smoothstep(151,237,i)
			cam.position=Vector3(-.26+.41*t,1.59,5.94+2*t)
			cam.look_at(Vector3(3.25,1.63,3.41+2.19*t))
		else:
			var progress=smoothstep(294,473,output_frame)
			cam.fov=53
			if output_frame>=329 and output_frame<359:
				var t=(output_frame-329)/30.
				cam.position=Vector3(.85,1.11+.32*t,-2.67-.32*t)
				cam.look_at(Vector3(3.25,1.02,-1.6-.6*t))
			elif output_frame>=390 and output_frame<421:
				var t=(output_frame-390)/31.
				cam.position=Vector3(-1.24,4.62-.49*t,-5.39)
				cam.look_at(Vector3(-3.25,2.38,-3.9-.53*t))
			else:
				cam.position=Vector3(.38,6.65+1.38*progress,9.1-3.9*progress)
				cam.look_at(Vector3(0,1.78+2.74*progress,-2.35-3.55*progress))
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%output_frame)

func draw_ash():
	if frame>=240: chain_fx(frame-240)
	for j in 95:
		var p=Vector2(fposmod(93*j+sin(frame*.025+j)*7-frame*.21,480),fposmod(51.3*j+frame*(.22+.13*(j%4)),270))
		fx.draw_rect(Rect2(p.round(),Vector2(1+j%3,1+j%2)),Color(1,.78,.44,.75) if j%9==0 else Color(.8,.82,.95,.42))
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	fx.draw_rect(Rect2(0,0,480,270),Color(Color.BLACK,1-smoothstep(4,34,frame)))
	if frame<240:
		subtitle(tr("왕좌를 되찾기 위해, 미노킹은 도미노를 불러 모았다."),5,97)
		fx.draw_rect(Rect2(0,0,480,270),Color(Color.BLACK,smoothstep(85,102,frame)))
		if frame>=130:
			var who=OS.get_environment("MATE_NAME").strip_edges().left(8)
			var line=tr("「이 전쟁의 첫 도미노는 네가 밀어 줘.」") if who.is_empty() else tr("「%s, 이 전쟁의 첫 도미노는 네가 밀어 줘.」") % who
			var fade=smoothstep(130,146,frame)*(1.-smoothstep(207,222,frame))
			fx.draw_string(font,Vector2(0,141),line,HORIZONTAL_ALIGNMENT_CENTER,480,16,Color(1,.92,.74,fade))
	if frame>=240:
		var f=frame-240
		var caption=tr("도미노 하나로는 꿈쩍도 하지 않았다.") if f<110 else tr("하지만 그 힘이 이어지자…")
		var opacity=smoothstep(60,69,f)*(1-smoothstep(98,110,f)) if f<110 else smoothstep(117,130,f)*(1-smoothstep(197,213,f))
		fx.draw_string(font,Vector2(0,259),caption,HORIZONTAL_ALIGNMENT_CENTER,480,14,Color(1,.92,.74,opacity))

# 깨진 단면을 공유하는 두 조각. 각 조각의 윗면에 원래 도미노 문양을 남긴다.
func broken_tile(at:Vector3, yaw:float):
	var base=Transform3D(Basis(Vector3.UP,yaw),at)
	var split=[Vector2(-.45,.12),Vector2(-.2,-.08),Vector2(-.03,.09),Vector2(.22,-.19),Vector2(.45,-.07)]
	for side in [-1,1]:
		g.pose=base*Transform3D(Basis(Vector3.UP,.13*side),Vector3(.04*side,0,.17*side))
		var path=split+[Vector2(.45,.72*side),Vector2(.37,.8*side),Vector2(-.37,.8*side),Vector2(-.45,.72*side)]
		var top=Vector3(0,.27,.47*side)
		for j in path.size():
			var a=Vector3(path[j-1].x,.27,path[j-1].y)
			var b=Vector3(path[j].x,.27,path[j].y)
			g.tri(top,b,a,Color("bcadb0"))
			g.quad(a,b,b-Vector3.UP*.27,a-Vector3.UP*.27,Color("726574") if j in [1,2,3,4] else Color("908598"))
		if side==-1: box(0,.273,-.5,.27,.01,.27,Ink)
		else: box(0,.273,.33,.72,.01,.07,Ink)
	g.pose=base
	for j in 14:
		var x=randf_range(-.96,.96)
		g.chip(x,randf_range(-.2,.2),randf_range(.048,.14),Color("b2a2a3"))
	g.pose=Transform3D.IDENTITY

func defeat(body,mate,sun,env):
	for door in doors: door.hide()
	DirAccess.make_dir_recursive_absolute(OS.get_environment("INTRO_DIR"))
	for child in root.get_children():
		if child is OmniLight3D: child.light_energy=.28
	env.background_color=Color("655e70")
	env.ambient_light_color=Color("9bb7ea")
	env.ambient_light_energy=.94
	sun.light_color=Color("a1b9ef")
	sun.rotation_degrees=Vector3(-24,170,0)
	sun.light_energy=1.3
	var pivot=Node3D.new()
	root.add_child(pivot)
	pivot.position=Vector3(-1.27,.04,4.25)
	body.hide()
	mate.hide()
	var survivor=preload("res://tests/mate_model.gd").new().model(2,3)
	pivot.add_child(survivor)
	survivor.rotation.y=PI-.24
	survivor.scale=Vector3.ONE*.94
	var foe=Pieces.build("pawn","")
	root.add_child(foe)
	foe.scale=Vector3.ONE*(4.5 if "--chain" in OS.get_cmdline_user_args() else 1.65)
	for part in foe.get_children():
		part.material_override=Pieces.mat(Color("482038"))
	var lamp=OmniLight3D.new()
	root.add_child(lamp)
	lamp.position=Vector3(2.9,2,-1)
	lamp.light_color=Color("ff5729")
	lamp.omni_range=8
	seed(432)
	for j in 135:
		var x=randf_range(-5,5)
		var z=randf_range(-1,8)
		if abs(x)<1.85 and z<5: continue
		if "--chain" in OS.get_cmdline_user_args() and z<1.8: continue
		if z>4.9 and x> -1.6 and x<2.85: continue
		g.chip(x,z,randf_range(.06,.55),Slate)
	for j in 8:
		g.pose=Transform3D(Basis(Vector3.UP,j*.87),Vector3(-4.2+j*.31,.26,1+j*.52))
		if j>2 or "--chain" not in OS.get_cmdline_user_args(): box(0,0,0,1.32,.6,.85,Slate)
	bake()
	broken_tile(Vector3(-.39,.06,6.46),.57)
	broken_tile(Vector3(1.87,.06,5.48),1.33)
	broken_tile(Vector3(-2.55,.02,3.15),-.76)
	for j in 43:
		g.chip(randf_range(-2.74,2.8),randf_range(4.88,6.9),randf_range(.05,.18),Color("ae9ea7"))
	bake()
	for p in [[-2.8,5.8,-.65],[3.2,2.1,-1.]]:
		var tile=Node3D.new()
		root.add_child(tile)
		tile.rotation=Vector3(-PI/2,p[2],0)
		tile.position=Vector3(p[0],.19,p[1])
		var slab=Node3D.new()
		tile.add_child(slab)
		slab.rotation.y=-PI/2
		slab.position.z=.15
		Board.DominoSkin.build(slab,"",0,Color("988e94"),.3,.9)
	var shade=MeshInstance3D.new()
	shade.mesh=CylinderMesh.new()
	shade.mesh.height=.008
	shade.material_override=Pieces.glow_mat(Color("17101e"))
	root.add_child(shade)
	cam.fov=51
	if "--chain" in OS.get_cmdline_user_args():
		await first_chain(foe,shade,lamp,sun)
		return
	if "--panels" in OS.get_cmdline_user_args():
		foe.hide()
		shade.hide()
		lamp.light_energy=.8
		cam.position=Vector3(-.35,2.78,9.12)
		cam.look_at(Vector3(-.6,1.1,4.75))
		await still(4)
		return
	foe.hide()
	shade.hide()
	for j in 4:
		var tile=Node3D.new()
		root.add_child(tile)
		Board.DominoSkin.build(tile,"",0,Color("e6d6bc"),.3,.9)
		tile.position=Vector3(-2.4+1.32*j,.075,1.7-abs(j-1.5)*.5)
		tile.rotation.y=.28*(j-1.5)
	for i in 240:
		if "--draft" in OS.get_cmdline_user_args() and i not in [50,165]: continue
		frame=i
		lamp.light_energy=3.4+.2*sin(i*.13)
		var t=smoothstep(0,106,i)
		cam.position=Vector3(-1.56,2.7,9.36).lerp(Vector3(-.68,2.42,8.78),t)
		cam.look_at(Vector3(-.68,1.06,4.22).lerp(Vector3(-.43,1.08,3.7),t))
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%i)

const STRIKES=[139,152,164,175,185]
const BREAK=218
var soul=Vector3.ZERO

func first_chain(foe,shade,lamp,sun):
	foe.position=Vector3(1.05,.05,1.02)
	shade.position=Vector3(-.15,.079,2.87)
	shade.scale=Vector3(3.15,1,10.4)
	var tiles=[]
	for j in 5:
		var tile=Node3D.new()
		root.add_child(tile)
		Board.DominoSkin.build(tile,"",0,Color("e6d6bc"),.3,.9)
		tile.position=Vector3(-4.82+j*.91,.091,1.02)
		tiles.append(tile)
	var shards=[]
	for j in 63:
		var r=randf_range(.08,.35)
		g.chip(0,0,r*1.6,Color("572840") if j%3 else Ink)
		var shard=bake()
		var axis=Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
		shards.append([shard,Vector3(1.05,.12+j*.077,1.02)+axis*.55,axis*randf_range(1.3,6.2)+Vector3.UP*randf_range(1.,5.)])
	var glow=OmniLight3D.new()
	root.add_child(glow)
	glow.light_color=Color("ffcc63")
	glow.omni_range=6
	for i in 300:
		if "--draft" in OS.get_cmdline_user_args() and i not in [0,50,72,122,160,185,208,227,279]: continue
		frame=240+i
		lamp.light_energy=3.6
		var age=(i-BREAK)/30.
		foe.visible=age<0
		shade.visible=age<0
		soul=Vector3(1.05,2.05+maxf(0,age)*.86,1.02)
		for bits in shards:
			var part=bits[0]
			part.visible=age>=0
			if age<0: continue
			var p=bits[1]+bits[2]*age+Vector3.DOWN*8*age*age
			p.y=maxf(.11,p.y)
			part.position=p
			part.rotation=Vector3(2,4,3)*minf(age,.78)*bits[2].x
		for j in tiles.size():
			var d=tiles[j]
			var hit=STRIKES[j]
			var start=STRIKES[j-1] if j else 119
			var a=clampf(float(i-start)/(hit-start),0,1)
			var angle=.46*a*a+.89*smoothstep(hit,hit+13,i)
			if j==4:
				angle=.91*a*a+.65*smoothstep(BREAK,BREAK+11,i)
				if i<112:
					angle=.91*pow(smoothstep(32,55,i),2)-.99*smoothstep(55,67,i)+.08*smoothstep(67,83,i)
			d.rotation.z=-angle
		glow.position=Vector3(-4.7+5.2*smoothstep(120,193,i),.83,1.38) if age<0 else soul
		glow.light_energy=5*smoothstep(118,170,i)+7*smoothstep(185,217,i)
		sun.light_color=Color("a1b9ef").lerp(Color("ffe299"),smoothstep(216,279,i))
		if i<113:
			var t=smoothstep(0,46,i)
			cam.position=Vector3(.52,.31,5.30).lerp(Vector3(-.86,1.48,3.93),t)
			cam.look_at(Vector3(1.05,4.16,0).lerp(Vector3(-.44,.93,1.02),t))
		elif i<186:
			var t=smoothstep(121,193,i)
			cam.position=Vector3(-3.79+3.38*t,2.23-.77*t,4.08-.25*t)
			cam.look_at(Vector3(-2.96+2.74*t,.78,1.02))
		else:
			var t=smoothstep(185,232,i)
			cam.position=Vector3(-.47+2.35*t,1.42+.18*t,3.86+3*t)
			cam.look_at(Vector3(-.25+1.3*t,.76+1.85*t+maxf(age,0)*.39,1.02))
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%i)
	quit()

func chain_fx(i):
	for hit in [55,139,152,164,175,185]:
		if i<hit or i>=hit+9: continue
		var c=cam.unproject_position(Vector3(-.12 if hit==55 else -4.07+STRIKES.find(hit)*.91,1.14,1.38))
		for n in 15:
			var v=Vector2.RIGHT.rotated(n*2.4)
			var p=c+v*(i-hit+1)*(3+n%4)
			fx.draw_line(p,p+v*6,Color(1,.78,.3,1.-(i-hit)/9.),2)
	if i>=185 and i<BREAK:
		for j in 5:
			var p=Vector3(-.03,.95,1.49)
			for k in 14:
				if i<185+j*3+k: break
				var h=.95+.26*k
				var a=2.67-j*.46+sin(k*4.7+j)*.24
				var r=.63+.38*(1-smoothstep(.9,1.6,h))+.28*smoothstep(2.6,3.1,h)
				var end=Vector3(1.05+r*cos(a),h,1.02+r*sin(a))
				fx.draw_line(cam.unproject_position(p),cam.unproject_position(end),Color("ffdc78"),2)
				p=end
	if i>=BREAK:
		var pos=cam.unproject_position(soul)
		var t=i-BREAK
		fx.draw_rect(Rect2(0,0,480,270),Color(1,.88,.66,maxf(0,1-t/8.)))
		for j in range(12,0,-1):
			fx.draw_circle(pos,6+j*3,Color(1,.73,.24,.07))
		fx.draw_circle(pos,7+sin(i*.18),Color("fff4c9"))
		for j in 18:
			var p=pos+Vector2.RIGHT.rotated(j*2.4+t*.04)*(14+(j*13)%48)
			fx.draw_rect(Rect2(p,Vector2(2,2)),Color("ffe592"))

# 검토용 콘티. 본편의 진행 및 첫 클리어 기록과 독립적이다.
func still(n):
	frame=n
	fx.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%d.png"%n)

func panels(king,mate,body,screen,pool,sun,env):
	for door in doors: door.hide()
	body.hide()
	cam.fov=46
	cam.position=Vector3(4.15,3.2,7.9)
	cam.look_at(Vector3(1.64,4.23,0))
	await still(1)
	var army=[]
	for s in [-1,1]:
		for j in 4:
			var guard=Pieces.build(["iron","drop","iron","pawn"][j],"")
			guard.position=Vector3(3.05*s,.05,2.13*j-.67)
			guard.rotation.y=-1.57
			guard.scale=Vector3.ONE*1.85
			for part in guard.get_children():
				part.material_override=Pieces.mat(Color("b53235") if j<2 else Color("a29992"))
			root.add_child(guard)
			army.append(guard)
	sun.light_color=Color("fd5346")
	cam.position=Vector3(0,7.95,9.5)
	cam.look_at(Vector3(0,2.1,1.1))
	await still(2)
	mate.hide()
	king.position=Vector3(0,4.42,-9)
	king.scale=Vector3.ONE*.69
	for j in army.size():
		army[j].position=Vector3(3.97*(-1 if j<4 else 1),0,-1.37+(j%4)*1.56)
		for part in army[j].get_children(): part.material_override=Pieces.mat(Color("50263b"))
	for j in 42:
		g.chip(g.rng.randf_range(-3.4,3.4),.55+g.rng.randf_range(0,5),g.rng.randf_range(.08,.47),Slate)
	for j in 4:
		g.pose=Transform3D(Basis(Vector3.UP,.36*j),Vector3(-2+j*1.23,.21,.63+j*.45))
		box(0,0,0,.92,.32,1.68,Color("bcadb0"))
		box(0,.17,-.43,.3,.03,.3,Ink)
		box(0,.17,.1,.69,.03,.07,Ink)
	var wreck=bake()
	cam.position=Vector3(0,6.45,1.5)
	cam.fov=31
	cam.look_at(Vector3(0,7.67,-9))
	await still(3)
	wreck.hide()
	for piece in army: piece.hide()
	king.hide()
	body.show()
	mate.show()
	backdrop.hide()
	screen.hide()
	pool.hide()
	await defeat(body,mate,sun,env)

func draw_panel():
	if frame==2:
		for s in [-1,1]:
			for y in [14,51]:
				var p=Vector2(240,134)
				for k in range(1,12):
					var v=Vector2(240+s*(k*8+sin(k*8+y)*6),134+y*k/11.+sin(k*7)*6)
					fx.draw_line(p,v,Color("ff4626"),2)
					p=v
	var lines=["","두 왕관은 오랜 세월 그 균형을 지켜왔다.","체스킹은 체스 군단에 저주를 걸었다.","그날 밤, 오랜 동맹은 무너졌다.","미노킹에게 남은 건 흩어진 도미노뿐이었다."]
	for j in 50:
		var p=Vector2((j*79)%480,(j*j*37)%270)
		fx.draw_rect(Rect2(p,Vector2(2,1)),Color(1,.76,.38,.47))
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	fx.draw_string(font,Vector2(0,258),tr(lines[frame]),HORIZONTAL_ALIGNMENT_CENTER,480,14,Color("fff0cb"))

func subtitle(line,begin,end):
	var opacity=smoothstep(begin,begin+9,frame)*(1.-smoothstep(end-10,end,frame))
	fx.draw_string(font,Vector2(0,259),line,HORIZONTAL_ALIGNMENT_CENTER,480,14,Color(1,.92,.74,opacity))

func throne(side):
	var seat=Node3D.new()
	root.add_child(seat)
	seat.position=Vector3(side*1.92,4,-9)
	var cloth=Color("285499") if side<0 else Wine
	for j in 7:
		if j==0:
			box(0,.28,0,3.22,.56,2.16,Slate)
			box(0,.52,0,3.24,.09,2.2,Gold)
		elif j<3:
			box(0,0,0,2.94,1.45,.22,cloth)
			box(0,.69,.12,2.98,.07,.06,Gold)
		elif j<5:
			box(0,-.89,0,.29,.91,.36,Gold)
			box(0,-.34,0,.2,.18,.23,Gold)
			box(0,-.53,-.71,.34,.22,1.53,Gold)
		elif j==5:
			# The crest is inlaid into the plinth, below the seat.
			box(0,0,0,2.85,.38,.08,cloth)
			for sign_x in [-1,1]:
				box(sign_x*1.25,0,.065,.09,.28,.08,Gold)
			if side<0:
				box(0,0,.06,.53,.26,.06,Gold)
				for sign_x in [-1,1]: box(sign_x*.13,0,.11,.08,.08,.04,Ink)
			else:
				box(0,0,.07,.07,.32,.06,Gold)
				box(0,.04,.07,.25,.07,.06,Gold)
		else:
			box(0,0,0,3.19,.15,.45,Gold)
			box(0,.15,0,2.85,.15,.38,cloth)
			box(0,.25,0,2.55,.06,.42,Gold)
		var part=bake()
		part.reparent(seat,false)
		part.position=[Vector3.ZERO,Vector3(0,.85,-1.06),Vector3(0,2.27,-1.06),Vector3(-1.38,1.84,.76),Vector3(1.38,1.84,.76),Vector3(0,.26,1.09),Vector3(0,3.4,-1.06)][j]
		part.set_meta("home",part.position)
	return seat

func restore(seat,t):
	for part in seat.get_children():
		var j=part.get_index()
		if j==0: continue
		var a=smoothstep(j*.077,j*.077+.53,t)
		var start=Vector3((j%3-1)*.75,.71+.13*j,(j%2)*.58)
		part.position=start.lerp(part.get_meta("home"),a)+Vector3.UP*sin(a*PI)*.45
		part.rotation=Vector3(1.55 if j>=3 and j<=5 else .14,j*.74,.12)*(1.-a)

func dawn(right,sun,env,mate,seat):
	for d in doors: d.hide()
	backdrop.hide()
	right.hide()
	seat.position.x=0
	mate.position.x=0
	mate.rotation.y=0
	for j in [1,2,6]: seat.get_child(j).hide()
	var ruins=preload("res://title_ruins.gd").new()
	root.add_child(ruins)
	root.move_child(ruins,fx.get_index())
	ruins.show_progress(true,true)
	ruins.image.position.y+=17
	var pairs=[]
	for s in [-1,1]:
		for j in 4:
			var tile=Node3D.new()
			root.add_child(tile)
			Board.DominoSkin.build(tile,"",0,Color("fff1d3"),.3,.9)
			var p=Pieces.build("pawn" if j%2==0 else "iron","")
			root.add_child(p)
			p.scale=Vector3.ONE*1.82
			pairs.append([s,j,tile,p])
	for j in range(-5,6):
		box(.55*j,4.5,9.35,.49,9,.3,Color("ffce88") if j%2 else Color("ffdca6"))
	bake()
	sun.light_color=Color("ffe2ab")
	env.ambient_light_energy=1.36
	for i in 480:
		frame=i
		if "--draft" in OS.get_cmdline_user_args() and i not in [10,55,152,218,282,350]: continue
		ruins.visible=i<120
		if i<120:
			ruins.clock=i/30.
			ruins.elapsed=minf(3.4,i/30.)
			ruins.update_scene()
			ruins.queue_redraw()
		else:
			var q=smoothstep(120,229,i)
			for row in pairs:
				var s=row[0]
				var j=row[1]
				var a=smoothstep(126+j*6,202+j*6,i)
				var z=j*1.98+.46-.9*a
				row[2].position=Vector3(s*(1.04+1.22*a),.075,z)
				row[2].rotation.y=s*(-.62+.53*a)
				row[3].position=Vector3(s*(4.55-1.08*a),.07,z+.14)
				row[3].rotation.y=s*(.72-.74*a)
			cam.fov=51
			if i<230:
				cam.position=Vector3(-.47+.84*q,1.38+.9*q,-2.92+2.26*q)
				cam.look_at(Vector3(2.43,1.02,1.09+2.7*q))
			else:
				var pull=smoothstep(230,455,i)
				cam.position=Vector3(0,8.5+1.4*pull,-13.7-2.6*pull)
				cam.look_at(Vector3(0,4.2,-4))
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("INTRO_DIR")+"/%03d.png"%i)

func dawn_overlay():
	if frame>=120:
		for j in 68:
			var pos=Vector2(fposmod(j*57+frame*.13,480),fposmod(67*j-frame*.31,270))
			fx.draw_rect(Rect2(pos.round(),Vector2(2,2)),Color(1,.85,.46,.56))
	var glow=1.-smoothstep(0,18,abs(frame-120))
	fx.draw_rect(Rect2(0,0,480,270),Color(1,.87,.64,glow))
	for y in [0,237]: fx.draw_rect(Rect2(0,y,480,33),Color.BLACK)
	if frame<120: subtitle(tr("체스킹이 쓰러지자 저주가 풀렸다."),37,118)
	elif frame<230: subtitle(tr("도미노와 체스 말은 다시 나란히 섰다."),124,229)
	elif frame<333: subtitle(tr("미노킹  「모두 돌아왔구나.」"),244,320)
	else: subtitle(tr("「이제야 한 판에 다 모였네.」"),339,433)
	fx.draw_rect(Rect2(0,0,480,270),Color(Color.BLACK,smoothstep(448,479,frame)))
