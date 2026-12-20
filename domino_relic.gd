extends RefCounted
const INK="151329"
const PAL=[
	["fff4d3","c39761","754538","ef9e29","ffdd74","fffae3"],
	["492437","2d192d","1b1628","ec3316","ff8b1c","fff182"],
	["0f5188","13316d","101c4b","078cd3","40ebff","dfffff"],
	["373851","232236","141328","de7314","ffce21","fffed2"]]
const SIGNS=[
	["......x......","x....xyx....x","yx..xywyx..xy","yyxxyyyyyxxyy","oyyyyooyyyyyo","xoyyoowooyyox",".oyyyooyyyyo.",".ooooooooooo.",".xxxxxxxxxxx.",".ywwyyyywwwy.",".ooooooooooo."],
	["......o......",".....oyo.....",".....oyyo....","..o.ooyyo....","..yooyyyoo.o.",".oyyyyyyyyyo.",".oyyyywyyyyo.",".oyyywwwyyyo.",".ooywwwywyo..","..ooywwyyo...","....ooooo...."],
	["......y......",".....ywy.....","....ywwyy....","...ywwwyyo...","..ywwwyyooo..",".ywwwyyooooo.",".ywwyyoooooy.",".ywyyoooooyy.","..yyoooooyy..","...yyyyyyy...",".....yyy....."],
	[".....yyyyyyy.","....ywwyyyy..","...ywwyyy....","..ywwyyy.....",".ywwyyyyyyyy.","yyyyyyyyyyy..",".....yyyy....","....yyyy.....","...yyy.......","..yy.........",".y..........."]]
var mats={}
var im
func rect(x,y,w,h,c):
	im.fill_rect(Rect2i(x,y,w,h),Color(c))
func face(e):
	if mats.has(e):return mats[e]
	var p=PAL[e]
	im=Image.create(32,50,false,Image.FORMAT_RGBA8)
	for s in [0,1]:
		for j in 4:
			var x=2+j if s==0 else 28-j
			if e==0:
				rect(x,5-j,2,8,p[3])
				rect(x,39+j,2,6,p[4])
			if e==1:
				rect(x,12+j*2,2,3,p[3])
				rect(x,45-j*2,2,3,p[4])
			if e==2:
				rect(x,4+j*2,2,4,p[4 if j==0 else 3])
				rect(x,37+j*2,2,6,p[3])
			if e==3:
				rect(x,5+j,2,2,p[4])
				rect(x,44-j,2,2,p[4])
	for j in 2:
		rect(6,16+j,20,1,p[2] if j==0 else p[3])
	rect(11,4,10,10,p[3])
	rect(12,5,8,8,INK)
	rect(14,7,4,4,p[5] if e else "a72746")
	for outline in [true,false]:
		for y in 11:
			for x in 13:
				var c=SIGNS[e][y][x]
				if c==".":continue
				if e==0:continue
				var a=3+x*2
				var b=21+y*2
				if outline:rect(a-1,b-1,4,4,INK)
				else:rect(a,b,2,2,{"x":INK,"o":p[3],"y":p[4],"w":p[5]}[c])
	if e==0:
		for y in 11:
			for x in 13:
				var c=SIGNS[0][y][x]
				if c!=".":rect(10+x,27+y,1,1,{"x":p[2],"o":p[2],"y":p[3],"w":"ac2847"}[c])
		rect(9,39,15,1,p[2])
	var m=StandardMaterial3D.new()
	m.albedo_texture=ImageTexture.create_from_image(im)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mats[e]=m
	return m
func apply(body,e):
	var hull=body.get_child(0)
	var p=PAL[e]
	hull.material_override=Pieces.mat(Color(p[0]))
	if e==1 or e==2:
		var mat=hull.material_override.duplicate()
		mat.shader=preload("res://domino_crystal.gdshader")
		mat.set_shader_parameter("col",Color(p[0]))
		hull.material_override=mat
	hull.set_meta("base_material",hull.material_override)
	for s in [-1,1]:
		var x=.437*s
		match e:
			0:
				for y in [.13,1.27]:
					box(body,x,y,.066,.14,.34,p[2])
					box(body,x,y+.04,.075,.038,.35,p[4])
			1:
				for j in 4:
					var y=.21+j*.32
					box(body,x,y,.071,.285,.33,p[1] if j%2 else p[2])
					if j<3:box(body,x,y+.158,.057,.04,.32,p[4],true)
			2:
				for j in 3:
					var y=.29+j*.4
					Pieces._box(body,Vector3(.07,.30,.15),Color(p[3+j%2]),Vector3(x,y,0),Vector3(.48,0,0))
				box(body,x,1.21,.08,.14,.32,p[4])
			3:
				for y in [.22,1.18]:
					box(body,x,y,.082,.23,.37,p[2])
					box(body,x,y,.09,.085,.38,p[4],true)
				box(body,x,.70,.044,.71,.065,p[3])
	if e==0:
		for j in [-1,0,1]:box(body,j*.23,1.395,.095,.056 if j else .11,.18,p[3])
	elif e==2:
		for j in [-1,0,1]:box(body,j*.18,1.402,.13,.046,.13,p[5 if not j else 3])
	else:box(body,0,1.4,.38,.032,.13,p[4],true)
func box(body,x,y,w,h,d,c,glow=false):
	Pieces._box(body,Vector3(w,h,d),Color(c),Vector3(x,y,0),Vector3.ZERO,glow)
