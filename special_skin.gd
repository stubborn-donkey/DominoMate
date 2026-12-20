extends RefCounted
const Art=preload("res://domino_skin.gd")
const D=Color("24172d")
static var icons := {}

static func build(tilt: Node3D, p: Dictionary, tier: int) -> Node3D:
	var r=Node3D.new()
	tilt.add_child(r)
	r.position.x=-.16
	r.rotation.y=PI/2
	var big=p.k=="big"
	var shape=[[-.37,0],[.37,0],[.45,.08],[.45,2.52],[.37,2.6],[-.37,2.6],[-.45,2.52],[-.45,.08]]
	if not big:
		shape=[[-.285,0],[.285,0],[.35,.065],[.35,.43],[.40,.56],[.92,1.045],[.91,1.33],[.84,1.4],[.56,1.4],[.10,.955],[-.10,.955],[-.56,1.4],[-.84,1.4],[-.91,1.33],[-.92,1.045],[-.40,.56],[-.35,.43],[-.35,.065]]
	var e=Art.ELEMENTS.find(p.el)
	if tier==2 and e>0:
		relic_body(r,shape,big,e)
	else:
		basic_body(r,shape,big,e,tier,p.el)
	return r

# 한 칸과 같은 문양을 잘라 재사용한다.
static func emblem(e: int, final: bool):
	var key=Vector2i(e,int(final))
	if not icons.has(key):
		var mat=(Art.relic.face(e) if final else Art.face_material(e,0)).duplicate()
		var region=Rect2i(2,20,28,24) if final else Rect2i(5,21,22,22)
		mat.albedo_texture=ImageTexture.create_from_image(mat.albedo_texture.get_image().get_region(region))
		icons[key]=mat
	return icons[key]

static func basic_body(r,shape,big,e,tier,el):
	Pieces._part(r,Pieces.extrude(shape,.16),Rules.EL[el].c)
	if tier>0:
		for side in [-1,1]:
			for y in [.13,2.47 if big else 1.21]:
				var x=(.435 if big else (.34 if y<.5 else .91))*side
				plate(r,x,y,0,.07,.17,.34,"79432d")
				plate(r,x,y,0,.08,.082,.356,"ffcd52",0,true)
	for s in [-1,1]:
		var z=s*.166
		if big:
			for a in [-1,1]:
				Art.box(r,D,.155*a,2.07+.21*a,z,.207,.207,.012)
				Art.box(r,D,.45*a,2.07+.21*a,0,.014,.12,.12)
			Art.box(r,D,0,1.49,z,.7,.062,.012)
		else:
			for a in [-1,1]:Art.box(r,D,.68*a,1.18,z,.185,.185,.012)
			Art.box(r,D,0,.65,z,.47,.055,.012)
			for a in [-1,1]:
				Art.box(r,D,.3*a,.72,z,.226,.05,.012)
				var band=r.get_child(-1)
				band.rotation.z=a*.74
		if e>0 or tier==2:
			var icon=MeshInstance3D.new()
			icon.mesh=QuadMesh.new()
			icon.position=Vector3(0,.73 if big else .32,s*.173)
			icon.material_override=emblem(e,tier==2)
			icon.mesh.size=Vector2.ONE*(.64 if big else .49)
			icon.rotation.y=PI if s<0 else 0
			icon.cast_shadow=0
			r.add_child(icon)

static func relic_body(r,shape,big,e):
	var pal=Art.relic.PAL[e]
	var hull=Pieces._part(r,Pieces.extrude(shape,.16),Color(pal[0]))
	if e!=3:
		var sm=hull.material_override.duplicate()
		sm.shader=preload("res://domino_crystal.gdshader")
		sm.set_shader_parameter("col",Color(pal[0]))
		hull.material_override=sm
	var mat=emblem(e,true)
	for s in [-1,1]:
		var q=MeshInstance3D.new()
		q.mesh=QuadMesh.new()
		q.mesh.size=Vector2(.81,.72) if big else Vector2(.64,.56)
		q.position=Vector3(0,.74 if big else .345,s*.192)
		q.rotation.y=PI if s<0 else 0
		q.material_override=mat
		q.cast_shadow=0
		r.add_child(q)
		for a in [-1,1]:
			var x=.157*a if big else .68*a
			var y=2.04+.227*a if big else 1.18
			for i in 3:
				var w=[.298,.228,.115][i] if big else [.26,.201,.104][i]
				plate(r,x,y,s*(.176+.009*i),w,w,.013,pal[[3,2,5][i]],0,true)
			if not big:
				plate(r,.32*a,.85,.17*s,.53,.077,.017,pal[2],a*.72)
				plate(r,.32*a,.85,.18*s,.52,.038,.013,pal[4],a*.72,true)
			else:
				for j in 5:
					var y0=1.54+j*.185
					var xx=.363-.051*(j%2) if e==1 else .362
					plate(r,xx*a,y0,s*.17,.044,.21,.012,pal[3 if j%2 else 4],a*(.31 if j%2 else -.31) if e==1 else 0.,true)
		plate(r,0,1.387 if big else .675,.174*s,.69 if big else .49,.048,.018,pal[3],0,true)
		if big:
			for j in [-1,1]:
				plate(r,.20*j,1.29,s*.18,.21,.047,.015,pal[4],0,true)
		var x=.45*s if big else .91*s
		var y=2.6 if big else 1.4
		match e:
			1:
				for j in (7 if big else 2):
					plate(r,(.446 if big else .343)*s,.19+j*.348,0,.079,.294,.343,pal[1+j%2])
					plate(r,(.446 if big else .343)*s,.34+j*.348,0,.081,.041,.352,pal[4],0,true)
				plate(r,x-.04*s,y-.11,0,.153,.25,.36,pal[2],-.14*s)
				plate(r,x-.047*s,y-.095,0,.165,.059,.371,pal[3],-.14*s,true)
				plate(r,x-.226*s,y+.006,0,.15,.056,.24,pal[4],0,true)
			2:
				for j in (5 if big else 1):
					plate(r,(.443 if big else .357)*s,.26+j*.445,0,.088,.35,.26,pal[3+j%2],-.15*s)
				var fin=Pieces._part(r,Pieces.extrude([[-.082,-.19],[.083,-.12],[.073,.094],[0,.21],[-.081,.05]],.115),Color(pal[4]),Vector3(x-.036*s,y-.133,0))
				fin.rotation.z=-s*.22
				plate(r,x-.19*s,y,.0,.13,.049,.22,pal[5],0,true)
			3:
				for j in (4 if big else 1):
					plate(r,(.45 if big else .35)*s,.23+j*.67,0,.087,.237,.36,pal[2])
					plate(r,(.45 if big else .35)*s,.23+j*.67,0,.094,.085,.38,pal[4],0,true)
				plate(r,x-.03*s,y-.12,0,.16,.264,.36,pal[2])
				plate(r,x-.03*s,y-.066,0,.18,.074,.383,pal[4],0,true)
				plate(r,x-.20*s,y+.017,0,.127,.095,.18,pal[4],0,true)
static func plate(r,x,y,z,w,h,d,c,angle=0.,glow=false):
	Pieces._box(r,Vector3(w,h,d),Color(c),Vector3(x,y,z),Vector3(0,0,angle),glow)
