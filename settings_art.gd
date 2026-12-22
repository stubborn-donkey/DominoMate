extends "res://domino_icon.gd"

const SYMBOLS = {
	"음량": ["....#....","...##..#.","..###...#","#####.#.#","#####.#.#","#####.#.#","..###...#","...##..#.","....#...."],
	"배경음악": [".......##","..#######","..#######","..#....#.","..#....#.","..#..###.","###..###.","###......"],
	"효과음": ["....#....","#...#..#.",".#.....#.","...###...","..#####..","...###...","##.....#.","....#...#","....#...."],
	"진동": ["..#####..","#.#...#.#","#.#...#.#","#.#...#.#","..#...#..","#.#...#.#","#.#...#.#","#.#####.#","........."]
}
var caption: String
var enabled := true
var level := 8
var slide := 1.0
var motion: Tween

func setup(label, face):
	caption = label
	font = face
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func update_switch(on: bool, animate: bool):
	if motion: motion.kill()
	enabled = on
	if animate:
		motion = create_tween()
		motion.tween_method(func(v): slide = v; queue_redraw(),slide,float(on),.13).set_trans(Tween.TRANS_SINE)
	else:
		slide = float(on)
	queue_redraw()

func _draw():
	var w := roundi(size.x)
	var mid := roundi(size.y*.5)
	var ink := "1b1220"
	bevel(0,0,w,size.y,ink,3)
	bevel(1,1,w-2,size.y-2,"312635",2)
	box(3,1,w-6,1,"504052")
	var glyph: Array = SYMBOLS[caption]
	for y in glyph.size():
		for x in glyph[y].length():
			if glyph[y][x]=="#":
				box(12+x*2,mid-9+y*2,2,2,"ffd267" if enabled else "99899b")
	draw_string(font,Vector2(40,mid+5),tr(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0d5"))
	if caption=="음량":
		txt(w-27,mid+4,str(level*10)+"%","ffda78",11)
		return
	var left := w-67
	txt(left-24,mid+4,"켜짐" if enabled else "꺼짐","ffdb7b" if enabled else "cabcc8")
	bevel(left,mid-11,55,22,ink,3)
	bevel(left+2,mid-9,51,18,"a05a24" if enabled else "514555",2)
	var px := left+3+roundi(29*slide)
	bevel(px,mid-8,20,16,"ffbf43" if enabled else "b4a7ad",2)
	box(px+2,mid-8,16,2,"fff2b3" if enabled else "e4dce2")
	box(px+2,mid+6,16,2,"bf6724" if enabled else "827487")
	for j in 2:
		box(px+7+j*4,mid-3,2,6,"91441f" if enabled else "625666")
