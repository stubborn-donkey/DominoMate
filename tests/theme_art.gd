# godot --script res://tests/theme_art.gd              → art/title/themes.png (136x64, 가로 24칸)
# godot --script res://tests/theme_art.gd -- --hd=1.5    → art/title/themes_hd.png (회전판용, 1.5배로 촘촘하게, 땅마다 12칸씩 두 줄)
# 게임의 블록과 기물을 작은 판 위에 렌더링한다. 런타임에는 이 한 장만 사용한다.
extends SceneTree

const SIZE := Vector2i(136,64)
var b: Board
var hd := 1.

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hd="): hd = float(a.substr(5))
	var cols := 24 if hd == 1. else 12
	var rows := 24 / cols
	var vp := SubViewport.new()
	var pic := Vector2i(Vector2(SIZE) * hd)   # 한 칸 크기. hd 는 136·64·96 이 딱 떨어지는 값(1.5, 2)만
	vp.size = Vector2i(Vector2(136,96) * hd)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sheet := Image.create(pic.x*cols, pic.y*rows*Rules.THEME_ORDER.size(),false,Image.FORMAT_RGBA8)
	var only := "elec" if "--ridge" in OS.get_cmdline_user_args() else ("pond" if "--garden" in OS.get_cmdline_user_args() else "")
	if "--coal" in OS.get_cmdline_user_args(): only="lava"
	if only!="":
		sheet = Image.load_from_file("res://art/title/themes.png" if hd==1. else "res://art/title/themes_hd.png")
	for i in Rules.THEME_ORDER.size():
		if only!="" and Rules.THEME_ORDER[i]!=only: continue
		b = Board.new()
		vp.add_child(b)
		b.outline_pp.hide()
		b.focus = Vector3(0,0.47,0)
		b.pitch = 22
		b.yaw = -0.29
		b.size = [4.26,4.65,4.08,4.20,4.08,4.55][i]
		b.terrain.scale.y = 0.87
		b.apply_camera(SIZE)
		build(Rules.THEME_ORDER[i])
		var th = Rules.THEME_ORDER[i]
		var crop := Rect2i(Vector2i.ZERO,pic)
		for tick in 24:
			animate(th, tick)
			for n in b.terrain.get_children():
				if n.has_meta("water"):
					n.material_override = b.liquid_mat(th=="lava",0,tick/2,n.get_meta("water"))
				if n.has_meta("mote"):
					var j:int=n.get_meta("mote")
					var t=fposmod(tick/24.+j*.37,1.)
					var origin:Vector3=n.get_meta("origin")
					n.position=origin+Vector3(.17*sin(t*TAU+j),t*.94,0)
					n.scale=Vector3.ONE*sin(PI*t)
			for j in (3 if tick==0 else 1):
				await RenderingServer.frame_post_draw
			var img = vp.get_texture().get_image()
			if tick==0:
				var used=img.get_used_rect()
				crop.position.y = used.position.y+(used.size.y-pic.y)/2
				print(th," ",used," ",crop)
			if not crop.encloses(img.get_used_rect()):
				push_error("Clipped miniature %s frame %d" % [th,tick])
				quit(1)
				return
			sheet.blit_rect(img,crop,Vector2i(tick%cols,i*rows+tick/cols)*pic)
		b.free()
	vp.free()
	var err := sheet.save_png("res://art/title/themes.png" if hd == 1. else "res://art/title/themes_hd.png")
	quit(err)

func box(pos:Vector3, extent:Vector3, color:String) -> void:
	var node := b.box(b.terrain,extent,pos,Color(color))
	node.material_override = b.block_mat(Color(color))

func piece(kind:String, element:String, pos:Vector3) -> void:
	var obj := Pieces.build(kind,element)
	b.terrain.add_child(obj)
	obj.position = pos
	obj.rotation.y = b.yaw

