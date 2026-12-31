extends RefCounted
# 모든 치수는 같은 판 위의 좌표. 각 부분을 한 메시로 묶어 그린다.
const BLACK := Color("5c5560")
const DARK := Color("130e24")
const EDGE := Color("817783")
const GOLD := Color("ffc333")
const STONE := Color("392e4e")
var surface := SurfaceTool.new()
var pose := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 575
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	surface.index()
	return surface.commit()

func tri(a: Vector3,b: Vector3,c: Vector3,color: Color):
	surface.set_color(color)
	surface.set_normal(pose.basis * (b-a).cross(c-a).normalized())
	for point in [a,b,c]: surface.add_vertex(pose * point)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color):
	tri(a,b,c,color)
	tri(a,c,d,color)

func box(center: Vector3, size: Vector3, color: Color):
	var v := []
	for i in 8:
		v.append(center + (Vector3(i&1,(i>>1)&1,(i>>2)&1)-Vector3.ONE*.5)*size)
	for side in [[0,1,3,2],[5,4,6,7],[1,5,7,3],[4,0,2,6],[2,3,7,6],[4,5,1,0]]:
		quad(v[side[3]],v[side[2]],v[side[1]],v[side[0]],color)

func ring(r: float,y: float,a: float) -> Vector3:
	return Vector3(cos(a)*r,y,sin(a)*r)

func lathe(profile:Array, color:Color, sides:=16):
	for j in range(1,profile.size()):
		var u: Array = profile[j-1]
		var v: Array = profile[j]
		for i in sides:
			var a := TAU*i/sides
			var b := TAU*(i+1)/sides
			quad(ring(u[0],u[1],a),ring(v[0],v[1],a),ring(v[0],v[1],b),ring(u[0],u[1],b),v[2] if v.size()>2 else color)

func plinth():
	lathe([[0,0],[1.65,0],[1.79,.13,DARK],[1.79,.40],[1.68,.51,EDGE],[1.54,.53],[1.54,.61,DARK],[1.61,.68],[1.61,.85],[1.34,.96,EDGE],[1.21,1.21],[1.08,1.48],[0,1.48]],BLACK,20)

func shaft():
	lathe([[0,0],[1.08,0],[1.16,.12,DARK],[1.16,.25],[1.06,.31,EDGE],[.8,.41],[.64,.84],[.54,1.61],[.53,2.26],[.66,2.59],[.97,2.66,DARK],[1.04,2.76],[1.04,2.98],[.94,3.06,EDGE],[.73,3.1],[.68,3.30],[0,3.30]],BLACK,20)

func crown():
	var brown := Color("a34a1d")
	var hi := Color("ffea86")
	lathe([[0,0],[.81,0],[.91,.07,brown],[.91,.17,hi],[.83,.22],[.89,.43],[1.03,.54],[1.03,.63,hi],[.83,.63,brown],[.7,.29,brown],[0,.29,DARK]],GOLD)
	for i in 8:
		var a := PI*.5+TAU*i/8
		var h := 1.53 if i==0 else (1.34 if i%2==0 else 1.08)
		var top := ring(1.23,h,a)
		var pt := ring(1.05,.61,a)
		tri(ring(1.0,.56,a-.47),pt,top,brown)
		tri(ring(1.0,.56,a+.47),top,pt,hi if i%2 else GOLD)
		box(top,Vector3.ONE*.19,hi)
	box(Vector3(0,.79,1.13),Vector3(.46,.50,.14),brown)
	box(Vector3(0,.8,1.23),Vector3(.32,.37,.12),Color("ff163d"))
	box(Vector3(.08,.91,1.31),Vector3(.09,.09,.04),hi)

func chip(x:float,z:float,r:float,color:Color):
	var start := Vector3(x,0,z)
	var tip := Vector3(x+r*.23,r*rng.randf_range(.54,1.21),z+r*.11)
	for i in 5:
		var a := TAU*i/5
		var b := TAU*(i+1)/5
		var l := start+ring(r,-.04,a)
		var m := start+ring(r,-.04,b)
		quad(l,m,m.lerp(tip,.68),l.lerp(tip,.68),color)
		tri(l.lerp(tip,.68),m.lerp(tip,.68),tip+Vector3(.04,0,.04),color.lightened(.13))

