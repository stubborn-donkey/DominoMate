extends Control

var g
var f := 0
var elapsed := 0.0
var art := Control.new()
var ending := preload("res://palace_ending.gd").new()

func setup_scene(game, render_scene: Callable):
	g = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(art)
	art.size = Vector2(480,270)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(render_scene)
	ending.fx = art
	ending.game = g
	add_child(ending)
	ending.hide()
	resized.connect(fit)
	fit()

func fit():
	var k = minf(size.x / 480., size.y / 270.)
	art.scale = Vector2.ONE * k
	art.position = ((size - art.size * k) / 2).round()

const KING=preload("res://art/title/cascade.png")
const BODY=preload("res://art/pieces/king_none.png")
func spark(p,k):
	p=p.round()
	art.draw_circle(p,8*k,Color(1,.65,.08,.27))
	art.draw_circle(p,4*k,Color(1,.85,.28,.64))
	for d in [Vector2.RIGHT,Vector2.DOWN]:
		art.draw_line(p-d*6*k,p+d*6*k,Color("fff9bd"),2)
	art.draw_rect(Rect2(p-Vector2(1,1),Vector2(3,3)),Color.WHITE)
func mate(p,k,pose=0,alpha=1.):
	var origin=Vector2(pose%10,floori(pose/10.))*Vector2(200,80)
	art.draw_texture_rect_region(KING,Rect2((p-Vector2(18,56)*k).round(),Vector2(36,56)*k),Rect2(origin+Vector2(149,21),Vector2(36,56)),Color(1,1,1,alpha))
func line(txt,y,px=16,alpha=1.):
	txt = tr(txt)
	art.draw_string(g.font_bold,Vector2(0,y+2),txt,HORIZONTAL_ALIGNMENT_CENTER,480,px,Color("190f24",alpha))
	art.draw_string(g.font_bold,Vector2(0,y),txt,HORIZONTAL_ALIGNMENT_CENTER,480,px,Color("ffecbd",alpha))