func tile(x:float, z:float, element:String, lean:=0.0) -> void:
	var node := b.make_domino(b.terrain,{k="n",el=element,skin=0},false)
	b.place_domino(node,x-0.5,z-0.5,0,lean)
	node.rotation.y = 0.35
	node.set_meta("lean", lean)

func mote(at:Vector3, j:int, color:String):
	var n=b.glow_box(b.terrain,Vector3(.074,.093,.065),at,Color(color))
	n.set_meta("origin",at)
	n.set_meta("mote",j)

func pillar(x:float,z:float,height:float,base:String,cap:String):
	box(Vector3(x,height*.5,z),Vector3(.25,height,.27),base)
	for y in [.08,height]:
		box(Vector3(x,y,z),Vector3(.34,.12,.36),cap)

func build(th:String) -> void:
	var palette := {
		"tutorial":["788c50","8d995a"],"normal":["625a6e","73677a"],
		"pond":["3685a1","306d86"],"elec":["52536f","65647c"],
		"lava":["813330","ae4230"],"mix":["4e3d5d","695675"]}
	var trim:String={"tutorial":"664432","normal":"47384e","pond":"4e918f","elec":"38344e","lava":"672432","mix":"cf9443"}[th]
	box(Vector3(0,-.29,0),Vector3(4.04,.14,2.04),trim)
	box(Vector3(0,-.41,0),Vector3(3.83,.11,1.86),"261c31")
	for x in 4:
		for z in 2:
			var pos := Vector3(x-1.5,0,z-.5)
			box(pos-Vector3.UP*.115,Vector3(.99,.23,.99),palette[th][(x+z)%2])
			if th in ["pond","lava"]:
				b.floor_plane(b.terrain,Vector2.ONE,pos+Vector3.UP*.01,b.liquid_mat(th=="lava",0,1,x+z)).set_meta("water",x+z)
	match th:
		"tutorial": training()
		"normal": gate()
		"pond": garden()
		"elec": ridge()
		"lava": canyon()
		"mix": throne()

func training():
	for x in [-1.8,-.6,.6,1.8]: pillar(x,-.76,.51,"684128","b27c46")
	for h in [.16,.38]: box(Vector3(0,h,-.76),Vector3(3.75,.105,.11),"8c5936")
	for j in 6:
		box(Vector3((j-2.5)*.58,.025,.22),Vector3(.55,.05,.77),"b39969" if j%2 else "96815e")
	for x in [-1.63,1.54]:
		var y:float=1.24 if x<0 else .81
		box(Vector3(x,.45,-.64),Vector3(.18,.9,.18),"694132")
		for j in 3:
			var size:float=[.95,.73,.39][j]
			box(Vector3(x+.09*j,y+.22*j,-.63),Vector3(size,.39,size*.84),["3f6641","628943","9ab74d"][j])
	for j in 3: tile(-1.29+.78*j,.3,"",.38-.17*j)
	piece("slime","",Vector3(1.16,.045,.25))
	for j in 3: mote(Vector3(-1.75+j*1.58,.23,.62),j,"ffd56a")

func gate():
	for side in [-1,1]:
		var x:float=side*1.39
		for j in 4:
			box(Vector3(x,.19+.37*j,-.28),Vector3(.88,.357,.88),"756c83" if j%2 else "5d576d")
		box(Vector3(x,1.51,-.28),Vector3(1.04,.17,1.01),"afa0a0")
		for dx in [-.36,0,.36]:
			box(Vector3(x+dx,1.71,-.28),Vector3(.22,.26,.94),"827688")
		box(Vector3(x,.87,.18),Vector3(.57,.98,.06),"922b43")
		box(Vector3(x,.89,.22),Vector3(.29,.26,.04),"e6ac55")
		for dx in [-.14,0,.14]: box(Vector3(x+dx,1.06,.22),Vector3(.075,.14,.04),"ffe09d")
		box(Vector3(x,.71,.22),Vector3(.41,.09,.04),"e6ac55")
		for j in 6:
			box(Vector3(x-side*.15*j,.55-.062*j,.36+.04*j),Vector3(.17,.12,.12),"312839" if j%2 else "8b8794")
	box(Vector3(0,1.27,-.34),Vector3(2.,.26,.69),"b09a8b")
	for x in [-.72,-.48,0,.48,.72]: box(Vector3(x,.65,-.43),Vector3(.09,1.25,.13),"272131")
	b.make_door(Vector3(0,0,-.15),0,0)
	b.make_switch(Vector3(-.32,0,.59))

