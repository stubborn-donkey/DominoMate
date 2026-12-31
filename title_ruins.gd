extends Node2D
const Geometry = preload("res://title_geometry.gd")
const DURATION := 3.4
const ROOT := Vector3(5.45,0,-18.6)
const HEAD := ROOT+Vector3(0,4.78,0)
const LAND := Vector3(2.92,.47,-14.86)
var complete := false
var elapsed := DURATION
const NIGHT_PERIOD := 16.0
const DAWN_PERIOD := 22.0
const EYE := Vector3(0,6,0)
var orbit_time := 0.0
var clock := 0.0
var sparkle := 0.0
var crown_target := Button.new()
var view := SubViewport.new()
var camera := Camera3D.new()
var court_material := ShaderMaterial.new()
var image := Sprite2D.new()
var piece_material := ShaderMaterial.new()
var base: MeshInstance3D
var trunk: MeshInstance3D
var crown: MeshInstance3D
var pieces: MeshInstance3D
var sprouts: MeshInstance3D

func part(geo, piece := true) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = geo.finish()
	model.material_override = piece_material if piece else court_material
	view.add_child(model)
	return model

func court_piece(kind: String, pos: Vector3, angle: float, roll: float, factor: float):
	var model := Pieces.build(kind,"")
	# 메인에만 그늘진 상아색을 적용하고 게임판의 공유 재질은 그대로 둔다.
	for mesh in model.get_children():
		if mesh.material_override == Pieces.mat(Rules.EL[""].c):
			mesh.material_override = Pieces.mat(Color("#a49b98"))
		elif mesh.material_override == Pieces.mat(Rules.EL[""].c.darkened(.33)):
			mesh.material_override = Pieces.mat(Color("#6d6271"))
	model.transform = Transform3D(Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,roll),pos)
	model.scale = Vector3.ONE*factor
	view.add_child(model)

func shaded_domino() -> void:
	var tile := Node3D.new()
	view.add_child(tile)
	var scale_factor := 3.35
	var thickness := Board.DOM_T * .90
	tile.scale = Vector3.ONE * scale_factor
	tile.rotation = Vector3(-PI/2,-1.04,0)
	tile.position = Vector3(-5.05,thickness*scale_factor/2,-14.15)
	var body := Node3D.new()
	tile.add_child(body)
	body.rotation.y = -PI/2
	body.position.z = thickness/2
	Board.DominoSkin.build(body,"",0,Rules.EL[""].c,thickness,.9)
	var hull: MeshInstance3D = body.get_child(0).get_child(0)
	var shade: ShaderMaterial = hull.material_override.duplicate()
	shade.set_shader_parameter("court_shadow",true)
	hull.material_override = shade

func resize_view(area: Vector2):
	var pixels := Vector2i(area.round()).max(Vector2i.ONE)
	view.size = pixels
	image.scale = area / Vector2(pixels)
	camera.fov = rad_to_deg(2*atan(area.y/716.))
	court_material.set_shader_parameter("area",area)
	update_scene()

func _ready() -> void:
	view.size = Vector2i(480,270)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.positional_shadow_atlas_size = 0
	add_child(view)
	camera.fov = rad_to_deg(2*atan(135./358.))
	view.add_child(camera)
	Board.setup_lighting(view,camera,3.6)
	court_material.shader = preload("res://title_court.gdshader")
	piece_material.shader = Pieces.SHADER
	piece_material.set_shader_parameter("vertex_colors",true)
	var geo := Geometry.new()
	geo.hall()
	part(geo,false)
	geo = Geometry.new()
	geo.debris()
	part(geo,false)
	geo = Geometry.new()
	geo.plinth()
	base = part(geo)
	base.position = ROOT
	geo = Geometry.new()
	geo.shaft()
	trunk = part(geo)
	geo = Geometry.new()
	geo.crown()
	crown = part(geo)
	# 왕관의 보석과 금박은 어두운 면에서도 선명하게 남긴다.
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	crown.material_override = metal
	court_piece("slime",Vector3(-7.85,.71,-18.8),.45,-1.72,2.15)
	shaded_domino()
	court_piece("iron",Vector3(7.98,1.02,-14.15),.34,-PI/2,2.6)
	court_piece("ice",Vector3(-5.6,.88,-24),.51,PI/2,2.4)
	geo = Geometry.new()
	for i in 14:
		var a := TAU*i/14
		var r := 1.84 if i%2 else .65
		geo.chip(cos(a)*r,sin(a)*r,geo.rng.randf_range(.3,.7) if i%2 else .98,geo.BLACK)
	pieces = part(geo)
	pieces.position = ROOT
	geo = Geometry.new()
	for point in [Vector2(-4.8,-12.6),Vector2(-5.2,-12.4),Vector2(5.5,-13),Vector2(1.55,-14.35),Vector2(-7.6,-19),Vector2(8.7,-20),Vector2(-1.2,-21.6)]:
		geo.bloom(point)
	sprouts = part(geo)
	image.show_behind_parent = true
	image.texture = view.get_texture()
	image.position = Vector2(240,135)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(image)
	crown_target.flat = true
	crown_target.focus_mode = Control.FOCUS_NONE
	crown_target.accessibility_name = "왕관 톡 치기"
	crown_target.set_meta("pop",true)
	crown_target.size = Vector2(66,48)
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		crown_target.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(crown_target)
	update_scene()

