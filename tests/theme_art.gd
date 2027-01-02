# godot --script res://tests/theme_art.gd              → art/title/themes.png (136x64, 가로 36칸)
# godot --script res://tests/theme_art.gd -- --hd=1.5  → art/title/themes_hd.png (회전판용, 1.5배로 촘촘하게, 땅마다 12칸씩 세 줄)
# 게임의 블록과 기물을 작은 판 위에 렌더링한다. 런타임에는 이 한 장만 사용한다.
extends SceneTree

const SIZE := Vector2i(136,64)
const FRAMES := 36   # theme_ring.gd 와 같은 값. 모든 움직임은 이 안에서 처음으로 돌아와야 이어져 보임
var b: Board
var hd := 1.

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hd="): hd = float(a.substr(5))
	var cols := FRAMES if hd == 1. else 12
	var rows := FRAMES / cols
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
		for tick in FRAMES:
			animate(th, tick)
			for n in b.terrain.get_children():
				if n.has_meta("water"):
					n.material_override = b.liquid_mat(th=="lava",0,tick/3,n.get_meta("water"))
				if n.has_meta("mote"):
					var j:int=n.get_meta("mote")
					var t=fposmod(tick/float(FRAMES)+j*.37,1.)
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

func box(pos:Vector3, extent:Vector3, color:String) -> Node3D:
	var node := b.box(b.terrain,extent,pos,Color(color))
	node.material_override = b.block_mat(Color(color))
	return node

# 움직일 부품: 이름표와 처음 자리를 적어 두고 animate()에서 꺼내 씀
func act(node:Node3D, name:String, order:=0) -> void:
	node.set_meta("act",name)
	node.set_meta("order",order)
	node.set_meta("home",node.position)

func acts(name:String) -> Array:
	return b.terrain.get_children().filter(func(n): return n.has_meta("act") and n.get_meta("act")==name)

# tick이 from~to 사이일 때 0→1→0으로 부드럽게 솟는 값
static func hump(tick:float, from:float, to:float) -> float:
	return sin(PI*clampf((tick-from)/(to-from),0,1))

# 매달린 천: 위쪽은 거의 그대로, 아래쪽일수록 더 흔들림
func sway(name:String, tick:int, depth:float) -> void:
	for n in acts(name):
		var home:Vector3=n.get_meta("home")
		var side:=signf(home.x)
		n.position=home+Vector3(0,0,depth*(.5+.5*sin(TAU*tick/18.+side)))
		n.rotation.x=-depth*1.4*(.5+.5*sin(TAU*tick/18.+side))

func piece(kind:String, element:String, pos:Vector3, name:="", order:=0) -> void:
	var obj := Pieces.build(kind,element)
	b.terrain.add_child(obj)
	obj.position = pos
	obj.rotation.y = b.yaw
	if name != "": act(obj,name,order)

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
			act(box(Vector3(x+.09*j,y+.22*j,-.63),Vector3(size,.39,size*.84),["3f6641","628943","9ab74d"][j]),"leaf",j)
	for j in 3: tile(-1.29+.78*j,.3,"",.38-.17*j)
	piece("slime","",Vector3(1.16,.045,.25),"target")
	for j in 3: mote(Vector3(-1.75+j*1.58,.23,.62),j,"ffd56a")

func gate():
	for side in [-1,1]:
		var x:float=side*1.39
		for j in 4:
			box(Vector3(x,.19+.37*j,-.28),Vector3(.88,.357,.88),"756c83" if j%2 else "5d576d")
		box(Vector3(x,1.51,-.28),Vector3(1.04,.17,1.01),"afa0a0")
		for dx in [-.36,0,.36]:
			box(Vector3(x+dx,1.71,-.28),Vector3(.22,.26,.94),"827688")
		var flag:=Node3D.new()   # 천과 문양이 함께 펄럭이게 한 덩어리로
		b.terrain.add_child(flag)
		flag.position=Vector3(x,1.36,.18)
		for part in [[Vector3(0,-.49,0),Vector3(.57,.98,.06),"922b43"],[Vector3(0,-.47,.04),Vector3(.29,.26,.04),"e6ac55"],[Vector3(-.14,-.3,.04),Vector3(.075,.14,.04),"ffe09d"],[Vector3(0,-.3,.04),Vector3(.075,.14,.04),"ffe09d"],[Vector3(.14,-.3,.04),Vector3(.075,.14,.04),"ffe09d"],[Vector3(0,-.65,.04),Vector3(.41,.09,.04),"e6ac55"]]:
			b.box(flag,part[1],part[0],Color(part[2])).material_override=b.block_mat(Color(part[2]))
		act(flag,"flag")
		for j in 6:
			act(box(Vector3(x-side*.15*j,.55-.062*j,.36+.04*j),Vector3(.17,.12,.12),"312839" if j%2 else "8b8794"),"chain",j)
	box(Vector3(0,1.27,-.34),Vector3(2.,.26,.69),"b09a8b")
	for x in [-.72,-.48,0,.48,.72]: box(Vector3(x,.65,-.43),Vector3(.09,1.25,.13),"272131")
	b.make_door(Vector3(0,0,-.15),0,0)
	b.make_switch(Vector3(-.32,0,.59))
	for j in 6:   # 문이 바닥에 닿을 때 이는 먼지
		var dust:=b.glow_box(b.terrain,Vector3(.1,.09,.1),Vector3.ZERO,Color("b8a9ae"))
		act(dust,"dust",j)