func ridge():
	b.m=Rules.parse_level({th="elec",map=["....","===="]},[])
	for x in 4: b.make_wire(Vector3(x-1.5,0,.5),x,1)
	for j in 13:
		var h:float=[.43,.62,.89,1.03,.91,.76,.53,.43,.59,.88,1.16,1.27,1.14][j]
		var x:float=(j-6)*.3
		box(Vector3(x,.5*h,-.67),Vector3(.32,h,.64),"433f5a" if j%3 else "514d67")
		box(Vector3(x,h,-.67),Vector3(.32,.058,.64),"8a88aa")
	for x in [-1.51,1.52]: b.theme_rock(Vector3(x,0,.04),"elec")
	piece("ice","elec",Vector3(.13,.02,-.01))
	# One short descending leader, a return stroke, then a fading ground pulse.
	var path:=[Vector2(-.92,2.03),Vector2(-1.11,1.81),Vector2(-1.08,1.73),Vector2(-1.39,1.46),Vector2(-1.28,1.39),Vector2(-1.46,1.14),Vector2(-1.44,1.01),Vector2(-1.59,.63)]
	arc(path,0)
	arc([path[2],Vector2(-.86,1.54),Vector2(-.88,1.44),Vector2(-.69,1.27)],1)
	arc([path[5],Vector2(-1.68,1.06),Vector2(-1.82,.86)],2)
	for j in 5:
		var spark=b.glow_box(b.terrain,Vector3(.052,.067,.05),Vector3.ZERO,Color("d2faff"))
		spark.set_meta("shard",j)
	# The board uses flat shading, so tint only the struck rock's own faces.
	for rock in b.terrain.get_children():
		if rock is MeshInstance3D or rock.position.x> -1.5: continue
		rock.set_meta("strike",true)
		for face in rock.get_children():
			face.set_meta("base",face.material_override.get_shader_parameter("col"))
	for j in 3:
		var spark=b.glow_box(b.terrain,Vector3(.22,.066,.095),Vector3(0,.067,.5),Color("ffea78" if j else "efffff"))
		spark.set_meta("spark",j)

func arc(points:Array,branch:int):
	for i in range(1,points.size()):
		var d:Vector2=points[i]-points[i-1]
		var mid:Vector2=points[i-1]+d*.5
		var width:=.069 if branch==0 else .038
		var segment=b.glow_box(b.terrain,Vector3(width,d.length()+.026,width),Vector3(mid.x,mid.y,.04),Color("def8ff"))
		segment.rotation.z=-atan2(d.x,d.y)
		segment.set_meta("arc",i)
		segment.set_meta("branch",branch)

func canyon():
	for side in [-1,1]:
		for j in 4:
			var h:float=[.48,.73,1.11,.88][j]+side*.11
			var x:float=side*(1.+.255*j)
			box(Vector3(x,h*.5,-.59),Vector3(.29,h,.58),"382639")
			box(Vector3(x,h,-.59),Vector3(.29,.055,.58),"844043")
		box(Vector3(side*1.28,.091,.07),Vector3(1.38,.18,1.26),"432c39")
		box(Vector3(side*1.56,.14,.71),Vector3(.64,.25,.34),"623543")
		b.theme_rock(Vector3(side*1.57,.2,-.14),"lava")
	b.make_woodpile(b.terrain,Vector3(-1.04,.2,.33),Vector2i.ZERO)
	piece("iron","fire",Vector3(1.02,.19,.16))
	for j in 8: mote(Vector3(-.44+j*.12,.13,.25),j,"ffcb43" if j%3 else "ff5424")

