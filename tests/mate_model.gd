extends RefCounted
const Geo=preload("res://title_geometry.gd")
const ink=Color("18101d")
const cream=Color("faf0ce")
const gold=Color("facb42")
const edge=Color("fff0a0")
const bronze=Color("ba7124")
const blue=Color("3c8cd9")
const sky=Color("9fe0ff")
var g
func box(x,y,z,w,h,d,c):
	g.box(Vector3(x,y,z),Vector3(w,h,d),c)

func diamond(x,y,z,w,h,c):
	for s in [-1,1]:
		g.tri(Vector3(x,y-h,z),Vector3(x+s*w,y,z),Vector3(x,y+h,z),c if s<0 else c.darkened(.22))

func mantle(torn):
	for side in [-1,1]:
		for j in 8:
			var v=[]
			for k in [j,j+1]:
				var u=k/8.
				var fold=k%2
				var tear=[.06,.4,.16,.32,.1,.67,.29,.45][j] if torn else 0.
				v.append(Vector3(side*(.12+.58*u),1.67-.21*u,-.27-.12*u))
				v.append(Vector3(side*(.32+.91*u),.04+tear+.12*u,-.75+u*.52+fold*.13))
			var c=[Color("20213b"),Color("2a365c"),Color("202240"),Color("455e87")][j%4]
			if torn: c=c.darkened(.19)
			g.quad(v[0],v[1],v[3],v[2],c)
			if not torn or j<3:
				g.quad(v[1],v[3],v[3].lerp(v[2],.04),v[1].lerp(v[0],.04),bronze)
			if j==7:
				g.quad(v[2],v[3],v[3]+Vector3(-side*.035,0,.02),v[2]+Vector3(-side*.035,0,.02),gold)
		if torn and side<0: continue
		box(side*.59,1.48,.02,.16,.22,.51,Color("253660"))
		box(side*.59,1.57,.02,.17,.054,.53,gold)

func crown(kind):
	var ruined=kind==2
	var relic=true
	g.pose=Transform3D(Basis.IDENTITY,Vector3(0,1.82,0))
	var w=.58
	var cut_width=.37 if ruined else 0.
	box(cut_width/2,.11,0,2*w-cut_width,.24,.75,bronze)
	box(cut_width/2,.14,0,2*w+.04-cut_width,.115,.79,gold)
	box(cut_width/2,.23,0,2*w+.06-cut_width,.045,.83,edge)
	if ruined:
		g.tri(Vector3(-.21,.01,.38),Vector3(-.37,.09,.38),Vector3(-.21,.15,.38),bronze)
		g.tri(Vector3(-.21,.16,.4),Vector3(-.31,.26,.4),Vector3(-.21,.24,.4),gold)
	for s in [1,-1]:
		for j in [-1,0,1]:
			var x=j*w*.74
			var h=.75 if j==0 else .59
			if relic: h=.88 if j==0 else .42
			if ruined and j==-1: continue
			if ruined and j==0:
				var a=Vector3(-.26,.23,s*.37)
				var b=Vector3(.26,.23,s*.37)
				var cut=Vector3(-.145,.61,s*.42)
				var notch=Vector3(-.025,.42,s*.45)
				g.tri(cut,notch,cut+Vector3(.055,-.024,0),edge)
				g.tri(notch,Vector3(.14,.51,s*.42),Vector3(.09,.54,s*.42),gold)
				g.quad(a,cut,notch,Vector3(0,.23,s*.45),gold)
				g.quad(Vector3(0,.23,s*.45),notch,Vector3(.14,.51,s*.42),b,bronze)
				continue
			var tip=Vector3(j*w*1.19,h,s*.42)
			var mid=Vector3(x,.23,s*.45)
			g.tri(Vector3(x-w*.45,.23,s*.37),mid,tip,gold)
			g.tri(mid,Vector3(x+w*.45,.23,s*.37),tip,bronze)
			if h>.4: box(tip.x,h,tip.z,.076,.076,.076,edge)
		if not ruined or s>0: box(s*w,.35,0,.073,.27,.45,bronze)
		diamond(0,.28,s*.47,.19,.23,edge)
		diamond(0,.28,s*.48,.13,.17,blue if relic else Color("e8323c"))
		box(-.025,.34,s*.49,.042,.045,.014,cream)
	g.pose=Transform3D.IDENTITY

