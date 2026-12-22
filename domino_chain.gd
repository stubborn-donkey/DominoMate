extends "res://domino_fx.gd"

const TONES={
	"":[Color("#f7d698"), Color("#fffbe4")],
	"fire":[Color("#ff4423"),Color("#ffb62b")],
	"water":[Color("#138fff"),Color("#78f7ff")],
	"elec":[Color("#ffac0d"),Color("#fff657")]}
func segment(a,b,w,c):
	if used<multimesh.instance_count:stroke(a,b,w,c)

func bolt(a,b,seed,q):
	var point=a
	for j in range(1,7):
		var p=a.lerp(b,j/6.0)
		if j<6:
			p+=Vector3(.12*sin(j*3+seed),.12*(1 if j%2 else -1),.08*sin(seed*3+j))
		segment(point,p,.098*q,Color("#ffbc12"))
		segment(point+Vector3(0,.03,.025),p+Vector3(0,.03,.025),.044*q,WHITE)
		point=p

# 한 칸 도미노. 등급은 장착 상태에서, 전달 속성은 시뮬레이션에서 읽는다.
var tier := 0
const IMPACT_SCALE := 1.15
var surface = preload("res://domino_surface.gd").new()
var reaction := ""

var active := false
const Legacy = preload("res://royal_legacy.gd")

func update(d, tilt, t, now):
	if tier == 3:
		Legacy.attune(tilt.get_child(0), d.get("fallEl", "") if t >= 0 else "")
	if not active and placed_at < 0 and (t < 0 or t >= 2.8):
		return
	active = t >= 0 and t < 2.8
	surface.update(tilt.get_child(0), d.get("fallEl", ""), t, mini(tier,2), d.x)
	if t < 0:
		if halo: halo.hide()
		if plume: plume.hide()
		if placed_at >= 0:
			draw_effect(d.p.el,tilt,Rules.KIND[d.p.k].h,-1,false,0,now)
		else:
			hide()
		return
	placed_at = -1.
	play(d,tilt,t,reaction=="증기!",reaction=="감전!")

