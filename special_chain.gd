extends "res://domino_fx.gd"
var body
var big
var el
var flames=[]
var tier: int
var reaction := ""
var relative: Transform3D

func setup(r: Node3D, is_big: bool, skin: int) -> void:
	body=r
	big=is_big
	tier=skin

func ignite():
	for i in 7:
		var n=MeshInstance3D.new()
		n.mesh=BoxMesh.new()
		n.mesh.size=Vector3(1.54,1.6,1.68)
		add_child(n)
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://domino_fire.gdshader")
		mat.set_shader_parameter("seed",float(i)*2.7)
		n.material_override=mat
		flames.append(n)

func point(s,u,x=0.,h=0.):
	var p=Vector3(x,.1+u*2.4,-.205-h)
	if not big:
		var v=maxf((u-.39)/.61,0.)
		p=Vector3(x+s*v*.69,.08+minf(u/.39,1.)*.635+v*.49,-.205-h)
	return relative*p

func update(d,tilt,a,now):
	el=d.get("fallEl",d.p.el)
	if a<0 or el=="":
		for n in flames:n.hide()
		if tier==2:
			draw_effect(d.p.el,tilt,Rules.KIND[d.p.k].h,a,d.get("lean",false),2.0 if big else 1.0,now)
		else:
			visible=false
		return
	placed_at=-1.
	visible=a<1.85
	if not visible:return
	if multimesh==null:prepare()
	if multimesh.instance_count<512:multimesh.instance_count=512
	if el=="fire" and flames.is_empty():ignite()
	relative=tilt.transform*body.transform
	var final=tier==2
	var count=9+2*tier
	used=0
	var front=clampf(a*1.07,0.,1.)
	var power=1.-smoothstep(.99,1.61,a)
	var col=PALETTE[el][0]
	var hot=PALETTE[el][1]
	for s in [-1,1]:
		for lane in 2:
			var last
			var width=.086 if not lane else .045
			for j in 23:
				var u=j/22.
				if u>front:break
				if not big and s==1 and u<.34:continue
				var x=s*(.24 if big else .065)
				var h=.0
				if not big and u<.39:x=0.
				if el=="elec":
					x+=.115*sin(j*13.8+floor(a*24)*3.+lane*4.)
					h=.06+.113*cos(j*4.+floor(a*25))
				elif el=="water":
					x+=.07*sin(u*12.-a*10.+lane*2.)
					h=.04+.06*sin(u*19.-a*11.+lane*4.)
				else:
					x+=.045*sin(j*2.+a*20.)
				var pt=point(s,u,x,h+lane*.05)
				if last!=null:
					stroke(last,pt,width*power,col if not lane else hot)
					if el=="elec" and lane==0:stroke(last+Vector3.UP*.04,pt+Vector3.UP*.04,.036*power,WHITE)
				last=pt
		var head=point(s,front,.22*s if big else 0.,.042)
		spark(head,.145*power,hot,true)
		if el=="water":
			for j in count:
				var q=fposmod(a*1.55+j*.381,1.)
				var pt=point(s,front*(1.-q*.52),s*(.14+.28*q),sin(PI*q)*.32)
				spark(pt,.074*power*sin(q*PI),hot if j%3 else WHITE,false)
		if a>.91:
			var origin=point(s,1.,s*.15 if big else 0.)
			var age=a-.91
			spark(origin,(.39 if final else .325)*(1.-smoothstep(.015,.28,age)),WHITE,true)
			for j in count:
				var q=clampf((age-.014*j)/(.42+.2*abs(sin(j))),0.,1.)
				var v=Vector3(s*(.34+.32*sin(j*4.)),0.,-.52*cos(j*5.))
				var pt=origin+v*q+Vector3.UP*sin(PI*q)*(.33+.27*abs(sin(j*3.8)))
				spark(pt,.086*sin(PI*q),hot if j%2 else col,false)
				if el=="elec" and j%2==0:
					var mid=origin.lerp(pt,.45)+Vector3(.13*s,.04,.09)
					stroke(origin,mid,.06*(1.-q),col)
					stroke(mid,pt,.038*(1.-q),WHITE)
				elif el=="water" and j%2==1:
					var last=origin
					for k in 6:
						var f=q*k/5.
						var next=origin+v*f+Vector3.UP*sin(PI*f)*(.33+.27*abs(sin(j*3.8)))
						stroke(last,next,.065*(1.-q*q),hot if k>3 else col)
						last=next
	for i in flames.size():
		var n=flames[i]
		if el!="fire":
			n.hide()
			continue
		var u=i/6. if big else [.05,.29,.52,.52,.76,1.,1.][i]
		var s=1 if i%2 else -1
		var q=(a-u*.82)/.99
		n.visible=q>0 and q<1
		if not n.visible:continue
		var f=(.74 if big else .59) if final else (.67 if big else .54)
		n.scale=Vector3(f,f*1.29,f)
		n.position=point(s,u,s*.12 if big else 0.)+Vector3.UP*.69*n.scale.y
		n.material_override.set_shader_parameter("age",q)
		for j in 4:
			var v=fposmod(q*2.+j*.27,1.)
			spark(n.position+Vector3(.26*sin(j+i+q*8.),v*.75-.17,.16*cos(j*8.)),.055*(1.-v)*sin(PI*q),hot if j%2 else col,false)
	if not final or a<.88:
		multimesh.visible_instance_count=used
		return
	# 최종 스킨의 타격점 파편
	for s in [-1,1]:
		for j in 10:
			var u=clampf((a-.88-j*.013)/.7,0.,1.)
			var pos=point(s,1.,.18*s if big else 0.)
			var drift=Vector3(s*(.26+.51*abs(cos(j))),0.,.68*sin(j*3.6))
			var high=.24+.43*abs(cos(2.6*j))
			var tip=pos+drift*u+Vector3.UP*high*sin(PI*u)
			spark(tip,.06*sin(PI*u),hot if j%2 else WHITE,j%3==0)
			if el=="water" and u>0 and u<1:
				var prev=pos
				for i in range(1,8):
					var q=i*u/7.
					var dest=pos+drift*q+Vector3.UP*high*sin(PI*q)
					stroke(prev,dest,.046*sin(PI*u),col if i<4 else hot)
					prev=dest
			if el=="elec" and j%3==0 and u>0 and u<.7:
				var mid=pos.lerp(tip,.48)+Vector3(.08*s,.13,.08*sin(a*47.))
				stroke(pos,mid,.043,hot)
				stroke(mid,tip,.033,WHITE)
	multimesh.visible_instance_count=used