func ridge():
	b.m=Rules.parse_level({th="elec",map=["....","===="]},[])
	for x in 4: b.make_wire(Vector3(x-1.5,0,.5),x,1)
	for j in 13:
		var h:float=[.43,.62,.89,1.03,.91,.76,.53,.43,.59,.88,1.16,1.27,1.14][j]
		var x:float=(j-6)*.3
		box(Vector3(x,.5*h,-.67),Vector3(.32,h,.64),"433f5a" if j%3 else "514d67")
		box(Vector3(x,h,-.67),Vector3(.32,.058,.64),"8a88aa")
	for x in [-1.51,1.52]: b.theme_rock(Vector3(x,0,.04),"elec")
	piece("ice","elec",Vector3(.13,.02,-.01),"rook")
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
		if rock is MeshInstance3D or absf(rock.position.x)<1.5: continue
		rock.set_meta("strike",1 if rock.position.x>0 else 0)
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
		segment.set_meta("home",segment.position)
		segment.set_meta("turn",segment.rotation.z)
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
	piece("iron","fire",Vector3(1.02,.19,.16),"knight")
	for j in 9:   # 용암이 한 번 크게 터지며 튀는 불덩이
		act(b.glow_box(b.terrain,Vector3(.105,.105,.1),Vector3.ZERO,Color(["ffe27a","ff9a2e","ff5424"][j%3])),"burst",j)
	for j in 5:   # 석탄 위로 살아나는 불꽃
		act(b.glow_box(b.terrain,Vector3(.11,.16,.1),Vector3(-1.2+.085*j,.5,.38),Color("ffcf4a" if j%2 else "ff6a26")),"flame",j)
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
		var flag:=Node3D.new()
		b.terrain.add_child(flag)
		flag.position=Vector3(x,1.665,-.45)
		for part in [[Vector3(0,-.415,0),Vector3(.48,.83,.06),"94263e"],[Vector3(0,-.325,.05),Vector3(.09,.42,.06),"f2c463"],[Vector3(0,-.265,.05),Vector3(.29,.09,.06),"f2c463"]]:
			b.box(flag,part[1],part[0],Color(part[2])).material_override=b.block_mat(Color(part[2]))
		act(flag,"flag")
		piece("ice","",Vector3(x,0,.34),"guard",side)
		for j in 3: mote(Vector3(side*(.58+j*.13),.45,.47),j,"fad37a")
	piece("boss","",Vector3(0,.38,-.09),"king")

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
	piece("drop","water",Vector3(.88,.11,.16),"bishop")
	for j in 8:   # 분수가 높이 솟을 때 흩어지는 물방울
		act(b.glow_box(b.terrain,Vector3(.07,.1,.07),Vector3.ZERO,Color("d6f5ff" if j%2 else "8fdcff")),"jet",j)
	for j in 12:   # 비숍 둘레로 번지는 물결 고리
		act(b.glow_box(b.terrain,Vector3(.13,.02,.05),Vector3.ZERO,Color("c4efff")),"ring",j)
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
		"tutorial": move_training(tick)
		"normal": move_gate(tick)
		"pond": move_garden(tick)
		"elec": move_ridge(tick)
		"lava": move_canyon(tick)
		"mix": move_throne(tick)