func show_progress(won: bool, celebrate := false) -> void:
	if complete != won or celebrate: orbit_time = 0.0
	complete = won
	elapsed = 0.0 if won and celebrate else DURATION
	sparkle = 0.0
	update_scene()

func tap() -> bool:
	if sparkle > 0 or elapsed < DURATION: return false
	sparkle = .65
	return true

func advance(delta: float, sound, ready: bool) -> void:
	var tick := int(clock*24)
	clock += delta
	sparkle = maxf(0,sparkle-delta)
	if not ready: return
	if elapsed < DURATION:
		var previous := elapsed
		elapsed = minf(DURATION, elapsed + delta)
		if previous < .7 and elapsed >= .7: sound.play("break_boss",-13.,.9)
		if previous < 1.35 and elapsed >= 1.35: sound.play("crown_resolve",-12.)
		update_scene()
	else:
		var period := DAWN_PERIOD if complete else NIGHT_PERIOD
		orbit_time = fposmod(orbit_time+delta,period)
		if tick != int(clock*24): update_camera()
	if tick != int(clock*24): queue_redraw()

func update_scene():
	var t := elapsed if complete else 0.
	var light := smoothstep(.95,3.28,t)
	court_material.set_shader_parameter("dawn",light)
	sprouts.visible = light > .01
	sprouts.scale.y = maxf(.01,light)
	var fall := smoothstep(.67,1.33,t)
	var shake := sin(63*t)*.035*smoothstep(.25,.64,t)*(1.-fall)
	trunk.position = ROOT+Vector3(.18*fall,1.48-.73*fall,-.22*fall)
	trunk.rotation = Vector3(-.53*fall,.24*fall,-1.47*fall+shake)
	base.scale.y = 1.-.51*fall
	pieces.visible = fall>.08
	pieces.scale = Vector3.ONE*maxf(.02,sqrt(fall))
	var a := clampf((t-.60)/.75,0,1)
	var bounce := clampf((t-1.35)/.5,0,1)
	crown.position = HEAD.lerp(LAND,a)
	crown.position.y += 7.4*a*(1.-a)+.54*absf(sin(bounce*TAU))*(1.-bounce)
	crown.rotation.z = .39*a+.35*sin(a*PI)+.12*sin(bounce*TAU)
	update_camera()

# 피사체가 화면에서 밀리지 않도록 카메라 위치와 방향을 같은 각도로 회전한다.
# 왕이 무너지는 동안에는 원래 구도를 유지하고, 착지 후 왕관을 중심으로 돈다.
func update_camera() -> void:
	var dawn := complete and elapsed >= DURATION
	var pivot := LAND + Vector3.UP*.65 if dawn else ROOT + Vector3.UP*2.9
	var phase := TAU * orbit_time / (DAWN_PERIOD if dawn else NIGHT_PERIOD)
	var sway := sin(phase)
	var turn := Basis(Vector3.UP, deg_to_rad(4.0 if dawn else 5.0)*sway)
	var reach := 1.0 - .0125*(1.0-cos(phase))
	camera.transform = Transform3D(turn*Basis(Vector3.RIGHT,deg_to_rad(-15.0)), pivot+turn*(EYE-pivot)*reach)
	court_material.set_shader_parameter("drift",sway)
	crown_target.position = image.position+(camera.unproject_position(crown.position+Vector3.UP*.65)-Vector2(view.size)*.5)*image.scale-crown_target.size/2
	crown_target.visible = elapsed >= DURATION
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

# 먼지는 가까운 입자일수록 시점에 따라 더 많이 이동한다.
func _draw():
	for i in 58:
		var y := fposmod(i*37.3-clock*(1.8+i%5),153.)
		var x := 12+fposmod(i*73.7+sin(clock*.51+i)*6.+camera.position.x*(i%5-2)-y*.26,491.)
		var fade := sin(y*PI/153.)*(.33+.27*sin(clock*1.8+i))
		draw_rect(Rect2(roundf(x),roundf(y),1,1),Color(1,.88,.61,fade))
	if elapsed < DURATION: return
	var pulse: float = maxf(sin(clock*1.3),0.)**26
	var flash := sin(sparkle/.65*PI)
	var center := crown_target.position+crown_target.size*.5
	for i in 4:
		var intensity := maxf(pulse if i==0 else 0.,flash)
		if intensity < .06: continue
		var point := center+Vector2(16,-8).rotated(i*1.55)*(.89+.49*flash)
		var r := ceilf(intensity*4)
		var col := Color(1,.94,.68,intensity)
		draw_rect(Rect2(point.round()-Vector2(r,0),Vector2(r*2+1,1)),col)
		draw_rect(Rect2(point.round()-Vector2(0,r),Vector2(1,r*2+1)),col)
