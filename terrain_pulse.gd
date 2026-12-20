extends "res://domino_fx.gd"

var kind: String
var element: String
var start: float
var key: int
var links: Array[Vector2i] = []
var flames: Array[MeshInstance3D] = []
var duration: float

func setup(board: Board, p: Vector2i, hit: Dictionary) -> void:
	kind = hit.kind
	start = hit.t
	element = {wood="fire", lava="fire", water="water", puddle="water", wire="elec"}[kind]
	duration = {wood=3.2, lava=1.38, water=1.22, puddle=1.22, wire=1.24}[kind]
	if kind in ["lava", "water"]:
		rotation.y = -Vector2(hit.direction).angle()
	key=p.x*3+p.y
	position=Vector3(p.x+.5,0,p.y+.5)
	board.fxn.add_child(self)
	prepare()
	multimesh.instance_count = {wood=24, wire=48, lava=32, water=88, puddle=52}[kind]
	if kind=="wood":
		for j in 4:
			var flame=board.box(self,Vector3(1.54,1.6,1.68),Vector3(-.27+j*.18,.60,.18*sin(j*4.)),Color.WHITE)
			flame.scale=Vector3(.69,.94,.69)
			flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat=ShaderMaterial.new()
			mat.shader=preload("res://domino_fire.gdshader")
			mat.set_shader_parameter("seed",key+j*3.)
			flame.material_override=mat
			flames.append(flame)

func ring(p,r,w,c,stretch=1.):
	var last=p+Vector3(r,0,0)
	for i in range(1,21):
		var a=TAU*i/20.
		var pt=p+Vector3(r*cos(a),0,r*sin(a)*stretch)
		stroke(last,pt,w,c)
		last=pt

func draw_at(t: float) -> void:
	used=0
	var a=t-start
	visible=a>=0 and a<duration
	if not visible:return
	var gold=Color("ffad16")
	var ice=Color("87ffff")
	if kind=="wood":
		for j in 4:
			var q=(a-j*.073)/(1.73+j*.18)
			flames[j].visible=q>0 and q<1
			flames[j].material_override.set_shader_parameter("age",clampf(q,0.,1.))
		for j in 24:
			var q=fposmod(a*1.12+j*.618,1.)
			var lift=clampf(a*3.,0.,1.)*(1.-smoothstep(1.1,3.2,a))
			var base=Vector3(.32*cos(j*2.4),.25,.32*sin(j*2.4))
			var pt=base+Vector3(.09*sin(q*7.+j),q*(.87+.51*abs(sin(j*4.)))*lift,0)
			spark(pt,(.086-.059*q)*lift,Color("ff5815") if j%3 else gold,false)
	elif kind=="wire":
		var f=1.-smoothstep(.26,1.24,a)
		for dir in links:
			var v=Vector3(dir.x,0,dir.y)
			var p=Vector3.UP*.09
			stroke(p,p+v,.13*f,Color("ff9608"))
			stroke(p+Vector3.UP*.04,p+Vector3.UP*.04+v,.055*f,WHITE)
			var prev=p
			for j in range(1,9):
				var pt=p+v*j/8.
				if j<8:
					pt+=Vector3(.047*sin(key+j*3.),(.19+.129*sin(floor(a*13)+j*3))*f,.089*cos(j*3+floor(a*14)))
				stroke(prev,pt,.072*f,Color("ffdc19"))
				stroke(prev+Vector3.UP*.023,pt+Vector3.UP*.023,.03*f,WHITE)
				prev=pt
		spark(Vector3.UP*.15,.255*f*(.68+.32*cos(a*19)),WHITE,true)
		for j in 5:
			var v=Vector3(.26*cos(j*2.51),.34+.21*sin(j*6.),.26*sin(j*2.51))
			stroke(Vector3.UP*.09+v*a,Vector3.UP*.09+v*(a+.27),.047*f,gold)
	elif kind=="lava":
		var f=1.-smoothstep(.38,1.38,a)
		var center=Vector3(clampf(a/.4,0,1)*.76-.38,-.05,0)
		for j in 3:
			var p=center+Vector3(-.15*j,0,.04*sin(key+a*8.))
			stroke(p-Vector3.BACK*.36,p+Vector3.BACK*.36,.1*f,[WHITE,gold,Color("ff4708")][j])
		for j in 13:
			var q=clampf((a-.024*j)/(.68+.18*cos(j*4.)),0,1)
			var p=Vector3(.45*q-.30+.13*sin(j*7.),-.05+sin(PI*q)*(.32+.35*abs(sin(j*2.4))),(.15+.30*q)*cos(j*3.))
			spark(p,(.115-.066*q)*sin(PI*q),gold if j%2 else Color("ff5211"),false)
			spark(p+Vector3.UP*.047,.047*sin(PI*q),WHITE,false)
	else:
		var pool=kind=="puddle"
		var y=.035 if pool else -.045
		for i in 2:
			var q=clampf((a-.24*i)/.98,0.,1.)
			var r=.08+.4*sqrt(q)
			ring(Vector3(0,y,0),r,.052*sin(PI*q),ice if i else Color("efffff"))
		if not pool:
			for j in 3:
				var q=clampf((a-.07*j)/.65,0.,1.)
				var prev=Vector3.ZERO
				for i in range(13):
					var z=i/12.-.5
					var pt=Vector3(-.42+q*.94-.39*z*z,y+sin(PI*q)*(.27-.087*j)*cos(z*2.8),z)
					if i>0:stroke(prev,pt,.108*sin(PI*q),[WHITE,ice,Color("018bff")][j])
					prev=pt
		for j in 12:
			var q=clampf((a-.027*j)/.74,0,1)
			var pt=Vector3(.44*cos(j*2.4)*q,y+sin(q*PI)*(.25 if pool else .55)*(.8+.22*cos(j)),.44*sin(j*2.4)*q)
			spark(pt,.068*sin(q*PI),ice if j%2 else Color("0a96ff"),false)
	multimesh.visible_instance_count=used
