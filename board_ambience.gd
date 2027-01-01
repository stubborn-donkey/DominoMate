# 조작을 기다릴 때만 보이는 지형 장식. 게임 난수나 판의 상태는 변경하지 않는다.
extends MultiMeshInstance3D

const LIMIT := 56
var pools: Array[Vector3] = []
var vents: Array[Vector3] = []
var cables: Array[Vector3] = []
var ends: Array[Vector3] = []
var stones: Array[Vector3] = []
var theme: String
var elapsed := 0.
var frame := -1
var used := 0

func setup(m: Dictionary):
	theme = m.get("decor",m.get("theme","normal"))
	var covered := {}
	var behind: Array[Vector3] = []
	for e in m.enemies:
		covered[e.y*m.W+e.x] = true
	for k in m.cells.size():
		var x: int = k % int(m.W)
		var p := Vector3(x+.5,0,int(k/m.W)+.5)
		if covered.has(k) and m.cells[k].t in ["water","puddle","lava"]: continue
		match m.cells[k].t:
			"water","puddle":
				# 기본 카메라에서 바로 앞줄 말에 가려지는 칸은 나중에 쓴다.
				p.y = -.06 if m.cells[k].t == "water" else .018
				if covered.has(k+m.W): behind.append(p)
				else: pools.append(p)
			"lava": vents.append(p)
			"wire":
				for step in [1,m.W]:
					if step == 1 and x == m.W-1: continue
					if k+step < m.cells.size() and m.cells[k+step].t == "wire":
						cables.append(p+Vector3.UP*.085)
						ends.append(Vector3.RIGHT if step == 1 else Vector3.BACK)
			"rock": stones.append(p)
	pools.append_array(behind)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	hide()

func dot(p: Vector3, size: Vector3, c: Color):
	if used >= LIMIT: return
	multimesh.set_instance_transform(used,Transform3D(Basis.from_scale(size),p))
	multimesh.set_instance_color(used,c)
	used += 1

func advance(delta: float, idle: bool):
	visible = idle
	if not idle: return
	elapsed += delta
	var next := int(elapsed*15)
	if next == frame: return
	frame = next
	used = 0
	var t := frame / 15.
	if not pools.is_empty():
		ripple(pools[int(t/1.55)%pools.size()],fmod(t,1.55))
	if not cables.is_empty():
		var i := int(t/1.35)%cables.size()
		current(cables[i],ends[i],fmod(t,1.35))
	if not vents.is_empty():
		bubble(vents[int(t/1.24)%vents.size()],fmod(t,1.24))
	if not stones.is_empty():
		var p := stones[int(t/1.9)%stones.size()]
		var u := fmod(t,1.9)/1.9
		match theme:
			"elec":
				for j in 4:
					var gust:=fmod(u+.071*j,1.)
					var w:=.042*sin(gust*PI)
					dot(p+Vector3(gust*1.38-.69,.17+.087*sin(5*gust+j),.38+.045*j),Vector3(w*1.35,w,w),Color("bdb2a2"))
			"mix":
				var h := .18*sin(PI*u)
				if h>.02:
					for j in 8:
						var a := TAU*j/8
						var radius := h if j%2==0 else h*.71
						dot(p+Vector3(radius*cos(a),.753,radius*sin(a)),Vector3(.066,.025,.066),Color("ffc34c") if j%2==0 else Color("fff2ae"))
			"tutorial":
				for j in 3:
					var a := fmod(u+j*.3,1.)
					var w := .066*sin(a*PI)
					if w>.025:
						dot(p+Vector3(.4*sin(a*4+j),.37+a*.66,.34),Vector3.ONE*w,Color("e3bd89"))
	multimesh.visible_instance_count = used

func ripple(p: Vector3, age: float):
	# 수면의 잔물결 두 겹과 떨어지는 물방울
	if age < .2:
		dot(p+Vector3.UP*(.43-10.*age*age),Vector3(.065,.11,.065),Color("c6faff"))
	for j in 2:
		var u := (age-.2-j*.26)/.76
		if u < 0 or u >= 1: continue
		var r := .07+.32*u
		var c := Color("e1ffff").lerp(Color("55a9e6"),u)
		for i in 12:
			var a := i*TAU/12.
			var pos := p+Vector3(cos(a),0,sin(a))*r
			dot(pos,Vector3(.05+.085*absf(sin(a)),.022,.05+.085*absf(cos(a))),c)

func current(p: Vector3, dir: Vector3, age: float):
	if age > .68: return
	for i in 4:
		var u := age*2.-i*.09
		if u < 0 or u > 1: continue
		dot(p+dir*u,Vector3.ONE*(.092-i*.012),Color("fffac7") if i==0 else Color("ffb628"))
	if age>.46 and age<.64:
		for i in 3:
			dot(p+dir+Vector3(.06 if i==1 else 0,.05+i*.066,0),Vector3(.085,.072,.05),Color("fff4ac"))

func bubble(p: Vector3, age: float):
	if age < .4:
		var r := .08+age*.37
		dot(p+Vector3.UP*(r*.4-.07),Vector3(r,r*.72,r),Color("ffda52"))
	elif age < .96:
		var u := (age-.4)/.56
		for i in 5:
			var v := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			dot(p+v*.4*u+Vector3.UP*(.04+u*(1.-u)*(1.3+i*.3)),Vector3.ONE*(.105-.065*u),Color("fff09b").lerp(Color("ff621c"),u))
