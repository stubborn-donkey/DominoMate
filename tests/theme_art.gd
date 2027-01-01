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
		b.yaw = -0.36
		b.size = 4.23 if Rules.THEME_ORDER[i] in ["normal","mix","elec"] else 4.0
		b.terrain.scale.y = 0.93
		b.apply_camera(SIZE)
		build(Rules.THEME_ORDER[i])
		var th = Rules.THEME_ORDER[i]
		var crop := Rect2i(Vector2i.ZERO,pic)
		for tick in 24:
			animate(th, tick)
			for n in b.terrain.get_children():
				if n.has_meta("water"):
					n.material_override = b.liquid_mat(th=="lava",0,tick/2,n.get_meta("water"))
				if n.has_meta("fire"):
					var j = n.get_meta("fire")
					var t = fposmod(tick/24.0+j*0.37,1.0)
					n.position = Vector3(-1.6+j*0.17+sin(t*6+j)*0.1,0.49+t*1.02,0.19)
					n.scale = Vector3.ONE*(1.2-0.87*t)
			for j in (3 if tick==0 else 1):
				await RenderingServer.frame_post_draw
			var img = vp.get_texture().get_image()
			if tick==0:
				var used=img.get_used_rect()
				crop.position.y = used.position.y+(used.size.y-pic.y)/2
				print(th," ",used," ",crop)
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

func build(th:String) -> void:
	var palette := {
		"tutorial":["#a6c096","#6c9874"], "normal":["#a39285","#796961"],
		"pond":["#4eb4e3","#3684bc"], "elec":["#697289","#40455c"],
		"lava":["#a44d39","#793735"], "mix":["#9e5d77","#653e64"]
	}
	box(Vector3(0,-0.32,0),Vector3(3.91,0.25,1.91),"#302235")
	for x in 4:
		for z in 2:
			var pos := Vector3(x-1.5,0,z-0.5)
			box(pos-Vector3.UP*0.13,Vector3(0.99,0.26,0.99),palette[th][(x+z)%2])
			if th in ["pond","lava"]:
				b.floor_plane(b.terrain,Vector2.ONE,pos+Vector3.UP*0.01,b.liquid_mat(th=="lava",0,1,x+z)).set_meta("water",x+z)
	match th:
		"tutorial":
			tile(-1.57,0.12,"",0.44)
			tile(-0.63,0.12,"",0.18)
			tile(0.18,0.12,"")
			piece("slime","",Vector3(1.28,0,0.08))
		"normal":
			b.make_switch(Vector3(-1.15,0,0.4))
			b.make_door(Vector3(0.68,0,-0.19),0,0)
			for x in [0.02,1.34]:
				for j in 4:
					box(Vector3(x,0.17+j*0.34,-0.19),Vector3(0.42,0.33,0.69),"#a49b98" if j%2 else "#756c79")
			box(Vector3(0.68,1.44,-0.19),Vector3(1.95,0.2,0.79),"#d7c5a6")
			box(Vector3(0.68,1.41,0.23),Vector3(0.24,0.27,0.09),"#ffc43d")
			b.make_rock(Vector3(-1.41,0,-0.51),0,0)
		"pond":
			garden()
		"elec":
			b.m = Rules.parse_level({th="elec",map=["====","===="]},[])
			for x in 4:
				b.make_wire(Vector3(x-1.5,0,0.5),x,1)
			for j in 9:
				var h:float=[.48,.88,.52,.28,.57,.78,1.17,.79,.44][j]
				box(Vector3((j-4)*.41,h/2,-.52),Vector3(.43,h,.53),"#48435e" if j%2 else "#35314a")
				box(Vector3((j-4)*.41,h,-.52),Vector3(.43,.06,.53),"#8581a1")
				box(Vector3((j-4)*.4,1.81+.09*sin(j*2.),-.71),Vector3(.64,.22,.42),"#45415c")
			for j in 10:
				var bolt=b.glow_box(b.terrain,Vector3(.12 if j!=4 else .33,.13,.09),Vector3(-.92-.064*j+(.24 if j>4 else .11 if j==4 else 0.),1.87-j*.116,-.17),Color("#e4faff"))
				bolt.set_meta("bolt",true)
			tile(0,0,"elec")
			for j in 3:
				var spark := b.glow_box(b.terrain,Vector3(.24,.08,.105),Vector3(0,.115,.5),Color("#ffea78" if j else "#efffff"))
				spark.set_meta("spark",j)
		"lava":
			b.make_woodpile(b.terrain,Vector3(-1.17,0.03,0.18),Vector2i.ZERO)
			piece("iron","fire",Vector3(0.87,0.04,-0.1))
			for j in 7:
				b.glow_box(b.terrain,Vector3(0.11,0.14,0.1),Vector3(-1.6+j*0.17,0.62+(j*5%7)*0.11,0.19),Color("#ffdb54" if j%2 else "#ff6722")).set_meta("fire",j)
		"mix":
			box(Vector3(0,0.06,0),Vector3(1.95,0.12,1.88),"#e8ab3b")
			box(Vector3(0,0.15,0),Vector3(1.79,0.08,1.85),"#942c45")
			piece("boss","",Vector3(0,0.19,0.12))
			for x in [-1.48,1.48]:
				piece("ice","",Vector3(x,0,-0.34))

# 한 주기 안에 순서대로 움직인다. 게임판의 스위치와 기물에는 영향을 주지 않는다.
func garden() -> void:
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
				if node.has_meta("bolt"): node.visible=tick in [0,1,9,11,12,13,14]
				if node.has_meta("spark"):
					var step := float(tick - 11) - .52 * float(node.get_meta("spark"))
					node.visible = step >= 0 and step <= 7
					node.position.x = (step / 7.0 - .5) * 3.5
		"mix":
			var flash := sin(PI * clampf((tick - 17) / 6.0, 0, 1))
			for n in b.terrain.get_children():
				if n.has_meta("glint"):
					n.free()
			if flash > .01:
				for size in [Vector3(.39,.06,.06), Vector3(.06,.39,.06)]:
					var glint := b.glow_box(b.terrain,size * flash,Vector3(.21,1.94,.26),Color("#fffad4"))
					glint.set_meta("glint",true)
