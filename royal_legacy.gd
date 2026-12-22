# 왕의 유산 · 무속성 1칸 히든 스킨. 보석은 전달받은 속성을 따라간다.
extends RefCounted
const OBSIDIAN := Color("241d39")
const SILVER := Color("dee7ff")
const GOLD := Color("ffcd60")
const STONES := {
	"": ["5a239d","a95bff","efbcff"],
	"water": ["1654ba","17cbfc","adffff"],
	"fire": ["ae1737","ff4823","ffeb75"],
	"elec": ["c5760b","ffd420","fffebb"]
}
static var faces := {}

static func face(el: String) -> StandardMaterial3D:
	if faces.has(el): return faces[el]
	var im := Image.create(32,50,false,Image.FORMAT_RGBA8)
	var gem: Array = STONES[el]
	var colors := {"s": SILVER, "g": GOLD, "b": Color("b8782c"), "w": Color.WHITE,
		"l": Color(gem[2]), "m": Color(gem[1]), "d": Color(gem[0]), "a": Color("847ba4")}
	# 대칭 날개와 보석을 두 픽셀 단위로 새긴다.
	var rows := [
		"..............",
		"ss....gg....ss",
		"s..g..gg..g..s",
		"...gggggggg...",
		"....gggggg....",
		".....bbbb.....",
		"..............",
		".aaaaaaaaaaaa.",
		"..............",
		"......gg......",
		"s....gllg....s",
		"ss..glwmmg..ss",
		".ss.glmmmg.ss.",
		"..a.gmmmdg.a..",
		"ss..gmdddg..ss",
		".ss..gddg..ss.",
		"..aa..gg..aa..",
		"......bb......",
		"......gg......",
		"s.....gg.....s",
		"ss..........ss",
		".sggggggggggs.",
		".............."
	]
	for y in rows.size():
		for x in rows[y].length():
			var mark = rows[y][x]
			if mark != ".":
				im.fill_rect(Rect2i(2+x*2,2+y*2,2,2),colors[mark])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(im)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	faces[el] = mat
	return mat

static func trim(body: Node3D) -> void:
	body.set_meta("royal_element","")
	for side in [-1,1]:
		for y in [.16,1.24]:
			Pieces._box(body,Vector3(.065,.095,.34),SILVER,Vector3(.43*side,y,0))
			Pieces._box(body,Vector3(.072,.04,.35),GOLD,Vector3(.43*side,y,0))
		Pieces._box(body,Vector3(.045,.15,.15),GOLD,Vector3(.447*side,.70,0),Vector3(PI/4,0,0))
		Pieces._box(body,Vector3(.105,.035,.33),SILVER,Vector3(.29*side,1.4,0))
	Pieces._box(body,Vector3(.17,.055,.17),GOLD,Vector3(0,1.41,0),Vector3(0,PI/4,0))

static func attune(body: Node3D, el: String) -> void:
	if not STONES.has(el): el = ""
	if body.get_meta("royal_element") == el: return
	body.set_meta("royal_element",el)
	for i in [1,2]:
		body.get_child(i).material_override = face(el)