# 도미노가 차례로 넘어가 폰을 툭 치고, 하나씩 다시 일어섬
func move_training(tick: int) -> void:
	var j := 0
	for node in b.terrain.get_children():
		if not node.has_meta("lean"): continue
		var fall := pow(clampf((tick-5-j*3)/4.,0,1),2.)
		var back := smoothstep(0,1,(tick-22-(2-j)*2)/6.)
		node.get_node("tilt").rotation.z=-float(node.get_meta("lean"))-[.2,.29,.33][j]*fall*(1.-back)
		j+=1
	for n in acts("target"):
		var age := maxf(0,tick-14)
		n.rotation.z=-.34*sin(age*.95)*exp(-age*.17) if tick<34 else 0.
	for n in acts("leaf"):
		n.position=n.get_meta("home")+Vector3(.035*(1+n.get_meta("order"))*sin(TAU*tick/FRAMES+signf(n.get_meta("home").x)),0,0)

# 스위치가 눌리면 쇠사슬이 출렁이고 문이 쿵 내려갔다가 천천히 올라옴
func move_gate(tick: int) -> void:
	var press := smoothstep(4,6,tick)-smoothstep(20,23,tick)
	b.sw_nodes[0][0].position.y=.075-.065*press
	var down := pow(clampf((tick-7)/5.,0,1),2.)-smoothstep(21,33,tick)
	b.door_nodes[0].position.y=-.42*down   # 받침 밑으로 삐져나오지 않을 만큼만 내리고 나머지는 눌러서 숨김
	b.door_nodes[0].scale.y=1.-.5*down
	for n in acts("chain"):
		var k:int=n.get_meta("order")
		n.position=n.get_meta("home")+Vector3.UP*.05*sin(k*1.1+tick*1.3)*hump(tick,6,32)*(1. if tick<16 else .5)
	for n in acts("dust"):
		var k:int=n.get_meta("order")
		var age:=(tick-12)/7.
		n.visible=age>=0 and age<1
		n.position=Vector3((k-2.5)*(.2+.13*age),.05+.24*age,.38+.1*age)
		n.scale=Vector3.ONE*maxf(.05,1.-age)
	sway("flag",tick,.1)

# 분수가 높이 솟고, 비숍이 선 돌이 물결 따라 오르내림
func move_garden(tick: int) -> void:
	for n in b.terrain.get_children():
		if n.has_meta("fall"):
			var j:int=n.get_meta("fall")
			n.position=Vector3(-.51+j*.255,-.04-.34*fposmod(tick/9.+j*.41,1.),1.051)
		if n.has_meta("spill"):
			var j:int=n.get_meta("spill")
			var t:=fposmod(tick/9.+j*.5,1.)
			n.position=Vector3(-.79+(.27+.13*t)*(-1 if j<2 else 1),.73-.49*t*t,-.07)
	for n in acts("jet"):
		var j:int=n.get_meta("order")
		var t:=(tick-6-j*1.1)/11.
		n.visible=t>=0 and t<=1
		n.position=Vector3(-.79+(j%4-1.5)*.24*t,.8+2.05*t-2.25*t*t,-.14+.1*(j%3))
	for n in acts("bishop"):
		n.position=n.get_meta("home")+Vector3.UP*(.05*sin(TAU*tick/18.)+.13*hump(tick,24,30))
		n.rotation.z=.05*sin(TAU*tick/18.+1.)
	for n in acts("ring"):   # 비숍이 내려앉을 때
		var t:=fposmod(tick-30,FRAMES)/9.
		var a:float=n.get_meta("order")*TAU/12.
		n.visible=t<1
		n.position=Vector3(.88+cos(a)*(.36+.3*t),.04,.16+sin(a)*(.36+.3*t))
		n.rotation.y=PI*.5-a
		n.scale=Vector3.ONE*(1.-.7*t)