func throne():
	for j in 3:
		box(Vector3(0,.06+j*.12,-.14*j),Vector3(2.19-.28*j,.12,1.88-.27*j),"9b723e")
		box(Vector3(0,.124+j*.12,-.14*j),Vector3(1.74-.28*j,.025,1.88-.27*j),"9c233d")
	box(Vector3(0,1.08,-.72),Vector3(1.17,1.64,.16),"64233c")
	for x in [-.59,.59]:
		box(Vector3(x,1.12,-.72),Vector3(.09,1.77,.21),"ce9144")
	box(Vector3(0,1.96,-.72),Vector3(1.25,.12,.17),"efba62")
	for side in [-1,1]:
		var x:float=1.61*side
		pillar(x,-.66,1.64,"635074","dda74e")
		box(Vector3(x,1.25,-.45),Vector3(.48,.83,.06),"94263e")
		box(Vector3(x,1.34,-.4),Vector3(.09,.42,.06),"f2c463")
		box(Vector3(x,1.4,-.4),Vector3(.29,.09,.06),"f2c463")
		piece("ice","",Vector3(x,0,.34))
		for j in 3: mote(Vector3(side*(.58+j*.13),.45,.47),j,"fad37a")
	piece("boss","",Vector3(0,.38,-.09))

func garden() -> void:
	for x in [-1.86,1.81]:
		pillar(x,-.71,.64,"567675","a0b598")
		box(Vector3(x,.74,-.71),Vector3(.31,.09,.29),"67974b")
	for j in 6:
		box(Vector3(-.57+j*.14,-.19,.994),Vector3(.14,.43+.11*sin(j*3.),.08),"4899c1" if j%2 else "79c8de")
	for j in 3:
		var fall=b.glow_box(b.terrain,Vector3(.079,.12,.05),Vector3.ZERO,Color("b8efff"))
		fall.set_meta("fall",j)
	for j in 3:
		b.stepping_stone(Vector3(-1.42+j*1.15,.10,.48-j*.16),j)
	piece("drop","water",Vector3(.88,.11,.16))
	# 아치와 물에 잠긴 화단
	for side in [-1,1]:
		var x:float = -.92+.66*side
		box(Vector3(x,.4,-.57),Vector3(.23,.8,.28),"#a49b98")
		for h in [.14,.78]:
			box(Vector3(x,h,-.57),Vector3(.36,.13,.39),"#d9c9a9")
	for j in 9:
		var a := (j+.5)*PI/9
		var brick := b.box(b.terrain,Vector3(.25,.234,.31),Vector3(-.92+.66*cos(a),.82+.66*sin(a),-.57),Color.WHITE)
		brick.rotation.z=a
		brick.material_override=b.block_mat(Color("d9c9a9") if j%2==0 else Color("a49b98"))
	for j in 5:
		box(Vector3(-1.65+.116*j,1.02+.109*j,-.4),Vector3(.18,.17,.14),"#6c9874")
	for j in 3:
		box(Vector3(-1.75+.1*j,.97-.13*j,-.36),Vector3(.12,.15,.12),"#82cc79")
	# 테두리가 깨진 분수대
	var hub := Vector3(-.79,0,-.16)
	for part in [[.46,.14,.11,"817783"],[.396,.03,.19,"82d5ff"],[.11,.48,.4,"a49b98"],[.22,.11,.62,"817783"],[.31,.08,.71,"d9c9a9"],[.24,.04,.76,"82d5ff"]]:
		var m:=b.disc(b.terrain,part[0],part[1],hub+Vector3.UP*part[2],Color(part[3]))
		m.material_override=b.block_mat(Color(part[3]))
	for j in 12:
		if j in [2,3]: continue
		var a:=j*PI/6.
		var rim:=b.box(b.terrain,Vector3(.11,.15,.23),hub+Vector3(.43*cos(a),.21,.43*sin(a)),Color.WHITE)
		rim.rotation.y=-a
		rim.material_override=b.block_mat(Color("c5bba9"))
	for j in 4:
		var water:=b.glow_box(b.terrain,Vector3(.055,.115,.06),hub,Color("a2e7ff"))
		water.set_meta("spill",j)
	for j in 3:
		box(Vector3(1.53,.13,-.55+.24*j),Vector3(.43,.26,.22),"#817783")
		box(Vector3(1.53,.31,-.55+.24*j),Vector3(.32,.13,.26),"#6c9874")
		if j!=1: box(Vector3(1.51,.42,-.55+.24*j),Vector3(.11,.12,.12),"#ffd35a")