func play(d,tilt,t,steam,shock):
	if halo:halo.hide()
	if plume:plume.hide()
	transform=Transform3D.IDENTITY
	if t<0 or t>=2.8:
		hide()
		return
	prepare()
	var capacity := 224 if tier == 3 else 160
	if tier >= 2 and multimesh.instance_count < capacity:
		multimesh.instance_count = capacity
	used=0
	var el=d.get("fallEl",d.p.el)
	var col=TONES[el]
	var h=Rules.KIND[d.p.k].h
	var tr=tilt.transform
	var edge=tr*Vector3(-.16,h+.015,0)
	var up=Vector3.UP
	var across=Vector3.BACK
	var seed=floor(t*11)+d.x*3
	if steam and t<.75:
		for j in 7:
			var q=t/.75
			spark(Vector3(.14*sin(5*j),1.45+.76*q+.15*sin(j),(.17+q*.44)*cos(j*7)),.13*(1-q),Color("#e5efff"),false)
	if shock and t<.63:
		bolt(Vector3(0,.18,-.63),Vector3(0,1.56,.42),seed,1-t/.63)
	var final=tier>=2
	var hit=1.0 if d.get("lean",false) else 1.25
	var hot=Color("fff3a3") if el=="" else col[1]
	var main=Color("ffac19") if el=="" else col[0]
	if tier == 3 and el == "":
		main = Color("ac70ff")
		hot = Color("ffdf84")
	if tier==0:
		if el=="" and t>.55 and t<1.18:
			for sign_ in [-1,1]:
				var pt=edge+.37*sign_*across
				segment(pt,pt-Vector3(.16,0,0)*sin((t-.55)*5),.036,WHITE)
		if el=="" and t>=hit and t<hit+.48:
			var progress=(t-hit)/.48
			for j in 5:
				var dir=Vector3(cos(j*2.6)*.52,.28+.52*abs(sin(j*7)),sin(j*2.6)*.92)
				var pt=edge+dir*(.29+.82*progress)-up*progress*progress*.33
				segment(pt,pt+dir*.4*(1-progress),.094*(1-progress),col[j%2])
		finish_batch()
		visible=used>0
		return
	if tier == 3 and t > .48 and t < hit:
		# 넘어지는 윗모서리를 따라 백금색 잔상을 겹친다.
		var sweep := smoothstep(.48, hit, t)
		for side in [-1, 1]:
			for j in 3:
				var tip: Vector3 = tr * Vector3(-.26, h - j*.23, side*.44)
				var wing := Vector3(-.25, .27, side*(.38-.08*j)) * sweep
				segment(tip, tip+wing, .067-.011*j, hot if j == 0 else main)
				segment(tip+wing, tip+wing*1.32, .043, WHITE)
	if t>.4 and t<hit:
		var u=(t-.4)/(hit-.4)
		for s in [-1,1]:
			var a=tr*Vector3(-.346,h*minf(u*1.48,1.),s*.44)
			var b=tr*Vector3(-.346,h,s*.44*(1.-smoothstep(.64,1.,u)))
			var tip=a if u<.68 else b
			var tail=tr*Vector3(-.346,h*minf(1.,maxf(0.,u*1.48-.27)),s*.44)
			segment(tail,tip,.085,main)
			spark(tip,.079,WHITE,false)
			if final:
				var p=tr*Vector3(-.22,h,s*.42)
				for k in 5:
					var dt=t-(k+1)*.036
					var theta=Board.fall_angle(dt,h,Board.reach_of(d.p.k,d.dir),d.get("lean",false))
					var next=Vector3(-.22,h,s*.42).rotated(Vector3.FORWARD,theta)
					segment(p,next,(.047-.008*k)*u,hot if k<2 else main)
					p=next
	var u=(t-hit)/(.61 if final else .32)
	if u>=0 and u<1.36:
		var x=minf(h,Board.reach_of(d.p.k,d.dir)-.35)
		var pos=Vector3(x,sqrt(maxf(0,h*h-x*x)),0) if d.get("lean",false) else Vector3(h,.1,0)
		if tier == 3:
			royal_impact(edge, u, main, hot, el == "")
		if final and u<.82:shine(edge,el,u/.82)
		var fade=1.-smoothstep(.33,1.,u)
		var out=1.-pow(1.-u,3.)
		if u<.36:
			spark(pos+up*.06,(.32*IMPACT_SCALE if final else .23)*(1.-u*2.),WHITE,true)
		for s in [-1,1]:
			var root=pos+s*across*.27
			if final:scatter(el,root,s,u,main,hot,d.x)
			if u>=1:continue
			if not final:
				for j in 3:
					var v=Vector3(-.09*j,.12+.19*j,s*(.56-.15*j))
					segment(root+v*u,root+v*(u+.5*fade),.079*fade,main if j!=1 else WHITE)
				continue
			match el:
				"":
					var a=root-up*.04
					var b=a+Vector3(-.19,.24,s*.24)*out*IMPACT_SCALE
					var c=a+Vector3(-.22,.19,s*.32)*out*IMPACT_SCALE
					var end=a+Vector3(-.30,.43,s*.42)*out*IMPACT_SCALE
					segment(a,b,.086*fade,main)
					segment(b,c,.08*fade,main)
					segment(c,end,.07*fade,hot)
					spark(end,.113*fade,WHITE,true)
					spark(a+Vector3(-.10,.47,s*.13)*out,.075*fade,hot,true)
				"fire":
					if s==1:ignite(edge,u,d.x)
				"water":
					for j in 3:
						var q=clampf((u-[.055,0.,.108][j])*1.15,0.,1.)
						if q<=0 or q>=1:continue
						var amp=[.37,.68,.48][j]*(1.+s*.06)
						var dir=Vector3([-.76,-.27,.28][j],0,s*[.22,.55,.71][j])
						var base=edge+across*s*.24
						var tail=smoothstep(.38,1.,q)
						var reach=1.-pow(1.-q,2.65)
						var last=base
						for k in range(9):
							var r=lerpf(tail,reach,k/8.)
							var p=base+dir*r+up*(amp*4.*r*(1.-r)-.23*r*r)
							var width=[.102,.153,.094][j]*(1.-r*.43)*(1.-tail)
							if k>0:
								segment(last,p,width,Color("0185fc"))
								var off=Vector3(-.14,.42,.28)*width
								segment(last+off,p+off,width*.55,Color("51eaff"))
							last=p
						spark(last,.068*(1.-tail),Color("e4ffff"),false)
						var drop=base+dir*(reach*1.13)+up*(amp*4.7*reach*(1.-reach)-.09*reach)
						spark(drop,.046*(1.-tail),Color("92faff"),false)
				"elec":
					var a=root+up*.14
					var b=a+IMPACT_SCALE*Vector3(-.22,.45,s*.53)*(.53+.47*out)
					if u<.35 or u>.52:
						bolt(a,b,seed+s,fade)
						segment(b,b+Vector3(.06,.13,s*.12),.047*fade,WHITE)
						spark(b,.068*fade,hot,true)
	finish_batch()
	visible=used>0