# 왼쪽 낙뢰석에 번개 → 전류가 오른쪽으로 → 이어서 오른쪽 낙뢰석에 번개 → 왼쪽으로. 지나갈 때마다 룩이 감전
func move_ridge(tick: int) -> void:
	var right := tick>=20
	var age := tick-(25 if right else 7)
	var way := -1. if right else 1.
	for node in b.terrain.get_children():
		if node.has_meta("strike"):
			var mine:bool=(node.get_meta("strike")==1)==right
			var flash:float=[.045,.16,.75,.36,.17,.055][age+2] if mine and age>=-2 and age<=3 else 0.
			for face in node.get_children():
				var base:Color=face.get_meta("base")
				face.material_override=b.block_mat(base.lerp(Color("bceaff"),flash))
		if node.has_meta("arc"):
			var branch:int=node.get_meta("branch")
			var home:Vector3=node.get_meta("home")
			node.visible=(age==-1 and branch==0 and node.get_meta("arc")<=3) or age==0 or (age==1 and branch==0)
			node.position=Vector3(home.x*way,home.y-(.24 if right else 0.),home.z)   # 오른쪽은 화면에서 더 높아 조금 내림
			node.rotation.z=float(node.get_meta("turn"))*way
			node.scale.x=1.35 if age==0 else .67
			node.material_override.albedo_color=Color("f3ffff") if age==0 and branch==0 else Color("94bbec")
		if node.has_meta("shard"):
			var j:int=node.get_meta("shard")
			node.visible=age>=0 and age<=3
			var radius:=.08+.114*age
			node.position=Vector3((-1.57+cos(.3+j*.61)*radius)*way,.65+sin(.3+j*.61)*radius-.029*age*age,.16)
		if node.has_meta("spark"):
			var step:=float(age-1)-.52*float(node.get_meta("spark"))
			node.visible=step>=0 and step<=7
			var x:=-1.53+step*.456
			var drop:=1.-clampf(step,0.,1.)
			node.position=Vector3(x*way,.066+.55*drop*drop,.5-.32*drop)
	for n in acts("rook"):
		var hit:=hump(age,3,8)
		n.position=n.get_meta("home")+Vector3(.03*(1 if tick%2 else -1)*(1. if hit>.05 else 0.),.16*hit,0)
		glow(n,Color("fffbe0"),.55*hit if tick%2==0 else .2*hit)

# 기물 전체를 잠깐 밝게
func glow(n: Node3D, to: Color, amount: float) -> void:
	for face in n.find_children("*","MeshInstance3D",true,false):
		var m=face.material_override
		if not m is ShaderMaterial: continue
		if not face.has_meta("base"): face.set_meta("base",m.get_shader_parameter("col"))
		var base=face.get_meta("base")
		if base is Color: face.material_override=b.block_mat(base.lerp(to,amount))

# 석탄에 불이 붙고, 용암이 한 번 크게 터지면 나이트가 앞발을 들고 일어섬
func move_canyon(tick: int) -> void:
	for n in acts("flame"):
		var k:int=n.get_meta("order")
		var heat:=.35+.65*hump(tick,8,30)
		n.scale=Vector3.ONE*maxf(.05,heat*(.75+.35*sin(TAU*tick/6.+k*2.1)))
		n.position=n.get_meta("home")+Vector3(0,.13*heat*(.5+.5*sin(TAU*tick/9.+k*1.7)),0)
	for n in acts("burst"):
		var k:int=n.get_meta("order")
		var t:=(tick-11-(k%3))/10.
		n.visible=t>=0 and t<=1
		n.position=Vector3(.02+(k-4)*.2*t,.05+4.2*t*(1.-t)*(.62+.13*(k%4)),.35+.05*(k%3))
		n.scale=Vector3.ONE*(1.15-.5*t)
	for n in acts("knight"):
		var rear:=smoothstep(12,16,tick)-smoothstep(21,24,tick)
		n.position=n.get_meta("home")+Vector3(.08*rear,.07*rear+.05*hump(tick,24,27),0)
		n.rotation.z=-.3*rear+.035*sin(tick*2.1)*rear

# 킹이 솟았다가 쿵 내려앉으면 양옆 룩이 튀어 오르고, 왕관이 번쩍임
func move_throne(tick: int) -> void:
	for n in acts("king"):
		var up:=smoothstep(5,11,tick)*(1.-pow(clampf((tick-13)/2.,0,1),2.))
		n.position=n.get_meta("home")+Vector3.UP*.17*up
	for n in acts("guard"):
		var side:int=n.get_meta("order")
		n.position=n.get_meta("home")+Vector3.UP*(.2*hump(tick,15,20)+.06*hump(tick,20,23))
		n.rotation.z=-.16*side*hump(tick,24,34)*-1.   # 왕 쪽으로 고개 숙임
	sway("flag",tick,.09)
	var flash:=maxf(hump(tick,15,20),.8*hump(tick,27,32))
	for n in b.terrain.get_children():
		if n.has_meta("glint"): n.free()
	if flash>.01:
		for size in [Vector3(.39,.06,.06),Vector3(.06,.39,.06)]:
			var glint:=b.glow_box(b.terrain,size*flash,Vector3(.21,2.10,.11),Color("#fffad4"))
			glint.set_meta("glint",true)