func arch(x:float,z:float,r:float,base:float):
	var center := Vector3(x,base,z)
	for i in 15:
		var a := PI*i/15
		var b := PI*(i+.98)/15
		var dir := Vector3(cos(a),sin(a),0)
		var end := Vector3(cos(b),sin(b),0)
		var near := Vector3.BACK*.72
		var c := STONE.lightened(.035*(i%3))
		quad(center+dir*r,center+end*r,center+end*(r+1.1),center+dir*(r+1.1),c)
		quad(center+dir*r,center+dir*r-near,center+end*r-near,center+end*r,BLACK)

func hall():
	box(Vector3(0,12,-79),Vector3(190,65,.1),STONE)
	for i in range(-18,19):
		var x := i*3.9
		var h := rng.randf_range(3.,8.)
		box(Vector3(x,h*.5-2,-56),Vector3(3.8,h+2,3),STONE)
		if i%3==0:
			pose.origin=Vector3(x,h-1,-56)
			lathe([[2.7,0],[0,5]],BLACK,5)
			pose=Transform3D.IDENTITY
	for i in range(-8,9):
		var x := i*6.5
		if i not in [2,3]:
			arch(x,-36,2.68,6.0)
			box(Vector3(x,12,-36.45),Vector3(6.5,6.75,.75),BLACK)
		var h := 6.1 if i!=3 else 2.8
		box(Vector3(x-3.25,h/2,-36),Vector3(1.14,h,1.8),STONE)
		box(Vector3(x-3.25,h,-36),Vector3(1.68,.4,2),EDGE)
		box(Vector3(x-3.25,.5,-36),Vector3(1.73,1,2),STONE)
	for i in [-2,-1,0,1,2,3]:
		var x: float = -14.2+i*11.5
		if i in [1,2]: continue
		pose.origin=Vector3(x,0,-24)
		lathe([[1.5,0],[1.62,.45],[1.4,.63],[1.31,1.2],[1.11,1.46],[1.,1.47],[1.,12]],STONE,10)
		for y in [1.55,4.5,7.5,10.5]: lathe([[1.08,y],[1.08,y+.17],[1.,y+.20]],BLACK,10)
		pose=Transform3D.IDENTITY
	# 석판 전체에 공통 소실점을 적용한다.
	box(Vector3(0,-.16,-23),Vector3(98,.24,50),DARK)
	for j in range(1,11):
		for i in range(-13,13):
			box(Vector3(i*3.6+1.8,-.08,-j*3.6-1.8),Vector3(3.55,.16,3.55),Color("85809e") if (i+j)%2 else Color("47435f"))

func debris():
	for i in 75:
		var x := rng.randf_range(-17,17)
		var z := rng.randf_range(-32,-10)
		if absf(x)<9.5 and z>-24: continue
		chip(x,z,rng.randf_range(.09,.75),STONE)
	for v in [[-9.4,-17,.64],[-8.7,-16,.25],[-6.,-14,.26],[-3.8,-13,.29],[-4.,-12.9,.11],[.3,-24,.34],[1.,-24,.16],[7.8,-22,.32],[6.,-13,.17]]:
		chip(v[0],v[1],v[2],STONE)

func bloom(at: Vector2):
	pose.origin = Vector3(at.x,0,at.y)
	for i in 9:
		var x := rng.randf_range(-.45,.45)
		var tip := Vector3(x*1.7,rng.randf_range(.18,.56),rng.randf_range(-.18,.18))
		tri(Vector3(x-.09,0,0),Vector3(x+.08,0,0),tip,Color("91ac49") if i%2 else Color("5d833e"))
		if i%4==0:
			box(tip,Vector3(.15,.12,.12),Color("fff49d"))