func scatter(el,origin,s,u,main,hot,index):
	var up=Vector3.UP
	var along=Vector3.LEFT
	var across=Vector3.BACK*s
	if el=="elec":
		for j in 3:
			var q=(u-.31*j)/.71
			if q<0 or q>1:continue
			var power=sin(PI*q)
			var start=origin+up*(.08+j*.085)
			var v=along*(.12+.07*j)+up*(.39-.145*j)+across*(.13+.17*j)
			var a=start
			for k in range(1,5):
				var p=k*.25
				var b=start+v*p*(.65+.35*power)
				if k<4:b+=Vector3(.072*sin(k+j+index),.072*(-1 if k%2 else 1),s*.055*sin(k*4.+floor(q*4.)))
				segment(a,b,.061*power,hot if k%2 else WHITE)
				a=b
			spark(a,.052*power,WHITE,false)
		return
	for j in 10:
		var phase=j*2.4+index*.78+s
		var r=.5+.5*sin(phase)
		var q=(u-.04*(j%5)-.47*floor(j/5.))/.72
		if q<0 or q>1:continue
		var f=sin(PI*q)
		var v=along*(.06+.23*r)+across*(.06+.28*(1.-r))
		match el:
			"fire":
				var base=origin+along*((.34*r))+across*(.12+.14*cos(phase*3.))
				var p=base+up*q*(.46+.32*abs(sin(phase*3.)))
				segment(p,p+up*.105*f,.069*f,WHITE if j%3==0 else hot)
				spark(p,.046*f,main,false)
			"water":
				var p=origin+v*q*1.72+up*(f*(.31+.31*r)-.16*q)
				spark(p,.053*f,Color("39c9ff"),false)
				spark(p+up*.036,.029*f,WHITE,false)
			_:
				var p=origin+v*(1.-pow(1.-q,2.))+up*(f*(.23+.23*r)-.08*q)
				spark(p,.066*f,WHITE if j%2 else main,j%3==0)

var halo:MeshInstance3D
const glow_shader=preload("res://domino_glow.gdshader")
func shine(edge,el,q):
	if not halo:
		halo=MeshInstance3D.new()
		halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane=QuadMesh.new()
		plane.size=Vector2(1.92,1.92)
		halo.mesh=plane
		add_child(halo)
		var mat=ShaderMaterial.new()
		mat.shader=glow_shader
		mat.set_shader_parameter("tint",Color({"":"ffbd3a","fire":"ff4913","water":"16cdff","elec":"ffdf19"}[el]))
		halo.material_override=mat
	halo.position=edge+Vector3(-.20,.18,0)
	halo.material_override.set_shader_parameter("age",q)
	halo.show()

var plume:MeshInstance3D
const fire_shader=preload("res://domino_fire.gdshader")
func ignite(edge,q,index):
	if not plume:
		plume=MeshInstance3D.new()
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box=BoxMesh.new()
		box.size=Vector3(1.54,1.6,1.68)
		plume.mesh=box
		add_child(plume)
		var mat=ShaderMaterial.new()
		mat.shader=fire_shader
		mat.set_shader_parameter("seed",float(index))
		plume.material_override=mat
	plume.position=edge+Vector3(-.17,.69,0)
	plume.material_override.set_shader_parameter("age",q)
	plume.show()

# 보석의 충격파가 지면을 따라 퍼지고 왕관의 꼭짓점이 파편으로 흩어진다.
func royal_impact(edge: Vector3, u: float, primary: Color, light: Color, neutral: bool) -> void:
	var gold := Color("ffce54")
	var center := Vector3(edge.x*.64, .16, 0)
	var grow := 1.0 - pow(1.0 - minf(u*1.45,1.0), 3.0)
	var fade := 1.0 - smoothstep(.36, .92, u)
	if u < .92:
		var radius := .31 + .82*grow
		for i in 16:
			var a := TAU*i/16.
			var b := a + TAU/16.
			var start := center + Vector3(cos(a),0,sin(a))*radius
			var end := center + Vector3(cos(b),0,sin(b))*radius
			segment(start,end,.074*fade, gold if i%4==0 else primary)
	# 팔각 왕관은 바닥에 닿을 때만 보이고 다음 칸까지 남지 않는다.
	for i in 8:
		var angle := TAU*i/8.
		var ray := Vector3(cos(angle),0,sin(angle))
		var direction := ray.rotated(Vector3.UP,PI/8.)
		var h := (.98 if i%2==0 else .65) * (1.0 if neutral else .81)
		var peak := center + ray*(.33+.49*grow) + Vector3.UP*h*grow
		if u < .92:
			for side in [-1,1]:
				var foot := center + ray.rotated(Vector3.UP,side*PI/8.)*(.29+.32*grow) + Vector3.UP*.23*grow
				segment(foot,peak,.071*fade, gold if neutral else light)
			spark(peak,.115*fade,WHITE,true)
		if u > .22:
			var q := (u-.22)/1.14
			var shard := peak + direction*.36*q + Vector3.UP*(.75*q-1.24*q*q)
			segment(shard,shard+ray*.067+Vector3.UP*.09,.09*(1.-q),gold if i%2 else primary)
