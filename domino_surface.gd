extends RefCounted

const SURFACE_SHADER = preload("res://domino_surface.gdshader")

func update(body, el, age, tier, seed):
	if body.has_meta("rest"):
		body.transform=body.get_meta("rest")
	var hull=body.get_child(0)
	if body.has_meta("accent"):body.get_meta("accent").hide()
	if age<0 or age>1.38 or (tier==0 and el==""):
		if hull.has_meta("surface"):
			hull.material_override=hull.get_meta("base_material")
		return
	var f=(1.-smoothstep(1.,1.38,age))*smoothstep(0.,.15,age)
	if el=="water":
		if not body.has_meta("rest"):body.set_meta("rest",body.transform)
		var s=sin(age*10.+.3)*.18*f
		var lag=(-.145*sin(age*6.2)-.045*sin(age*12.))*f
		var wave=Basis(Vector3(1.+s*.65,0,0),Vector3(lag,1.-s*.7,.10*f*sin(age*9.-1.)),Vector3(0,0,1.+s))
		body.transform=Transform3D(wave,Vector3.ZERO)*body.transform
	if not hull.has_meta("surface"):
		var material=ShaderMaterial.new()
		material.shader=SURFACE_SHADER
		material.set_shader_parameter("tier",tier)
		material.set_shader_parameter("col",hull.material_override.get_shader_parameter("col"))
		material.set_shader_parameter("element",["fire","water","elec",""].find(el))
		hull.set_meta("surface",material)
	hull.material_override=hull.get_meta("surface")
	hull.material_override.set_shader_parameter("beat",age)
	hull.material_override.set_shader_parameter("power",f)
	if f>.04:
		if not body.has_meta("accent"):
			var accent=preload("res://domino_fx.gd").new()
			body.add_child(accent)
			body.set_meta("accent",accent)
			accent.prepare()
		emit_detail(body.get_meta("accent"),el,age,f,seed,tier)

func emit_detail(fx,el,t,f,seed,tier):
	fx.used=0
	var up=fx.global_basis.inverse()*Vector3.UP
	var outward=Vector3.FORWARD
	if el=="fire":
		for j in 6:
			var side=1 if j%2 else -1
			var phase=t*13.+seed*2.3+j*4.
			var base=Vector3(side*.419,.34+.335*floor(j*.5),-.166)
			var height=(1.+.16*tier)*f*(.32+.105*sin(phase)+.052*cos(phase*1.65))
			if tier==0:
				var v=up*height
				fx.stroke(base,base+v*.55,.125*f,Color("fa4011"))
				fx.stroke(base+v*.55,base+v*.82,.082*f,Color("ff8111"))
				fx.stroke(base+v*.82,base+v,.042*f,Color("ffbd22"))
				var root=base+outward*.061*f
				fx.stroke(root,root+v*.49,.056*f,Color("ffe35a"))
				continue
			if tier==2:
				height*=1.0+.42*sin(PI*t)
				var q=fposmod(t*1.5+j*.37,1.)
				if j%2==0:fx.spark(base+up*(height+.34*q),.044*f*(1.-q),Color("ffcf48"),false)
			var last=base
			var wind=fx.global_basis.inverse()*Vector3(1,0,.3)
			for k in range(1,6):
				var r=k/5.
				var tip=base+up*r*height+wind*(r*r*.104*sin(phase-r*4.)*f)
				var w=(.18-.145*r)*f
				fx.stroke(last,tip,w,Color("ff4313") if k>3 else Color("ff9114"))
				if k<=2:
					var off=outward*.46*w
					fx.stroke(last+off,tip+off,w*.52,Color("fff191"))
				last=tip
	elif el=="elec":
		var tick=floor(t*12.)
		for j in 2:
			if tier==2 and j!=int(tick/2)%2:continue
			var side=1 if j else -1
			var phase=tick*2.3+j*3.+seed*1.6
			var strength=(1.+.14*tier)*f*(.73+.27*sin(phase))
			var y=.19+.16*(1.+cos(phase))
			var start=Vector3(.425*side,y,-.164)
			var last=start
			for k in range(1,7):
				var u=k/6.
				var pt=start+Vector3.UP*.79*u
				if k<6:
					var h=sin(PI*u)*strength
					pt+=Vector3(side*(.25+.12*cos(phase+k*3.)),.06*sin(k*5.+phase),-.25-.13*sin(phase+k*2.))*h
				fx.stroke(last,pt,.075*f,Color("ffb300"))
				var offset=outward*.036*f
				fx.stroke(last+offset,pt+offset,.04*f,Color("ffffbc"))
				if k==3 and strength>.8:fx.spark(pt,.056*f,Color("ffffda"),false)
				if tier==2 and k==3 and strength>.72:
					var fork=pt+Vector3(side*.20,.13,-.08)*strength
					var end=fork+Vector3(-side*.09,.17,-.04)*strength
					fx.stroke(pt,fork,.053*f,Color("ffb400"))
					fx.stroke(fork,end,.046*f,Color("ffffdb"))
				last=pt
	elif el=="":
		for side in [-1,1]:
			var a=Vector3(.43*side,.08,-.178)
			var pt=a+Vector3.UP*1.24*minf(1.,t*1.3)
			fx.stroke(a,pt,.07*f,Color("ffb430"))
			fx.spark(pt,.095*f,Color("fff9db"),true)
			if tier==2:
				var c=Vector3(0,1.20,-.19)
				var v=c+Vector3(.26*side,.16,.0)
				fx.stroke(c,v,.069*f,Color("ffd44e"))
				fx.stroke(v,v+Vector3.UP*.18,.071*f,Color("fff199"))
				fx.spark(v+Vector3.UP*.18,.063*f,Color("fff9db"),true)
		if tier==2:fx.stroke(Vector3(0,1.2,-.19),Vector3(0,1.61,-.19),.08*f,Color("fff9a0"))
	else:
		for j in 4:
			var side=1 if j%2 else -1
			var q=(t-[.13,.29,.68,.78][j])/.47
			if q<0 or q>1:continue
			var x=.395*side
			var crest=.57+.18*sin(t*8.-1.)+.115*sin(x/.45*3.1-t*9.)+.04*cos(x/.45*6.+t*10.)
			var base=Vector3(x,crest*1.4,-.158)
			var arc=sin(PI*q)*f*(1.+.2*tier)
			if tier==2:arc*=.86+.23*sin(t*7.)
			if tier==2:
				var prev=base
				for k in range(1,6):
					var u=k/5.
					var wave=base+arc*(Vector3.RIGHT*side*(.24*u+.095*sin(PI*u))+up*.20*u+outward*.16*u)
					fx.stroke(prev,wave,.091*f,Color("10b8ff") if k<5 else Color("bcffff"))
					prev=wave
			var pos=base+(up*.19+outward*.115+Vector3.RIGHT*side*.19)*arc
			var r=(.043+.026*arc)*f
			fx.spark(pos,r,Color("138ffe"),false)
			fx.spark(pos+(outward+up)*r*.56,r*.55,Color("acffff"),false)
			if arc<.6:fx.stroke(base,pos,.065*f,Color("3aceff"))
	fx.multimesh.visible_instance_count=fx.used
	fx.visible=fx.used>0