func drape(style,torn):
	var wide=style==3
	var colors=["253971","466dd4","739bf3","304fa3"] if style!=2 else ["801d3c","c83b50","ff8061","aa2945"]
	for side in [-1,1]:
		for j in 4:
			var v=[]
			for k in [j,j+1]:
				var u=k*.25
				v.append(Vector3(side*(.51+(.35 if wide else .23)*u),1.52-.14*u,.32-.1*u))
				v.append(Vector3(side*(.49+(.71 if wide else .55)*u),.79-.13*u,.41-.13*u+.09*(k%2)))
				v.append(Vector3(side*(.45+(.94 if wide else .8)*u),.11+([.02,.29,.05,.16,.02][k] if torn else .06*u),.17-.24*u))
			g.quad(v[0],v[1],v[4],v[3],Color(colors[j]))
			g.quad(v[1],v[2],v[5],v[4],Color(colors[j]).darkened(.15))
			if wide:
				if j==3:
					for i in [3,4]:
						var a=v[i]+Vector3.BACK*.018
						var b=v[i+1]+Vector3.BACK*.018
						var hem=Vector3(side*.066,0,0)
						g.quad(a,b,b+hem,a+hem,gold)
				if not torn:
					g.quad(v[2],v[5],v[5]+Vector3.DOWN*.054,v[2]+Vector3.DOWN*.054,gold)
			g.quad(v[0],v[3],v[3]+Vector3.UP*.07,v[0]+Vector3.UP*.07,gold)
		diamond(side*.61,1.48,.43,.09,.11,bronze)
		diamond(side*.61,1.49,.45,.07,.088,edge)
		diamond(side*.61,1.49,.46,.038,.055,blue)

func model(kind,style=0):
	g=Geo.new()
	var relic=true
	var d=.39 if relic else .25
	if kind==2:
		var pts=[Vector2(-.54,.6),Vector2(-.33,.51),Vector2(-.38,.35),Vector2(-.19,.24),Vector2(-.23,0),Vector2(.54,0),Vector2(.54,1.86),Vector2(-.54,1.86)]
		for i in pts.size():
			var a=Vector3(pts[i].x,1.86-pts[i].y,d)
			var b=Vector3(pts[(i+1)%8].x,1.86-pts[(i+1)%8].y,d)
			g.tri(Vector3(.18,1.02,d),a,b,cream)
			g.quad(a,b,b-Vector3.BACK*2*d,a-Vector3.BACK*2*d,Color("aa9072") if i<4 else Color("e5cfa1"))
	else:
		box(0,.93,0,1.08,1.86,d*2,cream)
		box(0,.89,0,1.16,1.68,d*1.98,Color("e5cfa1"))
		box(0,.94,d+.003,1.08,1.72,.012,cream)
	box(0,.91,d+.016,1.08,.062,.02,ink)
	if style:
		drape(style,kind==2)
		# Mantle seen from the throne room reverse angle.
		for j in 12:
			var v=[]
			for k in [j,j+1]:
				var u=(k-6)/6.
				var tear=[.15,.04,.22,.07,.29,.02,.12,.33,.1,.18,.04,.2,.1][k] if kind==2 else .05
				v.append(Vector3(u*.87,1.61-.12*abs(u),-.45))
				v.append(Vector3(u*1.39,tear,-.76+.25*abs(u)+.10*(k%2)))
			g.quad(v[0],v[1],v[3],v[2],Color("3459ad") if j%2 else Color("213c82"))
			g.quad(v[0],v[2],v[2]+Vector3.UP*.05,v[0]+Vector3.UP*.05,gold)
			if kind!=2: g.quad(v[1],v[3],v[3]+Vector3.DOWN*.05,v[1]+Vector3.DOWN*.05,gold)
	elif kind!=0: mantle(kind==2)
	if relic:
		for s in [-1,1]:
			var loss=.61 if kind==2 and s<0 else 0.
			box(.51*s,.9-loss/2,d+.02,.068,1.79-loss,.06,bronze)
			box(.49*s,.9-loss/2,d+.055,.02,1.77-loss,.02,edge)
			diamond(0,.91+.48*s,d+.062,.18,.23,bronze)
			diamond(0,.91+.48*s,d+.072,.092,.15,blue)
		box(0,.91,d+.06,.97,.067,.03,blue)
		box(0,.91,d+.08,.96,.024,.016,sky)
		box(0,.075,0,1.2,.13,.85,gold)
		if kind==2:
			for p in [[-.35,1.37,-.21,1.25],[-.21,1.25,-.32,1.14],[-.32,1.14,-.2,.95],[-.21,1.25,-.07,1.22]]:
				var a=Vector3(p[0],p[1],d+.05)
				var b=Vector3(p[2],p[3],d+.05)
				g.quad(a,b,b+Vector3.RIGHT*.028,a+Vector3.RIGHT*.045,Color("5c5560"))
	crown(kind)
	var obj=MeshInstance3D.new()
	obj.mesh=g.finish()
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	obj.material_override=mat
	obj.rotation.y=-.43
	return obj