func animate(th: String, tick: int) -> void:
	match th:
		"pond":
			for n in b.terrain.get_children():
				if n.has_meta("fall"):
					var j:int=n.get_meta("fall")
					n.position=Vector3(-.51+j*.255,-.04-.34*fposmod(tick/8.+j*.41,1.),1.051)
				if n.has_meta("spill"):
					var j:int=n.get_meta("spill")
					var t:=fposmod(tick/8.+j*.5,1.)
					n.position=Vector3(-.79+(.27+.13*t)*(-1 if j<2 else 1),.73-.49*t*t,-.07)
		"tutorial":
			var delay := 0
			for node in b.terrain.get_children():
				if node.has_meta("lean"):
					var wave := sin(PI * clampf((tick - delay) / 6.0, 0, 1))
					node.get_node("tilt").rotation.z = -float(node.get_meta("lean")) - .16 * wave
					delay += 2
		"normal":
			var press := smoothstep(5, 8, tick) - smoothstep(10, 14, tick)
			b.sw_nodes[0][0].position.y = .075 - .065 * press
			b.door_nodes[0].position.y = -.45 * press
		"elec":
			for node in b.terrain.get_children():
				var age:=tick-9
				if node.has_meta("strike"):
					var flash:float=[.045,.16,.75,.36,.17,.055][age+2] if age>=-2 and age<=3 else 0.
					for face in node.get_children():
						var base:Color=face.get_meta("base")
						face.material_override=b.block_mat(base.lerp(Color("bceaff"),flash))
				if node.has_meta("arc"):
					var branch:int=node.get_meta("branch")
					node.visible=(age==-1 and branch==0 and node.get_meta("arc")<=3) or age==0 or (age==1 and branch==0)
					node.scale.x=1.35 if age==0 else .67
					node.material_override.albedo_color=Color("f3ffff") if age==0 and branch==0 else Color("94bbec")
				if node.has_meta("shard"):
					var j:int=node.get_meta("shard")
					node.visible=age>=0 and age<=3
					var radius:=.08+.114*age
					node.position=Vector3(-1.57+cos(.3+j*.61)*radius,.65+sin(.3+j*.61)*radius-.029*age*age,.16)
				if node.has_meta("spark"):
					var step := float(age-1) - .52 * float(node.get_meta("spark"))
					node.visible = step >= 0 and step <= 7
					node.position.x = -1.53 + step*.456
					node.position.y = .066+.55*pow(1.-clampf(step,0.,1.),2.)
					node.position.z = .5-.32*(1.-clampf(step,0.,1.))
		"mix":
			var flash := sin(PI * clampf((tick - 17) / 6.0, 0, 1))
			for n in b.terrain.get_children():
				if n.has_meta("glint"):
					n.free()
			if flash > .01:
				for size in [Vector3(.39,.06,.06), Vector3(.06,.39,.06)]:
					var glint := b.glow_box(b.terrain,size * flash,Vector3(.21,2.10,.11),Color("#fffad4"))
					glint.set_meta("glint",true)
