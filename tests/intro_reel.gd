# INTRO_DIR=/tmp/reel godot --resolution 480x270 --fixed-fps 30 -- --reel --test-mode
extends Node

const LENGTH := 126
const LIGHT := Color("#faf0ce")
const BLACK := Color("#070409")
var board: Board
var fx := Control.new()
var frame := 0
var m: Dictionary

func _ready() -> void:
	var game = get_parent()
	game.set_process(false)
	game.ui_root.hide()
	game.overlay.hide()
	game.view3d.show()
	board = game.board
	seed(142)
	var rows := []
	for i in 13: rows.append("........................")
	rows[6] = "...P...................."
	m = Rules.parse_level({th="normal",map=rows}, [])
	# 처음 네 컷은 같은 기본 도미노를 각도별로 다시 촬영한다.
	for x in [3,17,1,5]:
		m.doms.append({x=x,y=6,dir=0,p={id=x,k="n",el="",skin=0},
			fell=x!=5,fallT=float(x-3),fallEl="elec" if x==17 else "",lean=x!=1})
	var kind := "boss"
	m.enemies.append({x=18,y=6,type=kind,pc=Pieces.kind(kind),hp=1,max=1,
		imm=Rules.FOES[kind].imm,weak="fire",dead=false,hits=[]})
	board.build_terrain(m)
	board.build_dynamic()
	game.add_child(fx)
	fx.draw.connect(accents)
	var ink := ColorRect.new()
	ink.size = Vector2(480,270)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://title_palette.gdshader")
	ink.material = paint
	game.add_child(ink)
	shoot.call_deferred()

func shot(x:float, height:float, pitch:float, yaw:float, size:float) -> void:
	board.focus = Vector3(x,height,6.5)
	board.pitch = pitch
	board.yaw = yaw
	board.size = size

func camera(i:int) -> void:
	var cam := board.cam
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var roll := 0.
	if i<23:
		var q := smoothstep(0,23,i)
		shot(3.55+.58*q,.87-.21*q,13+7*q,-1.19+.55*q,1.38+.74*q)
	elif i<40:
		var q := (i-23)/17.
		cam.set_perspective(64,.015,70)
		cam.position = Vector3(4.75-.39*q,.12,8.26)
		cam.look_at(Vector3(3.66+.73*q,.89-.42*q,6.5))
		cam.rotate_object_local(Vector3.BACK,-.42)
		return
	elif i<57:
		var q := (i-40)/17.
		shot(3.56+.19*q,0,90,0,2.47-.24*q)
	elif i<76:
		var q := (i-57)/18.
		var a := deg_to_rad(48+12*smoothstep(.22,1,q))
		cam.set_perspective(105-19*q,.01,70)
		cam.position = Vector3(4.48,.045,6.6)
		cam.look_at(cam.position+Vector3(-cos(a),sin(a),0),Vector3.RIGHT)
		return
	elif i<84:
		var q := (i-76)/8.
		cam.set_perspective(47-13*q,.015,70)
		cam.position = Vector3(18.02+.38*q,.33+.52*q,8.43)
		cam.look_at(Vector3(18.45,1.4+.24*q,6.5))
		return
	else:
		var q := smoothstep(84,91,i)
		shot(18.07+.11*q,1.14+.18*q,9-7*q,-.11,2.37-1.62*q)
		roll = -.1*q
	board.shake = 0
	for hit in [54,90]:
		var age:int = i-hit
		if age>=0 and age<5: board.shake = (10 if hit==90 else 3)*(1.-age/5.)
	board.apply_camera(Vector2(480,270))
	cam.rotate_object_local(Vector3.BACK,roll)

func burst(center:Vector2, age:int, tint:Color, radius:float) -> void:
	if age<0 or age>=12: return
	var q := (age+1)/13.
	for j in 26:
		var axis := Vector2.RIGHT.rotated(j*TAU/26.+sin(j*31.)*.12)
		var tip := center+axis*radius*sqrt(q)*(.75+.31*sin(j*37.))
		var c := Color(tint if j%3 else LIGHT,1-q*q)
		fx.draw_line(tip.round(),(tip-axis*(1-q)*radius*.16).round(),c,2 if j%3 else 4)
	if age<6: fx.draw_arc(center,radius*sqrt(q)*.51,0,TAU,32,Color(tint,.76-q),2)

func accents() -> void:
	if frame<20:
		fx.draw_rect(Rect2(0,0,480,270),Color(BLACK,.87*(1.-smoothstep(1,20,frame))))
	for j in 36:
		var p := Vector2(fposmod(j*63.7-frame*.41,480.),fposmod(j*49.2-frame*.63,270.))
		fx.draw_rect(Rect2(p.round(),Vector2.ONE*(1+j%2)),Color(LIGHT,.35))
	for i in 8:
		fx.draw_rect(Rect2(i*5,i*3,480-i*10,270-i*6),Color(BLACK,.12),false,6)

	if frame>=90:
		var age := frame-90
		var center := Vector2(263,151)
		var t := clampf(age/31.,0,1)
		var q := t*t*t
		var radius := 8+330*q*t
		burst(center,age,Color("#facb42"),420)
		burst(center,age,Color("#ff6b3d"),206)
		# 충돌점에 잠시 맺힌 빛이 수평으로 뻗은 뒤 화면을 채운다.
		for j in range(12,0,-1):
			var outer := radius+j*(3+8*q)
			fx.draw_circle(center,outer,Color("#ffca6380",.085))
		for axis in [Vector2.RIGHT, Vector2.UP]:
			var span: Vector2 = axis*(30+640*q)*(1. if axis==Vector2.RIGHT else .39)
			fx.draw_colored_polygon(PackedVector2Array([center-span,center+axis.orthogonal()*radius*.6,center+span,center-axis.orthogonal()*radius*.6]),LIGHT)
		fx.draw_circle(center,radius,LIGHT)
		fx.draw_rect(Rect2(0,0,480,270),Color(LIGHT,.38*q+.62*smoothstep(.78,1,t)))

func shoot() -> void:
	var out := OS.get_environment("INTRO_DIR")
	if out.is_empty(): out = OS.get_user_data_dir().path_join("reel")
	DirAccess.make_dir_recursive_absolute(out)
	var beats := Curve.new()
	beats.min_value = -2
	beats.max_value = 16
	for key in [[0,0],[7,.22],[22,1.23],[23,.45],[39,1.58],[40,.26],[54,2],[56,2],
			[57,.18],[67,1.09],[75,1.81],[76,14],[84,14.38],[90,15],[125,15.02]]:
		beats.add_point(Vector2(key[0]/125.,key[1]),0,0,Curve.TANGENT_LINEAR,Curve.TANGENT_LINEAR)
	var draft := "--draft" in OS.get_cmdline_user_args()
	for i in LENGTH:
		if draft and i not in [0,12,20,24,32,38,42,50,56,59,65,70,74,78,89,94]: continue
		frame=i
		camera(i)
		m.doms[2].fell = i>=23
		# 양옆 블록을 촬영용 간격으로 배치한다.
		board.update_frame(beats.sample(i/125.),true,i/30.)
		board.dom_nodes[3].position.x = 5.18
		if i<23:
			board.dom_nodes[2].position.x = 6.86
		else:
			board.dom_nodes[2].position.x = 1.82
		fx.queue_redraw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("%03d.png"%i))
	get_tree().quit()
